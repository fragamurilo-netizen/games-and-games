extends SceneTree
## godot --headless --path . --script res://tools/org_divisions_probe.gd

var failures := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("Falha em ", what)


func _initialize() -> void:
	var w := Org.new_career("Liga Teste", "LT", "BRA", Color.RED, Color.WHITE, Org.START_FUNDS[1], 2027)
	var old := w.rng.state
	var plan: Bout
	var champion: Fighter
	for d: Dictionary in DataDB.divisions():
		var div := String(d.id)
		champion = w.fighter(int(w.champions.get(div, -1)))
		if champion == null or champion.bout_id >= 0 or Org.title_booked(w, div) != null:
			continue
		check(not Org.Eliminators.active(w, div), "carreira sem decisões")
		var queue := Rankings.title_queue(w, div, 10)
		for ev: FightEvent in Org.upcoming_events(w):
			if ev.week < w.week + 4:
				continue
			for a: Fighter in queue:
				for b: Fighter in queue:
					if a == b or Org.book_reason(w, ev, a, b) != "" or not Matchmaker.can_face(w, champion, a):
						continue
					check(old == w.rng.state and not w.support.has(Org.Eliminators.KEY), "consulta sem sorteios")
					check(not Org.division_offer(w, ev, a, b, "qualifier", 99.0).ok, "multiplicador inexistente")
					var reply := Org.division_offer(w, ev, a, b, "qualifier", 2.0)
					if reply.ok:
						plan = w.bout(reply.bout)
						break
					old = w.rng.state
				if plan != null:
					break
			if plan != null:
				break
		if plan != null:
			break
	if plan == null:
		printerr("Sem eliminatória")
		quit(1)
		return
	var div := plan.division
	check(plan.status == "marcada" and not plan.title and not plan.interim, "luta no calendário")
	check(Org.Eliminators.active(w, div), "plano em vigor")
	check(Org.division_reason(w, w.fighter(plan.a), w.fighter(plan.b), "qualifier") != "", "uma eliminatória por divisão")
	var save := JSON.stringify(w.to_dict())
	w = GameWorld.from_dict(JSON.parse_string(save))
	plan = Org.Eliminators.bout(w, div)
	champion = w.fighter(champion.id)
	check(plan != null and Org.Eliminators.active(w, div), "save com luta marcada")
	var winner := w.fighter(plan.a)
	var other := w.fighter(plan.b)
	plan.status = "cancelada"
	check(not Org.Eliminators.active(w, div), "cancelamento")
	plan.status = "feita"
	plan.result = {"winner_id":-1, "method":"EMP"}
	check(Org.Eliminators.priority(w, div) < 0, "empate")
	plan.result = {"winner_id":winner.id, "method":"DEC", "overturned":true}
	check(Org.Eliminators.priority(w, div) < 0, "vitória anulada")
	plan.result.erase("overturned")
	plan.weigh["missed"] = [winner.id]
	check(Org.Eliminators.priority(w, div) < 0, "vitória fora do peso")
	plan.weigh.clear()
	other.bout_id = -1
	winner.bout_id = -1
	w.week = plan.week
	Org.Eliminators.update(w)
	var news := w.news.size()
	Org.Eliminators.update(w)
	check(w.news.size() == news and Org.Eliminators.priority(w, div) == winner.id, "prioridade única")
	check(Org.title_reason(w, champion, other) != "" and Org.title_reason(w, champion, winner) == "", "preferência na disputa")
	var pending := JSON.stringify(w.to_dict())
	var start := Season.value_of(w)
	w.week += Org.Eliminators.WEEKS + 1
	Org.Eliminators.update(w)
	check(Season.value_of(w) < start and not Org.Eliminators.active(w, div), "prazo vencido")
	w = GameWorld.from_dict(JSON.parse_string(pending))
	winner = w.fighter(winner.id)
	champion = w.fighter(champion.id)
	check(Org.Eliminators.priority(w, div) == winner.id, "prioridade depois de carregar")
	var date: FightEvent = Org.upcoming_events(w).back()
	Org.auto_fill(w, date)
	check(winner.bout_id == -1, "matchmaker preserva o vencedor")
	var shot := Org.book(w, date, champion, winner, true, true, 1.5)
	shot.status = "cancelada"
	Org.Eliminators.update(w)
	check(Org.Eliminators.priority(w, div) == winner.id, "defesa cancelada não cumpre a promessa")
	shot.status = "feita"
	Org.Eliminators.update(w)
	check(not Org.Eliminators.active(w, div) and Season.value_of(w) > start, "defesa cumprida")
	print("Divisões · %s, falhas %d" % [div, failures])
	quit(0 if failures == 0 else 1)
