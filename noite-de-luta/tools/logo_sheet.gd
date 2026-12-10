extends SceneTree
## Folha dos logos das academias (1.50): os 16 símbolos nas 6 molduras, com pares de cor do
## sorteio. Só o desenho (sem as letras, que o TeamBadge escreve por cima). Roda com --headless.
## godot --headless --path . --script res://tools/logo_sheet.gd -- --out=/tmp/logos.png [--px=160] [--style=selo]


func _init() -> void:
	var out := "/tmp/logos.png"
	var px := 160
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--px="):
			px = int(a.substr(5))
		elif a.begins_with("--style="):
			only = a.substr(8)
	var styles: Array = GymLogo.STYLES if only == "" else [only]
	var cols := GymLogo.ICONS.size() if only == "" else 8
	var rows := styles.size() if only == "" else 2
	var pad := 10
	var sheet := Image.create((px + pad) * cols + pad, (px + pad) * rows + pad, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("#E9E9E9"))
	for si in styles.size():
		for ii in GymLogo.ICONS.size():
			var pair: Array = WorldGenerator.TEAM_COLORS[(ii + si * 3) % WorldGenerator.TEAM_COLORS.size()]
			var img := Image.new()
			img.load_svg_from_string(GymLogo.svg(String(GymLogo.ICONS[ii]), String(styles[si]), Color(String(pair[0])), Color(String(pair[1]))), float(px) / 200.0)
			img.convert(Image.FORMAT_RGBA8)
			var cx := ii % cols
			var cy := si + (ii / cols if only != "" else 0)
			sheet.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(pad + cx * (px + pad), pad + cy * (px + pad)))
	sheet.save_png(out)
	print("ok ", out)
	quit()
