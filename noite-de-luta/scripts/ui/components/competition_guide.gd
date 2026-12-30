extends RefCounted
## Índice da visita. Só contém chaves de navegação e referências do mundo aberto.
## O calendário também traz casas criadas pelo presidente e séries sem ficha nacional.
const Watch := preload("res://scripts/systems/competition_watch.gd")
const Reel := preload("res://scripts/systems/fight_reel.gd")
var routes: Array[String] = []
var houses := {}
var groups := {}
var nations := {}
var events := {}
var _world := 0
var _week := -1
var _count := -1


func _add(route: String, ident: Dictionary, group: String, nation := "") -> void:
	if route.is_empty() or houses.has(route):
		return
	routes.append(route)
	houses[route] = ident
	groups[route] = group
	nations[route] = nation
	events[route] = []


func index(w: GameWorld) -> void:
	if _world == w.get_instance_id() and _week == w.week and _count == w.events.size():
		return
	_world = w.get_instance_id()
	_week = w.week
	_count = w.events.size()
	routes.clear()
	houses.clear()
	groups.clear()
	nations.clear()
	events.clear()
	var first := w.league_short() if w.is_president() and not w.plays_ufc() else Promotions.top_short()
	var top := Promotions.ident_of_name(w, first + " 1")
	_add(Promotions.series_route(top), top, "top")
	var entry := I18n.in_world("Contender Series")
	_add(entry, Promotions.ident_of_name(w, entry + " 1"), "top")
	for league: String in Leagues.KINDS:
		_add(Leagues.short_of(league), Promotions._league_ident(league), "top")
	var data := DataDB.mma()
	var continents: Dictionary = data.get("continental", {})
	for code: String in continents:
		var ident := Promotions.circuit_ident(code)
		_add(Promotions.series_route(ident), ident, "continental")
	var national: Dictionary = data.get("national_promos", {})
	for code: String in continents:
		for nation: String in national:
			if nation.begins_with("_") or Promotions.circuit_of_nation(nation) != code:
				continue
			for pr: Array in national[nation]:
				var route := String(pr[0])
				_add(route, Promotions.ident_of_name(w, route + " 1"), code, nation)
	var historic := RealWorld.historic_promos()
	for nation: String in historic:
		for value: Variant in historic[nation]:
			var route := String(value)
			_add(route, Promotions.ident_of_name(w, route + " 1"), "past", nation)
	for ev: FightEvent in w.events.values():
		var idn := Promotions.identity(w,ev)
		var route := Promotions.series_route(idn)
		if route.is_empty():
			continue
		_add(route, idn, "top" if idn.key in ["org","reality","rival"] else "other", ev.nation)
		# A identidade da noite prevalece sobre uma identificação textual aproximada.
		houses[route] = idn
		events[route].append(ev)


func resolve(w: GameWorld, route: String) -> Dictionary:
	if houses.has(route):
		return houses[route]
	for idn: Dictionary in houses.values():
		if idn.name == route:
			return idn
	return Promotions.ident_of_name(w,route + " 1")


func schedule(ident: Dictionary, week: int) -> Dictionary:
	var mine: Array = events.get(Promotions.series_route(ident),[])
	var next: Array = []
	var past: Array = []
	var names := {}
	for ev: FightEvent in mine:
		names[ev.name.rstrip("0123456789 ").strip_edges()] = true
		if ev.done:
			past.append(ev)
		elif ev.week >= week:
			next.append(ev)
	next.sort_custom(func(a: FightEvent,b: FightEvent): return a.week < b.week or (a.week == b.week and a.id < b.id))
	past.sort_custom(func(a: FightEvent,b: FightEvent): return a.week > b.week or (a.week == b.week and a.id > b.id))
	return {"mine":mine, "names":names, "next":next,"past":past, "lead":next.front() if not next.is_empty() else null}


static func main(w: GameWorld, ev: FightEvent) -> Bout:
	var choice: Bout
	if ev:
		for b: Bout in Card.bouts(w,ev):
			if b.status not in ["marcada","feita"] or w.fighter(b.a) == null or w.fighter(b.b) == null:
				continue
			if b.main_event:
				return b
			if not choice or Watch.title(b):
				choice = b
	return choice


## O denominador vem das súmulas fechadas ainda acessíveis. Uma noite antiga
## sem lutas guardadas não é tratada como uma série de decisões.
static func form(w: GameWorld, past: Array, weeks: int, division: String) -> Dictionary:
	var methods := {"KO":[], "FIN":[], "DEC":[], "other":[]}
	var previous := {"KO":0, "FIN":0, "DEC":0, "other":0}
	var benchmark := 0
	var athletes := {}
	var nights := {}
	var bouts := []
	var titles := 0
	var clips := []
	for ev: FightEvent in past:
		var age := w.week - ev.week
		if not ev.done or age < 0 or (weeks > 0 and age >= weeks*2):
			continue
		for b: Bout in Card.bouts(w,ev):
			if b.status != "feita" or b.result.is_empty() or (division != "" and b.division != division):
				continue
			var method := String(b.result.get("method",""))
			var kind := "KO" if method in ["KO","TKO"] else (method if methods.has(method) else "other")
			if weeks > 0 and age >= weeks:
				previous[kind] += 1
				benchmark += 1
				continue
			methods[kind].append(b.id)
			nights[ev.id] = true
			bouts.append(b.id)
			titles += int(Watch.title(b))
			if Reel.playable(w,b):
				clips.append(b.id)
			var win := int(b.result.get("winner_id",-1))
			for id: int in [b.a,b.b]:
				if w.fighter(id) == null:
					continue
				if not athletes.has(id):
					athletes[id] = {"id":id,"wins":0,"finishes":0,"appearances":0,"bouts":[]}
				var record: Dictionary = athletes[id]
				record.appearances += 1
				record.bouts.append(b.id)
				if win == id:
					record.wins += 1
					record.finishes += int(kind in ["KO","FIN"])
	var leaders := athletes.values()
	leaders.sort_custom(func(a: Dictionary,b: Dictionary):
		if a.wins != b.wins: return a.wins > b.wins
		if a.finishes != b.finishes: return a.finishes > b.finishes
		if a.appearances != b.appearances: return a.appearances < b.appearances
		return a.id < b.id)
	return {"methods":methods, "previous":previous, "benchmark":benchmark, "weeks":weeks, "leaders":leaders, "nights":nights.size(), "titles":titles, "clips":clips,"bouts":bouts}
