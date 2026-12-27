extends Node
## Exercita as rotas usadas pela janela de conversa e pela IA do expediente.
var failures := 0
var sim: OfficeSim
var e: Employee
var chat: OfficeGameChat
var desk: DeskInteractions
var verbose := false


func _ready() -> void:
	for cid: String in ["agencia", "advocacia", "atendimento"]:
		verbose = cid == "agencia"
		_situation(cid)
		_return_visit(cid)
		_money(cid)
		_broken(cid)
		_task(cid)
		print("Diálogos · ", cid, " · falhas acumuladas ", failures)
	get_tree().quit(1 if failures != 0 else 0)


func _check(condition: bool, note: String) -> void:
	if not condition:
		failures += 1
		push_error(str(sim.company.id) + " · " + note)


func _fixture(cid: String) -> void:
	sim = OfficeSim.new()
	sim.setup(cid, "m", 777)
	e = sim.staff[0]
	desk = DeskInteractions.new()
	desk.setup(sim, [], true)
	_contact()
	e.estado.simpatia = 85
	e.estado.respeito = 85
	e.estado.medo = 10
	e.estado.energia = 87
	e.estado.estresse = 10
	e.estado.humor = 68
	e.estado.fome = 15


func _contact() -> void:
	sim._release(e)
	e.pos = sim.layout.room_center("O")
	e.status = "presente"
	e.moving = false
	e.talking = false
	e.ocupado_chefe = false
	e.act = DB.activities.trabalhar
	e.slot = {}
	e.phase = "fazendo"
	e.act_left = 70
	sim.boss.pos = e.pos + Vector3(0.5, 0, 0)
	sim.hour = 10.0
	chat = OfficeGameChat.new()
	chat.setup(desk.pc, e.id)


func _say(text: String, expected := "") -> String:
	var r := chat.respond(text)
	var line := str(r.reply)
	if verbose:
		print("  ", text, "  → ", r.intent, " · ", line)
	_check(not line.is_empty() and not line.contains("{") and not line.contains("#"), text + " resposta completa")
	if expected != "":
		_check(str(r.intent) == expected, text + " esperava " + expected + ", veio " + r.intent)
	return line


func _situation(cid: String) -> void:
	_fixture(cid)
	_say("Como você está?", "dialogo_morning")
	_say("Eu tô mal", "dialogo_listen")
	_say("Sim", "dialogo_listen_more")
	_say("As coisas em casa não estão fáceis", "dialogo_listen_end")
	_check(chat.history().back().get("player", "").contains("coisas em casa"), "texto visível durante a conversa")
	sim.social._persist = true
	sim.social._company = "test_dialogue_" + cid
	sim.save_social()
	var saved := FileAccess.get_file_as_string(OfficeSocial.SAVE_ROOT + sim.social._company + ".json")
	_check(saved.contains("dialogo_listen_end") and not saved.contains("coisas em casa"), "não gravar texto cru")
	sim.social._persist = false
	_say("Quem é você?", "dialogo_intro")
	_say("Claro", "dialogo_why_work")
	_say("Qual sua comida favorita?", "dialogo_life_question")
	_say("Eu também!", "dialogo_life_match")
	_check("comida" in e.conhecidos, "revelar só o tema perguntado")
	_say("Qual sua comida favorita?", "dialogo_life_recall")
	e.estado.estresse = 90
	_say("Tudo bem?", "dialogo_stress")
	_say("O que houve?", "dialogo_style")
	_say("Por quê?", "dialogo_why_work")
	_say("Vamos revisar agora", "dialogo_help")
	var before := e.v("estresse")
	_say("Vamos revisar agora", "dialogo_already")
	_check(e.v("estresse") == before and e.acelera_ate > sim.abs_min, "orientação uma vez por dia")
	var other := sim.staff[1]
	e.rel(other.id).amizade = 80
	_say("O que você acha d%s %s?" % ["a" if other.sexo == "f" else "o", other.apelido], "perguntar_colega")
	_check(_say("E por quê?", "dialogo_peer_friend").contains(other.apelido), "retoma colega")
	e.estado.simpatia = 5
	e.estado.respeito = 5
	_say("Por quê?", "dialogo_peer_reserved")
	_say("Como você está?", "dialogo_guarded")
	var unknown := _say("xpto", "nao_entendi")
	_check(_say("xpto", "nao_entendi") != unknown, "variar pedido de esclarecimento")
	_fixture(cid)
	e.estado.energia = 10
	_say("Tudo bem?", "dialogo_tired")
	_say("Claro", "dialogo_break")
	_check(sim.ai.decide_bonus(e, "descansar") > 1.0, "pausa liberada")
	NpcMind.remember(e, sim.day, sim.abs_min, "humilhar", -1.0, 3.0, true)
	_say("Tudo bem?", "dialogo_public")


func _return_visit(cid: String) -> void:
	_fixture(cid)
	_say("Como posso ajudar?", "dialogo_style")
	var reply := _say("Amanhã às 10:15", "dialogo_hours")
	_check(reply.contains("10h15"), "aceitar minutos e dia seguinte")
	chat.close()
	sim.next_day()
	sim.ai.on_day_start(e)
	_contact()
	_say("O que combinamos?", "dialogo_waiting")
	sim.hour = 10.25
	sim.ai._initiatives(e)
	_check(e.mente.get("abordagem", {}).get("tipo") == "retorno", "iniciativa de retorno")
	for step in 32:
		sim._walk(e, 0.5)
		sim.ai._approach_update(e, 0.5)
		if not e.moving:
			break
	_check(not chat.opening().is_empty(), "fala inicial no reencontro")
	_say("Sim", "dialogo_help")
	_check(NpcMind.count(e, "acordo_kept", sim.day) == 1 and not e.mente.has("abordagem"), "cumprir uma vez")
	_say("O que combinamos?", "dialogo_kept")
	_fixture(cid)
	_say("Eu volto às 11h", "dialogo_hours")
	_say("Amanhã às 11h", "dialogo_hours")
	_say("Hoje às 13h", "dialogo_moved_once")
	_check(e.mente.dialogo.appointment.day == 2 and e.mente.dialogo.appointment.hour == 11.0, "remarcar só uma vez")
	chat.close()
	sim.next_day()
	sim.ai.on_day_start(e)
	_contact()
	_say("O que combinamos?", "dialogo_waiting")


func _money(cid: String) -> void:
	_fixture(cid)
	var salary := e.salario
	var cash := sim.money
	_say("Você quer um aumento?", "dialogo_finance_question")
	_say("Vamos conversar sobre o bônus", "dialogo_finance_question")
	_say("Vou te dar um aumento amanhã?", "dialogo_finance_question")
	_say("Não vou te dar um bônus", "dialogo_finance_no")
	sim.ai.dialogue.set_topic(e, "abordagem.pedir_aumento")
	_say("Prometo um aumento amanhã às 11h", "dialogo_raise")
	_check(e.salario == salary and sim.money == cash, "pergunta, negação e promessa não pagam")
	_say("Seu aumento está aprovado", "dar_aumento")
	_check(e.salario > salary and NpcMind.count(e, "acordo_kept", sim.day) == 1, "cumprir via folha")
	_fixture(cid)
	_say("Prometo um bônus amanhã às 12h", "dialogo_bonus")
	_say("Cancela o combinado", "dialogo_cancel")
	_check(NpcMind.count(e, "acordo_cancel", sim.day) == 1, "cancelamento avisado")


func _broken(cid: String) -> void:
	_fixture(cid)
	_say("Prometo te ajudar", "dialogo_choose_time")
	_say("Eu volto às 10:99", "dialogo_bad_clock")
	_say("Hoje às 11h", "dialogo_hours")
	chat.close()
	var before := e.v("simpatia")
	sim.hour = 12.1
	sim.ai.tick(0.25)
	sim.ai.tick(0.25)
	_check(e.v("simpatia") < before and NpcMind.count(e, "acordo_missed", sim.day) == 1, "falha uma vez sem conversa")
	_check(chat.respond("Oi").intent == "indisponivel", "a janela fechada não executa falas")
	chat = OfficeGameChat.new()
	chat.setup(desk.pc, e.id)
	_say("Como você está?", "dialogo_missed")
	_say("Desculpa, exagerei", "dialogo_missed_apology")
	_say("Vamos revisar agora", "dialogo_late")
	_check(NpcMind.count(e, "acordo_late", sim.day) == 1, "reparação tardia")


func _task(cid: String) -> void:
	_fixture(cid)
	_check(_say("Como está o projeto?", "dialogo_project").contains(sim.projects[0].nome), "projeto em andamento")
	sim.projects[0].prazo_dia = sim.day
	_say("Como está o projeto?", "dialogo_project_risk")
	sim.ai._give_task(e, IntentParser.parse("Preciso que você faça a planilha até as 11h"), false)
	var task: Dictionary = e.mente.tarefa
	task.feito = 0.5
	_check(_say("Como está a tarefa?", "dialogo_task_question").contains("planilha"), "retoma a planilha")
	_say("Sim", "dialogo_task_move")
	_say("Pode entregar amanhã às 11:30", "dialogo_task_new")
	_check(e.mente.tarefa == task and task.feito == 0.5 and task.prazo_h == 35.5, "reagendar preserva progresso")
	_say("Qual o prazo?", "dialogo_task_still")
	_say("Pode entregar às 7h", "dialogo_bad_clock")
	_check(task.prazo_h == 35.5, "prazo inválido preserva combinado")
