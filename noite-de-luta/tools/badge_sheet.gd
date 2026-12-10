extends SceneTree
## Logos das academias (1.29; logos desenhados na 1.50): as equipes de um mundo novo, grandes (96 px), médias (56) e
## pequenas (32), nos seis formatos.
## xvfb-run -a -s "-screen 0 1400x900x24" godot --path . --resolution 1300x860 --script res://tools/badge_sheet.gd -- --out=/tmp/logos.png


func _init() -> void:
	var out := "/tmp/logos.png"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var bg := ColorRect.new()
	bg.color = Color("#141519")
	bg.size = Vector2(4000, 4000)
	root.add_child(bg)
	var w := WorldGenerator.generate(4242)
	var teams: Array = w.teams.values()
	teams.sort_custom(func(a: Team, b: Team) -> bool: return a.id < b.id)
	var x := 16.0
	var y := 16.0
	var i := 0
	for t: Team in teams.slice(0, 24):
		# As seis molduras em rodízio (1.50).
		t.logo_style = i % GymLogo.STYLES.size()
		for sz: float in [128.0, 56.0, 28.0]:
			var b := TeamBadge.new()
			b.team = t
			b.size = Vector2(sz, sz)
			b.position = Vector2(x + (0.0 if sz == 128.0 else (134.0 if sz == 56.0 else 194.0)), y + (0.0 if sz == 128.0 else 20.0))
			b.theme = load("res://assets/theme/main_theme.tres")
			root.add_child(b)
		var l := Label.new()
		l.text = t.name
		l.position = Vector2(x, y + 130)
		l.add_theme_font_size_override(&"font_size", 12)
		root.add_child(l)
		i += 1
		x += 240.0
		if x > 1200.0:
			x = 16.0
			y += 160.0
	process_frame.connect(func():
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png(out)
		print("ok ", out)
		quit(), CONNECT_ONE_SHOT)
