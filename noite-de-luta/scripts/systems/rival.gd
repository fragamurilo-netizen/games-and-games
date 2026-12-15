class_name Rival
extends RefCounted
## Liga rival (presidente). No fim do primeiro ano da presidência, investidores lançam uma liga nova
## que disputa as estrelas da organização do jogador. Todo mês ela pode oferecer luvas a uma
## estrela; o presidente cobre a oferta (paga as luvas e a bolsa dele sobe), oferece metade (pode
## não bastar) ou deixa ir. Quem vai assina por um ano e meio, sai do ranking (o campeão deixa o
## cinturão vago) e luta nas noites da rival, uma por mês. Ela também contrata quem bate na porta
## da organização (os primeiros de fora da liga). Com estrelas, ganha prestígio e come parte do
## pay-per-view e do patrocínio da organização; sem elas, queima o dinheiro dos investidores e
## fecha, e todo mundo volta. Dois anos depois pode aparecer outra.
##
## Estado em `GameWorld.rival`: {name, short, born, cash, pres, n (noites), taken (estrelas
## levadas), kept (estrelas seguradas), raid {f, bonus, until, w0}, closed (semana em que fechou),
## gen (quantas rivais já houve)}.
## No lutador: `promo["rv"]` = semana em que o contrato com a rival termina; `promo["rvn"]` =
## semana da última oferta que ele recebeu; `promo["rvo"]` = veio da organização do jogador.

const NAMES := [["Liga Coliseu", "Coliseu"], ["Arena Suprema", "Suprema"], ["Liga Titã", "Titã"]]
const START_CASH := 25000000.0
const START_PRES := 30.0
## Por semana: escritório, marketing e a folha de quem tem contrato.
const OVERHEAD := 150000.0
## Por noite: produção e arena; a receita sai do prestígio.
const NIGHT_COST := 400000.0
const NIGHT_BASE := 400000.0
const NIGHT_PER_PRES := 15000.0
## Aporte anual dos investidores enquanto a liga tem prestígio.
const FUNDING := 8000000.0
const FUNDING_PRES := 40.0
## Contratos: quem sai da organização do jogador e quem vem de fora.
const STAR_DEAL := 78
const OUT_DEAL := 52
const SIGN_COST := 50000.0
## Elenco que ela procura ter e quantos contrata por mês.
const ROSTER := 28
const SIGN_MONTH := 3
const SLOTS := 9
## Semanas para o presidente responder a uma oferta.
const RAID_WEEKS := 2
## Quanto a bolsa de quem fica sobe ao cobrir a oferta (metade disso com metade das luvas).
const MATCH_K := 0.15
## Quanto do pay-per-view e do patrocínio da organização ela come no máximo.
const MARKET_MAX := 0.10
const REBIRTH := 104


static func alive(w: GameWorld) -> bool:
	return not w.rival.is_empty() and not w.rival.has("closed")


static func signed(f: Fighter) -> bool:
	return f != null and f.promo.has("rv")


static func short(w: GameWorld) -> String:
	return String(w.rival.get("short", "Coliseu"))


static func name(w: GameWorld) -> String:
	return String(w.rival.get("name", "Liga Coliseu"))


static func pres(w: GameWorld) -> float:
	return float(w.rival.get("pres", 0.0))


## Quem tem contrato com ela hoje, as estrelas primeiro.
static func roster(w: GameWorld) -> Array:
	var out: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return signed(f) and not f.retired)
	out.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.popularity > b.popularity)
	return out


## Quanto do pay-per-view e do patrocínio da organização sobra com a rival na praça (1 sem ela).
static func market_k(w: GameWorld) -> float:
	if not alive(w):
		return 1.0
	return 1.0 - MARKET_MAX * clampf((pres(w) - 20.0) / 60.0, 0.0, 1.0)


# --- Nascimento, ano e fechamento ----------------------------------------------------------------

## Na virada do ano do presidente: nasce depois do primeiro ano, os investidores aportam (ou não) e,
## dois anos depois de uma fechar, aparece outra.
static func year_end(w: GameWorld, _year: int) -> void:
	if not w.is_president():
		return
	if w.rival.is_empty():
		_born(w)
		return
	if w.rival.has("closed"):
		if w.week - int(w.rival["closed"]) >= REBIRTH:
			_born(w)
		return
	if pres(w) >= FUNDING_PRES:
		w.rival["cash"] = float(w.rival["cash"]) + FUNDING
		w.add_news("organizacao", "Os investidores da %s põem mais %s na liga rival." % [name(w), Fmt.money(FUNDING)], [], true)
	else:
		w.add_news("organizacao", "A %s fecha o ano sem aporte novo: os investidores querem estrelas antes de pôr mais dinheiro." % name(w), [], true)


static func _born(w: GameWorld) -> void:
	var gen := int(w.rival.get("gen", 0)) + 1
	var nm: Array = NAMES[(gen - 1) % NAMES.size()]
	w.rival = {"name": nm[0], "short": nm[1], "born": w.week, "cash": START_CASH, "pres": START_PRES, "n": 0, "taken": 0, "kept": 0, "gen": gen}
	w.add_news("organizacao", "Investidores lançam a %s com %s no caixa e prometem bolsas maiores. As estrelas da %s estão na mira." % [
		name(w), Fmt.money(START_CASH), w.league_short()], [], true)


static func _close(w: GameWorld) -> void:
	var back: Array = []
	for f: Fighter in roster(w):
		_release(w, f)
		back.append(f)
	for e: FightEvent in w.events.values():
		if e.kind == "rival" and e.week >= w.week and not e.done:
			for bid: int in e.bouts.duplicate():
				var b := w.bout(bid)
				if b != null and b.status != "feita":
					Career.cancel_bout(w, b, "A %s fechou as portas." % name(w))
			e.done = true
	w.rival["closed"] = w.week
	w.rival.erase("raid")
	w.add_news("organizacao", "A %s fecha as portas sem dinheiro. %s voltam ao mercado." % [name(w), Fmt.plural(back.size(), "lutador", "lutadores")],
		back.slice(0, 2).map(func(f: Fighter) -> int: return f.id), true)
	Season.nudge(w, 4.0, "A %s fechou" % short(w))


# --- Semana ----------------------------------------------------------------------------------------

## Depois das lutas da semana (Career.advance_week, já com `w.week` da semana nova).
static func week(w: GameWorld) -> void:
	if not w.is_president() or not alive(w):
		return
	for ev: FightEvent in Calendar.events_in_week(w, w.week - 1):
		if ev.kind == "rival" and ev.report.is_empty():
			_close_night(w, ev)
	w.rival["cash"] = float(w.rival["cash"]) - OVERHEAD
	for f: Fighter in w.fighters.values():
		if not signed(f):
			continue
		if f.retired:
			f.promo.erase("rv")
		elif int(f.promo["rv"]) <= w.week and f.bout_id < 0:
			_expire(w, f)
	var raid: Dictionary = w.rival.get("raid", {})
	if not raid.is_empty() and w.week > int(raid["until"]):
		answer(w, "deixar")
	if w.week % 4 == 1:
		_month(w)
	if float(w.rival["cash"]) < 0.0:
		_close(w)


static func _month(w: GameWorld) -> void:
	var stars: Array = roster(w).slice(0, 5)
	var power := 0.0
	for f: Fighter in stars:
		power += f.popularity
	power = power / 5.0
	# O prestígio vai atrás do nome das estrelas que ela tem hoje (fama média do top 5): com
	# estrelas de fama 70 ele se acomoda perto de 68; sem estrelas, murcha.
	w.rival["pres"] = clampf(pres(w) + (power - 40.0) * 0.05 - (pres(w) - 30.0) * 0.04, 5.0, 90.0)
	_sign_outsiders(w)
	if not w.rival.has("raid") and w.rng.randf() < 0.25 + pres(w) / 400.0:
		_raid(w)


## Contrata quem está na porta da organização: os primeiros de fora da liga, até 33 anos.
static func _sign_outsiders(w: GameWorld) -> void:
	var need := mini(SIGN_MONTH, ROSTER - roster(w).size())
	if need <= 0:
		return
	var count := {}
	for f: Fighter in roster(w):
		count[f.division] = int(count.get(f.division, 0)) + 1
	var cands: Array = []
	for d: Dictionary in DataDB.divisions():
		var div := String(d["id"])
		var lst: Array = w.rankings.get(div, [])
		var lo := Rankings.lgc_size(div) + 1
		if Promotions.expanded(w):
			lo = 0
			while lo < lst.size() and Promotions.on_roster(w, w.fighter(int(lst[lo]))):
				lo += 1
		for i in range(lo, mini(lst.size(), lo + 15)):
			var f := w.fighter(int(lst[i]))
			if Promotions.expanded(w) and Promotions.on_roster(w, f):
				continue
			if f != null and not f.retired and f.bout_id < 0 and w.age_of(f) <= 33 and not signed(f) and not Leagues.signed(f) and not Reality.busy(f):
				cands.append(f)
	var picked: Array = []
	for k in need:
		if cands.is_empty():
			break
		# Categoria com número ímpar primeiro: assim todo mundo tem com quem lutar.
		var odd := cands.filter(func(f: Fighter) -> bool: return int(count.get(f.division, 0)) % 2 == 1)
		var pool: Array = odd if not odd.is_empty() else cands
		var f: Fighter = pool[w.rng.randi_range(0, mini(pool.size(), 6) - 1)]
		cands.erase(f)
		f.promo["rv"] = w.week + OUT_DEAL
		count[f.division] = int(count.get(f.division, 0)) + 1
		w.rival["cash"] = float(w.rival["cash"]) - SIGN_COST
		picked.append(f)
	if not picked.is_empty():
		Rankings.rebuild(w)
		w.add_news("mercado", "A %s contrata %s." % [name(w), _names(picked)], picked.slice(0, 2).map(func(f: Fighter) -> int: return f.id))


static func _names(lst: Array) -> String:
	var ns: Array = lst.map(func(f: Fighter) -> String: return f.display_name())
	if ns.size() <= 1:
		return "".join(ns)
	return ", ".join(ns.slice(0, ns.size() - 1)) + " e " + String(ns[-1])


static func _expire(w: GameWorld, f: Fighter) -> void:
	if f.popularity >= 55.0 and w.rng.randf() < 0.35:
		f.promo["rv"] = w.week + OUT_DEAL
		w.add_news("mercado", "%s renova com a %s por mais um ano." % [f.display_name(), name(w)], [f.id])
		return
	var star := f.promo.has("rvo")
	_release(w, f)
	if star or f.popularity >= 50.0:
		w.add_news("mercado", "%s termina o contrato com a %s e volta a poder lutar na %s." % [f.display_name(), name(w), w.league_short()], [f.id], star)


static func _release(w: GameWorld, f: Fighter) -> void:
	f.promo.erase("rv")
	f.promo.erase("rvo")


# --- Ofertas às estrelas da organização --------------------------------------------------------------

## Escolhe a estrela da vez: quem tem fama (ou o cinturão), fora quem recebeu oferta no último ano e
## quem está com disputa de cinturão marcada. O mercenário é o alvo preferido; o leal, o último.
static func _raid(w: GameWorld) -> void:
	var cands: Array = []
	var weights: Array = []
	for f: Fighter in w.fighters.values():
		if f.retired or signed(f) or Reality.busy(f) or not Org.eligible(w, f):
			continue
		if f.popularity < 50.0 and w.rank_of(f) != 0:
			continue
		if int(f.promo.get("rvn", -999)) > w.week - 52:
			continue
		var b := w.bout(f.bout_id)
		if b != null and (b.title or b.interim):
			continue
		var k := pow(f.popularity, 2.0)
		if Persona.has(f, "mercenario"):
			k *= 2.0
		if Persona.has(f, "leal"):
			k *= 0.4
		if w.rank_of(f) == 0:
			k *= 1.5
		cands.append(f)
		weights.append(k)
	if cands.is_empty():
		return
	var f: Fighter = cands[RngUtil.weighted_index(w.rng, weights)]
	var bonus := snappedf(clampf(pow(f.popularity, 2.0) * 90.0 * (1.0 + pres(w) / 100.0), 150000.0, 4000000.0), 10000.0)
	w.rival["raid"] = {"f": f.id, "bonus": bonus, "until": w.week + RAID_WEEKS, "w0": w.week}
	f.promo["rvn"] = w.week
	w.add_news("organizacao", "A %s ofereceu %s de luvas a %s para deixar a %s." % [name(w), Fmt.money(bonus), f.display_name(), w.league_short()], [f.id], true)


static func raid(w: GameWorld) -> Dictionary:
	return w.rival.get("raid", {}) if alive(w) else {}


static func raid_fighter(w: GameWorld) -> Fighter:
	var r := raid(w)
	return w.fighter(int(r["f"])) if not r.is_empty() else null


## Chance de ele ficar com metade das luvas.
static func half_chance(w: GameWorld, f: Fighter) -> float:
	var p := 0.5
	if Persona.has(f, "leal"):
		p += 0.25
	if Persona.has(f, "mercenario"):
		p -= 0.25
	if w.rank_of(f) == 0:
		p += 0.1
	return clampf(p, 0.1, 0.9)


## Resposta do presidente: "cobrir", "metade" ou "deixar". Devolve {stay, text}.
static func answer(w: GameWorld, how: String) -> Dictionary:
	var r := raid(w)
	var f := raid_fighter(w)
	if r.is_empty() or f == null:
		return {"stay": false, "text": ""}
	w.rival.erase("raid")
	var bonus := float(r["bonus"])
	var t := w.user_team()
	if how == "cobrir" or (how == "metade" and w.rng.randf() < half_chance(w, f)):
		var paid := bonus if how == "cobrir" else bonus * 0.5
		t.add_money(w.week, "Luvas para %s ficar" % f.short_name(), -paid)
		f.promo["k"] = float(f.promo.get("k", 1.0)) + (MATCH_K if how == "cobrir" else MATCH_K * 0.5)
		w.rival["kept"] = int(w.rival.get("kept", 0)) + 1
		var txt := "%s fica na %s: %s de luvas e bolsa %d%% maior." % [f.display_name(), w.league_short(), Fmt.money(paid), int(round((MATCH_K if how == "cobrir" else MATCH_K * 0.5) * 100.0))]
		w.add_news("organizacao", txt, [f.id], true)
		return {"stay": true, "text": txt}
	_leave(w, f, bonus)
	var gone := "%s assina com a %s por um ano e meio." % [f.display_name(), name(w)]
	if how == "metade":
		gone = "Metade não bastou. " + gone
	return {"stay": false, "text": gone}


## A estrela sai: luta marcada na organização cai, o cinturão fica vago, o ranking anda.
static func _leave(w: GameWorld, f: Fighter, bonus: float) -> void:
	var b := w.bout(f.bout_id)
	if b != null and b.status != "feita":
		var ev := w.event(b.event_id)
		if ev != null and ev.tier == 2:
			Org.cancel(w, b)
		else:
			Career.cancel_bout(w, b, "%s assinou com a %s." % [f.short_name(), name(w)], f.id)
	var div := f.division
	var champ := int(w.champions.get(div, -1)) == f.id
	if champ:
		Org.record_vacate(w, div, f, "foi para a %s" % name(w))
		w.champions[div] = -1
	if w.is_interim(f):
		w.interim.erase(div)
	Promotions.exit_record(w, f, "Assinou com a %s" % name(w))
	f.promo["rv"] = w.week + STAR_DEAL
	f.promo["rvo"] = 1
	w.rival["cash"] = float(w.rival["cash"]) - bonus
	w.rival["taken"] = int(w.rival.get("taken", 0)) + 1
	w.rival["pres"] = clampf(pres(w) + f.popularity * 0.06, 5.0, 90.0)
	Rankings.rebuild(w)
	w.add_news("organizacao", "%s deixa a %s pela %s%s." % [f.display_name(), w.league_short(), name(w),
		" e o cinturão dos %s fica vago" % Matchmaker.division_name(div, true) if champ else ""], [f.id], true)
	Season.nudge(w, -3.0 if champ else -2.0, "%s foi para a %s" % [f.short_name(), short(w)])


# --- Noites ------------------------------------------------------------------------------------------

## Calendar.ensure_events: uma noite por mês, nas semanas que não são de pay-per-view.
static func make_event(w: GameWorld, wk: int) -> void:
	if not w.is_president() or not alive(w) or wk % 4 != 2:
		return
	w.rival["n"] = int(w.rival.get("n", 0)) + 1
	var cities: Array = DataDB.mma()["lgc_cities"]
	var c: Array = cities[w.rng.randi_range(0, cities.size() - 1)]
	var e := Calendar._new_event(w, wk, 1, "%s %d" % [short(w), int(w.rival["n"])], String(c[0]), String(c[1]), SLOTS)
	e.kind = "rival"


## Bolsa da rival: paga bem para ter nome no card.
static func purse(f: Fighter) -> Dictionary:
	var show := snappedf(20000.0 + pow(f.popularity, 2.0) * 12.0, 500.0)
	return {"show": show, "win": show}


## Monta os cards (Matchmaker.book_cpu): só quem tem contrato com ela, as estrelas no topo.
static func book(w: GameWorld) -> void:
	if not alive(w):
		return
	for ev: FightEvent in Calendar.open_events(w, 1, w.week + 2, w.week + 8):
		if ev.kind != "rival":
			continue
		var by_div := {}
		for f: Fighter in roster(w):
			if f.bout_id >= 0 or not f.injury.is_empty() or not Matchmaker.can_fight_on(w, f, ev.week):
				continue
			if not by_div.has(f.division):
				by_div[f.division] = []
			by_div[f.division].append(f)
		var pairs: Array = []
		for div: String in by_div:
			var pool: Array = by_div[div]
			while pool.size() >= 2:
				var fa: Fighter = pool.pop_front()
				var best: Fighter = null
				for fb: Fighter in pool:
					if Matchmaker.can_face(w, fa, fb) and (best == null or absf(fb.level() - fa.level()) < absf(best.level() - fa.level())):
						best = fb
				if best == null:
					continue
				pool.erase(best)
				pairs.append([fa, best, fa.popularity + best.popularity])
		pairs.sort_custom(func(x: Array, y: Array) -> bool: return float(x[2]) < float(y[2]))
		# Elenco pequeno não cabe inteiro numa noite só: quem lutou descansa, e a noite do mês seguinte
		# ficava sem luta nenhuma (card de 7 lutas com 16 contratados, depois um card vazio). Cada
		# noite leva um quarto do elenco em lutas (no mínimo três), até o card cheio.
		var cap := clampi(int(ceil(roster(w).size() / 4.0)), 3, ev.slots)
		for p: Array in pairs.slice(maxi(0, pairs.size() - (cap - ev.bouts.size()))):
			var b := Matchmaker.make_bout(w, ev, p[0], p[1], false, false)
			b.purse_a = purse(w.fighter(b.a))
			b.purse_b = purse(w.fighter(b.b))
		# A luta principal: a de mais nome, em cinco rounds.
		var top: Bout = null
		for bid: int in ev.bouts:
			var b2 := w.bout(bid)
			if b2 != null and (top == null or w.fighter(b2.a).popularity + w.fighter(b2.b).popularity > w.fighter(top.a).popularity + w.fighter(top.b).popularity):
				top = b2
		if top != null and not top.main_event:
			for bid: int in ev.bouts:
				w.bout(bid).main_event = false
			top.main_event = true
			top.rounds = 5
			Card.refresh(w, ev)


static func _close_night(w: GameWorld, ev: FightEvent) -> void:
	var purses := 0.0
	var main: Bout = null
	for bid: int in ev.bouts:
		var b := w.bout(bid)
		if b == null or b.status != "feita":
			continue
		var wid := int(b.result.get("winner_id", -1))
		purses += float(b.purse_a["show"]) + float(b.purse_b["show"])
		purses += float(b.purse_a["win"]) if wid == b.a else (float(b.purse_b["win"]) if wid == b.b else 0.0)
		if b.main_event:
			main = b
	var income := NIGHT_BASE + pres(w) * NIGHT_PER_PRES
	var profit := income - purses - NIGHT_COST
	w.rival["cash"] = float(w.rival["cash"]) + profit
	ev.report = {"profit": profit, "purses": purses, "rival": true}
	if main != null:
		var wid := int(main.result.get("winner_id", -1))
		var wf := w.fighter(wid)
		var lf := w.fighter(main.other(wid)) if wid >= 0 else null
		if wf != null and lf != null:
			w.add_news("resultado", "%s em %s: %s vence %s na luta principal." % [ev.name, ev.city, wf.display_name(), lf.display_name()], [wf.id, lf.id])
