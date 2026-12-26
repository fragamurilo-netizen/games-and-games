extends Node
## Ciclo na interface real, com caminhada e verificação de acesso ao computador.
const DESK := DeskInteractions.OWN_DESK
const PLAYER := ComputerSystem.BOSS
var failures := 0
var checks := 0


func check(ok: bool, name: String) -> void:
	if not ok:
		push_error(name)
		failures += 1
	checks += 1


func _ready() -> void:
	var game: Node = load("res://scripts/game.gd").new()
	add_child(game)
	game.set_process(false)
	game._start("agencia")
	var sim: OfficeSim = game.sim
	sim._next_check = INF
	var rig: CameraRig = game.rig
	rig.set_process(false)
	var signals: Control = game.work_signals
	var player := sim.boss
	var state: DeskInteractions = game.desk_state
	var pc := state.pc
	var p: Dictionary = sim.projects[1]
	var e: Employee = sim.staff[0]
	sim._release(e)
	e.slot = sim.workstation_slot(e.mesa, "trabalhar")
	e.pos = e.slot.pos
	e.pose = e.slot.pose
	e.status = "presente"
	e.phase = "fazendo"
	e.act = DB.activities.trabalhar
	e.act_left = 80
	e.ocupado_chefe = false
	e.moving = false
	e.talking = false
	var task := pc.assign_delivery(PLAYER, DESK, p.id, e.id)
	check(not task.is_empty(), "delegar no computador")
	if task.is_empty():
		get_tree().quit(1)
		return
	sim.abs_min += 1
	pc.tick()
	signals._scan()
	check(not signals._files.is_empty() and signals._files[0].status == "working", "atividade em andamento")
	e.trabalho_min_hoje += 12.5
	sim.abs_min += 13
	sim.hour += 13.0 / 60.0
	pc.tick()
	signals._scan()
	check(signals.priority == p.id, "entrega pronta tem prioridade no HUD")
	game._process(0)
	rig.frame_group(e.pos)
	rig.snap()
	signals._process(0.6)
	check(not signals._points.is_empty(), "marcador na vista de direção")
	if not signals._points.is_empty():
		check(signals.hit(signals._points[0].place) == p.id, "marcador abre o projeto certo")
	player.pos = sim.layout.entrance_in
	player.sentado = false
	player.pose = "em_pe"
	game.hud.set_speed(0)
	game.hud.board.pressed.emit()
	check(game._desk_overlay == null and player.moving and game.speed == 1 and player.task.get("project") == p.id, "atalho inicia a caminhada")
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_ESCAPE
	game._unhandled_input(key)
	check(game._project_walk.is_empty() and not player.moving, "cancelamento")
	key.keycode = KEY_P
	game._unhandled_input(key)
	for i in 115:
		game._process(0.6)
		if game._desk_overlay != null:
			break
	check(state.access(DESK) and game._desk_overlay != null, "chegar à estação")
	if game._desk_overlay != null:
		var screen: DeskOverlay = game._desk_overlay
		check(screen._project == p.id and screen._tab == "Projetos" and game.speed == 0, "projeto selecionado, relógio pausado")
		check(pc.review_delivery(PLAYER, DESK, task.id, "approve"), "aprovar entrega")
		screen._finish()
		signals._scan()
		check(game.speed == 1 and signals.priority.is_empty(), "voltar ao andar sem pendência")
	game.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("Atalho de projetos | verificações ", checks, " | falhas ", failures)
	get_tree().quit(1 if failures else 0)
