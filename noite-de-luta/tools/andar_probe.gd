extends SceneTree
## Mede a base e a caminhada de quem luta em pé na vista 3D, no eixo de cada atleta (frente = para o adversário).
## godot --headless --fixed-fps 60 --path . --script res://tools/andar_probe.gd -- [--modo=auto|parado|frente|tras|cima|baixo] [--par=boxe,wrestling]
##   [--semente=5] [--s=30] [--teto] [--dir=PASTA --cada=8 --cam=lado|frente|tres] (foto pede tela: xvfb-run)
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
var _opt := {"modo": "auto", "par": "boxe,wrestling", "semente": "5", "s": "30", "dir": "", "cada": "8", "cam": "lado", "de": "0", "quem": "0", "div": "M77"}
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
	var pair := String(_opt.par).split(",")
	var w := GameWorld.new()
	w.rng.seed = int(_opt.semente)
	var fa := FighterGenerator.make(w, String(_opt.div), 74.0, 0, false, "BRA")
	var fb := FighterGenerator.make(w, String(_opt.div), 74.0, 0, false, "USA")
	fa.base = pair[0]
	fb.base = pair[1]
	var e := FightEngine.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_opt.semente)
	e.setup(fa, fb, 3, false, rng, {"narrate": true})
	e.begin_round()
	var manual := String(_opt.modo) != "auto"
	if manual:
		e.play_rules = true
		e.set_control(0)
		e._pilot._decide[1] = 9999.0
		e._pilot._read_at = 9999.0
	var st := FightStage2D.new()
	st.setup(w, fa, fb)
	st.time_scale = AppSettings.FIGHT_MOTION[0]
	var size := Vector2(DisplayServer.window_get_size()) if String(_opt.dir) != "" else Vector2(480, 320)
	st.size = size
	st.intro = false
	if manual:
		st.set_direct_state(e.direct_state())
	var view := FightView3D.new()
	view.setup(st)
	view.size = size
	root.add_child(view)
	await process_frame
	st.set_process(false)
	view.set_process(false)
	# Exige --fixed-fps: a tela só desenha no quadro da foto.
	RenderingServer.render_loop_enabled = false
	if String(_opt.dir) != "":
		DirAccess.make_dir_recursive_absolute(String(_opt.dir))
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
		if _opt.has("traco"):
			_trace(view, st, int(_opt.quem), real)
		if String(_opt.dir) != "" and tick % int(_opt.cada) == 0:
			await _shoot(view, shot)
			shot += 1
	var bad := _report(strict)
	RenderingServer.render_loop_enabled = true
	quit(bad)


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
			_add(k + "tranco da bacia m/s²", (v - (was.v as Vector3)).length() / DT / 100.0)
		var held := 0
		for s in 2:
			if p[TO + s].y / u * CM < 1.2:
				held += 1
				var slid := ((now.toes[s] as Vector3) - (was.toes[s] as Vector3)) * Vector3(1, 0, 1)
				_add(k + "pé apoiado desliza %", 100.0 * float(slid.length() / DT > 30.0))
		_add(k + "sem apoio %", 100.0 * float(held == 0))
	return now


## Quadro a quadro de um atleta, para achar de onde vem um tranco: --traco=1.
func _trace(view: FightView3D, st: FightStage2D, i: int, at: float) -> void:
	var p := Steady.points(view._figs[i])
	if p.size() < 17:
		return
	var u := float((view._figs[i] as Dictionary).joints.U)
	var walk: RefCounted = view._capture._walk[i]
	var r: Rig2D = st.rigs[i]
	print("T %.2f quadril %.2f alt %.2f pés %.2f/%.2f alt %.2f/%.2f px %.2f v %.2f gap %.2f own %.2f/%.2f sw %d firme %.2f fl %s ato %s giro %.3f/%.2f" % [at, p[HIP].x / u, p[HIP].y / u, p[TO].x / u, p[TO + 1].x / u, p[TO].y / u, p[TO + 1].y / u, r.px,
		float(st._stride_speed[i]), st.footwork_line().x, float(walk._own[0]), float(walk._own[1]), int(walk._swing), float(view._capture._firm[i]), str(st._follow_floor), String(st._act.get("type", "")), st.mat_turn.x, st.mat_turn.y])


func _report(strict: bool) -> int:
	print("ANDAR · %s · %s · semente %s · %s s" % [_opt.modo, _opt.par, _opt.semente, _opt.s])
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
		for rule: Array in LIMITS:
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
