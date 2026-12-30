extends RefCounted
## Modo Arcade: um lutador sobe a torre, um rival por andar, até o dono do cinturão. Perder abre a
## contagem para continuar com uma ficha; sem fichas, a corrida acaba e os pontos vão para o placar.

const Roster := preload("res://scripts/systems/exhibition_roster.gd")
const Show := preload("res://scripts/systems/exhibition_show.gd")
const Night := preload("res://scripts/systems/fight_night.gd")
const Store := preload("res://scripts/systems/mode_file.gd")
const FILE := "user://arcade_%s.sav"
const SCORES := "user://arcade_placar_%s.sav"
## Andares, fichas, ajuste do rival e multiplicador dos pontos.
const LEVELS := {
	"facil": {"name": "Fácil", "floors": 6, "credits": 5, "boost": -7.0, "k": 0.8},
	"normal": {"name": "Normal", "floors": 8, "credits": 3, "boost": 0.0, "k": 1.0},
	"dificil": {"name": "Difícil", "floors": 10, "credits": 1, "boost": 5.0, "k": 1.4},
}
## Regra especial do andar. Vale por mexer na cópia do atleta ou nos rounds, nunca no motor.
const RULES := {
	"": ["", ""],
	"relampago": ["Round único", "Cinco minutos para resolver."],
	"embalado": ["Rival embalado", "Ele chega com as mãos mais pesadas e mais rápidas."],
	"cansado": ["Sem descanso", "Você sobe com menos fôlego que o normal."],
	"queixo": ["Queixo de aço", "Ele aguenta muito mais pancada."],
	"dobro": ["Bônus dobrado", "Nocaute ou finalização vale o dobro."],
	"penultimo": ["Guardião do cinturão", "Só ele separa você do campeão."],
	"chefe": ["Chefe final", "Cinco rounds pelo cinturão."],
}
const TWISTS := ["relampago", "embalado", "cansado", "queixo", "dobro"]
const STOPPAGE := ["KO", "TKO", "FIN"]

var state := {}
var _cards: Dictionary[int, Fighter] = {}


static func file(pattern := FILE) -> String:
	return pattern % ("real" if AppSettings.world_real else "ficticio")


static func create(mine: Fighter, level: String, run_seed: int):
	var run = new()
	var plan: Dictionary = LEVELS[level]
	var rng := RandomNumberGenerator.new()
	rng.seed = run_seed
	run.state = {"v": 1, "level": level, "seed": run_seed, "me": mine.to_dict().duplicate(true), "division": mine.division,
		"floors": [], "floor": 0, "tries": 0, "credits": int(plan.credits), "score": 0, "log": [], "down": false, "over": false}
	var last := ""
	var rivals := _ladder(mine, int(plan.floors), rng)
	for i in rivals.size():
		var f: Fighter = rivals[i]
		var code := Roster.org_of(f)
		var rule := ""
		if i == rivals.size() - 1:
			rule = "chefe"
		elif i == rivals.size() - 2:
			rule = "penultimo"
		elif i > 0 and i % 2 == 1:
			var left := TWISTS.filter(func(key: String) -> bool: return key != last)
			rule = left[rng.randi_range(0, left.size() - 1)]
			last = rule
		var show := Show.plan("ufc" if rule in ["chefe", "penultimo"] else code)
		if show.comp == "ufc" and rule == "":
			show.comp = "ufc:fn"
			show.arena = int(Show.HOME["ufc:fn"])
		show.rounds = 5 if rule == "chefe" else (1 if rule == "relampago" else 3)
		show.belt = rule == "chefe"
		run.state.floors.append({"card": f.to_dict().duplicate(true), "org": Roster.org_name(code), "tag": Roster.tag(f), "rule": rule, "show": show})
	return run


## Do novato ao melhor do peso, em degraus parecidos de nível. O chefe é o campeão da maior liga.
static func _ladder(mine: Fighter, count: int, rng: RandomNumberGenerator) -> Array:
	var pool := []
	for code: String in Roster.orgs(mine.division):
		for f: Fighter in Roster.fighters(code, mine.division):
			if f.display_name() != mine.display_name():
				pool.append(f)
	pool.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.level() < b.level() if a.level() != b.level() else a.id < b.id)
	var boss: Fighter = null
	for code: String in Roster.orgs(mine.division):
		var champ := Roster.champion(code, mine.division)
		if champ != null and champ in pool:
			boss = champ
			break
	if boss == null:
		boss = pool[-1]
	pool.erase(boss)
	var out := []
	var low := float((pool[int(pool.size() * 0.12)] as Fighter).level())
	var high := float((pool[-1] as Fighter).level())
	for i in count - 1:
		var target := lerpf(low, high, pow(float(i) / maxf(1.0, count - 2.0), 0.82))
		var near := pool.filter(func(f: Fighter) -> bool: return absf(f.level() - target) <= 2.0)
		var pick: Fighter = null
		if not near.is_empty() and i < count - 2:
			pick = near[rng.randi_range(0, near.size() - 1)]
		else:
			pick = pool[0]
			for f: Fighter in pool:
				if absf(f.level() - target) <= absf(pick.level() - target):
					pick = f
		pool.erase(pick)
		out.append(pick)
	out.append(boss)
	return out


static func restore():
	var data := Store.read(file())
	if data.get("v") != 1 or not data.get("floors") is Array or not LEVELS.has(data.get("level")) or data.floors.size() < 2:
		return null
	if int(data.get("floor", -1)) not in range(data.floors.size() + 1):
		return null
	for row: Dictionary in data.floors:
		if not Show.valid(row.get("show")) or not RULES.has(row.get("rule")):
			return null
	var run = new()
	run.state = data
	return run


func save() -> bool:
	return Store.write(file(), state)


static func forget() -> void:
	Store.erase(file())


func me() -> Fighter:
	return rival(-1)


func rival(i: int) -> Fighter:
	if not _cards.has(i):
		_cards[i] = Fighter.from_dict(state.me if i < 0 else state.floors[i].card)
	return _cards[i]


func cleared() -> bool:
	return int(state.floor) >= state.floors.size()


func floor_now() -> Dictionary:
	return state.floors[mini(int(state.floor), state.floors.size() - 1)]


func _shift(f: Fighter, keys: Array, by: float) -> void:
	for key: String in keys:
		f.attrs[key] = clampf(float(f.attrs.get(key, 50.0)) + by, 18.0, 99.0)


func card_for() -> GameWorld:
	var row := floor_now()
	var mine := Fighter.from_dict((state.me as Dictionary).duplicate(true))
	var foe := Fighter.from_dict((row.card as Dictionary).duplicate(true))
	_shift(foe, Fighter.ATTRS, float(LEVELS[state.level].boost))
	match String(row.rule):
		"embalado": _shift(foe, ["maos", "chutes", "potencia", "velocidade"], 7.0)
		"cansado": _shift(mine, ["cardio"], -14.0)
		"queixo": _shift(foe, ["queixo", "coracao"], 16.0)
	var w := Show.create(row.show, 1, hash([state.seed, state.floor, state.tries]))
	var pair: Array[Fighter] = [mine, foe]
	Show.book(w, w.bouts.values()[0], pair, row.show)
	return w


## Cada parcela separada, para a tela contar uma a uma.
func points(b: Bout) -> Array:
	var row := floor_now()
	var out := [["Vitória", 1000 + 250 * int(state.floor)]]
	if String(b.result.method) in STOPPAGE:
		var early := maxi(1, 4 - int(b.result.get("round", 3))) * 500
		out.append(["Nocaute" if b.result.method in ["KO", "TKO"] else "Finalização", early * (2 if row.rule == "dobro" else 1)])
		out.append(["Tempo", int(maxf(0.0, 300.0 - float(b.result.get("time", 300.0))) * 2.0)])
	var stats: Array = b.result.get("stats", [])
	if stats.size() == 2:
		var lead := int(stats[0].get("sig_land", 0)) - int(stats[1].get("sig_land", 0))
		if lead > 0:
			out.append(["Domínio", mini(lead * 8, 600)])
		if int(stats[1].get("sig_land", 0)) < 10:
			out.append(["Quase sem ser tocado", 500])
	if row.rule == "chefe":
		out.append(["Cinturão", 5000])
	for part: Array in out:
		part[1] = roundi(part[1] * float(LEVELS[state.level].k))
	return out


## Devolve as parcelas da vitória, ou vazio na derrota. Empate não sobe de andar.
func record(w: GameWorld) -> Array:
	var b: Bout = w.bouts.values()[0]
	if b.status != "feita" or state.down or state.over or cleared():
		return []
	state.tries += 1
	var won := int(b.result.get("winner_id", -1)) == b.a
	var parts := points(b) if won else []
	state.log.append({"floor": int(state.floor), "won": won, "draw": int(b.result.get("winner_id", -1)) < 0, "method": String(b.result.method),
		"round": int(b.result.get("round", b.rounds)), "time": float(b.result.get("time", 0.0))})
	if won:
		for part: Array in parts:
			state.score += part[1]
		state.floor += 1
		if cleared():
			state.score += int(state.credits) * 1000
			state.over = true
	else:
		state.down = true
	return parts


## Usa uma ficha. Continuar custa metade dos pontos, como nas máquinas que zeravam o placar.
func insert_credit() -> bool:
	if not state.down or int(state.credits) <= 0:
		return false
	state.credits -= 1
	state.score = int(state.score * 0.5)
	state.down = false
	return true


func give_up() -> void:
	state.down = false
	state.over = true


static func scores() -> Array:
	var rows: Variant = Store.read(file(SCORES)).get("rows", [])
	return rows if rows is Array else []


## A posição no placar (1 a 10), ou 0 se ficou de fora. Só grava uma vez por corrida.
func register() -> int:
	if not state.over or state.has("place"):
		return int(state.get("place", 0))
	var rows := scores()
	var entry := {"name": me().display_name(), "score": int(state.score), "level": state.level, "division": state.division,
		"floor": int(state.floor), "of": state.floors.size(), "at": int(Time.get_unix_time_from_system())}
	rows.append(entry)
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.score > b.score if a.score != b.score else a.at < b.at)
	var place := rows.find(entry) + 1
	state["place"] = place if place <= 10 else 0
	Store.write(file(SCORES), {"rows": rows.slice(0, 10)})
	save()
	return int(state.place)
