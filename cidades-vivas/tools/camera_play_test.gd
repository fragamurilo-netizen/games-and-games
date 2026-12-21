extends Node3D
## godot --headless --path . -- --tool=camera_play_test
## Exercita os controles sem depender de uma GPU nem de um controle conectado.

var _failed := 0
var _checked := 0
var _rig := CameraRig.new()
var _pl := Player.new()


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	_checked += 1
	if not ok:
		_failed += 1
		push_error("Falha · " + msg)


func _advance(count: int, fps: float) -> void:
	for i in count:
		_rig._process(1.0 / fps)


func _run() -> void:
	var game: Node = load("res://scripts/game_root.gd").new()
	game._inputs()
	game.camera = _rig
	game.player = _pl
	_pl.game = game
	_pl.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(_pl)
	add_child(_rig)
	_rig.set_target(_pl)
	_rig.zoom = 24.0
	_rig._apply(true)
	_rig.scroll(0.5, false)
	_check(_rig.zoom < 24.0 and _rig.zoom > 24.0 * 0.88, "meio passo da roda")
	_rig.scroll(-0.5, false)
	_check(is_equal_approx(_rig.zoom, 24.0), "roda reversível")
	Input.action_press("camera_aproximar")
	_advance(30, 60.0)
	Input.action_release("camera_aproximar")
	_check(_rig.zoom < 16.0, "zoom do teclado")
	_rig.zoom = 24.0
	_pl.binoculars = true
	_rig.scroll(1.0, false)
	_advance(60, 60.0)
	_check(_rig.cam.size < 11.0 and is_equal_approx(_rig.zoom, 24.0), "zoom do binóculo")
	_pl.binoculars = false
	_advance(60, 60.0)
	_check(absf(_rig.cam.size - 24.0) < 0.01, "volta à lente do jogador")
	_rig.zoom = _rig.zoom_min
	_pl.aim = true
	_rig.offset = Vector3.RIGHT * 7.0
	_advance(120, 60.0)
	_check(_rig.focus.distance_to(_pl.position) <= _rig.zoom_min * 0.26, "mira com zoom máximo")
	_pl.aim = false
	_rig.zoom = 24.0
	_rig.set_target(_pl)
	_rig.invert_y = false
	_rig.orbit_stick(Vector2.UP, 0.1)
	_check(_rig.pitch_deg > CameraRig.PITCH, "inclinação do analógico")
	_rig.reset_view()
	_rig.invert_y = true
	_rig.orbit_stick(Vector2.UP, 0.1)
	_check(_rig.pitch_deg < CameraRig.PITCH, "analógico invertido")
	var click := InputEventJoypadButton.new()
	click.button_index = JOY_BUTTON_RIGHT_STICK
	click.pressed = true
	game._unhandled_input(click)
	click.pressed = false
	game._unhandled_input(click)
	_check(_rig.pitch_deg == CameraRig.PITCH, "clique no analógico restaura a câmera")
	_check(is_equal_approx(_rig.zoom, 26.0), "clique restaura o zoom")
	var yaw := _rig.yaw_deg
	Input.action_press("olhar_dir")
	Input.action_press("olhar_cima", 0.15)
	game._pad_frame(0.2)
	Input.action_release("olhar_dir")
	_check(_rig.yaw_deg < yaw and is_equal_approx(_rig.zoom, 26.0), "giro a pé sem zoom involuntário")
	Input.action_press("olhar_cima")
	game._pad_frame(0.2)
	var near := _rig.zoom
	_check(near < 26.0 and _rig.pitch_deg == CameraRig.PITCH, "zoom a pé sem clique")
	_pl.aim = true
	game._pad_frame(0.2)
	_check(_rig.zoom == near and _pl.aim_point.distance_to(_pl.position) > 10.0, "mira sem zoom")
	_pl.aim = false
	_pl.mode = Player.DRIVE
	Input.action_press("frear")
	game._pad_frame(0.2)
	Input.action_release("frear")
	_check(_rig.zoom < near, "zoom durante a frenagem")
	near = _rig.zoom
	Input.action_press("camera_padrao")
	game._pad_frame(0.1)
	Input.action_release("camera_padrao")
	Input.action_release("olhar_cima")
	game._unhandled_input(click)
	_check(_rig.zoom == near and _rig.pitch_deg < CameraRig.PITCH, "inclinar sem reset ao soltar")
	_pl.mode = Player.FOOT
	_rig.reset_view()
	_rig.zoom = 24.0
	_rig._apply(true)
	_rig.tilt(21.0)
	_advance(3, 30.0)
	var slow := _rig._pitch_cur
	_rig.reset_view()
	_rig._apply(true)
	_rig.tilt(21.0)
	_advance(12, 120.0)
	_check(absf(slow - _rig._pitch_cur) < 0.001, "inclinação idêntica a 30 e 120 FPS")
	var car := Vehicle.new()
	car.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(car)
	car.mode = Vehicle.PLAYER
	_rig.set_target(car)
	car.velocity = Vector3.RIGHT * 26.0
	for i in 120:
		car.position += car.velocity / 60.0
		_rig._process(1.0 / 60.0)
	_check(_rig.focus.x > car.position.x + 2.5 and _rig.cam.size > _rig.zoom, "antecipação na estrada")
	car.velocity = Vector3.LEFT * 7.0
	for i in 120:
		car.position += car.velocity / 60.0
		_rig._process(1.0 / 60.0)
	_check(_rig.focus.x < car.position.x, "marcha a ré")
	car.velocity = Vector3.ZERO
	_advance(180, 60.0)
	_check(absf(_rig.cam.size - 24.0) < 0.01 and _rig.focus.distance_to(car.position) < 0.01, "parada")
	_rig.set_target(_pl)
	_check(_rig.cam.projection == Camera3D.PROJECTION_ORTHOGONAL and _rig.focus == _pl.position, "teleporte isométrico")
	var d := Door.new()
	var other := Door.new()
	d.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(d)
	_pl.weapon = "pe_de_cabra"
	_pl._held_door = d
	_pl._door_option = d
	Input.action_press("interagir")
	_pl._hold_step(0.7)
	_check(is_equal_approx(_pl.hold_progress(), 0.5), "progresso de interação")
	var hud := Hud.new()
	hud.game = game
	hud.root = Control.new()
	hud.add_child(hud.root)
	hud.f_body = Hud.UI.BODY
	hud.f_cond = Hud.UI.HEAD
	hud._build_prompt()
	for pad in [true, false]:
		Pad.active = pad
		hud.set_prompt("E  Arrombar a porta (segure)     F  Entrar no veículo")
		_check(hud._hold_bar != null and hud.prompt_box.get_child_count() == 2, "ações de porta e veículo")
	_pl._door_option = other
	_pl._hold_step(0.1)
	_check(_pl.hold_progress() == 0.0 and _pl._held_door == null, "mudança de porta cancela ação")
	Input.action_release("interagir")
	_pl._door_option = null
	hud.set_prompt("E  Conversar")
	_check(hud._hold_bar == null, "oculta progresso ao sair da porta")
	hud.free()
	other.free()
	var b := Building.new()
	var obj := {"unit": "quarto_2", "floor": 1, "room": "b"}
	var here := {"building": b, "inside": true, "unit": "quarto_2", "floor": 1, "room": "b"}
	_check(_pl._can_reach_object(b, obj, here), "mesmo quarto")
	for k: String in ["unit", "floor", "room", "inside"]:
		var there := here.duplicate()
		there[k] = {"unit": "quarto_3", "floor": 0, "room": "a", "inside": false}[k]
		_check(not _pl._can_reach_object(b, obj, there), "bloqueio de acesso por " + k)
	b.free()
	game.free()
	print("Câmera e controles · %d verificações, %d falhas" % [_checked, _failed])
	get_tree().quit(1 if _failed else 0)
