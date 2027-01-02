extends RefCounted
## Projeção para o jogador. Nenhuma entrada no extrato, assinatura,
## sorteio ou avanço do mundo. Os valores são líquidos para a gestão.
const WEEKS := 8
const House := preload("res://scripts/systems/house_money.gd")


static func _line(row: Dictionary, key: String, amount: float) -> void:
	if is_zero_approx(amount):
		return
	row.lines[key] = float(row.lines.get(key, 0.0)) + amount
	if amount > 0.0:
		row.income += amount
	else:
		row.cost -= amount


## Dados recentes do mesmo tipo de noite. Estima apenas as vagas que o
## matchmaker ainda tem prazo para preencher, nunca altera o card.
static func _history(w: GameWorld, ppv: bool) -> Dictionary:
	var n := 0
	var pull := 0.0
	var total := 0.0
	var fights := 0
	var samples := []
	for e: FightEvent in Org.past_events(w):
		if e.ppv != ppv or float(e.report.get("crowd", 0)) <= 0.0:
			continue
		var appeal := float(e.report.get("draw", 0.0))
		pull += appeal
		var p := TVDeal.partner(String(e.report.get("partner", "cabo")))
		samples.append(appeal - float(p.hype))
		total += float(e.report.get("purses", 0.0))
		fights += maxi(1, Org.event_bouts(w, e).size())
		n += 1
		if n == 6:
			break
	var average := pull / n if n > 0 else (62.0 if ppv else 48.0)
	if samples.is_empty():
		samples.append(average)
	return {"draw": average, "pay": total / fights if fights > 0 else (275000.0 if ppv else 185000.0),
		"samples": samples, "n": n}


## Para comparar propostas, repete a mesma carteira de noites. Primeiro
## calcula cada PPV e bônus, só depois tira a média. As vendas têm curva
## cúbica e a emissora paga o bônus apenas acima da meta.
static func tv_year(w: GameWorld, deal: Dictionary) -> Dictionary:
	var partner := TVDeal.partner(String(deal.get("partner", "cabo")))
	var rep := w.user_team().reputation
	var fixed := (float(deal.get("fee", 0.0)) + float(deal.get("fee_ppv", 0.0))) * 13.0
	var sponsor := 26.0 * 400000.0 * (0.5 + rep / 100.0) * float(partner.sponsor_k) * Rival.market_k(w) * Publico.forca(w)
	var extra := 0.0
	var ppv := 0.0
	var count := 0
	var estimated := false
	for numbered in [false, true]:
		var hist := _history(w, numbered)
		var samples: Array = hist.samples
		count += int(hist.n)
		estimated = estimated or int(hist.n) == 0
		for baseline: float in samples:
			var dr := clampf(baseline + float(partner.hype), 0.0, 100.0)
			var terms := TVDeal.night_terms(deal, numbered, dr)
			extra += 13.0 * float(terms.bonus) / samples.size()
			if numbered:
				ppv += 13.0 * Org.purchases(w, dr, rep) * Org.PPV_NET * float(partner.ppv_k) / samples.size()
	return {"fixed": fixed, "sponsor": sponsor, "ppv": ppv, "bonus": extra, "count": count,
		"estimated": estimated, "total": fixed + ppv + extra + sponsor}


static func _night(w: GameWorld, row: Dictionary, ev: FightEvent, history: Dictionary, scenario: int) -> void:
	var fights := Org.event_bouts(w, ev)
	var signed := ev.report.has("sales")
	var vacancies := 0
	if not signed and w.delegate_cards and ev.week > w.week and not ev.done:
		vacancies = maxi(0, ev.slots - fights.size())
	row["event"] = ev.id
	row.note = ev.name
	if fights.is_empty() and vacancies == 0:
		var cancelled := Venue.retail_result(ev.report.get("retail", {}), 0, 0.0, true)
		_line(row, "Cancelamento sem lutas", -Venue.cost(ev) * 0.3 - float(cancelled.get("cost", 0.0)))
		return
	var shift := float(scenario) * 10.0
	if vacancies > 0:
		row["vacancies"] = vacancies
		var weight := float(vacancies) / maxi(1, ev.slots)
		shift += maxf(0.0, float(history.draw) - Org.draw(w, ev)) * weight
	var pr := Org.projection(w, ev, shift)
	_line(row, "Bilheteria", pr.gate)
	_line(row, "Pay-per-view", pr.ppv)
	_line(row, "Direitos de TV", pr.tv)
	_line(row, "Patrocínio", pr.sponsors)
	_line(row, "Acordo de sede", pr.get("host_fee", 0.0))
	var store: Dictionary = pr.get("retail", {})
	_line(row, "Loja da arena", store.get("gross", 0.0))
	_line(row, "Operação da loja", -float(store.get("cost", 0.0)))
	_line(row, "Produção e arena", -float(pr.production))
	var guaranteed := 0.0
	var variable := 0.0
	for b: Bout in fights:
		guaranteed += float(b.purse_a.show) + float(b.purse_b.show)
		if b.status == "feita":
			var winner := int(b.result.get("winner_id", -1))
			if winner in [b.a, b.b]:
				var purse := b.purse_of(winner)
				variable += float(purse.win)
		else:
			var a := w.fighter(b.a)
			var d := w.fighter(b.b)
			var chance := Combate.odds(a, d, w) if a != null and d != null else 0.5
			variable += lerpf(float(b.purse_b.win), float(b.purse_a.win), chance)
	_line(row, "Bolsas de presença", -guaranteed)
	_line(row, "Bônus de vitória", -variable)
	_line(row, "Vagas a preencher", -float(vacancies) * float(history.pay))
	_line(row, "Prêmios da noite", -float(pr.bonuses))


static func _league(w: GameWorld, weeks: Array, scenario: int) -> void:
	var history := [_history(w, false), _history(w, true)]
	for ev: FightEvent in Org.upcoming_events(w):
		var ix := ev.week - w.week
		if ix >= weeks.size():
			break
		_night(w, weeks[ix], ev, history[int(ev.ppv)], scenario)
	var until := int(w.tv.get("until", -1)) - w.week
	if until >= 0 and until < weeks.size():
		weeks[until].warning = "Novo contrato de TV" if w.tv.has("next") else "TV sem renovação assinada"


## Bolsas são dos atletas. Só entram a comissão contratada e o bônus da
## marca. Se ambos os lados são da casa, ninguém ganha duas vezes.
static func _purses(w: GameWorld, weeks: Array, scenario: int) -> void:
	for f: Fighter in w.user_fighters():
		var b := w.bout(f.bout_id)
		if b == null or b.status != "marcada" or b.week < w.week or b.week >= w.week + WEEKS:
			continue
		var rival := w.fighter(b.other(f.id))
		if rival == null:
			continue
		var row: Dictionary = weeks[b.week - w.week]
		var cut := float(f.contract.get("cut", 0.2))
		var p := b.purse_of(f.id)
		var bonus := float(Business.sponsor_at(w, b.week).get("bonus", 0.0))
		var chance := Combate.odds(f, rival, w)
		if scenario != 0 and not w.is_user_fighter(rival):
			chance = 1.0 if scenario > 0 else 0.0
		var show := float(p.show) + WeightPlan.fine(b, rival.id) - WeightPlan.fine(b, f.id)
		_line(row, "Comissão de presença", show * cut)
		_line(row, "Comissão por vitória", float(p.win) * chance * cut)
		_line(row, "Comissão de PPV", Fortuna.ppv_bonus(w, b, f.id) * cut)
		_line(row, "Bônus da marca", bonus * chance)
		if w.role == "empresario":
			_line(row, "Ingressos da academia", House.gate(w, b, f))
			var risk := House.on_risk(w, b, f)
			_line(row, "Marca na luta", House.patch(w, b, f, risk) * (chance if risk else 1.0))
		row.note = (String(row.note) + " · " if not String(row.note).is_empty() else "") + f.short_name()


static func _gym(w: GameWorld, weeks: Array, scenario: int) -> void:
	var t := w.user_team()
	var pupils := mini(Career.student_capacity(w), roundi(Career.student_demand(w) * (1.0 + 0.1 * scenario)))
	var expenses := Career.upkeep(w) + (pupils - Career.students(w)) * Career.PER_STUDENT
	var tuition := pupils * Career.FEE * Facilities.fee_k(t) * Business.price_fee_k(w)
	var recurring := {"Mensalidades": tuition, "Taxas dos atletas": Career.athlete_fees(w),
		"Comissão de patrocínio": Career.sponsor_commission(w), "Comissão das redes": Career.publi_commission(w),
		"Comércio local": Season.sponsor(w), "Turmas extras": Business.classes_fees(w), "Loja": Business.store_income(w),
		"Aluguel e estrutura": -expenses, "Equipe e professores": -t.weekly_wages() - Business.classes_wages(w),
		"Programa antidoping": -Doping.program_cost(w)}
	for row: Dictionary in weeks:
		for key: String in recurring:
			_line(row, key, recurring[key])
		var s := Business.sponsor_at(w, row.week)
		if s.is_empty():
			if not Business.sponsor_at(w, int(row.week) - 1).is_empty():
				row.warning = "Fim do patrocínio"
		else:
			_line(row, "Contrato da marca", Business.receipt(w, s))
			if int(s.get("start", -1)) == int(row.week):
				row.warning = "Início do patrocínio"
	var due := House.weeks_left(w)
	if not House.loan(w).is_empty() and due < weeks.size():
		_line(weeks[maxi(0, due)], "Parcela da dívida", -House.part(w))
		weeks[maxi(0, due)].warning = "Vence a parcela da dívida"
	_purses(w, weeks, scenario)


static func forecast(w: GameWorld, scenario: int = 0) -> Dictionary:
	var team := w.user_team()
	var league := w.is_president()
	var weeks := []
	scenario = clampi(scenario, -1, 1)
	for offset in WEEKS:
		weeks.append({"week": w.week + offset, "lines": {}, "income": 0.0, "cost": 0.0, "note": "", "warning": ""})
	if league:
		_league(w, weeks, scenario)
	else:
		_gym(w, weeks, scenario)
	var balance := team.balance
	var minimum := INF
	var trough := 0
	var budget := Org.budget(w) if league else 0.0
	var receipts := 0.0
	var spending := 0.0
	for ix in WEEKS:
		var row: Dictionary = weeks[ix]
		var available := balance + float(row.income) - float(row.cost)
		if league:
			_line(row, "Folha e estrutura", -Org.overhead_for(budget, available))
		elif available < 0.0:
			_line(row, "Juros da dívida", -snappedf(-available * Career.DEBT_RATE, 10.0))
		receipts += float(row.income)
		spending += float(row.cost)
		row["net"] = float(row.income) - float(row.cost)
		balance += float(row.net)
		row["cash"] = balance
		if balance < minimum:
			minimum = balance
			trough = ix
	return {"opening": team.balance, "closing": balance, "income": receipts, "cost": spending,
		"low": minimum, "trough": trough, "rows": weeks, "reserve": budget * Org.RESERVE_WEEKS}
