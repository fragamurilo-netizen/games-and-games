extends Node
## --headless -- --tool=project_board_test
## --out=/... em Vulkan fotografa uma campanha de teste em memória.

const BOSS := ComputerSystem.BOSS
const DESK := DeskInteractions.OWN_DESK
const Board = preload("res://scripts/computer/project_board.gd")
var _desk: DeskOverlay
var _company := ""
var _out := ""
var _checks := 0
var _failed := 0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
			DirAccess.make_dir_recursive_absolute(_out)
	for cid: String in ["agencia","advocacia","atendimento"]:
		_company = cid
		await _case()
		if _out:
			break
	print("BOARD_REPORT checks ",_checks," failed ",_failed)
	get_tree().quit(1 if _failed else 0)


func _check(ok: bool, title: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		push_error(_company+" "+title)


func _board() -> Board:
	return _desk._board as Board


func _frame(photo := "") -> void:
	for i in 3:
		await get_tree().process_frame
	var board := _board()
	_check(is_instance_valid(board),"quadro aberto")
	if not board:
		return
	var viewport := get_viewport().get_visible_rect()
	_check(viewport.encloses(_desk._close.get_global_rect()),"fechar acessível")
	_check(_desk._body.size.x <= _desk._scroll.size.x+1,"largura do quadro %d / %d" % [_desk._body.size.x,_desk._scroll.size.x])
	for panel: PanelContainer in board._lanes:
		_check(panel.size.x > 345,"coluna legível %d" % panel.size.x)
	if not _out or not photo:
		return
	for i in 120:
		if board._photo._target and board._photo._target.texture:
			break
		await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	_check(get_viewport().get_texture().get_image().save_png(_out.path_join(photo+".png")) == OK,"foto "+photo)


func _press(id: String) -> void:
	var button := _board().find_child(id,true,false) as Button
	_check(button != null and not button.disabled, "botão "+id)
	if button != null and not button.disabled:
		button.pressed.emit()


func _mouse(pos: Vector2, value: int) -> void:
	var button := InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_LEFT
	button.position = pos
	button.pressed = value > 0
	button.button_mask = MOUSE_BUTTON_MASK_LEFT if button.pressed else 0
	get_viewport().push_input(button,true)


func _drag(title: String) -> void:
	var control: Control = _board()._task_views[title].node
	var start := control.global_position + Vector2(34,16)
	var end := _board()._lanes[2].get_global_rect().get_center()
	_mouse(start,1)
	for destination: Vector2 in [start+Vector2(30,0),end]:
		var motion := InputEventMouseMotion.new()
		motion.position = destination
		motion.relative = destination-start
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		get_viewport().push_input(motion,true)
		await get_tree().process_frame
	_check(get_viewport().gui_is_dragging(), "arraste iniciado pelo mouse")
	_mouse(end,0)


func _case() -> void:
	var sim := OfficeSim.new()
	sim.setup(_company,"f",27491)
	sim.hour = 10.0
	sim._progress(94.0)
	var state := DeskInteractions.new()
	var anchors := []
	for f: Dictionary in sim.layout.furniture:
		if f.id != "":
			anchors.append({"desk":f.id,"position":f.xf.origin,"item":""})
	state.setup(sim, anchors)
	var project: String = sim.projects[0].id
	var person: Employee = sim.staff[0]
	person.status = "presente"
	person.slot = sim.workstation_slot(person.mesa,"trabalhar")
	person.pos = person.slot.pos
	person.phase = "fazendo"
	person.act = DB.activities.trabalhar
	person.moving = false
	person.ocupado_chefe = false
	person.talking = false
	var pc := state.pc
	_desk = DeskOverlay.new()
	add_child(_desk)
	_desk.open_desk(state,DESK,PackedStringArray(),DeskOverlay.PROJECTS)
	_desk.open_projects(project)
	await _frame("inicio")
	_check(_desk._project == project and _desk._tab == DeskOverlay.PROJECTS,"atalho")
	_check(_board()._person == person,"pessoa disponível")
	_check(pc.read(BOSS,DESK,"tasks",project).is_empty(),"sem tarefas criadas só ao abrir")
	_check(pc.add_task(BOSS,DESK,project,"Inválida","indevida").is_empty(),"estado inicial inválido")
	var title: String = pc.work.portal.checks[0]
	_board()._task_views[title].action.pressed.emit()
	await _frame()
	_check(_board()._task_views[title].stage == 1,"iniciar sugestão")
	var row: Dictionary = pc.read(BOSS,DESK,"tasks",project)[0]
	var payload := {"board":_board().get_instance_id(),"task":row}
	_check(not _board()._accept_drag(Vector2.ZERO,payload,1),"sem movimentação redundante")
	if _out.is_empty():
		await _drag(title)
	else:
		_board()._drop(Vector2.ZERO,payload,2)
	await _frame()
	_check(not _board()._accept_drag(Vector2.ZERO,payload,0),"recusar controle antigo")
	_check(_board()._task_views[title].stage == 2,"concluir por arraste")
	_board()._task_views[title].action.pressed.emit()
	await _frame()
	_check(_board()._task_views[title].stage == 1,"reabrir")
	_board()._task_views[title].action.pressed.emit()
	await _frame()
	title = pc.work.portal.checks[1]
	_board()._task_views[title].action.pressed.emit()
	await _frame()
	_board()._proposal.text = "Confirmar o horário com o cliente"
	_press("AddTask")
	await _frame()
	_check(pc.read(BOSS,DESK,"tasks",project).size() == 3,"tarefa extra")
	if sim.projects.size() > 1:
		_desk.open_projects(sim.projects[1].id)
		await _frame()
		_check(_board()._tasks.is_empty(),"tarefas separadas por projeto")
		_desk.open_projects(project)
		await _frame()
	_board()._note.text = "Conferir as datas com o cliente."
	_press("Assign")
	await _frame()
	_check(_board()._delivery.get("status") == "queued","delegar")
	sim.hour += 0.05
	pc.tick()
	sim._work(person,6)
	sim.hour += 0.10
	pc.tick()
	_desk.open_projects(project)
	await _frame("producao")
	_check(_board()._delivery.status == "working" and _board()._remaining(_board()._delivery) == 6,"produção calculada")
	sim._work(person,6)
	sim.hour += 0.10
	pc.tick()
	_desk.open_projects(project)
	await _frame("revisao")
	_check(_board()._delivery.status == "review","arquivo enviado")
	_board()._note.text = "Ajustar o prazo na versão final."
	_board()._note.text_changed.emit(_board()._note.text)
	_press("Revise")
	await _frame()
	_check(_board()._delivery.status == "revise","correção")
	sim.hour += 0.05
	pc.tick()
	sim._work(person,8)
	sim.hour += 0.15
	pc.tick()
	_desk.open_projects(project)
	await _frame()
	_check(_board()._delivery.revision == 2,"segunda versão")
	var points: float = sim.projects[0].feito
	_press("Approve")
	await _frame("aprovada")
	_check(_board()._delivery.status == "approved" and sim.projects[0].feito == points,"aprovar sem gerar pontos")
	_check(_board().find_child("Assign",true,false) == null,"uma entrega por dia")
	sim.boss.offsite = true
	_board()._proposal.text = "Sem acesso"
	_press("AddTask")
	await get_tree().process_frame
	await get_tree().process_frame
	_check(pc.store.data.tasks.size() == 3 and _desk._board == null,"estação bloqueada")
	_desk._finish()
	_desk.queue_free()
	await get_tree().process_frame
