extends SceneTree
## Retrato, boneco antes e boneco depois para atletas do Mundo real (3.12). O "antes" é o
## boneco montado só pela ficha (como até a 3.11), o "depois" segue o rosto do retrato.
## xvfb-run -a -s "-screen 0 2200x2600x24" godot --path . --resolution 1800x2400 \
##   --script res://tools/modelo_compare_sheet.gd -- --out=/tmp/modelo.png [--names=alex-pereira,islam-makhachev]
## Opções: --cell=300 (lado de cada quadro), --body (corpo inteiro em vez do rosto de perto)

class Cell extends Control:
	var rig: Rig2D
	var at := Vector2.ZERO
	var k := 1.0
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#6E7178"))
		rig.draw(self, at.x, at.y, k)


func _initialize() -> void:
	var out := "/tmp/modelo.png"
	var names := PackedStringArray(["alex-pereira", "islam-makhachev", "charles-oliveira", "ilia-topuria", "tom-aspinall", "ciryl-gane"])
	var cell := 300
	var body := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--names="):
			names = a.substr(8).split(",")
		elif a.begins_with("--cell="):
			cell = int(a.substr(7))
		elif a == "--body":
			body = true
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
	for key: String in names:
		var f: Fighter = by_slug.get(key)
		if f == null:
			print("sem atleta ", key)
			continue
		var y := 40 + row * (cell + 8)
		# Retrato, como a ficha mostra.
		var pv := PortraitView.new()
		pv.stage = false
		pv.size = Vector2(220, 220)
		pv.scale = Vector2.ONE * (float(cell) / 220.0)
		pv.position = Vector2(8, y)
		pv.set_face(f.face_seed, f.eth, w.age_of(f), RealPhotos.portrait_look(f, w))
		sh.add_child(pv)
		# Antes: a mesma ficha sem a marca do Mundo real usa só f.look.
		var old := Fighter.from_dict(f.to_dict())
		old.vida.erase("real")
		for k in 2:
			var subject: Fighter = old if k == 0 else f
			var x := 8 + (k + 1) * (cell + 8)
			var r := Rig2D.from_fighter(w, subject, 1.0)
			for p in ["head", "torso", "na_s", "fa_s", "na_e", "fa_e"]:
				r.pose[p] = 0.0
			var c := Cell.new()
			c.rig = r
			c.clip_contents = true
			c.position = Vector2(x, y)
			c.size = Vector2(cell, cell)
			if body:
				c.at = Vector2(cell * 0.5, cell * 0.97)
				c.k = cell * 0.135
			else:
				c.at = Vector2(cell * 0.40, cell * 4.6)
				c.k = cell * 0.6
			sh.add_child(c)
		labels.append([Vector2(8 + 3 * (cell + 8) + 8, y + 8), "%s %s" % [f.first, f.last]])
		row += 1
	root.add_child(load("res://scripts/autoload/portraits.gd").photo_grade(512, Vector2(8 + cell, 40 + row * (cell + 8))))
	for i in 3:
		var l := Label.new()
		l.text = ["Retrato", "Boneco antes", "Boneco depois"][i]
		l.position = Vector2(8 + i * (cell + 8), 8)
		l.add_theme_font_size_override("font_size", 22)
		l.add_theme_color_override(&"font_color", Color.WHITE)
		l.add_theme_color_override(&"font_outline_color", Color.BLACK)
		l.add_theme_constant_override(&"outline_size", 6)
		root.add_child(l)
	for it: Array in labels:
		var l := Label.new()
		l.text = it[1]
		l.position = it[0]
		l.add_theme_font_size_override("font_size", 22)
		l.add_theme_color_override(&"font_color", Color.WHITE)
		l.add_theme_color_override(&"font_outline_color", Color.BLACK)
		l.add_theme_constant_override(&"outline_size", 6)
		root.add_child(l)
	for i in 4:
		await process_frame
	var img := root.get_texture().get_image()
	img.get_region(Rect2i(0, 0, mini(img.get_width(), 8 + 3 * (cell + 8) + 260), mini(img.get_height(), 40 + row * (cell + 8)))).save_png(out)
	print("ok ", out)
	quit()
