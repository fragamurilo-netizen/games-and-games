class_name OfficeChatOverlay
extends CanvasLayer

signal closed

var _chat: OfficeGameChat
var _list: VBoxContainer
var _scroll: ScrollContainer
var _input_line: LineEdit
var _suggestions: HFlowContainer
var _before_focus: Control
var _ended := false
var _name := ""


func open_chat(pc: ComputerSystem, employee: Employee) -> void:
	_before_focus = get_viewport().gui_get_focus_owner()
	_name = employee.apelido
	_chat = OfficeGameChat.new()
	_chat.setup(pc, employee.id)
	layer = 18
	var curtain := ColorRect.new()
	curtain.theme = preload("res://scripts/ui/office_theme.gd").create()
	curtain.color = Color(0.02, 0.03, 0.045, 0.83)
	curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(curtain)
	var panel := PanelContainer.new()
	panel.set_anchor_and_offset(SIDE_LEFT, 0.19, 0)
	panel.set_anchor_and_offset(SIDE_RIGHT, 0.81, 0)
	panel.set_anchor_and_offset(SIDE_TOP, 0.14, 0)
	panel.set_anchor_and_offset(SIDE_BOTTOM, 0.88, 0)
	curtain.add_child(panel)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.065, 0.09, 0.13)
	style.border_color = Color(0.22, 0.34, 0.40)
	style.set_border_width_all(2)
	style.set_corner_radius_all(18)
	for side: int in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		style.set_content_margin(side, 24)
	panel.add_theme_stylebox_override("panel", style)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	panel.add_child(body)
	var header := HBoxContainer.new()
	body.add_child(header)
	var title := _label(employee.nome, 26, Color(0.47,0.93,0.84))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := Button.new()
	close.text = "Fechar  [Esc]"
	close.pressed.connect(_finish)
	header.add_child(close)
	body.add_child(_label("%s  ·  Dia %d  ·  %s  ·  Expediente pausado" % [employee.cargo, pc.sim.day, pc.sim.clock_text()], 16))
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.follow_focus = true
	body.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	_scroll.add_child(_list)
	for h: Dictionary in _chat.history():
		_add_line(_name + " · dia %s" % h.get("day", "?"), h["reply"], false)
	var opener := _chat.opening()
	if opener != "":
		_add_line(_name, opener, false)
	if _list.get_child_count() == 0:
		_add_line("Conversa em particular" if pc.sim.perception.gather(pc.sim.layout, pc.sim.staff, employee.pos, employee.id).is_empty() else "Há colegas por perto", "Escreva do seu jeito ou escolha uma frase para editar. Você também pode pedir um café, consultar os projetos ou marcar um lembrete.", false)
	_suggestions = HFlowContainer.new()
	body.add_child(_suggestions)
	var form := HBoxContainer.new()
	body.add_child(form)
	_input_line = LineEdit.new()
	_input_line.max_length = 220
	_input_line.placeholder_text = "Diga qualquer coisa para " + _name
	_input_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_input_line.add_theme_font_size_override("font_size", 22)
	_input_line.custom_minimum_size.y = 46
	_input_line.text_submitted.connect(_send)
	_input_line.text_changed.connect(func(value: String) -> void:
		_suggestions.visible = not _ended and value.is_empty())
	form.add_child(_input_line)
	var send := Button.new()
	send.text = "Enviar"
	preload("res://scripts/ui/office_theme.gd").primary(send)
	send.pressed.connect(func() -> void: _send(_input_line.text))
	form.add_child(send)
	_refresh_suggestions()
	_input_line.grab_focus()
	_to_bottom()


func _send(typed: String) -> void:
	if _ended or typed.strip_edges() == "":
		return
	_input_line.clear()
	_add_line("Você", typed.substr(0,220), true)
	var turn := _chat.respond(typed)
	_add_line(_name, str(turn["reply"]), false)
	if turn["end"]:
		_ended = true
		_input_line.editable = false
		_input_line.placeholder_text = "Conversa encerrada"
	_refresh_suggestions()
	if not _ended:
		_input_line.grab_focus()
	_to_bottom()


func _refresh_suggestions() -> void:
	for child: Node in _suggestions.get_children():
		_suggestions.remove_child(child)
		child.queue_free()
	_suggestions.visible = not _ended
	if _ended:
		return
	for phrase: String in _chat.suggestions():
		var button := Button.new()
		button.text = phrase
		button.add_theme_font_size_override("font_size", 16)
		button.tooltip_text = "Inserir para editar antes de enviar"
		button.pressed.connect(func() -> void:
			_input_line.text = phrase
			_suggestions.visible = false
			_input_line.grab_focus()
			_input_line.caret_column = phrase.length())
		_suggestions.add_child(button)


func _to_bottom() -> void:
	await get_tree().process_frame
	if is_instance_valid(_scroll):
		_scroll.scroll_vertical = roundi(_scroll.get_v_scroll_bar().max_value)


func _add_line(who: String, text: String, own: bool) -> void:
	var row := VBoxContainer.new()
	_list.add_child(row)
	row.add_child(_label(who, 16, Color(0.54, 0.8, 1) if own else Color(0.45, 0.88, 0.81)))
	row.add_child(_label(text, 20))
	while _list.get_child_count() > 38:
		var first := _list.get_child(0)
		_list.remove_child(first)
		first.queue_free()


static func _label(value: String, px: int, color := Color(0.91,0.93,0.97)) -> Label:
	var l := Label.new()
	l.text = value
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	return l


func _finish() -> void:
	if not visible:
		return
	visible = false
	if _chat != null:
		_chat.close()
	closed.emit()
	if is_instance_valid(_before_focus) and _before_focus.is_visible_in_tree():
		_before_focus.grab_focus()


func _input(e: InputEvent) -> void:
	if visible and e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_finish()
