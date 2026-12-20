extends RefCounted
## Convite entre colegas. A pessoa pode mudar de ideia até a visita e mantém
## seus limites nas escolhas do jantar. Nenhuma ação altera estado romântico.
const Bonds := preload("res://scripts/sim/workplace_bonds.gd")
const OPEN := ["pending", "accepted"]
var data: Dictionary = DB._read("ia/jantares.json", {})
var invitation := {}
var _office: WeakRef
var sim: OfficeSim:
	get:
		return _office.get_ref()
var _check_at := 0.0
var _opens := 0.0
var _today := 0


func setup(s: OfficeSim) -> void:
	_office = weakref(s)


func _date() -> int:
	return sim.social.runtime_day(sim.day)


func host() -> Employee:
	return sim.by_id.get(invitation.get("host", ""))


func choices() -> Array:
	return invitation.get("choices", []).duplicate()


func _safe() -> bool:
	return not sim.response.serving() and sim.response.suspended_until < sim.day and not sim.boss.get("detained", false) and sim.boss.get("legal_day") != sim.day


func _willing(e: Employee, existing := false) -> bool:
	if e == null or e.idade < 22 or e.gone() or e.status == "hospital" or e.mente.has("casualty") or not e.mente.has("personal"):
		return false
	if e.mente.get("life_shift", {}).get("shock", false):
		return false
	if e.recusou or e.assedio > 0 or e.processo or e.queixas > 0 or e.sai_cedo or e.hora_extra:
		return false
	var bond: Dictionary = e.mente.get("boss_bond", {})
	if bond.get("stage", "neutral") not in ["neutral", "friend"] or bond.get("offer", "") != "":
		return false
	if not sim.ai.world._find(e, "incident").is_empty():
		return false
	var post := NpcMind.posture(e, sim.day)
	# Um pequeno contratempo não desfaz a combinação. Medo e limites sempre prevalecem.
	var minimum := 0.36 if existing else 0.45
	return post.confia >= minimum and post.medo < 0.48 and post.raiva < 0.4 and e.v("simpatia") >= 0.45 and e.v("estresse") < 0.77


func available() -> bool:
	if invitation.get("state") not in OPEN:
		return false
	if invitation.day == sim.day and _safe() and _willing(host(), true):
		return true
	_close("expired")
	return false


func _remember(e: Employee) -> void:
	var p: Dictionary = e.mente.personal
	p.dinner = {"day":_date(), "state":invitation.state, "dish":invitation.dish, "choice":invitation.choice,
		"tone":invitation.tone, "visits":int(p.get("dinner", {}).get("visits", 0)) + int(invitation.state == "complete")}
	Bonds.touch(e)


func _close(state: String) -> void:
	var e := host()
	invitation.state = state
	if e == null or not e.mente.has("personal"):
		return
	if invitation.day != sim.day:
		Bonds.touch(e)
		return
	_remember(e)
	var rows: Array = e.mente.personal.diary
	if not rows.is_empty() and rows[0].day == _date() and rows[0].mode == "hosting":
		rows[0].line = data.solo if state != "complete" else _visit_note(e)


func _recall(e: Employee) -> String:
	var record: Dictionary = e.mente.personal.dinner
	# O diário guarda a fala da visita. Mesmo que a meta ou o pet mudem
	# no dia seguinte, a lembrança é a mesma, inclusive após recarregar.
	for row: Dictionary in e.mente.personal.diary:
		if row.day == record.day and row.mode == "hosting":
			return row.line
	return _visit_note(e)


func _visit_note(e: Employee) -> String:
	var record: Dictionary = e.mente.personal.dinner
	var index := 3 if record.tone == "boundary" else int(record.choice)
	if e == host() and invitation.state == "complete" and index in [0,1]:
		return invitation.notes[index]
	return str(data.recall[index]).format(record)


func accept() -> bool:
	if not available() or invitation.state != "pending":
		return false
	invitation.state = "accepted"
	_remember(host())
	return true


func decline() -> bool:
	if not available():
		return false
	_close("declined")
	return true


func complete(choice: int) -> String:
	if choice < 0 or choice >= 3 or not sim.day_over or not available() or invitation.state != "accepted":
		return ""
	var e := host()
	var tone := "warm"
	var response: String = invitation.lines[choice]
	if choice == 2:
		var work: bool = e.mente.identity.style in ["study", "credit", "influence", "clarity"]
		if not work or e.v("estresse") > 0.52 or e.mente.personal.private_goal:
			tone = "boundary"
			response = data.work[2]
		else:
			tone = "calm"
	var effects: Dictionary = data.effects[tone]
	for key: String in effects:
		e.add(key, float(effects[key]))
	if choice == 1 and invitation.topic in ["friend", "relative"]:
		var key := "friend" if invitation.topic == "friend" else "family"
		e.mente.personal.shared[key] = response
	if choice == 1 and invitation.topic in ["music", "pet"]:
		var fact := "musica" if invitation.topic == "music" else "pet"
		if not fact in e.conhecidos:
			e.conhecidos.append(fact)
	invitation.choice = choice
	invitation.tone = tone
	invitation.reply = e.g(response)
	e.lembrar(sim.day, str(data.memory).format(invitation))
	NpcMind.remember(e, sim.day, sim.abs_min, "dinner", 0.45 if tone == "warm" else (-0.12 if tone == "boundary" else 0.23))
	_close("complete")
	sim.save_social()
	return invitation.reply


func finish_day() -> void:
	# A resposta pode chegar depois da saída. A mesa só é reservada se a oferta vale.
	if available():
		invitation.after_work = true


func _invite(e: Employee) -> bool:
	if sim.day_over or invitation.get("day") == sim.day or sim.bonds.dates.available() or not _safe() or not _willing(e) or e.status != "presente":
		return false
	var food: Array = data.food.get(e.vida.get("comida", ""), data.food.default)
	var visits := int(e.mente.personal.get("dinner",{}).get("visits",0))
	var voice: Array = data.voices.get(e.mente.identity.style, data.voices.listen)
	if visits > 0 and visits % 2 == 1:
		voice = data.another[(visits / 2) % data.another.size()]
	var code := absi(hash("%s/%s/%s" % [sim.company.id, e.id, e.nome]))
	var home := str(data.address).format({"street":data.streets[code % data.streets.size()], "number":10 + code % 531})
	var p: Dictionary = e.mente.personal
	var options := ["friend", "relative", "hobby"]
	var pet: String = e.vida.get("pet", {}).get("nome", "")
	if not pet.is_empty():
		options.append("pet")
	if not str(e.vida.get("musica", "")).is_empty():
		options.append("music")
	var topic: String = options[(code + visits) % options.size()]
	var fields := {"dish":food[0], "goal":p.goal, "friend":p.friend, "relative":p.relative,
		"music":e.vida.get("musica", ""), "pet":pet, "hobby":sim.ai.life.data.hobbies[p.hobby][0]}
	var conversation: Array = data.topics[topic]
	var story: String = conversation[1]
	if topic == "pet":
		story = data.pets.get(e.vida.pet.get("tipo",""),story)
	var choices_list: Array[String] = [food[1], str(conversation[0]).format(fields), data.work[0]]
	invitation = {"host":e.id, "host_name":e.apelido, "day":sim.day, "state":"pending", "after_work":false,
		"text":e.g(str(voice[0]).format(fields)), "dish":food[0], "welcome":e.g(voice[1]), "address":home,
		"choices":choices_list, "topic":topic, "choice":-1, "reply":"", "tone":"",
		"notes":[food[3], str(conversation[2]).format(fields)],
		"lines":[food[2], story.format(fields), str(data.work[1]).format(fields)]}
	_remember(e)
	invitation.notice = str(data.feed).format({"name":e.apelido})
	sim._feed(invitation.notice, "info", e.id)
	if sim.boss_near(e) and not e.talking and not e.moving and not e.ocupado_chefe and e.fala.is_empty():
		sim._say(e, invitation.text)
	return true


func tick() -> void:
	if _today != sim.day:
		_today = sim.day
		_check_at = 0.0
		var variation := absi(hash("%s/%s/dinner" % [sim.rng.seed, sim.day]))
		_opens = float(data.rules.opens) + float(variation % (25 if sim.day == 1 else 130)) / 60.0
		if invitation.get("state") in OPEN and invitation.day != sim.day:
			_close("expired")
	if invitation.get("day") == sim.day:
		if invitation.get("state") in OPEN and sim.abs_min >= _check_at:
			_check_at = sim.abs_min + 6.0
			available()
		return
	if sim.day_over or sim.hour < _opens or sim.hour > data.rules.closes or sim.abs_min < _check_at:
		return
	_check_at = sim.abs_min + float(data.rules.recheck_min)
	if not _safe() or not sim.improv.active.is_empty() or not sim.confrontation.active.is_empty():
		return
	var day := _date()
	var best: Employee
	var high := float(data.rules.threshold)
	for e: Employee in sim.staff:
		var p: Dictionary = e.mente.get("personal", {})
		var last: Dictionary = p.get("dinner", {})
		var ago := day - int(last.get("day", -1000))
		if ago < int(data.rules.gap):
			return
		if ago < int(data.rules.personal_gap) or e.status != "presente" or e.talking or e.ocupado_chefe or e.mente.has("abordagem"):
			continue
		if not _willing(e) or e.v("simpatia") < 0.50 or e.v("energia") < 0.33 or e.v("humor") < 0.40 or p.fatigue > 0.8:
			continue
		var post := NpcMind.posture(e, sim.day)
		var friend: bool = e.mente.get("boss_bond", {}).get("stage") == "friend"
		if day > 1 and not friend and (e.gerado or e.v("simpatia") < 0.56) and post.gratidao < 0.12:
			continue
		var fields := e.vars({"confianca":post.confia, "apoio":post.gratidao, "amizade":float(friend),
			"cansaco":p.fatigue, "saudade":p.distance, "cozinhar":float("culinaria" in e.vida.get("gostos", []))})
		var score := sim.formula(data.rules.initiative, fields)
		score += float(absi(hash("%s/%s/%s" % [sim.rng.seed, e.id, day])) % 31) * 0.01
		if score > high:
			high = score
			best = e
	if best != null:
		_invite(best)


func explicit(e: Employee, text: String) -> bool:
	# Expressões explícitas de jantar ficam separadas das propostas de namoro.
	if not e.mente.has("personal"):
		return false
	var norm := IntentParser.normalize(text)
	return norm in data.ask.yes or norm in data.ask.no or norm in data.ask.invite


func respond(e: Employee, text: String, m: Dictionary, question: String) -> Dictionary:
	var record: Dictionary = e.mente.get("personal", {}).get("dinner", {})
	var yes: bool = text in data.ask.yes or (question == "dinner" and text in data.ask.short_yes)
	var no: bool = text in data.ask.no or (question == "dinner" and text in data.ask.short_no)
	if not yes and not no and text not in data.ask.invite:
		return {}
	var state := ""
	var line := ""
	if record.get("state") == "complete" and _date() - int(record.day) == 1 and text in data.ask.invite:
		state = "recall"
		line = _recall(e)
	elif e == host() and invitation.day == sim.day:
		if available():
			if yes:
				accept()
			elif no:
				decline()
		state = invitation.state
		match state:
			"pending":
				line = invitation.text
				m.question = "dinner"
			"accepted": line = str(data.confirm).format(invitation)
			"declined": line = data.decline
			"expired": line = data.expired
			"complete": line = _recall(e)
	else:
		if not yes and not no:
			return {}
		state = "none"
		line = data.none
	m.topic = "dinner"
	return {"id":"dinner_" + state, "line":e.g(line)}


func suggestions(e: Employee) -> Array:
	if e == host() and available():
		return data.suggest[invitation.state]
	var record: Dictionary = e.mente.get("personal", {}).get("dinner", {})
	if record.get("state") == "complete" and _date() - int(record.day) == 1:
		return data.suggest.recall
	return []
