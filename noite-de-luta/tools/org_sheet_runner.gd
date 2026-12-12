extends RefCounted
## Lógica do tools/org_sheet.gd (carregada depois do primeiro quadro, com os autoloads prontos).


func run(args: PackedStringArray) -> void:
	var out := "/tmp/orgs.png"
	var px := 200
	for a in args:
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--px="):
			px = int(a.substr(5))
	var w := int(px * 1.2)
	var pad := 12
	var cols := OrgEmblems.KEYS.size()
	var series := ["Amazônia Fight", "Kingdom Cage", "Tenka Fighting", "Curitiba Fight Night", "Arena Recife", "Desafio Lima", "Cage Series Tampa", "Noite de Gala Porto"]
	var rows := 4
	var sheet := Image.create((w + pad) * cols + pad, (px + pad) * rows + pad, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("#E9E9E9"))
	for i in cols:
		var k := String(OrgEmblems.KEYS[i])
		var o: Dictionary = Promotions.ORGS[k]
		var c1 := Color(String(o["c1"]))
		var c2 := Color(String(o["c2"]))
		_put(sheet, OrgEmblems.texture(k, px, c1, c2), Vector2i(pad + i * (w + pad), pad))
		var dark := Image.create(w, px, false, Image.FORMAT_RGBA8)
		dark.fill(Color("#3A2A22"))
		var mono := OrgEmblems.texture(k, px, c1, c2, true).get_image()
		mono.convert(Image.FORMAT_RGBA8)
		for y in mono.get_height():
			for x in mono.get_width():
				var p := mono.get_pixel(x, y)
				mono.set_pixel(x, y, Color(1, 1, 1, p.a * 0.5))
		dark.blend_rect(mono, Rect2i(Vector2i.ZERO, mono.get_size()), Vector2i.ZERO)
		sheet.blit_rect(dark, Rect2i(Vector2i.ZERO, dark.get_size()), Vector2i(pad + i * (w + pad), pad + (px + pad)))
	for i in series.size():
		var nm := String(series[i])
		var hsh := absi(nm.hash())
		var ident := {"name": nm, "logo": Promotions._initials(nm), "c1": Color(String(Promotions.PALETTE[hsh % Promotions.PALETTE.size()])),
			"c2": Color("#101216") if hsh % 3 != 0 else Color("#F1F0EC"), "shape": String(Promotions.SHAPES[(hsh / 7) % Promotions.SHAPES.size()])}
		_put(sheet, OrgEmblems.series_texture(ident, px), Vector2i(pad + i * (w + pad), pad + 2 * (px + pad)))
	for i in GymLogo.ORG_STYLES.size():
		var pair: Array = WorldGenerator.TEAM_COLORS[(i * 3 + 1) % WorldGenerator.TEAM_COLORS.size()]
		_put(sheet, OrgEmblems.mark_texture(["LT", "LBF", "ACE", "NOVA"][i], GymLogo.league_frame(String(GymLogo.ORG_STYLES[i])), Color(String(pair[0])), Color(String(pair[1])), px), Vector2i(pad + i * (w + pad), pad + 3 * (px + pad)))
	for i in 2:
		var ident := {"key": "rival" if i == 0 else "reality", "logo": "LR" if i == 0 else "CASA",
			"c1": Color("#C9A227") if i == 0 else Color("#173179"), "c2": Color("#101216") if i == 0 else Color.WHITE}
		_put(sheet, OrgLook.mark(OrgLook.of(ident), px), Vector2i(pad + (4 + i) * (w + pad), pad + 3 * (px + pad)))
	for i in 2:
		var logo := OrgMarks.ufc(i == 1)
		if logo == null:
			continue
		var tile := Image.create(w, px, false, Image.FORMAT_RGBA8)
		tile.fill(Color("#131416") if i == 1 else Color("#F3F3F3"))
		var img := logo.get_image()
		img.convert(Image.FORMAT_RGBA8)
		img.resize(int(w * 0.82), int(w * 0.82 / OrgMarks.aspect(logo)), Image.INTERPOLATE_LANCZOS)
		tile.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), (tile.get_size() - img.get_size()) / 2)
		sheet.blit_rect(tile, Rect2i(Vector2i.ZERO, tile.get_size()), Vector2i(pad + (6 + i) * (w + pad), pad + 3 * (px + pad)))
	sheet.save_png(out)
	print("ok ", out)


func _put(sheet: Image, tex: Texture2D, at: Vector2i) -> void:
	if tex == null:
		print("sem textura em ", at)
		return
	var img := tex.get_image()
	img.clear_mipmaps()
	img.convert(Image.FORMAT_RGBA8)
	sheet.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), at)
