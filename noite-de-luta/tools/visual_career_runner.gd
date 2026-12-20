extends "res://tools/ranking_event_layout_runner.gd"
## godot --resolution 390x844 -s res://tools/design_shots.gd -- --runner=visual_career_runner --out=DIR

func _ready() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(5)
	await UIManager.screens_ready()
	AppSettings.real_ufc = true
	RealWorld.pending = true
	var w := Org.new_career("UFC", "UFC", "USA", Color.RED, Color.BLACK, 50000000., 2027, "Las Vegas", "UFC APEX", true)
	Tutorial.skip(w)
	GameManager.world = w
	RealWorld.sync(w)
	var state := w.rng.state
	var ev: FightEvent = Org.upcoming_events(w).front()
	var f := History.fighter_of(w, "jones")
	for item in [["hub"], ["org"], ["inbox"], ["events"], ["org_event", {"id":ev.id}], ["talentos", {"ufc":true}], ["ufc_roster", {"career":true}], ["secoes"]]:
		UIManager.goto(item[0], item[1] if item.size() > 1 else {})
		await get_tree().create_timer(0.6).timeout
		await _capture(item[0])
		if item[0] == "hub":
			await _tap("Lendas")
			_check(UIManager.current().get("focus") == "legends", "Atalho de lendas")
		if item[0] == "talentos":
			var hits: Array = UIManager.current().get("hits")
			if not hits.is_empty():
				UIManager.push("talentos", {"id":hits[0].id})
				await _frames(5)
				await _capture("perfil")
		if item[0] == "org_event":
			await _tap("Horários")
			_check(UIManager.has_modal(), "Agenda da transmissão")
			UIManager.close_modal()
		if item[0] == "org":
			await _tap("Prestígio")
			_check(UIManager.has_modal(), "Ajuda do prestígio")
			UIManager.close_modal()
	UIManager.goto("talentos", {"ufc":true})
	await _frames()
	await _tap("Lendas")
	await _capture("lendas")
	UIManager.push("fighter", {"id":f.id})
	await _frames()
	await _tap("Conversar sobre retorno")
	await _capture("categoria")
	await _tap(Matchmaker.division_title("M120"))
	await _capture("duracao")
	await _tap("Duas lutas pelo UFC")
	await _capture("proposta")
	await _tap("Cancelar")
	_check(w.rng.state == state and f.retired, "Consulta sem alterar carreira")
	UIManager.goto("menu")
	await _frames()
	UIManager.close_all_modals()
	GameManager.world = null
	RealWorld.sync(null)
	main.queue_free()
	await _frames(3)
	UIManager.stack.clear()
	UIManager.stacks.clear()
	UIManager.main = null
	print("Carreira · %d falhas" % fails)
	get_tree().quit(int(fails > 0))
