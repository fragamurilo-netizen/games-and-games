extends SceneTree
## godot --headless --script res://tools/division_market_test.gd
const Market := preload("res://scripts/systems/division_market.gd")
var failed := 0
var checks := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("Divisões · ", label)


func _bout(w: GameWorld, week: int, winner := -1, status := "feita") -> Bout:
	var b := Bout.new()
	b.id = w.new_id()
	b.week = week
	b.a = 1
	b.b = 2
	b.event_id = 1
	b.purse_a = {"show":1000.0, "win":700.0}
	b.purse_b = {"show":2000.0, "win":900.0}
	b.status = status
	if status == "feita":
		b.result = {"method":"FIN" if winner > 0 else "EMP", "winner_id":winner}
	w.bouts[b.id] = b
	return b


func _run() -> void:
	var w := GameWorld.new()
	var team := Team.new()
	team.id = 1
	w.user_team_id = team.id
	w.teams[team.id] = team
	var ev := FightEvent.new()
	ev.id = 1
	ev.tier = 2
	w.events[ev.id] = ev
	for i in range(1, 6):
		var f := Fighter.new()
		f.id = i
		f.first = "A"
		f.last = str(i)
		f.record.w = 3
		f.rating = 1000.0 + i
		w.fighters[i] = f
		w.next_id = i
	var home := w.fighter(1)
	home.team_id = 1
	home.contract = {"cut":0.3, "fights":1}
	w.fighter(5).retired = true
	w.sign_block[4] = 35
	var opening: Dictionary = Market.snapshot(w).M70
	check(opening.counts.is_empty() and opening.current.bouts == 0, "início sem histórico fictício")
	check(opening.targets.size() == 2 and opening.targets[0].id == 3, "rating, carência e aposentadoria")
	w.week = 30
	_bout(w, 3, 1)
	_bout(w, 4, 1)
	_bout(w, 16, 1)
	_bout(w, 17, 2)
	_bout(w, 29)
	_bout(w, 29, -1, "cancelada")
	_bout(w, 29, 1).division = "M77"
	_bout(w, 30, 1)
	_bout(w, 31, -1, "marcada")
	_bout(w, 43, -1, "marcada")
	var seed_state := w.rng.state
	var before := JSON.stringify(w.to_dict())
	var data := Market.snapshot(w)
	var row: Dictionary = data.M70
	check(row.home == 1 and row.active == 4 and row.expiring == [home], "elenco e contratos")
	check(row.current.bouts == 2 and row.current.stops == 1 and data.M77.current.bouts == 1, "peso na noite, empate e cancelamento")
	check(row.previous.bouts == 2 and row.previous.stops == 2, "limites de 26 e 14 semanas")
	check(row.counts.size() == 13 and row.counts.front() == 1 and row.counts.back() == 1, "ordem cronológica")
	check(row.current.paid == 6900 and row.current.purses == 4 and row.previous.paid == 7400, "bolsas e bônus do vencedor")
	check(row.forecast == 300.0, "comissão fixa nas próximas 13 semanas")
	check(row.targets[0].id == 2 and row.wins.get(2) == 1, "vitória recente na categoria")
	check(before == JSON.stringify(w.to_dict()) and seed_state == w.rng.state, "consulta sem alterar o mundo")
	w.role = "presidente"
	w.rankings.M70 = [1, 2, 3]
	var president: Dictionary = Market.snapshot(w).M70
	check(president.forecast == 3000.0, "organização paga as duas bolsas")
	check(president.home == 3 and president.targets.size() == 3 and president.expiring.is_empty(), "presidência por ranking")
	ev.tier = 1
	check(Market.snapshot(w).M70.forecast == 0.0, "evento de terceiros")
	team.is_ufc = true
	AppSettings.real_ufc = true
	w.event_counters["_ufc_full"] = true
	w.event_counters["_ufc_slots_M70"] = 3
	home.promo = {"org":"ufc", "n":1}
	var prospect := w.fighter(2)
	prospect.streak = 2
	prospect.last_fight_week = 29
	var full: Dictionary = Market.snapshot(w).M70
	check(full.home == 1 and full.expiring == [home], "renovação da organização")
	check(full.targets == [prospect], "somente propostas permitidas pela presidência")
	check(seed_state == w.rng.state, "propostas sem sorteio")
	await _layout(w)
	w.week = 17
	check(Market.snapshot(w).M70.previous.bouts == 0, "não comparar janelas incompletas")
	print("Mercado por divisão · %d verificações · %d falhas" % [checks, failed])
	quit(int(failed > 0))

func _layout(w: GameWorld) -> void:
	var kit: Script = load("res://scripts/ui/components/division_market_kit.gd")
	for width: int in [512, 1040]:
		for div: String in ["", "M70"]:
			var col := UIKit.vbox(8)
			col.size.x = width
			root.add_child(col)
			var visit := func(_key): pass
			kit.build(col, w, div, visit, visit, width >= 1040)
			for i in 4:
				await process_frame
			check(col.get_combined_minimum_size().x <= width and col.get_child_count() > 0, "largura %d %s" % [width, div])
			col.free()
