extends SceneTree
## Folha de tatuagens (1.41.0): lutadores com tinta no corpo e no pescoço, com a revelação de foto.
## xvfb-run -a -s "-screen 0 2400x2400x24" godot --path . --resolution 1700x1400 --script res://tools/ink_sheet.gd -- --out=/tmp/i.png [--tt=3] [--eth=1,7,4] [--cols=5] [--size=320] [--seed=500] [--fem] [--neck=5]

func _initialize() -> void:
	var out := "/tmp/tinta.png"
	var eths: Array = [1, 7, 4]
	var px := 320
	var cols := 5
	var tt := 3
	var seed0 := 500
	var neck := -1
	var fem := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--eth="):
			eths = Array(a.substr(6).split(",")).map(func(x): return int(x))
		elif a.begins_with("--size="):
			px = int(a.substr(7))
		elif a.begins_with("--cols="):
			cols = int(a.substr(7))
		elif a.begins_with("--tt="):
			tt = int(a.substr(5))
		elif a.begins_with("--seed="):
			seed0 = int(a.substr(7))
		elif a.begins_with("--neck="):
			neck = int(a.substr(7))
		elif a == "--fem":
			fem = true
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var bg := ColorRect.new()
	bg.color = Color("#0B0B0D")
	bg.size = Vector2(4000, 4000)
	root.add_child(bg)
	for r in eths.size():
		for k in cols:
			var look := {"tt": tt, "ms": 0.75, "bf": 0.1}
			if neck >= 0:
				look["tt_neck"] = neck
			if fem:
				look["fem"] = 1
			var v := PortraitView.new()
			v.position = Vector2(6 + k * (px + 6), 6 + r * (px + 6))
			v.size = Vector2(px, px)
			v.set_face(seed0 + r * 131 + k * 17, int(eths[r]), 29, look)
			root.add_child(v)
	root.add_child(load("res://scripts/autoload/portraits.gd").photo_grade(px, Vector2(4000, 4000)))
	await process_frame
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png(out)
	print("ok ", out)
	quit()
