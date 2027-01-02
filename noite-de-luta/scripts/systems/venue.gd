class_name Venue
extends RefCounted
## Sede, arena e ingresso das noites da organização (papel de presidente).
##
## - **Sede**: cada cidade da liga tem um tamanho de mercado (quanta gente quer ir) e um poder de
##   compra (quanto aceita pagar). Lutador da casa no card enche mais; voltar demais à mesma
##   cidade cansa o público; cidade que não recebe a liga há muito tempo responde melhor.
## - **Arena**: ginásio (pequeno e barato, lota fácil), arena (o padrão) ou estádio (três vezes
##   a arena, caro: só fecha a conta com uma noite muito quente).
## - **Ingresso**: cinco faixas de preço. Mais caro rende mais por pessoa e afasta gente.
## A procura (`demand`) sai do hype da noite (`Hype.event`), da reputação da organização e desses
## fatores; o público é a procura limitada pela lotação. Casa cheia dá prestígio, casa vazia
## tira (`fill_rep`).
## A sede e a arena travam quando os ingressos vão à venda (`LOCK_WEEKS` antes da noite); o
## preço pode mudar até a semana da luta.

const TYPES := {
	"ginasio": {"name": "Ginásio", "cap_k": 0.36, "fixed": 230000.0, "seat": 14.0, "help": "Pequeno e barato. Lota fácil e esquenta, mas a bilheteria tem teto."},
	"arena": {"name": "Arena", "cap_k": 1.0, "fixed": 650000.0, "seat": 18.0, "help": "O padrão da liga."},
	"estadio": {"name": "Estádio", "cap_k": 3.0, "fixed": 1500000.0, "seat": 20.0, "help": "Três vezes a arena. Só fecha a conta com uma noite muito quente."},
}
const ORDER := ["ginasio", "arena", "estadio"]
const PRICE_K := [0.6, 0.8, 1.0, 1.35, 1.8]
const PRICE_NAMES := ["Popular", "Acessível", "Padrão", "Premium", "Luxo"]
## Semanas antes da noite em que os ingressos vão à venda (sede e arena não mudam mais).
const LOCK_WEEKS := 3
## Lugares na arena de cada cidade da liga.
const CITY_CAP := {"Las Vegas": 19000, "Nova York": 19500, "Rio de Janeiro": 15000, "São Paulo": 14000,
	"Londres": 17000, "Abu Dhabi": 12000, "Paris": 15500, "Toronto": 19000, "Sydney": 18000,
	"Cidade do México": 20000, "Tóquio": 16000, "Seul": 12000, "Xangai": 15000, "Varsóvia": 15000,
	"Moscou": 14000, "Dublin": 9500, "Houston": 17000, "Miami": 18000, "Chicago": 20000,
	"Riad": 11000, "Belo Horizonte": 13000, "Manchester": 16000, "Newark": 17000, "Salt Lake City": 18000, "Filadélfia": 19000,
	"Los Angeles": 17500, "Boston": 18500, "Dallas": 18000, "Denver": 18500, "Seattle": 17000, "Nashville": 18000, "Kansas City": 18000,
	"San Antonio": 17500, "Atlanta": 16000, "Tampa": 18500, "Austin": 14000, "Sacramento": 16500, "Oklahoma City": 16500, "Louisville": 20000,
	"Charlotte": 18500, "Jacksonville": 14500, "Vancouver": 18500, "Winnipeg": 15000, "Montreal": 20000, "Perth": 14000, "Macau": 12000,
	"Baku": 15000, "Doha": 9000, "Belgrado": 18000, "Singapura": 10500}
const CAP_DEFAULT := 14000
## [tamanho do mercado, poder de compra] de cada cidade (as que faltam usam 0,9 e 1,0).
const MARKET := {"Las Vegas": [1.3, 1.4], "Nova York": [1.35, 1.45], "Rio de Janeiro": [1.15, 0.8], "São Paulo": [1.2, 0.85],
	"Londres": [1.25, 1.3], "Paris": [1.1, 1.2], "Abu Dhabi": [0.8, 1.6], "Tóquio": [1.1, 1.2], "Sydney": [1.05, 1.2],
	"Cidade do México": [1.2, 0.75], "Toronto": [1.1, 1.15], "Varsóvia": [0.9, 0.8], "Dublin": [0.85, 1.05],
	"Xangai": [1.0, 1.0], "Houston": [1.0, 1.1], "Chicago": [1.1, 1.15], "Miami": [1.05, 1.2], "Riad": [0.75, 1.7],
	"Belo Horizonte": [0.85, 0.7], "Manchester": [0.95, 1.05], "Newark": [1.1, 1.25], "Filadélfia": [1.05, 1.15], "Los Angeles": [1.25, 1.35],
	"Boston": [1.05, 1.25], "Dallas": [1.0, 1.15], "Salt Lake City": [0.95, 1.15], "Montreal": [1.05, 1.1], "Vancouver": [1.0, 1.15], "Perth": [0.95, 1.2],
	"Singapura": [0.9, 1.35], "Macau": [0.85, 1.4], "Doha": [0.7, 1.7], "Baku": [0.85, 0.95], "Belgrado": [0.95, 0.75]}


static func market(city: String) -> float:
	return float((MARKET.get(city, [0.9, 1.0]) as Array)[0])


static func wealth(city: String) -> float:
	return float((MARKET.get(city, [0.9, 1.0]) as Array)[1])


static func arena_cap(city: String) -> int:
	return int(CITY_CAP.get(city, CAP_DEFAULT))


static func type_of(ev: FightEvent) -> Dictionary:
	return TYPES.get(ev.venue, TYPES["arena"])


static func cap_for(city: String, type: String) -> int:
	var t: Dictionary = TYPES.get(type, TYPES["arena"])
	return int(snappedf(arena_cap(city) * float(t["cap_k"]), 100.0))


static func capacity(ev: FightEvent) -> int:
	return cap_for(ev.city, ev.venue)


static func cost_for(city: String, type: String, ppv: bool) -> float:
	var t: Dictionary = TYPES.get(type, TYPES["arena"])
	return float(t["fixed"]) * (0.8 + wealth(city) * 0.2) + cap_for(city, type) * float(t["seat"]) + (350000.0 if ppv else 0.0)


## Acordo de sede do jogo. O parceiro local paga para receber visitantes.
## Um retorno rápido à mesma cidade reduz o incentivo. O teto depende da
## produção contratada, para que um ginásio não receba a verba de estádio.
static func site_fee(w: GameWorld, ev: FightEvent, crowd: int, appeal: float) -> float:
	if not w.is_president() or ev.tier != 2 or crowd <= 0 or ev.city.is_empty() or ev.bouts.is_empty():
		return 0.0
	var visits := int(saturation(w, ev).n)
	if visits >= 3:
		return 0.0
	var destination := ev.city in ["Abu Dhabi", "Riad"]
	var rate := (45.0 if ev.ppv else 22.0) * wealth(ev.city)
	var city_factor := 1.5 if destination else 1.0
	var interest := clampf(appeal / 70.0, 0.0, 1.0)
	var fresh := 1.12 if novelty(w,ev) else 1.0
	var share := (1.0 - visits * 0.32) * fresh * city_factor
	return snappedf(minf(crowd * rate * interest * share, cost(ev) * 0.75), 1000.0)


## Aluguel e produção da noite.
static func cost(ev: FightEvent) -> float:
	return cost_for(ev.city, ev.venue, ev.ppv)


static func type_name(ev: FightEvent) -> String:
	return String(type_of(ev)["name"])


static func cities() -> Array:
	return DataDB.mma()["lgc_cities"]


## As cidades onde a organização do presidente pode fazer uma noite: as da liga e a sede dela.
static func cities_for(w: GameWorld) -> Array:
	var out: Array = cities().duplicate()
	var t := w.user_team()
	if w.is_president() and t != null and t.city != "" and not out.any(func(x: Array) -> bool: return String(x[0]) == t.city):
		out.append([t.city, t.nation])
	return out


## A noite é na sede da organização do presidente.
static func is_home(w: GameWorld, ev: FightEvent) -> bool:
	var t := w.user_team()
	return w.is_president() and t != null and t.city != "" and ev.city == t.city


## O nome do lugar da noite quando ela é na arena da casa ("" nos outros casos).
static func place(w: GameWorld, ev: FightEvent) -> String:
	if not is_home(w, ev) or ev.venue != "arena":
		return ""
	return w.user_team().arena


static func locked(w: GameWorld, ev: FightEvent) -> bool:
	return ev.done or ev.closed or ev.week - w.week <= LOCK_WEEKS


## Lutadores da casa no card: {n, bonus (fração a mais na procura), names}.
static func locals(w: GameWorld, ev: FightEvent, nation: String = "") -> Dictionary:
	var nat := nation if nation != "" else ev.nation
	var lst := Card.bouts(w, ev)
	var n := 0
	var bonus := 0.0
	var names: Array = []
	for i in lst.size():
		var b: Bout = lst[i]
		for fid: int in [b.a, b.b]:
			var f := w.fighter(fid)
			if f != null and f.nation == nat:
				n += 1
				bonus += f.popularity / 100.0 * (0.16 if i == lst.size() - 1 else 0.07)
				names.append(f.short_name())
	return {"n": n, "bonus": minf(0.35, bonus), "names": names}


## Noites recentes da liga na mesma cidade (últimos seis meses): {n, k (fração a menos)}.
static func saturation(w: GameWorld, ev: FightEvent, city: String = "") -> Dictionary:
	var c := city if city != "" else ev.city
	var n := 0
	for e: FightEvent in w.events.values():
		if e.tier == 2 and e.id != ev.id and e.city == c and absi(e.week - ev.week) <= 26 and e.week < ev.week:
			n += 1
	return {"n": n, "k": minf(0.36, n * 0.12)}


## A liga não passa pela cidade há mais de um ano e meio (só conta com a carreira já andando).
static func novelty(w: GameWorld, ev: FightEvent, city: String = "") -> bool:
	var c := city if city != "" else ev.city
	if w.week < 26:
		return false
	for e: FightEvent in w.events.values():
		if e.tier == 2 and e.id != ev.id and e.city == c and e.week < ev.week and ev.week - e.week <= 78:
			return false
	return true


## Duas organizações disputam o mesmo público quando vendem ingressos
## na mesma praça. Considera a sede em simulação no seletor de cidades.
static func competition(w: GameWorld, ev: FightEvent, city: String) -> float:
	var competing := 0.0
	for other: FightEvent in w.events.values():
		if other == ev or other.id == ev.id or other.city != city or other.bouts.is_empty():
			continue
		var gap := absi(other.week - ev.week)
		if gap <= 1:
			var weight: float = [0.025, 0.055, 0.115][clampi(other.tier, 0, 2)]
			competing = maxf(competing, weight * (1.0 if gap == 0 else 0.55))
	return competing


## A praça lembra quem já fez uma boa luta ali. O efeito expira em
## dois anos e não conta lutas da noite atual nem decisões anuladas.
static func following(w: GameWorld, f: Fighter, city: String, week: int) -> float:
	if city == "" or f == null:
		return 0.0
	var draw := 0.0
	for idx in range(f.history.size() - 1, -1, -1):
		var h: Dictionary = f.history[idx]
		var age := week - int(h.get("week", -999))
		if age > 104:
			break
		if age <= 0 or h.get("res") != "V" or h.get("method") == "SR":
			continue
		var b := w.bout(int(h.get("bout", -1)))
		if b == null or not b.has(f.id) or b.result.get("method") == "SR":
			continue
		var ev := w.event(b.event_id)
		if ev == null or ev.city != city:
			continue
		var factor := 0.48 if h.get("method") in ["KO", "TKO", "FIN"] else 0.32
		if b.title or b.main_event:
			factor += 0.22
		draw += factor * (1.0 - smoothstep(24.0, 104.0, age))
	return minf(1.0, draw)


## O que mexe com a procura além do hype: [[texto, fração], ...] (para a tela).
static func crowd_factors(w: GameWorld, ev: FightEvent, city: String = "", nation: String = "") -> Array:
	var c := city if city != "" else ev.city
	var out: Array = []
	var m := market(c)
	if m >= 1.15:
		out.append(["Mercado grande", m - 1.0])
	elif m <= 0.9:
		out.append(["Mercado pequeno", m - 1.0])
	var lc := locals(w, ev, nation)
	if int(lc["n"]) > 0:
		out.append(["%s da casa no card" % Fmt.plural(int(lc["n"]), "lutador", "lutadores"), float(lc["bonus"])])
	var pull := 0.0
	var best := 0.0
	var draw_name := ""
	for b: Bout in Card.bouts(w, ev):
		for id: int in [b.a, b.b]:
			var f := w.fighter(id)
			var power := following(w, f, c, ev.week) * (0.068 if b.main_event else 0.032)
			pull += power
			if power > best:
				best = power
				draw_name = f.short_name()
	if pull >= 0.005:
		out.append([I18n.t("Torcida conquistada em %s · %s") % [c, draw_name], minf(0.14, pull)])
	var last := Memoria.procura(w, c, nation if nation != "" else ev.nation)
	if not last.is_empty():
		out.append(last)
	var known := Publico.procura(w, nation if nation != "" else ev.nation)
	if not known.is_empty():
		out.append(known)
	var overlap := competition(w, ev, c)
	if overlap > 0.0:
		out.append([I18n.t("Outro evento na cidade em data próxima"), -overlap])
	var sat := saturation(w, ev, c)
	if int(sat["n"]) > 0:
		out.append(["%s aqui nos últimos seis meses" % Fmt.plural(int(sat["n"]), "noite", "noites"), -float(sat["k"])])
	if novelty(w, ev, c):
		out.append(["A liga não vem aqui há mais de um ano", 0.08])
	return out


static func base_price(city: String, hype: float) -> float:
	return (95.0 + hype * 1.6) * wealth(city)


## Preço médio do ingresso na faixa escolhida.
static func price(ev: FightEvent, hype: float, level: int = -1) -> float:
	var lv := clampi(ev.ticket if level < 0 else level, 0, PRICE_K.size() - 1)
	return snappedf(base_price(ev.city, hype) * float(PRICE_K[lv]), 1.0)


## Quanta gente quer ir, no preço escolhido (sem o limite da lotação).
static func demand(w: GameWorld, ev: FightEvent, hype: float, level: int = -1, city: String = "", nation: String = "") -> float:
	var c := city if city != "" else ev.city
	var t := w.user_team()
	var rep := t.reputation if t != null else 50.0
	var interest := 0.2 + pow(clampf(hype, 0.0, 100.0) / 100.0, 1.6) * 2.4 + rep / 400.0
	var d := 16000.0 * interest
	for f: Array in crowd_factors(w, ev, c, nation):
		d *= 1.0 + float(f[1])
	var lv := clampi(ev.ticket if level < 0 else level, 0, PRICE_K.size() - 1)
	return d * pow(float(PRICE_K[lv]), -1.35)


## Prestígio que a casa cheia dá (ou a casa vazia tira), por noite.
static func fill_rep(ev: FightEvent, crowd: int) -> float:
	var cap := maxi(1, capacity(ev))
	var fill := float(crowd) / float(cap)
	var big := {"ginasio": 0.5, "arena": 1.0, "estadio": 2.5}.get(ev.venue, 1.0) as float
	if fill >= 0.98:
		return 0.15 * big
	if fill < 0.55:
		return -0.35 * big
	if fill < 0.75:
		return -0.12 * big
	return 0.0


static func fill_text(ev: FightEvent, crowd: int) -> String:
	var fill := float(crowd) / float(maxi(1, capacity(ev)))
	if fill >= 0.98:
		return "Casa cheia"
	if fill >= 0.75:
		return "Bom público"
	if fill >= 0.55:
		return "Lugares vazios aparecem na transmissão"
	return "Arena vazia: pega mal para a organização"


## Contas da noite se ela fosse em outra cidade, arena ou faixa de preço (não muda nada).
static func preview(w: GameWorld, ev: FightEvent, city: String, nation: String, type: String, level: int) -> Dictionary:
	var keep := [ev.city, ev.nation, ev.venue, ev.ticket]
	ev.city = city
	ev.nation = nation
	ev.venue = type
	ev.ticket = level
	var pr := Org.projection(w, ev)
	ev.city = keep[0]
	ev.nation = keep[1]
	ev.venue = keep[2]
	ev.ticket = keep[3]
	return pr


# --- Loja da noite ------------------------------------------------------------------------

## Produtos datados, fabricados em lotes de 25. A procura e o gasto
## médio variam com a atração principal e o poder de compra da praça.
## O lote e a oferta da licenciada são travados antes da noite. O público
## ainda pode cair por preço, desistência ou troca de luta principal.
const PRODUCT_COST := 0.36
const ARENA_SHARE := 0.15


static func retail_orders(crowd: int, draw: float) -> int:
	return maxi(0, roundi(crowd * (0.066 + 0.21 * pow(clampf(draw * 0.01, 0.0, 1.0), 1.4))))


static func retail_terms(ev: FightEvent, projection: Dictionary, mode: String) -> Dictionary:
	var orders := retail_orders(int(projection.crowd), float(projection.draw))
	var price_each := snappedf(36.0 * pow(wealth(ev.city), 0.62) * (1.18 if ev.ppv else 1.0), 1.0)
	if mode == "license":
		# A parceira fica com o risco do estoque e paga apenas se houver evento.
		return {"mode": mode, "minimum": snappedf(orders * price_each * 0.16, 100.0)}
	if mode == "own":
		var stock := ceili(orders * 1.08 / 25.0) * 25
		return {"mode": mode, "stock": stock, "price": price_each,
			"batch": snappedf(stock * price_each * PRODUCT_COST, 1.0),
			"staff": snappedf(3400.0 + float(projection.capacity) * 0.76, 100.0)}
	return {}


## Receita e custo são lançados separados no fechamento. Cancelar não
## desfaz a encomenda da gráfica. Só 30% da montagem ficam devidos.
static func retail_result(terms: Dictionary, crowd: int, draw: float, cancelled: bool = false) -> Dictionary:
	if terms.is_empty():
		return {}
	var r := terms.duplicate()
	var sales := 0.0
	var expense := 0.0
	if terms.mode == "own":
		var units := 0 if cancelled else mini(int(terms.stock), retail_orders(crowd, draw))
		sales = units * float(terms.price)
		r["sold"] = units
		r["share"] = snappedf(sales * ARENA_SHARE, 1.0)
		expense = float(terms.batch) + float(terms.staff) * (0.3 if cancelled else 1.0) + float(r.share)
	elif not cancelled:
		sales = float(terms.minimum)
	r["gross"] = sales
	r["cost"] = expense
	r["net"] = sales - expense
	return r


static func retail_block(w: GameWorld, ev: FightEvent) -> String:
	if not w.is_president() or ev == null or ev.tier != 2 or w.event(ev.id) != ev:
		return "A loja é exclusiva das noites da organização."
	if ev.report.has("retail"):
		return "O contrato desta noite já foi assinado."
	if ev.week <= w.week or ev.done or ev.closed or ev.report.has("sales"):
		return "O prazo de produção terminou."
	if not locked(w, ev):
		return "As propostas chegam quando os ingressos entram em venda."
	if Org.event_bouts(w, ev).is_empty():
		return "Feche a primeira luta para receber propostas."
	return ""


static func sign_retail(w: GameWorld, ev: FightEvent, mode: String) -> String:
	var why := retail_block(w, ev)
	if why != "":
		return why
	var terms := retail_terms(ev, Org.projection(w, ev), mode)
	if terms.is_empty():
		return "Proposta inválida."
	ev.report["retail"] = terms
	return ""


# --- Na mão do presidente -------------------------------------------------------------------

static func set_city(w: GameWorld, ev: FightEvent, city: String, nation: String) -> String:
	if locked(w, ev):
		return "Os ingressos já estão à venda: a sede não muda mais."
	ev.city = city
	ev.nation = nation
	return ""


static func set_type(w: GameWorld, ev: FightEvent, type: String) -> String:
	if locked(w, ev):
		return "Os ingressos já estão à venda: a arena não muda mais."
	if not TYPES.has(type):
		return "Arena desconhecida."
	ev.venue = type
	return ""


static func set_ticket(w: GameWorld, ev: FightEvent, level: int) -> String:
	if ev.done or ev.closed or ev.week <= w.week:
		return "Na semana da luta o preço não muda mais."
	ev.ticket = clampi(level, 0, PRICE_K.size() - 1)
	return ""
