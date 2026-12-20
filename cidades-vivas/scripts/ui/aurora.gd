extends RefCounted
## Identidade da Costa Verde. Um único conjunto de fontes, cores e estados de foco
## para os controles nativos. A escala de referência do canvas é 1920 × 1080.

const HEAD := preload("res://assets/fonts/BarlowCondensed-Bold.ttf")
const MED := preload("res://assets/fonts/BarlowCondensed-SemiBold.ttf")
const BODY := preload("res://assets/fonts/Barlow-SemiBold.ttf")
const ACCENT := Color("ff805d")
const TXT := Color("fff5e4")
const DIM := Color("c6d4de")
const TEAL := Color("6de4ce")
const INK := Color("0a1422")
const PANEL := Color("101e2ef5")
const EDGE := Color("345064")
const TILE := Color("192f43")
const GOLD := Color("ffcc80")

static var _shared: Theme


static func amount(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if v < 0 else "") + s + out


static func panel(radius := 14, bg := PANEL, edge := EDGE, x := 16, y := 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.border_color = edge
	s.set_border_width_all(1)
	s.content_margin_left = x
	s.content_margin_right = x
	s.content_margin_top = y
	s.content_margin_bottom = y
	s.shadow_color = Color(0.0, 0.03, 0.07, 0.38)
	s.shadow_offset = Vector2(0, 4)
	s.shadow_size = 8
	return s


static func tile(bg: Color, edge := EDGE, x := 16, y := 7) -> StyleBoxFlat:
	var s := panel(10, bg, edge, x, y)
	s.shadow_size = 0
	s.shadow_offset = Vector2.ZERO
	return s


static func focus_ring() -> StyleBoxFlat:
	var ring := tile(Color.TRANSPARENT, TXT)
	ring.draw_center = false
	ring.set_border_width_all(3)
	ring.set_expand_margin_all(2.0)
	return ring


static func theme() -> Theme:
	if _shared:
		return _shared
	var skin := Theme.new()
	skin.default_font = BODY
	skin.default_font_size = 22
	for ctrl in ["Button", "CheckButton", "OptionButton"]:
		skin.set_stylebox("normal", ctrl, tile(TILE))
		skin.set_stylebox("hover", ctrl, tile(Color("28465a"), TEAL))
		skin.set_stylebox("pressed", ctrl, tile(Color("154143"), TEAL))
		skin.set_stylebox("hover_pressed", ctrl, tile(Color("1a4e51"), TEAL))
		skin.set_stylebox("focus", ctrl, focus_ring())
		for state in ["font_color", "font_pressed_color", "font_hover_color", "font_focus_color", "font_hover_pressed_color"]:
			skin.set_color(state, ctrl, TXT)
	skin.set_stylebox("panel", "PopupMenu", panel(12, INK))
	skin.set_stylebox("hover", "PopupMenu", tile(Color("28465a"), TEAL))
	skin.set_constant("v_separation", "PopupMenu", 16)
	skin.set_color("font_color", "PopupMenu", TXT)
	skin.set_color("font_hover_color", "PopupMenu", TEAL)
	skin.set_stylebox("focus", "TextEdit", focus_ring())
	skin.set_color("font_color", "TextEdit", TXT)
	skin.set_color("font_placeholder_color", "TextEdit", DIM)
	skin.set_color("caret_color", "TextEdit", TEAL)
	skin.set_color("default_color", "RichTextLabel", TXT)
	var rail := tile(EDGE, EDGE, 0, 4)
	var fill := tile(TEAL, TEAL, 0, 4)
	skin.set_stylebox("slider", "HSlider", rail)
	skin.set_stylebox("grabber_area", "HSlider", fill)
	skin.set_stylebox("grabber_area_highlight", "HSlider", tile(ACCENT, ACCENT, 0, 4))
	skin.set_stylebox("focus", "HSlider", focus_ring())
	_shared = skin
	return skin


static func label(text: String, font: Font, fs: int, tint := TXT, shadow := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", tint)
	if shadow:
		l.add_theme_color_override("font_shadow_color", Color(0, 0.02, 0.04, 0.65))
		l.add_theme_constant_override("shadow_offset_y", 2)
		l.add_theme_constant_override("shadow_outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func button(text: String, action := Callable(), primary := false) -> Button:
	var b := Button.new()
	b.theme = theme()
	b.text = text
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size.y = 54
	if action.is_valid():
		b.pressed.connect(action)
	if primary:
		for k in ["normal", "hover", "pressed", "hover_pressed"]:
			var col := ACCENT if k == "normal" else GOLD
			b.add_theme_stylebox_override(k, tile(col, col))
		for state in ["font_color", "font_pressed_color", "font_hover_color", "font_focus_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(state, INK)
	return b


static func rule(col := EDGE) -> ColorRect:
	var line := ColorRect.new()
	line.color = col
	line.custom_minimum_size.y = 1
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


static func brand(caption: String, height := 48) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mark := Emblem.new()
	mark.custom_minimum_size = Vector2.ONE * height
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(mark)
	var l := label(caption, MED, 26, TXT, true)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(l)
	return row


## Sol, casario e dois reflexos na baía.
class Emblem extends Control:
	func _draw() -> void:
		var a := minf(size.x, size.y)
		draw_set_transform(size * 0.5, 0.0, Vector2.ONE * a / 48.0)
		draw_circle(Vector2(0, -3), 20, ACCENT, true, -1, true)
		var blocks := PackedVector2Array([Vector2(-22, 10), Vector2(-22, 2), Vector2(-15, 2),
			Vector2(-15, -7), Vector2(-8, -7), Vector2(-8, 0), Vector2(-4, 0),
			Vector2(-4, -15), Vector2(3, -15), Vector2(3, -5), Vector2(9, -5),
			Vector2(9, -10), Vector2(15, -10), Vector2(15, 0), Vector2(22, 0),
			Vector2(22, 18), Vector2(-22, 18)])
		draw_colored_polygon(blocks, INK)
		for i in 3:
			var half := 23 - i * 5
			draw_line(Vector2(-half, 9 + i * 6), Vector2(half, 9 + i * 6), TEAL, 3.0, true)
