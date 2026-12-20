extends RefCounted
## Vínculos com a chefia. As opções da ficha e as intenções do chat passam pelas
## mesmas decisões. A pessoa guarda seu limite, inclusive após pedido de desculpas.
const ROMANTIC := ["flertar", "sair_junto", "start_relationship", "couple_check", "insist"]
const PAIR := ["interest", "planned", "dated", "together", "ambiguous"]
var data: Dictionary = DB._read("ia/vinculos.json", {})
var _office: WeakRef
var sim: OfficeSim:
	get:
		return _office.get_ref()
var dates := preload("res://scripts/sim/after_work_date.gd").new()
var next_offer := 0.0


func setup(s: OfficeSim) -> void:
	_office = weakref(s)
	dates.setup(s)


func handles(action: String) -> bool:
	return data.actions.has(action)


static func touch(e: Employee) -> void:
	e.mente["bond_version"] = int(e.mente.get("bond_version", 0)) + 1


static func state(e: Employee) -> Dictionary:
	if not e.mente.has("boss_bond"):
		var stage := "boundary" if e.recusou else ("together" if e.caso else "neutral")
		e.mente.boss_bond = {"stage": stage, "offer": "", "last": "", "days": {}, "score": 0, "since": 0}
	return e.mente.boss_bond


static func committed(e: Employee) -> bool:
	return e.vida.get("estado_civil", "") in ["casado", "namorando", "noivo", "uniao"] or e.mente.get("peer_partner", "") != ""


func willing(e: Employee) -> bool:
	if e.idade < 22 or e.recusou or committed(e) or e.gone() or e.assedio > 0 or e.v("simpatia") < 0.4:
		return false
	var post := NpcMind.posture(e, sim.day)
	var min_attraction := 0.52 - e.t("romantismo") * 0.13
	return e.atracao_chefe >= min_attraction and post.confia >= 0.45 and post.medo < 0.48 and post.raiva < 0.42 and e.v("estresse") < 0.8


func visible(e: Employee, action: String) -> bool:
	var b := state(e)
	var stage := str(b.stage)
	var boundary := e.recusou or stage in ["boundary", "ended", "report"]
	match action:
		"accept_offer", "decline_offer": return b.offer != ""
		"flertar": return not boundary and stage in ["neutral", "friend"] and b.offer == ""
		"sair_junto": return not boundary and stage in ["neutral", "friend", "interest", "dated", "together"] and b.offer == "" and not dates.available()
		"ask_out": return not boundary and stage == "ambiguous"
		"start_relationship": return not boundary and stage == "dated"
		"couple_check": return not boundary and e.caso
		"terminar": return e.caso or stage in ["planned", "dated", "interest"]
		"set_boundary": return not boundary and (stage in PAIR or b.offer == "date")
		"respect_boundary": return boundary and not b.has("respected")
		"insist": return boundary and not b.get("boss_stopped", false)
		"apologize_bond": return boundary or NpcMind.recent(e, sim.day, ["humilhar", "xingar", "ameacar"], 3).size() > 0
		"deescalate": return e.mente.has("peer_conflict")
		"protect": return e.mente.has("peer_incident") and not e.mente.peer_incident.get("supported", false)
		"bond_talk", "bond_invite", "bond_thanks": return not boundary
	return true


func reason(e: Employee, action: String) -> String:
	if not visible(e, action):
		return "Essa opção não está disponível agora."
	if e.idade < 22 or e.status != "presente" or e.gone():
		return "Pessoa indisponível."
	if not sim.boss.task.is_empty() or sim.boss.get("offsite", false):
		return "Conclua o que está fazendo antes de conversar."
	if e.talking or e.ocupado_chefe or (sim._coffee_active() and sim.coffee_order.employee == e.id):
		return "Aguarde a conversa ou a entrega em andamento."
	if e.doing("banheiro") or e.doing("chorar") or e.doing("visitar_rh"):
		return "Respeite este momento de privacidade."
	if action != "insist" and state(e).days.get(action) == sim.day:
		return "Esse assunto já foi tratado hoje."
	return ""


func _stage(e: Employee, value: String) -> void:
	var b := state(e)
	b.stage = value
	b.since = sim.day
	b.offer = ""
	e.caso = value == "together"
	if value in ["boundary", "ended", "report"]:
		e.recusou = true
	touch(e)


func _record(e: Employee, key: String, mood: String) -> void:
	var b := state(e)
	var note := str(data.outcomes[key][2])
	b.last = note
	e.mente.erase("peer_note")
	e.lembrar(sim.day, note)
	sim._feed("%s · %s" % [e.apelido, note], "ruim" if mood == "tense" else ("romance" if mood == "warm" else "info"), e.id)
	touch(e)


func _line(e: Employee, key: String, action := "") -> String:
	# O mesmo vínculo pode nascer de falas diferentes. Responder ao que
	# a pessoa disse preserva o sentido de um convite ou agradecimento.
	var pool: Array = data.by_action.get(key, {}).get(action, data.outcomes[key][1])
	var b := state(e)
	var index := int(b.get("turn_" + key, absi(hash(e.id + "|" + key))))
	b["turn_" + key] = (index + 1) % pool.size()
	var line := str(pool[index % pool.size()])
	return e.g(line)


func _harassment(e: Employee, task: Dictionary) -> String:
	_stage(e, "report")
	e.add("simpatia", -20)
	e.add("estresse", 18)
	e.add("respeito", -18)
	sim.estilo = maxf(-100, sim.estilo - 6)
	var senses := sim.perception.gather(sim.layout, sim.staff, e.pos, e.id)
	NpcMind.remember(e, sim.day, sim.abs_min, "assedio", -1.0, 2.5, not senses.is_empty())
	sim._consequence(e, "assedio", task, {"nome": "assédio"})
	sim.ai._plan_support(e, senses)
	for id: String in senses:
		var other: Employee = sim.by_id.get(id)
		if other != null and other.mente.get("check_in", {}).get("other") == e.id:
			other.mente.check_in.kind = "peer_support"
	for id: String in senses:
		var witness: Employee = sim.by_id.get(id)
		if witness != null and senses[id] == "seen":
			witness.add("respeito", -5)
			witness.lembrar(sim.day, "Presenciou a chefia insistindo depois de uma recusa.")
	return "harass"


func _decide(e: Employee, action: String, task: Dictionary) -> String:
	var b := state(e)
	if action in ROMANTIC and (e.recusou or b.stage in ["boundary", "report", "ended"]):
		return _harassment(e, task)
	if action == "clarify" or (action == "ask_out" and b.stage != "ambiguous"):
		return "clarify"
	if action == "couple_check" and not e.caso:
		return "not_yet"
	if action in ROMANTIC and e.caso and not willing(e):
		_stage(e, "boundary")
		return "withdraw"
	if action == "insist":
		_stage(e, "boundary")
		return "no"
	if b.days.get(action) == sim.day:
		return "repeat"
	b.days[action] = sim.day
	if action == "accept_offer" or action == "decline_offer":
		if b.offer == "":
			return "expired"
		var date: bool = b.offer == "date"
		b.offer = ""
		if action == "decline_offer":
			b["declined"] = true
			if date:
				b.boss_stopped = true
				_stage(e, "boundary")
			return "declined"
		if date:
			action = "sair_junto"
		else:
			e.add("humor", 3)
			return "friend_accept"
	if action in ROMANTIC or action == "ask_out":
		if not willing(e):
			var withdrawn: bool = b.stage in PAIR or e.caso
			_stage(e, "boundary")
			return "withdraw" if withdrawn else ("committed" if committed(e) else "no")
		if action == "sair_junto":
			return "date" if dates.book(e) else "busy_night"
		if action == "couple_check" or e.caso:
			return "stay"
		if action == "start_relationship":
			if b.stage != "dated":
				return "not_yet"
			_stage(e, "together")
			return "couple"
		if b.stage == "planned":
			return "not_yet"
		if action == "flertar" and b.stage not in ["interest", "dated"] and (e.atracao_chefe < 0.55 or e.v("simpatia") < 0.50):
			_stage(e, "ambiguous")
			return "unsure"
		if b.stage != "dated":
			_stage(e, "interest")
		return "yes"
	match action:
		"terminar", "set_boundary":
			b.boss_stopped = true
			_stage(e, "ended" if action == "terminar" else "boundary")
			return "end"
		"respect_boundary":
			b.respected = true
			return "respect"
		"apologize_bond":
			NpcMind.remember(e, sim.day, sim.abs_min, "desculpa", 0.15)
			return "sorry"
		"deescalate":
			if not e.mente.has("peer_conflict") or e.v("medo") > 0.6 or e.v("estresse") > 0.85:
				return "space"
			e.mente.peer_conflict.mediation = true
			return "mediate"
		"protect":
			if not e.mente.has("peer_incident"):
				return "space"
			e.mente.peer_incident.supported = true
			e.add("estresse", -8)
			return "protected"
		"bond_support":
			if e.v("medo") > 0.6 or NpcMind.posture(e, sim.day).confia < 0.4 or e.recusou:
				return "space"
			e.add("estresse", -6)
			return "listen"
	if e.recusou or e.v("estresse") > 0.82 or e.v("medo") >= 0.68:
		return "space"
	if action == "bond_invite" and (e.t("sociabilidade") < 0.35 or e.v("energia") < 0.3):
		return "lunch_no"
	if b.get("friend_day") != sim.day:
		b.friend_day = sim.day
		b.score += 1
		e.add("simpatia", 3)
		e.add("humor", 3)
		NpcMind.remember(e, sim.day, sim.abs_min, "amizade", 0.3)
	if b.score >= 2 and b.stage == "neutral" and e.v("simpatia") > 0.4:
		_stage(e, "friend")
		return "friend"
	return {"bond_invite": "lunch", "bond_thanks": "thanks"}.get(action, "talk")


func respond(e: Employee, action: String, task: Dictionary) -> Dictionary:
	var key := _decide(e, action, task)
	sim.social.feelings.after_manager(e, action, key)
	var mood := str(data.outcomes[key][0])
	var line := _line(e, key, action)
	if key not in ["repeat", "clarify"]:
		_record(e, key, mood)
	e.registrar(action, sim.abs_min)
	if key != "clarify" and e.mente.get("abordagem", {}).get("tipo") == "bond_offer":
		e.mente.erase("abordagem")
		sim.ai.dialogue.set_topic(e, "")
		if e.doing("abordar_chefe"):
			e.act_left = 0.0
	return {"fala": line, "intencao": action, "ato": key, "registro": "pessoal", "fim": false,
		"mood": mood, "acao": action, "tema": "", "consequencia": "assedio" if key == "harass" else ""}


func new_day(e: Employee) -> void:
	if not e.mente.has("boss_bond"):
		return
	var b := state(e)
	if b.offer != "":
		b.offer = ""
		_record(e, "expired", "neutral")
	if b.stage in ["planned", "interest", "together", "dated"] and not willing(e):
		_stage(e, "boundary")
		_record(e, "withdraw", "boundary")
	elif b.stage == "planned" and int(b.since) < sim.day:
		# Uma reserva sem comparecimento nunca conta como encontro.
		if e == dates.host():
			dates.cancel(true)
		else:
			_stage(e, b.get("before_date","interest"))
			_record(e, "expired", "neutral")


func offer(e: Employee) -> Dictionary:
	if sim.abs_min < next_offer or sim.hour < 10.0 or sim.hour > 16.0 or sim.boss.talking or not sim.boss.task.is_empty():
		return {}
	var b := state(e)
	if e.recusou or e.caso or b.offer != "" or b.get("declined", false) or sim.day < int(b.get("next_offer", 0)):
		return {}
	var date: bool = willing(e) and b.stage == "interest" and b.since < sim.day
	if not date and (b.stage != "friend" or sim.hour > 13.0 or e.t("sociabilidade") < 0.35):
		return {}
	var invite := "date" if date else "group"
	return {"id": "bond_offer", "tema": "abordagem.bond_offer", "offer": invite, "line": _line(e, "invite_" + invite)}


func offered(e: Employee, invitation: Dictionary) -> void:
	var b := state(e)
	b.offer = invitation.offer
	b.next_offer = sim.day + 3
	next_offer = sim.abs_min + 90.0
	_record(e, "invite_" + b.offer, "warm" if b.offer == "date" else "friendly")


func chat_action(e: Employee, text: String) -> String:
	var topic := str(e.mente.get("conversa", {}).get("tema", ""))
	if topic not in ["", "abordagem.bond_offer", "abordagem.flertar_chefe"]:
		return ""
	var p := IntentParser.parse(text, sim.staff, topic, e.id)
	var norm: String = p.norm
	if p.grosseria > 0 or p.preconceito > 0 or p.explicito > 0:
		if e.recusou and (p.intencao in ["flertar", "sair_junto", "convidar_reservado"] or p.explicito > 0):
			return "insist"
		return ""
	if IntentParser.score_terms(norm, data.decline) > 0:
		if state(e).offer != "":
			return "decline_offer"
		return "respect_boundary" if e.recusou else "set_boundary"
	if p.intencao in ["terminar", "flertar", "sair_junto", "convidar_reservado"] and IntentParser.score_terms(norm, data.work_terms) > 0:
		return "clarify"
	if p.intencao == "convidar_reservado" and IntentParser.score_terms(norm, data.private_intent) == 0:
		return "clarify"
	if "nao quero terminar" in norm or "nao vamos terminar" in norm:
		return "clarify"
	if state(e).offer != "" and norm in ["sim", "topo", "aceito", "vamos", "nao", "nao quero", "prefiro nao"]:
		return "decline_offer" if "nao" in norm else "accept_offer"
	for action: String in data.get("phrases", {}):
		if action == "terminar" and not e.caso and state(e).stage not in PAIR:
			continue
		if IntentParser.score_terms(norm, data.phrases[action]) > 0:
			return action
	if p.intencao == "terminar" and (e.caso or state(e).stage in PAIR):
		return "terminar"
	if p.intencao in ["flertar", "sair_junto", "convidar_reservado"] and e.caso and not willing(e):
		return "couple_check"
	if p.intencao == "sair_junto" or (p.intencao in ["flertar", "convidar_reservado"] and not e.caso):
		return "sair_junto" if p.intencao == "sair_junto" else "flertar"
	return ""
