extends SceneTree
## Fotografa, no 3D do próprio jogo, as imagens que ficam atrás dos menus (capa, modos, pausa e PC).
## Nenhuma imagem de menu vem de gerador: mudou o atleta, a luz ou a arena, rode de novo e a capa acompanha.
## xvfb-run -a -s "-screen 0 4000x2400x24" godot --audio-driver Dummy --fixed-fps 60 --path . --resolution 1920x1080 --script res://tools/capas_menu.gd --
##   --out=DIR [--planos=luta,noite,…] [--qualidade=3] [--retrato] [--ensaio [--cams="x,y,z,ax,ay,az,lente;…"] [--semente=3,8]]
## `--retrato` usa o enquadramento do celular em pé. `--ensaio` tira vários enquadramentos do plano para escolher. Quem colore em duas tintas é o shader `duas_tintas`.

## cena · atletas (semente, divisão) · câmera: olho, mira e lente. Com `rosto`, olho e mira contam a partir do rosto dele.
const PLANOS := {
	"luta": {"cena": "troca", "golpe": "direto", "quem": 0, "semente": 14, "rosto": 1,
		"olho": Vector3(-3.4, -1.5, 7.4), "mira": Vector3(-2.2, -0.35, 0), "lente": 36.0,
		"olho_cel": Vector3(-3.4, -1.5, 7.4), "mira_cel": Vector3(-1.5, -0.3, 0), "lente_cel": 40.0},
	"carreira": {"cena": "entrada", "t": 8.2, "semente": 78, "diretor": true, "rosto": 0,
		"olho": Vector3(19, 2, 0), "mira": Vector3.ZERO, "lente": 50.0,
		"olho_cel": Vector3(5, 1, 0), "mira_cel": Vector3.ZERO, "lente_cel": 54.0},
	"campanha": {"cena": "campeao", "t": 4.2, "semente": 5, "rosto": 2,
		"olho": Vector3(2.4, -2.2, 8.0), "mira": Vector3(-1.9, 0.3, 0), "lente": 36.0,
		"olho_cel": Vector3(1.6, -2.0, 8.4), "mira_cel": Vector3(-0.2, 0.3, 0), "lente_cel": 42.0},
	"torneio": {"cena": "encarada", "semente": 33,
		"olho": Vector3(0, 6.4, 13.0), "mira": Vector3(-2.4, 6.3, 0), "lente": 25.0,
		"olho_cel": Vector3(0, 6.2, 13.0), "mira_cel": Vector3(0.1, 6.5, 0), "lente_cel": 27.0},
	"noite": {"cena": "troca", "golpe": "jab", "quem": 0, "semente": 21,
		"olho": Vector3(-34, 24, 52), "mira": Vector3(-14, 6, 0), "lente": 52.0,
		"olho_cel": Vector3(-24, 26, 52), "mira_cel": Vector3(0, 8, 0), "lente_cel": 58.0},
	"arcade": {"cena": "fila", "semente": 40,
		"olho": Vector3(15.5, 1.2, 1.0), "mira": Vector3(0, 0.9, 1.6), "lente": 24.0,
		"olho_cel": Vector3(15.5, 1.2, 1.0), "mira_cel": Vector3(0, 0.9, 0.6), "lente_cel": 30.0},
	"boxe": {"cena": "ringue", "golpe": "direto", "quem": 0, "semente": 5, "rosto": 1,
		"olho": Vector3(-3.4, -1.5, 7.4), "mira": Vector3(-2.2, -0.35, 0), "lente": 36.0,
		"olho_cel": Vector3(-3.4, -1.5, 7.4), "mira_cel": Vector3(-1.5, -0.3, 0), "lente_cel": 40.0},
	"corner": {"cena": "ringue", "golpe": "direto", "quem": 0, "semente": 11,
		"olho": Vector3(15, 7.6, 22), "mira": Vector3(-6, 4.8, 0), "lente": 46.0,
		"olho_cel": Vector3(15, 7.6, 22), "mira_cel": Vector3(0.6, 4.6, 0), "lente_cel": 46.0},
}
## Cenários sem ninguém, para o fundo das telas (`--planos=arena,grade,…`): a luta sai da frente da câmera.
const CENARIOS := {
	"arena": {"cena": "vazia", "semente": 21, "olho": Vector3(-34, 24, 52), "mira": Vector3(0, 6, 0), "lente": 62.0},
	"octogono": {"cena": "vazia", "semente": 21, "olho": Vector3(20, 9, 34), "mira": Vector3(-4, 5, 0), "lente": 55.0},
	"grade": {"cena": "vazia", "semente": 21, "grade": true, "olho": Vector3(-12, 5, 16.5), "mira": Vector3(4, 4.5, -4), "lente": 38.0},
	"passarela": {"cena": "corredor", "t": 3.0, "semente": 78, "olho": Vector3(-90, 8, 0), "mira": Vector3(0, 6, 0), "lente": 50.0},
	"academia": {"cena": "salao", "semente": 7, "olho": Vector3(20, 6, 16), "mira": Vector3(-10, 4, -10), "lente": 60.0},
}

var _cmd := {}


func _arg(name: String, fallback: String = "") -> String:
	return String(_cmd.get(name, fallback))


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		_cmd[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1) if a.contains("=") else "1"
	_run.call_deferred()


func _run() -> void:
	var out := _arg("out", "/tmp/capas")
	DirAccess.make_dir_recursive_absolute(out)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	AppSettings.fight_quality = int(_arg("qualidade", "3"))
	RenderingServer.render_loop_enabled = false
	var jobs: Array = []
	for key in _arg("planos", ",".join(PLANOS.keys())).split(","):
		for n in _arg("semente", "0").split(","):
			jobs.append([key, int(n)])
	for job: Array in jobs:
		var key: String = job[0]
		var p: Dictionary = (PLANOS[key] if PLANOS.has(key) else CENARIOS[key]).duplicate()
		if _arg("t") != "":
			p["t"] = float(_arg("t"))
		if _arg("golpe") != "":
			p["golpe"] = _arg("golpe")
		if int(job[1]) > 0:
			p["semente"] = int(job[1])
		if _arg("quem") != "":
			p["quem"] = int(_arg("quem"))
		if _arg("retrato") != "":
			for n in ["olho", "mira", "lente"]:
				p[n] = p[n + "_cel"]
		if p.cena == "fila":
			await _line_up(p, key, out)
			continue
		if p.cena == "salao":
			await _gym(p, key, out)
			continue
		var pair := await _stage(p)
		if pair.is_empty():
			print("ERRO plano sem cena: ", key)
			continue
		var view: FightView3D = pair[1]
		if _arg("ensaio") != "":
			await _trial(view, pair[0], p, key, out)
		else:
			_aim(view, pair[0], p, p.olho, p.mira, p.lente)
			await _shoot(view, "%s/%s.png" % [out, key])
		view.queue_free()
		await process_frame
	quit()


## O rosto que serve de ponto de partida. 2 = quem venceu.
func _anchor(view: FightView3D, st: FightStage2D, p: Dictionary) -> Vector3:
	if not p.has("rosto"):
		return Vector3.ZERO
	var who := int(p.rosto)
	if who == 2:
		who = maxi(0, st._winner)
	if st._walk_on():
		who = st._wk.who()
	var fig: Dictionary = view._figs[who]
	if st._walk_on() and fig.has("at"):
		return fig.root.transform * (fig.at.hip as Vector3) + Vector3.UP * 2.9
	return fig.frame_head if fig.has("frame_head") else (fig.root.transform * Vector3(0, 6.6, 0))


func _aim(view: FightView3D, st: FightStage2D, p: Dictionary, eye: Vector3, look: Vector3, lens: float) -> void:
	var from := _anchor(view, st, p)
	if p.get("diretor", false):
		# O plano do próprio diretor, só com a lente aberta e o assunto levado para o lado (olho = giro em graus).
		view._cam.look_at_from_position(view._cam_pos, view._cam_look)
		view._cam.rotate_y(deg_to_rad(eye.x))
		view._cam.rotate_object_local(Vector3.RIGHT, deg_to_rad(eye.y))
		view._cam.fov = lens
		print("diretor em ", view._cam_pos, " mira ", view._cam_look)
		return
	view._cam.look_at_from_position(from + eye, from + look)
	view._cam.fov = lens
	var cam := view._cam
	var spot := from if p.has("rosto") else look
	for fs: Array in view._fence:
		for m: Node3D in fs[0]:
			var out_by: bool = Vector2(cam.position.x, cam.position.z).length() > view._oct * 0.8
			m.visible = not (out_by and (fs[1] as Vector3).dot(cam.position - spot) > 0.0) or p.get("grade", false)
	if view._lens != null:
		view._lens.set_shader_parameter(&"focus_point", spot)
		view._lens.set_shader_parameter(&"focus_room", 2.2)
		view._lens.set_shader_parameter(&"aperture", 1.0)
	view.comb_distance()


func _shoot(view: FightView3D, path: String) -> void:
	view._hud.visible = false
	view._cam.force_update_transform()
	for i in 3:
		view._jumbo._tick = -1
		view._jumbo.frame(view._cam.position, false)
		RenderingServer.force_draw()
	root.get_texture().get_image().save_png(path)
	print("foto ", path)
	await process_frame


func _trial(view: FightView3D, st: FightStage2D, p: Dictionary, key: String, out: String) -> void:
	var list: Array = []
	if _arg("cams") != "":
		for row in _arg("cams").split(";"):
			var n := row.split_floats(",")
			list.append([Vector3(n[0], n[1], n[2]), Vector3(n[3], n[4], n[5]), n[6]])
	else:
		for turn in [-50, -20, 10, 40, 75]:
			for rise in [-1.6, 0.6]:
				var base := Vector3(0, rise, 9.0).rotated(Vector3.UP, deg_to_rad(turn))
				list.append([base, Vector3(0, -0.4, 0), 30.0])
	for i in list.size():
		_aim(view, st, p, list[i][0], list[i][1], list[i][2])
		await _shoot(view, "%s/%s_s%02d_%02d.png" % [out, key, int(p.semente), i])


## Os rivais da torre, um atrás do outro, saindo do escuro. Os corpos são os da pesagem.
func _line_up(p: Dictionary, key: String, out: String) -> void:
	const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
	var w := GameWorld.new()
	w.rng.seed = int(p.semente)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.size = root.size
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var divs := ["M77", "M84", "M93", "M84", "M120"]
	for i in 5:
		var f := FighterGenerator.make(w, divs[i], 78.0, 29, false, ["BRA", "USA", "NGA", "RUS", "POL"][i])
		var body: Node3D = Studio.build(w, f, vp)
		var k: float = [1.0, 1.03, 1.06, 1.03, 1.12][i]
		body.scale *= k
		body.position.y *= k
		body.position += Vector3(-3.6 * i, 0.0, -2.1 + 2.15 * i)
		print("corpo ", i)
	var cam := Camera3D.new()
	vp.add_child(cam)
	cam.current = true
	var env := ArenaLight.environment(3, Color("#8FB4E8"), Color("#C8CCD2"))
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_energy = 0.05
	env.glow_enabled = false
	env.fog_enabled = false
	cam.environment = env
	for lamp: Array in [[Vector3(-2.0, 4.2, -3.6), "FFFFFF", 2.3], [Vector3(-2.4, 3.4, 3.8), "FFFFFF", 1.7], [Vector3(2.2, 4.6, -1.6), "FFF1E4", 1.05]]:
		var light := DirectionalLight3D.new()
		vp.add_child(light)
		light.light_color = Color(String(lamp[1]))
		light.light_energy = lamp[2]
		light.shadow_enabled = true
		light.directional_shadow_max_distance = 60.0
		light.look_at_from_position(lamp[0], Vector3.ZERO)
	await process_frame
	var cams: Array = []
	if _arg("ensaio") != "" and _arg("cams") != "":
		for row in _arg("cams").split(";"):
			var n := row.split_floats(",")
			cams.append([Vector3(n[0], n[1], n[2]), Vector3(n[3], n[4], n[5]), n[6]])
	else:
		cams.append([p.olho, p.mira, p.lente])
	for i in cams.size():
		cam.look_at_from_position(cams[i][0], cams[i][1])
		cam.fov = cams[i][2]
		for k in 3:
			RenderingServer.force_draw()
		vp.get_texture().get_image().save_png("%s/%s_%02d.png" % [out, key, i] if cams.size() > 1 else "%s/%s.png" % [out, key])
		print("foto ", key, " ", i)
	vp.queue_free()
	await process_frame


## O salão da academia 3D, sem ninguém.
func _gym(p: Dictionary, key: String, out: String) -> void:
	var view: Control = (load("res://scripts/ui/gym3d/place_view.gd") as GDScript).new()
	root.add_child(view)
	var gym: RefCounted = (load("res://scripts/ui/gym3d/place_gym.gd") as GDScript).new()
	view.call("build", func(place: Variant): gym.call("build", place, {"tier": int(_arg("nivel", "3")), "name": "CagePulse", "short": "CP", "c1": Color("#8C1D2B"),
		"c2": Color("#F1F0EC"), "seed": int(p.semente), "wins": 4, "flags": ["BRA", "USA", "MEX", "ARG", "GEO", "RUS"], "clock": "18:42", "posters": []}))
	view.set_process(false)
	var cams: Array = [[p.olho, p.mira, p.lente]]
	if _arg("ensaio") != "" and _arg("cams") != "":
		cams = []
		for row in _arg("cams").split(";"):
			var n := row.split_floats(",")
			cams.append([Vector3(n[0], n[1], n[2]), Vector3(n[3], n[4], n[5]), n[6]])
	view.size = root.size
	await process_frame
	var cam: Camera3D = view.get("cam")
	(view.get("_view") as SubViewport).render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for i in cams.size():
		cam.look_at_from_position(cams[i][0], cams[i][1])
		cam.fov = cams[i][2]
		cam.force_update_transform()
		for k in 3:
			RenderingServer.force_draw()
		root.get_texture().get_image().save_png("%s/%s_%02d.png" % [out, key, i] if cams.size() > 1 else "%s/%s.png" % [out, key])
		print("foto ", key, " ", i)
	view.queue_free()
	await process_frame


func _stage(p: Dictionary) -> Array:
	seed(int(p.semente))
	var w := GameWorld.new()
	w.rng.seed = int(p.semente)
	var div := String(p.get("div", "M77"))
	var a := FighterGenerator.make(w, div, 82, 27, false, "BRA")
	var b := FighterGenerator.make(w, div, 79, 29, false, "USA")
	a.nickname = "Pitbull"
	a.record.merge({"w": 14, "l": 2, "d": 0}, true)
	var st := FightStage2D.new()
	var scene := String(p.cena)
	if scene == "ringue":
		st.setup_boxing(w, a, b, "title")
	else:
		st.setup(w, a, b)
	st.production = 2
	st.intro = scene in ["encarada", "entrada", "corredor"]
	st.walkout = scene in ["entrada", "corredor"]
	st.time_scale = AppSettings.FIGHT_MOTION[0]
	st.size = Vector2(root.size)
	st.bout_info = {"event": "CagePulse 1", "div": "Meio-médio", "slot": "Luta principal", "rounds": 5, "title": scene == "campeao"}
	var view := FightView3D.new()
	view.setup(st, st._org, st.logo)
	view.size = Vector2(root.size)
	root.add_child(view)
	st.set_process(false)
	view.set_process(false)
	await process_frame
	match scene:
		"troca", "ringue":
			await _exchange(st, view, p)
		"vazia":
			for i in 40:
				await _tick(st, view, 0.05)
			_clear(view)
		"entrada", "corredor":
			st.add_beat({"type": "round", "side": -1, "pos": "solto", "top": -1, "g": "", "cage": false, "dist": 1, "r": 1, "n": 1, "t": 0.0})
			for i in 4:
				st._process(1.0 / 60.0)
			if not st._walk_on():
				return []
			st._wk.t = float(p.t) - 0.4
			view._snap = true
			for i in 24:
				await _tick(st, view)
			if scene == "corredor":
				_clear(view)
		"encarada":
			st.add_beat({"type": "round", "side": -1, "pos": "solto", "top": -1, "g": "", "cage": false, "dist": 1, "r": 1, "n": 1, "t": 0.0})
			var guard := 0
			while st._intro_p() < float(p.get("t", 0.72)) and guard < 4000:
				await _tick(st, view)
				guard += 1
			print("encarada em ", st._intro_p(), " passos ", guard, " cena ", view._scene)
		"campeao":
			await _champion(st, view, w, a, b, p)
	return [st, view]


## Tira os lutadores e o árbitro da cena. O público, as câmeras e os córneres ficam.
func _clear(view: FightView3D) -> void:
	print("raio do octógono ", view._oct, " câmera ", view._cam_pos, " mira ", view._cam_look)
	for fig: Dictionary in view._figs + [view._ref_fig]:
		if fig.has("root"):
			(fig.root as Node3D).visible = false


func _tick(st: FightStage2D, view: FightView3D, dt := 1.0 / 60.0) -> void:
	st._process(dt)
	view._process(dt)
	# O esqueleto só chega à malha no fim do quadro.
	await process_frame


func _exchange(st: FightStage2D, view: FightView3D, p: Dictionary) -> void:
	for i in 40:
		await _tick(st, view, 0.05)
	var key := String(p.golpe)
	if not FightEngine.STRIKES.has(key):
		key = "direto"
	st.add_beat({"type": "golpe", "side": int(p.quem), "pos": "solto", "top": -1, "g": "", "cage": false, "dist": 1, "r": 1,
		"t": 62.0, "k": key, "z": FightEngine.STRIKES[key].zone, "hit": true, "def": "", "dmg": 0.5, "quality": 0.95})
	var until := FightStage2D._contact_time(key) + float(p.get("depois", 0.03))
	var guard := 0
	while guard < 900:
		guard += 1
		await _tick(st, view)
		if String(st._act.get("type", "")) == "golpe" and float(st._act.p) >= until:
			break
	print("golpe ", key, " em ", st._act.get("p", -1))


func _champion(st: FightStage2D, view: FightView3D, w: GameWorld, a: Fighter, b: Fighter, p: Dictionary) -> void:
	var e := FightEngine.new()
	var seed_v := int(p.semente)
	while true:
		e = FightEngine.new()
		var r := RandomNumberGenerator.new()
		r.seed = seed_v
		e.setup(a, b, 3, true, r, {"narrate": true})
		while not e.finished:
			if e.round_no > 0:
				e.between_rounds()
				if e.finished:
					break
				for i in 2:
					e.apply_corner(i)
			e.begin_round()
			while e.round_live:
				e.step_round()
			if e.round_no >= e.rounds:
				break
		if not e.finished:
			e.between_rounds()
		if String(e.result.get("method", "")).begins_with("KO") and int(e.result.get("winner", -1)) >= -1:
			break
		seed_v += 1
	st.result_info = e.result
	var beats: Array = e.beats
	var last: float = float((beats[-1] as Dictionary).t)
	var bi := 0
	while bi < beats.size():
		var beat: Dictionary = beats[bi]
		if int(beat.get("r", 1)) == int((beats[-1] as Dictionary).get("r", 1)) and float(beat.t) >= last - 2.0:
			break
		st._apply_state(beat, true)
		bi += 1
	var clock: float = float((beats[bi] as Dictionary).t)
	var ended := -1.0
	var guard := 0
	while guard < 3600:
		guard += 1
		clock += 1.0 / 60.0
		while bi < beats.size() and float((beats[bi] as Dictionary).t) <= clock:
			st.add_beat(beats[bi])
			bi += 1
		await _tick(st, view)
		if st._ended and ended < 0.0:
			ended = guard / 60.0
			st.announce(true, "")
		if ended >= 0.0 and st._ann >= float(p.t):
			break
	print("campeao ann=", st._ann, " cena=", view._scene, " vencedor=", st._winner)
