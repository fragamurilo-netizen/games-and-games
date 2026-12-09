extends SceneTree
## Emblemas dos circuitos (1.25): cada um grande, no tamanho do selo (44 px) e no do placar, com
## a palavra da marca na letra da casa, mais a versão de uma cor só (lona e marca d'água).
## xvfb-run -a -s "-screen 0 1400x800x24" godot --path . --resolution 1300x700 --script res://tools/org_sheet.gd -- --out=/tmp/emblemas.png


class Sheet:
	extends Control

	func _draw() -> void:
		var x := 20.0
		for k: String in OrgEmblems.KEYS:
			var o: Dictionary = Promotions.ORGS[k]
			var c1 := Color(String(o["c1"]))
			var c2 := Color(String(o["c2"]))
			OrgEmblems.draw(self, k, Vector2(x + 80, 100), 76.0, c1, c2)
			OrgEmblems.draw(self, k, Vector2(x + 30, 240), 22.0, c1, c2)
			OrgEmblems.draw(self, k, Vector2(x + 80, 240), 11.0, c1, c2)
			draw_rect(Rect2(x + 105, 220, 60, 40), c1.darkened(0.5))
			OrgEmblems.draw(self, k, Vector2(x + 135, 240), 16.0, c1, c2, Color(1, 1, 1, 0.8))
			var f := OrgEmblems.font(k)
			var wd := OrgEmblems.word(k)
			var fs := 26
			while fs > 8 and f.get_string_size(wd, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > 170:
				fs -= 1
			draw_string(f, Vector2(x, 310), wd, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
			x += 180.0


func _init() -> void:
	var out := "/tmp/emblemas.png"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var bg := ColorRect.new()
	bg.color = Color("#1A1B20")
	bg.size = Vector2(4000, 4000)
	root.add_child(bg)
	var s := Sheet.new()
	s.size = Vector2(1300, 400)
	root.add_child(s)
	var y := 340.0
	var x := 20.0
	for k: String in OrgEmblems.KEYS:
		var o: Dictionary = Promotions.ORGS[k]
		var b := OrgBadge.make({"key": k, "c1": Color(String(o["c1"])), "c2": Color(String(o["c2"])), "logo": String(o.get("logo", "")), "shape": String(o["shape"])}, 44.0)
		b.position = Vector2(x, y)
		b.size = b.custom_minimum_size
		root.add_child(b)
		x += 180.0
	process_frame.connect(func():
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png(out)
		print("ok ", out)
		quit(), CONNECT_ONE_SHOT)
