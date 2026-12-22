extends Node
## Movimentação, interação e controles a pé, em obstáculos de medida conhecida: pular, transpor,
## escalar, o que é alto demais, degrau sem tranco, queda, corrida por toque e troca de teclas.
##   godot --headless --path . -- --tool=movement_test
##   ... --rendering-driver vulkan -- --tool=movement_test --out=/tmp/mov   (fotos das passagens)

var _out := ""
var _bad := 0
var pl: Player
var rig := CameraRig.new()


class Stage extends "res://scripts/game_root.gd":
	func _ready() -> void:
		pass

	func _process(_d: float) -> void:
		pass

	func _physics_process(_d: float) -> void:
		pass


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
			DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	print(("ok     " if ok else "FALHA  ") + msg)
	if not ok:
		_bad += 1
		push_error("Falha · " + msg)


func _box(size: Vector3, at: Vector3) -> void:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	m.mesh = bm
	b.add_child(m)
	b.position = at
	add_child(b)


func _ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _put(at: Vector3) -> void:
	pl.traversal.cancel()
	pl._thrown_t = 0.0
	pl.health = 100.0
	pl.global_position = at
	pl.velocity = Vector3.ZERO
	pl.rotation.y = 0.0
	await _ticks(12)


func _shot(nm: String) -> void:
	if _out == "" or DisplayServer.get_name() == "headless":
		return
	# o movimento espera a foto
	get_tree().physics_frame.disconnect(_tick)
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, nm])
	RenderingServer.render_loop_enabled = false
	get_tree().physics_frame.connect(_tick)


## Aperta o pulo e acompanha até acabar. Devolve o ponto mais alto dos pés.
func _go(nm: String) -> float:
	pl.try_jump()
	var top := pl.global_position.y
	var shots := 0
	for i in 150:
		await _ticks(1)
		top = maxf(top, pl.global_position.y)
		if pl.traversal.busy() and shots < 3 and pl.traversal._t >= [0.25, 0.5, 0.75][shots]:
			shots += 1
			await _shot("%s_%d" % [nm, shots])
		elif shots == 0 and pl.traversal.state == Traversal.AIR and i > 12:
			shots = 3
			await _shot(nm)
		if i > 3 and pl.traversal.state == Traversal.NONE and pl.is_on_floor():
			break
	return top


func _run() -> void:
	RenderingServer.render_loop_enabled = false
	var g := Stage.new()
	add_child(g)
	g._inputs()
	g.world = Node3D.new()
	g.add_child(g.world)
	g.camera = rig
	add_child(rig)
	_box(Vector3(80, 1, 80), Vector3(0, -0.5, 0))
	_box(Vector3(3, 0.9, 0.25), Vector3(0, 0.45, 1.0))       # mureta
	_box(Vector3(3, 1.9, 3.0), Vector3(6, 0.95, 2.2))        # laje baixa
	_box(Vector3(3, 1.9, 0.2), Vector3(12, 0.95, 0.9))       # muro fino
	_box(Vector3(3, 3.2, 0.3), Vector3(18, 1.6, 0.9))        # muro alto demais
	_box(Vector3(3, 0.2, 6.0), Vector3(24, 0.1, 4.0))        # meio-fio
	_box(Vector3(3, 1.0, 0.3), Vector3(30, 0.5, 0.9))        # mureta com teto baixo em cima
	_box(Vector3(3, 0.3, 4.0), Vector3(30, 1.7, 2.0))
	_box(Vector3(3, 7.0, 3.0), Vector3(36, 3.5, 0.0))        # plataforma para cair
	if DisplayServer.get_name() != "headless":
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-48, 35, 0)
		sun.shadow_enabled = true
		add_child(sun)
		var env := WorldEnvironment.new()
		env.environment = Environment.new()
		env.environment.background_mode = Environment.BG_COLOR
		env.environment.background_color = Color("b9c4cc")
		env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.environment.ambient_light_color = Color("9aa6b4")
		add_child(env)
	pl = Player.new()
	g.player = pl
	add_child(pl)
	pl.setup(g, DB.characters["protagonista"]["aparencia"])
	# só o corpo a pé: sem cidade em volta não há o que perguntar
	pl.set_physics_process(false)
	rig.set_target(pl)
	rig.zoom = 9.0
	rig.zoom_min = 3.0
	rig.zoom = 4.0
	rig.yaw_deg = 60.0
	rig.pitch_deg = -18.0
	get_tree().physics_frame.connect(_tick)
	await _put(Vector3(0, 0.02, 0.3))

	var top := await _go("transpor")
	_check(pl.global_position.z > 1.4 and pl.global_position.y < 0.1, "transpõe a mureta (z %.2f)" % pl.global_position.z)
	_check(top > 0.85 and top < 1.15, "passa rente ao alto da mureta (%.2f m)" % top)

	await _put(Vector3(6, 0.02, 0.2))
	await _go("escalar")
	_check(absf(pl.global_position.y - 1.9) < 0.06, "sobe na laje de 1,9 m (%.2f)" % pl.global_position.y)
	await _shot("em_cima")

	await _put(Vector3(12, 0.02, 0.3))
	await _go("muro")
	await _ticks(40)
	_check(pl.global_position.z > 1.0 and pl.global_position.y < 0.1, "passa o muro fino (z %.2f, y %.2f)" % [pl.global_position.z, pl.global_position.y])

	await _put(Vector3(18, 0.02, 0.3))
	top = await _go("alto")
	_check(pl.global_position.z < 0.75 and top > 0.4 and top < 0.8, "muro de 3,2 m: só pula (%.2f m)" % top)

	await _put(Vector3(30, 0.02, 0.3))
	await _go("teto")
	_check(pl.global_position.z < 0.75, "não atravessa o vão baixo demais para o corpo")

	await _put(Vector3(-8, 0.02, 0))
	top = await _go("pulo")
	_check(top > 0.5 and top < 0.7, "pulo parado: %.2f m" % top)
	pl.try_jump()
	await _ticks(8)
	pl.try_jump()
	var up := pl.velocity.y
	_check(up < Traversal.JUMP_SPEED - 1.0, "não pula de novo no ar")
	await _ticks(60)

	# o meio-fio: o corpo sobe, a câmera e a malha chegam aos poucos
	await _put(Vector3(24, 0.02, 0.2))
	rig.set_view(CameraRig.THIRD)
	rig.yaw_deg = 180.0
	rig._apply(true)
	Input.action_press("mover_frente")
	var jolt := 0.0
	var before := pl.global_position.y + pl.traversal.step
	for i in 90:
		await _ticks(1)
		var now := pl.global_position.y + pl.traversal.step
		jolt = maxf(jolt, absf(now - before))
		before = now
	Input.action_release("mover_frente")
	_check(pl.global_position.y > 0.17, "sobe o meio-fio andando (%.2f)" % pl.global_position.y)
	_check(jolt < 0.07, "degrau sem tranco: maior salto da vista em um quadro %.3f m" % jolt)
	rig.set_view(CameraRig.ISO)

	# queda: 1,9 m não machuca, 7 m machuca
	_check(Traversal.fall_damage(sqrt(2.0 * Player.GRAV * 1.9)) == 0.0, "pular do muro não machuca")
	await _put(Vector3(36, 6.0, 4.0))
	await _ticks(90)
	_check(pl.health == 100.0, "posto no ar por teleporte, a queda não machuca")
	await _put(Vector3(36, 7.02, 1.0))
	rig.yaw_deg = 180.0
	rig._apply(true)
	Input.action_press("mover_frente")
	await _ticks(100)
	Input.action_release("mover_frente")
	await _ticks(30)
	_check(pl.health < 85.0 and pl.health > 0.0, "cair de 7 m machuca (vida %d)" % roundi(pl.health))

	# corrida e agachar por toque
	await _put(Vector3(-8, 0.02, 0))
	_check(not pl.run_toggle and not pl.crouch_toggle, "por padrão, segurar")
	pl.apply_options({"correr_alterna": true, "agachar_alterna": true})
	pl._unhandled_input(_key(KEY_SHIFT))
	Input.action_press("mover_frente")
	await _ticks(40)
	_check(pl._speed > 3.5, "um toque corre (%.1f m/s)" % pl._speed)
	Input.action_release("mover_frente")
	await _ticks(40)
	_check(not pl._run_held(), "parar desliga a corrida")
	pl._unhandled_input(_key(KEY_C))
	await _ticks(2)
	_check(pl._crouch, "um toque agacha")
	pl._unhandled_input(_key(KEY_C))
	await _ticks(2)
	_check(not pl._crouch, "outro toque levanta")

	# trocar teclas
	_check(Pad.prompt_key("E") == "E" and Pad.prompt_key("Shift/C") == "Shift/C", "avisos com a tecla padrão")
	var got := Keymap.rebind("interagir", _key(KEY_F))
	_check(got["ok"] and got["outra"] == "veiculo", "F estava no veículo: as duas trocam")
	_check(InputMap.event_is_action(_key(KEY_F), "interagir") and InputMap.event_is_action(_key(KEY_E), "veiculo"), "comandos trocados")
	_check(Pad.prompt_key("E") == "F" and Pad.prompt_key("F") == "E", "avisos seguem a troca")
	_check(not Keymap.rebind("mapa", _key(KEY_ESCAPE))["ok"], "Esc não pode ser tomado")
	Keymap.rebind("mover_frente", _key(KEY_I))
	_check(InputMap.event_is_action(_key(KEY_I), "pedal_frente") and InputMap.event_is_action(_key(KEY_UP), "mover_frente"), "o pedal acompanha e a seta continua")
	Keymap.reset()
	_check(InputMap.event_is_action(_key(KEY_E), "interagir") and InputMap.event_is_action(_key(KEY_W), "pedal_frente") and Keymap.changed.is_empty(), "restaurar volta tudo")

	# ombro
	rig.set_view(CameraRig.THIRD)
	rig._apply(true)
	var right := rig.cam.global_position
	rig.shoulder_side = -1.0
	rig._apply(true)
	_check(rig.cam.global_position.distance_to(right) > 0.6, "troca de ombro (%.2f m)" % rig.cam.global_position.distance_to(right))
	print("Movimentação e controles · %d falhas" % _bad)
	get_tree().quit(1 if _bad else 0)


func _tick() -> void:
	var d := 1.0 / 60.0
	pl._foot(d)
	pl.anim.update(d)
	pl.body.position.y = pl.traversal.step
	pl.traversal.pose(pl.anim)


func _key(k: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = k
	ev.pressed = true
	return ev
