extends Node
## Caminhos de dados reais, simulação dos expedientes e janela de conversa.
var sim: OfficeSim
var e: Employee
var o: Employee
var other: Employee
var checks := 0
var failures := 0
var desk: DeskInteractions


func _ready() -> void:
	for cid: String in ["agencia", "advocacia", "atendimento"]:
		_senses(cid)
		_share(cid)
		_events(cid)
		_computer(cid)
		_activity(cid)
		_shift(cid)
		print("Percepção e memória · ", cid, " · ", checks, " verificações · falhas ", failures)
	get_tree().quit(1 if failures else 0)


func _check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(str(sim.company.id) + " " + reason)


func _fixture(cid: String) -> void:
	sim = OfficeSim.new()
	sim.setup(cid, "m", 17)
	sim._next_check = INF
	sim.hour = 10
	e = sim.staff[0]
	o = sim.staff[1]
	other = sim.staff[2]
	for p: Employee in sim.staff:
		sim._release(p)
		p.status = "casa"
		p.chegada_h = 18
		p.moving = false
		p.slot = {}
		sim.ai._next_scan[p.id] = INF
	for p: Employee in [e, o, other]:
		p.status = "presente"
		p.pos = sim.layout.room_center("O")
		p.act = DB.activities.trabalhar
		p.phase = "fazendo"
		p.act_left = 80
		p.estado.estresse = 20
		p.estado.simpatia = 88
		p.estado.respeito = 85
		p.estado.medo = 5
		p.tracos.sociabilidade = 0.8
		p.relacoes.clear()
	sim.boss.pos = e.pos + Vector3(0.65, 0, 0)
	desk = DeskInteractions.new()
	desk.setup(sim, [], true)


func _chat(who: Employee) -> OfficeGameChat:
	sim.boss.pos = who.pos + Vector3(0.65, 0, 0)
	var chat := OfficeGameChat.new()
	chat.setup(desk.pc, who.id)
	return chat


func _say(chat: OfficeGameChat, text: String, stage: String) -> String:
	var answer := chat.respond(text)
	_check(answer.intent == "dialogo_world_" + stage, text + " → " + str(answer))
	_check(answer.reply != "" and not "{" in answer.reply and not "#" in answer.reply, "preencher " + text)
	if sim.company.id == "agencia":
		print(text, " → ", answer.reply)
	return answer.reply


func _senses(cid: String) -> void:
	_fixture(cid)
	o.pos += Vector3(-0.75, 0, 0)
	other.pos += Vector3(0, 0, 1.65)
	other.yaw = 0.0
	var outside := sim.staff[3]
	outside.status = "presente"
	outside.pos = sim.layout.room_center("B")
	_check(sim.boss_act(e.id, "humilhar") == "", "ação pública")
	_check(o.mente.get("world_seen", [{}])[0].get("sense") == "seen", "testemunha")
	var heard: Dictionary = other.mente.get("world_seen", [{}])[0]
	_check(heard.get("sense") == "heard" and not e.id in str(heard) and not e.apelido in str(heard), "não nomeia alguém só pelo som")
	_check(not outside.mente.has("world_seen"), "privacidade")
	_check(sim.ai.world.recall(o).is_empty() and sim.ai.world.share(o, other).is_empty(), "constrangimento não vira fofoca")
	sim._boss_release()
	var chat := _chat(o)
	_check(_say(chat, "O que rolou hoje?", "fact").contains(e.apelido), "reconheceu a pessoa")
	_say(chat, "Como você soube?", "origin")
	_check("10:00" in _say(chat, "Quando foi?", "when"), "hora do fato")
	_say(chat, "E você, o que achou?", "view")
	_say(chat, "E no seu trabalho?", "pause")
	_say(chat, "Claro", "end")
	_check(sim.ai.decide_bonus(o, "descansar") > 1.2, "pausa muda preferência")
	chat.close()
	chat = _chat(other)
	_check(not _say(chat, "O que você viu?", "fact").contains(e.apelido), "ouve sem saber nome")
	_check(not _say(chat, "Como você soube?", "origin").contains(e.apelido), "não revela em réplica")


func _share(cid: String) -> void:
	_fixture(cid)
	sim.ai.world.notice("boss_joke", null, {"topic":"Dança coletiva", "kind":"dance", "people":[e.id], "reactions":{e.id:"laugh"}})
	_check(not sim.ai.world.recall(e).is_empty() and sim.ai.world.recall(o).is_empty(), "participante exclusivo")
	_check("Dança coletiva" in sim.social.begin(e, o, 1, 0, "", 0), "abre relato")
	sim.social.advance(e, o, 1, 3)
	sim.social.interrupted(e.id)
	_check(not o.mente.has("world_seen"), "interrupção sem transmissão")
	o.estado.estresse = 96
	sim.social.begin(e, o, 1, 40, "", 0)
	sim.social.advance(e, o, 1, 43)
	sim.social.advance(e, o, 1, 46)
	_check(not o.mente.has("world_seen"), "recusa sem transmissão")
	o.estado.estresse = 15
	sim.social.begin(e, o, 1, 80, "", 0)
	sim.social.advance(e, o, 1, 83)
	sim.social.advance(e, o, 1, 86)
	_check(sim.ai.world.exchanges == 1 and o.mente.has("world_seen"), "relato completo")
	_check(sim.ai.world.share(o, other).is_empty(), "sem repetição em cadeia")
	var chat := _chat(o)
	_check(e.apelido in _say(chat, "O que rolou hoje?", "fact"), "fonte")
	_check(e.apelido in _say(chat, "Quem te contou?", "origin"), "confirma fonte")
	_check("10:00" not in _say(chat, "Quando foi?", "when"), "não adivinha a hora")
	_say(chat, "E você, o que achou?", "view")
	sim.social._persist = true
	_check(sim.social.save_company(sim.staff, 1), "salvar")
	var loaded := OfficeSim.new()
	loaded.setup(cid, "m", 17, true)
	var same: Employee = loaded.by_id[o.id]
	_check(same.mente.get("world_seen", [{}])[0].get("via") == e.apelido, "fonte após recarga")
	_check(not loaded.ai.world._find(same, "boss_joke", "", 1).is_empty(), "ontem após recarga")
	sim.day += 1
	_say(chat, "O que rolou ontem?", "fact")
	sim.day += 3
	_say(chat, "Lembra daquilo?", "end")
	_check(sim.ai.world.recall(e).is_empty(), "expira a lembrança")


func _events(cid: String) -> void:
	_fixture(cid)
	sim._trigger(DB.events.queda_internet, {})
	var pick := 0
	for index in sim.pending_event.escolhas.size():
		if str(sim.pending_event.escolhas[index].texto).begins_with("Mandar"):
			pick = index
	sim.choose(pick)
	var chat := _chat(e)
	_check("celular" in _say(chat, "E a internet?", "fact"), "efeito real da escolha")
	sim._trigger(DB.events.wdx_leitura_acessivel, {"a":e})
	sim.choose(0)
	_check("leitura estruturada" in _say(chat, "E a última escolha do turno?", "fact"), "escolha só do participante")
	_check(sim.ai.world._find(o,"decision").is_empty(), "quem não participou não ouviu")
	sim._progress(1e6)
	_check("prazo" in _say(chat, "E a última entrega da equipe?", "fact"), "entrega do projeto")
	_say(chat, "E no seu trabalho?", "work")
	_say(chat, "Pode sim", "end")
	_check(sim.ai.decide_bonus(e, "trabalhar") > 1.25 and sim.ai.on_work(e, 1) > 1.03, "prioridade e concentração")
	sim.abs_min += 61
	_check(is_equal_approx(sim.ai.on_work(e, 1), 1), "fim do bloco")
	sim._fire(o, false)
	_check(o.apelido in _say(chat, "Quem saiu?", "fact"), "saída observada")


func _computer(cid: String) -> void:
	_fixture(cid)
	const OWN := DeskInteractions.OWN_DESK
	const BOSS := ComputerSystem.BOSS
	var pc := desk.pc
	desk.setup(sim, [{"desk":OWN, "position":sim.boss.pos}], false)
	e.slot = sim.workstation_slot(e.mesa)
	var chat := _chat(e)
	var project: Dictionary = sim.projects[0]
	var job := pc.assign_delivery(BOSS, OWN, project.id, e.id, "nunca gravar o texto bruto")
	_check(not job.is_empty(), "atribuiu trabalho ao computador")
	if job.is_empty():
		return
	for kind: String in ["pc_sent", "pc_issue", "pc_sent", "pc_done"]:
		if kind == "pc_sent":
			pc.work.tick()
			e.trabalho_min_hoje += 15
			pc.work.tick()
		else:
			var approved := pc.review_delivery(BOSS, OWN, job.id, "approve" if kind == "pc_done" else "revise", "texto bruto")
			_check(approved, "aplicou a decisão no PC")
		var line := _say(chat, "E sua entrega?", "fact")
		_check(project.nome in line and sim.ai.world._find(e, "pc").get("kind") == kind, "novo estado do arquivo")
		_check(not "texto bruto" in str(e.mente.get("world_seen")) and e.mente.get("world_seen", []).size() == 1, "só metadados e última versão")
		if kind == "pc_issue":
			_check(sim.ai.world.recall(e).is_empty() and sim.ai.world.share(e, o).is_empty(), "pedido de ajuste individual")
			_check(sim.ai.world.bonus(e, "trabalhar") > 0.4, "ajuste favorece a próxima atividade de trabalho")
	_say(chat, "Como você soube?", "origin")
	_check(e.mente.identity.voice.substr(4, 11) in _say(chat, "E você, como faria?", "view"), "forma de trabalhar individual")
	e.status = "fora"
	sim.ai.world.notice("pc_issue", e, {"project":"Outra revisão","body":"conteúdo privado"})
	_check(sim.ai.world._find(e, "pc").kind == "pc_done", "sem notícia da correção fora do escritório")
	e.status = "presente"
	sim.ai.tick(0.1)
	_check(sim.ai.world._find(e, "pc").kind == "pc_issue" and not e.mente.has("world_inbox"), "retoma aviso no posto")


func _activity(cid: String) -> void:
	_fixture(cid)
	var reason := sim.improv.start("announcement", "", 0, "fraseprivada")
	_check(reason == "", "iniciar anúncio " + reason)
	for i in 80:
		sim.tick(0.5)
		if not sim.improv.last.is_empty():
			break
	_check(not sim.improv.last.is_empty() and e.id in sim.improv.last.people, "improviso de verdade")
	_check(not "fraseprivada" in str(e.mente.get("world_seen")), "não guarda o texto do jogador")
	var chat := _chat(e)
	_check("Boletim do dia" in _say(chat, "Como foi seu dia?", "fact"), "dia real")
	_check("Boletim do dia" in _say(chat, "E a brincadeira?", "fact"), "nome da ação")
	_say(chat, "O que você achou da brincadeira?", "view")
	_check("E no seu trabalho?" in chat.suggestions(), "sugestão contextual")


func _shift(cid: String) -> void:
	sim = OfficeSim.new()
	sim.setup(cid, "m", 777)
	sim._next_check = INF
	var injected := false
	for i in 1800:
		if sim.hour >= 10 and not injected:
			sim._trigger(DB.events.cafe_acabou, {})
			sim.choose(0)
			injected = true
		sim.tick(0.5)
		if sim.day_over:
			break
	_check(sim.ai.world.exchanges > 0 and sim.day_over, "comentários espontâneos")
	print(cid, " relatos encerrados ", sim.ai.world.exchanges)
