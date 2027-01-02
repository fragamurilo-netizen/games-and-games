extends SceneTree
## Folha de mulheres em pé, com o corpo e a roupa da luta: lutadoras de cada categoria ou ring girls.
## Uma linha por pessoa, uma coluna por vista, sempre a mesma lente e a mesma luz. Altura de verdade entre elas.
## xvfb-run -a godot --path . --resolution 800x600 --script res://tools/mulheres_sheet.gd -- --out=/tmp/m.png
##   [--divs=F52,F57,F61,F66] [--n=1] [--semente=11] [--vistas=retrato,frente,tres,lado,costas,busto,dorso,ombro,rosto,rosto3,perfil] [--ring=12] [--q=2] [--corte=vale] [--desenho=1] [--largura=300] [--altura=620]
const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
const LANDS := ["BRA", "USA", "RUS", "NGA", "CHN", "MEX", "POL", "JPN", "AUS", "CUB"]
const ANGLES := {"frente": 0.0, "tres": -42.0, "lado": -90.0, "costas": 180.0, "busto": -14.0, "dorso": 180.0, "ombro": -50.0, "rosto": 0.0, "rosto3": -40.0, "perfil": -82.0}


static func _arg(k: String, base: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return base


func _initialize() -> void:
	call_deferred("_run")


## O retrato realista da mesma pessoa: é contra ele que o rosto 3D é conferido.
func _portrait(f: Fighter, w: GameWorld, cell: Vector2i) -> Image:
	var studio: Script = load("res://scripts/generation/studio_portrait.gd")
	var recipe: Dictionary = studio.recipe(load("res://scripts/autoload/portraits.gd").spec_of(w, f))
	recipe["ink_mask"] = studio.ink_for(recipe)
	recipe["mesh"] = studio.mesh_of(recipe)
	var vp := SubViewport.new()
	vp.size = Vector2i.ONE * 640
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	vp.add_child(studio.draw_at(640, recipe, studio.load_pages(f.is_female(), recipe, 640)))
	for k in 3:
		await RenderingServer.frame_post_draw
	var out := vp.get_texture().get_image()
	vp.queue_free()
	out.convert(Image.FORMAT_RGB8)
	var side := mini(cell.x, cell.y)
	out.resize(side, side, Image.INTERPOLATE_LANCZOS)
	var full := Image.create_empty(cell.x, cell.y, false, Image.FORMAT_RGB8)
	full.blit_rect(out, Rect2i(0, 0, side, side), (cell - Vector2i.ONE * side) / 2)
	return full


func _people() -> Array:
	var out := []
	var many := int(_arg("ring", "0"))
	var cast := preload("res://scripts/ui/fight2d/ring_cast.gd")
	var all: Array = cast.everyone()
	var home := GameWorld.new()
	for i in range(int(_arg("de", "0")), mini(many, all.size())):
		var who: Dictionary = all[i]
		if _arg("desenho", "0") != "1":
			cast.ensure(who, home)
			var t0 := Time.get_ticks_msec()
			while HumanPortrait.pack(HumanPortrait.key_of(cast.card(who, home), home)).is_empty() and Time.get_ticks_msec() - t0 < 12000:
				await process_frame
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([int(_arg("semente", "1")), i, "ring_girl"])
		var g := Rig2D.ring_girl(rng, home, who)
		g.shorts = Color("#1D1F25")
		g.shirt = g.shorts
		out.append([who.nome, g, cast.card(who, home), home])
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
			out.append(["%s %s %d cm %.0f kg cabelo %d" % [div, f.display_name(), f.height_cm, r.face.weight_kg, int(r.face.style)], r, f, w])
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
	if _arg("luz", "") == "foto":
		# A luz do retrato: painel grande de frente, um pouco acima. Serve para comparar a forma e a cor com ele.
		cam.environment.ambient_light_energy = 0.74
		cam.environment.ambient_light_color = Color.WHITE
		var lamp := 0
		for light in view.find_children("*", "DirectionalLight3D", true, false):
			light.light_color = Color.WHITE
			light.light_energy = [1.05, 0.30, 0.30][mini(lamp, 2)]
			if lamp == 0:
				light.look_at_from_position(Vector3(0.9, 1.9, 4.0), Vector3.ZERO)
			lamp += 1
	await process_frame
	if _arg("cru", "") == "1":
		view.debug_draw = Viewport.DEBUG_DRAW_UNSHADED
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
		if _arg("calma", "") == "1":
			body.mood(0.0, 0.0, 0.0, 0.0, 0.0, 0.0)
		turn.scale = Vector3.ONE * tall
		var eye: Vector3 = body.at(Body3D.B_HEAD, body.rest_pos[Human3D.B_EYE]) * tall
		print(people[row][0])
		if _arg("olhar", "0") == "1":
			for s in 2:
				print("olho ", s, " ", (body.skel.get_bone_pose_rotation(Human3D.B_EYE + s).get_euler() * 57.2958).snappedf(0.1), " junta ", body.rest_pos[Human3D.B_EYE + s], " cabeca ", (body.block(Body3D.B_HEAD).basis.get_euler() * 57.2958).snappedf(0.1))
		for col in views.size():
			var name := views[col]
			if name == "retrato":
				if people[row].size() > 2:
					sheet.blit_rect(await _portrait(people[row][2], people[row][3], cell), Rect2i(Vector2i.ZERO, cell), Vector2i(col * cell.x, row * cell.y))
				continue
			turn.rotation_degrees.y = float(ANGLES[name]) - 90.0
			var close := name in ["rosto", "rosto3", "perfil"]
			var target := Vector3(0.0, 3.42, 0.0)
			var high := 7.9
			if close:
				# O corpo em pé cai um pouco para o lado: a lente segue o rosto.
				target = turn.global_transform * body.at(Body3D.B_HEAD, body.rest_pos[Human3D.B_EYE].lerp(body.rest_pos[Human3D.B_EYE + 1], 0.5)) + Vector3(0, -0.10, 0)
				high = 1.45
			elif name in ["busto", "dorso", "ombro"]:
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
