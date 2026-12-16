extends SceneTree
## Corpo escaneado (3.29), sem rede: a foto de corpo inteiro sem fundo de cada atleta
## (`espn_stance.png` numa pasta por atleta) → `BodyScan` → folha
## Foto | Corpo antes | Corpo escaneado | Atlas. Imprime as peças que valeram e a pele de cada uma.
## xvfb-run -a -s "-screen 0 2400x3400x24" godot --audio-driver Dummy --path . --resolution 2200x3300 \
##   --script res://tools/body_scan_probe.gd -- --fotos=/tmp/fotos --out=/tmp/corpo.png [--so=slug1,slug2]

func _initialize() -> void:
	var folder := "/tmp/fotos"
	var out := "/tmp/corpo.png"
	var only: PackedStringArray = []
	var h := 520
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fotos="):
			folder = a.substr(8)
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--so="):
			only = a.substr(5).split(",")
		elif a.begins_with("--alto="):
			h = int(a.substr(7))
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	RealWorld.pending = true
	var w := Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	var by_slug := {}
	for f: Fighter in w.fighters.values():
		if RealWorld.is_real_fighter(f):
			by_slug[RealPhotos.slug(f.first, f.last)] = f
	var bg := ColorRect.new()
	bg.color = Color("#1A1B20")
	bg.size = Vector2(8000, 8000)
	root.add_child(bg)
	var colw := int(h * 0.46)
	var x := 6
	var y := 30
	var per_row := 4
	var n := 0
	var dirs := DirAccess.get_directories_at(folder)
	dirs.sort()
	for key: String in dirs:
		if not only.is_empty() and key not in only:
			continue
		var f: Fighter = by_slug.get(key)
		var path := folder.path_join(key).path_join("espn_stance.png")
		if f == null or not FileAccess.file_exists(path):
			print("sem atleta ou foto: ", key)
			continue
		var photo := Image.load_from_file(path)
		var look := RealPhotos.model_look(f, w)
		var feats := FaceGen.features(int(look.get("semente", f.face_seed)), int(look.get("base_visual", f.eth)), w.age_of(f), look)
		var target := PortraitView.exposed_skin(feats["skin"])
		var t0 := Time.get_ticks_msec()
		var info := BodyScan.analyze(photo)
		var got := BodyScan.build(photo, info)
		var ms := Time.get_ticks_msec() - t0
		var after := look.duplicate()
		var bits := int(got.get("bits", 0))
		if got.get("atlas") != null:
			var tag := FaceScan.store(key + "~corpo", got.atlas)
			after["scanb"] = "%s:%d" % [tag, bits]
			(got.atlas as Image).save_png("/tmp/atlas_%s.png" % key)
		print("%s: peças %s, pele %s, na frente %s, soltos %s, %d ms" % [key, _names(bits), str(info.get("cobertura", {})), str(info.get("frente", "-")), str(info.get("soltos", {})), ms])
		print("   virilha %s pernas %s %s; clavícula %.0f ombro %.0f cós %.0f de %d linhas; alvo %s; %s" % [str(info.get("virilha", "")), str(info.get("perna-1", "")), str(info.get("perna1", "")), float(info.get("clavicula", 0)), float(info.get("ombro", 0)), float(info.get("cos", 0)), int(info.get("h", 0)), target.to_html(false), str(got.get("tom", ""))])
		_debug(photo, info, "/tmp/corpo_dbg_%s.png" % key)
		var cx := x + (n % per_row) * (colw * 3 + 30)
		var cy := y + int(n / per_row) * (h + 40)
		var pic := TextureRect.new()
		var shown := photo.duplicate() as Image
		shown.resize(int(shown.get_width() * float(h) / shown.get_height()), h, Image.INTERPOLATE_BILINEAR)
		pic.texture = ImageTexture.create_from_image(shown)
		pic.position = Vector2(cx, cy)
		pic.size = Vector2(colw, h)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		root.add_child(pic)
		for k in 2:
			var v := BodyView.new()
			v.set_fighter(w, f)
			v.look = look if k == 0 else after
			v.position = Vector2(cx + (k + 1) * (colw + 4), cy)
			v.size = Vector2(colw, h)
			root.add_child(v)
		var l := Label.new()
		l.text = "%s  ·  %s" % [f.short_name(), _names(bits)]
		l.position = Vector2(cx, cy + h + 2)
		l.add_theme_font_size_override(&"font_size", 13)
		root.add_child(l)
		n += 1
	var head := Label.new()
	head.text = "Foto  ·  Corpo antes  ·  Corpo escaneado (3.29)"
	head.position = Vector2(8, 6)
	head.add_theme_font_size_override(&"font_size", 15)
	root.add_child(head)
	for i in 40:
		BodyView.drain()
		await process_frame
	root.get_texture().get_image().save_png(out)
	quit()


static func _names(bits: int) -> String:
	var out: PackedStringArray = []
	for part: String in BodyScan.BITS:
		if bits & int(BodyScan.BITS[part]):
			out.append(part)
	return ", ".join(out) if not out.is_empty() else "nada"


## A foto com o que a análise achou: clavícula, ombro e cós (linhas) e as bordas de cada peça.
static func _debug(photo: Image, info: Dictionary, path: String) -> void:
	if info.is_empty():
		return
	var img := photo.duplicate() as Image
	img.convert(Image.FORMAT_RGBA8)
	var kx := float(img.get_width()) / int(info.w)
	var ky := float(img.get_height()) / int(info.h)
	var dot := func(p: Vector2, c: Color) -> void:
		var q := Vector2i(p * Vector2(kx, ky))
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				var r := q + Vector2i(dx, dy)
				if r.x >= 0 and r.y >= 0 and r.x < img.get_width() and r.y < img.get_height():
					img.set_pixelv(r, c)
	for k: String in ["clavicula", "ombro", "cos"]:
		var y := float(info.get(k, -1))
		if y < 0:
			continue
		for x in int(info.w):
			if x % 2 == 0:
				dot.call(Vector2(x, y), Color.YELLOW if k == "cos" else Color.CYAN)
	for part: String in info.partes:
		for j in 40:
			var t := j / 39.0
			for xx: float in [-1.0, 0.0, 1.0]:
				dot.call(BodyScan._map_point(info, part, xx, t), Color.RED if xx != 0.0 else Color.GREEN)
	img.save_png(path)
