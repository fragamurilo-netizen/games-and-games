extends Node
## --tool=chat_requests_test. Conversa de produção, sem depender de cliques.
var failures := 0
var checks := 0


func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(msg)


func _case(cid: String) -> void:
	var s := OfficeSim.new()
	s.setup(cid, "m", 827)
	s._next_check = INF
	s.hour = 10.0
	var e: Employee = s.staff[0]
	s._release(e)
	e.slot = {}
	e.moving = false
	e.pos = s.layout.room_center("O")
	e.status = "presente"
	e.estado.merge({"estresse":20,"simpatia":85,"respeito":85,"medo":0,"bexiga":0,"fome":5},true)
	e.mente.erase("abordagem")
	s.boss.pos = e.pos + Vector3.RIGHT * 0.7
	s.boss.sentado = false
	var desks := DeskInteractions.new()
	desks.setup(s,[])
	var pc := desks.pc
	var chat := OfficeGameChat.new()
	chat.setup(pc, e.id)
	for key: String in ["nunca busque café", "não precisa trazer cafe", "e se eu pedir café?", "talvez venha à minha sala", "esquece o lembrete", "nem pense em ir embora, está liberado por hoje"]:
		check(chat.respond(key).intent == "negado" and s.boss.task.is_empty() and not e.sai_cedo, key)
	check(chat.respond("pode buscar um café e me lembra às 14h").intent == "ambiguo", "duas ações")
	check(chat.respond("venha na minha sala").intent == "confirmar_visit", "oferta")
	check(chat.respond("Cancelar").intent == "desistir" and s.visit.guest.is_empty(), "desistência")
	check(chat.respond("me lembre").choices.size() > 0, "pergunta hora")
	check(chat.respond("Daqui a 15 minutos").effect.contains("10:15"), "hora relativa")
	check(chat.respond("me lembre às 10:15").reply.contains("Já") and pc.store.data.agenda.size() == 1, "sem duplicação")
	check(chat.respond("me lembra amanhã às 9h30").effect.contains("09:30"), "compromisso amanhã")
	check(pc.store.data.agenda[1].due_day == pc.day_index()+1, "dia do lembrete")
	check(chat.respond("me lembre às 8h e às 15h").reply.contains("dois horários"), "hora ambígua")
	check(chat.respond("às 25h").intent == "horario_invalido", "hora impossível")
	chat.respond("Cancelar")
	check(chat.respond("No que vc está trabalhando?").intent == "ocupacao", "carga da pessoa")
	check(chat.respond("Delegar entrega").intent == "escolher_projeto", "pergunta projeto")
	var confirm := chat.respond("Projeto 2")
	check(confirm.intent == "confirmar_entrega" and not confirm.choices.is_empty(), "resposta contextual")
	var sent := chat.respond("Sim")
	check(sent.intent == "entrega_delegada" and sent.effect != "", "pedido aplicado")
	check(pc.chat_deliveries(e.id).size()==1 and pc.chat_deliveries(e.id)[0].project==s.projects[1].id, "entrega real")
	check(chat.respond("cancelar entrega").intent=="confirmar_entrega", "cancelamento pede confirmação")
	check(chat.respond("Confirmar").intent=="entrega_cancelada", "cancelado no computador")
	check(chat.respond("Projeto 1").intent == "projeto", "troca de projeto")
	var before := pc.store.data.messages.size() as int
	check(chat.respond("Atualize o projeto 1 e o projeto 2").intent == "falta_projeto", "dois números")
	check(chat.respond("Atualize o projeto 0").intent == "falta_projeto" and pc.store.data.messages.size() == before, "número inexistente")
	check(chat.respond("Atualize o projeto 2").intent == "projeto" and pc.store.data.messages.size() == before + 2 and pc.store.data.messages[-1].project == s.projects[1].id, "número explícito sobre seleção")
	check(chat.respond("Vem à minha sala").intent == "confirmar_visit", "convite informal")
	var call := chat.respond("Sim")
	check(call.end and s.visit.guest == e.id and e.ocupado_chefe, "caminhada real")
	var previous := chat.history()[-1] as Dictionary
	check(previous.get("player")=="Sim" and previous.get("effect") != "" and previous.clock == "10:00", "troca e efeito no histórico")
	check(not s.social.player_chats[e.id][-1].has("player"), "texto digitado ficou em memória")
	chat.close()
	s.visit.finish()
	chat.setup(pc,e.id)
	var early := chat.respond("Hoje pode sair mais cedo")
	check(early.intent == "confirmar_early" and not e.sai_cedo, "sem liberação antecipada")
	check(chat.respond("confirmar").end and e.status == "saindo" and e.sai_cedo, "saída real")
	check(chat.respond("confirmar").intent == "indisponivel", "alvo indisponível")


func _ready() -> void:
	for company in ["agencia","advocacia","atendimento"]:
		_case(company)
	print("Pedidos em conversa | verificações ", checks, " | falhas ", failures)
	get_tree().quit(1 if failures else 0)
