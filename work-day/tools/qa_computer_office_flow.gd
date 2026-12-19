extends Node
## Gate pela cena real; usar HOME/XDG próprios. Não usa saves pessoais.
const B := ComputerSystem.BOSS
const D := DeskInteractions.OWN_DESK
var checks := 0
var failures := 0
var phase := "write"
var company := "agencia"
var game: Node
var sim: OfficeSim
var pc: ComputerSystem
var receipt_path := "user://qa_computer_receipt.json"

func ck(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		printerr("PC_FAIL ", label)
	return ok

func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--phase="): phase = a.trim_prefix("--phase=")
		if a.begins_with("--empresa="): company = a.trim_prefix("--empresa=")
	_run.call_deferred()

func _frames() -> void:
	await get_tree().process_frame
	await get_tree().process_frame

func _nodes(n: Node, type: String) -> Array[Node]:
	var result: Array[Node] = []
	for c in n.get_children():
		if c.is_class(type): result.append(c)
		result.append_array(_nodes(c, type))
	return result

func _click(text: String) -> bool:
	for n in _nodes(game._desk_overlay, "Button"):
		if n.text == text and not n.disabled:
			n.pressed.emit()
			return true
	return ck(false, "botão presente: " + text)

func _fill(placeholder: String, value: String) -> bool:
	for n in _nodes(game._desk_overlay, "LineEdit"):
		if n.placeholder_text == placeholder:
			n.text = value
			return true
	return ck(false, "campo presente: " + placeholder)

func _pick_metadata(value: String) -> bool:
	for n in _nodes(game._desk_overlay, "OptionButton"):
		for i in n.item_count:
			if str(n.get_item_metadata(i)) == value:
				n.select(i)
				n.item_selected.emit(i)
				return true
	return ck(false, "opção presente: " + value)

func _run() -> void:
	game = (load("res://scripts/game.gd") as Script).new()
	add_child(game)
	await _frames()
	sim = game.sim
	if not ck(sim != null and game._home != null and game._home_error.is_empty(), "Game real e ciclo doméstico intactos"):
		return _done()
	game.hud.set_speed(0)
	pc = game.desk_state.pc
	# Navega à mesa pelo caminho verdadeiro, inclusive depois de carregar na entrada.
	ck(game.desk_state.approach(D) == "", "mesa alcançável")
	for i in 1200:
		if not sim.boss.moving: break
		sim.tick(0.1)
	ck(game.desk_state.access(D), "chefe na estação com autorização")
	game.hud.desk_request.emit(D)
	await _frames()
	if not ck(game._desk_overlay != null, "HUD abriu computador verdadeiro"):
		return _done()
	if phase == "write":
		await _write()
	elif phase == "reopen":
		await _reopen()
	elif phase == "failure":
		await _failure()
	else:
		ck(false, "fase reconhecida")
	_done()

func _write() -> void:
	ck(pc.day_index() == sim.day, "relógio novo alinhado")
	_click("Chamados"); await _frames()
	_fill("Descreva o chamado", "Repor papel da impressora")
	_click("Abrir chamado"); await _frames()
	ck(pc.store.data.tickets.size() == 1, "chamado criado pela UI")
	var ticket: Dictionary = pc.store.data.tickets[0]
	_pick_metadata(B)
	_click("Atribuir"); await _frames()
	_click("Em atendimento"); await _frames()
	_click("Resolvido"); await _frames()
	ck(pc.store.data.tickets[0].status == "resolved" and pc.store.data.tickets[0].history.size() == 4, "ciclo completo do chamado e quatro registros")
	_click("Mensagens"); await _frames()
	_fill("Mensagem de trabalho", "Papel reposto; pode continuar o atendimento.")
	_click("Enviar"); await _frames()
	ck(pc.store.data.messages.size() == 1, "mensagem enviada pela caixa real")
	_click("Projetos"); await _frames()
	var project: String = sim.projects[0].id
	_pick_metadata(project); await _frames()
	_fill("Nova tarefa", "Conferir entrega ao cliente")
	_click("Adicionar"); await _frames()
	_pick_metadata("done"); await _frames()
	ck(pc.store.data.tasks.size() == 1 and pc.store.data.tasks[0].state == "done", "tarefa criada e concluída pela UI")
	_click("Bloco de notas"); await _frames()
	var texts := _nodes(game._desk_overlay, "TextEdit")
	if ck(texts.size() == 1, "anotação editável"):
		texts[0].text = "Acompanhar a resposta amanhã."
		_click("Salvar anotação"); await _frames()
	_click("Agenda"); await _frames()
	_fill("Nome do compromisso", "Conferência de amanhã")
	var spins := _nodes(game._desk_overlay, "SpinBox")
	if ck(spins.size() == 1, "dia da agenda editável"): spins[0].value = 1
	_fill("HH:MM", "09:00")
	_click("Agendar"); await _frames()
	ck(pc.store.data.agenda.size() == 1 and not pc.store.data.agenda[0].notified, "agenda futura criada sem aviso prematuro")
	var receipt := {"day":pc.day_index(),"due_day":pc.store.data.agenda[0].due_day,"project":project,"ticket":ticket.id,"company":company}
	var f := FileAccess.open(receipt_path, FileAccess.WRITE); f.store_string(JSON.stringify(receipt)); f.close()
	sim.save_agency_boundary("morning")
	ck(FileAccess.file_exists("user://work_day_agency_boundary_v1_%s_m.json" % company), "marco real da empresa gravado")

func _reopen() -> void:
	var receipt: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(receipt_path))
	ck(pc.day_index() == int(receipt.day), "reabrir processo não avança calendário")
	ck(pc.store.data.agenda.size() == 1 and pc.store.data.agenda[0].due_day == receipt.due_day, "horário da agenda preservado")
	pc.tick()
	ck(not pc.store.data.agenda[0].notified, "amanhã continua amanhã")
	ck(pc.read(B,D,"tickets")[0].id == receipt.ticket and pc.read(B,D,"tickets")[0].history.size() == 4, "histórico do mesmo chamado recarregado")
	ck(pc.read(B,D,"tasks",receipt.project)[0].state == "done", "tarefa do mesmo projeto recarregada")
	ck(pc.read(B,D,"messages").size() == 1, "mensagem não duplicada")
	ck(game.desk_state.note(D) == "Acompanhar a resposta amanhã.", "anotação recarregada")
	for j in 5:
		var replacement := ComputerSystem.new()
		replacement.setup(sim, game.desk_state, true)
		ck(replacement.day_index() == int(receipt.day), "cinco reaberturas estáveis %d" % j)
	# Fixture estrita de relógio: um dia de campanha avança um dia na agenda, não a renda.
	var old := sim.day
	sim.day += 1
	pc.tick()
	var again := ComputerSystem.new(); again.setup(sim,game.desk_state,true)
	ck(again.day_index() == int(receipt.day) + 1, "novo dia se mantém após reabrir")
	sim.day = old

func _failure() -> void:
	var ticket := pc.ticket_create(B,D,"Ticket de integridade")
	var project: String = sim.projects[0].id
	var task := pc.add_task(B,D,project,"Tarefa de integridade")
	var agenda := pc.agenda_put(B,D,"","Lembrete seguro",pc.day_index(),pc.minute_index()+5)
	ck(not ticket.is_empty() and not task.is_empty() and not agenda.is_empty(), "fixtures pela API pública")
	var real_path := pc.store._path
	var disk_before := FileAccess.get_file_as_string(real_path)
	pc.store._path = "user://missing_directory_for_test/blocked.json"
	var before := pc.store.data.duplicate(true)
	ck(pc.ticket_create(B,D,"Não pode aparecer").is_empty(), "criação rejeita falha de IO")
	ck(not pc.ticket_assign(B,D,ticket.id,B), "atribuição rejeita falha de IO")
	ck(not pc.ticket_status(B,D,ticket.id,"resolved"), "status rejeita falha de IO")
	ck(pc.add_task(B,D,project,"Não pode aparecer").is_empty(), "tarefa rejeita falha de IO")
	ck(not pc.update_task(B,D,project,task.id,"done"), "estado tarefa rejeita falha de IO")
	ck(not pc.send_message(B,D,sim.staff[0].id,"Não enviada"), "mensagem rejeita falha de IO")
	ck(pc.agenda_put(B,D,agenda.id,"Não alterado",pc.day_index(),pc.minute_index()+7).is_empty(), "edição agenda rejeita falha de IO")
	ck(not pc.agenda_delete(B,D,agenda.id), "exclusão agenda rejeita falha de IO")
	ck(not game.desk_state.save_note(D,"Não salva"), "anotação rejeita falha de IO")
	ck(pc.store.data == before, "rollback de conteúdo, IDs e histórico")
	_click("Chamados"); await _frames()
	_fill("Descreva o chamado", "Também não pode aparecer")
	_click("Abrir chamado"); await _frames()
	ck(game._desk_overlay._status.contains("Não foi possível salvar"), "UI não finge sucesso")
	ck(pc.store.data == before, "UI preserva estado depois de erro")
	var e: Employee = sim.staff[0]
	# Fixture para a resposta imediata; não altera o catálogo nem o save da pessoa.
	e.status="presente"; e.chegada_h=0; e.saida_h=24; e.talking=false; e.ocupado_chefe=false
	e.estado.simpatia=80; e.estado.estresse=20
	var requests_before := e.vezes("atualizar_projeto_"+project,sim.abs_min,60.0)
	var stress := e.v("estresse")
	ck(pc.request_project_update(B,D,e.id,project).contains("Não foi possível salvar"), "pedido+resposta são transação única")
	ck(e.vezes("atualizar_projeto_"+project,sim.abs_min,60.0)==requests_before and e.v("estresse")==stress, "falha não consome cooldown nem afeta NPC")
	var feed := sim.log.size()
	sim.hour = float(pc.store.data.agenda[0].minute)/60.0+0.001
	pc.tick()
	ck(not pc.store.data.agenda[0].notified and sim.log.size()==feed, "falha de lembrete não perde notificação")
	pc.store._path=real_path
	ck(FileAccess.get_file_as_string(real_path)==disk_before, "último arquivo válido intacto")
	sim.hour += 1.0/60.0; pc.tick(); pc.tick()
	ck(pc.store.data.agenda[0].notified and sim.log.size()==feed+1, "recuperação avisa exatamente uma vez")
	ck(pc.ticket_assign(B,D,ticket.id,B), "ação volta a funcionar após recuperar IO")
	ck(pc.store.data.tickets[0].history.size()==2, "histórico não inclui tentativas falhas")
	var isolated := ComputerSystem.new(); isolated.setup(sim,game.desk_state,false)
	ck(isolated.store.data.tickets.is_empty(), "perfil efêmero não altera persistido")

func _done() -> void:
	print("PC_OFFICE_RESULT ", JSON.stringify({"company":company,"phase":phase,"checks":checks,"failed":failures}))
	if game != null:
		game.queue_free()
		await get_tree().process_frame
	get_tree().quit(1 if failures else 0)
