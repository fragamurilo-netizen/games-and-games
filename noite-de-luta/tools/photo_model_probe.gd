extends SceneTree
## Modelar pelas fotos (3.16), de ponta a ponta e sem rede: lê fotos de uma pasta por atleta,
## mede no jogo (FaceFinder + FacePoints), resolve os traços (PhotoModel) e monta a folha
## Foto com os pontos | Retrato antes | Retrato pelas fotos | Boneco na 3.14 (só a ficha) | Boneco na 3.16.
## xvfb-run -a -s "-screen 0 2400x2600x24" godot --audio-driver Dummy --path . --resolution 2200x2400 \
##   --script res://tools/photo_model_probe.gd -- --fotos=/tmp/fotos --out=/tmp/modelo_fotos.png
## Cada subpasta de --fotos tem o nome do atleta no jeito do site do UFC (alex-pereira).
## --json=arquivo grava medidas e traços. --cell=260 muda o lado de cada quadro.

class Cell extends Control:
	var rig: Rig2D
	var at := Vector2.ZERO
	var k := 1.0
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#6E7178"))
		rig.draw(self, at.x, at.y, k)


static func _marked(img: Image, m: Dictionary, side: int) -> Image:
	var out := img.duplicate() as Image
	out.convert(Image.FORMAT_RGBA8)
	var r: Rect2 = m.rect
	var dot := maxi(2, roundi(r.size.x / 70.0))
	for p: Vector2 in m.points:
		for y in range(-dot, dot + 1):
			for x in range(-dot, dot + 1):
				var q := Vector2i(p) + Vector2i(x, y)
				if q.x >= 0 and q.y >= 0 and q.x < out.get_width() and q.y < out.get_height():
					out.set_pixelv(q, Color("#3DF5C8"))
	var half := r.size.x * 0.95
	var c := r.get_center() + Vector2(0, r.size.y * 0.05)
	var crop := Rect2i(Rect2(c - Vector2(half, half), Vector2(half, half) * 2.0)).intersection(Rect2i(Vector2i.ZERO, out.get_size()))
	out = out.get_region(crop)
	out.resize(side, side, Image.INTERPOLATE_BILINEAR)
	return out


func _initialize() -> void:
	var folder := "/tmp/fotos"
	var out := "/tmp/modelo_fotos.png"
	var json_out := ""
	var cell := 260
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fotos="):
			folder = a.substr(8)
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--json="):
			json_out = a.substr(7)
		elif a.begins_with("--cell="):
			cell = int(a.substr(7))
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	if not PhotoModel.ready():
		push_error("PhotoModel sem dados (calibracao.json, pontos.bin ou rosto_haar.json)")
		quit(1)
		return
	# "Antes" é o retrato da 3.14: sem os rostos gravados do elenco (modelos_foto.json).
	# Com --antes=gravado, o "antes" é o que o jogo já traz gravado (data/world/modelos_foto.json).
	var with_baked := "--antes=gravado" in OS.get_cmdline_user_args()
	RealPhotos.use_baked(false)
	RealWorld.pending = true
	var w := Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	var by_slug := {}
	for f: Fighter in w.fighters.values():
		if RealWorld.is_real_fighter(f):
			by_slug[RealPhotos.slug(f.first, f.last)] = f
	var sh := Control.new()
	sh.size = Vector2(8000, 8000)
	root.add_child(sh)
	var report := {}
	var labels := []
	var row := 0
	var dirs := DirAccess.get_directories_at(folder)
	dirs.sort()
	for key: String in dirs:
		var f: Fighter = by_slug.get(key)
		if f == null:
			print("sem atleta no Mundo real: ", key)
			continue
		var measures: Array = []
		var best_img: Image = null
		var best := {}
		var t0 := Time.get_ticks_msec()
		var files := DirAccess.get_files_at(folder.path_join(key))
		files.sort()
		for file: String in files:
			if file.get_extension().to_lower() not in ["jpg", "jpeg", "png", "webp"]:
				continue
			var img := Image.load_from_file(folder.path_join(key).path_join(file))
			if img == null:
				continue
			if maxi(img.get_width(), img.get_height()) > 1280:
				var s := 1280.0 / maxi(img.get_width(), img.get_height())
				img.resize(roundi(img.get_width() * s), roundi(img.get_height() * s), Image.INTERPOLATE_BILINEAR)
			var t := Time.get_ticks_msec()
			var m := PhotoModel.measure(img)
			print("  %s %s: %s em %d ms" % [key, file, ("qualidade %.2f, giro %.2f" % [m.quality, m.turn]) if not m.is_empty() else "sem rosto", Time.get_ticks_msec() - t])
			if m.is_empty():
				continue
			m["file"] = file
			measures.append(m)
			if best.is_empty() or float(m.quality) > float(best.quality):
				best = m
				best_img = img
		var result := PhotoModel.model_for(f, measures, w)
		if result.is_empty():
			print("sem modelo: ", key)
			continue
		var model: Dictionary = result.model
		print("%s: %d fotos, custo %.1f → %.1f, %s (%d ms)" % [key, int(result.combined.count), float(result.fit.start), float(result.fit.cost), JSON.stringify(model), Time.get_ticks_msec() - t0])
		var age := w.age_of(f)
		if with_baked:
			RealPhotos.use_baked(true)
		var before := RealPhotos.portrait_look(f, w).duplicate() if with_baked else PhotoModel.base_look(f, w)
		RealPhotos.use_baked(false)
		var after := PhotoModel.look_with(f, w, model)
		report[key] = {"model": model, "start": result.fit.start, "cost": result.fit.cost, "ratios": result.combined.ratios,
			"before": PhotoModel.predict(f.face_seed, f.eth, age, before), "after": PhotoModel.predict(f.face_seed, f.eth, age, after),
			"targets": {}}
		var goal := PhotoModel.targets(result.combined)
		for name: String in goal:
			report[key].targets[name] = [goal[name].x, goal[name].y]
		var y := 40 + row * (cell + 8)
		var x := 8
		# Foto com os pontos que o jogo achou.
		var tex := TextureRect.new()
		tex.texture = ImageTexture.create_from_image(_marked(best_img, best, cell))
		tex.position = Vector2(x, y)
		tex.size = Vector2(cell, cell)
		sh.add_child(tex)
		x += cell + 8
		for look: Dictionary in [before, after]:
			var pv := PortraitView.new()
			pv.stage = false
			pv.size = Vector2(220, 220)
			pv.scale = Vector2.ONE * (float(cell) / 220.0)
			pv.position = Vector2(x, y)
			pv.set_face(f.face_seed, f.eth, age, look)
			sh.add_child(pv)
			x += cell + 8
		# Boneco: como era na 3.14 (só a ficha, sem o retrato) e na 3.16 (retrato + fotos).
		var old_f := Fighter.from_dict(f.to_dict().duplicate(true))
		old_f.vida.erase("real")
		for k in 2:
			var who: Fighter = f
			if k == 0 and with_baked:
				RealPhotos.use_baked(true)
			elif k == 0:
				who = old_f
			else:
				RealPhotos.use_baked(false)
				PhotoModel.store(key, model)
			var r := Rig2D.from_fighter(w, who, 1.0)
			for p in ["head", "torso", "na_s", "fa_s", "na_e", "fa_e"]:
				r.pose[p] = 0.0
			var j := r.joints(0.0, 0.0, 1.0)
			var head: Vector2 = j.head
			var c := Cell.new()
			c.rig = r
			c.clip_contents = true
			c.position = Vector2(x, y)
			c.size = Vector2(cell, cell)
			c.k = cell * 0.62
			c.at = Vector2(cell * 0.5, cell * 0.36) - head * c.k
			sh.add_child(c)
			x += cell + 8
		PhotoModel.store(key, {})
		labels.append([Vector2(8, y + cell - 30), "%s %s · %d fotos" % [f.first, f.last, int(result.combined.count)]])
		row += 1
	var heads := ["Foto e pontos achados", "Retrato antes", "Retrato pelas fotos", "Boneco na 3.14", "Boneco na 3.16"]
	if with_baked:
		heads = ["Foto e pontos achados", "Retrato na 3.16", "Retrato agora", "Boneco na 3.16", "Boneco agora"]
	for i in heads.size():
		labels.append([Vector2(8 + i * (cell + 8), 8), heads[i]])
	root.add_child(load("res://scripts/autoload/portraits.gd").photo_grade(512, Vector2(8 + 3 * (cell + 8), 40 + row * (cell + 8))))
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
	if json_out != "":
		var fh := FileAccess.open(json_out, FileAccess.WRITE)
		fh.store_string(JSON.stringify(report, " "))
		fh.close()
	print("ok ", out)
	quit()
