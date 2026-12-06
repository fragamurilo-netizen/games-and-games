class_name OrgBadge
extends Control
## Emblema de uma organização (ver Promotions.identity): a forma (octógono, escudo, losango,
## estrela, círculo, hexágono) na cor principal, borda na segunda cor e a sigla por cima.

var ident: Dictionary = {}


static func make(id: Dictionary, size_px: float = 44.0) -> OrgBadge:
	var b := OrgBadge.new()
	b.ident = id
	b.custom_minimum_size = Vector2(size_px * 1.25, size_px)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


static func shape_points(shape: String, c: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	match shape:
		"octogono":
			for i in 8:
				var a := TAU * (float(i) + 0.5) / 8.0
				pts.append(c + Vector2(cos(a), sin(a)) * r)
		"hexagono":
			for i in 6:
				var a := TAU * float(i) / 6.0
				pts.append(c + Vector2(cos(a) * 1.12, sin(a)) * r)
		"losango":
			pts = PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 1.2, 0), c + Vector2(0, r), c + Vector2(-r * 1.2, 0)])
		"escudo":
			pts = PackedVector2Array([c + Vector2(-r, -r * 0.85), c + Vector2(r, -r * 0.85), c + Vector2(r, r * 0.1), c + Vector2(0, r), c + Vector2(-r, r * 0.1)])
		"estrela":
			for i in 10:
				var a := TAU * float(i) / 10.0 - PI * 0.5
				var rr := r if i % 2 == 0 else r * 0.55
				pts.append(c + Vector2(cos(a) * 1.1, sin(a)) * rr)
		_:
			for i in 20:
				var a := TAU * float(i) / 20.0
				pts.append(c + Vector2(cos(a) * 1.15, sin(a)) * r)
	return pts


func _draw() -> void:
	if ident.is_empty():
		return
	var c1: Color = ident.get("c1", Color("#C8102E"))
	var c2: Color = ident.get("c2", Color("#101216"))
	var r := minf(size.x / 1.25, size.y) * 0.5
	var c := size * 0.5
	var outer := shape_points(String(ident.get("shape", "octogono")), c, r)
	var inner := shape_points(String(ident.get("shape", "octogono")), c, r * 0.84)
	draw_colored_polygon(outer, c2)
	draw_colored_polygon(inner, c1)
	var logo := I18n.t(String(ident.get("logo", "")))
	if logo == "":
		return
	var font := get_theme_default_font()
	var fs := int(r * 0.9)
	while fs > 6 and font.get_string_size(logo, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > r * 2.0:
		fs -= 1
	var tw := font.get_string_size(logo, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var ink := Color.WHITE if c1.get_luminance() < 0.6 else Color("#101216")
	draw_string(font, Vector2(c.x - tw * 0.5, c.y + fs * 0.36), logo, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
