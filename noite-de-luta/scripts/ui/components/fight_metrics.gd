extends RefCounted
## Indicadores para a carreira. Números e legendas continuam legíveis sem a cor.

static func number(value: String, title: String, ink: Color = UIColors.TEXT) -> Control:
	var v := UIKit.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var n := UIKit.colored(value, ink, "Value")
	n.add_theme_font_size_override(&"font_size", 32)
	n.add_theme_font_override(&"font", Fonts.condensed(600))
	var caption := UIKit.colored(title, UIColors.MUTED, "Caps")
	caption.uppercase = true
	for label: Label in [n, caption]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(UIKit.fit_font(label, 17))
	return v


static func line(icon: String, text: String, ink: Color = UIColors.MUTED) -> HBoxContainer:
	var row := UIKit.hbox(10)
	row.add_child(UIKit.icon_rect(icon, 22, ink))
	var label := UIKit.colored(text, ink, "Small", true)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(label)
	return row


## Uma marca por luta nos cards comuns. Eventos muito grandes usam barra contínua.
static func slots(n: int, total: int) -> Control:
	var color := UIColors.GREEN if n >= total else UIColors.TEXT
	if total > 20 or total <= 0:
		return UIKit.bar(n, maxi(1, total), color, 7)
	var rail := UIKit.hbox(4)
	rail.name = "CardSlots"
	for i in total:
		var mark := ColorRect.new()
		mark.color = color if i < n else UIColors.LINE
		mark.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mark.custom_minimum_size.y = 7
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rail.add_child(mark)
	return rail


static func date(week: int, weekday: int = 5) -> Control:
	var d := GameWorld.date_of(week, weekday)
	var v := UIKit.vbox(0)
	v.custom_minimum_size.x = 58
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var day := UIKit.label("%02d" % int(d.day), "Value")
	day.add_theme_font_override(&"font", Fonts.condensed(700))
	day.add_theme_font_size_override(&"font_size", 34)
	var month := UIKit.colored(Fmt.month(d.month), UIColors.ACCENT, "Caps")
	month.uppercase = true
	for label: Label in [day, month]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(label)
	return v
