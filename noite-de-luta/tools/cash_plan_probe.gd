extends SceneTree
## As propostas não giram o RNG. O extrato deve fechar mesmo com
## renovação antecipada, cancelamento ou retomada no meio da noite.
const Plan := preload("res://scripts/systems/cash_plan.gd")
var failures := 0


func _check(ok: bool, message: String) -> void:
	if not ok:
		printerr("Falha em ", message)
		failures += 1


func _club(president: bool) -> GameWorld:
	var w := GameWorld.new()
	w.rng.seed = 942
	var t := Team.new()
	t.id = w.new_id()
	t.name = "Atlântico"
	t.is_user = true
	t.balance = 16000000.0 if president else 36000.0
	t.reputation = 64.0
	w.teams[t.id] = t
	w.user_team_id = t.id
	if president:
		w.role = "presidente"
		TVDeal.ensure(w)
	return w


func _fight(w: GameWorld) -> FightEvent:
	var ev := FightEvent.new()
	ev.id = w.new_id()
	ev.tier = 2
	ev.week = w.week + 2
	ev.city = "São Paulo"
	ev.name = "Atlântico 1"
	ev.ppv = true
	ev.slots = 1
	w.events[ev.id] = ev
	var b := Bout.new()
	b.id = w.new_id()
	b.main_event = true
	b.division = "M77"
	b.week = ev.week
	b.event_id = ev.id
	b.purse_a = {"show": 24000.0, "win": 17000.0}
	b.purse_b = {"show": 12000.0, "win": 8000.0}
	for i in 2:
		var f := FighterGenerator.make(w, "M77", 79, 28)
		f.popularity = 78.0
		w.fighters[f.id] = f
		f.bout_id = b.id
		if i == 0:
			b.a = f.id
			if not w.is_president():
				f.team_id = w.user_team_id
				f.contract = {"cut": 0.15, "fee": 20.0, "fights": 4}
		else:
			b.b = f.id
	w.bouts[b.id] = b
	ev.bouts = [b.id]
	return ev


func _scenario(w: GameWorld) -> void:
	var before := JSON.stringify(w.to_dict())
	var state := w.rng.state
	var last := -INF
	for mode in [-1, 0, 1]:
		var plan := Plan.forecast(w, mode)
		_check(plan.rows.size() == 8, "horizonte")
		_check(is_equal_approx(plan.closing, plan.opening + plan.income - plan.cost), "fechamento em oito semanas")
		_check(plan.closing >= last, "ordem de cenários")
		last = plan.closing
	_check(state == w.rng.state and before == JSON.stringify(w.to_dict()), "simulação somente leitura")


func _agency() -> void:
	var w := _club(false)
	var t := w.user_team()
	t.facilities["midia"] = 2
	Business._roll_offers(w)
	var o: Dictionary = Business.offers(w)[0]
	var terms := Business.sponsor_quote(w, o, true)
	var base := t.balance
	_check(Business.accept_offer(w, o, true), "adiantamento")
	_check(not Business.accept_offer(w, o, true), "sem duplo adiantamento")
	_check(is_equal_approx(t.balance - base, terms.upfront), "entrada líquida")
	for i in int(o.weeks) - 2:
		Business.week(w)
		w.week += 1
	var extension: Dictionary = Business.offers(w)[0]
	_check(Business.accept_offer(w, extension), "renovação")
	Business.week(w)
	w.week += 1
	w.biz = JSON.parse_string(JSON.stringify(w.biz))
	_check(Business.sponsor(w).name == o.name, "última parcela preservada")
	Business.week(w)
	_check(is_equal_approx(t.balance - base, terms.total), "total com mídia e custo financeiro")
	w.week += 1
	_check(Business.sponsor(w).name == extension.name, "troca sem sobreposição")
	Business.week(w)
	_check(not Business.sponsor(w).has("next"), "renovação sem cadeia histórica")
	_fight(w)
	var estimate := Plan.forecast(w)
	_check(is_equal_approx(estimate.rows[0].net, Career.weekly_net(w)), "caixa recorrente")
	_check(is_equal_approx(estimate.rows[2].lines["Comissão de presença"], 3600.0), "somente comissão da bolsa")
	_scenario(w)
	print("Patrocínio ", terms.total, " em ", o.weeks, " semanas. Comissão de presença ", estimate.rows[2].lines["Comissão de presença"])


func _league(mode: String, cancelled: bool) -> void:
	var w := _club(true)
	var ev := _fight(w)
	var t := w.user_team()
	var b := w.bout(ev.bouts[0])
	w.tv.until = ev.week
	var streaming := {"partner": "streaming", "fee": 2000000.0, "fee_ppv": 4500000.0, "weeks": 52}
	TVDeal.sign(w, streaming)
	_check(Plan.tv_year(w, streaming).ppv == 0.0, "streaming sem PPV")
	_check(Plan.tv_year(w, w.tv).ppv > 0.0, "cabo com PPV")
	var future := Org.projection(w, ev)
	_check(future.ppv == 0.0 and future.tv >= streaming.fee_ppv, "vigência da próxima emissora")
	_check(Venue.sign_retail(w, ev, mode).is_empty(), "assinatura")
	_check(not Venue.sign_retail(w, ev, mode).is_empty(), "uma operação comercial por noite")
	_scenario(w)
	w.week = ev.week
	TVDeal.week(w)
	var preview := Org.projection(w, ev)
	Org.lock_sales(w, ev)
	var loaded := FightEvent.from_dict(JSON.parse_string(JSON.stringify(ev.to_dict())))
	w.events[ev.id] = loaded
	b.status = "cancelada" if cancelled else "feita"
	if not cancelled:
		b.result = {"winner_id": b.a, "method": "DEC"}
		w.fighter(b.a).popularity = 0.0
	var before := t.balance
	var payment := Org.close_event(w, loaded, {})
	_check(is_equal_approx(t.balance - before, payment.profit), "fechamento da noite")
	if cancelled:
		_check(payment.retail.gross == 0.0 and (payment.retail.cost > 0.0) == (mode == "own"), "risco de cancelamento")
	else:
		_check(is_equal_approx(payment.retail.net, preview.retail.net), "vendas congeladas")
		_check(is_equal_approx(payment.profit, preview.profit + preview.bonuses + preview.purses - payment.purses), "lançamentos por contrato")
	var paid := t.balance
	Org.close_event(w, loaded, {})
	_check(paid == t.balance, "liquidação única")
	print("Loja ", mode, " · cancelamento ", cancelled, " · líquido ", payment.retail.net)


func _initialize() -> void:
	_agency()
	for mode: String in ["own", "license"]:
		_league(mode, false)
		_league(mode, true)
	print("Sonda de contratos e projeções · falhas ", failures)
	quit(int(failures > 0))
