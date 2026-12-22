class_name OfficeSocial
extends RefCounted
## Conversas autônomas do mesmo OfficeSim. Um avanço por interação, não por par de NPC por frame.
## Tratamos só assunto público/compartilhado. Segredos não são inferidos nem revelados automaticamente.

const HISTORY_LIMIT := 12
const SAVE_VERSION := 1
const RETRY_MINUTES := 35.0
const SAVE_ROOT := "user://work_day_social_"
const DIALOGUE := "res://data/social_dialogue.json"

const Awareness := preload("res://scripts/ai/office_awareness.gd")
var world: Awareness
const PersonalLife := preload("res://scripts/ai/personal_life.gd")
var life: PersonalLife
var rumors: Rumors
var feelings := preload("res://scripts/sim/feelings.gd").new()
var peers := preload("res://scripts/sim/peer_bonds.gd").new()
var records: Dictionary = {}
var _session_lines := {}
var player_chats: Dictionary = {} # pessoa -> memória pública sobre uma interação sua
var active: Dictionary = {}  # iniciador -> sessão transitória
var completed := 0
var recalled := 0
var _data: Dictionary
var _company: String
var _offset := 0
var _rng := RandomNumberGenerator.new()
var _last_attempt: Dictionary = {}
var _persist := false
var _heard := {}
var _serial := 0


func setup(company: String, seed: int, persist: bool) -> void:
	_company = company
	_rng.seed = hash("social|%s|%d" % [company, seed])
	_persist = persist
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIALOGUE))
	_data = d if d is Dictionary else {}


func available(e: Employee, o: Employee, now: float) -> bool:
	if e == o or o.status != "presente" or o.moving or o.talking or o.ocupado_chefe or o.mente.has("waiting_for"):
		return false
	if e.relacoes.get(o.id, {}).get("blocked", false) or o.relacoes.get(e.id, {}).get("blocked", false):
		return false
	if o.mente.has("abordagem") or o.act.get("onde") == "fora" or o.slot.get("tag") in ["banheiro", "rh", "pia"]:
		return false
	if o.act.get("id") in ["chorar", "banheiro", "visitar_rh", "abordar_chefe"] or str(o.act.get("id", "")).begins_with("favor_"):
		return false
	return now - float(_last_attempt.get(_pair(e.id, o.id), -9999.0)) >= RETRY_MINUTES


func recent_help(who: String, other: String, day: int) -> String:
	# Só quem recebeu o apoio pode contar que o recebeu, inclusive após recarregar.
	var list: Array = records.get(who, [])
	var earliest := runtime_day(day) - 3
	for i in range(list.size() - 1, -1, -1):
		var row: Dictionary = list[i]
		if int(row.day) < earliest:
			break
		if row.other == other and row.get("received", false):
			return row.kind
	return ""


func weighted_partner(e: Employee, o: Employee, _now: float) -> float:
	var row: Dictionary = e.relacoes.get(o.id, {})
	var trust := float(row.get("confianca", 0.0))
	var respect := float(row.get("respeito_profissional", 0.0))
	var feeling := feelings.read(e, o)
	if feeling.blocked or feeling.sympathy <= feelings.rules.hate:
		return -2.0
	var personal := life.peer_weight(e, o) if life != null else 0.0
	if rumors != null:
		personal += rumors.urge(e, o)
	return personal + float(feeling.sympathy) + float(feeling.interest) * e.t("romantismo") + trust * 0.0015 + respect * 0.002


func begin(e: Employee, o: Employee, day: int, now: float, company_project: String, stress: float) -> String:
	var pair := _pair(e.id, o.id)
	if e == o or e.gone() or o.gone() or e.relacoes.get(o.id, {}).get("blocked", false) or o.relacoes.get(e.id, {}).get("blocked", false):
		return ""
	if active.has(e.id) or now - float(_last_attempt.get(pair, -9999.0)) < RETRY_MINUTES:
		return ""
	_last_attempt[pair] = now
	var recent := _memory(e.id, o.id)
	var did_recall: bool = not recent.is_empty() and int(recent["day"]) < runtime_day(day) and recent["outcome"] == "ouvido" and recent["topic"] != "" and recent.get("kind") != "resume"
	var topic := ""
	var interest := ""
	var kind := "break"
	var shared: Array[String] = []
	for tag: String in e.vida.get("gostos", []):
		if tag in o.vida.get("gostos", []):
			shared.append(tag)
	var plan: Dictionary = e.mente.get("peer_plan", {})
	if plan.get("other") == o.id and now <= float(plan.get("until", -1.0)):
		kind = plan.kind
		if e.doing("conversar"):
			# A ficha exibe a ação específica sem alterar a receita global de conversa.
			e.act = e.act.duplicate()
			e.act["nome"] = peers.data[kind].activity if peers.data.has(kind) else _data[kind].activity
		did_recall = false
		e.mente.erase("peer_plan")
		if kind in ["support", "peer_support"]:
			e.mente.erase("check_in")
		elif kind == "review":
			e.mente["review_day"] = day
	elif did_recall:
		kind = "resume"
		topic = recent["topic"]
	elif not shared.is_empty() and (recent.is_empty() or recent.get("kind") != "common_interest"):
		kind = "common_interest"
		interest = shared[_rng.randi_range(0, shared.size() - 1)]
		topic = _interest_label(e, interest)
	elif company_project != "" and (stress > 0.35 or recent.get("kind", "") == "break"):
		kind = "project"
		topic = company_project
	else:
		topic = _data["break"].topic
	var row: Dictionary = o.relacoes.get(e.id, {})
	var receptive: bool = feelings.read(o, e).sympathy > float(feelings.rules.hate) and o.v("estresse") < (0.66 + o.t("empatia") * 0.20) and float(row.get("confianca", 0.0)) > -45.0
	if kind == "review":
		receptive = receptive and o.v("energia") > 0.2 and float(o.rel(e.id).amizade) > -25.0
	elif kind == "support":
		receptive = float(row.get("confianca", 0.0)) > -25.0 and float(o.rel(e.id).amizade) > -25.0 and o.v("estresse") < 0.92
	var cue := "interesse" if receptive else "limite"
	active[e.id] = {"started": now, "turn": 0, "next_at": now + 2.2, "other": o.id,
		"kind": kind, "topic": topic, "recall": did_recall, "accepts": receptive, "cue": cue}
	if peers.data.has(kind):
		active[e.id].mood = peers.data[kind].mood
		if kind in ["peer_friend", "peer_support"]:
			return _scene(active[e.id], e, o, interest, recent)
		return peers.line(kind, "open", e, o)
	if rumors != null and receptive and kind in ["break", "project", "common_interest", "resume"]:
		var gossip := rumors.exchange(e, o)
		if not gossip.is_empty():
			active[e.id].merge({"personal": gossip, "topic": "", "recall": false, "mood": gossip.mood}, true)
			return gossip.open
	if world != null and kind in ["break", "project", "common_interest", "resume"]:
		var report := world.share(e, o)
		if not report.is_empty():
			active[e.id].merge(report)
			active[e.id].kind = "world"
			active[e.id].topic = ""
			active[e.id].recall = false
			return report.opener
	if life != null and receptive and kind in ["break", "common_interest"]:
		var personal := life.peer_exchange(e, o)
		if not personal.is_empty():
			active[e.id].personal = personal
			active[e.id].topic = ""
			return personal.open
	return _scene(active[e.id], e, o, interest, recent)


func advance(e: Employee, o: Employee, day: int, now: float) -> Dictionary:
	var current: Dictionary = active.get(e.id, {})
	if current.is_empty() or current["other"] != o.id or now < float(current["next_at"]):
		return {}
	if peers.data.has(current.kind):
		return _peer_turn(e, o, current, day, now)
	var exchange: Dictionary = current.get("personal", current.get("dialogue", {}))
	if current["turn"] == 0:
		current["turn"] = 1
		current["next_at"] = now + 2.1
		var answer: String = world.answer(o, current) if current.kind == "world" else exchange.answer
		if exchange.has("boato"):
			rumors.landed(e, o, exchange)
		return {"speaker": o.id, "line": answer, "closed": false}
	var line: String = world.conclude(e, o, current) if current.kind == "world" else exchange.close
	var response := {"speaker": e.id, "line": line, "closed": true}
	_commit(e, o, current, day, now)
	active.erase(e.id)
	return response


func _peer_turn(e: Employee, o: Employee, turn: Dictionary, day: int, now: float) -> Dictionary:
	var kind: String = turn.kind
	if turn.turn == 0:
		turn.turn = 1
		turn.next_at = now + 2.1
		turn.reply = peers.response(e, o, kind)
		turn.accepts = turn.reply == kind
		turn.mood = peers.data[turn.reply].mood
		if turn.has("dialogue"):
			if not turn.accepts:
				var boundary := _choose(_data.boundary.scenes)
				turn.dialogue = {"answer":boundary[0], "close":boundary[1]}
			return {"speaker":o.id, "line":turn.dialogue.answer, "closed":false}
		return {"speaker": o.id, "line": peers.line(turn.reply, "answer", o, e), "closed": false}
	var outcome: String = turn.reply
	if kind in peers.ROMANCE and outcome == kind and peers.response(e, o, kind) != kind:
		outcome = "withdrawn"
	elif peers.home.data.actions.has(kind) and outcome == kind and peers.response(e, o, kind) != kind:
		outcome = "declined"
	peers.commit(e, o, kind, outcome)
	if life != null and (outcome in ["peer_support", "peer_friend", "peer_repair"] or peers.home.data.actions.has(outcome)):
		life.connected(e, o)
	feelings.after_pair(e, o, outcome, runtime_day(day))
	for who: Employee in [e, o]:
		var other := o if who == e else e
		var rows: Array = records.get(who.id, [])
		var note := {"day":runtime_day(day), "other":other.id, "kind":kind, "topic":"", "outcome":outcome}
		if outcome in ["peer_support", "peer_care"] and who == o:
			note.kind = "support"
			note.received = true
		rows.append(note)
		while rows.size() > HISTORY_LIMIT:
			rows.pop_front()
		records[who.id] = rows
	completed += 1
	active.erase(e.id)
	var close: String = turn.dialogue.close if turn.has("dialogue") else peers.line(outcome, "close", e, o)
	return {"speaker":e.id, "line":close, "closed":true}


func interrupted(eid: String) -> void:
	active.erase(eid)


func remember_player_chat(who: String, day: int, intent: String, reply: String, project: String, player := "", clock := "", effect := "") -> void:
	# Não escreve texto bruto digitado, só a intenção entendida e a resposta ficcional.
	if who == "" or intent == "":
		return
	var rows: Array = player_chats.get(who, [])
	var lines: Array = _session_lines.get(who, [])
	while lines.size() < rows.size():
		lines.append("")
	lines.append(player.left(220))
	rows.append({"day": runtime_day(day), "intent": intent, "reply": reply.left(420), "project": project, "clock": clock, "effect": effect.left(130)})
	while rows.size() > HISTORY_LIMIT:
		rows.pop_front()
		lines.pop_front()
	_session_lines[who] = lines
	player_chats[who] = rows


func player_chat_records(who: String) -> Array:
	var rows: Array = player_chats.get(who, []).duplicate(true)
	var typed: Array = _session_lines.get(who, [])
	for i in mini(rows.size(), typed.size()):
		if not typed[i].is_empty():
			rows[i].player = typed[i]
	return rows


func runtime_day(local_day: int) -> int:
	return _offset + local_day


func _commit(e: Employee, o: Employee, s: Dictionary, day: int, now: float) -> void:
	var accepts := bool(s["accepts"])
	var kind := str(s["kind"])
	var state := "ouvido" if accepts else "limite_respeitado"
	var recipient: Employee = null
	if accepts:
		if life != null and kind != "world":
			life.connected(e, o)
		e.add_rel(o.id, "amizade", 2.0 if kind == "common_interest" else 1.1)
		o.add_rel(e.id, "amizade", 1.3)
		_change(e, o, "confianca", 1.2 if s["recall"] else 0.5)
		_change(o, e, "confianca", 0.8)
		if kind == "project":
			_change(e, o, "respeito_profissional", 2.1)
			_change(o, e, "respeito_profissional", 0.9)
		if kind in ["support", "review", "welcome"]:
			recipient = o if kind == "support" else e
			var helper := e if recipient == o else o
			var def: Dictionary = _data[kind]
			for metric: String in def.effects:
				recipient.add(metric, float(def.effects[metric]))
			recipient.lembrar(day, str(def.memory).replace("{nome}", helper.apelido))
			_change(recipient, helper, "confianca" if kind == "support" else "respeito_profissional", 3.0)
			if kind == "review":
				recipient.mente["reviewed_at"] = now
			elif kind == "welcome":
				recipient.mente.personal_day.erase("welcome_until")
				helper.mente["guide_day"] = day
		e.add("humor", 0.8)
		o.add("social", -1.1)
	else:
		# Uma recusa respeitada aumenta confiança sem fabricar afinidade.
		_change(o, e, "confianca", 0.7)
		_change(o, e, "respeito_profissional", 0.3)
		o.add("estresse", -0.3)
	feelings.after_pair(e, o, kind if accepts else "declined", runtime_day(day))
	for who: Employee in [e, o]:
		var other := o if who == e else e
		var list: Array = records.get(who.id, [])
		var memo := {"other": other.id, "day": runtime_day(day), "kind": kind, "topic": s["topic"], "outcome": state}
		if s.has("echo") and accepts:
			memo.echo = s.echo
		if who == recipient:
			memo["received"] = true
		list.append(memo)
		while list.size() > HISTORY_LIMIT:
			list.pop_front()
		records[who.id] = list
	completed += 1
	if bool(s["recall"]):
		recalled += 1


static func _pair(a: String, b: String) -> String:
	return a + "|" + b if a < b else b + "|" + a


func _memory(id: String, other: String) -> Dictionary:
	var list: Array = records.get(id, [])
	for i in range(list.size() - 1, -1, -1):
		if list[i]["other"] == other:
			return list[i]
	return {}


static func _interest_label(e: Employee, tag: String) -> String:
	for g: Dictionary in e.gostos():
		if g.get("id", "") == tag:
			return str(g.get("nome", tag)).to_lower()
	return tag.replace("_", " ")


# O texto é escolhido por cena, nunca em três sorteios independentes. Uma
# mesma pergunta sai da rotação do andar até que as alternativas circulem.
func _scene(turn: Dictionary, e: Employee, o: Employee, interest: String, recent: Dictionary) -> String:
	var kind: String = turn.kind
	var d: Dictionary = _data["support" if kind == "peer_support" else kind]
	var style: String = e.mente.get("identity", {}).get("style", "")
	var choices: Array = d.get("scenes", []).duplicate()
	var company: Array = d.get("companies", {}).get(_company, [])
	var voice: Array = d.get("voices", {}).get(style, [])
	var taste: Array = d.get("interests", {}).get(interest, [])
	var echo: Array = d.get("echo", {}).get(recent.get("echo", ""), [])
	var lines: Array
	if kind == "welcome":
		var guide: Array = d.guides.get(style, d.guides.study)
		lines = [e.mente.identity.welcome, guide[0], guide[1]]
	else:
		choices.append_array(company)
		choices.append_array(taste)
		for extra: Array in [voice, echo]:
			if not extra.is_empty():
				choices.append(extra)
		if kind == "resume" and not echo.is_empty():
			lines = echo
		else:
			lines = _choose(choices, taste + [voice], company)
		if lines.size() > 3:
			turn.echo = lines[3]
	var pair: Array = lines.slice(1, 3) if (turn.accepts or peers.data.has(kind)) else _choose(_data.boundary.scenes)
	turn.dialogue = {"answer":o.g(str(pair[0]).format({"nome":e.apelido,"assunto":turn.topic})),
		"close":e.g(str(pair[1]).format({"nome":o.apelido,"assunto":turn.topic}))}
	return e.g(str(lines[0]).format({"nome":o.apelido,"assunto":turn.topic}))


func _choose(choices: Array, preferred: Array = [], local: Array = []) -> Array:
	var best: Array
	var high := -INF
	for line: Array in choices:
		# Toda opção inédita vem antes das repetidas, sem favorecer
		# sempre o mesmo hobby ou vício de linguagem entre dois colegas.
		var score := float(_serial - int(_heard.get(line[0], -1)))
		if not _heard.has(line[0]):
			score += _rng.randf()
			if line in preferred:
				score += 0.55
			elif line in local:
				score += 0.45
		if score > high:
			high = score
			best = line
	_serial += 1
	_heard[best[0]] = _serial
	return best


# Mesmo consumo de RNG da simulação que DB.line (uma palavra por balão).
func bark(e: Employee, key: String, draw: int) -> String:
	var options: Array = DB.lines.get(key, []).duplicate()
	options.append_array(DB.lines.get(key + "." + _company, []))
	var style: String = e.mente.get("identity", {}).get("style", "")
	if key == "chegada" and e.v("energia") < 0.65:
		style = "sleepy"
	elif key == "saida" and e.hora_extra:
		style = "late"
	var personal: Array = DB.lines.get(key + "." + style, [])
	options.append_array(personal)
	if options.is_empty():
		return ""
	var pick := ""
	var longest := -1
	for i in options.size():
		var text: String = options[(draw + i) % options.size()]
		var age := _serial - int(_heard.get(text, -10000))
		if age > longest or (text in personal and age > options.size()):
			longest = age
			pick = text
			if text in personal and age > options.size():
				break
	_serial += 1
	_heard[pick] = _serial
	return e.g(pick)


static func _change(e: Employee, o: Employee, metric: String, amount: float) -> void:
	var row := e.rel(o.id)
	row[metric] = clampf(float(row.get(metric, 0.0)) + amount, -100.0, 100.0)


func load_company(staff: Array[Employee]) -> void:
	if not _persist:
		return
	var path := SAVE_ROOT + _company + ".json"
	if not FileAccess.file_exists(path):
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not d is Dictionary or d.get("version", 0) != SAVE_VERSION or d.get("company", "") != _company:
		return
	var identities: Dictionary = {}
	for e: Employee in staff:
		identities[e.id] = e
	_offset = maxi(0, int(d.get("sequence", 0)))
	var chat: Variant = d.get("player_chats", {})
	if chat is Dictionary:
		for id: String in chat:
			if not identities.has(id) or not chat[id] is Array:
				continue
			var rows: Array = []
			for row: Variant in chat[id]:
				if row is Dictionary and row.get("intent") is String and row.get("reply") is String and row.get("project","") is String:
					rows.append({"day": int(row.get("day",0)), "intent": str(row["intent"]).substr(0, 40),
						"reply": str(row["reply"]).substr(0,420), "project": str(row.get("project","")).substr(0, 120),
						"clock": str(row.get("clock","")).left(5), "effect": str(row.get("effect","")).left(130)})
			player_chats[id] = rows.slice(maxi(0, rows.size() - HISTORY_LIMIT))
	for id: String in (d.get("memories", {}) as Dictionary):
		if not identities.has(id):
			continue
		var rows: Array = []
		for it: Variant in (d["memories"][id] as Array):
			if it is Dictionary and identities.has(it.get("other","")) and it.has("topic") and it.has("kind") and it.has("outcome") and it.has("day"):
				rows.append(it)
		records[id] = rows.slice(maxi(0, rows.size() - HISTORY_LIMIT))
	for id: String in (d.get("ties", {}) as Dictionary):
		if not identities.has(id):
			continue
		var e: Employee = identities[id]
		for other: String in d["ties"][id]:
			if not identities.has(other):
				continue
			var source: Variant = d["ties"][id][other]
			if source is Dictionary:
				feelings.restore_tie(e.rel(other), source)
	var people: Variant = d.get("people", {})
	if people is Dictionary:
		for id: String in people:
			if identities.has(id) and people[id] is Dictionary:
				feelings.restore_person(identities[id], people[id], identities)
				Awareness.restore(identities[id], people[id].get("world_seen"), _offset)
				if people[id].get("personal") is Dictionary:
					identities[id].mente.personal_saved = people[id].personal
		for e: Employee in staff:
			if e.mente.has("peer_partner"):
				var partner: Employee = identities.get(e.mente.peer_partner)
				if partner == null or partner.mente.get("peer_partner") != e.id:
					e.mente.erase("peer_partner")
					if partner != null:
						e.rel(partner.id).erase("stage")


func save_company(staff: Array[Employee], day: int) -> bool:
	if not _persist:
		return false
	var social_ties := {}
	var people := {}
	for e: Employee in staff:
		var saved := feelings.save_person(e, day)
		if e.mente.has("world_seen"):
			saved.world_seen = e.mente.world_seen
		if e.mente.has("personal"):
			saved.personal = e.mente.personal
		elif e.mente.has("personal_saved"):
			saved.personal = e.mente.personal_saved
		if not saved.is_empty():
			people[e.id] = saved
		# O limite das últimas 12 conversas não apaga a história de outros pares.
		var known := {}
		for memo: Dictionary in records.get(e.id, []):
			known[memo.other] = true
		for evening: Dictionary in e.mente.get("personal", {}).get("diary", []):
			if evening.mode == "meet":
				known[evening.peer] = true
		for id: String in e.relacoes:
			var tie: Dictionary = e.relacoes[id]
			if not known.has(id) and not tie.has("impressions") and not tie.has("boundary") and not tie.has("stage"):
				continue
			if not social_ties.has(e.id):
				social_ties[e.id] = {}
			social_ties[e.id][id] = feelings.save_tie(tie, day)
	var path := SAVE_ROOT + _company + ".json"
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify({"version": SAVE_VERSION, "company": _company, "sequence": runtime_day(day),
		"memories": records, "ties": social_ties, "people": people, "player_chats": player_chats}))
	f.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(path + ".tmp"), ProjectSettings.globalize_path(path)) == OK
