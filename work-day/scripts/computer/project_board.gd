extends VBoxContainer
## O quadro mostra dois fluxos independentes. A entrega vem do trabalho na estação.
## Mover cartões de acompanhamento não altera os pontos do contrato.

signal changed(feedback: String)
signal selected(project: String)
signal file_requested(file: String)
signal brief_requested

const UI = preload("res://scripts/ui/office_theme.gd")
const Photo = preload("res://scripts/ui/staff_photo.gd")
const Work = preload("res://scripts/computer/workstation.gd")
const BOSS := ComputerSystem.BOSS
const PHASES := ["Delegar", "Produção", "Revisão", "Aprovada"]
const TITLES := ["A fazer", "Em andamento", "Concluídas"]
const COLORS := [Color("f9b08e"),UI.GOLD,UI.MINT]
const PAPER := [Color("f5ecda"),Color("ffe3a2"),Color("c1ebd6")]
const DARK := Color("0b242b")
const GREEN := Color("176356")
const MUTED := Color("48625f")

var _pc: ComputerSystem
var _desk: String
var _project: String
var _draft: Dictionary
var _delivery := {}
var _person: Employee
var _tasks: Array = []
var _history: Array[Dictionary] = []
var _actors: Array[Employee] = []
var _busy := false
var _focus: Control
var _photo := Photo.new()
var _proposal := LineEdit.new()
var _note: LineEdit
var _lanes: Array[PanelContainer] = []
var _task_views := {}


func build(state: DeskInteractions, desk: String, project: String, draft: Dictionary,
		header: HBoxContainer, rows: Array) -> void:
	_pc = state.pc
	_desk = desk
	_project = project
	_draft = draft
	add_theme_constant_override("separation",13)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(_photo)
	var reviews := {}
	for file: Dictionary in _pc.read(BOSS,_desk,"files"):
		if file.kind != "delivery":
			continue
		if file.status == "review":
			reviews[file.project] = true
		if file.project != _project:
			continue
		_history.append(file)
		if _delivery.is_empty() and file.status != "canceled" and (file.status != "approved" or int(file.day) == _pc.day_index()):
			_delivery = file
	_contacts(state)
	_header(header,rows,reviews)
	_summary(_pc.sim.project_by_id(project))
	for row: Dictionary in rows:
		if row.id == project and row.has("workflow"):
			_stage(row.workflow)
	_handoff()
	_organize()
	if _focus != null:
		_focus.grab_focus.call_deferred()


func _contacts(state: DeskInteractions) -> void:
	if not _delivery.is_empty():
		_person = _pc.sim.by_id.get(_delivery.owner)
		return
	if _desk != DeskInteractions.OWN_DESK:
		_person = state.owner(_desk)
		return
	# Sugerir primeiro a pessoa disponível que já está trabalhando.
	var choice := -1
	for e: Employee in _pc.sim.staff:
		if e.gone() or e.mesa == "":
			continue
		_actors.append(e)
		var rank := 2 if _pc.work._working(e) else (1 if e.present() else 0)
		if _pc.work._may_assign(_project,e.id):
			rank += 3
		if e.id == _draft.get("owner",""):
			rank = 10
		if rank > choice:
			choice = rank
			_person = e


func _row(parent: Control, gap := 10) -> HBoxContainer:
	var node := HBoxContainer.new()
	node.add_theme_constant_override("separation",gap)
	parent.add_child(node)
	return node


func _stack(parent: Control, gap := 6) -> VBoxContainer:
	var node := VBoxContainer.new()
	node.add_theme_constant_override("separation",gap)
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(node)
	return node


func _panel(parent: Control, color: Color, dx := 16, dy := 12) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", UI.box(color,3,Color.TRANSPARENT,dx,dy))
	parent.add_child(panel)
	return panel


func _text(parent: Control, text: String, size_ := 19, color := UI.TEXT, font: Font = UI.FACE, grow := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color",color)
	l.add_theme_font_size_override("font_size",size_)
	l.add_theme_font_override("font",font)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if grow:
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	parent.add_child(l)
	return l


func _button(parent: Control, title: String, action: Callable, tint := Color.TRANSPARENT) -> Button:
	var b := Button.new()
	b.text = title
	b.accessibility_name = title
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size.y = 37
	b.add_theme_font_size_override("font_size",18)
	b.pressed.connect(action)
	if tint.a > 0:
		b.add_theme_stylebox_override("normal",UI.box(tint,2,Color.TRANSPARENT,12,6))
		b.add_theme_stylebox_override("hover",UI.box(tint.lightened(0.15),2,Color.TRANSPARENT,12,6))
		for mod: String in ["font_color","font_hover_color","font_focus_color"]:
			b.add_theme_color_override(mod,UI.INK)
	parent.add_child(b)
	return b


func _field(parent: Control, field: LineEdit, hint: String, key: String, length: int) -> void:
	field.max_length = length
	field.text = _draft.get(key,"")
	field.placeholder_text = hint
	field.accessibility_name = hint
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.custom_minimum_size.y = 39
	field.text_changed.connect(func(value: String) -> void: _draft[key] = value)
	field.add_theme_color_override("font_placeholder_color",Color("9eb7b3"))
	parent.add_child(field)


func _header(header: HBoxContainer, rows: Array, reviews: Dictionary) -> void:
	# Cada contrato mantém seu id mesmo quando clientes ou nomes se repetem.
	if rows.size() <= 4:
		for row: Dictionary in rows:
			var id: String = row.id
			var current := id == _project
			var title: String = _pc.sim.project_by_id(id).cliente
			var tab := _button(header,("•  " if reviews.has(id) else "")+title,selected.emit.bind(id),UI.PAPER if current else Color.TRANSPARENT)
			tab.set_meta("project_id",id)
			tab.accessibility_name = row.title
			tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tab.clip_text = true
			tab.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			tab.tooltip_text = row.title + ("   ·   Para revisar" if reviews.has(id) else "")
			tab.toggle_mode = true
			tab.set_pressed_no_signal(current)
	else:
		var selector := OptionButton.new()
		selector.name = "ProjectPicker"
		header.add_child(selector)
		selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		selector.fit_to_longest_item = false
		selector.clip_text = true
		for row: Dictionary in rows:
			selector.add_item(("•  " if reviews.has(row.id) else "")+row.title)
			selector.set_item_metadata(selector.item_count-1,row.id)
			if row.id == _project:
				selector.select(selector.item_count-1)
		selector.item_selected.connect(func(i: int) -> void: selected.emit(selector.get_item_metadata(i)))
	_button(header,"Briefing",brief_requested.emit).tooltip_text = "Abrir o portal do cliente"


func _summary(p: Dictionary) -> void:
	var bar := _row(_panel(self,UI.PAPER,20,11),21)
	var ratio := clampf(float(p.feito)/maxf(1.0,float(p.pontos)),0.0,1.0)
	var wheel := Control.new()
	wheel.custom_minimum_size = Vector2(99,99)
	wheel.accessibility_name = "Progresso do contrato %d%%" % floori(100*ratio)
	bar.add_child(wheel)
	wheel.draw.connect(_draw_wheel.bind(wheel,ratio))
	var title := _stack(bar,1)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_text(title,str(p.cliente).to_upper(),16,GREEN,UI.NUMBERS,true)
	_text(title,p.nome,37,UI.INK,UI.TITLE,true)
	_text(title,"%d de %d pontos" % [floori(float(p.feito)), int(p.pontos)],17,MUTED,UI.FACE,true)
	var remaining := int(p.prazo_dia) - _pc.sim.day
	var due := "Hoje" if remaining == 0 else ("Atrasado" if remaining < 0 else "Dia %02d" % int(p.prazo_dia))
	_stat(bar,"PRAZO",due,Color("a33a25") if remaining <= 1 else UI.INK)
	_stat(bar,"CONTRATO","R$ "+OfficeSim._money(p.valor),UI.INK)


## A etapa do contrato (agência e central). Delegar aqui usa a mesma regra do chat.
func _stage(flow: Dictionary) -> void:
	var bar := _row(_panel(self, Color("dfe9dc"), 20, 8), 14)
	_text(bar, "ETAPA %d DE %d" % [int(flow.stage), int(flow.total)], 16, GREEN, UI.NUMBERS)
	var info := _stack(bar, 0)
	_text(info, flow.label, 21, UI.INK, UI.FACE, true)
	_text(info, str(flow.note) + ("   ·   " + str(flow.last_handoff) if flow.last_handoff != "" else ""), 16, MUTED, UI.FACE, true)
	if flow.assignee != "":
		_text(bar, "Com " + str(flow.assignee), 18, GREEN)
	elif _pc.sim.agency_flow.allows_delegation() and _person != null and _desk == DeskInteractions.OWN_DESK:
		var give := _button(bar, "Passar a etapa para " + _person.apelido, func() -> void:
			var why := _pc.sim.offer_stage_delegation(_person, _project) if _pc.may_use(BOSS, _desk) else "Volte ao computador."
			changed.emit(why if why != "" else _person.apelido + " assumiu a etapa."))
		give.name = "DelegateStage"
		give.tooltip_text = "Além da entrega: quem assume a etapa valida o trabalho para o contrato avançar."


func _stat(parent: Control, title: String, value: String, color: Color) -> void:
	var line := ColorRect.new()
	line.color = Color("cdc7b5")
	line.custom_minimum_size = Vector2(2,58)
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(line)
	var s := _stack(parent,2)
	s.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_text(s,title,16,MUTED,UI.NUMBERS)
	_text(s,value,32,color,UI.TITLE)


func _draw_wheel(wheel: Control, ratio: float) -> void:
	var c := wheel.size*0.5
	for i in 36:
		var a := TAU*i/36.0-PI*0.5
		var b := a+TAU/36.0*0.85
		var color := GREEN if i+0.5 < ratio*36.0 else Color("ccc9b8")
		wheel.draw_arc(c,42,a,b,4,color,8,true)
	wheel.draw_string(UI.TITLE,Vector2(0,c.y+9),"%d%%" % floori(100*ratio),HORIZONTAL_ALIGNMENT_CENTER,wheel.size.x,29,UI.INK)


func _handoff() -> void:
	var doc := _delivery
	if doc.is_empty() or doc.status == "review":
		_note = LineEdit.new()
	var block := _stack(_panel(self,DARK,17,13),9)
	var top := _row(block,24)
	var identity := _row(top,12)
	identity.custom_minimum_size.x = 319
	var portrait := _photo.frame(identity,89)
	if _person != null:
		_photo.show_person(portrait,_person.to_data())
	else:
		portrait.get_parent().hide()
	var person := _stack(identity,2)
	person.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_text(person,"RESPONSÁVEL",15,UI.SOFT,UI.NUMBERS)
	if not _actors.is_empty():
		var picker := OptionButton.new()
		picker.fit_to_longest_item = false
		picker.clip_text = true
		picker.custom_minimum_size.y = 38
		picker.tooltip_text = "Escolher quem vai preparar a entrega"
		picker.accessibility_name = "Responsável"
		picker.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		picker.add_theme_color_override("font_color",UI.PAPER)
		person.add_child(picker)
		for actor in _actors:
			picker.add_item(actor.nome)
			picker.set_item_metadata(picker.item_count-1,actor.id)
			if actor == _person:
				picker.select(picker.item_count-1)
		picker.item_selected.connect(func(i: int) -> void:
			_draft.owner = picker.get_item_metadata(i)
			changed.emit(""))
	else:
		_text(person,_person.nome if _person else "Sem responsável",22,UI.TEXT,UI.FACE,true)
	var role := _person.cargo if _person else ""
	if _person and not _person.present():
		role += "   ·   Fora"
	_text(person,role,17,UI.MINT,UI.FACE,true)
	var center := _stack(top,4)
	center.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var meta := _row(center)
	_text(meta,_pc.work.portal.document,25,UI.PAPER,UI.TITLE,true)
	var status: String = doc.get("status","")
	var message: String = Work.STATUS.get(status,"")
	if status == "working":
		var left := _remaining(doc)
		message = "Faltam %d min à mesa" % left if left > 0 else "Finalizando"
	if doc.get("revision",0) > 0:
		message += "   ·   v%d" % int(doc.revision)
	if message != "":
		_text(meta,message,17,UI.GOLD)
	_steps(center,status)
	if doc.is_empty():
		var ask := _button(top,"Delegar",_assign,UI.GOLD)
		ask.name = "Assign"
		ask.custom_minimum_size.x = 138
		ask.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ask.disabled = _person == null or not _pc.work._may_assign(_project,_person.id)
		if ask.disabled:
			ask.tooltip_text = "Escolha alguém com estação e sem outra entrega em aberto."
			_text(person,"Indisponível",16,UI.RED)
		var options := _row(block)
		_field(options,_note,"Orientação para a entrega (opcional)","order",180)
		_note.text_submitted.connect(func(_text_: String) -> void:
			if not ask.disabled:
				_assign())
		_button(options,"Pedir atualização",_request).disabled = _person == null
	elif status == "review":
		var controls := _stack(top)
		controls.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		controls.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_button(controls,"Aprovar",_review.bind("approve"),UI.MINT).name = "Approve"
		_button(controls,"Ver arquivo",file_requested.emit.bind(doc.id))
		var preview := _text(block,str(doc.body).get_slice("\n\n",1),18,UI.PAPER,UI.FACE,true)
		preview.tooltip_text = doc.body
		preview.mouse_filter = Control.MOUSE_FILTER_PASS
		var correction := _row(block)
		_field(correction,_note,"O que precisa mudar?","revise",180)
		var send := _button(correction,"Pedir ajuste",_review.bind("revise"))
		send.name = "Revise"
		send.disabled = _note.text.strip_edges().is_empty()
		_note.text_changed.connect(func(value: String) -> void: send.disabled = value.strip_edges().is_empty())
		_note.text_submitted.connect(func(_text_: String) -> void: _review("revise"))
	else:
		var controls := _stack(top)
		controls.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		controls.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_button(controls,"Ver arquivo",file_requested.emit.bind(doc.id),UI.MINT if status == "approved" else UI.GOLD)
		if status != "approved":
			_button(controls,"Pedir atualização",_request).disabled = _person == null
			if doc.instruction != "":
				_text(block,doc.instruction,18,UI.SOFT,UI.FACE,true)
	if _history.size() > (0 if doc.is_empty() else 1):
		_documents(block)


func _documents(parent: Control) -> void:
	var list := OptionButton.new()
	list.fit_to_longest_item = false
	list.add_item("Histórico de entregas  (%d)" % _history.size())
	for doc in _history:
		var person: Employee = _pc.sim.by_id.get(doc.owner)
		list.add_item("Dia %02d   ·   %s   ·   %s" % [int(doc.day), person.nome if person else "Ex-colega",Work.STATUS.get(doc.status,"")])
		list.set_item_metadata(list.item_count-1,doc.id)
	list.item_selected.connect(func(i: int) -> void:
		if i > 0:
			file_requested.emit(list.get_item_metadata(i)))
	parent.add_child(list)


func _remaining(doc: Dictionary) -> int:
	var expected := 8 if doc.revision > 0 else 12
	if _person == null or doc.get("work_day",-1) != _pc.day_index():
		return expected
	return clampi(ceili(float(doc.finish)-_person.trabalho_min_hoje),0,expected)


func _steps(parent: Control, status: String) -> void:
	var phase: int = {"queued":1,"working":1,"revise":1,"review":2,"approved":3}.get(status,0)
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(365,49)
	bar.accessibility_name = "Etapa atual "+PHASES[phase]
	parent.add_child(bar)
	var fraction := 0.0
	if status == "working":
		fraction = 1.0 - float(_remaining(_delivery))/(8 if _delivery.revision > 0 else 12)
	bar.draw.connect(func() -> void:
		var span := (bar.size.x-106)/3.0
		var start := Vector2(53,13)
		bar.draw_line(start,start+Vector2.RIGHT*span*3,UI.LINE,4,true)
		bar.draw_line(start,start+Vector2.RIGHT*span*(phase+fraction),UI.MINT,4,true)
		for i in 4:
			var p := start+Vector2.RIGHT*span*i
			var done := i < phase or status == "approved"
			var ink := UI.MINT if done else (UI.GOLD if i == phase else UI.SOFT)
			bar.draw_circle(p,11,DARK)
			bar.draw_arc(p,8.5,0,TAU,24,ink,2.5,true)
			if done:
				_checkmark(bar,p,ink)
			elif i == phase:
				bar.draw_circle(p,4.1,ink)
			bar.draw_string(UI.FACE,Vector2(p.x-53,44),PHASES[i],HORIZONTAL_ALIGNMENT_CENTER,106,17,ink))


func _checkmark(control: Control, p: Vector2, color: Color) -> void:
	control.draw_polyline(PackedVector2Array([p+Vector2(-4,0),p+Vector2(-1,3),p+Vector2(5,-4)]),color,2.2,true)


func _request() -> void:
	if _person and not _busy:
		_busy = true
		changed.emit(_pc.request_project_update(BOSS,_desk,_person.id,_project))


func _assign() -> void:
	if _person == null or _busy:
		return
	var job := _pc.assign_delivery(BOSS,_desk,_project,_person.id,_note.text)
	_busy = true
	if not job.is_empty():
		_draft.erase("order")
		changed.emit("Pedido enviado a %s. A produção começa na estação de trabalho." % _person.apelido)
	else:
		changed.emit("Não foi possível delegar. Verifique a disponibilidade e o acesso à mesa.")


func _review(decision: String) -> void:
	if _busy or (decision == "revise" and _note.text.strip_edges() == ""):
		return
	_busy = true
	var ok := _pc.review_delivery(BOSS,_desk,_delivery.id,decision,_note.text)
	if ok:
		_draft.erase("revise")
		changed.emit("Aprovada. %s trabalha mais rápido pelos próximos 30 minutos." % _person.apelido if decision == "approve" else "Ajuste enviado a %s." % _person.apelido)
	else:
		changed.emit("A revisão não está mais disponível.")


func _organize() -> void:
	_tasks = _pc.read(BOSS,_desk,"tasks",_project)
	var groups := [[],[],[]]
	var included := {}
	for task: Dictionary in _tasks:
		var stage := ProjectsModule.STATES.find(task.state)
		if stage >= 0:
			groups[stage].append(task)
			included[str(task.title).to_lower()] = true
	# As verificações do briefing são sugestões. Só geram tarefas persistidas
	# quando a chefia as inicia, inclusive arrastando para outra etapa.
	for title: String in _pc.work.portal.checks:
		if not included.has(title.to_lower()):
			groups[0].append({"id":"","title":title,"state":"todo"})
	var bar := _row(self,14)
	_text(bar,"Tarefas",27,UI.TEXT,UI.TITLE)
	_text(bar,"%d/%d" % [groups[2].size(),groups[0].size()+groups[1].size()+groups[2].size()],18,UI.MINT,UI.NUMBERS)
	_proposal.name = "TaskTitle"
	_field(bar,_proposal,"Nova tarefa de acompanhamento","task",120)
	_proposal.text_submitted.connect(func(_value: String) -> void: _add())
	_button(bar,"+  Adicionar",_add,UI.PAPER).name = "AddTask"
	var row := _row(self,12)
	for i in 3:
		var lane := _panel(row,Color("102b31"),11,10)
		lane.custom_minimum_size.y = 202
		_lanes.append(lane)
		_drag(lane,i)
		var list := _stack(lane,8)
		var head := _row(list,9)
		var icon := Control.new()
		icon.custom_minimum_size.x = 28
		icon.draw.connect(_draw_state.bind(icon,i))
		head.add_child(icon)
		_text(head,TITLES[i],23,COLORS[i],UI.TITLE,true)
		_text(head,str(groups[i].size()),18,COLORS[i],UI.NUMBERS)
		for task: Dictionary in groups[i]:
			_card(list,task,i)
		if groups[i].is_empty():
			var empty := _panel(list,Color("153940"),8,8)
			empty.size_flags_vertical = Control.SIZE_EXPAND_FILL
			_drag(empty,i)
			var hint := "Arraste uma tarefa" if i < 2 else "Arraste para concluir"
			var l := _text(empty,hint,18,UI.SOFT)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			empty.draw.connect(_draw_target.bind(empty,i))


func _draw_state(icon: Control, i: int) -> void:
	var c := icon.size*0.5
	icon.draw_arc(c,9.5,0,TAU,24,COLORS[i],2,true)
	if i == 1:
		icon.draw_line(c,c+Vector2(0,-6),COLORS[i],2,true)
		icon.draw_line(c,c+Vector2(5,2),COLORS[i],2,true)
	elif i == 2:
		_checkmark(icon,c,COLORS[i])


func _draw_target(empty: Control, i: int) -> void:
	var w := empty.size.x-6
	var h := empty.size.y-6
	var c: Color = COLORS[i]
	c.a = 0.26
	for line: Array in [[Vector2(6,6), Vector2(w,6)], [Vector2(6,h),Vector2(w,h)], [Vector2(6,6),Vector2(6,h)],[Vector2(w,6),Vector2(w,h)]]:
		empty.draw_dashed_line(line[0],line[1],c,1.4,6)


func _card(list: VBoxContainer, task: Dictionary, stage: int) -> void:
	var card := _panel(list,PAPER[stage],13,9)
	card.mouse_default_cursor_shape = Control.CURSOR_DRAG
	card.tooltip_text = task.title
	_drag(card,stage,task)
	var stack := _stack(card,4)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title := _text(stack,task.title,19,UI.INK)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.max_lines_visible = 3
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var actions := _row(stack,6)
	actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if stage > 0:
		var back := _card_action(actions,"←",_move.bind(task,stage-1))
		back.tooltip_text = "Voltar para "+TITLES[stage-1]
		back.accessibility_name = back.tooltip_text + "   " + task.title
	var hint := "SUGESTÃO" if task.id.is_empty() else "CHEFIA"
	_text(actions,hint,14,MUTED,UI.NUMBERS,true)
	var next := 1 if stage == 2 else stage+1
	var label: String = ["Iniciar  →","Concluir  →","Reabrir"][stage]
	var action := _card_action(actions,label,_move.bind(task,next))
	action.accessibility_name = label+"   "+task.title
	_task_views[task.title] = {"node":card,"action":action,"stage":stage}
	if task.id != "" and _draft.get("moved","") == task.id:
		_draft.erase("moved")
		_focus = action
		card.create_tween().tween_property(card,"modulate:a",1.0,0.23).from(0.28)


func _card_action(parent: Control, label: String, callback: Callable) -> Button:
	var b := _button(parent,label,callback)
	b.custom_minimum_size = Vector2(36,31)
	b.add_theme_font_size_override("font_size",17)
	b.add_theme_stylebox_override("normal",UI.box(Color("0c3c3b16"),2,Color.TRANSPARENT,10,4))
	b.add_theme_stylebox_override("hover",UI.box(Color("0c3c3b36"),2,Color.TRANSPARENT,10,4))
	b.add_theme_stylebox_override("focus",UI.box(Color.TRANSPARENT,2,GREEN,10,4))
	for s: String in ["font_color","font_hover_color","font_focus_color"]:
		b.add_theme_color_override(s,UI.INK)
	return b


func _drag(control: Control, stage: int, task := {}) -> void:
	# Só aceita cartões arrastados a partir do quadro atual.
	control.set_drag_forwarding(
		_begin_drag.bind(control,task) if not task.is_empty() else Callable(),
		_accept_drag.bind(stage),
		_drop.bind(stage))


func _begin_drag(_pos: Vector2, control: Control, task: Dictionary) -> Variant:
	if _busy:
		return null
	var preview := Label.new()
	preview.text = task.title
	preview.add_theme_stylebox_override("normal",UI.box(UI.PAPER,2,UI.INK,14,9))
	preview.add_theme_color_override("font_color",UI.INK)
	preview.add_theme_font_override("font",UI.FACE)
	preview.add_theme_font_size_override("font_size",18)
	control.set_drag_preview(preview)
	return {"board":get_instance_id(),"task":task}


func _accept_drag(_pos: Vector2, data: Variant, stage: int) -> bool:
	return not _busy and data is Dictionary and data.get("board") == get_instance_id() and data.get("task",{}).get("state") != ProjectsModule.STATES[stage]


func _drop(pos: Vector2, data: Variant, stage: int) -> void:
	if _accept_drag(pos,data,stage):
		_move(data.task,stage)


func _add() -> void:
	if _proposal.text.strip_edges() == "" or _busy:
		return
	var task := _pc.add_task(BOSS,_desk,_project,_proposal.text)
	_busy = true
	if task.is_empty():
		changed.emit("Não foi possível adicionar a tarefa.")
		return
	_draft.erase("task")
	_draft.moved = task.id
	changed.emit("Tarefa adicionada.")


func _move(task: Dictionary, stage: int) -> void:
	if _busy:
		return
	_busy = true
	var item := task
	var phase: String = ProjectsModule.STATES[stage]
	var ok := false
	if item.id == "":
		item = _pc.add_task(BOSS,_desk,_project,item.title,phase)
		ok = not item.is_empty()
	else:
		ok = _pc.update_task(BOSS,_desk,_project,item.id,phase)
	if not ok:
		changed.emit("Não foi possível mover a tarefa.")
		return
	_draft.moved = item.id
	changed.emit("Tarefa concluída." if stage == 2 else "Tarefa movida para "+TITLES[stage]+".")
