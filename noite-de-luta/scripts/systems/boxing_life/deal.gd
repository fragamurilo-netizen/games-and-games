extends RefCounted
## Propostas de luta e a conversa até a assinatura. Cada proposta nasce de alguém que
## existe no mundo, com promotora, cidade, bolsa e prazo; negociar gasta a paciência dela.

const Pug := preload("res://scripts/systems/boxing_life/pug.gd")
const Atlas := preload("res://scripts/systems/boxing_life/atlas.gd")
const Purse := preload("res://scripts/systems/boxing_life/purse.gd")

const KINDS: Array[String] = ["casa", "teste", "estrada", "cinturao", "eliminatoria", "mundial", "defesa", "obrigatoria", "unificacao", "revanche", "rival"]
## O que dá para pedir e quanto cada pedido pesa para o outro lado.
const ASKS := {"bolsa": 0.32, "vitoria": 0.16, "casa": 0.4, "prazo": 0.14, "revanche": 0.24, "hidratacao": 0.22, "ringue": 0.1}


static func rounds_for(p: Pug, fem: bool) -> int:
	var n := p.fights()
	var r := 4 if n < 4 else (6 if n < 8 else (8 if n < 13 else 10))
	return mini(r, 8) if fem and n < 11 else r


## Diferença de nível que cada tipo de proposta procura (positivo = adversário mais fraco).
static func gap_for(kind: String, n: int) -> Vector2:
	match kind:
		"casa":
			return Vector2(13, 23) if n < 6 else (Vector2(8, 17) if n < 12 else (Vector2(5, 13) if n < 20 else Vector2(3, 10)))
		"teste":
			return Vector2(3, 10) if n < 6 else (Vector2(0, 7) if n < 14 else Vector2(-2, 5))
		"estrada":
			return Vector2(-7, 2) if n < 10 else Vector2(-9, 0)
		"cinturao":
			return Vector2(-4, 9)
	return Vector2(-12, 12)


## Procura no mundo quem serve para a proposta. Devolve null se ninguém está livre.
static func search(l, p: Pug, kind: String, lead: int, taken: Array = [], test: Callable = Callable()) -> Pug:
	var range_kg := gap_for(kind, p.fights())
	var me: float = l.guess(p)
	var pool: Array = []
	var lists: Array = [l.rows[p.div]]
	if p.fights() < 14 and kind == "casa":
		var ladder: Array = l.ladder_of(p.div)
		var at := ladder.find(p.div)
		if at > 0:
			lists.append(l.rows[ladder[at - 1]])
		if at < ladder.size() - 1:
			lists.append(l.rows[ladder[at + 1]])
	for list: Array in lists:
		for q: Pug in list:
			if q == p or taken.has(q.id) or not l.free_now(q, lead) or not l.belts_of(q.id).is_empty() or l.foe_days(p, q.id) < 40:
				continue
			if q.role == Pug.STAR and q.fights() < 12 and kind in ["casa", "teste"]:
				continue
			if test.is_valid() and not test.call(q):
				continue
			var easy: float = me - l.guess(q)
			var miss := 0.0
			if easy < range_kg.x:
				miss = (range_kg.x - easy) * 1.5
			elif easy > range_kg.y:
				miss = easy - range_kg.y
			if p.fights() < 8 and q.fights() > 25 and q.rec[Pug.W] > q.rec[Pug.L]:
				miss += 6.0
			if q.nation == p.nation:
				miss -= 1.0
			if miss < 9.0:
				pool.append([q, 1.0 / (1.0 + maxf(0.0, miss) * 0.8) + q.fame * 0.004])
	if pool.is_empty():
		return null
	var weights: Array = []
	for item: Array in pool:
		weights.append(item[1])
	return pool[RngUtil.weighted_index(l.w.rng, weights)][0]


## Monta a proposta. `more` sobrescreve qualquer campo (cinturões, mando, cidade, prazo).
static func make(l, p: Pug, q: Pug, kind: String, lead: int, more: Dictionary = {}) -> Dictionary:
	var rng: RandomNumberGenerator = l.w.rng
	var world := kind in ["mundial", "defesa", "obrigatoria", "unificacao", "eliminatoria"]
	var fem: bool = l.fem(p.div)
	var rounds := rounds_for(p, fem)
	if world:
		rounds = int(l.DIVISIONS[p.div][3])
	elif kind == "cinturao":
		rounds = 10
	elif kind in ["estrada", "revanche", "rival"]:
		# Fora de casa a luta cresce no máximo um degrau: ninguém pula de 4 para 10 rounds.
		rounds = maxi(rounds, mini(rounds + 2, rounds_for(q, fem)))
	var away := kind == "estrada"
	var house := p.house
	if away or house < 0:
		house = q.house if away and q.house >= 0 else pick_house(l, p, 2 if p.fights() < 12 else 4)
	var h: Array = Atlas.HOUSES[house]
	var nation: String = q.nation if away else (p.nation if rng.randf() < (0.85 if p.fights() < 15 else 0.55) else String(h[Atlas.H_NATION]))
	var size := 1 if rounds <= 6 else (2 if rounds == 8 else 3)
	if world:
		size = 5
		nation = String(h[Atlas.H_NATION]) if rng.randf() < 0.6 else (q.nation if kind in ["mundial"] else p.nation)
	var deal := {"id": l.w.new_id(), "kind": kind, "a": p.id, "b": q.id, "d": p.div, "rounds": rounds, "lead": lead, "week": 0,
		"house": house, "city": Atlas.city_of(rng, nation, size), "home": 0, "belts": [], "minor": "", "minor_level": 0, "elim": -1,
		"purse": 0, "win": 0, "foe": 0, "until": l.w.week + 2, "patience": 2 + int(float(h[Atlas.H_WORD]) * 2.0 + rng.randf()),
		"asked": [], "side": "B" if away else "A", "short": lead <= 3,
		"terms": {"rematch": false, "rehyd": false, "ring": "", "split": 0.0}, "mine": true}
	deal.merge(more, true)
	set_home(l, deal)
	price(l, p, q, deal)
	return deal


static func pick_house(l, p: Pug, top: int) -> int:
	var near: Array = Atlas.houses_in(Atlas.region(p.nation))
	var weights: Array = []
	for h: int in near:
		var size := int(Atlas.HOUSES[h][Atlas.H_SIZE])
		weights.append((4.0 if Atlas.HOUSES[h][Atlas.H_NATION] == p.nation else 1.0) * (1.0 if size <= top else 0.15))
	return int(near[maxi(0, RngUtil.weighted_index(l.w.rng, weights))])


static func set_home(l, deal: Dictionary) -> void:
	var p: Pug = l.pug(deal.a)
	var q: Pug = l.pug(deal.b)
	var land := String(Atlas.CITIES[deal.city][1])
	deal.home = int(land == p.nation) - int(land == q.nation)
	if deal.home == 0 and land != p.nation:
		deal.home = int(Atlas.region(land) == Atlas.region(p.nation)) - int(Atlas.region(land) == Atlas.region(q.nation))


static func price(l, p: Pug, q: Pug, deal: Dictionary) -> void:
	var pay := float(Atlas.HOUSES[deal.house][Atlas.H_PAY])
	var mine: int = l.rank_of(p.id)
	var his: int = l.rank_of(q.id)
	var kinds: Array = ["", ""]
	match String(deal.kind):
		"mundial": kinds = ["vago", "vago"] if deal.get("vacant", false) else ["desafio", "campeao"]
		"defesa", "obrigatoria": kinds = ["campeao", "desafio"]
		"unificacao": kinds = ["campeao", "campeao"]
		"eliminatoria": kinds = ["eliminatoria", "eliminatoria"]
	var heat := p.fame * 0.65 + q.fame * 0.35
	var gross := Purse.base(p.div, int(deal.rounds), mine, heat, kinds[0], p.nation, pay)
	match String(deal.kind):
		"casa": gross = Purse.tidy(gross * 0.9)
		"teste": gross = Purse.tidy(gross * 1.2)
		"estrada": gross = Purse.tidy(maxf(gross * 1.5, Purse.base(p.div, int(deal.rounds), his, q.fame, "", q.nation, pay) * 0.55) * (1.25 if deal.short else 1.0))
		"cinturao": gross = Purse.tidy(gross * (1.15 + 0.15 * int(deal.minor_level)))
		"rival": gross = Purse.tidy(gross * 1.7)
		"revanche": gross = Purse.tidy(gross * 1.3)
	deal.purse = gross
	deal.foe = Purse.base(p.div, int(deal.rounds), his, q.fame * 0.65 + p.fame * 0.35, kinds[1], q.nation, pay)


## Quanto o nosso lado pode exigir, de 0 a 1.
static func leverage(l, p: Pug, deal: Dictionary, skill: float) -> float:
	var q: Pug = l.pug(deal.b)
	var v := 0.42 + clampf((p.fame - q.fame) * 0.007, -0.25, 0.25) + (0.1 if deal.side == "A" else -0.06)
	v += skill * 0.24
	v += 0.16 if bool(deal.short) else 0.0
	v += 0.1 if deal.kind in ["defesa", "unificacao"] else (-0.12 if deal.kind == "mundial" else 0.0)
	return clampf(v - (deal.asked as Array).size() * 0.11, 0.05, 0.95)


static func allowed(l, p: Pug, deal: Dictionary, ask: String) -> bool:
	if (deal.asked as Array).has(ask) and ask != "bolsa":
		return false
	match ask:
		"casa": return int(deal.home) < 1
		"prazo": return int(deal.lead) <= 7
		"revanche": return deal.kind in ["mundial", "defesa", "unificacao", "teste", "rival", "cinturao", "eliminatoria"]
		"hidratacao": return float(l.DIVISIONS[p.div][2]) > 0.0 and int(deal.rounds) >= 10
		"ringue": return int(deal.rounds) >= 8
		"vitoria": return int(deal.win) == 0
	return true


static func chance(l, p: Pug, deal: Dictionary, ask: String, skill: float) -> float:
	return clampf(leverage(l, p, deal, skill) + 0.34 - float(ASKS[ask]) * 1.15, 0.04, 0.97)


## Faz um pedido. Devolve "sim", "meio" (contraproposta), "nao" ou "fim" (foram embora).
static func ask(l, p: Pug, deal: Dictionary, what: String, skill: float) -> String:
	if not allowed(l, p, deal, what) or int(deal.patience) <= 0:
		return "nao"
	var rng: RandomNumberGenerator = l.w.rng
	var odds := chance(l, p, deal, what, skill)
	var roll := rng.randf()
	(deal.asked as Array).append(what)
	if roll < odds:
		_grant(l, p, deal, what, 1.0)
		return "sim"
	deal.patience = int(deal.patience) - 1
	if roll < odds + 0.22 and what in ["bolsa", "vitoria", "prazo"]:
		_grant(l, p, deal, what, 0.4)
		return "meio"
	return "fim" if int(deal.patience) <= 0 else "nao"


static func _grant(l, p: Pug, deal: Dictionary, what: String, part: float) -> void:
	var rng: RandomNumberGenerator = l.w.rng
	match what:
		"bolsa": deal.purse = Purse.tidy(int(deal.purse) * (1.0 + rng.randf_range(0.14, 0.26) * part))
		"vitoria": deal.win = Purse.tidy(int(deal.purse) * 0.3 * part)
		"casa":
			deal.city = Atlas.city_of(rng, p.nation, 1 if int(deal.rounds) <= 6 else (5 if not (deal.belts as Array).is_empty() else 3))
			set_home(l, deal)
		"prazo": deal.lead = int(deal.lead) + (4 if part >= 1.0 else 2)
		"revanche": deal.terms.rematch = true
		"hidratacao": deal.terms.rehyd = true
		"ringue": deal.terms.ring = "grande" if p.style in ["distancia", "contra"] else "pequeno"
	deal.short = int(deal.lead) <= 3


## Leitura do empresário: 0 favorito claro, 1 favorito, 2 parelha, 3 azarão, 4 muito difícil.
static func risk(l, p: Pug, deal: Dictionary, eye: float) -> int:
	var q: Pug = l.pug(deal.b)
	var fog := (float((q.seed >> 3) % 100) / 50.0 - 1.0) * (1.0 - eye) * 5.0
	var gap := p.skill - q.skill + fog + float(deal.home) * 0.6
	return 0 if gap > 10.0 else (1 if gap > 4.0 else (2 if gap > -3.0 else (3 if gap > -9.0 else 4)))


## Leva a luta a leilão: quem der o maior envelope organiza, e a bolsa sai da divisão da entidade.
static func auction(l, p: Pug, deal: Dictionary) -> Dictionary:
	var q: Pug = l.pug(deal.b)
	var rng: RandomNumberGenerator = l.w.rng
	var names: Array = [int(deal.house)]
	if q.house >= 0 and not names.has(q.house):
		names.append(q.house)
	while names.size() < 4:
		var h := rng.randi_range(0, Atlas.HOUSES.size() - 1)
		if int(Atlas.HOUSES[h][Atlas.H_SIZE]) >= 3 and not names.has(h):
			names.append(h)
	var list := Purse.bids(rng, names, int(deal.purse) + int(deal.foe))
	var mine: bool = not l.belts_of(p.id).is_empty()
	var his: bool = not l.belts_of(q.id).is_empty()
	var rate := Purse.split(mine, l.rank_of(q.id) if mine else l.rank_of(p.id), mine == his)
	deal.house = int(list[0][0])
	deal.purse = Purse.tidy(int(list[0][1]) * rate)
	deal.foe = Purse.tidy(int(list[0][1]) * (1.0 - rate))
	deal.win = 0
	deal.auction = list
	deal.terms.split = rate
	deal.patience = 0
	deal.city = Atlas.city_of(rng, String(Atlas.HOUSES[deal.house][Atlas.H_NATION]), 5)
	set_home(l, deal)
	return {"bids": list, "split": rate}


static func can_auction(deal: Dictionary) -> bool:
	return (deal.has("due") or int(deal.elim) >= 0) and not deal.has("auction")
