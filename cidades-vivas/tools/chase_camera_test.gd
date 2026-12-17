extends Node
## Abre a partida pelo mesmo start_game do botão Novo jogo; não grava a vista do usuário.
## godot --headless --path . -- --tool=chase_camera_test

var g: Node
var c: CameraRig
var issues := 0


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		issues += 1
		push_error(what)


func _run() -> void:
	var main := get_parent()
	main.call("start_game")
	var wait := Time.get_ticks_msec()
	while g == null or not bool(g.get("built")):
		await get_tree().process_frame
		g = main.get_node_or_null("Jogo")
		if Time.get_ticks_msec() - wait > 90000:
			_check(false, "partida não abriu")
			get_tree().quit(1)
			return
	c = g.camera
	var p: Player = g.player
	var temp := "user://test_camera_%s_%s.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	c.profile_path = temp
	_check(CameraRig.load_view(temp) == CameraRig.ISOMETRIC, "perfil vazio não respeitou o padrão")
	c.view = CameraRig.ISOMETRIC
	c.yaw_deg = 45.0
	c.pitch_deg = -41.0
	c.zoom = 18.0
	c._apply(true)
	var was := c.cam.global_transform
	g._unhandled_input(_key(KEY_V))
	_check(c.is_perspective() and c.cam.projection == Camera3D.PROJECTION_PERSPECTIVE, "V não trocou a projeção")
	_check(CameraRig.load_view(temp) == CameraRig.THIRD_PERSON, "escolha não foi salva")
	_check(c.cam.global_position.distance_to(p.global_position) < 7.0, "perseguição a pé ficou longe")
	g._unhandled_input(_key(KEY_V))
	_check(c.cam.projection == Camera3D.PROJECTION_ORTHOGONAL and c.cam.global_transform.is_equal_approx(was), "isométrica não recuperou pose")
	_check(is_equal_approx(c.cam.size, 18.0) and CameraRig.load_view(temp) == CameraRig.ISOMETRIC, "zoom ou perfil isométrico não voltou")
	_check(not InputMap.event_is_action(_button(JOY_BUTTON_TOUCHPAD), "camera_vista"), "touchpad disputa com o mapa")
	_check(InputMap.event_is_action(_button(JOY_BUTTON_TOUCHPAD), "mapa"), "touchpad perdeu o mapa")
	_check(InputMap.event_is_action(_button(JOY_BUTTON_RIGHT_STICK), "camera_padrao"), "R3 perdeu o reenquadramento")

	g._unhandled_input(_key(KEY_V))
	var start := Vector3(20, 120, -40)
	_box(start - Vector3(0, 1, 0), Vector3(70, 2, 50))
	p.global_position = start + Vector3.UP * 0.1
	p.rotation.y = 0.0
	p.velocity = Vector3.ZERO
	c.set_target(p)
	g._unhandled_input(_key(KEY_HOME))
	for i in 5:
		await get_tree().physics_frame
	c._apply(true)
	var walk_from := p.global_position
	Input.action_press("mover_frente")
	for i in 22:
		await get_tree().physics_frame
	Input.action_release("mover_frente")
	_check((p.global_position - walk_from).dot(c.forward_flat()) > 0.25, "W não andou na direção da terceira pessoa")
	p.velocity = Vector3.ZERO
	c.set_target(p)
	var wide := c.cam.fov
	c.aim_lens = true
	for i in 40:
		c._process(1.0 / 60.0)
	_check(c.cam.fov < wide - 8.0, "lente não aproximou na mira")
	c.aim_lens = false
	for i in 40:
		c._process(1.0 / 60.0)
	c._apply(true)
	var wanted := c.cam.global_position - c._anchor
	var clear := wanted.length()
	var orbit_yaw := c.yaw_deg
	c.orbit_pad(Vector2(0.6, 0.3), 1.0 / 60.0)
	_check(c.yaw_deg < orbit_yaw, "analógico não girou")
	g._unhandled_input(_key(KEY_HOME))
	_check(absf(angle_difference(deg_to_rad(c.yaw_deg), deg_to_rad(c._behind_target()))) < 0.01, "Home não alinhou à frente")
	var wall := _box(c._anchor + wanted * 0.40, Vector3(15, 6, 0.26))
	await get_tree().physics_frame
	c._apply(false)
	var pulled := c.cam.global_position.distance_to(c._anchor)
	_check(pulled < clear * 0.65 and pulled > c.cam.near, "câmera não recuou antes da parede")
	var ray := PhysicsRayQueryParameters3D.create(c._anchor, c.cam.global_position, CameraRig.CAMERA_MASK, [p.get_rid()])
	_check(p.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(), "parede ficou entre pivô e câmera")
	wall.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame
	c._apply(false)
	_check(c.cam.global_position.distance_to(c._anchor) < clear, "reabertura deu um salto em vez de recuperar a distância")
	print("A pé: braço %.2f m sem parede, %.2f m com parede" % [clear, pulled])

	await _drive(start, p)
	DirAccess.remove_absolute(temp)
	print("Câmera: %d erro(s)" % issues)
	get_tree().quit(1 if issues else 0)


func _drive(start: Vector3, p: Player) -> void:
	var v := Vehicle.new()
	g.world.add_child(v)
	v.setup(DB.vehicles["hatch"], Color("#4aa3aa"))
	v.global_position = start + Vector3(3.7, 0.1, 0)
	v.rotation.y = PI / 2.0
	v.locked = false
	g.traffic.parked.append(v)
	p.global_position = v.global_position + Vector3(0, 0, 1.3)
	await get_tree().physics_frame
	p._unhandled_input(_key(KEY_F))
	_check(p.mode == Player.DRIVE and c.target == v, "entrada no veículo não mudou o alvo da câmera")
	if p.mode != Player.DRIVE:
		return
	await get_tree().process_frame
	var rear := c.cam.global_position - v.global_position
	_check(rear.dot(v.global_basis.z) < -3.0, "câmera não ficou atrás do carro")
	var from := v.global_position
	var angle := v.rotation.y
	var frame := c.cam.global_position
	Input.action_press("mover_frente")
	for i in 33:
		await get_tree().physics_frame
	Input.action_release("mover_frente")
	_check(from.distance_to(v.global_position) > 0.4 and frame.distance_to(c.cam.global_position) > 0.4, "carro ou câmera não acompanhou a aceleração")
	c.orbit(Vector2(280.0, 0.0))
	_check(absf(angle_difference(deg_to_rad(c.yaw_deg), angle - PI)) > 0.5, "a órbita não se desligou do rumo do carro")
	c._manual_time = 0.0
	v.speed = 10.0
	for i in 30:
		c._process(1.0 / 60.0)
	_check(absf(angle_difference(deg_to_rad(c.yaw_deg), angle - PI)) < 0.45, "sem retorno gradual ao rumo do carro")
	p._exit_vehicle(true)
	_check(p.mode == Player.FOOT and c.target == p and c.is_perspective(), "perdeu o modo ao desembarcar")
	print("Veículo: perseguição, órbita e retorno ao rumo verificados")


func _box(center: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	g.world.add_child(body)
	body.global_position = center
	return body


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = true
	return e


func _button(code: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = code
	e.pressed = true
	return e
