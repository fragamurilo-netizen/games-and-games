class_name DeskOverlay
extends CanvasLayer

signal closed

const INK := Color(0.92, 0.94, 0.97)
const MUTED := Color(0.68, 0.75, 0.82)
const ACCENT := Color(0.39, 0.88, 0.83)

var _desk: String
var _item: String
var _state: DeskInteractions
var _items: PackedStringArray
var _tab := "Agenda"
var _status := ""
var _body: VBoxContainer
var _close: Button
var _feedback: Label
var _previous_focus: Control


func open_desk(state: DeskInteractions, desk: String, items: PackedStringArray, item := "") -> void:
	_state = state
	_desk = desk
	_items = items
	_item = item
	_tab = "Objetos" if item != "" else "Agenda"
	_previous_focus = get_viewport().gui_get_focus_owner()
	layer = 18
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.02, 0.03, 0.05, 0.86)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var margins := MarginContainer.new()
	margins.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margins.set_anchor_and_offset(SIDE_LEFT, 0.16, 0)
	margins.set_anchor_and_offset(SIDE_RIGHT, 0.84, 0)
	margins.set_anchor_and_offset(SIDE_TOP, 0.12, 0)
	margins.set_anchor_and_offset(SIDE_BOTTOM, 0.88, 0)
	backdrop.add_child(margins)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.062, 0.09, 0.127)
	style.border_color = Color(0.2, 0.38, 0.43)
	style.set_border_width_all(2)
	style.set_corner_radius_all(18)
	for side: int in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		style.set_content_margin(side, 26)
	panel.add_theme_stylebox_override("panel", style)
	margins.add_child(panel)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 16)
	panel.add_child(layout)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 20)
	layout.add_child(header)
	var title := VBoxContainer.new()
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	title.add_child(_label("WORK DAY   /   ESTAÇÃO DE TRABALHO", 17, ACCENT))
	var e := _state.owner(_desk)
	title.add_child(_label("Sua mesa" if _desk == DeskInteractions.OWN_DESK else ("Mesa de " + e.apelido if e != null else "Estação vazia"), 34))
	_close = Button.new()
	_close.text = "Fechar  [Esc]"
	_close.pressed.connect(_finish)
	header.add_child(_close)
	_feedback = _label("", 19, ACCENT)
	layout.add_child(_feedback)
	var scrolling := ScrollContainer.new()
	scrolling.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scrolling.follow_focus = true
	scrolling.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(scrolling)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 12)
	scrolling.add_child(_body)
	_refresh()
	_close.grab_focus()


func _finish() -> void:
	if not visible:
		return
	visible = false
	closed.emit()
	if is_instance_valid(_previous_focus) and _previous_focus.is_visible_in_tree():
		_previous_focus.grab_focus()


func _input(e: InputEvent) -> void:
	if visible and e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_finish()


static func _label(value: String, px: int, col := INK) -> Label:
	var l := Label.new()
	l.text = value
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	return l


func _button(parent: Control, label: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = label
	b.custom_minimum_size.y = 38
	b.add_theme_font_size_override("font_size", 18)
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func _set_status(s: String) -> void:
	_status = s
	_refresh.call_deferred()


func _pick(tab: String) -> void:
	_tab = tab
	_refresh.call_deferred()


func _refresh() -> void:
	if not is_instance_valid(_body) or not visible:
		return
	var prev := get_viewport().gui_get_focus_owner()
	var prev_text := (prev as Button).text if prev is Button else ""
	for n in _body.get_children():
		_body.remove_child(n)
		n.queue_free()
	_feedback.text = _status
	_feedback.visible = _status != ""
	var why := _state.available(_desk)
	var access := _state.access(_desk)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	_body.add_child(tabs)
	if access:
		for tab: String in ["Agenda", "Projetos", "Bloco de notas"]:
			var b := _button(tabs, tab, _pick.bind(tab))
			b.button_pressed = tab == _tab
			b.toggle_mode = true
	if not _items.is_empty():
		_button(tabs, "Objetos", _pick.bind("Objetos"))
	if why != "":
		_body.add_child(_label(why, 21, MUTED))
		if why.begins_with("Aproxime-se"):
			_button(_body, "Ir até a mesa", func() -> void:
				var message := _state.approach(_desk)
				if message == "":
					_finish()
				else:
					_set_status(message))
	elif _tab == "Objetos" and not _items.is_empty():
		_show_objects()
	elif not access:
		_body.add_child(_label("Computador bloqueado", 27))
		_body.add_child(_label("Peça autorização a quem usa esta mesa. A liberação vale só para as ferramentas de trabalho de hoje.", 20, MUTED))
		_button(_body, "Pedir autorização", func() -> void: _set_status(_state.request(_desk)))
		_button(_body, "Lembrar de voltar em 15 min", func() -> void: _set_status(_state.schedule(_desk)))
	else:
		match _tab:
			"Projetos": _show_projects()
			"Bloco de notas": _show_notes()
			_:
				for line: String in _state.agenda(_desk):
					_body.add_child(_label(line, 22))
	if prev_text != "":
		for b: Node in _body.find_children("*", "Button", true, false):
			if b.text == prev_text:
				b.grab_focus()
				return
	if get_viewport().gui_get_focus_owner() == null:
		_close.grab_focus()


func _show_projects() -> void:
	var rows := _state.project_rows()
	if rows.is_empty():
		_body.add_child(_label("Nenhum projeto ativo.", 21, MUTED))
	for p: Dictionary in rows:
		_body.add_child(_label(p["title"], 22))
		_body.add_child(_label(p["due"], 18, MUTED))
		var meter := ProgressBar.new()
		meter.max_value = 100
		meter.value = roundf(float(p["progress"]) * 100.0)
		meter.custom_minimum_size.y = 26
		_body.add_child(meter)
	if _desk != DeskInteractions.OWN_DESK:
		_button(_body, "Pedir atualização do primeiro projeto", func() -> void: _set_status(_state.request_update(_desk)))


func _show_notes() -> void:
	_body.add_child(_label("Anotações desta estação para a partida atual. Até 600 caracteres.", 18, MUTED))
	var edit := TextEdit.new()
	edit.custom_minimum_size.y = 180
	edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	edit.placeholder_text = "O que precisa ser acompanhado?"
	edit.text = _state.note(_desk)
	edit.add_theme_font_size_override("font_size", 21)
	_body.add_child(edit)
	_button(_body, "Salvar anotação", func() -> void:
		if _state.save_note(_desk, edit.text):
			_set_status("Anotação salva nesta partida.")
		else:
			_set_status("Você não tem mais acesso a esta estação."))


func _show_objects() -> void:
	_body.add_child(_label("Objetos visíveis na mesa. Você pode pedir para a pessoa contar sobre eles sem tocar em nada.", 20, MUTED))
	for item: String in _items:
		var label := str(DeskInteractions.ITEM_LABELS[item])
		var b := _button(_body, "Conversar: " + label, func() -> void:
			_item = item
			_set_status(_state.ask_item(_desk, item)))
		if item == _item:
			b.add_theme_color_override("font_color", ACCENT)
