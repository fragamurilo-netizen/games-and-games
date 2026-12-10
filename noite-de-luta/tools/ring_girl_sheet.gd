extends SceneTree
## Folha de ring girls (Rig2D.ring_girl) lado a lado, para conferir rosto, cabelo, corpo e roupa.
## xvfb-run -a godot --path . --resolution 1800x900 --script res://tools/ring_girl_sheet.gd -- --out=/tmp/rg.png [--n=6] [--seed=1] [--c1=#C8102E]

class Sheet extends Control:
	var girls: Array = []

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#1A1B20"))
		var n := girls.size()
		var U := size.y / 10.5
		for i in n:
			var g: Rig2D = girls[i]
			var x := size.x * (float(i) + 0.5) / float(n)
			g.draw(self, x, size.y * 0.95, U)


func _initialize() -> void:
	var out := "/tmp/rg.png"
	var n := 6
	var seed_v := 1
	var c1 := Color("#C8102E")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--n="):
			n = int(a.substr(4))
		elif a.begins_with("--seed="):
			seed_v = int(a.substr(7))
		elif a.begins_with("--c1="):
			c1 = Color(a.substr(5))
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	await process_frame
	var sh := Sheet.new()
	sh.size = Vector2(root.get_visible_rect().size)
	for i in n:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([seed_v, i, "ring_girl"])
		var g := Rig2D.ring_girl(rng)
		g.shorts = c1
		g.trim = Color("#F1F0EC") if c1.get_luminance() < 0.55 else Color("#16171B")
		g.dir = 1.0 if i % 2 == 0 else -1.0
		g.southpaw = g.dir > 0.0
		g.pose.merge({"na_s": 138.0, "na_e": 42.0, "fa_s": 222.0, "fa_e": -42.0, "nl_h": 8.0, "fl_h": -4.0, "fl_k": 10.0, "tw": -10.0 if i % 3 == 0 else 6.0}, true)
		sh.girls.append(g)
	root.add_child(sh)
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png(out)
	print("ok ", out)
	quit()
