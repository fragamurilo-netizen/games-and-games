extends SceneTree
## Folha de mulheres em pé, com o corpo e a roupa da luta: lutadoras de cada categoria ou ring girls.
## Uma linha por pessoa, uma coluna por vista, sempre a mesma lente e a mesma luz. Altura de verdade entre elas.
## xvfb-run -a godot --path . --resolution 800x600 --script res://tools/mulheres_sheet.gd -- --out=/tmp/m.png
##   [--divs=F52,F57,F61,F66] [--n=1] [--semente=11] [--vistas=frente,tres,lado,costas,busto,rosto,rosto3,perfil] [--ring=12] [--q=2] [--corte=vale] [--desenho=1] [--largura=300] [--altura=620]
const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
const LANDS := ["BRA", "USA", "RUS", "NGA", "CHN", "MEX", "POL", "JPN", "AUS", "CUB"]
const ANGLES := {"frente": 0.0, "tres": -42.0, "lado": -90.0, "costas": 180.0, "busto": -14.0, "rosto": -8.0, "rosto3": -40.0, "perfil": -82.0}


static func _arg(k: String, base: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return base


func _initialize() -> void:
	call_deferred("_run")


func _people() -> Array:
	var out := []
	var many := int(_arg("ring", "0"))
	for i in range(int(_arg("de", "0")), many):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([int(_arg("semente", "1")), i, "ring_girl"])
		out.append(["ring %d" % i, Rig2D.ring_girl(rng)])
	if many > 0:
		return out
	var w := GameWorld.new()
	w.rng.seed = int(_arg("semente", "11"))
	for div in _arg("divs", "F52,F57,F61,F66").split(","):
		for n in int(_arg("n", "1")):
			var f := FighterGenerator.make(w, div, 74.0, 0, false, LANDS[(out.size() * 3 + n) % LANDS.size()])
			if _arg("desenho", "0") != "1":
				# O rosto da luta vem do retrato e chega de outra linha. `--desenho=1` mostra o da ficha.
				HumanPortrait.ensure(f, w)
				var t0 := Time.get_ticks_msec()
				while HumanPortrait.pack(HumanPortrait.key_of(f, w)).is_empty() and Time.get_ticks_msec() - t0 < 12000:
					await process_frame
			var r := Rig2D.from_fighter(w, f, 1.0)
			if _arg("corte", "") != "":
				r.kit_cut = _arg("corte", "")
			out.append(["%s %s %d cm %.0f kg cabelo %d" % [div, f.display_name(), f.height_cm, r.face.weight_kg, int(r.face.style)], r])
	return out


func _run() -> void:
	AppSettings.fight_quality = int(_arg("q", "2"))
	OS.low_processor_usage_mode = false
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var cell := Vector2i(int(_arg("largura", "300")), int(_arg("altura", "620")))
	var view := SubViewport.new()
	view.size = cell
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var cam := Camera3D.new()
	view.add_child(cam)
	cam.current = true
	Studio.lighting(view, cam)
	cam.environment.background_mode = Environment.BG_COLOR
	cam.environment.background_color = Color("#3A4048")
	await process_frame
	var views := _arg("vistas", "frente,tres,lado,costas,busto").split(",")
	var people: Array = await _people()
	var sheet := Image.create_empty(cell.x * views.size(), cell.y * people.size(), false, Image.FORMAT_RGB8)
	for row in people.size():
		var r: Rig2D = people[row][1]
		var tall := r.height_k
		r.height_k = 1.0
		var turn := Node3D.new()
		view.add_child(turn)
		var body := Human3D.make(r, turn)
		var locks := HumanLocks.make(r, turn)
		Studio._stand(body, r, locks)
		turn.scale = Vector3.ONE * tall
		var eye: Vector3 = body.at(Body3D.B_HEAD, body.rest_pos[Human3D.B_EYE]) * tall
		print(people[row][0])
		for col in views.size():
			var name := views[col]
			turn.rotation_degrees.y = float(ANGLES[name]) - 90.0
			var close := name in ["rosto", "rosto3", "perfil"]
			var target := Vector3(0.0, 3.42, 0.0)
			var high := 7.9
			if close:
				# O corpo em pé cai um pouco para o lado: a lente segue o rosto.
				target = turn.global_transform * body.at(Body3D.B_HEAD, body.rest_pos[Human3D.B_EYE].lerp(body.rest_pos[Human3D.B_EYE + 1], 0.5)) + Vector3(0, -0.10, 0)
				high = 1.45
			elif name == "busto":
				target = Vector3(0.0, eye.y - 0.55, 0.0)
				high = 2.15 * float(cell.y) / float(cell.x)
			cam.fov = 12.0
			cam.look_at_from_position(target + Vector3(0.0, 0.0, high * 0.5 / tan(deg_to_rad(6.0))), target)
			for k in 2:
				await process_frame
			await RenderingServer.frame_post_draw
			var img := view.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(img, Rect2i(Vector2i.ZERO, cell), Vector2i(col * cell.x, row * cell.y))
		turn.free()
	sheet.save_png(_arg("out", "/tmp/m.png"))
	print("ok ", _arg("out", "/tmp/m.png"))
	quit()
