extends RefCounted
## Lógica do tools/promo_sheet.gd (carregada depois do primeiro quadro, com os autoloads prontos).

const GENERIC := ["Curitiba Fight Night", "Arena Recife", "Desafio Lima", "Porto Combat", "Cage Series Tampa", "Noite de Gala Lisboa"]


func run(args: PackedStringArray) -> void:
	var out := "/tmp/promos.png"
	var px := 160
	var dark := false
	for a in args:
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--px="):
			px = int(a.substr(5))
		elif a == "--dark":
			dark = true
	var names: Array = []
	var np: Dictionary = DataDB.mma()["national_promos"]
	for nat: String in np:
		if nat.begins_with("_"):
			continue
		for pr: Array in np[nat]:
			names.append(String(pr[0]))
	names.append_array(GENERIC)
	var w := int(px * 1.2)
	var pad := 14
	var cols := 7
	var rows := int(ceil(float(names.size()) / float(cols)))
	var sheet := Image.create((w + pad) * cols + pad, (px + pad) * rows + pad, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("#17181C") if dark else Color("#EFEFEF"))
	for i in names.size():
		var ident := {"key": "reg", "name": names[i], "mark": Promotions.series_mark(String(names[i]))}
		var tex := OrgEmblems.series_texture(ident, px)
		var at := Vector2i(pad + (i % cols) * (w + pad), pad + (i / cols) * (px + pad))
		if tex == null:
			print("sem textura: ", names[i])
			continue
		var img := tex.get_image()
		img.clear_mipmaps()
		img.convert(Image.FORMAT_RGBA8)
		sheet.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), at)
	sheet.save_png(out)
	print("ok ", out, " ", names.size())
