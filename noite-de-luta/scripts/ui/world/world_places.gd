class_name WorldPlaces
extends RefCounted
## O que existe em cada cidade do mapa: as noites que vêm, as academias e o que a casa do jogador já viveu ali (Memoria).

const ADIANTE := 10


class Place:
	var city := ""
	var nation := ""
	var at := Vector2.ZERO
	var home := false
	## Noites marcadas, da mais perto para a mais longe, e as que têm gente do jogador.
	var nights: Array[FightEvent] = []
	var mine: Array[FightEvent] = []
	var gyms: Array[Team] = []
	## O que a casa viveu ali: {n, v, d, last, ult, a}.
	var past := {}

	func key() -> String:
		return "%s|%s" % [city, nation]

	func next() -> FightEvent:
		return mine[0] if not mine.is_empty() else (nights[0] if not nights.is_empty() else null)

	## Quanto a cidade importa para quem olha agora.
	func weight() -> float:
		var out := 0.0
		if home:
			out += 100.0
		if not mine.is_empty():
			out += 60.0 - mine[0].week * 0.001
		for ev in nights:
			out += [0.6, 1.5, 9.0][clampi(ev.tier, 0, 2)]
		out += minf(8.0, float(past.get("n", 0)) * 2.0)
		return out


static func all(w: GameWorld) -> Array[Place]:
	var by := {}
	var out: Array[Place] = []
	var boss := w.is_president()
	var me := w.user_team()
	if me != null and me.city != "":
		_at(by, out, me.city, me.nation).home = true
	for ev: FightEvent in w.events.values():
		if ev.done or ev.week < w.week or ev.week > w.week + ADIANTE or ev.city == "":
			continue
		var p := _at(by, out, ev.city, ev.nation)
		p.nights.append(ev)
		var ours := boss and ev.tier == 2 and ev.kind == ""
		for bid: int in ev.bouts:
			var b := w.bout(bid)
			if b != null and b.status == "marcada" and (w.is_user_fighter(w.fighter(b.a)) or w.is_user_fighter(w.fighter(b.b))):
				ours = true
		if ours:
			p.mine.append(ev)
	var soon := func(a: FightEvent, b: FightEvent) -> bool: return a.week < b.week if a.week != b.week else (a.tier > b.tier if a.tier != b.tier else a.id < b.id)
	for p in out:
		p.nights.sort_custom(soon)
		p.mine.sort_custom(soon)
	# Academia só entra com gente treinando; a mais forte da cidade vem primeiro.
	var level := {}
	for f: Fighter in w.fighters.values():
		if f.team_id >= 0 and not f.retired:
			level[f.team_id] = maxf(float(level.get(f.team_id, 0.0)), f.level())
	for t: Team in w.teams.values():
		if t != me and t.kind == "academia" and t.city != "" and level.has(t.id):
			_at(by, out, t.city, t.nation).gyms.append(t)
	for p in out:
		p.gyms.sort_custom(func(a: Team, b: Team) -> bool: return float(level[a.id]) > float(level[b.id]))
	var past := Memoria.cidades(w)
	for k: String in past:
		_at(by, out, k.get_slice("|", 0), k.get_slice("|", 1)).past = past[k]
	return out


## Onde o mapa abre: a próxima noite da casa, ou a própria casa.
static func first(list: Array[Place]) -> Place:
	var best: Place = null
	for p in list:
		if not p.mine.is_empty() and (best == null or best.mine.is_empty() or p.mine[0].week < best.mine[0].week):
			best = p
		elif best == null and p.home:
			best = p
	return best if best != null else (list[0] if not list.is_empty() else null)


## A cidade da próxima noite da casa, para uma linha de índice. "" quando não há nenhuma.
static func next_stop(w: GameWorld) -> String:
	var best: FightEvent = null
	if w.is_president():
		for ev: FightEvent in w.events.values():
			if not ev.done and ev.tier == 2 and ev.kind == "" and ev.week >= w.week and ev.city != "" and (best == null or ev.week < best.week):
				best = ev
	else:
		for f: Fighter in w.user_fighters():
			var b := w.bout(f.bout_id)
			var ev := w.event(b.event_id) if b != null and b.status == "marcada" else null
			if ev != null and ev.city != "" and (best == null or ev.week < best.week):
				best = ev
	return Atlas.nome(best.city) if best != null else ""


static func _at(by: Dictionary, out: Array[Place], city: String, nation: String) -> Place:
	var k := "%s|%s" % [city, nation]
	if by.has(k):
		return by[k]
	var p := Place.new()
	p.city = city
	p.nation = nation
	p.at = Atlas.lugar(city, nation)
	by[k] = p
	out.append(p)
	return p
