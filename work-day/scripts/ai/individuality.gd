extends RefCounted
## Perfil por empresa e pessoa. Calcula preferências em cada decisão, sem guardar
## referências ao OfficeSim, ao elenco ou ao gerador de sorteios da simulação.
var _profiles: Dictionary
var _rules: Dictionary
var _settings: Dictionary
var _initial := {}
var _company := ""
var _next_request := 0.0


func setup(s: OfficeSim) -> void:
	_company = str(s.company.id)
	var cast: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ia/personalidades.json"))
	_profiles = cast.get(_company, {})
	_rules = JSON.parse_string(FileAccess.get_file_as_string("res://data/ia/estilos.json"))
	_settings = _rules.settings
	for e: Employee in s.staff:
		_initial[e.id] = true


func _build(e: Employee) -> Dictionary:
	var written: Dictionary = _profiles.get(e.id, {})
	# Um mesmo id pode existir em empresas diferentes e em elencos editados.
	if written.get("name") != e.nome:
		written = {}
	var key: String = written.get("style", "")
	if key.is_empty():
		var story := e.historia.to_lower()
		for marker: String in _rules.history:
			if story.contains(marker):
				key = _rules.history[marker]
				break
	if key.is_empty():
		var high := -INF
		for attribute: String in _rules.traits:
			if e.t(attribute) > high:
				high = e.t(attribute)
				key = _rules.traits[attribute]
	var profile: Dictionary = _rules.styles[key].duplicate()
	profile.merge(written, true)
	profile.style = key
	profile.authored = not written.is_empty()
	profile.name = e.nome
	var parts := str(profile.time).split(":")
	var minute := int(parts[0]) * 60 + int(parts[1])
	if written.is_empty():
		# O horário dos novos contratados não depende da ordem de contratação.
		minute += absi(hash(_company + "|" + e.id + "|" + e.nome)) % 31 - 10
		profile.time = "%02d:%02d" % [minute / 60, minute % 60]
	profile.minute = minute
	profile.routine = "%s às %s" % [_rules.preferences[profile.activity], profile.time]
	e.mente["identity"] = profile
	return profile


func _profile(e: Employee) -> Dictionary:
	var p: Dictionary = e.mente.get("identity", {})
	return p if p.get("name") == e.nome else _build(e)


func describe(e: Employee) -> Dictionary:
	var p := _profile(e)
	var reason: String = e.mente.get("activity_reason", "available")
	if e.status == "saindo":
		reason = "leaving"
	elif not e.present():
		reason = "away"
	elif e.ocupado_chefe:
		reason = "busy"
	elif e.mente.has("abordagem"):
		reason = "approach" if e.mente.abordagem.tipo == "personal_choice" else "visitor"
	elif e.act.is_empty():
		reason = "available"
	return {"title": p.title, "goal": p.goal, "approach": p.approach, "routine": p.routine,
		"reason": _rules.reasons[reason]}


func start_day(s: OfficeSim, e: Employee) -> void:
	var p := _build(e)
	e.mente["personal_day"] = {"done": false, "approved": false, "asked": false, "reacted": {},
		"start": p.minute, "end": float(p.minute) + float(_settings.window_min), "bonus": 0.0}
	if not _initial.has(e.id):
		_initial[e.id] = true
		e.mente.personal_day.first_day = true
		e.mente.personal_day.welcome_until = s.abs_min + float(_settings.first_day_min)


func prepare(s: OfficeSim, e: Employee) -> bool:
	if not e.mente.has("personal_day"):
		start_day(s, e)
	var day: Dictionary = e.mente.personal_day
	day.bonus = 0.0
	if e.v("bexiga") > 0.8 or e.v("fome") > 0.85 or e.mente.has("abordagem"):
		return false
	var minute := s.hour * 60.0
	if not day.done and minute >= day.start and minute < day.end:
		day.bonus = s.formula(_settings.priority, e.vars({"sinal_verde": float(day.approved)}))
	if day.has("welcome_until") and s.abs_min < day.welcome_until:
		return _find_guide(s, e, day)
	return false


func _find_guide(s: OfficeSim, e: Employee, day: Dictionary) -> bool:
	var guide: Employee = null
	var best := 0.0
	for other: Employee in s.staff:
		if not s.social.available(e, other, s.abs_min) or not other.doing("trabalhar"):
			continue
		if other.mente.get("guide_day") == s.day or other.mente.get("personal_day", {}).get("first_day", false):
			continue
		var score := s.formula(_settings.welcome, other.vars({"colega_area": float(other.cargo == e.cargo),
			"distancia": other.pos.distance_to(e.pos)}))
		if score > best:
			best = score
			guide = other
	if guide == null:
		return false
	e.mente["peer_plan"] = {"kind": "welcome", "other": guide.id, "until": day.welcome_until,
		"bonus": _settings.welcome_bonus}
	return true


func bonus(e: Employee, action: String) -> float:
	if not e.mente.has("personal_day"):
		return 0.0
	var p: Dictionary = e.mente.identity
	var extra := float(p.bias.get(action, 0.0))
	if p.activity == action:
		extra += float(e.mente.personal_day.bonus)
	return extra


func started(e: Employee, action: String) -> void:
	if not e.mente.has("personal_day"):
		return
	var day: Dictionary = e.mente.personal_day
	day.erase("pending")
	var reason := "work"
	if action == "conversar" and e.mente.has("peer_plan"):
		reason = e.mente.peer_plan.kind
		if reason.begins_with("peer_"):
			reason = "support" if reason == "peer_support" else "social"
	elif action == e.mente.identity.activity and day.bonus > 0.0 and not day.done:
		day.pending = action
		reason = "agreed" if day.approved else "habit"
	elif action == "trabalhar" and e.mente.has("tarefa") and not e.mente.tarefa.feita:
		reason = "task"
	elif action in ["banheiro", "almocar", "almocar_fora", "chorar", "visitar_rh"]:
		reason = "need"
	elif action in ["agua", "cafe", "descansar", "sinuca", "enrolar", "fumar"]:
		reason = "recharge"
	elif action == "conversar":
		reason = "social"
	e.mente["activity_reason"] = reason


func arrived(e: Employee) -> void:
	# O benefício só é concedido quando a pessoa chegou e começou a atividade.
	var day: Dictionary = e.mente.personal_day
	if day.has("pending") and not e.moving and e.phase == "fazendo" and e.doing(day.pending):
		day.erase("pending")
		day.done = true
		day.bonus = 0.0
		_apply(e, "routine")


func request(s: OfficeSim, e: Employee, vars: Dictionary) -> Dictionary:
	if s.abs_min < _next_request or s.boss.moving or s.boss.talking or not s.boss.task.is_empty():
		return {}
	if not e.mente.has("personal_day") or e.mente.has("tarefa") or e.v("bexiga") > 0.75 or e.v("fome") > 0.8:
		return {}
	var day: Dictionary = e.mente.personal_day
	var minute := s.hour * 60.0
	if day.done or day.asked or e.doing(e.mente.identity.activity) or minute < day.start - 25.0 or minute > day.start + 35.0:
		return {}
	var roll := absi(hash("%s|%s|%d" % [_company, e.id, s.day])) % 100
	if roll >= 100.0 * s.formula(_settings.request_weight, vars):
		return {}
	return {"id": "personal_choice", "tema": "abordagem.personal_choice", "line": e.mente.identity.proposal}


func requested(s: OfficeSim, e: Employee) -> void:
	e.mente.personal_day.asked = true
	_next_request = s.abs_min + float(_settings.request_gap_min)


func respond(s: OfficeSim, e: Employee, yes: bool) -> void:
	if e.mente.get("abordagem", {}).get("tipo") != "personal_choice":
		return
	var day: Dictionary = e.mente.personal_day
	day.approved = yes
	if yes:
		day.start = minf(day.start, s.hour * 60.0)
		day.end = maxf(day.end, s.hour * 60.0 + float(_settings.delay_min))
	var state := "approved" if yes else "declined"
	_apply(e, state)
	e.lembrar(s.day, _rules.reactions[state + "_note"])
	e.mente.erase("abordagem")
	if e.doing("abordar_chefe"):
		e.act_left = 0.0


func react(s: OfficeSim, e: Employee, action: String) -> void:
	if not e.mente.has("personal_day"):
		return
	var p: Dictionary = e.mente.identity
	var reactions: Dictionary = e.mente.personal_day.reacted
	if action not in [p.likes, p.dislikes] or reactions.has(action):
		return
	reactions[action] = true
	var state := "positive" if action == p.likes else "negative"
	_apply(e, state)
	e.lembrar(s.day, _rules.reactions[state + "_note"])


func _apply(e: Employee, state: String) -> void:
	var effects: Dictionary = _rules.reactions[state]
	for metric: String in effects:
		e.add(metric, float(effects[metric]))
