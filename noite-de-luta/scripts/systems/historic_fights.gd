extends RefCounted
## Lutas históricas: as 386 lutas da história do jogo, uma a uma, com a casa, o cartel e os atletas
## daquela noite. Cada luta tem dois lados, repetir o que aconteceu ou mudar a história, e três
## objetivos em cada um. Os fatos da noite vêm de data/world/lutas_historicas.json.

const Roster := preload("res://scripts/systems/exhibition_roster.gd")
const Night := preload("res://scripts/systems/fight_night.gd")
const Store := preload("res://scripts/systems/mode_file.gd")
const DATA := "res://data/world/lutas_historicas.json"
const FILE := "user://historicas_%s.sav"
const GOALS := 3
## Diferença máxima de nível entre os dois. Maior que isso, um dos lados viraria castigo.
const SPREAD := 7.0
## Nível de quem ainda luta hoje e não tem ficha da época: ninguém chega ao cinturão abaixo disto.
const CONTENDER := 81.0
const ROSTER_MIN := 76.0
## Golpes que dá para repetir de propósito. Os outros só aparecem no relato.
const BLOWS := ["chute alto", "joelhada", "cotoveladas", "chute giratório", "chutes nas pernas", "triângulo", "mata-leão", "guilhotina",
	"chave de braço", "kimura", "americana", "katagatame", "d'arce", "chave de joelho", "chave de pescoço"]

static var _sheet := {}
static var _rows: Array = []
static var _stamp := ""
static var _today := {}
static var _today_of := 0
static var _done := {}
static var _done_of := ""


# --- As lutas ------------------------------------------------------------------------------------

## Todas as lutas, da mais antiga para a mais nova, com os nomes do mundo escolhido.
static func rows() -> Array:
	var now := "%s:%s" % [AppSettings.world_real, MirrorWorld.active()]
	if _stamp == now and not _rows.is_empty():
		return _rows
	_stamp = now
	_rows = []
	_sheet = DataDB._load(DATA)
	var reigns := _reigns()
	var periods := History.eras()
	var fights := History.fights()
	var nights: Array = _sheet.get("lutas", [])
	for i in mini(nights.size(), fights.size()):
		_rows.append(_row(i, nights[i], fights[i], reigns.get(i, {}), periods))
	_rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.date < b.date if a.date != b.date else a.i < b.i)
	return _rows


static func _row(i: int, night: Dictionary, fight: Dictionary, reign: Dictionary, periods: Array) -> Dictionary:
	var day := String(night.d).split("-")
	var year := int(day[0])
	var kind := String(fight.k)
	var laps := int(fight.r)
	var clock := _seconds(String(night.get("t", "")))
	var belt := fight.has("c") and not night.has("outra")
	var rounds := 5 if belt or laps >= 4 else 3
	# Até 1998 a luta corria sem intervalo: o tempo de uma luta longa vira os rounds de hoje.
	var ending := (laps - 1) * 300 + clock if laps > 1 or clock <= 300 else clock
	if kind in ["dec", "e"]:
		ending = rounds * 300
	elif ending > 900:
		rounds = 5
	var era := 0
	for n in periods.size():
		if year >= int(periods[n].de):
			era = n
	var row := {"i": i, "key": "%s|%s|%s" % [night.d, fight.a, fight.b], "date": String(night.d), "year": year, "month": int(day[1]),
		"day": int(day[2]), "era": era, "div": String(fight.div), "open": String(fight.div) == "", "a": String(fight.a), "b": String(fight.b),
		"kind": kind, "rounds": rounds, "end": ending, "lap": maxi(1, ceili(ending / 300.0)), "blow": String(night.get("det", fight.get("det", ""))),
		"belt": belt, "interim": fight.has("int"), "vacant": fight.has("v"), "tour": fight.has("tor"), "behind": night.has("atras"),
		"feud": night.has("rixa"), "great": night.has("txt"), "reign": reign, "numbered": RegEx.create_from_string("^UFC \\d").search(String(night.ev)) != null,
		"event": RealBouts.shown_event(night.ev) if MirrorWorld.active() else String(night.ev).get_slice(": ", 0),
		"venue": "" if MirrorWorld.active() else String(night.loc), "city": String(night.cid), "nation": String(night.pais), "size": String(night.porte),
		"kg": night.get("kg", []), "ra": night.get("a", []), "rb": night.get("b", [])}
	if row.open:
		row.div = "M120"
	var text := String(night.get("txt", ""))
	if text == "" and not MirrorWorld.active():
		text = String(fight.get("nota", ""))
	row["story"] = I18n.t(text).format({"a": short_name(row.a), "b": short_name(row.b)}) if text != "" else ""
	return row


static func _seconds(clock: String) -> int:
	return int(clock.get_slice(":", 0)) * 60 + int(clock.get_slice(":", 1)) if clock.contains(":") else 300


## De que reinado cada luta faz parte: {luta: {"id", "won" (foi a conquista), "at" (qual defesa), "def"}}.
static func _reigns() -> Dictionary:
	var out := {}
	var tree: Dictionary = History.doc().get("linhagem", {})
	for div: String in tree:
		for reign: Dictionary in tree[div]:
			var defended: Array = reign.get("def", [])
			if reign.get("luta") != null:
				out[int(reign.luta)] = {"id": reign.id, "won": true, "at": -1, "def": defended.size()}
			for n in defended.size():
				out[int(defended[n])] = {"id": reign.id, "won": false, "at": n, "def": defended.size()}
	return out


static func find(key: String) -> Dictionary:
	for row: Dictionary in rows():
		if row.key == key:
			return row
	return {}


## As lutas de uma época, ou as maiores de todas quando `era` é -1, sempre da mais nova para a mais antiga.
static func list(era := -1, div := "") -> Array:
	var out := rows().filter(func(row: Dictionary) -> bool:
		return (row.great if era < 0 else row.era == era) and (div == "" or (row.div == div and not row.open)))
	out.reverse()
	return out


# --- Nomes ---------------------------------------------------------------------------------------

static func _name(ref: String) -> String:
	if ref.begins_with("N:"):
		return ref.substr(2).get_slice("|", 0)
	var sheet := History.legend(ref)
	return String(sheet.n) + " " + String(sheet.s)


static func full_name(ref: String) -> String:
	if MirrorWorld.active():
		return MirrorWorld.rival(_name(ref))
	return History.ref_name(ref)


static func short_name(ref: String) -> String:
	var shown := full_name(ref)
	if not ref.begins_with("N:") and bool(History.legend(ref).get("ff", false)) and not MirrorWorld.active():
		return String(History.legend(ref).s)
	var words := shown.split(" ", false)
	if words.size() < 2:
		return shown
	var tail := words[-1]
	if words.size() > 2 and (tail.trim_suffix(".") in ["Jr", "Junior", "Neto", "Filho"] or words[-2] in ["du", "dos", "da", "de", "St.", "Della", "Van"]):
		tail = words[-2] + " " + tail
	return tail


static func method_name(row: Dictionary) -> String:
	var how: String = {"ko": "Nocaute", "sub": "Finalização", "dec": "Decisão", "e": "Empate"}[row.kind]
	var text := I18n.t(how)
	if row.kind in ["ko", "sub"] and row.blow != "":
		text += " (%s)" % I18n.t(row.blow)
	return text


## "R5  3:10" do jeito que aparece na luta.
static func clock_text(total: float) -> String:
	var lap := maxi(1, ceili(total / 300.0))
	return "R%d  %s" % [lap, Fmt.elapsed(total - (lap - 1) * 300.0)]


# --- Objetivos -----------------------------------------------------------------------------------

## Os três objetivos de um lado: [{"text", "kind", "value"}]. Lado 0 repete a história, 1 muda.
static func goals(row: Dictionary, side: int) -> Array:
	var stoppage: bool = row.kind in ["ko", "sub"]
	if side == 1 or row.kind == "e":
		var first := {"text": I18n.t("Acerte mais golpes"), "kind": "land", "value": 0}
		if stoppage:
			var at := I18n.t("Passe de %s") % Fmt.elapsed(row.end) if int(row.end) < 300 \
				else I18n.t("Passe de %s do %dº round") % [Fmt.elapsed(row.end - (int(row.lap) - 1) * 300.0), int(row.lap)]
			first = {"text": at, "kind": "pass", "value": int(row.end)}
		return [first, {"text": I18n.t("Vença a luta"), "kind": "win", "value": 0},
			{"text": I18n.t("Antes dos juízes"), "kind": "stop", "value": 0}]
	var out := [{"text": I18n.t("Vença a luta"), "kind": "win", "value": 0}]
	match String(row.kind):
		"ko": out.append({"text": I18n.t("Por nocaute"), "kind": "ko", "value": 0})
		"sub": out.append({"text": I18n.t("Por finalização"), "kind": "sub", "value": 0})
		_: out.append({"text": I18n.t("Na decisão"), "kind": "dec", "value": 0})
	if not stoppage:
		out.append({"text": I18n.t("Nos três cartões"), "kind": "cards", "value": 0})
	elif int(row.lap) == 1:
		var minutes := clampi(ceili(row.end / 60.0), 1, 5)
		if minutes >= 5:
			out.append({"text": I18n.t("No primeiro round"), "kind": "until", "value": 300})
		else:
			out.append({"text": I18n.t("Em até %s") % Fmt.plural(minutes, "minuto", "minutos"), "kind": "until", "value": minutes * 60})
	else:
		out.append({"text": I18n.t("No %dº round") % int(row.lap), "kind": "round", "value": int(row.lap)})
	return out


static func _family(method: String) -> String:
	return {"KO": "ko", "TKO": "ko", "FIN": "sub", "DEC": "dec"}.get(method, "e")


## O resultado da luta contra um objetivo. O jogador está sempre no córner vermelho.
static func met(goal: Dictionary, res: Dictionary) -> bool:
	var won := int(res.get("winner", -1)) == 0
	var how := _family(String(res.get("method", "")))
	var total := (int(res.get("round", 1)) - 1) * 300.0 + float(res.get("time", 0.0))
	match String(goal.kind):
		"win": return won
		"ko", "sub", "dec": return won and how == goal.kind
		"stop": return won and how in ["ko", "sub"]
		"until": return won and how in ["ko", "sub"] and total <= float(goal.value)
		"round": return won and how in ["ko", "sub"] and int(res.round) == int(goal.value)
		"cards": return won and how == "dec" and String(res.get("detail", "")).contains("unânime")
		"pass": return won or total > float(goal.value)
		"land":
			var stats: Array = res.get("stats", [])
			return stats.size() == 2 and int(stats[0].get("sig_land", 0)) > int(stats[1].get("sig_land", 0))
	return false


## Durante a luta: 1 já cumprido, -1 perdido, 0 em aberto.
static func live(goal: Dictionary, lap: int, clock: float, mine: Dictionary, other: Dictionary) -> int:
	var total := (lap - 1) * 300.0 + clock
	match String(goal.kind):
		"until": return -1 if total > float(goal.value) else 0
		"round": return -1 if lap > int(goal.value) else 0
		"pass": return 1 if total > float(goal.value) else 0
		"land": return 1 if int(mine.get("sig_land", 0)) > int(other.get("sig_land", 0)) else 0
	return 0


## Igual em tudo: mesmo jeito, mesmo round e o mesmo golpe, quando dá para repetir.
static func exact(row: Dictionary, side: int, res: Dictionary) -> bool:
	if side != 0 or int(res.get("winner", -1)) != 0 or _family(String(res.get("method", ""))) != row.kind:
		return false
	if row.kind == "dec":
		return true
	return int(res.round) == int(row.lap) and (row.blow not in BLOWS or String(res.get("detail", "")).contains(row.blow))


# --- A noite -------------------------------------------------------------------------------------

## O round em que a luta foi decidida, se dá para abrir a luta nele. 0 quando acabou cedo.
static func late_round(row: Dictionary) -> int:
	var lap := int(row.rounds) if row.kind in ["dec", "e"] else int(row.lap)
	return lap if lap >= 3 else 0


## A noite pronta para o palco. `late` abre no round decisivo, com os anteriores já disputados.
static func night(row: Dictionary, side: int, late := false, take := 0) -> GameWorld:
	var w := Night.create(0, 1, hash([row.key, side, late, take]), false)
	var roster := Roster.world()
	if roster != null:
		w.event_counters.merge(roster.event_counters, true)
	var ev: FightEvent = w.events.values()[0]
	ev.name = row.event
	ev.city = row.city
	ev.nation = row.nation
	ev.venue = row.size
	ev.tier = 2
	ev.ppv = row.numbered
	w.event_counters["_arena"] = row.venue
	w.event_counters["_palco"] = 2 if int(row.year) >= 2001 and row.size != "ginasio" else 1
	var b: Bout = w.bouts.values()[0]
	b.rounds = row.rounds
	b.division = row.div
	var refs := [row.a, row.b] if side == 0 else [row.b, row.a]
	var tallies := [row.ra, row.rb] if side == 0 else [row.rb, row.ra]
	var pair: Array[Fighter] = []
	var keys := []
	for i in 2:
		var f := athlete(w, refs[i], row, tallies[i])
		f.id = b.a if i == 0 else b.b
		w.fighters[f.id] = f
		keys.append(_legend_key(refs[i]))
		pair.append(f)
	_even(pair)
	remember(w, keys, pair)
	if row.belt:
		b.title = true
		w.champions[b.division] = _holder(row, b, side)
	var start := {"rixa": 0.6 if row.feud else 0.0}
	if (row.kg as Array).size() == 2:
		start["kg"] = [float(row.kg[side]), float(row.kg[1 - side])]
	if int(row.year) < 2001:
		start["regras"] = {"ground_knees": true}
	if late and late_round(row) > 0:
		start["round"] = late_round(row)
		start["placar"] = (1 if side == 1 else -1) if row.behind else 0
	w.set_meta(Night.START, start)
	return w


## Foto e rosto medido de quem é da história saem pela chave dela. Só no mundo com nomes reais.
static func remember(w: GameWorld, keys: Array, people: Array) -> void:
	if MirrorWorld.active():
		return
	var ids := {}
	for i in people.size():
		if String(keys[i]) != "":
			ids[keys[i]] = (people[i] as Fighter).id
	w.lore = {"v": History.V, "ids": ids}


## Quem chegou campeão: -1 se o cinturão estava vago.
static func _holder(row: Dictionary, b: Bout, side: int) -> int:
	var champ := -1
	if not (row.reign as Dictionary).is_empty() and not row.vacant:
		champ = 1 if row.reign.won else 0
	return -1 if champ < 0 else (b.a if champ == side else b.b)


## Chave de quem tem ficha na história. Vazio para os outros.
static func key_of(ref: String) -> String:
	var key := _legend_key(ref)
	return "" if key.begins_with("N:") else key


static func _legend_key(ref: String) -> String:
	if not ref.begins_with("N:"):
		return ref
	# Parte dos adversários tem ficha completa na história, com outra chave.
	var named := _legend_names()
	return String(named.get(_name(ref), ref))


static var _named := {}


static func _legend_names() -> Dictionary:
	if _named.is_empty():
		for key: String in History.legends():
			var d := History.legend(key)
			_named[String(d.n) + " " + String(d.s)] = key
	return _named


## O atleta como era naquela noite: idade, cartel e nível. Quem ainda luta empresta o rosto e o
## corpo de hoje; os outros vêm da ficha da história. `when` traz "year", "month", "div" e "belt".
static func athlete(w: GameWorld, ref: String, when: Dictionary, tally: Array) -> Fighter:
	rows()
	var card: Dictionary = (_sheet.get("gente", {}) as Dictionary).get(ref, {})
	var key := _legend_key(ref)
	var legend: Dictionary = {} if key.begins_with("N:") else History.legend(key)
	var shown := MirrorWorld.rival(_name(ref)) if MirrorWorld.active() else _name(ref)
	var level := float(card.get("nivel", legend.get("nivel", 0)))
	var born: Array = card.get("nasc", legend.get("nasc", []))
	var f: Fighter
	var now := _find_today(shown, when.div)
	if now != null:
		f = Fighter.from_dict(now.to_dict().duplicate(true))
		if born.is_empty():
			born = [f.birth_year, f.birth_month]
		if level <= 0.0:
			level = maxf(f.level(), CONTENDER if when.belt else ROSTER_MIN)
		if not legend.is_empty() and level - f.level() > 12.0:
			# Anos depois do auge: a cara é a de hoje, o jogo é o da época.
			f.attrs = History._make(w, key, legend, false).attrs
		_raise(f, level - f.level())
	else:
		f = History._make(w, key, legend, false) if not legend.is_empty() else _stranger(w, ref, card, when.div)
		if MirrorWorld.active():
			MirrorWorld.disguise(f, shown)
		else:
			f.vida["back"] = 1
	f.division = when.div
	f.height_cm = int(card.get("alt", f.height_cm))
	f.reach_cm = int(card.get("env", f.reach_cm))
	if born.size() == 2:
		# A noite da exibição é sempre a primeira semana do jogo. A idade é a daquele dia.
		var age := int(when.year) - int(born[0]) - int(int(when.month) < int(born[1]))
		f.birth_month = int(born[1])
		f.birth_year = int(GameWorld.START.year) - age - int(int(GameWorld.START.month) < f.birth_month)
	if when.div == "M120":
		f.natural_kg = float(card.get("kg", f.natural_kg))
	else:
		var limit := WeightPlan.limit_of(when.div)
		f.natural_kg = clampf(f.natural_kg, limit * 1.02, limit * 1.12)
	_as_of(f, tally)
	return f


static func _as_of(f: Fighter, tally: Array) -> void:
	f.history = []
	f.team_id = -1
	f.bout_id = -1
	f.retired = false
	f.titles_won = 0
	f.title_defenses = 0
	f.wear = 0.0
	f.condition = 100.0
	f.injury = {}
	f.suspension = 0
	f.sequelae = []
	f.last_fight_week = -24
	f.pre_week = -24
	var r := {}
	var keys := ["ko_w", "sub_w", "dec_w", "ko_l", "sub_l", "dec_l", "d", "nc"]
	for i in keys.size():
		r[keys[i]] = int(tally[i]) if tally.size() > i else 0
	r["w"] = int(r.ko_w) + int(r.sub_w) + int(r.dec_w)
	r["l"] = int(r.ko_l) + int(r.sub_l) + int(r.dec_l)
	f.record = r
	f.streak = int(tally[8]) if tally.size() > 8 else 0
	f.pre_streak = f.streak


## Adversário sem ficha no jogo: escola, nível e medidas do arquivo, rosto sorteado sempre igual.
static func _stranger(w: GameWorld, ref: String, card: Dictionary, div: String) -> Fighter:
	var keep := w.rng
	w.rng = RandomNumberGenerator.new()
	w.rng.seed = hash(["historica", ref])
	var f := FighterGenerator.make(w, div, float(card.get("nivel", 76)), 30, false, ref.get_slice("|", 1), String(card.get("base", "")))
	w.rng = keep
	var name := _name(ref)
	f.first = name.get_slice(" ", 0)
	f.last = name.substr(f.first.length() + 1)
	f.family_first = false
	f.nickname = ""
	f.base2 = String(card.get("base2", ""))
	f.southpaw = card.get("guarda", "") == "southpaw"
	return f


static func _find_today(shown: String, div: String) -> Fighter:
	var roster := Roster.world()
	if roster == null:
		return null
	if _today_of != roster.get_instance_id():
		_today_of = roster.get_instance_id()
		_today = {}
		for f: Fighter in roster.fighters.values():
			if not f.vida.has("chave_ligas"):
				_today[(f.first + " " + f.last).strip_edges()] = f
	var found: Fighter = _today.get(shown)
	return found if found != null and found.is_female() == div.begins_with("F") else null


static func _raise(f: Fighter, by: float) -> void:
	for key: String in Fighter.ATTRS:
		f.attrs[key] = clampf(float(f.attrs.get(key, 50.0)) + by, 18.0, 99.0)


## Aproxima os dois quando um está longe demais do outro.
static func _even(pair: Array[Fighter]) -> void:
	var gap := float(pair[0].level() - pair[1].level())
	if absf(gap) > SPREAD:
		var extra := (absf(gap) - SPREAD) * 0.5 * signf(gap)
		_raise(pair[0], -extra)
		_raise(pair[1], extra)


# --- Resultado -----------------------------------------------------------------------------------

## O que outro resultado mudaria na linhagem do cinturão. Vazio quando a história ficou no lugar.
static func consequence(row: Dictionary, side: int, res: Dictionary) -> String:
	var winner := int(res.get("winner", -1))
	if winner < 0 or not row.belt or (row.reign as Dictionary).is_empty():
		return ""
	var a_won := (winner == 0) == (side == 0)
	if a_won and row.kind != "e":
		return ""
	var a := short_name(row.a)
	var b := short_name(row.b)
	var gone := int(row.reign.def) - (0 if row.reign.won else int(row.reign.at) + 1)
	if row.kind == "e" and a_won:
		return ""
	if row.reign.won:
		var text := I18n.t("O reinado de %s não começou.") % a
		if gone > 0:
			text = I18n.t("O reinado de %s não começou. %s não aconteceram.") % [a, Fmt.plural(gone, "defesa", "defesas")] if gone > 1 \
				else I18n.t("O reinado de %s não começou, nem a defesa que viria depois.") % a
		return text
	if gone <= 0:
		return I18n.t("%s encerrou o reinado de %s.") % [b, a]
	if gone == 1:
		return I18n.t("%s encerrou o reinado de %s uma defesa antes.") % [b, a]
	return I18n.t("%s encerrou o reinado de %s, %d defesas antes do fim.") % [b, a, gone]


# --- Progresso -----------------------------------------------------------------------------------

static func _file() -> String:
	return FILE % ("real" if AppSettings.world_real else "ficticio")


static func _progress() -> Dictionary:
	if _done_of != _file():
		_done_of = _file()
		var data: Variant = Store.read(_done_of).get("marks", {})
		_done = data if data is Dictionary else {}
	return _done


## Objetivos já cumpridos naquele lado, um bit por objetivo. O quarto é a luta repetida igual.
static func marks(row: Dictionary, side: int) -> int:
	return (int(_progress().get(row.key, 0)) >> (side * 4)) & 15


static func played(row: Dictionary) -> bool:
	return _progress().has(row.key)


## Guarda o que a luta rendeu e devolve só os objetivos novos.
static func record(row: Dictionary, side: int, res: Dictionary) -> int:
	var bits := 0
	var list_of := goals(row, side)
	for n in list_of.size():
		if met(list_of[n], res):
			bits |= 1 << n
	if exact(row, side, res):
		bits |= 8
	var fresh := bits & ~marks(row, side)
	_progress()[row.key] = int(_progress().get(row.key, 0)) | (bits << (side * 4))
	Store.write(_file(), {"v": 1, "marks": _done})
	return fresh


## Quantos objetivos desta lista já foram cumpridos, e de quantos.
static func tally(of: Array) -> Vector2i:
	var got := 0
	for row: Dictionary in of:
		for side in 2:
			for n in GOALS:
				got += (marks(row, side) >> n) & 1
	return Vector2i(got, of.size() * GOALS * 2)


static func reset_cache() -> void:
	_stamp = ""
	_rows = []
	_today_of = 0
	_done_of = ""
