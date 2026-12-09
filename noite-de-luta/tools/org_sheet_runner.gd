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
	var series := ["Amazônia Fight", "Kingdom Cage", "Tenka Fighting", "Great Wall Fight", "Siam Cage", "Jaula Azteca", "Kavkaz League", "Naija Cage"]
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
		var s := String(series[i])
		var c1 := Color(String(Promotions.PALETTE[i % Promotions.PALETTE.size()]))
		var c2 := Color("#101216") if i % 3 != 0 else Color("#F1F0EC")
		var frame := String(OrgEmblems.LEAGUE_FRAMES[i % OrgEmblems.LEAGUE_FRAMES.size()])
		_put(sheet, OrgEmblems.league_texture(OrgEmblems.series_icon(s), frame, c1, c2, px), Vector2i(pad + i * (w + pad), pad + 2 * (px + pad)))
	for i in OrgEmblems.LEAGUE_FRAMES.size():
		var pair: Array = WorldGenerator.TEAM_COLORS[(i * 3 + 1) % WorldGenerator.TEAM_COLORS.size()]
		_put(sheet, OrgEmblems.league_texture(String(GymLogo.ICONS[i * 4]), String(OrgEmblems.LEAGUE_FRAMES[i]), Color(String(pair[0])), Color(String(pair[1])), px), Vector2i(pad + i * (w + pad), pad + 3 * (px + pad)))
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
