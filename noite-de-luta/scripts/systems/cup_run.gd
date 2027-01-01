extends RefCounted
## Modo Competição: um torneio inteiro fora da carreira.
##   "gp"         Grand Prix eliminatório de 4, 8 ou 16 atletas
##   "temporada"  seis atletas, todos contra todos, com bônus por definir a luta e final
## O Grand Prix também cabe numa noite só: o corpo vai de uma luta para a outra, e quem sai moído
## demais dá lugar a um reserva, como nos torneios dos anos 90.
## O estado é um dicionário simples, gravado a cada luta.

const Roster := preload("res://scripts/systems/exhibition_roster.gd")
const Show := preload("res://scripts/systems/exhibition_show.gd")
const Night := preload("res://scripts/systems/fight_night.gd")
const Store := preload("res://scripts/systems/mode_file.gd")
## Um torneio por mundo: trocar o Mundo real pelas ligas fictícias não mistura os nomes.
const FILE := "user://competicao_%s.sav"
const HISTORY := "user://competicoes_%s.sav"
const SIZES := [4, 8, 16]
const LEAGUE_SIZE := 6
## Numa noite só: quanto do corpo volta entre uma luta e outra, e a partir de que desgaste o médico
## não libera. Perto de um vencedor em cada seis para por aí.
const BREAK := 0.22
const UNFIT := 0.60
const RESERVES := 2
## Todas as organizações juntas.
const WORLD := "mundo"

var state := {}
var _cards: Dictionary[int, Fighter] = {}


static func file(pattern := FILE) -> String:
	return pattern % ("real" if AppSettings.world_real else "ficticio")


## Os melhores do peso, já com o atleta do jogador dentro.
static func field(org: String, division: String, count: int, mine: Fighter) -> Array:
	var pool := []
	if org == WORLD:
		for code: String in Roster.orgs(division):
			pool.append_array(Roster.fighters(code, division))
		pool.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.level() > b.level() if a.level() != b.level() else a.id < b.id)
	else:
		pool = Roster.fighters(org, division).duplicate()
	var out := []
	for f: Fighter in pool:
		if out.size() >= count:
			break
		if mine == null or f.display_name() != mine.display_name():
			out.append(f)
	if mine != null:
		if out.size() >= count:
			out.pop_back()
		out.append(mine)
	out.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.level() > b.level() if a.level() != b.level() else a.id < b.id)
	return out


## Quem espera no vestiário: os próximos do peso que ficaram fora da chave.
static func reserves(org: String, division: String, field_of: Array) -> Array:
	var taken := field_of.map(func(f: Fighter) -> String: return f.display_name())
	return field(org, division, field_of.size() + RESERVES + 1, null).filter(func(f: Fighter) -> bool: return f.display_name() not in taken).slice(0, RESERVES)


static func create(format: String, field_of: Array, mine: Fighter, show: Dictionary, run_seed: int, one_night := false, waiting := []):
	var run = new()
	var cards := []
	var me := -1
	for i in field_of.size():
		var f: Fighter = field_of[i]
		cards.append(f.to_dict().duplicate(true))
		if f == mine:
			me = i
	run.state = {"v": 1, "format": format, "seed": run_seed, "show": show.duplicate(), "me": me, "cards": cards,
		"division": (field_of[0] as Fighter).division, "stages": []}
	if one_night and format == "gp":
		run.state.merge({"night": true, "bodies": {}, "swaps": [], "reserves": waiting.map(func(f: Fighter) -> Dictionary: return f.to_dict().duplicate(true))})
	if format == "gp":
		run.state.stages.append(run._first_round())
	else:
		run.state.stages.append_array(run._round_robin())
	return run


static func restore():
	var data := Store.read(file())
	if data.get("v") != 1 or not data.get("cards") is Array or not data.get("stages") is Array or not Show.valid(data.get("show")):
		return null
	var people: int = data.cards.size() + (data.get("reserves", []) as Array).size()
	for stage: Array in data.stages:
		for m: Dictionary in stage:
			if int(m.a) not in range(people) or int(m.b) not in range(people):
				return null
	var run = new()
	run.state = data
	return run


func save() -> bool:
	return Store.write(file(), state)


static func forget() -> void:
	Store.erase(file())


## Cabeças de chave: o primeiro só cruza com o segundo na final.
func _first_round() -> Array:
	var order := [0]
	while order.size() < state.cards.size():
		var next := []
		for seat: int in order:
			next.append(seat)
			next.append(order.size() * 2 - 1 - seat)
		order = next
	return _pairs(order)


func _pairs(order: Array) -> Array:
	var out := []
	for i in order.size() / 2:
		out.append({"a": order[i * 2], "b": order[i * 2 + 1]})
	return out


## Cinco rodadas de três lutas, pelo método do círculo.
func _round_robin() -> Array:
	var ring := range(state.cards.size())
	var stages := []
	for n in ring.size() - 1:
		var stage := []
		for i in ring.size() / 2:
			stage.append({"a": ring[i], "b": ring[ring.size() - 1 - i]})
		stages.append(stage)
		ring.insert(1, ring.pop_back())
	return stages


## Os reservas vêm depois dos inscritos na numeração.
func fighter(i: int) -> Fighter:
	if not _cards.has(i):
		var n: int = state.cards.size()
		_cards[i] = Fighter.from_dict(state.cards[i] if i < n else state.reserves[i - n])
	return _cards[i]


func one_night() -> bool:
	return bool(state.get("night", false))


## O que o atleta traz no corpo para a próxima luta da noite.
func body(i: int) -> Dictionary:
	return (state.get("bodies", {}) as Dictionary).get(i, {})


## Quem o médico tirou antes desta fase, e quem entrou: [[fora, dentro], ...].
func swaps(at: int) -> Array:
	return (state.get("swaps", []) as Array).filter(func(row: Array) -> bool: return int(row[2]) == at)


## A fase aberta: a primeira com luta por fazer.
func stage() -> int:
	for i in state.stages.size():
		if (state.stages[i] as Array).any(func(m: Dictionary) -> bool: return not m.has("w")):
			return i
	return state.stages.size() - 1


func stage_name(i: int) -> String:
	if state.format == "temporada":
		return I18n.t("Final") if i >= LEAGUE_SIZE - 1 else I18n.t("Rodada %d") % (i + 1)
	match (state.stages[i] as Array).size() if i < state.stages.size() else state.cards.size() >> (i + 1):
		1: return I18n.t("Final")
		2: return I18n.t("Semifinal")
		4: return I18n.t("Quartas de final")
	return I18n.t("Oitavas de final")


func stage_total() -> int:
	if state.format == "temporada":
		return LEAGUE_SIZE
	return roundi(log(state.cards.size()) / log(2.0))


func finished() -> bool:
	return champion() >= 0


func champion() -> int:
	if state.stages.size() < stage_total():
		return -1
	var last: Dictionary = state.stages[-1][0]
	return int(last.get("w", -1))


## A próxima luta do jogador na fase aberta. Vazio quando ele já lutou, caiu ou só assiste.
func mine() -> Dictionary:
	for m: Dictionary in state.stages[stage()]:
		if not m.has("w") and state.me in [m.a, m.b]:
			return m
	return {}


func alive(i: int) -> bool:
	if state.format == "temporada":
		return true
	for s: Array in state.stages:
		for m: Dictionary in s:
			if i in [m.a, m.b] and m.has("w") and int(m.w) != i:
				return false
	return true


func is_final(m: Dictionary) -> bool:
	return state.stages.size() == stage_total() and state.stages[-1][0] == m


## A noite de uma luta. O jogador entra sempre no canto vermelho.
func card_for(m: Dictionary) -> GameWorld:
	var show: Dictionary = state.show.duplicate()
	var final := is_final(m)
	show["belt"] = final
	if final and not one_night():
		show["rounds"] = 5
	var w := Show.create(show, 1, hash([state.seed, state.stages.size(), stage(), m.a, m.b]))
	var red: int = m.a if state.me != m.b else m.b
	var blue: int = m.b if red == m.a else m.a
	var pair: Array[Fighter] = [fighter(red), fighter(blue)]
	Show.book(w, w.bouts.values()[0], pair, show)
	w.set_meta(&"canto", red)
	if one_night():
		w.set_meta(Night.START, {"corpo": [body(red), body(blue)]})
	return w


## Registra a luta encerrada e abre a fase seguinte quando a atual acaba.
func record(m: Dictionary, w: GameWorld) -> void:
	var b: Bout = w.bouts.values()[0]
	if b.status != "feita" or m.has("w"):
		return
	var red := int(w.get_meta(&"canto"))
	var blue: int = m.b if red == m.a else m.a
	var winner := int(b.result.get("winner_id", -1))
	m["method"] = String(b.result.method)
	m["round"] = int(b.result.get("round", b.rounds))
	m["time"] = float(b.result.get("time", 0.0))
	m["draw"] = winner < 0
	if winner >= 0:
		m["w"] = red if winner == b.a else blue
	elif state.format == "temporada" and not is_final(m):
		m["w"] = -1
	else:
		# Mata-mata não termina empatado: vale quem acertou mais golpes significativos.
		var stats: Array = b.result.stats
		m["w"] = red if float(stats[0].get("sig_land", 0)) >= float(stats[1].get("sig_land", 0)) else blue
	if one_night():
		state.bodies[int(m.w)] = (w.get_meta(Night.BODIES, [{}, {}]) as Array)[0 if int(m.w) == red else 1]
	_advance()


## Os vencedores da fase, com o intervalo da noite já descansado. Por fase, no máximo o mais moído
## dá lugar a um reserva. O jogador sempre decide voltar.
func _through(last: Array) -> Array:
	var out := last.map(func(m: Dictionary) -> int: return int(m.w))
	if not one_night():
		return out
	var worst := -1
	var worn := UNFIT
	for i: int in out:
		state.bodies[i] = Night.rested(body(i), BREAK)
		if i != int(state.me) and Night.wear_of(body(i)) > worn:
			worn = Night.wear_of(body(i))
			worst = i
	var next: int = state.cards.size() + state.swaps.size()
	if worst >= 0 and next < state.cards.size() + state.reserves.size():
		state.swaps.append([worst, next, state.stages.size()])
		out[out.find(worst)] = next
	return out


func _advance() -> void:
	var last: Array = state.stages[-1]
	if state.stages.size() >= stage_total() or last.any(func(m: Dictionary) -> bool: return not m.has("w")):
		return
	if state.format == "gp":
		state.stages.append(_pairs(_through(last)))
	else:
		var top := table()
		state.stages.append([{"a": int(top[0].i), "b": int(top[1].i)}])


## Pontos da temporada: 3 pela vitória, 1 pelo empate e bônus por definir cedo.
static func points(m: Dictionary, i: int) -> int:
	if not m.has("w"):
		return 0
	if m.draw:
		return 1
	if int(m.w) != i:
		return 0
	return 3 + (maxi(1, 4 - int(m.round)) if m.method in ["KO", "TKO", "FIN"] else 0)


func table() -> Array:
	var rows := []
	for i in state.cards.size():
		rows.append({"i": i, "p": 0, "v": 0, "d": 0, "e": 0, "n": 0})
	for s in mini(state.stages.size(), LEAGUE_SIZE - 1):
		for m: Dictionary in state.stages[s]:
			if not m.has("w"):
				continue
			for i: int in [m.a, m.b]:
				var row: Dictionary = rows[i]
				row.p += points(m, i)
				if m.draw:
					row.e += 1
				elif int(m.w) == i:
					row.v += 1
					row.n += int(m.method in ["KO", "TKO", "FIN"])
				else:
					row.d += 1
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		for k: String in ["p", "v", "n"]:
			if a[k] != b[k]:
				return a[k] > b[k]
		return a.i < b.i)
	return rows


func simulate(m: Dictionary) -> void:
	var w := card_for(m)
	var b: Bout = w.bouts.values()[0]
	var e := Night.engine(w, b, false)
	Night.settle(w, b, e, e.run_all())
	record(m, w)


# --- Galeria ------------------------------------------------------------------------------------

static func history() -> Array:
	var rows: Variant = Store.read(file(HISTORY)).get("rows", [])
	return rows if rows is Array else []


## Guarda o campeão uma vez por torneio.
func celebrate() -> bool:
	if not finished() or state.get("saved", false):
		return false
	state["saved"] = true
	var rows := history()
	var won := champion()
	rows.push_front({"name": fighter(won).display_name(), "nation": fighter(won).nation, "division": state.division, "format": state.format,
		"night": one_night(), "size": state.cards.size(), "comp": Show.comp_name(state.show.comp), "mine": won == state.me, "at": int(Time.get_unix_time_from_system())})
	Store.write(file(HISTORY), {"rows": rows.slice(0, 40)})
	save()
	return true
