extends SceneTree
## Retratos de frente de todos os atletas do Mundo real, para medir o que falta no rosto do jogo
## (tools/modelagem/molde.py). Dois por atleta: `slug_l.png` sem cabelo nem barba e `slug_c.png` completo.
## A posição (u, v) de cada pixel sai em `slug` do retratos_K.json: [hc.x, hc.y, fw, fh] em pixels e a cor do cabelo.
## xvfb-run -a -s "-screen 0 2000x2000x24" godot --path . --resolution 1920x1920 \
##   --script res://tools/modelagem/molde_retratos.gd -- --out=PASTA [--parte=0/4] [--com_molde] [--nomes=a,b] [--cortes]
const CELL := 384
const COLS := 5


func _initialize() -> void:
	var out := "/tmp/molde"
	var part := 0
	var parts := 1
	var moulded := false
	var names := PackedStringArray()
	var cuts := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--parte="):
			part = int(a.substr(8).get_slice("/", 0))
			parts = int(a.substr(8).get_slice("/", 1))
		elif a.begins_with("--nomes="):
			names = a.substr(8).split(",")
		elif a == "--cortes":
			cuts = true
		elif a == "--com_molde":
			moulded = true
	DirAccess.make_dir_recursive_absolute(out)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	RealWorld.pending = true
	var w := WorldGenerator.generate(2027)
	var items: Array = []
	var seen := {}
	for f: Fighter in w.fighters.values():
		if not RealPhotos.eligible(f, w):
			continue
		var key := RealPhotos.slug(f.first, f.last)
		if seen.has(key) or not (names.is_empty() or key in names):
			continue
		seen[key] = true
		var look := RealPhotos.portrait_look(f, w).duplicate()
		if not moulded:
			look.erase("molde")
		look["portrait_turn"] = 0.0
		look["portrait_roll"] = 0.0
		look["portrait_pitch"] = 0.0
		items.append([key + "_c", f, look])
		look = look.duplicate()
		look["hs"] = FaceGen.H_BALD
		look["bd"] = 0
		items.append([key + "_l", f, look])
	if cuts:
		# Cada corte na mesma cabeça, para escolher o mais parecido com a foto (cortes.py).
		items.clear()
		for base: Fighter in [_plain(w, false), _plain(w, true)]:
			for i in FaceGen.HAIR_STYLES.size():
				items.append(["corte-%s-%03d_c" % ["f" if base.is_female() else "m", i], base,
					{"hs": i, "hc": 0, "bd": 0, "ex": 0, "sk": 2.0, "semente": 7, "fem": 1 if base.is_female() else 0}])
	items.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var mine: Array = []
	for i in items.size():
		if (i if cuts else i / 2) % parts == part:
			mine.append(items[i])
	var meta := {}
	var per := COLS * COLS
	for start in range(0, mine.size(), per):
		var views: Array = []
		for k in mini(per, mine.size() - start):
			var it: Array = mine[start + k]
			var f: Fighter = it[1]
			var v := PortraitView.new()
			v.stage = false
			v.size = Vector2(220, 220)
			v.scale = Vector2.ONE * (float(CELL) / 220.0)
			v.position = Vector2((k % COLS) * CELL, (k / COLS) * CELL)
			v.set_face(f.face_seed, f.eth, w.age_of(f), it[2])
			root.add_child(v)
			views.append(v)
		var grade: Node = load("res://scripts/autoload/portraits.gd").photo_grade(512, Vector2(COLS * CELL, COLS * CELL))
		root.add_child(grade)
		for i in 4:
			await process_frame
		var img := root.get_texture().get_image()
		for k in views.size():
			var v: PortraitView = views[k]
			var z := float(CELL) / 220.0
			meta[mine[start + k][0]] = [v._hc.x * z, v._hc.y * z, v._fw * z, v._fh * z, int(v._f.get("hair_i", 0))]
			img.get_region(Rect2i((k % COLS) * CELL, (k / COLS) * CELL, CELL, CELL)).save_png(out.path_join(mine[start + k][0] + ".png"))
			v.queue_free()
		grade.queue_free()
		await process_frame
	var fh := FileAccess.open(out.path_join("retratos_%d.json" % part), FileAccess.WRITE)
	fh.store_string(JSON.stringify(meta))
	print("retratos: ", mine.size())
	quit()


func _plain(w: GameWorld, fem: bool) -> Fighter:
	for f: Fighter in w.fighters.values():
		if f.is_female() == fem and f.eth == 1:
			return f
	return w.fighters.values()[0]
