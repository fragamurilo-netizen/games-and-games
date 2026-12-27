extends RefCounted
## Conversas decididas pelos dois colegas. A aproximação reserva um lugar na
## conversa, sem efeitos na relação antes da resposta e do encerramento.
const ROMANCE := ["peer_flirt", "peer_date", "peer_couple"]
var data: Dictionary = DB._read("ia/colegas.json", {})
var home := preload("res://scripts/sim/peer_household.gd").new()
var _office: WeakRef
var sim: OfficeSim:
	get:
		return _office.get_ref()
var counts := {}
var _last_conflict_day := 0


func setup(s: OfficeSim) -> void:
	_office = weakref(s)
	home.setup(s)
	data.merge(home.data.actions)
	s.social.feelings.rules.peers.merge(home.data.feelings)


func seed_couples() -> void:
	home.seed_couples()


func partner(e: Employee) -> Employee:
	return home.partner(e)


func household(e: Employee) -> Dictionary:
	return home.household(e)


static func _eligible(e: Employee, o: Employee) -> bool:
	if e.idade < 22 or e.gone() or e.caso or e.mente.get("boss_bond", {}).get("stage") in ["interest", "planned", "dated", "together"]:
		return false
	if e.vida.get("estado_civil", "") in ["casado", "namorando", "noivo", "uniao"]:
		return false
	return e.mente.get("peer_partner", o.id) == o.id


func _interested(e: Employee, o: Employee) -> bool:
	return sim.social.feelings.read(e, o).interest >= sim.social.feelings.rules.interest


func _choice(e: Employee, o: Employee) -> String:
	var tie := e.rel(o.id)
	if tie.get("blocked", false) or tie.get("bond_day") == sim.day:
		return ""
	if tie.get("boundary", false):
		if tie.get("turned_down", false) and e.t("etica") < 0.26 and e.t("orgulho") > 0.62 and tie.bond_day == sim.day - 1:
			return "peer_harassment"
		return ""
	if e.mente.get("peer_conflict", {}).get("other") == o.id:
		return "peer_repair" if e.mente.peer_conflict.mediation or e.t("empatia") > 0.38 else ""
	if e.mente.get("peer_partner") == o.id:
		# Estresse passageiro pode suspender o interesse sem desfazer um namoro.
		if float(tie.amizade) < 0.0 or float(tie.atracao) <= 0.0 or (e.v("estresse") < 0.78 and not _interested(e, o)):
			return "peer_breakup"
		if tie.get("stage") == "date":
			if not _interested(e, o) or not _interested(o, e):
				return ""
			return "peer_date" if home.postponed(e, o) else "peer_couple"
		if partner(e) != o:
			return ""
		if o.v("estresse") >= 0.58 or o.v("energia") < 0.37:
			return "peer_care"
		if not home.accept(e, o, "peer_evening"):
			return ""
		var cycle := (sim.social.runtime_day(sim.day) + mini(hash(e.id), hash(o.id))) % 4
		if cycle == 0 and sim.day > 1:
			return ""
		return "peer_family" if cycle in [0, 2] else "peer_evening"
	if tie.get("stage") == "flirt" and _interested(e, o):
		return "peer_date"
	if o.v("estresse") > 0.72 and float(tie.amizade) > 20 and e.t("empatia") > 0.45:
		return "peer_support"
	if home.share(e, o):
		return "peer_news"
	if _interested(e, o) and e.t("romantismo") > 0.25:
		return "peer_flirt"
	if _last_conflict_day < sim.day and float(tie.amizade) < -32.0 and not tie.has("conflict_day") and not e.mente.has("peer_conflict") and not o.mente.has("peer_conflict"):
		return "peer_conflict"
	if float(tie.amizade) >= 21.0 and e.t("sociabilidade") > 0.38 and int(tie.get("bond_day", -8)) < sim.day - 1:
		return "peer_friend"
	return ""


func plan(e: Employee) -> void:
	if e.mente.has("peer_plan") or e.mente.get("bond_day") == sim.day or e.mente.has("abordagem") or e.idade < 22:
		return
	if e.v("bexiga") > 0.7 or e.v("fome") > 0.8 or e.v("energia") < 0.15 or e.mente.has("tarefa"):
		return
	var slot := absi(hash("social|%d|%s" % [sim.day, e.id])) % 270
	var paired := e.mente.has("peer_partner")
	if paired:
		slot %= 90
	if sim.hour * 60.0 < 575 + slot or sim.hour * 60.0 > (935 if paired else 730 + slot):
		return
	var weights := {"peer_harassment":9, "peer_breakup":8, "peer_repair":7, "peer_couple":6,
		"peer_family":6, "peer_evening":6, "peer_care":7, "peer_news":3,
		"peer_date":6, "peer_support":5, "peer_flirt":4, "peer_conflict":2, "peer_friend":1}
	var best := 0.0
	for o: Employee in sim.staff:
		if o.idade < 22 or o.mente.get("bond_day") == sim.day or not sim.social.available(e, o, sim.abs_min):
			continue
		var kind := _choice(e, o)
		if paired and sim.hour < 12.0 and o.id != e.mente.peer_partner and kind in ["peer_friend", "peer_news"]:
			continue
		if kind == "":
			continue
		var score := float(weights[kind]) - 0.018 * e.pos.distance_to(o.pos)
		if kind == "peer_repair" and e.mente.peer_conflict.mediation:
			score += 1.0
		if score > best:
			best = score
			e.mente.peer_plan = {"kind":kind, "other":o.id, "until":sim.abs_min + 35.0, "bonus":1.38}


func line(kind: String, turn: String, who: Employee, other: Employee) -> String:
	if home.data.actions.has(kind):
		return home.line(kind, turn, who, other)
	var lines: Array = data[kind][turn]
	var i := absi(hash("%d|%s|%s|%s" % [sim.day, who.id, other.id, kind])) % lines.size()
	return who.g(str(lines[i]).replace("{nome}", other.apelido))


func response(e: Employee, o: Employee, kind: String) -> String:
	if home.data.actions.has(kind):
		return kind if home.accept(e, o, kind) else "declined"
	if kind in ROMANCE:
		return kind if _interested(e, o) and _interested(o, e) else "not_interested"
	if kind in ["peer_breakup", "peer_harassment"]:
		return kind
	if kind == "peer_support":
		return kind if o.v("estresse") < 0.94 and float(o.rel(e.id).amizade) >= 0 else "declined"
	if kind == "peer_repair":
		return kind if o.t("empatia") + o.t("etica") > 0.65 and o.v("estresse") < 0.75 else "declined"
	return kind if o.v("estresse") < 0.75 else "declined"


func commit(e: Employee, o: Employee, kind: String, outcome: String) -> void:
	counts[outcome] = counts.get(outcome, 0) + 1
	if outcome == "peer_conflict":
		_last_conflict_day = sim.day
	for person: Employee in [e, o]:
		var other := o if person == e else e
		var tie := person.rel(other.id)
		person.mente.bond_day = sim.day
		tie.bond_day = sim.day
		var note := str(data[outcome].memory).replace("{nome}", other.apelido)
		person.lembrar(sim.day, note)
		person.mente.peer_note = note
		sim.bonds.touch(person)
		match outcome:
			"peer_friend":
				person.add_rel(other.id, "amizade", 4)
				person.add("humor", 2)
			"peer_support":
				person.add_rel(other.id, "amizade", 3)
				if person == o:
					person.add("estresse", -7)
			"peer_conflict":
				tie.conflict_day = sim.day
				person.mente.peer_conflict = {"other": other.id, "mediation": false}
				person.add_rel(other.id, "amizade", -5)
				person.add("estresse", 4)
			"peer_repair":
				person.mente.erase("peer_conflict")
				person.add_rel(other.id, "amizade", 7)
				person.add("estresse", -4)
			"peer_flirt", "peer_date", "peer_couple":
				tie.stage = outcome.trim_prefix("peer_")
				person.add_rel(other.id, "amizade", 3)
				if kind != "peer_flirt":
					person.mente.peer_partner = other.id
			"peer_breakup", "not_interested", "withdrawn":
				tie.boundary = true
				tie.turned_down = person == e and outcome == "not_interested"
				tie.erase("stage")
				if person.mente.get("peer_partner") == other.id:
					person.mente.erase("peer_partner")
			"peer_harassment":
				tie.blocked = true
				person.add_rel(other.id, "amizade", -30)
	if outcome in ["peer_breakup", "not_interested", "withdrawn"]:
		home.clear(e, o)
	elif home.data.actions.has(outcome) or outcome == "peer_date":
		home.commit(e, o, outcome)
	if outcome == "peer_harassment":
		o.add("estresse", 16)
		o.mente.peer_incident = {"other": e.id, "day": sim.day}
		sim.report.queixas += 1
		sim._feed("%s registrou uma queixa por insistência de %s. O contato foi interrompido." % [o.apelido, e.apelido], "ruim", o.id)
		var witnesses := sim.perception.gather(sim.layout, sim.staff, o.pos, o.id)
		witnesses.erase(e.id)
		for id: String in witnesses:
			var w: Employee = sim.by_id[id]
			if witnesses[id] == "seen" and w.t("empatia") >= 0.45:
				w.mente["check_in"] = {"other": o.id, "until": sim.abs_min + 130.0, "kind": "peer_support"}
				w.lembrar(sim.day, "Presenciou uma insistência depois de uma recusa.")
				break
	elif outcome in ["peer_conflict", "peer_repair", "peer_couple", "peer_breakup"]:
		sim._feed("%s · %s" % [e.apelido, e.mente.peer_note], "info", e.id)
