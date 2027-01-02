extends SceneTree
## Laboratório de movimento: joga lutas inteiras na vista 3D sem desenhar nada, grava as juntas dos dois atletas e, se
## pedido, tira fotos nos instantes escolhidos. As contas e as folhas de esqueleto são de `tools/captura/laboratorio.py`.
##
## godot --headless --fixed-fps 60 --path . --script res://tools/laboratorio_luta.gd -- --casos=casos.json --dir=/tmp/lab
## Com foto: xvfb-run -a -s "-screen 0 1000x700x24" godot --fixed-fps 60 --resolution 960x640 ... (mesma linha, sem --headless)
##
## `casos.json` é uma lista de casos:
##   nome      como os arquivos saem (nome.bin, nome.json e nome_000.png)
##   a, b      quem luta: "alex-pereira" (atleta do Mundo real) ou "gen:boxe" (gerado, com o estilo)
##   div       divisão de quem é gerado (M77), semente, s (segundos)
##   modo      "cpu" (os dois da CPU), "jogo" (o vermelho obedece `roteiro`) ou "lances" (toca `lances` no palco)
##   rival     no modo jogo: true deixa o rival lutar, false o deixa parado
##   roteiro   [[t, x, y, "ação"], ...]: direcional e ação a partir de t; x positivo avança, y circula
##   lances    [[t, {beat}], ...]
##   fotos     {"de": 1.0, "ate": 3.0 (ou "janelas": [[1.0, 1.8], [4.0, 4.6]]), "cada": 4, "cam": "um0|um1|dupla|cima|frente0|..."}; só com tela. O zero é quando os
##             dois saem do canto. Para instantes soltos, "em": [1.2, 3.5] no lugar de "de", "ate" e "cada"
const LooseBody := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Steady := preload("res://scripts/ui/fight2d/steady_3d.gd")
const DT := 1.0 / 60.0
## Raio em que a câmera das fotos ainda está do lado de dentro da grade.
const INSIDE := 19.0
const OWNERS := ["desenho", "base", "canto", "clinch", "chao", "levanta", "solto", "fim"]
const KINDS := ["", "pausa", "move", "estudo", "golpe", "gnp", "queda", "clinch", "levanta", "kd", "fim", "passa", "repoe", "fin", "aperta", "escapa", "troca", "empurra", "solta", "raspa"]

var _dir := "/tmp/lab"
var _by_slug := {}
var _world: GameWorld


func _initialize() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	AppSettings.sound = false
	AppSettings.fight_quality = 1
	var path := ""
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--casos="):
			path = a.get_slice("=", 1)
		elif a.begins_with("--dir="):
			_dir = a.get_slice("=", 1)
		elif a.begins_with("--so="):
			only = a.get_slice("=", 1)
		elif a.begins_with("--qualidade="):
			AppSettings.fight_quality = int(a.get_slice("=", 1))
	DirAccess.make_dir_recursive_absolute(_dir)
	var cases: Array = JSON.parse_string(FileAccess.get_file_as_string(path))
	if cases.any(func(c: Dictionary) -> bool: return not String(c.a).begins_with("gen:") or not String(c.b).begins_with("gen:")):
		RealWorld.pending = true
		_world = WorldGenerator.generate(2027)
		for f: Fighter in _world.fighters.values():
			if RealPhotos.eligible(f, _world):
				_by_slug[RealPhotos.slug(f.first, f.last)] = f
	for c: Dictionary in cases:
		if only == "" or String(c.nome) in only.split(","):
			await _run(c)
	RenderingServer.render_loop_enabled = true
	quit()


func _who(w: GameWorld, text: String, div: String, nation: String) -> Fighter:
	if not text.begins_with("gen:"):
		return _by_slug[text]
	var f := FighterGenerator.make(w, div, 74.0, 0, false, nation)
	f.base = text.get_slice(":", 1)
	return f


func _run(c: Dictionary) -> void:
	var seed_v := int(c.get("semente", 5))
	var w := _world
	if w == null:
		w = GameWorld.new()
		w.rng.seed = seed_v
	var div := String(c.get("div", "M77"))
	var fa := _who(w, c.a, div, "BRA")
	var fb := _who(w, c.b, div, "USA")
	var mode := String(c.get("modo", "cpu"))
	var e := FightEngine.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	e.setup(fa, fb, 3, false, rng, {"narrate": true})
	e.begin_round()
	var manual := mode == "jogo"
	if manual:
		e.play_rules = true
		e.set_control(0)
		e.set_level(int(c.get("nivel", 2)))
		if not bool(c.get("rival", false)):
			e._pilot._decide[1] = 9999.0
			e._pilot._read_at = 9999.0
	var st := FightStage2D.new()
	st.setup(w, fa, fb)
	st.time_scale = AppSettings.FIGHT_MOTION[int(c.get("ritmo", 0))]
	var drawn := DisplayServer.get_name() != "headless"
	# Quem monta a vista estica o palco até ela, que ainda não tem tamanho: a medida da tela fica guardada aqui.
	var screen := Vector2(DisplayServer.window_get_size()) if drawn else Vector2(480, 320)
	st.size = screen
	st.intro = false
	if manual:
		st.set_direct_state(e.direct_state())
	var view := FightView3D.new()
	view.setup(st)
	view.size = screen
	root.add_child(view)
	st.set_process(false)
	view.set_process(false)
	await process_frame
	st.set_process(false)
	view.set_process(false)
	RenderingServer.render_loop_enabled = false
	var out := StreamPeerBuffer.new()
	var script: Array = c.get("roteiro", [])
	var plan: Array = c.get("lances", [])
	var photos: Dictionary = c.get("fotos", {}) if drawn else {}
	var log := []
	var clock := 0.0
	var real := 0.0
	var bi := 0
	var step := -1
	var fed := 0
	var shot := 0
	var tick := 0
	var began := -1.0
	var last_act := -1
	var total := float(c.get("s", 10.0))
	var spent := Vector2.ZERO
	# O relógio do roteiro começa quando os dois saem do canto.
	while real < total and (e.round_live or mode == "lances" or st._ended):
		if began < 0.0 and not st.holding():
			began = real
			if c.has("gap"):
				pass
		var played := real - began if began >= 0.0 else -1.0
		if manual:
			if not bool(c.get("rival", false)):
				e._pilot._decide[1] = 9999.0
			var axis := Vector2.ZERO
			var action := ""
			if played >= 0.0:
				while step + 1 < script.size() and float(script[step + 1][0]) <= played:
					step += 1
					if (script[step] as Array).size() > 3:
						action = String(script[step][3])
				if step >= 0:
					axis = Vector2(float(script[step][1]), float(script[step][2]))
					if action == "" and (script[step] as Array).size() > 3 and String(script[step][3]).begins_with("guarda"):
						action = String(script[step][3])
				if e.round_live:
					e.direct_step(DT, axis, action)
					if e.examining():
						e.examined(e.doctor.call, 1.0)
			st.set_direct_state(e.direct_state())
			while bi < e.beats.size():
				st.add_beat(e.beats[bi])
				log.append([snappedf(real, 0.001), e.beats[bi]])
				bi += 1
		elif mode == "lances":
			while fed < plan.size() and float(plan[fed][0]) <= played:
				var b := {"r": 1, "t": 12.3, "side": 0, "pos": "solto", "g": "", "top": -1, "cage": false, "dist": 1}
				b.merge(plan[fed][1], true)
				for key: String in b:
					if b[key] is float and key in ["side", "top", "dist", "r"]:
						b[key] = int(b[key])
				st.add_beat(b)
				log.append([snappedf(real, 0.001), b])
				fed += 1
		else:
			if not st.holding():
				clock += DT
			while e.round_live and e.t <= clock:
				e.step_round()
			while bi < e.beats.size() and float((e.beats[bi] as Dictionary)["t"]) <= clock:
				st.add_beat(e.beats[bi])
				log.append([snappedf(real, 0.001), e.beats[bi]])
				bi += 1
		for i in 2:
			st.stamina[i] = float(e.s[i].st) if manual else st.stamina[i]
		var t0 := Time.get_ticks_usec()
		st._process(DT)
		var t1 := Time.get_ticks_usec()
		view._process(DT)
		spent += Vector2(t1 - t0, Time.get_ticks_usec() - t1)
		real += DT
		tick += 1
		if st._act_n != last_act:
			last_act = st._act_n
			log.append([snappedf(real, 0.001), {"act": st._act.get("type", ""), "side": st._act.get("side", -1), "k": (st._act.get("b", {}) as Dictionary).get("k", ""), "dur": st._act.get("dur", 0.0)}])
		_record(out, view, st)
		# O relógio das fotos é o do roteiro: zero é quando os dois saem do canto.
		played = real - began if began >= 0.0 else -1.0
		if not photos.is_empty() and played >= 0.0 and _due(photos, played, total):
			for cam: String in String(photos.get("cam", "dupla")).split(","):
				await _shoot(view, "%s/%s_%s_%05d.png" % [_dir, c.nome, cam, roundi(played * 1000.0)], cam, shot)
				shot += 1
	var file := FileAccess.open("%s/%s.bin" % [_dir, c.nome], FileAccess.WRITE)
	file.store_buffer(out.data_array)
	file.close()
	var sheet := {"nome": c.nome, "quadros": tick, "a": fa.display_name(), "b": fb.display_name(), "comeco": began, "lances": log,
		"tipos": KINDS, "altura": [fa.height_cm, fb.height_cm], "peso": [e.night_mass[0], e.night_mass[1]], "canhoto": [fa.southpaw, fb.southpaw],
		"ossos": [0, 1].map(func(i: int) -> Array:
			var r: Rig2D = st.rigs[i]
			return [r.height_k, r.upper_arm * r.reach_k, r.forearm * r.reach_k, r.thigh_length, r.shin_length, float(view._figs[i].joints.U)])}
	file = FileAccess.open("%s/%s.json" % [_dir, c.nome], FileAccess.WRITE)
	file.store_string(JSON.stringify(sheet))
	file.close()
	print("%s: %d quadros, %s x %s, palco %.1f ms, vista %.1f ms por quadro" % [c.nome, tick, fa.display_name(), fb.display_name(), spent.x / 1000.0 / tick, spent.y / 1000.0 / tick])
	view.queue_free()
	st.queue_free() if st.is_inside_tree() else st.free()
	RenderingServer.render_loop_enabled = true
	await process_frame


## Um quadro: 10 números da cena (os dois últimos são o giro da lona) e, por atleta, 17 pontos finais, 17 pontos antes do
## assentar, três eixos (frente da bacia, do peito e da cabeça), a lateral da bacia e do peito, para onde cada osso de braço e
## perna está rolado (10 eixos) e 8 números: abertura da boca, px, orbita, lado, nocauteado, quem manda no corpo (`OWNERS`), duração do
## lance e fôlego.
func _record(out: StreamPeerBuffer, view: FightView3D, st: FightStage2D) -> void:
	var kind := KINDS.find(String(st._act.get("type", "")))
	for v: float in [float(kind), float(st._act.get("side", -1)), float(st._act.get("p", 0.0)), float(st._act_n),
			{"solto": 0.0, "clinch": 1.0, "chao": 2.0}.get(String(st.st.pos), 3.0), 1.0 if st.in_replay() else 0.0, 1.0 if st.holding() else 0.0, 1.0 if st._ended else 0.0,
			st.venue_turn().x, st.venue_turn().y]:
		out.put_float(v)
	for i in 2:
		var fig: Dictionary = view._figs[i]
		var body: Human3D = fig.body
		var now := Steady.points(fig)
		var before: PackedVector3Array = fig.spots[0] if fig.has("spots") and (fig.spots as Array).size() == 3 else PackedVector3Array()
		for set: PackedVector3Array in [now, before]:
			for n in LooseBody.COUNT:
				var p := set[n] if n < set.size() else Vector3.ZERO
				out.put_float(p.x)
				out.put_float(p.y)
				out.put_float(p.z)
		var turn: Basis = (fig.root as Node3D).transform.basis
		var pelvis := turn * (body._world[Body3D.B_PELVIS] as Transform3D).basis.orthonormalized()
		var chest := turn * (body._world[Body3D.B_CHEST] as Transform3D).basis.orthonormalized()
		var head := turn * (body._world[Body3D.B_HEAD] as Transform3D).basis.orthonormalized()
		for v: Vector3 in [pelvis.x, chest.x, head.x, pelvis.z, chest.z]:
			out.put_float(v.x)
			out.put_float(v.y)
			out.put_float(v.z)
		var r: Rig2D = fig.rig
		var mouth := 0.0
		if body.has_meta(&"boca"):
			mouth = float(body.get_meta(&"boca"))
		for s in 2:
			for part: int in [Body3D.P_UARM, Body3D.P_FARM, Body3D.P_THIGH, Body3D.P_SHIN, Body3D.P_FOOT]:
				var roll := (turn * (body._world[Body3D.side_bone(s, part)] as Transform3D).basis).x.normalized()
				out.put_float(roll.x)
				out.put_float(roll.y)
				out.put_float(roll.z)
		for v: float in [mouth, r.px, float(r.pose.get("orbit", 0.0)), r.dir, 1.0 if r.ko else 0.0, float(OWNERS.find(String(fig.get("owner", "")))), float(st._act.get("dur", 0.0)), r.winded]:
			out.put_float(v)


## Se este quadro é de foto: os instantes de "em" ou, sem eles, de "de" até "ate" a cada tantos quadros.
func _due(photos: Dictionary, now: float, total: float) -> bool:
	if photos.has("em"):
		return (photos.em as Array).any(func(at: float) -> bool: return now >= at and now - DT < at)
	var spans: Array = photos.get("janelas", [[photos.get("de", 0.0), photos.get("ate", total)]])
	return roundi(now / DT) % int(photos.get("cada", 6)) == 0 and spans.any(func(w: Array) -> bool: return now >= float(w[0]) and now <= float(w[1]))


## De que lado a câmera está olhando os dois, para ela não trocar de lado no meio de um golpe.
var _flank := 1.0


## Até onde a câmera recua de `look` na direção `off` sem sair do octógono.
static func _room(look: Vector3, off: Vector3) -> float:
	var flat := Vector2(off.x, off.z)
	var from := Vector2(look.x, look.z)
	if flat.length() < 0.05:
		return 22.0
	var b := from.dot(flat)
	return (-b + sqrt(maxf(0.0, b * b + flat.length_squared() * (INSIDE * INSIDE - from.length_squared())))) / flat.length_squared()


func _shoot(view: FightView3D, path: String, cam: String, n: int) -> void:
	var a: PackedVector3Array = Steady.points(view._figs[0])
	var b: PackedVector3Array = Steady.points(view._figs[1])
	var mid := (a[LooseBody.HIP] + b[LooseBody.HIP]) * 0.5
	view._hud.visible = false
	var spot := mid
	var off := Vector3(0, 0, 1)
	var far := 22.0
	var fov := 27.0
	var who := clampi(int(cam.right(1)), 0, 1)
	var p := a if who == 0 else b
	var fw := ((b if who == 0 else a)[LooseBody.HIP] - p[LooseBody.HIP]) * Vector3(1, 0, 1)
	fw = fw.normalized() if fw.length() > 0.1 else Vector3.RIGHT
	var side := Vector3(-fw.z, 0, fw.x)
	if side.z < 0.0:
		side = -side
	if cam.begins_with("um"):
		spot = p[LooseBody.HIP]
		off = side
	elif cam.begins_with("frente"):
		spot = p[LooseBody.HIP]
		off = (fw + side * 0.35).normalized()
	elif cam.begins_with("costas"):
		spot = p[LooseBody.HIP]
		off = (-fw + side * 0.35).normalized()
	elif cam.begins_with("rosto"):
		view._cam.fov = 9.0
		view._cam.look_at_from_position(p[LooseBody.HEAD] + (fw + side * 0.5).normalized() * 13.0 + Vector3.UP * 0.3, p[LooseBody.HEAD])
		await _save(view, path, n)
		return
	elif cam.begins_with("baixo"):
		# De três quartos e de cima, como a câmera do jogador.
		off = (side + Vector3.UP * 0.75).normalized()
	elif cam == "cima":
		view._cam.fov = fov
		view._cam.look_at_from_position(Vector3(mid.x, 24.0, mid.z + 0.5), Vector3(mid.x, 0.0, mid.z))
		await _save(view, path, n)
		return
	view._cam.fov = fov
	var look := Vector3(spot.x, 3.7, spot.z)
	if cam.begins_with("baixo"):
		look.y = 2.4
	var back := off * Vector3(-1, 1, -1)
	if not cam.begins_with("frente") and not cam.begins_with("costas"):
		if _room(look, off if _flank > 0.0 else back) < 9.0:
			_flank = -_flank
		if _flank < 0.0:
			off = back
	# De dentro da grade, abrindo a lente o que faltar de distância: por fora os postes ficavam na frente.
	var near := clampf(_room(look, off), 6.0, far)
	view._cam.fov = minf(70.0, rad_to_deg(2.0 * atan(tan(deg_to_rad(fov * 0.5)) * far / near)))
	view._cam.look_at_from_position(look + off * near, look)
	await _save(view, path, n)


func _save(view: FightView3D, path: String, n: int) -> void:
	# A tela 3D só se redesenha depois de ter aparecido num quadro; como aqui o desenho fica parado entre as fotos, ela é
	# mandada desenhar sempre, e a primeira foto espera o material e a luz entrarem.
	view._vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	RenderingServer.render_loop_enabled = true
	for k in 4 if n == 0 else 1:
		await RenderingServer.frame_post_draw
	view._vp.get_texture().get_image().save_png(path)
	RenderingServer.render_loop_enabled = false
