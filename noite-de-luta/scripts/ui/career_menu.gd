extends RefCounted

## Componentes dos menus da carreira. As áreas de toque incluem a legenda e o ícone.

static func _link(inner: Control, cb: Callable, label: String, detail: String = "", bg := Color.TRANSPARENT) -> PanelContainer:
	var row := UIKit.tap_row(inner, cb)
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	row.add_theme_stylebox_override(&"panel", style)
	var tap := row.find_child("Tap", true, false) as Button
	tap.accessibility_name = label
	tap.accessibility_description = detail
	tap.tooltip_text = detail
	row.custom_minimum_size.y = UITokens.H_BUTTON
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return row


## Duas colunas no celular. Em colunas estreitas do tablet cada título ainda pode quebrar.
## Cada entrada contém ícone, título, ação e, se preciso, descrição e contador. Em número ímpar, a
## última ocupa a linha inteira, sem buraco ao lado.
static func grid(items: Array, width: float, directory := false) -> VBoxContainer:
	var g := UIKit.vbox(2)
	var cols := 2 if width >= 462 else 1
	var line: HBoxContainer
	for entry: Array in items:
		var h := UIKit.hbox(UITokens.S2)
		var pending := entry.size() > 4 and int(entry[4]) > 0
		h.add_child(UIKit.icon_rect(String(entry[0]), 27 if directory else 30, UIColors.MUTED if directory and not pending else UIColors.ACCENT))
		var text := UIKit.label(String(entry[1]), "H3", true)
		text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(text)
		if pending:
			var note := UIKit.kicker(str(entry[4]), UIColors.RED)
			note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			h.add_child(note)
		var detail := String(entry[3]) if entry.size() > 3 else ""
		var row := _link(UIKit.margin(h, 13, 5, 10, 5), entry[2], entry[1], detail, UIColors.SURFACE)
		if directory:
			row.custom_minimum_size.y = 66
			text.add_theme_font_override(&"font", Fonts.ui(660, 91))
			text.add_theme_font_size_override(&"font_size", 23)
		if line == null or line.get_child_count() >= cols:
			line = UIKit.hbox(2)
			g.add_child(line)
		line.add_child(row)
	return g
