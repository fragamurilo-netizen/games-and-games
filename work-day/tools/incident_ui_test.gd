extends Node
## Exercita o painel real, o cancelamento e o atendimento, com opção de foto.
var failures := 0
var game: Node
var output := ""


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func press(control: String) -> bool:
	var button: Button = game.hud.find_child(control, true, false)
	check(button != null and not button.disabled, "botão " + control)
	if button == null or button.disabled:
		return false
	button.pressed.emit()
	return true


func process_frame_for_test() -> void:
	game._process(0.15)
	game.rig._process(0.15)


func capture(label: String) -> void:
	if output.is_empty() or DisplayServer.get_name() == "headless":
		return
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(output + "-" + label + ".png")


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			output = arg.substr(6)
	game = load("res://scripts/game.gd").new()
	add_child(game)
	game.set_process(false)
	game._start("agencia")
	var sim: OfficeSim = game.sim
	var rig: CameraRig = game.rig
	var hud: Hud = game.hud
	rig.set_process(false)
	var actor: Employee = sim.by_id.renata
	sim._next_check = INF
	sim.hour = 10.0
	sim.boss.pos = Vector3(4.4, 0, 4.35)
	sim.boss.pose = "em_pe"
	sim.boss.sentado = false
	sim.boss.moving = false
	sim.boss.yaw = PI / 2
	sim._release(actor)
	actor.slot = {}
	actor.talking = false
	actor.status = "presente"
	actor.pos = Vector3(5.6, 0, 4.35)
	actor.pose = "em_pe"
	actor.yaw = -PI / 2
	actor.moving = false
	actor.act_left = 180.0
	hud.set_speed(1)
	var timeout := Time.get_ticks_msec() + 90000
	while not (game.boss_w.ready_body() and game.workers[actor.id].ready_body()) and Time.get_ticks_msec() < timeout:
		game._process(0.0)
		OS.delay_msec(15)
		await get_tree().process_frame
	rig.frame_group(actor.pos)
	rig.snap()
	game._select(actor.id)
	if not press("Confronto"):
		get_tree().quit(1)
		return
	var before := sim.abs_min
	process_frame_for_test()
	check(hud.modal_open() and sim.abs_min == before, "modal em pausa")
	await get_tree().process_frame
	await capture("opcoes")
	check(get_viewport().get_visible_rect().encloses(hud._modal.get_global_rect()), "painel dentro da tela")
	var esc := InputEventKey.new()
	esc.pressed = true
	esc.keycode = KEY_ESCAPE
	hud._unhandled_input(esc)
	check(not hud.modal_open() and sim.boss.task.is_empty(), "cancelar o menu")
	for action in ["prank", "shoot"]:
		game._select(actor.id)
		if not press("Confronto") or not press("Escolher_" + action) or not press("Confirmar_" + action):
			print("Prévia ", sim.confrontation.preview(action, actor.id))
			get_tree().quit(1)
			return
		check(not hud.modal_open() and game.speed == 1 and sim.boss.task.get("acao") == "confrontation", "início do confronto")
		if action == "prank":
			game._unhandled_input(esc)
			check(sim.boss.task.is_empty() and not actor.ocupado_chefe and sim.response.total == 0, "cancelar antes do impacto")
	for i in 90:
		if not sim.confrontation.active.is_empty():
			break
		process_frame_for_test()
	if sim.confrontation.active.is_empty():
		push_error("Não entrou em confronto")
		get_tree().quit(1)
		return
	sim.confrontation.active.outcome = "critical"
	sim.confrontation.active.reaction = "fall"
	for i in 90:
		process_frame_for_test()
		if sim.response.serving():
			break
	check(sim.response.serving() and game.incident_team.units.size() == 3, "acionamento da equipe")
	timeout = Time.get_ticks_msec() + 220000
	while game.incident_team.units.any(func(unit: Dictionary) -> bool: return unit.job != null) and Time.get_ticks_msec() < timeout:
		game._process(0.0)
		OS.delay_msec(15)
		await get_tree().process_frame
	for i in 70:
		process_frame_for_test()
		if sim.response.blocked():
			break
	check(sim.response.blocked(), "chegada do atendimento")
	for i in 14:
		process_frame_for_test()
	for unit: Dictionary in game.incident_team.units:
		check(unit.node.visible and unit.node.position.is_equal_approx(unit.destination), "equipe em posição")
		check(unit.has("anim") and unit.anim.pose == unit.pose, "ação após a chegada")
	await capture("socorro")
	for i in 75:
		process_frame_for_test()
		if sim.day_over:
			break
	check(sim.day_over and sim.boss.detained and actor.status == "hospital", "fim do expediente e hospital")
	check(game.incident_team.units.is_empty(), "equipe dispensada")
	var exit_button: Button = hud._modal_box.get_child(-1)
	check(exit_button.text == "Após o depoimento", "ação no resumo")
	exit_button.pressed.emit()
	var home: HomeSim = game.home
	check(game.home_screen.visible and home.brief.detained and home.brief.charge == sim.boss.legal_total, "família informada")
	home.sleep_until_morning()
	game.home_screen.done.emit()
	check(sim.day == 2 and not game.home_screen.visible and actor.status == "hospital", "volta ao expediente")
	var manager: StructurePanel = game.structure_panel
	manager.set_open(true)
	manager._tabs.current_tab = 3
	check(manager._records_box.get_child_count() >= 7, "histórico da ocorrência na gestão")
	manager.set_open(false)
	game.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("Interface e atendimento | falhas ", failures)
	get_tree().quit(1 if failures else 0)
