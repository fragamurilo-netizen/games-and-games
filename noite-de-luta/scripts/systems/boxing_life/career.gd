extends "res://scripts/systems/boxing_life/world.gd"
## O que a carreira de boxeador e a de empresário têm em comum: contratos de luta, camp,
## balança, a noite no ringue, contracheque, clínica, livro-caixa, diário e o arquivo salvo.

const Deal := preload("res://scripts/systems/boxing_life/deal.gd")
const Purse := preload("res://scripts/systems/boxing_life/purse.gd")
const Clinic := preload("res://scripts/systems/boxing_life/clinic.gd")
const Prep := preload("res://scripts/systems/boxing_life/prep.gd")

const METHODS := {"DU": 0, "DM": 1, "DD": 2, "KO": 3, "TKO": 4, "EMP": 5}
const LEDGER_LIMIT := 60
const DIARY_LIMIT := 220
const MAGIC := "CPL1"
const WORLD_LIMIT := 64 * 1024 * 1024
## Marcas: o que a carreira ensina e fica. Chave, número para ganhar e o que soma.
const MARKS := {
	"canhotos": [4, {"qi": 2, "defesa": 2}], "finalizador": [6, {"potencia": 2}], "maratona": [6, {"cardio": 3}],
	"coracao": [3, {"coracao": 5}], "contragolpe": [55, {"qi": 2}], "tronco": [140, {"forca": 3}], "volume": [1500, {"velocidade": 2}],
	"estrada": [4, {"coracao": 3, "qi": 1}], "estudioso": [5, {"qi": 2}], "escola": [5, {"defesa": 2}], "pressao": [260, {"cardio": 2}],
	"queda": [12, {"potencia": 2}]}

var cards := {}
var hero := {}
var bouts: Array = []
var offers: Array = []
var ledger: Array = []
var diary: Array = []
var coaches: Array = []
var flags := {}
var year := {}
var last := {}
var opening := true
## O motor da última luta aberta: é dele que sai o laudo médico.
var _ring: Match
var _blob := PackedByteArray()
var _blob_size := 0


func _fresh_year() -> Dictionary:
	return {"from": w.week, "w": 0, "l": 0, "d": 0, "ko": 0, "money": 0, "rank": 999, "belts": 0}


# ---------------------------------------------------------------- pessoas

func card(id: int) -> Dictionary:
	return cards.get(id, {})


func take(id: int) -> Dictionary:
	if not cards.has(id):
		var c := Clinic.fresh_card()
		c.kg = walk_kg(pugs[id])
		c.since = w.week
		c.head = pugs[id].wear * 0.35
		c.exam = w.week + 52
		cards[id] = c
	return cards[id]


## Peso de quem não está em camp: categoria leve anda uns 8% acima do limite.
func walk_kg(p: Pug) -> float:
	var limit := float(DIVISIONS[p.div][2])
	if limit <= 0.0:
		return 96.0 + (p.seed % 200) * 0.1 + maxf(0.0, p.cm - 188.0) * 0.5
	return snappedf(limit * (1.058 + (p.seed % 40) * 0.0008), 0.1)


func teacher(id: int) -> Dictionary:
	var c := card(id)
	for t: Dictionary in coaches:
		if int(t.id) == int(c.get("coach", 0)):
			return t
	return {}


func teach(id: int) -> float:
	var t := teacher(id)
	if t.is_empty():
		return 0.25
	return clampf(float(t.level) * 0.2, 0.1, 1.0)


## Treinador do mundo: nível 1 a 5, o foco que domina, quanto cobra e como é.
func make_coach(level: int, nation: String, focus: String = "") -> Dictionary:
	var rng := w.rng
	var origin := NameGenerator.pick_origin(rng, nation, false, 0.0)
	var n := NameGenerator.generate(rng, String(origin["c"]), used, false, null, nation, {"eth": origin.eth, "born": 1973})
	var t := {"id": w.new_id(), "first": String(n["first"]), "last": String(n["last"]), "nation": nation, "level": level, "seed": int(rng.randi()),
		"focus": focus if focus != "" else String(Prep.FOCUS.keys()[rng.randi_range(0, 5)]), "way": rng.randi_range(0, 4),
		"fee": 0.1, "month": [0, 60, 150, 400, 1200, 3500][level], "age": rng.randi_range(38, 70), "city": Atlas.city_of(rng, nation, 2)}
	coaches.append(t)
	return t


## Lutador completo para retrato e ringue, sempre igual para a mesma semente.
func figure(id: int) -> Fighter:
	var p := pug(id)
	if p == null:
		return null
	var f: Fighter = w.fighters.get(id, null)
	if f == null:
		if int(hero.get("id", 0)) == id:
			f = Fighter.from_dict(hero)
		else:
			var lab := GameWorld.new()
			lab.seed = p.seed
			lab.rng.seed = p.seed
			f = FighterGenerator.make(lab, DIVISIONS[p.div][0], p.level0, 24, false, p.nation)
			f.first = p.first
			f.last = p.last
			f.family_first = p.flip
			f.city = p.city
			f.southpaw = p.left
		f.id = id
		w.fighters[id] = f
	_dress(f, p)
	return f


func _dress(f: Fighter, p: Pug) -> void:
	var limit := float(DIVISIONS[p.div][2])
	f.division = DIVISIONS[p.div][0]
	f.base = "boxe"
	f.base2 = ""
	f.path = ""
	f.nickname = p.nick
	var born := GameWorld.date_of(p.born)
	f.birth_year = int(born.year)
	f.birth_month = int(born.month)
	f.height_cm = p.cm
	f.reach_cm = p.reach
	f.natural_kg = snappedf(limit * (1.03 + (p.seed % 70) * 0.001) if limit > 0.0 else walk_kg(p), 0.01)
	f.look.body_kg = f.natural_kg
	f.look.body_h = p.cm
	f.look.bx_div = p.div
	f.look.bx_style = p.style
	f.look.bx_since = p.debut
	for key: String in Pug.KEYS:
		f.attrs[key] = snappedf(p.a(key), 0.01)
	f.condition = 100.0
	f.wear = 0.0
	f.rating = 1000.0 + p.rating * 10.0
	f.popularity = clampf(p.fame, 3.0, 100.0)
	f.streak = p.streak
	f.last_fight_week = p.last_week
	f.rest_until = p.ready
	f.titles_won = p.crowned
	f.title_defenses = defenses_of(p.id) if p.crowned > 0 else 0
	f.record = {"w": p.rec[Pug.W], "l": p.rec[Pug.L], "d": p.rec[Pug.D], "nc": 0, "ko_w": p.rec[Pug.KW], "ko_l": p.rec[Pug.KL],
		"sub_w": 0, "sub_l": 0, "dec_w": p.rec[Pug.W] - p.rec[Pug.KW], "dec_l": p.rec[Pug.L] - p.rec[Pug.KL]}
	# Quem ainda não estreou no profissional mostra o cartel do amador.
	if p.debut == 0 and p.fights() == 0 and p.ama[0] + p.ama[1] > 0:
		f.record.w = p.ama[0]
		f.record.l = p.ama[1]
		f.record.dec_w = p.ama[0]
		f.record.dec_l = p.ama[1]


# ---------------------------------------------------------------- dinheiro e diário

func pay(amount: int, key: String, extra: String = "") -> void:
	if amount == 0:
		return
	balance += amount
	ledger.push_front([w.week, amount, key, extra, balance])
	if ledger.size() > LEDGER_LIMIT:
		ledger.pop_back()


## Página do diário da carreira: o que aconteceu, para reler no fim.
func note(key: String, args: Dictionary = {}, weight: int = 1) -> void:
	diary.push_front([w.week, key, args, weight])
	if diary.size() > DIARY_LIMIT:
		for i in range(diary.size() - 1, 40, -1):
			if int(diary[i][3]) <= 1:
				diary.remove_at(i)
				return
		diary.pop_back()


# ---------------------------------------------------------------- contrato e camp

func bout_of(id: int) -> Dictionary:
	for b: Dictionary in bouts:
		if int(b.a) == id:
			return b
	return {}


func seal(deal: Dictionary) -> bool:
	var p := pug(deal.a)
	var q := pug(deal.b)
	if p == null or q == null or p.booked or q.booked or q.gone:
		return false
	deal.week = w.week + int(deal.lead)
	p.booked = true
	q.booked = true
	bouts.append(deal)
	offers = offers.filter(func(o: Dictionary) -> bool: return int(o.a) != p.id)
	var c := take(p.id)
	c.leitura = 0.0
	c.camp = Prep.open(int(deal.lead), advice(p, q).focus, c, float(DIVISIONS[deal.d][2]))
	_blob.clear()
	return true


func still_on(o: Dictionary) -> bool:
	var q := pug(int(o.b))
	return pug(int(o.a)) != null and q != null and not q.gone and not q.booked


## Luta que caiu antes da hora: solta os dois e avisa.
func drop(deal: Dictionary, weeks_out: int = 0) -> void:
	bouts.erase(deal)
	for id: int in [deal.a, deal.b]:
		var p := pug(id)
		if p != null:
			p.booked = false
	if weeks_out > 0 and pug(deal.a) != null:
		pug(deal.a).ready = w.week + weeks_out
	if cards.has(deal.a):
		cards[deal.a].camp = {}


## O plano que o treinador sugere olhando os dois boxeadores.
func advice(p: Pug, q: Pug) -> Dictionary:
	var focus := "jab"
	var why := "parelho"
	if p.reach - q.reach >= 5 and p.a("movimentacao") + 7.0 >= q.a("movimentacao"):
		why = "alcance"
	elif q.style == "pressao":
		focus = "contra"
		why = "pressao"
	elif q.a("cardio") < p.a("cardio") - 3.0:
		focus = "tronco"
		why = "folego"
	elif q.reach - p.reach >= 5 or q.style == "distancia":
		focus = "curta"
		why = "encurtar"
	elif q.punch() > 7.0:
		focus = "escudo"
		why = "mao_pesada"
	elif q.a("velocidade") < p.a("velocidade") - 4.0:
		focus = "rapidez"
		why = "lento"
	return {"focus": focus, "why": why, "plan": Prep.FOCUS[focus][2]}


## Semana de um boxeador do jogador. Devolve o que aconteceu e pede atenção.
func _card_week(id: int) -> Array:
	var p := pug(id)
	var c := card(id)
	var out: Array = []
	Clinic.heal(c)
	var camp: Dictionary = c.camp
	if camp.is_empty() or int(camp.done) >= int(camp.weeks):
		if camp.is_empty():
			Prep.idle(c, float(p.temper[0]) / 100.0 * 0.6 + float(c.get("effort", 0.5)) * 0.6)
			c.kg = lerpf(float(c.kg), walk_kg(p), 0.3)
			study(p, c, "tecnica", 0.08 + float(c.get("effort", 0.5)) * 0.28, String(c.get("drill", "jab")))
	else:
		var kind := String((camp.plan as Array)[int(camp.done)])
		var got := Prep.week(c, camp, kind, teach(id), 0.82 + p.temper[0] * 0.0026)
		study(p, c, kind, float(got.use), String(camp.focus))
		(camp.get_or_add("trail", []) as Array).append(roundi(float(c.load)))
		if kind == "sparring" and w.rng.randf() < 0.022 + maxf(0.0, float(c.load) - 50.0) * 0.0012 + maxf(c.scar[0], c.scar[1]) * 0.0006:
			out.append({"kind": "treino_lesao", "id": id, "what": "sobrancelha" if w.rng.randf() < 0.55 else ("mao" if w.rng.randf() < 0.6 else "costela"), "weeks": w.rng.randi_range(4, 9)})
	if posmod(w.week, 4) == 0:
		_month_of(p, c)
	return out


func _month_of(p: Pug, c: Dictionary) -> void:
	var years := p.age(w.week)
	if years < p.peak + 2.5:
		# Parte do crescimento vem do corpo e da idade; o resto é treino e luta.
		var goal := _growth(p, years) - 7.0
		if goal > p.skill:
			p.skill += minf(0.16, (goal - p.skill) * 0.045)
	else:
		p.wear = float(c.head) * 0.7
		grow(p, 0.9 - float(c.gas) * 0.002)
	p.fame = maxf(1.0, p.fame - fade(p.fame))


## Treino que fica: soma no atributo enquanto há espaço até o teto do boxeador.
func study(p: Pug, c: Dictionary, kind: String, use: float, focus: String) -> void:
	var jobs := {}
	match kind:
		"tecnica":
			for key: String in Prep.FOCUS[focus][0]:
				jobs[key] = 0.44
		"sparring": jobs = {"defesa": 0.2, "velocidade": 0.15, "coracao": 0.12, "qi": 0.13}
		"fisico": jobs = {"cardio": 0.3, "forca": 0.2, "potencia": 0.08}
		"estudo": jobs = {"qi": 0.22}
	var years := p.age(w.week)
	var youth := 1.2 if years < 23.0 else (1.0 if years < 30.0 else (0.6 if years < 34.0 else 0.25))
	var craft := 0.6 + teach(p.id) * 0.8
	for key: String in jobs:
		var room := clampf((p.pot + 11.0 - p.a(key)) / 24.0, 0.05, 1.0)
		var gain := float(jobs[key]) * use * youth * craft * room
		p.train(key, gain)
		c.growth[key] = float(c.growth.get(key, 0.0)) + gain


# ---------------------------------------------------------------- mercado de lutas

## O que o telefone traz para um boxeador livre: o que o ranking dele permite, mais as
## lutas de construção. `reach` é o alcance dos contatos de quem cuida dele (1 a 5).
func market(p: Pug, reach: int, avoid: Array = [], wish: String = "") -> Array:
	var out: Array = []
	var taken := avoid.duplicate()
	var big := w.rng.randi_range(8, 11)
	var held := belts_of(p.id)
	if not held.is_empty():
		_champion_calls(p, held, out, taken, big)
		return out
	_title_calls(p, out, taken, big, reach)
	_minor_call(p, out, taken, 0.8 if wish == "cinturao" else 0.42)
	var small: Array = ["casa", "teste"] if p.streak >= 0 or p.fights() < 3 else ["casa", "casa"]
	if p.house < 0 or w.rng.randf() < 0.2 + reach * 0.06:
		small.append("estrada")
	if out.size() >= 2:
		small = small.slice(0, 1)
	if wish in ["casa", "teste", "estrada"]:
		small.erase(wish)
		small.push_front(wish)
	for kind: String in small:
		var lead := w.rng.randi_range(4, 6) if p.fights() < 8 else w.rng.randi_range(5, 9)
		if kind == "estrada":
			lead = w.rng.randi_range(2, 6)
		lead = maxi(lead, p.ready - w.week)
		var q := Deal.search(self, p, kind, lead, taken)
		if q != null:
			taken.append(q.id)
			out.append(Deal.make(self, p, q, kind, lead))
	return out


func _title_calls(p: Pug, out: Array, taken: Array, big: int, reach: int) -> void:
	var d := p.div
	for k in BODIES.size():
		if int(reign[d][k][R_RIVAL]) == p.id and int(belts[d][k]) != 0:
			var champ := pug(int(belts[d][k]))
			if champ != null and not champ.booked and champ.agent != MINE and not taken.has(champ.id):
				out.append(Deal.make(self, p, champ, "mundial", maxi(big, champ.ready - w.week), {"belts": belts_of(champ.id), "due": k, "side": "B"}))
				taken.append(champ.id)
	for k in BODIES.size():
		if not out.is_empty() or not (tops[d][k] as Array).has(p.id):
			continue
		var spot := (tops[d][k] as Array).find(p.id)
		var champ := pug(int(belts[d][k]))
		if int(belts[d][k]) == 0 and spot < 4 and not _staked(d, k):
			var q := _partner(d, k, p, 9)
			if q != null:
				out.append(Deal.make(self, p, q, "mundial", big, {"belts": [k], "vacant": true}))
				taken.append(q.id)
		elif champ != null and free_now(champ, big) and w.rng.randf() < 0.05 + p.fame * 0.0026 + reach * 0.02 + (0.05 if spot < 5 else 0.0):
			out.append(Deal.make(self, p, champ, "mundial", big, {"belts": belts_of(champ.id), "side": "B"}))
			taken.append(champ.id)
		elif spot < 5 and int(reign[d][k][R_RIVAL]) == 0 and w.rng.randf() < 0.3:
			var q := _partner(d, k, p, 8)
			if q != null:
				out.append(Deal.make(self, p, q, "eliminatoria", w.rng.randi_range(8, 10), {"elim": k}))
				taken.append(q.id)


func _champion_calls(p: Pug, held: Array, out: Array, taken: Array, big: int) -> void:
	var d := p.div
	for k: int in held:
		var r := pug(int(reign[d][k][R_RIVAL]))
		if r != null and not r.booked and r.agent != MINE:
			out.append(Deal.make(self, p, r, "obrigatoria", maxi(big, r.ready - w.week), {"belts": held.duplicate(), "due": k}))
			taken.append(r.id)
			break
	for k in BODIES.size():
		var other := pug(int(belts[d][k]))
		if other != null and other != p and free_now(other, 12) and not taken.has(other.id) and w.rng.randf() < 0.3 + p.fame * 0.003:
			var all := held.duplicate()
			all.append_array(belts_of(other.id))
			all.sort()
			out.append(Deal.make(self, p, other, "unificacao", maxi(big, other.ready - w.week), {"belts": all, "unify": true}))
			taken.append(other.id)
			break
	var pool: Array = []
	for id: int in tops[d][held[0]]:
		var q := pug(id)
		if q != null and free_now(q, big) and not taken.has(id) and foe_days(p, id) > 40:
			pool.append(q)
	# Uma defesa mais leve e uma que o público quer ver.
	pool.sort_custom(func(x: Pug, y: Pug) -> bool: return guess(x) < guess(y))
	if not pool.is_empty():
		out.append(Deal.make(self, p, pool[w.rng.randi_range(0, mini(3, pool.size() - 1))], "defesa", big, {"belts": held.duplicate()}))
		taken.append(int(out.back().b))
	pool.sort_custom(func(x: Pug, y: Pug) -> bool: return x.fame + x.rating > y.fame + y.rating)
	for q: Pug in pool:
		if not taken.has(q.id):
			out.append(Deal.make(self, p, q, "defesa", big, {"belts": held.duplicate()}))
			taken.append(q.id)
			break


func _partner(d: int, k: int, p: Pug, lead: int) -> Pug:
	for id: int in tops[d][k]:
		if id != p.id and free_now(pug(id), lead) and belts_of(id).is_empty() and foe_days(p, id) > 30:
			return pug(id)
	return null


## Cinturões de baixo: nacional, continental e internacional, na ordem da vida real.
func _minor_call(p: Pug, out: Array, taken: Array, odds: float) -> void:
	var n := p.fights()
	if n < 8 or p.rec[Pug.W] < p.rec[Pug.L] * 3 or w.rng.randf() > odds:
		return
	var own := minors_of(p.id)
	var wish: Array = ["%d:n:%s" % [p.div, p.nation]]
	if n >= 12:
		wish.append("%d:c:%d" % [p.div, Atlas.region(p.nation)])
	if n >= 14:
		wish.append("%d:i:%d" % [p.div, w.rng.randi_range(0, 3)])
	for key: String in wish:
		if own.has(key) and w.rng.randf() < 0.5:
			continue
		var level := minor_level(key)
		var holder := pug(int(minor.get(key, [0])[0])) if int(minor.get(key, [0])[0]) != 0 else null
		var q: Pug = null
		if own.has(key) or holder == null or holder == p:
			q = Deal.search(self, p, "cinturao", 7, taken, func(x: Pug) -> bool: return _minor_fits(key, x) and x.fights() >= 7 and x.rec[Pug.W] >= x.rec[Pug.L] * 1.5)
		elif free_now(holder, 8) and not taken.has(holder.id):
			q = holder
		if q != null:
			out.append(Deal.make(self, p, q, "cinturao", w.rng.randi_range(6, 8), {"minor": key, "minor_level": level}))
			taken.append(q.id)
			return


# ---------------------------------------------------------------- balança e ringue

## Dia da pesagem. Quem estoura paga multa e luta sem valer cinturão para si.
func weigh(deal: Dictionary) -> Dictionary:
	if deal.has("scale"):
		return deal.scale
	var c := take(deal.a)
	var s := Prep.scale(float(c.kg), float(DIVISIONS[deal.d][2]))
	s.foe_over = 0.0
	if float(DIVISIONS[deal.d][2]) > 0.0 and w.rng.randf() < 0.025 + float(100 - pug(deal.b).temper[0]) * 0.0005:
		s.foe_over = snappedf(w.rng.randf_range(0.2, 1.9), 0.1)
	deal.scale = s
	if float(s.over) > 0.0:
		deal.fine = 0.2
	if float(s.foe_over) > 0.0:
		# A multa de quem estourou vai para o bolso de quem bateu o peso.
		deal.gift = Purse.tidy(int(deal.foe) * 0.2)
	return s


## O rival passou do peso: aceitar a multa dele e lutar assim mesmo ou ir para casa. Campeão que estoura perde o
## cinturão ali, na balança, e só quem bateu o peso pode sair com ele.
func take_heavy(deal: Dictionary, go: bool) -> void:
	deal.heavy = true
	for k: int in deal.belts:
		if int(belts[deal.d][k]) == int(deal.b):
			vacate(int(deal.d), k, "balanca")
	if go:
		deal.purse = int(deal.purse) + int(deal.get("gift", 0))
	else:
		drop(deal, 2)


func stage_name(deal: Dictionary) -> String:
	if not (deal.belts as Array).is_empty():
		return "mandatory" if deal.has("due") else "title"
	if int(deal.elim) >= 0:
		return "eliminator"
	return "title" if String(deal.minor) != "" else "ranked"


## Transforma o contrato na luta que a tela do ringue conhece.
func stage(deal: Dictionary) -> Dictionary:
	var p := pug(deal.a)
	var q := pug(deal.b)
	var c := take(p.id)
	var s := weigh(deal)
	var tip := advice(p, q)
	var red := figure(p.id).to_dict().duplicate(true)
	var blue := figure(q.id).to_dict().duplicate(true)
	var camp: Dictionary = c.camp
	_lift(red, Prep.night(c, camp if not camp.is_empty() else {"done": 0, "focus": "jab"}, s))
	_lift(red, marks_for(p, q, deal))
	_lift(blue, _foe_night(deal, q))
	if float(s.night) > 0.0:
		red.look.body_kg = snappedf(float(s.night), 0.1)
	var ranks: Array = [rank_of(p.id), rank_of(q.id)]
	var stakes: Array = deal.belts
	if stakes.is_empty() and String(deal.minor) != "":
		var holder := int(minor.get(deal.minor, [0])[0])
		ranks = [0 if holder == p.id else maxi(1, ranks[0]), 0 if holder == q.id else maxi(1, ranks[1])]
	pending = {"a": p.id, "b": q.id, "div": int(deal.d), "rounds": int(deal.rounds), "title": not stakes.is_empty() or String(deal.minor) != "",
		"week": w.week, "gross": int(deal.purse), "venue": String(Atlas.CITIES[deal.city][0]), "corner": true, "pro": int(deal.get("ama", 0)) == 0,
		"stage": stage_name(deal), "contract": "vitoria" if int(deal.win) > 0 else "garantia", "camp": "normal", "weeks": int(deal.lead),
		"cost": 0, "gym_cost": 0, "win_bonus": int(deal.win), "rest": 0, "ranks": ranks, "belts": stakes.duplicate(), "unify": deal.has("unify"),
		"seed": int(w.rng.randi()), "plans": [], "red": red, "blue": blue, "deal": deal, "home": int(deal.home), "advance": 0, "risk": stop_rate(int(deal.d), int(deal.rounds)),
		"fatigue": clampi(roundi(float(c.load) * 0.07), 0, 7),
		"prep": {"drill": "jab", "finish": "timing", "staff": "gym", "plan": String(deal.get("plan", tip.plan)), "policy": String(deal.get("policy", "coach"))}}
	return pending


static func _lift(sheet: Dictionary, boost: Dictionary) -> void:
	for key: String in boost:
		var ix := Fighter.ATTRS.find(key)
		if ix >= 0:
			sheet.attrs[ix] = clampf(float(sheet.attrs[ix]) + float(boost[key]), 25.0, 99.0)


## O outro lado também treinou, viajou ou aceitou em cima da hora.
func _foe_night(deal: Dictionary, q: Pug) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(deal.id) * 7919 + w.seed
	var form := rng.randfn(0.0, 1.9) + (q.temper[0] - 50) * 0.02
	var out := {"cardio": form * 1.2, "velocidade": form * 0.6, "maos": form * 0.6, "defesa": form * 0.5, "qi": form * 0.4}
	if deal.side == "A" and bool(deal.short):
		out.cardio = float(out.cardio) - 4.0
		out.velocidade = float(out.velocidade) - 1.5
	if bool(deal.terms.rehyd):
		out.forca = -3.0
		out.potencia = -2.0
	if deal.has("heavy"):
		out.forca = float(out.get("forca", 0.0)) + 2.0
		out.potencia = float(out.get("potencia", 0.0)) + 1.5
	if int(deal.home) < 0:
		out.coracao = 3.0
		out.qi = float(out.qi) + 1.0
	return out


## O que a casa, o ringue e as marcas da carreira somam contra este rival.
func marks_for(p: Pug, q: Pug, deal: Dictionary) -> Dictionary:
	var out := {}
	var c := card(p.id)
	for key: String in c.get("marks", []):
		if key == "canhotos" and not q.left or key == "estrada" and int(deal.home) >= 0:
			continue
		for attr: String in MARKS[key][1]:
			out[attr] = float(out.get(attr, 0.0)) + float(MARKS[key][1][attr])
	if int(deal.home) > 0:
		out.coracao = float(out.get("coracao", 0.0)) + 3.0
		out.qi = float(out.get("qi", 0.0)) + 1.0
	match String(deal.terms.ring):
		"grande": out.movimentacao = float(out.get("movimentacao", 0.0)) + 2.0
		"pequeno": out.forca = float(out.get("forca", 0.0)) + 2.0
	return out


func open_match(row: Dictionary):
	var engine := Match.new()
	engine.setup(Fighter.from_dict(row.red.duplicate(true)), Fighter.from_dict(row.blue.duplicate(true)), row.rounds, row.seed,
		{"corner": true, "pro": bool(row.get("pro", true)), "home": int(row.get("home", 0)), "risk": float(row.get("risk", 1.0)), "played": row.get("played", []),
			"gloves": 12 if not bool(row.get("pro", true)) else (10 if int(row.div) in [3, 4, 5, 16, 17, 18] else 8)})
	_ring = engine
	return engine


## A luta inteira sem passar pelo ringue: o canto segue o plano combinado com o treinador. Os rounds que já foram
## lutados continuam como foram.
func play_out(row: Dictionary) -> Array:
	var engine = open_match(row)
	var plans: Array = []
	for pair: Array in row.plans:
		if engine.result.is_empty():
			plans.append(engine.run_round(pair[0], pair[1]).plans)
	while engine.result.is_empty():
		plans.append(engine.run_round(Camp.next_order(row.prep, engine), "").plans)
	return [engine.result, plans]


## Quanto o motor precisa subir ou descer as paradas para a categoria e o tamanho da luta
## ficarem com a taxa de nocaute da vida real.
static func stop_rate(d: int, rounds: int) -> float:
	var engine := {3: 0.11, 4: 0.154, 6: 0.24, 8: 0.295, 10: 0.423, 12: 0.49}
	return clampf(Quick.STOPS[d] * float(Quick.LENGTH.get(rounds, 0.9)) / float(engine.get(rounds, 0.42)) * (1.0 if not fem(d) else 1.25), 0.3, 2.6)


func finish(outcome: Dictionary, plans: Array) -> Dictionary:
	if pending.is_empty() or outcome.is_empty():
		return {}
	var row := pending
	pending = {}
	row.plans = plans.duplicate(true)
	row.result = outcome.duplicate(true)
	_close(row, _charted(outcome))
	flags["depois"] = true
	return row


## O resultado com o laudo de quem acabou de sair do ringue.
func _charted(outcome: Dictionary) -> Dictionary:
	if _ring == null or not is_same(_ring.result, outcome):
		return outcome
	var full := outcome.duplicate()
	full.health = _ring.health()
	_ring = null
	return full


## Fecha a noite: mundo, cinturões, dinheiro, clínica, fama e o que ela ensinou.
func _close(row: Dictionary, outcome: Dictionary) -> void:
	var deal: Dictionary = row.deal
	var p := pug(deal.a)
	var q := pug(deal.b)
	var c := take(p.id)
	var side := int(outcome.winner)
	var won := side == 0
	var d := int(deal.d)
	var old: Array = (belts[d] as Array).duplicate()
	var fame := p.fame
	var skill := p.skill
	var rank := rank_of(p.id)
	p.booked = false
	q.booked = false
	bouts.erase(deal)
	var item := settle(deal, [side, int(METHODS.get(String(outcome.method), 0)), int(outcome.round)])
	for x: Array in [[p, "over", won], [q, "foe_over", side == 1]]:
		if bool(x[2]) and float(deal.get("scale", {}).get(x[1], 0.0)) > 0.0:
			for k: int in deal.belts:
				if int(belts[d][k]) == int(x[0].id):
					vacate(d, k, "balanca")
	_rank(d)
	row.took = []
	for k: int in deal.belts:
		if int(belts[d][k]) != int(old[k]) and int(belts[d][k]) != 0:
			row.took.append(k)
	row.stripped = []
	row.held = [belts_of(p.id), belts_of(q.id)]
	row.after = [rank_of(p.id), rank_of(q.id)]
	var slip := Purse.slip(deal, won, _terms(p, deal))
	row.cost = int(slip.gross) - int(slip.net)
	row.bonus = int(deal.win) if won else 0
	row.net = int(slip.net)
	if row.has("press"):
		Talk.settle(row, outcome, figure(p.id))
		p.fame = clampf(p.fame + (4.0 if row.press.get("kept", false) else (-2.0 if row.press.k == "prometer" else 0.0)), 1.0, 100.0)
	var health := Clinic.report(outcome, 0, int(deal.rounds), c, p.age(w.week), w.rng)
	p.ready = w.week + int(health.rest)
	c.out = p.ready
	c.cond = clampf(100.0 - float(health.damage) * 70.0 - int(outcome.round) * 2.0, 15.0, 95.0)
	c.load = clampf(float(c.load) + 14.0 + int(outcome.round) * 1.6, 0.0, 100.0)
	c.hurt = health.found
	c.camp = {}
	c.moral = clampf(float(c.moral) + (13.0 if won else (-3.0 if side < 0 else (-17.0 if health.stopped else -12.0))), 5.0, 100.0)
	_learn(p, q, c, outcome, won)
	var fresh := _feats(p, q, c, deal, outcome, won)
	c.best = mini(int(c.best), rank_of(p.id))
	last = {"deal": deal, "item": item, "slip": slip, "health": health, "rank": [rank, rank_of(p.id)], "fame": [snappedf(fame, 0.1), snappedf(p.fame, 0.1)],
		"skill": [snappedf(skill, 0.1), snappedf(p.skill, 0.1)], "growth": (c.growth as Dictionary).duplicate(), "marks": fresh, "took": row.took,
		"won": won, "side": side, "method": String(outcome.method), "round": int(outcome.round), "cards": outcome.get("cards", []), "week": w.week,
		"stats": outcome.get("stats", []), "held": row.held[0]}
	c.growth = {}
	_blob.clear()
	_after_bout(p, q, deal, row)


## Cada carreira completa: o boxeador recebe tudo, o empresário só a parte dele.
func _terms(_p: Pug, _deal: Dictionary) -> Dictionary:
	return {}


func _after_bout(_p: Pug, _q: Pug, _deal: Dictionary, _row: Dictionary) -> void:
	pass


## Luta dura ensina mais que luta fácil; derrota ensina, mas cobra.
func _learn(p: Pug, q: Pug, c: Dictionary, outcome: Dictionary, won: bool) -> void:
	var gap := q.skill - p.skill
	var lesson := clampf(0.35 + gap * 0.05, 0.05, 1.1) * clampf(int(outcome.round) / 8.0, 0.3, 1.2)
	var years := p.age(w.week)
	lesson *= 1.0 if years < 28.0 else (0.6 if years < 32.0 else 0.25)
	p.train("qi", lesson * 1.1)
	p.train("defesa", lesson * 0.7)
	p.train("coracao", lesson * 0.8)
	if gap > 1.0 and years < 29.0:
		p.pot = minf(95.0, p.pot + lesson * (0.5 if won else 0.25))
	c.growth.qi = float(c.growth.get("qi", 0.0)) + lesson * 1.1
	c.growth.defesa = float(c.growth.get("defesa", 0.0)) + lesson * 0.7


func _feats(p: Pug, q: Pug, c: Dictionary, deal: Dictionary, outcome: Dictionary, won: bool) -> Array:
	var f: Dictionary = c.feats
	var stats: Dictionary = (outcome.get("stats", [{}, {}]) as Array)[0]
	var add := {"canhotos": int(q.left), "finalizador": int(won and String(outcome.method) in ["KO", "TKO"]), "maratona": int(int(outcome.round) >= 10),
		"coracao": int(won and int((outcome.get("stats", [{}, {}]) as Array)[1].get("kd", 0)) > 0), "contragolpe": int(stats.get("counters", 0)),
		"tronco": int(stats.get("body", 0)), "volume": int(stats.get("landed", 0)), "estrada": int(won and int(deal.home) < 0),
		"estudioso": int(float(c.leitura) >= 78.0), "escola": int(won and float((outcome.get("damage", [1.0, 1.0]) as Array)[0]) < 0.12 and int(outcome.round) >= 6),
		"pressao": int(stats.get("pressure", 0)), "queda": int(stats.get("kd", 0))}
	var out: Array = []
	for key: String in add:
		f[key] = int(f.get(key, 0)) + int(add[key])
		if int(f[key]) >= int(MARKS[key][0]) and not (c.marks as Array).has(key):
			(c.marks as Array).append(key)
			out.append(key)
	return out


## Últimas lutas de alguém no formato que a entrevista e as telas antigas esperam.
func recent(d: int, id: int = 0, count: int = 5) -> Array:
	var out: Array = []
	if id == 0:
		for r: Dictionary in results:
			if int(r.d) == d and out.size() < count:
				out.append(r)
		return out
	for b: Dictionary in past(id, count):
		out.append({"a": id, "b": b.foe, "winner": 0 if b.res > 0 else (1 if b.res < 0 else -1), "week": b.week, "method": METHODS.keys()[b.method], "round": b.round})
	return out


## Passado completo de um boxeador, da luta mais nova para a mais antiga.
func past(id: int, count: int = 999) -> Array:
	var out: Array = []
	var p := pug(id)
	if p == null:
		return out
	var i := p.tape.size() - Pug.STRIDE
	while i >= 0 and out.size() < count:
		var b := Pug.read(p.tape[i + Pug.B_CODE])
		b.week = p.tape[i + Pug.B_WEEK]
		b.foe = p.tape[i + Pug.B_FOE]
		b.rec = p.tape[i + Pug.B_REC]
		b.city = p.tape[i + Pug.B_CITY]
		out.append(b)
		i -= Pug.STRIDE
	return out


# ---------------------------------------------------------------- arquivo

func _mine() -> Dictionary:
	return {}


func _load_mine(_d: Dictionary) -> void:
	pass


func tick() -> void:
	super.tick()
	_blob.clear()
	# Proposta morre se o outro lado se aposentou, mudou de categoria ou fechou outra luta.
	offers = offers.filter(func(o: Dictionary) -> bool: return still_on(o))
	if posmod(w.week, 26) == 0:
		prune()


## Solta os nomes de quem já ninguém cita, para o arquivo não crescer para sempre.
func prune() -> void:
	var keep := {}
	for id: int in pugs:
		var t: PackedInt32Array = pugs[id].tape
		for i in range(Pug.B_FOE, t.size(), Pug.STRIDE):
			keep[t[i]] = true
	for d in lineage.size():
		for k in BODIES.size():
			for r: Array in lineage[d][k]:
				keep[int(r[0])] = true
	for h: Array in hall:
		keep[int(h[0])] = true
	for list: Array in [results, feed]:
		for item: Dictionary in list:
			for id: int in item.get("ids", [item.get("a", 0), item.get("b", 0)]):
				keep[id] = true
	for id: int in names.keys():
		if not keep.has(id) and not flags.get("nomes", []).has(id):
			names.erase(id)


func _world_bytes() -> PackedByteArray:
	if _blob.is_empty():
		var list: Array = []
		for id: int in pugs:
			list.append(pugs[id].to_list())
		var raw := var_to_bytes([list, belts, reign, lineage, minor, agenda, results, names, hall, feed, tops, before, order])
		_blob_size = raw.size()
		_blob = raw.compress(FileAccess.COMPRESSION_ZSTD)
	return _blob


func pack() -> PackedByteArray:
	if int(hero.get("id", 0)) != 0 and w.fighters.has(hero.id):
		hero = w.fighters[hero.id].to_dict().duplicate(true)
	var head := {"mode": mode, "home": home, "seed": w.seed, "rng": w.rng.state, "week": w.week, "next": w.next_id, "player": player, "balance": balance,
		"cards": cards, "hero": hero, "bouts": bouts, "offers": offers, "ledger": ledger, "diary": diary, "coaches": coaches, "flags": flags,
		"year": year, "last": last, "opening": opening, "pending": pending, "mine": _mine()}
	var world := _world_bytes()
	return var_to_bytes([head, world, _blob_size])


static func read_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var raw := FileAccess.get_file_as_bytes(path)
	if raw.size() < 40 or raw.slice(0, 4).get_string_from_ascii() != MAGIC or raw.slice(4, 36) != _digest(raw.slice(36)):
		return {}
	var all: Variant = bytes_to_var(raw.slice(36))
	if not all is Array or all.size() != 3 or not all[0] is Dictionary or not all[1] is PackedByteArray or not all[2] is int or all[2] < 64 or all[2] > WORLD_LIMIT:
		return {}
	var world: Variant = bytes_to_var((all[1] as PackedByteArray).decompress(all[2], FileAccess.COMPRESSION_ZSTD))
	if not world is Array or world.size() != 13 or not world[0] is Array:
		return {}
	for v: Variant in world[0]:
		if not Pug.valid(v):
			return {}
	for i in [1, 2, 3, 5, 6, 8, 9, 10, 11, 12]:
		if not world[i] is Array:
			return {}
	if not world[4] is Dictionary or not world[7] is Dictionary or world[1].size() != DIVISIONS.size():
		return {}
	var head: Dictionary = all[0]
	for key: String in ["seed", "rng", "week", "next", "player", "balance"]:
		if not head.get(key) is int:
			return {}
	for key: String in ["cards", "hero", "flags", "year", "last", "pending", "mine"]:
		if not head.get(key) is Dictionary:
			return {}
	for key: String in ["bouts", "offers", "ledger", "diary", "coaches"]:
		if not head.get(key) is Array:
			return {}
	head.world = world
	return head


func save(path: String = PATH) -> bool:
	if player == 0 and mode == "boxeador":
		return false
	var body := pack()
	var tmp := path + ".tmp"
	var raw := MAGIC.to_ascii_buffer()
	raw.append_array(_digest(body))
	raw.append_array(body)
	if not _write(tmp, raw) or FileAccess.get_file_as_bytes(tmp) != raw:
		return false
	if FileAccess.file_exists(path):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path + ".bak"))
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path)) == OK


func restore(path: String = PATH, backup: bool = true) -> bool:
	var head := read_file(path)
	loaded_backup = false
	if head.is_empty() and backup:
		head = read_file(path + ".bak")
		loaded_backup = not head.is_empty()
	if head.is_empty():
		return false
	load_head(head)
	return true


func load_head(head: Dictionary) -> void:
	w = GameWorld.new()
	w.seed = head.seed
	w.rng.seed = head.seed
	w.rng.state = head.rng
	w.week = head.week
	w.next_id = head.next
	mode = head.mode
	home = head.home
	player = head.player
	balance = head.balance
	cards = head.cards
	hero = head.hero
	bouts = head.bouts
	offers = head.offers
	ledger = head.ledger
	diary = head.diary
	coaches = head.coaches
	flags = head.flags
	year = head.year
	last = head.last
	opening = head.opening
	pending = head.pending
	var world: Array = head.world
	pugs = {}
	place = {}
	rows = []
	crowns = []
	for d in DIVISIONS.size():
		rows.append([])
		crowns.append(0)
	for v: Array in world[0]:
		var p := Pug.new()
		p.from_list(v)
		_enter(p)
	belts = world[1]
	reign = world[2]
	lineage = world[3]
	minor = world[4]
	agenda = world[5]
	results = world[6]
	names = world[7]
	hall = world[8]
	feed = world[9]
	tops = world[10]
	before = world[11]
	order = world[12]
	for d in DIVISIONS.size():
		for i in order[d].size():
			if pugs.has(order[d][i]):
				place[order[d][i]] = i
		_crown_head(d)
	# O contrato da luta aberta é o mesmo objeto da lista; o arquivo guarda duas cópias.
	if pending.has("deal"):
		for b: Dictionary in bouts:
			if int(b.id) == int(pending.deal.id):
				pending.deal = b
	_load_mine(head.mine)
