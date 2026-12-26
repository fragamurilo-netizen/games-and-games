extends Node
## --tool=home_return_test. Percorre fim do expediente, noite e início do próximo dia no jogo.
func _ready() -> void:
	var game: Node = (load("res://scripts/game.gd") as Script).new()
	add_child(game)
	game._start("agencia")
	var original := get_viewport().disable_3d
	var sim: OfficeSim = game.sim
	var camera := get_viewport().get_camera_3d()
	var success := true
	for day in [1,2]:
		game.hud.set_speed(0)
		sim.hour = 19.0
		sim._end_day()
		var leave: Button = game.hud._modal_box.get_child(-1)
		leave.pressed.emit()
		await get_tree().process_frame
		var panel: HomeScreen = game.home_screen
		var home: HomeSim = game.home
		success = success and home.day == day and home.brief.day == day and panel.visible
		success = success and get_viewport().disable_3d and not panel.view.view.disable_3d
		success = success and home.decide(home.stories[0].id,0)
		panel._next()
		panel._next()
		if game.scene_cut.busy:
			await game.scene_cut.finished
		panel._next()
		await get_tree().process_frame
		success = success and not panel.visible and not game.hud.modal_open() and sim.day == day+1 and get_viewport().disable_3d == original
		success = success and get_viewport().get_camera_3d() == camera
		if not success:
			push_error("Transição da casa no dia " + str(day))
			break
	print("HOME_RETURN ", success)
	game.queue_free()
	await get_tree().process_frame
	get_tree().quit(0 if success else 1)
