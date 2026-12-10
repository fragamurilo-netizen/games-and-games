extends "res://tools/inicio_shots_runner.gd"
## Capturas dos cenários com objetivo (Scenarios): a escolha na Nova carreira (com uma medalha já
## ganha), o Início e o Mundo de uma promessa em andamento, o aviso da medalha, o Mundo da
## academia no vermelho e o Início da liga quase falida.
## xvfb-run -a -s "-screen 0 1400x1400x24" godot --path . --resolution 390x844 --script res://tools/design_shots.gd -- --runner=scenario_shots_runner --out=DIR


func _run() -> void:
	GameManager.delete_save()
	var had := FileAccess.file_exists(Scenarios.MEDALS_PATH)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	if not had:
		Scenarios.award("liga", 183)
	UIManager.goto("new_career", {"slot": 2})
	await _frames(4)
	var nc = UIManager.current()
	nc._mode = "cenario"
	nc.refresh()
	await _pages("00-escolha")
	# A promessa, oito semanas depois.
	var w := Scenarios.new_world("promessa", 2027)
	GameManager.start_career(w)
	await _frames(10)
	Tutorial.skip(w)
	for i in 8:
		for o: Dictionary in w.offers.duplicate():
			if w.offers.has(o):
				Matchmaker.accept_offer(w, o)
		Career.advance_week(w, true)
	Inbox.scan(w)
	UIManager.goto("hub")
	await _shot("01-inicio-promessa")
	UIManager.push("hub_world")
	await _shot("02-mundo-promessa")
	# O aviso da medalha (a meta forçada como cumprida só para a captura).
	Scenarios._end(w, "ok", "captura")
	UIManager.goto("hub")
	await _shot("03-medalha")
	UIManager.close_modal()
	# A academia no vermelho e a liga quase falida, logo no começo.
	w = Scenarios.new_world("vermelho", 2028)
	GameManager.start_career(w)
	await _frames(10)
	Tutorial.skip(w)
	Career.advance_week(w, true)
	UIManager.goto("hub")
	UIManager.push("hub_world")
	await _shot("04-mundo-vermelho")
	w = Scenarios.new_world("liga", 2029)
	GameManager.start_career(w)
	await _frames(10)
	Tutorial.skip(w)
	UIManager.goto("hub")
	await _shot("05-inicio-liga")
	if not had:
		DirAccess.remove_absolute(Scenarios.MEDALS_PATH)
	GameManager.delete_save()
	get_tree().quit()
