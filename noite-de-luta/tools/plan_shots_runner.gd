extends "res://tools/inicio_shots_runner.gd"
## Capturas do plano de carreira (CareerPlan): o cartão sem plano, a folha com as metas, o cartão
## com o plano em dia e a proposta que conta para o plano.
## xvfb-run -a -s "-screen 0 1400x1400x24" godot --path . --resolution 390x844 --script res://tools/design_shots.gd -- --runner=plan_shots_runner --out=DIR


func _run() -> void:
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	var w := Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	GameManager.start_career(w)
	await _frames(10)
	Tutorial.skip(w)
	var free: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return f.team_id < 0 and not f.retired and f.is_pro() and not Promotions.on_roster(w, f))
	free.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.level() > b.level())
	var f: Fighter = free[0]
	f.team_id = w.user_team_id
	f.contract = {"cut": 0.2, "fights": 4}
	Alumni.joined(w, f)
	UIManager.goto("hub")
	UIManager.push("fighter", {"id": f.id})
	await _frames(6)
	_scroll_to(UIManager.current(), "Plano de carreira")
	await _shot("00-sem-plano")
	PlanSheet.open(w, f, func(): UIManager.current().refresh())
	await _shot("01-folha")
	UIManager.close_modal()
	CareerPlan.start(w, f, CareerPlan.wish(w, f))
	for i in 6:
		for o: Dictionary in w.offers.duplicate():
			if w.offers.has(o) and int(o["fighter"]) != f.id:
				Matchmaker.accept_offer(w, o)
		Career.advance_week(w, true)
	UIManager.goto("hub")
	UIManager.push("fighter", {"id": f.id})
	await _frames(6)
	_scroll_to(UIManager.current(), "Plano de carreira")
	await _shot("02-plano-em-dia")
	# Uma proposta para ele, com a linha do plano.
	for i in 12:
		var mine: Array = w.offers.filter(func(o: Dictionary) -> bool: return int(o["fighter"]) == f.id)
		if not mine.is_empty():
			var o: Dictionary = mine[0]
			if OfferRead.siblings(w, o).size() >= 2:
				UIManager.push("offer_set", {"set": int(o["set"])})
			else:
				UIManager.push("offer", {"id": int(o["id"])})
			await _shot("03-proposta")
			break
		Career.advance_week(w, true)
	GameManager.delete_save()
	get_tree().quit()


## Rola a tela até o primeiro rótulo com o texto.
func _scroll_to(s: Node, text: String) -> void:
	var sc: ScrollContainer = s.scroll()
	for n: Node in s.find_children("*", "Label", true, false):
		if (n as Label).text.to_lower() == text.to_lower() or (n as Label).text == text.to_upper():
			sc.scroll_vertical = int(maxf(0.0, (n as Control).global_position.y - sc.global_position.y + sc.scroll_vertical - 40.0))
			return
