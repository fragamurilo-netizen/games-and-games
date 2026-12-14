extends "res://tools/inicio_shots_runner.gd"
## godot --path . --resolution 390x844 --script res://tools/design_shots.gd -- --runner=reel_shots_runner --out=DIR


func _run() -> void:
	UILayout.force_tablet = "--tablet" in OS.get_cmdline_user_args()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	var w := Career.new_career("Equipe Nova Era", "NE", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 500000.0, 2027)
	for i in 3:
		Career.advance_week(w, true)
	w = GameWorld.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
	GameManager.world = w
	Tutorial.skip(w)
	UIManager.goto("hub")
	UIManager.push("highlights")
	await _frames(40)
	await _shot("01-central")
	var bouts: Array = w.bouts.values().filter(func(b: Bout) -> bool: return b.reel.size() >= 2 and b.result.get("method") == "KO")
	bouts.sort_custom(func(a: Bout, b: Bout) -> bool: return a.week > b.week)
	if bouts.is_empty():
		push_error("A amostra de lutas não contém um nocaute em dois ou mais rounds")
		get_tree().quit(1)
		return
	var b: Bout = bouts[0]
	var central = UIManager.current()
	central._select("ko")
	central._search(w.fighter(b.a).short_name())
	if not central._matches(w, b):
		push_error("Busca perdeu um nocaute")
		get_tree().quit(1)
		return
	UIManager.push("replay", {"bout": b.id})
	var player = UIManager.current()
	await _frames(10)
	var fast := "--quick" in OS.get_cmdline_user_args()
	player._buttons[-1].pressed.emit()
	await _frames(2)
	for i in 520:
		if fast:
			player._process(1.0 / 30.0)
			player._stage._process(1.0 / 30.0)
		else:
			await _frames(1)
		var act: Dictionary = player._stage._act
		if act.get("type") == "golpe" and act.b.get("hit") and float(act.p) >= 0.57 and absf(float(act.b.t) - float(b.result.time)) < 0.01:
			break
	player._toggle.pressed.emit()
	await _shot("02-lance")
	player._toggle.pressed.emit()
	for i in 1200:
		if player._done:
			break
		if fast:
			player._process(1.0 / 30.0)
			player._stage._process(1.0 / 30.0)
		else:
			await _frames(1)
	await _shot("03-fim")
	if not player._done:
		push_error("Replay não terminou")
		get_tree().quit(1)
		return
	player._toggle.pressed.emit()
	if player._done or player._index != 0:
		push_error("Rever não voltou ao início")
		get_tree().quit(1)
		return
	UIManager.back()
	await _frames(8)
	if "--links" in OS.get_cmdline_user_args():
		UIManager.push("results")
		await _frames(20)
		await _shot("04-resultados")
		UIManager.push("fighter", {"id": b.a, "tab": "carreira"})
		await _frames(20)
		var screen := UIManager.current()
		var buttons := screen.find_children("*", "Button", true, false)
		for button: Button in buttons:
			if button.text.to_lower() == "melhores momentos":
				screen.scroll().ensure_control_visible(button)
				break
		await _shot("05-carreira")
	get_tree().quit()
