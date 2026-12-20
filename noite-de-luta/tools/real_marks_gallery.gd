extends SceneTree
## Conferência de todas as fichas. Da esquerda para a direita, as cores do
## diretório, a versão para TV escura e a impressão usada na lona clara.
## godot --script res://tools/real_marks_gallery.gd -- /tmp/galeria.png

class Sheet extends Control:
	var cards: Array = []

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#11151C"))
		for i in cards.size():
			var entry: Dictionary = cards[i]
			var p := Vector2(4 + 328 * (i % 5), 4 + 138 * int(i / 5))
			draw_rect(Rect2(p, Vector2(322, 132)), Color("#222935"))
			draw_string(ThemeDB.fallback_font, p + Vector2(12, 23), entry.label,
				HORIZONTAL_ALIGNMENT_LEFT, 300, 15, Color("#F3F6FB"))
			for j in 3:
				var box := Rect2(p + Vector2(6 + 105 * j, 33), Vector2(100, 92))
				draw_rect(box, entry.bg[j])
				var pair: Array = entry.pairs[j]
				var tex: Texture2D = pair[0]
				var s := tex.get_size()
				s *= minf(92.0 / s.x, 76.0 / s.y)
				draw_texture_rect(tex, Rect2(box.get_center() - 0.5 * s, s), false, pair[1])


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1644, 1248)
	var grid := Sheet.new()
	grid.size = Vector2(root.size)
	var orgs: Dictionary = RealOrgs.doc().orgs
	var fails := 0
	var drawn := 0
	for nm: String in orgs:
		var entry: Dictionary = orgs[nm]
		var tv := Color("#10131C")
		var paper := Color("#F2F4F6")
		var versions := [[RealOrgs.logo(entry), Color.WHITE], RealOrgs.logo_on(entry, tv), RealOrgs.canvas_logo(entry)]
		var mirror := MirrorBrands.sheet(entry)
		var ok := RealOrgs.has_logo(entry) and RealOrgs.logo(entry, "branco") != null and RealOrgs.icon(entry) != null
		ok = ok and RealOrgs.has_logo(mirror) and RealOrgs.logo(mirror) == MirrorMarks.texture(entry.id)
		for pair: Array in versions:
			ok = ok and pair.size() == 2 and pair[0] != null and pair[0].get_width() > 0
		if not ok:
			printerr("Marca inválida em ", nm)
			fails += 1
			continue
		if entry.id in RealOrgs.LETTERING.IDS:
			drawn += 1
		grid.cards.append({"label": nm, "bg": [RealOrgs.logo_ground(entry), tv, paper], "pairs": versions})
	print("Fichas ", orgs.size(), " | personalizadas ", drawn, " | falhas ", fails)
	if DisplayServer.get_name() != "headless":
		root.add_child(grid)
		for i in 4:
			await process_frame
		var args := OS.get_cmdline_user_args()
		var path := args[0] if not args.is_empty() else "user://marcas.png"
		if root.get_texture().get_image().save_png(path) != OK:
			fails += 1
		print(path)
	grid.free()
	quit(0 if fails == 0 and orgs.size() >= 45 else 1)
