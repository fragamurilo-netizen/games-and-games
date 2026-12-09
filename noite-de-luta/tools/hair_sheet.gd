extends SceneTree
## Folha de retratos com penteado e barba escolhidos, para conferir um corte em várias peles.
## xvfb-run -a -s "-screen 0 1700x1500x24" godot --path . --resolution 1600x1300 --script res://tools/hair_sheet.gd -- --out=/tmp/cabelos.png --hs=44,82,83 [--bd=1,10] [--eth=1,4,7,3,8] [--size=260] [--seed=5100] [--fem]
## Uma linha por penteado (--hs) e, se houver --bd, a barba de cada linha (na ordem, repetindo).

var _out := "user://cabelos.png"


func _initialize() -> void:
	var px := 260
	var seed_base := 5100
	var eths: Array = [1, 4, 7, 3, 8]
	var hs: Array = [44, 82, 83]
	var bd: Array = []
	var fem := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--size="):
			px = int(a.substr(7))
		elif a.begins_with("--seed="):
			seed_base = int(a.substr(7))
		elif a.begins_with("--eth="):
			eths = Array(a.substr(6).split(",")).map(func(x): return int(x))
		elif a.begins_with("--hs="):
			hs = Array(a.substr(5).split(",")).map(func(x): return int(x))
		elif a.begins_with("--bd="):
			bd = Array(a.substr(5).split(",")).map(func(x): return int(x))
		elif a == "--fem":
			fem = true
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var bg := ColorRect.new()
	bg.color = Color("#0B0B0D")
	bg.size = Vector2(4000, 4000)
	root.add_child(bg)
	for r in hs.size():
		for k in eths.size():
			var v := PortraitView.new()
			v.position = Vector2(6 + k * (px + 6), 6 + r * (px + 6))
			v.size = Vector2(px, px)
			var look := {"hs": int(hs[r]), "wt": 0.45}
			if fem:
				look["fem"] = 1
			if not bd.is_empty():
				look["bd"] = int(bd[r % bd.size()])
			v.set_face(seed_base + int(eths[k]) * 97 + k * 7919, int(eths[k]), 24 + k * 3, look)
			root.add_child(v)
	process_frame.connect(_shot, CONNECT_ONE_SHOT)


func _shot() -> void:
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png(_out)
	print("ok ", _out)
	quit()
