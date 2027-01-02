class_name Calendar
extends RefCounted
## Calendário: a Liga Global faz uma noite a cada duas semanas; o circuito continental, uma
## por semana, girando entre os continentes; os eventos regionais, três por semana e mais um a cada duas, nos
## países que mais formam lutadores. Montado com dez semanas de antecedência.

const AHEAD := 11
const CONT_ORDER := ["CONMEBOL", "UEFA", "CONCACAF", "UEFA", "AFC", "CONMEBOL", "CONCACAF", "UEFA", "CAF", "AFC", "OFC", "UEFA"]


static func ensure_events(w: GameWorld) -> void:
	for wk in range(w.week, w.week + AHEAD):
		if w.calendar_weeks.has(wk):
			continue
		w.calendar_weeks.append(wk)
		if ufc_calendar(w):
			_ufc(w, wk)
		elif wk % 2 == 0:
			_lgc(w, wk)
		if Promotions.dwcs_week(w, wk):
			Promotions.dwcs_event(w, wk)
		Rival.make_event(w, wk)
		if Houses.active(w):
			# Cada organização com o próprio número de noites por ano, mais a praça local da semana.
			Houses.calendar(w, wk)
			_regional(w, wk, true)
			Leagues.calendar(w, wk)
			continue
		_continental(w, wk)
		for i in 3:
			if i == 2 and RealWorld.is_real(w) and _tour(w, wk):
				continue
			_regional(w, wk, i == 0)
		# As ligas rivais (Leagues): a Zenith a cada quatro semanas e a temporada da VFL.
		Leagues.calendar(w, wk)
		# Uma quarta praça quinzenal. A turnê pula marcas já presentes na semana.
		if wk % 2 == 1:
			if not RealWorld.is_real(w) or not _tour(w, wk, true):
				_regional(w, wk)
	# Semanas antigas saem da lista (o calendário só precisa do que vem pela frente).
	w.calendar_weeks = w.calendar_weeks.filter(func(x: int) -> bool: return x >= w.week - 1)


## Numeração dos eventos: o número que cada série tinha na semana 0 da carreira e quanto ela
## anda por semana. As lutas de antes do jogo (PastFights) contam para trás a partir daqui.
## Carreiras antigas (sem a marca `_v`) seguem com a numeração curta de antes.
const NUM_V := 2
const CONT_START := {"UEFA": 380, "CONMEBOL": 200, "CONCACAF": 200, "AFC": 200, "CAF": 110, "OFC": 110}


static func start_num(w: GameWorld, kind: String, key: String = "") -> int:
	# Presidente que veio do empresário (RoleSwap): a organização é o próprio UFC e as noites
	# seguem a numeração dele, também nas de antes do jogo.
	if (kind == "ppv" or kind == "fn") and (ufc_calendar(w) or int(w.event_counters.get("_heir", 0)) == 1):
		kind = "ufc_" + kind
	var v2 := int(w.event_counters.get("_v", 1)) >= NUM_V
	match kind:
		"lgc":
			return 300 if v2 else 40
		"ppv":
			return 150 if v2 else 40
		"fn":
			return 150 if v2 else 10
		"ufc_ppv":
			return 336 if ufc_calendar(w) else 340
		"ufc_fn":
			# Dallas abre a série de 2027 após o Fight Night 295.
			# https://www.sherdog.com/organizations/Ultimate-Fighting-Championship-UFC-2/recent-events/1
			return 296 if ufc_calendar(w) else 262
		"cont":
			# Mundo real: a numeração de verdade da casa (CW, Jungle Fight, LFA, Brave).
			var real := RealOrgs.number_of(Promotions.circuit_name(key)) if RealOrgs.active() else 0
			if real > 0:
				return real - 1
			return int(CONT_START.get(key, 200)) if v2 else 20
	return (125 + int(abs(hash(key)) % 40)) if v2 else 15


static func rate(kind: String, key: String = "") -> float:
	match kind:
		"lgc":
			return 0.5
		"ppv", "fn", "ufc_ppv", "ufc_fn":
			return 0.25
		"cont":
			return float(CONT_ORDER.count(key)) / float(CONT_ORDER.size())
	return 0.125


## O número da série numa semana qualquer (0 ou menos: a série ainda não era numerada).
static func num_at(w: GameWorld, kind: String, key: String, wk: int) -> int:
	return start_num(w, kind, key) + int(floor(float(wk) * rate(kind, key)))


static func _next_num(w: GameWorld, key: String, start: int) -> int:
	var n := int(w.event_counters.get(key, start)) + 1
	w.event_counters[key] = n
	return n


static func _new_event(w: GameWorld, wk: int, tier: int, name: String, city: String, nation: String, slots: int) -> FightEvent:
	var e := FightEvent.new()
	e.id = w.new_id()
	e.week = wk
	e.tier = tier
	e.name = MirrorBrands.mask(name) if MirrorWorld.is_mirror(w) else name
	e.city = city
	e.nation = nation
	e.slots = slots
	w.events[e.id] = e
	return e


## Datas, sedes e blocos de https://www.ufc.com.br/events e /events?page=1 (15/12/2026).
## Semana da carreira -> cidade, país, numerado, hora das preliminares e do
## card principal em Brasília, presença de preliminares iniciais.
## Os atletas e as disputas são os da carreira. A semana zero está em recesso.
const UFC_OPENING := {
	1: ["Dallas", "USA", false, 19, 22, false],
	2: ["Las Vegas", "USA", false, 19, 22, false],
	3: ["Toronto", "CAN", true, 20, 22, true],
	4: ["Sydney", "AUS", false, 20, 22, false],
	5: ["Cleveland", "USA", false, 19, 22, false],
	6: ["Orlando", "USA", true, 20, 22, false],
	7: ["Las Vegas", "USA", false, 19, 22, false],
	8: ["Las Vegas", "USA", false, 19, 22, false],
	11: ["Nagoya", "JPN", false, 20, 23, false],
}
## Nas demais datas o calendário é simulado. Um numerado por mês e um extra em
## outubro. O primeiro sábado de cada janela mantém as sedes tradicionais na data.
const UFC_WINDOWS := [21, 17, 17, 14, 12, 9, 7, 4, 1, 1, 8, 8]


static func ufc_calendar(w: GameWorld) -> bool:
	# A marca nasce na geração do mundo. Nunca renumera as noites de um save antigo.
	return Promotions.expanded(w)


## A turnê do UFC como ela é desde 2023: sete noites em cada dez nos Estados Unidos, quatro em cada dez em Las Vegas, e as
## outras praças uma vez por ano, quase sempre no mesmo mês (170 noites de 2023 a 2026, docs/COMPORTAMENTO_REAL.md).
## Mês → [chance no ano, cidade, país]. Cada linha ocupa um sábado livre do mês.
const TURNE := {
	2: [[0.35, "Cidade do México", "MEX"], [0.3, "Riad", "KSA"]],
	3: [[1.0, "Londres", "ENG"]],
	4: [[0.45, "Winnipeg", "CAN"]],
	5: [[0.35, "Macau", "CHN"], [0.35, "Perth", "AUS"]],
	6: [[0.5, "Baku", "AZE"], [0.25, "Riad", "KSA"]],
	7: [[0.75, "Abu Dhabi", "UAE"], [0.25, "Londres", "ENG"]],
	8: [[0.5, "Xangai", "CHN"], [0.25, "Singapura", "SGP"], [0.25, "Belgrado", "SRB"]],
	9: [[1.0, "Paris", "FRA"], [0.25, "Perth", "AUS"]],
	10: [[0.75, "Rio de Janeiro", "BRA"], [0.6, "Vancouver", "CAN"]],
	11: [[0.45, "Doha", "QAT"], [0.3, "São Paulo", "BRA"], [0.25, "Macau", "CHN"]],
	12: [[0.3, "Riad", "KSA"]],
}
## As numeradas fora da casa: mês → praças, uma por ano, com a chance de cada uma. O que sobra é Las Vegas.
const TURNE_NUMERADA := {
	1: [[0.28, "Rio de Janeiro", "BRA"], [0.3, "Toronto", "CAN"]],
	2: [[0.75, "Sydney", "AUS"], [0.15, "Houston", "USA"]],
	3: [[0.25, "Miami", "USA"]],
	4: [[0.85, "Miami", "USA"]],
	5: [[0.28, "Rio de Janeiro", "BRA"], [0.3, "Montreal", "CAN"], [0.25, "Newark", "USA"]],
	6: [[0.5, "Newark", "USA"], [0.22, "Vancouver", "CAN"]],
	8: [[0.3, "Chicago", "USA"], [0.25, "Filadélfia", "USA"], [0.25, "Perth", "AUS"]],
	9: [[0.2, "Los Angeles", "USA"]],
	10: [[0.8, "Salt Lake City", "USA"]],
}
const CIDADES_EUA := ["Nashville", "Kansas City", "San Antonio", "Seattle", "Atlanta", "Denver", "Tampa", "Houston", "Austin", "Dallas", "Boston",
	"Sacramento", "Oklahoma City", "Louisville", "Charlotte", "Jacksonville", "Chicago", "Filadélfia"]


## Uma noite do UFC na semana `wk`: {"city", "nation", "ppv"}, ou vazio na folga. Só depende da semente, então o mundo sabe
## onde vai lutar meses antes de o card existir (Ritmo.casas).
static func noite(w: GameWorld, wk: int) -> Dictionary:
	if wk <= 0 or Vida.holiday(wk):
		return {}
	if UFC_OPENING.has(wk):
		var o: Array = UFC_OPENING[wk]
		return {"city": String(o[0]), "nation": String(o[1]), "ppv": bool(o[2])}
	var date := GameWorld.date_of(wk, 5)
	var m := int(date.month)
	var d := int(date.day)
	var offset := d - int(UFC_WINDOWS[m - 1])
	var abu := m == 10 and d >= 22 and d <= 28
	var ppv := (offset >= 0 and offset < 7) or abu
	# Folgas entre eventos e recesso de fim de ano.
	if (m == 1 and d <= 9) or (m == 12 and d >= 18):
		return {}
	if m in [2, 3, 4, 5, 7, 8, 10, 11] and offset >= 7 and offset < 14:
		return {}
	var city: Array = []
	if (ppv and m in [7, 11]) or abu or (m == 9 and d >= 12 and d <= 18):
		city = Vida.ufc_city(w, wk, ppv)
	if city.is_empty():
		city = _praca(w, wk, m, d, int(date.year), ppv)
	return {"city": String(city[0]), "nation": String(city[1]), "ppv": ppv}


static func _praca(w: GameWorld, wk: int, m: int, d: int, year: int, ppv: bool) -> Array:
	var pick := absi(hash([w.seed, wk, "ufc"]))
	if ppv:
		var roll := float(absi(hash([w.seed, year, m, "numerada"])) % 1000) / 1000.0
		for it: Array in TURNE_NUMERADA.get(m, []):
			roll -= float(it[0])
			if roll < 0.0:
				return [it[1], it[2]]
		return ["Las Vegas", "USA"]
	# Os sábados comuns do mês, em ordem: cada praça que sai no ano pega um deles.
	var open: Array = []
	for day in range(1, 32):
		if (day - d) % 7 != 0 or day > 31:
			continue
		var off := day - int(UFC_WINDOWS[m - 1])
		if (off >= 0 and off < 7) or (m in [2, 3, 4, 5, 7, 8, 10, 11] and off >= 7 and off < 14) or (m == 10 and day >= 22 and day <= 28) or (m == 9 and day >= 12 and day <= 18) or (m == 12 and day >= 18):
			continue
		open.append(day)
	var i := 0
	for it: Array in TURNE.get(m, []):
		var roll := float(absi(hash([w.seed, year, m, String(it[1]), "turne"])) % 1000) / 1000.0
		if roll >= float(it[0]) or open.is_empty():
			continue
		var at: int = open.pop_at(absi(hash([w.seed, year, m, i, "sábado"])) % open.size())
		i += 1
		if at == d:
			return [it[1], it[2]]
	return ["Las Vegas", "USA"] if (pick >> 12) % 100 < 72 else [CIDADES_EUA[pick % CIDADES_EUA.size()], "USA"]


static func _ufc(w: GameWorld, wk: int) -> void:
	var n := noite(w, wk)
	if n.is_empty():
		return
	var ppv := bool(n.ppv)
	var ev := _new_event(w, wk, 2, Promotions.event_name(w, wk, ppv), String(n.city), String(n.nation), 13 if ppv else 12)
	ev.ppv = ppv


static func _lgc(w: GameWorld, wk: int) -> void:
	var cities: Array = DataDB.mma()["lgc_cities"]
	var c: Array = cities[w.rng.randi_range(0, cities.size() - 1)]
	var home := w.user_team()
	if w.is_president() and wk % 16 == 0 and home != null and home.city != "":
		# De tempos em tempos a organização luta em casa.
		c = [home.city, home.nation]
	if w.is_president():
		# A organização do jogador: numeradas com pay-per-view a cada quatro semanas.
		var e := _new_event(w, wk, 2, Org.event_name(w, wk), String(c[0]), String(c[1]), 11 if Org.is_ppv_week(wk) else 10)
		e.ppv = Org.is_ppv_week(wk)
		return
	# Recesso de fim de ano: o UFC não faz evento entre o Natal e o Ano-Novo.
	if Vida.holiday(wk):
		return
	# O UFC: numeradas (pay-per-view) a cada quatro semanas e Fight Night nas outras. As datas
	# fixas do ano (Semana Internacional em Las Vegas, Abu Dhabi, Nova York) são numeradas; quase
	# metade das Fight Nights é na casa, em Las Vegas.
	var fx := Vida.fixed_of(wk)
	var ppv := wk % 4 == 0 or (not fx.is_empty() and bool(fx[6]))
	var sede := Vida.ufc_city(w, wk, ppv)
	if not sede.is_empty():
		c = sede
	var e2 := _new_event(w, wk, 2, Promotions.event_name(w, wk, ppv), String(c[0]), String(c[1]), 12 if ppv else 11)
	e2.ppv = ppv


## Onde o circuito continental monta a noite: quase sempre nos mercados grandes da região (o
## Condor FC vive no Brasil e na Argentina, o Imperium na Inglaterra e na Polônia), um terço das
## vezes na sede, e de vez em quando no país da academia do jogador.
static func _continental(w: GameWorld, wk: int) -> void:
	var confed: String = CONT_ORDER[wk % CONT_ORDER.size()]
	var name := String((DataDB.mma()["continental"] as Dictionary).get(confed, "Circuito Continental"))
	var cd: Dictionary = (DataDB.mma().get("circuits", {}) as Dictionary).get(confed, {})
	var fn: Dictionary = DataDB.fight_nations()
	var nations: Array = []
	var ws: Array = []
	var total := 0.0
	for code in fn:
		if String(DataDB.nation(code).get("confed", "")) == confed:
			nations.append(code)
			ws.append(pow(float((fn[code] as Dictionary).get("w", 1.0)), 1.3))
			total += float(ws[-1])
	var casa := String(cd.get("casa", ""))
	if casa != "":
		if not nations.has(casa):
			nations.append(casa)
			ws.append(0.0)
		ws[nations.find(casa)] = float(ws[nations.find(casa)]) + total * 0.5
	var home := Development.local_nation(w)
	if nations.has(home):
		ws[nations.find(home)] = float(ws[nations.find(home)]) + total * 0.2
	var nat: String = nations[maxi(0, RngUtil.weighted_index(w.rng, ws))] if not nations.is_empty() else "USA"
	var city := _city(w, nat)
	if nat == casa and String(cd.get("sede", "")) != "" and w.rng.randf() < 0.6:
		city = String(cd["sede"])
	if RealOrgs.active():
		var spot := RealOrgs.pick_city(name, hash([w.seed, wk, "cidade-real"]))
		if not spot.is_empty():
			city = String(spot[0])
			nat = String(spot[1])
	var n := _next_num(w, name, start_num(w, "cont", confed))
	_new_event(w, wk, 1, "%s %d" % [name, n], city, nat, int(cd.get("card", 8)))


## Uma das três datas visita as casas que a distribuição por país quase
## nunca sorteava. As grandes praças ganham datas extras. As outras duas
## seguem a população e a cidade do empresário.
static func _tour(w: GameWorld, wk: int, extra := false) -> bool:
	var stops: Array = []
	var promos: Dictionary = DataDB.mma().get("national_promos", {})
	for nat: String in promos:
		if nat.begins_with("_"):
			continue
		for row: Array in promos[nat]:
			var name := MirrorBrands.real_name(String(row[0])) if MirrorWorld.is_mirror(w) else String(row[0])
			var e := RealOrgs.of_name(name)
			if e.is_empty() or e.get("historica", false) or not e.has("numero"):
				continue
			stops.append([name, nat, row[1], int(e.numero)])
	if stops.is_empty():
		return false
	var index := posmod(wk - floori((wk + 1) / 3.0) + w.seed, stops.size())
	var slot: Array = stops[index]
	if extra:
		index = posmod(index + int(stops.size() / 2), stops.size())
		slot = stops[index]
	elif wk % 3 == 1:
		var featured := ["KSW", "Oktagon MMA", "ACA", "RIZIN"]
		var wanted: String = featured[posmod(floori(wk / 3.0), featured.size())]
		for stop: Array in stops:
			if stop[0] == wanted:
				slot = stop
				break
	for offset in stops.size():
		var name := String(slot[0])
		var duplicate := false
		for ev: FightEvent in events_in_week(w, wk):
			if Promotions._series(ev) == (MirrorBrands.name_of(name) if MirrorWorld.is_mirror(w) else name):
				duplicate = true
				break
		if not duplicate:
			var venue := RealOrgs.pick_city(name, hash([w.seed, wk, name]))
			var city := String(venue[0] if not venue.is_empty() else slot[2])
			var nation := String(venue[1] if not venue.is_empty() else slot[1])
			var num := _next_num(w, name, int(slot[3]) - 1)
			_new_event(w, wk, 0, "%s %d" % [name, num], city, nation, 8 if name in ["KSW", "Oktagon MMA", "ACA", "RIZIN"] else 6)
			return true
		slot = stops[(index + offset + 1) % stops.size()]
	return false


## Uma das noites regionais, metade das vezes, é no país da academia do
## jogador: o regional é onde o amador da casa estreia.
static func _regional(w: GameWorld, wk: int, local: bool = false) -> void:
	var nat := FighterGenerator.pick_nation(w.rng, false)
	if local:
		var home := Development.local_nation(w)
		if home != "" and w.rng.randf() < 0.5:
			nat = home
	var city := _city(w, nat)
	# Os países grandes do MMA têm as promoções deles, numeradas há anos e quase sempre na sede
	# (sorteio próprio: o sorteio do mundo anda igual).
	var promos: Array = (DataDB.mma().get("national_promos", {}) as Dictionary).get(nat, [])
	if RealWorld.is_real(w) and not promos.is_empty():
		var used := {}
		for ev: FightEvent in events_in_week(w, wk):
			used[Promotions._series(ev)] = true
		promos = promos.filter(func(row: Array) -> bool: return not used.has(row[0]))
	if not promos.is_empty():
		var r := RandomNumberGenerator.new()
		r.seed = hash([w.seed, wk, nat, city, "promo"])
		var pr: Array = promos[r.randi_range(0, promos.size() - 1)]
		if r.randf() < 0.65:
			city = String(pr[1])
		var pkey := String(pr[0])
		var start := int(pr[3]) + int(floor(float(wk) * 0.25))
		if RealWorld.is_real(w) and RealOrgs.number_of(pkey) > 0:
			start = RealOrgs.number_of(pkey)
		var pn := _next_num(w, pkey, start - 1)
		_new_event(w, wk, 0, "%s %d" % [pkey, pn], city, nat, 6)
		return
	var pats: Array = DataDB.mma()["regional_patterns"]
	var key := String(pats[abs(hash(city)) % pats.size()]).format({"c": city})
	var n := _next_num(w, key, start_num(w, "reg", key) + w.rng.randi_range(0, 3))
	_new_event(w, wk, 0, "%s %d" % [key, n], city, nat, 6)


static func _city(w: GameWorld, nat: String) -> String:
	var cities: Array = DataDB.cities(nat)
	if cities.is_empty():
		return DataDB.nation_name(nat)
	return String((cities[w.rng.randi_range(0, mini(cities.size() - 1, 9))] as Array)[0])


static func events_in_week(w: GameWorld, wk: int) -> Array:
	var out: Array = []
	for e: FightEvent in w.events.values():
		if e.week == wk:
			out.append(e)
	out.sort_custom(func(a: FightEvent, b: FightEvent) -> bool: return a.tier > b.tier)
	return out


## Eventos futuros com vaga numa camada, entre as semanas `from` e `to`. As noites das ligas
## rivais ficam de fora: quem marca as lutas delas é a própria liga (Leagues).
static func open_events(w: GameWorld, tier: int, from: int, to: int) -> Array:
	var out: Array = []
	for e: FightEvent in w.events.values():
		if e.tier == tier and e.week >= from and e.week <= to and not e.done and e.bouts.size() < e.slots and not Leagues.is_league_event(e):
			out.append(e)
	out.sort_custom(func(a: FightEvent, b: FightEvent) -> bool: return a.week < b.week)
	return out
