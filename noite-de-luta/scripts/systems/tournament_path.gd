extends RefCounted
## Acompanha a chave gravada. Não monta cards, usa RNG, homologa nem paga prêmio.
const Circuit := preload("res://scripts/systems/circuit.gd")
const NEXT := {"qf":"sf", "sf":"f", "f":""}


static func valid(b: Bout) -> bool:
	return b != null and b.lg.begins_with("vfl:") and NEXT.has(b.lg.get_slice(":", 1))


static func spotlight(w: GameWorld, ev: FightEvent) -> Bout:
	if ev.kind != "vfl":
		return null
	var selected: Bout
	for b: Bout in Card.bouts(w, ev):
		if not valid(b) or b.status == "cancelada":
			continue
		if selected == null or b.main_event or b.lg == "vfl:f":
			selected = b
	return selected


static func card_route(ev: FightEvent, b: Bout) -> Dictionary:
	return {"id":ev.id, "bout":b.id, "event_tab":"bracket"}


static func draw_route(ev: FightEvent, b: Bout, stage: String) -> Dictionary:
	return {"series":Leagues.short_of("vfl"), "tab":"campeoes",
		"div":b.division, "stage":stage, "edition":int(GameWorld.date_of(ev.week).year)}


static func _linked(w: GameWorld, slot: Dictionary, year: int, div: String, stage: String) -> Dictionary:
	var b := w.bout(int(slot.get("bt", -1)))
	if not valid(b) or b.division != div or b.lg != "vfl:" + stage or b.status not in ["marcada", "feita"]:
		return {}
	var ev := w.event(b.event_id)
	if ev == null or ev.kind != "vfl" or int(GameWorld.date_of(ev.week).year) != year or not ev.bouts.has(b.id):
		return {}
	if b.status == "marcada" and (ev.done or ev.closed or ev.week < w.week):
		return {}
	return {"bout":b, "event":ev}


static func read(w: GameWorld, b: Bout) -> Dictionary:
	if not valid(b):
		return {}
	var stage := b.lg.get_slice(":", 1)
	var year := int(GameWorld.date_of(b.week).year)
	var stored: Dictionary = b.result.get("tournament", {})
	var result := {"season":year,"stage":stage,"slot":int(stored.get("slot",-1)),
		"qualified":int(stored.get("qualified",-1)), "decision":String(stored.get("decision","")),
		"award":float(stored.get("award",0.0)), "current":false,
		"target_stage":String(NEXT[stage]), "target":{}, "state":"unrecorded", "date":""}
	var voided := bool(b.result.get("overturned",false)) or String(b.result.get("method","")) in ["NC","SR"]
	if voided:
		result.qualified = -1
		result.decision = "void"
	var season: Dictionary = w.leagues.get("vfl", {}).get("season", {})
	if int(season.get("y", -1)) != year:
		result.state = "archive"
		return result
	var bracket: Dictionary = season.get("b", {}).get(b.division, {})
	if bracket.is_empty():
		return result
	result.current = true
	var phase: Array = bracket.get(stage, [])
	for i in phase.size():
		var pair: Dictionary = phase[i]
		if int(pair.get("bt",-1)) == b.id:
			result.slot = i
			if not voided:
				result.qualified = int(pair.get("w",-1))
				result.decision = String(pair.get("advance",""))
			break
		var notice: Dictionary = pair.get("notice",{})
		if int(notice.get("bout",-1)) == b.id:
			result.slot = i
			break
	if int(result.slot) < 0 or int(result.slot) >= phase.size():
		return result
	var here: Dictionary = phase[int(result.slot)]
	var qualified := int(result.qualified)
	if String(result.decision) == "void":
		var retry := _linked(w, here, year, b.division, stage)
		result.target_stage = stage
		if not retry.is_empty() and (retry.bout as Bout).id != b.id:
			result.target = retry
			result.state = "rescheduled"
		elif int(here.get("w",-1)) < 0 and not bool(here.get("vacant",false)):
			result.state = "awaiting"
		else:
			result.state = "closed"
		return result
	if b.status == "marcada":
		result.state = "scheduled"
		return result
	if qualified < 0:
		return result
	if stage == "f":
		result.state = "title" if int(bracket.get("ch",-1)) == qualified else "awaiting"
		return result
	var next: Array = bracket.get(result.target_stage, [])
	# A 3.31.0 compacta os classificados. Sem a recuperação das vagas da QA4,
	# não presume a posição seguinte: segue somente o atleta no sorteio confirmado.
	var to: Dictionary = {}
	for pair: Dictionary in next:
		if int(pair.get("a",-1)) == qualified or int(pair.get("b",-1)) == qualified:
			if not to.is_empty():
				result.state = "closed"
				return result
			to = pair
	if to.is_empty():
		result.state = "awaiting" if next.is_empty() else "replaced"
		result.date = Circuit.stage_date(w, year, b.division, result.target_stage) if next.is_empty() else ""
		return result
	if int(to.w) == qualified and (int(to.get("bt",-1)) < 0 or String(to.get("advance","")) in ["bye", "admin"]):
		result.state = "direct"
		if result.target_stage == "sf":
			# A fase que o atleta pulou continua na chave, a próxima luta abre direto.
			var finals: Array = bracket.get("f", [])
			if not finals.is_empty():
				var final_bout := _linked(w, finals[0], year, b.division, "f")
				if not final_bout.is_empty() and (final_bout.bout as Bout).has(qualified):
					result.target = final_bout
					result.target_stage = "f"
	elif bool(to.get("vacant",false)):
		result.state = "closed"
	else:
		result.target = _linked(w, to, year, b.division, result.target_stage)
		result.state = "confirmed" if not result.target.is_empty() else "awaiting"
		if result.target.is_empty():
			result.date = Circuit.stage_date(w, year, b.division, result.target_stage)
	return result
