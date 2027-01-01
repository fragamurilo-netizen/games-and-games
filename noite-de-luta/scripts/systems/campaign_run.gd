extends RefCounted
## A chamada. O contrato, o elenco e o resultado pertencem à campanha.
## O motor recebe uma exibição de uma luta, com fichas descartáveis.
const Night := preload("res://scripts/systems/fight_night.gd")
const Show := preload("res://scripts/systems/exhibition_show.gd")
const Store := preload("res://scripts/systems/mode_file.gd")
const FILE := "user://campanha.sav"
const PHASES := ["opening", "offer", "camp", "weigh", "fight", "after", "recap", "end"]
const TITLES := ["Circuito regional", "A seletiva", "Estreia", "A rivalidade", "Top 10", "Eliminatória", "Pelo cinturão", "Primeira defesa"]
const LEVEL := [60, 64, 66, 69, 72, 75, 79, 81]
const PAY := [750, 2500, 12000, 18000, 32000, 65000, 185000, 320000]
const REACH := [650, 4800, 13000, 26000, 52000, 97000, 220000, 380000]
const ARENAS := [[17, 28], [1, 1], [1, 16], [18, 3], [15, 13], [20, 21], [0, 2], [16, 0]]
const TRAIN := [
	["maos", "potencia", "chutes", "movimentacao", "velocidade"],
	["clinch", "queda", "por_cima", "por_baixo", "finalizacao"],
	["defesa", "def_queda", "def_finalizacao", "cardio", "qi"],
	["cardio", "coracao"],
]
const KEYS := ["strike", "grapple", "defense", "recover"]
const SPORTS := ["boxe", "muay_thai", "wrestling", "bjj", "kickboxing", "sambo", "mma"]
const STOPPAGES := ["KO", "TKO", "FIN"]

var state := {}
var recovered := false
var _file := FILE


static func prospect(run_seed: int, division: String, school: String, nation := "BRA") -> Fighter:
	if DataDB.division(division).is_empty() or not DataDB.fight_nations().has(nation) or not Styles.bases().has(school):
		return null
	var w := GameWorld.new()
	w.rng.seed = hash([run_seed, division, school, nation])
	var f := FighterGenerator.make(w, division, 64., 23, false, nation, school)
	# Promessa do circuito estadual, com a mesma experiência nas diferentes bases.
	f.record = {"w": 3, "l": 0, "d": 0, "nc": 0, "ko_w": 1, "sub_w": 1, "dec_w": 1, "ko_l": 0, "sub_l": 0, "dec_l": 0}
	f.streak = 3
	f.condition = 100.
	f.popularity = 3.
	f.wear = 0.
	f.potential = maxf(f.potential, 88.)
	return f


static func create(mine: Fighter, run_seed: int, path := FILE):
	if mine == null or DataDB.division(mine.division).is_empty():
		return null
	var run = new()
	run._file = path
	run.state = {"v": 1, "seed": run_seed, "me": mine.to_dict().duplicate(true), "stage": 0, "phase": "opening",
		"fans": 350, "cash": 0, "week": 1, "fatigue": 0., "rivalry": 0, "signed": false, "rank": 0,
		"choice": "", "selected": -1, "camp": -1, "log": [], "ending": "", "losses": 0,
		"nemesis": {}, "holder": {}, "foes": [], "offers": []}
	run._offers()
	return run


func title() -> String:
	return I18n.t(TITLES[state.stage])


func hero() -> Fighter:
	return Fighter.from_dict(state.me.duplicate(true))


func options() -> Array:
	return state.offers.duplicate(true)


func opponent(index: int) -> Fighter:
	if index not in [0, 1]:
		return null
	return Fighter.from_dict(state.foes[index].duplicate(true))


func rival() -> Fighter:
	return opponent(maxi(0, state.selected))


func event() -> Dictionary:
	return state.offers[maxi(0, state.selected)].duplicate(true)


static func _shift(f: Fighter, keys: Array, by: float) -> void:
	for key: String in keys:
		f.attrs[key] = clampf(f.a(key) + by, 18., 99.)


func _new_foe(w: GameWorld, i: int) -> Fighter:
	var stage: int = state.stage
	var level := float(LEVEL[stage]) + 1.5 * i - mini(3, 2 * state.losses)
	var school := String(SPORTS[(state.seed + stage + i * 3 + state.log.size()) % SPORTS.size()])
	var foe := FighterGenerator.make(w, state.me.div, level, w.rng.randi_range(24, 33), false, "", school)
	if stage == 6:
		foe.titles_won = 1
		foe.title_defenses = w.rng.randi_range(1, 4)
	return foe


func _returning(row: Dictionary) -> Fighter:
	var f := Fighter.from_dict(row.duplicate(true))
	# O adversário também treinou na passagem de um capítulo para outro.
	_shift(f, Fighter.ATTRS, maxf(0., float(LEVEL[state.stage]) - f.level()))
	return f


func _offers() -> void:
	var stage: int = state.stage
	var prior: Dictionary = state.log.back() if not state.log.is_empty() else {}
	var retry: bool = prior.get("stage", -1) == stage and prior.get("result", "") != "win"
	var last := rival() if retry else null
	var w := GameWorld.new()
	w.rng.seed = hash([state.seed, stage, state.log.size()])
	var f := hero()
	w.fighters[f.id] = f
	w.next_id = f.id + 1
	state.foes = []
	state.offers = []
	for i in 2:
		var foe: Fighter
		if stage == 6 and not state.holder.is_empty():
			# O cinturão tem um único dono, a escolha é a data da disputa.
			foe = _returning(state.holder)
		elif retry and (i == 0 or prior.result in ["draw", "nc"]):
			foe = last
		elif stage in [3, 7] and i == 0 and not state.nemesis.is_empty():
			foe = _returning(state.nemesis)
		else:
			foe = _new_foe(w, i)
		if stage == 6:
			state.holder = foe.to_dict().duplicate(true)
		var name := foe.display_name()
		var rematch: bool = state.log.any(func(row: Dictionary) -> bool: return row.rival == name)
		state.foes.append(foe.to_dict().duplicate(true))
		state.offers.append(_offer(i == 1, rematch))


func _offer(risk: bool, rematch: bool) -> Dictionary:
	var stage: int = state.stage
	var weeks := (4 if risk else 10) if stage >= 5 else (2 if risk else 8)
	# Uma rivalidade em alta vale mais quando os dois voltam a se enfrentar.
	var buzz: float = 1. + state.rivalry * .004 if rematch else 1.
	var reach := roundi(REACH[stage] * (1.55 if risk else 1.) * buzz)
	var pay := roundi(PAY[stage] * (1.45 if risk else 1.) * (1. + minf(state.fans / 1000000., .5)))
	var arena: int = ARENAS[stage][int(risk)]
	var city := I18n.t(Show.ARENAS[arena][1])
	var short := I18n.t("Substituição") if risk else I18n.t("Camp completo")
	var desc := I18n.t("A vaga abriu agora. Mais exposição, menos tempo para treinar.") if risk else I18n.t("Oito semanas para ajustar o jogo e descansar.")
	if not risk and weeks == 10:
		desc = I18n.t("Dez semanas para estudar o adversário e chegar em forma.")
	if rematch:
		short = I18n.t("Revanche de última hora") if risk else I18n.t("Revanche")
	if stage == 6:
		short = I18n.t("Adiantar a disputa") if risk else I18n.t("Manter a data")
		desc = I18n.t("O card de Nova York perdeu a atração principal. Sua luta pode ocupar a vaga.") if risk else I18n.t("Dez semanas de preparação antes de viajar a Las Vegas.")
	var event_name := "%s Fight Night %d" % [Promotions.top_name(), 280 + state.log.size() * 4]
	var comp := "ufc:fn"
	if stage == 0:
		event_name = I18n.t("Circuito regional") + " · " + city
		comp = "regional"
	elif stage == 1:
		event_name = I18n.t("Seletiva") + " · " + Promotions.top_name()
		comp = "ufc:dwcs"
	elif stage >= 6 or (risk and stage >= 3):
		event_name = "%s %d" % [Promotions.top_name(), 340 + state.log.size() * 2]
		comp = "ufc"
	return {"title": short, "desc": desc, "effect": I18n.t("%d semanas · US$ %d garantidos") % [weeks, pay],
		"risk": risk, "weeks": weeks, "pay": pay, "fans": reach, "event": event_name, "comp": comp, "arena": arena,
		"city": city, "rounds": 5 if stage >= 5 else 3, "belt": stage >= 6, "rematch": rematch}


func choose(index: int) -> bool:
	if state.phase != "offer" or index not in [0, 1]:
		return false
	state.selected = index
	state.phase = "camp"
	return true


func camps() -> Array:
	var out := []
	var offer := event()
	var efforts := [18., 21., 11., -23.]
	var names := [I18n.t("Boxe e chutes"), I18n.t("Quedas e chão"), I18n.t("Defesa e fôlego"), I18n.t("Recuperação")]
	var desc := [I18n.t("Mãos, potência, chutes, movimentação e velocidade."),
		I18n.t("Clinch, quedas, controle, guarda e finalização."),
		I18n.t("Defesa em pé, contra quedas e chaves, cardio e leitura."),
		I18n.t("Cardio, coração e descanso. Menos carga nos treinos.")]
	var gain := 3 if offer.risk else 4
	for i in 4:
		var fatigue := clampf(float(state.fatigue) - 3. * offer.weeks + efforts[i] + (9. if offer.risk else 0.), 0., 100.)
		out.append({"key": KEYS[i], "title": names[i], "desc": desc[i], "fatigue": fatigue,
			"effect": I18n.t("+%d no foco · %d%% de desgaste") % [gain if i != 3 else 2, roundi(fatigue)]})
	return out


func train(index: int) -> bool:
	if state.phase != "camp" or index not in range(4):
		return false
	state.camp = index
	state.fatigue = camps()[index].fatigue
	var f := hero()
	var risk: bool = event().risk
	# Base técnica que fica entre lutas. O bônus de preparação só entra no card.
	_shift(f, Fighter.ATTRS, 1. if risk else 1.1)
	_shift(f, TRAIN[index], 2. if index == 3 else (3. if risk else 4.))
	state.me = f.to_dict().duplicate(true)
	state.week += event().weeks
	state.phase = "weigh"
	return true


func advance(choice := "") -> bool:
	match state.phase:
		"opening":
			state.phase = "offer"
		"weigh":
			if choice not in ["heat", "respect"]:
				return false
			state.choice = choice
			state.rivalry = clampi(state.rivalry + (24 if choice == "heat" else -8), 0, 100)
			if choice == "respect":
				state.fatigue = maxf(0., state.fatigue - 6.)
			state.phase = "fight"
		"after":
			state.phase = "recap"
		"recap":
			var last: Dictionary = state.log.back()
			if state.losses >= 3 or (last.result == "win" and state.stage == 7):
				state.ending = "cut" if state.losses >= 3 else "defended"
				state.phase = "end"
			else:
				# O tempo entre cartões é distinto do prazo da proposta.
				# Só se treina depois de cumprir o descanso da luta anterior.
				var weeks := int(last.get("rest", 0))
				state.week += weeks
				state.fatigue = maxf(0., state.fatigue - weeks * 1.4)
				var next: int = state.stage
				if last.result == "win":
					next += 1
				elif last.result == "loss" and state.stage >= 6:
					next -= 1
				# Na repetição, _offers precisa da ficha com o cartel atualizado.
				state.stage = next
				_offers()
				state.selected = -1
				state.camp = -1
				state.choice = ""
				state.phase = "opening"
		_:
			return false
	return true


func card_for() -> GameWorld:
	if state.phase != "fight":
		return null
	var show := event()
	var mine := hero()
	var foe := rival()
	_shift(mine, TRAIN[state.camp], 2. if show.risk else 4.)
	_shift(mine, ["cardio", "velocidade", "defesa"], -.135 * state.fatigue)
	mine.condition = maxf(55., 100. - state.fatigue * .4)
	var w := Night.create(0, 1, hash([state.seed, state.log.size(), state.stage, state.selected]), false)
	w.week = state.week
	var ev: FightEvent = w.events.values()[0]
	var site: Array = Show.ARENAS[show.arena]
	ev.week = state.week
	ev.city = site[1]
	ev.nation = site[2]
	ev.venue = site[3]
	ev.tier = mini(2, state.stage)
	ev.kind = "dwcs" if state.stage == 1 else ""
	ev.ppv = show.comp == "ufc"
	ev.name = show.event
	w.event_counters["_arena"] = Show.arena_name(show.arena)
	w.event_counters["_palco"] = 1 if state.stage < 2 else 2
	var b: Bout = w.bouts.values()[0]
	var pair: Array[Fighter] = [mine, foe]
	if not Night.replace_pair(w, b, pair, show.rounds):
		return null
	b.title = show.belt
	if b.title:
		w.champions[b.division] = b.a if state.stage == 7 else b.b
	# A transmissão lê o lugar real dos dois. O restante da divisão não
	# participa desta exibição e por isso não tem ficha no mundo da luta.
	var ranked := []
	ranked.resize(15)
	ranked.fill(-1)
	if state.rank > 0:
		ranked[state.rank - 1] = b.a
	var challenger: int = [0, 0, 0, 14, 8, 2, 0, 1][state.stage]
	if challenger > 0:
		ranked[challenger - 1] = b.b
	w.rankings[b.division] = ranked
	b.press = {"k": "provocar" if state.choice == "heat" else "respeito"}
	var limit := float(DataDB.division(mine.division)["limit_kg"])
	b.weigh = {"kg": [limit, snappedf(limit - .1, .1)], "limit": limit}
	w.set_meta(&"campanha", _ticket())
	return w


func _ticket() -> Array:
	return [state.seed, state.log.size(), state.stage, state.selected, state.camp, state.choice, state.me.face]


static func _score(f: Fighter, result: String, method: String) -> void:
	var code := String({"win": "w", "loss": "l", "draw": "d", "nc": "nc"}[result])
	f.record[code] += 1
	if code in ["w", "l"]:
		var key := "ko_" if method in ["KO", "TKO"] else ("sub_" if method == "FIN" else "dec_")
		f.record[key + code] += 1
		f.streak = maxi(1, f.streak + 1) if code == "w" else mini(-1, f.streak - 1)
	elif code == "d":
		f.streak = 0


func record(w: GameWorld) -> bool:
	if state.phase != "fight" or w == null or w.get_meta(&"campanha", []) != _ticket() or w.bouts.size() != 1:
		return false
	var b: Bout = w.bouts.values()[0]
	if b.status != "feita" or not b.result.get("method") is String or b.result.get("winner_id") not in [b.a, b.b, -1]:
		return false
	var show := event()
	var method := String(b.result.method)
	if method.is_empty() or ((method in ["EMP", "NC", "SR"]) != (b.result.winner_id == -1)):
		return false
	var won: bool = b.result.winner_id == b.a
	var lost: bool = b.result.winner_id == b.b
	var result := "win" if won else ("loss" if lost else ("nc" if method in ["NC", "SR"] else "draw"))
	var mine := hero()
	var foe := rival()
	_score(mine, result, method)
	_score(foe, "loss" if won else ("win" if lost else result), method)
	var stage: int = state.stage
	var bonus := 0
	if won:
		state.losses = 0
		if stage == 1:
			state.signed = true
		if stage == 6:
			mine.titles_won += 1
			state.holder = {}
		if stage == 7:
			mine.title_defenses += 1
		state.rank = [0, 0, 0, 14, 8, 1, -1, -1][stage]
		bonus = show.pay
		if method in STOPPAGES:
			bonus += 50000 if stage >= 2 else 500
	elif lost:
		state.losses += 1
		if stage == 7:
			foe.titles_won += 1
		elif stage == 6:
			foe.title_defenses += 1
		if stage >= 6:
			state.rank = 1 if stage == 7 else 4
		elif state.rank > 0:
			state.rank = mini(15, state.rank + 2)
	elif result == "draw":
		state.losses = 0
	state.foes[state.selected] = foe.to_dict().duplicate(true)
	if stage == 1 or (not state.nemesis.is_empty() and state.nemesis.face == foe.face_seed):
		state.nemesis = state.foes[state.selected].duplicate(true)
	if show.belt and (stage == 6 and not won or stage == 7 and lost):
		state.holder = state.foes[state.selected].duplicate(true)
	var fans := roundi(show.fans * (1. if won else (.35 if result == "draw" else .12))
		* (1.35 if state.choice == "heat" else 1.) * (1.2 if show.rematch else 1.))
	state.fans += fans
	state.cash += show.pay + bonus
	var absorbed := 0
	var stats: Array = b.result.get("stats", [])
	if stats.size() == 2:
		absorbed = int(stats[1].get("sig_land", 0))
	var fatigue := 11. + 2. * int(b.result.get("round", b.rounds)) + minf(19., absorbed * .16)
	var rest := 6 + mini(6, absorbed / 16) + (4 if show.belt else 0)
	if lost and method in ["KO", "TKO"]:
		fatigue += 12.
		rest = maxi(16, rest)
	state.fatigue = clampf(state.fatigue + fatigue, 0., 100.)
	mine.popularity = minf(99., 3. + 14. * log(1. + state.fans / 4000.))
	state.me = mine.to_dict().duplicate(true)
	state.log.append({"stage": stage, "rival": foe.display_name(), "result": result, "method": method, "decision": String(b.result.get("detail", "")),
		"round": int(b.result.get("round", b.rounds)), "time": float(b.result.get("time", 0.)), "choice": state.choice, "camp": state.camp,
		"pay": show.pay + bonus, "bonus": bonus, "fans": fans, "rank": state.rank, "event": show.event, "week": state.week, "rematch": show.rematch, "rest": rest})
	state.phase = "after"
	return true


static func _valid_fighter(card: Variant, division: String) -> bool:
	if not card is Dictionary or card.get("div") != division or not card.get("attrs") is Array or card.attrs.size() != Fighter.ATTRS.size():
		return false
	for key in ["first", "last", "base", "nation"]:
		if not card.get(key) is String:
			return false
	for key in ["hist", "traits", "marks", "st", "cv", "snaps"]:
		if not card.get(key) is Array:
			return false
	for key in ["am", "lk0", "contract", "inj", "train"]:
		if not card.get(key) is Dictionary:
			return false
	if not card.get("id") is int or not card.get("face") is int or not card.get("look") is Dictionary or not card.get("rec") is Dictionary:
		return false
	for value in card.attrs:
		if not (value is int or value is float) or not is_finite(value) or value < 0 or value > 100:
			return false
	for key: String in Fighter.new().record:
		if not card.rec.get(key) is int or card.rec[key] < 0:
			return false
	return true


static func _valid(data: Dictionary) -> bool:
	if data.get("v") != 1 or data.get("phase") not in PHASES or data.get("choice") not in ["", "heat", "respect"]:
		return false
	for key in ["stage", "seed", "week", "fans", "cash", "rank", "rivalry", "losses", "selected", "camp"]:
		if not data.get(key) is int:
			return false
	if data.stage not in range(TITLES.size()) or data.rank not in range(-1, 16) or data.losses not in range(4):
		return false
	if data.cash < 0 or data.fans < 0 or data.week < 1 or data.rivalry not in range(101):
		return false
	if not data.get("fatigue") is float or not is_finite(data.fatigue) or data.fatigue < 0. or data.fatigue > 100.:
		return false
	if not data.get("signed") is bool or data.get("ending") not in ["", "cut", "defended"] or not data.get("log") is Array:
		return false
	var phase: int = PHASES.find(data.phase)
	if (data.ending != "") != (data.phase == "end") or (phase >= 5 and data.log.is_empty()):
		return false
	if (data.selected not in ([0, 1] if phase >= 2 else [-1])) or (data.camp not in (range(4) if phase >= 3 else [-1])):
		return false
	if (data.choice != "") != (phase >= 4):
		return false
	if not data.get("me") is Dictionary or not data.me.get("div") is String or DataDB.division(data.me.div).is_empty():
		return false
	if not data.get("offers") is Array or data.offers.size() != 2 or not data.get("foes") is Array or data.foes.size() != 2:
		return false
	for key in ["me", "nemesis", "holder"]:
		if not data.get(key) is Dictionary:
			return false
		if (key == "me" or not data[key].is_empty()) and not _valid_fighter(data[key], data.me.div):
			return false
	for i in 2:
		if not _valid_fighter(data.foes[i], data.me.div):
			return false
		var offer: Variant = data.offers[i]
		if not offer is Dictionary or not offer.get("arena") is int or not offer.get("rounds") is int or not Show.valid(offer):
			return false
		for key in ["title", "desc", "effect", "event", "city"]:
			if not offer.get(key) is String:
				return false
		for key in ["risk", "rematch", "belt"]:
			if not offer.get(key) is bool:
				return false
		for key in ["pay", "fans", "weeks"]:
			if not offer.get(key) is int or offer[key] < 1:
				return false
		if offer.belt != (data.stage >= 6) or offer.rounds != (5 if data.stage >= 5 else 3):
			return false
	if data.phase == "end" and ((data.ending == "cut") != (data.losses == 3) or (data.ending == "defended" and data.stage != 7)):
		return false
	for row in data.log:
		if not row is Dictionary or row.get("result") not in ["win", "loss", "draw", "nc"] or row.get("choice") not in ["heat", "respect"]:
			return false
		for key in ["stage", "week", "pay", "round", "fans", "rank", "bonus", "camp"]:
			if not row.get(key) is int:
				return false
		for key in ["rival", "method", "decision", "event"]:
			if not row.get(key) is String:
				return false
		if not row.get("rest", 0) is int or row.get("rest", 0) < 0:
			return false
		if row.stage not in range(TITLES.size()) or row.camp not in range(4) or not row.get("rematch") is bool or not row.get("time") is float:
			return false
	return true


func save() -> bool:
	if not _valid(state):
		return false
	# A cópia anterior fica intacta se o arquivo principal já estava danificado.
	var old := Store.read(_file)
	if _valid(old) and not Store.write(_file + ".bak", old):
		return false
	if not Store.write(_file, state):
		return false
	recovered = false
	return true


static func restore(path := FILE):
	var data := Store.read(path)
	var backup := not _valid(data)
	if backup:
		data = Store.read(path + ".bak")
		if not _valid(data):
			return null
	var run = new()
	run._file = path
	run.state = data
	run.recovered = backup
	return run


static func forget(path := FILE) -> void:
	Store.erase(path)
	Store.erase(path + ".bak")
