class_name DeskOverlay
extends CanvasLayer

signal closed

const UI := preload("res://scripts/ui/office_theme.gd")
const PLAYER := ComputerSystem.BOSS
const INK := UI.TEXT
const MUTED := UI.SOFT
const ACCENT := UI.MINT
const FILE_STATUS := preload("res://scripts/computer/workstation.gd").STATUS
const TABS := ["Início", "Agenda", "Projetos", "Mensagens", "Arquivos", "Intranet", "Chamados", "Bloco de notas"]
const MARKS := {"Início": "desktop", "Agenda": "calendar", "Projetos": "case", "Mensagens": "mail",
	"Arquivos": "folder", "Intranet": "globe", "Chamados": "support", "Bloco de notas": "note", "Objetos": "case", "Computador": "desktop"}

var _desk: String
var _item: String
var _state: DeskInteractions
var _items: PackedStringArray
var _tab := "Início"
var _status := ""
var _project := ""
var _message_peer := ""
var _agenda_edit: Dictionary = {}
var _file_id := ""
var _attachment := ""
var _draft := {}
var _unsaved := {}
var _body: VBoxContainer
var _nav: VBoxContainer
var _scroll: ScrollContainer
var _close: Button
var _feedback: Label
var _previous_focus: Control
var _authorized := false
var _safety_clock := 0.0
var _station := ""
var _browser_page := 0
var _mail_draft := ""
var _mail_target := ""


func open_desk(state: DeskInteractions, desk: String, items: PackedStringArray, item := "") -> void:
	_state = state
	_desk = desk
	_items = items
	_item = item
	_tab = "Objetos" if item != "" else "Início"
	_previous_focus = get_viewport().gui_get_focus_owner()
	layer = 18
	var backdrop := ColorRect.new()
	backdrop.theme = UI.create()
	var field := UI.box(Color("081d23"), 1, Color("5e8585"), 13, 10)
	for kind: String in ["TextEdit", "LineEdit", "OptionButton"]:
		backdrop.theme.set_stylebox("normal", kind, field)
		backdrop.theme.set_stylebox("focus", kind, UI.box(Color.TRANSPARENT, 1, UI.MINT, 13, 10))
		backdrop.theme.set_color("font_color", kind, UI.TEXT)
	backdrop.color = Color("041115dc")
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var frame := PanelContainer.new()
	backdrop.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	frame.size = Vector2(1580, 940)
	frame.position = (backdrop.size - frame.size) * 0.5
	var bezel := UI.box(Color("071719"), 12, Color("547473"), 14, 14)
	bezel.set_border_width_all(2)
	bezel.shadow_size = 20
	bezel.shadow_color = Color("021014aa")
	bezel.content_margin_bottom = 32
	frame.add_theme_stylebox_override("panel", bezel)
	frame.draw.connect(func() -> void:
		# Etiqueta e diodo no plástico, fora da área dos aplicativos.
		var y := frame.size.y - 14
		frame.draw_string(UI.TITLE, Vector2(0, y + 5), "W O R K   D A Y", HORIZONTAL_ALIGNMENT_CENTER, frame.size.x, 16, Color("789390"))
		frame.draw_circle(Vector2(frame.size.x - 38, y), 4, UI.MINT, true, -1, true)
		for i in 14:
			frame.draw_rect(Rect2(38 + i*7, y-4, 3, 8), Color("294343")))
	var desktop := VBoxContainer.new()
	desktop.add_theme_constant_override("separation", 0)
	frame.add_child(desktop)
	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", UI.box(UI.PAPER, 0, Color.TRANSPARENT, 15, 7))
	desktop.add_child(top)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 20)
	top.add_child(header)
	var e := _state.owner(_desk)
	_station = "Sua estação" if _desk == DeskInteractions.OWN_DESK else ("Mesa de " + e.apelido if e != null else "Estação vazia")
	var mast := _plain("EXPEDIENTE", 28, UI.INK, UI.TITLE)
	header.add_child(mast)
	var company := _plain(str(_state.pc.sim.company.nome) + "     /     " + _station, 20, UI.INK)
	company.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(company)
	header.add_child(_plain("DIA %02d    %s" % [_state.pc.sim.day, _state.pc.sim.clock_text()], 20, UI.INK, UI.NUMBERS))
	_close = _button(header, "Fechar  [Esc]", _finish)
	var main := HBoxContainer.new()
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", 0)
	desktop.add_child(main)
	var side := PanelContainer.new()
	side.custom_minimum_size.x = 259
	side.add_theme_stylebox_override("panel", UI.box(Color("091f24"), 0, Color.TRANSPARENT, 14, 18))
	main.add_child(side)
	_nav = VBoxContainer.new()
	_nav.add_theme_constant_override("separation", 5)
	side.add_child(_nav)
	var window := PanelContainer.new()
	window.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	window.add_theme_stylebox_override("panel", UI.box(Color("14353b"), 0, Color.TRANSPARENT, 28, 22))
	main.add_child(window)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_scroll.mouse_force_pass_scroll_events = false
	window.add_child(_scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 14)
	_scroll.add_child(_body)
	_feedback = _label("", 18, ACCENT)
	_feedback.add_theme_stylebox_override("normal", UI.box(Color("203f44"), 0, Color.TRANSPARENT, 18, 9))
	desktop.add_child(_feedback)
	_refresh()
	_close.grab_focus()
	frame.create_tween().tween_property(frame, "modulate:a", 1.0, 0.16).from(0.3)


func _process(delta: float) -> void:
	if not visible or _state == null:
		return
	_safety_clock -= delta
	if _safety_clock > 0:
		return
	_safety_clock = 0.2
	if _authorized and not _state.access(_desk):
		_status = "Sessão encerrada."
		_draft.clear()
		_unsaved.clear()
		_mail_draft = ""
		_tab = "Início"
		_refresh()


static func _plain(text: String, px := 19, tint := INK, face: Font = UI.FACE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", face)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", tint)
	return l


func _row(parent: Control, gap := 14) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", gap)
	parent.add_child(line)
	return line


func _rule(parent: Control) -> void:
	var line := ColorRect.new()
	line.color = Color("3c6164")
	line.custom_minimum_size.y = 1
	parent.add_child(line)


func _column(parent: Control, gap := 8) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", gap)
	parent.add_child(col)
	return col


func _paper(parent: Control, tint := UI.PAPER) -> VBoxContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", UI.box(tint, 1, Color.TRANSPARENT, 24, 20))
	parent.add_child(card)
	return _column(card, 11)


func _icon(b: Button, key: String) -> void:
	var c := Vector2(29, b.size.y * 0.5)
	var fg := UI.INK if b.button_pressed else UI.PAPER
	var hi := Color("b04320") if b.button_pressed else UI.GOLD
	b.draw_set_transform(c)
	match MARKS[key]:
		"desktop":
			b.draw_rect(Rect2(-13, -11, 26, 18), fg, false, 2)
			b.draw_line(Vector2(0, 8), Vector2(0, 12), fg, 2)
			b.draw_line(Vector2(-8, 12), Vector2(8, 12), fg, 2)
			b.draw_rect(Rect2(-9, -7, 11, 3), hi)
		"calendar":
			b.draw_rect(Rect2(-11, -10, 22, 21), fg, false, 2)
			b.draw_line(Vector2(-11, -4), Vector2(11, -4), fg, 2)
			for i in [-6, 6]:
				b.draw_line(Vector2(i, -14), Vector2(i, -7), fg, 2)
			b.draw_rect(Rect2(-7, 0, 6, 6), hi)
		"case":
			b.draw_rect(Rect2(-13, -7, 26, 18), fg, false, 2)
			b.draw_rect(Rect2(-5, -12, 10, 5), fg, false, 2)
			b.draw_line(Vector2(-13, 0), Vector2(13, 0), fg, 2)
			b.draw_rect(Rect2(-3, -2, 6, 6), hi)
		"mail":
			b.draw_rect(Rect2(-13, -9, 26, 18), fg, false, 2)
			b.draw_polyline(PackedVector2Array([Vector2(-13,-8), Vector2(0,2), Vector2(13,-8)]), hi, 2, true)
		"folder":
			b.draw_rect(Rect2(-13, -11, 10, 5), hi)
			b.draw_rect(Rect2(-13, -7, 26, 18), fg, false, 2)
			b.draw_line(Vector2(-12, -3), Vector2(12,-3), hi, 2)
		"globe":
			b.draw_arc(Vector2.ZERO, 12, 0, TAU, 36, fg, 2, true)
			b.draw_line(Vector2(-12, 0), Vector2(12,0), hi, 2)
			b.draw_set_transform(c, 0, Vector2(0.46, 1))
			b.draw_arc(Vector2.ZERO, 12, 0, TAU, 36, fg, 2, true)
		"support":
			b.draw_arc(Vector2.ZERO, 12, PI, TAU, 24, fg, 2, true)
			for i in [-12, 8]:
				b.draw_rect(Rect2(i, 0, 5, 8), fg)
			b.draw_polyline(PackedVector2Array([Vector2(11,7), Vector2(8,12), Vector2(0,12)]), hi, 2, true)
		"note":
			b.draw_rect(Rect2(-10, -12, 20, 24), fg, false, 2)
			for i in 3:
				b.draw_line(Vector2(-6, i*6-6), Vector2(6, i*6-6), hi, 2)
	b.draw_set_transform(Vector2.ZERO)


func _launcher(access: bool) -> void:
	for node: Node in _nav.get_children():
		_nav.remove_child(node)
		node.queue_free()
	_nav.add_child(_plain("  APLICATIVOS", 16, MUTED, UI.NUMBERS))
	var sections := TABS.duplicate() if access else ["Computador"]
	if not _items.is_empty():
		sections.append("Objetos")
	var unread := 0
	if access:
		for m: Dictionary in _state.pc.read(PLAYER, _desk, "messages"):
			if m.to == PLAYER and not m.read:
				unread += 1
	for tab: String in sections:
		var key := "Início" if tab == "Computador" else tab
		var b := _button(_nav, tab, _pick.bind(key))
		b.toggle_mode = true
		b.set_pressed_no_signal(key == _tab)
		b.custom_minimum_size.y = 58
		b.add_theme_font_size_override("font_size", 21)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
			var tint := UI.GOLD if "pressed" in state else (UI.LINE if state == "hover" else Color.TRANSPARENT)
			var style := UI.box(tint, 0, Color.TRANSPARENT, 5, 8)
			style.content_margin_left = 57
			b.add_theme_stylebox_override(state, style)
		b.draw.connect(_icon.bind(b, tab))
		if tab == "Mensagens" and unread > 0:
			var count := _plain(str(unread), 17, UI.PAPER, UI.NUMBERS)
			count.add_theme_stylebox_override("normal", UI.box(Color("a44227"), 1, Color.TRANSPARENT, 5, 2))
			b.add_child(count)
			count.position = Vector2(188, 15)
	var filler := Control.new()
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_nav.add_child(filler)
	_rule(_nav)
	_nav.add_child(_plain("REDE LOCAL", 15, ACCENT, UI.NUMBERS))
	_nav.add_child(_label("Sessão da chefia" if access else "Estação bloqueada", 19, INK))
	_nav.add_child(_label("O tempo do jogo volta a correr ao fechar a tela." if access else _station, 16, MUTED))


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
	b.accessibility_name = label
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size.y = 41
	b.add_theme_font_size_override("font_size", 18)
	if action.is_valid():
		b.pressed.connect(action)
	parent.add_child(b)
	return b


func _set_status(s: String) -> void:
	_status = s
	_refresh.call_deferred()


func _pick(tab: String) -> void:
	_tab = tab
	_status = ""
	_scroll.scroll_vertical = 0
	if tab == "Arquivos":
		_file_id = ""
	if tab == "Intranet":
		_browser_page = 0
	_refresh.call_deferred()


func _refresh() -> void:
	if not is_instance_valid(_body) or not visible:
		return
	var prev := get_viewport().gui_get_focus_owner()
	var prev_text := (prev as Button).text if prev is Button else ""
	for n in _body.get_children():
		_body.remove_child(n)
		n.queue_free()
	var why := _state.available(_desk)
	var access := _state.access(_desk)
	_authorized = access
	_launcher(access)
	var pc := _state.pc
	var memory := pc.store.load_warning
	var standard := "    /    ".join([_station, "Aplicativos de trabalho", "Dados locais da empresa"])
	_feedback.text = _status if _status != "" else (memory if memory != "" else standard)
	_feedback.add_theme_color_override("font_color", UI.GOLD if _status != "" or memory != "" else MUTED)
	_body.add_child(_plain(_tab if access or _tab == "Objetos" else _station, 37, INK, UI.TITLE))
	_rule(_body)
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
			"Início": _show_home()
			"Arquivos": _show_files()
			"Intranet": _show_portal()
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
	_set_status(text if ok else fail)


func _show_projects() -> void:
	var pc := _state.pc
	var rows := _state.project_rows(_desk)
	if rows.is_empty():
		_body.add_child(_label("Nenhum projeto ativo.", 21, MUTED))
		return
	if _project.is_empty():
		_project = str(rows[0].id)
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
	var summary := _row(_body)
	var head := _plain(selected.due, 21, ACCENT)
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary.add_child(head)
	_button(summary, "Portal do cliente", _open_project.bind(_project, "Intranet"))
	var meter := ProgressBar.new()
	meter.max_value = 100
	meter.value = roundf(float(selected["progress"]) * 100.0)
	meter.custom_minimum_size.y = 25
	_body.add_child(meter)
	_body.add_child(_plain("Entregas da equipe", 25, UI.GOLD, UI.TITLE))
	var pending := false
	for file: Dictionary in pc.read(PLAYER, _desk, "files", _project):
		if file.kind != "delivery":
			continue
		if file.status != "canceled" and (file.status != "approved" or int(file.day) == pc.day_index()):
			pending = true
		_file_line(file)
	var reply := _row(_body)
	var who: OptionButton
	if _desk == DeskInteractions.OWN_DESK:
		who = _people_picker(reply)
	else:
		var colleague := _state.owner(_desk)
		if colleague != null:
			reply.add_child(_plain(colleague.nome, 19))
	var responsible := func() -> String:
		if who != null:
			return _chosen(who)
		var owner := _state.owner(_desk)
		return owner.id if owner != null else ""
	_button(reply, "Pedir atualização deste projeto", func() -> void:
		_set_status(pc.request_project_update(PLAYER, _desk, responsible.call(), _project)))
	if not pending:
		var order := _row(_body)
		var message := _edit(order, "Orientação para a entrega (opcional)", 180)
		var ask := _button(order, "Pedir entrega", func() -> void:
			var job := pc.assign_delivery(PLAYER, _desk, _project, responsible.call(), message.text)
			_set_result(not job.is_empty(), "Pedido enviado. A entrega ficará em Arquivos quando a pessoa trabalhar à mesa.",
				"A pessoa ou o projeto já tem uma entrega pendente, ou falta espaço."))
		UI.primary(ask)
	else:
		_body.add_child(_label("Uma entrega por projeto ao dia. Abra o arquivo acima para acompanhar a revisão.", 17, MUTED))
	_rule(_body)
	_body.add_child(_plain("Tarefas de acompanhamento", 23, INK, UI.TITLE))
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
	var mail := _paper(_body, UI.INK)
	var top := _row(mail)
	top.add_child(_plain("PARA", 16, ACCENT, UI.NUMBERS))
	var who := _people_picker(top)
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if _mail_target == "":
		_mail_target = _chosen(who)
	for i in who.item_count:
		if who.get_item_metadata(i) == _mail_target:
			who.select(i)
	who.item_selected.connect(func(_i: int) -> void: _mail_target = _chosen(who))
	var files := OptionButton.new()
	files.name = "Anexo"
	files.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	files.add_item("Sem anexo")
	files.set_item_metadata(0, "")
	for file: Dictionary in pc.read(PLAYER, _desk, "files"):
		if file.kind == "draft":
			files.add_item("%s   /   v%d" % [str(file.title).left(31), int(file.revision)])
			files.set_item_metadata(files.item_count - 1, file.id)
			if file.id == _attachment:
				files.select(files.item_count - 1)
	files.item_selected.connect(func(_i: int) -> void: _attachment = _chosen(files))
	top.add_child(files)
	var form := _row(mail)
	var field := _edit(form, "Mensagem de trabalho", 300)
	field.text = _mail_draft
	field.text_changed.connect(func(value: String) -> void: _mail_draft = value)
	var send := _button(form, "Enviar", func() -> void:
		var ok := pc.send_message(PLAYER, _desk, _chosen(who), field.text, _chosen(files))
		if ok:
			_message_peer = _chosen(who)
			_mail_target = _message_peer
			_mail_draft = ""
			_attachment = ""
		_set_result(ok, "Enviado. A pessoa pode ler no próximo período de trabalho à mesa.", "Confira destinatário, texto ou anexo e o espaço disponível."))
	field.text_submitted.connect(func(_v: String) -> void: send.pressed.emit())
	UI.primary(send)
	var filter := _row(_body)
	var inbox := _plain("Caixa de trabalho", 26, UI.GOLD, UI.TITLE)
	inbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filter.add_child(inbox)
	var thread := OptionButton.new()
	filter.add_child(thread)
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
		if _message_peer != "":
			_mail_target = _message_peer
		_refresh.call_deferred())
	if rows.is_empty():
		_body.add_child(_label("Nenhuma mensagem para este filtro.", 19, MUTED))
	for i in range(rows.size() - 1, -1, -1):
		var m: Dictionary = rows[i]
		var incoming: bool = m.to == PLAYER
		var line := _row(_body)
		var address := _label("%s    /    %s" % [_actor_name(m.from), _actor_name(m.to)], 20, UI.GOLD if incoming and not m.read else INK)
		address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(address)
		var receipt := "Lida" if m.read else ("Nova" if incoming else "Enviada")
		line.add_child(_plain("%s   /   Dia %02d  %s" % [receipt, int(m.day), m.clock], 16, MUTED, UI.NUMBERS))
		if m.get("file_id", "") != "":
			_button(line, "Abrir anexo", _open_file.bind(m.file_id))
		if incoming and not m.read:
			_button(line, "Marcar como lida", func() -> void:
				_set_result(pc.mark_read(PLAYER, _desk, m.id), "Marcada como lida.", "Caixa indisponível."))
		if incoming:
			_button(line, "Responder", func() -> void:
				_message_peer = m.from
				_mail_target = m.from
				_scroll.scroll_vertical = 0
				_refresh.call_deferred())
		_body.add_child(_label(m.body, 19, MUTED))
		_rule(_body)


func _show_tickets() -> void:
	var pc := _state.pc
	_body.add_child(_label("Atribua um chamado à equipe. O atendimento avança quando o responsável trabalha no próprio computador.", 19, MUTED))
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
		for i in assign.item_count:
			if assign.get_item_metadata(i) == t.assigned:
				assign.select(i)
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
			_set_status("Não foi possível salvar a anotação. Confira o acesso à mesa e o espaço disponível."))


func _show_objects() -> void:
	_body.add_child(_label("Objetos visíveis na mesa. Você pode pedir para a pessoa contar sobre eles sem tocar em nada.", 20, MUTED))
	for item: String in _items:
		var label := str(DeskInteractions.ITEM_LABELS[item])
		var b := _button(_body, "Conversar: " + label, func() -> void:
			_item = item
			_set_status(_state.ask_item(_desk, item)))
		if item == _item:
			b.add_theme_color_override("font_color", ACCENT)


func _show_home() -> void:
	var pc := _state.pc
	var owner := _state.owner(_desk)
	if owner != null:
		var state := pc.screen_snapshot(_desk)
		var text := "%s    /    %s" % [state.label, owner.cargo]
		if state.has("app"):
			text += "    /    %d min de trabalho nesta jornada" % int(owner.trabalho_min_hoje)
		_body.add_child(_label(text, 19, ACCENT))
	var split := _row(_body, 18)
	var project := _paper(split)
	project.size_flags_stretch_ratio = 1.35
	project.add_child(_plain("PRÓXIMA ENTREGA", 17, Color("9d3c22"), UI.NUMBERS))
	var todos := _state.project_rows(_desk)
	if not todos.is_empty():
		var next: Dictionary = todos[0]
		for row: Dictionary in todos:
			if int(pc.sim.project_by_id(row.id).prazo_dia) < int(pc.sim.project_by_id(next.id).prazo_dia):
				next = row
		var active := pc.sim.project_by_id(next.id)
		var title := _label(str(active.nome), 33, UI.INK)
		title.add_theme_font_override("font", UI.TITLE)
		project.add_child(title)
		project.add_child(_label(str(active.cliente) + "   /   " + next.due, 21, UI.INK))
		var meter := ProgressBar.new()
		meter.value = next.progress * 100.0
		meter.custom_minimum_size.y = 9
		meter.show_percentage = false
		meter.add_theme_stylebox_override("background", UI.box(Color("ccc5ac"), 0, Color.TRANSPARENT, 0, 0))
		meter.add_theme_stylebox_override("fill", UI.box(Color("1b7568"), 0, Color.TRANSPARENT, 0, 0))
		project.add_child(meter)
		project.add_child(_plain("%d%% concluído    /    R$ %s" % [floori(next.progress * 100), OfficeSim._money(active.valor)], 18, UI.INK, UI.NUMBERS))
		var actions := _row(project)
		_button(actions, "Abrir projeto", _open_project.bind(next.id, "Projetos"))
		_button(actions, "Consultar briefing", _open_project.bind(next.id, "Intranet"))
	else:
		project.add_child(_label("Sem projeto em curso.", 23, UI.INK))
	var agenda := _paper(split, UI.INK)
	agenda.add_child(_plain("AGENDA DE HOJE", 17, ACCENT, UI.NUMBERS))
	var shown := 0
	for note: Dictionary in pc.read(PLAYER, _desk, "agenda"):
		if int(note.due_day) != pc.day_index() or note.notified:
			continue
		var mm := int(note.minute)
		agenda.add_child(_label("%02d:%02d    %s" % [mm/60, mm%60, note.title], 19))
		shown += 1
		if shown == 3:
			break
	if shown == 0:
		agenda.add_child(_label("Sem compromissos pendentes.", 20, MUTED))
	for notice: String in _state.agenda(_desk):
		if notice.begins_with("Mesa de "):
			agenda.add_child(_label(notice, 18, ACCENT))
	_button(agenda, "Organizar agenda", _pick.bind("Agenda"))
	_body.add_child(_plain("Em acompanhamento", 27, UI.GOLD, UI.TITLE))
	var pending := 0
	for file: Dictionary in pc.read(PLAYER, _desk, "files"):
		if file.kind == "delivery" and file.active and file.status not in ["approved", "canceled"]:
			_file_line(file)
			pending += 1
			if pending == 4:
				break
	if pending == 0:
		_body.add_child(_label("Sem entregas na fila. Abra um projeto para distribuir o trabalho.", 19, MUTED))
	var actions := _row(_body)
	UI.primary(_button(actions, "Escrever mensagem", _pick.bind("Mensagens")))
	_button(actions, "Novo documento", _new_document.bind("", "", ""))
	_button(actions, "Pedir entrega", _pick.bind("Projetos"))
	_button(actions, "Acionar suporte", _pick.bind("Chamados"))
	_rule(_body)
	var notices := pc.read(PLAYER, _desk, "messages")
	for i in range(notices.size() - 1, -1, -1):
		var m: Dictionary = notices[i]
		if m.to == PLAYER and not m.read:
			_body.add_child(_label("Nova mensagem de %s    /    %s" % [_actor_name(m.from), str(m.body).left(100)], 18, ACCENT))
			break


func _open_project(id: String, surface: String) -> void:
	_project = id
	_pick(surface)


func _show_portal() -> void:
	var pc := _state.pc
	var content: Dictionary = pc.work.portal
	var projects := _state.project_rows(_desk)
	if projects.is_empty():
		_body.add_child(_label("O portal não tem projetos ativos.", 20, MUTED))
		return
	if pc.sim.project_by_id(_project).is_empty():
		_project = projects[0].id
	var current := pc.sim.project_by_id(_project)
	var bar := _row(_body)
	var scope := OptionButton.new()
	scope.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(scope)
	for project: Dictionary in projects:
		scope.add_item(project.title)
		scope.set_item_metadata(scope.item_count-1, project.id)
		if project.id == _project:
			scope.select(scope.item_count-1)
	scope.item_selected.connect(func(_i: int) -> void:
		_project = _chosen(scope)
		_refresh.call_deferred())
	_button(bar, "Abrir projeto", _open_project.bind(_project, "Projetos"))
	var site := _paper(_body)
	site.add_child(_plain("intranet.local  /  %s  /  %s" % [pc.sim.company.id, ["briefing", "conferência", "manual"][_browser_page]], 17, Color("3d625d"), UI.NUMBERS))
	var tabs := _row(site)
	var brand := _plain(content.portal, 31, UI.INK, UI.TITLE)
	brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(brand)
	for i in 3:
		var b := _button(tabs, ["Briefing", "Conferência", "Manual"][i], func() -> void:
			_browser_page = i
			_refresh.call_deferred())
		b.toggle_mode = true
		b.set_pressed_no_signal(i == _browser_page)
	_rule(site)
	site.add_child(_plain("%s    /    %s" % [current.cliente, content.category], 20, Color("953a22")))
	var page := str(content.brief)
	if _browser_page == 1:
		page = "•  " + "\n•  ".join(PackedStringArray(content.checks))
	elif _browser_page == 2:
		page = content.manual
	site.add_child(_plain(current.nome, 36, UI.INK, UI.TITLE))
	site.add_child(_label(page, 23, UI.INK))
	site.add_child(_plain("Revisão até o dia %02d" % int(current.prazo_dia), 19, UI.INK, UI.NUMBERS))
	var actions := _row(site)
	_button(actions, "Criar documento com esta página", _new_document.bind(str(current.nome), str(current.cliente) + "\n\n" + page, _project))
	_button(actions, "Adicionar conferência às tarefas", func() -> void:
		var saved := 0
		var tasks := pc.read(PLAYER, _desk, "tasks", _project)
		for item: String in content.checks:
			if tasks.any(func(t: Dictionary) -> bool: return t.title == item):
				continue
			if not pc.add_task(PLAYER, _desk, _project, item).is_empty():
				saved += 1
		_set_status("Conferência atualizada. %d tarefas adicionadas ao projeto." % saved))
	_body.add_child(_label("Apenas páginas internas e dados fictícios desta empresa.", 17, MUTED))


func _new_document(title: String, body: String, project: String) -> void:
	if _unsaved.has("") and (_unsaved[""].title != "" or _unsaved[""].body != ""):
		_open_file("new")
		_status = "Salve o documento em andamento antes de criar outro."
		return
	_draft = {"id": "", "title": title, "body": body, "project": project}
	_unsaved[""] = _draft
	_file_id = "new"
	_tab = "Arquivos"
	_status = ""
	_scroll.scroll_vertical = 0
	_refresh.call_deferred()


func _open_file(id: String) -> void:
	_file_id = id
	_tab = "Arquivos"
	_status = ""
	_scroll.scroll_vertical = 0
	_refresh.call_deferred()


func _file_line(file: Dictionary) -> void:
	var row := _row(_body)
	var kind := {"draft": "Rascunho", "copy": "Anexo", "delivery": "Entrega"}.get(file.kind, "Arquivo") as String
	if file.kind == "delivery":
		kind = FILE_STATUS.get(file.status, "Entrega") if file.active else "Encerrada"
	var mark := _plain(kind, 19, UI.GOLD if file.get("status") == "review" else ACCENT, UI.TITLE)
	mark.custom_minimum_size.x = 168
	row.add_child(mark)
	var l := _label(file.title, 20)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	row.add_child(_plain(_actor_name(file.owner), 18, MUTED))
	row.add_child(_plain("Dia %02d   %s" % [int(file.day), file.clock], 16, MUTED, UI.NUMBERS))
	_button(row, "Abrir", _open_file.bind(file.id))


func _show_files() -> void:
	var pc := _state.pc
	var all := pc.read(PLAYER, _desk, "files")
	var actions := _row(_body)
	if _file_id != "":
		_button(actions, "Todos os arquivos", _pick.bind("Arquivos"))
	else:
		UI.primary(_button(actions, "Novo documento", _new_document.bind("", "", "")))
		actions.add_child(_plain("Seus rascunhos, anexos e entregas da equipe", 18, MUTED))
		if _unsaved.has(""):
			_button(actions, "Continuar escrevendo", _open_file.bind("new"))
		if all.is_empty():
			_body.add_child(_label("Sua pasta está vazia. Crie um documento ou copie uma página da intranet.", 20, MUTED))
		for file: Dictionary in all:
			_file_line(file)
			_rule(_body)
		return
	var selected: Dictionary = {}
	for file: Dictionary in all:
		if file.id == _file_id:
			selected = file
			break
	if _file_id == "new" and _unsaved.has(""):
		selected = _unsaved[""]
	elif selected.is_empty():
		_body.add_child(_label("Arquivo indisponível nesta sessão.", 20))
		return
	if selected.get("kind", "draft") == "draft":
		_document_editor(selected, actions)
		return
	var page := _paper(_body)
	page.add_child(_plain("De %s     /     Dia %d   %s     /     versão %d" % [_actor_name(selected.owner), int(selected.day), selected.clock, int(selected.revision)], 18, UI.INK, UI.NUMBERS))
	var title := _label(selected.title, 32, UI.INK)
	title.add_theme_font_override("font", UI.TITLE)
	page.add_child(title)
	if selected.kind == "delivery":
		page.add_child(_plain(FILE_STATUS.get(selected.status, ""), 20, Color("973b23")))
		if not str(selected.instruction).is_empty():
			page.add_child(_label("Orientação da chefia    /    " + str(selected.instruction), 19, Color("754124")))
	_rule(page)
	page.add_child(_label(selected.body if selected.body != "" else "A pessoa precisa trabalhar no próprio computador para preparar a entrega. Feche a estação e acompanhe a caixa de entrada.", 20, UI.INK))
	_button(actions, "Editar uma cópia", _new_document.bind(selected.title, selected.body, selected.project if selected.active else ""))
	if selected.kind == "delivery" and selected.status not in ["approved", "canceled"]:
		if selected.active and selected.status == "review":
			var review := _row(_body)
			var advice := _edit(review, "O que precisa mudar?", 180)
			_button(review, "Pedir correção", func() -> void:
				_set_result(pc.review_delivery(PLAYER, _desk, selected.id, "revise", advice.text), "Orientação enviada.", "Descreva a correção e confira se o projeto continua ativo."))
			var ok := _button(review, "Aprovar entrega", func() -> void:
				_set_result(pc.review_delivery(PLAYER, _desk, selected.id, "approve"), "Entrega aprovada. A pessoa ganhou motivação e 30 minutos de ritmo extra.", "Não foi possível aprovar a entrega."))
			UI.primary(ok)
			ok.tooltip_text = "Aumenta a motivação e o ritmo de trabalho por 30 minutos de jogo."
		_button(actions, "Cancelar pedido", func() -> void:
			_set_result(pc.review_delivery(PLAYER, _desk, selected.id, "cancel"), "Pedido cancelado.", "Não foi possível cancelar."))


func _document_editor(file: Dictionary, actions: Control) -> void:
	var pc := _state.pc
	_draft = _unsaved.get(file.id, file.duplicate(true))
	_unsaved[file.id] = _draft
	var title := _edit(_body, "Nome do documento", 72)
	title.text = _draft.title
	title.text_changed.connect(func(v: String) -> void: _draft.title = v)
	var body := TextEdit.new()
	body.text = _draft.body
	body.custom_minimum_size.y = 390
	body.placeholder_text = "Escreva seu documento aqui."
	body.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	body.add_theme_font_size_override("font_size", 21)
	body.add_theme_stylebox_override("normal", UI.box(UI.PAPER, 1, Color.TRANSPARENT, 26, 20))
	body.add_theme_color_override("font_color", UI.INK)
	body.add_theme_color_override("caret_color", UI.INK)
	body.add_theme_color_override("font_placeholder_color", Color("42615f"))
	_body.add_child(body)
	var footer := _row(_body)
	var counter := _plain("%d / 1600" % body.text.length(), 17, MUTED, UI.NUMBERS)
	counter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(counter)
	body.text_changed.connect(func() -> void:
		_draft.body = body.text
		counter.text = "%d / 1600" % body.text.length()
		counter.modulate = UI.RED if body.text.length() > 1600 else Color.WHITE)
	var save := _button(footer, "Salvar documento", func() -> void:
		var changed := pc.save_file(PLAYER, _desk, file.id, title.text, body.text, _draft.get("project", ""))
		if not changed.is_empty():
			_file_id = changed.id
			_unsaved.erase(file.id)
			_draft = changed
		_set_result(not changed.is_empty(), "Documento salvo na sua pasta.", "Confira o título, o limite de 1600 caracteres e o espaço disponível."))
	UI.primary(save)
	if file.id != "":
		_button(actions, "Enviar versão salva", func() -> void:
			_attachment = file.id
			_pick("Mensagens"))
		var remove := _button(actions, "Excluir rascunho", Callable())
		remove.pressed.connect(func() -> void:
			if not remove.has_meta("confirm"):
				remove.set_meta("confirm", true)
				remove.text = "Confirmar exclusão"
				return
			var ok := pc.delete_file(PLAYER, _desk, file.id)
			if ok:
				_file_id = ""
				_unsaved.erase(file.id)
				_draft = {}
			_set_result(ok, "Rascunho excluído. Cópias já enviadas foram mantidas.", "O arquivo não pôde ser excluído."))
