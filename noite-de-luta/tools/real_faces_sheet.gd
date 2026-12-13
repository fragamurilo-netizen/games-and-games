extends SceneTree
## Rostos do Mundo real (1.78) lado a lado, como o retrato grande do jogo, para conferir se cada
## lutador de verdade ficou parecido (perfis de data/world/retratos_reais.json).
## xvfb-run -a -s "-screen 0 2600x2600x24" godot --path . --resolution 2000x1800 --script res://tools/real_faces_sheet.gd -- --out=/tmp/rostos.png [--nomes=Makhachev,Gane] [--cols=6] [--cell=300]

var _out := "/tmp/rostos_reais.png"


func _initialize() -> void:
	var names: Array = ["Makhachev", "Gane", "Aspinall", "Pereira", "Adesanya", "Chimaev", "Strickland", "Topuria", "Gaethje", "Oliveira",
		"Holloway", "Volkanovski", "Dvalishvili", "Yan", "O'Malley", "Van", "Pantoja", "Ulberg", "Usman", "Edwards", "Shevchenko",
		"Harrison", "Nunes", "Dern"]
	var cols := 6
	var cell := 300
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--nomes="):
			names = Array(a.substr(8).split(","))
		elif a.begins_with("--cols="):
			cols = int(a.substr(7))
		elif a.begins_with("--cell="):
			cell = int(a.substr(7))
	RealWorld.pending = true
	var w := WorldGenerator.generate(2027)
	var items: Array = []
	for nm: String in names:
		for f: Fighter in w.fighters.values():
			if RealPhotos.eligible(f, w) and (f.last == nm or f.first + " " + f.last == nm):
				items.append(f)
				break
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var bg := ColorRect.new()
	bg.color = Color("#15161A")
	bg.size = Vector2(8000, 8000)
	root.add_child(bg)
	var lh := 26
	var logical := 220
	var labels: Array = []
	for k in items.size():
		var f: Fighter = items[k]
		var pos := Vector2(4 + (k % cols) * (cell + 4), 4 + (k / cols) * (cell + lh + 4))
		var v := PortraitView.new()
		v.stage = false
		v.size = Vector2(logical, logical)
		v.scale = Vector2.ONE * (float(cell) / logical)
		v.position = pos
		v.set_face(f.face_seed, f.eth, w.age_of(f), RealPhotos.portrait_look(f, w))
		root.add_child(v)
		labels.append([pos, f.display_name()])
	root.add_child(load("res://scripts/autoload/portraits.gd").photo_grade(512, Vector2(8000, 8000)))
	for it: Array in labels:
		var l := Label.new()
		l.text = it[1]
		l.position = (it[0] as Vector2) + Vector2(0, cell)
		l.size = Vector2(cell, lh)
		l.add_theme_font_size_override("font_size", 14)
		l.add_theme_color_override("font_color", Color("#E8E8E8"))
		root.add_child(l)
	for i in 3:
		await process_frame
	var rows := int(ceil(float(items.size()) / cols))
	var img := root.get_texture().get_image()
	img.get_region(Rect2i(0, 0, mini(img.get_width(), 4 + cols * (cell + 4)), mini(img.get_height(), 4 + rows * (cell + lh + 4)))).save_png(_out)
	print("ok ", _out)
	quit()
