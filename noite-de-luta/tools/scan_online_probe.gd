extends SceneTree
## Escanear atleta pelas fotos (3.27) de ponta a ponta, com a internet de verdade e o mesmo
## caminho da tela Fotos online: busca (ESPN, Sherdog e a fonte oficial), mede, escaneia o rosto,
## acha as tatuagens da foto de corpo inteiro e busca a ficha. Monta a folha
## Foto | Retrato antes | Retrato escaneado | Corpo antes | Corpo escaneado.
## xvfb-run -a -s "-screen 0 2400x3400x24" godot --audio-driver Dummy --path . --resolution 2200x3300 \
##   --script res://tools/scan_online_probe.gd -- --nomes="Khamzat Chimaev,Phil De Fries" --out=/tmp/scan.png
const Catalog := preload("res://scripts/generation/real_photo_gallery.gd")
const Job := preload("res://scripts/generation/real_photo_request.gd")
const Study := preload("res://scripts/generation/photo_reference.gd")


func _initialize() -> void:
	var names := PackedStringArray(["Khamzat Chimaev"])
	var out := "/tmp/scan_online.png"
	var cell := 280
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--nomes="):
			names = a.substr(8).split(",")
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--cell="):
			cell = int(a.substr(7))
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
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
	var failures := 0
	for full_name: String in names:
		var key := RealPhotos.slug(full_name.strip_edges(), "")
		var f: Fighter = by_slug.get(key)
		if f == null:
			print("fora do mundo: ", full_name)
			continue
		var t0 := Time.get_ticks_msec()
		var client := Job.new()
		root.add_child(client)
		await process_frame
		var items := []
		var sources := ["espn", "sherdog"]
		var official := RealPhotos.official_source(key)
		if official != "":
			sources.push_front(official)
		for source: String in sources:
			client.offline = false
			var rows: Array = await client.search(source, f.first, f.last, "")
			for r: Dictionary in rows:
				if r.kind in ["portrait", "body", "archive"]:
					items.append(r)
		var measures := []
		var bodies := []
		var inks := []
		var best_img: Image = null
		var best := {}
		var stance: Image = null
		var stances: Array[Image] = []
		var shown: Image = null
		var shown_m := {}
		for it: Dictionary in items:
			client.offline = false
			var img: Image = await client.photo(it.url)
			if img == null:
				continue
			var m := PhotoModel.measure(img)
			if not m.is_empty():
				m["item"] = it
			if it.kind == "body":
				var study := Study.new(img, true)
				if study.assess().valid:
					bodies.append(study)
				var ink := InkScan.ink_from(img, f.face_seed, w.age_of(f), f.is_female())
				if not ink.is_empty():
					inks.append(ink)
				if stance == null:
					stance = img
				stances.append(img)
			elif not m.is_empty():
				m["degraus"] = FaceScan.blockiness(img, m.rect)
				print("  %s/%s: virado %.2f, degraus %.2f, nota %.2f" % [it.source, it.kind, m.turn, m.degraus, FaceScan.photo_score(m)])
				if shown == null:
					shown = img
					shown_m = m
				if FaceScan.photo_score(m) > 0.0 and (best_img == null or FaceScan.photo_score(m) > FaceScan.photo_score(best)):
					best_img = img
					best = m
			if not m.is_empty():
				measures.append(m)
		var data: Dictionary = await client.info(f.first, f.last)
		client.queue_free()
		print("%s: %d fotos achadas (%s), %d com rosto, %d de corpo, %d com tatuagem; ficha %s" % [full_name, items.size(),
			",".join(items.map(func(x: Dictionary) -> String: return "%s/%s" % [x.source, x.kind])), measures.size(), bodies.size(), inks.size(), JSON.stringify(data)])
		if shown == null:
			print("  sem rosto")
			failures += 1
			continue
		var result := PhotoModel.model_for(f, measures, w, best)
		if result.is_empty():
			failures += 1
			continue
		var model: Dictionary = result.model
		for m: Dictionary in measures:
			if m.has("camadas"):
				var pk := PhotoLayers.pick(m.camadas, f.is_female(), PhotoModel.base_look(f, w))
				print("  camadas %s/%s q%.2f: %s" % [m.item.source, m.item.kind, m.quality, pk.get("nivel", "")])
		print("  modelo hs %s bd %s" % [model.get("hs"), model.get("bd")])
		if not bodies.is_empty():
			var physique: Dictionary = Study.combine(bodies, f, 0.75, w).changes
			for k: String in physique:
				if k.begins_with("an_"):
					model[k] = physique[k]
		if not inks.is_empty():
			var most: Dictionary = inks[0]
			for ink: Dictionary in inks:
				if ink.size() > most.size():
					most = ink
			model["ink"] = InkScan.merged(PhotoModel.base_look(f, w).get("ink", {}), most)
		# 3.29: o corpo da foto de corpo inteiro (tronco, braços e pernas que a pose mostra).
		# Como a tela: cada foto de corpo inteiro tenta, fica a que mostrou mais peças.
		var body := {}
		for img: Image in stances:
			var got_body := BodyScan.build(img)
			if got_body.get("atlas") != null and (body.is_empty() or BodyScan.count_parts(int(got_body.bits)) > BodyScan.count_parts(int(body.bits))):
				body = got_body
		if not body.is_empty():
			model["scanb"] = "%s:%d" % [FaceScan.store(key + "~corpo", body.atlas), int(body.bits)]
			print("  corpo da foto: %d peças (%s)" % [BodyScan.count_parts(int(body.bits)), body.get("tom", "")])
		elif not stances.is_empty():
			FaceScan.erase(key + "~corpo")
			print("  corpo da foto: a pose não deixa (%d fotos)" % stances.size())
		model = PhotoModel.for_fighter(f, model)
		var age := w.age_of(f)
		var before := PhotoModel.base_look(f, w)
		var before_f := Fighter.from_dict(f.to_dict().duplicate(true))
		var shaped := PhotoModel.look_with(f, w, model)
		var beard := 0.0
		if result.combined.has("camadas") and (result.combined.camadas as Dictionary).has("barba") and not f.is_female():
			beard = clampf(PhotoLayers._beard_amount(result.combined.camadas.barba).x * 1.6, 0.0, 1.0)
		var got := {}
		if best_img != null:
			got = await FaceScan.scan(root, f.face_seed, f.eth, age, shaped, best_img, best.points, beard)
		if got.is_empty():
			print("  sem foto boa para a pele: só formato, cabelo, barba e corpo")
			got = {"antes": 0.0, "depois": 0.0}
			best_img = shown
			best = shown_m
		else:
			model["geo"] = got.geo
			model["scan"] = FaceScan.store(key, got.pele)
			if got.has("cabelo"):
				model["scanh"] = FaceScan.store(key + "~cabelo", got.cabelo)
				print("  cabelo da foto escaneado")
			else:
				FaceScan.erase(key + "~cabelo")
		PhotoModel.store(key, model)
		var changes := FighterInfo.changes(f, data, w)
		FighterInfo.apply(f, changes)
		print("  escaneado em %d ms; diferença %.3f → %.3f; ficha muda %s" % [Time.get_ticks_msec() - t0, got.antes, got.depois, JSON.stringify(changes)])
		var y := 40 + row * (cell + 8)
		var x := 8
		var shot := best_img.duplicate() as Image
		shot.convert(Image.FORMAT_RGBA8)
		var bg := Image.create(shot.get_width(), shot.get_height(), false, Image.FORMAT_RGBA8)
		bg.fill(Color("#2a2c33"))
		bg.blend_rect(shot, Rect2i(Vector2i.ZERO, shot.get_size()), Vector2i.ZERO)
		var r: Rect2 = best.rect
		var half := r.size.x * 0.95
		var crop := Rect2i(Rect2(r.get_center() - Vector2(half, half * 0.9), Vector2(half, half) * 2.0)).intersection(Rect2i(Vector2i.ZERO, bg.get_size()))
		bg = bg.get_region(crop)
		bg.resize(cell, cell, Image.INTERPOLATE_LANCZOS)
		var tex := TextureRect.new()
		tex.texture = ImageTexture.create_from_image(bg)
		tex.position = Vector2(x, y)
		sh.add_child(tex)
		x += cell + 8
		for look: Dictionary in [before, RealPhotos.portrait_look(f, w)]:
			var pv := PortraitView.new()
			pv.stage = false
			pv.size = Vector2(220, 220)
			pv.scale = Vector2.ONE * (float(cell) / 220.0)
			pv.position = Vector2(x, y)
			pv.set_face(f.face_seed, f.eth, age, look)
			sh.add_child(pv)
			x += cell + 8
		for who: Fighter in [before_f, f]:
			if who == before_f:
				PhotoModel.store(key, {})
			else:
				PhotoModel.store(key, model)
			var panel := ColorRect.new()
			panel.color = Color("#5d6068")
			panel.position = Vector2(x, y)
			panel.size = Vector2(cell * 0.75, cell)
			sh.add_child(panel)
			var b := BodyView.new()
			b.position = Vector2(x, y)
			b.size = Vector2(cell * 0.75, cell)
			b.set_fighter(w, who)
			sh.add_child(b)
			for i in 2:
				await process_frame
			x += int(cell * 0.75) + 8
		if stance != null:
			var st := stance.duplicate() as Image
			st.convert(Image.FORMAT_RGBA8)
			var k := float(cell) / st.get_height()
			st.resize(maxi(1, roundi(st.get_width() * k)), cell, Image.INTERPOLATE_LANCZOS)
			var sbg := Image.create(st.get_width(), cell, false, Image.FORMAT_RGBA8)
			sbg.fill(Color("#5d6068"))
			sbg.blend_rect(st, Rect2i(Vector2i.ZERO, st.get_size()), Vector2i.ZERO)
			var stt := TextureRect.new()
			stt.texture = ImageTexture.create_from_image(sbg)
			stt.position = Vector2(x, y)
			sh.add_child(stt)
		labels.append([Vector2(8, y + cell - 30), "%s %s" % [f.first, f.last]])
		row += 1
	var heads := ["Foto achada", "Retrato antes", "Retrato escaneado", "Corpo antes", "Corpo escaneado", "Foto de corpo"]
	var xs := [8, 8 + (cell + 8), 8 + 2 * (cell + 8), 8 + 3 * (cell + 8), 8 + 3 * (cell + 8) + int(cell * 0.75) + 8, 8 + 3 * (cell + 8) + 2 * (int(cell * 0.75) + 8)]
	for i in heads.size():
		labels.append([Vector2(xs[i], 8), heads[i]])
	var grade: ColorRect = load("res://scripts/autoload/portraits.gd").photo_grade(512, Vector2(2 * (cell + 8), 40 + row * (cell + 8)))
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
	full = full.get_region(Rect2i(0, 0, mini(full.get_width(), xs[5] + cell), mini(full.get_height(), 40 + row * (cell + 8))))
	full.save_png(out)
	print("ok ", out, " falhas ", failures)
	quit(1 if failures > 0 and row == 0 else 0)
