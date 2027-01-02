extends SceneTree
## Folha de conferência dos logos (LogoArt): símbolos, molduras, montagens, ideias e tamanhos.
##   godot --path . --script res://tools/logo_folha.gd -- --out=/tmp/logos

const HOUSES := [["Lobos do Norte", "LDN", "Manaus", "#14213d", "#fca311"], ["Academia Vila Forte", "AVF", "São Paulo", "#b0141c", "#f5f0e6"], ["Tigers Gym", "TG", "", "#f2b705", "#16171b"],
	["Nova Era", "NE", "Rio de Janeiro", "#0d3b2e", "#e6d9b0"], ["Molot", "MLT", "Kazan", "#e8e4da", "#1c1d22"]]
var out := "/tmp/logos"


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out)
	var at := Time.get_ticks_msec()
	_grid("simbolos", LogoSymbols.options().map(func(o: Array) -> Image: return LogoDesign.symbol_tile(o[0]).get_image()), 17, 96, Color("#4a4d57"))
	var vf := casa(1)
	_grid("molduras", LogoArt.FRAMES.keys().map(func(k: String) -> Image: return LogoArt.image({"moldura": k, "simbolo": "lobo"}, casa(0), 200)), 8, 200)
	_grid("aneis", LogoArt.FRAMES.keys().map(func(k: String) -> Image: return LogoArt.image({"moldura": k, "montagem": "selo", "simbolo": "tigre", "segunda": "cidade"}, casa(3), 200)), 8, 200)
	var rows := []
	for l: Array in LogoArt.LAYOUTS:
		for i in 5:
			rows.append(LogoArt.image({"montagem": l[0], "segunda": "cidade", "simbolo": ["lobo", "gorila", "tigre", "espadas", "martelo"][i], "moldura": ["escudo", "circulo", "octogono", "nenhuma", "hexagono"][i]}, casa(i), 220))
	_grid("montagens", rows, 5, 220)
	_grid("prontas", LogoDesign.presets().map(func(p: Array) -> Image: return LogoArt.image(p[2], vf, 220)), 7, 220)
	for i in 3:
		_grid("ideias%d" % i, LogoDesign.suggest(casa(i * 2), 18, i).map(func(d: Dictionary) -> Image: return LogoArt.image(d, casa(i * 2), 220)), 6, 220)
	var parts := []
	for k: String in ["borda", "campo", "fita", "efeito", "acabamento", "estampa", "letra"]:
		for o: Array in DesignSpec.field(LogoDesign.fields(), k).ops:
			parts.append(LogoArt.image({k: o[0]}, casa(0), 180))
	for e: Array in LogoArt.EXTRAS:
		parts.append(LogoArt.image({"enfeites": [e[0]]}, casa(0), 180))
	_grid("partes", parts, 10, 180)
	var small := []
	for px: int in [24, 32, 48, 64, 96]:
		for p: Array in LogoDesign.presets().slice(0, 14):
			var img := LogoArt.image(p[2], vf, px, LogoArt.level(px))
			small.append(img)
	_grid("pequenos", small, 14, 100)
	var mono := []
	for p: Array in LogoDesign.presets().slice(0, 14):
		mono.append(LogoArt.texture(p[2], vf, 200, 2, true, true).get_image())
	_grid("brancos", mono, 7, 200)
	print("folhas em %s, %d ms" % [out, Time.get_ticks_msec() - at])
	quit()


static func casa(i: int) -> Dictionary:
	var h: Array = HOUSES[i]
	return {"nome": h[0], "sigla": h[1], "cidade": h[2], "c1": Color(h[3]), "c2": Color(h[4])}


func _grid(name_: String, pics: Array, cols: int, cell: int, ground := Color("#5d616c")) -> void:
	var step := cell + 8
	var sheet := Image.create_empty(cols * step, ceili(pics.size() / float(cols)) * step, false, Image.FORMAT_RGBA8)
	sheet.fill(ground)
	for i in pics.size():
		var p: Image = pics[i]
		if p == null:
			continue
		if p.get_width() > cell:
			p.resize(cell, cell * p.get_height() / p.get_width(), Image.INTERPOLATE_LANCZOS)
		p.convert(Image.FORMAT_RGBA8)
		sheet.blend_rect(p, Rect2i(Vector2i.ZERO, p.get_size()), Vector2i((i % cols) * step + 4 + (cell - p.get_width()) / 2, (i / cols) * step + 4 + (cell - p.get_height()) / 2))
	sheet.save_png(out + "/" + name_ + ".png")
