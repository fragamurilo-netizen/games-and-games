extends "res://tools/inicio_shots_runner.gd"
## Cenários reproduzíveis de caixa nas duas funções, com atletas gerados.
## godot --path . --resolution 390x844 --script res://tools/design_shots.gd -- --runner=cash_shots_runner --out=DIR

func _jump(caption: String) -> void:
	await _frames(4)
	var sc := UIManager.current().scroll()
	for item: Node in sc.find_children("*", "Label", true, false):
		var line := item as Label
		if line.text == caption and line.is_visible_in_tree():
			sc.scroll_vertical = int(line.global_position.y - sc.global_position.y + sc.scroll_vertical) - 16
			return


func _run() -> void:
	get_tree().root.add_child(load("res://scenes/main.tscn").instantiate())
	await _frames(8)
	if not "--gym-only" in OS.get_cmdline_user_args():
		await _league()
		GameManager.world = null
		await _frames(2)
	await _gym()
	get_tree().quit()


func _league() -> void:
	var w := Org.new_career("Cinturão do Sul", "CS", "BRA", Color("#AA263A"), Color("#E8EEE4"), 15000000.0, 2171)
	GameManager.world = w
	Tutorial.skip(w)
	w.pops.clear()
	UIManager.goto("org", {"tab": "caixa"})
	await _shot("CaixaLiga")
	var board := UIManager.current().find_child("CashBoard", true, false)
	board.call("_choose", "-1")
	board.call("_pick", 2)
	await _frames(3)
	print("Projeção de baixa ", board.get("_plan").closing)
	for ev: FightEvent in Org.upcoming_events(w):
		if Venue.retail_block(w, ev) == "":
			UIManager.push("venue", {"id": ev.id})
			await _jump("Loja da arena")
			await _shot("LojaArena")
			break
	TVDeal.make_offers(w)
	UIManager.push("tv")
	await _jump("Receita comercial")
	await _shot("DireitosTV")


func _gym() -> void:
	var gym := Career.new_career("Baía Sul", "BAS", "BRA", "Recife", Color("#97253E"), Color("#FFEAD4"), 87000.0, 2167)
	GameManager.world = gym
	Tutorial.skip(gym)
	gym.pops.clear()
	gym.user_team().reputation = 43.0
	gym.user_team().facilities["midia"] = 2
	for ix in 2:
		var a := FighterGenerator.make(gym, "M77", 72, 30, false, "BRA")
		var b := FighterGenerator.make(gym, "M77", 74, 29, false, "USA")
		a.last = ["Martins", "Gomes"][ix]
		a.team_id = gym.user_team_id
		a.contract = {"cut": 0.16, "fights": 5, "fee": 55.0}
		for f: Fighter in [a, b]:
			gym.fighters[f.id] = f
		var ev := FightEvent.new()
		ev.id = gym.new_id()
		ev.week = gym.week + 2 + ix * 3
		ev.tier = 2
		ev.name = "Circuito Sul"
		gym.events[ev.id] = ev
		var fight := Matchmaker.make_bout(gym, ev, a, b)
		fight.purse_a = {"show": 56000.0, "win": 39000.0}
	gym.biz["next_offer"] = gym.week
	Business._roll_offers(gym)
	UIManager.goto("gym", {"tab": "fin"})
	await _shot("CaixaAcademia")
	UIManager.push("business")
	await _jump("Patrocínio")
	await _shot("Patrocinio")
