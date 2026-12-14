extends SceneTree
## Testes do contrato da pesagem e da entrevista, incluindo retorno de save.
const Desk = preload("res://scripts/systems/scale_desk.gd")
var failures := 0


func check(condition: bool, msg: String) -> void:
	if not condition:
		printerr("Falha em ",msg)
		failures += 1


func _initialize() -> void:
	var w := GameWorld.new()
	w.rng.seed = 101
	var a := FighterGenerator.make(w, "M77", 78, 28)
	var d := FighterGenerator.make(w, "M77", 80, 30)
	w.fighters[a.id] = a
	w.fighters[d.id] = d
	var team := Team.new()
	team.id = w.new_id()
	w.teams[team.id] = team
	w.user_team_id = team.id
	a.team_id = team.id
	var ev := FightEvent.new()
	ev.id = w.new_id()
	ev.tier = 2
	ev.week = w.week
	ev.name = "Circuito 47"
	ev.city = "Recife"
	w.events[ev.id] = ev
	var b := Bout.new()
	b.id = w.new_id()
	b.a = a.id
	b.b = d.id
	b.main_event = true
	b.division = "M77"
	b.week = w.week
	b.event_id = ev.id
	b.purse_a = {"show": 10200.00, "win":400.0}
	b.purse_b = {"show": 3100.00, "win":800.0}
	w.bouts[b.id] = b
	ev.bouts = [b.id]
	var retry := WeightPlan.recheck(w,b,a,"vespera",77.3,77.1,59,0.1)
	check(retry.kg < 77.3 and retry.kg >= 77.1 and retry.strain > 0, "segunda tentativa")
	for timing: String in ["mesmo_dia","hidratacao"]:
		check(WeightPlan.recheck(w,b,a,timing,77.3,77.1,59,0.1).kg == 77.3, "janela da liga")
	var wi := Career.weigh_in(w,b)
	check(wi == Career.weigh_in(w,b), "balança repetida")
	var before := w.rng.state
	b.press = {"k":"respeito","fid":a.id}
	check(Desk.pick(w,b,d.id,"equipe").is_empty() and Desk.pick(w,b,a.id,"fantasma").is_empty(), "autoria")
	var mic := Desk.pick(w,b,a.id,"desafio")
	check(not mic.is_empty() and b.press.k == "respeito" and w.rng.state == before, "microfone independente")
	check(not Desk.fight_adjustment(b,a.id).is_empty() and not Desk.fight_adjustment(b,d.id).is_empty(), "efeito dos dois lados")
	var copy := Bout.from_dict(JSON.parse_string(JSON.stringify(b.to_dict())))
	check(copy.weigh.has("mic") and Desk.pick(w,copy,a.id,"equipe").is_empty(), "sem duplicação")
	Desk.close(w,b,a.id,"KO")
	var heat := a.popularity
	Desk.close(w,b,a.id,"KO")
	check(a.popularity == heat and b.weigh.has("chair"), "retorno da direção")
	b.weigh = {"missed":[a.id],"kg":[78.0,76.9],"limit":77.1}
	check(is_equal_approx(WeightPlan.fine(b,a.id),2040.0) and WeightPlan.fine(b,d.id) == 0, "multa unilateral")
	w.champions[b.division] = a.id
	b.title = true
	WeightPlan.belt_on_scale(w,b)
	check(w.champions[b.division] == -1 and b.title_for == d.id, "perdeu na balança")
	b.weigh.missed.append(d.id)
	WeightPlan.belt_on_scale(w,b)
	check(WeightPlan.fine(b,a.id) == 0 and WeightPlan.fine(b,d.id) == 0 and not b.title, "erro duplo")
	w.role = "presidente"
	check(Desk.pick(w,b,d.id,"equipe").is_empty(), "presidente não escolhe a fala")
	check(not Desk.pick(w,b,d.id,"microfone").is_empty(), "presidente escolhe o atleta")
	# O relatório guarda a venda anterior ao primeiro resultado da noite.
	ev.slots = 1
	ev.ppv = true
	var first := Venue.site_fee(w,ev,12000,72)
	check(first > 0.0 and first <= Venue.cost(ev)*0.75+500 and Venue.site_fee(w,ev,0,72) == 0, "público e teto do acordo de sede")
	var visits := []
	for i in 3:
		var other := FightEvent.new()
		other.id = w.new_id()
		other.city = ev.city
		other.tier = ev.tier
		other.week = ev.week - 2*(i+1)
		w.events[other.id] = other
		visits.append(other.id)
		check(Venue.site_fee(w,ev,12000,72) < first, "redução pelo retorno")
	check(Venue.site_fee(w,ev,12000,72) == 0.0, "limite de visitas")
	for id: int in visits:
		w.events.erase(id)
	var sold := Org.projection(w,ev)
	Org.lock_sales(w,ev)
	var reloaded := FightEvent.from_dict(JSON.parse_string(JSON.stringify(ev.to_dict())))
	a.popularity = 1.0
	d.popularity = 1.0
	b.weigh.erase("mic")
	Org.lock_sales(w,ev)
	check(not Desk.eligible(w,b), "microfone depois da abertura do card")
	var now := Org.projection(w,reloaded)
	for field: String in ["draw","ppv","gate","tv","sponsors","host_fee"]:
		check(is_equal_approx(float(now[field]),float(sold[field])), "venda na retomada de " + field)
	b.status = "feita"
	b.result = {"winner_id":a.id,"method":"KO"}
	var cash := team.balance
	var payment := Org.close_event(w,ev,{})
	check(payment.host_fee > 0 and payment.host_fee == sold.host_fee and is_equal_approx(team.balance - cash, payment.profit), "liquidação da sede e do evento")
	check(not payment.has("sales") and is_equal_approx(payment.ppv,sold.ppv) and payment.purses == 13700.0, "vendas e bônus de vitória")
	var after := team.balance
	Org.close_event(w,ev,{})
	check(team.balance == after,"receita duplicada")
	team.reputation = 70.0
	var full := Org.budget(w)
	team.balance = 20.0 * full
	check(Org.overhead(w) == full and Org.dividend(w,1000000.0) == 400000.0,"estrutura com caixa")
	team.balance = 6.0 * full + 105000.0
	check(Org.overhead(w) < full and Org.dividend(w,1000000.0) == 100000.0, "reservar seis semanas antes de distribuir")
	team.balance = -500000.0
	check(Org.overhead(w) >= Org.OVERHEAD and Org.dividend(w,1000000.0) == 0.0,"nenhum dividendo com saldo negativo")
	b.week += 1
	check(not Desk.eligible(w,b), "fora da semana")
	print("Balança, duas funções, respostas, multa e cinturão · falhas ",failures)
	quit(int(failures > 0))
