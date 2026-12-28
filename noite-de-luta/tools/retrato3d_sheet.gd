extends SceneTree
## O retrato que o jogo mostra ao lado da cabeça 3D feita a partir dele (frente, três quartos e perfil).
## Com --tudo faz também a prancha dos gerados (_ger.png). Sem --nomes usa dez atletas gerados e o retrato realista. --antes desliga a leitura do retrato.
## As fotos ficam fora do projeto.
## xvfb-run -a -s "-screen 0 2000x2600x24" godot --path . --resolution 1600x1600 \
##   --script res://tools/retrato3d_sheet.gd -- --fotos=PASTA --out=/tmp/s.png --nomes=alex-pereira,... [--cell=260] [--antes]
const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
const Realistic := preload("res://scripts/generation/studio_portrait.gd")


func _initialize() -> void:
	var out := "/tmp/r.png"
	var names := PackedStringArray()
	var cell := 200
	var photos := ""
	var old := "--antes" in OS.get_cmdline_user_args()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		elif a.begins_with("--nomes="): names = a.substr(8).split(",", false)
		elif a.begins_with("--cell="): cell = int(a.substr(7))
		elif a.begins_with("--fotos="): photos = a.substr(8)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	print("MUNDO inicio ", Time.get_ticks_msec())
	RealWorld.pending = true
	var w := WorldGenerator.generate(2027)
	print("MUNDO fim ", Time.get_ticks_msec())
	if not names.is_empty():
		await _sheet(w, names, cell, photos, old, out)
	if names.is_empty() or "--tudo" in OS.get_cmdline_user_args():
		await _sheet(w, PackedStringArray(), cell, photos, old, out if names.is_empty() else out.get_basename() + "_ger.png")
	quit()


func _sheet(w: GameWorld, names: PackedStringArray, cell: int, photos: String, old: bool, out: String) -> void:
	for c in root.get_children():
		if c is TextureRect or c is SubViewportContainer:
			c.free()
	var by := {}
	var drawn := names.is_empty()
	for f: Fighter in w.fighters.values():
		if drawn:
			if not RealWorld.is_real_fighter(f) and not RealPhotos.eligible(f, w) and names.size() < 10 and f.id % 7 == 3:
				names.append(str(f.id))
				by[str(f.id)] = f
		elif RealPhotos.eligible(f, w):
			by[RealPhotos.slug(f.first, f.last)] = f
	var step := 4 * cell + 6
	var n := 0
	for key: String in names:
		var f: Fighter = by.get(key)
		if f == null:
			print("sem atleta ", key)
			continue
		var at := Vector2(n % 2 * step, n / 2 * (cell + 4))
		n += 1
		var img: Image
		var pts := PackedVector2Array()
		var form := PackedVector3Array()
		if drawn:
			var spec: Dictionary = load("res://scripts/autoload/portraits.gd").spec_of(w, f)
			var job: Dictionary = Realistic.recipe(spec)
			job["ink_mask"] = Realistic.ink_for(job)
			job["mesh"] = Realistic.mesh_of(job)
			var pages: Dictionary = Realistic.load_pages(f.is_female(), job, 640)
			var vp := SubViewport.new()
			vp.size = Vector2i(640, 640)
			vp.transparent_bg = true
			vp.render_target_update_mode = SubViewport.UPDATE_ONCE
			root.add_child(vp)
			vp.add_child(Realistic.draw_at(640, job, pages))
			await RenderingServer.frame_post_draw
			img = vp.get_texture().get_image()
			vp.queue_free()
			var still: Dictionary = job.duplicate()
			still["pose"] = Vector2.ZERO
			form = HumanPortrait.offsets(Realistic.mesh_of(still), Realistic.Bank.canon)
			pts = HumanPortrait.studio_points(job.mesh, Realistic.FRAMING, 640)
		else:
			img = Image.load_from_file(photos.path_join(key + ".png"))
		var t0 := Time.get_ticks_msec()
		if not old:
			var p := HumanPortrait.read(img, pts, f.is_female(), "" if drawn else key, Rig2D.from_fighter(w, f, 1.0).beard_kind <= HairShape.BD_STUBBLE)
			if not form.is_empty():
				p["forma"] = form
			if OS.has_environment("DUMP") and p.has("mapa"):
				(p.mapa as Texture2D).get_image().save_png(OS.get_environment("DUMP").path_join(key + "_mapa.png"))
				(p.pelo as Texture2D).get_image().save_png(OS.get_environment("DUMP").path_join(key + "_pelo.png"))
			HumanPortrait.store(HumanPortrait.key_of(f, w), p)
			var r := Rig2D.from_fighter(w, f, 1.0)
			print(key, " leitura ", Time.get_ticks_msec() - t0, " ms fios ", p.get("fios"), " alto ", p.get("alto"), " hs ", r.face.get("style"), " careca ", r.bald, " bd ", r.face.get("beard"))
		var bg := Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
		bg.fill(Color("#5A5E66"))
		img.convert(Image.FORMAT_RGBA8)
		bg.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i.ZERO)
		# O retrato entra no mesmo tamanho de rosto do 3D.
		var side := int(img.get_width() * 0.70)
		var crop := Rect2i((img.get_width() - side) / 2, 0, side, side)
		bg = bg.get_region(crop)
		var pic := TextureRect.new()
		pic.texture = ImageTexture.create_from_image(bg)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.position = at
		pic.size = Vector2.ONE * cell
		root.add_child(pic)
		for i in 3:
			_view(w, f, at + Vector2((i + 1) * cell, 0), cell, [0.0, 0.7, 1.45][i], true)
	for i in 5:
		await process_frame
	root.get_texture().get_image().get_region(Rect2i(0, 0, 2 * step, ceili(n / 2.0) * (cell + 4))).save_png(out)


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
