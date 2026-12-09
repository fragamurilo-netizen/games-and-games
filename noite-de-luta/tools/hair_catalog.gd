extends SceneTree
## Catálogo de penteados (ou barbas) com o nome embaixo de cada retrato, para achar cortes feios.
## xvfb-run -a -s "-screen 0 2400x2400x24" godot --path . --resolution 2200x2200 --script res://tools/hair_catalog.gd -- --out=/tmp/cat.png [--from=0] [--to=60] [--list=1,4,17] [--beards] [--eth=1] [--cols=10] [--size=200] [--fem] [--age=27] [--seed=7100]
## Sem --list, vai de --from até --to (exclusivo). Com --beards, os índices são de barba (e o
## penteado fica no curto com degradê).

func _initialize() -> void:
	var out := "/tmp/catalogo_cabelos.png"
	var from := 0
	var to := 60
	var list: Array = []
	var beards := false
	var eth := 1
	var cols := 10
	var px := 200
	var fem := false
	var age := 27
	var seed_base := 7100
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--from="):
			from = int(a.substr(7))
		elif a.begins_with("--to="):
			to = int(a.substr(5))
		elif a.begins_with("--list="):
			list = Array(a.substr(7).split(",")).map(func(x): return int(x))
		elif a == "--beards":
			beards = true
		elif a.begins_with("--eth="):
			eth = int(a.substr(6))
		elif a.begins_with("--cols="):
			cols = int(a.substr(7))
		elif a.begins_with("--size="):
			px = int(a.substr(7))
		elif a == "--fem":
			fem = true
		elif a.begins_with("--age="):
			age = int(a.substr(6))
		elif a.begins_with("--seed="):
			seed_base = int(a.substr(7))
	var names: Array[String] = FaceGen.BEARDS if beards else FaceGen.HAIR_STYLES
	if list.is_empty():
		for i in range(from, mini(to, names.size())):
			list.append(i)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var bg := ColorRect.new()
	bg.color = Color("#0B0B0D")
	bg.size = Vector2(6000, 6000)
	root.add_child(bg)
	var lh := 30
	var labels: Array = []
	for k in list.size():
		var idx: int = list[k]
		var col := k % cols
		var row := k / cols
		var pos := Vector2(4 + col * (px + 4), 4 + row * (px + lh + 4))
		var look := {}
		if beards:
			look["bd"] = idx
			look["hs"] = 130
		else:
			look["hs"] = idx
			if not fem:
				look["bd"] = 0
		if fem:
			look["fem"] = 1
		var v := PortraitView.new()
		v.framing = PortraitView.FRAME_FM
		v.position = pos
		v.size = Vector2(px, px)
		v.set_face(seed_base + idx * 13, eth, age, look)
		root.add_child(v)
		labels.append([pos, "%d %s" % [idx, names[idx]]])
	# A mesma revelação de foto do cache de retratos (FS_RAW=1 mostra o desenho cru)
	if OS.get_environment("FS_RAW") == "":
		root.add_child(load("res://scripts/autoload/portraits.gd").photo_grade(px, Vector2(6000, 6000)))
	for it: Array in labels:
		var pos: Vector2 = it[0]
		var l := Label.new()
		l.text = it[1]
		l.position = pos + Vector2(0, px)
		l.size = Vector2(px, lh)
		l.add_theme_font_size_override("font_size", 11)
		l.add_theme_color_override("font_color", Color("#E8E8E8"))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.clip_text = true
		root.add_child(l)
	await process_frame
	await process_frame
	await process_frame
	var rows := int(ceil(float(list.size()) / cols))
	var img := root.get_texture().get_image()
	var w := mini(img.get_width(), 4 + cols * (px + 4))
	var h := mini(img.get_height(), 4 + rows * (px + lh + 4))
	img.get_region(Rect2i(0, 0, w, h)).save_png(out)
	print("ok ", out)
	quit()
