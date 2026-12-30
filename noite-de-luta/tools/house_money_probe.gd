extends SceneTree
## Dinheiro da academia preso à luta (HouseMoney): parcela, atraso, renegociação, quebra, sócio,
## aluguel, embalo, ingressos e marca. Tudo sem girar o sorteio do mundo.
const House := preload("res://scripts/systems/house_money.gd")
const Athlete := preload("res://scripts/systems/athlete_money.gd")
const Plan := preload("res://scripts/systems/cash_plan.gd")
var failures := 0


func _check(ok: bool, message: String) -> void:
	if not ok:
		printerr("Falha em ", message)
		failures += 1


func _club(level := 1, cash := 250000.0) -> GameWorld:
	var w := GameWorld.new()
	w.rng.seed = 311
	var t := Team.new()
	t.id = w.new_id()
	t.name = "Maré Alta"
	t.is_user = true
	t.city = "Recife"
	t.reputation = 20.0
	t.balance = cash
	w.teams[t.id] = t
	w.user_team_id = t.id
	if level >= 0:
		House.begin(w, level)
	return w


func _bout(w: GameWorld, tier := 0, city := "Natal") -> Array:
	var ev := FightEvent.new()
	ev.id = w.new_id()
	ev.tier = tier
	ev.week = w.week + 2
	ev.city = city
	ev.name = "Noite 1"
	w.events[ev.id] = ev
	var b := Bout.new()
	b.id = w.new_id()
	b.division = "M77"
	b.week = ev.week
	b.event_id = ev.id
	b.purse_a = {"show": 2000.0, "win": 2000.0}
	b.purse_b = {"show": 2000.0, "win": 2000.0}
	for i in 2:
		var f := FighterGenerator.make(w, "M77", 62.0, 27)
		f.popularity = 30.0
		w.fighters[f.id] = f
		f.bout_id = b.id
		if i == 0:
			b.a = f.id
			f.team_id = w.user_team_id
			f.contract = {"cut": 0.2, "fights": 4}
		else:
			b.b = f.id
	w.bouts[b.id] = b
	ev.bouts = [b.id]
	return [b, w.fighter(b.a)]


func _reload(w: GameWorld) -> void:
	w.biz = JSON.parse_string(JSON.stringify(w.biz))


func _installments() -> void:
	var w := _club()
	var t := w.user_team()
	var part := House.part(w)
	_check(is_equal_approx(part * 8.0, float(House.loan(w).left)), "oito parcelas iguais")
	for i in House.GAP - 1:
		w.week += 1
		House._collect(w)
	_check(t.balance == 250000.0, "nada antes do vencimento")
	w.week += 1
	House._collect(w)
	_check(is_equal_approx(t.balance, 250000.0 - part), "primeira parcela")
	House._collect(w)
	_check(is_equal_approx(t.balance, 250000.0 - part), "sem cobrança dupla na mesma semana")
	_reload(w)
	var before := t.balance
	_check(House.pay_early(w) == "" and is_equal_approx(before - t.balance, House.early_price(w)), "antecipação com desconto")
	_check(is_equal_approx(House.part(w), part), "a parcela seguinte não muda")
	t.balance = 9000000.0
	while not House.loan(w).is_empty() and w.week < 400:
		w.week += 1
		House._collect(w)
	_check(House.loan(w).is_empty() and w.biz.get("partner", 0) == 0, "dívida quitada sem sócio")


func _late() -> void:
	var w := _club(1, 1000.0)
	var t := w.user_team()
	t.facilities["tatame"] = 2
	var owed := float(House.loan(w).left)
	w.week = int(House.loan(w).due)
	House._collect(w)
	_check(int(House.loan(w).late) == 1 and float(House.loan(w).left) > owed and t.balance == 1000.0, "primeiro atraso com multa")
	w.week += House.GRACE
	_reload(w)
	House._collect(w)
	_check(int(House.loan(w).late) == 2 and Facilities.level(t, "tatame") == 1, "segundo atraso leva estrutura")
	w.week += House.GRACE
	House._collect(w)
	_check(House.loan(w).is_empty() and is_equal_approx(t.balance, Career.BAILOUT_CASH) and House.partner_cut(w) > 0.0, "terceiro atraso traz o sócio")
	_check(float(w.life.get("bailout", 0.0)) == 1.0, "quebra contada na carreira")
	w.week += House.PARTNER_WEEKS
	_check(House.partner_cut(w) == 0.0, "sócio sai no prazo")
	var paid := _club(1, 1000.0)
	paid.week = int(House.loan(paid).due)
	House._collect(paid)
	paid.user_team().balance = 900000.0
	paid.week += House.GRACE
	House._collect(paid)
	_check(int(House.loan(paid).late) == 0 and int(House.loan(paid).n) == 7, "quem paga o atraso limpa o nome")


func _deal() -> void:
	var w := _club()
	var part := House.part(w)
	var quote := House.stretched_part(w)
	_check(House.stretch(w) == "" and is_equal_approx(House.part(w), quote), "prazo renegociado pelo valor mostrado")
	_check(House.part(w) < part * 0.62 and int(House.loan(w).n) == 16, "parcela menor e o dobro de vezes")
	_reload(w)
	_check(House.stretch(w) != "" and not House.can_stretch(w), "renegociação única")


func _nights() -> void:
	var w := _club()
	var t := w.user_team()
	var state := w.rng.state
	var pair := _bout(w)
	state = w.rng.state
	var b: Bout = pair[0]
	var f: Fighter = pair[1]
	var home := House.gate(w, b, f)
	w.event(b.event_id).city = "Recife"
	_check(House.gate(w, b, f) > home, "torcida da cidade compra mais")
	w.event(b.event_id).tier = 2
	_check(House.gate(w, b, f) > home * 3.0, "noite grande paga mais")
	w.event(b.event_id).tier = 0
	var safe := House.patch(w, b, f, false)
	_check(House.patch(w, b, f, true) > safe * 1.9, "marca de risco paga mais")
	var plan := Plan.forecast(w)
	_check(plan.rows[2].lines.has("Ingressos da academia") and is_equal_approx(float(plan.rows[2].lines["Marca na luta"]), safe), "luta no fluxo de caixa")
	House.set_risk(w, b, f, true)
	_reload(w)
	_check(House.on_risk(w, b, f), "escolha guardada na carreira")
	var cash := t.balance
	var seats := House.gate(w, b, f)
	House.on_bout(w, b, f, false)
	_check(is_equal_approx(t.balance - cash, seats), "derrota no risco fica só com ingressos")
	House.set_risk(w, b, f, false)
	var low := House.pulse(w)
	cash = t.balance
	seats = House.gate(w, b, f)
	House.on_bout(w, b, f, true)
	_check(is_equal_approx(t.balance - cash, seats + safe), "vitória no fixo soma os dois")
	_check(House.pulse(w) > low + 0.1, "vitória embala a casa")
	var demand := Career.student_demand(w)
	w.biz["pulse"] = 0.0
	_check(Career.student_demand(w) < demand, "casa parada perde alunos")
	_check(state == w.rng.state, "sem girar o sorteio do mundo")


func _old() -> void:
	var w := _club(-1)
	_check(House.loan(w).is_empty() and House.rent_k(w) == 1.0, "carreira antiga sem dívida nem aumento retroativo")
	House.week(w)
	_check(int(w.biz.lease) == w.year(), "aluguel passa a contar de agora")
	var rent := Career.rent(w)
	w.week += 53
	_check(Career.rent(w) > rent * 1.05, "aluguel sobe na virada do ano")
	w.week += 52 * 30
	_check(is_equal_approx(House.rent_k(w), House.RENT_MAX), "aluguel tem teto")
	w.role = "atleta"
	var cash := w.user_team().balance
	var pair := _bout(w)
	House.on_bout(w, pair[0], pair[1], true)
	House.week(w)
	_check(w.user_team().balance == cash, "atleta não recebe conta de academia")


## Modo Atleta: quem fica parado paga mais à equipe, a lesão não conta e a luta zera.
func _athlete() -> void:
	var w := _club(-1)
	w.role = "atleta"
	var f: Fighter = _bout(w)[1]
	f.last_fight_week = -999
	_check(Athlete.dues(w, f) == 0.0, "atleta de carreira antiga não paga mensalidade")
	Athlete.begin(w, f)
	var base := Athlete.dues(w, f)
	_check(base > 0.0, "mensalidade do atleta novo")
	w.week += Athlete.IDLE - 1
	_check(Athlete.dues(w, f) == base, "mensalidade antes de meio ano")
	w.week += 1
	_check(is_equal_approx(Athlete.idle_rate(w, f), 2.0), "meio ano parado dobra a mensalidade")
	w.week += 500
	_check(Athlete.idle_rate(w, f) == Athlete.IDLE_MAX, "teto da mensalidade")
	f.injury = {"name": "mão", "weeks": 4}
	_check(Athlete.dues(w, f) == base, "lesionado não paga a mais")
	f.injury = {}
	f.last_fight_week = w.week
	_check(Athlete.dues(w, f) == base, "luta zera a contagem")
	w.athlete.erase("debt")
	w.user_team().balance = 0.0
	Fortuna.spend(f, Fortuna.cash(f))
	Athlete.week(w, f)
	_check(is_equal_approx(float(Athlete.debt(w).get("left", 0.0)), base), "mensalidade sem dinheiro vira dívida nova")


func _initialize() -> void:
	_athlete()
	_installments()
	_late()
	_deal()
	_nights()
	_old()
	print("Dinheiro da casa · falhas ", failures)
	quit(1 if failures else 0)
