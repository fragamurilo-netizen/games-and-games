extends SceneTree
## Atletas do Mundo real lado a lado: retrato, boneco 2D da luta, corpo da ficha e modelo 3D (rosto e corpo).
## Serve para conferir a semelhança com fotos de referência, que ficam fora do projeto.
## xvfb-run -a -s "-screen 0 2600x2600x24" godot --path . --resolution 1500x2000 \
##   --script res://tools/atletas_reais_sheet.gd -- --out=/tmp/atletas.png [--nomes=alex-pereira,...] [--cell=240] [--fotos=PASTA] [--sem3d]
## Com --fotos, a primeira coluna mostra PASTA/<slug>.png.
const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")

class Cell extends Control:
	var rig: Rig2D
	var at := Vector2.ZERO
	var k := 1.0
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#6E7178"))
		rig.draw(self, at.x, at.y, k)


func _model(w: GameWorld, f: Fighter, cell: int, angle: float, close: bool) -> SubViewportContainer:
	var box := SubViewportContainer.new()
	box.stretch = true
	box.size = Vector2(cell, cell)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.size = Vector2i(cell, cell)
	box.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#5A5E66")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#CEDBEB")
	env.ambient_light_energy = 0.48
	var cam := Camera3D.new()
	cam.environment = env
	vp.add_child(cam)
	for side in [1, -1]:
		var light := DirectionalLight3D.new()
		vp.add_child(light)
		light.light_energy = 1.22 if side == 1 else 0.75
		light.look_at_from_position(Vector3(2, 2, 1) if side == 1 else Vector3(-2, 1, -1), Vector3.ZERO)
	var model := Studio.build(w, f, vp)
	(func(): Studio.frame(cam, model, angle, close)).call_deferred()
	return box


func _initialize() -> void:
	var out := "/tmp/atletas.png"
	var names := PackedStringArray(["alex-pereira", "islam-makhachev", "charles-oliveira", "ilia-topuria", "tom-aspinall", "ciryl-gane"])
	var cell := 240
	var photos := ""
	var flat := "--sem3d" in OS.get_cmdline_user_args()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--nomes="):
			names = a.substr(8).split(",")
		elif a.begins_with("--cell="):
			cell = int(a.substr(7))
		elif a.begins_with("--fotos="):
			photos = a.substr(8)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	RealWorld.pending = true
	var w := WorldGenerator.generate(2027)
	var by_slug := {}
	for f: Fighter in w.fighters.values():
		if RealPhotos.eligible(f, w):
			by_slug[RealPhotos.slug(f.first, f.last)] = f
	var sheet := Control.new()
	root.add_child(sheet)
	var row := 0
	var cols := 0
	for key: String in names:
		var f: Fighter = by_slug.get(key)
		if f == null:
			print("sem atleta ", key)
			continue
		var items: Array[Control] = []
		if photos != "" and FileAccess.file_exists(photos.path_join(key + ".png")):
			var pic := TextureRect.new()
			pic.texture = ImageTexture.create_from_image(Image.load_from_file(photos.path_join(key + ".png")))
			pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			pic.size = Vector2.ONE * cell
			items.append(pic)
		var pv := PortraitView.new()
		pv.stage = false
		pv.size = Vector2(220, 220)
		pv.scale = Vector2.ONE * (float(cell) / 220.0)
		pv.set_face(f.face_seed, f.eth, w.age_of(f), RealPhotos.portrait_look(f, w))
		items.append(pv)
		var c := Cell.new()
		c.rig = Rig2D.from_fighter(w, f, 1.0)
		c.clip_contents = true
		c.size = Vector2(cell, cell)
		c.k = cell * 0.118
		c.at = Vector2(cell * 0.46, cell * 0.96)
		items.append(c)
		var bv := BodyView.new()
		bv.size = Vector2(cell, cell)
		bv.ref_cm = f.height_cm + 6
		bv.set_fighter(w, f)
		items.append(bv)
		if not flat:
			items.append(_model(w, f, cell, 0.0, true))
			items.append(_model(w, f, cell, 0.75, true))
			items.append(_model(w, f, cell, 0.0, false))
		for i in items.size():
			items[i].position = Vector2(i * (cell + 4), row * (cell + 24))
			sheet.add_child(items[i])
		cols = maxi(cols, items.size())
		var l := Label.new()
		l.text = "%s  %d cm  %.0f kg" % [f.display_name(), f.height_cm, f.natural_kg]
		l.position = Vector2(4, row * (cell + 24) + cell)
		l.add_theme_font_size_override("font_size", 15)
		l.add_theme_color_override(&"font_color", Color.WHITE)
		sheet.add_child(l)
		row += 1
	for i in 5:
		await process_frame
	var img := root.get_texture().get_image()
	img.get_region(Rect2i(0, 0, mini(img.get_width(), cols * (cell + 4)), mini(img.get_height(), row * (cell + 24)))).save_png(out)
	print("ok ", out)
	quit()
