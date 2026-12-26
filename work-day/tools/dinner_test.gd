extends Node
## Convites espontâneos, recusas, segurança e as três escolhas da cena.
var checks := 0
var failures := 0
var sim: OfficeSim
var e: Employee


func _ready() -> void:
	for cid: String in ["agencia", "advocacia", "atendimento"]:
		_natural(cid)
		_boundaries(cid)
		_chat(cid)
		_persistence(cid)
		for i in 3:
			_visit(cid, i)
		print("Jantar · ", cid, " · verificações ", checks, " · falhas ", failures)
	get_tree().quit(1 if failures else 0)


func _check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("%s · %s" % [sim.company.id, reason])


func _fixture(cid: String) -> void:
	sim = OfficeSim.new()
	sim.setup(cid, "m", 17)
	e = sim.staff[0]
	sim.hour = 11
	e.estado.simpatia = 88
	e.estado.respeito = 90
	e.estado.estresse = 5
	e.estado.humor = 75
	e.estado.energia = 90
	e.estado.medo = 0
	e.mente.erase("abordagem")
	sim.bonds.state(e)


func _natural(cid: String) -> void:
	sim = OfficeSim.new()
	sim.setup(cid, "m", 777)
	sim._next_check = INF
	var d := sim.ai.dinner
	_check(not d.available() and d.host() == null and d.choices().is_empty(), "sem compromisso ao abrir")
	for minute in 1600:
		sim.tick(0.5)
		if sim.day_over:
			break
	_check(d.available() and d.invitation.get("after_work", false), "convite espontâneo conservado até a noite " + str(d.invitation))
	if not d.available():
		return
	var id := d.host().id
	_check(d.invitation.day == sim.day and d.invitation.state == "pending", "aguarda uma resposta")
	_check(d.choices().size() == 3 and d.host().mente.personal.diary[0].mode == "hosting", "tempo para receber em casa")
	print("Dia 1 · ", d.host().nome, " · ", d.invitation.text)
	_check(d.accept() and not d.complete(0).is_empty(), "aceite após o turno")
	sim.next_day()
	for p: Employee in sim.staff:
		sim._arrive_office(p, true)
	sim.hour = 12.0
	d.tick()
	_check(not d.available(), "não dispara em dias consecutivos")
	sim.next_day()
	for p: Employee in sim.staff:
		sim._arrive_office(p, true)
		p.estado.simpatia = 80
		p.estado.respeito = 80
		p.estado.humor = 80
		p.estado.medo = 0
		p.estado.estresse = 10
	sim.hour = 12.0
	d.tick()
	_check(d.available() and d.host().id != id, "rodízio entre anfitriões")


func _boundaries(cid: String) -> void:
	_fixture(cid)
	var d := sim.ai.dinner
	e.hora_extra = true
	_check(not d._invite(e), "sem tempo com hora extra")
	e.hora_extra = false
	e.recusou = true
	_check(not d._invite(e), "limite anterior")
	e.recusou = false
	e.estado.medo = 84
	_check(not d._invite(e), "medo")
	e.estado.medo = 0
	e.mente.boss_bond.stage = "planned"
	_check(not d._invite(e), "outro encontro")
	e.mente.boss_bond.stage = "neutral"
	_check(d._invite(e), "iniciativa")
	_check(d.accept() and not d.accept(), "não repete aceite")
	e.mente.casualty = "critical"
	_check(not d.available() and d.invitation.state == "expired", "socorro suspende visita")
	e.mente.erase("casualty")
	_check(not d.accept() and not d._invite(e), "não insiste")
	_fixture(cid)
	d = sim.ai.dinner
	d._invite(e)
	e.status = "demitido"
	_check(not d.accept() and d.invitation.state == "expired", "sem convite após demissão")
	_fixture(cid)
	d = sim.ai.dinner
	d._invite(e)
	sim.boss.legal_day = sim.day
	_check(not d.available(), "incidente na empresa")
	_fixture(cid)
	d = sim.ai.dinner
	d._invite(e)
	sim._end_day()
	sim.next_day()
	_check(not d.accept() and d.invitation.state == "expired", "não vale em outra noite")
	_fixture(cid)
	d = sim.ai.dinner
	d._invite(e)
	var before := e.estado.duplicate()
	var stage: String = e.mente.boss_bond.stage
	_check(d.decline() and not d.decline() and not d.accept(), "recusa definitiva naquele dia")
	_check(e.estado == before and e.mente.boss_bond.stage == stage, "sem punição nem romance")


func _say(text: String, choice: String) -> String:
	var reply := sim.ai.chat(e.id, text)
	_check(reply.get("intencao") == "dialogo_dinner_" + choice, text + " → " + str(reply))
	_check(not reply.fala.is_empty() and not "{" in reply.fala and not "#" in reply.fala, "texto completo " + text)
	return reply.fala


func _chat(cid: String) -> void:
	_fixture(cid)
	var d := sim.ai.dinner
	_check(d._invite(e), "oferta pelo chat")
	_check("Aceito o jantar" in Dialogue.Continuity.suggestions(sim, e), "sugestões no chat")
	var wrong := sim.ai.chat(sim.staff[1].id, "Aceito o jantar")
	_check(wrong.intencao == "dialogo_dinner_none" and d.invitation.state == "pending", "resposta a outra pessoa não gera encontro")
	_check(d.invitation.dish in _say("E o jantar?", "pending"), "prato coerente")
	_check(d.invitation.address in _say("Sim", "accepted"), "endereço ao aceitar")
	_say("Cancela o jantar", "declined")
	_check(not d.available() and not e.caso and not e.recusou, "cancelamento sem confusão")
	_fixture(cid)
	sim.ai.dinner._invite(e)
	_say("Hoje não vou ao jantar", "declined")
	_check(not e.recusou, "sem registrar rejeição romântica")


func _visit(cid: String, choice: int) -> void:
	_fixture(cid)
	var d := sim.ai.dinner
	_check(d._invite(e), "oferta por iniciativa própria")
	_say("Aceito o jantar", "accepted")
	_check(d.complete(choice) == "", "visita só depois do turno")
	if choice == 2:
		e.mente.identity.style = "pace"
	sim._end_day()
	_check(d.available() and d.complete(-1) == "" and d.complete(3) == "", "sem escolha inválida")
	var friend := e.v("simpatia")
	var reply := d.complete(choice)
	_check(reply != "" and not "{" in reply and d.invitation.reply == reply, "resposta da cena")
	_check(d.invitation.choice == choice and d.invitation.state == "complete" and not d.available(), "conclusão da visita")
	_check(d.invitation.tone == ("boundary" if choice == 2 else "warm"), "resposta por perfil")
	_check(not e.caso and not e.recusou and e.mente.boss_bond.stage == "neutral", "jantar não implica relação")
	_check(e.v("simpatia") > friend or choice == 2, "efeito da conversa")
	var after := e.estado.duplicate()
	_check(d.complete(choice) == "" and e.estado == after and e.mente.personal.dinner.visits == 1, "efeito único")
	sim.next_day()
	sim._arrive_office(e, true)
	var answer := _say("E o jantar de ontem?", "recall")
	_check(e.mente.personal.diary[0].line in answer, "lembra a escolha feita")


func _persistence(cid: String) -> void:
	_fixture(cid)
	sim.social._company = "test_dinner_" + cid
	sim.social._persist = true
	sim.ai.dinner._invite(e)
	sim.ai.dinner.accept()
	sim._end_day()
	sim.ai.dinner.complete(1)
	var fresh := OfficeSim.new()
	fresh.setup(cid, "m", 17)
	fresh.social._company = sim.social._company
	fresh.social._persist = true
	fresh.social.load_company(fresh.staff)
	var who: Employee = fresh.by_id[e.id]
	who.mente.erase("personal")
	fresh.ai.life.begin(who)
	_check(who.mente.personal.dinner.state == "complete" and who.mente.personal.dinner.visits == 1, "histórico de visitas entre sessões")
	_check(not fresh.ai.dinner.available(), "não reabre o jantar")
	_check(fresh.ai.chat(who.id, "Lembra do jantar?").intencao == "dialogo_dinner_recall", "conversa sobre a noite anterior na sessão nova")
