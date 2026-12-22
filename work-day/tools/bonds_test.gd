extends Node
## Interações presenciais, escolha dos dois lados, efeitos e continuidade entre expedientes.
var failures := 0
var checks := 0
var sim: OfficeSim
var e: Employee
var o: Employee


func _ready() -> void:
	for cid: String in ["agencia", "advocacia", "atendimento"]:
		_manager(cid)
		_approach(cid)
		_consent(cid)
		_colleagues(cid)
		_disputes(cid)
		_buttons(cid)
		_natural_shift(cid)
		print("Vínculos ", cid, " · ", checks, " verificações · falhas ", failures)
	get_tree().quit(1 if failures else 0)


func _check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(str(sim.company.id) + " · " + reason)


func _fixture(cid: String) -> void:
	sim = OfficeSim.new()
	sim.setup(cid, "m", 114)
	sim._next_check = INF
	sim.hour = 10
	e = sim.staff[0]
	o = sim.staff[1]
	for p: Employee in sim.staff:
		sim._release(p)
		p.status = "casa"
		p.chegada_h = 18
		p.moving = false
		p.slot = {}
		sim.ai._next_scan[p.id] = INF
	for p: Employee in [e, o]:
		p.status = "presente"
		p.pos = sim.layout.room_center("O")
		p.act = DB.activities.trabalhar
		p.phase = "fazendo"
		p.act_left = 90.0
		p.vida.estado_civil = "solteiro"
		p.atracao_chefe = 0.88
		p.estado.simpatia = 84
		p.estado.respeito = 82
		p.estado.estresse = 12
		p.estado.medo = 8
		p.tracos.romantismo = 0.78
		p.relacoes.clear()
	o.pos += Vector3(0.9, 0, 0)
	sim.boss.pos = e.pos + Vector3(0, 0, 1.0)
	sim.boss.pose = "em_pe"
	sim.boss.sentado = false
	e.rel(o.id).amizade = 36.0
	o.rel(e.id).amizade = 36.0
	e.rel(o.id).atracao = 72.0
	o.rel(e.id).atracao = 74.0


func _wait() -> void:
	for i in 120:
		if sim.boss.task.is_empty():
			return
		sim.tick(0.5)


func _manager(cid: String) -> void:
	_fixture(cid)
	sim.boss.pos = sim.layout.entrance_in
	_check(sim.boss_act(e.id, "flertar") == "", "iniciar aproximação")
	_check(sim.encounter("boss").is_empty() and not e.caso and sim.boss.moving, "sem romance à distância")
	for i in 100:
		sim.tick(0.25)
		if not sim.encounter("boss").is_empty():
			break
	var frame := sim.encounter("boss")
	_check(frame.get("other") == e.id and frame.get("mood") == "warm" and frame.get("player_choice", false), "encontro em pessoa " + str(frame))
	_check(not e.moving and not sim.boss.moving and e.pos.distance_to(sim.boss.pos) <= 1.8, "parar perto")
	var pos := e.pos
	for i in 12:
		sim.tick(0.25)
	_check(sim.encounter(e.id).get("speaking", false) and not e.fala.is_empty() and e.pos == pos, "resposta visível")
	_wait()
	_check(not e.ocupado_chefe and sim.encounter(e.id).is_empty() and not e.caso, "liberar sem namoro automático")
	_check(sim.boss_act(e.id, "sair_junto") == "", "convidar após interesse")
	_wait()
	_check(sim.bonds.state(e).stage == "planned" and e.encontros == 0, "encontro futuro")
	sim.day_over = true
	_check(sim.bonds.dates.complete(0) != "", "encontro no bistrô")
	sim.day_over = false
	sim.day += 1
	sim.bonds.new_day(e)
	_check(sim.bonds.state(e).stage == "dated" and e.encontros == 1, "dia seguinte")
	_check(sim.ai.chat(e.id, "Quer namorar comigo?").get("ato") == "couple" and e.caso, "namoro consentido")
	_check(sim.ai.chat(e.id, "Quero terminar o relatório").get("ato") == "clarify" and e.caso, "distingue tarefa de término")
	_check(sim.ai.chat(e.id, "Quer continuar comigo?").get("ato") == "stay" and e.caso, "pode reafirmar o namoro")
	e.estado.medo = 88
	_check(sim.ai.chat(e.id, "Quer continuar comigo?").get("ato") == "withdraw" and not e.caso, "retirar consentimento")


func _approach(cid: String) -> void:
	_fixture(cid)
	sim.boss.pos = sim.layout.entrance_in
	var arrived := []
	sim.chat_reached.connect(func(id: String) -> void: arrived.append(id))
	_check(sim.request_chat(e) and arrived.is_empty(), "aguardar aproximação para abrir a janela")
	_wait()
	_check(arrived == [e.id] and (sim.boss.pos as Vector3).distance_to(e.pos) <= 1.8, "chat presencial só abre ao chegar")
	_fixture(cid)
	o.mente.peer_plan = {"other": e.id, "kind": "peer_friend", "bonus": 2.0, "until": sim.abs_min + 60}
	sim._start(o, DB.activities.conversar)
	_check(sim.boss_act(e.id, "bond_talk") == "", "conversa antes da chegada do colega")
	sim.tick(1.0)
	_check(sim.encounter("boss").get("other") == e.id and e.talking, "colega não interrompe o diálogo em andamento")


func _consent(cid: String) -> void:
	_fixture(cid)
	_check(sim.ai.chat(e.id, "Vem na minha sala").get("ato") in ["clarify", "vir_sala"] and sim.bonds.state(e).stage == "neutral", "pedido ambíguo não é flerte")
	_check(sim.ai.chat(e.id, "Não estou a fim de você").get("ato") == "end" and e.recusou, "negação não é consentimento")
	_fixture(cid)
	e.atracao_chefe = 0.02
	_check(sim.ai.chat(e.id, "Estou a fim de você").get("ato") == "no" and e.recusou, "recusa clara")
	_check(sim.ai.chat(e.id, "Não vou insistir").get("ato") == "respect" and not e.assedio, "respeito")
	sim.ai.chat(e.id, "Quer sair comigo?")
	_check(e.assedio == 1 and e.queixas == 1 and not e.caso, "queixa por insistência")
	sim.ai.chat(e.id, "Quer sair comigo?")
	_check(e.assedio == 2 and e.processo and sim.processos.size() == 1, "reincidência e processo")
	sim.bonds.respond(e, "apologize_bond", {})
	_check(e.recusou and not sim.bonds.willing(e) and e.assedio == 2, "desculpa não apaga limite")
	_fixture(cid)
	e.atracao_chefe = 0.54
	_check(sim.ai.chat(e.id, "Estou a fim de você").get("ato") == "unsure" and not e.caso, "dúvida não é aceite")
	_check(sim.bonds.respond(e, "ask_out", {}).ato == "yes", "esclarecimento")
	sim.day += 1
	var offer := sim.bonds.offer(e)
	_check(offer.get("offer") == "date", "convite do funcionário")
	if not offer.is_empty():
		sim.bonds.offered(e, offer)
		sim.ai.chat(e.id, "Não")
		_check(sim.bonds.state(e).offer == "" and not e.caso and sim.bonds.offer(e).is_empty(), "recusa da chefia também vale")


func _begin(kind: String) -> void:
	sim.boss.offsite = true
	var plan := {"other": o.id, "kind": kind, "bonus": 2.0, "until": sim.abs_min + 60}
	e.mente.peer_plan = plan
	sim._start(e, DB.activities.conversar)
	for i in 9:
		sim.tick(0.25)
		if sim.social.active.has(e.id):
			break
	_check(sim.social.active.get(e.id, {}).get("kind") == kind, "abrir " + kind)
	_check(sim.encounter(e.id).get("other") == o.id and sim.encounter(o.id).get("other") == e.id, "encontro bilateral " + kind)


func _close() -> void:
	for i in 18:
		sim.tick(0.5)
		if not sim.social.active.has(e.id):
			break
	_check(not sim.social.active.has(e.id), "encerrar conversa")


func _reset_pair() -> void:
	sim.day += 1
	sim.abs_min += 1440.0
	for p: Employee in [e, o]:
		sim._release(p)
		p.moving = false
		p.slot = {}
		p.act = DB.activities.trabalhar
		p.phase = "fazendo"
		p.act_left = 90
	e.pos = sim.layout.room_center("O")
	o.pos = e.pos + Vector3(0.9, 0, 0)


func _colleagues(cid: String) -> void:
	_fixture(cid)
	var peers := sim.social.peers
	for kind: String in ["peer_flirt", "peer_date", "peer_couple"]:
		_check(peers._choice(e, o) == kind, "iniciativa " + kind)
		_begin(kind)
		_close()
		_reset_pair()
	_check(e.mente.get("peer_partner") == o.id and o.mente.get("peer_partner") == e.id, "namoro recíproco")
	e.rel(o.id).atracao = 0
	_check(peers._choice(e, o) == "peer_breakup", "encerrar namoro por escolha própria")
	_begin("peer_breakup")
	_close()
	_check(not e.mente.has("peer_partner") and not o.mente.has("peer_partner"), "término vale pros dois")
	_fixture(cid)
	_begin("peer_flirt")
	sim.tick(2.3)
	o.rel(e.id).atracao = 0
	_close()
	_check(e.rel(o.id).get("boundary", false) and not e.rel(o.id).has("stage"), "mudar de ideia durante a conversa")


func _disputes(cid: String) -> void:
	_fixture(cid)
	o.rel(e.id).atracao = 0
	_begin("peer_flirt")
	_close()
	_reset_pair()
	e.tracos.etica = 0.04
	e.tracos.orgulho = 0.96
	_check(sim.social.peers._choice(e, o) == "peer_harassment", "insistência identificada")
	_begin("peer_harassment")
	_close()
	_check(sim.report.queixas == 1 and o.mente.has("peer_incident") and not sim.social.available(e, o, sim.abs_min+99), "queixa entre colegas sem responsabilizar a vítima")
	_check(sim.bonds.respond(o, "protect", {}).ato == "protected" and not o.assedio, "apoio à vítima")
	_fixture(cid)
	_begin("peer_conflict")
	_close()
	_check(sim.bonds.respond(e, "deescalate", {}).ato == "mediate", "oferta de mediação")
	_reset_pair()
	o.tracos.etica = 0.8
	_begin("peer_repair")
	_close()
	_check(not e.mente.has("peer_conflict") and not o.mente.has("peer_conflict"), "mediação aceita")


func _buttons(cid: String) -> void:
	_fixture(cid)
	var hud := Hud.new()
	add_child(hud)
	hud.bind(sim)
	hud.action_request.connect(func(id: String, key: String) -> void:
		_check(sim.boss_act(id, key) == "", "botão inicia " + key))
	hud.selected_id = e.id
	hud._fill_panel(true)
	var interest := hud._panel_box.find_child("BondTab_romance", true, false) as Button
	_check(interest != null, "ficha mostra Interesse")
	if interest != null:
		interest.pressed.emit()
	var flirt := hud._panel_box.find_child("Bond_flertar", true, false) as Button
	_check(flirt != null and not flirt.disabled, "flerte na ficha")
	if flirt != null:
		e.atracao_chefe = 0.01
		flirt.pressed.emit()
		_check(sim.encounter("boss").get("mood") == "boundary", "a pessoa pode recusar o clique")
		_wait()
		hud._fill_panel(true)
		var limits := hud._panel_box.find_child("BondTab_repair", true, false) as Button
		_check(limits != null, "ficha mostra limites")
		if limits != null:
			limits.pressed.emit()
		var insist := hud._panel_box.find_child("Bond_insist", true, false) as Button
		_check(insist != null, "alerta de insistência")
		if insist != null:
			insist.pressed.emit()
			_check(e.assedio == 0 and sim.boss.task.is_empty(), "não insiste sem confirmar")
			insist.pressed.emit()
			_wait()
			_check(e.assedio == 1, "confirmação gera queixa")
	hud.free()


func _natural_shift(cid: String) -> void:
	sim = OfficeSim.new()
	sim.setup(cid, "m", 777)
	sim._next_check = INF
	for i in 1700:
		sim.tick(0.5)
		if sim.day_over:
			break
	_check(not sim.social.peers.counts.is_empty() and sim.day_over, "interações autônomas no expediente")
	print(cid, " espontâneas ", sim.social.peers.counts)
