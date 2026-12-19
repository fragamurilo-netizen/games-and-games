class_name OfficeChatOverlay
extends CanvasLayer

signal closed

const UI = preload("res://scripts/ui/office_theme.gd")

var _chat: OfficeGameChat
var _list: VBoxContainer
var _scroll: ScrollContainer
var _input_line: LineEdit
var _suggestions: HFlowContainer
var _before_focus: Control
var _ended := false
var _name := ""

var _panel: PanelContainer
var _turn_time := 0.0
var _turn_length := 0.0
var _hud: Hud
var _chief: Worker
var _peer: Worker


func cover_fraction() -> float:
	var width := get_viewport().get_visible_rect().size.x
	return maxf(0.365, _panel.size.x / width)


## A simulação continua em pausa. Só os dois esqueletos em cena usam o
## relógio de leitura, sem mudar turnos, destino ou orientação da equipe.
func stage(game: Node, dt: float) -> void:
	if _hud == null:
		_hud = game.hud
		_chief = game.boss_w
		_peer = game.workers.get(_chat._target)
		_hud.hide()
	if not is_instance_valid(_peer):
		return
	_turn_time += minf(dt, 0.1)
	var speaking := _turn_time < _turn_length
	for w: Worker in [_chief, _peer]:
		var other: Worker = _peer if w.is_boss else _chief
		var delta := other.global_position - w.global_position
		w.chat_performance = {
			"other": "boss" if other.is_boss else other.emp.id, "position": other.global_position,
			"yaw": atan2(delta.x, delta.z), "kind": "chat", "mood": "friendly" if speaking else "neutral",
			"speaking": speaking and (w.is_boss == (_turn_time < _turn_length * 0.4)),
			"elapsed": _turn_time / 1.5, "duration": maxf(_turn_time + 1.0, _turn_length) / 1.5,
			"role": "lead" if w.is_boss else "reply", "since": 0.0}


func _clear_stage() -> void:
	if is_instance_valid(_hud):
		_hud.show()
	for w: Worker in [_chief, _peer]:
		if is_instance_valid(w):
			w.chat_performance.clear()
	_hud = null
	_chief = null
	_peer = null


func _exit_tree() -> void:
	_clear_stage()


func open_chat(pc: ComputerSystem, employee: Employee) -> void:
	_before_focus = get_viewport().gui_get_focus_owner()
	_name = employee.apelido
	_chat = OfficeGameChat.new()
	_chat.setup(pc, employee.id)
	layer = 18
	var curtain := ColorRect.new()
	curtain.theme = UI.create()
	curtain.color = Color(0.02, 0.04, 0.045, 0.035)
	curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(curtain)
	_panel = PanelContainer.new()
	curtain.add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.set_anchor_and_offset(SIDE_LEFT, 0.635, 0)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var style := UI.box(UI.WELL, 0, Color.TRANSPARENT, 38, 43)
	style.border_width_left = 5
	style.border_color = UI.GOLD
	style.shadow_size = 18
	style.shadow_color = Color(0, 0, 0, 0.35)
	_panel.add_theme_stylebox_override("panel", style)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 18)
	_panel.add_child(body)
	var header := HBoxContainer.new()
	body.add_child(header)
	var stamp := _label("DIA %02d     %s     PAUSA" % [pc.sim.day, pc.sim.clock_text()], 18, UI.MINT)
	stamp.add_theme_font_override("font", UI.NUMBERS)
	stamp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(stamp)
	var close := Button.new()
	close.text = "Voltar   Esc"
	close.pressed.connect(_finish)
	header.add_child(close)
	var title := _label(employee.nome.to_upper(), 48, UI.PAPER)
	title.add_theme_font_override("font", UI.TITLE)
	body.add_child(title)
	var nearby := pc.sim.perception.gather(pc.sim.layout, pc.sim.staff, employee.pos, employee.id)
	var setting := "A sós" if nearby.is_empty() else "Colegas por perto"
	body.add_child(_label("%s    /    %s" % [employee.cargo, setting], 22, UI.SOFT))
	body.add_child(HSeparator.new())
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.follow_focus = true
	body.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 22)
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.alignment = BoxContainer.ALIGNMENT_END
	_scroll.add_child(_list)
	for h: Dictionary in _chat.history():
		_add_line(_name + " · dia %s" % h.get("day", "?"), h["reply"], false)
	var opener := _chat.opening()
	if opener != "":
		_add_line(_name, opener, false)
	if _list.get_child_count() == 0:
		_list.add_child(_label("Escolha como começar ou escreva a primeira frase.", 22, UI.SOFT))
	body.add_child(HSeparator.new())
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
	if _list.get_child_count() == 1 and _list.get_child(0) is Label:
		_list.get_child(0).queue_free()
	_add_line("Você", typed.substr(0,220), true)
	var turn := _chat.respond(typed)
	_add_line(_name, str(turn["reply"]), false)
	_turn_time = 0.0
	_turn_length = clampf((typed.length() + str(turn.reply).length()) / 21.0, 2.7, 8.0)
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
		button.add_theme_font_size_override("font_size", 19)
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
	var author := _label(who.to_upper(), 18, UI.GOLD if own else UI.MINT)
	author.add_theme_font_override("font", UI.NUMBERS)
	var line := _label(text, 24, UI.PAPER)
	author.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if own else HORIZONTAL_ALIGNMENT_LEFT
	line.horizontal_alignment = author.horizontal_alignment
	row.add_child(author)
	row.add_child(line)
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
	_clear_stage()
	if _chat != null:
		_chat.close()
	closed.emit()
	if is_instance_valid(_before_focus) and _before_focus.is_visible_in_tree():
		_before_focus.grab_focus()


func _input(e: InputEvent) -> void:
	if visible and e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_finish()
