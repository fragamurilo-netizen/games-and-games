extends "res://scripts/systems/boxing_world.gd"
## Mundo das carreiras de boxe (boxeador e empresário). Umas 850 pessoas lutam toda
## semana em 21 categorias, com promotoras, quatro entidades, desafiante obrigatório,
## eliminatória, leilão e cinturões menores. O circuito antigo continua em `boxing_world.gd`.

const Pug := preload("res://scripts/systems/boxing_life/pug.gd")
const Quick := preload("res://scripts/systems/boxing_life/quick.gd")
const Atlas := preload("res://scripts/systems/boxing_life/atlas.gd")

const WARM_YEARS := 14
const MINE := 1
const MEN: Array[int] = [8, 9, 10, 11, 12, 13, 0, 14, 1, 15, 2, 16, 3, 17, 4, 18, 5]
const WOMEN: Array[int] = [6, 19, 20, 7]
## Boxeadores por categoria, na ordem de `DIVISIONS`.
const SLOTS: Array[int] = [46, 50, 52, 48, 44, 46, 26, 26, 34, 36, 40, 38, 42, 44, 46, 50, 48, 44, 40, 24, 26]
const TOP := 15
const FAR := 99
const MANDATORY := 39
const FEED_LIMIT := 160
const RESULT_LIMIT := 220
const MINOR: Array[String] = ["", "nacional", "continental", "internacional"]
enum {R_SINCE, R_DEFENSES, R_LAST, R_RIVAL, R_DUE}

var mode := "boxeador"
var home := "BRA"
var pugs := {}
var rows: Array = []
var order: Array = []
var place := {}
var tops: Array = []
var before: Array = []
var reign: Array = []
var lineage: Array = []
var minor := {}
var agenda: Array = []
var results: Array = []
var names := {}
var hall: Array = []
var feed: Array = []
var used := {}
var _road: Array = []


# ---------------------------------------------------------------- nascimento

func build(seed_value: int, nation: String = "BRA") -> void:
	w = GameWorld.new()
	w.seed = seed_value
	w.rng.seed = seed_value
	w.week = -WARM_YEARS * 52
	home = nation
	player = 0
	balance = 0
	cycle = 0
	pending = {}
	for list: Array in [crowns, belts, belt_runs, rows, order, tops, before, reign, lineage, agenda, results, hall, feed]:
		list.clear()
	for book: Dictionary in [pugs, place, minor, names, used]:
		book.clear()
	for d in DIVISIONS.size():
		rows.append([])
		order.append([])
		tops.append([[], [], [], []])
		before.append([[], [], [], []])
		belts.append([0, 0, 0, 0])
		crowns.append(0)
		reign.append([[w.week, 0, w.week, 0, 0], [w.week, 0, w.week, 0, 0], [w.week, 0, w.week, 0, 0], [w.week, 0, w.week, 0, 0]])
		lineage.append([[], [], [], []])
		for i in SLOTS[d]:
			_enter(_birth(d, w.rng.randf_range(18.5, 36.0)))
		_rank(d)


## Anda o passado do mundo; devolve a parte já feita, para a tela de espera.
func warm(weeks: int) -> float:
	for i in weeks:
		if w.week >= 0:
			break
		tick()
	return 1.0 + w.week / float(WARM_YEARS * 52)


static func fem(d: int) -> bool:
	return int(DIVISIONS[d][3]) == 10


static func ladder_of(d: int) -> Array[int]:
	return WOMEN if fem(d) else MEN


func _nation(d: int) -> String:
	var b := Atlas.band(d)
	var weights: Array = []
	for code: String in Atlas.NATIONS:
		var share := float(Atlas.NATIONS[code][b])
		weights.append(share * float(Atlas.WOMEN.get(code, 1.0)) if fem(d) else share)
	return String(Atlas.NATIONS.keys()[RngUtil.weighted_index(w.rng, weights)])


func _growth(p: Pug, years: float) -> float:
	var x := clampf((years - 17.0) / (p.peak - 19.0), 0.0, 1.0)
	return p.pot * (0.74 + 0.26 * x * (2.0 - x))


func _birth(d: int, years: float, nation: String = "", talent: float = -1.0) -> Pug:
	var rng := w.rng
	var p := Pug.new()
	p.id = w.new_id()
	p.seed = int(rng.randi())
	p.div = d
	p.born = w.week - int(years * 52.0)
	p.nation = nation if nation != "" else _nation(d)
	var u := rng.randf()
	if talent > 0.0:
		p.pot = talent
	elif u < 0.2:
		p.pot = rng.randfn(41.0, 3.0)
	elif u < 0.5:
		p.pot = rng.randfn(49.0, 3.8)
	elif u < 0.78:
		p.pot = rng.randfn(59.5, 3.8)
	elif u < 0.94:
		p.pot = rng.randfn(70.0, 3.6)
	else:
		p.pot = rng.randfn(80.0, 3.8)
	p.pot = clampf(p.pot, 35.0, 94.0)
	p.peak = clampf(rng.randfn(28.0 + clampf((Atlas.band(d) - 1) * 1.1, -0.6, 1.4), 1.3), 25.0, 33.0)
	p.skill = _growth(p, years) + rng.randfn(0.0, 1.4)
	if years > p.peak + 3.0:
		p.skill -= 0.9 * (years - p.peak - 3.0)
	p.level0 = clampf(p.skill, 34.0, 92.0)
	_build_body(p)
	p.role = Pug.STAR if p.pot >= 65.0 and rng.randf() < 0.85 else Pug.PLAIN
	p.rating = p.skill - (7.0 if p.role == Pug.STAR else 3.5) + rng.randfn(0.0, 1.8)
	p.ready = w.week + rng.randi_range(0, 10)
	p.debut = w.week
	p.last_week = w.week
	p.fame = 2.0 + maxf(0.0, p.pot - 60.0) * 0.2
	var bouts := int(clampf(rng.randfn((p.pot - 42.0) * 2.2, 14.0), 0.0, 180.0))
	var won := roundi(bouts * clampf(0.5 + (p.pot - 50.0) * 0.011 + rng.randf_range(-0.05, 0.05), 0.35, 0.95))
	p.ama = PackedInt32Array([won, bouts - won, 0])
	if p.role == Pug.STAR:
		p.ama[2] = 3 if p.pot > 80.0 and rng.randf() < 0.4 else (2 if p.pot > 73.0 and rng.randf() < 0.4 else int(rng.randf() < 0.4))
		p.house = _first_house(p)
	_christen(p)
	return p


func _build_body(p: Pug) -> void:
	var rng := w.rng
	p.style = String(STYLES.keys()[rng.randi_range(0, 4)])
	p.left = rng.randf() < (0.26 if p.nation in ["JPN", "PHI", "UKR", "KAZ", "UZB"] else 0.2)
	p.off.resize(Pug.KEYS.size())
	for i in Pug.KEYS.size():
		var key := Pug.KEYS[i]
		var lean := 5.5 if key in FOCUS[p.style] else 0.0
		p.off[i] = rng.randfn(lean, 7.5 if key in ["potencia", "queixo", "forca", "coracao"] else 4.6)
	p.level_out()
	p.cm = roundi(_frame(p.div) + rng.randfn(0.0, 4.4) + (3.0 if p.style == "distancia" else (-2.0 if p.style == "pressao" else 0.0)))
	p.reach = p.cm + roundi(rng.randfn(2.5, 4.0))
	for i in 5:
		p.temper[i] = clampi(roundi(rng.randfn(52.0, 19.0)), 3, 97)


func _first_house(p: Pug) -> int:
	var near := Atlas.houses_in(Atlas.region(p.nation))
	var weights: Array = []
	for h: int in near:
		var fit := float(Atlas.HOUSES[h][Atlas.H_SIZE]) if p.pot > 72.0 else 6.0 - float(Atlas.HOUSES[h][Atlas.H_SIZE])
		weights.append(fit * (4.0 if Atlas.HOUSES[h][Atlas.H_NATION] == p.nation else 1.0))
	var i := RngUtil.weighted_index(w.rng, weights)
	return int(near[i]) if i >= 0 else -1


func _christen(p: Pug) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = p.seed
	var origin := NameGenerator.pick_origin(rng, p.nation, fem(p.div), FighterGenerator.elite_t(p.level0))
	var n := NameGenerator.generate(rng, String(origin["c"]), used, fem(p.div), null, p.nation, {"eth": origin.eth, "born": 2027 + floori(p.born / 52.0)})
	p.first = String(n["first"])
	p.last = String(n["last"])
	p.flip = bool(n.get("family_first", false))
	p.city = Bio.home(rng, p.nation, String(origin["c"]))
	if p.city == "":
		var list: Array = DataDB.cities(p.nation)
		if not list.is_empty():
			p.city = String(list[rng.randi_range(0, mini(list.size() - 1, 14))][0])


func _enter(p: Pug) -> void:
	pugs[p.id] = p
	rows[p.div].append(p)
	place[p.id] = FAR


# ---------------------------------------------------------------- consulta

func pug(id: int) -> Pug:
	return pugs.get(id, null)


func name_of(id: int) -> String:
	if pugs.has(id):
		return pugs[id].name()
	return String(names[id][0]) if names.has(id) else "?"


func last_of(id: int) -> String:
	if pugs.has(id):
		return pugs[id].last
	return String(names[id][0]).get_slice(" ", String(names[id][0]).get_slice_count(" ") - 1) if names.has(id) else "?"


func div_of(id: int) -> int:
	return int(pugs[id].div) if pugs.has(id) else (int(names[id][5]) if names.has(id) else 0)


## Posição no mundo. Até o 15º é o ranking; daí para baixo cada nome simulado vale por
## vários que não aparecem, e o novato começa perto do 500º.
func rank_of(id: int) -> int:
	if belts_of(id).size() > 0:
		return 0
	var ix := int(place.get(id, FAR))
	if ix >= FAR:
		var p := pug(id)
		return 640 if p == null else clampi(620 - roundi((p.rating - 36.0) * 8.0) - p.fights() * 6, 190, 640)
	return ix + 1 if ix < TOP else mini(400, roundi(TOP * exp((ix - TOP + 1) * 0.17)))


func belts_of(id: int) -> Array:
	var out: Array = []
	if id == 0 or not pugs.has(id):
		return out
	var d: int = pugs[id].div
	for k in BODIES.size():
		if int(belts[d][k]) == id:
			out.append(k)
	return out


func minors_of(id: int) -> Array:
	var out: Array = []
	for key: String in minor:
		if int(minor[key][0]) == id:
			out.append(key)
	return out


static func minor_level(key: String) -> int:
	var tag := key.get_slice(":", 1)
	return 1 if tag == "n" else (2 if tag == "c" else 3)


func foe_days(p: Pug, foe: int) -> int:
	var i := p.tape.size() - Pug.STRIDE
	while i >= 0:
		if p.tape[i + Pug.B_FOE] == foe:
			return w.week - p.tape[i + Pug.B_WEEK]
		i -= Pug.STRIDE
	return 9999


## Livre para lutar daqui a `lead` semanas: combates grandes são marcados com o
## boxeador ainda descansando do anterior.
func free_now(p: Pug, lead: int = 0) -> bool:
	return p != null and not p.gone and not p.booked and p.ready <= w.week + lead and p.agent != MINE and p.id != player


func guess(p: Pug) -> float:
	return p.skill * 0.6 + p.rating * 0.4


# ---------------------------------------------------------------- semana

func tick() -> void:
	w.week += 1
	var later: Array = []
	var now: Array = []
	for b: Dictionary in agenda:
		if int(b.week) <= w.week and not b.get("mine", false):
			now.append(b)
		else:
			later.append(b)
	agenda = later
	for b: Dictionary in now:
		_stage_bout(b)
	_road.clear()
	for d in rows.size():
		var list: Array = []
		for p: Pug in rows[d]:
			if p.role == Pug.ROAD and free_now(p):
				list.append(p)
		_road.append(list)
	for d in rows.size():
		_fill(d)
	if posmod(w.week, 4) == 0:
		for d in rows.size():
			_age(d)
			_rank(d)
			_orders(d)
	while results.size() > RESULT_LIMIT:
		results.pop_back()
	while feed.size() > FEED_LIMIT:
		feed.pop_back()


func _stage_bout(b: Dictionary) -> void:
	var p := pug(b.a)
	var q := pug(b.b)
	if p != null:
		p.booked = false
	if q != null:
		q.booked = false
	if p == null or q == null or p.gone or q.gone:
		return
	if w.rng.randf() < 0.045:
		# Corte no treino, mão machucada ou visto negado: a luta cai.
		var hurt := p if w.rng.randf() < 0.5 else q
		hurt.ready = w.week + w.rng.randi_range(6, 16)
		_tell("cancelada", [p.id, q.id], int(b.d), {"quem": hurt.id, "k": b.get("belts", [])})
		return
	settle(b, Quick.run(p, q, int(b.rounds), w.rng, 0.9 * int(b.get("home", 0))))


func _bout(p: Pug, q: Pug, rounds: int, extra: Dictionary = {}) -> Dictionary:
	var b := {"a": p.id, "b": q.id, "d": p.div, "rounds": rounds, "week": w.week, "belts": [], "minor": "", "elim": -1,
		"house": p.house, "home": 1, "city": 0}
	b.merge(extra, true)
	if not extra.has("city"):
		var size := 1 if rounds <= 6 else (2 if rounds == 8 else (3 if rounds == 10 else 5))
		b.city = Atlas.city_of(w.rng, p.nation, maxi(size, int(Atlas.HOUSES[p.house][Atlas.H_SIZE]) - 1 if p.house >= 0 else 1))
	if Atlas.region(Atlas.CITIES[b.city][1]) == Atlas.region(q.nation) and Atlas.region(p.nation) != Atlas.region(q.nation):
		b.home = -1
	elif p.nation == q.nation:
		b.home = 0
	return b


func _book(b: Dictionary, weeks: int) -> void:
	b.week = w.week + weeks
	pugs[b.a].booked = true
	pugs[b.b].booked = true
	agenda.append(b)


## Casa as lutas da semana numa categoria: cinturões primeiro, depois as promessas,
## por fim quem só precisa trabalhar.
func _fill(d: int) -> void:
	_title_bouts(d)
	var free: Array = []
	for p: Pug in rows[d]:
		if free_now(p):
			free.append(p)
	RngUtil.shuffle(w.rng, free)
	# Adversário de aluguel luta onde chamam: o da categoria vizinha também atende.
	var ladder := ladder_of(d)
	var at := ladder.find(d)
	var near: Array = free.duplicate()
	for step: int in [-1, 1]:
		if at + step >= 0 and at + step < ladder.size():
			near.append_array(_road[ladder[at + step]])
	for turn in 2:
		for p: Pug in free:
			if p.booked or p.ready > w.week or p.role == Pug.ROAD or belts[d].has(p.id):
				continue
			if (turn == 0) != (p.role == Pug.STAR or int(place[p.id]) < TOP):
				continue
			_find_work(d, p, near if p.role == Pug.STAR and p.fights() < 16 else free)


func _find_work(d: int, p: Pug, free: Array) -> void:
	var rng := w.rng
	var n := p.fights()
	var spot := int(place[p.id])
	var easy := 0.0
	var ranked := spot < TOP and (p.role != Pug.STAR or n >= 14)
	if ranked:
		easy = rng.randf_range(-3.0, 9.0)
	elif p.role == Pug.STAR:
		easy = rng.randf_range(19.0, 28.0) if n < 8 else (rng.randf_range(13.0, 21.0) if n < 14 else (rng.randf_range(6.0, 14.0) if n < 20 else rng.randf_range(-1.0, 8.0)))
	else:
		easy = rng.randf_range(0.0, 11.0) if n < 8 else rng.randf_range(-4.0, 7.0)
	var mine := guess(p)
	var aim := mine - easy
	var guard := p.role == Pug.STAR and n < 16
	var best: Pug = null
	var score := 20.0 if guard else 9.0
	for q: Pug in free:
		if q == p or q.booked or q.ready > w.week or belts[q.div].has(q.id):
			continue
		if q.role == Pug.STAR and q.fights() < 14 and not (ranked and n >= 16):
			continue
		var there := guess(q)
		if guard and mine - there < easy - 6.0:
			continue
		if int(place[q.id]) < TOP and not ranked and spot > 24:
			continue
		var miss := absf(there - aim)
		if q.role == Pug.ROAD:
			miss -= 4.0 if guard else 1.5
		if miss < score and foe_days(p, q.id) > 60:
			score = miss
			best = q
	if best == null:
		return
	var rounds := 10 if ranked else (4 if n < 5 else (6 if n < 9 else (8 if n < 15 else 10)))
	if fem(d) and rounds > 8 and not ranked:
		rounds = 8
	var b := _bout(p, best, rounds)
	if rounds == 10 and p.role != Pug.ROAD and best.role != Pug.ROAD:
		b.minor = _minor_at_stake(p, best)
	if ranked and int(place[best.id]) < TOP:
		_book(b, rng.randi_range(5, 9))
	else:
		settle(b, Quick.run(p, best, rounds, rng, 0.9 * int(b.home)))


func _minor_at_stake(p: Pug, q: Pug) -> String:
	for r: Pug in [p, q]:
		for key: String in minors_of(r.id):
			if key.begins_with("%d:" % p.div) and _minor_fits(key, p) and _minor_fits(key, q):
				return key
	if w.rng.randf() > 0.4:
		return ""
	var options: Array = ["%d:i:%d" % [p.div, w.rng.randi_range(0, 3)]]
	if Atlas.region(p.nation) == Atlas.region(q.nation):
		options.append("%d:c:%d" % [p.div, Atlas.region(p.nation)])
	if p.nation == q.nation:
		options.append("%d:n:%s" % [p.div, p.nation])
	options.reverse()
	for key: String in options:
		if not minor.has(key) or int(minor[key][0]) == 0 or not pugs.has(int(minor[key][0])):
			return key
	return ""


func _minor_fits(key: String, p: Pug) -> bool:
	match key.get_slice(":", 1):
		"n": return p.nation == key.get_slice(":", 2)
		"c": return Atlas.region(p.nation) == int(key.get_slice(":", 2))
	return true


# ---------------------------------------------------------------- cinturões mundiais

func _title_bouts(d: int) -> void:
	var seen: Array = []
	for k in BODIES.size():
		var id := int(belts[d][k])
		if id == 0:
			if w.rng.randf() < 0.3 and not _staked(d, k):
				_fill_vacant(d, k)
			continue
		if seen.has(id):
			continue
		seen.append(id)
		var champ := pug(id)
		if free_now(champ, 9) and w.rng.randf() < 0.3:
			_defense(d, champ)


## Próxima luta do campeão: o obrigatório que está vencendo, o dono de outro cinturão
## ou alguém do ranking da entidade, sempre com semanas de antecedência.
func _defense(d: int, champ: Pug) -> void:
	var rng := w.rng
	var mine := belts_of(champ.id)
	var rounds := int(DIVISIONS[d][3])
	var lead := maxi(rng.randi_range(6, 11), champ.ready - w.week)
	for k: int in mine:
		var rival := pug(int(reign[d][k][R_RIVAL]))
		if rival != null and int(reign[d][k][R_DUE]) - w.week < 30 and free_now(rival, 14):
			_book(_bout(champ, rival, rounds, {"belts": mine, "due": k}), maxi(lead, rival.ready - w.week))
			return
	if rng.randf() < 0.3:
		for k in BODIES.size():
			var other := pug(int(belts[d][k]))
			if other != null and other != champ and free_now(other, 14):
				var all := mine.duplicate()
				all.append_array(belts_of(other.id))
				all.sort()
				_book(_bout(champ, other, rounds, {"belts": all, "unify": true}), maxi(lead, other.ready - w.week))
				return
	var pool: Array = []
	for id: int in tops[d][mine[0]]:
		var q := pug(id)
		if free_now(q, lead) and belts_of(id).is_empty() and foe_days(champ, id) > 40 and not _named(d, id):
			pool.append(q)
	if pool.is_empty():
		return
	var pick: Pug = pool[0] if rng.randf() < 0.3 else pool[rng.randi_range(0, pool.size() - 1)]
	_book(_bout(champ, pick, rounds, {"belts": mine}), lead)


## Já há luta marcada valendo este cinturão.
func _staked(d: int, k: int) -> bool:
	for b: Dictionary in agenda:
		if int(b.d) == d and (b.belts as Array).has(k):
			return true
	return false


## Já é o desafiante oficial de alguma entidade nesta categoria.
func _named(d: int, id: int) -> bool:
	for k in BODIES.size():
		if int(reign[d][k][R_RIVAL]) == id:
			return true
	return false


func _fill_vacant(d: int, k: int) -> void:
	var pair: Array = []
	for id: int in tops[d][k]:
		var q := pug(id)
		if free_now(q, 9) and belts_of(id).is_empty():
			pair.append(q)
			if pair.size() == 2:
				break
	if pair.size() == 2:
		_book(_bout(pair[0], pair[1], int(DIVISIONS[d][3]), {"belts": [k], "vacant": true}), w.rng.randi_range(9, 13))


## Uma vez por mês cada entidade cobra o campeão: nomeia desafiante depois de nove
## meses, marca eliminatória e tira o cinturão de quem deixa o prazo passar.
func _orders(d: int) -> void:
	for k in BODIES.size():
		var id := int(belts[d][k])
		var r: Array = reign[d][k]
		if id == 0 or ((id == player or (pugs.has(id) and pugs[id].agent == MINE)) and _waits_turn(d, k)):
			continue
		if not pugs.has(id):
			vacate(d, k, "aposentadoria")
			continue
		if int(r[R_RIVAL]) != 0:
			var rival := pug(int(r[R_RIVAL]))
			if rival == null or not belts_of(rival.id).is_empty() or rival.div != d:
				r[R_RIVAL] = 0
			elif w.week > int(r[R_DUE]) + 12 and not pugs[id].booked and id != player and pugs[id].agent != MINE:
				vacate(d, k, "prazo")
			continue
		if w.week - int(r[R_LAST]) < MANDATORY - 13:
			continue
		var pool: Array = []
		for c: int in tops[d][k].slice(0, 6):
			if belts_of(c).is_empty() and foe_days(pugs[id], c) > 30 and not _named(d, c) and free_now(pug(c), 12):
				pool.append(pug(c))
		if pool.size() >= 2 and w.rng.randf() < 0.55:
			_book(_bout(pool[0], pool[1], int(DIVISIONS[d][3]), {"elim": k}), w.rng.randi_range(12, 15))
			r[R_LAST] = w.week - MANDATORY + 30
		elif not pool.is_empty() and w.week - int(r[R_LAST]) >= MANDATORY:
			name_rival(d, k, pool[0].id)


## Campeão do jogador com mais de um cinturão cumpre uma obrigação por vez: as entidades se
## revezam. No resto do mundo elas brigam entre si, e é por isso que os títulos se separam.
func _waits_turn(d: int, k: int) -> bool:
	var id := int(belts[d][k])
	var mine := int(reign[d][k][R_RIVAL])
	for other in BODIES.size():
		if other == k or int(belts[d][other]) != id or int(reign[d][other][R_RIVAL]) == 0:
			continue
		if mine == 0:
			return true
		if int(reign[d][other][R_DUE]) < int(reign[d][k][R_DUE]) or (int(reign[d][other][R_DUE]) == int(reign[d][k][R_DUE]) and other < k):
			reign[d][k][R_RIVAL] = 0
			reign[d][k][R_LAST] = w.week - MANDATORY + 26
			return true
	return false


func name_rival(d: int, k: int, id: int) -> void:
	reign[d][k][R_RIVAL] = id
	reign[d][k][R_DUE] = w.week + 26
	_tell("obrigatoria", [id, int(belts[d][k])], d, {"k": [k]})


func vacate(d: int, k: int, why: String) -> void:
	var id := int(belts[d][k])
	if id == 0:
		return
	_close_reign(d, k)
	belts[d][k] = 0
	reign[d][k] = [w.week, 0, w.week, 0, 0]
	_crown_head(d)
	_tell("vago", [id], d, {"k": [k], "porque": why})


func _close_reign(d: int, k: int) -> void:
	var list: Array = lineage[d][k]
	list.append([int(belts[d][k]), int(reign[d][k][R_SINCE]), w.week, int(reign[d][k][R_DEFENSES])])


func _crown_head(d: int) -> void:
	# Cabeça da categoria: quem tem mais cinturões; no empate, o de melhor cotação.
	var best := 0
	var top := -1.0
	for k in BODIES.size():
		var p := pug(int(belts[d][k]))
		if p != null:
			var v := belts_of(p.id).size() * 100.0 + p.rating
			if v > top:
				top = v
				best = p.id
	crowns[d] = best


# ---------------------------------------------------------------- resultado

## Fecha uma luta do mundo, jogada ou não: cartéis, cotação, cinturões e notícia.
func settle(b: Dictionary, r: Array) -> Dictionary:
	var p: Pug = pugs[b.a]
	var q: Pug = pugs[b.b]
	var pair: Array = [p, q]
	var d := int(b.d)
	var side := int(r[0])
	var ko := int(r[1]) in [Quick.KO, Quick.TKO]
	var was: Array = [Pug.pack_record(p), Pug.pack_record(q)]
	var ranks: Array = [rank_of(p.id), rank_of(q.id)]
	var expect := Quick.edge(p.rating - q.rating, 10)
	var score := 0.5 if side < 0 else float(side == 0)
	var mask := 0
	for k: int in b.get("belts", []):
		mask |= 1 << k
	var key := String(b.get("minor", ""))
	var level := minor_level(key) if key != "" else 0
	var old_belts: Array = (belts[d] as Array).duplicate()
	var gap := clampf(q.rating - p.rating, -20.0, 20.0) * (1.0 if side == 0 else -1.0)
	p.rating += (7.0 if p.fights() < 16 else 4.6) * (score - expect)
	q.rating -= (7.0 if q.fights() < 16 else 4.6) * (score - expect)
	for i in 2:
		var x: Pug = pair[i]
		var y: Pug = pair[1 - i]
		var res := 1 if side < 0 else (2 if side == i else 0)
		x.tape.append_array(PackedInt32Array([w.week, y.id,
			Pug.code(res, int(r[1]), int(r[2]), int(b.rounds), mask, level, int(b.get("elim", -1)) >= 0, int(b.get("home", 0)) == (1 if i == 0 else -1)),
			int(was[1 - i]), int(b.get("city", 0))]))
		x.rec[Pug.D if res == 1 else (Pug.W if res == 2 else Pug.L)] += 1
		if ko:
			x.rec[Pug.KW if res == 2 else Pug.KL] += 1
		x.streak = maxi(1, x.streak + 1) if res == 2 else (0 if res == 1 else mini(-1, x.streak - 1))
		x.last_week = w.week
		if res == 2:
			var shine := 0.45 + y.fame * 0.045 + level * 0.6 + (0.7 if ko else 0.0)
			if mask != 0:
				shine += (3.2 if old_belts.has(x.id) else 7.0) + 2.0 * ((b.belts as Array).size() - 1)
			x.fame = minf(100.0, x.fame + shine * clampf(1.12 - x.fame / 96.0, 0.06, 1.0))
		elif res == 0:
			x.fame = maxf(1.0, x.fame * (0.95 if not ko else 0.9))
			x.wear += 2.4 if ko else 0.8
		x.ready = w.week + _rest(x, ko and res == 0)
	_move_belts(b, side, d)
	if side >= 0 and key != "":
		_move_minor(key, int(pair[side].id))
	var item := {"week": w.week, "d": d, "a": p.id, "b": q.id, "r": [side, int(r[1]), int(r[2])], "rounds": int(b.rounds),
		"belts": b.get("belts", []), "minor": key, "elim": int(b.get("elim", -1)), "ranks": ranks, "recs": was,
		"city": int(b.get("city", 0)), "house": int(b.get("house", -1)), "gap": snappedf(gap, 0.1)}
	if b.has("unify"):
		item.unify = true
	if mask != 0 or level != 0 or int(item.elim) >= 0 or mini(ranks[0], ranks[1]) <= TOP or b.has("mine"):
		results.push_front(item)
		_report(item)
	return item


func _rest(x: Pug, stopped: bool) -> int:
	var spot := int(place.get(x.id, FAR))
	var gap := 15.0
	if belts[x.div].has(x.id):
		gap = 22.0
	elif x.role == Pug.ROAD:
		gap = 4.2
	elif spot < TOP:
		gap = 18.0
	elif x.role == Pug.STAR:
		gap = 7.5 if x.fights() < 10 else 11.5
	return maxi(9 if stopped else 2, roundi(w.rng.randfn(gap, gap * 0.22)))


func _move_belts(b: Dictionary, side: int, d: int) -> void:
	var stake: Array = b.get("belts", [])
	if stake.is_empty():
		if int(b.get("elim", -1)) >= 0 and side >= 0:
			name_rival(d, int(b.elim), int(b.a if side == 0 else b.b))
		return
	for k: int in stake:
		var old := int(belts[d][k])
		var r: Array = reign[d][k]
		var fresh := int(b.a if side == 0 else b.b) if side >= 0 else old
		if b.has("due") and (int(r[R_RIVAL]) in [int(b.a), int(b.b)]):
			r[R_RIVAL] = 0
			r[R_LAST] = w.week
		if fresh == old:
			if old != 0:
				r[R_DEFENSES] = int(r[R_DEFENSES]) + 1
			continue
		if old != 0:
			_close_reign(d, k)
		belts[d][k] = fresh
		reign[d][k] = [w.week, 0, w.week, 0, 0]
		pugs[fresh].crowned += 1
		if int(r[R_RIVAL]) not in [0, fresh]:
			reign[d][k][R_RIVAL] = r[R_RIVAL]
			reign[d][k][R_DUE] = maxi(w.week + 20, int(r[R_DUE]))
	_crown_head(d)


func _move_minor(key: String, winner: int) -> void:
	var now: Array = minor.get(key, [0, w.week, 0])
	if int(now[0]) == winner:
		now[2] = int(now[2]) + 1
		minor[key] = now
	else:
		minor[key] = [winner, w.week, 0]


# ---------------------------------------------------------------- mês

func _eligible(p: Pug, loose: bool = false) -> bool:
	if belts[p.div].has(p.id):
		return true
	if loose:
		return p.fights() >= 5 and p.rec[Pug.W] > p.rec[Pug.L] and w.week - p.last_week < 90
	return p.role != Pug.ROAD and p.fights() >= (6 if fem(p.div) else 8) and p.rec[Pug.W] >= p.rec[Pug.L] * 2 and w.week - p.last_week < 78


func merit(p: Pug) -> float:
	var short := maxi(0, (11 if fem(p.div) else 19) - p.fights())
	return p.rating + clampf((p.rec[Pug.W] - p.rec[Pug.L]) * 0.2, -5.0, 5.0) + clampf(p.streak * 0.45, -3.0, 3.5) + p.fame * 0.02 - short * 0.9 - maxf(0.0, w.week - p.last_week - 40) * 0.12


func _rank(d: int) -> void:
	var list: Array = []
	for p: Pug in rows[d]:
		place[p.id] = FAR
		if _eligible(p):
			list.append([merit(p), p.id])
	if list.size() < TOP + 5:
		# Categoria em ano fraco: quem tem mais vitórias que derrotas completa a lista, lá embaixo.
		for p: Pug in rows[d]:
			if not _eligible(p) and _eligible(p, true):
				list.append([merit(p) - 12.0, p.id])
	list.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0] if x[0] != y[0] else x[1] < y[1])
	var ids: Array = []
	for row: Array in list:
		place[row[1]] = ids.size()
		ids.append(row[1])
	order[d] = ids
	for k in BODIES.size():
		before[d][k] = tops[d][k]
		var own: Array = []
		for row: Array in list.slice(0, 34):
			var p: Pug = pugs[row[1]]
			if int(belts[d][k]) == p.id or not belts_of(p.id).is_empty():
				continue
			var tilt: float = Atlas.LEAN[Atlas.region(p.nation)][k] + float((p.seed >> (k * 5)) & 31) * 0.1
			if minor.has("%d:i:%d" % [d, k]) and int(minor["%d:i:%d" % [d, k]][0]) == p.id:
				tilt += 2.5
			if int(reign[d][k][R_RIVAL]) == p.id:
				tilt += 30.0
			own.append([float(row[0]) + tilt, p.id])
		own.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0] if x[0] != y[0] else x[1] < y[1])
		var top: Array = []
		for row: Array in own.slice(0, TOP):
			top.append(row[1])
		tops[d][k] = top


func _age(d: int) -> void:
	var rng := w.rng
	var out: Array = []
	for p: Pug in rows[d]:
		if p.id == player or p.agent == MINE:
			continue
		grow(p, 1.0)
		p.fame = maxf(1.0, p.fame - fade(p.fame))
		var years := p.age(w.week)
		var n := p.fights()
		if p.role != Pug.ROAD and p.crowned == 0:
			if (p.role != Pug.STAR and n >= 6 and p.rec[Pug.L] >= p.rec[Pug.W] * 0.8) or (n >= 20 and p.streak <= -3 and p.skill < 60.0):
				p.role = Pug.ROAD
		if p.role == Pug.STAR and n >= 8 and p.rec[Pug.L] >= 4 and p.pot < 70.0:
			p.role = Pug.PLAIN
		if p.booked:
			continue
		var quit := 0.0
		if years > 39.5:
			quit = 0.1
		elif years > 35.5:
			quit = 0.02 if p.role == Pug.ROAD else 0.032
		elif p.role == Pug.ROAD:
			quit = 0.008
		elif p.streak <= -3:
			quit = 0.07
		elif n >= 3 and p.role != Pug.STAR and p.rec[Pug.L] > p.rec[Pug.W]:
			quit = 0.04
		elif years > 32.0 and p.rec[Pug.L] > 6 and int(place[p.id]) > 20:
			quit = 0.025
		if p.crowned > 0 and ((p.streak <= -2 and years > 32.0) or years > 36.5):
			quit = maxf(quit, 0.1)
		if w.week - p.last_week > 75:
			quit = maxf(quit, 0.15)
		if belts[d].has(p.id):
			quit *= 0.2
		if rng.randf() < quit:
			out.append(p)
	for p: Pug in out:
		retire(p)
	for p: Pug in rows[d].duplicate():
		if p.id != player and p.agent != MINE and not p.booked and rng.randf() < _climb(p):
			move_up(p)
	while rows[d].size() < SLOTS[d]:
		_enter(_birth(d, maxf(18.0, rng.randfn(21.2, 1.9))))


## Chance mensal de subir de categoria: o corpo que não seca mais, o campeão que já
## limpou a casa atrás de outro cinturão, o derrotado que recomeça mais pesado.
func _climb(p: Pug) -> float:
	var ladder := ladder_of(p.div)
	if ladder.find(p.div) >= ladder.size() - 1 or p.fights() < 10 or p.role == Pug.ROAD:
		return 0.0
	var chance := 0.0035
	if belts[p.div].has(p.id):
		for k: int in belts_of(p.id):
			if int(reign[p.div][k][R_DEFENSES]) >= 3:
				chance = 0.022
	elif p.crowned > 0 and p.streak < 0:
		chance = 0.02
	return chance * (1.4 if p.cm > _frame(p.div) else 0.7)


func _frame(d: int) -> float:
	var limit := float(DIVISIONS[d][2])
	return (99.0 + 16.6 * pow(limit, 0.345)) if fem(d) else (101.0 + 17.2 * pow(limit if limit > 0.0 else 108.0, 0.345))


func move_up(p: Pug) -> void:
	var ladder := ladder_of(p.div)
	var to := ladder[ladder.find(p.div) + 1]
	for k: int in belts_of(p.id):
		vacate(p.div, k, "subiu")
	for key: String in minors_of(p.id):
		minor[key][0] = 0
	for k in BODIES.size():
		if int(reign[p.div][k][R_RIVAL]) == p.id:
			reign[p.div][k][R_RIVAL] = 0
	rows[p.div].erase(p)
	_tell("subiu", [p.id], to, {"de": p.div})
	p.div = to
	p.skill -= 1.2
	p.rating -= 1.5
	rows[to].append(p)
	place[p.id] = FAR


## O público esquece: quem está no topo precisa aparecer para continuar lá.
static func fade(fame: float) -> float:
	return 0.05 + fame * fame * 0.00011


## Um mês de idade: cresce até o auge, estabiliza e cai. Os socos levados antecipam a queda.
func grow(p: Pug, months: float) -> void:
	var years := p.age(w.week)
	var old := p.skill
	if years < p.peak + 2.5:
		var goal := _growth(p, years)
		if goal > p.skill:
			p.skill += (goal - p.skill) * 0.1 * months
	else:
		p.skill -= (0.05 + 0.02 * (years - p.peak - 2.5)) * (1.0 + p.wear * 0.02) * months
		p.off[4] -= 0.045 * months
		p.off[6] -= (0.035 + p.wear * 0.0015) * months
		p.off[8] += 0.035 * months
		p.level_out()
	if p.skill < old and p.skill < 28.0:
		p.skill = 28.0


func retire(p: Pug) -> void:
	p.gone = true
	var d := p.div
	for k in BODIES.size():
		if int(belts[d][k]) == p.id:
			vacate(d, k, "aposentadoria")
	for key: String in minors_of(p.id):
		minor[key][0] = 0
	names[p.id] = [p.name(), p.nation, Pug.pack_record(p), p.rec[Pug.KW], p.crowned, d, w.week]
	var score := legend(p)
	if score >= 62.0:
		hall.append([p.id, w.week + 156, snappedf(score, 0.1)])
	if p.crowned > 0 or p.fame > 30.0:
		_tell("aposentou", [p.id], d, {})
	rows[d].erase(p)
	pugs.erase(p.id)
	place.erase(p.id)
	w.fighters.erase(p.id)


## Peso de uma carreira para o Hall da Fama.
func legend(p: Pug) -> float:
	return p.crowned * 7.0 + defenses_of(p.id) * 4.0 + p.rec[Pug.W] * 0.25 - p.rec[Pug.L] * 0.5


func defenses_of(id: int) -> int:
	var n := 0
	for d in lineage.size():
		for k in BODIES.size():
			for r: Array in lineage[d][k]:
				if int(r[0]) == id:
					n += int(r[3])
			if int(belts[d][k]) == id:
				n += int(reign[d][k][R_DEFENSES])
	return n


# ---------------------------------------------------------------- notícias

func _tell(kind: String, ids: Array, d: int, more: Dictionary) -> void:
	if w.week < -26:
		return
	var item := {"week": w.week, "kind": kind, "ids": ids, "d": d}
	item.merge(more)
	feed.push_front(item)


func _report(item: Dictionary) -> void:
	if w.week < -26:
		return
	var side: int = item.r[0]
	var big := not (item.belts as Array).is_empty()
	var upset: bool = side >= 0 and float(item.gap) > 7.0
	if big or upset or int(item.elim) >= 0:
		feed.push_front({"week": w.week, "kind": "luta", "ids": [item.a, item.b], "d": item.d, "luta": item, "zebra": upset})
