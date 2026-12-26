class_name ControlsPanel
extends PanelContainer
## Opções > Controles: troca de teclas (Keymap), corrida e agachar por toque e sensibilidades.
## Quem abre escuta `closed`; `option_changed` leva cada opção para quem a guarda e aplica.

signal closed
signal option_changed(key: String, val: Variant)

const UI := preload("res://scripts/ui/aurora.gd")

var _options: Dictionary
var _keys: Dictionary = {}        # ação -> botão
var _waiting := ""
var _hint: Label
var _back: Button


func setup(options: Dictionary) -> void:
	_options = options


func _ready() -> void:
	theme = UI.theme()
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -655
	offset_right = 655
	offset_top = -406
	offset_bottom = 406
	add_theme_stylebox_override("panel", UI.panel(20, UI.INK, UI.EDGE, 34, 28))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 18)
	add_child(col)
	var header := HBoxContainer.new()
	header.add_child(UI.brand("CONTROLES"))
	header.add_spacer(false)
	_hint = UI.label("", UI.BODY, 20, UI.DIM)
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(_hint)
	col.add_child(header)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	col.add_child(scroll)
	var cols := HBoxContainer.new()
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 40)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_right", 20)
	pad.add_child(cols)
	scroll.add_child(pad)
	var sides: Array[VBoxContainer] = []
	for i in 2:
		var side := VBoxContainer.new()
		side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		side.add_theme_constant_override("separation", 7)
		cols.add_child(side)
		sides.append(side)
	for i in Keymap.GROUPS.size():
		var group: Array = Keymap.GROUPS[i]
		var side := sides[i % 2]
		side.add_child(UI.label(String(group[0]).to_upper(), UI.HEAD, 30, UI.TEAL))
		for row: Array in group[1]:
			_key_row(side, row[0], row[1])
	var feel := sides[0]
	feel.add_child(UI.label("JEITO DE JOGAR", UI.HEAD, 30, UI.TEAL))
	_switch(feel, "Correr com um toque", "correr_alterna")
	_switch(feel, "Agachar com um toque", "agachar_alterna")
	_slider(feel, "Sensibilidade ao mirar", "sens_mira", 0.2, 1.5)
	_slider(feel, "Sensibilidade do controle", "sens_controle", 0.3, 2.5)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 16)
	var reset := UI.button("Restaurar teclas", func() -> void:
		_waiting = ""
		Keymap.reset()
		_refresh()
		_hint.text = "Teclas padrão de volta.")
	reset.custom_minimum_size.x = 260
	footer.add_child(reset)
	footer.add_spacer(false)
	_back = UI.button("Voltar", close, true)
	_back.custom_minimum_size.x = 220
	footer.add_child(_back)
	col.add_child(footer)


func _line(parent: Control, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var l := UI.label(text, UI.BODY, 22)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(l)
	parent.add_child(row)
	return row


func _key_row(parent: Control, action: String, text: String) -> void:
	var b := Button.new()
	b.custom_minimum_size = Vector2(170, 42)
	b.accessibility_name = text
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(_wait_for.bind(action))
	_line(parent, text).add_child(b)
	_keys[action] = b


func _switch(parent: Control, text: String, key: String) -> void:
	var b := CheckButton.new()
	b.accessibility_name = text
	b.button_pressed = bool(_options.get(key, false))
	b.toggled.connect(func(on: bool) -> void: option_changed.emit(key, on))
	_line(parent, text).add_child(b)


func _slider(parent: Control, text: String, key: String, lo: float, hi: float) -> void:
	var row := _line(parent, text)
	var now := float(_options.get(key, 1.0))
	var value := UI.label("%d%%" % roundi(now * 100.0), UI.MED, 22, UI.GOLD)
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var sl := HSlider.new()
	sl.min_value = lo
	sl.max_value = hi
	sl.step = 0.05
	sl.value = now
	sl.accessibility_name = text
	sl.custom_minimum_size = Vector2(180, 34)
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sl.value_changed.connect(func(x: float) -> void:
		value.text = "%d%%" % roundi(x * 100.0)
		option_changed.emit(key, x))
	row.add_child(sl)
	row.add_child(value)


func open() -> void:
	_waiting = ""
	_refresh()
	_hint.text = "Escolha um comando e aperte a tecla nova"
	show()
	(_keys["mover_frente"] as Button).grab_focus()


func close() -> void:
	_waiting = ""
	hide()
	closed.emit()


func _wait_for(action: String) -> void:
	_refresh()
	_waiting = action
	(_keys[action] as Button).text = "…"
	_hint.text = "%s: aperte uma tecla  ·  Esc cancela" % Keymap.title(action)


func _refresh() -> void:
	for a: String in _keys:
		(_keys[a] as Button).text = Keymap.label(a)


func _input(ev: InputEvent) -> void:
	if not visible:
		return
	if _waiting == "":
		if ev.is_action_pressed("ui_cancel"):
			close()
			get_viewport().set_input_as_handled()
		return
	if ev is InputEventMouseMotion:
		return
	# enquanto espera, nenhum comando vaza para a tela de trás
	get_viewport().set_input_as_handled()
	if not ev.is_pressed() or ev.is_echo():
		return
	var action := _waiting
	var key := ev as InputEventKey
	if key and key.physical_keycode == KEY_ESCAPE or ev is InputEventJoypadButton:
		_hint.text = "Nada mudou"
	elif key or ev is InputEventMouseButton:
		var got := Keymap.rebind(action, ev)
		if not got["ok"]:
			_hint.text = "Essa tecla é fixa. Escolha outra"
			return
		_hint.text = "%s ficou em %s" % [Keymap.title(action), Keymap.label(action)]
		if got["outra"] != "":
			_hint.text += "  ·  %s passou para %s" % [Keymap.title(got["outra"]), Keymap.label(got["outra"])]
	else:
		return
	_waiting = ""
	_refresh()
	(_keys[action] as Button).grab_focus()
