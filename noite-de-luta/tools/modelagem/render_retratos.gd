extends SceneTree
## Retratos de frente com traços sorteados, para calibrar a medida (tools/modelagem/calibrar.py).
## Cada retrato sai num PNG e os traços (FaceGen.features) num JSON ao lado.
## xvfb-run -a -s "-screen 0 2000x2000x24" godot --path . --resolution 1800x1800 \
##   --script res://tools/modelagem/render_retratos.gd -- --out=/opt/treino/renders --n=600 [--seed=1]
##   [--looks=arquivo.json]  em vez do sorteio, uma lista [{seed, eth, age, look}] (retratos de atletas)

const AXES := ["width", "length", "jaw", "chin", "cheek", "eyes", "spacing", "lid", "nose", "bridge", "tip",
	"mouth", "lips", "brow", "brow_gap", "slant"]
const CELL := 300
const COLS := 6
## Cortes que deixam a testa e as têmporas à mostra (o sorteio também usa outros).
const SHORT := [0, 1, 4, 11, 17, 26, 46, 49]


func _initialize() -> void:
	var out := "/opt/treino/renders"
	var n := 600
	var seed := 1
	var list_path := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--n="):
			n = int(a.substr(4))
		elif a.begins_with("--seed="):
			seed = int(a.substr(7))
		elif a.begins_with("--looks="):
			list_path = a.substr(8)
	DirAccess.make_dir_recursive_absolute(out)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var items: Array = []
	if list_path != "":
		items = JSON.parse_string(FileAccess.get_file_as_string(list_path))
		n = items.size()
	else:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		for i in n:
			var look := {}
			var fem := rng.randf() < 0.25
			if fem:
				look["fem"] = 1
			for axis: String in AXES:
				look["an_" + axis] = snappedf(rng.randf_range(-1.0, 1.0), 0.01)
			for part: String in ["fs", "es", "ns", "mt", "bw", "cn"]:
				if rng.randf() < 0.7:
					look[part] = rng.randi_range(0, RosterLook.OPTIONS[part].size() - 1)
			look["hs"] = SHORT[rng.randi_range(0, SHORT.size() - 1)] if rng.randf() < 0.7 else rng.randi_range(0, FaceGen.HAIR_STYLES.size() - 1)
			if not fem:
				look["bd"] = 0 if rng.randf() < 0.5 else rng.randi_range(0, FaceGen.BEARDS.size() - 1)
			look["ex"] = 0
			items.append({"seed": rng.randi(), "eth": rng.randi_range(0, FaceGen.ETH_COUNT - 1), "age": rng.randi_range(20, 40), "look": look})
	var meta: Array = []
	var per := COLS * COLS
	for start in range(0, n, per):
		var views: Array = []
		for k in mini(per, n - start):
			var it: Dictionary = items[start + k]
			var look: Dictionary = (it.look as Dictionary).duplicate()
			look["portrait_turn"] = 0.0
			look["portrait_roll"] = 0.0
			look["portrait_pitch"] = 0.0
			var v := PortraitView.new()
			v.stage = false
			v.size = Vector2(220, 220)
			v.scale = Vector2.ONE * (float(CELL) / 220.0)
			v.position = Vector2((k % COLS) * CELL, (k / COLS) * CELL)
			v.set_face(int(it.seed), int(it.eth), int(it.age), look)
			root.add_child(v)
			views.append(v)
			var feat := FaceGen.features(int(it.seed), int(it.eth), int(it.age), look)
			var nums := {}
			for key: String in feat:
				if feat[key] is float or feat[key] is int:
					nums[key] = feat[key]
			meta.append({"file": "%05d.png" % (start + k), "seed": it.seed, "eth": it.eth, "age": it.age, "look": look, "feat": nums})
		var grade: Node = load("res://scripts/autoload/portraits.gd").photo_grade(512, Vector2(COLS * CELL, COLS * CELL))
		root.add_child(grade)
		for i in 4:
			await process_frame
		var img := root.get_texture().get_image()
		for k in views.size():
			img.get_region(Rect2i((k % COLS) * CELL, (k / COLS) * CELL, CELL, CELL)).save_png(out.path_join("%05d.png" % (start + k)))
		for v: Node in views:
			v.queue_free()
		grade.queue_free()
		await process_frame
		print("retratos %d/%d" % [mini(start + per, n), n])
	var f := FileAccess.open(out.path_join("retratos.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(meta))
	f.close()
	print("ok ", out)
	quit()
