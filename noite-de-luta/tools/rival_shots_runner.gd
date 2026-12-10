extends "res://tools/plan_shots_runner.gd"
## Capturas da liga rival (Rival): a oferta no Início do presidente, a folha com as três respostas,
## o cartão da rival na Organização, a ficha de quem foi e uma noite da rival.
## xvfb-run -a -s "-screen 0 1400x1400x24" godot --path . --resolution 390x844 --script res://tools/design_shots.gd -- --runner=rival_shots_runner --out=DIR


func _run() -> void:
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	var w := Org.new_career("Liga Teste", "LT", "USA", Color("#B3262E"), Color("#F1F0EC"), Org.START_FUNDS[1], 2027)
	GameManager.start_career(w)
	await _frames(10)
	Tutorial.skip(w)
	Rival.year_end(w, w.year())
	for i in 3:
		Rival._sign_outsiders(w)
	# Uma estrela já foi (para a ficha e o cartão).
	var gone: Fighter = null
	for f: Fighter in w.fighters.values():
		if Org.eligible(w, f) and f.bout_id < 0 and w.rank_of(f) > 0 and w.rank_of(f) <= 3 and f.popularity >= 55.0:
			gone = f
			break
	if gone != null:
		w.rival["raid"] = {"f": gone.id, "bonus": 640000.0, "until": w.week + 2, "w0": w.week}
		Rival.answer(w, "deixar")
	for i in 6:
		Career.advance_week(w, true)
	w.rival.erase("raid")
	Rival._raid(w)
	Inbox.scan(w)
	UIManager.goto("hub")
	await _frames(8)
	await _shot("00-inicio-oferta")
	RivalSheet.open(w, func(): UIManager.current().refresh())
	await _frames(30)
	await _shot("01-folha-oferta")
	UIManager.close_modal()
	UIManager.switch_area("org")
	await _frames(6)
	_scroll_to(UIManager.current(), "Liga rival")
	await _shot("02-organizacao-rival")
	if gone != null:
		UIManager.push("fighter", {"id": gone.id})
		await _frames(6)
		_scroll_to(UIManager.current(), Rival.name(w))
		await _shot("03-ficha-na-rival")
	var ev: FightEvent = null
	for e: FightEvent in w.events.values():
		if e.kind == "rival" and not e.bouts.is_empty() and (ev == null or e.week < ev.week):
			ev = e
	if ev != null:
		UIManager.push("event", {"id": ev.id})
		await _frames(8)
		await _shot("04-noite-da-rival")
	GameManager.delete_save()
	get_tree().quit()
