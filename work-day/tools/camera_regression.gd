extends Node
## Smoke das três vistas com o Game/HUD reais. Não altera saves nem mede/renderiza GPU.

var game: Node
var rig: CameraRig
var cid := "agencia"
var checks: Array = []
var failures := 0
var _clicks: Array[Vector2] = []


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	checks.append({"check": text, "ok": ok})
	if not ok:
		failures += 1
		push_error("CAMERA_FAIL: " + text)


func _key(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	rig._input(e)


func _wait_bodies() -> bool:
	var deadline := Time.get_ticks_msec() + 60000
	while Time.get_ticks_msec() < deadline:
		game._process(0.01)
		if game.boss_w.ready_body():
			return true
		await get_tree().create_timer(0.01).timeout
	return false


func _test_collision(base: Vector3) -> void:
	var layout: OfficeLayout = game.sim.layout
	var wall: Dictionary = {}
	for w: Dictionary in layout.walls:
		if not str(w["left"]).is_empty() and not str(w["right"]).is_empty():
			wall = w
			break
	_check(not wall.is_empty(), "planta tem parede interna testável")
	if wall.is_empty():
		return
	var a: Vector2 = wall["a"]
	var b: Vector2 = wall["b"]
	var mid := (a + b) * 0.5
	var n := (b - a).normalized().orthogonal()
	var focus_point := Vector3(mid.x + n.x * 0.53, 1.22, mid.y + n.y * 0.53)
	var other_side := Vector3(mid.x - n.x * 0.53, 1.22, mid.y - n.y * 0.53)
	_check(not rig._wall_clear(focus_point, other_side), "visada atravessando parede é bloqueada")
	var arm := rig._arm_limit(focus_point, other_side)
	_check(arm < 0.51 and arm >= 0.0, "braço encurta antes da parede")
	var padded := Vector3(mid.x + n.x * 0.13, 1.22, mid.y + n.y * 0.13)
	_check(rig._arm_limit(padded, other_side) < 0.13, "origem na margem inflada não libera atravessar parede")
	game.boss_w.global_position = Vector3(focus_point.x, base.y, focus_point.z)
	rig._look_yaw = atan2(-n.x, -n.y)
	rig._look_pitch = 0.0
	rig._apply_player_view(0.0, true)
	_check(rig._arm_len < 0.55 and rig._wall_clear(rig.cam.global_position, CameraRig.focus), "câmera ativa fica do lado seguro")
	var to := rig._walking_target(game.boss_w.global_position, Vector2(0, -1))
	_check(not to.is_finite() or rig._wall_clear(game.boss_w.global_position + Vector3.UP * 0.85, to + Vector3.UP * 0.85), "WASD não traça destino através da parede")
	game.boss_w.global_position = base


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--empresa="):
			cid = arg.substr(10)
	seed(69063)
	game = load("res://scripts/game.gd").new()
	game.set_process(false)
	add_child(game)
	await get_tree().process_frame
	game._start(cid)
	game.hud.set_speed(0)
	rig = game.rig
	rig.set_process(false)
	_check(rig.cam == get_viewport().get_camera_3d(), "vista da partida é a câmera principal")
	if rig._buttons.size() != CameraRig.LABELS.size():
		_check(false, "hooks do Game e um botão por câmera conectados")
		_finish()
		return
	_check(rig.is_management() and CameraRig.cutaway_enabled and rig.cam.fov == 42.0, "gerencial e recorte padrão")
	var ready := await _wait_bodies()
	_check(ready, "corpo do chefe montado")
	if not ready:
		_finish()
		return
	var original_rig := rig.cam.global_transform
	var original_character: Vector3 = game.boss_w.global_position
	var original_sim: Vector3 = game.sim.boss["pos"]
	rig._buttons[1].pressed.emit()
	_check(rig.mode == CameraRig.Mode.TERCEIRA and rig._buttons[1].button_pressed and not CameraRig.cutaway_enabled, "botão terceira + paredes inteiras")
	_check(rig.cam.global_position.distance_to(original_character) < 5.0 and rig.cam.global_position.is_finite(), "terceira segue mesmo chefe")
	_check(not rig.is_mouse_look_active(), "terceira mantém cursor do HUD")
	_test_collision(original_character)
	rig._buttons[2].pressed.emit()
	_check(rig.mode == CameraRig.Mode.PRIMEIRA and rig.is_mouse_look_active() and rig._crosshair.visible, "botão primeira ativa mouse e mira")
	_check(not rig.cam.get_cull_mask_value(CameraRig.PLAYER_LAYER), "avatar do chefe fora da máscara dos olhos")
	var marked := false
	for visual: MeshInstance3D in game.boss_w.body.find_children("*", "MeshInstance3D", true, false):
		marked = marked or visual.get_layer_mask_value(CameraRig.PLAYER_LAYER)
	_check(marked, "malha do chefe na camada isolada")
	var dt30 := 1.0 / 30.0
	var dt144 := 1.0 / 144.0
	rig._view_y = 0.58
	for i in 30:
		rig._apply_player_view(dt30)
	var y30 := rig._view_y
	rig._view_y = 0.58
	for i in 144:
		rig._apply_player_view(dt144)
	_check(absf(rig._view_y - y30) < 0.00001, "ajuste de altura consistente em 30/144 FPS")
	_check(rig.cam.global_position.x == original_character.x and rig.cam.global_position.z == original_character.z, "primeira nas coordenadas dos olhos")
	var mouse := InputEventMouseMotion.new()
	mouse.screen_relative = Vector2(20, 2000)
	var old_yaw := rig._look_yaw
	rig._input(mouse)
	_check(not is_equal_approx(old_yaw, rig._look_yaw) and is_equal_approx(rig._look_pitch, deg_to_rad(-75.0)), "mouse unscaled e inclinação limitada")
	rig.clicked.connect(func(p: Vector2) -> void: _clicks.append(p))
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = Vector2(420, 333)
	click.pressed = true
	rig._unhandled_input(click)
	click.pressed = false
	rig._unhandled_input(click)
	_check(_clicks.size() == 1 and _clicks[0].is_equal_approx(get_viewport().get_visible_rect().get_center()), "clique capturado usa o centro uma vez")
	_key(KEY_TAB)
	_check(not rig.is_mouse_look_active() and not rig._crosshair.visible and rig.mode == CameraRig.Mode.PRIMEIRA, "Tab libera cursor sem mudar a câmera")
	click.pressed = true
	rig._unhandled_input(click)
	click.pressed = false
	rig._unhandled_input(click)
	_check(_clicks.size() == 2 and _clicks[1].is_equal_approx(click.position), "cursor solto retém seleção apontada")
	_key(KEY_TAB)
	_check(rig.is_mouse_look_active(), "Tab pode capturar de novo")
	game.sim._trigger(DB.events["cliente_novo"], {})
	game._process(0.1)
	_check(game.hud.modal_open() and not rig.is_mouse_look_active() and not rig._port.visible, "modal libera cursor e inibe controles de mundo")
	_key(KEY_V)
	_check(rig.mode == CameraRig.Mode.PRIMEIRA, "V não intercepta abertura modal")
	for child: Node in game.hud._modal_box.get_children():
		if child is Button:
			(child as Button).pressed.emit()
			break
	game._process(0.01)
	_check(not game.hud.modal_open() and not rig.is_mouse_look_active() and rig._port.visible, "fechamento não recaptura sem pedido")
	# O clique real de mira ou de cursor acima pode ter acertado um móvel.
	if game.sim.boss.task.has("object_index"):
		_cancel_by_key(CameraRig.Mode.PRIMEIRA)
	_key(KEY_ESCAPE)
	_check(rig.is_management() and CameraRig.cutaway_enabled and rig.cam.get_cull_mask_value(CameraRig.PLAYER_LAYER), "Esc recupera gerencial, recorte e corpo")
	_check(rig.cam.global_transform.is_equal_approx(original_rig), "enquadramento gerencial regressa ao mesmo ponto")
	_check((game.sim.boss["pos"] as Vector3).is_equal_approx(original_sim), "trocar câmera não teletransporta simulação")
	_key(KEY_V)
	_check(rig.mode == CameraRig.Mode.TERCEIRA, "V começa sequência")
	_key(KEY_V)
	_check(rig.mode == CameraRig.Mode.PRIMEIRA, "V avança para primeira")
	_key(KEY_V)
	_check(rig.is_management() and not rig.is_mouse_look_active(), "V fecha ciclo gerencial")
	var start := float(game.sim.abs_min)
	game.hud.set_speed(4)
	for i in 12:
		rig.set_mode(i % 3)
		game._process(1.0 / 60.0)
		rig._process(1.0 / 60.0)
	_check(is_equal_approx(float(game.sim.abs_min) - start, 8.0 / 3.0), "relógio 20x não muda com alternâncias")
	_check(rig.cam.global_transform.is_finite(), "transformação finita depois de alternâncias")
	game.hud.set_speed(0)
	start = float(game.sim.abs_min)
	game._process(0.2)
	_check(is_equal_approx(float(game.sim.abs_min), start), "relógio pausado continua pausado")
	_test_object_cancel()
	_finish()


func _cancel_by_key(view: int) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.pressed = true
	get_viewport().push_input(event, true)
	_check(game.sim.boss.task.is_empty() and rig.mode == view, "Esc cancela móvel sem trocar a câmera %d" % view)


func _test_object_cancel() -> void:
	var objects: OfficeObjects = game.builder.objects
	for view: int in [CameraRig.Mode.TERCEIRA, CameraRig.Mode.PRIMEIRA]:
		rig.set_mode(view)
		for item: Dictionary in objects.targets:
			if item.recipe == "planta_alta" and objects.use(game.sim, item.index).is_empty():
				break
		_check(game.sim.boss.task.has("object_index"), "ação iniciada para testar Esc na câmera %d" % view)
		_cancel_by_key(view)
		_key(KEY_ESCAPE)
		_check(rig.is_management(), "segundo Esc volta para a gerência")


func _finish() -> void:
	if is_instance_valid(game):
		game.queue_free()
	await get_tree().process_frame
	print("CAMERA_REPORT ", JSON.stringify({"company": cid, "checks": checks.size(), "failed": failures, "display": DisplayServer.get_name(), "details": checks}))
	get_tree().quit(0 if failures == 0 else 1)
