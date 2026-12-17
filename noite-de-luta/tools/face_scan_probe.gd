extends SceneTree
## Rosto escaneado (3.27), de ponta a ponta e sem rede: fotos de uma pasta por atleta →
## medidas (PhotoModel) → referência do jogo e pele escaneada (FaceScan) → folha
## Foto | Retrato gravado (3.25) | Só o formato novo | Rosto escaneado | Pele (textura).
## xvfb-run -a -s "-screen 0 2400x2600x24" godot --audio-driver Dummy --path . --resolution 2200x2400 \
##   --script res://tools/face_scan_probe.gd -- --fotos=/tmp/fotos --out=/tmp/escaneado.png
## --so=slug1,slug2 limita os atletas. --cell=300 muda o lado de cada quadro. --pele=PASTA grava as texturas.

func _photo_cell(img: Image, m: Dictionary, side: int) -> Image:
	var out := img.duplicate() as Image
	out.convert(Image.FORMAT_RGBA8)
	var bg := Image.create(out.get_width(), out.get_height(), false, Image.FORMAT_RGBA8)
	bg.fill(Color("#2a2c33"))
	bg.blend_rect(out, Rect2i(Vector2i.ZERO, out.get_size()), Vector2i.ZERO)
	var r: Rect2 = m.rect
	var half := r.size.x * 0.95
	var c := r.get_center() + Vector2(0, r.size.y * 0.05)
	var crop := Rect2i(Rect2(c - Vector2(half, half), Vector2(half, half) * 2.0)).intersection(Rect2i(Vector2i.ZERO, bg.get_size()))
	bg = bg.get_region(crop)
	bg.resize(side, side, Image.INTERPOLATE_LANCZOS)
	return bg


func _initialize() -> void:
	var folder := "/tmp/fotos"
	var out := "/tmp/escaneado.png"
	var skin_dir := ""
	var cell := 300
	var only: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fotos="):
			folder = a.substr(8)
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--cell="):
			cell = int(a.substr(7))
		elif a.begins_with("--so="):
			only = a.substr(5).split(",")
		elif a.begins_with("--pele="):
			skin_dir = a.substr(7)
			FaceScan.debug_dir = skin_dir
			DirAccess.make_dir_recursive_absolute(skin_dir)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	if not PhotoModel.ready():
		push_error("PhotoModel sem dados")
		quit(1)
		return
	RealWorld.pending = true
	var w := Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	var by_slug := {}
	for f: Fighter in w.fighters.values():
		if RealWorld.is_real_fighter(f):
			by_slug[RealPhotos.slug(f.first, f.last)] = f
	var sh := Control.new()
	sh.size = Vector2(8000, 8000)
	root.add_child(sh)
	var labels := []
	var row := 0
	var dirs := DirAccess.get_directories_at(folder)
	dirs.sort()
	for key: String in dirs:
		if not only.is_empty() and key not in only:
			continue
		var f: Fighter = by_slug.get(key)
		if f == null:
			print("sem atleta no Mundo real: ", key)
			continue
		var measures: Array = []
		var best_img: Image = null
		var best := {}
		var files := DirAccess.get_files_at(folder.path_join(key))
		files.sort()
		for file: String in files:
			if file.get_extension().to_lower() not in ["jpg", "jpeg", "png", "webp"] or file.contains("stance"):
				continue
			var img := Image.load_from_file(folder.path_join(key).path_join(file))
			if img == null:
				continue
			var m := PhotoModel.measure(img)
			if m.is_empty():
				continue
			measures.append(m)
			if best.is_empty() or FaceScan.photo_score(m) > FaceScan.photo_score(best):
				best = m
				best_img = img
		if best.is_empty():
			print("sem rosto: ", key)
			continue
		var age := w.age_of(f)
		var before := RealPhotos.portrait_look(f, w).duplicate()
		var t0 := Time.get_ticks_msec()
		var result := PhotoModel.model_for(f, measures, w)
		if result.is_empty():
			print("sem modelo: ", key)
			continue
		var model: Dictionary = result.model
		var shaped := PhotoModel.look_with(f, w, model)
		var pk: Dictionary = result.fit.get("cabelo", {}).get("pick", {})
		print("  pele: visual %s, foto %s" % [str(shaped.get("sk", "-")), str(pk.get("sk", "-"))])
		if pk.has("sk") and not f.is_female() or pk.has("sk"):
			var rg: Array = FaceGen.ETH_SKIN_RANGE[clampi(f.eth, 0, FaceGen.ETH_SKIN_RANGE.size() - 1)]
			shaped["sk"] = snappedf(clampf(lerpf(float(shaped.get("sk", pk.sk)), float(pk.sk), 0.7), float(rg[0]) - 1.5, float(rg[1]) + 1.5), 0.1)
		var t1 := Time.get_ticks_msec()
		var beard := 0.0
		if result.combined.has("camadas"):
			beard = clampf(PhotoLayers._beard_amount(result.combined.camadas.barba).x * 1.6, 0.0, 1.0) if result.combined.camadas.has("barba") else 0.0
		var got: Dictionary = await FaceScan.scan(root, f.face_seed, f.eth, age, shaped, best_img, best.points, 0.0 if f.is_female() else beard)
		var t2 := Time.get_ticks_msec()
		if got.is_empty():
			print("sem pele: ", key)
			continue
		var skin: Image = got.pele
		if not got.geo.is_empty():
			shaped["geo"] = got.geo
		print("  %s: barba %.2f, diferença %.3f → %.3f, geo %s" % [key, beard, got.antes, got.depois, JSON.stringify(got.geo)])
		var t3 := Time.get_ticks_msec()
		var tag := FaceScan.store(key, skin)
		if skin_dir != "":
			DirAccess.make_dir_recursive_absolute(skin_dir)
			skin.save_png(skin_dir.path_join(key + ".png"))
		var scanned := shaped.duplicate()
		scanned["scan"] = tag
		# 3.28: o cabelo da foto por cima.
		var with_hair := scanned.duplicate()
		var hair_img: Image = got.get("cabelo")
		if hair_img != null:
			with_hair["scanh"] = FaceScan.store(key + "~cabelo", hair_img)
		print("  %s: cabelo da foto %s, couro cabeludo coberto %.2f" % [key, "sim" if hair_img != null else "não", FaceScan.last_hair_cover])
		print("%s: modelo %d ms, escaneamento %d ms" % [key, t1 - t0, t2 - t1])
		var y := 40 + row * (cell + 8)
		var x := 8
		var tex := TextureRect.new()
		tex.texture = ImageTexture.create_from_image(_photo_cell(best_img, best, cell))
		tex.position = Vector2(x, y)
		sh.add_child(tex)
		x += cell + 8
		for look: Dictionary in [before, scanned, with_hair]:
			var pv := PortraitView.new()
			pv.stage = false
			pv.size = Vector2(220, 220)
			pv.scale = Vector2.ONE * (float(cell) / 220.0)
			pv.position = Vector2(x, y)
			pv.set_face(f.face_seed, f.eth, age, look)
			sh.add_child(pv)
			x += cell + 8
		var bgc := ColorRect.new()
		bgc.color = Color("#7a3a8a")
		bgc.position = Vector2(x, y)
		bgc.size = Vector2(cell * 0.8, cell)
		sh.add_child(bgc)
		var st := TextureRect.new()
		st.texture = ImageTexture.create_from_image(hair_img if hair_img != null else skin)
		st.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		st.position = Vector2(x, y)
		st.size = Vector2(cell * 0.8, cell)
		sh.add_child(st)
		labels.append([Vector2(8, y + cell - 30), "%s %s" % [f.first, f.last]])
		row += 1
	var heads := ["Foto", "Retrato antes", "Escaneado (3.27)", "Cabelo da foto (3.28)", "Cabelo recortado"]
	for i in heads.size():
		labels.append([Vector2(8 + i * (cell + 8), 8), heads[i]])
	var grade: ColorRect = load("res://scripts/autoload/portraits.gd").photo_grade(512, Vector2(3 * (cell + 8), 40 + row * (cell + 8)))
	grade.position = Vector2(8 + cell + 8, 0)
	root.add_child(grade)
	for entry: Array in labels:
		var l := Label.new()
		l.text = entry[1]
		l.position = entry[0]
		l.add_theme_font_size_override(&"font_size", 20)
		l.add_theme_color_override(&"font_color", Color.WHITE)
		l.add_theme_color_override(&"font_outline_color", Color.BLACK)
		l.add_theme_constant_override(&"outline_size", 6)
		sh.add_child(l)
	for i in 6:
		await process_frame
	var full := root.get_texture().get_image()
	full = full.get_region(Rect2i(0, 0, mini(full.get_width(), 8 + 5 * (cell + 8)), mini(full.get_height(), 40 + row * (cell + 8))))
	full.save_png(out)
	print("ok ", out)
	quit()
