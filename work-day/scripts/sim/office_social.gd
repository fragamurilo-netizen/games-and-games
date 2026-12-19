class_name OfficeSocial
extends RefCounted
## Conversas autônomas do mesmo OfficeSim. Um avanço por interação, não por par de NPC por frame.
## Tratamos só assunto público/compartilhado. Segredos não são inferidos nem revelados automaticamente.

const HISTORY_LIMIT := 12
const SAVE_VERSION := 1
const RETRY_MINUTES := 35.0
const SAVE_ROOT := "user://work_day_social_"
const DIALOGUE := "res://data/social_dialogue.json"

var records: Dictionary = {}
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


func setup(company: String, seed: int, persist: bool) -> void:
	_company = company
	_rng.seed = hash("social|%s|%d" % [company, seed])
	_persist = persist
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIALOGUE))
	_data = d if d is Dictionary else {}


func available(e: Employee, o: Employee, now: float) -> bool:
	if e == o or o.status != "presente" or o.moving or o.talking or o.ocupado_chefe:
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
	return trust * 0.004 + respect * 0.002


func begin(e: Employee, o: Employee, day: int, now: float, company_project: String, stress: float) -> String:
	var pair := _pair(e.id, o.id)
	if active.has(e.id) or now - float(_last_attempt.get(pair, -9999.0)) < RETRY_MINUTES:
		return ""
	_last_attempt[pair] = now
	var recent := _memory(e.id, o.id)
	var did_recall: bool = not recent.is_empty() and int(recent["day"]) < runtime_day(day) and recent["outcome"] == "ouvido" and recent["topic"] != ""
	var topic := ""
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
			e.act["nome"] = _data[kind].activity
		did_recall = false
		e.mente.erase("peer_plan")
		if kind == "support":
			e.mente.erase("check_in")
		elif kind == "review":
			e.mente["review_day"] = day
	elif did_recall:
		kind = "resume"
		topic = recent["topic"]
	elif not shared.is_empty() and (recent.is_empty() or recent.get("kind") != "common_interest"):
		kind = "common_interest"
		topic = _interest_label(e, shared[_rng.randi_range(0, shared.size() - 1)])
	elif company_project != "" and (stress > 0.35 or recent.get("kind", "") == "break"):
		kind = "project"
		topic = company_project
	else:
		topic = "a pausa no expediente"
	var row: Dictionary = o.relacoes.get(e.id, {})
	var receptive := o.v("estresse") < (0.66 + o.t("empatia") * 0.20) and float(row.get("confianca", 0.0)) > -45.0
	if kind == "review":
		receptive = receptive and o.v("energia") > 0.2 and float(o.rel(e.id).amizade) > -25.0
	elif kind == "support":
		receptive = float(row.get("confianca", 0.0)) > -25.0 and float(o.rel(e.id).amizade) > -25.0 and o.v("estresse") < 0.92
	var cue := "interesse" if receptive else "limite"
	active[e.id] = {"started": now, "turn": 0, "next_at": now + 2.2, "other": o.id,
		"kind": kind, "topic": topic, "recall": did_recall, "accepts": receptive, "cue": cue}
	if kind == "welcome":
		return str(e.mente.identity.welcome)
	return _line(kind, "open", o.apelido, topic)


func advance(e: Employee, o: Employee, day: int, now: float) -> Dictionary:
	var current: Dictionary = active.get(e.id, {})
	if current.is_empty() or current["other"] != o.id or now < float(current["next_at"]):
		return {}
	var k := str(current["kind"]) if current["accepts"] else "boundary"
	if current["turn"] == 0:
		current["turn"] = 1
		current["next_at"] = now + 2.1
		return {"speaker": o.id, "line": _line(k, "answer", e.apelido, current["topic"]), "closed": false}
	var response := {"speaker": e.id, "line": _line(k, "close", o.apelido, current["topic"]), "closed": true}
	_commit(e, o, current, day, now)
	active.erase(e.id)
	return response


func interrupted(eid: String) -> void:
	active.erase(eid)


func remember_player_chat(who: String, day: int, intent: String, reply: String, project: String) -> void:
	# Não escreve texto bruto digitado, só a intenção entendida e a resposta ficcional.
	if who == "" or intent == "":
		return
	var rows: Array = player_chats.get(who, [])
	rows.append({"day": runtime_day(day), "intent": intent, "reply": reply.substr(0, 420), "project": project})
	while rows.size() > HISTORY_LIMIT:
		rows.pop_front()
	player_chats[who] = rows


func player_chat_records(who: String) -> Array:
	return (player_chats.get(who, []) as Array).duplicate(true)


func runtime_day(local_day: int) -> int:
	return _offset + local_day


func _commit(e: Employee, o: Employee, s: Dictionary, day: int, now: float) -> void:
	var accepts := bool(s["accepts"])
	var kind := str(s["kind"])
	var state := "ouvido" if accepts else "limite_respeitado"
	var recipient: Employee = null
	if accepts:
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
	for who: Employee in [e, o]:
		var other := o if who == e else e
		var list: Array = records.get(who.id, [])
		var memo := {"other": other.id, "day": runtime_day(day), "kind": kind, "topic": s["topic"], "outcome": state}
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


func _line(kind: String, key: String, other: String, topic: String) -> String:
	var lines: Array = (_data.get(kind, {}) as Dictionary).get(key, [])
	if lines.is_empty():
		return ""
	return str(lines[_rng.randi_range(0, lines.size() - 1)]).replace("{nome}", other).replace("{assunto}", topic)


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
						"reply": str(row["reply"]).substr(0,420), "project": str(row.get("project","")).substr(0, 120)})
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
			var row := e.rel(other)
			for key: String in ["amizade","confianca","respeito_profissional"]:
				var incoming: Variant = d["ties"][id][other].get(key)
				if incoming is float or incoming is int:
					row[key] = clampf(float(incoming), -100.0, 100.0)


func save_company(staff: Array[Employee], day: int) -> bool:
	if not _persist:
		return false
	var social_ties := {}
	for e: Employee in staff:
		for memo: Dictionary in records.get(e.id, []):
			var oid := str(memo["other"])
			var row := e.rel(oid)
			if not social_ties.has(e.id):
				social_ties[e.id] = {}
			social_ties[e.id][oid] = {"amizade": row["amizade"], "confianca": row.get("confianca",0.0),
				"respeito_profissional": row.get("respeito_profissional",0.0)}
	var path := SAVE_ROOT + _company + ".json"
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify({"version": SAVE_VERSION, "company": _company, "sequence": runtime_day(day),
		"memories": records, "ties": social_ties, "player_chats": player_chats}))
	f.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(path + ".tmp"), ProjectSettings.globalize_path(path)) == OK
