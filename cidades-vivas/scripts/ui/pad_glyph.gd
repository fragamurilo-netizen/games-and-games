class_name PadGlyph
extends Control
## Ícone de um botão do controle, desenhado (sem imagem): botões de face, gatilhos, ombros,
## analógicos e direcional. O rótulo segue o estilo do controle em uso (Pad.style).
##
## ids: a b x y (posição: embaixo, direita, esquerda, em cima), lb rb lt rt, ls rs (clique),
## lstick rstick lsx (analógico mexendo), du dd dl dr dv dh (direcional), start back touch.

const PS_COLORS := {"a": Color("8fb8ff"), "b": Color("ff7a7a"), "x": Color("f39bd6"), "y": Color("4fd6a0")}
const XB_COLORS := {"a": Color("5fd068"), "b": Color("ff5f5f"), "x": Color("4f9dff"), "y": Color("ffd34f")}

var id := "a"
var font: Font
var col := Color(1, 1, 1, 0.92)


static func make(glyph_id: String, f: Font, h := 30.0) -> PadGlyph:
	var g := PadGlyph.new()
	g.id = glyph_id
	g.font = f
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var w := h
	if glyph_id in ["lb", "rb", "lt", "rt"]:
		w = h * 1.55
	elif glyph_id in ["start", "back", "touch"]:
		w = maxf(h * 1.6, float(Pad.label(glyph_id).length()) * h * 0.42 + h * 0.6)
	g.custom_minimum_size = Vector2(w, h)
	return g


func _draw() -> void:
	var s := size
	var c := s * 0.5
	var r := minf(s.x, s.y) * 0.5 - 1.5
	match id:
		"a", "b", "x", "y":
			_face(c, r)
		"lb", "rb":
			draw_style_box(_box(6.0), Rect2(Vector2(1, s.y * 0.18), Vector2(s.x - 2, s.y * 0.64)))
			_text(Pad.label(id), c)
		"lt", "rt":
			var poly := PackedVector2Array([Vector2(3, s.y - 2), Vector2(3, s.y * 0.35), Vector2(s.x * 0.3, 2),
				Vector2(s.x * 0.7, 2), Vector2(s.x - 3, s.y * 0.35), Vector2(s.x - 3, s.y - 2)])
			draw_colored_polygon(poly, Color(1, 1, 1, 0.08))
			poly.append(poly[0])
			draw_polyline(poly, col, 2.0, true)
			_text(Pad.label(id), c + Vector2(0, s.y * 0.08))
		"ls", "rs":
			draw_circle(c, r, Color(1, 1, 1, 0.08))
			draw_arc(c, r, 0, TAU, 32, col, 2.0, true)
			draw_arc(c, r * 0.62, 0, TAU, 24, Color(col, 0.45), 1.5, true)
			_text(Pad.label(id), c, 0.78)
		"lstick", "rstick", "lsx":
			draw_circle(c, r, Color(1, 1, 1, 0.08))
			draw_arc(c, r, 0, TAU, 32, col, 2.0, true)
			draw_circle(c, r * 0.36, col)
			var dirs := [Vector2.LEFT, Vector2.RIGHT] if id == "lsx" else [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]
			for d: Vector2 in dirs:
				_arrow(c + d * r * 0.7, d, r * 0.2)
			if id == "rstick":
				_text("R", c, 0.6, Color(0, 0, 0, 0.85))
			else:
				_text("L", c, 0.6, Color(0, 0, 0, 0.85))
		"du", "dd", "dl", "dr", "dv", "dh":
			_dpad(c, r)
		"start", "back", "touch":
			draw_style_box(_box(s.y * 0.5), Rect2(Vector2(1, s.y * 0.15), Vector2(s.x - 2, s.y * 0.7)))
			_text(Pad.label(id), c, 0.62)
		_:
			_text(id.to_upper(), c)


func _face(c: Vector2, r: float) -> void:
	var tint := col
	if Pad.style == "ps":
		tint = PS_COLORS.get(id, col)
	elif Pad.style == "xbox":
		tint = XB_COLORS.get(id, col)
	draw_circle(c, r, Color(1, 1, 1, 0.08))
	draw_arc(c, r, 0, TAU, 32, col, 2.0, true)
	if Pad.style != "ps":
		_text(Pad.label(id), c, 0.9, tint)
		return
	var k := r * 0.48
	match id:
		"a":
			draw_line(c + Vector2(-k, -k), c + Vector2(k, k), tint, 2.6, true)
			draw_line(c + Vector2(-k, k), c + Vector2(k, -k), tint, 2.6, true)
		"b":
			draw_arc(c, k * 1.05, 0, TAU, 24, tint, 2.4, true)
		"x":
			draw_rect(Rect2(c - Vector2(k, k) * 0.9, Vector2(k, k) * 1.8), tint, false, 2.4)
		"y":
			var t := PackedVector2Array([c + Vector2(0, -k * 1.1), c + Vector2(k * 1.05, k * 0.75), c + Vector2(-k * 1.05, k * 0.75), c + Vector2(0, -k * 1.1)])
			draw_polyline(t, tint, 2.4, true)


func _dpad(c: Vector2, r: float) -> void:
	var w := r * 0.7
	var hot := {"du": [Vector2.UP], "dd": [Vector2.DOWN], "dl": [Vector2.LEFT], "dr": [Vector2.RIGHT],
		"dv": [Vector2.UP, Vector2.DOWN], "dh": [Vector2.LEFT, Vector2.RIGHT]}
	for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		var on: bool = d in (hot[id] as Array)
		var arm_c := c + d * w
		draw_rect(Rect2(arm_c - Vector2(w, w) * 0.5, Vector2(w, w)), col if on else Color(1, 1, 1, 0.3))
	draw_rect(Rect2(c - Vector2(w, w) * 0.5, Vector2(w, w)), Color(1, 1, 1, 0.3))


func _arrow(p: Vector2, d: Vector2, k: float) -> void:
	var n := Vector2(-d.y, d.x)
	draw_colored_polygon(PackedVector2Array([p + d * k, p - d * k * 0.4 + n * k * 0.8, p - d * k * 0.4 - n * k * 0.8]), col)


func _box(radius: float) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = Color(1, 1, 1, 0.08)
	b.border_color = col
	b.set_border_width_all(2)
	b.set_corner_radius_all(int(radius))
	b.anti_aliasing = true
	return b


func _text(t: String, c: Vector2, scale := 0.72, tint := Color(-1, 0, 0)) -> void:
	var f := font if font else ThemeDB.fallback_font
	var fs := maxi(int(size.y * scale * 0.62), 8)
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var asc := f.get_ascent(fs)
	var dsc := f.get_descent(fs)
	draw_string(f, Vector2(c.x - w.x * 0.5, c.y + (asc - dsc) * 0.5), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
		col if tint.r < 0.0 else tint)
