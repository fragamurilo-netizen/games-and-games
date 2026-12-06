extends SceneTree
## Lutadoras grandes no boneco da luta (Rig2D), em guardas e giros diferentes, para conferir o
## corpo, o top e o rosto de perto.
## xvfb-run -a -s "-screen 0 1700x1000x24" godot --path . --resolution 1600x900 --script res://tools/fem_fight_sheet.gd -- --out=/tmp/lutadoras.png [--seed=21] [--close]

class Sheet extends Control:
	var rigs: Array = []
	func _draw() -> void:
		draw_rect(Rect2(0, 0, 1600, 900), Color("#6E7178"))
		draw_rect(Rect2(0, 860, 1600, 40), Color("#C9C6BE"))
		for it: Array in rigs:
			(it[0] as Rig2D).draw(self, float(it[1]), float(it[2]), float(it[3]))


func _initialize() -> void:
	var out := "/tmp/lutadoras.png"
	var seed := 21
	var close := false
	for a in OS.get_cmdline_user_args():
		if a == "--close":
			close = true
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--seed="):
			seed = int(a.substr(7))
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var w := GameWorld.new()
	w.rng.seed = seed
	var sh := Sheet.new()
	sh.size = Vector2(1600, 900)
	var specs := [["F52", "BRA", "boxe", 1.0, 0.0], ["F57", "USA", "muay_thai", -1.0, 0.0], ["F61", "JPN", "karate", 1.0, 40.0], ["F66", "RUS", "wrestling", -1.0, 40.0]]
	var x := 200.0
	for i in specs.size():
		var sp: Array = specs[i]
		var f := FighterGenerator.make(w, String(sp[0]), 72.0, 26 + i, false, String(sp[1]))
		f.base = String(sp[2])
		f.base2 = String(sp[2])
		var r := Rig2D.from_fighter(w, f, float(sp[3]))
		r.pose["tw"] = float(r.pose.get("tw", 0.0)) + float(sp[4])
		# --close: só do peito para cima, grande, para ver o rosto.
		sh.rigs.append([r, x, 1180.0 if close else 865.0, 115.0 if close else 60.0])
		x += 400.0
	root.add_child(sh)
	for i in 3:
		await process_frame
	root.get_texture().get_image().save_png(out)
	quit()
