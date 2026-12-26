extends RefCounted
## Elementos exclusivos dos índices de eventos e rankings. Retratos e nomes
## vêm da carreira em uso, inclusive nas identidades do mundo espelhado.
const Art := preload("res://scripts/ui/components/featured_event_art.gd")
const Type := preload("res://scripts/ui/event_type_kit.gd")


static func line(text: String, px: int, ink: Color, role := "label", minimum := 16) -> Label:
	var l := UIKit.colored(text, ink)
	l.add_theme_font_override(&"font", Art.headline() if role == "poster" else Type.font(role))
	l.add_theme_font_size_override(&"font_size", px)
	l.add_theme_constant_override(&"outline_size", 0)
	l.add_theme_constant_override(&"shadow_outline_size", 0)
	l.add_theme_color_override(&"font_shadow_color", Color.TRANSPARENT)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return UIKit.fit_font(l, minimum)


static func rule() -> ColorRect:
	var hair := ColorRect.new()
	hair.custom_minimum_size.y = 1
	hair.color = UIColors.LINE
	hair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return hair


## Botões de texto. Só a escolha em uso tem sublinhado. Um contorno separado
## mantém o foco visível para teclado e controle em qualquer posição da lista.
static func action(label: String, cb: Callable, selected := false, px := 22) -> Button:
	var b := Button.new()
	b.text = I18n.in_world(I18n.t(label)).to_upper()
	b.accessibility_name = I18n.in_world(I18n.t(label))
	b.focus_mode = Control.FOCUS_ALL
	b.custom_minimum_size.y = UITokens.H_BUTTON_SM
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override(&"font", Type.font("headline"))
	b.add_theme_font_size_override(&"font_size", px)
	b.add_theme_color_override(&"font_color", UIColors.TEXT if selected else UIColors.MUTED)
	for mode: String in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color.TRANSPARENT
		style.content_margin_left = 7
		style.content_margin_right = 7
		if mode == "focus":
			style.border_color = UIColors.TEXT
			style.set_border_width_all(2)
		elif selected or mode != "normal":
			style.border_color = UIColors.L_RED if selected else UIColors.MUTED
			style.border_width_bottom = 4 if selected else 1
		b.add_theme_stylebox_override(mode, style)
		if mode != "normal":
			b.add_theme_color_override("font_" + mode + "_color", UIColors.TEXT)
	if cb.is_valid():
		b.pressed.connect(func():
			Sfx.play("tab", -6.0)
			cb.call())
	return b


static func choices(items: Array, selected: String, cb: Callable, px := 22) -> HBoxContainer:
	var row := UIKit.hbox(4)
	for it: Array in items:
		var button := action(it[1], cb.bind(it[0]), selected == it[0], px)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(button)
	return row


static func link(body: Control, cb: Callable, title: String, divided := true) -> PanelContainer:
	var row := UIKit.tap_row(body, cb)
	var style := StyleBoxFlat.new()
	style.bg_color = Color.TRANSPARENT
	if divided:
		style.border_width_bottom = 1
		style.border_color = UIColors.LINE
	row.add_theme_stylebox_override(&"panel", style)
	row.find_child("Tap", true, false).accessibility_name = title
	return row


## O recorte chega até o ombro. A janela limita o desenho, inclusive se o
## retrato carregado só depois de rolar tiver dimensões diferentes.
static func face(w: GameWorld, f: Fighter, width: int, height: int, flip := false, belt := true) -> Control:
	var frame := Control.new()
	frame.name = "AthletePhoto"
	frame.clip_contents = true
	frame.custom_minimum_size = Vector2(width, height)
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var side := maxi(width, roundi(height * 1.10))
	var portrait := FightKit.cutout(w, f, side, flip, 1.1)
	if not belt:
		portrait.belt = false
	portrait.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	portrait.offset_left = -side * 0.5
	portrait.offset_right = side * 0.5
	portrait.offset_top = 0
	portrait.offset_bottom = side
	frame.add_child(portrait)
	return frame


static func pair(w: GameWorld, bout: Bout, side: int) -> Control:
	var box := UIKit.hbox(-roundi(side * 0.19))
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(face(w, w.fighter(bout.a), side, side, false, false))
	box.add_child(face(w, w.fighter(bout.b), side, side, true, false))
	return box


static func place(w: GameWorld, ev: FightEvent) -> String:
	var venue := Promotions.venue(w, ev)
	return ev.city if venue == "" or venue == ev.city else "%s  ·  %s" % [ev.city, venue]
