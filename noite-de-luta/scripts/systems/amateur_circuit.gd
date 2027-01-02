extends RefCounted
## O circuito amador do modo Atleta, do interclubes do bairro ao Mundial, com as regras do MMA amador de verdade: três
## rounds de três minutos, caneleira, sem cotovelo, balança toda manhã em que se luta, eliminatória simples com dois
## bronzes e afastamento para quem cai nocauteado. O que manda no campeonato é o corpo: quem vence de manhã luta de novo
## à tarde com a canela da primeira, e só dá tempo de fazer três coisas entre uma e outra.
##
## Estado em `w.athlete.am`: from (semana em que começou), entry (inscrição), cup (campeonato em andamento), pool (rivais
## da geração, com ficha própria, fora do mundo profissional até assinarem), log (campeonatos feitos), pts, m [ouro,
## prata, bronze], scout (quanto os olheiros já viram), job, grant, last, pro (semana em que virou profissional).
const Book := preload("res://scripts/systems/amateur_book.gd")
const Day := preload("res://scripts/systems/gym_day.gd")
const People := preload("res://scripts/systems/athlete_people.gd")
const Night := preload("res://scripts/systems/fight_night.gd")
const RT := "res://scripts/systems/athlete_camp.gd"

## n: inscritos; plan: em que dia cai cada rodada; pts: pontos por colocação (1º, 2º, 3º, quartas, oitavas); fee:
## inscrição; trip: viagem e hotel; seen: quanto os olheiros enxergam de uma medalha de ouro ali.
const KINDS := {
	"inter": {"n": 2, "plan": [0], "pts": [12, 5], "fee": 25.0, "trip": 0.0, "seen": 1.0, "prize": [0, 0, 0]},
	"copa": {"n": 8, "plan": [0, 0, 0], "pts": [45, 28, 16, 6], "fee": 60.0, "trip": 90.0, "seen": 4.0, "prize": [150, 80, 0]},
	"est": {"n": 8, "plan": [0, 1, 1], "pts": [80, 50, 30, 10], "fee": 70.0, "trip": 260.0, "seen": 8.0, "prize": [300, 150, 80]},
	"nac": {"n": 16, "plan": [0, 0, 1, 2], "pts": [200, 130, 80, 35, 12], "fee": 110.0, "trip": 740.0, "seen": 18.0, "prize": [900, 500, 250]},
	"cont": {"n": 8, "plan": [0, 1, 2], "pts": [320, 210, 130, 50], "fee": 0.0, "trip": 420.0, "seen": 24.0, "prize": [1500, 800, 400]},
	"mun": {"n": 16, "plan": [0, 1, 2, 3], "pts": [600, 400, 250, 110, 40], "fee": 0.0, "trip": 560.0, "seen": 40.0, "prize": [4000, 2000, 1000]},
}
## O ano do circuito: [competição, semana do ano]. Cada data anda uma semana para um lado ou para o outro.
const YEAR := [["inter", 3], ["copa", 7], ["inter", 11], ["est", 15], ["inter", 19], ["copa", 22], ["nac", 26], ["inter", 30],
	["cont", 34], ["copa", 38], ["inter", 42], ["mun", 46], ["inter", 50]]
const LOCAL := 9
const NATIONAL := 7
const ROUND_S := 180.0
## Regulamento do MMA amador, no formato do motor.
const RULES := {"round_s": ROUND_S, "elbows": false, "ground_knees": false, "forced": true, "weigh": "mesmo_dia", "amador": true}
## Tempos livres antes de cada luta do dia e na noite de um dia para o outro.
const BLOCKS := 3
const EVENING := 2
## Água que sai em casa, na véspera, sem custar nada; e o máximo que sai de todo jeito.
const EASY := 0.02
const WATER := 0.055
const ORDER := ["gelo", "deita", "come", "video", "fisio", "familia", "aquece"]
const KEEP := 40
## Gente guardada na geração, e o que a vida de quem ainda não recebe por luta custa por semana.
const CROWD := 34
const LIVING := 80.0

static var _cards := {}
static var _booked: Bout


static func state(w: GameWorld) -> Dictionary:
	return w.athlete.get("am", {}) if w != null else {}


## Ainda é amador e está no circuito.
static func on(w: GameWorld) -> bool:
	var s := state(w)
	return not s.is_empty() and int(s.get("pro", -1)) < 0


static func begin(w: GameWorld, f: Fighter) -> void:
	if f.is_pro() or not state(w).is_empty():
		return
	w.athlete["am"] = {"from": w.week, "pool": [], "entry": {}, "cup": {}, "log": [], "pts": [], "m": [0, 0, 0], "scout": 0.0,
		"job": "aula", "last": -99, "done": [], "run": 0, "best_run": 0, "fast": [], "w0": int(f.amateur.get("w", 0)), "l0": int(f.amateur.get("l", 0))}
	var tw := _maker(w, "turma")
	var base := float(f.level())
	for i in LOCAL:
		_keep(w, _rival(w, tw, f, "est", clampf(tw.rng.randfn(lerpf(39.0, base, 0.5), 2.6), 33.0, 47.0)))
	for i in NATIONAL:
		_keep(w, _rival(w, tw, f, "nac", clampf(tw.rng.randfn(45.5, 2.4), 41.0, 51.0)))


# --- Gente -------------------------------------------------------------------------------------

## Um mundo de rascunho para gerar atletas sem mexer no sorteio nem no elenco da carreira.
static func _maker(w: GameWorld, salt: Variant) -> GameWorld:
	var tw := GameWorld.new()
	tw.seed = w.seed
	tw.week = maxi(1, w.week)
	tw.rng.seed = hash([w.seed, "amador", salt])
	tw.next_id = w.next_id
	for row: Dictionary in state(w).get("pool", []):
		tw.fighters[int(row.id)] = live(row)
	return tw


static func _keep(w: GameWorld, row: Dictionary) -> void:
	(state(w).pool as Array).append(row)


## Esquece quem passou uma vez, perdeu e nunca mais voltou: a geração cabe numa turma.
static func _prune(w: GameWorld) -> void:
	var s := state(w)
	var pool: Array = s.pool
	if pool.size() <= CROWD:
		return
	var rate := func(p: Dictionary) -> float:
		return 30.0 * (int(p.met[0]) + int(p.met[1]) - 1) + 20.0 * (int(p.m[0]) + int(p.m[1])) + 0.2 * _sum(p.p, w.week) + (25.0 if String(p.reg) != "est" else 0.0) - 0.3 * (w.week - int((p.get("last", [w.week - 60]) as Array)[0]))
	var opp := int((s.entry as Dictionary).get("opp", -1))
	pool.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(rate.call(a)) > float(rate.call(b)))
	s["pool"] = pool.slice(0, CROWD) + pool.slice(CROWD).filter(func(p: Dictionary) -> bool: return int(p.id) == opp)


static func confed(nation: String) -> String:
	var c := String(DataDB.nation(nation).get("confed", "UEFA"))
	return "AFC" if c == "OFC" or not Book.CONT.has(c) else c


static func _nation(r: RandomNumberGenerator, c: String, fem: bool) -> String:
	for _i in 60:
		var n := FighterGenerator.pick_nation(r, fem, 50.0)
		if c == "" or confed(n) == c:
			return n
	return "BRA" if c == "CONMEBOL" else ("USA" if c == "CONCACAF" else ("JPN" if c == "AFC" else ("NGA" if c == "CAF" else "POL")))


static func _rival(w: GameWorld, tw: GameWorld, f: Fighter, reg: String, level: float) -> Dictionary:
	var r := tw.rng
	var nation := f.nation
	match reg:
		"cont":
			nation = _nation(r, confed(f.nation), f.is_female())
		"mun":
			nation = _nation(r, "", f.is_female())
	tw.next_id = maxi(tw.next_id, w.next_id)
	var c := FighterGenerator.make(tw, f.division, level, r.randi_range(18, 21) if reg == "est" else r.randi_range(19, 24), true, nation)
	w.next_id = maxi(w.next_id, tw.next_id)
	tw.fighters[c.id] = c
	if reg == "est":
		var near := _near(f.nation, home_city(w, f))
		c.city = String(near[r.randi_range(0, mini(near.size() - 1, 7))]) if not near.is_empty() else c.city
	var n: int = {"est": r.randi_range(1, 7), "nac": r.randi_range(8, 18), "cont": r.randi_range(12, 26), "mun": r.randi_range(15, 34)}[reg]
	var won := clampi(roundi(n * r.randf_range(0.52, 0.72 if reg == "est" else 0.9)), 0, n)
	c.amateur = {"w": won, "l": n - won}
	var was: Array = []
	if reg in ["est", "nac"]:
		# O que ele já pontuou antes de você chegar: a fila do ranking não começa vazia.
		was.append([w.week - r.randi_range(4, 40), r.randi_range(4, 48) if reg == "est" else r.randi_range(40, 150)])
	return {"id": c.id, "c": c.to_dict(), "reg": reg, "p": was, "m": [0, 0, 0], "met": [0, 0], "up": snappedf(r.randf_range(0.25, 0.7), 0.01), "v": 0, "since": w.week}


## O rival pronto para a tela e para a luta. A ficha guardada só muda quando ele treina ou luta.
static func live(row: Dictionary) -> Fighter:
	var key := hash([row.id, row.get("v", 0), (row.c as Dictionary).get("face", 0), (row.c as Dictionary).get("last", "")])
	if _cards.has(key):
		return _cards[key]
	if _cards.size() > 90:
		_cards.clear()
	var c := Fighter.from_dict((row.c as Dictionary).duplicate(true))
	_cards[key] = c
	return c


static func _store(row: Dictionary, c: Fighter) -> void:
	row["c"] = c.to_dict()
	row["v"] = int(row.get("v", 0)) + 1


static func find(w: GameWorld, id: int) -> Dictionary:
	var s := state(w)
	for row: Dictionary in s.get("pool", []):
		if int(row.id) == id:
			return row
	for row: Dictionary in (s.get("cup", {}) as Dictionary).get("cards", []):
		if int(row.id) == id:
			return row
	return {}


## Qualquer um do circuito pelo número, o atleta incluído.
static func who(w: GameWorld, f: Fighter, id: int) -> Fighter:
	if id == f.id:
		return f
	var row := find(w, id)
	return live(row) if not row.is_empty() else null


static func record_text(c: Fighter) -> String:
	return "%d-%d" % [int(c.amateur.get("w", 0)), int(c.amateur.get("l", 0))]


# --- Ranking -----------------------------------------------------------------------------------

static func _sum(rows: Array, week: int) -> int:
	var n := 0
	for p: Array in rows:
		if week - int(p[0]) < 52:
			n += int(p[1])
	return n


static func points(w: GameWorld) -> int:
	return _sum(state(w).get("pts", []), w.week)


## Ranking nacional da categoria, pontos dos últimos doze meses: [{"id", "pts", "me"}].
static func table(w: GameWorld, f: Fighter) -> Array:
	var out: Array = [{"id": f.id, "pts": points(w), "me": true}]
	for row: Dictionary in state(w).get("pool", []):
		if String(row.reg) in ["est", "nac"] and int(row.get("pro", -1)) < 0:
			out.append({"id": int(row.id), "pts": _sum(row.p, w.week), "me": false})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.pts) > int(b.pts) if int(a.pts) != int(b.pts) else int(a.id) < int(b.id))
	return out


static func rank_of(w: GameWorld, f: Fighter) -> int:
	var rows := table(w, f)
	for i in rows.size():
		if bool(rows[i].me):
			return i + 1
	return rows.size()


# --- Calendário --------------------------------------------------------------------------------

static func home_city(w: GameWorld, f: Fighter) -> String:
	var t := w.team(int(w.athlete.get("home", -1)))
	return t.city if t != null and t.nation == f.nation and t.city != "" else f.city


## Cidades da mesma região, da maior para a menor.
static func _near(nation: String, city: String) -> Array:
	var reg := Bio.region_at(nation, city)
	var rows: Array = DataDB.cities(nation).filter(func(c: Array) -> bool: return reg == "" or Bio.region_at(nation, String(c[0])) == reg)
	if rows.size() < 3:
		rows = DataDB.cities(nation).duplicate()
	rows.sort_custom(func(a: Array, b: Array) -> bool: return int(a[1]) > int(b[1]))
	return rows.map(func(c: Array) -> String: return String(c[0]))


static func event_at(w: GameWorld, f: Fighter, year: int, i: int) -> Dictionary:
	var k := String(YEAR[i][0])
	var kind: Dictionary = KINDS[k]
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed, "calendario amador", year, i])
	var shift := r.randi_range(-1, 1) if year > 0 or i > 0 else 0
	var ev := {"id": year * 100 + i, "k": k, "week": int(state(w).from) + year * 52 + int(YEAR[i][1]) + shift, "n": int(kind.n), "nation": f.nation, "city": home_city(w, f), "v": 0}
	var near := _near(f.nation, ev.city)
	match k:
		"copa":
			ev["v"] = r.randi_range(0, Book.CUPS.size() - 1)
			if not near.is_empty():
				ev["city"] = near[r.randi_range(0, mini(near.size() - 1, 5))]
		"est":
			ev["reg"] = Bio.region_at(f.nation, ev.city)
			if not near.is_empty():
				ev["city"] = near[r.randi_range(0, mini(near.size() - 1, 2))]
		"nac":
			var big: Array = DataDB.cities(f.nation).duplicate()
			big.sort_custom(func(a: Array, b: Array) -> bool: return int(a[1]) > int(b[1]))
			if not big.is_empty():
				ev["city"] = String(big[r.randi_range(0, mini(big.size() - 1, 4))][0])
		"cont":
			ev["cf"] = confed(f.nation)
			ev["nation"] = _nation(r, ev.cf, false)
			var there: Array = DataDB.cities(ev.nation)
			if not there.is_empty():
				ev["city"] = String(there[0][0])
		"mun":
			var spot: Array = Book.WORLD[absi(hash([w.seed, "sede", year])) % Book.WORLD.size()]
			ev["city"] = spot[0]
			ev["nation"] = spot[1]
	return ev


## As competições entre duas semanas, na ordem.
static func calendar(w: GameWorld, f: Fighter, from: int, to: int) -> Array:
	var zero := int(state(w).get("from", w.week))
	var out: Array = []
	for y in range(maxi(0, floori(float(from - zero - 2) / 52.0)), maxi(0, floori(float(to - zero + 2) / 52.0)) + 1):
		for i in YEAR.size():
			var ev := event_at(w, f, y, i)
			if int(ev.week) >= from and int(ev.week) <= to:
				out.append(ev)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.week) < int(b.week))
	return out


static func title(ev: Dictionary) -> String:
	var city := I18n.t(String(ev.get("city", "")))
	match String(ev.k):
		"inter":
			return I18n.t("Interclubes %s") % city
		"copa":
			return I18n.t(Book.CUPS[int(ev.get("v", 0))]) % city
		"est":
			var reg := String(ev.get("reg", ""))
			return I18n.t("Campeonato Regional") if reg == "" else I18n.t("Regional %s") % I18n.t(reg)
		"nac":
			return I18n.t("Campeonato Nacional")
		"cont":
			return I18n.t(String(Book.CONT[String(ev.get("cf", "UEFA"))]))
	return I18n.t("Mundial Amador")


static func venue(ev: Dictionary) -> String:
	match String(ev.k):
		"inter", "copa":
			return I18n.t("Ginásio Municipal")
		"est":
			return I18n.t("Ginásio do Estado")
		"nac":
			return I18n.t("Ginásio Nacional")
	return I18n.t("Arena")


static func round_name(alive: int, k := "") -> String:
	return I18n.t("Luta casada") if k == "inter" else I18n.t(String(Book.ROUND_NAMES.get(alive, "")))


static func days(ev: Dictionary) -> int:
	var plan: Array = KINDS[String(ev.k)].plan
	return int(plan.back()) + 1


## Medalha dele em `k` nos últimos doze meses: o lugar, ou 0.
static func _place(w: GameWorld, k: String) -> int:
	var best := 0
	for row: Dictionary in state(w).get("log", []):
		if String(row.k) == k and w.week - int(row.w) < 53 and int(row.place) <= 3:
			best = int(row.place) if best == 0 else mini(best, int(row.place))
	return best


## O caminho até cada campeonato: quem não passou por ele não entra.
static func earned(w: GameWorld, f: Fighter, k: String) -> bool:
	match k:
		"nac":
			return _place(w, "est") > 0 or _place(w, "copa") == 1 or rank_of(w, f) <= 5
		"cont":
			return _place(w, "nac") > 0 or rank_of(w, f) <= 2
		"mun":
			return _place(w, "cont") > 0 or _place(w, "nac") == 1 or rank_of(w, f) == 1
	return true


static func need(k: String) -> String:
	match k:
		"nac":
			return I18n.t("Medalha no Regional, título de Copa ou top 5 do ranking")
		"cont":
			return I18n.t("Medalha no Nacional ou top 2 do ranking")
		"mun":
			return I18n.t("Medalha no Continental, título Nacional ou primeiro do ranking")
	return ""


static func price(ev: Dictionary) -> float:
	return float(KINDS[String(ev.k)].fee) + float(KINDS[String(ev.k)].trip)


static func wallet(w: GameWorld, f: Fighter) -> float:
	return maxf(0.0, Fortuna.cash(f)) + maxf(0.0, w.user_team().balance)


static func _pay(w: GameWorld, f: Fighter, label: String, value: float) -> void:
	var pocket := clampf(Fortuna.cash(f), 0.0, value)
	if pocket > 0.0:
		Fortuna.spend(f, pocket)
	if value - pocket > 0.5:
		w.user_team().add_money(w.week, label, pocket - value)


## Por que ele não pode se inscrever ("" = pode).
static func gate(w: GameWorld, f: Fighter, ev: Dictionary) -> String:
	var s := state(w)
	var left := int(ev.week) - w.week
	if left < 0 or (s.done as Array).has(int(ev.id)):
		return I18n.t("Já passou")
	if f.suspension > left:
		return I18n.t("Suspensão médica até %s") % GameWorld.week_short(w.week + f.suspension)
	if not f.injury.is_empty() and int(f.injury.get("weeks", 1)) > left:
		return I18n.t("Lesão até %s") % GameWorld.week_short(w.week + int(f.injury.weeks))
	if not earned(w, f, String(ev.k)):
		return need(String(ev.k))
	var e: Dictionary = s.entry
	if not e.is_empty() and int(e.id) != int(ev.id) and int(e.week) >= w.week:
		return I18n.t("Inscrição feita em outra competição")
	if wallet(w, f) < price(ev):
		return I18n.t("Faltam %s") % Fmt.money(price(ev) - wallet(w, f))
	return ""


static func enter(w: GameWorld, f: Fighter, ev: Dictionary) -> bool:
	if gate(w, f, ev) != "":
		return false
	var s := state(w)
	_pay(w, f, "Inscrição e viagem", price(ev))
	s["entry"] = ev.duplicate(true)
	var late: Array = (s.get("vem", {}) as Dictionary).get("prox", [])
	s["vem"] = {str(int(ev.id)): late} if not late.is_empty() else {}
	if String(ev.k) == "inter":
		# O interclubes casa a luta antes: dá para saber quem vem.
		var row := _pick(w, f, "est", 1, hash([w.seed, ev.id, "casada"]))
		if not row.is_empty():
			s.entry["opp"] = int((row[0] as Dictionary).id)
	_booked = null
	load(RT).reset_plan(w, f)
	return true


## Desistiu da inscrição: a passagem volta pela metade, a taxa não volta.
static func leave(w: GameWorld, f: Fighter) -> void:
	var s := state(w)
	var e: Dictionary = s.entry
	if e.is_empty() or not (s.cup as Dictionary).is_empty():
		return
	var back := float(KINDS[String(e.k)].trip) * 0.5
	if back > 0.0:
		w.user_team().add_money(w.week, "Passagem devolvida", back)
	s["entry"] = {}
	_booked = null
	load(RT).reset_plan(w, f)


static func entry(w: GameWorld) -> Dictionary:
	var e: Dictionary = state(w).get("entry", {})
	return e if not e.is_empty() and on(w) and int(e.week) >= w.week else {}


## A inscrição no papel de luta marcada, para o camp saber quando é o dia. Número negativo: não existe no mundo.
static func date(w: GameWorld, f: Fighter) -> Bout:
	var e := entry(w)
	if e.is_empty() or f == null or f.id != int(w.athlete.get("id", -1)):
		return null
	var id := -1000 - int(e.id)
	if _booked == null or _booked.id != id or _booked.a != f.id or _booked.week != int(e.week):
		var b := Bout.new()
		b.id = id
		b.week = int(e.week)
		b.a = f.id
		b.b = int(e.get("opp", -1))
		b.division = f.division
		_booked = b
	return _booked


## Há campeonato hoje e ele ainda não acabou?
static func today(w: GameWorld) -> bool:
	var e := entry(w)
	return not e.is_empty() and int(e.week) == w.week and not bool((state(w).cup as Dictionary).get("over", false))


static func limit(f: Fighter) -> float:
	return WeightPlan.limit_of(f.division)


# --- A chave -----------------------------------------------------------------------------------

static func _pick(w: GameWorld, f: Fighter, reg: String, n: int, salt: int) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = salt
	var rows: Array = (state(w).pool as Array).filter(func(p: Dictionary) -> bool:
		return String(p.reg) == reg and int(p.get("pro", -1)) < 0 and int(p.get("out", -1)) <= w.week and int(p.id) != f.id)
	var out: Array = []
	while not rows.is_empty() and out.size() < n:
		out.append(rows.pop_at(r.randi_range(0, rows.size() - 1)))
	return out


## Quem entra na chave: gente da geração que o atleta já conhece e completa com estreantes de fora.
static func _field(w: GameWorld, f: Fighter, ev: Dictionary, n: int) -> Array:
	var k := String(ev.k)
	var mix: Array = {"inter": [["est", 1]], "copa": [["est", 4]], "est": [["est", 6]], "nac": [["nac", 7], ["est", 4]], "cont": [["cont", 4]], "mun": [["mun", 7], ["cont", 2]]}[k]
	var out: Array = []
	for it: Array in mix:
		out.append_array(_pick(w, f, String(it[0]), mini(int(it[1]), n - out.size()), hash([w.seed, ev.id, it[0]])))
	if k == "inter" and ev.has("opp"):
		var known := find(w, int(ev.opp))
		if not known.is_empty():
			return [known]
	var tw := _maker(w, ["chave", ev.id])
	var season := float(w.week - int(state(w).from)) / 52.0
	var base: float = {"inter": 38.0, "copa": 39.0, "est": 40.5, "nac": 44.5, "cont": 47.5, "mun": 49.5}[k]
	var reg := "est" if k in ["inter", "copa", "est"] else k
	while out.size() < n:
		# A turma nova chega um pouco mais pronta a cada temporada.
		out.append(_rival(w, tw, f, reg, clampf(tw.rng.randfn(base + 1.6 * season, 2.3), 34.0, 58.0)))
	return out


static func _seeding(w: GameWorld, rows: Array) -> Array:
	var ids := rows.duplicate()
	ids.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _sum(a.p, w.week) > _sum(b.p, w.week))
	return ids


## Sorteio com os quatro primeiros do ranking em lados separados da chave, como manda a regra.
static func _draw(w: GameWorld, f: Fighter, ev: Dictionary, rows: Array) -> Array:
	var all: Array = rows.duplicate()
	var me := {"id": f.id, "p": state(w).pts}
	all.append(me)
	all = _seeding(w, all)
	var n := all.size()
	var slots: Array = []
	slots.resize(n)
	slots.fill(-1)
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed, ev.id, "sorteio"])
	if n >= 8:
		var heads := [0, n / 2, 3 * n / 4, n / 4]
		for i in 4:
			slots[heads[i]] = int((all[i] as Dictionary).id)
		all = all.slice(4)
	var free: Array = []
	for i in n:
		if int(slots[i]) < 0:
			free.append(i)
	for row: Dictionary in all:
		var at: int = free.pop_at(r.randi_range(0, free.size() - 1))
		slots[at] = int(row.id)
	return slots


static func cup(w: GameWorld) -> Dictionary:
	return state(w).get("cup", {})


## Monta o campeonato desta semana: inscritos, sorteio e o corpo do atleta como ele chegou.
static func open_cup(w: GameWorld, f: Fighter) -> Dictionary:
	var s := state(w)
	if not (s.cup as Dictionary).is_empty():
		return s.cup
	var e: Dictionary = s.entry
	if e.is_empty() or int(e.week) != w.week:
		return {}
	var rows := _field(w, f, e, int(e.n) - 1)
	var known := {}
	for p: Dictionary in s.pool:
		known[int(p.id)] = true
	var slots := _draw(w, f, e, rows)
	var first: Array = []
	for i in range(0, slots.size(), 2):
		first.append([slots[i], slots[i + 1], -1, "", 0, 0])
	var kg := float(load(RT).state(w, f).kg)
	var top := limit(f)
	var over := maxf(0.0, (kg - top) / top)
	var body := fresh(3.0 * maxf(0.0, minf(over, WATER) - EASY))
	s["cup"] = {"ev": e.duplicate(true), "day": 0, "r": 0, "phase": "peso", "tree": [first], "body": body,
		"cards": rows.filter(func(p: Dictionary) -> bool: return not known.has(int(p.id))),
		"kg": snappedf(minf(kg, top) if over <= WATER else top * (1.0 + over - WATER), 0.1), "sweat": 0, "read": {}, "warm": 0.0, "full": 0.0, "left": 0,
		"acts": [], "fights": [], "nerve": _nerve(w, f, e), "over": false, "goal": "", "stars": 0, "fam": stands(w, f, e).map(func(p: Dictionary) -> int: return int(p.id))}
	return s.cup


## Frio na barriga: estreia, campeonato grande e sangue frio de cada um.
static func _nerve(_w: GameWorld, f: Fighter, e: Dictionary) -> float:
	var n := int(f.amateur.get("w", 0)) + int(f.amateur.get("l", 0))
	var big: float = {"inter": 0.0, "copa": 0.05, "est": 0.12, "nac": 0.22, "cont": 0.26, "mun": 0.34}[String(e.k)]
	return snappedf(clampf(0.52 - 0.035 * n + big - 0.4 * (float(Persona.profile(f).composure) - 0.5) - (f.morale - 55.0) * 0.003, 0.05, 0.95), 0.01)


## Quem da casa dele aparece: perto de casa vem quem gosta dele; longe, só em campeonato grande e com vínculo forte.
static func stands(w: GameWorld, f: Fighter, e: Dictionary) -> Array:
	var near: bool = String(e.k) in ["inter", "copa", "est"]
	var asked: Array = state(w).get("vem", {}).get(str(int(e.id)), [])
	var rows := People.all(w).filter(func(p: Dictionary) -> bool:
		return asked.has(int(p.id)) and not bool(p.get("gone", false)) and People.age(w, p) >= 16)
	for p: Dictionary in People.kin(w):
		if not asked.has(int(p.id)) and float(p.get("bond", 50.0)) >= (52.0 if near else 78.0) and People.age(w, p) >= 16:
			rows.append(p)
	return rows.slice(0, 3)


## Alguém prometeu aparecer: no campeonato inscrito ou, sem inscrição, no próximo em que ele entrar.
static func invite(w: GameWorld, id: int) -> void:
	var s := state(w)
	if s.is_empty():
		return
	var e := entry(w)
	var key := str(int(e.id)) if not e.is_empty() else "prox"
	var all: Dictionary = s.get("vem", {})
	var rows: Array = all.get(key, [])
	if not rows.has(id):
		rows.append(id)
	all[key] = rows
	s["vem"] = all


## [a, b, vencedor (0 ou 1), método, round, segundos] da luta do atleta nesta rodada.
static func mine(f: Fighter, c: Dictionary) -> Array:
	if c.is_empty() or int(c.r) >= (c.tree as Array).size():
		return []
	for m: Array in c.tree[int(c.r)]:
		if int(m[0]) == f.id or int(m[1]) == f.id:
			return m
	return []


static func foe(w: GameWorld, f: Fighter) -> Fighter:
	var m := mine(f, cup(w))
	return who(w, f, int(m[1]) if int(m[0]) == f.id else int(m[0])) if not m.is_empty() else null


static func alive(c: Dictionary) -> int:
	return (c.tree[int(c.r)] as Array).size() * 2


static func round_title(c: Dictionary) -> String:
	return round_name(alive(c), String((c.ev as Dictionary).k))


# --- Relógio do dia ------------------------------------------------------------------------------

const DAYS := ["Primeiro dia", "Segundo dia", "Terceiro dia", "Quarto dia"]
## Hora de cada luta do dia, em minutos, conforme quantas o dia tem, e quanto dura cada tempo livre.
const STARTS := {1: [840.0], 2: [660.0, 930.0], 3: [630.0, 840.0, 1080.0]}
const BLOCK_MIN := 42.0


## Que horas são agora no ginásio, em minutos.
static func clock(c: Dictionary) -> float:
	match String(c.phase):
		"peso":
			return 470.0 + 60.0 * int(c.sweat)
		"chave":
			return 540.0
		"noite":
			return 1290.0 - BLOCK_MIN * int(c.left)
		"podio", "fim":
			return 1160.0
	return due(c) - 12.0 - BLOCK_MIN * int(c.left)


## A que horas a mesa chama a próxima luta dele.
static func due(c: Dictionary) -> float:
	var plan: Array = KINDS[String(c.ev.k)].plan
	var day := int(c.day)
	var hours: Array = STARTS[clampi(plan.count(day), 1, 3)]
	return float(hours[clampi(int(c.r) - plan.find(day), 0, hours.size() - 1)])


static func hour(minutes: float) -> String:
	return "%02d:%02d" % [(int(minutes) / 60) % 24, int(minutes) % 60]


# --- Balança -----------------------------------------------------------------------------------

static func heavy(f: Fighter, c: Dictionary) -> float:
	return maxf(0.0, snappedf(float(c.kg) - limit(f), 0.1))


## Uma hora de corda e agasalho. Duas chances; depois disso a organização fecha a planilha.
static func sweat(w: GameWorld, f: Fighter, score: float) -> float:
	var c := cup(w)
	if c.is_empty() or String(c.phase) != "peso" or int(c.sweat) >= 2:
		return 0.0
	var off := snappedf(lerpf(0.3, 0.95, clampf(score, 0.0, 1.0)), 0.1)
	c["sweat"] = int(c.sweat) + 1
	c["kg"] = snappedf(maxf(limit(f), float(c.kg) - off), 0.1)
	var b: Dictionary = c.body
	b["gas"] = minf(0.9, float(b.gas) + 0.10)
	return off


## Sobe na balança. Devolve verdadeiro quando o peso bateu; sem chance sobrando, está fora do campeonato.
static func weigh(w: GameWorld, f: Fighter) -> bool:
	var c := cup(w)
	if c.is_empty() or String(c.phase) != "peso":
		return false
	if heavy(f, c) <= 0.0:
		c["phase"] = "chave" if int(c.day) == 0 else "espera"
		c["sweat"] = 0
		_wait(w, f)
		return true
	if int(c.sweat) >= 2:
		var m := mine(f, c)
		if not m.is_empty():
			m[2] = 1 if int(m[0]) == f.id else 0
			m[3] = "WO"
		c["miss"] = true
		_out(w, f)
	return false


static func seen_draw(w: GameWorld) -> void:
	var c := cup(w)
	if String(c.get("phase", "")) == "chave":
		c["phase"] = "espera"


# --- Entre uma luta e outra --------------------------------------------------------------------

static func _wait(w: GameWorld, f: Fighter) -> void:
	var c := cup(w)
	c["left"] = BLOCKS
	c["acts"] = []
	c["warm"] = 0.0
	c["full"] = 0.0
	c["goal"] = _goal(w, f)
	c.erase("spoke")


static func can(w: GameWorld, f: Fighter, k: String) -> bool:
	var c := cup(w)
	if c.is_empty() or int(c.left) <= 0 or String(c.phase) not in ["espera", "noite"]:
		return false
	var used: Array = c.acts
	match k:
		"video":
			return foe(w, f) != null and int((c.read as Dictionary).get(str(foe(w, f).id), 0)) < 2
		"fisio":
			return not used.has("fisio")
		"familia":
			return not (c.fam as Array).is_empty() and not used.has("familia")
		"aquece":
			return String(c.phase) == "espera"
	return used.count(k) < 2


## Gasta um dos tempos. `score` vale para o aquecimento feito na mão.
static func act(w: GameWorld, f: Fighter, k: String, score := 0.55) -> Dictionary:
	if not can(w, f, k):
		return {}
	var c := cup(w)
	var b: Dictionary = c.body
	var was := b.duplicate()
	var r := Book.ACTS[k][2] as Array
	# O tempo passa para todo mundo: o que estava quente esfria e o fôlego volta um pouco sozinho.
	c["warm"] = float(c.warm) * 0.4
	c["full"] = float(c.full) * 0.35
	_heal(b, 0.10)
	match k:
		"gelo":
			_ease(b, {"legs": 0.5, "calf": 0.45, "swell": 0.6, "body": 0.85})
		"deita":
			_heal(b, 0.5)
			c["nerve"] = float(c.nerve) * 0.85
		"come":
			_heal(b, 0.34)
			_ease(b, {"body": 0.9})
			c["full"] = 1.0
			c["kg"] = snappedf(float(c.kg) + 0.6, 0.1)
		"video":
			var rd: Dictionary = c.read
			var key := str(foe(w, f).id)
			rd[key] = int(rd.get(key, 0)) + 1
			c["nerve"] = float(c.nerve) * 0.92
		"fisio":
			_ease(b, {"cut": 0.4, "head": 0.86, "legs": 0.78, "calf": 0.78, "body": 0.8})
		"familia":
			c["nerve"] = float(c.nerve) * 0.5
			c["heart"] = true
			for id: int in c.fam:
				var p := People.by_id(w, id)
				if not p.is_empty():
					People.feel(w, p, 1.5, I18n.t("Visita na arquibancada"))
		"aquece":
			c["warm"] = clampf(0.45 + 0.55 * score, 0.0, 1.0)
			b["gas"] = minf(0.9, float(b.gas) + 0.05)
			c["nerve"] = float(c.nerve) * 0.9
	(c.acts as Array).append(k)
	c["left"] = int(c.left) - 1
	return {"k": k, "was": was, "t": String(r[absi(hash([w.seed, c.ev.id, c.r, c.acts.size(), k])) % r.size()])}


## O que o técnico mandaria fazer agora: o pior do corpo primeiro, vídeo de quem ainda não foi visto, e o último tempo
## sempre para aquecer.
static func advice(w: GameWorld, f: Fighter) -> String:
	var c := cup(w)
	if c.is_empty() or int(c.get("left", 0)) <= 0:
		return ""
	var b: Dictionary = c.body
	if int(c.left) == 1 and can(w, f, "aquece"):
		return "aquece"
	var need := {"gelo": maxf(float(b.legs) / 1.1, float(b.calf) / 1.1), "deita": float(b.gas) / 0.55, "fisio": maxf(float(b.cut) / 0.7, float(b.body) / 1.1),
		"familia": (float(c.nerve) - 0.30) * 1.9, "video": 0.34 if foe(w, f) != null and not (c.read as Dictionary).has(str(foe(w, f).id)) else 0.0,
		"come": 0.30 if float(c.full) <= 0.0 and int(c.left) >= 2 and float(b.gas) > 0.12 else 0.0}
	var best := ""
	for k: String in need:
		if can(w, f, k) and (best == "" or float(need[k]) > float(need[best])):
			best = k
	return best


## Conversa com o próximo adversário: o respeito acalma; a provocação esquenta a luta dos dois.
static func speak(w: GameWorld, k: String) -> void:
	var c := cup(w)
	if c.is_empty() or c.has("spoke"):
		return
	c["spoke"] = k
	match k:
		"paz":
			c["nerve"] = maxf(0.0, float(c.nerve) - 0.05)
		"fogo":
			c["nerve"] = minf(1.0, float(c.nerve) + 0.04)


## Corpo inteiro, no formato que o motor recebe e devolve (Night.body_of).
static func fresh(gas := 0.0) -> Dictionary:
	return {"head": 0.0, "body": 0.0, "legs": 0.0, "calf": 0.0, "cut": 0.0, "swell": 0.0, "gas": gas, "marks": [0.0, 0.0, 0.0, 0.0], "sites": [0.0, 0.0, 0.0, 0.0]}


## O corpo em quatro barras, de 0 a 1: [[nome, agora, antes], ...]. Quem desenha preenche o antes.
static func bars(c: Dictionary) -> Array:
	var b: Dictionary = c.body
	return [[I18n.t("Fôlego"), clampf(1.0 - float(b.gas) / 0.9, 0.0, 1.0), 0.0],
		[I18n.t("Pernas"), clampf(1.0 - maxf(float(b.legs), float(b.calf)) / 1.5, 0.0, 1.0), 0.0],
		[I18n.t("Corpo"), clampf(1.0 - float(b.body) / 1.3, 0.0, 1.0), 0.0],
		[I18n.t("Cabeça"), clampf(1.0 - float(b.head) / 2.5 * 0.75 - float(b.cut) / 1.05 * 0.25, 0.0, 1.0), 0.0]]


static func _ease(b: Dictionary, k: Dictionary) -> void:
	for key: String in k:
		b[key] = snappedf(float(b[key]) * float(k[key]), 0.001)


static func _heal(b: Dictionary, part: float) -> void:
	# Quem apanhou no corpo recupera o fôlego pior.
	var low := clampf(0.10 * float(b.body) + 0.05 * float(b.head), 0.0, 0.3)
	b["gas"] = snappedf(minf(float(b.gas), lerpf(float(b.gas), low, part)), 0.001)


## Acabou o dia: janta, cama e balança de manhã.
static func sleep(w: GameWorld, f: Fighter) -> void:
	var c := cup(w)
	if String(c.get("phase", "")) != "noite":
		return
	var b: Dictionary = c.body
	_heal(b, 0.8)
	_ease(b, {"head": 0.6, "body": 0.62, "legs": 0.62, "calf": 0.6, "cut": 0.7, "swell": 0.55})
	for i in 4:
		b.marks[i] = float(b.marks[i]) * 0.7
		b.sites[i] = float(b.sites[i]) * 0.7
	# A noite leva meio quilo no suor e na respiração.
	c["kg"] = snappedf(maxf(limit(f) * 0.985, float(c.kg) - 0.6), 0.1)
	c["day"] = int(c.day) + 1
	c["phase"] = "peso"
	c["sweat"] = 0
	c["nerve"] = float(c.nerve) * 0.8


# --- A luta ------------------------------------------------------------------------------------

## O que o técnico pede: sai do que o atleta faz bem, do que o rival oferece e de quantas lutas ainda faltam hoje.
static func _goal(w: GameWorld, f: Fighter) -> String:
	var o := foe(w, f)
	if o == null:
		return ""
	var c := cup(w)
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed, c.ev.id, c.r, "meta"])
	var pool: Array = []
	if f.avg(["queda", "por_cima"]) >= f.avg(["maos", "chutes"]) - 2.0:
		pool.append_array(["td", "cima"])
	if f.avg(["maos", "chutes"]) >= f.avg(["queda", "por_cima"]) - 2.0:
		pool.append_array(["limpos", "corpo"])
	if f.a("chutes") >= f.a("maos") - 1.0:
		pool.append("pernas")
	if f.a("finalizacao") >= f.avg(["maos", "chutes"]):
		pool.append("ataque")
	if String(Camp.strong_attrs(o)[0]) == "queda":
		pool.append("em_pe")
	var plan: Array = KINDS[String(c.ev.k)].plan
	if int(c.r) + 1 < plan.size() and int(plan[int(c.r) + 1]) == int(c.day):
		pool.append_array(["cedo", "limpo"])
	var last := String(c.get("goal", ""))
	pool.erase(last)
	return String(pool[r.randi_range(0, pool.size() - 1)]) if not pool.is_empty() else "limpos"


static func goal_met(k: String, res: Dictionary, side := 0) -> bool:
	var st: Array = res.get("stats", [])
	if st.size() != 2 or not Book.GOALS.has(k):
		return false
	var a: Dictionary = st[side]
	var b: Dictionary = st[1 - side]
	var n := int(Book.GOALS[k].n)
	match k:
		"td":
			return int(a.get("td", 0)) >= n
		"limpos":
			return int(a.get("sig_land", 0)) >= n
		"corpo":
			return int(a.get("body", 0)) >= n
		"pernas":
			return int(a.get("legs", 0)) >= n
		"em_pe":
			return int(b.get("td", 0)) == 0
		"limpo":
			return int(a.get("sig_land", 0)) > int(b.get("sig_land", 0))
		"cedo":
			return String(res.get("method", "")) in ["KO", "TKO", "FIN"]
		"cima":
			return float(a.get("ctrl", 0.0)) >= n
		"ataque":
			return int(a.get("sub_att", 0)) >= n
	return false


static func _plus(c: Fighter, fx: Dictionary) -> void:
	for k: String in fx:
		c.attrs[k] = clampf(c.a(k) + float(fx[k]), 15.0, 99.0)


## O atleta como ele entra nesta luta: o camp, a leitura do vídeo, o aquecimento, o estômago, o frio na barriga.
static func _ready(w: GameWorld, f: Fighter, o: Fighter) -> Fighter:
	var c := cup(w)
	var me := Fighter.from_dict(f.to_dict().duplicate(true))
	var rt: GDScript = load(RT)
	_plus(me, rt.mods_of(w, f, o, rt.night(w, f)))
	var rd := int((c.read as Dictionary).get(str(o.id), 0))
	_plus(me, {"qi": 1.6 * rd, Camp.counter_attr(o): 1.6 * rd})
	var nv := float(c.nerve)
	_plus(me, {"qi": -3.0 * nv, "defesa": -3.0 * nv, "movimentacao": -2.0 * nv})
	var cold := 1.0 - float(c.warm)
	_plus(me, {"velocidade": 1.0 - 3.0 * cold, "cardio": 0.8 - 2.4 * cold, "defesa": -1.2 * cold})
	if float(c.full) > 0.3:
		_plus(me, {"velocidade": -2.0 * float(c.full), "cardio": -2.4 * float(c.full)})
	if bool(c.get("heart", false)):
		_plus(me, {"coracao": 3.0})
	return me


static func _tired(w: GameWorld, c: Dictionary, o: Fighter) -> Dictionary:
	# O rival também lutou hoje: a luta que ele fez antes desta pesa do mesmo jeito.
	var out := fresh()
	var plan: Array = KINDS[String(c.ev.k)].plan
	for i in int(c.r):
		for m: Array in c.tree[i]:
			if int(m[0]) != o.id and int(m[1]) != o.id:
				continue
			var same := int(plan[i]) == int(c.day)
			var long := clampf((float(int(m[4]) - 1) * ROUND_S + float(m[5])) / (3.0 * ROUND_S), 0.1, 1.0)
			var r := RandomNumberGenerator.new()
			r.seed = hash([w.seed, c.ev.id, i, o.id, "dano"])
			var k := (0.62 if same else 0.25) * long
			out["gas"] = maxf(float(out.gas), (0.34 if same else 0.06) * long)
			out["head"] = float(out.head) + r.randf_range(0.1, 0.7) * k
			out["body"] = float(out.body) + r.randf_range(0.0, 0.4) * k
			out["legs"] = float(out.legs) + r.randf_range(0.0, 0.5) * k
			out["swell"] = float(out.swell) + r.randf_range(0.0, 0.5) * k
	return out


## A luta desta rodada num mundo à parte, com o regulamento do amador e o corpo que cada um trouxe.
static func bout_world(w: GameWorld, f: Fighter) -> GameWorld:
	var c := cup(w)
	var o := foe(w, f)
	if c.is_empty() or o == null or String(c.phase) != "espera":
		return null
	var e: Dictionary = c.ev
	var aw := Night.create(0, 1, hash([w.seed, int(e.id), int(c.r), "amador"]), false)
	aw.week = w.week
	var ev: FightEvent = aw.events.values()[0]
	ev.week = w.week
	ev.city = String(e.city)
	ev.nation = String(e.nation)
	ev.venue = venue(e)
	ev.tier = 0
	ev.kind = ""
	ev.name = title(e)
	aw.event_counters["_arena"] = ev.venue
	# Ginásio baixo e poucas fileiras; só o Continental e o Mundial enchem uma arena.
	aw.event_counters["_palco"] = 1 if String(e.k) in ["cont", "mun"] else 0
	var b: Bout = aw.bouts.values()[0]
	b.main_event = alive(c) == 2 and String(e.k) != "inter"
	var me := _ready(w, f, o)
	var him := Fighter.from_dict(o.to_dict().duplicate(true))
	for x: Fighter in [me, him]:
		# Luva de sete onças e caneleira: a mão chega, mas apaga menos.
		_plus(x, {"potencia": -5.0, "chutes": -2.0})
		# A mesa chama pelo cartel amador.
		x.record = {"w": int(x.amateur.get("w", 0)), "l": int(x.amateur.get("l", 0)), "d": 0, "nc": 0, "ko_w": 0, "sub_w": 0, "dec_w": 0, "ko_l": 0, "sub_l": 0, "dec_l": 0}
		x.condition = 100.0
		x.injury = {}
		x.suspension = 0
	var pair: Array[Fighter] = [me, him]
	if not Night.replace_pair(aw, b, pair, 3):
		return null
	var top := limit(f)
	b.weigh = {"kg": [minf(float(c.kg), top), snappedf(top - 0.1, 0.1)], "limit": top}
	aw.set_meta(&"campanha", ticket(w))
	aw.set_meta(Night.START, {"regras": RULES, "corpo": [_worn(c.body), _tired(w, c, o)], "kg": [minf(float(c.kg), top) + 1.0, top + 0.9], "rixa": 0.65 if String(c.get("spoke", "")) == "fogo" else 0.0})
	return aw


## O que ainda dói quando ele entra: a pancada na cabeça e o corte assentam com o descanso, a perna não.
static func _worn(b: Dictionary) -> Dictionary:
	var out := b.duplicate(true)
	_ease(out, {"head": 0.6, "body": 0.7, "legs": 0.8, "calf": 0.8, "cut": 0.5})
	return out


static func ticket(w: GameWorld) -> Array:
	var c := cup(w)
	return [w.seed, int(c.ev.id), int(c.r), int(c.day)]


## Resolve a luta sem tela.
static func quick(w: GameWorld, f: Fighter) -> Dictionary:
	var aw := bout_world(w, f)
	if aw == null:
		return {}
	var b: Bout = aw.bouts.values()[0]
	var e := Night.engine(aw, b, false)
	Night.settle(aw, b, e, e.run_all())
	return record(w, f, aw)


## Recebe a luta pronta: resultado na chave, corpo de volta com o que levou, experiência, meta do técnico.
static func record(w: GameWorld, f: Fighter, aw: GameWorld) -> Dictionary:
	var c := cup(w)
	if c.is_empty() or aw == null or aw.get_meta(&"campanha", []) != ticket(w) or String(c.phase) != "espera":
		return {}
	var b: Bout = aw.bouts.values()[0]
	if b.status != "feita":
		return {}
	var m := mine(f, c)
	var o := foe(w, f)
	var win_id := int(b.result.get("winner_id", -1))
	var method := String(b.result.get("method", "DEC"))
	var st: Array = b.result.get("stats", [{}, {}])
	var won := win_id == b.a
	if win_id < 0:
		# Luta interrompida sem vencedor: a mesa decide por quem acertou mais, porque a chave precisa andar.
		won = int((st[0] as Dictionary).get("sig_land", 0)) >= int((st[1] as Dictionary).get("sig_land", 0))
		method = "DEC"
	var rnd := int(b.result.get("round", 3))
	var secs := int(b.result.get("time", ROUND_S))
	m[2] = (0 if won else 1) if int(m[0]) == f.id else (1 if won else 0)
	m[3] = method
	m[4] = rnd
	m[5] = secs
	var left: Array = aw.get_meta(Night.BODIES, [])
	if left.size() == 2 and not (left[0] as Dictionary).is_empty():
		c["body"] = (left[0] as Dictionary).duplicate(true)
	_tally(f, won)
	var row := find(w, o.id)
	if not row.is_empty():
		var his := live(row)
		_tally(his, not won)
		_store(row, his)
		row["met"] = [int(row.met[0]) + int(won), int(row.met[1]) + int(not won)]
		row["last"] = [w.week, int(c.ev.id), int(c.r), won, method]
		if not (state(w).pool as Array).any(func(p: Dictionary) -> bool: return int(p.id) == o.id):
			# Quem lutou com ele entra para a geração: vai aparecer de novo.
			(c.cards as Array).erase(row)
			_keep(w, row)
	var ok := goal_met(String(c.goal), b.result)
	var s := state(w)
	s["run"] = int(s.run) + 1 if won else 0
	s["best_run"] = maxi(int(s.best_run), int(s.run))
	var took := (rnd - 1) * int(ROUND_S) + secs
	if won and method in ["KO", "TKO", "FIN"] and ((s.fast as Array).is_empty() or took < int(s.fast[0])):
		s["fast"] = [took, o.display_name(), title(c.ev), w.week]
	Day.teach(w, f, "qi", 0.16)
	Day.teach(w, f, "coracao", 0.10 if won else 0.14)
	load("res://scripts/systems/athlete_arsenal.gd").fight(w, f, won, method, String(b.result.get("detail", "")), o, o.display_name())
	if ok:
		c["stars"] = int(c.stars) + 1
		Day.teach(w, f, String(Book.GOALS[String(c.goal)].a), 0.34)
		var t := People.one(w, "tecnico")
		if not t.is_empty():
			People.feel(w, t, 1.0, I18n.t("Meta cumprida"))
	var line := {"opp": o.id, "name": o.display_name(), "nat": o.nation, "won": won, "m": method, "d": String(b.result.get("detail", "")), "r": rnd, "t": secs, "al": alive(c), "goal": String(c.goal), "ok": ok,
		"land": [int((st[0] as Dictionary).get("sig_land", 0)), int((st[1] as Dictionary).get("sig_land", 0))]}
	(c.fights as Array).append(line)
	if not won and method in ["KO", "TKO"]:
		# Regra do amador: nocaute tira do campeonato e manda ficar semanas sem contato.
		f.suspension = maxi(f.suspension, 9 if method == "KO" else 6)
	_others(w, f)
	if won and int(c.r) + 1 < (KINDS[String(c.ev.k)].plan as Array).size():
		_next(w, f)
	else:
		_out(w, f)
	return line


static func _tally(c: Fighter, won: bool) -> void:
	var k := "w" if won else "l"
	c.amateur[k] = int(c.amateur.get(k, 0)) + 1


## As outras lutas da rodada.
static func _others(w: GameWorld, f: Fighter) -> void:
	var c := cup(w)
	_run_round(w, f, c, int(c.r))


static func _run_round(w: GameWorld, f: Fighter, c: Dictionary, r: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([w.seed, c.ev.id, r, "chave"])
	for m: Array in c.tree[r]:
		if int(m[2]) >= 0:
			continue
		var a := who(w, f, int(m[0]))
		var b := who(w, f, int(m[1]))
		if a == null or b == null:
			m[2] = 0 if a != null else 1
			m[3] = "WO"
			continue
		var out := clash(a, b, rng)
		for i in 4:
			m[2 + i] = out[i]
		for i in 2:
			var row := find(w, int(m[i]))
			if not row.is_empty():
				var x := live(row)
				_tally(x, int(out[0]) == i)
				_store(row, x)


## Luta entre dois do circuito, sem o atleta: [vencedor, método, round, segundos].
static func clash(a: Fighter, b: Fighter, r: RandomNumberGenerator) -> Array:
	var p := 1.0 / (1.0 + exp(-float(a.level() - b.level()) / 5.0))
	var win := 0 if r.randf() < p else 1
	var w: Fighter = a if win == 0 else b
	var ground := w.avg(["finalizacao", "por_cima"]) > w.avg(["maos", "chutes", "potencia"])
	var x := r.randf()
	var method := "DEC" if x < 0.54 else ("FIN" if x < (0.86 if ground else 0.66) else ("TKO" if x < 0.96 else "KO"))
	return [win, method, 3 if method == "DEC" else r.randi_range(1, 3), int(ROUND_S) if method == "DEC" else r.randi_range(24, 176)]


static func winner_id(m: Array) -> int:
	return int(m[int(m[2])]) if int(m[2]) >= 0 else -1


static func _advance_tree(c: Dictionary) -> void:
	var now: Array = c.tree[int(c.r)]
	var next: Array = []
	for i in range(0, now.size(), 2):
		next.append([winner_id(now[i]), winner_id(now[i + 1]), -1, "", 0, 0])
	(c.tree as Array).append(next)
	c["r"] = int(c.r) + 1


static func _next(w: GameWorld, f: Fighter) -> void:
	var c := cup(w)
	_advance_tree(c)
	var plan: Array = KINDS[String(c.ev.k)].plan
	if int(plan[int(c.r)]) > int(c.day):
		c["phase"] = "noite"
		c["left"] = EVENING
		c["acts"] = []
		c["warm"] = 0.0
		c["full"] = 0.0
	else:
		_wait(w, f)


## Fim de linha para ele: o resto da chave corre sem o atleta e o lugar dele sai.
static func _out(w: GameWorld, f: Fighter) -> void:
	var c := cup(w)
	var total := (KINDS[String(c.ev.k)].plan as Array).size()
	var m := mine(f, c)
	var champ := not m.is_empty() and winner_id(m) == f.id
	c["place"] = 1 if champ else place_of(alive(c))
	_others(w, f)
	while int(c.r) + 1 < total:
		_advance_tree(c)
		_run_round(w, f, c, int(c.r))
	c["phase"] = "podio" if int(c.place) <= 3 and String(c.ev.k) != "inter" and not bool(c.get("miss", false)) else "fim"


## Perdeu com tantos ainda na chave: final é prata, as duas semifinais são bronze.
static func place_of(left_in: int) -> int:
	return 2 if left_in == 2 else (3 if left_in == 4 else (5 if left_in == 8 else 9))


static func _pts_of(k: String, place: int) -> int:
	var rows: Array = KINDS[k].pts
	return int(rows[mini(rows.size() - 1, {1: 0, 2: 1, 3: 2, 5: 3, 9: 4}[place])])


# --- Depois ------------------------------------------------------------------------------------

## Colocação de cada um na chave pronta: [[número, lugar], ...].
static func places(c: Dictionary) -> Array:
	var out: Array = []
	for r in (c.tree as Array).size():
		var rows: Array = c.tree[r]
		for m: Array in rows:
			if int(m[2]) < 0:
				continue
			out.append([int(m[1 - int(m[2])]), place_of(rows.size() * 2)])
			if rows.size() == 1:
				out.append([winner_id(m), 1])
	return out


## Fecha o campeonato: medalha, pontos, ajuda de custo, olheiro, corpo e notícia. Devolve o que a tela mostra.
static func finish(w: GameWorld, f: Fighter) -> Dictionary:
	var s := state(w)
	var c := cup(w)
	if c.is_empty() or bool(c.over) or String(c.phase) not in ["podio", "fim"]:
		return {}
	var k := String(c.ev.k)
	var kind: Dictionary = KINDS[k]
	var place := int(c.place)
	var miss := bool(c.get("miss", false))
	var rank0 := rank_of(w, f)
	for row: Array in places(c):
		if int(row[0]) != f.id:
			_award(w, find(w, int(row[0])), k, int(row[1]), int(c.ev.week))
	var out := {"k": k, "name": title(c.ev), "place": place, "miss": miss, "pts": 0, "prize": 0.0, "fights": c.fights, "rank0": rank0}
	(s.done as Array).append(int(c.ev.id))
	if not miss:
		out["pts"] = _pts_of(k, place)
		(s.pts as Array).append([w.week, out.pts])
	out["rank"] = rank_of(w, f)
	var wins := (c.fights as Array).filter(func(x: Dictionary) -> bool: return bool(x.won)).size()
	var stops := (c.fights as Array).filter(func(x: Dictionary) -> bool: return bool(x.won) and String(x.m) != "DEC").size()
	if place <= 3 and k != "inter" and not miss:
		s.m[place - 1] = int(s.m[place - 1]) + 1
		out["medal"] = place
		out["prize"] = float(kind.prize[place - 1])
		var shelf: Array = f.vida.get("medalhas", [])
		shelf.append([w.week, k, place, title(c.ev)])
		f.vida["medalhas"] = shelf
		if k in ["nac", "cont", "mun"]:
			var aid: float = float({"nac": 70.0, "cont": 110.0, "mun": 170.0}[k]) * float([1.0, 0.75, 0.55][place - 1])
			if aid > float((s.get("grant", {}) as Dictionary).get("v", 0.0)) or int((s.get("grant", {}) as Dictionary).get("until", -1)) <= w.week:
				s["grant"] = {"v": snappedf(aid, 5.0), "until": w.week + 52}
				out["grant"] = s.grant.v
	if float(out.prize) > 0.0:
		w.user_team().add_money(w.week, "Ajuda de custo da federação", out.prize)
	# Melhor do campeonato: ganhou tudo, quase tudo antes do gongo e com as metas do técnico.
	out["best"] = place == 1 and k != "inter" and stops * 2 >= wins and int(c.stars) * 2 >= wins
	var look: float = float(kind.seen) * ([1.0, 0.62, 0.38][place - 1] if place <= 3 else 0.12) * (1.0 + 0.12 * stops) * (1.25 if bool(out.best) else 1.0)
	s["scout"] = snappedf(minf(100.0, float(s.scout) + (look if not miss else 0.0) * (1.0 - float(s.scout) / 130.0)), 0.1)
	if place <= 3 and not miss:
		Fame.add(w, f, look * 0.22)
		Social.bump(f, 1.0 + look * 0.012)
		Repute.add(w, f, 0.3 + look * 0.05, 0.4 + look * 0.08, "")
	Morale.bump(w, f, float([7.0, 2.0, 1.0][place - 1]) * (0.6 + float(kind.seen) * 0.02) if place <= 3 else (-3.0 if k != "inter" else -1.5), "Campeonato amador")
	s["last"] = w.week
	w.athlete["dues_from"] = w.week
	var b: Dictionary = c.body
	var dmg := float(b.head) + float(b.body) * 0.6 + float(b.legs) * 0.5
	f.condition = clampf(f.condition - 10.0 - 7.0 * (c.fights as Array).size() - dmg * 8.0, 22.0, 100.0)
	out["hurt"] = _hurt(w, f, c, dmg)
	var line := {"w": w.week, "k": k, "id": int(c.ev.id), "name": title(c.ev), "city": String(c.ev.city), "place": place if not miss else 99, "f": (c.fights as Array).map(func(x: Dictionary) -> Array:
		return [x.opp, x.name, x.nat, x.won, x.m, x.r, x.t, x.al])}
	(s.log as Array).append(line)
	if (s.log as Array).size() > KEEP:
		s["log"] = (s.log as Array).slice((s.log as Array).size() - KEEP)
	_news(w, f, c, place, miss)
	c["over"] = true
	c["out"] = out
	s["vem"] = {}
	load("res://scripts/systems/athlete_story.gd").after_cup(w, f, out)
	return out


## Limpa a mesa depois que a tela do resultado fechou. Os desconhecidos da chave não ficam guardados.
static func close(w: GameWorld) -> void:
	var s := state(w)
	if bool((s.get("cup", {}) as Dictionary).get("over", false)):
		s["cup"] = {}
		s["entry"] = {}
		_booked = null


static func _award(w: GameWorld, row: Dictionary, k: String, place: int, week: int) -> void:
	if row.is_empty():
		return
	(row.p as Array).append([week, _pts_of(k, place)])
	row["p"] = (row.p as Array).filter(func(p: Array) -> bool: return w.week - int(p[0]) < 52)
	if place <= 3 and k != "inter":
		row.m[place - 1] = int(row.m[place - 1]) + 1
		if k in ["nac", "cont", "mun"] and not (state(w).pool as Array).any(func(p: Dictionary) -> bool: return int(p.id) == int(row.id)):
			(cup(w).get("cards", []) as Array).erase(row)
			_keep(w, row)


static func _hurt(w: GameWorld, f: Fighter, c: Dictionary, dmg: float) -> String:
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed, c.ev.id, "lesao"])
	var b: Dictionary = c.body
	var key := ""
	if float(b.cut) > 0.5 and r.randf() < 0.7:
		key = "corte"
	elif r.randf() < clampf(dmg * 0.07 + 0.012 * (c.fights as Array).size(), 0.0, 0.4):
		key = "tornozelo" if float(b.legs) > float(b.head) else ["mao_leve", "nariz", "distensao", "joelho_leve"][r.randi_range(0, 3)]
	if key == "":
		return ""
	Health.injure(w, f, key, "no campeonato")
	return String(f.injury.get("name", ""))


static func _news(w: GameWorld, f: Fighter, c: Dictionary, place: int, miss: bool) -> void:
	var k := String(c.ev.k)
	var what := title(c.ev)
	if miss:
		w.add_news("equipe", "%s não bateu o peso e ficou fora do %s." % [f.display_name(), what], [f.id], true)
	elif k != "inter" and place <= 3:
		w.add_news("equipe", "%s é %s no %s." % [f.display_name(), I18n.t(String(Book.MEDALS[place - 1])).to_lower(), what], [f.id], true)
		Social.post(w, f, "luta", I18n.t("%s no %s. Obrigado a quem acordou cedo comigo.") % [I18n.t(String(Book.MEDALS[place - 1])), what], null, 1.6)
	if place != 1 and k in ["est", "nac", "cont", "mun"]:
		var champ := winner_id((c.tree as Array).back()[0])
		var o := who(w, f, champ)
		if o != null:
			w.add_news("equipe", "%s é ouro no %s na categoria de %s." % [o.display_name(), what, f.display_name()], [f.id], false)


## Joga o campeonato inteiro sem tela, com um atleta que faz o básico bem feito.
static func auto(w: GameWorld, f: Fighter) -> Dictionary:
	var c := open_cup(w, f)
	var guard := 0
	while not c.is_empty() and String(c.phase) not in ["podio", "fim"] and guard < 60:
		guard += 1
		match String(c.phase):
			"peso":
				if heavy(f, c) > 0.0 and int(c.sweat) < 2:
					sweat(w, f, 0.5)
				weigh(w, f)
			"chave":
				seen_draw(w)
			"noite":
				for k: String in ["gelo", "come"]:
					if k != "come" or float(c.kg) < limit(f):
						act(w, f, k)
				sleep(w, f)
			"espera":
				var b: Dictionary = c.body
				while int(c.left) > 1:
					var k := "deita" if float(b.gas) > 0.2 else ("gelo" if float(b.legs) > 0.3 else ("video" if can(w, f, "video") else "fisio"))
					if act(w, f, k).is_empty() and act(w, f, "deita").is_empty() and act(w, f, "gelo").is_empty():
						break
				act(w, f, "aquece")
				quick(w, f)
	return finish(w, f)


## Campeonato em que o atleta não foi: pontos, medalhas e campeão saem do mesmo jeito.
static func simulate(w: GameWorld, f: Fighter, ev: Dictionary) -> int:
	var k := String(ev.k)
	var rows := _field(w, f, ev, int(ev.n))
	rows = _seeding(w, rows)
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed, ev.id, "sem ele"])
	var left: Array = rows
	while left.size() > 1:
		var next: Array = []
		for i in left.size() / 2:
			var a: Dictionary = left[i]
			var b: Dictionary = left[left.size() - 1 - i]
			var won := int(clash(live(a), live(b), r)[0]) == 0
			_award(w, b if won else a, k, place_of(left.size()), int(ev.week))
			next.append(a if won else b)
			for it: Array in [[a, won], [b, not won]]:
				var x := live(it[0])
				_tally(x, it[1])
				_store(it[0], x)
		left = next
	_award(w, left[0], k, 1, int(ev.week))
	return int((left[0] as Dictionary).id)


# --- A semana ----------------------------------------------------------------------------------

## Fecha a semana do circuito (antes de a data virar).
static func week(w: GameWorld, f: Fighter) -> void:
	var s := state(w)
	if s.is_empty():
		return
	if not on(w):
		_generation(w, f)
		return
	_work(w, f)
	for ev: Dictionary in calendar(w, f, w.week, w.week):
		if (s.done as Array).has(int(ev.id)):
			continue
		if not (s.entry as Dictionary).is_empty() and int(s.entry.id) == int(ev.id):
			auto(w, f)
			continue
		(s.done as Array).append(int(ev.id))
		if String(ev.k) == "inter":
			continue
		if String(ev.k) in ["cont", "mun"] and not _has(w, String(ev.k)):
			_recruit(w, f, String(ev.k))
		var champ := who(w, f, simulate(w, f, ev))
		if champ != null and String(ev.k) != "copa":
			w.add_news("equipe", "%s é ouro no %s." % [champ.display_name(), title(ev)], [f.id], false)
	close(w)
	_prune(w)
	if (w.week - int(s.from)) % 4 == 3:
		_grow(w)
	# Gente da geração que já ganhou o que tinha para ganhar assina antes dele.
	if w.week - int(s.from) > 40 and (w.week - int(s.from)) % 13 == 5:
		_early(w, f)


static func _has(w: GameWorld, reg: String) -> bool:
	return (state(w).pool as Array).any(func(p: Dictionary) -> bool: return String(p.reg) == reg)


static func _recruit(w: GameWorld, f: Fighter, reg: String) -> void:
	var tw := _maker(w, ["elite", reg])
	for i in 5:
		_keep(w, _rival(w, tw, f, reg, clampf(tw.rng.randfn(49.0 if reg == "cont" else 51.0, 2.2), 44.0, 58.0)))


static func _grow(w: GameWorld) -> void:
	for row: Dictionary in state(w).pool:
		if int(row.get("pro", -1)) >= 0:
			continue
		var c := live(row)
		if float(c.level()) >= minf(c.potential, 62.0):
			continue
		var r := RandomNumberGenerator.new()
		r.seed = hash([w.seed, w.week, row.id, "treino"])
		var n := roundi(float(row.up) * 18.0 * r.randf_range(0.6, 1.4) * 0.34)
		for i in n:
			var k := String(Fighter.ATTRS[r.randi_range(0, Fighter.ATTRS.size() - 1)])
			if k != "queixo":
				c.attrs[k] = minf(c.a(k) + 1.0, 72.0)
		_store(row, c)


## Trabalho, bolsa da federação e o que isso cobra do corpo.
static func _work(w: GameWorld, f: Fighter) -> void:
	var s := state(w)
	var j: Dictionary = Book.JOBS.get(String(s.get("job", "nada")), Book.JOBS.nada)
	if float(j.pay) > 0.0 and f.injury.is_empty():
		w.user_team().add_money(w.week, String(j.n), float(j.pay))
		if not (j.fx as Dictionary).is_empty():
			load(RT).nudge(w, f, j.fx)
	if w.user_team().balance > 0.0:
		w.user_team().add_money(w.week, "Comida, aluguel e ônibus", -minf(LIVING, w.user_team().balance))
	f.condition = clampf(f.condition + float(j.cond), 20.0, 100.0)
	var g: Dictionary = s.get("grant", {})
	if not g.is_empty():
		if int(g.until) > w.week:
			w.user_team().add_money(w.week, "Bolsa de atleta", float(g.v))
		else:
			s["grant"] = {}


static func set_job(w: GameWorld, k: String) -> void:
	if Book.JOBS.has(k):
		state(w)["job"] = k


# --- Virar profissional ------------------------------------------------------------------------

## "cedo", "quase" ou "pronto", na régua dos profissionais da região.
static func stage(w: GameWorld, f: Fighter) -> String:
	var s := state(w)
	var n := int(f.amateur.get("w", 0)) + int(f.amateur.get("l", 0))
	var v := float(f.level()) + 1.2 * int(s.m[0]) + 0.6 * int(s.m[1]) + 0.05 * float(s.scout)
	if v >= 51.0 and n >= 8:
		return "pronto"
	return "quase" if v >= 46.0 and n >= 4 else "cedo"


static func coach_words(w: GameWorld, f: Fighter) -> String:
	var rows: Array = Book.READY[stage(w, f)]
	return Pedidos.gender(f, I18n.t(String(rows[absi(hash([w.seed, w.week / 4])) % rows.size()])))


static func signed_pen(w: GameWorld) -> Array:
	return state(w).get("sign", [])


## Quanto pagariam pela primeira luta dele, com o que os olheiros já viram.
static func debut_purse(w: GameWorld, f: Fighter) -> Dictionary:
	var was: Variant = f.vida.get("vitrine")
	f.vida["vitrine"] = snappedf(float(state(w).scout) / 100.0, 0.01)
	var p := Matchmaker.purse(w, f, 0, false)
	if was == null:
		f.vida.erase("vitrine")
	else:
		f.vida["vitrine"] = was
	return p


## Assina como profissional. O cartel amador fica na história e os olheiros que já viram pagam melhor a estreia.
static func turn_pro(w: GameWorld, f: Fighter) -> void:
	if not on(w):
		return
	var s := state(w)
	s["pro"] = w.week
	s["entry"] = {}
	s["cup"] = {}
	_booked = null
	f.vida["vitrine"] = snappedf(float(s.scout) / 100.0, 0.01)
	f.vida["amador"] = [int(f.amateur.get("w", 0)), int(f.amateur.get("l", 0)), (s.m as Array).duplicate()]
	w.athlete["dues_from"] = w.week
	w.add_news("equipe", "%s assina como profissional depois de %d lutas no amador." % [f.display_name(), int(f.amateur.get("w", 0)) + int(f.amateur.get("l", 0))], [f.id], true)
	Social.bump(f, 1.15 + float(s.scout) * 0.01)
	Morale.bump(w, f, 6.0, "Virou profissional")
	# Os que já lutaram com ele vêm logo atrás.
	s["gen"] = []
	var met: Array = (s.pool as Array).filter(func(p: Dictionary) -> bool: return int(p.get("pro", -1)) < 0 and int(p.met[0]) + int(p.met[1]) > 0)
	met.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _weight(w, a) > _weight(w, b))
	for row: Dictionary in met.slice(0, 6):
		(s.gen as Array).append(int(row.id))
	if f.bout_id < 0:
		Matchmaker.first_offer(w, f)
		Matchmaker.user_offers(w)


## Quanto este rival importa: quantas vezes se enfrentaram, quem ganhou e o que ele já fez.
static func _weight(w: GameWorld, row: Dictionary) -> float:
	return 3.0 * (int(row.met[0]) + int(row.met[1])) + 2.0 * int(row.met[1]) + 2.0 * int(row.m[0]) + int(row.m[1]) + 0.02 * _sum(row.p, w.week) + 0.1 * live(row).level()


## Entra no mundo profissional com academia, cartel amador e a história com o atleta.
static func graduate(w: GameWorld, f: Fighter, row: Dictionary) -> Fighter:
	if row.is_empty() or int(row.get("pro", -1)) >= 0 or w.fighter(int(row.id)) != null:
		return null
	var c := Fighter.from_dict((row.c as Dictionary).duplicate(true))
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed, row.id, "assinatura"])
	var t := WorldGenerator.team_for(w, c, r)
	if t != null:
		c.team_id = t.id
		c.team_since = w.week
		c.contract = {"cut": 0.2, "fights": r.randi_range(3, 6)}
	c.vida["amador"] = [int(c.amateur.get("w", 0)), int(c.amateur.get("l", 0)), (row.m as Array).duplicate()]
	w.fighters[c.id] = c
	row["pro"] = w.week
	var n := int(row.met[0]) + int(row.met[1])
	if n > 0:
		Rivalry.add(w, f, c, 9.0 + 7.0 * n + (5.0 if int(row.met[1]) > 0 else 0.0), "Rivais desde o amador")
	return c


static func _early(w: GameWorld, f: Fighter) -> void:
	var rows: Array = (state(w).pool as Array).filter(func(p: Dictionary) -> bool:
		return int(p.get("pro", -1)) < 0 and String(p.reg) in ["nac", "est"] and int(p.m[0]) + int(p.m[1]) > 0 and live(p).level() >= 47)
	if rows.is_empty():
		return
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return live(a).level() > live(b).level())
	var c := graduate(w, f, rows[0])
	if c != null:
		w.add_news("equipe", "%s deixa o amador e assina como profissional. Sobrou um lugar no topo do ranking." % c.display_name(), [c.id, f.id], true)
		# A fila anda: chega gente nova no circuito do país.
		var tw := _maker(w, ["novo", w.week])
		_keep(w, _rival(w, tw, f, "est", clampf(tw.rng.randfn(42.0, 2.5), 36.0, 49.0)))


## Depois da assinatura dele, a turma vai chegando ao profissional, um a cada poucas semanas.
static func _generation(w: GameWorld, f: Fighter) -> void:
	var s := state(w)
	var gen: Array = s.get("gen", [])
	if gen.is_empty():
		if not (s.pool as Array).is_empty() and w.week - int(s.pro) > 60:
			s["pool"] = (s.pool as Array).filter(func(p: Dictionary) -> bool: return int(p.met[0]) + int(p.met[1]) > 0)
		return
	if (w.week - int(s.pro)) % 6 != 4:
		return
	var id: int = gen.pop_front()
	var row := find(w, id)
	var c := graduate(w, f, row)
	if c != null:
		var n := int(row.met[0]) + int(row.met[1])
		w.add_news("equipe", "%s também virou profissional. No amador foram %s contra %s: %d a %d." % [c.display_name(), Fmt.plural(n, "luta", "lutas"), f.display_name(), int(row.met[1]), int(row.met[0])], [c.id, f.id], true)
