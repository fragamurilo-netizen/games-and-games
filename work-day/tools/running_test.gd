extends Node
## Exercita os eventos de teclado, a locomoção e o corpo real na mesma rota.
var sim := OfficeSim.new()
var rig := CameraRig.new()
var actor := Worker.new()
var checks := 0
var failures := 0


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(what)


func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _step(ticks: int) -> void:
	for i in ticks:
		rig.step_player_navigation(sim, 1.0 / 60.0, true)
		sim._boss_update(1.0 / 90.0)
		actor.tick(1.0 / 60.0, 1.0 / 60.0)


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	sim.setup("agencia", "m", 277)
	var rows := []
	for i in 16:
		rows.append("S".repeat(16))
	var layout := OfficeLayout.new()
	layout.build({"planta":rows, "salas":{"S":{"nome":"Pista"}}})
	sim.layout = layout
	var start := Vector3(8.125, 0, 12.125)
	sim.boss.merge({"pos":start, "moving":false, "sentado":false, "pose":"em_pe"}, true)
	actor.setup_boss(sim)
	add_child(actor)
	add_child(rig)
	rig.set_process(false)
	rig.configure_player(actor, layout)
	while not actor.ready_body():
		actor.tick(0, 0)
		await get_tree().process_frame
	for mode: int in [CameraRig.Mode.PRIMEIRA, CameraRig.Mode.TERCEIRA]:
		rig.set_mode(mode)
		rig._look_yaw = 0.0
		sim.boss.pos = start
		_key(KEY_W, true)
		_step(60)
		var walk: float = start.z - sim.boss.pos.z
		check(actor.anim.pose == "andar" and walk > 1.45, "Caminhada normal")
		var middle: Vector3 = sim.boss.pos
		_key(KEY_SHIFT, true)
		_step(60)
		var run: float = middle.z - sim.boss.pos.z
		print("Câmera ",mode," | caminhada ",walk," m/s | corrida ",run," m/s")
		check(absf(run / walk - OfficeSim.RUN_MULTIPLIER) < 0.03, "Velocidade de corrida")
		check(actor.anim.pose == "correr" and actor.anim.speed > 2.6, "Ciclo de corrida ativo")
		_key(KEY_SHIFT, false)
		_step(15)
		check(actor.anim.pose == "andar", "Soltar Shift sem soltar W")
		_key(KEY_W, false)
		_step(1)
		check(not sim.boss.moving and sim.boss.pose == "em_pe", "Frear sem deslizar")
		_key(KEY_SHIFT, true)
		_key(KEY_UP, true)
		var at: Vector3 = sim.boss.pos
		rig.step_player_navigation(sim, 0.2, false)
		check(not sim.boss.moving, "Pausa")
		rig.set_world_input_blocked(true)
		_step(10)
		check(at == sim.boss.pos, "Modal")
		rig.set_world_input_blocked(false)
		sim.boss.task = {"acao":"ocupado"}
		_step(1)
		check(not sim.boss.moving, "Ação já em curso")
		sim.boss.task = {}
		var cell := layout.to_cell(at) - Vector2i(0, 4)
		layout.nav.set_point_solid(cell, true)
		_step(60)
		check(layout.to_cell(sim.boss.pos).y > cell.y, "Respeita o obstáculo")
		layout.nav.set_point_solid(cell, false)
		_key(KEY_UP, false)
		_key(KEY_SHIFT, false)
		_step(1)
	rig.set_mode(CameraRig.Mode.GERENCIAL)
	sim.boss_walk_to(start, true)
	_step(10)
	check(sim.boss.pose == "correr", "Corrida por clique")
	_step(200)
	check(not sim.boss.moving and start.is_equal_approx(sim.boss.pos), "Frear no destino")
	sim.boss_walk_to(start + Vector3.RIGHT)
	check(sim.boss.pose == "andar", "Clique comum continua andando")
	print("RUNNING ", checks, " verificações. Falhas ", failures)
	get_tree().quit(1 if failures > 0 else 0)
