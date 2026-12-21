extends CanvasLayer
## O provador só existe enquanto a janela está aberta. As escolhas ficam no
## rascunho até confirmar, mesmo quando se troca de conjunto antes de vestir.

signal changed(looks: Dictionary)

const UI := preload("res://scripts/ui/aurora.gd")
const Studio := preload("res://scripts/ui/fitting_room.gd")
const Wardrobe := preload("res://scripts/life/player_wardrobe.gd")
var game: Node
var pieces := Wardrobe.new()
var _screen: ColorRect
var _window: PanelContainer
var _studio: Studio
var _job: HumanBuilder.BuildJob
var _pending := false
var _delay := 0.0
var _angle := -0.25
var _detail := false
var _title: Label
var _state: Label
var _status: Label
var _magnify: Button
var _trousers: VBoxContainer
var _dress_note: Label
var _presets: Dictionary = {}
var _choices: Dictionary = {}
var _palettes: Dictionary = {}
var _names: Dictionary = {}
var _original: Dictionary = {}


func setup(g: Node) -> void:
	game = g
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 32
	hide()
	set_process(false)
	set_process_input(false)


func open() -> bool:
	if visible or get_tree().paused or game.player.mode != Player.FOOT:
		return false
	var saved = game.profile.get("armario", {})
	pieces.begin(game.player.looks, saved if saved is Dictionary else {})
	_original = pieces.outfits.duplicate(true)
	_detail = false
	_angle = -0.25
	get_tree().paused = true
	show()
	_build()
	_switch(pieces.active)
	_presets[pieces.active].grab_focus()
	set_process_input(true)
	return true


func close() -> void:
	if not visible:
		return
	hide()
	set_process(false)
	set_process_input(false)
	_pending = false
	_drop_job()
	_presets.clear()
	_choices.clear()
	_palettes.clear()
	_names.clear()
	_screen.queue_free()
	get_tree().paused = false


func _wear() -> void:
	if not visible:
		return
	var next := pieces.apply_to(game.player.looks)
	game.profile.armario = pieces.snapshot()
	close()
	changed.emit(next)


func _build() -> void:
	_screen = ColorRect.new()
	_screen.theme = UI.theme()
	_screen.color = Color("050e1bcf")
	add_child(_screen)
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	_screen.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_window = PanelContainer.new()
	_window.add_theme_stylebox_override("panel", UI.panel(22, UI.PANEL, UI.EDGE, 36, 30))
	center.add_child(_window)
	var both := HBoxContainer.new()
	_window.add_child(both)
	both.add_theme_constant_override("separation", 44)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 12)
	both.add_child(left)
	left.add_child(UI.brand("COSTA VERDE     /     PROVADOR", 44))
	_studio = Studio.new()
	var photo := _studio.mount(left)
	photo.mouse_default_cursor_shape = Control.CURSOR_HSIZE
	photo.gui_input.connect(_drag)
	_status = UI.label("", UI.BODY, 21, UI.DIM)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(_status)
	var controls := HBoxContainer.new()
	left.add_child(controls)
	controls.add_child(UI.button("Girar à esquerda", _turn.bind(-0.52)))
	_magnify = UI.button("Rosto", _zoom)
	_magnify.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.add_child(_magnify)
	controls.add_child(UI.button("Girar à direita", _turn.bind(0.52)))
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 822
	right.add_theme_constant_override("separation", 13)
	both.add_child(right)
	var header := HBoxContainer.new()
	right.add_child(header)
	header.add_child(UI.label("GUARDA-ROUPA", UI.HEAD, 52))
	_state = UI.label("", UI.BODY, 22, UI.TEAL)
	_state.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_state.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_state.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_state)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	right.add_child(grid)
	var group := ButtonGroup.new()
	for key: String in pieces.catalog.conjuntos:
		var button := UI.button(pieces.catalog.conjuntos[key].nome, _switch.bind(key))
		button.toggle_mode = true
		button.button_group = group
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for state in ["pressed", "hover_pressed"]:
			button.add_theme_stylebox_override(state, UI.tile(Color("174342"), UI.TEAL))
			button.add_theme_color_override("font_" + state + "_color", UI.TEAL)
		grid.add_child(button)
		_presets[key] = button
	right.add_child(UI.rule())
	_title = UI.label("", UI.MED, 26, UI.TXT)
	right.add_child(_title)
	_garment(right, "Parte de cima", "blusa")
	_trousers = _garment(right, "Parte de baixo", "calca")
	_dress_note = UI.label("Vestido de peça única. Sua escolha de parte de baixo fica guardada.", UI.BODY, 22, UI.DIM)
	_dress_note.custom_minimum_size.y = 94
	_dress_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	right.add_child(_dress_note)
	_garment(right, "Calçado", "calcado")
	right.add_child(UI.rule())
	var extras := HBoxContainer.new()
	right.add_child(extras)
	extras.add_theme_constant_override("separation", 16)
	for key: String in ["chapeu", "oculos"]:
		extras.add_child(UI.label("Cabeça" if key == "chapeu" else "Óculos", UI.BODY, 22, UI.DIM))
		_choice(extras, key)
	var hint := UI.label("Ao vestir, as alterações em todos os conjuntos ficam guardadas.", UI.BODY, 21, UI.DIM)
	hint.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hint.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	right.add_child(hint)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 14)
	right.add_child(actions)
	actions.add_child(UI.button("Cancelar", close))
	actions.add_child(UI.button("Desfazer neste conjunto", _reset))
	var wear := UI.button("Vestir e guardar", _wear, true)
	wear.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(wear)


func _garment(parent: Control, name_text: String, key: String) -> VBoxContainer:
	var section := VBoxContainer.new()
	parent.add_child(section)
	section.add_theme_constant_override("separation", 8)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	section.add_child(row)
	var label := UI.label(name_text, UI.BODY, 22, UI.DIM)
	label.custom_minimum_size.x = 157
	row.add_child(label)
	_choice(row, key)
	if key != "calcado":
		row.add_child(UI.label("Estampa", UI.BODY, 22, UI.DIM))
		_choice(row, "estampa_" + key)
	var colors := HBoxContainer.new()
	colors.add_theme_constant_override("separation", 6)
	colors.custom_minimum_size.y = 34
	section.add_child(colors)
	_palettes[key] = colors
	var text := UI.label("", UI.BODY, 19, UI.DIM)
	text.custom_minimum_size.x = 157
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	colors.add_child(text)
	_names[key] = text
	var group := ButtonGroup.new()
	var tones: Dictionary = pieces.catalog.cores.duplicate()
	# A roupa herdada do criador pode ter uma cor fora da cartela.
	var first: String = pieces.initial["cor_" + key]
	if not tones.has(first):
		tones[first] = "Original"
	for tone: String in tones:
		var button := Button.new()
		button.custom_minimum_size = Vector2(32, 34)
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.toggle_mode = true
		button.button_group = group
		button.tooltip_text = name_text + " · " + tones[tone]
		button.accessibility_name = button.tooltip_text
		button.set_meta("tom", tone)
		for state in ["normal", "pressed", "hover", "hover_pressed"]:
			var color := Color(tone)
			var border := UI.INK if color.get_luminance() > 0.54 else UI.TXT
			var box := UI.tile(color, UI.EDGE if state == "normal" else border, 0, 0)
			box.set_border_width_all(1 if state == "normal" else 4)
			button.add_theme_stylebox_override(state, box)
		button.pressed.connect(_change.bind("cor_" + key, tone))
		colors.add_child(button)
	return section


func _choice(row: Control, key: String) -> void:
	var button := OptionButton.new()
	button.fit_to_longest_item = false
	button.custom_minimum_size = Vector2(204, 46)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.get_popup().max_size = Vector2i(420, 540)
	var items: Dictionary = pieces.catalog.opcoes[key]
	for title: String in items.values():
		button.add_item(title)
	button.item_selected.connect(func(i: int) -> void: _change(key, items.keys()[i]))
	_choices[key] = button
	row.add_child(button)


func _switch(key: String) -> void:
	pieces.selected = key
	for slot: String in _presets:
		_presets[slot].set_pressed_no_signal(slot == key)
	_sync()


func _reset() -> void:
	pieces.outfits[pieces.selected] = _original[pieces.selected].duplicate()
	_sync()


func _change(key: String, value: String) -> void:
	pieces.outfits[pieces.selected][key] = value
	_sync()


func _sync() -> void:
	var outfit: Dictionary = pieces.outfits[pieces.selected]
	var collection: Dictionary = pieces.catalog.conjuntos
	_state.text = "Em uso   ·   " + collection[pieces.active].nome
	var modified := "*" if outfit != _original[pieces.selected] else ""
	_title.text = "Ajustar   /   " + collection[pieces.selected].nome + modified
	_trousers.visible = not pieces.has_dress()
	_dress_note.visible = not _trousers.visible
	for field: String in _choices:
		_choices[field].select(pieces.catalog.opcoes[field].keys().find(outfit[field]))
	for key: String in _palettes:
		var current: String = outfit["cor_" + key]
		var enabled: bool = key != "calcado" or outfit.calcado != "descalco"
		_names[key].text = pieces.catalog.cores.get(current, "Original") if enabled else "Sem calçado"
		for node in _palettes[key].get_children():
			if node is Button:
				node.visible = enabled
				node.set_pressed_no_signal(node.get_meta("tom") == current)
	_status.text = "Preparando a prévia…"
	_pending = true
	_delay = 0.09 if _studio.figure else 0.0
	set_process(true)


func _drag(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_turn(event.relative.x * 0.011)


func _turn(amount: float) -> void:
	_angle += amount
	_studio.frame(game.player.looks, _angle, _detail)


func _zoom() -> void:
	_detail = not _detail
	_magnify.text = "Corpo" if _detail else "Rosto"
	_turn(0.0)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	var back: bool = event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B
	if back or event.is_action_pressed("ui_cancel") or (InputMap.has_action("armario") and event.is_action_pressed("armario")):
		close()
	elif event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		_turn(-0.52 if event.button_index == JOY_BUTTON_LEFT_SHOULDER else 0.52)
	else:
		return
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not visible:
		return
	_delay -= delta
	if _job:
		if not _job.done():
			return
		if _pending:
			_job.drop()
		else:
			_studio.dress(_job)
			_turn(0.0)
			_status.text = "Arraste para girar ou use os botões."
			set_process(false)
		_job = null
	if _pending and _delay <= 0.0:
		_job = HumanBuilder.start(pieces.apply_to(game.player.looks))
		_pending = false


func _drop_job() -> void:
	if _job:
		_job.drop()
		_job = null


func _exit_tree() -> void:
	_drop_job()
