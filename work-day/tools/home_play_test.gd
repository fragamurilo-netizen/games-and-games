extends Node
## Valida a mesma tela da casa usada ao sair do expediente.
var home := HomeSim.new()
var panel := HomeScreen.new()
var view: SubViewportContainer
var player: Node3D
var out := ""
var checks := 0
var failed := 0
var finished := false


func _ready() -> void:
	_run.call_deferred()


func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(title)


func _key(code: Key, down := true) -> void:
	var evt := InputEventKey.new()
	evt.keycode = code
	evt.physical_keycode = code
	evt.pressed = down
	Input.parse_input_event(evt)
	Input.flush_buffered_events()


func _press(code: Key) -> void:
	_key(code)
	_key(code,false)


func _step(t: float) -> void:
	for i in ceili(t * 60):
		view._process(1.0/60.0)
	panel.play._process(t)


func _place(at: Vector3, facing: Vector3) -> void:
	player.position = at
	home.player_room = home.layout.room_at(at)
	var dir := facing-at
	view.walk.yaw = atan2(-dir.x,-dir.z)
	view.walk.pitch = -0.10
	player.rotation.y = view.walk.yaw+PI
	_step(0.6)


func _capture(id: String) -> void:
	if out.is_empty():
		return
	for i in 3:
		await RenderingServer.frame_post_draw
	var pic := get_viewport().get_texture().get_image()
	check(pic.save_png(out.path_join(id+".png")) == OK,id)
	print("HOME_SHOT ",id)


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	if not out.is_empty():
		DirAccess.make_dir_recursive_absolute(out)
	Campanha.reset()
	home.setup("m",58)
	var sim := OfficeSim.new()
	sim.setup("agencia","m",157)
	home.after_work(sim)
	home.arrive_home(19.6,1)
	add_child(panel)
	panel.bind(home,null)
	panel.done.connect(func() -> void: finished=true)
	panel.refresh()
	panel.play.start(false)
	view = panel.view
	player = view._actors.boss.node
	view.set_process(false)
	panel.play.set_process(false)
	for i in 80:
		view._process(0.0)
		await get_tree().process_frame
		if i >= 3 and view._actors.values().all(func(a: Dictionary) -> bool: return a.job == null):
			break
	_step(0.35)
	check(view.walk.active and view.eye.projection == Camera3D.PROJECTION_PERSPECTIVE, "Perspectiva")
	check(view.size.is_equal_approx(get_viewport().get_visible_rect().size), "Tela cheia")
	var msg := panel.play._message.get_global_rect()
	check(msg.size.y < 105 and msg.position.y > view.size.y * 0.55 and view.get_global_rect().encloses(msg), "Aviso de chegada sem cobrir a porta")
	print("HOME_SPAWN ",player.position," ",home.player_room," ",view.size)
	await _capture("entrada")
	var start := player.position
	_key(KEY_W)
	_key(KEY_SHIFT)
	_step(0.78)
	_key(KEY_SHIFT,false)
	_key(KEY_W,false)
	check(player.position.z < start.z-1.75,"Corrida na porta de entrada")
	_press(KEY_V)
	_step(0.25)
	check(view.walk.first and not player.visible, "Primeira pessoa sem corpo sobre a lente")
	_place(Vector3(6.4,0,9.1),Vector3(13,0,10.5))
	check(view.eye.position.y > 1.3,"Altura de olhos")
	await _capture("sala")
	_press(KEY_TAB)
	await get_tree().process_frame
	check(not view.walk.active and panel._bg.visible, "Abrir agenda")
	_press(KEY_TAB)
	await get_tree().process_frame
	check(view.walk.active and view.walk.first and not panel._bg.visible, "Voltar a pé na mesma câmera")
	_press(KEY_V)
	_place(Vector3(14.92,0,9.65),Vector3(16.5,0,9.0))
	_press(KEY_E)
	await get_tree().process_frame
	check(panel.play._menu.visible and view.walk.paused,"Menu da geladeira")
	check(get_viewport().get_visible_rect().encloses(panel.play._menu.get_global_rect()),"Ações em tela")
	await _capture("geladeira")
	_press(KEY_ESCAPE)
	check(not panel.play._menu.visible,"Voltar à casa")
	_place(Vector3(4.0,0,10.45), Vector3(4.0,0,11.4))
	_press(KEY_E)
	check(panel.play._menu.visible and view.walk.target(view._actors).get("id")=="S:sofa", "Sofá alcançável")
	panel.play._choices.get_child(1).pressed.emit()
	_step(1.20)
	check(view.walk._sitting > 0.99 and not view.walk._free(player.position), "Sentou na almofada")
	_key(KEY_W)
	_step(0.12)
	_key(KEY_W,false)
	check(view.walk._free(player.position) and view.walk.action == "", "Levantou na frente do sofá")
	home.advance(12)
	view.update_scene()
	_place(Vector3(11.5,0,7.52),Vector3(11.5,0,6))
	check(home.bathroom_locked() and view.shower.active(),"Banho do cônjuge")
	_press(KEY_E)
	check(panel.play._menu.visible and view.walk.target(view._actors).get("kind") == "wait","Espera pela porta")
	panel.play._wait()
	check(not home.bathroom_locked(), "Box liberado")
	_place(Vector3(13.3,0,5.0),Vector3(13.3,0,3.6))
	_press(KEY_E)
	check(view.walk.target(view._actors).get("id") == "B:chuveiro", "Foco no box")
	panel.play._choices.get_child(1).pressed.emit()
	_step(1.5)
	check(view.shower.active() and not player.visible and view.walk.action == "banho","Banho do jogador com privacidade")
	await _capture("banheiro")
	_step(4.0)
	print("HOME_AFTER ", view.shower.active(), " pos ",player.position," player ",player.visible," arm ",view.walk.arm," action ",view.walk.action)
	check(not view.shower.active() and player.visible, "Jogador de volta")
	panel._next()
	panel._next()
	_step(0.35)
	check(home.morning and home.day==2, "No dia seguinte")
	_place(Vector3(19.45,0,10.85),Vector3(19.5,0,7.5))
	await _capture("garagem")
	_place(view.walk.CAR_ENTRY, Vector3(19.5,0,7.5))
	_press(KEY_E)
	check(panel.play._menu.visible and view.walk.target(view._actors).get("id")=="G:carro","Acesso ao carro")
	panel.play._choices.get_child(1).pressed.emit()
	if is_instance_valid(view.car):
		_step(1.0)
		check(view.driving,"Embarque")
		await _capture("embarque")
		_step(1.3)
		check(view._actors.boss.anim.pose == "car_driver","Mãos no volante")
		_step(1.08)
		await _capture("saida")
		_step(1.5)
	check(finished, "Retorno ao trabalho")
	panel.play.stop()
	panel.queue_free()
	await get_tree().process_frame
	print("HOME_PLAY ", checks," verificações. Falhas ",failed)
	get_tree().quit(1 if failed else 0)
