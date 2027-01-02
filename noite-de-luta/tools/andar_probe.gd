extends SceneTree
## Mede a base e a caminhada de quem luta em pé na vista 3D, no eixo de cada atleta (frente = para o adversário).
## godot --headless --fixed-fps 60 --path . --script res://tools/andar_probe.gd -- [--modo=auto|parado|frente|tras|cima|baixo|canto] [--par=boxe,wrestling]
##   [--semente=5] [--s=30] [--teto] [--traco=1 --quem=0|1] [--dir=PASTA --cada=8 --cam=lado|frente|tres] (foto pede tela: xvfb-run)
## `canto` mede só a caminhada do canto até o alcance do outro (`corner_walk_3d.gd`), em várias lutas: estilos, pesos e
## canhotos. Com --par, --div, --semente ou --canhoto=0|1 mede só essa. --folga=U larga mais longe ou mais perto do que o
## palco escolheu. --caso=cerimonia sai depois da abertura do round 1, `pula` corta o caminho no meio, como o jogador que
## não quer esperar, e `golpe` põe um golpe na fila assim que os dois chegam. --ritmo=0|1 é a velocidade escolhida na luta.
## `auto` é a luta da CPU. Os outros seguram o direcional do canto vermelho no modo Jogo, com o rival parado.
## Base: distância entre as pontas dos pés ao longo da luta (comprimento) e para o lado (largura), em cm. Cruzado: o pé da
## frente passou para o lado do de trás ou ficou atrás dele. Agachado: bacia abaixo de 78% da perna sem golpe nem queda.
const LooseBody := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Steady := preload("res://scripts/ui/fight2d/steady_3d.gd")
const HIP := LooseBody.HIP
const NECK := LooseBody.NECK
const HP := LooseBody.HP
const KN := LooseBody.KN
const AN := LooseBody.AN
const TO := LooseBody.TO
const DT := 1.0 / 60.0
const CM := 21.5
const AXES := {"frente": Vector2.RIGHT, "tras": Vector2.LEFT, "cima": Vector2.UP, "baixo": Vector2.DOWN, "parado": Vector2.ZERO}
## Saídas do canto medidas: estilos, divisão, semente e quem é canhoto (-1: a semente decide).
const CORNERS := [["boxe,wrestling", "M77", 5, -1], ["karate,muay_thai", "M61", 8, 0], ["greco,sambo", "M120", 3, 1], ["taekwondo,bjj", "W52", 11, -1]]
## Quanto a medida continua depois que os dois chegam, em segundos: a guarda assumindo o corpo também conta.
const AFTER := 0.5
var _opt := {"modo": "auto", "par": "boxe,wrestling", "semente": "5", "s": "30", "dir": "", "cada": "8", "cam": "lado", "de": "0", "quem": "0", "div": "M77", "canhoto": "-1", "folga": "0", "caso": "", "ritmo": "0"}
var _row := {}


func _add(key: String, v: float) -> void:
	if not _row.has(key):
		_row[key] = []
	(_row[key] as Array).append(v)


func _initialize() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var strict := false
	for a in OS.get_cmdline_user_args():
		if a == "--teto":
			strict = true
		elif a.contains("="):
			_opt[a.get_slice("=", 0).trim_prefix("--")] = a.get_slice("=", 1)
	AppSettings.fight_quality = 1
	if String(_opt.dir) != "":
		DirAccess.make_dir_recursive_absolute(String(_opt.dir))
	if String(_opt.modo) == "canto":
		quit(await _corners(strict))
		return
	var manual := String(_opt.modo) != "auto"
	var ring: Array = await _open([_opt.par, _opt.div, int(_opt.semente), int(_opt.canhoto)], manual)
	var e: FightEngine = ring[0]
	var st: FightStage2D = ring[1]
	var view: FightView3D = ring[2]
	var clock := 0.0
	var real := 0.0
	var bi := 0
	var shot := 0
	var tick := 0
	var was := [{}, {}]
	while real < float(_opt.s) and e.round_live:
		if manual:
			e._pilot._decide[1] = 9999.0
			# A tela da luta também espera os dois saírem do canto antes de o comando valer.
			if not st.holding():
				e.direct_step(DT, AXES[_opt.modo], "")
			st.set_direct_state(e.direct_state())
			while bi < e.beats.size():
				st.add_beat(e.beats[bi])
				bi += 1
		else:
			if not st.holding():
				clock += DT
			while e.round_live and e.t <= clock:
				e.step_round()
			while bi < e.beats.size() and float((e.beats[bi] as Dictionary)["t"]) <= clock:
				st.add_beat(e.beats[bi])
				bi += 1
		if _opt.has("suor"):
			for i in 2:
				(st.rigs[i] as Rig2D).sheen = float(_opt.suor)
				e.s[i].st = 1.0 - 0.9 * float(_opt.suor)
				e.s[i].winded = float(_opt.suor)
				st.stamina[i] = 1.0 - 0.9 * float(_opt.suor)
		st._process(DT)
		view._process(DT)
		real += DT
		tick += 1
		if real < float(_opt.de):
			continue
		for i in 2:
			was[i] = _measure(view, st, i, was[i])
			if not was[i].is_empty():
				_falling(view, st, i, 0.0)
		if _opt.has("traco"):
			_trace(view, st, int(_opt.quem), real, was[int(_opt.quem)])
		if String(_opt.dir) != "" and tick % int(_opt.cada) == 0:
			await _shoot(view, shot)
			shot += 1
	var bad := _report(strict)
	RenderingServer.render_loop_enabled = true
	quit(bad)


## Abre a luta `card` (estilos, divisão, semente, canhoto) no começo do round 1, sem a apresentação: [motor, palco, vista].
func _open(card: Array, manual: bool) -> Array:
	var pair := String(card[0]).split(",")
	var w := GameWorld.new()
	w.rng.seed = int(card[2])
	var fa := FighterGenerator.make(w, String(card[1]), 74.0, 0, false, "BRA")
	var fb := FighterGenerator.make(w, String(card[1]), 74.0, 0, false, "USA")
	fa.base = pair[0]
	fb.base = pair[1]
	if int(card[3]) >= 0:
		fa.southpaw = int(card[3]) == 0
		fb.southpaw = int(card[3]) == 1
	var e := FightEngine.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(card[2])
	e.setup(fa, fb, 3, false, rng, {"narrate": true})
	e.begin_round()
	if manual:
		e.play_rules = true
		e.set_control(0)
		e._pilot._decide[1] = 9999.0
		e._pilot._read_at = 9999.0
	var st := FightStage2D.new()
	st.setup(w, fa, fb)
	st.time_scale = AppSettings.FIGHT_MOTION[int(_opt.ritmo)]
	var size := Vector2(DisplayServer.window_get_size()) if String(_opt.dir) != "" else Vector2(480, 320)
	st.size = size
	st.intro = false
	if manual:
		st.set_direct_state(e.direct_state())
	var view := FightView3D.new()
	view.setup(st)
	view.size = size
	root.add_child(view)
	# A árvore não roda nenhum quadro por conta própria: a segunda luta do mesmo processo abre igual à primeira.
	st.set_process(false)
	view.set_process(false)
	await process_frame
	st.set_process(false)
	view.set_process(false)
	# Exige --fixed-fps: a tela só desenha no quadro da foto.
	RenderingServer.render_loop_enabled = false
	return [e, st, view]


## Mede a caminhada de cada um, do sinal até `AFTER` depois da chegada. O limite vale para cada atleta, e não para a média
## das lutas: um que cai para a frente não se esconde atrás dos outros.
func _corners(strict: bool) -> int:
	var cards := CORNERS
	if Array(OS.get_cmdline_user_args()).any(func(a: String) -> bool: return a.get_slice("=", 0).trim_prefix("--") in ["par", "div", "semente", "canhoto"]):
		cards = [[_opt.par, _opt.div, int(_opt.semente), int(_opt.canhoto)]]
	var bad := 0
	for card: Array in cards:
		var ring: Array = await _open(card, false)
		var e: FightEngine = ring[0]
		var st: FightStage2D = ring[1]
		var view: FightView3D = ring[2]
		for beat: Dictionary in e.beats:
			st.add_beat(beat)
		var rows := [{}, {}]
		var was := [{}, {}]
		var left := INF
		var path := [0.0, 0.0]
		var real := 0.0
		var placed := false
		var blow := {}
		if _opt.caso == "cerimonia":
			st.intro = true
		elif _opt.caso == "golpe":
			# O primeiro golpe dessa luta.
			while e.round_live and blow.is_empty():
				e.step_round()
				for beat: Dictionary in e.beats:
					if beat.type == "golpe" and blow.is_empty():
						blow = beat
		while real < (30.0 if _opt.caso == "cerimonia" else 8.0) and left > 0.0:
			if _opt.caso == "pula" and real > 0.0 and st.setting_off() and st._away > 0.0 and st._away < 4.4:
				st.skip_ceremony()
			if not blow.is_empty() and left < INF and not st.holding():
				st.add_beat(blow)
				blow = {}
			st._process(DT)
			view._process(DT)
			real += DT
			if not placed and st._away > 0.0:
				# --folga: larga mais longe ou mais perto do que o palco escolheu, em U.
				placed = true
				st._away += float(_opt.folga)
				for i in 2:
					(st.rigs[i] as Rig2D).px += (-1.0 if i == 0 else 1.0) * float(_opt.folga)
			if st._away > 0.0 and String(st._act.get("type", "")) != "round":
				left = AFTER
			elif left < INF:
				left -= DT
			if left < INF:
				for i in 2:
					_row = rows[i]
					was[i] = _measure(view, st, i, was[i])
					path[i] = maxf(path[i], st.out_left(i))
					_falling(view, st, i, st.out_left(i) / maxf(0.01, path[i]))
			if _opt.has("traco"):
				_trace(view, st, int(_opt.quem), real, was[int(_opt.quem)])
		for i in 2:
			_row = rows[i]
			if _report(strict, CORNER_LIMITS, "%s · %s · semente %s · %s%s" % [card[0], card[1], card[2], String(card[0]).get_slice(",", i), " canhoto" if (st._fgt[i] as Fighter).southpaw else ""]) != 0:
				bad = 1
		view.free()
		if is_instance_valid(st):
			st.free()
	RenderingServer.render_loop_enabled = true
	return bad


## Caindo para a frente: os dois tornozelos atrás da bacia ou, no meio do caminho, o tronco deitado. Perto das pontas a
## guarda de quem luta agarrado já é curvada, e quem ataca entra com o corpo: o golpe não conta, como em `_measure`.
## `left` é a parte do caminho que falta.
func _falling(view: FightView3D, st: FightStage2D, i: int, left: float) -> void:
	if String(st._act.get("type", "")) == "golpe":
		return
	var p := Steady.points(view._figs[i])
	var q := Steady.points(view._figs[1 - i])
	if p.size() < 17 or q.size() < 17:
		return
	var u := float((view._figs[i] as Dictionary).joints.U)
	var fw := ((q[HIP] - p[HIP]) * Vector3(1, 0, 1)).normalized()
	var ahead := minf((p[HIP] - p[AN]).dot(fw), (p[HIP] - p[AN + 1]).dot(fw)) / u * CM
	_add("quadril à frente dos dois pés cm", ahead)
	_add("pés atrás do quadril %", 100.0 * float(ahead > 12.0))
	if left > 0.2 and left < 0.75:
		var trunk := p[NECK] - p[HIP]
		_add("tronco caindo %", 100.0 * float(rad_to_deg(atan2(trunk.dot(fw), trunk.y)) > 18.0))


func _measure(view: FightView3D, st: FightStage2D, i: int, was: Dictionary) -> Dictionary:
	var fig: Dictionary = view._figs[i]
	var foe: Dictionary = view._figs[1 - i]
	if bool(fig.walking) or String(st.st.get("pos", "")) != "solto" or st.in_replay() or (st.rigs[i] as Rig2D).ko:
		return {}
	if String(st._act.get("type", "")) in ["queda", "kd", "levanta", "clinch", "solta"]:
		return {}
	var p := Steady.points(fig)
	var q := Steady.points(foe)
	if p.size() < 17 or q.size() < 17:
		return {}
	var r: Rig2D = st.rigs[i]
	var u := float(fig.joints.U)
	var legs := (r.thigh_length + r.shin_length) * u
	var fw := ((q[HIP] - p[HIP]) * Vector3(1, 0, 1)).normalized()
	var side := fw.cross(Vector3.UP)
	# Direita anatômica: dos quadris. O par (s) 0 e 1 dos pontos é a perna perto e longe do desenho; a da frente é `lead`.
	var body: Human3D = fig.body
	var lead := 0
	var rear := 1
	if ((p[HP + 1] + p[TO + 1]) - (p[HP] + p[TO])).dot(fw) > 0.0:
		lead = 1
		rear = 0
	if not was.is_empty():
		# Quem é a perna da frente só muda com troca de base de verdade.
		lead = int(was.lead) if String(was.stance) == r.lead() else lead
		rear = 1 - lead
	var gap := (p[TO + lead] - p[TO + rear]) / u * CM
	var hips := (p[HP + lead] - p[HP + rear])
	var out := signf(hips.dot(side)) if absf(hips.dot(side)) > 0.05 * u else signf(gap.dot(side))
	var busy := String(st._act.get("type", "")) == "golpe"
	var k := "golpe " if busy and int(st._act.get("side", -1)) == i else ("alvo " if busy else "")
	var length := gap.dot(fw)
	var width := gap.dot(side) * out
	_add(k + "comprimento", length)
	_add(k + "largura", width)
	_add(k + "cruzado %", 100.0 * float(length < 12.0 and width < 12.0 or width < 3.0))
	_add(k + "bacia/perna %", 100.0 * p[HIP].y / legs)
	_add(k + "agachado %", 100.0 * float(p[HIP].y / legs < 0.78))
	var trunk := p[NECK] - p[HIP]
	_add(k + "tronco à frente °", rad_to_deg(atan2(trunk.dot(fw), trunk.y)))
	_add(k + "tronco ao lado °", absf(rad_to_deg(atan2(trunk.dot(side), trunk.y))))
	_add(k + "tronco caído para trás %", 100.0 * float(trunk.dot(fw) < -0.06 * trunk.y))
	# Onde a bacia fica entre os dois pés: 0 é em cima do de trás, 1 é em cima do da frente.
	var base := (p[AN + lead] - p[AN + rear]) * Vector3(1, 0, 1)
	var t := ((p[HIP] - p[AN + rear]) * Vector3(1, 0, 1)).dot(base) / maxf(0.01, base.length_squared())
	_add(k + "peso fora da base %", 100.0 * float(t < 0.12 or t > 0.88))
	for s in 2:
		var who := "frente" if s == lead else "trás"
		var thigh := (p[KN + s] - p[HP + s]).normalized()
		var shin := (p[AN + s] - p[KN + s]).normalized()
		_add(k + "joelho " + who + " °", rad_to_deg(thigh.angle_to(shin)))
		var toe := (p[TO + s] - p[AN + s]) * Vector3(1, 0, 1)
		if toe.length() > 0.12 * u:
			var yaw := rad_to_deg(atan2(toe.dot(side) * out * (1.0 if s == lead else -1.0), toe.dot(fw)))
			_add(k + "ponta " + who + " ° (para fora)", yaw)
			_add(k + "pé virado %", 100.0 * float(absf(yaw) > 88.0))
		# Joelho que entra para o meio (valgo): distância do joelho à linha quadril-tornozelo, para dentro.
		var line := (p[AN + s] - p[HP + s])
		var at := p[HP + s] + line * clampf((p[KN + s] - p[HP + s]).dot(line) / line.length_squared(), 0.0, 1.0)
		var inward := (p[KN + s] - at).dot(side) * out * (-1.0 if s == lead else 1.0) / u * CM
		_add(k + "joelho " + who + " para dentro cm", inward)
	var hip_world := view.on_canvas(p[HIP]) / u * CM
	var now := {"lead": lead, "stance": r.lead(), "hip": hip_world, "toes": [view.on_canvas(p[TO]) / u * CM, view.on_canvas(p[TO + 1]) / u * CM]}
	if not was.is_empty():
		var v := ((hip_world - (was.hip as Vector3)) / DT)
		now.v = v
		_add(k + "bacia cm/s", Vector2(v.x, v.z).length())
		if was.has("v"):
			now.jerk = (v - (was.v as Vector3)) / DT / 100.0
			_add(k + "tranco da bacia m/s²", (now.jerk as Vector3).length())
		var held := 0
		for s in 2:
			if p[TO + s].y / u * CM < 1.2:
				held += 1
				var slid := ((now.toes[s] as Vector3) - (was.toes[s] as Vector3)) * Vector3(1, 0, 1)
				_add(k + "pé apoiado desliza %", 100.0 * float(slid.length() / DT > 30.0))
		_add(k + "sem apoio %", 100.0 * float(held == 0))
	return now


## Quadro a quadro de um atleta, para achar de onde vem um tranco: --traco=1.
func _trace(view: FightView3D, st: FightStage2D, i: int, at: float, now: Dictionary) -> void:
	var p := Steady.points(view._figs[i])
	if p.size() < 17:
		return
	var u := float((view._figs[i] as Dictionary).joints.U)
	var walk: RefCounted = view._capture._walk[i]
	var r: Rig2D = st.rigs[i]
	var corner: RefCounted = view._corner[i]
	if corner.live():
		print("CANTO %.2f falta %.2f passo %d %.2f %s baixou %.2f cede %.2f" % [at, st.out_left(i), corner._m, corner._q, "no ar" if corner._flying else "nos dois", corner._drop / u, corner._fade])
	var jerk: Vector3 = now.get("jerk", Vector3.ZERO)
	var trunk := p[NECK] - p[HIP]
	print("PRUMO %.2f tronco %.1f bacia à frente dos tornozelos %.1f/%.1f cm pontas a %.1f/%.1f cm do chão base %.2f pernas" % [at, rad_to_deg(atan2(trunk.x * r.dir, trunk.y)), (p[HIP].x - p[AN].x) * r.dir / u * CM, (p[HIP].x - p[AN + 1].x) * r.dir / u * CM, p[TO].y / u * CM, p[TO + 1].y / u * CM, ((p[AN] - p[AN + 1]) * Vector3(1, 0, 1)).length() / ((r.thigh_length + r.shin_length) * u)])
	print("LADO %.2f bacia %.2f pés %.2f/%.2f tornozelos %.2f/%.2f ombros %.2f/%.2f quadris %.2f/%.2f" % [at, p[HIP].z / u, p[TO].z / u, p[TO + 1].z / u, p[AN].z / u, p[AN + 1].z / u, p[LooseBody.SH].z / u, p[LooseBody.SH + 1].z / u, p[HP].z / u, p[HP + 1].z / u])
	print("T %.2f tranco %.1f/%.1f/%.1f quadril %.2f alt %.2f pés %.2f/%.2f alt %.2f/%.2f px %.2f v %.2f gap %.2f own %.2f/%.2f sw %d firme %.2f fl %s ato %s giro %.3f/%.2f" % [at, jerk.x, jerk.y, jerk.z, p[HIP].x / u, p[HIP].y / u, p[TO].x / u, p[TO + 1].x / u, p[TO].y / u, p[TO + 1].y / u, r.px,
		float(st._stride_speed[i]), st.footwork_line().x, float(walk._own[0]), float(walk._own[1]), int(walk._swing), float(view._capture._firm[i]), str(st._follow_floor), String(st._act.get("type", "")), st.mat_turn.x, st.mat_turn.y])


func _report(strict: bool, limits := LIMITS, title := "") -> int:
	print("ANDAR · %s · %s" % [_opt.modo, title if title != "" else "%s · semente %s · %s s" % [_opt.par, _opt.semente, _opt.s]])
	var keys := _row.keys()
	keys.sort()
	for key: String in keys:
		var v: Array = (_row[key] as Array).duplicate()
		var sum := 0.0
		for x: float in v:
			sum += x
		v.sort()
		print("  %-38s média %7.1f  p05 %7.1f  p50 %7.1f  p95 %7.1f  máx %7.1f  n %d" % [key, sum / v.size(), v[v.size() / 20], v[v.size() / 2], v[v.size() * 19 / 20], v[-1], v.size()])
	var bad := 0
	if strict:
		for rule: Array in limits:
			if not _row.has(rule[0]):
				continue
			var v: Array = _row[rule[0]]
			var got := 0.0
			for x: float in v:
				got += x
			got /= v.size()
			if got > float(rule[1]):
				bad = 1
				push_error("%s: %.1f, teto %.1f" % [rule[0], got, rule[1]])
	return bad


## Médias. Antes da 4.62: agachado 15%, peso fora 25%, sem apoio 22%, bacia a 148 cm/s ao circular, tranco 8.
const LIMITS := [["agachado %", 5.0], ["peso fora da base %", 8.0], ["sem apoio %", 3.0], ["cruzado %", 3.0], ["pé apoiado desliza %", 5.0],
	["pé virado %", 0.5], ["bacia cm/s", 85.0], ["tranco da bacia m/s²", 5.0], ["tronco caído para trás %", 1.0]]
const CORNER_LIMITS := [["pés atrás do quadril %", 1.0], ["tronco caindo %", 2.0], ["agachado %", 3.0], ["sem apoio %", 3.0], ["cruzado %", 3.0],
	["pé apoiado desliza %", 5.0], ["pé virado %", 0.5], ["tranco da bacia m/s²", 6.0], ["tronco caído para trás %", 1.0]]


func _shoot(view: FightView3D, n: int) -> void:
	var who := int(_opt.quem)
	var spot: Vector3 = view._figs[who].frame_hip
	var fw := ((view._figs[1 - who].frame_hip as Vector3) - spot)
	fw.y = 0.0
	fw = fw.normalized()
	var side := Vector3(0, 0, 1)
	var off := side
	match String(_opt.cam):
		"frente":
			off = fw.rotated(Vector3.UP, 0.18)
		"tres":
			off = (fw + side * 1.2).normalized()
		"dupla":
			spot = (spot + (view._figs[1 - who].frame_hip as Vector3)) * 0.5
	view._hud.visible = false
	if String(_opt.cam).begins_with("rosto"):
		# rosto, rosto_lado, rosto_tres: do peito para cima.
		var face: Vector3 = Steady.points(view._figs[who])[LooseBody.HEAD]
		var turn: float = {"rosto": 0.25, "rosto_lado": 1.5, "rosto_tres": 0.8, "rosto_perto": 0.45}[_opt.cam]
		var near := String(_opt.cam) == "rosto_perto"
		view._cam.fov = 8.0 if near else 20.0
		view._cam.look_at_from_position(face + fw.rotated(Vector3.UP, turn) * 13.0 + Vector3.UP * 0.3, face + Vector3.DOWN * (0.0 if near else 0.45))
	else:
		_frame(view, who, spot, off)
	RenderingServer.render_loop_enabled = true
	var held := view._t
	await RenderingServer.frame_post_draw
	if n == 0:
		await RenderingServer.frame_post_draw
	if view._t != held:
		push_error("o relógio andou durante a foto")
	root.get_texture().get_image().save_png("%s/%04d.png" % [_opt.dir, n])
	RenderingServer.render_loop_enabled = false


func _frame(view: FightView3D, _who: int, spot: Vector3, off: Vector3) -> void:
	view._cam.fov = 27.0 if String(_opt.cam) != "dupla" else 30.0
	view._cam.look_at_from_position(Vector3(spot.x, 4.5, spot.z) + off * 20.0, Vector3(spot.x, 4.0, spot.z))
