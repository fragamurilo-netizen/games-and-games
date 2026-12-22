extends SceneTree
## Catálogo dos desenhos de tatuagem (InkArt) em pele lisa, grandes, para conferir o traço.
## xvfb-run -a -s "-screen 0 2400x2400x24" godot --path . --resolution 1800x1300 --script res://tools/ink_motifs_sheet.gd -- --out=/tmp/m.png

class Sheet extends Node2D:
	var cells: Array = []
	func _draw() -> void:
		for c: Dictionary in cells:
			var rect: Rect2 = c["r"]
			draw_rect(rect, Color("#D9A887"))
			var h: float = c["h"]
			var o: Vector2 = rect.get_center()
			for it: Dictionary in c["items"]:
				var k := int(it["k"])
				var m: Color = InkArt.INK_MULT[int(it["c"])]
				var col := Color(0.85 * m.r, 0.66 * m.g, 0.53 * m.b)
				if k == InkArt.STROKE:
					var p: PackedVector2Array = it["p"]
					var ws: PackedFloat32Array = it["w"]
					for i in p.size() - 1:
						draw_line(o + p[i] * h, o + p[i + 1] * h, col, maxf(0.8, ws[i] * h), true)
				elif k == InkArt.FILL:
					var q := PackedVector2Array()
					for v: Vector2 in it["p"]:
						q.append(o + v * h)
					if not Geometry2D.triangulate_polygon(q).is_empty():
						draw_colored_polygon(q, Color(col, float(it["a"]) * 0.9))
				else:
					var rr: Vector2 = it["r"]
					draw_set_transform(o + (it["o"] as Vector2) * h, 0.0, Vector2(1.0, rr.y / maxf(0.001, rr.x)))
					for j in 4:
						draw_circle(Vector2.ZERO, rr.x * h * (1.0 - j * 0.22), Color(col, float(it["a"]) * 0.2))
					draw_set_transform(Vector2.ZERO)
			draw_string(ThemeDB.fallback_font, rect.position + Vector2(6, 16), String(c["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.BLACK)

func _initialize() -> void:
	var out := "/tmp/motivos.png"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var sh := Sheet.new()
	var names := ["dagger", "anchor", "snake", "sun", "geo", "web", "script", "rose", "skull", "lion", "tribal", "mandala", "clock", "compass", "swallow", "star", "cross", "waves", "barbed", "heart", "crown", "leaves", "rosary", "roman"]
	var px := 280.0
	var i := 0
	for n: String in names:
		var zone := "pec" if n not in ["tribal", "waves", "barbed"] else "sleeve"
		var rect := Rect2(6 + (i % 6) * (px + 6), 6 + (i / 6) * (px + 6), px, px)
		sh.cells.append({"r": rect, "h": px * 0.4, "name": n, "items": InkArt.motif({"z": zone, "m": n, "sd": 11 + i, "sx": 1.0, "col": n in ["rose", "swallow", "heart"]})})
		i += 1
	for n: String in ["wings", "eagle", "blackletter"]:
		var rect := Rect2(6, 6 + (i / 6 + (1 if n != "wings" else 0) * 0) * (px + 6), px * 6 + 30, px * 0.6)
		rect.position.y = 6 + 4 * (px + 6) + ["wings", "eagle", "blackletter"].find(n) * (px * 0.6 + 6)
		sh.cells.append({"r": rect, "h": px * 0.25, "name": n, "items": InkArt.motif({"z": "chest", "m": n, "sd": 5, "asp": 6.0})})
	if "--murais" in OS.get_cmdline_user_args():
		# 3.64: as peças fechadas em cada lugar do corpo, com várias sementes.
		sh.cells.clear()
		i = 0
		for row: Array in [["sleeve", 0.5], ["forearm", 0.45], ["pec", 1.0], ["chest", 2.3]]:
			for k in 6:
				var w := 290.0 if row[0] != "chest" else 590.0
				if row[0] == "chest" and k >= 3:
					continue
				var rect := Rect2(6 + k * (w + 6), 6 + i * 300, w, 294)
				sh.cells.append({"r": rect, "h": 132.0, "name": "%s %d" % [row[0], k],
					"items": InkArt.motif({"z": row[0], "m": "muralc" if k % 3 == 2 else "mural", "sd": 31 + k * 7 + i, "asp": row[1], "col": true})})
			i += 1
		i = 0
		for n: String in ["portrait", "virgin", "band", "tribal"]:
			sh.cells.append({"r": Rect2(6 + i * 296, 1206, 290, 290), "h": 125.0, "name": n, "items": InkArt.motif({"z": "pec", "m": n, "sd": 4, "asp": 1.0})})
			i += 1
	root.add_child(sh)
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png(out)
	print("ok ", out)
	quit()
