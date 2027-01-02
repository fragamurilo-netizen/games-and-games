extends "res://scripts/systems/boxing_life/career.gd"
## Carreira de boxeador, do primeiro torneio de bairro ao último exame da comissão.

const FILE := "user://boxe_boxeador.cpb"
const Story := preload("res://scripts/systems/boxing_life/story.gd")

## De onde o boxeador vem: idade, nível, teto, dinheiro, emprego, cartel amador e o que já sabe fazer.
const ORIGINS := {
	"projeto": {"age": 17, "skill": 43.0, "pot": 78.0, "cash": 150, "job": "entregas", "ama": [9, 2], "up": {"velocidade": 5, "coracao": 6}, "fame": 2.0, "kin": "mae"},
	"familia": {"age": 17, "skill": 45.0, "pot": 77.0, "cash": 600, "job": "", "ama": [18, 4], "up": {"qi": 7, "defesa": 5}, "fame": 4.0, "kin": "pai"},
	"selecao": {"age": 21, "skill": 57.0, "pot": 79.0, "cash": 2500, "job": "", "ama": [84, 13], "up": {"movimentacao": 6, "maos": 4}, "fame": 11.0, "kin": "mae"},
	"ringue": {"age": 23, "skill": 52.0, "pot": 75.0, "cash": 3200, "job": "aulas", "ama": [0, 0], "up": {"potencia": 9, "queixo": 7, "cardio": 3}, "fame": 13.0, "kin": "irmao"},
	"tarde": {"age": 24, "skill": 45.0, "pot": 75.0, "cash": 1800, "job": "obra", "ama": [5, 1], "up": {"potencia": 15, "forca": 6}, "fame": 2.0, "kin": "irma"},
	"longe": {"age": 20, "skill": 48.0, "pot": 78.0, "cash": 80, "job": "cozinha", "ama": [31, 9], "up": {"coracao": 9, "cardio": 5}, "fame": 2.0, "kin": "avo"}}
const TALENT := {"operario": -8.0, "promessa": -3.0, "fenomeno": 4.0}
const JOBS := {"entregas": 125, "obra": 165, "cozinha": 130, "aulas": 150, "academia": 190, "seguranca": 155}
const LIVING: Array[int] = [95, 150, 290, 780, 2700, 9500]
const KIN := {"mae": "sua mãe", "pai": "seu pai", "avo": "sua avó", "irmao": "seu irmão", "irma": "sua irmã"}
const AGENTS := {
	"parente": [0.1, 1, 0.18, 0.95], "local": [0.2, 2, 0.45, 0.8], "veterano": [0.2, 3, 0.4, 0.92],
	"advogada": [0.25, 3, 0.8, 0.86], "figurao": [0.33, 5, 0.9, 0.42]}
## Sonhos da carreira: cada um vira página no diário e pontos de legado.
const DREAMS: Array[String] = ["estreia", "sem_emprego", "cinco", "nacional", "casa_mae", "continental", "dez_invicto", "fora", "top15", "rival", "eliminatoria",
	"mundial", "em_casa", "tres_defesas", "unificar", "milhao", "duas_categorias", "indiscutivel", "vinte_nocautes", "parar_bem"]
const THINGS := {"moto": [1800, 0], "carro": [9000, 1], "apartamento": [45000, 2], "casa_mae": [60000, 2], "relogio": [22000, 2], "academia": [180000, 3],
	"casa": [420000, 3], "predio": [900000, 4], "mansao": [3500000, 4]}

var phase := "amador"
var origin := "projeto"
var people := {}
var rel := {}
var life := {}
var dreams := {}
var peers: Array = []
var juniors: Array = []
var cup := {}
var story: Array = []
var seen := {}
var later: Array = []
var call_at := 0
var digest: Array = []
var refused := 0
var legacy_points := 0


func me() -> Pug:
	return pug(player)


func my_card() -> Dictionary:
	return card(player)


# ---------------------------------------------------------------- começo

## `who`: nome, apelido, país, cidade, categoria, estilo, guarda, altura, envergadura, origem,
## talento, amador (bool) e o retrato pronto (`hero`).
func begin(who: Dictionary) -> void:
	mode = "boxeador"
	home = String(who.nation)
	origin = String(who.origin)
	var o: Dictionary = ORIGINS[origin]
	var d := int(who.div)
	var p := _birth(d, float(o.age), home, float(o.pot) + float(TALENT[who.get("talent", "promessa")]))
	p.first = String(who.first)
	p.last = String(who.last)
	p.nick = String(who.get("nick", ""))
	p.city = String(who.get("city", p.city))
	p.flip = bool(who.get("flip", false))
	p.style = String(who.get("style", p.style))
	p.left = bool(who.get("left", false))
	p.cm = int(who.get("cm", p.cm))
	p.reach = int(who.get("reach", p.reach))
	p.peak = 29.0
	p.skill = float(o.skill)
	var noise: Array = who.get("noise", [])
	while noise.size() < Pug.KEYS.size():
		noise.append(w.rng.randfn())
	p.off = sketch(origin, p.style, noise)
	p.level0 = p.skill
	p.role = Pug.STAR
	p.house = -1
	p.fame = float(o.fame)
	p.ama = PackedInt32Array([int(o.ama[0]), int(o.ama[1]), 0])
	p.rating = p.skill - 5.0
	p.ready = w.week
	_enter(p)
	player = p.id
	cards.clear()
	take(p.id)
	hero = who.get("hero", {})
	if not hero.is_empty():
		hero.id = p.id
	balance = int(int(o.cash) * (0.5 + 0.5 * Purse.local_rate(home)))
	life = {"job": "", "level": 0 if int(o.cash) < 1000 else 1, "things": [], "kids": 0, "home": home}
	set_job(String(o.job))
	var kin := String(o.kin)
	people = {"familia": kin, "amigo": _person(false), "par": {}, "empresario": {}, "promotora": {}, "rival": 0}
	rel = {"treinador": 62.0, "empresario": 50.0, "familia": 72.0, "par": 0.0, "amigo": 60.0, "torcida": 20.0, "promotora": 50.0}
	coaches.clear()
	var first := make_coach(2, home, "jab")
	if origin == "familia":
		first.last = p.last
		first.kin = true
	my_card().coach = first.id
	year = _fresh_year()
	dreams.clear()
	peers.clear()
	juniors.clear()
	story.clear()
	seen.clear()
	later.clear()
	_local_scene(d)
	phase = "amador" if bool(who.get("amateur", true)) else "pro"
	if phase == "amador":
		_gather_juniors(d)
		cup = {}
		_next_cup()
	else:
		_turn_pro()
	note("inicio", {"cidade": p.city}, 3)


## O que a origem e o estilo fazem com cada atributo de quem está nascendo. `noise` é o acaso, um número por atributo:
## a tela de criação usa o mesmo, para mostrar os números que vão valer.
static func sketch(from: String, style: String, noise: Array) -> PackedFloat32Array:
	var p := Pug.new()
	p.off.resize(Pug.KEYS.size())
	for i in Pug.KEYS.size():
		var key := Pug.KEYS[i]
		p.off[i] = (4.5 if key in FOCUS[style] else 0.0) + float(noise[i]) * 1.6 + float(ORIGINS[from].up.get(key, 0))
	p.level_out()
	return p.off


func _person(fem_one: bool, nation: String = "") -> Dictionary:
	var land := nation if nation != "" else home
	var o := NameGenerator.pick_origin(w.rng, land, fem_one, 0.0)
	var n := NameGenerator.generate(w.rng, String(o["c"]), used, fem_one, null, land, {"eth": o.eth, "born": 1994})
	return {"first": String(n["first"]), "last": String(n["last"]), "fem": fem_one, "seed": int(w.rng.randi())}


## Gente do próprio país na categoria: cena local para subir degrau por degrau.
func _local_scene(d: int) -> void:
	var have := 0
	for p: Pug in rows[d]:
		have += int(p.nation == home)
	for i in maxi(0, 15 - have):
		var q := _birth(d, w.rng.randf_range(21.0, 34.0), home, clampf(w.rng.randfn(53.0, 8.0), 38.0, 74.0))
		_enter(q)
		_back_story(q)


## Cartel de quem entra no mundo já rodado (gente local criada com a carreira).
func _back_story(q: Pug) -> void:
	var years := maxf(0.0, q.age(w.week) - 20.5)
	var n := int(minf(38.0, years * w.rng.randf_range(2.0, 4.2)))
	if n <= 0:
		return
	var share := clampf(0.5 + (q.pot - 50.0) * 0.017 + w.rng.randf_range(-0.08, 0.08), 0.12, 0.95)
	var won := roundi(n * share)
	q.rec = PackedInt32Array([won, n - won, 0, roundi(won * clampf(0.35 + q.punch() * 0.02, 0.1, 0.8)), roundi((n - won) * 0.3)])
	q.debut = w.week - int(years * 52.0)
	q.last_week = w.week - w.rng.randi_range(2, 20)
	q.role = Pug.ROAD if q.rec[Pug.L] > q.rec[Pug.W] * 0.8 and n >= 6 else Pug.PLAIN
	q.streak = 1 if w.rng.randf() < share else -1


# ---------------------------------------------------------------- amador

const CUPS := {"bairros": [3, 0, 46.0], "estadual": [3, 1, 50.0], "nacional": [4, 2, 54.0], "continental": [4, 3, 59.0], "mundial": [5, 4, 62.0], "jogos": [5, 5, 64.0]}


func _gather_juniors(d: int) -> void:
	for i in 26:
		var q := _birth(d, w.rng.randf_range(17.5, 23.0), home if i < 11 else "", clampf(w.rng.randfn(64.0, 9.5), 44.0, 90.0))
		q.skill = clampf(q.skill, 38.0, 64.0)
		q.ama = PackedInt32Array([w.rng.randi_range(6, 60), w.rng.randi_range(1, 12), 0])
		juniors.append(q)
	juniors.sort_custom(func(x: Pug, y: Pug) -> bool: return x.skill > y.skill)


func junior(id: int) -> Pug:
	for q: Pug in juniors:
		if q.id == id:
			return q
	return null


func pug(id: int) -> Pug:
	return pugs[id] if pugs.has(id) else junior(id)


## O próximo torneio abre conforme o que já foi ganho; os Jogos só vêm de quatro em quatro anos.
func _next_cup() -> void:
	var p := me()
	var won: Array = flags.get("copas", [])
	var level := 0
	for key: String in won:
		level = maxi(level, int(CUPS[key][1]) + 1)
	var key := "bairros"
	var when := w.week + w.rng.randi_range(7, 11)
	var that_year := int(GameWorld.date_of(when)["year"])
	if level >= 2 and that_year % 4 == 0 and not (flags.get("jogos_vistos", []) as Array).has(that_year):
		key = "jogos"
		flags["jogos_vistos"] = (flags.get("jogos_vistos", []) as Array) + [that_year]
	elif level >= 4:
		key = "mundial" if w.rng.randf() < 0.5 else "continental"
	elif level == 3:
		key = "continental" if w.rng.randf() < 0.55 else "mundial"
	elif level == 2:
		key = "nacional" if w.rng.randf() < 0.4 else "continental"
	elif level == 1:
		key = "estadual" if not won.has("estadual") else "nacional"
	if origin == "selecao" and level < 2 and key != "jogos":
		key = "nacional" if won.is_empty() else "continental"
	cup = {"key": key, "week": when, "stage": 0, "rounds": int(CUPS[key][0]), "city": Atlas.city_of(w.rng, p.nation if int(CUPS[key][1]) < 3 else _nation(p.div), 3), "path": [], "out": false, "done": false}


## Mais um ciclo de luva e capacete.
func stay_amateur() -> void:
	_next_cup()


func cup_ready() -> bool:
	return phase == "amador" and not cup.is_empty() and w.week >= int(cup.week) and not bool(cup.done)


## Chave do torneio: o nível sobe a cada fase, e o rival aparece no fim quando dá.
func _cup_foe() -> Pug:
	var p := me()
	var base := float(CUPS[cup.key][2]) + int(cup.stage) * 2.4
	var used_ids: Array = []
	for step: Dictionary in cup.path:
		used_ids.append(int(step.foe))
	var rival := junior(int(people.rival))
	if rival != null and int(cup.stage) == int(cup.rounds) - 1 and not used_ids.has(rival.id):
		return rival
	var best: Pug = null
	var miss := 999.0
	for q: Pug in juniors:
		if used_ids.has(q.id) or int(CUPS[cup.key][1]) <= 2 and q.nation != p.nation or q.id == int(people.rival):
			continue
		var gap := absf(q.skill - base) + w.rng.randf() * 3.0
		if gap < miss:
			miss = gap
			best = q
	if best == null:
		best = _birth(p.div, w.rng.randf_range(18.0, 23.0), p.nation if int(CUPS[cup.key][1]) <= 2 else "", 60.0)
		best.skill = base
		juniors.append(best)
	return best


func cup_bout() -> Dictionary:
	if not pending.is_empty():
		return pending
	if cup.has("bout") and not (cup.bout as Dictionary).is_empty():
		return stage(cup.bout)
	var p := me()
	var q := _cup_foe()
	if not pugs.has(q.id):
		pugs[q.id] = q
	cup.bout = {"id": w.new_id(), "kind": "amador", "ama": 1, "a": p.id, "b": q.id, "d": p.div, "rounds": 3, "lead": 0, "week": w.week, "house": -1,
		"city": int(cup.city), "home": int(String(Atlas.CITIES[cup.city][1]) == p.nation), "belts": [], "minor": "", "minor_level": 0, "elim": -1, "purse": 0, "win": 0, "foe": 0,
		"side": "A", "short": false, "terms": {"rematch": false, "rehyd": false, "ring": "", "split": 0.0}, "asked": [], "mine": true, "until": w.week, "patience": 0}
	return stage(cup.bout)


## Fecha uma luta amadora: não mexe no mundo profissional, só no cartel e na chave.
func _close_cup(row: Dictionary, outcome: Dictionary) -> void:
	var p := me()
	var q := junior(int(row.b))
	var c := my_card()
	# No amador não há empate: o júri aponta quem avança.
	var won := int(outcome.winner) == 0 or (int(outcome.winner) < 0 and w.rng.randf() < 0.5)
	pugs.erase(int(row.b))
	w.fighters.erase(int(row.b))
	p.ama[0 if won else 1] += 1
	q.ama[1 if won else 0] += 1
	(cup.path as Array).append({"foe": q.id, "name": q.name(), "last": q.last if q.last != "" else q.first, "nation": q.nation, "won": won, "method": String(outcome.method), "round": int(outcome.round)})
	cup.bout = {}
	cup.stage = int(cup.stage) + 1
	c.cond = clampf(float(c.cond) - 9.0 - float((outcome.get("damage", [0.2, 0.2]) as Array)[0]) * 30.0, 30.0, 100.0)
	c.moral = clampf(float(c.moral) + (5.0 if won else -8.0), 5.0, 100.0)
	_learn(p, q, c, outcome, won)
	p.fame += 0.3 if won else 0.0
	var final := int(cup.stage) >= int(cup.rounds)
	if int(people.rival) == 0 and (not won and int(cup.stage) >= 2 or final and won and q.pot > 70.0):
		people.rival = q.id
		note("rival", {"rival": q.name()}, 3)
		_queue("rival_nasce", 0)
	if not won or final:
		_end_cup(won and final)
	row.net = 0
	row.cost = 0
	row.bonus = 0
	row.took = []
	row.stripped = []
	row.held = [[], []]
	row.after = [0, 0]
	last = {"deal": row.deal, "amateur": true, "won": won, "side": 0 if won else 1, "method": String(outcome.method), "round": int(outcome.round), "week": w.week,
		"cup": cup.duplicate(true), "cards": outcome.get("cards", []), "stats": outcome.get("stats", []), "growth": (c.growth as Dictionary).duplicate()}
	c.growth = {}


func _end_cup(champion: bool) -> void:
	var p := me()
	var level := int(CUPS[cup.key][1])
	cup.done = true
	var medal := 1 if champion else (2 if int(cup.stage) == int(cup.rounds) else (3 if int(cup.stage) == int(cup.rounds) - 1 else 0))
	cup.medal = medal
	if champion:
		flags["copas"] = (flags.get("copas", []) as Array) + [cup.key]
	if level >= 3 and medal > 0:
		p.ama[2] = maxi(p.ama[2], (5 if cup.key == "jogos" else 4 - mini(1, medal - 1)) if medal == 1 or cup.key == "jogos" else 2)
	elif champion:
		p.ama[2] = maxi(p.ama[2], level)
	p.fame += [0.0, 1.5 + level * 2.2, 0.8 + level * 1.3, 0.4 + level * 0.8][medal]
	if medal > 0:
		flags["medalhas"] = (flags.get("medalhas", []) as Array) + [[cup.key, medal, w.week]]
		note("medalha", {"copa": cup.key, "medalha": medal}, 3)
		if level >= 2:
			pay([0, 900, 600, 400][medal] * (level - 1), "premio")
	else:
		note("torneio", {"copa": cup.key, "fase": int(cup.stage)}, 1)


## Propostas para virar profissional: o bônus vem do que ele ganhou de luva e capacete.
func pro_offers() -> Array:
	var p := me()
	var worth := float(p.ama[2]) * 1.0 + (p.skill - 46.0) * 0.16 + p.fame * 0.05
	var out: Array = []
	var near := Atlas.houses_in(Atlas.region(p.nation))
	for h: int in range(Atlas.HOUSES.size()):
		var size := int(Atlas.HOUSES[h][Atlas.H_SIZE])
		if not near.has(h) and (size < 4 or worth < 4.0):
			continue
		if worth + 1.4 < size:
			continue
		var bonus := Purse.tidy(pow(maxf(0.2, worth), 2.3) * 620.0 * float(Atlas.HOUSES[h][Atlas.H_PAY]) * w.rng.randf_range(0.8, 1.2)) if worth >= 2.0 else 0
		out.append({"house": h, "bonus": bonus, "years": 2 if size <= 2 else (3 if size <= 4 else 4), "per_year": 4 if size <= 3 else 5, "rate": snappedf(0.92 + worth * 0.03, 0.01)})
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(x.bonus) + int(x.per_year) > int(y.bonus) + int(y.per_year))
	return out.slice(0, 3)


func turn_pro(contract: Dictionary = {}) -> void:
	_turn_pro()
	if not contract.is_empty():
		sign_house(contract)


func _turn_pro() -> void:
	var p := me()
	phase = "pro"
	cup = {}
	p.debut = maxi(1, w.week)
	p.ready = w.week + 2
	call_at = w.week + 1
	# A turma do amador vira profissional junto: é com ela que ele vai se medir.
	juniors.sort_custom(func(x: Pug, y: Pug) -> bool: return x.pot > y.pot)
	for i in mini(12, juniors.size()):
		var q: Pug = juniors[i]
		q.div = p.div
		q.debut = w.week
		q.last_week = w.week
		q.ready = w.week + w.rng.randi_range(0, 8)
		q.role = Pug.STAR if q.pot > 63.0 else Pug.PLAIN
		q.house = _first_house(q)
		_enter(q)
		if peers.size() < 5:
			peers.append(q.id)
	if int(people.rival) != 0 and not pugs.has(int(people.rival)):
		var r := junior(int(people.rival))
		if r != null:
			r.role = Pug.STAR
			r.house = _first_house(r)
			_enter(r)
	if int(people.rival) != 0 and not peers.has(int(people.rival)):
		peers.append(int(people.rival))
	juniors.clear()
	if peers.is_empty():
		var young: Array = []
		for q: Pug in rows[p.div]:
			if q.id != player and q.fights() < 5 and q.pot > 58.0:
				young.append(q)
		young.sort_custom(func(x: Pug, y: Pug) -> bool: return x.pot > y.pot)
		for q: Pug in young.slice(0, 5):
			peers.append(q.id)
	note("profissional", {}, 3)


# ---------------------------------------------------------------- gente e contratos

func sign_house(k: Dictionary) -> void:
	var p := me()
	p.house = int(k.house)
	people.promotora = {"house": int(k.house), "until": w.week + int(k.years) * 52, "per_year": int(k.per_year), "rate": float(k.rate), "since": w.week, "fights": 0}
	rel.promotora = 58.0
	if int(k.bonus) > 0:
		pay(int(k.bonus), "luvas")
		var cut := roundi(int(k.bonus) * (float(people.empresario.get("cut", 0.0)) + 0.1))
		pay(-cut, "comissoes")
	note("promotora", {"casa": Atlas.HOUSES[k.house][Atlas.H_NAME]}, 2)


## Três nomes batem à porta; quanto maior a fama, maior a gente que aparece.
func agent_offers() -> Array:
	var p := me()
	var out: Array = []
	var kinds: Array = ["parente", "local", "veterano"]
	if p.fame > 14.0 or p.fights() >= 8:
		kinds = ["local", "veterano", "advogada", "figurao"]
	for kind: String in kinds:
		var base: Array = AGENTS[kind]
		var who := _person(kind == "advogada" or w.rng.randf() < 0.25)
		who.merge({"kind": kind, "cut": float(base[0]), "reach": int(base[1]), "nego": clampf(float(base[2]) + w.rng.randf_range(-0.1, 0.1), 0.05, 0.98),
			"honest": clampf(float(base[3]) + w.rng.randf_range(-0.08, 0.05), 0.05, 1.0), "years": 1 if kind == "parente" else 3,
			"bonus": Purse.tidy(p.fame * 220.0) if kind == "figurao" else 0}, true)
		out.append(who)
	return out


func hire_agent(a: Dictionary) -> void:
	people.empresario = a.duplicate()
	people.empresario.until = w.week + int(a.years) * 52
	rel.empresario = 60.0
	if int(a.get("bonus", 0)) > 0:
		pay(int(a.bonus), "luvas")
	note("empresario", {"nome": String(a.first) + " " + String(a.last)}, 2)


## Sair antes do fim custa a multa: um terço das próximas bolsas vira conta a pagar.
func fire_agent() -> int:
	var a: Dictionary = people.empresario
	if a.is_empty():
		return 0
	var left := maxi(0, int(a.get("until", 0)) - w.week)
	var fee := 0 if left < 8 else Purse.tidy(maxf(400.0, float(year.get("money", 0)) * 0.33 * left / 52.0))
	if fee > 0:
		pay(-fee, "multa_contrato")
	people.empresario = {}
	rel.empresario = 50.0
	return fee


func skill_nego() -> float:
	return float(people.empresario.get("nego", 0.12))


func eye() -> float:
	return clampf(0.35 + teach(player) * 0.5, 0.0, 0.95)


func hire_coach(id: int) -> void:
	my_card().coach = id
	rel.treinador = 55.0
	note("treinador", {"nome": coach_name()}, 2)


func coach_name() -> String:
	var t := teacher(player)
	return "" if t.is_empty() else String(t.first) + " " + String(t.last)


## Técnicos dispostos a conversar: melhores só atendem quem já mostrou serviço.
func coach_market() -> Array:
	var p := me()
	var cap := 2 + int(p.fights() >= 6) + int(p.fame > 25.0 or p.fights() >= 14) + int(p.crowned > 0 or p.fame > 48.0)
	var known: Array = []
	for t: Dictionary in coaches:
		if int(t.id) != int(my_card().coach) and w.week - int(t.get("seen", -999)) < 40:
			known.append(t)
	while known.size() < 3:
		var t := make_coach(clampi(cap - w.rng.randi_range(0, 1), 1, 5), home if w.rng.randf() < 0.6 else _nation(p.div))
		t.seen = w.week
		known.append(t)
	return known.slice(0, 3)


# ---------------------------------------------------------------- relógio

## O que pede o jogador agora. A tela mostra isto e mais nada na frente.
func stop() -> Dictionary:
	if phase == "fim":
		return {"kind": "fim"}
	if not story.is_empty():
		return {"kind": "evento", "id": String(story[0].id)}
	if not pending.is_empty():
		return {"kind": "ringue"}
	if phase == "amador":
		if cup_ready():
			return {"kind": "torneio"}
		if bool(cup.get("done", false)):
			return {"kind": "depois_torneio"}
		return {"kind": "livre"}
	if bool(flags.get("ano", false)):
		return {"kind": "ano"}
	if people.empresario.is_empty() and not flags.has("sem_empresario"):
		return {"kind": "empresario"}
	var b := bout_of(player)
	if not b.is_empty():
		return {"kind": "luta"} if w.week >= int(b.week) else {"kind": "camp", "left": int(b.week) - w.week}
	if not offers.is_empty():
		return {"kind": "propostas"}
	return {"kind": "livre"}


func can_advance() -> bool:
	return stop().kind in ["livre", "camp", "propostas"]


## Anda até algo pedir resposta. Em camp, uma semana por vez, a menos que `rush`. `most` é o limite de semanas.
func advance(rush: bool = false, most: int = 12) -> Dictionary:
	digest.clear()
	var weeks := 0
	var limit := 1 if stop().kind == "camp" and not rush else most
	while weeks < limit and can_advance():
		if stop().kind == "propostas" and weeks > 0:
			break
		_week()
		weeks += 1
	return {"weeks": weeks, "stop": stop(), "news": digest.duplicate()}


func _week() -> void:
	var p := me()
	for o: Dictionary in offers.duplicate():
		if int(o.until) <= w.week:
			offers.erase(o)
			call_at = w.week + w.rng.randi_range(1, 3)
	tick()
	p = me()
	for hap: Dictionary in _card_week(player):
		_training_hurt(hap)
	_money_week()
	for item: Array in later.duplicate():
		if int(item[1]) <= w.week:
			later.erase(item)
			_queue(String(item[0]), 0)
	if phase == "pro":
		_check_bout()
		if bout_of(player).is_empty() and offers.is_empty() and w.week >= call_at and p.ready <= w.week + 5:
			call_offers()
		if posmod(w.week, 4) == 0:
			_duties()
			_dream_check()
			_peer_news()
		if w.week - int(year.from) >= 52:
			_close_year()
		if w.week >= int(my_card().exam):
			_licence()
	if story.is_empty() and w.rng.randf() < (0.11 if not bout_of(player).is_empty() else 0.19):
		var e := Story.pick("boxeador", facts(), seen, w.week, w.rng)
		if not e.is_empty():
			_queue(String(e.id), 0)


func _queue(id: String, weeks: int) -> void:
	if weeks > 0:
		later.append([id, w.week + weeks])
	elif not Story.find("boxeador", id).is_empty():
		if id == "par_conhece":
			people.novo = _partner_found()
		story.append({"id": id, "week": w.week})


func _partner_found() -> Dictionary:
	var mine := fem(me().div)
	return _person(not mine if w.rng.randf() < 0.95 else mine)


func _training_hurt(hap: Dictionary) -> void:
	var b := bout_of(player)
	if b.is_empty():
		return
	flags["lesao"] = {"what": hap.what, "weeks": hap.weeks}
	_queue("lesao_camp", 0)


## O rival também se machuca, estoura o peso no exame ou some: a luta muda ou cai.
func _check_bout() -> void:
	var b := bout_of(player)
	if b.is_empty() or b.has("shaky"):
		return
	var left := int(b.week) - w.week
	if left <= 0 or left > 6 or w.rng.randf() > 0.011:
		return
	b.shaky = true
	_queue("rival_fora" if left > 1 else "rival_fora_hora", 0)


func _money_week() -> void:
	var rate := 0.45 + Purse.local_rate(home) * 0.55
	var spend := -roundi(LIVING[int(life.level)] * rate) - int(life.kids) * roundi(45 * rate)
	if String(life.job) != "":
		spend += roundi(int(JOBS[life.job]) * rate)
	if life.things.has("academia"):
		spend += 900
	if life.things.has("predio"):
		spend += 1700
	if posmod(w.week, 4) == 0:
		var t := teacher(player)
		if phase == "pro" and not t.is_empty():
			spend -= roundi(int(t.month) * rate)
		if phase == "amador" and me().ama[2] >= 2:
			spend += roundi(420 * rate * (me().ama[2] - 1))
		spend += sponsors()
	balance += spend
	year.life = int(year.get("life", 0)) + spend
	if balance < 0 and not flags.has("aperto"):
		flags["aperto"] = w.week
		_queue("conta_no_vermelho", 0)
	elif balance > 1500:
		flags.erase("aperto")


func sponsors() -> int:
	var p := me()
	if phase != "pro" or p.fame < 12.0:
		return 0
	return Purse.tidy(pow(p.fame - 8.0, 2.0) * 2.1 * (1.0 if p.fame < 55.0 else exp((p.fame - 55.0) / 14.0)) * (1.25 if flags.has("patrocinio") else 0.8))


## Quem trabalha fora chega ao treino cansado: o turno entra no desgaste de cada semana.
func set_job(key: String) -> void:
	life.job = key
	my_card().shift = 0.0 if key == "" else 2.5


## Vida fora do ringue reage ao dinheiro: quem ganha mais gasta mais, quer queira, quer não.
func set_level(level: int) -> void:
	life.level = clampi(level, 0, LIVING.size() - 1)
	my_card().moral = clampf(float(my_card().moral) + 2.0, 5.0, 100.0)


func buy(key: String) -> bool:
	var cost := int(THINGS[key][0])
	if balance < cost or life.things.has(key):
		return false
	pay(-cost, "compra", key)
	life.things.append(key)
	match key:
		"casa_mae":
			rel.familia = 100.0
			my_card().moral = 100.0
			_dream("casa_mae")
		"academia": note("academia", {}, 2)
		_: my_card().moral = clampf(float(my_card().moral) + 6.0, 5.0, 100.0)
	return true


# ---------------------------------------------------------------- propostas

func call_offers() -> void:
	var p := me()
	var out := market(p, int(people.empresario.get("reach", 1)), [int(people.rival)] if p.fights() < 12 else [])
	if belts_of(p.id).is_empty():
		_rival_call(p, out)
		if last.has("deal") and not last.get("amateur", false) and bool(last.deal.terms.get("rematch", false)) and not bool(last.won) and pug(int(last.deal.b)) != null and not pug(int(last.deal.b)).booked:
			var again: Dictionary = last.deal
			var titles := belts_of(int(again.b)) if not (again.belts as Array).is_empty() else []
			out.push_front(Deal.make(self, p, pug(int(again.b)), "revanche" if titles.is_empty() else "mundial", 9, {"belts": titles}))
	for o: Dictionary in out:
		if p.house >= 0 and int(o.house) == p.house and not (o.kind in ["mundial", "unificacao"]):
			o.purse = Purse.tidy(int(o.purse) * float(people.promotora.get("rate", 1.0)))
	offers = out.slice(0, 4)
	if offers.is_empty():
		call_at = w.week + 2


## A luta que a carreira inteira prepara: sai quando os dois valem o ingresso.
func _rival_call(p: Pug, out: Array) -> void:
	var r := pug(int(people.rival))
	if r == null or p.fights() < 12 or r.fights() < 8 or r.div != p.div or not free_now(r, 10) or foe_days(p, r.id) < 70:
		return
	if w.rng.randf() < 0.3 and absf(guess(p) - guess(r)) < 14.0:
		out.append(Deal.make(self, p, r, "rival", w.rng.randi_range(8, 10), {"minor": "", "terms": {"rematch": true, "rehyd": false, "ring": "", "split": 0.0}}))


func accept(deal: Dictionary, plan: Dictionary = {}) -> bool:
	if not seal(deal):
		offers.erase(deal)
		return false
	for key: String in plan:
		deal[key] = plan[key]
	refused = 0
	if not people.promotora.is_empty() and int(deal.house) == int(people.promotora.house):
		people.promotora.fights = int(people.promotora.fights) + 1
		rel.promotora = minf(100.0, float(rel.promotora) + 2.0)
	note("assinou", {"rival": name_of(int(deal.b)), "semanas": int(deal.lead)}, 1)
	return true


func refuse_all() -> void:
	offers.clear()
	refused += 1
	call_at = w.week + w.rng.randi_range(2, 4)
	rel.promotora = maxf(0.0, float(rel.promotora) - 2.5 * refused)
	if refused == 3:
		_queue("fugindo", 0)


# ---------------------------------------------------------------- noite e depois

func _terms(p: Pug, deal: Dictionary) -> Dictionary:
	var a: Dictionary = people.empresario
	var cut := float(a.get("cut", 0.0))
	# Nas primeiras lutas pequenas quase todo empresário abre mão da parte dele.
	if int(deal.purse) < 1800:
		cut *= 0.5
	var camp := int(my_card().get("bill", 0))
	my_card().bill = 0
	return {"manager": cut, "trainer": Purse.TRAINER, "camp": camp, "tickets": int(deal.get("tickets", 0)), "fine": float(deal.get("fine", 0.0))}


func finish(outcome: Dictionary, plans: Array) -> Dictionary:
	if pending.is_empty() or outcome.is_empty():
		return {}
	if int(pending.deal.get("ama", 0)) == 1:
		var row := pending
		pending = {}
		row.plans = plans.duplicate(true)
		row.result = outcome.duplicate(true)
		_close_cup(row, outcome)
		flags["depois"] = true
		return row
	return super.finish(outcome, plans)


func _after_bout(p: Pug, q: Pug, deal: Dictionary, row: Dictionary) -> void:
	var won: bool = last.won
	pay(int(last.slip.net), "luta", q.last)
	my_card().earned = int(my_card().earned) + int(last.slip.net)
	# Empresário desonesto fica com um pedaço que não aparece no papel.
	var a: Dictionary = people.empresario
	if not a.is_empty() and float(a.honest) < 0.6 and int(deal.purse) > 8000 and w.rng.randf() < 0.45:
		flags["desvio"] = int(flags.get("desvio", 0)) + roundi(int(deal.purse) * 0.12)
	year.w = int(year.w) + int(won)
	year.l = int(year.l) + int(int(last.side) == 1)
	year.d = int(year.d) + int(int(last.side) < 0)
	year.ko = int(year.ko) + int(won and last.method in ["KO", "TKO"])
	year.money = int(year.money) + int(last.slip.gross)
	rel.treinador = clampf(float(rel.treinador) + (3.0 if won else -3.0), 0.0, 100.0)
	rel.torcida = clampf(float(rel.torcida) + (4.0 if won else -2.0) + (3.0 if last.method in ["KO", "TKO"] and won else 0.0), 0.0, 100.0)
	rel.empresario = clampf(float(rel.empresario) + (2.0 if won else -2.0), 0.0, 100.0)
	note("luta", {"rival": q.name(), "res": int(last.side), "metodo": last.method, "round": last.round, "kind": deal.kind, "belts": deal.belts, "minor": deal.minor, "cidade": Atlas.CITIES[deal.city][0]},
		3 if not (deal.belts as Array).is_empty() or String(deal.minor) != "" else 2)
	# Promessa luta a cada dois meses; quem chega ao topo sobe ao ringue duas ou três vezes por ano.
	var spot := rank_of(p.id)
	var wait := w.rng.randi_range(10, 15) if spot == 0 else (w.rng.randi_range(6, 10) if spot <= 15 else (w.rng.randi_range(3, 6) if p.fights() >= 12 else w.rng.randi_range(1, 3)))
	call_at = w.week + maxi(wait, int(last.health.rest) - 4)
	_hooks(p, q, deal, row, won)
	_dream_check()


## Ganchos de história que nascem do que aconteceu no ringue.
func _hooks(p: Pug, q: Pug, deal: Dictionary, row: Dictionary, won: bool) -> void:
	var n := p.fights()
	if n == 1:
		_queue("estreia_venceu" if won else "estreia_perdeu", 0)
	elif not won and p.rec[Pug.L] == 1 and int(last.side) == 1:
		_queue("primeira_derrota", 1)
	elif int(last.side) == 1 and last.health.stopped and last.method == "KO":
		_queue("nocaute_sofrido", 2)
	if not (row.took as Array).is_empty() and won:
		_queue("campeao_mundial", 1)
	elif won and String(deal.minor) != "" and int(deal.minor_level) == 1:
		_queue("campeao_nacional", 1)
	if won and q.id == int(people.rival):
		_dream("rival")
		_queue("venceu_rival", 1)
	elif int(last.side) == 1 and not (deal.belts as Array).is_empty() and (deal.kind in ["defesa", "obrigatoria", "unificacao"]):
		_queue("perdeu_cinturao", 2)
	for item: Array in last.health.found:
		if item[0] == "olho":
			_queue("olho", 1)
		elif item[0] == "mao" and float(my_card().hand) > 40.0:
			_queue("mao_cronica", 1)
	if int(last.side) == 1 and last.method == "DD" and n > 6:
		_queue("roubo", 0)


func _duties() -> void:
	var p := me()
	var d := p.div
	for k: int in belts_of(p.id):
		var r: Array = reign[d][k]
		if int(r[R_RIVAL]) != 0 and bout_of(player).is_empty():
			var over := w.week - int(r[R_DUE])
			if over == clampi(over, -12, -9):
				_queue("aviso_obrigatoria", 0)
			elif over > 10:
				vacate(d, k, "prazo")
				_queue("cinturao_tirado", 0)
	var house: Dictionary = people.promotora
	if not house.is_empty() and w.week >= int(house.until):
		flags["ex_casa"] = int(house.house)
		people.promotora = {}
		p.house = -1
		_queue("contrato_promotora", 0)
	if not people.empresario.is_empty() and w.week >= int(people.empresario.get("until", 999999)) and not flags.has("renova"):
		flags["renova"] = w.week
		_queue("contrato_empresario", 0)
	if p.age(w.week) > 34.5 and p.streak <= -2 and not flags.has("conversa_parar"):
		flags["conversa_parar"] = w.week
		_queue("hora_de_parar", 0)


func _licence() -> void:
	var c := my_card()
	c.exam = w.week + 52
	var r := Clinic.exam(c, me().age(w.week), w.rng)
	if r == "atencao" and not flags.has("exame_atencao"):
		flags["exame_atencao"] = w.week
		_queue("exame_atencao", 0)
	elif r == "suspensa":
		me().ready = maxi(me().ready, w.week + 26)
		c.exam = w.week + 26
		_queue("exame_suspensa", 0)
	elif r == "negada":
		_queue("exame_negada", 0)


func _peer_news() -> void:
	for id: int in peers:
		var q := pug(id)
		if q != null and q.last_week > w.week - 4 and q.fights() > 0:
			var b: Dictionary = past(id, 1)[0]
			if int(b.belts) != 0 or b.res < 0:
				digest.append({"kind": "turma", "id": id, "res": b.res, "belts": b.belts})


func _close_year() -> void:
	var p := me()
	year.rank = rank_of(p.id)
	year.belts = belts_of(p.id).size()
	year.to = w.week
	year.cash = balance
	flags["ano"] = true
	flags["resumo"] = year.duplicate()


## Prêmios do ano no mundo inteiro: quem lutou melhor, quem surpreendeu, o nocaute.
func awards() -> Dictionary:
	var best: Pug = null
	var hope: Pug = null
	var top := -999.0
	var rise := -999.0
	for id: int in pugs:
		var p := pugs[id] as Pug
		var v := 0.0
		for b: Dictionary in past(id, 6):
			if w.week - int(b.week) <= 52:
				v += (3.0 + 4.0 * int(b.belts != 0) + float((int(b.rec) & 511) - ((int(b.rec) >> 9) & 511)) * 0.12) * b.res
		if v > top:
			top = v
			best = p
		if p.fights() <= 16 and p.fights() >= 6 and v > rise:
			rise = v
			hope = p
	return {"boxeador": best.id if best != null else 0, "promessa": hope.id if hope != null else 0}


func open_year() -> void:
	flags.erase("ano")
	year = _fresh_year()


# ---------------------------------------------------------------- sonhos

func _dream(key: String) -> void:
	if dreams.has(key):
		return
	dreams[key] = w.week
	legacy_points += 10
	digest.append({"kind": "sonho", "key": key})
	note("sonho", {"key": key}, 3)
	my_card().moral = clampf(float(my_card().moral) + 8.0, 5.0, 100.0)


func _dream_check() -> void:
	var p := me()
	var c := my_card()
	var wins := p.rec[Pug.W]
	if wins >= 1:
		_dream("estreia")
	if wins >= 5:
		_dream("cinco")
	if wins >= 10 and p.rec[Pug.L] == 0:
		_dream("dez_invicto")
	if String(life.job) == "" and p.fights() > 2 and balance > 2000:
		_dream("sem_emprego")
	if p.rec[Pug.KW] >= 20:
		_dream("vinte_nocautes")
	if int(c.earned) >= 1000000 or balance >= 1000000:
		_dream("milhao")
	if rank_of(p.id) <= 15 and p.fights() >= 10:
		_dream("top15")
	for key: String in minors_of(p.id):
		_dream(["", "nacional", "continental", "continental"][minor_level(key)])
	var held := belts_of(p.id)
	if not held.is_empty():
		_dream("mundial")
		if held.size() >= 2:
			_dream("unificar")
		if held.size() >= 4:
			_dream("indiscutivel")
		if defenses_of(p.id) >= 3:
			_dream("tres_defesas")
	if last.has("deal") and not last.get("amateur", false) and bool(last.won):
		if int(last.deal.home) < 0:
			_dream("fora")
		if int(last.deal.elim) >= 0:
			_dream("eliminatoria")
		if not (last.deal.belts as Array).is_empty() and String(Atlas.CITIES[last.deal.city][1]) == p.nation:
			_dream("em_casa")
	if (flags.get("pesos", []) as Array).size() >= 2:
		_dream("duas_categorias")


# ---------------------------------------------------------------- histórias

func facts() -> Dictionary:
	var p := me()
	var c := my_card()
	var b := bout_of(player)
	return {"phase": phase, "origin": origin, "fights": p.fights(), "wins": p.rec[Pug.W], "losses": p.rec[Pug.L], "kos": p.rec[Pug.KW], "age": p.age(w.week), "fame": p.fame,
		"money": balance, "rank": rank_of(p.id), "champ": not belts_of(p.id).is_empty(), "ex_champ": p.crowned > 0 and belts_of(p.id).is_empty(),
		"streak": p.streak, "camp": not b.is_empty(), "left": int(b.week) - w.week if not b.is_empty() else 99, "title": not b.is_empty() and not (b.belts as Array).is_empty(),
		"away": not b.is_empty() and int(b.home) < 0, "job": String(life.job) != "", "partner": not people.par.is_empty(), "kids": int(life.kids), "level": int(life.level),
		"agent": not people.empresario.is_empty(), "house": not people.promotora.is_empty(), "moral": float(c.moral), "load": float(c.load), "head": float(c.head),
		"cond": float(c.cond), "rel_treinador": float(rel.treinador), "rel_empresario": float(rel.empresario), "rel_familia": float(rel.familia), "rel_par": float(rel.par),
		"rel_amigo": float(rel.amigo), "rel_promotora": float(rel.promotora), "rel_torcida": float(rel.torcida), "rival": int(people.rival) != 0 and pug(int(people.rival)) != null,
		"honest": float(people.empresario.get("honest", 1.0)), "stolen": int(flags.get("desvio", 0)), "kin_coach": bool(teacher(player).get("kin", false)),
		"rival_down": _rival_down(), "lost_last": last.has("side") and int(last.side) == 1, "weeks_off": w.week - p.last_week, "medal": p.ama[2], "flags": flags, "left_hand": p.left, "female": fem(p.div)}


func _rival_down() -> bool:
	var q := pug(int(people.rival)) if int(people.rival) != 0 else null
	if q == null or q.fights() == 0 or w.week - q.last_week > 5:
		return false
	var b: Dictionary = past(q.id, 1)[0]
	return int(b.res) < 0 and int(b.foe) != player and int(b.method) in [METHODS["KO"], METHODS["TKO"]]


func event() -> Dictionary:
	return Story.find("boxeador", String(story[0].id)) if not story.is_empty() else {}


## Nomes que os textos citam nesta semana e o sexo de cada um.
func words() -> Dictionary:
	var p := me()
	var agent: Dictionary = people.empresario
	var coach := teacher(player)
	var boss := _boss()
	var b := bout_of(player)
	var next := pug(int(b.b)) if not b.is_empty() else null
	var old := past(player, 1)
	var foe_name := last_of(int(old[0].foe)) if not old.is_empty() else "?"
	if foe_name == "?":
		foe_name = I18n.t("o rival")
	var riv := pug(int(people.rival)) if int(people.rival) != 0 else null
	var kin := I18n.t(String(KIN[people.familia]))
	return {"w": {"treinador": coach.get("first", I18n.t("o treinador")), "empresario": agent.get("first", coach.get("first", "")), "chefe": Atlas.HOUSES[boss][Atlas.H_BOSS],
			"promotora": Atlas.HOUSES[boss][Atlas.H_NAME], "familia": kin, "Familia": kin.substr(0, 1).to_upper() + kin.substr(1), "amigo": people.amigo.first,
			"par": people.par.get("first", ""), "novo": people.get("novo", {}).get("first", ""), "rival": riv.name() if riv != null else "", "ultimo": foe_name,
			"proximo": next.last if next != null else "", "cidade": p.city, "eu": p.first},
		"s": {"e": fem(p.div), "r": fem(p.div), "u": fem(p.div), "x": fem(p.div), "m": bool(agent.get("fem", false)), "c": boss in Atlas.LADIES, "p": bool(people.par.get("fem", false))}}


## Chefe da promotora com contrato; sem contrato, quem pagou a última bolsa.
func _boss() -> int:
	if not people.promotora.is_empty():
		return int(people.promotora.house)
	if flags.has("ex_casa"):
		return int(flags.ex_casa)
	if last.has("deal") and int(last.deal.get("house", -1)) >= 0:
		return int(last.deal.house)
	return int(Atlas.houses_in(Atlas.region(home))[0])


## A história da vez, com os textos prontos e dizendo quais respostas cabem no bolso.
func scene() -> Dictionary:
	var e := event()
	if e.is_empty():
		return {}
	var now := facts()
	var t := words()
	var opts: Array = []
	for o: Dictionary in e.opts:
		opts.append({"t": Story.say(String(o.t), t.w, t.s), "on": Story.allowed(o, now), "need": int(o.get("need", 0))})
	return {"id": e.id, "title": Story.say(String(e.title), t.w, t.s), "text": Story.say(String(e.text), t.w, t.s), "opts": opts}


func answer(ix: int) -> Dictionary:
	var e := event()
	if e.is_empty() or ix < 0 or ix >= (e.opts as Array).size():
		return {}
	var opt: Dictionary = e.opts[ix]
	if not Story.allowed(opt, facts()):
		return {}
	story.pop_front()
	seen[e.id] = w.week
	var t := words()
	var r := Story.resolve(opt, w.rng, (float(my_card().moral) - 55.0) * 0.001)
	r.out = Story.say(String(r.out), t.w, t.s)
	r.changes = []
	for key: String in r.fx:
		_effect(key, r.fx[key], r.changes)
	if not (r.then as Array).is_empty():
		_queue(String(r.then[0]), int(r.then[1]))
	return r


## Efeitos das histórias. Cada mudança visível volta em `out` para a tela mostrar.
func _effect(key: String, value: Variant, out: Array) -> void:
	var p := me()
	var c := my_card()
	if key.begins_with("rel_"):
		var who := key.substr(4)
		rel[who] = clampf(float(rel.get(who, 50.0)) + float(value), 0.0, 100.0)
		out.append([key, float(value)])
		return
	if key.begins_with("at_"):
		p.train(key.substr(3), float(value))
		out.append([key, float(value)])
		return
	match key:
		"money":
			pay(roundi(float(value) * (0.45 + 0.55 * Purse.local_rate(home))), "vida")
			out.append([key, roundi(float(value) * (0.45 + 0.55 * Purse.local_rate(home)))])
		"share":
			var cut := roundi(maxf(0.0, balance) * float(value))
			pay(cut, "vida")
			out.append(["money", cut])
		"moral", "cond", "load", "gas", "ritmo", "leitura", "hand", "head", "eye":
			c[key] = clampf(float(c[key]) + float(value), 0.0, 100.0)
			out.append([key, float(value)])
		"fame":
			p.fame = clampf(p.fame + float(value), 1.0, 100.0)
			out.append([key, float(value)])
		"kg": c.kg = float(c.kg) * (1.0 + float(value) * 0.01)
		"flag": flags[String(value)] = w.week
		"unflag": flags.erase(String(value))
		"job": set_job(String(value))
		"level": set_level(int(life.level) + int(value))
		"par":
			if int(value) > 0:
				people.par = people.get("novo", _partner_found())
				people.erase("novo")
				rel.par = 62.0
			else:
				people.par = {}
				rel.par = 0.0
		"kid": life.kids = int(life.kids) + 1
		"rest": p.ready = maxi(p.ready, w.week + int(value))
		"delay":
			var b := bout_of(player)
			if not b.is_empty():
				b.week = int(b.week) + int(value)
				b.lead = int(b.lead) + int(value)
				c.camp.weeks = int(c.camp.weeks) + int(value)
				for i in int(value):
					(c.camp.plan as Array).insert(int(c.camp.done), "descanso" if i < int(value) / 2 else "tecnica")
		"cancel":
			var b := bout_of(player)
			if not b.is_empty():
				drop(b, int(value))
				call_at = w.week + maxi(1, int(value) - 4)
		"hurt":
			var h: Dictionary = flags.get("lesao", {})
			if h.get("what", "") == "mao":
				c.hand = minf(100.0, float(c.hand) + 20.0)
			elif h.get("what", "") == "sobrancelha":
				c.scar[0] = minf(100.0, float(c.scar[0]) + 26.0)
			c.cond = maxf(20.0, float(c.cond) - 12.0)
		"swap": _swap_foe(String(value))
		"fire_agent": fire_agent()
		"audit":
			pay(int(flags.get("desvio", 0)), "acordo")
			flags.erase("desvio")
		"renew":
			people.empresario.until = w.week + 104
			flags.erase("renova")
		"no_agent":
			people.empresario = {}
			flags.erase("renova")
			flags.erase("sem_empresario")
		"house_end":
			people.promotora = {}
			p.house = -1
		"house_again":
			if flags.has("ex_casa"):
				sign_house({"house": int(flags.ex_casa), "bonus": Purse.tidy(p.fame * p.fame * 6.0), "years": 2, "per_year": 4, "rate": 1.12})
		"retire": retire_me(String(value))
		"trilogy": flags["revanche_pedida"] = int(last.deal.b) if last.has("deal") else 0
		"kin_out":
			var t := make_coach(3, home)
			my_card().coach = t.id


## Troca de rival em cima da hora: alguém topa, e cobra caro por isso.
func _swap_foe(how: String) -> void:
	var b := bout_of(player)
	if b.is_empty():
		return
	var p := me()
	var old := pug(int(b.b))
	var left := maxi(1, int(b.week) - w.week)
	var q := Deal.search(self, p, "teste" if how == "duro" else "casa", left, [int(b.b)])
	if q == null:
		drop(b, 3)
		return
	old.booked = false
	old.ready = w.week + w.rng.randi_range(6, 14)
	q.booked = true
	b.b = q.id
	b.swapped = true
	if how == "duro":
		b.purse = Purse.tidy(int(b.purse) * 1.25)
	my_card().leitura = float(my_card().leitura) * 0.25


# ---------------------------------------------------------------- fim

func change_division(step: int) -> bool:
	var p := me()
	var ladder := ladder_of(p.div)
	var at := ladder.find(p.div) + step
	if at < 0 or at >= ladder.size() or not bout_of(player).is_empty():
		return false
	if belts_of(p.id).size() > 0 or p.crowned > 0:
		if not flags.has("pesos"):
			flags["pesos"] = [p.div]
	for k: int in belts_of(p.id):
		vacate(p.div, k, "mudou")
	rows[p.div].erase(p)
	p.div = ladder[at]
	rows[p.div].append(p)
	p.skill -= 1.0 if step > 0 else 0.4
	my_card().kg = lerpf(float(my_card().kg), walk_kg(p), 0.5)
	place[p.id] = FAR
	offers.clear()
	_rank(p.div)
	_local_scene(p.div)
	note("categoria", {"div": p.div}, 2)
	return true


func legacy_score() -> int:
	var p := me()
	var money := int(my_card().earned)
	return roundi(legend(p) * 1.4 + dreams.size() * 4.0 + clampf(log(maxf(1.0, money / 10000.0)) * 4.0, 0.0, 30.0) - float(my_card().head) * 0.25)


func retire_me(why: String) -> void:
	var p := me()
	var b := bout_of(player)
	if not b.is_empty():
		drop(b)
	if float(my_card().head) < 45.0 and balance > 50000:
		_dream("parar_bem")
	for k: int in belts_of(p.id):
		vacate(p.div, k, "aposentadoria")
	for key: String in minors_of(p.id):
		minor[key][0] = 0
	phase = "fim"
	flags["fim"] = {"why": why, "week": w.week, "score": legacy_score(), "hall": legend(p) >= 62.0}
	note("fim", {"why": why}, 3)


func _mine() -> Dictionary:
	var kids: Array = []
	for q: Pug in juniors:
		kids.append(q.to_list())
	return {"phase": phase, "origin": origin, "people": people, "rel": rel, "life": life, "dreams": dreams, "peers": peers, "juniors": kids, "cup": cup,
		"story": story, "seen": seen, "later": later, "call_at": call_at, "refused": refused, "points": legacy_points}


func _load_mine(d: Dictionary) -> void:
	phase = d.phase
	origin = d.origin
	people = d.people
	rel = d.rel
	life = d.life
	dreams = d.dreams
	peers = d.peers
	juniors = []
	for v: Array in d.juniors:
		var q := Pug.new()
		q.from_list(v)
		juniors.append(q)
		if pugs.has(q.id):
			pugs[q.id] = q
	cup = d.cup
	story = d.story
	seen = d.seen
	later = d.later
	call_at = d.call_at
	refused = d.refused
	legacy_points = d.points
