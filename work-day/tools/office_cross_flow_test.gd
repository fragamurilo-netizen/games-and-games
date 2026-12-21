extends Node
## Headless: entrada real -> ficha/chat -> teclado do PC -> projeto/agenda/inbox -> recarga.
## Use HOME e XDG_DATA_HOME descartáveis, sem arquivos de progresso do jogador.

const COMPANIES := ["agencia", "advocacia", "atendimento"]
const BOSS := ComputerSystem.BOSS
const DESK := DeskInteractions.OWN_DESK
var _passes := 0
var _failed := 0


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> bool:
	if ok:
		_passes += 1
	else:
		_failed += 1
		push_error(label)
	return ok


func _run() -> void:
	for cid: String in COMPANIES:
		if FileAccess.file_exists("user://work_day_computer_%s.json" % cid) or FileAccess.file_exists("user://work_day_social_%s.json" % cid):
			push_error("Use HOME e XDG_DATA_HOME descartáveis")
			get_tree().quit(2)
			return
	for cid: String in COMPANIES:
		var p := _passes
		var f := _failed
		await _company(cid)
		print("CROSS_FLOW_REPORT ", JSON.stringify({"company": cid, "passed": _passes - p, "failed": _failed - f}))
	get_tree().quit(1 if _failed else 0)


func _button(root: Node, label: String) -> Button:
	for n: Node in root.find_children("*", "Button", true, false):
		if n is Button and n.text == label:
			return n
	return null


func _select_contract(desktop: DeskOverlay, project: String) -> bool:
	# Em até quatro contratos, cada botão de cliente abre o ID correspondente.
	# Em carteiras maiores a seleção passa para o menu compacto do quadro.
	for item: Node in desktop.find_children("*", "Button", true, false):
		var button := item as Button
		if not button.is_visible_in_tree() or button.disabled:
			continue
		if button.get_meta("project_id","") == project:
			button.pressed.emit()
			return true
		if button is OptionButton and button.name == "ProjectPicker":
			var picker := button as OptionButton
			for i in picker.item_count:
				if picker.get_item_metadata(i) == project:
					picker.select(i)
					picker.item_selected.emit(i)
					return true
	return false


func _label_contains(root: Node, snippet: String) -> bool:
	for n: Node in root.find_children("*", "Label", true, false):
		if n is Label and n.text.contains(snippet):
			return true
	return false


func _company(cid: String) -> void:
	var g: Node = load("res://scripts/game.gd").new()
	add_child(g)
	await get_tree().process_frame
	var menu := g.get("_menu") as Node
	var selection: Button = menu.find_child("Empresa_" + cid, true, false)
	if not _check(selection != null and selection.is_visible_in_tree(), "Empresa presente na seleção"):
		g.free()
		return
	selection.pressed.emit()
	var chosen: Button
	for card: Node in menu.find_children("*", "PanelContainer", true, false):
		if card.is_visible_in_tree() and _label_contains(card, str(DB.companies[cid]["nome"])):
			chosen = _button(card, "Assumir esta empresa")
			break
	if not _check(chosen != null, "Cartão da empresa presente"):
		g.free()
		return
	chosen.pressed.emit()
	var s := g.get("sim") as OfficeSim
	if not _check(s != null and s.company["id"] == cid, "Cartão conecta a empresa correta ao Game"):
		g.free()
		return
	var pc: ComputerSystem = g.desk_state.pc
	var e := s.staff[0]
	e.status = "presente"
	e.moving = false
	e.ocupado_chefe = false
	e.talking = false
	e.partner = null
	e.estado["estresse"] = 20.0
	e.estado["simpatia"] = 80.0
	e.estado["medo"] = 80.0
	s.hour = 10.0
	var workstation: Vector3 = s.boss["pos"]
	var room := s.layout.room_center("O")
	e.pos = room + Vector3(0.3, 0, 0)
	s.boss["pos"] = room
	g.hud.set_speed(2)
	g.hud.chat_request.emit(e.id)
	var chat: OfficeChatOverlay = g._chat_overlay
	if not _check(chat != null and g.speed == 0.0, "Sinal de ficha abre chat e pausa relógio"):
		g.free()
		return
	await get_tree().process_frame
	_check(get_viewport().gui_get_focus_owner() == chat._input_line, "Foco no campo de chat")
	var rows := ProjectsModule.rows(s)
	var original_first := str(rows[0]["id"])
	var second := str(rows[1]["id"])
	var other_company := str(COMPANIES[(COMPANIES.find(cid) + 1) % COMPANIES.size()])
	chat._input_line.text_submitted.emit("Projetos")
	chat._input_line.text_submitted.emit("Projeto 2")
	_check(chat._chat._project == second, "Número exibido resolve ID do segundo projeto")
	s.projects.reverse()
	chat._input_line.text_submitted.emit("Atualize o projeto")
	var replies: Array = pc.store.data["messages"]
	_check(not replies.is_empty() and replies[-1]["project"] == second and replies[-1]["state"] == "confirmed", "Chat usa ID estável e registra resposta real")
	chat._input_line.text_submitted.emit("Me lembre às 10:30")
	_check(pc.store.data["agenda"].size() == 1, "Mesmo armazenamento de agenda")
	var close_chat := _button(chat, "Voltar   Esc")
	if not _check(close_chat != null, "O botão de voltar está disponível no chat"):
		g.free()
		return
	close_chat.pressed.emit()
	_check(g._chat_overlay == null and g.hud.speed_i == 2, "Chat devolve velocidade original")
	await get_tree().process_frame
	s.boss["pos"] = workstation
	var use_pc := InputEventKey.new()
	use_pc.keycode = KEY_E
	use_pc.pressed = true
	g._unhandled_input(use_pc)
	var desktop: DeskOverlay = g._desk_overlay
	if not _check(desktop != null and desktop._desk == DESK and g.speed == 0.0, "Tecla E abre a mesa real, sem sobrepor chat"):
		g.free()
		return
	_check(_label_contains(desktop, "10:30"), "Lembrete do chat aparece no PC")
	_button(desktop, "Projetos").pressed.emit()
	await get_tree().process_frame
	var selected := _select_contract(desktop,original_first)
	await get_tree().process_frame
	selected = selected and desktop._project == original_first and _select_contract(desktop,second)
	await get_tree().process_frame
	if not _check(selected and desktop._project == second and _label_contains(desktop,s.project_by_id(second).nome), "Mesmo ID selecionável no PC após reordenação"):
		g.free()
		return
	var entry := desktop.find_child("TaskTitle",true,false) as LineEdit
	var add := desktop.find_child("AddTask",true,false) as Button
	if not _check(entry != null and entry.is_visible_in_tree() and add != null and add.is_visible_in_tree() and not add.disabled, "Quadro oferece inclusão de tarefa"):
		g.free()
		return
	entry.text = "Checagem ponta a ponta"
	add.pressed.emit()
	await get_tree().process_frame
	_check(pc.read(BOSS, DESK, "tasks", second).size() == 1 and pc.read(BOSS, DESK, "tasks", original_first).is_empty(), "Ação no PC altera só o projeto selecionado")
	_button(desktop, "Mensagens").pressed.emit()
	await get_tree().process_frame
	_check(not replies.is_empty() and _label_contains(desktop, replies[-1]["body"]), "Inbox do PC mostra a resposta do chat")
	_button(desktop, "Fechar  [Esc]").pressed.emit()
	_check(g._desk_overlay == null and g.hud.speed_i == 2, "PC devolve velocidade original")
	# O save cobre apps e memória por empresa, não restaura a campanha inteira.
	var disk := ComputerStore.new()
	disk.open_company(cid, true)
	_check(disk.data["tasks"].size() == 1 and disk.data["tasks"][0]["project"] == second and disk.data["messages"][-1]["project"] == second, "Dados locais escritos e relidos com ID estável")
	var where := ComputerStore.new()
	where.open_company(other_company, true)
	var isolated := true
	for task: Dictionary in where.data["tasks"]:
		isolated = isolated and task["project"] != second
	_check(isolated, "O projeto não é publicado no PC da outra empresa")
	var actual_seed := int(s.rng.seed)
	g.free()
	var reload := OfficeSim.new()
	reload.setup(cid, "m", actual_seed, true)
	_check(reload.project_by_id(second).get("id") == second and reload.social.player_chat_records(e.id).size() > 0, "Memória recarrega no mesmo seed/empresa")
	var different := OfficeSim.new()
	different.setup(cid, "m", actual_seed + 1000000, true)
	_check(different.project_by_id(second).is_empty(), "Uma nova campanha não reassocia tarefa antiga a projeto diferente")
