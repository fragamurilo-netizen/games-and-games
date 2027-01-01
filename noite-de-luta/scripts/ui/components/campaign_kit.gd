extends RefCounted
## Tipografia, tarjas de transmissão e botões da campanha.
const Kit := preload("res://scripts/ui/pc/pc_kit.gd")
const GOLD := Color("#FFBD54")
const PAPER := Color("#F7F4ED")
const GRAY := Color("#BAC2CC")
const INK := Color("#0A0C10")
const STEEL := Color("#1C2129")
const RULE := Color("#FFFFFF30")
const HOT := Color("#FF775E")
const WIDE := Control.SIZE_EXPAND_FILL


static func text(s: String, px: int, col := PAPER, wrap := false, weight := 570) -> Label:
	var label := Kit.line(s, px, col, false)
	label.add_theme_font_override(&"font", Fonts.ui(weight, 91))
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal = WIDE
	return label


static func title(s: String, px: int, col := PAPER) -> Label:
	var label := Kit.line(s.to_upper(), px, col)
	label.add_theme_font_override(&"font", Fonts.display())
	label.size_flags_horizontal = WIDE
	return UIKit.fit_font(label, mini(20, px))


static func tag(s: String, px := 17, col := GOLD) -> Label:
	var l := Kit.line(s.to_upper(), px, col, false, 2)
	l.size_flags_horizontal = WIDE
	return UIKit.fit_font(l, mini(px, 14))


static func action(s: String, cb: Callable, primary := false, height := 56, small := false) -> Button:
	var b := Kit.button(s, cb, "", false, 18 if small else 22)
	b.custom_minimum_size.y = height
	b.size_flags_horizontal = WIDE
	for mode: String in ["normal", "hover", "pressed", "focus"]:
		var bg := GOLD if primary else Color("#20252DED")
		if mode == "hover":
			bg = bg.lightened(.16)
		if mode == "pressed":
			bg = bg.darkened(.19)
		if mode == "focus":
			bg = Color.TRANSPARENT
		var box := Kit.surface(bg)
		box.content_margin_left = 14 if small else 20
		box.content_margin_right = box.content_margin_left
		if mode == "focus":
			box.set_border_width_all(3)
			box.border_color = Color.WHITE if primary else GOLD
		b.add_theme_stylebox_override(mode, box)
		b.add_theme_color_override(&"font_" + mode + "_color", INK if primary else PAPER)
	b.add_theme_color_override(&"font_color", INK if primary else PAPER)
	return b


static func slim(s: String, cb: Callable) -> Button:
	var b := action(s, cb, false, 48, true)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b


static func meter(value: float, tone := GOLD, height := 5) -> Control:
	var bar := Control.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.custom_minimum_size.y = height
	bar.size_flags_horizontal = WIDE
	bar.draw.connect(func():
		bar.draw_rect(Rect2(Vector2.ZERO, bar.size), RULE)
		bar.draw_rect(Rect2(0., 0., bar.size.x * clampf(value, 0., 1.), bar.size.y), tone))
	return bar


static func chapters(at: int) -> Control:
	var row := UIKit.hbox(5)
	for i in 8:
		var cell := Kit.strip(GOLD if i == at else (PAPER if i < at else RULE), 1, 4)
		cell.size_flags_horizontal = WIDE
		row.add_child(cell)
	return row


static func score(label: String, value: String, tone := PAPER, size := 30) -> Control:
	var pair := UIKit.vbox(3)
	pair.size_flags_horizontal = WIDE
	pair.add_child(tag(label, 16, GRAY))
	pair.add_child(title(value, size, tone))
	return pair


static func shade(host: Control, top: bool, from: float, to: float, alpha := .92) -> void:
	var veil := Control.new()
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.anchor_top = from
	veil.anchor_bottom = to
	host.add_child(veil)
	var black := Color(INK, alpha)
	var clear := Color(INK, 0.)
	Kit.gradient(veil, black if top else clear, clear if top else black, false)


## A folha toda responde ao toque. Os textos contribuem para o tamanho
## mínimo e continuam visíveis mesmo com tradução em mais de uma linha.
static func option(node: Control, label: String, cb: Callable, accent: Color = GOLD) -> Control:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override(&"panel", Kit.surface(Color("#161B22EA")))
	frame.size_flags_horizontal = WIDE
	frame.add_child(node)
	var top := Kit.button("", cb)
	top.accessibility_name = label
	top.focus_mode = Control.FOCUS_ALL
	top.mouse_filter = Control.MOUSE_FILTER_STOP
	for mode: String in ["normal", "hover", "pressed", "focus"]:
		var s := Kit.surface(Color(1,1,1,.05) if mode == "hover" else Color(0,0,0,.19 if mode == "pressed" else 0.))
		s.border_color = accent if mode != "normal" else RULE
		s.set_border_width_all(3 if mode == "focus" else 1)
		top.add_theme_stylebox_override(mode, s)
	frame.add_child(top)
	return frame
