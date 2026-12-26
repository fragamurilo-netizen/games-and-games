extends RefCounted
## Só o vínculo confirmado pertence ao arquivo social. Uma proposta ou reserva
## não é lembrança de uma noite que ainda não aconteceu.
var data: Dictionary = DB._read("ia/vida_a_dois.json", {})
var _office: WeakRef
var sim: OfficeSim:
	get:
		return _office.get_ref()


func setup(s: OfficeSim) -> void:
	_office = weakref(s)
	s.staff_left.connect(_left)


func _left(id: String) -> void:
	var e: Employee = sim.by_id.get(id)
	if e != null:
		var o: Employee = sim.by_id.get(e.mente.get("peer_partner"))
		if o != null:
			e.rel(o.id).erase("stage")
			o.rel(e.id).erase("stage")
			clear(e, o)
		e.mente.erase("peer_partner")


func _allowed(e: Employee, o: Employee) -> bool:
	var tie: Dictionary = e.relacoes.get(o.id, {})
	return sim.social.peers._eligible(e, o) and not tie.get("boundary", false) and not tie.get("blocked", false) and not tie.get("turned_down", false)


func partner(e: Employee) -> Employee:
	var o: Employee = sim.by_id.get(e.mente.get("peer_partner"))
	if o == null or o == e or o.mente.get("peer_partner") != e.id:
		return null
	if e.relacoes.get(o.id, {}).get("stage") != "couple" or o.relacoes.get(e.id, {}).get("stage") != "couple":
		return null
	return o if _allowed(e, o) and _allowed(o, e) else null


func clear(e: Employee, o: Employee) -> void:
	for who: Employee in [e, o]:
		var other := o if who == e else e
		var shift: Dictionary = who.mente.get("life_shift", {})
		if shift.get("together", {}).get("peer") == other.id:
			shift.erase("together")
		sim.bonds.touch(who)


func seed_couples() -> void:
	# Os pares do elenco têm interesse escrito nos dois sentidos. Só substituem
	# a ligação aleatória de figurantes em uma partida nova, nunca um save.
	if sim.social.runtime_day(sim.day) != 1:
		# Uma edição no criador pode ter introduzido um compromisso externo.
		for who: Employee in sim.staff:
			var peer: Employee = sim.by_id.get(who.mente.get("peer_partner"))
			if peer != null and (not _allowed(who, peer) or not _allowed(peer, who)):
				who.mente.erase("peer_partner")
				peer.mente.erase("peer_partner")
				who.rel(peer.id).erase("stage")
				peer.rel(who.id).erase("stage")
		return
	for row: Array in data.cast.get(sim.company.id, []):
		var e: Employee = sim.by_id.get(row[0])
		var o: Employee = sim.by_id.get(row[1])
		if e == null or o == null or e == o or e.editado or o.editado:
			continue
		if not _free(e, o) or not _free(o, e):
			continue
		var prior := [e.rel(o.id).duplicate(), o.rel(e.id).duplicate()]
		for who: Employee in [e, o]:
			var other := o if who == e else e
			var tie := who.rel(other.id)
			tie.amizade = maxf(float(tie.amizade), 52.0)
			tie.confianca = 30.0
			tie.atracao = float(row[2] if who == e else row[3])
		if not sim.social.peers._interested(e, o) or not sim.social.peers._interested(o, e):
			e.relacoes[o.id] = prior[0]
			o.relacoes[e.id] = prior[1]
			continue
		for who: Employee in [e, o]:
			var other := o if who == e else e
			who.rel(other.id).stage = "couple"
			who.mente.peer_partner = other.id
			who.mente.peer_note = str(row[4]).replace("{nome}", other.apelido)
			who.lembrar(sim.day, who.mente.peer_note)
			sim.bonds.touch(who)


func _free(e: Employee, o: Employee) -> bool:
	if not _allowed(e, o) or e.mente.has("peer_partner") or e.mente.has("peer_conflict"):
		return false
	var tie := e.rel(o.id)
	return not tie.has("stage") and not tie.has("impressions") and not tie.has("bond_day") and e.mente.get("boss_bond", {}).get("offer", "") == ""


func _date() -> int:
	return sim.social.runtime_day(sim.day)


func _shift(e: Employee) -> Dictionary:
	var shift: Dictionary = e.mente.get("life_shift", {})
	return shift if shift.get("day") == _date() else {}


func household(e: Employee) -> Dictionary:
	var o := partner(e)
	var shift := _shift(e)
	var agreement: Dictionary = shift.get("together", {})
	return {"partner":o.id if o != null else "", "agenda":agreement.get("agenda", ""),
		"news":shift.get("news", ""), "confidant":shift.get("confidant", "")}


func _news(e: Employee) -> int:
	var diary: Array = e.mente.get("personal", {}).get("diary", [])
	if diary.is_empty() or int(diary[0].day) != _date() - 1:
		return -1
	match diary[0].mode:
		"child": return 0
		"relative": return 1
		"pet": return 2 if e.vida.get("pet", {}).get("nome", "") != "" else -1
		"couple": return 3 if sim.bonds.committed(e) else -1
	return -1


func share(e: Employee, o: Employee) -> bool:
	if e.mente.get("peer_partner") == o.id or _shift(e).has("news") or _news(e) < 0:
		return false
	if o.mente.get("peer_conflict", {}).get("other") == e.id or e.mente.get("peer_conflict", {}).get("other") == o.id:
		return false
	if sim.social.feelings.read(e, o).boundary or o.v("estresse") >= 0.75:
		return false
	return minf(float(e.rel(o.id).amizade), float(o.rel(e.id).amizade)) >= 20.0


func _index(kind: String, e: Employee, o: Employee) -> int:
	if kind == "peer_news":
		return maxi(0, _news(e))
	var pair := e.id + o.id if e.id < o.id else o.id + e.id
	return (absi(hash(pair + kind)) + (_date() >> 1)) % data.actions[kind].open.size()


func line(kind: String, turn: String, who: Employee, other: Employee) -> String:
	var e := other if turn == "answer" else who
	var o := who if turn == "answer" else other
	var phrase: String = data.actions[kind][turn][_index(kind, e, o)]
	return who.g(phrase.format({"nome":other.apelido, "pet":e.vida.get("pet", {}).get("nome", "")}))


func accept(e: Employee, o: Employee, kind: String) -> bool:
	if kind == "peer_news":
		return share(e, o)
	if partner(e) != o or minf(float(e.rel(o.id).amizade), float(o.rel(e.id).amizade)) < 0:
		return false
	if kind == "peer_care":
		return o.v("estresse") < 0.94
	return not e.hora_extra and not o.hora_extra and sim.social.peers._interested(e, o) and sim.social.peers._interested(o, e)


func commit(e: Employee, o: Employee, kind: String) -> void:
	if kind == "peer_news":
		var shift := _shift(e)
		shift.news = line(kind, "news", e, o)
		shift.confidant = o.id
		e.add("social", -7)
		o.add("humor", 2)
	elif kind == "peer_care":
		o.add("estresse", -9)
		e.add("estresse", -2)
	else:
		for who: Employee in [e, o]:
			var other := o if who == e else e
			var agreement := {"peer":other.id, "agenda":"", "night":""}
			if kind == "peer_date":
				agreement.agenda = str(data.first).replace("{nome}", other.apelido)
			else:
				agreement.agenda = line(kind, "agenda", who, other)
				agreement.night = line(kind, "night", who, other).replace("{peer}", other.apelido)
			_shift(who)["together"] = agreement
	for who: Employee in [e, o]:
		var other := o if who == e else e
		var tie := who.rel(other.id)
		tie.confianca = minf(100.0, float(tie.get("confianca", 0)) + 2.0)
		who.add_rel(other.id, "amizade", 1.0)


func postponed(e: Employee, o: Employee) -> bool:
	var diary: Array = e.mente.get("personal", {}).get("diary", [])
	for row: Dictionary in diary:
		if row.mode == "couple" and row.peer == o.id:
			return false
	return not diary.is_empty()


func resolve(plans: Dictionary) -> void:
	# Antes dos encontros informais, valida novamente os dois lados. Um convite
	# aceito de manhã pode ser desfeito por hora extra, hospital ou outro plano.
	for id: String in plans:
		var e: Employee = sim.by_id[id]
		var invite: Dictionary = _shift(e).get("together", {})
		if invite.is_empty() or invite.has("result"):
			continue
		var o: Employee = sim.by_id.get(invite.peer)
		if o == null or _shift(o).get("together", {}).get("peer") != e.id:
			continue
		var ok := plans.has(o.id) and _can_meet(e, o, plans[e.id]) and _can_meet(o, e, plans[o.id])
		for who: Employee in [e, o]:
			var other := o if who == e else e
			var booking: Dictionary = _shift(who).together
			booking.result = ok
			var note: String = (data.returned if ok else data.postponed).replace("{nome}", other.apelido)
			who.lembrar(sim.day, note)
			if ok:
				plans[who.id] = {"mode":"couple", "peer":other}
			else:
				booking.agenda = note
				if plans.get(who.id, {}).get("mode") == "meet":
					plans[who.id].mode = "outside"
				if plans.has(who.id) and plans[who.id].mode not in ["support", "hosting", "commitment"]:
					who.add("estresse", 3)
					who.add("humor", -2)
			sim.bonds.touch(who)


func _can_meet(e: Employee, o: Employee, plan: Dictionary) -> bool:
	return plan.mode not in ["support", "hosting", "commitment", "extra"] and not e.hora_extra and e.mente.get("peer_partner") == o.id and e.rel(o.id).get("stage") in ["date", "couple"] and sim.social.peers._interested(e, o)
