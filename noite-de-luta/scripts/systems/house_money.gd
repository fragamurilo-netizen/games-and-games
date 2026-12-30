extends RefCounted
## O dinheiro da academia que depende de lutar. Quatro peças:
##   dívida herdada, com parcela a cada treze semanas e consequência para quem não paga;
##   aluguel que sobe na virada do ano;
##   embalo da casa: vitória recente enche o tatame, casa parada esvazia;
##   cota de ingressos e marca no calção, pagas só quando alguém da equipe luta.
## Tudo mora em `w.biz`. Carreira de antes desta regra não tem dívida e começa a contar daqui.

const LOANS := [
	{"left": 280000.0, "n": 8},
	{"left": 420000.0, "n": 8},
	{"left": 520000.0, "n": 8},
]
const GAP := 13
## Atraso: multa sobre a parcela e o prazo de cada nova cobrança. Na terceira o banco executa.
const FINE := 0.05
const GRACE := 4
const STRIKES := 3
## Pagar antes da hora dá desconto; esticar o prazo, uma vez só, sai caro.
const EARLY := 0.05
const STRETCH := 0.18
## Sócio que entra quando a casa quebra: leva parte do que as lutas rendem.
const PARTNER_CUT := 0.2
const PARTNER_WEEKS := 104

const RENT_UP := 0.07
const RENT_MAX := 2.2

## Embalo da casa, de 0 a 1. Cai pela metade em cerca de cinco meses sem luta.
const PULSE_DROP := 0.965
const PULSE_START := 0.6

## Ingresso: o que sobra por lugar vendido em cada nível de evento. Marca: o fixo por luta.
const SEAT := [30.0, 50.0, 80.0]
const PATCH := [2600.0, 6500.0, 16000.0]
## Marca que só paga com vitória.
const RISK := 2.1


static func begin(w: GameWorld, level: int) -> void:
	var deal: Dictionary = LOANS[clampi(level, 0, LOANS.size() - 1)]
	w.biz["loan"] = {"left": float(deal.left), "n": int(deal.n), "due": w.week + GAP, "late": 0, "paid": 0}
	w.biz["lease"] = w.year()
	w.biz["pulse"] = PULSE_START
	w.add_news("equipe", "A %s vem com uma dívida de %s com o banco, em %d parcelas a cada três meses. A primeira vence em %s." % [w.user_team().name, Fmt.money(float(deal.left)), int(deal.n), GameWorld.week_short(w.week + GAP)], [], true)


# --- Dívida -------------------------------------------------------------------------------

static func loan(w: GameWorld) -> Dictionary:
	return w.biz.get("loan", {})


static func part(w: GameWorld) -> float:
	var l := loan(w)
	return snappedf(float(l.left) / maxf(1.0, float(l.n)), 10.0) if not l.is_empty() else 0.0


static func weeks_left(w: GameWorld) -> int:
	return int(loan(w).get("due", w.week)) - w.week


static func _paid(w: GameWorld, value: float) -> void:
	var l := loan(w)
	l.left = maxf(0.0, float(l.left) - value)
	l.n = int(l.n) - 1
	l.paid = int(l.paid) + 1
	l.late = 0
	if int(l.n) <= 0 or float(l.left) < 1.0:
		w.biz.erase("loan")
		w.add_news("equipe", "A %s quitou a dívida herdada. A partir de agora, o que as lutas rendem fica na casa." % w.user_team().name, [], true)


static func early_price(w: GameWorld) -> float:
	return snappedf(part(w) * (1.0 - EARLY), 10.0)


static func pay_early(w: GameWorld) -> String:
	if loan(w).is_empty():
		return "Não há dívida em aberto."
	var price := early_price(w)
	var t := w.user_team()
	if t.balance < price:
		return "O caixa não cobre a parcela."
	var value := part(w)
	t.add_money(w.week, "Parcela antecipada da dívida", -price)
	loan(w).due = int(loan(w).due) + GAP
	_paid(w, value)
	return ""


static func can_stretch(w: GameWorld) -> bool:
	var l := loan(w)
	return not l.is_empty() and not bool(l.get("stretched", false))


## O dobro de parcelas, cada uma pouco maior que a metade.
static func stretched_part(w: GameWorld) -> float:
	var l := loan(w)
	return snappedf(float(l.left) * (1.0 + STRETCH) / maxf(1.0, float(l.n) * 2.0), 10.0) if not l.is_empty() else 0.0


static func stretch(w: GameWorld) -> String:
	if not can_stretch(w):
		return "O banco só renegocia uma vez."
	var l := loan(w)
	l.left = snappedf(float(l.left) * (1.0 + STRETCH), 10.0)
	l.n = int(l.n) * 2
	l.stretched = true
	l.late = 0
	l.due = maxi(int(l.due), w.week + GRACE)
	w.add_news("equipe", "A %s renegociou a dívida: %s de %s, com juros." % [w.user_team().name, Fmt.plural(int(l.n), "parcela", "parcelas"), Fmt.money(part(w))], [], true)
	return ""


static func _collect(w: GameWorld) -> void:
	var l := loan(w)
	if l.is_empty() or w.week < int(l.due):
		return
	var t := w.user_team()
	var value := part(w)
	if t.balance >= value:
		t.add_money(w.week, "Parcela da dívida herdada", -value)
		l.due = w.week + GAP
		_paid(w, value)
		return
	l.late = int(l.late) + 1
	l.left = float(l.left) + snappedf(value * FINE, 10.0)
	l.due = w.week + GRACE
	if int(l.late) >= STRIKES:
		_broke(w)
	elif int(l.late) == 2:
		var lost := _seize(w)
		w.add_news("equipe", "Segundo atraso: %s. Falta uma cobrança para o banco executar a dívida da %s." % [lost, t.name], [], true)
	else:
		w.add_news("equipe", "A parcela de %s venceu e o caixa da %s não cobriu. O banco cobra de novo em %s, com multa." % [Fmt.money(value), t.name, Fmt.plural(GRACE, "semana", "semanas")], [], true)


## O banco leva o equipamento mais caro da casa; sem equipamento, sai o profissional mais caro.
static func _seize(w: GameWorld) -> String:
	var t := w.user_team()
	var best := ""
	for key: String in Facilities.KEYS:
		var lv := Facilities.level(t, key)
		if lv > 0 and (best == "" or Facilities.cost(key, lv) > Facilities.cost(best, Facilities.level(t, best))):
			best = key
	if best != "":
		var lv := Facilities.level(t, best)
		var worth := snappedf(Facilities.cost(best, lv) * 0.4, 10.0)
		t.facilities[best] = lv - 1
		loan(w).left = maxf(10.0, float(loan(w).left) - worth)
		return "o banco levou parte da estrutura (%s) e abateu %s" % [Facilities.part_name(best).to_lower(), Fmt.money(worth)]
	if not t.staff.is_empty():
		var out: Dictionary = t.staff[0]
		for s: Dictionary in t.staff:
			if float(s.wage) > float(out.wage):
				out = s
		StaffMarket.leave(w, out)
		return "%s deixou a equipe com medo de não receber" % String(out.name)
	return "o nome da casa foi para o cadastro de devedores"


## A casa quebra e um sócio cobre o banco. A carreira continua, com menos nome e dividindo o que
## as lutas rendem.
static func _broke(w: GameWorld) -> void:
	var t := w.user_team()
	var debt := float(loan(w).left)
	w.biz.erase("loan")
	if t.balance < Career.BAILOUT_CASH:
		t.add_money(w.week, "Aporte do novo sócio", Career.BAILOUT_CASH - t.balance)
	t.reputation = maxf(minf(t.reputation, 8.0), t.reputation - 6.0)
	w.life["bailout"] = float(w.life.get("bailout", 0.0)) + 1.0
	w.biz["partner"] = w.week + PARTNER_WEEKS
	Season.nudge(w, -4.0, "Dívida executada pelo banco")
	w.add_news("equipe", "A %s quebrou. Um sócio pagou os %s que faltavam e fica com %d%% do que as lutas renderem por dois anos." % [t.name, Fmt.money(debt), roundi(PARTNER_CUT * 100.0)], [], true)


static func partner_cut(w: GameWorld) -> float:
	return PARTNER_CUT if w.week < int(w.biz.get("partner", -1)) else 0.0


# --- Aluguel e embalo ---------------------------------------------------------------------

static func rent_k(w: GameWorld) -> float:
	return minf(RENT_MAX, pow(1.0 + RENT_UP, float(maxi(0, w.year() - int(w.biz.get("lease", w.year()))))))


static func pulse(w: GameWorld) -> float:
	return clampf(float(w.biz.get("pulse", PULSE_START)), 0.0, 1.0)


## O que o embalo faz com a procura de alunos.
static func demand_k(w: GameWorld) -> float:
	return lerpf(0.35, 1.06, pulse(w))


static func pulse_name(w: GameWorld) -> String:
	var v := pulse(w)
	return "Casa cheia" if v >= 0.8 else ("Bom momento" if v >= 0.5 else ("Esfriando" if v >= 0.25 else "Esquecida"))


# --- O que cada luta rende ----------------------------------------------------------------

static func _tier(w: GameWorld, b: Bout) -> int:
	var ev := w.event(b.event_id)
	return clampi(ev.tier if ev != null else 0, 0, 2)


## Ingressos que a academia vende para a torcida do atleta: fama dele, nome da casa e alunos.
static func tickets(w: GameWorld, b: Bout, f: Fighter) -> int:
	var t := w.user_team()
	var ev := w.event(b.event_id)
	var fans := 25.0 + f.popularity * 2.1 + t.reputation * 1.4 + float(Career.students(w)) * 0.3
	if ev != null and t.city != "" and ev.city == t.city:
		fans *= 1.6
	if b.title:
		fans *= 1.5
	elif b.main_event:
		fans *= 1.25
	return roundi(fans * lerpf(0.75, 1.2, pulse(w)))


static func gate(w: GameWorld, b: Bout, f: Fighter) -> float:
	return snappedf(float(tickets(w, b, f)) * float(SEAT[_tier(w, b)]) * (1.0 - partner_cut(w)), 10.0)


static func on_risk(w: GameWorld, b: Bout, f: Fighter) -> bool:
	return (w.biz.get("patch", {}) as Dictionary).has("%d:%d" % [b.id, f.id])


## A marca no calção paga um fixo pela luta ou, no risco, mais que o dobro só com vitória.
static func set_risk(w: GameWorld, b: Bout, f: Fighter, risk: bool) -> void:
	var picks: Dictionary = w.biz.get("patch", {})
	var key := "%d:%d" % [b.id, f.id]
	if risk:
		picks[key] = b.week
	else:
		picks.erase(key)
	w.biz["patch"] = picks


static func patch(w: GameWorld, b: Bout, f: Fighter, risk: bool) -> float:
	var v := float(PATCH[_tier(w, b)]) * (0.4 + f.popularity / 55.0) * Repute.sponsor_k(f)
	if b.title:
		v *= 1.6
	return snappedf(v * (RISK if risk else 1.0) * (1.0 - partner_cut(w)), 10.0)


## Chamado depois da bolsa, uma vez por atleta da casa.
static func on_bout(w: GameWorld, b: Bout, f: Fighter, won: bool) -> void:
	if w.role != "empresario":
		return
	var t := w.user_team()
	var seats := gate(w, b, f)
	t.add_money(w.week, "Ingressos: %s" % f.short_name(), seats)
	var risk := on_risk(w, b, f)
	var brand := patch(w, b, f, risk) if won or not risk else 0.0
	if brand > 0.0:
		t.add_money(w.week, "Marca na luta: %s" % f.short_name(), brand)
	b.result["house"] = [seats, brand, risk]
	w.biz["pulse"] = clampf(pulse(w) + 0.02 + 0.01 * _tier(w, b) + (0.13 + 0.05 * _tier(w, b) if won else 0.0) + (0.25 if won and b.title else 0.0), 0.0, 1.0)


static func week(w: GameWorld) -> void:
	if w.role != "empresario" or w.user_team() == null:
		return
	if not w.biz.has("lease"):
		w.biz["lease"] = w.year()
	w.biz["pulse"] = pulse(w) * PULSE_DROP
	var picks: Dictionary = w.biz.get("patch", {})
	for key: String in picks.keys():
		if int(picks[key]) < w.week:
			picks.erase(key)
	_collect(w)
