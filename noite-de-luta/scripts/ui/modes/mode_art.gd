extends RefCounted
## Desenhos dos modos históricos: a marca de objetivo (três cortes, como a faixa da marca), a linha
## da lista e a faixa de desgaste do corpo.
const GOLD := Color("#FFCF4A")
const FADED := Color("#FFFFFF2E")
const ROW := Color("#191B20")
const ROW_ON := Color("#2A2D35")


## Três cortes lado a lado, um por objetivo. Cheio quando cumprido.
static func cuts(ci: CanvasItem, at: Vector2, h: float, bits: int, exact := false) -> void:
	var w := h * 0.42
	for n in 3:
		var x := at.x + n * (w + h * 0.20)
		var shape := PackedVector2Array([Vector2(x + h * 0.26, at.y), Vector2(x + h * 0.26 + w, at.y), Vector2(x + w, at.y + h), Vector2(x, at.y + h)])
		ci.draw_colored_polygon(shape, GOLD if (bits >> n) & 1 else FADED)
	if exact:
		var end := at.x + 3.0 * (w + h * 0.20) + h * 0.06
		ci.draw_line(Vector2(at.x, at.y + h + 4.0), Vector2(end, at.y + h + 4.0), GOLD, 2.0)


static func cuts_width(h: float) -> float:
	return 3.0 * h * 0.62 + h * 0.06


## A marca sozinha, para usar ao lado de um texto.
static func mark(done: bool, h := 22.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(h * 0.72, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.draw.connect(func():
		var w := h * 0.42
		c.draw_colored_polygon(PackedVector2Array([Vector2(h * 0.26, 0), Vector2(h * 0.26 + w, 0), Vector2(w, h), Vector2(0, h)]), GOLD if done else FADED))
	return c


## Uma luta na lista: ano, nomes, evento e as marcas dos dois lados.
static func row(year: String, title: String, under: String, sides: Array, selected: bool, height: float) -> Button:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = height
	b.accessibility_name = "%s, %s" % [title, year]
	b.accessibility_description = under
	b.set_meta(&"chosen", selected)
	for state: String in ["normal", "hover", "pressed", "focus", "hover_pressed", "disabled"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var big := Fonts.condensed(700)
	var small := Fonts.ui(560, 92)
	b.draw.connect(func():
		var s := b.size
		var on: bool = b.get_meta(&"chosen", false)
		var hot := b.has_focus() or b.is_hovered()
		b.draw_rect(Rect2(Vector2.ZERO, s), ROW_ON if on or hot else ROW)
		if on:
			b.draw_rect(Rect2(0, 0, 5, s.y), UIColors.L_RED)
		var k := s.y / 84.0
		var px := roundi(27 * k)
		b.draw_string(big, Vector2(16, s.y * 0.5 + big.get_ascent(px) * 0.36), year, HORIZONTAL_ALIGNMENT_LEFT, 62 * k, px, UIColors.D_DIM)
		var x := 84.0 * k
		var marks := cuts_width(17.0 * k)
		var room := s.x - x - marks - 30.0
		var name_px := roundi(30 * k)
		while name_px > 18 and big.get_string_size(title, 0, -1, name_px).x > room:
			name_px -= 1
		b.draw_string(big, Vector2(x, s.y * 0.48), title, HORIZONTAL_ALIGNMENT_LEFT, room, name_px, Color.WHITE)
		b.draw_string(small, Vector2(x, s.y * 0.80), under, HORIZONTAL_ALIGNMENT_LEFT, room, roundi(18 * k), UIColors.D_MUTED)
		for n in sides.size():
			cuts(b, Vector2(s.x - marks - 14.0, s.y * (0.20 + 0.36 * n)), 17.0 * k, int(sides[n]) & 7, (int(sides[n]) & 8) != 0)
		if b.has_focus():
			b.draw_rect(Rect2(Vector2.ZERO, s).grow(-1.5), Color.WHITE, false, 3.0))
	return b


## Corpo de um lutador em seis faixas: quanto do dano da última luta ainda está nele.
static func wear_bar(value: float, width := 0.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(width, 12)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL if width <= 0.0 else Control.SIZE_SHRINK_BEGIN
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var n := 12
		var step := c.size.x / n
		var full := roundi((1.0 - value) * n)
		var tone := UIColors.D_GREEN if value < 0.30 else (UIColors.D_ORANGE if value < 0.60 else UIColors.D_RED)
		for i in n:
			c.draw_colored_polygon(PackedVector2Array([Vector2(i * step + 3, 0), Vector2((i + 1) * step, 0), Vector2((i + 1) * step - 3, 12), Vector2(i * step, 12)]),
				tone if i < full else FADED))
	return c
