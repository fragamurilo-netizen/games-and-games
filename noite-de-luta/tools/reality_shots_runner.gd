extends "res://tools/plan_shots_runner.gd"
## Capturas do reality (Reality): a pendência no Início do presidente, a folha das duplas de
## técnicos, o cartão na Organização com a casa no ar, um episódio, a ficha de quem está na casa e
## o cartão com a final marcada.
## xvfb-run -a -s "-screen 0 1400x1400x24" godot --path . --resolution 390x844 --script res://tools/design_shots.gd -- --runner=reality_shots_runner --out=DIR


func _run() -> void:
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	var w := Org.new_career("Liga Teste", "LT", "USA", Color("#B3262E"), Color("#F1F0EC"), Org.START_FUNDS[1], 2027)
	w.delegate_cards = true
	GameManager.start_career(w)
	await _frames(10)
	Tutorial.skip(w)
	var guard := 0
	while Reality.state(w) == "" and guard < 12:
		Career.advance_week(w, true)
		guard += 1
	Inbox.scan(w)
	UIManager.goto("hub")
	await _frames(8)
	await _shot("00-inicio-reality")
	RealitySheet.open(w, func(): UIManager.current().refresh())
	await _frames(30)
	await _shot("01-folha-tecnicos")
	UIManager.close_modal()
	Reality.choose(w, 0)
	for i in 3:
		Career.advance_week(w, true)
	UIManager.switch_area("org")
	await _frames(6)
	_scroll_to(UIManager.current(), "%s %d" % [Reality.SHOW, int(Reality.season(w)["n"])])
	await _shot("02-organizacao-casa")
	var ep := Reality.next_episode(w)
	if ep != null:
		UIManager.push("event", {"id": ep.id})
		await _frames(8)
		await _shot("03-episodio")
		UIManager.back()
		await _frames(4)
	var inside: Array = Reality.alive(w)
	if not inside.is_empty():
		UIManager.push("fighter", {"id": (inside[0] as Fighter).id})
		await _frames(6)
		_scroll_to(UIManager.current(), "%s %d" % [Reality.SHOW, int(Reality.season(w)["n"])])
		await _shot("04-ficha-na-casa")
		UIManager.back()
		await _frames(4)
	guard = 0
	while Reality.state(w) == "casa" and guard < 30:
		Career.advance_week(w, true)
		guard += 1
	UIManager.switch_area("hub")
	await _frames(4)
	UIManager.switch_area("org")
	await _frames(6)
	_scroll_to(UIManager.current(), "%s %d" % [Reality.SHOW, int(Reality.season(w)["n"])])
	await _shot("05-organizacao-final")
	GameManager.delete_save()
	get_tree().quit()
