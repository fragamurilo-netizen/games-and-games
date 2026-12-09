extends SceneTree
## Folha com penteados ou barbas escolhidos do catálogo, para conferir estilos novos.
## xvfb-run -a -s "-screen 0 2000x2000x24" godot --path . --resolution 1700x1400 --script res://tools/look_catalog_sheet.gd -- --hs=240,241 --eth=1,7 --out=/tmp/c.png [--bd=158,159] [--fem] [--size=320]

func _initialize() -> void:
	var out := "/tmp/catalogo.png"
	var hs: Array = []
	var bd: Array = []
	var eths: Array = [1, 7, 4]
	var px := 320
	var fem := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--hs="):
			hs = Array(a.substr(5).split(",")).map(func(x): return int(x))
		elif a.begins_with("--bd="):
			bd = Array(a.substr(5).split(",")).map(func(x): return int(x))
		elif a.begins_with("--eth="):
			eths = Array(a.substr(6).split(",")).map(func(x): return int(x))
		elif a.begins_with("--size="):
			px = int(a.substr(7))
		elif a == "--fem":
			fem = true
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var bg := ColorRect.new()
	bg.color = Color("#0B0B0D")
	bg.size = Vector2(4000, 4000)
	root.add_child(bg)
	var items: Array = []
	for h in hs:
		items.append({"hs": h})
	for b in bd:
		items.append({"bd": b})
	for r in eths.size():
		for k in items.size():
			var look: Dictionary = (items[k] as Dictionary).duplicate()
			if fem:
				look["fem"] = 1
			var v := PortraitView.new()
			v.position = Vector2(6 + k * (px + 6), 6 + r * (px + 6))
			v.size = Vector2(px, px)
			v.set_face(9000 + r * 131 + k * 17, int(eths[r]), 27, look)
			root.add_child(v)
	await process_frame
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png(out)
	print("ok ", out)
	quit()
