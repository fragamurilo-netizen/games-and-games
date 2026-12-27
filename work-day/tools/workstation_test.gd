extends Node
## --tool=workstation_test, com --out=/pasta em Vulkan para conferir o desktop.
## A campanha e as estações deste teste ficam inteiramente na memória.
const BOSS := ComputerSystem.BOSS
const DESK := DeskInteractions.OWN_DESK
var passed := 0
var failed := 0
var out := ""


func _check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		push_error(label)
		failed += 1


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.substr(6)
			DirAccess.make_dir_recursive_absolute(out)
	for cid: String in ["agencia", "advocacia", "atendimento"]:
		await _case(cid)
		_routine(cid)
	print("WORKSTATION_REPORT ", JSON.stringify({"checks": passed+failed, "failed": failed}))
	get_tree().quit(1 if failed else 0)


func _frame(name: String, desk: DeskOverlay, cid: String) -> void:
	for i in 4:
		await get_tree().process_frame
	_check(get_viewport().get_visible_rect().encloses(desk._close.get_global_rect()), "Janela na tela " + name)
	_check(desk._body.get_child_count() >= 3, "Página preenchida " + name)
	if out == "" or cid != "agencia":
		return
	await RenderingServer.frame_post_draw
	var shot := get_viewport().get_texture().get_image()
	_check(shot.save_png(out.path_join(name + ".png")) == OK, "Captura " + name)


func _case(cid: String) -> void:
	var s := OfficeSim.new()
	s.setup(cid, "f", 27491)
	s.hour = 10.0
	var state := DeskInteractions.new()
	var anchors := []
	for f: Dictionary in s.layout.furniture:
		if f.id != "":
			anchors.append({"desk":f.id, "position":f.xf.origin, "item":""})
	state.setup(s, anchors)
	var pc := state.pc
	var person: Employee = s.staff[0]
	var other: Employee = s.staff[1]
	for e: Employee in [person, other]:
		e.status = "presente"
		e.moving = false
		e.slot = s.workstation_slot(e.mesa, "trabalhar")
		e.pos = e.slot.pos
		e.phase = "fazendo"
		e.act = DB.activities.trabalhar
		e.ocupado_chefe = false
		e.talking = false
	var project := str(s.projects[0].id)
	var document := pc.save_file(BOSS, DESK, "", "Planejamento de sexta", "Primeira versão", project)
	_check(not document.is_empty(), "Cria documento privado")
	_check(pc.read(other.id,other.mesa,"files").is_empty(), "Outro funcionário não pode ler rascunho")
	_check(not pc.send_message(BOSS, DESK, "desconhecido", "Envio", document.id), "Sem destinatário inventado")
	_check(pc.send_message(BOSS, DESK, person.id, "Confira a programação, por favor.", document.id), "Envia cópia")
	_check(not pc.save_file(BOSS,DESK,document.id,document.title,"Segunda versão",project).is_empty(), "Atualiza original")
	var copy: Dictionary = pc.read(person.id,person.mesa,"files")[0]
	_check(copy.body == "Primeira versão" and copy.owner == BOSS, "Anexo mantém a versão do envio")
	_check(pc.save_file(person.id,person.mesa,copy.id,"Alteração","Não permitido").is_empty(), "Anexo é somente leitura")
	_check(not pc.delete_file(person.id, person.mesa, document.id), "Só dono pode excluir")
	_check(pc.read(other.id,other.mesa,"files").is_empty(), "Não vaza anexo para terceiros")
	person.act = DB.activities.enrolar
	pc.tick()
	_check(not pc.read(BOSS,DESK,"messages")[0].read, "Sem leitura longe do trabalho")
	person.act = DB.activities.trabalhar
	s.hour += 0.04
	pc.tick()
	_check(pc.read(BOSS,DESK,"messages")[0].read and pc.read(BOSS,DESK,"messages")[-1].state == "receipt", "Lê e responde na estação")
	var job := pc.assign_delivery(BOSS, DESK, project, person.id, "Conferir os detalhes antes da reunião.")
	_check(not job.is_empty(), "Encomenda entrega")
	_check(pc.assign_delivery(BOSS, DESK, project, other.id).is_empty(), "Evita pedido duplicado")
	_check(not pc.review_delivery(BOSS,DESK,job.id,"approve"), "Não aprova arquivo ainda não produzido")
	s.hour += 0.04
	pc.tick()
	_check(pc.read(BOSS, DESK, "files")[0].status == "working", "Começa na estação")
	person.moving = true
	s.hour += 0.3
	pc.tick()
	_check(pc.read(BOSS,DESK,"files")[0].status == "working", "Tempo de deslocamento não produz")
	person.moving = false
	person.trabalho_min_hoje += 12.0
	s.hour += 0.22
	pc.tick()
	var job_file: Dictionary = pc.read(BOSS, DESK, "files")[0]
	_check(job_file.status == "review" and job_file.body.contains(s.projects[0].cliente), "Documento contextual pronto")
	_check(not pc.review_delivery(other.id,other.mesa,job.id,"approve"), "Sem aprovação entre pares")
	var desktop := DeskOverlay.new()
	add_child(desktop)
	desktop.open_desk(state, DESK, PackedStringArray())
	await _frame("inicio", desktop, cid)
	for tab: String in ["Projetos", "Intranet", "Arquivos", "Mensagens", "Chamados", "Agenda", "Bloco de notas"]:
		desktop._pick(tab)
		await _frame(tab, desktop, cid)
	desktop._open_file(document.id)
	await _frame("documento", desktop, cid)
	desktop._open_file(job.id)
	await _frame("revisao", desktop, cid)
	desktop._finish()
	desktop.queue_free()
	await get_tree().process_frame
	_check(pc.review_delivery(BOSS, DESK, job.id, "revise", "Rever o fechamento."), "Devolve para correção")
	s.hour += 0.04
	pc.tick()
	person.trabalho_min_hoje += 8.0
	s.hour += 0.14
	pc.tick()
	_check(pc.read(BOSS,DESK,"files")[0].revision == 2, "Segunda versão")
	var old_progress := float(s.project_by_id(project).feito)
	_check(pc.review_delivery(BOSS, DESK, job.id, "approve"), "Aprova revisão")
	_check(person.acelera_ate >= s.abs_min + 30 and s.project_by_id(project).feito == old_progress, "Bônus no trabalho, sem pontos fictícios")
	_check(not pc.review_delivery(BOSS, DESK, job.id, "approve"), "Revisão única")
	var ticket := pc.ticket_create(BOSS, DESK, "Monitor apagado")
	pc.ticket_assign(BOSS,DESK,ticket.id,person.id)
	s.hour += 0.04
	pc.tick()
	_check(pc.read(BOSS,DESK,"tickets")[0].status == "doing", "Assume chamado à mesa")
	s.hour += 0.19
	person.trabalho_min_hoje += 10.0
	pc.tick()
	_check(pc.read(BOSS,DESK,"tickets")[0].status == "resolved", "Resolve chamado durante o trabalho")
	var before := pc.store.data.duplicate(true)
	pc.store.load_warning = "Disco indisponível"
	_check(pc.save_file(BOSS, DESK, "", "Cópia", "Indisponível").is_empty() and pc.store.data == before, "Rollback de arquivo")
	_check(not pc.send_message(BOSS, DESK, person.id, "Indisponível", document.id) and pc.store.data == before, "Rollback de envio e anexo")
	pc.store.load_warning = ""
	_check(pc.delete_file(BOSS, DESK, document.id), "Exclusão do original")
	_check(pc.read(person.id, person.mesa, "files").any(func(f: Dictionary) -> bool: return f.id == copy.id), "Excluir original preserva o anexo")
	s.boss.pos = Vector3(-200,0,-200)
	_check(pc.read(BOSS,DESK,"files").is_empty(), "Não lê longe da mesa")
	_check(pc.save_file(BOSS,DESK,"","Título","Texto").is_empty(), "Não grava longe da mesa")


func _routine(cid: String) -> void:
	var sim := OfficeSim.new()
	sim.setup(cid, "f", 27491)
	var state := DeskInteractions.new()
	state.setup(sim, [{"desk":DESK,"position":sim.boss.pos,"item":""}])
	sim._next_check = INF
	for minute in 240:
		sim.tick(0.5)
		sim.tick(0.5)
		state.tick()
		for job: Dictionary in state.pc.store.data.files:
			if job.status == "review":
				var e: Employee = sim.by_id[job.owner]
				_check(job.automatic and e.trabalho_min_hoje >= 32.0, "Entrega espontânea após trabalhar " + cid)
				_check(state.pc.store.data.messages[-1].file_id == job.id, "Anexo espontâneo " + cid)
				return
	_check(false, "Sem entrega espontânea " + cid)
