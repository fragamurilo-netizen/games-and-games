extends "res://tools/morphology_sheet.gd"
## godot --resolution 1560x880 --script res://tools/athlete_silhouettes.gd -- /caminho/Silhuetas.png
## As oito fichas da régua em cinza da morphology_sheet com altura e luz
## comuns às duas fileiras. Passe --perfil para inspecionar a profundidade.

func _run() -> void:
	var opts := OS.get_cmdline_user_args()
	if opts.is_empty():
		printerr("Indique o arquivo PNG de saída.")
		quit(1)
		return
	OS.low_processor_usage_mode = false
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.msaa_3d = Viewport.MSAA_2X
	AppSettings.fight_quality = 2
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.position = Vector3(0., 3.59, 16.)
	cam.size = 9.21
	root.add_child(cam)
	cam.current = true
	cam.environment = Environment.new()
	cam.environment.background_mode = Environment.BG_COLOR
	cam.environment.background_color = Color("#263345")
	cam.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	cam.environment.ambient_light_color = Color("#dbe1e8")
	cam.environment.ambient_light_energy = .37
	for source: Array in [[Vector3(-37,37,0),1.48], [Vector3(-15,-148,0),1.35], [Vector3(-12,-34,0),.34]]:
		var lamp := DirectionalLight3D.new()
		lamp.rotation_degrees = source[0]
		lamp.light_energy = source[1]
		root.add_child(lamp)
	await process_frame
	world.rng.seed = 1031
	var result: Image
	for line in 2:
		print("Montando fileira ", line + 1)
		var row := Node3D.new()
		root.add_child(row)
		var gap := cam.size * float(root.size.x) / float(root.size.y) / 4.
		for slot in 4:
			var fighter := sample_fighter(world, line*4, slot)
			var r := sample_rig(world, fighter, true, slot)
			var holder := Node3D.new()
			row.add_child(holder)
			holder.position.x = gap * (slot - 1.5)
			holder.rotation_degrees.y = 0. if "--perfil" in opts else -90.
			holder.scale = Vector3.ONE * r.height_k
			r.height_k = 1.
			var body := Human3D.make(r, holder)
			Studio._stand(body, r)
			_clay(holder)
			# O rosto usa material padrão. Igualar sua cor à da pele na GL.
			for part: MeshInstance3D in holder.find_children("*", "MeshInstance3D", true, false):
				if part.material_override is StandardMaterial3D:
					part.material_override.albedo_color = Color(.47,.47,.47)
			_caption(row, slot, fighter)
		for tick in 3:
			await process_frame
		var frame := root.get_texture().get_image()
		if line == 0:
			result = Image.create(frame.get_width(), 2 * frame.get_height(), false, frame.get_format())
		result.blit_rect(frame, Rect2i(Vector2i.ZERO,frame.get_size()), Vector2i(0,line*frame.get_height()))
		row.free()
	var error := result.save_png(opts[0])
	print("Silhuetas 3D · ", opts[0], " · ", error_string(error))
	quit(int(error != OK))


func _caption(row: Node, slot: int, f: Fighter) -> void:
	var u := float(root.size.y) / 880.
	var span := root.size.x / 4.
	var label := Label.new()
	label.text = "%s   ·   %d cm   ·   %d kg" % [f.division, f.height_cm, f.natural_kg]
	label.add_theme_font_override("font",preload("res://assets/fonts/Barlow-SemiBold.ttf"))
	label.add_theme_font_size_override("font_size",roundi(22*u))
	label.add_theme_color_override("font_color",Color("#edf0f6"))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size = Vector2(span,74.*u)
	label.position = Vector2(span * slot, root.size.y - label.size.y)
	row.add_child(label)
