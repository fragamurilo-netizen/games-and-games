extends SceneTree
## Fotografa calções da Oficina no corpo 3D, girando: frente, lado, costas e o outro lado, com a folha aberta embaixo.
## -- --out=DIR [--so=id,id] [--mulher]

const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
const W := 420
const H := 560


func _initialize() -> void:
	_run.call_deferred()


func _arg(key: String, otherwise := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % key):
			return a.substr(key.length() + 3)
	return otherwise


func _run() -> void:
	var out := _arg("out", "/tmp/calcao")
	DirAccess.make_dir_recursive_absolute(out)
	var only := _arg("so").split(",", false)
	var rows := [["prova", "Prova", {"pano": "#1c3fa8", "duas": true, "pano2": "#a81c2b", "cos": "#f1f0ec", "vivo": "#f2c230", "camadas": [
		{"tipo": "faixa", "y": 90, "tam": 0.3, "cor": "#f2c230"},
		{"tipo": "texto", "txt": "ESQUERDA", "perna": "esquerda", "x": 50, "y": 60, "tam": 0.6},
		{"tipo": "texto", "txt": "DIREITA", "perna": "direita", "x": 50, "y": 60, "tam": 0.6},
		{"tipo": "forma", "forma": "anel", "perna": "esquerda", "x": 0, "y": 32, "tam": 1.4},
		{"tipo": "forma", "forma": "estrela", "perna": "esquerda", "x": 100, "y": 32, "tam": 1.4},
		{"tipo": "forma", "forma": "quadrado", "perna": "duas", "x": 20, "y": 66, "tam": 1.0, "cor": "#101014"}]}]]
	rows.append_array(ShortsDesign.presets())
	var world := GameWorld.new()
	var f := _athlete()
	var view := SubViewport.new()
	view.size = Vector2i(W, H)
	view.own_world_3d = true
	root.add_child(view)
	var cam := Camera3D.new()
	view.add_child(cam)
	var lamps := Studio.lighting(view, cam)
	for row: Array in rows:
		if not only.is_empty() and not row[0] in only:
			continue
		f.look["calcao"] = ShortsDesign.clean(row[2])
		var model := Studio.build(world, f, view)
		var strip := Image.create(W * 4, H + 400, false, Image.FORMAT_RGBA8)
		strip.fill(Color("#3a3d44"))
		for k in 4:
			var angle := [0.0, PI * 0.5, PI, -PI * 0.5][k] as float
			Studio.frame(cam, model, angle, false, false)
			cam.fov = 4.4
			cam.look_at_from_position(cam.position + Vector3(0, -0.15, 0), Vector3(0, -0.15, 0))
			lamps.rotation.y = -angle
			view.render_target_update_mode = SubViewport.UPDATE_ONCE
			await process_frame
			await process_frame
			var shot := view.get_texture().get_image()
			shot.convert(Image.FORMAT_RGBA8)
			strip.blit_rect(shot, Rect2i(0, 0, W, H), Vector2i(W * k, 0))
		var d := ShortsDesign.full(f.look.calcao)
		var art := {"d": d, "nome": "SILVA", "pais": "BRA", "casa": []}
		var began := Time.get_ticks_usec()
		var sheet := Image.new()
		sheet.load_svg_from_string(KitArt.svg(art, KitArt.sheet(Vector4(0.67, 0.3, 0, -0.18)), Vector2i(1120, 390)), 1.0)
		var spent := (Time.get_ticks_usec() - began) / 1000.0
		var ground := Image.create(1120, 390, false, Image.FORMAT_RGBA8)
		ground.fill(Color(String(d.pano)))
		ground.blend_rect(sheet, Rect2i(0, 0, 1120, 390), Vector2i.ZERO)
		strip.blit_rect(ground, Rect2i(0, 0, 1120, 390), Vector2i(0, H + 5))
		var mini := ShortsDesign.thumb(row[2], Vector2i(300, 280)).get_image()
		strip.blend_rect(mini, Rect2i(Vector2i.ZERO, mini.get_size()), Vector2i(1260, H + 50))
		strip.save_png(out.path_join("%s.png" % row[0]))
		print("%s folha %.1f ms, %d letras de SVG" % [row[0], spent, KitArt.svg(art, KitArt.sheet(Vector4(0.67, 0.3, 0, -0.18)), Vector2i(1120, 390)).length()])
		view.remove_child(model)
		model.free()
	quit()


func _athlete() -> Fighter:
	var world := GameWorld.new()
	var f := Fighter.new()
	f.id = 3
	f.first = "Davi"
	f.last = "Silva"
	f.nation = "BRA"
	f.sex = "f" if "--mulher" in OS.get_cmdline_user_args() else "m"
	f.face_seed = 77123
	f.height_cm = 178
	f.reach_cm = 182
	f.natural_kg = 80.0
	f.base = "muay_thai"
	f.birth_year = world.year() - 27
	return f
