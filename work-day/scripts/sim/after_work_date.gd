extends RefCounted
## Um único compromisso por noite. A agenda vale só durante o turno.
## A lembrança e o vínculo sobrevivem à troca de dia e à gravação social.
var data: Dictionary = DB._read("ia/encontros.json", {})
var invitation := {}
var _office: WeakRef
var sim: OfficeSim:
	get:
		return _office.get_ref()


func setup(s: OfficeSim) -> void:
	_office = weakref(s)


func host() -> Employee:
	return sim.by_id.get(invitation.get("host", ""))


func _free(e: Employee) -> bool:
	return e != null and not e.gone() and e.status != "hospital" and not e.mente.has("casualty") \
		and not e.mente.get("life_shift", {}).get("shock", false) and not e.hora_extra and not e.sai_cedo \
		and not sim.response.serving() and sim.response.suspended_until < sim.day and sim.boss.get("legal_day") != sim.day \
		and sim.bonds.willing(e)


func available() -> bool:
	if invitation.get("state") != "accepted":
		return false
	var e := host()
	if invitation.day == sim.day and _free(e) and sim.bonds.state(e).stage in ["planned", "together"]:
		return true
	cancel(true)
	return false


func book(e: Employee) -> bool:
	if sim.day_over or available() or not _free(e):
		return false
	var dinner := sim.ai.dinner
	if dinner.available():
		if dinner.invitation.state == "accepted":
			return false
		dinner.decline()
	var b := sim.bonds.state(e)
	var turn := absi(hash(e.id)) + e.encontros
	var lines: Array = data.joke[sim.company.id]
	var greetings: Array = data.returning if e.encontros > 0 else data.welcome
	var opening: Array = greetings[turn % greetings.size()]
	invitation = {"state":"accepted", "day":sim.day, "host":e.id, "host_name":e.apelido, "name":e.apelido,
		"address":data.address, "dish":data.dish, "choices":data.choices.duplicate(), "choice":-1, "tone":"",
		"welcome":opening[0], "greeting":opening[1], "joke":lines[turn % lines.size()]}
	if not e.caso:
		b.before_date = "dated" if b.stage == "dated" else "interest"
		sim.bonds._stage(e, "planned")
	return true


func _remember(e: Employee, line: String) -> void:
	var b := sim.bonds.state(e)
	b.date_note = line
	b.last = line
	b.erase("before_date")
	e.lembrar(sim.day, line)
	var diary: Array = e.mente.get("personal", {}).get("diary", [])
	if not diary.is_empty() and diary[0].day == sim.social.runtime_day(sim.day) and diary[0].mode == "commitment":
		diary[0].line = line
	sim.bonds.touch(e)


func cancel(expired := false) -> void:
	if invitation.get("state") != "accepted":
		return
	invitation.state = "expired" if expired else "cancel"
	var e := host()
	if e == null or e.gone():
		return
	var b := sim.bonds.state(e)
	if b.stage == "planned":
		sim.bonds._stage(e, b.get("before_date","interest"))
	if b.stage in ["interest", "dated", "together"]:
		_remember(e, data.memories[invitation.state])
	if sim.day_over:
		sim.save_social()


func complete(choice: int) -> String:
	if not sim.day_over or choice < 0 or choice > 2 or not available():
		return ""
	var e := host()
	var family: String = e.mente.get("personal", {}).get("relative", "")
	var music: String = e.vida.get("musica", "")
	var tone := "warm"
	var key := "music"
	match choice:
		0:
			if music.is_empty():
				key = "quiet"
			elif not "musica" in e.conhecidos:
				e.conhecidos.append("musica")
		1:
			if family.is_empty() or NpcMind.posture(e, sim.day).confia < 0.6 or e.t("sociabilidade") < 0.3:
				key = "private"
				tone = "calm"
			else:
				key = "family"
		2:
			var tired := e.v("estresse") > 0.45 or e.t("disciplina") < 0.7
			key = "work" if tired else "patient"
			tone = "boundary" if tired else "calm"
	# O relato da manhã retoma o detalhe que realmente apareceu à mesa.
	var variants: Array = data.answers[key]
	var pair: Array = variants[(absi(hash(e.id+"|"+key))+e.encontros) % variants.size()]
	var fields := {"music":music,"relative":family}
	var line := e.g(str(pair[0]).format(fields))
	if key == "family":
		e.mente.personal.shared.family = line
	invitation.choice = choice
	invitation.tone = tone
	invitation.state = "complete"
	for stat: String in data.effects[tone]:
		e.add(stat, data.effects[tone][stat])
	NpcMind.remember(e, sim.day, sim.abs_min, "date", {"warm":0.45, "calm":0.12, "boundary":-0.36}[tone])
	e.encontros += 1
	if not e.caso:
		sim.bonds._stage(e, "dated")
	_remember(e, e.g(str(pair[1]).format(fields)))
	sim.save_social()
	return line


func answer(e: Employee, text: String) -> Dictionary:
	if text not in data.ask and text not in data.cancel:
		return {}
	var planned := e == host() and available()
	if text in data.cancel:
		if planned:
			cancel()
		return {"intent":"encontro", "reply":data.changed if planned else data.none, "effect":data.dismiss if planned else ""}
	if planned:
		return {"intent":"encontro", "reply":str(data.later).format({"address":str(invitation.address).replace("   ·   ",", na ")}), "choices":[data.dismiss]}
	return {"intent":"encontro", "reply":sim.bonds.state(e).get("date_note", data.none)}
