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
var _project := ""
var _message_peer := ""
var _agenda_edit: Dictionary = {}
const PLAYER := ComputerSystem.BOSS
var _body: VBoxContainer
var _close: Button
var _feedback: Label
var _previous_focus: Control
var _live_title: Label
var _live_detail: Label
var _live_elapsed := 0.0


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
	_live_title = _label("", 21, ACCENT)
	_live_title.name = "StationLiveTitle"
	layout.add_child(_live_title)
	_live_detail = _label("", 17, MUTED)
	_live_detail.name = "StationLiveDetail"
	layout.add_child(_live_detail)
	_update_live()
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


func _process(delta: float) -> void:
	if not visible or _state == null:
		return
	_live_elapsed += delta
	if _live_elapsed >= 0.25:
		_live_elapsed = 0.0
		_update_live()


func _update_live() -> void:
	if not is_instance_valid(_live_title):
		return
	var snapshot := _state.pc.screen_snapshot(_desk)
	_live_title.text = str(snapshot.get("label", "Estação indisponível"))
	_live_detail.text = ""
	if snapshot.has("project_id"):
		_live_detail.text = "%s · %s · Projeto %d%%" % [snapshot["project_title"], snapshot["stage"], roundi(float(snapshot["progress"]) * 100)]
	elif snapshot.get("activity", "") == "trabalhar":
		_live_detail.text = "Produção da equipe · Sem projeto individual atribuído"
	_live_detail.visible = not _live_detail.text.is_empty()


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
		for tab: String in ["Agenda", "Projetos", "Mensagens", "Chamados", "Bloco de notas"]:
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
			"Mensagens": _show_messages()
			"Chamados": _show_tickets()
			"Bloco de notas": _show_notes()
			_: _show_agenda()
	if prev_text != "":
		for b: Node in _body.find_children("*", "Button", true, false):
			if b.text == prev_text:
				b.grab_focus()
				return
	if get_viewport().gui_get_focus_owner() == null:
		_close.grab_focus()


func _people_picker(parent: Control, include_boss := false) -> OptionButton:
	var selector := OptionButton.new()
	parent.add_child(selector)
	if include_boss:
		selector.add_item("Chefe")
		selector.set_item_metadata(selector.item_count - 1, PLAYER)
	for person: Employee in _state.pc.sim.staff:
		if not person.gone():
			selector.add_item(person.nome)
			selector.set_item_metadata(selector.item_count - 1, person.id)
	return selector


static func _chosen(picker: OptionButton) -> String:
	return str(picker.get_item_metadata(picker.selected)) if picker.selected >= 0 else ""


func _edit(parent: Control, placeholder: String, length := 120) -> LineEdit:
	var field := LineEdit.new()
	field.placeholder_text = placeholder
	field.max_length = length
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(field)
	return field


func _set_result(ok: bool, text: String, fail: String) -> void:
	_set_status(text if ok else (_state.pc.last_error if _state.pc.last_error != "" else fail))


func _show_projects() -> void:
	var pc := _state.pc
	var rows := _state.project_rows(_desk)
	if rows.is_empty():
		_body.add_child(_label("Nenhum projeto ativo.", 21, MUTED))
		return
	var choice := OptionButton.new()
	_body.add_child(choice)
	choice.add_item("Selecione um projeto")
	choice.set_item_metadata(0, "")
	var selected: Dictionary = {}
	for p: Dictionary in rows:
		choice.add_item(p["title"])
		choice.set_item_metadata(choice.item_count - 1, p["id"])
		if p["id"] == _project:
			selected = p
			choice.select(choice.item_count - 1)
	choice.item_selected.connect(func(_i: int) -> void:
		_project = _chosen(choice)
		_refresh.call_deferred())
	if selected.is_empty():
		if _project != "":
			_body.add_child(_label("O projeto selecionado não está mais ativo.", 18, MUTED))
		return
	_body.add_child(_label(selected["due"], 18, MUTED))
	var meter := ProgressBar.new()
	meter.max_value = 100
	meter.value = roundf(float(selected["progress"]) * 100.0)
	meter.custom_minimum_size.y = 26
	_body.add_child(meter)
	var flow:Dictionary=selected.get("workflow",{})
	if not flow.is_empty():
		_body.add_child(_label("Etapa %d/%d: %s" % [flow["stage"],flow["total"],flow["label"]],21))
		var assignee:=str(flow["assignee"])
		_body.add_child(_label(str(flow["note"])+(" · "+assignee if not assignee.is_empty() else ""),16,MUTED))
		var handed:=str(flow.get("last_handoff",""))
		if not handed.is_empty():_body.add_child(_label(handed,16,MUTED))
	_body.add_child(_label("Tarefas de acompanhamento", 23))
	for t: Dictionary in pc.read(PLAYER, _desk, "tasks", _project):
		var row := HBoxContainer.new()
		_body.add_child(row)
		var label := _label(t["title"], 19)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var select := OptionButton.new()
		row.add_child(select)
		for key: String in ProjectsModule.STATES:
			select.add_item(ProjectsModule.LABELS[key])
			select.set_item_metadata(select.item_count - 1, key)
			if key == t["state"]:
				select.select(select.item_count - 1)
		select.item_selected.connect(func(_i: int) -> void:
			_set_result(pc.update_task(PLAYER, _desk, _project, t["id"], _chosen(select)), "Tarefa atualizada.", "O projeto não está mais ativo ou você perdeu acesso."))
	var add := HBoxContainer.new()
	_body.add_child(add)
	var input := _edit(add, "Nova tarefa")
	_button(add, "Adicionar", func() -> void:
		_set_result(not pc.add_task(PLAYER, _desk, _project, input.text).is_empty(), "Tarefa adicionada.", "Não deu para adicionar a tarefa."))
	var reply_row := HBoxContainer.new()
	_body.add_child(reply_row)
	var who: OptionButton
	if _desk == DeskInteractions.OWN_DESK:
		who = _people_picker(reply_row)
	var owner := _state.owner(_desk)
	_button(reply_row, "Pedir atualização deste projeto", func() -> void:
		var target := _chosen(who) if who != null else (owner.id if owner != null else "")
		_set_status(pc.request_project_update(PLAYER, _desk, target, _project)))


func _show_agenda() -> void:
	var pc := _state.pc
	for line: String in _state.agenda(_desk):
		_body.add_child(_label(line, 19, MUTED))
	var head := _label("Compromissos e lembretes", 24)
	_body.add_child(head)
	for e: Dictionary in pc.read(PLAYER, _desk, "agenda"):
		var row := HBoxContainer.new()
		_body.add_child(row)
		var mm := int(e["minute"])
		var day_delta := int(e["due_day"]) - pc.day_index()
		var clock := "%02d:%02d" % [mm / 60, mm % 60]
		var when := "Hoje" if day_delta == 0 else ("Há %d dia(s)" % -day_delta if day_delta < 0 else "Em %d dia(s)" % day_delta)
		var l := _label("%s · %s %s%s" % [e["title"], when, clock, " · avisado" if e["notified"] else ""], 19)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		_button(row, "Editar", func() -> void:
			_agenda_edit = e
			_refresh.call_deferred())
		_button(row, "Excluir", func() -> void:
			if _agenda_edit.get("id") == e["id"]:
				_agenda_edit = {}
			_set_result(pc.agenda_delete(PLAYER, _desk, e["id"]), "Compromisso excluído.", "Não deu para excluir."))
	var form := HBoxContainer.new()
	_body.add_child(form)
	var title := _edit(form, "Nome do compromisso")
	title.text = str(_agenda_edit.get("title", ""))
	var day := SpinBox.new()
	day.max_value = 90
	day.value = maxi(0, int(_agenda_edit.get("due_day", pc.day_index())) - pc.day_index())
	day.suffix = " dia(s) a partir de hoje"
	form.add_child(day)
	var minute := mini(1439, pc.minute_index() + 15)
	minute = int(_agenda_edit.get("minute", minute))
	var time := _edit(form, "HH:MM", 5)
	time.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	time.custom_minimum_size.x = 90
	time.text = "%02d:%02d" % [minute / 60, minute % 60]
	_button(form, "Salvar edição" if not _agenda_edit.is_empty() else "Agendar", func() -> void:
		var parts := time.text.split(":")
		if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int() or int(parts[0]) not in range(24) or int(parts[1]) not in range(60):
			_set_status("Digite um horário no formato HH:MM.")
			return
		var saved := pc.agenda_put(PLAYER, _desk, str(_agenda_edit.get("id", "")), title.text,
			pc.day_index() + int(day.value), int(parts[0]) * 60 + int(parts[1]))
		if not saved.is_empty():
			_agenda_edit = {}
		_set_result(not saved.is_empty(), "Compromisso salvo.", "Escolha nome e horário futuros."))
	if not _agenda_edit.is_empty():
		_button(form, "Cancelar", func() -> void: _agenda_edit = {}; _refresh.call_deferred())


func _actor_name(id: String) -> String:
	if id == PLAYER:
		return "Você"
	var e: Employee = _state.pc.sim.by_id.get(id)
	return e.apelido if e != null else "Ex-colega"


func _show_messages() -> void:
	var pc := _state.pc
	var rows := pc.read(PLAYER, _desk, "messages", _message_peer)
	_body.add_child(_label("Caixa de trabalho · entrada e saída", 22))
	var thread := OptionButton.new()
	_body.add_child(thread)
	thread.add_item("Todas as conversas")
	thread.set_item_metadata(0, "")
	for e: Employee in pc.sim.staff:
		if not e.gone():
			thread.add_item(e.nome)
			thread.set_item_metadata(thread.item_count - 1, e.id)
			if e.id == _message_peer:
				thread.select(thread.item_count - 1)
	thread.item_selected.connect(func(_i: int) -> void:
		_message_peer = _chosen(thread)
		_refresh.call_deferred())
	if rows.is_empty():
		_body.add_child(_label("Não há mensagens nesta empresa.", 19, MUTED))
	for i in range(rows.size() - 1, -1, -1):
		var m: Dictionary = rows[i]
		var incoming: bool = m["to"] == PLAYER
		_body.add_child(_label("%s → %s · %s%s" % [_actor_name(m["from"]), _actor_name(m["to"]), m["clock"],
			" · nova" if incoming and not m["read"] else ""], 18, ACCENT))
		_body.add_child(_label(m["body"], 20))
		if incoming and not m["read"]:
			_button(_body, "Marcar como lida", func() -> void:
				_set_result(pc.mark_read(PLAYER, _desk, m["id"]), "Marcada como lida.", "Caixa indisponível."))
	var form := HBoxContainer.new()
	_body.add_child(form)
	var who := _people_picker(form)
	var text := _edit(form, "Mensagem de trabalho", 300)
	_button(form, "Enviar", func() -> void:
		_set_result(pc.send_message(PLAYER, _desk, _chosen(who), text.text), "Entregue à caixa de trabalho.", "Não deu para enviar. Confira destinatário e texto."))


func _show_tickets() -> void:
	var pc := _state.pc
	_body.add_child(_label("Chamados da empresa", 22))
	var create := HBoxContainer.new()
	_body.add_child(create)
	var title := _edit(create, "Descreva o chamado")
	_button(create, "Abrir chamado", func() -> void:
		_set_result(not pc.ticket_create(PLAYER, _desk, title.text).is_empty(), "Chamado aberto.", "Não deu para abrir o chamado."))
	for t: Dictionary in pc.read(PLAYER, _desk, "tickets"):
		_body.add_child(_label("%s · %s" % [t["title"], TicketsModule.LABELS.get(t["status"], "")], 21))
		_body.add_child(_label("Responsável: " + (_actor_name(t["assigned"]) if t["assigned"] != "" else "Não atribuído"), 18, MUTED))
		for h: Dictionary in t["history"]:
			_body.add_child(_label("%s · %s · %s" % [_actor_name(h["actor"]), h["clock"], h["change"]], 17, MUTED))
		var line := HBoxContainer.new()
		_body.add_child(line)
		var assign := _people_picker(line, true)
		_button(line, "Atribuir", func() -> void:
			_set_result(pc.ticket_assign(PLAYER, _desk, t["id"], _chosen(assign)), "Responsável alterado.", "Chamado resolvido ou responsável indisponível."))
		for key: String in TicketsModule.STATES:
			var b := _button(line, TicketsModule.LABELS[key], func() -> void:
				_set_result(pc.ticket_status(PLAYER, _desk, t["id"], key), "Status atualizado.", "Transição indisponível. Verifique o responsável."))
			b.disabled = t["status"] == key


func _show_notes() -> void:
	_body.add_child(_label("Anotações desta estação, salvas por empresa. Até 600 caracteres.", 18, MUTED))
	var edit := TextEdit.new()
	edit.custom_minimum_size.y = 180
	edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	edit.placeholder_text = "O que precisa ser acompanhado?"
	edit.text = _state.note(_desk)
	edit.add_theme_font_size_override("font_size", 21)
	_body.add_child(edit)
	_button(_body, "Salvar anotação", func() -> void:
		if _state.save_note(_desk, edit.text):
			_set_status("Anotação salva neste computador.")
		else:
			_set_result(false, "", "Você não tem mais acesso a esta estação."))


func _show_objects() -> void:
	_body.add_child(_label("Objetos visíveis na mesa. Você pode pedir para a pessoa contar sobre eles sem tocar em nada.", 20, MUTED))
	for item: String in _items:
		var label := str(DeskInteractions.ITEM_LABELS[item])
		var b := _button(_body, "Conversar: " + label, func() -> void:
			_item = item
			_set_status(_state.ask_item(_desk, item)))
		if item == _item:
			b.add_theme_color_override("font_color", ACCENT)
