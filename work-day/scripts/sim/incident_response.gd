extends RefCounted
## Um chamado compartilhado por ocorrências simultâneas. O chamado e os
## afastamentos usam o tempo da empresa, inclusive sem uma cena 3D.
var _office: WeakRef
var sim: OfficeSim:
	get: return _office.get_ref()
var data: Dictionary = DB._read("incidentes.json", {})
var casualties := {}
var records: Array[Dictionary] = []
var emergency := {}
var suspended_until := 0
var total := 0
var _shelter := {}
var _caller := ""
var _urgent := false
var _detain := false
var _close_at := INF
var _count := 0


func setup(office: OfficeSim) -> void:
	_office = weakref(office)


func new_day() -> void:
	_count = 0
	_urgent = false
	_detain = false
	_close_at = INF
	_caller = ""
	emergency.clear()
	_shelter.clear()
	sim.boss.detained = false
	sim.boss.legal_total = 0
	if suspended_until >= sim.day:
		sim.report.fatos.append("A supervisão externa mantém a equipe sob proteção.")


func blocked() -> bool:
	return not emergency.is_empty() and emergency.get("arrived", false)


func serving() -> bool:
	return not emergency.is_empty()


func visual(id: String) -> Dictionary:
	if not casualties.has(id):
		return {}
	var fact: Dictionary = casualties[id]
	return {"down": true, "blood": true, "elapsed": sim.abs_min - float(fact.at), "kind": fact.kind}


func report(action: String, victim: Employee, outcome: String, witnesses: Array, point: Vector3) -> void:
	if not data.actions.has(action) or not data.outcomes.has(outcome) or victim.gone() or casualties.has(victim.id):
		return
	var effect: Dictionary = data.outcomes[outcome]
	var severe := outcome in ["critical", "fatal"]
	var gun := action == "shoot"
	var police := gun or action == "punch" or _count > 0 or not witnesses.is_empty()
	var fee := int(effect.cost) + (5500 if gun else 0) + 500 * _count
	var loss := int(effect.loss) + (10 if gun else 0)
	_count += 1
	total += 1
	sim.money -= fee
	sim.report.custos += fee
	sim.report.queixas += 1
	sim.boss.legal_total = int(sim.boss.get("legal_total", 0)) + fee
	sim.boss.legal_day = sim.day
	sim.estilo = clampf(sim.estilo - loss, -100, 100)
	sim.reputacao = clampf(sim.reputacao - loss, 0, 100)
	var line := "%s · %s. %s." % [victim.nome, data.actions[action], effect.label]
	var fact := {"id": total, "day": sim.day, "at": sim.abs_min, "clock": sim.clock_text(), "victim": victim.id,
		"kind": action, "outcome": outcome, "cost": fee, "people": witnesses.duplicate(), "label": line, "resolved": false}
	records.push_front(fact)
	if records.size() > 64:
		records.pop_back()
	sim.boss.legal_news = line
	sim.report.fatos.append(line)
	sim._feed(line + "  R$ " + OfficeSim._money(fee) + " em despesas.", "ruim", victim.id)
	victim.add("medo", 60)
	victim.add("simpatia", -70)
	victim.add("satisfacao", -45)
	victim.add("estresse", 55)
	victim.recusou = true
	victim.mente.emergency_day = sim.day
	victim.lembrar(sim.day, line)
	if severe:
		casualties[victim.id] = fact
		victim.mente.casualty = outcome
		sim._release(victim)
		victim.slot = {}
		victim.moving = false
		victim.ocupado_chefe = true
		victim.fala = ""
		victim.pose = "em_pe"
	else:
		victim.sai_cedo = true
	_urgent = _urgent or gun or severe
	_detain = _detain or gun or severe or _count >= 2 or (action == "punch" and outcome != "miss" and witnesses.size() > 0)
	if police or severe:
		var eta := sim.abs_min + float(data.dispatch[action])
		if emergency.is_empty():
			emergency = {"at": sim.abs_min, "point": point, "eta": eta, "arrived": false, "police": true}
		else:
			emergency.eta = minf(emergency.eta, eta)
		emergency.medical = not casualties.is_empty()
		_react(victim, witnesses, fact)
		sim._feed(data.alarms[action], "ruim")
	else:
		fact.resolved = true
		sim._feed(data.warning, "ruim")


func _react(victim: Employee, ids: Array, fact: Dictionary) -> void:
	var index := 0
	for id: String in ids:
		var person: Employee = sim.by_id.get(id)
		if not person or person == victim or person.status != "presente" or person.ocupado_chefe:
			continue
		person.add("medo", 40 if _urgent else 17)
		person.add("estresse", 32 if _urgent else 16)
		person.add("respeito", -20)
		person.lembrar(sim.day, fact.label)
		if _caller.is_empty() or index == 0 and not casualties.is_empty() and not _shelter.has(id):
			var first := _caller.is_empty()
			if first:
				_caller = id
				fact.caller = id
			sim._release(person)
			person.slot = {}
			person.moving = false
			person.ocupado_chefe = true
			person.pose = "celular"
			_shelter[id] = sim.abs_min + 2.0
			sim._say(person, data.call if first else data.aid)
		elif _urgent or (person.v("medo") > 0.60 and index < 5):
			person.sai_cedo = true
			sim._go_home(person)
			if index < 4:
				sim._say(person, data.flee[index % data.flee.size()])
		index += 1


func _release_witness(id: String) -> void:
	_shelter.erase(id)
	var person: Employee = sim.by_id.get(id)
	if person == null or person.status != "presente" or casualties.has(id):
		return
	person.ocupado_chefe = false
	person.pose = "em_pe"
	if _urgent:
		person.sai_cedo = true
		sim._go_home(person)


func _evacuate(id: String) -> void:
	var person: Employee = sim.by_id.get(id)
	var fact: Dictionary = casualties[id]
	casualties.erase(id)
	person.mente.erase("casualty")
	person.ocupado_chefe = false
	person.talking = false
	person.moving = false
	if fact.outcome == "fatal":
		sim.report.saidas.append("%s (óbito)" % person.nome)
		sim._leave_staff(person, "morto")
		sim._feed(data.loss, "ruim")
	else:
		person.mente.return_day = sim.day + 2
		person.status = "hospital"
		person.sai_cedo = true
		sim._feed("%s foi ao hospital. Retorno previsto para o dia %d." % [person.apelido, person.mente.return_day], "ruim", person.id)


func tick() -> void:
	if emergency.is_empty():
		return
	for id: String in _shelter.keys():
		if sim.abs_min >= float(_shelter[id]):
			_release_witness(id)
	if sim.abs_min >= float(emergency.eta) and not emergency.arrived and sim.boss.task.get("acao") != "confrontation":
		emergency.arrived = true
		emergency.arrival = sim.abs_min
		_close_at = sim.abs_min + (6.0 if _urgent else 4.0)
		sim.boss.moving = false
		sim._feed("A polícia chegou ao andar para ouvir os envolvidos.", "ruim")
	if emergency.arrived and sim.abs_min >= float(emergency.arrival) + float(data.medical):
		for id: String in casualties.keys():
			_evacuate(id)
	if sim.abs_min >= _close_at:
		var closes := _detain
		finish()
		if closes and not sim.day_over:
			sim._end_day()


func finish() -> void:
	if emergency.is_empty():
		return
	for id: String in _shelter.keys():
		_release_witness(id)
	for id: String in casualties.keys():
		_evacuate(id)
	var verdict: String = data.detention if _detain else data.warning
	sim.boss.detained = _detain
	if _detain:
		suspended_until = sim.day + (2 if _urgent else 1)
		sim.boss.legal_news += " " + verdict
		sim.boss.task = {}
		sim.boss.moving = false
		sim.boss.talking = false
	for record: Dictionary in records:
		if not record.resolved:
			record.resolved = true
			record.detained = _detain
	sim._feed(verdict, "ruim")
	sim.report.fatos.append(verdict)
	emergency.clear()
	_caller = ""
	_urgent = false
	_detain = false
	_close_at = INF


func to_save() -> Dictionary:
	var history := records.filter(func(r: Dictionary) -> bool: return r.resolved)
	return {"history": history.duplicate(true), "total": total, "until": suspended_until,
		"day": sim.boss.get("legal_day", 0), "notice": sim.boss.get("legal_news", ""),
		"cost": sim.boss.legal_total, "detained": sim.boss.detained}


func from_save(saved: Dictionary) -> void:
	records.assign(saved.get("history", []).duplicate(true))
	total = int(saved.get("total", 0))
	suspended_until = int(saved.get("until", 0))
	sim.boss.legal_day = int(saved.get("day", 0))
	sim.boss.legal_news = str(saved.get("notice", ""))
	sim.boss.legal_total = int(saved.get("cost", 0))
	sim.boss.detained = bool(saved.get("detained", false))
