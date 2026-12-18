class_name OvrBadge
extends Control
## A nota geral num octógono de metal, como a carta de um jogo de luta (3.35): ouro de 85 para
## cima, prata de 75 a 84, bronze abaixo. Desenhado aqui (dois polígonos e um brilho), sem textura.

const GOLD := [Color("#FFD43B"), Color("#B8860B")]
const SILVER := [Color("#DADDE1"), Color("#868B92")]
const BRONZE := [Color("#D39358"), Color("#7A4E22")]

var value := 0
var caption := ""


static func make(v: int, px: int = 104, cap: String = "Geral") -> OvrBadge:
	var b := OvrBadge.new()
	b.value = v
	b.caption = cap
	b.custom_minimum_size = Vector2(px, px)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b._build(px)
	return b


## As duas cores do metal (cheio e borda) pela nota.
static func metal(v: float) -> Array:
	return GOLD if v >= 85.0 else (SILVER if v >= 75.0 else BRONZE)


func _build(px: int) -> void:
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override(&"separation", -int(px * 0.08))
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var n := UIKit.label(str(value), "Big")
	n.add_theme_font_override(&"font", DataTable.tabular_font())
	n.add_theme_font_size_override(&"font_size", int(px * 0.44))
	n.add_theme_color_override(&"font_color", Color("#111111"))
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(n)
	if caption != "":
		var c := UIKit.label(I18n.t(caption), "Caps")
		c.uppercase = true
		c.add_theme_font_size_override(&"font_size", maxi(13, int(px * 0.15)))
		c.add_theme_color_override(&"font_color", Color("#111111"))
		c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(c)
	add_child(v)


static func octagon(r: Rect2, inset: float) -> PackedVector2Array:
	var rr := r.grow(-inset)
	var k := minf(rr.size.x, rr.size.y) * 0.29
	var p := rr.position
	var s := rr.size
	return PackedVector2Array([
		p + Vector2(k, 0), p + Vector2(s.x - k, 0), p + Vector2(s.x, k), p + Vector2(s.x, s.y - k),
		p + Vector2(s.x - k, s.y), p + Vector2(k, s.y), p + Vector2(0, s.y - k), p + Vector2(0, k)])


func _draw() -> void:
	var m: Array = metal(value)
	var r := Rect2(Vector2.ZERO, size)
	draw_colored_polygon(octagon(r, 0.0), m[1])
	draw_colored_polygon(octagon(r, 4.0), m[0])
	# Brilho de metal: a metade de cima um tom acima.
	var inner := octagon(r, 4.0)
	var mid := size.y * 0.5
	var top := PackedVector2Array()
	for q: Vector2 in inner:
		top.append(Vector2(q.x, minf(q.y, mid)))
	draw_colored_polygon(top, Color(1, 1, 1, 0.16))


## Barra em gomos (dez), no metal da nota: o jeito das notas de atributo nos jogos de luta.
static func segments(v: float, h: int = 8) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill: Color = metal(v)[0]
	c.draw.connect(func():
		var n := 10
		var gap := 3.0
		var wseg := (c.size.x - gap * (n - 1)) / n
		var full := clampf(v / 10.0, 0.0, float(n))
		for i in n:
			var x := i * (wseg + gap)
			c.draw_rect(Rect2(x, 0, wseg, c.size.y), Color(1, 1, 1, 0.12))
			var part := clampf(full - i, 0.0, 1.0)
			if part > 0.0:
				c.draw_rect(Rect2(x, 0, wseg * part, c.size.y), fill))
	return c
