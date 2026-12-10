class_name Fortuna
extends RefCounted
## O dinheiro de quem luta (1.56.0). No MMA de verdade o dinheiro decide carreira: o veterano
## quebrado segue lutando, quem fez fortuna para cedo, o campeão que vende pay-per-view ganha por
## compra, a comissão atlética divulga as bolsas de cada noite e todo fim de ano sai a lista dos
## mais bem pagos. Aqui:
##
## - `Fighter.earn` = {c: ganho na carreira, y: {ano: ganho}, cash: o que sobrou no bolso, big:
##   maior contrato}. Quem ainda não tem ganha uma estimativa pelo cartel e pelo nível (`ensure`,
##   sem sorteio do mundo).
## - Cada bolsa (Career._pay) entra aqui (o que fica com o atleta depois da comissão); prêmios
##   (a final da VFL) também, e a comissão do empresário sai deles.
## - Pontos de pay-per-view (`ppv_bonus`): o campeão e a estrela na luta principal de uma noite
##   numerada do UFC levam um tanto por compra.
## - Bolsas divulgadas (`disclose`): toda noite do UFC vira notícia com a maior bolsa e a folha.
## - Custo de vida mensal: a fama sobe o padrão de vida; quem gasta mais do que ganha quebra.
## - Peso nas decisões (Development, Leagues): rico para mais cedo, quebrado segue lutando.

## Parte da bolsa que vira patrimônio (o resto é imposto, camp, viagem, equipe).
const KEEP := 0.7
## Acima disso, o atleta está feito na vida (pesa na aposentadoria).
const RICH := 2500000.0


static func ensure(f: Fighter) -> void:
	if f.earn.has("c"):
		return
	# Estimativa do que já ganhou: lutas vezes uma bolsa média pelo nível de hoje.
	var lvl := float(f.level())
	var per := 3000.0 + pow(maxf(0.0, lvl - 40.0), 2.2) * 9.0
	var c := float(f.fights()) * per * (1.0 + f.popularity / 80.0)
	var r := RandomNumberGenerator.new()
	r.seed = hash([f.id, f.face_seed, "bolso"])
	var cash := c * KEEP * r.randf_range(0.25, 0.9) - float(f.fights()) * 800.0
	if Persona.has(f, "mercenario"):
		cash *= 1.3
	f.earn = {"c": snappedf(c, 100.0), "y": {}, "cash": snappedf(cash, 100.0)}


static func career_total(f: Fighter) -> float:
	ensure(f)
	return float(f.earn.get("c", 0.0))


static func year_total(f: Fighter, y: int) -> float:
	ensure(f)
	return float((f.earn.get("y", {}) as Dictionary).get(str(y), 0.0))


static func cash(f: Fighter) -> float:
	ensure(f)
	return float(f.earn.get("cash", 0.0))


static func broke(f: Fighter) -> bool:
	return cash(f) < 0.0


static func rich(f: Fighter) -> bool:
	return cash(f) >= RICH


## O que o atleta levou de uma luta ou prêmio (já sem a comissão do empresário).
static func earn(w: GameWorld, f: Fighter, amount: float) -> void:
	if f == null or amount <= 0.0:
		return
	ensure(f)
	f.earn["c"] = snappedf(float(f.earn["c"]) + amount, 1.0)
	var ys: Dictionary = f.earn.get("y", {})
	var k := str(w.year())
	ys[k] = snappedf(float(ys.get(k, 0.0)) + amount, 1.0)
	# Guarda só os três últimos anos.
	for old: String in ys.keys():
		if int(old) < w.year() - 2:
			ys.erase(old)
	f.earn["y"] = ys
	f.earn["cash"] = snappedf(float(f.earn["cash"]) + amount * KEEP, 1.0)


static func spend(f: Fighter, amount: float) -> void:
	ensure(f)
	f.earn["cash"] = snappedf(float(f.earn["cash"]) - amount, 1.0)


## Prêmio (a final da VFL): o atleta leva, a academia dele fica com a comissão.
static func prize(w: GameWorld, f: Fighter, amount: float, label: String) -> void:
	var team := w.team(f.team_id)
	var cut := float(f.contract.get("cut", 0.2)) if team != null else 0.0
	if team != null:
		team.add_money(w.week, "%s: %s" % [label, f.short_name()], amount * cut)
		if team.is_user:
			Season.bump(w, "purse", amount * cut)
	earn(w, f, amount * (1.0 - cut))


static func note_contract(_w: GameWorld, f: Fighter, value: float) -> void:
	ensure(f)
	f.earn["big"] = maxf(float(f.earn.get("big", 0.0)), snappedf(value, 1000.0))


## Mensal: custo de vida pela fama (casa, carro, equipe, família). Só para quem está na ativa.
static func month(w: GameWorld) -> void:
	for f: Fighter in w.fighters.values():
		if f.retired or not f.is_pro() or not f.earn.has("c"):
			continue
		var life := 400.0 + f.popularity * f.popularity * 1.0
		if Persona.has(f, "showman"):
			life *= 1.4
		if Persona.has(f, "disciplinado") or Persona.has(f, "humilde"):
			life *= 0.75
		spend(f, life)


# --- Pay-per-view -----------------------------------------------------------------------------

## Compras estimadas de uma noite numerada (pelo apelo do card): 150 mil numa noite morna, mais
## de 1 milhão com uma luta que pega fogo.
static func ppv_buys(w: GameWorld, ev: FightEvent) -> int:
	if ev == null or not ev.ppv:
		return 0
	if not ev.report.is_empty() and ev.report.has("ppv_buys"):
		return int(ev.report["ppv_buys"])
	var v := Hype.event_value(w, ev)
	return int(snappedf(100000.0 + pow(v / 100.0, 2.5) * 900000.0, 1000.0))


## Pontos de pay-per-view: o campeão e quem tem nome na luta principal de uma noite numerada do
## UFC levam de 50 centavos a US$ 2 por compra acima de 200 mil (só no modo empresário; o presidente paga a
## bolsa dele do jeito dele).
static func ppv_bonus(w: GameWorld, b: Bout, fid: int) -> float:
	if w.is_president() or not b.main_event:
		return 0.0
	var ev := w.event(b.event_id)
	if ev == null or ev.tier != 2 or not ev.ppv:
		return 0.0
	var f := w.fighter(fid)
	if f == null:
		return 0.0
	var champ := b.title and int(w.champions.get(b.division, -1)) == fid
	if not champ and f.popularity < 80.0:
		return 0.0
	var buys := ppv_buys(w, ev)
	var over := maxf(0.0, float(buys) - 200000.0)
	var rate := 0.5 + clampf((f.popularity - 50.0) / 33.0, 0.0, 1.5)
	return snappedf(over * rate, 1000.0)


# --- O que sai no noticiário ------------------------------------------------------------------

## Bolsas divulgadas pela comissão atlética depois de cada noite do UFC da semana que passou.
static func disclose(w: GameWorld) -> void:
	for ev: FightEvent in Calendar.events_in_week(w, w.week - 1):
		if ev.tier != 2 or w.is_president():
			continue
		var top: Array = []
		var total := 0.0
		for bid: int in ev.bouts:
			var b := w.bout(bid)
			if b == null or b.status != "feita":
				continue
			var win := int(b.result.get("winner_id", -1))
			for fid: int in [b.a, b.b]:
				var p := b.purse_of(fid)
				var v := float(p["show"]) + (float(p["win"]) if win == fid else 0.0) + float(b.result.get("ppv_" + str(fid), 0.0))
				total += v
				top.append([v, fid])
		if top.is_empty():
			continue
		top.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) > float(y[0]))
		var f := w.fighter(int(top[0][1]))
		var low := w.fighter(int(top.back()[1]))
		var text := "%s: a comissão atlética divulgou as bolsas. %s levou a maior, %s; a folha da noite foi de %s." % [ev.name, f.display_name(), Fmt.money(float(top[0][0])), Fmt.money(total)]
		if low != null and float(top.back()[0]) <= 15000.0:
			text += " Na outra ponta, %s saiu com %s." % [low.display_name(), Fmt.money(float(top.back()[0]))]
		var ids: Array = [f.id]
		var mine := false
		for it: Array in top:
			var x := w.fighter(int(it[1]))
			if w.is_user_fighter(x):
				mine = true
				if not ids.has(x.id):
					ids.append(x.id)
		w.add_news("dinheiro", text, ids, ev.ppv and mine)


## Os mais bem pagos de um ano (ganho de bolsas, prêmios e pay-per-view).
static func top_earners(w: GameWorld, y: int, n: int = 10) -> Array:
	var lst: Array = []
	for f: Fighter in w.fighters.values():
		if not f.earn.has("y"):
			continue
		var v := year_total(f, y)
		if v > 0.0:
			lst.append([v, f])
	lst.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]) or (float(a[0]) == float(b[0]) and (a[1] as Fighter).id < (b[1] as Fighter).id))
	return lst.slice(0, n)


## Virada do ano: a lista dos mais bem pagos vira notícia.
static func year_end(w: GameWorld, y: int) -> void:
	var lst := top_earners(w, y, 5)
	if lst.size() < 3:
		return
	var parts: Array = []
	var ids: Array = []
	for it: Array in lst:
		var f: Fighter = it[1]
		parts.append("%s (%s)" % [f.display_name(), Fmt.money(float(it[0]))])
		ids.append(f.id)
	w.add_news("dinheiro", "Os mais bem pagos de %d: %s." % [y, ", ".join(parts)], ids, true)
