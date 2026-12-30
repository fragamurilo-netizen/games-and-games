extends SceneTree
## Dois atletas em pé dentro da jaula, com a luz e a lente da luta 3D, para conferir corpo, pele, roupa e
## arena no mesmo enquadramento antes e depois de uma mudança. Atletas gerados, nunca pessoas reais.
## `--variantes=/tmp/v.json` recebe uma lista de ajustes de luz, um por linha da prancha, para afinar sem
## recompilar: {"key":1.6,"rim":0.7,"fill":0.3,"amb":0.25,"key_cor":"#FFF6EA","casa":0.2,"pele":{...},"imagem":{...}}
## xvfb-run -a -s "-screen 0 2000x2000x24" godot --audio-driver Dummy --path . --resolution 1180x664 --script res://tools/corpo_estudio_sheet.gd -- --out=/tmp/p.png [--div=M84] [--semente=11] [--cams=dupla,busto,costas,perfil] [--qualidade=3] [--suor=0.5] [--ficha=muscle:0.8,body_fat:0.1]

const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


func _initialize() -> void:
	# No modo econômico o Godot só redesenha quando algo muda, e aqui os atletas estão parados: a primeira
	# foto saía preta.
	OS.low_processor_usage_mode = false
	var size := DisplayServer.window_get_size()
	var cams := _arg("cams", "dupla,busto,costas,perfil").split(",")
	var div := _arg("div", "M84")
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	AppSettings.fight_quality = int(_arg("qualidade", "3"))
	var w := GameWorld.new()
	w.rng.seed = int(_arg("semente", "11"))
	var fighters: Array[Fighter] = []
	for land: String in ["BRA", "USA"]:
		fighters.append(FighterGenerator.make(w, div, 78.0, 0, false, land))
	# No jogo a cabeça 3D sai do retrato realista, lido em segundo plano. `--retrato=0` mostra a cabeça da ficha.
	if _arg("retrato", "1") == "1":
		var start := Time.get_ticks_msec()
		for f in fighters:
			HumanPortrait.ensure(f, w)
		while Time.get_ticks_msec() - start < 45000:
			await process_frame
			if fighters.all(func(f: Fighter) -> bool: return not HumanPortrait.pack(HumanPortrait.key_of(f, w)).is_empty()):
				break
		print("retrato em %d ms" % (Time.get_ticks_msec() - start))
	var st := FightStage2D.new()
	st.setup(w, fighters[0], fighters[1])
	st.size = size
	st.intro = false
	var view := FightView3D.new()
	view.setup(st)
	view.size = size
	root.add_child(view)
	await process_frame
	st.set_process(false)
	view.set_process(false)
	st._process(1.0 / 60.0)
	view._process(1.0 / 60.0)
	view._hud.visible = false
	for f: Dictionary in view._figs + [view._ref_fig]:
		if f.has("root"):
			f.root.visible = false
	var back := float(_arg("fundo", "-9.5"))
	var gap := float(_arg("vao", "2.1"))
	var spots := []
	var skins: Array[ShaderMaterial] = []
	for i in 2:
		var rig := Studio._studio_rig(w, fighters[i], i)
		for pair in _arg("ficha", "").split(",", false):
			var v := pair.get_slice(":", 1)
			rig.face[pair.get_slice(":", 0)] = v == "true" if v in ["true", "false"] else float(v)
		rig.sheen = float(_arg("suor", "0.35"))
		_dress(rig, i)
		var holder := Node3D.new()
		view._vp.add_child(holder)
		var body := Human3D.make(rig, holder)
		Studio._stand(body, rig, HumanLocks.make(rig, holder))
		body.damage([], 0)
		print(i, " cabelo ", HumanLocks._cut(rig), ", preso ", rig.tie, ", ficha ", hash(rig.face), ", malha ", hash(body.shape_pos))
		holder.position = Vector3(gap * (-1.0 if i == 0 else 1.0), 0.0, back)
		holder.rotation.y = -PI * 0.5 + (0.30 if i == 0 else -0.42)
		spots.append(holder.position)
		skins.append(body.surface)
	var looks: Array = [{}]
	if _arg("variantes", "") != "":
		looks = JSON.parse_string(FileAccess.get_file_as_string(_arg("variantes", "")))
	var sheet := Image.create(size.x * cams.size(), size.y * looks.size(), false, Image.FORMAT_RGB8)
	var cam := view._cam
	for row in looks.size():
		_tune(view, looks[row], skins)
		for col in cams.size():
			var a: Vector3 = spots[0]
			var b: Vector3 = spots[1]
			match cams[col]:
				"dupla":
					cam.fov = 26.0
					cam.look_at_from_position(Vector3(0.6, 4.6, back + 20.0), Vector3(0.2, 3.7, back))
				"busto":
					cam.fov = 17.0
					cam.look_at_from_position(a + Vector3(1.6, 5.4, 15.5), a + Vector3(0.1, 5.6, 0))
				"busto_b":
					cam.fov = 17.0
					cam.look_at_from_position(b + Vector3(-1.6, 5.4, 15.5), b + Vector3(-0.1, 5.6, 0))
				"costas":
					cam.fov = 17.0
					cam.look_at_from_position(b + Vector3(-5.0, 6.2, -14.0), b + Vector3(0, 5.5, 0))
				"perfil":
					cam.fov = 17.0
					cam.look_at_from_position(a + Vector3(-13.0, 5.6, 7.0), a + Vector3(0, 5.5, 0))
				"pernas":
					cam.fov = 17.0
					cam.look_at_from_position(b + Vector3(-1.6, 3.4, 15.5), b + Vector3(-0.1, 2.1, 0))
				"lado":
					cam.fov = 15.0
					cam.look_at_from_position(b + Vector3(14.0, 3.6, 5.5), b + Vector3(0, 2.3, 0))
				"traseira":
					cam.fov = 15.0
					cam.look_at_from_position(b + Vector3(-7.0, 3.6, -13.0), b + Vector3(0, 2.5, 0))
				"ringue":
					# Enquadramento de transmissão: corpo inteiro dos dois, com lona, grade e plateia.
					cam.fov = 27.0
					cam.look_at_from_position(Vector3(-1.2, 5.2, back + 19.0), Vector3(0.1, 4.2, back))
				"grade":
					# Da cintura para cima, de cima e de lado, como quem olha por sobre a grade.
					cam.fov = 21.0
					cam.look_at_from_position(Vector3(-4.6, 8.2, back + 14.5), Vector3(0.0, 5.7, back))
				"ombro":
					cam.fov = 9.0
					cam.look_at_from_position(a + Vector3(5.0, 10.4, 13.0), a + Vector3(0.0, 6.35, 0))
				"ombro_costas":
					cam.fov = 9.0
					cam.look_at_from_position(b + Vector3(-4.0, 9.4, -13.0), b + Vector3(0.0, 6.2, 0))
				"rosto":
					cam.fov = 8.5
					cam.look_at_from_position(a + Vector3(2.4, 7.2, 15.0), a + Vector3(0.1, 6.9, 0))
				"rosto_b":
					cam.fov = 8.5
					cam.look_at_from_position(b + Vector3(-2.4, 7.2, 15.0), b + Vector3(-0.1, 6.9, 0))
			view._cam_look = a if cams[col] != "costas" else b
			if view._lens != null:
				view._lens.set_shader_parameter(&"focus_point", Vector3(0, 5, back))
			for i in 3:
				await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(img, Rect2i(Vector2i.ZERO, size), Vector2i(size.x * col, size.y * row))
	sheet.save_png(_arg("out", "/tmp/corpo_estudio.png"))
	print("ok")
	quit()


func _tune(view: FightView3D, look: Dictionary, skins: Array[ShaderMaterial]) -> void:
	for k: String in look:
		var v: Variant = look[k]
		match k:
			"key": view._sun.light_energy = v
			"rim": view._rim.light_energy = v
			"fill":
				for l: DirectionalLight3D in view._fill:
					l.light_energy = v
			"amb": view._env.ambient_light_energy = v
			"key_cor": view._sun.light_color = Color(String(v))
			"rim_cor": view._rim.light_color = Color(String(v))
			"key_rot": view._sun.rotation_degrees = Vector3(v[0], v[1], 0)
			"sombra": view._sun.shadow_opacity = v
			"lampadas":
				for n in view._vp.get_children():
					if n is SpotLight3D:
						n.light_energy = v
			"casa":
				view._fans.set_shader_parameter("house", v)
				for m in view._bowl_mats:
					m.set_shader_parameter("house", v)
			"contraste": view._env.adjustment_contrast = v
			"saturacao": view._env.adjustment_saturation = v
			"exposicao": view._env.tonemap_exposure = v
			"curva": view._env.tonemap_mode = int(v) as Environment.ToneMapper
			"branco": view._env.tonemap_white = v
			"nevoa": view._env.fog_light_color = Color(String(v))
			"imagem":
				for u: String in v:
					view._grade.set_shader_parameter(u, v[u])
			"pele":
				for u: String in v:
					for m in skins:
						m.set_shader_parameter(u, v[u])


## Uniforme de teste, um valor por atleta: --corte=board:vale --estampa=20:0 --cores=#101114/#C8102E:#5A6068/#101114
func _dress(rig: Rig2D, i: int) -> void:
	# --roupa=0:1:2 veste a apresentação: camiseta, manga longa ou moletom, na ordem de `walk_top`.
	var top := _arg("roupa", "").split(":", false)
	if top.size() > i:
		rig.outfit = "walk"
		rig.walk_top = int(top[i])
		rig.shirt = Color("#C9CBD0")
	var cut := _arg("corte", "").split(":", false)
	if cut.size() > i:
		rig.kit_cut = cut[i]
	var art := _arg("estampa", "").split(":", false)
	if art.size() > i:
		rig.kit_pattern = int(art[i])
	var ink := _arg("cores", "").split(":", false)
	if ink.size() > i:
		rig.shorts = Color(ink[i].get_slice("/", 0))
		rig.trim = Color(ink[i].get_slice("/", 1))
		rig.kit_thread = rig.trim
	var marks := _arg("marcas", "").split(":", false)
	if marks.size() > i:
		rig.kit_brands = {} if marks[i] == "0" else {"names": marks[i].get_slice("/", 1).split(","), "slots": int(marks[i].get_slice("/", 0))}
	if _arg("pano", "") != "":
		rig.kit_fabric = int(_arg("pano", ""))
