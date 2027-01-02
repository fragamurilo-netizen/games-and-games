extends RefCounted
## Reinado: um campeão, um cinturão e a fila de desafiantes. Cada defesa fica no corpo, e o tempo
## até a próxima luta é o que cura. Parte de um campeão de hoje ou de uma noite da história; nesse
## caso os desafiantes vêm na ordem em que apareceram de verdade.

const Roster := preload("res://scripts/systems/exhibition_roster.gd")
const Show := preload("res://scripts/systems/exhibition_show.gd")
const Night := preload("res://scripts/systems/fight_night.gd")
const Historic := preload("res://scripts/systems/historic_fights.gd")
const Store := preload("res://scripts/systems/mode_file.gd")
const FILE := "user://reinado_%s.sav"
const HALL := "user://reinados_%s.sav"
## Semanas até estar inteiro: as fixas e as que o desgaste soma. Campeões de verdade voltam em 24
## semanas na mediana, e um em cada nove passa do ano.
const HEAL := 9.0
const HEAL_WEAR := 26.0
## Quantas vezes dá para passar na frente do primeiro do ranking antes de surgir um interino.
const DODGES := 2
## Quem perdeu de você volta para a fila depois desta quantidade de defesas.
const REMATCH := 6
## Cada desafiante chega em fase um pouco melhor que o anterior, até este limite.
const FORM := 0.7
const FORM_MAX := 6.0
## A idade cobra a partir daqui. Os pesados duram mais.
const PRIME_END := 34
const PRIME_END_HEAVY := 36

var state := {}


static func file(pattern := FILE) -> String:
	return pattern % ("real" if AppSettings.world_real else "ficticio")


# --- Começo --------------------------------------------------------------------------------------

## Reinado de hoje: qualquer atleta assume o cinturão de uma organização.
static func create(champ: Fighter, org: String, run_seed: int):
	var run = new()
	run.state = {"v": 1, "kind": "hoje", "org": org, "div": champ.division, "seed": run_seed, "me": champ.to_dict().duplicate(true), "key": "",
		"since": [GameWorld.START.year, GameWorld.START.month, GameWorld.START.day], "age": champ.age(GameWorld.START.year, GameWorld.START.month)}
	run._open()
	return run


## Reinado que nasce de uma luta histórica vencida valendo cinturão.
static func from_history(row: Dictionary, side: int, w: GameWorld, run_seed: int):
	var b: Bout = w.bouts.values()[0]
	var f := w.fighter(b.a)
	var run = new()
	run.state = {"v": 1, "kind": "epoca", "org": "ufc", "div": row.div, "seed": run_seed, "me": f.to_dict().duplicate(true),
		"key": Historic.key_of(row.a if side == 0 else row.b), "ref": row.a if side == 0 else row.b,
		"since": [row.year, row.month, row.day], "age": w.age_of(f)}
	run._open()
	run.state.body = (w.get_meta(Night.BODIES, [{}, {}]) as Array)[0]
	run._tally(b.result)
	run.deal()
	return run


func _open() -> void:
	state.merge({"week": 0, "defs": 0, "log": [], "body": {}, "offers": [], "skipped": 0, "over": ""})
	if state.kind == "hoje":
		deal()


static func restore():
	var data := Store.read(file())
	if data.get("v") != 1 or not data.get("me") is Dictionary or not data.get("offers") is Array or not data.get("log") is Array:
		return null
	if (data.offers as Array).is_empty() and String(data.get("over", "")) == "":
		return null
	var run = new()
	run.state = data
	return run


func save() -> bool:
	return Store.write(file(), state)


static func forget() -> void:
	Store.erase(file())


# --- O campeão -----------------------------------------------------------------------------------

## Dia em que o reinado está, com mais `ahead` semanas.
func date(ahead := 0) -> Dictionary:
	var start := Time.get_unix_time_from_datetime_dict({"year": int(state.since[0]), "month": int(state.since[1]), "day": int(state.since[2])})
	return Time.get_date_dict_from_unix_time(start + (int(state.week) + ahead) * 604800)


func age(ahead := 0) -> int:
	return int(state.age) + int((int(state.week) + ahead) / 52.18)


## O campeão como está hoje: mais velho, e mais lento depois do auge.
func me(ahead := 0) -> Fighter:
	var f := Fighter.from_dict((state.me as Dictionary).duplicate(true))
	f.birth_year -= age(ahead) - int(state.age)
	var end := PRIME_END_HEAVY if f.division in ["M93", "M120"] else PRIME_END
	var past := maxi(0, age(ahead) - maxi(end, int(state.age)))
	if past > 0:
		for key: String in Fighter.ATTRS:
			f.attrs[key] = maxf(20.0, float(f.attrs[key]) - past * (1.7 if key in ["velocidade", "cardio", "queixo"] else 0.5))
	return f


## Quanto do corpo estará curado se a próxima luta for daqui a `weeks` semanas.
func rest(weeks: int) -> float:
	return clampf(weeks / (HEAL + HEAL_WEAR * Night.wear_of(state.body)), 0.0, 1.0)


func body_at(weeks: int) -> Dictionary:
	return {} if (state.body as Dictionary).is_empty() else Night.rested(state.body, rest(weeks))


# --- Os desafiantes ------------------------------------------------------------------------------

func deal() -> void:
	state.offers = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([state.seed, state.defs, state.week, "fila"])
	var least := 6 + roundi(13.0 * Night.wear_of(state.body))
	var waits := [least + rng.randi_range(9, 15), least + rng.randi_range(2, 5), least + rng.randi_range(20, 28)]
	var forced: bool = int(state.skipped) >= DODGES
	var people := _from_history(rng) if state.kind == "epoca" else []
	if people.is_empty():
		people = _from_ranking(rng)
	for n in mini(people.size(), 1 if forced else 3):
		var offer: Dictionary = people[n]
		if int(offer.get("weeks", 99)) > 60 or int(offer.get("weeks", 99)) < least:
			offer["weeks"] = waits[n]
			if offer.has("row"):
				_book_night(offer, least)
		else:
			offer["night"] = offer.row
		if forced:
			offer["tag"] = I18n.t("Campeão interino")
		state.offers.append(offer)


static func _weeks_to(day: String, from: String) -> int:
	return roundi((Time.get_unix_time_from_datetime_string(day) - Time.get_unix_time_from_datetime_string(from)) / 604800.0)


## Fora da data original, a luta entra no card de verdade mais próximo daquele mês.
func _book_night(offer: Dictionary, least: int) -> void:
	var now := date()
	var today := "%04d-%02d-%02d" % [now.year, now.month, now.day]
	var best := 9
	for row: Dictionary in Historic.rows():
		var weeks := _weeks_to(row.date, today) if row.numbered else -99
		if weeks >= least and absi(weeks - int(offer.weeks)) < best:
			best = absi(weeks - int(offer.weeks))
			offer["night"] = row.key
	if offer.has("night"):
		offer.weeks = _weeks_to(Historic.find(offer.night).date, today)


## Quem perdeu de você há pouco espera a vez.
func _recent() -> Array:
	return (state.log as Array).slice(-REMATCH).map(func(row: Dictionary) -> String: return row.foe)


func _from_ranking(rng: RandomNumberGenerator) -> Array:
	var mine := Fighter.from_dict(state.me).display_name()
	var recent := _recent()
	var list := []
	var rank := 0
	for f: Fighter in Roster.fighters(state.org, state.div).slice(0, 16):
		if f.display_name() == mine:
			continue
		rank += 1
		if f.display_name() not in recent:
			list.append([f, rank])
	if list.size() < 6:
		# Limpou a categoria: chegam os melhores das outras casas.
		var rest_of := []
		for code: String in Roster.orgs(state.div):
			if code != state.org:
				rest_of.append_array(Roster.fighters(code, state.div))
		rest_of.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.level() > b.level() if a.level() != b.level() else a.id < b.id)
		for f: Fighter in rest_of:
			if list.size() >= 12:
				break
			if f.display_name() not in recent and f.display_name() != mine:
				list.append([f, 0])
	if list.is_empty():
		return []
	var out := []
	# O primeiro da fila, alguém mais abaixo que aceita já, e o segundo nome, sem pressa.
	for at: int in [0, mini(rng.randi_range(3, 6), list.size() - 1), mini(rng.randi_range(1, 2), list.size() - 1)]:
		var f: Fighter = list[at][0]
		if out.any(func(o: Dictionary) -> bool: return int(o.card.id) == f.id):
			continue
		var place: int = list[at][1]
		out.append({"card": f.to_dict().duplicate(true), "key": "", "tag": I18n.t("%s do ranking") % Fmt.ordinal(place) if place > 0 else Roster.org_name(Roster.org_of(f))})
	return out


## Os próximos nomes da história da categoria, na ordem em que apareceram.
func _from_history(_rng: RandomNumberGenerator) -> Array:
	var now := date()
	var today := "%04d-%02d-%02d" % [now.year, now.month, now.day]
	var recent := _recent().slice(-2)
	var out := []
	var seen := {state.ref: true}
	for row: Dictionary in Historic.rows():
		if row.date <= today or row.div != state.div or row.open or not row.belt:
			continue
		for side in 2:
			var ref: String = row.a if side == 0 else row.b
			if seen.has(ref) or Historic.full_name(ref) in recent:
				continue
			seen[ref] = true
			var w := Night.create(0, 1, hash([ref, row.date]), false)
			w.event_counters.merge(Roster.world().event_counters, true)
			var f := Historic.athlete(w, ref, row, row.ra if side == 0 else row.rb)
			f.id = 1
			out.append({"card": f.to_dict().duplicate(true), "key": Historic.key_of(ref), "tag": I18n.t("Desafiante de %d") % int(row.year), "row": row.key,
				"weeks": _weeks_to(row.date, today)})
			if out.size() == 3:
				return out
	return out


func foe(n: int) -> Fighter:
	var offer: Dictionary = state.offers[n]
	var f := Fighter.from_dict((offer.card as Dictionary).duplicate(true))
	if not offer.has("row"):
		# Os elencos de hoje são de janeiro de 2027. Lutando depois disso, ele também envelheceu.
		var day := date(int(offer.weeks))
		f.birth_year -= maxi(0, int(_weeks_to("%04d-%02d-%02d" % [day.year, day.month, day.day], "2027-01-04") / 52.18))
	var form := minf(FORM_MAX, int(state.defs) * FORM)
	for key: String in Fighter.ATTRS:
		f.attrs[key] = minf(99.0, float(f.attrs[key]) + form)
	return f


## Mundo com o campeão e os desafiantes, para os retratos da tela.
func gallery() -> Array:
	var w := Night.create(0, 1, int(state.seed), false)
	w.event_counters.merge(Roster.world().event_counters, true)
	var people := [me()]
	var keys := [state.key]
	for n in state.offers.size():
		people.append(foe(n))
		keys.append(state.offers[n].key)
	for i in people.size():
		people[i].id = 900 + i
		w.fighters[900 + i] = people[i]
	Historic.remember(w, keys, people)
	if state.org == "ufc":
		w.champions[state.div] = 900
	return [w, people]


# --- A defesa ------------------------------------------------------------------------------------

func card_for(n: int) -> GameWorld:
	var offer: Dictionary = state.offers[n]
	var run_seed := hash([state.seed, state.defs, n, offer.weeks])
	var show := Show.plan(state.org)
	show["rounds"] = 5
	show["belt"] = true
	if state.defs > 0 or state.kind == "epoca":
		show["arena"] = posmod(run_seed, Show.ARENAS.size())
	var w := Show.create(show, 1, run_seed)
	var b: Bout = w.bouts.values()[0]
	var pair: Array[Fighter] = [me(offer.weeks), foe(n)]
	pair[1].division = pair[0].division
	Show.book(w, b, pair, show)
	# Quem entra com o cinturão é o campeão deste reinado, seja quem for o do mundo.
	b.result = {"winner_id": b.a}
	Show.crown(w, b)
	b.result = {}
	Historic.remember(w, [state.key, offer.key], [w.fighter(b.a), w.fighter(b.b)])
	var row: Dictionary = Historic.find(offer.night) if offer.has("night") else {}
	if not row.is_empty():
		var ev: FightEvent = w.events.values()[0]
		ev.name = row.event
		ev.city = row.city
		ev.nation = row.nation
		ev.venue = row.size
		w.event_counters["_arena"] = row.venue
	w.set_meta(Night.START, {"corpo": [body_at(offer.weeks), {}], "rixa": 0.0})
	w.set_meta(&"oferta", n)
	return w


## Registra a defesa. Empate mantém o cinturão, como na vida real.
func record(w: GameWorld) -> bool:
	var b: Bout = w.bouts.values()[0]
	if b.status != "feita" or state.over != "":
		return false
	var n := int(w.get_meta(&"oferta"))
	var offer: Dictionary = state.offers[n]
	var winner := int(b.result.get("winner", -1))
	state.week += int(offer.weeks)
	var when := date()
	state.log.append({"foe": w.fighter(b.b).display_name(), "nation": w.fighter(b.b).nation, "how": String(b.result.get("detail", "")), "method": String(b.result.method),
		"round": int(b.result.get("round", 5)), "time": float(b.result.get("time", 0.0)), "won": winner == 0, "draw": winner < 0, "y": when.year, "m": when.month})
	state.skipped = 0 if n == 0 else int(state.skipped) + 1
	state.body = (w.get_meta(Night.BODIES, [{}, {}]) as Array)[0]
	_tally(b.result)
	if winner == 1:
		_end("perdeu")
		return false
	state.defs += 1
	deal()
	return true


func _tally(res: Dictionary) -> void:
	var r: Dictionary = state.me.rec
	var winner := int(res.get("winner", -1))
	var how: String = {"KO": "ko", "TKO": "ko", "FIN": "sub", "DEC": "dec"}.get(String(res.get("method", "")), "")
	if winner < 0 or how == "":
		r["nc" if res.get("method", "") == "SR" else "d"] = int(r.get("nc" if res.get("method", "") == "SR" else "d", 0)) + 1
		return
	var end := "w" if winner == 0 else "l"
	r[end] = int(r.get(end, 0)) + 1
	r[how + "_" + end] = int(r.get(how + "_" + end, 0)) + 1
	var run := int(state.me.get("streak", 0))
	state.me["streak"] = (maxi(run, 0) + 1) if winner == 0 else (mini(run, 0) - 1)


## Entrega o cinturão sem perder.
func leave() -> void:
	_end("parou")


func _end(how: String) -> void:
	state.over = how
	state.offers = []
	var now := date()
	var rows := hall()
	rows.append({"name": Fighter.from_dict(state.me).display_name(), "div": state.div, "defs": int(state.defs), "from": [state.since[0], state.since[1]],
		"to": [now.year, now.month], "how": how, "mine": true})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.defs > b.defs)
	Store.write(file(HALL), {"rows": rows.slice(0, 60)})


# --- Comparação ----------------------------------------------------------------------------------

static func hall() -> Array:
	var rows: Variant = Store.read(file(HALL)).get("rows", [])
	return rows if rows is Array else []


## Os maiores reinados da história da categoria e os seus, do maior para o menor.
static func longest(div: String, count := 8) -> Array:
	var out := hall().filter(func(row: Dictionary) -> bool: return row.div == div)
	var fights := History.fights()
	for reign: Dictionary in (History.doc().get("linhagem", {}) as Dictionary).get(div, []):
		var n: int = (reign.get("def", []) as Array).size()
		if n < 1:
			continue
		var at: int = int(reign.luta) if reign.get("luta") != null else int(reign.def[0])
		out.append({"name": Historic.full_name(fights[at].a), "div": div, "defs": n, "from": fights[at].d, "mine": false})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.defs != b.defs:
			return a.defs > b.defs
		return int(a.from[0]) * 12 + int(a.from[1]) < int(b.from[0]) * 12 + int(b.from[1]))
	return out.slice(0, count)


## Em que lugar este reinado está entre os maiores da categoria.
func place() -> int:
	var better := 1
	for row: Dictionary in longest(state.div, 400):
		if not row.mine and int(row.defs) > int(state.defs):
			better += 1
	return better
