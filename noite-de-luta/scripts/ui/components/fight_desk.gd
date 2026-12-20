extends PanelContainer
## Mesa da transmissão para mouse e teclado. Trabalha com os controles
## da luta em curso. Não cria outra luta e não lê lances futuros.

signal action(command: String)

var _buttons := {}
var _time: Label
var _side: Label


func _init() -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("#101217")
	bg.border_color = Color("#343741")
	bg.border_width_top = 1
	bg.content_margin_top = 9
	bg.content_margin_bottom = 9
	bg.content_margin_left = 12
	bg.content_margin_right = 12
	add_theme_stylebox_override(&"panel", bg)
	var row := UIKit.hbox(6)
	add_child(row)
	_add(row, "pause", "Pausar", "Espaço", 96)
	_time = UIKit.label("R1   5:00", "Caps")
	_time.add_theme_font_override(&"font", DataTable.tabular_font())
	_time.add_theme_font_size_override(&"font_size", 20)
	_time.add_theme_color_override(&"font_color", Color.WHITE)
	_time.custom_minimum_size.x = 108
	_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(_time)
	_side = UIKit.label("", "Meta")
	_side.add_theme_color_override(&"font_color", Color("#C2C9D4"))
	_side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_side.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(_side)
	for i in AppSettings.FIGHT_SPEEDS.size():
		_add(row, str(i), "%d×" % int(AppSettings.FIGHT_SPEEDS[i]), str(i + 1), 53)
	_divider(row)
	for i in AppSettings.FIGHT_VIEWS.size():
		_add(row, AppSettings.FIGHT_VIEWS[i], AppSettings.FIGHT_VIEW_NAMES[i], "V", 68)
	_divider(row)
	_add(row, "tv", "Modo TV", "T", 108)


func _divider(row: HBoxContainer) -> void:
	var line := ColorRect.new()
	line.color = Color("#444956")
	line.custom_minimum_size = Vector2(1, 28)
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(UIKit.margin(line, 4, 0, 4, 0))


func _add(row: HBoxContainer, key: String, caption: String, shortcut: String, width: int) -> void:
	var b := Button.new()
	b.text = I18n.t(caption).to_upper()
	b.tooltip_text = I18n.t(caption) + "  ·  " + I18n.t(shortcut)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size = Vector2(width, 44)
	b.add_theme_font_override(&"font", BrandLogo.font(750, 82))
	b.add_theme_font_size_override(&"font_size", 17)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("#222632")
		if state in ["hover", "focus"]:
			sb.bg_color = Color("#3A4050") if state == "hover" else Color.TRANSPARENT
			sb.border_color = Color.WHITE
			sb.border_width_bottom = 2
		elif state in ["pressed", "hover_pressed"]:
			sb.bg_color = Color("#B21732") if state == "pressed" else Color("#CF1D3B")
		elif state == "disabled":
			sb.bg_color = Color("#181A22")
		b.add_theme_stylebox_override(state, sb)
		b.add_theme_color_override("font_" + state + "_color", Color("#737784") if state == "disabled" else Color.WHITE)
	b.add_theme_color_override(&"font_color", Color("#E4E8EF"))
	b.toggle_mode = true
	b.pressed.connect(func(): action.emit(key))
	_buttons[key] = b
	row.add_child(b)


func sync(paused: bool, cinema: bool, speed: int, view: String) -> void:
	for key: String in _buttons:
		var b: Button = _buttons[key]
		b.set_pressed_no_signal(key == view or key == str(speed) or (key == "pause" and paused) or (key == "tv" and cinema))
	_buttons.pause.text = I18n.t("Retomar" if paused else "Pausar").to_upper()
	_buttons.pause.tooltip_text = _buttons.pause.text + "  ·  " + I18n.t("Espaço")
	_buttons.tv.disabled = view == "texto"
	_buttons.tv.text = I18n.t("Painéis" if cinema else "Modo TV").to_upper()
	_buttons.tv.tooltip_text = _buttons.tv.text + "  ·  T"


func update_clock(round_no: int, time: String, position: String) -> void:
	var value := "R%d   %s" % [round_no, time]
	if _time.text != value:
		_time.text = value
	if _side.text != position:
		_side.text = position
