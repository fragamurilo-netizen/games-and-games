extends "res://scripts/systems/boxing_life/career.gd"
## Carreira de empresário de boxe: achar o garoto antes dos outros, convencer a família,
## escolher cada adversário, discutir a bolsa e responder quando o telefone toca de madrugada.

const FILE := "user://boxe_empresario.cpb"
const Story := preload("res://scripts/systems/boxing_life/story.gd")

## De onde o empresário vem: caixa, reputação, olho, negociação, cuidado com gente, contatos.
const ORIGINS := {
	"luvas": [15000, 14.0, 6.0, 3.0, 6.0, 4.0], "gravata": [45000, 6.0, 2.0, 8.0, 4.0, 4.0],
	"ginasio": [8000, 9.0, 7.0, 3.0, 8.0, 2.0], "televisao": [70000, 12.0, 2.0, 6.0, 3.0, 8.0]}
## Endereço do escritório: vagas de boxeadores, aluguel por mês e custo da mudança.
const ROOMS: Array = [["mesa", 3, 0, 0], ["sala", 6, 850, 7000], ["escritorio", 10, 4200, 45000], ["agencia", 16, 16000, 240000]]
const STAFF := {"olheiro": 1500, "casamenteiro": 2000, "advogado": 2500, "assessor": 1700, "medico": 2200}
## Onde procurar gente: tempo, custo e quem aparece.
const PLACES := {"academia": [1, 90], "amador": [1, 350], "noitada": [1, 220], "viagem": [2, 2600]}
const PROMISES: Array[String] = ["", "ativo", "nacional", "casa", "mundial"]
const GOALS: Array[String] = ["primeiro", "vitoria", "dez", "nacional", "noite", "sala", "seis", "top15", "comissao", "garimpo", "mundial", "escritorio", "dois_cinturoes",
	"ano", "milhao", "indiscutivel", "tres_campeoes", "agencia", "lotada", "salao"]
const CLUB := 16
const RIVALS: Array = [["Dom Carrasco", "MEX", "agressivo"], ["Delia Stroud", "USA", "estrela"], ["Gordon Pike", "ENG", "velho"], ["Yuri Zhdan", "UKR", "frio"],
	["Takeo Shirai", "JPN", "correto"], ["Beto Salvatierra", "ARG", "falador"]]
const LADIES: Array[String] = ["Delia Stroud"]

var chief := {}
var skills := {"olho": 5.0, "nego": 5.0, "cuidado": 5.0, "contatos": 5.0}
var rep := 10.0
var room := 0
var staff := {}
var stable: Array = []
var ties: Array = []
var table := {}
var board: Array = []
var kids: Array = []
var missed: Array = []
var desk: Array = []
var goals := {}
var show := {}
var time_left := 3
var seen := {}
var later: Array = []
var spoke := {}
var digest: Array = []


# ---------------------------------------------------------------- começo

func begin(who: Dictionary) -> void:
	mode = "empresario"
	home = String(who.nation)
	var o: Array = ORIGINS[String(who.origin)]
	chief = {"first": who.first, "last": who.last, "nation": home, "city": who.get("city", ""), "origin": who.origin, "fem": bool(who.get("fem", false)), "since": w.week, "seed": int(who.get("seed", w.rng.randi()))}
	balance = int(int(o[0]) * (0.55 + 0.45 * Purse.local_rate(home)))
	rep = float(o[1])
	skills = {"olho": float(o[2]), "nego": float(o[3]), "cuidado": float(o[4]), "contatos": float(o[5])}
	player = 0
	room = 0
	staff = {}
	stable.clear()
	cards.clear()
	coaches.clear()
	goals.clear()
	desk.clear()
	board.clear()
	kids.clear()
	table = {1: 0.0}
	ties.clear()
	for h: Array in Atlas.HOUSES:
		ties.append(clampf(18.0 + skills.contatos * 3.0 + (16.0 if h[Atlas.H_NATION] == home else 0.0) + (8.0 if Atlas.region(h[Atlas.H_NATION]) == Atlas.region(home) else 0.0) - int(h[Atlas.H_SIZE]) * 3.0, 5.0, 80.0))
	year = _fresh_year()
	year.cut = 0
	_hand_out()
	for i in 3:
		make_coach(2, home)
	match String(who.origin):
		"luvas": _join(_old_friend(), {"cut": 0.2, "years": 2, "allow": 0, "bonus": 0, "promise": "nacional"}, 74.0)
		"ginasio":
			_join(_kid(0, 64.0), {"cut": 0.2, "years": 4, "allow": 0, "bonus": 0, "promise": "ativo"}, 78.0)
			_join(_kid(0, 69.0), {"cut": 0.2, "years": 4, "allow": 0, "bonus": 0, "promise": ""}, 66.0)
		_: pass
	scout("academia", true)
	note("escritorio", {"cidade": chief.city}, 3)
	time_left = hours()


## O boxeador que se aposentou vira empresário no mesmo mundo, com o nome que fez no ringue.
func inherit(b) -> void:
	var p: Pug = b.me()
	w = b.w
	for key in ["home", "pugs", "rows", "order", "place", "tops", "before", "reign", "lineage", "minor", "agenda", "results", "names", "hall", "feed", "belts", "crowns", "used", "diary", "hero"]:
		set(key, b.get(key))
	var first := p.first
	var last_name := p.last
	var savings: int = b.balance
	var fame := p.fame
	var gear := float(p.a("qi"))
	retire(p)
	begin({"nation": home, "origin": "luvas", "first": first, "last": last_name, "city": p.city, "fem": fem(p.div)})
	balance = maxi(3000, savings)
	rep = clampf(8.0 + fame * 0.5 + p.crowned * 3.0, 8.0, 60.0)
	skills.olho = clampf(3.0 + gear * 0.06, 4.0, 9.0)
	flags["ex_atleta"] = p.id


func _hand_out() -> void:
	# Cada rival cuida de um grupo do tamanho de uma agência, puxado pelos mais bem cotados.
	var pool: Array = []
	for id: int in pugs:
		var p := pugs[id] as Pug
		p.agent = 0
		if p.fights() >= 5 and p.role != Pug.ROAD:
			pool.append([p.rating + w.rng.randfn(0.0, 7.0), p])
	pool.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	for i in mini(pool.size(), RIVALS.size() * CLUB):
		pool[i][1].agent = 2 + i % RIVALS.size()
	for i in RIVALS.size():
		table[2 + i] = 0.0


func _old_friend() -> Pug:
	var d: int = [14, 1, 15, 2][w.rng.randi_range(0, 3)]
	var q := _birth(d, 26.5, home, 66.0)
	q.skill = 58.0
	q.rec = PackedInt32Array([11, 3, 0, 6, 1])
	q.debut = w.week - 250
	q.last_week = w.week - 14
	q.streak = 2
	q.role = Pug.PLAIN
	_enter(q)
	return q


## Garoto do amador: `where` 0 = bairro, 1 = torneio, 2 = fora do país.
func _kid(where: int, talent: float = -1.0) -> Pug:
	var ladder: Array = MEN if w.rng.randf() < 0.86 else WOMEN
	var d: int = ladder[w.rng.randi_range(0, ladder.size() - 1)]
	var pot := talent if talent > 0.0 else clampf(w.rng.randfn([53.0, 58.0, 62.0][where], 7.6), 40.0, 93.0)
	var q := _birth(d, w.rng.randf_range(17.6, 22.5), home if where < 2 else "", pot)
	q.role = Pug.STAR
	q.house = -1
	q.fame = 2.0 + where
	kids.append(q)
	return q


func pug(id: int) -> Pug:
	if pugs.has(id):
		return pugs[id]
	for q: Pug in kids:
		if q.id == id:
			return q
	return null


# ---------------------------------------------------------------- escritório

func slots() -> int:
	return int(ROOMS[room][1])


func hours() -> int:
	return 3 + int(room >= 1) + int(room >= 3) + int(staff.has("casamenteiro"))


func spend_time(n: int) -> bool:
	if time_left < n:
		return false
	time_left -= n
	return true


func move_room() -> bool:
	if room >= ROOMS.size() - 1 or balance < int(ROOMS[room + 1][3]):
		return false
	room += 1
	pay(-int(ROOMS[room][3]), "mudanca")
	_fame(2.0)
	_goal(["", "sala", "escritorio", "agencia"][room])
	return true


func hire(role: String) -> bool:
	if staff.has(role) or room == 0 or staff.size() >= room * 2:
		return false
	var who := _person(w.rng.randf() < 0.4)
	who.level = clampi(1 + room + w.rng.randi_range(-1, 1), 1, 4)
	who.pay = roundi(STAFF[role] * (0.7 + 0.3 * who.level) * (0.5 + 0.5 * Purse.local_rate(home)) / 50.0) * 50
	who.since = w.week
	staff[role] = who
	return true


func dismiss(role: String) -> void:
	staff.erase(role)


func help(role: String) -> float:
	return float(staff[role].level) * 0.25 if staff.has(role) else 0.0


func _person(fem_one: bool) -> Dictionary:
	var o := NameGenerator.pick_origin(w.rng, home, fem_one, 0.0)
	var n := NameGenerator.generate(w.rng, String(o["c"]), used, fem_one, null, home, {"eth": o.eth, "born": 1985})
	return {"first": String(n["first"]), "last": String(n["last"]), "fem": fem_one, "seed": int(w.rng.randi())}


func monthly() -> Dictionary:
	var rent := int(ROOMS[room][2])
	var wages := 0
	for role: String in staff:
		wages += int(staff[role].pay)
	var allow := 0
	var teachers := 0
	for id: int in stable:
		allow += int(cards[id].deal.get("allow", 0))
		teachers += roundi(int(teacher(id).get("month", 0)) * (0.45 + 0.55 * Purse.local_rate(home)))
	var living := roundi(520 * (0.45 + 0.55 * Purse.local_rate(home)) * (1.0 + room))
	return {"rent": rent, "wages": wages, "allow": allow, "coaches": teachers, "living": living, "total": rent + wages + allow + teachers + living}


# ---------------------------------------------------------------- garimpo

func scout(where: String, free: bool = false, region: int = -1) -> Array:
	if not free:
		if balance < int(PLACES[where][1]) or not spend_time(int(PLACES[where][0])):
			return []
		pay(-int(PLACES[where][1]), "garimpo")
		skills.olho = minf(10.0, skills.olho + 0.03)
	var out: Array = []
	# Voltar ao mesmo lugar toda semana mostra as mesmas caras: o garimpo bom precisa de tempo.
	var fresh := w.week - int(flags.get("garimpo_" + where, -99)) >= 4
	flags["garimpo_" + where] = w.week
	match where:
		"academia":
			for i in (2 if fresh else 1):
				out.append(_kid(0))
		"amador":
			for i in (3 if fresh else 1):
				var q := _kid(1)
				if i == 0 and w.rng.randf() < 0.25:
					q.ama[2] = maxi(1, q.ama[2])
				out.append(q)
		"viagem":
			for i in (2 if fresh else 1):
				out.append(_kid(2))
			out.append_array(_free_pros(region if region >= 0 else w.rng.randi_range(0, 4), 2 if fresh else 1, 52.0))
		"noitada":
			out.append_array(_free_pros(Atlas.region(home), 3 if fresh else 1, 44.0))
	var ids: Array = []
	for q: Pug in out:
		if _entry(q.id).is_empty():
			board.push_front({"id": q.id, "seen": 1, "until": w.week + w.rng.randi_range(8, 16), "tries": 3, "where": where, "bar": w.rng.randf_range(0.52, 0.8), "noise": [w.rng.randfn(0.0, 1.0), w.rng.randfn(0.0, 1.0)]})
		ids.append(q.id)
	return ids


func _free_pros(reg: int, count: int, floor_skill: float) -> Array:
	var pool: Array = []
	for id: int in pugs:
		var p := pugs[id] as Pug
		if p.agent == 0 and p.role != Pug.ROAD and p.skill >= floor_skill and p.fights() <= 22 and not p.booked and Atlas.region(p.nation) == reg and int(place.get(id, FAR)) >= TOP and _entry(id).is_empty():
			pool.append(p)
	RngUtil.shuffle(w.rng, pool)
	return pool.slice(0, count)


func _entry(id: int) -> Dictionary:
	for e: Dictionary in board:
		if int(e.id) == id:
			return e
	return {}


## Assistir a um treino ou a uma luta diminui o palpite.
func look_again(id: int) -> bool:
	var e := _entry(id)
	if e.is_empty() or int(e.seen) >= 4 or not spend_time(1):
		return false
	e.seen = int(e.seen) + 1
	skills.olho = minf(10.0, skills.olho + 0.02)
	return true


## Palpite sobre alguém: faixa de hoje e faixa do teto. Nunca mostra o número verdadeiro.
func scope(id: int) -> Dictionary:
	var p := pug(id)
	var e := _entry(id)
	var known := 3.0 if stable.has(id) else float(e.get("seen", 0))
	var wide := maxf(1.2, 10.5 - skills.olho * 0.55 - known * 1.9 - help("olheiro") * 2.5)
	var n: Array = e.get("noise", [0.0, 0.0])
	var now := p.skill + float(n[0]) * wide * 0.4
	var top := maxf(p.skill, p.pot) + float(n[1]) * wide * 0.7
	return {"now": [now - wide * 0.5, now + wide * 0.5], "top": [top - wide, top + wide], "wide": wide}


static func tier(level: float) -> int:
	return 0 if level < 44.0 else (1 if level < 53.0 else (2 if level < 61.0 else (3 if level < 68.0 else (4 if level < 75.0 else (5 if level < 83.0 else 6)))))


# ---------------------------------------------------------------- contrato com boxeador

## O que ele espera ouvir: percentual, luvas, ajuda de custo e duração.
func asks(id: int) -> Dictionary:
	var p := pug(id)
	var value := clampf((p.skill - 44.0) * 0.022 + p.fame * 0.02 + float(p.ama[2]) * 0.16 + (0.3 if p.fights() > 8 and p.rec[Pug.L] == 0 else 0.0), 0.05, 4.0)
	var greed := 0.6 + p.temper[2] * 0.009
	return {"cut": snappedf(clampf(0.3 - value * 0.045, 0.12, 0.33), 0.01), "bonus": Purse.tidy(pow(value, 2.0) * 3600.0 * greed) if value > 0.35 else 0,
		"allow": roundi(value * 260.0 * greed * (0.5 + 0.5 * Purse.local_rate(p.nation)) / 50.0) * 50, "years": 3, "value": value}


## De 0 a 1 e pouco: quanto falta para ele assinar com estes termos.
func interest(id: int, t: Dictionary) -> float:
	var p := pug(id)
	var want := asks(id)
	var v: float = 0.3 + rep * 0.0042 + skills.nego * 0.016 + skills.cuidado * 0.012
	v += clampf((float(want.cut) - float(t.cut)) * 2.4, -0.45, 0.25)
	v += 0.24 * clampf(float(t.bonus) / maxf(1.0, float(want.bonus)), 0.0, 1.6) if int(want.bonus) > 0 else minf(0.12, int(t.bonus) / 12000.0)
	v += 0.16 * clampf(float(t.allow) / maxf(50.0, float(want.allow)), 0.0, 1.5)
	v += (3 - int(t.years)) * 0.035
	match String(t.get("promise", "")):
		"ativo": v += 0.05
		"nacional": v += 0.08
		"casa": v += 0.06 if p.temper[1] > 50 else 0.03
		"mundial": v += 0.14 if p.temper[3] > 45 else 0.08
	v -= p.fame * 0.003 + maxf(0.0, float(stable.size()) - 6.0) * 0.012
	# Talento grande ouve gente grande: sem nome, só com muito dinheiro na mesa.
	v -= maxf(0.0, float(want.value) * 24.0 - rep) * 0.006
	if p.nation == home:
		v += 0.06
	return v


## Resposta à proposta: "sim", "quase", "nao" ou "fora" (fechou com outro).
func propose(id: int, t: Dictionary) -> String:
	var e := _entry(id)
	if e.is_empty() or stable.size() >= slots() or balance < int(t.bonus) or not spend_time(1):
		return "nao"
	skills.nego = minf(10.0, skills.nego + 0.03)
	var v := interest(id, t) + w.rng.randf_range(-0.03, 0.05)
	if v >= float(e.bar):
		_join(pug(id), t, 56.0 + skills.cuidado * 1.5)
		return "sim"
	e.tries = int(e.tries) - 1
	e.bar = float(e.bar) - 0.02
	if int(e.tries) <= 0:
		board.erase(e)
		_miss(id)
		return "fora"
	return "quase" if v > float(e.bar) - 0.12 else "nao"


func _miss(id: int) -> void:
	var p := pug(id)
	if p == null:
		return
	if not pugs.has(id):
		kids.erase(p)
		_enter(p)
		p.ready = w.week + w.rng.randi_range(2, 10)
		p.debut = w.week
		p.house = _first_house(p)
	p.agent = 2 + w.rng.randi_range(0, RIVALS.size() - 1)
	if p.pot > 66.0 or p.fame > 15.0:
		missed.append([id, w.week])
		if missed.size() > 12:
			missed.pop_front()


func _join(p: Pug, t: Dictionary, trust: float) -> void:
	if not pugs.has(p.id):
		kids.erase(p)
		_enter(p)
		p.debut = maxi(1, w.week)
		p.last_week = w.week
	for e: Dictionary in board.duplicate():
		if int(e.id) == p.id:
			board.erase(e)
	p.agent = MINE
	p.booked = false
	p.ready = maxi(p.ready, w.week + 1)
	stable.append(p.id)
	var c := take(p.id)
	c.trust = clampf(trust, 10.0, 95.0)
	c.moral = 66.0
	c.effort = 0.55
	c.deal = {"cut": float(t.cut), "until": w.week + int(t.years) * 52, "allow": int(t.allow), "years": int(t.years), "promise": String(t.get("promise", "")), "since": w.week,
		"bouts": 0, "paid": 0, "invested": int(t.bonus), "start": [p.fights(), p.rec[Pug.W]]}
	c.coach = _coach_near(p, 2)
	if int(t.bonus) > 0:
		pay(-int(t.bonus), "luvas", p.last)
	if p.fights() == 0 and p.ama[2] == 0:
		c.found = true
	_goal("primeiro")
	if stable.size() >= 6:
		_goal("seis")
	note("contratou", {"nome": p.name()}, 2)


func _coach_near(p: Pug, level: int) -> int:
	for t: Dictionary in coaches:
		if int(t.level) <= level:
			return int(t.id)
	return int(make_coach(level, p.nation).id)


## Treinadores disponíveis para o grupo. Nível alto custa caro e só vem com reputação.
func coach_market() -> Array:
	var top := 2 + int(rep > 18.0) + int(rep > 40.0) + int(rep > 65.0)
	var out: Array = coaches.filter(func(t: Dictionary) -> bool: return int(t.level) <= top)
	while out.size() < 5:
		var t := make_coach(clampi(top - w.rng.randi_range(0, 2), 1, 5), home if w.rng.randf() < 0.65 else "MEX")
		out.append(t)
	return out.slice(0, 6)


func set_coach(id: int, coach: int) -> void:
	card(id).coach = coach
	card(id).trust = float(card(id).trust) - 2.0


func let_go(id: int, why: String) -> void:
	var p := pug(id)
	if player == id:
		player = 0
	stable.erase(id)
	offers = offers.filter(func(o: Dictionary) -> bool: return int(o.a) != id)
	var b := bout_of(id)
	if not b.is_empty():
		drop(b)
	if p != null:
		p.agent = 0 if why in ["fim", "dispensa"] else 2 + w.rng.randi_range(0, RIVALS.size() - 1)
		p.ready = maxi(p.ready, w.week + 2)
		if p.house < 0:
			p.house = _first_house(p)
		note("saiu", {"nome": p.name(), "why": why}, 2)
	cards.erase(id)
	desk = desk.filter(func(x: Dictionary) -> bool: return int(x.get("id", 0)) != id)


## O quanto ele quer ficar: a proposta pesa como na primeira vez, e a confiança decide o resto.
func loyalty(id: int, t: Dictionary) -> float:
	return interest(id, t) + (float(card(id).trust) - 50.0) * 0.008


## Renovação: a mesma mesa do primeiro contrato. Devolve "sim", "quase", "nao" ou "fora"
## (ele vai cumprir o que falta e sair).
func renew(id: int, t: Dictionary) -> String:
	var c := card(id)
	var p := pug(id)
	if p == null or c.is_empty() or balance < int(t.bonus):
		return "nao"
	var d: Dictionary = c.deal
	open_renew(id)
	var v := loyalty(id, t) + w.rng.randf_range(-0.03, 0.05)
	if v < float(d.bar):
		d.tries = int(d.tries) - 1
		c.trust = maxf(0.0, float(c.trust) - 3.0)
		if int(d.tries) <= 0:
			_desk_out("renovacao", id)
			return "fora"
		return "quase" if v > float(d.bar) - 0.12 else "nao"
	pay(-int(t.bonus), "luvas", p.last)
	d.cut = float(t.cut)
	d.until = w.week + int(t.years) * 52
	d.allow = int(t.allow)
	d.years = int(t.years)
	d.promise = String(t.get("promise", ""))
	d.invested = int(d.invested) + int(t.bonus)
	for key: String in ["bar", "tries", "warned"]:
		d.erase(key)
	c.trust = minf(100.0, float(c.trust) + 6.0)
	_desk_out("renovacao", id)
	note("renovou", {"nome": p.name()}, 1)
	return "sim"


## Abre a mesa da renovação: o quanto ele exige fica decidido antes da primeira proposta.
func open_renew(id: int) -> void:
	var p := pug(id)
	var c := card(id)
	if p == null or c.is_empty() or c.deal.has("bar"):
		return
	c.deal.bar = w.rng.randf_range(0.8, 1.0) + p.fame * 0.002 + (p.temper[2] - 50) * 0.002
	c.deal.tries = 3


## A cara de quem ouve a proposta: 0 cruza os braços, 3 já procura a caneta.
func mood(id: int, t: Dictionary, again := false) -> int:
	var bar := float(card(id).deal.get("bar", 0.9)) if again else float(_entry(id).get("bar", 0.7))
	var gap := (loyalty(id, t) if again else interest(id, t)) - bar
	return 3 if gap > 0.04 else (2 if gap > -0.05 else (1 if gap > -0.17 else 0))


## Deixa o contrato correr até o fim: ele sai quando acabar.
func let_run(id: int) -> void:
	_desk_out("renovacao", id)


func _desk_out(kind: String, id: int) -> void:
	desk = desk.filter(func(x: Dictionary) -> bool: return String(x.kind) != kind or int(x.get("id", 0)) != id)


# ---------------------------------------------------------------- conversa e promessa

## Uma conversa por mês com cada um; o que funciona depende de quem ele é.
func talk(id: int, tone: String) -> Dictionary:
	if w.week - int(spoke.get(id, -99)) < 3 or not spend_time(1):
		return {}
	spoke[id] = w.week
	skills.cuidado = minf(10.0, skills.cuidado + 0.012)
	var p := pug(id)
	var c := card(id)
	var feel := 0.0
	match tone:
		"ouvir": feel = 4.0 + (50 - p.temper[3]) * 0.03
		"cobrar": feel = (p.temper[0] - 46) * 0.13
		"empolgar": feel = 2.0 + (p.temper[3] - 40) * 0.08
	feel += skills.cuidado * 0.22 + w.rng.randf_range(-1.5, 1.5)
	if feel > 0.0:
		feel *= clampf(1.25 - float(c.trust) / 90.0, 0.1, 1.0)
	c.trust = clampf(float(c.trust) + feel, 0.0, 100.0)
	if tone == "cobrar":
		c.effort = clampf(float(c.get("effort", 0.5)) + 0.12, 0.2, 1.0)
		c.moral = clampf(float(c.moral) - 3.0, 5.0, 100.0)
	else:
		c.moral = clampf(float(c.moral) + 4.0 + feel * 0.4, 5.0, 100.0)
	return {"trust": snappedf(feel, 0.1), "good": feel > 0.5}


func _promise_check(id: int) -> void:
	var c := card(id)
	var d: Dictionary = c.deal
	var p := pug(id)
	var age := w.week - int(d.since)
	match String(d.promise):
		"ativo":
			if posmod(age, 52) == 0 and age > 0:
				var bouts_now := p.fights() - int(d.get("mark", (d.start as Array)[0]))
				d.mark = p.fights()
				c.trust = clampf(float(c.trust) + (6.0 if bouts_now >= 4 else -12.0), 0.0, 100.0)
				if bouts_now < 4:
					_call("promessa_quebrada", id)
		"nacional", "mundial":
			var done: bool = not belts_of(id).is_empty() or p.crowned > 0 or (d.promise == "nacional" and not minors_of(id).is_empty())
			if done:
				d.promise = ""
				c.trust = minf(100.0, float(c.trust) + 14.0)
			elif age == (104 if d.promise == "nacional" else 200):
				c.trust = maxf(0.0, float(c.trust) - 15.0)
				_call("promessa_quebrada", id)
		"casa":
			if last.has("deal") and int(last.deal.a) == id and int(last.deal.home) > 0 and w.week == int(last.week):
				c.trust = minf(100.0, float(c.trust) + 9.0)
				d.promise = ""


# ---------------------------------------------------------------- telefone

func reach() -> int:
	return clampi(1 + int(skills.contatos / 2.6) + int(rep > 45.0) + int(help("casamenteiro") > 0.4), 1, 5)


func skill_nego() -> float:
	return clampf(skills.nego * 0.085 + help("advogado") * 0.12, 0.05, 0.98)


func eye() -> float:
	return clampf(skills.olho * 0.09 + help("casamenteiro") * 0.15, 0.1, 0.97)


## Liga para as promotoras atrás de um tipo de luta. Volta na hora com o que existir.
func pitch(id: int, wish: String) -> Array:
	var p := pug(id)
	if p == null or not bout_of(id).is_empty() or p.ready > w.week + 9 or not spend_time(1):
		return []
	skills.contatos = minf(10.0, skills.contatos + 0.012)
	var out := market(p, reach() + 1, _taken(id), wish)
	out = out.filter(func(o: Dictionary) -> bool: return w.rng.randf() < 0.55 + _tie(o) * 0.006)
	for o: Dictionary in out.slice(0, 3):
		_offer(o)
	return out.slice(0, 3)


func _tie(o: Dictionary) -> float:
	return float(ties[int(o.house)]) if int(o.house) >= 0 else 60.0


func _taken(id: int) -> Array:
	var out: Array = []
	for o: Dictionary in offers:
		if int(o.a) == id:
			out.append(int(o.b))
	for s: int in stable:
		out.append(s)
	return out


func _offer(o: Dictionary) -> void:
	o.until = w.week + w.rng.randi_range(1, 3)
	o.purse = Purse.tidy(int(o.purse) * (0.92 + _tie(o) * 0.0022))
	offers.append(o)


func accept(deal: Dictionary, plan: Dictionary = {}) -> bool:
	var ok := seal(deal)
	offers.erase(deal)
	if not ok:
		return false
	for key: String in plan:
		deal[key] = plan[key]
	if int(deal.house) >= 0:
		ties[int(deal.house)] = minf(100.0, float(ties[int(deal.house)]) + 2.5)
	var p := pug(int(deal.a))
	var c := card(p.id)
	c.deal.bouts = int(c.deal.bouts) + 1
	# Ninguém gosta de ser mandado para a boca do leão, a menos que goste muito de dinheiro.
	var r := Deal.risk(self, p, deal, 1.0)
	if r >= 3:
		c.trust = clampf(float(c.trust) + (p.temper[4] - 62) * 0.12, 0.0, 100.0)
	return true


func refuse(deal: Dictionary) -> void:
	offers.erase(deal)
	if int(deal.house) >= 0:
		ties[int(deal.house)] = maxf(0.0, float(ties[int(deal.house)]) - (1.0 if not deal.kind in ["mundial", "eliminatoria"] else 4.0))
	var c := card(int(deal.a))
	if not c.is_empty() and deal.kind in ["mundial", "eliminatoria", "cinturao"]:
		c.trust = maxf(0.0, float(c.trust) - 7.0)


## Desistir de luta assinada sai caro: multa, promotora irritada e boxeador parado.
func pull_out(deal: Dictionary) -> int:
	var fee := Purse.tidy(int(deal.purse) * 0.35)
	pay(-fee, "multa_contrato", last_of(int(deal.a)))
	if int(deal.house) >= 0:
		ties[int(deal.house)] = maxf(0.0, float(ties[int(deal.house)]) - 18.0)
	drop(deal, 4)
	return fee


# ---------------------------------------------------------------- noite própria

const HALLS: Array = [["clube", 600, 1800, 12], ["ginasio", 2200, 6500, 18], ["arena", 8000, 32000, 32]]


## Monta a própria noite: aluga o salão, põe a casa para lutar e vive da bilheteria.
func plan_show(hall: int, ids: Array) -> bool:
	if room < 1 or not show.is_empty() or hall >= HALLS.size() or hall > room or ids.size() < 2 or balance < int(HALLS[hall][2]) or not spend_time(2):
		return false
	var deals: Array = []
	var taken: Array = stable.duplicate()
	for id: int in ids:
		var p := pug(id)
		if p == null or not bout_of(id).is_empty() or p.ready > w.week + 6:
			continue
		var q := Deal.search(self, p, "casa", 6, taken)
		if q == null:
			continue
		taken.append(q.id)
		var o := Deal.make(self, p, q, "casa", 6, {"own": true})
		o.house = -1
		o.city = Atlas.city_of(w.rng, home, 2 + hall)
		Deal.set_home(self, o)
		deals.append(o)
	if deals.size() < 2:
		return false
	pay(-int(HALLS[hall][2]), "salao")
	for o: Dictionary in deals:
		seal(o)
	show = {"hall": hall, "week": w.week + 6, "deals": deals.map(func(o: Dictionary) -> int: return int(o.id)), "left": deals.size(), "draw": 0.0, "wins": 0, "ids": ids.duplicate()}
	return true


## Ingressos vendidos: fama do cartaz, gente da cidade e divulgação.
func _close_show() -> void:
	var h: Array = HALLS[int(show.hall)]
	var pull := float(show.draw) * (34.0 + help("assessor") * 30.0) * (1.0 + int(show.hall) * 0.8) * w.rng.randf_range(0.75, 1.3) + 160.0
	var sold := clampi(roundi(pull), 60, int(h[1]))
	var gate := roundi(sold * int(h[3]) * (0.45 + 0.55 * Purse.local_rate(home)))
	pay(gate, "bilheteria")
	_fame(0.3 + 0.9 * sold / float(h[1]))
	_goal("noite")
	if sold >= int(int(h[1]) * 0.95):
		_goal("lotada")
	desk.append({"kind": "noite", "hall": int(show.hall), "sold": sold, "cap": int(h[1]), "gate": gate, "cost": int(h[2]), "wins": int(show.wins), "of": (show.deals as Array).size(), "week": w.week})
	show = {}


# ---------------------------------------------------------------- relógio

func urgent() -> Dictionary:
	for x: Dictionary in desk:
		if x.kind in ["evento", "ano", "noite", "assedio", "renovacao"]:
			return x
	for b: Dictionary in bouts:
		if int(b.week) <= w.week:
			return {"kind": "luta", "deal": b}
	return {}


func stop() -> Dictionary:
	if not pending.is_empty():
		return {"kind": "ringue"}
	var u := urgent()
	return u if not u.is_empty() else {"kind": "mesa"}


func advance() -> Dictionary:
	digest.clear()
	if stop().kind != "mesa":
		return {"weeks": 0, "stop": stop(), "news": []}
	_week()
	return {"weeks": 1, "stop": stop(), "news": digest.duplicate()}


func _week() -> void:
	player = 0
	for o: Dictionary in offers.duplicate():
		if int(o.until) <= w.week:
			refuse(o)
	tick()
	time_left = hours()
	for id: int in stable.duplicate():
		var p := pug(id)
		if p == null:
			stable.erase(id)
			continue
		for hap: Dictionary in _card_week(id):
			if w.rng.randf() > help("medico") * 0.6:
				flags["lesao"] = {"what": hap.what, "weeks": hap.weeks}
				_call("lesao_camp", id)
		if staff.has("medico"):
			Clinic.heal(card(id), help("medico") * 0.6)
		_phone(p)
		if posmod(w.week, 4) == 0:
			_month_with(p)
	for e: Dictionary in board.duplicate():
		var who := pug(int(e.id))
		if who == null or who.agent != 0:
			board.erase(e)
		elif int(e.until) <= w.week:
			board.erase(e)
			_miss(int(e.id))
	for item: Array in later.duplicate():
		if int(item[2]) <= w.week:
			later.erase(item)
			_call(String(item[0]), int(item[1]))
	if posmod(w.week, 4) == 0:
		_bills()
		_rivals_move()
		_look_back()
	if w.week - int(year.from) >= 52:
		_close_year()
	if desk.filter(func(x: Dictionary) -> bool: return x.kind == "evento").is_empty() and w.rng.randf() < 0.2 + minf(0.14, stable.size() * 0.02):
		_story()


func _phone(p: Pug) -> void:
	if not bout_of(p.id).is_empty() or p.ready > w.week + 6:
		return
	var mine := 0
	for o: Dictionary in offers:
		mine += int(int(o.a) == p.id)
	var held := not belts_of(p.id).is_empty()
	if mine >= 2 or w.rng.randf() > 0.2 + skills.contatos * 0.018 + help("casamenteiro") * 0.2 + p.fame * 0.003 + (0.3 if held else 0.0):
		return
	var out := market(p, reach(), _taken(p.id))
	if not out.is_empty():
		_offer(out[0] if held or out[0].kind in ["mundial", "eliminatoria", "cinturao"] else out[w.rng.randi_range(0, out.size() - 1)])


func _month_with(p: Pug) -> void:
	var c := card(p.id)
	var d: Dictionary = c.deal
	var idle := w.week - maxi(p.last_week, int(d.since))
	if idle > 18 and bout_of(p.id).is_empty() and p.ready <= w.week:
		c.trust = maxf(0.0, float(c.trust) - 2.5 - p.temper[2] * 0.02)
		c.moral = maxf(5.0, float(c.moral) - 2.0)
	c.trust = clampf(float(c.trust) + (50.0 - float(c.trust)) * 0.035, 0.0, 100.0)
	# Quem tem muita gente para cuidar some da vida de alguém.
	if w.week - int(spoke.get(p.id, d.since)) > 12:
		c.trust = maxf(0.0, float(c.trust) - 0.5 - stable.size() * 0.14)
	_promise_check(p.id)
	if w.week >= int(d.until) - 8 and not d.has("warned"):
		d.warned = true
		desk.append({"kind": "renovacao", "id": p.id, "week": w.week})
	elif w.week >= int(d.until):
		let_go(p.id, "fim")
		return
	if float(c.trust) < 12.0:
		_call("quer_sair", p.id)
	elif (p.fame > 14.0 or int(place.get(p.id, FAR)) < 25) and w.rng.randf() < 0.025 + maxf(0.0, 52.0 - float(c.trust)) * 0.0022 - help("advogado") * 0.02:
		desk.append({"kind": "assedio", "id": p.id, "agent": 2 + w.rng.randi_range(0, RIVALS.size() - 1), "bonus": Purse.tidy(600.0 + p.fame * p.fame * 11.0), "week": w.week})
	if p.age(w.week) > 35.0 and p.streak <= -2:
		_call("hora_de_parar", p.id)


## Resposta ao assédio: "cobrir" o dinheiro, "conversar" ou "vender" o contrato.
func answer_poach(x: Dictionary, how: String) -> String:
	desk.erase(x)
	var id := int(x.id)
	var p := pug(id)
	var c := card(id)
	if p == null or c.is_empty():
		return "fica"
	match how:
		"cobrir":
			pay(-int(x.bonus), "luvas", p.last)
			c.trust = minf(100.0, float(c.trust) + 8.0)
			return "fica"
		"vender":
			var left := clampf((int(c.deal.until) - w.week) / 52.0, 0.2, 3.0)
			pay(Purse.tidy(int(x.bonus) * (0.8 + left * 0.7)), "venda", p.last)
			let_go(id, "venda")
			return "vendido"
	var odds: float = float(c.trust) * 0.011 + skills.cuidado * 0.02 - p.temper[2] * 0.0025 + p.temper[1] * 0.002
	if w.rng.randf() < odds:
		c.trust = minf(100.0, float(c.trust) + 4.0)
		return "fica"
	let_go(id, "assedio")
	rep = maxf(0.0, rep - 1.0)
	return "sai"


func _bills() -> void:
	var m := monthly()
	balance -= int(m.total)
	year.life = int(year.get("life", 0)) - int(m.total)
	for id: int in stable:
		cards[id].deal.invested = int(cards[id].deal.invested) + int(cards[id].deal.allow)
	if staff.has("assessor"):
		for id: int in stable:
			pug(id).fame = minf(100.0, pug(id).fame + help("assessor") * 0.35)
	if staff.has("olheiro") and board.size() < 8:
		for id: int in scout("amador" if w.rng.randf() < 0.6 else "noitada", true):
			var e := _entry(id)
			if not e.is_empty():
				e.seen = 2
	if balance < 0:
		flags["vermelho"] = int(flags.get("vermelho", 0)) + 1
		if int(flags.vermelho) == 1:
			_call("conta_no_vermelho", 0)
		elif int(flags.vermelho) >= 6:
			_call("falencia", 0)
	else:
		flags.erase("vermelho")


## Os outros também trabalham: assinam promessas soltas e sobem na tabela do ano.
func _rivals_move() -> void:
	var held := {}
	for id: int in pugs:
		var key: int = pugs[id].agent
		held[key] = int(held.get(key, 0)) + 1
	for id: int in pugs:
		var p := pugs[id] as Pug
		if p.agent != 0 or p.role == Pug.ROAD or p.fights() < 4 or p.streak < 3:
			continue
		var key := 2 + w.rng.randi_range(0, RIVALS.size() - 1)
		if int(held.get(key, 0)) < CLUB and w.rng.randf() < 0.04 + clampf((p.pot - 60.0) * 0.006, 0.0, 0.12) + (0.2 if int(place.get(id, FAR)) < TOP else 0.0):
			p.agent = key
			held[key] = int(held.get(key, 0)) + 1


## Quem foi dispensado e virou alguém volta para assombrar (ou aliviar).
func _look_back() -> void:
	for item: Array in missed.duplicate():
		var p := pug(int(item[0]))
		if p == null:
			missed.erase(item)
		elif p.crowned > 0:
			missed.erase(item)
			digest.append({"kind": "escapou", "id": p.id})
			note("escapou", {"nome": p.name()}, 2)


func settle(b: Dictionary, r: Array) -> Dictionary:
	var sides: Array = [pug(int(b.a)), pug(int(b.b))]
	var agents: Array = [sides[0].agent, sides[1].agent]
	var out := super.settle(b, r)
	var side := int(r[0])
	if side >= 0 and int(agents[side]) > 0:
		var gain := 1.0 + 6.0 * (b.belts as Array).size() + 1.5 * (minor_level(String(b.minor)) if String(b.get("minor", "")) != "" else 0)
		if int(out.ranks[side]) <= TOP:
			gain += 1.5
		table[int(agents[side])] = float(table.get(int(agents[side]), 0.0)) + gain
	return out


func standings() -> Array:
	var out: Array = []
	for key: int in table:
		out.append([key, float(table[key])])
	out.sort_custom(func(x: Array, y: Array) -> bool: return x[1] > y[1] if x[1] != y[1] else x[0] < y[0])
	return out


func agent_name(key: int) -> String:
	if key == MINE:
		return "%s %s" % [chief.first, chief.last]
	return String(RIVALS[key - 2][0]) if key >= 2 and key - 2 < RIVALS.size() else ""


func _close_year() -> void:
	var s := standings()
	year.place = 1
	for i in s.size():
		if int(s[i][0]) == MINE:
			year.place = i + 1
	year.to = w.week
	year.cash = balance
	year.stable = stable.size()
	year.champs = champions()
	if int(year.place) == 1:
		_goal("ano")
		_fame(5.0)
	else:
		rep = maxf(0.0, rep * 0.97)
	desk.append({"kind": "ano", "sum": year.duplicate(), "table": s, "week": w.week})
	year = _fresh_year()
	year.cut = 0
	for key: int in table:
		table[key] = 0.0


func champions() -> int:
	var n := 0
	for id: int in stable:
		n += int(not belts_of(id).is_empty())
	return n


# ---------------------------------------------------------------- noite de luta

func stage(deal: Dictionary) -> Dictionary:
	player = int(deal.a)
	return super.stage(deal)


func _terms(p: Pug, deal: Dictionary) -> Dictionary:
	var c := card(p.id)
	return {"manager": float(c.deal.get("cut", 0.2)), "trainer": Purse.TRAINER, "camp": 0, "tickets": 0, "fine": float(deal.get("fine", 0.0))}


func _after_bout(p: Pug, q: Pug, deal: Dictionary, row: Dictionary) -> void:
	var c := card(p.id)
	var won: bool = last.won
	var mine := 0
	for line: Array in last.slip.lines:
		if line[0] == "empresario":
			mine = -int(line[1])
	if deal.has("own"):
		# Na própria noite quem paga as bolsas é ele.
		pay(-(int(deal.purse) + Purse.tidy(int(deal.foe) * 0.6)), "bolsas", p.last)
		if not show.is_empty():
			show.draw = float(show.draw) + p.fame + 4.0 + (3.0 if won else 0.0)
			show.wins = int(show.wins) + int(won)
			show.left = int(show.left) - 1
			if int(show.left) <= 0:
				_close_show()
	pay(mine, "comissao", p.last)
	year.cut = int(year.get("cut", 0)) + mine
	flags["comissoes"] = int(flags.get("comissoes", 0)) + mine
	c.deal.paid = int(c.deal.paid) + mine
	c.earned = int(c.earned) + int(last.slip.net)
	last.commission = mine
	var belts_won := (row.took as Array).size() if won else 0
	c.trust = clampf(float(c.trust) + (3.0 * clampf(1.15 - float(c.trust) / 95.0, 0.1, 1.0) if won else -3.0) + (-5.0 if last.health.stopped else 0.0) + belts_won * 7.0, 0.0, 100.0)
	_fame((0.1 if won else -0.12) + belts_won * 4.5 + (0.7 * int(deal.minor_level) if won else 0.0) + (0.25 if won and int(last.rank[1]) <= 15 else 0.0))
	if int(deal.house) >= 0:
		ties[int(deal.house)] = clampf(float(ties[int(deal.house)]) + (1.5 if last.method in ["KO", "TKO", "DD"] else 0.4), 0.0, 100.0)
	year.w = int(year.w) + int(won)
	year.l = int(year.l) + int(int(last.side) == 1)
	year.ko = int(year.ko) + int(won and last.method in ["KO", "TKO"])
	year.money = int(year.money) + int(last.slip.gross)
	note("luta", {"nome": p.name(), "rival": q.name(), "res": int(last.side), "metodo": last.method, "round": last.round, "belts": deal.belts, "minor": deal.minor}, 3 if belts_won > 0 or String(deal.minor) != "" else 1)
	_hooks(p, q, deal, won, belts_won)
	_goal_check()


## Nome no meio: cada degrau custa mais que o anterior, e um ano parado apaga um pouco.
func _fame(v: float) -> void:
	rep = clampf(rep + (v * clampf(1.15 - rep / 92.0, 0.08, 1.0) if v > 0.0 else v), 0.0, 100.0)


func _hooks(p: Pug, _q: Pug, deal: Dictionary, won: bool, belts_won: int) -> void:
	if belts_won > 0:
		_call("campeao_do_mundo", p.id)
	elif last.health.stopped and last.method == "KO":
		later.append(["depois_do_nocaute", p.id, w.week + 2])
	elif not won and p.rec[Pug.L] == 1:
		later.append(["fim_da_invencibilidade", p.id, w.week + 1])
	elif won and not p.fights() > 1:
		_call("primeira_vitoria", p.id)


# ---------------------------------------------------------------- metas

func _goal(key: String) -> void:
	if key == "" or goals.has(key):
		return
	goals[key] = w.week
	_fame(1.0)
	digest.append({"kind": "meta", "key": key})
	note("meta", {"key": key}, 3)


func _goal_check() -> void:
	if int(year.w) > 0:
		_goal("vitoria")
	var total := 0
	var belts_total := 0
	for id: int in stable:
		var p := pug(id)
		var c := card(id)
		total += p.rec[Pug.W] - int((c.deal.start as Array)[1])
		var held := belts_of(id)
		belts_total = maxi(belts_total, held.size())
		if not held.is_empty():
			_goal("mundial")
			if c.get("found", false):
				_goal("garimpo")
		if rank_of(id) <= 15 and p.fights() >= 10:
			_goal("top15")
		for key: String in minors_of(id):
			_goal("nacional")
	if total >= 10:
		_goal("dez")
	if belts_total >= 2:
		_goal("dois_cinturoes")
	if belts_total >= 4:
		_goal("indiscutivel")
	if champions() >= 3:
		_goal("tres_campeoes")
	if int(flags.get("comissoes", 0)) >= 100000:
		_goal("comissao")
	if balance >= 1000000:
		_goal("milhao")
	if rep >= 85.0:
		_goal("salao")


# ---------------------------------------------------------------- histórias

func facts(id: int = 0) -> Dictionary:
	var f := {"money": balance, "rep": rep, "room": room, "stable": stable.size(), "flags": flags, "champs": champions(), "has": id != 0, "olho": skills.olho, "cuidado": skills.cuidado,
		"nego": skills.nego, "lawyer": staff.has("advogado"), "doctor": staff.has("medico"), "press_agent": staff.has("assessor"), "show": not show.is_empty()}
	var p := pug(id) if id != 0 else null
	if p != null:
		var c := card(id)
		var b := bout_of(id)
		f.merge({"fights": p.fights(), "losses": p.rec[Pug.L], "age": p.age(w.week), "fame": p.fame, "rank": rank_of(id), "champ": not belts_of(id).is_empty(), "streak": p.streak,
			"trust": float(c.trust), "moral": float(c.moral), "load": float(c.load), "head": float(c.head), "camp": not b.is_empty(), "left": int(b.week) - w.week if not b.is_empty() else 99,
			"title": not b.is_empty() and not (b.belts as Array).is_empty(), "disciplina": p.temper[0], "lealdade": p.temper[1], "ganancia": p.temper[2], "vaidade": p.temper[3], "coragem": p.temper[4],
			"earned": int(c.earned), "idle": w.week - p.last_week, "foreign": p.nation != home, "female": fem(p.div)})
	return f


func _story() -> void:
	var tries := stable.duplicate()
	RngUtil.shuffle(w.rng, tries)
	tries.append(0)
	for id: int in tries.slice(0, 3) if stable.size() > 2 else tries:
		var e := Story.pick("empresario", facts(id), seen, w.week, w.rng, "" if id != 0 else "mesa")
		if not e.is_empty():
			_call(String(e.id), id)
			return


func _call(id: String, who: int) -> void:
	if Story.find("empresario", id).is_empty():
		return
	for x: Dictionary in desk:
		if x.kind == "evento" and x.id == who and x.story == id:
			return
	if who != 0 and not stable.has(who):
		return
	if seen.has(id + str(who)) and w.week - int(seen[id + str(who)]) < 12:
		return
	seen[id + str(who)] = w.week
	desk.append({"kind": "evento", "id": who, "story": id, "week": w.week})


func event(x: Dictionary) -> Dictionary:
	return Story.find("empresario", String(x.story))


## Nomes que os textos citam e o sexo de cada um. Sem boxeador na conversa, a semana escolhe
## de qual promotora e de qual empresário rival se fala.
func words(id: int) -> Dictionary:
	var month := w.week / 4
	var near := Atlas.houses_in(Atlas.region(home))
	var boss := int(near[posmod(month, near.size())])
	var other: Array = RIVALS[posmod(month + id, RIVALS.size())]
	var out := {"eu": chief.first, "rival": other[0], "chefe": Atlas.HOUSES[boss][Atlas.H_BOSS], "promotora": Atlas.HOUSES[boss][Atlas.H_NAME], "cidade": chief.get("city", "")}
	var p := pug(id) if id != 0 else null
	if p != null:
		var b := bout_of(id)
		var next := pug(int(b.b)) if not b.is_empty() else null
		out.merge({"boxeador": p.last if p.flip else p.first, "treinador": teacher(id).get("first", I18n.t("o treinador")), "proximo": next.last if next != null else ""})
	return {"w": out, "s": {"b": p != null and fem(p.div), "r": other[0] in LADIES, "c": boss in Atlas.LADIES, "e": bool(chief.get("fem", false))}}


func scene(x: Dictionary) -> Dictionary:
	var e := event(x)
	if e.is_empty():
		return {}
	var now := facts(int(x.id))
	var t := words(int(x.id))
	var opts: Array = []
	for o: Dictionary in e.opts:
		opts.append({"t": Story.say(String(o.t), t.w, t.s), "on": Story.allowed(o, now), "need": int(o.get("need", 0)), "hide": o.has("when") and not Story.allowed(o, now)})
	return {"id": e.id, "who": int(x.id), "title": Story.say(String(e.title), t.w, t.s), "text": Story.say(String(e.text), t.w, t.s), "opts": opts}


func answer(x: Dictionary, ix: int) -> Dictionary:
	var e := event(x)
	var id := int(x.id)
	if e.is_empty() or ix < 0 or ix >= (e.opts as Array).size():
		desk.erase(x)
		return {}
	var opt: Dictionary = e.opts[ix]
	if not Story.allowed(opt, facts(id)):
		return {}
	desk.erase(x)
	seen[e.id] = w.week
	var t := words(id)
	var r := Story.resolve(opt, w.rng, (skills.cuidado - 5.0) * 0.015)
	r.out = Story.say(String(r.out), t.w, t.s)
	r.changes = []
	for key: String in r.fx:
		_effect(key, r.fx[key], id, r.changes)
	if not (r.then as Array).is_empty():
		later.append([String(r.then[0]), id, w.week + int(r.then[1])])
	return r


func _effect(key: String, value: Variant, id: int, out: Array) -> void:
	var c := card(id) if id != 0 else {}
	var p := pug(id) if id != 0 else null
	match key:
		"money":
			var v := roundi(float(value) * (0.45 + 0.55 * Purse.local_rate(home)))
			pay(v, "vida")
			out.append([key, v])
		"rep":
			rep = clampf(rep + float(value), 0.0, 100.0)
			out.append([key, float(value)])
		"olho", "nego", "cuidado", "contatos":
			skills[key] = clampf(float(skills[key]) + float(value), 1.0, 10.0)
			out.append([key, float(value)])
		"ties":
			for i in ties.size():
				ties[i] = clampf(float(ties[i]) + float(value), 0.0, 100.0)
			out.append([key, float(value)])
		"trust", "moral", "cond", "load", "gas", "head":
			if not c.is_empty():
				c[key] = clampf(float(c[key]) + float(value), 0.0, 100.0)
				out.append([key, float(value)])
		"all_trust":
			for s: int in stable:
				cards[s].trust = clampf(float(cards[s].trust) + float(value), 0.0, 100.0)
			out.append([key, float(value)])
		"fame":
			if p != null:
				p.fame = clampf(p.fame + float(value), 1.0, 100.0)
				out.append([key, float(value)])
		"effort":
			if not c.is_empty():
				c.effort = clampf(float(c.get("effort", 0.5)) + float(value), 0.1, 1.0)
		"kg":
			if not c.is_empty():
				c.kg = float(c.kg) * (1.0 + float(value) * 0.01)
		"cut":
			if not c.is_empty():
				c.deal.cut = clampf(float(c.deal.cut) + float(value), 0.05, 0.33)
				out.append([key, float(value)])
		"allow":
			if not c.is_empty():
				c.deal.allow = maxi(0, int(c.deal.allow) + int(value))
		"rest":
			if p != null:
				p.ready = maxi(p.ready, w.week + int(value))
		"time": time_left = maxi(0, time_left + int(value))
		"flag": flags[String(value)] = w.week
		"unflag": flags.erase(String(value))
		"cancel":
			var b := bout_of(id)
			if not b.is_empty():
				drop(b, int(value))
		"delay":
			var b := bout_of(id)
			if not b.is_empty():
				b.week = int(b.week) + int(value)
				b.lead = int(b.lead) + int(value)
				c.camp.weeks = int(c.camp.weeks) + int(value)
				for i in int(value):
					(c.camp.plan as Array).insert(int(c.camp.done), "descanso" if i < int(value) / 2 else "tecnica")
		"hurt":
			if not c.is_empty():
				c.cond = maxf(20.0, float(c.cond) - 12.0)
				c.scar[0] = minf(100.0, float(c.scar[0]) + 15.0)
		"leave": let_go(id, String(value))
		"quit":
			if p != null:
				let_go(id, "parou")
				retire(p)
		"gift":
			var q := _kid(1, w.rng.randf_range(68.0, 84.0))
			board.push_front({"id": q.id, "seen": 2, "until": w.week + 10, "tries": 3, "where": "amador", "bar": 0.5, "noise": [0.0, 0.3]})
		"staff_out": staff.erase(String(value))
		"broke":
			balance = maxi(balance, 1500)
			room = 0
			staff.clear()
			rep *= 0.6
			flags.erase("vermelho")
			while stable.size() > slots():
				let_go(int(stable.back()), "dispensa")


func legacy_score() -> int:
	return roundi(rep * 1.2 + goals.size() * 6.0 + champions() * 15.0 + clampf(log(maxf(1.0, int(flags.get("comissoes", 0)) / 10000.0)) * 5.0, 0.0, 45.0))


func _mine() -> Dictionary:
	var list: Array = []
	for q: Pug in kids:
		list.append(q.to_list())
	return {"chief": chief, "skills": skills, "rep": rep, "room": room, "staff": staff, "stable": stable, "ties": ties, "table": table, "board": board, "kids": list,
		"missed": missed, "desk": desk, "goals": goals, "show": show, "time": time_left, "seen": seen, "later": later, "spoke": spoke}


func _load_mine(d: Dictionary) -> void:
	chief = d.chief
	skills = d.skills
	rep = d.rep
	room = d.room
	staff = d.staff
	stable = d.stable
	ties = d.ties
	table = d.table
	board = d.board
	kids = []
	for v: Array in d.kids:
		var q := Pug.new()
		q.from_list(v)
		kids.append(q)
	missed = d.missed
	desk = d.desk
	goals = d.goals
	show = d.show
	time_left = d.time
	seen = d.seen
	later = d.later
	spoke = d.spoke
