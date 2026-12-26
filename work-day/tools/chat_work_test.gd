extends Node
## --headless -- --tool=chat_work_test
const Work = preload("res://scripts/computer/chat_work.gd")
var checks := 0
var failures := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _case(cid: String) -> void:
	var sim := OfficeSim.new()
	sim.setup(cid, "m", 240)
	sim.hour = 10.0
	var gate := DeskInteractions.new()
	gate.setup(sim, [])
	var pc := gate.pc
	var employee := sim.staff[0]
	employee.status = "presente"
	employee.pos = sim.layout.room_center("O")
	sim.boss.pos = employee.pos
	employee.estado.estresse = 10.0
	employee.estado.simpatia = 75.0
	employee.chegada_h = 8.0
	var chat := Work.new()
	chat.setup(pc, employee.id)
	var first: String = sim.projects[0].id
	var second: String = sim.projects[1].id
	var title: String = sim.projects[1].nome
	var original := pc.store.data.duplicate(true)
	for free: String in ["Pode entregar amanhã às 11:30", "Pode entregar às 7h", "Quem pode revisar com você?", "Pede ajuda ao Bruno", "bom dia", "projetos", "projeto 2", "qual o prazo", "como está o andamento", "voltar ao trabalho", "pode buscar café?", "atualize o projeto", "me lembre às 15:00", "sim", "confirmar", "tudo bem?"]:
		_check(chat.respond(free, second).is_empty(), "Rota externa " + free)
	for prefix: String in ["Não quero", "Nunca", "Sem", "Nem", "Talvez", "Se eu", "Quem sabe", "E se a gente", "Não precisa mais"]:
		var ignored := chat.respond(prefix + " delegar a entrega do projeto 1", second)
		_check(ignored.get("intent") == "negado" and not chat.pending(), prefix)
	for pair: String in ["Delegar e cancelar entrega", "Faça a entrega do projeto 2 e traga café", "Delegar entrega e agendar reunião"]:
		_check(chat.respond(pair, first).get("intent") == "ambiguo" and not chat.pending(), pair)
	_check(chat.respond("delegar entrega", "").intent == "escolher_projeto", "Pede referência")
	_check(chat.respond("sim", "").intent == "escolher_projeto", "Sim não escolhe projeto")
	_check(chat.respond("12", first).intent == "escolher_projeto", "Número inválido não vira seleção antiga")
	_check(chat.respond("Cancelar", "").intent == "desistir_entrega", "Desiste da seleção")
	_check(chat.respond("Assuma o projeto 1 e 2", first).intent == "escolher_projeto", "Dois pedidos")
	chat.cancel()
	_check(chat.respond("Cuide da entrega do projeto 2", first).project == second, "Número explícito prevalece")
	_check(chat.respond("Não precisa mais", second).intent == "negado" and not chat.pending(), "Desiste da confirmação")
	_check(chat.respond("Pode preparar o relatório de " + title, first).project == second, "Título")
	chat.cancel()
	_check(chat.respond("Pode assumir o projeto Fantasma?", first).intent == "escolher_projeto", "Nome desconhecido não reutiliza seleção")
	chat.cancel()
	_check(chat.respond("Por favor, cuide da entrega do segundo projeto", first).project == second, "Ordinal")
	chat.cancel()
	_check(chat.respond("Preciso de uma entrega do projeto nº 2", first).project == second, "Número abreviado")
	chat.cancel()
	_check(chat.respond("Prepare a entrega do projeto 1, destaque as 2 opções", second).project == first, "Números na instrução")
	chat.cancel()
	_check(chat.respond("Delegar entrega: projeto 2", first).project == second, "Seleção depois de dois pontos")
	chat.cancel()
	var other: Dictionary = sim.projects[0]
	var saved: String = other.nome
	other.nome = title
	_check(chat.respond("Assuma " + title, first).intent == "escolher_projeto", "Títulos iguais")
	other.nome = saved
	chat.cancel()
	_check(chat.respond("Assuma o projeto", second).project == second, "Seleção anterior")
	sim.boss.pos += Vector3(4,0,0)
	_check(chat.respond("sim", second).intent == "entrega_recusada" and not chat.pending(), "Contato perdido")
	sim.boss.pos = employee.pos
	employee.estado.estresse = 95.0
	_check(chat.respond("Delegar entrega", second).intent == "entrega_recusada", "Sobrecarga")
	employee.estado.estresse = 10.0
	employee.estado.simpatia = 5.0
	employee.estado.medo = 2.0
	_check(chat.respond("Delegar entrega", second).intent == "entrega_recusada", "Confiança")
	employee.estado.simpatia = 75.0
	var saved_hour := sim.hour
	sim.hour = 6.0
	_check(chat.respond("Delegar entrega", second).intent == "entrega_recusada", "Fora do expediente")
	sim.hour = saved_hour
	_check(pc.store.data == original, "Nenhum efeito antes de confirmar")
	_check(chat.respond("delegar entrega: priorizar os custos", "").intent == "escolher_projeto", "Detalhes mantidos")
	sim.projects.reverse()
	var proposal := chat.respond("Projeto 2", "")
	_check(proposal.project == second and proposal.reply.contains(title) and proposal.reply.contains("priorizar os custos"), "IDs congelados")
	var result := chat.respond("Sim", first)
	_check(result.intent == "entrega_delegada" and result.project == second and not result.effect.is_empty(), "Cria entrega")
	_check(chat.respond("sim", second).is_empty() and not chat.pending(), "Confirmação única")
	_check(pc.store.data.files.size() == 1 and pc.store.data.messages.size() == 1, "Apenas um registro e uma mensagem")
	if pc.store.data.files.is_empty():
		return
	var file: Dictionary = pc.store.data.files[0]
	_check(file.project == second and file.owner == employee.id and file.instruction == "priorizar os custos", "Arquivo correto")
	_check(chat.respond("Delegar entrega", first).intent == "entrega_recusada", "Fila individual")
	_check(chat.respond("Aprovar entrega", second).intent == "entrega_recusada", "Sem aprovação precoce")
	var peer := sim.staff[1]
	peer.status = "presente"
	peer.pos = employee.pos
	_check(pc.chat_deliveries(peer.id).is_empty() and not pc.chat_review_delivery(peer.id, file, "cancel", ""), "Sem invasão de entrega de outro")
	var copy: Dictionary = pc.chat_deliveries(employee.id).front()
	copy.status = "approved"
	_check(file.status == "queued", "Consulta sem efeito e cópia isolada")
	employee.moving = true
	pc.tick()
	_check(file.status == "queued" and chat.respond("Como vai a entrega?", "").reply.contains("estação"), "Trânsito não produz")
	employee.moving = false
	employee.phase = "fazendo"
	employee.act = DB.activities.trabalhar
	employee.slot = sim.workstation_slot(employee.mesa, "trabalhar")
	employee.talking = false
	employee.ocupado_chefe = false
	sim.hour += 0.04
	pc.tick()
	_check(file.status == "working", "Início real no computador")
	employee.trabalho_min_hoje += 7
	_check(chat.respond("Qual o status da entrega?", second).reply.contains("5 min"), "Minutos produtivos")
	employee.trabalho_min_hoje += 5
	sim.hour += 0.25
	pc.tick()
	var status := chat.respond("Revisar entrega", second)
	_check(file.status == "review" and file.revision == 1 and status.reply.contains(pc.work.portal.sample), "Conteúdo em revisão")
	var natural := chat.respond("Corrija os dados da introdução", second)
	_check(natural.get("intent") == "confirmar_entrega" and natural.reply.contains("dados da introdução"), "Correção direta")
	chat.cancel()
	_check(chat.respond("Pedir ajustes", second).intent == "detalhar_ajuste", "Solicita correção concreta")
	_check(chat.respond("sim", second).intent == "detalhar_ajuste", "Sim não vale como motivo")
	var note := "Troque o primeiro parágrafo"
	_check(chat.respond(note, second).reply.contains(note), "Cita ajuste")
	var stress := employee.v("estresse")
	_check(chat.respond("confirmar", second).intent == "entrega_ajustes" and file.instruction == note, "Correção real")
	_check(file.status == "revise" and employee.v("estresse") > stress, "Estresse")
	sim.hour += 0.04
	pc.tick()
	employee.trabalho_min_hoje += 8
	sim.hour += 0.15
	pc.tick()
	_check(file.status == "review" and file.revision == 2, "Nova versão")
	_check(chat.respond("Aprovar entrega", second).reply.contains("versão 2"), "Versão específica")
	_check(chat.respond("cancelar", second).intent == "desistir_entrega" and file.status == "review", "Aborta sem cancelar entrega")
	_check(chat.respond("Pedir ajustes: ampliar a conclusão", second).reply.contains("ampliar a conclusão"), "Ajuste direto")
	chat.cancel()
	_check(chat.respond("Aprovar entrega", second).intent == "confirmar_entrega", "Confirma aprovação")
	_check(chat.respond("sim", second).intent == "entrega_aprovada", "Aprova")
	_check(employee.acelera_ate >= sim.abs_min + 30.0 and file.status == "approved", "Acelera o expediente")
	var count: int = pc.store.data.messages.size()
	chat.respond("sim", second)
	_check(pc.store.data.messages.size() == count, "Não repete aprovação")
	_check(chat.respond("Delegar entrega", second).intent == "entrega_recusada", "Não duplica no mesmo dia")
	_check(chat.respond("Delegar entrega", first).intent == "confirmar_entrega", "Novo projeto")
	chat.respond("sim", first)
	_check(chat.respond("Cancelar entrega", first).intent == "confirmar_entrega", "Confirma cancelamento")
	sim.hour += 0.04
	pc.tick()
	_check(chat.respond("sim", first).intent == "entrega_recusada", "Estado mudou no PC")
	chat.respond("Cancelar entrega", first)
	_check(chat.respond("confirmar", first).intent == "entrega_cancelada", "Cancela entrega")
	_check(pc.chat_deliveries(employee.id)[0].status == "canceled", "Cancelamento persistido")
	chat.respond("Delegar entrega", first)
	sim.projects.erase(other)
	_check(chat.respond("Sim", first).intent == "entrega_recusada", "Projeto encerrado")


func _integration(cid: String) -> void:
	var s := OfficeSim.new()
	s.setup(cid, "f", 240)
	s.hour = 10.0
	var gate := DeskInteractions.new()
	gate.setup(s, [])
	var pc := gate.pc
	var e := s.staff[0]
	e.status = "presente"
	e.chegada_h = 8.0
	e.pos = s.layout.room_center("O")
	s.boss.pos = e.pos
	e.estado.simpatia = 85.0
	e.estado.estresse = 20.0
	var chat := OfficeGameChat.new()
	chat.setup(pc, e.id)
	var id: String = s.projects[1].id
	_check(chat.respond("projetos").intent == "lista_projetos", "Lista antiga")
	_check(chat.respond("projeto 2").intent == "projeto", "Seleção antiga")
	_check(chat.respond("Delegar entrega").intent == "confirmar_entrega", "Rota do chat")
	_check("Confirmar" in chat.suggestions(), "Atalho de confirmação")
	_check(chat.respond("não").intent in ["negado","desistir_entrega","desistir"] and pc.store.data.files.is_empty(), "Negação na conversa")
	_check(chat.respond("Pode assumir o segundo projeto?").intent == "confirmar_entrega", "Nova tentativa")
	_check(chat.respond("Sim").intent == "entrega_delegada", "Confirma pelo chat")
	chat.respond("Sim")
	_check(pc.store.data.files.size() == 1 and pc.store.data.files[0].project == id, "ID e ação única")
	_check(chat.respond("Como vai a entrega?").intent == "entrega_status", "Progresso no chat")
	_check(chat.respond("Cancelar entrega").intent == "confirmar_entrega", "Cancelamento específico no chat")
	_check(chat.respond("confirmar").intent == "entrega_cancelada", "Cancela pelo chat")
	_check(pc.chat_deliveries(e.id)[0].status == "canceled", "Persistência no PC")
	chat.close()


func _ready() -> void:
	for cid: String in ["agencia", "advocacia", "atendimento"]:
		_case(cid)
		_integration(cid)
	print("CHAT_WORK_REPORT ", JSON.stringify({"checks":checks,"failed":failures}))
	get_tree().quit(1 if failures else 0)
