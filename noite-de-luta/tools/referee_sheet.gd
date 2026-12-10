extends SceneTree
## Folha de árbitros (Rig2D.referee) em algumas poses do palco: de pé, mandando lutar, separando,
## acenando o fim e ajoelhado ao lado de quem caiu. Serve para conferir roupa, luvas e corpo.
## xvfb-run -a godot --path . --resolution 1800x900 --script res://tools/referee_sheet.gd -- --out=/tmp/ref.png [--n=6] [--seed=1]

class Sheet extends Control:
	var refs: Array = []

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#1A1B20"))
		var n := refs.size()
		var U := size.y / 10.5
		for i in n:
			var g: Rig2D = refs[i]
			var x := size.x * (float(i) + 0.5) / float(n)
			g.draw(self, x, size.y * 0.95, U)


const POSES := [
	{},
	{"na_s": 160.0, "na_e": 10.0, "torso": -4.0},
	{"na_s": 92.0, "na_e": 6.0, "fa_s": 86.0, "fa_e": 10.0},
	{"na_s": 150.0, "na_e": 30.0, "fa_s": 170.0, "fa_e": -30.0, "torso": 6.0},
	{"crouch": 1.0, "torso": 24.0, "head": 2.0, "na_s": 82.0, "na_e": 6.0, "fa_s": 44.0, "fa_e": 40.0, "nl_h": 30.0, "nl_k": 60.0, "fl_h": -30.0, "fl_k": 80.0},
	{"crouch": 0.9, "torso": 50.0, "head": -30.0, "na_s": 4.0, "na_e": 4.0, "fa_s": 0.0, "fa_e": 6.0},
]


func _initialize() -> void:
	var out := "/tmp/ref.png"
	var n := 6
	var seed_v := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--n="):
			n = int(a.substr(4))
		elif a.begins_with("--seed="):
			seed_v = int(a.substr(7))
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	await process_frame
	var sh := Sheet.new()
	sh.size = Vector2(root.get_visible_rect().size)
	for i in n:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([seed_v, i, "ref"])
		var g := Rig2D.referee(rng)
		g.dir = 1.0 if i % 2 == 0 else -1.0
		g.pose.merge(POSES[i % POSES.size()], true)
		sh.refs.append(g)
	root.add_child(sh)
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png(out)
	print("ok ", out)
	quit()
