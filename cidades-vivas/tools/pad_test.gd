extends Node
## Controle (DualSense, Xbox, 8BitDo): confere o mapeamento das ações, a troca teclado/controle,
## os ícones nos avisos e na pausa, o táxi e o mapa. Com --out tira fotos dos três estilos.
##   xvfb-run godot --path . --rendering-driver vulkan -- --tool=pad_test --out=/tmp/pad

var _out := ""
var g: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	if _out != "":
		DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(nm: String) -> void:
	await _frames(3)
	if _out == "" or DisplayServer.get_name() == "headless":
		return
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, nm])
	print("foto: ", nm)


func _press(b: JoyButton, down := true) -> void:
	var ev := InputEventJoypadButton.new()
	ev.device = 0
	ev.button_index = b
	ev.pressed = down
	Input.parse_input_event(ev)


func _axis(axis: JoyAxis, value: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.device = 0
	ev.axis = axis
	ev.axis_value = value
	Input.parse_input_event(ev)


func _run() -> void:
	g = load("res://scripts/game_root.gd").new()
	g.name = "Jogo"
	add_child(g)
	var pl: Player = g.player
	await _frames(20)
	# 1. toda ação de jogo tem botão ou eixo no controle
	for a: String in Pad.BUTTONS.keys() + Pad.AXES.keys():
		assert(InputMap.has_action(a), "ação sem InputMap: " + a)
		assert(Pad._has_pad_event(a), "ação sem controle: " + a)
	# O clique no analógico restaura a vista em todas as formas de locomoção.
	# A vista (isométrica, 3ª e 1ª pessoa) troca na tecla V ou nas Opções, nunca sem querer no controle.
	assert(InputMap.has_action("camera_vista") and not Pad._has_pad_event("camera_vista"), "troca de vista no controle")
	var yaw: float = g.camera.yaw_deg
	var zoom: float = g.camera.zoom
	_axis(JOY_AXIS_RIGHT_X, 0.12)
	await _frames(3)
	assert(is_equal_approx(g.camera.yaw_deg, yaw), "deriva no analógico")
	_axis(JOY_AXIS_RIGHT_X, 0.85)
	await _frames(4)
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	assert(g.camera.yaw_deg < yaw and is_equal_approx(g.camera.zoom, zoom), "giro sem botão adicional")
	_axis(JOY_AXIS_RIGHT_Y, -0.8)
	await _frames(4)
	_axis(JOY_AXIS_RIGHT_Y, 0.0)
	await _frames(2)
	assert(g.camera.zoom < zoom, "zoom sem botão adicional")
	g.camera.tilt(8.0)
	_press(JOY_BUTTON_RIGHT_SHOULDER)
	_press(JOY_BUTTON_RIGHT_STICK)
	_press(JOY_BUTTON_RIGHT_STICK, false)
	_press(JOY_BUTTON_RIGHT_SHOULDER, false)
	await _frames(2)
	assert(g.camera.pitch_deg == CameraRig.PITCH, "R3 não restaurou a inclinação")
	assert(g.camera.cam.projection == Camera3D.PROJECTION_ORTHOGONAL, "R3 trocou a projeção")
	# 2. um botão do controle liga o modo controle; o mouse volta para teclado
	_press(JOY_BUTTON_DPAD_RIGHT)
	_press(JOY_BUTTON_DPAD_RIGHT, false)
	await _frames(2)
	assert(Pad.active, "botão do controle não ligou o modo controle")
	assert(Pad.prompt_key("E") == "pad:a" and Pad.prompt_key("Shift/C") == "pad:ls+pad:b")
	assert(Pad.prompt_key("1-5") == "pad:dv+pad:a")
	# a mira segue a frente do personagem sem analógico
	await _frames(5)
	var off: Vector3 = pl.aim_point - pl.global_position
	off.y = 0.0
	assert(absf(off.length() - 3.0) < 0.2, "mira do controle fora do lugar: %s" % off)
	# 3. ícones nos três estilos (DualSense, Xbox/8BitDo XInput, 8BitDo Switch)
	for st: String in ["ps", "xbox", "nintendo"]:
		Pad.style = st
		g.hud.set_prompt("E  Conversar com Ana Lúcia     F  Entrar no carro     Shift/C  Andamento")
		await _shot("prompt_" + st)
		g.hud.toggle_pause()
		await _frames(2)
		assert(g.hud._pause_grid.get_child_count() >= 40, "pausa sem lista do controle")
		await _shot("pausa_" + st)
		g.hud.toggle_pause()
		await _frames(2)
	Pad.style = "ps"
	# 4. táxi: direcional escolhe, ✕ confirma
	var tx: Vehicle = g.traffic.nearest_taxi(pl.global_position, 4000.0)
	if tx:
		pl._board_taxi(tx)
	await _frames(5)
	if pl.mode == Player.TAXI and not pl._taxi_options.is_empty():
		_press(JOY_BUTTON_DPAD_DOWN)
		_press(JOY_BUTTON_DPAD_DOWN, false)
		await _frames(2)
		assert(pl._taxi_pick == 1 % pl._taxi_options.size(), "direcional não andou no táxi")
		await _shot("taxi_ps")
		pl._taxi_leave()
		for i in 120:
			if pl.mode != Player.BOARDING:
				break
			await get_tree().physics_frame
		await _frames(5)
	# 5. mapa: abre, marca destino no centro com ✕, fecha com ○
	if g.state_map:
		_press(JOY_BUTTON_TOUCHPAD)
		_press(JOY_BUTTON_TOUCHPAD, false)
		await _frames(3)
		assert(g.state_map.visible and g.camera.cam.projection == Camera3D.PROJECTION_ORTHOGONAL, "touchpad sem mapa isométrico")
		# longe do jogador, senão o GPS considera que já chegou e apaga o destino
		g.state_map.center += Vector2(400, 0)
		g.hud.set_waypoint(Vector3.INF)
		_press(JOY_BUTTON_A)
		_press(JOY_BUTTON_A, false)
		await _frames(1)
		if g.hud.waypoint == Vector3.INF:
			push_error("✕ não marcou destino no mapa")
			get_tree().quit(1)
			return
		await _shot("mapa_ps")
		_press(JOY_BUTTON_B)
		_press(JOY_BUTTON_B, false)
		await _frames(2)
		assert(not g.state_map.visible, "○ não fechou o mapa")
	# 6. mouse devolve o teclado
	var mm := InputEventMouseMotion.new()
	mm.relative = Vector2(20, 0)
	Input.parse_input_event(mm)
	await _frames(2)
	assert(not Pad.active, "mouse não voltou para o teclado")
	print("controle ok")
	get_tree().quit()
