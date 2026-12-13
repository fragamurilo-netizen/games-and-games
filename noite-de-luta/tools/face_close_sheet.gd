extends SceneTree
## Rostos grandes no boneco da luta (Rig2D), para conferir luz, traços, barba e cabelo de perto.
## xvfb-run -a -s "-screen 0 1700x1000x24" godot --path . --resolution 1600x900 --script res://tools/face_close_sheet.gd -- --out=/tmp/rostos.png [--seed=21] [--fem]

class Sheet extends Control:
	var rigs: Array = []
	func _draw() -> void:
		draw_rect(Rect2(0, 0, 1600, 900), Color("#6E7178"))
		for it: Array in rigs:
			(it[0] as Rig2D).draw(self, float(it[1]), float(it[2]), float(it[3]))


func _initialize() -> void:
	var out := "/tmp/rostos.png"
	var seed := 21
	var looks := PackedStringArray()
	var fem := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--looks="):
			looks = a.substr(8).split(",")
		elif a == "--fem":
			fem = true
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--seed="):
			seed = int(a.substr(7))
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var w := GameWorld.new()
	w.rng.seed = seed
	var sh := Sheet.new()
	sh.size = Vector2(1600, 900)
	# Oito rostos em duas fileiras, cada um com a cabeça reta e os braços baixos.
	var nats := ["BRA", "USA", "JPN", "RUS", "NGA", "MEX", "KOR", "FRA"]
	for i in 8:
		var f := FighterGenerator.make(w, "F57" if fem else "M77", 72.0, 22 + i * 3, false, String(nats[i]))
		f.base = "boxe"
		f.base2 = "boxe"
		if i < looks.size():
			var ids := looks[i].split(":")
			f.look["hs"] = int(ids[0])
			if ids.size() == 2:
				f.look["bd"] = int(ids[1])
		var r := Rig2D.from_fighter(w, f, 1.0 if i % 2 == 0 else -1.0)
		for k in ["head", "torso", "na_s", "fa_s", "na_e", "fa_e"]:
			r.pose[k] = 0.0
		var col := i % 4
		var row := i / 4
		sh.rigs.append([r, 200.0 + col * 400.0, 1390.0 + row * 450.0, 190.0])
	root.add_child(sh)
	for i in 3:
		await process_frame
	root.get_texture().get_image().save_png(out)
	quit()
