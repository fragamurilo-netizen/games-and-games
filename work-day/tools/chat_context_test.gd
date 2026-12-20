extends Node
var checks := 0
var failures := 0
var sim: OfficeSim
var e: Employee
var o: Employee
var chat: OfficeGameChat
var desk: DeskInteractions


func _ready() -> void:
	for cid: String in ["agencia","advocacia","atendimento"]:
		_talk(cid)
		_safety(cid)
		_commitment(cid)
		_pair(cid)
		_history(cid)
		print("Conversa livre · ", cid, " · ", checks, " verificações · falhas ", failures)
	get_tree().quit(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(sim.company.id + " · " + label)


func _fixture(cid: String) -> void:
	sim = OfficeSim.new()
	sim.setup(cid,"m",17)
	sim.hour = 10.0
	sim._next_check = INF
	e = sim.staff[0]
	o = sim.staff[1]
	for who: Employee in sim.staff:
		sim._release(who)
		who.status = "casa"
		who.chegada_h = 17.0
		sim.ai._next_scan[who.id] = INF
	for who: Employee in [e,o]:
		who.estado.simpatia = 82
		who.estado.respeito = 82
		who.estado.estresse = 24
		who.estado.energia = 85
		who.estado.humor = 72
		who.estado.medo = 5
		who.estado.bexiga = 10
		who.estado.fome = 10
		who.moving = false
		who.talking = false
		who.status = "presente"
		who.slot = {}
		who.pos = sim.layout.room_center("O")
		who.act = DB.activities.trabalhar
		who.phase = "fazendo"
		who.act_left = 100
		who.relacoes.clear()
		who.mente.erase("peer_plan")
	o.pos += Vector3(0.8,0,0)
	sim.boss.pos = e.pos + Vector3(-0.8,0,0)
	desk = DeskInteractions.new()
	desk.setup(sim, [], true)
	chat = OfficeGameChat.new()
	chat.setup(desk.pc,e.id)


func _say(text: String, key: String) -> Dictionary:
	var row := chat.respond(text)
	_check(row.intent == "dialogo_" + key, "%s esperava %s, veio %s" % [text, key, str(row)])
	_check(not row.reply.is_empty() and not "{" in row.reply and not "#" in row.reply, "fala sem lacunas")
	if sim.company.id == "agencia":
		print(text, " → ", row.reply, " · ", row.get("effect",""))
	return row


func _talk(cid: String) -> void:
	_fixture(cid)
	var wave := _say("Oiiii, bom dia, %s!" % e.apelido, "chat_morning")
	_check("Humor +1" in wave.effect, "feedback de humor")
	_say("To de boa", "glad")
	_say("Oi, %s, td bem??" % e.apelido, "morning")
	_say("Tô na bad", "listen")
	_say("👍", "listen_more")
	_say("Deixa quieto", "give_space")
	_say("Vc pode me contar uma piada?", "chat_joke")
	_say("😂", "chat_laugh")
	var mood := e.v("humor")
	_say("Conta outra", "chat_joke")
	_say("kkkkkk", "chat_laugh")
	_check(mood == e.v("humor"), "humor não cresce em loop")
	_say("Vlw pelo empenho", "chat_thanks")
	var before := e.v("simpatia")
	_say("Confio em vc", "chat_already")
	_check(before == e.v("simpatia"), "não empilhar reconhecimento")
	_say("O que vc acha de mim?", "chat_lead_seen")
	_say("Pq?", "chat_why_lead")
	_say("Posso te dar um feedback?", "chat_feedback")
	_check("Qualidade" in Dialogue.Continuity.suggestions(sim, e), "escolha de feedback")
	var result := _say("Qualidade", "chat_quality")
	_check(e.mente.get("world_focus",0) > sim.abs_min and "Estresse −3" in result.effect, "tempo e feedback concretos")
	_say("Precisa de uma pausa?", "chat_pause_offer")
	_say("Sim", "chat_pause")
	_check(sim.ai.decide_bonus(e, "descansar") > 1.1, "autorização muda a escolha")
	e.estado.estresse = 91
	_say("Me conta uma piada", "chat_joke_busy")
	_say("Como vc tá hj?", "stress")
	_fixture(cid)
	_say("E a...", "chat_unclear")
	_say("Sua meta", "personal_start")


func _safety(cid: String) -> void:
	_fixture(cid)
	var before := [e.salario, e.estado.duplicate(), sim.money]
	for phrase: String in ["Não quero te demitir", "Vc não está demitida", "Talvez eu possa promover você", "E se eu cortar seu salário?", "Não vou te dar bônus", "Você quer promoção?", "Não precisa fazer hora extra", "Hora extra?", "Nunca te mandaria embora", "Não faz uma planilha", "Não precisa ir embora", "Não precisa de uma revisão em dupla"]:
		var row := sim.ai.chat(e.id, phrase)
		_check(row.get("fala", "") != "" and row.get("feedback","") == "" and row.get("tema","") == "", "dúvida ou negação " + phrase + " → " + str(row.get("intencao")))
	_check([e.salario, e.estado, sim.money] == before and not e.hora_extra and not e.sai_cedo and not e.gone() and not e.mente.has("tarefa"), "nenhuma ação involuntária")
	_check(not e.caso and not e.recusou and not e.mente.has("chat_review"), "sem pressão social")
	_say("Vlw pelo empenho","chat_thanks")


func _pair(cid: String) -> void:
	_fixture(cid)
	var ask := _say("Quem pode te ajudar?", "chat_peer")
	_check(o.apelido in ask.reply and not e.mente.has("chat_review"), "só propõe a dupla")
	_say("Melhor não", "chat_skip")
	_check(not e.mente.has("chat_review"), "pode recusar")
	_say("Pede ajuda a Zuleide", "chat_peer_unknown")
	_say(o.apelido + " ou " + sim.staff[2].apelido, "chat_peer_many")
	_say("Melhor não", "chat_skip")
	o.rel(e.id).blocked = true
	_say("Pede ajuda a " + o.apelido, "chat_blocked")
	o.rel(e.id).blocked = false
	_say("Pede ajuda a " + o.apelido, "chat_peer")
	_say("Pode chamar", "chat_asked")
	_say("Conseguiu ajuda?", "chat_pending")
	_check(sim.social.recent_help(e.id, o.id, 1) == "", "sem ganho à distância")
	chat.close()
	e.act_left = 0.1
	for i in 180:
		sim.tick(0.5)
		if e.mente.get("chat_review", {}).get("state") == "done":
			break
	_check(sim.social.recent_help(e.id, o.id, 1) == "review", "revisão concluída em encontro no escritório")
	_check(e.mente.get("chat_review", {}).get("state") == "done", "registra só o resultado real")
	_fixture(cid)
	_say("Quem pode te ajudar?", "chat_peer")
	_say("Pode chamar", "chat_asked")
	o.status = "hospital"
	sim.ai.tick(0.5)
	_say("Conseguiu ajuda?", "chat_missed")


func _history(cid: String) -> void:
	_fixture(cid)
	_say("Posso te dar um feedback?", "chat_feedback")
	_say("Qualidade", "chat_quality")
	_say("Vlw pelo empenho", "chat_thanks")
	sim.social._persist = true
	sim.social._company = "test_context_" + cid
	sim.save_social()
	_check(not FileAccess.get_file_as_string(OfficeSocial.SAVE_ROOT + sim.social._company + ".json").contains("Vlw pelo empenho"), "histórico sem texto bruto")
	_fixture(cid)
	sim.social._company = "test_context_" + cid
	sim.social._persist = true
	sim.social.load_company(sim.staff)
	e.mente.erase("personal")
	sim.ai.life.begin(e)
	var first := _say("O que falamos ontem?", "chat_recall")
	var second := _say("E antes disso?", "chat_recall")
	_check(first.reply != second.reply and "esforço" in first.reply and "qualidade" in second.reply, "retoma os últimos assuntos na ordem correta")
	_check(sim.ai.chat(o.id,"O que falamos ontem?").intencao == "dialogo_chat_no_memory", "memória individual")


func _commitment(cid: String) -> void:
	_fixture(cid)
	e.mente.peer_partner = o.id
	o.mente.peer_partner = e.id
	_say("Você tem namorado?", "chat_partner")
	_check(not e.recusou and not e.caso, "pergunta pessoal não é flerte")
	_say("Prometo te ajudar amanhã às três da tarde", "hours")
	sim.social._persist = true
	sim.social._company = "test_book_" + cid
	sim.save_social()
	_fixture(cid)
	sim.social._company = "test_book_" + cid
	sim.social._persist = true
	sim.social.load_company(sim.staff)
	e.mente.erase("personal")
	sim.ai.life.begin(e)
	var ret := _say("Qual foi o combinado?", "waiting")
	_check("15h" in ret.reply and e.mente.dialogo.appointment.day == 1, "dia e hora no retorno")
