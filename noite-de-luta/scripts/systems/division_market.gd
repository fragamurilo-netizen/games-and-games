extends RefCounted
## Consulta sob demanda. Duas janelas de 13 semanas cabem no histórico integral
## dos cards (Career._trim). A semana ainda em curso só entra nas projeções.
const PERIOD := 13
const Board := preload("res://scripts/systems/ufc_market.gd")


static func _period() -> Dictionary:
	return {"bouts":0, "stops":0, "paid":0.0, "purses":0}


static func _row(div: String, weeks: int) -> Dictionary:
	var counts: Array[int] = []
	counts.resize(weeks)
	counts.fill(0)
	return {"div":div, "active":0, "home":0, "ready":0, "expiring":[], "targets":[],
		"current":_period(), "previous":_period(), "counts":counts, "wins":{}, "forecast":0.0}


static func _result(b: Bout, period: Dictionary) -> void:
	period.bouts += 1
	if b.result.get("method", "") in ["KO", "TKO", "FIN"]:
		period.stops += 1
	var winner := int(b.result.get("winner_id", -1))
	for id: int in [b.a, b.b]:
		var purse := b.purse_of(id)
		var show := float(purse.get("show", 0.0))
		if show > 0.0:
			period.purses += 1
			period.paid += show + (float(purse.get("win", 0.0)) if id == winner else 0.0)


## Só a parte fixa nas lutas já assinadas. O contrato e o calendário ainda podem mudar.
static func _forecast(w: GameWorld, b: Bout) -> float:
	if w.is_president():
		var e := w.event(b.event_id)
		if e == null or e.tier != 2:
			return 0.0
		return float(b.purse_a.get("show", 0.0)) + float(b.purse_b.get("show", 0.0))
	var total := 0.0
	for id: int in [b.a, b.b]:
		var f := w.fighter(id)
		if w.is_user_fighter(f):
			total += float(b.purse_of(id).get("show", 0.0)) * float(f.contract.get("cut", 0.2))
	return total


## Presidências por ranking montam o card com o elenco elegível. As de elenco
## contratado usam as mesmas permissões da página de proposta direta.
static func booking_only(w: GameWorld) -> bool:
	return w.is_president() and not (w.plays_ufc() and Promotions.expanded(w))


static func snapshot(w: GameWorld) -> Dictionary:
	var rows := {}
	for d: Dictionary in DataDB.divisions():
		rows[d.id] = _row(d.id, mini(PERIOD, w.week))
	var roster_only := booking_only(w)
	for f: Fighter in w.fighters.values():
		if f.retired or not rows.has(f.division):
			continue
		var row: Dictionary = rows[f.division]
		row.active += 1
		if not w.is_president() and f.team_id < 0 and Signing.block_reason(w, f).is_empty():
			row.targets.append(f)
		var home := Org.eligible(w, f) and not Rival.signed(f) if w.is_president() else w.is_user_fighter(f)
		if not home:
			continue
		row.home += 1
		var left := int(f.promo.get("n", 99)) if w.is_president() else int(f.contract.get("fights", 99))
		if left <= 1 and not roster_only:
			row.expiring.append(f)
		if Matchmaker.ready_to_book(w, f) and (roster_only or left > 0):
			row.ready += 1
			if roster_only:
				row.targets.append(f)
	if w.is_president() and not roster_only:
		for item: Dictionary in Board.rows(w, "open", ""):
			var f := w.fighter(item.id)
			if f != null and rows.has(f.division):
				rows[f.division].targets.append(f)
	for b: Bout in w.bouts.values():
		if not rows.has(b.division) or b.week < maxi(0, w.week - 2 * PERIOD):
			continue
		var row: Dictionary = rows[b.division]
		var age := w.week - b.week
		if b.status == "marcada" and age <= 0 and age > -PERIOD:
			row.forecast += _forecast(w, b)
		if b.status != "feita" or age <= 0:
			continue
		if age > PERIOD:
			if w.week >= 2 * PERIOD:
				_result(b, row.previous)
			continue
		_result(b, row.current)
		row.counts[row.counts.size() - age] += 1
		var winner := int(b.result.get("winner_id", -1))
		if winner >= 0:
			row.wins[winner] = int(row.wins.get(winner, 0)) + 1
	for row: Dictionary in rows.values():
		# Sem acesso ao potencial oculto. Desempate estável pelo rating público e pelo id.
		row.targets.sort_custom(func(a: Fighter, b: Fighter) -> bool:
			var av := int(row.wins.get(a.id, 0))
			var bv := int(row.wins.get(b.id, 0))
			if av != bv:
				return av > bv
			return a.rating > b.rating if a.rating != b.rating else a.id < b.id)
	return rows
