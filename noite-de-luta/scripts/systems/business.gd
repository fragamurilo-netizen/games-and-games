class_name Business
extends RefCounted
## Negócios da academia: o dinheiro que não vem das bolsas. O empresário decide o preço da
## mensalidade, abre turmas além da de MMA (infantil, feminina, condicionamento), abre a loja,
## fecha o patrocínio da academia com uma marca e marca seminários com os atletas que têm nome.
## Tudo roda na semana (`week`, chamado em Career._finances) e entra no saldo da semana (`net`).
##
## w.biz = {"price": "popular|normal|premium", "classes": {"kids": semana, ...}, "store": 0-2,
##          "sponsor": {...} ou {}, "offers": [{...}], "next_offer": semana, "sem": {"id": semana}}

const PRICES := {
	"popular": {"name": "Popular", "fee": 0.75, "demand": 1.25},
	"normal": {"name": "Normal", "fee": 1.0, "demand": 1.0},
	"premium": {"name": "Premium", "fee": 1.4, "demand": 0.7},
}
const PRICE_ORDER := ["popular", "normal", "premium"]

## Turmas além da de MMA: procura base, procura por ponto de reputação, mensalidade por semana,
## salário do professor por semana e o custo de abrir.
const CLASSES := {
	"kids": {"name": "Turma infantil", "base": 20.0, "rep": 0.35, "fee": 22.0, "wage": 350.0, "setup": 4000.0},
	"fem": {"name": "Turma feminina", "base": 16.0, "rep": 0.3, "fee": 30.0, "wage": 400.0, "setup": 5000.0},
	"fit": {"name": "Condicionamento", "base": 30.0, "rep": 0.25, "fee": 26.0, "wage": 450.0, "setup": 7000.0},
}
const CLASS_ORDER := ["kids", "fem", "fit"]
## Lançamento e notícia de cada abertura (frases inteiras, para a tradução).
const CLASS_OPEN := {
	"kids": ["Abertura da turma infantil", "%s abre a turma infantil."],
	"fem": ["Abertura da turma feminina", "%s abre a turma feminina."],
	"fit": ["Abertura da turma de condicionamento", "%s abre a turma de condicionamento."],
}

## Loja: [nome, custo para chegar ao nível, notícia].
const STORE := [["Sem loja", 0.0, ""], ["Lojinha no balcão", 12000.0, "%s abre uma lojinha no balcão."], ["Loja online", 40000.0, "%s abre a loja online."]]

## Marcas fictícias do patrocínio: palavra forte e o ramo.
const BRAND_WORDS := ["Trovão", "Garra", "Punho de Ferro", "Raiz", "Vulcão", "Aço", "Fôlego", "Leão do Norte", "Cobra", "Tatame",
	"Bigorna", "Ciclone", "Ponte Alta", "Sol Nascente", "Muralha", "Faísca", "Pantera", "Rochedo", "Maré", "Cometa"]
## [ramo, sufixo da marca, peso do valor]
const BRAND_KINDS := [["Suplementos", "Nutrition", 1.0], ["Material de luta", "Fight Wear", 1.1], ["Bebida esportiva", "Energy", 1.25],
	["Açaí", "Açaí", 0.8], ["Concessionária", "Motors", 1.15], ["Banco", "Bank", 1.3], ["Aplicativo de entrega", "Delivery", 1.05]]
## Tipos de contrato: [chave, nome, semanas, peso do valor fixo, bônus por vitória (em semanas do fixo)].
const DEALS := [["fixo", "Valor fixo", 52, 1.0, 0.0], ["curto", "Contrato curto", 26, 1.2, 0.0], ["vitorias", "Fixo menor e bônus por vitória", 52, 0.6, 1.5]]

const SEMINAR_POP := 25.0
const SEMINAR_GAP := 8


# --- Mensalidade e alunos ------------------------------------------------------------------

static func price(w: GameWorld) -> String:
	return String(w.biz.get("price", "normal"))


static func price_fee_k(w: GameWorld) -> float:
	return float((PRICES[price(w)] as Dictionary)["fee"])


## O premium só segura gente com nome e estrutura; o popular enche o tatame.
static func price_demand_k(w: GameWorld) -> float:
	var p := price(w)
	if p == "premium":
		var t := w.user_team()
		return clampf(0.55 + Facilities.total(t) * 0.02 + t.reputation / 300.0, 0.55, 0.95)
	return float((PRICES[p] as Dictionary)["demand"])


static func set_price(w: GameWorld, p: String) -> void:
	if PRICES.has(p):
		w.biz["price"] = p


## Alunos e mensalidades da turma de MMA com outro preço (prévia na tela).
static func preview(w: GameWorld, p: String) -> Array:
	var configured := w.biz.has("price")
	var keep := price(w)
	set_price(w, p)
	var out := [Career.students(w), Career.tuition(w)]
	if configured:
		w.biz["price"] = keep
	else:
		w.biz.erase("price")
	return out


# --- Turmas --------------------------------------------------------------------------------

static func class_open(w: GameWorld, key: String) -> bool:
	return (w.biz.get("classes", {}) as Dictionary).has(key)


## A cidade do lado enche mais as turmas (ver Season).
static func _support_k(w: GameWorld) -> float:
	var v := Season.value_of(w) if not w.support.is_empty() else 50.0
	return 0.7 + v / 100.0 * 0.6


static func class_cap(w: GameWorld) -> int:
	return 25 + 20 * Facilities.level(w.user_team(), "tatame")


static func class_demand(w: GameWorld, key: String) -> int:
	var c: Dictionary = CLASSES[key]
	var t := w.user_team()
	var d := (float(c["base"]) + t.reputation * float(c["rep"])) * _support_k(w) * price_demand_k(w)
	if key == "fit":
		d *= 1.0 + 0.15 * Facilities.level(t, "fisico")
	return int(round(d))


static func class_students(w: GameWorld, key: String) -> int:
	return mini(class_demand(w, key), class_cap(w)) if class_open(w, key) else 0


static func class_fees(w: GameWorld, key: String, open_too: bool = false) -> float:
	if not class_open(w, key) and not open_too:
		return 0.0
	var n := mini(class_demand(w, key), class_cap(w))
	return snappedf(float(n) * float(CLASSES[key]["fee"]) * price_fee_k(w) * Facilities.fee_k(w.user_team()), 1.0)


## Saldo da turma por semana (mensalidades menos o professor).
static func class_net(w: GameWorld, key: String, open_too: bool = false) -> float:
	return class_fees(w, key, open_too) - float(CLASSES[key]["wage"])


static func open_class(w: GameWorld, key: String) -> String:
	var t := w.user_team()
	if class_open(w, key):
		return ""
	var cost := float(CLASSES[key]["setup"])
	if t.balance < cost:
		return "Falta caixa: abrir a turma custa %s." % Fmt.money(cost)
	t.add_money(w.week, String(CLASS_OPEN[key][0]), -cost)
	var cl: Dictionary = w.biz.get("classes", {})
	cl[key] = w.week
	w.biz["classes"] = cl
	w.add_news("equipe", String(CLASS_OPEN[key][1]) % t.name, [], true)
	return ""


static func close_class(w: GameWorld, key: String) -> void:
	var cl: Dictionary = w.biz.get("classes", {})
	cl.erase(key)
	w.biz["classes"] = cl


static func classes_fees(w: GameWorld) -> float:
	var s := 0.0
	for k: String in CLASS_ORDER:
		s += class_fees(w, k)
	return s


static func classes_wages(w: GameWorld) -> float:
	var s := 0.0
	for k: String in CLASS_ORDER:
		if class_open(w, k):
			s += float(CLASSES[k]["wage"])
	return s


# --- Loja ----------------------------------------------------------------------------------

static func store_level(w: GameWorld) -> int:
	return int(w.biz.get("store", 0))


## Quanto a loja vende por semana (já descontado o custo da mercadoria): os alunos compram, e os
## lutadores com nome e os campeões vendem camiseta.
static func store_income(w: GameWorld, lvl: int = -1) -> float:
	var l := store_level(w) if lvl < 0 else lvl
	if l <= 0:
		return 0.0
	var fame := 0.0
	for f: Fighter in w.user_fighters():
		fame += pow(maxf(0.0, f.popularity - 10.0), 1.6) * 0.15
		if w.rank_of(f) == 0:
			fame += 250.0
	var n := Career.students(w) + total_class_students(w)
	var v := 200.0 + float(n) * 2.0 + fame
	return snappedf(v * (1.0 if l == 1 else 2.2), 10.0)


static func store_next_cost(w: GameWorld) -> float:
	var l := store_level(w)
	return float((STORE[l + 1] as Array)[1]) if l + 1 < STORE.size() else 0.0


static func upgrade_store(w: GameWorld) -> String:
	var t := w.user_team()
	var l := store_level(w)
	if l + 1 >= STORE.size():
		return "A loja já está no máximo."
	var cost := store_next_cost(w)
	if t.balance < cost:
		return "Falta caixa: a loja custa %s." % Fmt.money(cost)
	t.add_money(w.week, String((STORE[l + 1] as Array)[0]), -cost)
	w.biz["store"] = l + 1
	w.add_news("equipe", String((STORE[l + 1] as Array)[2]) % t.name, [], true)
	return ""


static func total_class_students(w: GameWorld) -> int:
	var n := 0
	for k: String in CLASS_ORDER:
		n += class_students(w, k)
	return n


# --- Patrocínio da academia ----------------------------------------------------------------

## A renovação assinada nas últimas semanas não apaga o saldo do
## contrato em vigor. A luta pode ocorrer antes do fechamento semanal.
static func sponsor_at(w: GameWorld, week: int) -> Dictionary:
	var active: Dictionary = w.biz.get("sponsor", {})
	if week > int(active.get("until", -1)):
		active = active.get("next", {})
	if week < int(active.get("start", 0)) or week > int(active.get("until", -1)):
		return {}
	return active


static func sponsor(w: GameWorld) -> Dictionary:
	return sponsor_at(w, w.week)


static func offers(w: GameWorld) -> Array:
	return w.biz.get("offers", [])


## O valor que uma marca paga por semana pela academia agora: reputação, campeões, o lutador
## mais famoso e os alunos.
static func sponsor_value(w: GameWorld) -> float:
	var t := w.user_team()
	var champs := 0
	var top := 0.0
	for f: Fighter in w.user_fighters():
		if w.rank_of(f) == 0:
			champs += 1
		top = maxf(top, f.popularity)
	return 150.0 + t.reputation * 22.0 + champs * 350.0 + top * 6.0 + float(Career.students(w)) * 1.5


## Fixo por semana do contrato (ou da proposta).
static func weekly(d: Dictionary) -> float:
	return float(d.get("wk", 0.0))


## A marca antecipa um quinto do fixo e desconta 6% somente da
## parcela adiantada. Vitórias e o adicional do estúdio não entram.
const ADVANCE_SHARE := 0.20
const ADVANCE_DISCOUNT := 0.06


static func sponsor_quote(w: GameWorld, o: Dictionary, advance: bool) -> Dictionary:
	var weeks := int(o["weeks"])
	var hold := snappedf(weekly(o) * ADVANCE_SHARE, 1.0) if advance else 0.0
	var fee := snappedf(hold * weeks * ADVANCE_DISCOUNT, 1.0)
	var upfront := hold * weeks - fee
	var per_week := weekly(o) * Facilities.media_k(w.user_team()) - hold
	var start := maxi(w.week, int(sponsor(w).get("until", w.week - 1)) + 1)
	return {"hold": hold, "fee": fee, "upfront": upfront, "net": per_week,
		"total": upfront + per_week * weeks, "start": start, "until": start + weeks - 1}


## Uma única base para o extrato, o orçamento e o pagamento. A mídia
## incide sobre o fixo bruto e a parcela já antecipada sai uma vez.
static func receipt(w: GameWorld, deal: Dictionary) -> float:
	return weekly(deal) * Facilities.media_k(w.user_team()) - float(deal.get("hold", 0.0))


static func sponsor_weekly(w: GameWorld) -> float:
	return receipt(w, sponsor(w))


## Nova leva de propostas quando não há marca (ou a atual está acabando) e o tempo chegou.
static func _roll_offers(w: GameWorld) -> void:
	var t := w.user_team()
	var s := sponsor(w)
	var lst: Array = offers(w).filter(func(o: Dictionary) -> bool: return int(o["expires"]) >= w.week)
	w.biz["offers"] = lst
	if not lst.is_empty():
		return
	if s.has("next") or (not s.is_empty() and int(s.get("until", 0)) - w.week > 4):
		return
	if w.week < int(w.biz.get("next_offer", 0)):
		return
	# Academia sem nome quase não chama atenção de marca.
	if t.reputation < 12.0 and w.user_fighters().is_empty():
		return
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed, w.week, "patrocinio"])
	w.biz["next_offer"] = w.week + r.randi_range(6, 12) - int(t.reputation / 25.0)
	var base := sponsor_value(w)
	var n := 2 if t.reputation < 40.0 else 3
	var kinds: Array = BRAND_KINDS.duplicate()
	for i in n:
		var ki: Array = kinds.pop_at(r.randi_range(0, kinds.size() - 1))
		var deal: Array = DEALS[i % DEALS.size()] if i < DEALS.size() else DEALS[r.randi_range(0, DEALS.size() - 1)]
		var v := base * float(ki[2]) * r.randf_range(0.85, 1.15)
		var name := "%s %s" % [BRAND_WORDS[r.randi_range(0, BRAND_WORDS.size() - 1)], String(ki[1])]
		# Numeração própria: o id do mundo também semeia lutas e não pode andar por causa de marca.
		w.biz["seq"] = int(w.biz.get("seq", 0)) + 1
		lst.append({"id": int(w.biz["seq"]), "name": name, "kind": String(ki[0]), "deal": String(deal[0]), "weeks": int(deal[2]),
			"wk": snappedf(v * float(deal[3]), 10.0), "bonus": snappedf(v * float(deal[4]), 10.0), "expires": w.week + 3})
	w.biz["offers"] = lst


static func deal_name(d: Dictionary) -> String:
	for it: Array in DEALS:
		if it[0] == String(d.get("deal", "fixo")):
			return String(it[1])
	return ""


## O id é conferido novamente ao assinar. Uma segunda chamada com
## o mesmo botão não pode lançar outro adiantamento no caixa.
static func accept_offer(w: GameWorld, o: Dictionary, advance: bool = false) -> bool:
	var t := w.user_team()
	var current := sponsor(w)
	if t == null or w.is_president() or current.has("next"):
		return false
	var s := {}
	for candidate: Dictionary in offers(w):
		if int(candidate.id) == int(o.get("id", -1)) and int(candidate.expires) >= w.week:
			s = candidate.duplicate()
			break
	if s.is_empty():
		return false
	var terms := sponsor_quote(w, s, advance)
	s["start"] = terms.start
	s["until"] = terms.until
	if advance:
		s["hold"] = terms.hold
		s["upfront"] = terms.upfront
		t.add_money(w.week, "Adiantamento de %s" % String(s.name), terms.upfront)
		Season.bump(w, "sponsor", terms.upfront)
	if current.is_empty():
		w.biz["sponsor"] = s
	else:
		current["next"] = s
	w.biz["offers"] = []
	w.biz["next_offer"] = int(s["until"]) - 4
	w.add_news("equipe", "%s assina com a %s por %s. A partir de %s, a marca paga %s por semana." % [
		t.name, String(s.name), Fmt.plural(int(s.weeks), "semana", "semanas"), GameWorld.week_short(terms.start), Fmt.money(terms.net)], [], true)
	return true


static func decline_offers(w: GameWorld) -> void:
	w.biz["offers"] = []


## Vitória de um lutador da casa: o patrocínio por resultado paga o bônus.
static func on_win(w: GameWorld, f: Fighter) -> void:
	var s := sponsor(w)
	if s.is_empty() or int(s.get("until", 0)) < w.week or float(s.get("bonus", 0.0)) <= 0.0:
		return
	var t := w.user_team()
	t.add_money(w.week, "Bônus de vitória: %s" % String(s["name"]), float(s["bonus"]))


# --- Seminários ----------------------------------------------------------------------------

## Por que ele não pode dar seminário agora ("" = pode).
static func seminar_block(w: GameWorld, f: Fighter) -> String:
	if not f.is_pro() or f.popularity < SEMINAR_POP:
		return "Ainda sem nome para lotar um seminário."
	if not f.injury.is_empty():
		return "Machucado."
	var b := Camp.bout_of(w, f)
	if b != null and b.week - w.week <= 3:
		return "Luta perto: o foco é o camp."
	var last := int((w.biz.get("sem", {}) as Dictionary).get(str(f.id), -99))
	if w.week - last < SEMINAR_GAP:
		return "Deu seminário há pouco. Volta em %s." % Fmt.plural(SEMINAR_GAP - (w.week - last), "semana", "semanas")
	return ""


## Quanto o seminário rende para a academia: cresce rápido com a fama.
static func seminar_fee(f: Fighter) -> float:
	return snappedf(300.0 + pow(f.popularity, 1.7) * 1.0, 50.0)


## O seminário: a casa fica com o ingresso, ele perde a semana de treino e ganha um pouco de nome.
## Devolve {text, fee}.
static func seminar(w: GameWorld, f: Fighter) -> Dictionary:
	if seminar_block(w, f) != "":
		return {"text": "", "fee": 0.0}
	var t := w.user_team()
	var fee := seminar_fee(f)
	t.add_money(w.week, "Seminário de %s" % f.short_name(), fee)
	var sem: Dictionary = w.biz.get("sem", {})
	sem[str(f.id)] = w.week
	w.biz["sem"] = sem
	f.training["off"] = w.week
	f.popularity = minf(100.0, f.popularity + 0.6)
	var d := 1.0
	var text := "%s lotou o tatame no seminário." % f.short_name()
	if Persona.has(f, "mercenario") or Persona.has(f, "showman") or Persona.has(f, "falastrao"):
		d = 3.0
		text = "%s adorou o palco e lotou o tatame no seminário." % f.short_name()
	elif Persona.has(f, "disciplinado"):
		d = -1.0
		text = "%s deu o seminário, mas preferia estar treinando." % f.short_name()
	Morale.bump(w, f, d, "Seminário")
	Season.bump(w, "sponsor", fee)
	return {"text": text, "fee": fee}


# --- A semana ------------------------------------------------------------------------------

## Saldo semanal dos negócios fora a turma de MMA (turmas, loja e patrocínio).
static func net(w: GameWorld) -> float:
	return classes_fees(w) - classes_wages(w) + store_income(w) + sponsor_weekly(w)


## Chamado em Career._finances: entra o dinheiro de cada negócio e chegam as propostas de marca.
static func week(w: GameWorld) -> void:
	var t := w.user_team()
	if t == null or w.is_president():
		return
	var cf := classes_fees(w)
	if cf > 0.0:
		t.add_money(w.week, "Mensalidades das turmas", cf)
	var cw := classes_wages(w)
	if cw > 0.0:
		t.add_money(w.week, "Professores das turmas", -cw)
	var si := store_income(w)
	if si > 0.0:
		t.add_money(w.week, "Vendas da loja", si)
	var previous: Dictionary = w.biz.get("sponsor", {})
	var s := sponsor(w)
	if not previous.is_empty() and w.week > int(previous.until):
		w.add_news("equipe", "Acabou o contrato de patrocínio com a %s." % String(previous.name), [], true)
		w.biz["sponsor"] = s
	if not s.is_empty():
		var earned := receipt(w, s)
		t.add_money(w.week, "Patrocínio: %s" % String(s.name), earned)
		Season.bump(w, "sponsor", earned)
	_roll_offers(w)
