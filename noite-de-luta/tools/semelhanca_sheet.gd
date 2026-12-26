extends SceneTree
## Foto de referência ao lado da cabeça 3D (frente, três quartos e perfil), para julgar a semelhança.
## As fotos ficam fora do projeto.
## xvfb-run -a -s "-screen 0 2000x2600x24" godot --path . --resolution 1600x1600 \
##   --script res://tools/semelhanca_sheet.gd -- --fotos=PASTA --out=/tmp/s.png --nomes=alex-pereira,... [--cell=260] [--por=2] [--sem_medida] [--corpo]
const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")


func _initialize() -> void:
	var out := "/tmp/s.png"
	var names := PackedStringArray()
	var cell := 260
	var per := 2
	var photos := ""
	var body := "--corpo" in OS.get_cmdline_user_args()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		elif a.begins_with("--nomes="): names = a.substr(8).split(",")
		elif a.begins_with("--cell="): cell = int(a.substr(7))
		elif a.begins_with("--por="): per = int(a.substr(6))
		elif a.begins_with("--fotos="): photos = a.substr(8)
	if "--sem_medida" in OS.get_cmdline_user_args():
		HumanScan._faces = {"id": {}}
		HumanScan._skins = {"id": {}}
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	RealWorld.pending = true
	var w := WorldGenerator.generate(2027)
	var by_slug := {}
	for f: Fighter in w.fighters.values():
		if RealPhotos.eligible(f, w):
			by_slug[RealPhotos.slug(f.first, f.last)] = f
	if "--fina" in OS.get_cmdline_user_args():
		# Como no celular: a foto entra pelo caminho do jogo e a pele fina sai dela.
		for key: String in names:
			var file := photos.path_join(key + ".png")
			if by_slug.has(key) and FileAccess.file_exists(file):
				RealPhotos.save_for(by_slug[key].first, by_slug[key].last, Image.load_from_file(file))
				var t := Time.get_ticks_msec()
				print(key, " pele fina ", HumanPhoto.make(key) != null, " em ", Time.get_ticks_msec() - t, "ms.")
	var n := 0
	var angles := [0.0, 0.7, 1.45] if not body else [0.0, 0.7]
	var step := (angles.size() + 1) * cell + 6
	for key: String in names:
		var f: Fighter = by_slug.get(key)
		if f == null:
			print("sem atleta ", key)
			continue
		var at := Vector2(n % per * step, n / per * (cell + 4))
		n += 1
		var file := photos.path_join(key + ("_corpo.png" if body else ".png"))
		if FileAccess.file_exists(file):
			var img := Image.load_from_file(file)
			var bg := Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
			bg.fill(Color("#5A5E66"))
			img.convert(Image.FORMAT_RGBA8)
			bg.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i.ZERO)
			var pic := TextureRect.new()
			pic.texture = ImageTexture.create_from_image(bg)
			pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if not body else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			pic.position = at
			pic.size = Vector2.ONE * cell
			pic.clip_contents = true
			root.add_child(pic)
		var t0 := Time.get_ticks_msec()
		for i in angles.size():
			_view(w, f, at + Vector2((i + 1) * cell, 0), cell, angles[i], not body)
		print(key, " ", (Time.get_ticks_msec() - t0) / angles.size(), " ms")
	for i in 5:
		await process_frame
	root.get_texture().get_image().get_region(Rect2i(0, 0, mini(per, n) * step, ceili(float(n) / per) * (cell + 4))).save_png(out)
	quit()


func _view(w: GameWorld, f: Fighter, at: Vector2, cell: int, angle: float, close: bool) -> void:
	var box := SubViewportContainer.new()
	box.stretch = true
	box.position = at
	box.size = Vector2(cell, cell)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	box.add_child(vp)
	root.add_child(box)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#5A5E66")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#CEDBEB")
	env.ambient_light_energy = 0.48
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var cam := Camera3D.new()
	cam.environment = env
	vp.add_child(cam)
	# Luz do retrato oficial: uma larga de frente e duas de contorno.
	for l: Array in [[Vector3(3, 2.4, 0.9), 1.15], [Vector3(-1.2, 1.2, 3), 0.6], [Vector3(-1.2, 1.2, -3), 0.6]]:
		var light := DirectionalLight3D.new()
		vp.add_child(light)
		light.light_energy = l[1]
		light.look_at_from_position(l[0], Vector3.ZERO)
	var model := Studio.build(w, f, vp)
	(func(): _frame(cam, model, angle, close)).call_deferred()


## Mais perto que o estúdio da ficha: só o rosto e o pescoço.
func _frame(cam: Camera3D, model: Node3D, angle: float, close: bool) -> void:
	Studio.frame(cam, model, angle, close)
	if close:
		var eye := Vector3.UP * (float(model.get_meta("eye_height")) - 0.06)
		cam.fov = 7.5
		cam.look_at_from_position(eye + Vector3(cos(angle), 0, sin(angle)) * 8.6, eye)
