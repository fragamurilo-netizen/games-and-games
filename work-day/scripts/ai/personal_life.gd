extends RefCounted
## Planos de longo prazo. A escolha de uma atividade não prova que ela aconteceu.
## O turno é transitório. A vida pessoal viaja com a pessoa no arquivo social.
const Bonds := preload("res://scripts/sim/workplace_bonds.gd")
const MODES := ["rest", "home", "pursue", "meet", "hobby", "outside"]
var data: Dictionary = DB._read("ia/vida_autonoma.json", {})
var _office: WeakRef
var sim: OfficeSim:
	get:
		return _office.get_ref()


func setup(s: OfficeSim) -> void:
	_office = weakref(s)


func _date() -> int:
	return sim.social.runtime_day(sim.day)


func _seed(e: Employee, salt: String) -> int:
	return absi(hash("%s/%s/%s/%s" % [sim.company.id, e.id, e.nome, salt]))


func _pick(e: Employee, salt: String, options: Array) -> Variant:
	return options[_seed(e, salt) % options.size()]


func _hobby(e: Employee, cycle: int) -> String:
	var options := []
	for key: String in e.vida.get("gostos", []):
		if data.hobbies.has(key):
			options.append(key)
	return "default" if options.is_empty() else str(options[(_seed(e, "hobby") + (cycle >> 1)) % options.size()])


func _goal(e: Employee, p: Dictionary) -> void:
	var cycle := int(p.cycle)
	p.hobby = _hobby(e, cycle)
	p.private_goal = cycle % 2 == 1
	var activity: Array
	if p.private_goal:
		var detail: Array = data.hobbies[p.hobby]
		activity = [detail[0], detail[2]]
	elif cycle == 0 and e.mente.identity.authored and data.career.get(sim.company.id, {}).has(e.id):
		activity = data.career[sim.company.id][e.id]
	else:
		var style: String = e.mente.identity.style
		if cycle >= 4:
			var styles: Array = data.styles.keys()
			style = styles[(styles.find(style) + (cycle >> 1) - 1) % styles.size()]
		activity = data.styles.get(style, data.styles.study)
	p.goal = activity[0]
	p.action = activity[1]
	p.total = (3 if p.private_goal else 4) + _seed(e, "length/%d" % cycle) % 3
	p.steps = clampi(int(p.steps), 0, p.total)


func _restore(e: Employee) -> Dictionary:
	var saved: Dictionary = e.mente.get("personal_saved", {})
	e.mente.erase("personal_saved")
	if saved.get("owner") != e.nome:
		saved = {}
	var p := {"owner":e.nome, "cycle":maxi(0, int(saved.get("cycle", 0))),
		"steps":int(saved.get("steps", 0)), "fatigue":clampf(float(saved.get("fatigue", 0.16)), 0.0, 1.0),
		"distance":clampf(float(saved.get("distance", 0.15 + (_seed(e, "distance") % 50) / 100.0)), 0.0, 1.0),
		"delay":clampi(int(saved.get("delay", 0)), 0, 12), "diary":[], "shared":{},
		"last_family":clampi(int(saved.get("last_family", -1)), -1, _date() - 1),
		"last_friend":clampi(int(saved.get("last_friend", -1)), -1, _date() - 1),
		"friend":_pick(e, "friend", data.friends), "relative":_pick(e, "relative", data.relatives)}
	preload("res://scripts/ai/chat_context.gd").restore(sim, e, saved.get("appointment"))
	if saved.get("chat_notes") is Array:
		p.chat_notes = []
		for note: Variant in saved.chat_notes:
			if note is Dictionary and IntentParser.chat_data().history.has(note.get("kind")) and note.get("peer") is String and p.chat_notes.size() < 6:
				p.chat_notes.append({"day":int(note.get("day", 0)), "kind":note.kind, "peer":note.peer.left(72)})
	var dinner: Variant = saved.get("dinner")
	if dinner is Dictionary and dinner.get("state") in ["pending", "accepted", "complete", "declined", "expired"] and dinner.get("dish") is String:
		p.dinner = {"day":clampi(int(dinner.get("day", 0)), 0, _date() - 1),
			"state":"expired" if dinner.state in ["pending", "accepted"] else dinner.state,
			"visits":maxi(0, int(dinner.get("visits", 0))), "tone":str(dinner.get("tone", "")),
			"choice":clampi(int(dinner.get("choice", -1)), -1, 2), "dish":dinner.dish.left(80)}
	if saved.get("diary") is Array:
		for row: Variant in saved.diary:
			if row is Dictionary and data.modes.has(row.get("mode")) and row.get("line") is String and int(row.get("day", -1)) < _date() and p.diary.size() < 4:
				p.diary.append({"day":int(row.day), "mode":row.mode, "line":row.line.left(320), "peer":str(row.get("peer", ""))})
	if saved.get("shared") is Dictionary:
		for item: String in ["family", "friend", "goal", "night"]:
			if saved.shared.get(item) is String:
				p.shared[item] = saved.shared[item].left(320)
	_goal(e, p)
	e.mente.personal = p
	return p


func _eligible(e: Employee) -> bool:
	return not e.gone() and e.status != "hospital" and not e.mente.has("casualty")


func begin(e: Employee) -> void:
	if not _eligible(e):
		return
	var day := _date()
	if e.mente.get("life_shift", {}).get("day") == day:
		return
	var p: Dictionary = e.mente.get("personal", {})
	if p.get("owner") != e.nome:
		p = _restore(e)
	if p.steps >= p.total:
		p.cycle += 1
		p.steps = 0
		p.shared.erase("goal")
		_goal(e, p)
	# Não reaplica efeitos após a volta do hospital nem na segunda chegada do dia.
	if not p.diary.is_empty() and int(p.diary[0].day) == day - 1:
		var changes: Dictionary = data.morning.get(p.diary[0].mode, data.morning.home)
		for key: String in changes:
			e.add(key, float(changes[key]))
	var start := 9.5 + float(_seed(e, "hour") % 320) / 60.0
	if p.action == "almocar":
		start = 11.5 + float(_seed(e, "lunch") % 80) / 60.0
	var contact := ""
	if p.distance >= 0.64 or day - p.last_family >= 5:
		contact = "family"
	elif day - p.last_friend >= 5 and e.t("sociabilidade") > 0.45:
		contact = "friend"
	e.mente.life_shift = {"day":day, "start":start, "done":false, "asked":false,
		"approved":false, "minutes":0.0, "weight":0.0, "need":0.0, "pause":"", "partner":"",
		"contact":contact, "sent":false, "typing":0.0, "ping":0.0}
	_prepare(e)
	Bonds.touch(e)


func _prepare(e: Employee) -> void:
	var p: Dictionary = e.mente.personal
	var shift: Dictionary = e.mente.life_shift
	if shift.contact != "":
		shift.ping = sim.formula(data.settings.phone_weight, e.vars({"saudade":p.distance}))
	shift.weight = sim.formula(data.settings.goal_weight, e.vars({"apoio":float(shift.approved),
		"pendencia":minf(1.0, float(p.delay) * 0.25)}))


func bonus(e: Employee, action: String) -> float:
	if not e.mente.has("life_shift") or e.mente.has("abordagem") or e.mente.has("peer_plan") or sim.abs_min < float(e.mente.get("world_action", {}).get("until", -1.0)):
		return 0.0
	var shift: Dictionary = e.mente.life_shift
	if shift.day != _date() or shift.get("shock", false) or e.v("bexiga") > 0.78 or e.v("fome") > 0.84:
		return 0.0
	if action == shift.pause:
		return shift.need
	if action == "enrolar" and not shift.sent and sim.hour >= 11.7 and sim.hour <= 14.0:
		return shift.ping
	if shift.done or action != e.mente.personal.action or sim.hour < shift.start or sim.hour > minf(e.saida_h, shift.start + 1.5):
		return 0.0
	if action == "almocar" and (sim.hour < 11.5 or sim.hour > 14.5):
		return 0.0
	return shift.weight


func _step(e: Employee) -> void:
	var p: Dictionary = e.mente.personal
	p.steps = mini(p.total, p.steps + 1)
	p.delay = 0
	if p.steps == p.total:
		e.add("satisfacao", 3.0)
		e.add("motivacao", 4.0)
	Bonds.touch(e)


func _worked(e: Employee) -> void:
	var shift: Dictionary = e.mente.life_shift
	var p: Dictionary = e.mente.personal
	shift.done = true
	if p.private_goal:
		# A pausa melhora a disposição, a atividade pessoal só acontece depois do turno.
		p.fatigue = maxf(0.0, p.fatigue - 0.10)
	else:
		_step(e)
	if shift.approved:
		e.add("motivacao", 1.5)
		NpcMind.remember(e, sim.day, sim.abs_min, "goal_supported", 0.24)
	Bonds.touch(e)
	if e.talking or e.ocupado_chefe or e.fala != "" or e.doing("conversar") or sim.boss.task.get("acao") == "improv":
		return
	var line := str(_pick(e, str(shift.day), data.activity[p.action]))
	if not p.private_goal and p.action in ["trabalhar", "imprimir", "reuniao_rapida"]:
		line = _phrase(e, "finish" if p.steps >= p.total else "work")
	sim._say(e, e.g(line))


func tick(e: Employee, minutes: float) -> void:
	if not e.mente.has("life_shift") or e.moving or e.phase != "fazendo" or e.ocupado_chefe or e.talking:
		return
	var shift: Dictionary = e.mente.life_shift
	if shift.day != _date() or shift.get("shock", false):
		return
	var p: Dictionary = e.mente.personal
	var action: String = e.act.get("id", "")
	if action == "trabalhar":
		p.fatigue = minf(1.0, p.fatigue + minutes * (0.00095 + e.v("estresse") * 0.00065))
		if p.fatigue > 0.62 and shift.pause == "" and not shift.get("rested", false):
			shift.pause = "agua" if e.vida.get("transporte") in ["ape", "bike"] else "descansar"
			shift.need = float(p.fatigue) * 1.4
	elif action in ["agua", "descansar", "cafe", "almocar"]:
		p.fatigue = maxf(0.0, p.fatigue - minutes * 0.006)
		if shift.pause == action:
			shift.pause = ""
			shift.rested = true
	elif action == "enrolar" and shift.contact != "" and not shift.sent:
		shift.typing += minutes
		if shift.typing >= data.settings.phone_min:
			_contact(e)
	# O bloco de projeto ocupa o horário que a pessoa reservou. O trabalho
	# normal da manhã não conclui todas as metas de mesa ao mesmo tempo.
	if action == "trabalhar" and sim.hour < shift.start:
		return
	if not shift.done and action == p.action and data.settings.minutes.has(action):
		shift.minutes += minutes
		if shift.minutes >= data.settings.minutes[action]:
			_worked(e)


func _contact(e: Employee) -> void:
	var shift: Dictionary = e.mente.life_shift
	var p: Dictionary = e.mente.personal
	shift.sent = true
	p["last_" + shift.contact] = _date()
	if shift.contact == "family":
		p.distance = maxf(0.0, p.distance - 0.18)
	else:
		e.add("social", -4.0)
	e.add("estresse", -1.0)
	if e.fala.is_empty() and sim.boss.task.get("acao") != "improv":
		sim._say(e, _phrase(e, "sent"))
	Bonds.touch(e)


func connected(a: Employee, b: Employee) -> void:
	# Chamado uma vez ao concluir uma troca voluntária entre colegas.
	for e: Employee in [a, b]:
		if not e.mente.has("life_shift") or not _eligible(e):
			continue
		var shift: Dictionary = e.mente.life_shift
		if not shift.done and not shift.get("shock", false) and shift.day == _date() and e.mente.personal.action == "conversar":
			shift.partner = b.id if e == a else a.id
			_worked(e)


func _affinity(e: Employee, other: Employee) -> float:
	if e == other or not _eligible(other):
		return 0.0
	var value := 1.0
	for who: Employee in [e, other]:
		var peer: Employee = other if who == e else e
		var relation: Dictionary = who.relacoes.get(peer.id, {})
		if relation.get("blocked", false) or relation.get("boundary", false) or who.mente.get("peer_conflict", {}).get("other") == peer.id:
			return 0.0
		value = minf(value, float(relation.get("amizade", 0.0)) / 100.0)
	return value if value >= 0.15 else 0.0


func _friend(e: Employee, candidates: Dictionary = {}) -> Employee:
	var best: Employee
	var high := 0.0
	for o: Employee in sim.staff:
		if not candidates.is_empty() and candidates.get(o.id, {}).get("mode") != "meet":
			continue
		var score := _affinity(e, o)
		if score > high:
			high = score
			best = o
	return best


func _unsafe(e: Employee, age: int) -> bool:
	if age == 0 and e.mente.get("life_shift", {}).get("shock", false):
		return true
	var event: Dictionary = sim.ai.world._find(e, "incident", "", age)
	return not event.is_empty() and (event.activity != "prank" or event.sense == "self")


func _decide(e: Employee) -> String:
	if _unsafe(e, 0):
		return "support"
	if e == sim.bonds.dates.host() and sim.bonds.dates.available():
		return "commitment"
	if e.hora_extra:
		return "extra"
	if e == sim.ai.dinner.host() and sim.ai.dinner.available():
		return "hosting"
	var p: Dictionary = e.mente.personal
	var other := _friend(e)
	var affinity := _affinity(e, other) if other != null else 0.0
	var children := int(e.vida.get("filhos", 0))
	var has_partner: bool = e.vida.get("estado_civil", "") in ["casado", "namorando", "noivo", "uniao"]
	var vars := e.vars({"fadiga":maxf(p.fatigue, 1.0 - e.v("energia")), "saudade":p.distance,
		"extra":float(e.hora_extra), "filhos":minf(2.0, children), "companhia":float(has_partner),
		"pendencia":minf(1.0, p.delay * 0.24 + (0.38 if p.private_goal else 0.0)), "afinidade":affinity})
	var result := "rest"
	var high := -INF
	for mode: String in MODES:
		if mode == "meet" and affinity <= 0.0:
			continue
		var score := sim.formula(data.settings[mode], vars)
		score += (_seed(e, "%d/%s" % [_date(), mode]) % 24) * 0.01
		if not p.diary.is_empty() and p.diary[0].mode == mode:
			score -= 0.21
		if score > high:
			high = score
			result = mode
	if result == "pursue" and p.private_goal:
		result = "hobby"
	if result == "home":
		var options := ["relative"]
		if has_partner:
			options.append("couple")
		if children > 0:
			options.append_array(["child", "child"])
		if e.vida.get("pet", {}).get("nome", "") != "":
			options.append("pet")
		result = _pick(e, "home/%d" % _date(), options)
	return result


func _evening(e: Employee, mode: String, peer: Employee) -> void:
	var p: Dictionary = e.mente.personal
	var shift: Dictionary = e.mente.life_shift
	if mode == "hobby" and p.private_goal:
		_step(e)
	elif p.private_goal or not shift.done:
		p.delay = mini(12, p.delay + 1)
	if mode in ["child", "couple", "relative", "pet"]:
		p.last_family = _date()
		p.distance = 0.0
	else:
		p.distance = minf(1.0, p.distance + 0.14 + float(e.vida.get("filhos", 0)) * 0.02)
	if mode == "outside":
		p.last_friend = _date()
	var commute := 0.05 if e.vida.get("transporte") in ["onibus", "metro"] else 0.0
	var recovery := 0.65 if mode == "rest" else (0.1 if mode in ["extra", "support"] else 0.35)
	p.fatigue = clampf(p.fatigue - recovery + commute, 0.0, 1.0)
	var line: String = data.hobbies[p.hobby][1] if mode == "hobby" else _pick(e, "night/%d" % _date(), data.night[mode])
	if peer != null:
		# Os dois precisam lembrar a mesma atividade e o mesmo dia.
		var first := e if e.id < peer.id else peer
		line = shift.get("together", {}).get("night", "") if mode == "couple" else ""
		if line.is_empty():
			line = _pick(first, "together/%d" % _date(), data.night.meet)
		e.add_rel(peer.id, "amizade", 2.0)
	var row := {"day":_date(), "mode":mode, "line":e.g(line.format(_fields(e, peer))),
		"peer":peer.id if peer != null else ""}
	p.diary.push_front(row)
	if p.diary.size() > 4:
		p.diary.pop_back()
	if mode not in ["support", "extra", "hosting"] and not _unsafe(e, 0) and _trusted(NpcMind.posture(e, sim.day)):
		if p.steps == p.total and (not p.private_goal or p.shared.has("goal")):
			shift.message = _phrase(e, "message")
		elif shift.approved and shift.done and not p.private_goal:
			shift.message = _phrase(e, "thanks")


func finish_day() -> void:
	# Cada pessoa escolhe separadamente. Só duas escolhas compatíveis geram um encontro.
	var plans := {}
	for e: Employee in sim.staff:
		if not _eligible(e) or e.mente.get("life_shift", {}).get("day") != _date():
			continue
		var p: Dictionary = e.mente.personal
		if not p.diary.is_empty() and int(p.diary[0].day) >= _date():
			continue
		plans[e.id] = {"mode":_decide(e)}
	sim.social.peers.home.resolve(plans)
	for id: String in plans:
		var plan: Dictionary = plans[id]
		if plan.mode != "meet":
			continue
		var other := _friend(sim.by_id[id], plans)
		if other == null:
			plan.mode = "outside"
			continue
		plan.mode = "paired"
		plan.peer = other
		plans[other.id] = {"mode":"paired", "peer":sim.by_id[id]}
	for id: String in plans:
		var plan: Dictionary = plans[id]
		_evening(sim.by_id[id], "meet" if plan.mode == "paired" else plan.mode, plan.get("peer"))


func message(e: Employee) -> String:
	var shift: Dictionary = e.mente.get("life_shift", {})
	return shift.get("message", "") if _eligible(e) and shift.get("day") == _date() else ""


func _fields(e: Employee, peer: Employee = null) -> Dictionary:
	var p: Dictionary = e.mente.personal
	return {"goal":p.goal, "steps":int(p.steps), "total":int(p.total), "step":data.steps[p.action],
		"relative":p.relative, "friend":p.friend, "peer":peer.apelido if peer != null else "",
		"pet":e.vida.get("pet", {}).get("nome", "")}


func _phrase(e: Employee, key: String, peer: Employee = null) -> String:
	var lines: Array = data.dialogue[key]
	var index := _seed(e, str(_date()) + key) % lines.size()
	if e.mente.life_shift.get("last") == key:
		index = (int(e.mente.life_shift.index) + 1) % lines.size()
	e.mente.life_shift.last = key
	e.mente.life_shift.index = index
	return e.g(str(lines[index]).format(_fields(e, peer)))


func _trusted(post: Dictionary) -> bool:
	return post.confia >= 0.42 and post.medo < 0.65 and post.raiva < 0.55


func respond(e: Employee, text: String, post: Dictionary, m: Dictionary, question: String) -> Dictionary:
	if not e.mente.has("life_shift") or not _eligible(e):
		return {}
	var key := ""
	for name: String in data.ask:
		if text in data.ask[name]:
			key = name
			break
	if key == "help":
		if m.topic != "personal":
			return {}
		key = "next"
	if key.is_empty() or (key in ["yes", "no"] and question != "life_grant"):
		return {}
	var p: Dictionary = e.mente.personal
	var shift: Dictionary = e.mente.life_shift
	var reply := ""
	var peer: Employee
	m.topic = "personal"
	m.personal = key
	if _unsafe(e, 0) or _unsafe(e, 1):
		key = "unsafe"
	elif not _trusted(post) and (key in ["night", "friend", "family"] or p.private_goal):
		key = "quiet"
	else:
		match key:
			"goal":
				if p.private_goal:
					p.shared.goal = p.goal
					key = "personal"
				elif p.steps == 0:
					key = "start"
				if p.steps >= p.total:
					key = "finish"
			"next":
				if shift.done or shift.asked or sim.hour >= e.saida_h:
					key = "done" if shift.done else ("booked" if shift.approved else "later")
				else:
					m.question = "life_grant"
			"yes", "no":
				shift.asked = true
				shift.approved = key == "yes"
				if shift.approved:
					shift.start = sim.hour
					_prepare(e)
			"night":
				if p.diary.is_empty() or int(p.diary[0].day) != _date() - 1:
					key = "new"
				else:
					reply = p.diary[0].line
			"family":
				key = "kids" if int(e.vida.get("filhos", 0)) > 0 else "home"
			"friend":
				peer = _friend(e)
				if peer != null:
					key = "peer"
			"need":
				if shift.sent and _trusted(post):
					key = "sent_" + shift.contact
				elif p.fatigue > 0.62 or e.v("energia") < 0.32:
					key = "fatigue"
				elif p.distance >= 0.65 and _trusted(post):
					key = "distance"
				else:
					key = "social" if e.v("social") > 0.65 else "focus"
	if reply.is_empty():
		reply = _phrase(e, key, peer)
	if key in ["kids", "home", "peer", "friend", "night"]:
		p.shared[m.personal] = reply
	if key in ["sent_family", "sent_friend"]:
		p.shared[shift.contact] = reply
	Bonds.touch(e)
	return {"id":"personal_" + key, "line":reply}


func suggestions(e: Employee, m: Dictionary) -> Array:
	if not e.mente.has("personal") or not _eligible(e):
		return []
	if m.day == sim.day and m.topic == "personal":
		if m.question == "life_grant":
			return data.suggest.grant
		if m.get("personal") == "goal":
			return data.suggest.goal
		if m.get("personal") == "night":
			return data.suggest.night
	return data.suggest.welcome if e.mente.personal.diary.is_empty() else data.suggest.morning


func peer_weight(e: Employee, o: Employee) -> float:
	if not e.mente.has("personal") or e.mente.life_shift.get("recalled", false):
		return 0.0
	var diary: Array = e.mente.personal.diary
	if diary.is_empty() or diary[0].peer != o.id or int(diary[0].day) != _date() - 1:
		return 0.0
	var affinity := _affinity(e, o)
	if affinity <= 0.0:
		return 0.0
	return sim.formula(data.settings.friend_weight, e.vars({"afinidade":affinity}))


func peer_exchange(e: Employee, o: Employee) -> Dictionary:
	if not e.mente.has("life_shift") or not o.mente.has("life_shift") or _unsafe(e, 0) or _unsafe(o, 0):
		return {}
	if e.mente.life_shift.get("discussed") == o.id:
		return {}
	var key := ""
	if peer_weight(e, o) > 0.0 and peer_weight(o, e) > 0.0:
		key = "meet"
		e.mente.life_shift.recalled = true
		o.mente.life_shift.recalled = true
	elif not e.mente.life_shift.done and e.mente.personal.action == "conversar" and not e.mente.personal.private_goal:
		key = "goal"
	if key == "":
		return {}
	e.mente.life_shift.discussed = o.id
	var lines: Dictionary = data.exchanges[key]
	var result := {}
	for part: String in ["open", "answer", "close"]:
		var who := o if part == "answer" else e
		var phrase: String = _pick(who, "%s/%s" % [part, _date()], lines[part])
		result[part] = who.g(phrase.format(_fields(e, o)))
	return result
