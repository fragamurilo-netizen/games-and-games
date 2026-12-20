extends SceneTree
## Retratos como o jogo guarda o maior deles (montado em 220 lógicos e fotografado em textura
## grande, com a revelação de foto), lado a lado, para conferir cabelo, barba e pele de perto.
## xvfb-run -a -s "-screen 0 2600x2600x24" godot --path . --resolution 2000x1600 --script res://tools/portrait_hd_sheet.gd -- --out=/tmp/hd.png
## Opções:
##   --nations=BRA,RUS,NGA  uma fileira por país, lutadores gerados como no jogo (padrão)
##   --looks=hs:bd,hs:bd     em vez dos países: cada item é um corte (hs) e uma barba (bd); -1 deixa o sorteio
##   --eth=1                 etnia para --looks; --age=28; --fem (só mulheres)
##   --cols=4 --cell=400     colunas e lado de cada retrato na imagem; --logical=220
##   --seed=N                sorteio; --light (fundo claro dos menus, em vez do escuro)
##   --studio                pose e enquadramento da ficha desenhada do atleta
##   --raw                   sem a revelação de foto

var _out := "/tmp/retratos_hd.png"


func _initialize() -> void:
	var nations: Array = ["BRA", "RUS", "NGA"]
	var looks: Array = []
	var eth := 1
	var age := 28
	var fem := false
	var cols := 4
	var cell := 400
	var logical := 220
	var seed := 4000
	var light := false
	var raw := false
	var studio := "--studio" in OS.get_cmdline_user_args()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--nations="):
			nations = Array(a.substr(10).split(","))
		elif a.begins_with("--looks="):
			looks = Array(a.substr(8).split(","))
		elif a.begins_with("--eth="):
			eth = int(a.substr(6))
		elif a.begins_with("--age="):
			age = int(a.substr(6))
		elif a == "--fem":
			fem = true
		elif a.begins_with("--cols="):
			cols = int(a.substr(7))
		elif a.begins_with("--cell="):
			cell = int(a.substr(7))
		elif a.begins_with("--logical="):
			logical = int(a.substr(10))
		elif a.begins_with("--seed="):
			seed = int(a.substr(7))
		elif a == "--light":
			light = true
		elif a == "--raw":
			raw = true
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var bg := ColorRect.new()
	bg.color = Color("#EFEFEF") if light else Color("#15161A")
	bg.size = Vector2(8000, 8000)
	root.add_child(bg)
	var lh := 30 if looks.is_empty() else 44
	var items: Array = [] # [seed, eth, age, look, rótulo]
	if looks.is_empty():
		var w := GameWorld.new()
		w.rng.seed = seed
		var divs := ["M57", "M61", "M66", "M70", "M77", "M84", "M93", "M120"] if not fem else ["F52", "F57", "F61", "F66"]
		for nat: String in nations:
			for k in cols:
				var div: String = divs[(k * divs.size()) / maxi(1, cols)]
				var f := FighterGenerator.make(w, div, w.rng.randf_range(58.0, 80.0), 0, false, nat)
				var ff := FaceGen.features(f.face_seed, f.eth, w.age_of(f), f.look)
				items.append([f.face_seed, f.eth, w.age_of(f), f.look, "%s %s · %s · %s" % [nat, f.short_name(),
					FaceGen.HAIR_STYLES[int(ff["style"])], FaceGen.BEARDS[int(ff["beard"])]]])
	else:
		for k in looks.size():
			var parts: PackedStringArray = String(looks[k]).split(":")
			var look := {}
			if fem:
				look["fem"] = 1
			var hs := int(parts[0]) if parts.size() > 0 and parts[0] != "" else -1
			var bd := int(parts[1]) if parts.size() > 1 and parts[1] != "" else -1
			if hs >= 0:
				look["hs"] = hs
			if bd >= 0:
				look["bd"] = bd
			var sd := seed + k * 7919
			var ff := FaceGen.features(sd, eth, age, look)
			items.append([sd, eth, age, look, "%d %s · %d %s" % [int(ff["style"]), FaceGen.HAIR_STYLES[int(ff["style"])],
				int(ff["beard"]), FaceGen.BEARDS[int(ff["beard"])]]])
	var labels: Array = []
	for k in items.size():
		var it: Array = items[k]
		var pos := Vector2(4 + (k % cols) * (cell + 4), 4 + (k / cols) * (cell + lh + 4))
		var v := PortraitView.new()
		v.stage = false
		v.size = Vector2(logical, logical)
		v.scale = Vector2.ONE * (float(cell) / logical)
		v.position = pos
		var features: Dictionary = it[3].duplicate()
		if studio:
			v.athlete_portrait = true
			features.studio_pose = true
			features.fem = int(fem)
		v.set_face(int(it[0]), int(it[1]), int(it[2]), features)
		root.add_child(v)
		labels.append([pos, String(it[4])])
	if not raw:
		root.add_child(load("res://scripts/autoload/portraits.gd").photo_grade(512, Vector2(8000, 8000)))
	for it: Array in labels:
		var l := Label.new()
		l.text = it[1] if looks.is_empty() else String(it[1]).replace(" · ", "\n")
		l.position = (it[0] as Vector2) + Vector2(0, cell)
		l.size = Vector2(cell, lh)
		l.add_theme_font_size_override("font_size", 12 if looks.is_empty() else 14)
		l.add_theme_color_override("font_color", Color("#222222") if light else Color("#E8E8E8"))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.clip_text = true
		if studio and looks.is_empty():
			l.text = String(it[1]).get_slice(" · ", 0)
		root.add_child(l)
	for i in 3:
		await process_frame
	var rows := int(ceil(float(items.size()) / cols))
	var img := root.get_texture().get_image()
	var w2 := mini(img.get_width(), 4 + cols * (cell + 4))
	var h2 := mini(img.get_height(), 4 + rows * (cell + lh + 4))
	img.get_region(Rect2i(0, 0, w2, h2)).save_png(_out)
	print("ok ", _out)
	quit()
