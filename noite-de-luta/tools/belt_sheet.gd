extends SceneTree
## Cinturões de perto: a placa grande (com e sem a marca do UFC) e o cinturão no ombro em três
## tamanhos de retrato, normal e espelhado.
## xvfb-run -a -s "-screen 0 1300x700x24" godot --path . --resolution 1200x600 --script res://tools/belt_sheet.gd -- --out=/tmp/cinturoes.png


class Plate:
	extends Control
	var logo: Texture2D

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#E9E9EC"))
		var c := size * 0.5
		ChampBelt.draw_strap(self, Vector2(0, c.y), Vector2(size.x, c.y), size.y * 0.2, size.y)
		ChampBelt.draw_side_plate(self, Vector2(size.x * 0.1, c.y), size.y * 0.12, 0.0)
		ChampBelt.draw_side_plate(self, Vector2(size.x * 0.9, c.y), size.y * 0.12, 0.0)
		ChampBelt.draw_plate(self, c, size.y * 0.4, 0.0, logo)


func _init() -> void:
	var out := "/tmp/cinturoes.png"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var bg := ColorRect.new()
	bg.color = Color("#1A1B20")
	bg.size = Vector2(4000, 4000)
	root.add_child(bg)
	for i in 2:
		var p := Plate.new()
		p.logo = OrgMarks.ufc(true) if i == 0 else null
		p.position = Vector2(10 + i * 420, 10)
		p.size = Vector2(400, 260)
		root.add_child(p)
	var x := 10.0
	for sz: float in [64.0, 128.0, 240.0]:
		for m in 2:
			var holder := ColorRect.new()
			holder.color = Color("#4A4641")
			holder.position = Vector2(x, 300)
			holder.size = Vector2(sz, sz)
			root.add_child(holder)
			var b := ChampBelt.new()
			b.logo = OrgMarks.ufc(true)
			b.mirror = m == 1
			holder.add_child(b)
			b.size = Vector2(sz, sz)
			x += sz + 10.0
	process_frame.connect(func():
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png(out)
		print("ok ", out)
		quit(), CONNECT_ONE_SHOT)
