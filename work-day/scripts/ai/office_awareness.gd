extends RefCounted
## Uma memória por testemunha. Nunca lê o feed, e-mails ou texto digitado.
## Uma conversa concluída pode transmitir um fato público uma única vez.
const LIMIT := 10
const RETAIN_DAYS := 3
const COMPUTER := ["pc_sent", "pc_issue", "pc_done"]
const DIRECT := ["elogiar_publico", "promover", "humilhar", "xingar"]
var data: Dictionary = DB._read("ia/acontecimentos.json", {})
var _office: WeakRef
var sim: OfficeSim:
	get:
		return _office.get_ref()
var exchanges := 0
var _shared := {}
var _shared_day := 0


func setup(s: OfficeSim) -> void:
	_office = weakref(s)
	s.staff_left.connect(_left)


func _left(id: String) -> void:
	var e: Employee = sim.by_id.get(id)
	if e != null and not e.mente.has("casualty") and e.moving and e.doing("ir_embora"):
		notice("departure", e)


func _date() -> int:
	return sim.social.runtime_day(sim.day)


static func _safe(value: Variant) -> String:
	return str(value).strip_edges().replace("{", "").replace("}", "").replace("#", "").replace("[", "").replace("]", "").replace("\n", " ").left(84)


func _present(e: Employee) -> bool:
	if e.status != "presente" or e.gone() or e.mente.has("casualty") or e.doing("visitar_rh") or e.doing("banheiro"):
		return false
	var room := sim.layout.room_at(e.pos)
	return room != "" and not OfficePerception._private_room(sim.layout, room)


func _remember(e: Employee, row: Dictionary) -> void:
	var rows: Array = e.mente.get("world_seen", [])
	for old: Dictionary in rows:
		if old.key == row.key:
			return
	if row.kind in COMPUTER:
		# Mantém a sequência no diário do autor e troca o estado atual do documento.
		for old: Dictionary in rows:
			if old.kind in COMPUTER and old.get("project_id", old.subject) == row.project_id and old.source == row.source:
				if old.kind == row.kind and old.day == row.day:
					return
				if old.kind == "pc_issue" and row.kind == "pc_sent":
					row.public = false
					row.summary = str(data.facts.pc_again).format({"topic": row.subject})
				rows.erase(old)
				break
	rows.push_front(row)
	if rows.size() > LIMIT:
		rows.pop_back()
	e.mente.world_seen = rows
	_react(e, row)
	if row.sense != "heard" and row.kind not in DIRECT:
		e.lembrar(sim.day, str(data.peer.memory).format({"via":row.via, "fact":row.summary}) if row.sense == "via" else row.summary)


func _react(e: Employee, row: Dictionary) -> void:
	# Uma tendência transitória para a próxima decisão. Nunca interrompe uma atividade em curso.
	if row.sense in ["heard", "via"]:
		return
	var style: String = e.mente.get("identity", {}).get("style", "")
	var next := ""
	if row.kind == "incident":
		if e.mente.has("life_shift") and (row.activity != "prank" or row.sense == "self"):
			e.mente.life_shift.shock = true
		var force := 0.8 if row.activity == "prank" else (2.8 if row.outcome in ["critical", "fatal"] else 1.9)
		NpcMind.remember(e, sim.day, sim.abs_min, "incident", -0.9, force, row.sense == "self", row.source)
		next = "descansar" if e.t("sociabilidade") < 0.5 else "agua"
	elif row.reaction == "annoyed" or row.kind in ["xingar", "humilhar"]:
		next = "agua" if style in ["respect", "pace", "study"] or e.v("estresse") > 0.5 else "trabalhar"
	elif row.reaction == "laugh" or row.kind in ["project_done", "promover", "elogiar_publico"]:
		next = "conversar" if style in ["influence", "listen", "credit"] or e.t("sociabilidade") > 0.58 else "trabalhar"
	elif row.kind in ["pc_issue", "project_late", "cliente_novo"]:
		next = "trabalhar"
	elif row.kind == "cafe_acabou" and e.mente.get("identity", {}).get("activity") == "cafe":
		next = "agua"
	if next != "":
		e.mente.world_action = {"id":next, "until":sim.abs_min + float(data.settings.reaction_min), "day":sim.day, "event":row.kind}


func bonus(e: Employee, action: String) -> float:
	var plan: Dictionary = e.mente.get("world_action", {})
	if plan.get("id") != action or plan.day != sim.day or sim.abs_min > float(plan.until):
		return 0.0
	if e.v("bexiga") > 0.75 or e.v("fome") > 0.8 or e.mente.has("peer_plan"):
		return 0.0
	return sim.formula(data.settings.weight, {"perfil":e.t("disciplina" if action == "trabalhar" else "sociabilidade")})


func recall(e: Employee) -> Dictionary:
	## Versão pública para os PCs. Nenhuma correção individual ou nome ouvido de longe.
	for row: Dictionary in e.mente.get("world_seen", []):
		if _date() - int(row.day) <= RETAIN_DAYS and row.public:
			return {"kind": row.kind, "source": row.source, "summary": row.summary, "day": row.day}
	return {}


func notice(kind: String, source: Employee, info := {}) -> void:
	if not data.has("facts") or not data.facts.has(kind):
		return
	if kind == "incident":
		_incident(source, info)
		return
	if kind in COMPUTER and source != null and not source.gone() and not _present(source):
		# O aviso aparece quando a pessoa volta ao posto, sem guardar a instrução privada.
		var pending: Dictionary = source.mente.get("world_inbox", {})
		var project_key := _safe(info.get("project_id", info.get("project", "")))
		pending[project_key] = {"kind":kind, "project":_safe(info.get("project", "")), "project_id":project_key}
		source.mente.world_inbox = pending
		return
	var day := _date()
	var source_id := source.id if source != null else ""
	var subject := _safe(info.get("project", info.get("topic", "")))
	var project_id := _safe(info.get("project_id", subject))
	var identifier := "%s|%s|%s|%d|%d" % [kind, source_id, project_id, day, int(sim.hour * 60)]
	var name := _safe(source.apelido) if source != null else ""
	var senses: Dictionary = info.get("senses", {})
	var people: Array = info.get("people", [])
	var direct := kind in DIRECT or kind == "departure"
	if kind == "departure" and source != null:
		senses = sim.perception.gather(sim.layout, sim.staff, source.pos, source.id)
	for e: Employee in sim.staff:
		if not _present(e):
			continue
		var sense := "office" if kind in ["project_done", "project_late"] or data.choices.has(kind) else "present"
		var reaction := str(info.get("reactions", {}).get(e.id, ""))
		if kind == "boss_joke":
			if e.id not in people:
				continue
			if reaction not in ["laugh", "neutral", "annoyed"]:
				reaction = "neutral"
		elif kind in COMPUTER:
			if e != source and e.id != info.get("target"):
				continue
			sense = "author" if e == source else "recipient"
		elif direct:
			sense = "self" if e == source else str(senses.get(e.id, ""))
			if sense == "" or (kind == "departure" and sense != "seen"):
				continue
		elif kind == "decision" and e.id not in people:
			continue
		elif kind in ["project_done", "project_late"] and not e.doing("trabalhar") and not e.doing("reuniao_rapida"):
			continue
		var known := sense != "heard"
		var field := kind
		if direct and sense in ["self", "heard"]:
			field += "_" + sense
		var summary := str(data.facts[field]).format({"name": name if known else "", "topic": subject, "choice": _safe(info.get("choice", ""))})
		var activity := str(info.get("kind", "")) if kind == "boss_joke" else ""
		if data.activities.has(activity):
			summary = str(data.activities[activity].summary).format({"topic": subject})
		var public: bool = known and kind not in ["pc_issue", "humilhar", "xingar", "decision", "departure"]
		if kind == "boss_joke" and info.get("target", "") != "":
			public = false
		var row := {"key": identifier if known else "%s|%d|%d" % [kind, day, int(sim.hour * 60)],
			"day": day, "time": sim.clock_text(), "kind": kind, "sense": sense, "public": public,
			"summary": summary, "subject": subject, "project_id":project_id, "source": source_id if known else "", "via": "", "reaction": reaction, "activity": activity, "highlight": info.get("target") == e.id}
		_remember(e, row)


func _incident(victim: Employee, info: Dictionary) -> void:
	if victim == null:
		return
	var action := str(info.get("kind", ""))
	var outcome := str(info.get("outcome", ""))
	var facts: Dictionary = data.incidents.get(action, {})
	if not facts.has(outcome):
		return
	var witnesses: Array = info.get("people", [])
	var id := "%s|%s|%s|%d|%d" % [action, victim.id, outcome, _date(), int(sim.abs_min)]
	for e: Employee in sim.staff:
		var direct := e == victim
		if (not direct and e.id not in witnesses) or not _present(e):
			continue
		var field := "self_" + outcome if direct else outcome
		if not facts.has(field):
			continue
		var fact := e.g(str(facts[field]).format({"name":_safe(victim.apelido)}))
		_remember(e, {"day": _date(), "time": sim.clock_text(), "key": id, "kind":"incident",
			"source":victim.id, "sense":"self" if direct else "seen", "public":false, "via":"",
			"subject":"", "summary":fact, "activity":action, "outcome":outcome, "reaction":""})


func _incident_view(e: Employee, row: Dictionary) -> String:
	if row.sense == "self":
		return _line(e, "incident_self")
	if row.outcome == "fatal":
		return _line(e, "incident_loss")
	if row.activity == "prank":
		return _line(e, "incident_prank")
	if e.rel(row.source).amizade >= 25 or e.mente.get("peer_partner") == row.source:
		return _line(e, "incident_friend")
	return e.g(data.incident_style[e.mente.get("identity", {}).get("style", "cautious")])


func read_notices(e: Employee) -> void:
	if not e.doing("trabalhar") or e.moving or e.phase != "fazendo" or not _present(e):
		return
	var inbox: Dictionary = e.mente.world_inbox
	e.mente.erase("world_inbox")
	for item: Dictionary in inbox.values():
		notice(item.kind, e, item)


func decision(ev: Dictionary, pick: Dictionary) -> void:
	var id := str(ev.get("id", ""))
	if data.get("choices", {}).has(id):
		for prefix: String in data.choices[id]:
			if str(pick.get("texto", "")).begins_with(prefix):
				notice(id, null, {"topic": data.choices[id][prefix]})
				return
	elif id.begins_with("wdx_") and not ev.get("roles", {}).is_empty():
		var participants := []
		for e: Employee in ev.roles.values():
			participants.append(e.id)
		notice("decision", null, {"people":participants, "topic":ev.titulo, "choice":pick.texto})


func _line(e: Employee, key: String, fields := {}, collection := "lines") -> String:
	var options: Array = data[collection][key]
	var cursor: Dictionary = e.mente.get("world_lines", {})
	var next := int(cursor.get(key, absi(hash(e.id + "|" + key))))
	cursor[key] = (next + 1) % options.size()
	e.mente.world_lines = cursor
	return e.g(str(options[next % options.size()]).format(fields))


func _role(e: Employee, row: Dictionary) -> String:
	var job := IntentParser.normalize(e.cargo)
	for role: String in data.roles:
		for term: String in data.roles[role].terms:
			if term in job:
				return e.g(data.incident_role[role]) if row.kind in ["humilhar", "xingar"] else data.roles[role].text
	return e.g(data.incident_role.other) if row.kind in ["humilhar", "xingar"] else data.roles.other.text


func _opinion(e: Employee, row: Dictionary, listening := false) -> String:
	if row.kind == "incident":
		return _incident_view(e, row)
	if row.sense == "via":
		if row.kind in COMPUTER:
			return _line(e, "via_pc")
		if row.kind == "boss_joke":
			return _line(e, "via_light")
		return _line(e, "via_view")
	if row.sense == "heard":
		return _line(e, "unknown")
	if not listening:
		if row.reaction != "":
			var activity: Dictionary = data.activities.get(row.get("activity", ""), {})
			if row.reaction == "annoyed" and row.get("highlight", false):
				return _line(e, "targeted")
			if activity.has(row.reaction):
				return e.g(activity[row.reaction])
			return _line(e, row.reaction)
		if row.kind in COMPUTER and row.sense == "author":
			return _line(e, row.kind)
	var tense: bool = row.kind in ["humilhar", "xingar", "project_late", "departure", "pc_issue", "fiscalizacao", "queda_internet", "cafe_acabou"] or row.reaction == "annoyed"
	if row.kind in ["humilhar", "xingar"] and row.source != "" and row.source != e.id and float(e.rel(row.source).amizade) > 28:
		return _line(e, "friend")
	var style: String = e.mente.get("identity", {}).get("style", "cautious")
	if row.kind in ["humilhar", "xingar"]:
		return _line(e, "personal") if row.sense == "self" else e.g(data.witness[style])
	if row.kind == "departure":
		return _line(e, "dismissal")
	if e.v("estresse") > 0.68 or (sim._pressure() > 0.8 and e.t("disciplina") >= 0.5):
		return _line(e, "pressure")
	return e.g(data.styles[style][1 if tense else 0])


func _find(e: Employee, category := "", key := "", age := -1, skip := "") -> Dictionary:
	var after := skip == ""
	for row: Dictionary in e.mente.get("world_seen", []):
		if not after:
			after = skip == row.key
			continue
		var ago := _date() - int(row.day)
		if ago < 0 or ago > RETAIN_DAYS or (age >= 0 and age != ago):
			continue
		if key != "" and key != row.key:
			continue
		if category == "" or category == row.kind:
			return row
		if (category == "project" and row.kind in ["project_done", "project_late"]) or (category == "reprimand" and row.kind in ["humilhar", "xingar"]) or (category == "pc" and row.kind in COMPUTER):
			return row
	return {}


func share(e: Employee, o: Employee) -> Dictionary:
	# Uma conversa de corredor só carrega um relato direto e público. Sem corrente de rumores.
	if not e.mente.has("world_seen") or sim.boss.task.get("acao") == "improv":
		return {}
	if e.mente.get("shared_day") == _date() or not _present(e) or not _present(o):
		return {}
	if float(e.rel(o.id).amizade) < -15.0 or e.t("sociabilidade") < 0.28:
		return {}
	if _shared_day != _date():
		_shared.clear()
		_shared_day = _date()
	for row: Dictionary in e.mente.world_seen:
		if _shared.get(row.key, 0) >= maxi(2, ceili(sim.staff.size() / 7.0)):
			continue
		if not row.public or (row.source == e.id and row.kind in DIRECT) or row.sense in ["via", "heard"] or row.get("told", false) or _date() - int(row.day) > 1:
			continue
		if o.id == row.source or (row.kind in COMPUTER and row.sense != "author"):
			continue
		var same := not _find(o, "", row.key).is_empty()
		return {"fact": row, "shared": same, "opener": _line(e, "open", {"fact":row.summary}, "peer")}
	return {}


func answer(e: Employee, turn: Dictionary) -> String:
	if not turn.accepts:
		return _line(e, "decline", {}, "peer")
	var row := _find(e, "", turn.fact.key)
	var opinion := _opinion(e, turn.fact, true) if row.is_empty() else _opinion(e, row)
	return _line(e, "agreement" if turn.shared else "answer", {"opinion":opinion}, "peer")


func conclude(e: Employee, o: Employee, turn: Dictionary) -> String:
	if not turn.accepts:
		return _line(e, "end", {}, "peer")
	exchanges += 1
	_shared[turn.fact.key] = _shared.get(turn.fact.key, 0) + 1
	turn.fact.told = true
	e.mente.shared_day = _date()
	if not turn.shared and _find(o, "", turn.fact.key).is_empty():
		var copy: Dictionary = turn.fact.duplicate()
		copy.sense = "via"
		copy.via = _safe(e.apelido)
		copy.reaction = ""
		copy.time = ""
		copy.public = false
		_remember(o, copy)
	return _line(e, "close", {}, "peer")


func _turn(e: Employee, m: Dictionary, row: Dictionary, stage: String, line: String) -> Dictionary:
	m.topic = "world"
	m.world = row.get("key", "")
	m.last = "world_" + stage
	m.question = "world_" + stage
	return {"id":m.last, "line":line}


func _story(e: Employee, m: Dictionary, row: Dictionary, repeat := false) -> Dictionary:
	var fact := str(row.summary)
	if row.sense == "via":
		fact = _line(e, "indirect", {"via":row.via, "fact":fact})
	elif repeat:
		fact = _line(e, "retold", {"fact":fact})
	return _turn(e, m, row, "fact", fact)


func _permission(e: Employee, m: Dictionary, row: Dictionary, kind: String, yes: bool) -> Dictionary:
	if row.has("answered") or e.mente.get("world_help") == _date():
		return _turn(e, m, row, "end", _line(e, "repeat"))
	row.answered = yes
	if not yes:
		return _turn(e, m, row, "end", _line(e, "declined"))
	e.mente.world_help = _date()
	if kind == "pause":
		m.pause_until = sim.abs_min + 35.0
	else:
		e.mente.world_focus = sim.abs_min + float(data.settings.focus_min)
	e.add("estresse", -2.0)
	e.lembrar(sim.day, data.agreements[kind])
	return _turn(e, m, row, "end", _line(e, kind + "_yes"))


func respond(e: Employee, text: String, post: Dictionary, m: Dictionary, question: String) -> Dictionary:
	var active: bool = m.topic == "world" and m.get("world", "") != ""
	var row := _find(e, "", m.world) if active else {}
	var ask: Dictionary = data.ask
	if text in ask.safe:
		var incident := _find(e, "incident", "", 0)
		if not incident.is_empty():
			return _turn(e, m, incident, "end", _line(e, "incident_safe"))
	if text in ask.day and (question == "" or question.begins_with("world_")):
		var today := _find(e, "", "", 0)
		if not today.is_empty():
			return _story(e, m, today, active and today.key == row.get("key"))
	if active and not row.is_empty():
		if row.kind == "incident" and (text in ask.view or text in ask.role or text in ask.personal):
			var reaction := _line(e, "incident_work") if text in ask.role else _incident_view(e, row)
			return _turn(e, m, row, "end", reaction)
		if text in ask.personal and e.mente.has("identity"):
			return _turn(e, m, row, "view", str(e.mente.identity.voice))
		if question in ["world_work", "world_pause"] and (text in ask.yes or text in ask.no):
			return _permission(e, m, row, question.trim_prefix("world_"), text in ask.yes)
		if text in ask.origin:
			return _turn(e, m, row, "origin", _line(e, row.sense, {"via":row.via}))
		if text in ask.when:
			if row.sense == "via":
				return _turn(e, m, row, "when", _line(e, "via_date"))
			var days := _date() - int(row.day)
			var when := _line(e, "today" if days == 0 else ("yesterday" if days == 1 else "older"), {"days": days})
			return _turn(e, m, row, "when", _line(e, "date", {"when":when, "time":row.time}))
		if text in ask.view and not (question == "world_view" and text in ["por que", "e por que", "e depois"]):
			if post.confia < 0.28 or post.medo > 0.72:
				return _turn(e, m, row, "end", _line(e, "private"))
			return _turn(e, m, row, "view", _opinion(e, row))
		if text in ask.role or (question == "world_view" and text in ask.view):
			var statement := _role(e, row)
			if row.has("answered") or row.sense in ["heard", "via"] or e.mente.get("world_help") == _date() or post.confia < 0.32:
				return _turn(e, m, row, "end", statement)
			var need := "pause" if e.v("estresse") > 0.58 or row.kind in ["xingar", "humilhar"] or row.reaction == "annoyed" else "work"
			return _turn(e, m, row, need, statement + " " + _line(e, need))
		if text in ask.resume:
			return _story(e, m, row, true)
		if text in ask.more:
			var older := _find(e, "", "", -1, row.key)
			if older.is_empty():
				return _turn(e, m, row, "end", _line(e, "empty"))
			return _story(e, m, older)
	elif active and (text in ask.resume or text in ask.origin or text in ask.view):
		return _turn(e, m, {}, "end", _line(e, "faded"))
	var category := ""
	if text not in ask.news:
		var padded := " " + text + " "
		for group: String in data.topics:
			for term: String in data.topics[group]:
				if (" " + term + " ") in padded:
					category = group
					break
			if category != "":
				break
		if category == "" or not _asking(text):
			return {}
	var age := 1 if "ontem" in text else (0 if "hoje" in text else -1)
	var found := _find(e, category, "", age)
	if category in ["incident", "boss_joke"]:
		var incident := _find(e, "incident", "", age)
		if not incident.is_empty() and (category == "incident" or (incident.activity == "prank" and found.is_empty())):
			found = incident
	if found.is_empty():
		return _turn(e, m, {}, "end", _line(e, "missing"))
	if "achou" in text or "gostou" in text or "se sentiu" in text:
		var view := _line(e, "private") if found.kind != "incident" and (post.medo > 0.72 or post.confia < 0.28) else _opinion(e, found)
		return _turn(e, m, found, "view", view)
	return _story(e, m, found, active and row.get("key", "") == found.key)


func _asking(text: String) -> bool:
	for start: String in data.starts:
		if text.begins_with(start):
			return true
	return false


func suggestions(e: Employee, m: Dictionary) -> Array:
	if m.day == sim.day and m.topic == "world" and m.get("world", "") != "":
		return data.suggest.get(m.question, [])
	var latest := _find(e)
	if latest.is_empty() or (m.day == sim.day and m.question != ""):
		return []
	return data.suggest.today if latest.day == _date() else data.suggest.recent


static func restore(e: Employee, rows: Variant, previous_day: int) -> void:
	if not rows is Array:
		return
	var history := []
	for item: Variant in rows:
		if not item is Dictionary or not item.get("day") is float and not item.get("day") is int:
			continue
		var day := int(item.day)
		if day > previous_day or previous_day - day >= RETAIN_DAYS:
			continue
		if item.get("sense") not in ["seen", "heard", "self", "present", "via", "recipient", "author", "office"]:
			continue
		if item.get("kind") == "incident" and item.get("outcome") not in ["miss", "hurt", "critical", "fatal", "humiliated"]:
			continue
		if item.get("reaction") not in ["", "neutral", "laugh", "annoyed"]:
			continue
		var valid := true
		for field: String in ["time", "kind", "key", "source", "subject", "summary", "via"]:
			if not item.get(field) is String or str(item[field]).length() > 300:
				valid = false
		if not valid or not item.get("public") is bool or not item.get("activity", "") is String:
			continue
		item.day = day
		history.append(item)
		if history.size() == LIMIT:
			break
	if not history.is_empty():
		e.mente.world_seen = history
