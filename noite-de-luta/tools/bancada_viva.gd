extends SceneTree
## Bancada viva: monta as lutas uma vez, fica aberta e refaz as fotos a cada ordem, sem esperar a carga de novo.
## Suba e mande ordens com tools/bancada_viva.sh (o uso está no começo dele).
const SKIN := "res://scripts/ui/fight2d/human_skin.gdshader"
var views := {}
func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d
func _initialize() -> void:
	OS.low_processor_usage_mode = false
	await process_frame
	var size := Vector2i(int(_arg("lado", "560")), int(_arg("lado", "560")))
	root.size = size
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	AppSettings.fight_quality = int(_arg("qualidade", "3"))
	for item in _arg("sementes", "2,4").split(","):
		var s := int(item.get_slice(":", 0))
		var em := float(item.get_slice(":", 1)) if ":" in item else float(_arg("em", "6"))
		var div: String = item.get_slice(":", 2) if item.count(":") > 1 else _arg("div", "M77")
		var w := GameWorld.new()
		w.rng.seed = s
		var fa := FighterGenerator.make(w, div, 74.0, 0, false, "BRA")
		var fb := FighterGenerator.make(w, div, 74.0, 0, false, "USA")
		fa.base = "boxe"; fb.base = "muay_thai"
		var e := FightEngine.new()
		var r := RandomNumberGenerator.new()
		r.seed = w.rng.seed
		var boxing := _arg("boxe", "0") == "1"
		e.setup(fa, fb, 3, false, r, {"narrate": true})
		# O rosto do retrato chega de outra linha: esperar por ele antes de montar o corpo.
		for f in [fa, fb]:
			HumanPortrait.ensure(f, w)
			var t0 := Time.get_ticks_msec()
			while HumanPortrait.pack(HumanPortrait.key_of(f, w)).is_empty() and Time.get_ticks_msec() - t0 < 12000:
				await process_frame
		var st := FightStage2D.new()
		if boxing:
			st.setup_boxing(w, fa, fb)
		else:
			st.setup(w, fa, fb)
		st.time_scale = AppSettings.FIGHT_MOTION[0]
		st.size = size
		st.intro = false
		var view := FightView3D.new()
		view.setup(st)
		view.size = size
		root.add_child(view)
		await process_frame
		st.set_process(false)
		view.set_process(false)
		RenderingServer.render_loop_enabled = false
		var clock := 0.0
		var bi := 0
		var now := 0.0
		var dt := 1.0 / 60.0
		e.begin_round()
		while now < em and e.round_live:
			if not st.holding():
				clock += dt
			while e.round_live and e.t <= clock:
				e.step_round()
			while bi < e.beats.size() and float((e.beats[bi] as Dictionary)["t"]) <= clock:
				st.add_beat(e.beats[bi])
				bi += 1
			st._process(dt)
			view._process(dt)
			now += dt
		view._hud.visible = false
		view.visible = false
		views[str(s)] = [view, view._cam.global_transform, view._cam.fov]
		RenderingServer.render_loop_enabled = true
		print("pronta ", s, " ", fa.display_name(), " x ", fb.display_name())
	print("VIVO")
	var cmd := _arg("pasta", OS.get_temp_dir().path_join("bancada")).path_join("ordem.cmd")
	var idle := Time.get_ticks_msec()
	while Time.get_ticks_msec() - idle < 1500000:
		if FileAccess.file_exists(cmd):
			var text := FileAccess.get_file_as_string(cmd)
			DirAccess.remove_absolute(cmd)
			idle = Time.get_ticks_msec()
			for line in text.split("\n", false):
				var p := line.split(" ", false)
				if p[0] == "sair":
					quit()
					return
				elif p[0] == "shader":
					_reload(p.slice(1))
				elif p[0] == "roda":
					await _roda(p[1])
				elif p[0] == "set":
					for v in views.values():
						for fig in v[0]._figs:
							fig.body.surface.set_shader_parameter(p[1], str_to_var(p[2]))
				elif p[0] == "seta":
					views[p[1]][0]._figs[int(p[2])].body.surface.set_shader_parameter(p[3], str_to_var(p[4]))
				elif p[0] == "ver":
					var body: Human3D = views[p[1]][0]._figs[int(p[2])].body
					for k in p[3].split(","):
						print("  ", k, " = ", body.surface.get_shader_parameter(k))
					print("  barba ", body.rig.beard_kind, " fio ", body.rig.beard_length, " receita ", body.rig.beard_recipe, " mechas ", body.hair_mats.size())
				elif p[0] == "tempo":
					await _tempo(p[1], p[2].split(","))
				elif p[0] == "cap":
					await _cap(p[1], p[2], p[3].split(","), size)
			print("feito ", (Time.get_ticks_msec() - idle) / 1000.0)
			FileAccess.open(cmd.replace(".cmd", ".ok"), FileAccess.WRITE).store_string("ok")
		RenderingServer.render_loop_enabled = false
		OS.delay_msec(100)
		await process_frame
	quit()
## Roda um trecho de GDScript com a luta aberta: `static func run(views: Dictionary, tree: SceneTree)`. Serve para
## experimentar luz, câmera e material sem descer a bancada.
func _roda(path: String) -> void:
	var script := GDScript.new()
	script.source_code = FileAccess.get_file_as_string(path)
	if script.reload() == OK:
		await script.call("run", views, self)


func _reload(names: PackedStringArray) -> void:
	var list := ["res://scripts/ui/fight2d/human_head.gdshaderinc", SKIN]
	if not names.is_empty():
		list = []
		for n in names:
			list.append("res://scripts/ui/fight2d/" + n)
	for path: String in list:
		var code := FileAccess.get_file_as_string(path)
		var res: Resource = load(path)
		if res is ShaderInclude:
			(res as ShaderInclude).code = code
		else:
			(res as Shader).code = code
## Tempo de desenho por câmera, em milissegundos: a mediana de 24 quadros, com a imagem lida de volta
## para esperar a placa. Sem placa de vídeo o número só serve para comparar duas versões na mesma máquina.
func _tempo(who: String, cams: PackedStringArray) -> void:
	for cam in cams:
		await _cap("", who, PackedStringArray([cam]), root.size)
		var times: Array[float] = []
		for i in 24:
			var t := Time.get_ticks_usec()
			await RenderingServer.frame_post_draw
			root.get_texture().get_image()
			times.append((Time.get_ticks_usec() - t) / 1000.0)
		times.sort()
		print("  tempo ", cam, " mediana %.1f ms, mínimo %.1f ms" % [times[12], times[0]])
func _cap(out: String, who: String, cams: PackedStringArray, size: Vector2i) -> void:
	RenderingServer.render_loop_enabled = true
	for k in views:
		views[k][0].visible = k == who
	var view: FightView3D = views[who][0]
	var a: Vector3 = view._figs[0].frame_hip
	var b: Vector3 = view._figs[1].frame_hip
	var mid := (a + b) * 0.5
	var toward := (b - a).normalized()
	var sheet := Image.create(size.x * cams.size(), size.y, false, Image.FORMAT_RGB8)
	for i in 2:
		await process_frame
	for col in cams.size():
		var name := cams[col]
		var who_i := 1 if name.ends_with("_b") or name == "b" else 0
		var body: Human3D = view._figs[who_i].body
		var ahead := toward if who_i == 0 else -toward
		var hip := a if who_i == 0 else b
		var cam := view._cam
		var head := body.skel.global_transform * body.skel.get_bone_global_pose(Human3D.B_HEAD).origin
		var chest := body.skel.global_transform * body.skel.get_bone_global_pose(Human3D.B_CHEST).origin
		var side := 1.0
		match name.get_slice("_", 0):
			"inteiro":
				cam.fov = 24.0
				cam.look_at_from_position(Vector3(mid.x, 5.0, 19.0), Vector3(mid.x, 3.9, 0.0))
			"tv":
				cam.global_transform = views[who][1]
				cam.fov = views[who][2]
			"busto":
				cam.fov = 15.0
				cam.look_at_from_position(hip + ahead * 7.0 + Vector3(0, 3.3, 9.0), hip + Vector3(0, 2.7, 0))
			"cara":
				cam.fov = 9.0
				cam.look_at_from_position(head + ahead * 7.0 + Vector3(0, 0.4, 7.0), head)
			"frente":
				cam.fov = 9.0
				cam.look_at_from_position(head + ahead * 9.5 + Vector3(0, 0.2, 2.5), head)
			"perfil":
				cam.fov = 9.0
				cam.look_at_from_position(head + Vector3(0, 0.3, 10.0), head)
			"nuca":
				cam.fov = 9.0
				cam.look_at_from_position(head - ahead * 8.0 + Vector3(0, 0.6, 6.0), head)
			"ombro":
				cam.fov = 12.0
				cam.look_at_from_position(chest + ahead * 5.0 + Vector3(0, 1.6, 8.0), chest + Vector3(0, 0.3, 0))
			"dorso":
				cam.fov = 12.0
				cam.look_at_from_position(chest - ahead * 7.0 + Vector3(0, 1.6, 8.0), chest + Vector3(0, 0.3, 0))
			"peito":
				cam.fov = 17.0
				cam.look_at_from_position(hip + ahead * 11.0 + Vector3(0, 2.2, 10.0), hip + Vector3(0, 1.2, 0))
			"perna":
				cam.fov = 14.0
				cam.look_at_from_position(hip + ahead * 6.0 + Vector3(0, 0.2, 12.0), hip + Vector3(0, -1.8, 0))
			"mao":
				var hands := (body.skel.get_bone_global_pose(Human3D.B_HAND).origin + body.skel.get_bone_global_pose(Human3D.B_HAND + 1).origin) * 0.5
				hands = body.skel.global_transform * hands
				cam.fov = 8.0
				cam.look_at_from_position(hands + ahead * 6.0 + Vector3(0, 2.2, 8.0), hands)
		if view._lens != null:
			view._lens.set_shader_parameter(&"focus_point", hip if name in ["inteiro", "tv"] else head)
		view.comb_distance()
		for i in 3:
			await process_frame
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, size), Vector2i(size.x * col, 0))
	if out == "":
		return
	if out.ends_with(".jpg"):
		sheet.save_jpg(out, 0.92)
	else:
		sheet.save_png(out)
