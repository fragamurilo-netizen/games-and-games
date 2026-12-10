extends SceneTree
## Grava os PNG da marca a partir do emblema desenhado em código (GameEmblem, 1.54): o emblema da
## abertura e do menu, o ícone antigo (512 e 192, com fundo e cantos), o ícone adaptável do Android
## (frente, fundo e uma cor só) e a imagem da abertura.
## godot --headless --path . --script res://tools/gera_emblema.gd [-- --out=assets/brand]
## Depois rode `godot --headless --path . --import` para o Godot reimportar.

var out := "res://assets/brand"


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	# O emblema ocupa o raio dado (em px) num quadro de `size`.
	_emblem(768, 768.0 * 0.47).save_png(out + "/emblema.png")
	_emblem(1024, 1024.0 * 0.20).save_png(out + "/abertura.png")
	_emblem(432, 432.0 * 0.275).save_png(out + "/icone_frente_432.png")
	_mono(432, 432.0 * 0.275).save_png(out + "/icone_mono_432.png")
	_backdrop(432, false).save_png(out + "/icone_fundo_432.png")
	_legacy(512).save_png(out + "/icone.png")
	_legacy(192).save_png(out + "/icone_192.png")
	print("ok ", out)
	quit()


## O SVG de 512 com raio de fora GameEmblem.R, posto no centro de um quadro `size` com raio `radius`.
func _render(svg: String, size: int, radius: float) -> Image:
	var scale := radius / (GameEmblem.R + 8.0)
	var img := Image.new()
	img.load_svg_from_string(svg, scale)
	img.convert(Image.FORMAT_RGBA8)
	var canvas := Image.create(size, size, false, Image.FORMAT_RGBA8)
	canvas.fill(Color(0, 0, 0, 0))
	var at := Vector2i(int(round(size * 0.5 - img.get_width() * 0.5)), int(round(size * 0.5 - img.get_height() * 0.5)))
	canvas.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), at)
	return canvas


func _emblem(size: int, radius: float) -> Image:
	return _render(GameEmblem.svg(false), size, radius)


## Uma cor só: aro, lua e punho brancos, com uma folga transparente em volta do punho.
func _mono(size: int, radius: float) -> Image:
	var base := _render(GameEmblem.svg(true), size, radius)
	var gap := _render(GameEmblem.fist_mask_svg(22.0), size, radius)
	var fist := _render(GameEmblem.fist_mask_svg(0.0), size, radius)
	for y in size:
		for x in size:
			var a := base.get_pixel(x, y).a * (1.0 - gap.get_pixel(x, y).a)
			a = maxf(a, fist.get_pixel(x, y).a)
			base.set_pixel(x, y, Color(1, 1, 1, a))
	return base


## Fundo escuro com a luz no meio (o mesmo da abertura), com ou sem os cantos arredondados.
func _backdrop(size: int, rounded: bool) -> Image:
	var r := "%.1f" % (size * 0.22) if rounded else "0"
	var svg := ('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d"><defs><radialGradient id="b" cx="0.5" cy="0.42" r="0.78">' % [size, size]
		+ '<stop offset="0" stop-color="#232A3A"/><stop offset="1" stop-color="#0B0C0F"/></radialGradient></defs>'
		+ '<rect x="0" y="0" width="%d" height="%d" rx="%s" fill="url(#b)"/></svg>' % [size, size, r])
	var img := Image.new()
	img.load_svg_from_string(svg, 1.0)
	img.convert(Image.FORMAT_RGBA8)
	return img


func _legacy(size: int) -> Image:
	var bg := _backdrop(size, true)
	var e := _emblem(size, size * 0.4)
	# Sombra embaixo do emblema.
	var sh := Image.create(size, size, false, Image.FORMAT_RGBA8)
	sh.fill(Color(0, 0, 0, 0))
	var off := int(round(size * 0.018))
	for y in size:
		for x in size:
			var sy := y - off
			if sy >= 0:
				var a := e.get_pixel(x, sy).a
				if a > 0.0:
					sh.set_pixel(x, y, Color(0, 0, 0, a * 0.55))
	bg.blend_rect(sh, Rect2i(0, 0, size, size), Vector2i.ZERO)
	bg.blend_rect(e, Rect2i(0, 0, size, size), Vector2i.ZERO)
	return bg
