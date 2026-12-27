extends SceneTree
## godot --headless --script res://tools/direct_gamepad_test.gd
## Entrada sintética. Não precisa de controle conectado.

const FightPad := preload("res://scripts/ui/components/fight_pad.gd")

var _pad: FightPad
var _commands: Array[String] = []
var _checks := 0
var _errors := 0


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_errors += 1
		push_error(label)


func _axis(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = 2
	event.axis = axis
	event.axis_value = value
	_pad.handle(event)


func _button(index: JoyButton, down := true, device := 2) -> void:
	var event := InputEventJoypadButton.new()
	event.device = device
	event.button_index = index
	event.pressed = down
	_pad.handle(event)


func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = down
	_pad.handle(event)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var w := GameWorld.new()
	w.rng.seed = 907
	var a := FighterGenerator.make(w, "M77", 67.0)
	var b := FighterGenerator.make(w, "M77", 67.0)
	var e := FightEngine.new()
	e.setup(a, b, 1, false, w.rng)
	e.begin_round()
	e.set_control(0)
	_pad = FightPad.new()
	root.add_child(_pad)
	_pad.setup(e, false)
	_pad.command.connect(func(key: String): _commands.append(key))
	_axis(JOY_AXIS_LEFT_X, 0.08)
	_check(not _pad.uses_gamepad() and _pad.direction().is_zero_approx(), "Deriva do controle")
	_axis(JOY_AXIS_LEFT_X, 0.6)
	_check(_pad.uses_gamepad() and _pad.direction().is_equal_approx(Vector2(0.5, 0)), "Meio curso")
	await process_frame
	await process_frame
	_button(JOY_BUTTON_RIGHT_SHOULDER)
	_check(_pad.take_action() == "guarda" and _pad.take_action() == "guarda", "Guarda sustentada")
	_button(JOY_BUTTON_RIGHT_SHOULDER, false, 1)
	_check(_pad.take_action() == "guarda", "Outro controle não interfere")
	_button(JOY_BUTTON_RIGHT_SHOULDER, false)
	_check(_pad.take_action() == "", "Soltou a guarda")
	_axis(JOY_AXIS_LEFT_X, 0)
	_button(JOY_BUTTON_DPAD_RIGHT)
	_button(JOY_BUTTON_DPAD_UP)
	_check(_pad.direction().is_equal_approx(Vector2(1, -1).normalized()), "Diagonal do direcional")
	_button(JOY_BUTTON_DPAD_RIGHT, false)
	_button(JOY_BUTTON_DPAD_UP, false)
	_check(_pad.direction().is_zero_approx(), "Soltou o direcional")
	for advanced in [false, true]:
		if advanced:
			for value in [0.75, 0.55, 0.85, 0.0]:
				_axis(JOY_AXIS_TRIGGER_LEFT, value)
		var actions := e.direct_actions(advanced)
		for i in 8:
			if i == 4:
				_button(JOY_BUTTON_LEFT_SHOULDER)
			var face: JoyButton = [JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_A, JOY_BUTTON_B][i % 4]
			_button(face)
			_button(face, false)
			_check(_pad.take_action() == actions[i] and _pad.take_action() == "", "Ação " + actions[i])
		_button(JOY_BUTTON_LEFT_SHOULDER, false)
	_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	var school := e.direct_school_actions()
	if not school.is_empty():
		_check(_pad._actions == school and _pad._captions.size() == school.size(), "Página da escola")
		_button(JOY_BUTTON_X)
		_check(_pad.take_action() == school[0], "Primeiro golpe da escola")
		_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
		_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	_check(_pad._actions == e.direct_actions(), "Volta às ações básicas")
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_check(_pad.take_action() == "esquiva", "Esquiva")
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.7)
	_check(_pad.take_action() == "", "Gatilho segurado não repete")
	_button(JOY_BUTTON_LEFT_STICK)
	_check(_pad.take_action() == "trocar_base", "Base")
	_button(JOY_BUTTON_RIGHT_STICK)
	_check(_pad.take_action() == "sprawl", "Defesa de queda no analógico")
	_key(KEY_T, true)
	_check(_pad.take_action() == "sprawl", "Defesa de queda pelo teclado")
	_key(KEY_T, false)
	for dims: Vector2 in [Vector2(390,844), Vector2(844,390), Vector2(1280,720)]:
		_pad.size = dims
		_pad._layout()
		var hit: Rect2 = _pad._cells.sprawl
		_pad._pointer(5, hit.get_center(), true, true)
		_check(_pad.take_action() == "sprawl", "Defesa de queda por toque")
		for key: String in _pad._cells:
			var r: Rect2 = _pad._cells[key]
			_check(Rect2(Vector2.ZERO,dims).encloses(r) and (key == "sprawl" or not r.intersects(hit)), "Área livre para " + key)
	_button(JOY_BUTTON_BACK)
	_button(JOY_BUTTON_START)
	_check(_commands == ["view", "pause"], "Câmera e pausa")
	e.set_control(1)
	_pad.setup(e, true)
	_axis(JOY_AXIS_LEFT_X, -1)
	_check(_pad.direction() == Vector2.RIGHT, "Canto azul")
	e.pos = "chao"
	e.top = 0
	e.gpos = "guarda"
	_pad.sync(e, "4:59", true, false, 0.016)
	_button(JOY_BUTTON_X)
	_check(_pad.take_action() == "raspar", "Ação do chão")
	_button(JOY_BUTTON_RIGHT_SHOULDER)
	Input.joy_connection_changed.emit(2, false)
	_check(_pad.direction().is_zero_approx() and _pad.take_action() == "" and not _pad.uses_gamepad(), "Desconectar solta os comandos")
	_check(_commands == ["view", "pause", "pause"], "Pausa ao perder o controle")
	_key(KEY_LEFT, true)
	_key(KEY_Q, true)
	_check(_pad.direction() == Vector2.RIGHT and _pad.take_action() == "guarda", "Teclado depois do controle")
	_key(KEY_LEFT, false)
	_key(KEY_Q, false)
	_check(_pad.direction().is_zero_approx() and _pad.take_action() == "", "Soltou as teclas")
	var touch := InputEventScreenTouch.new()
	touch.index = 1
	touch.pressed = true
	touch.position = _pad.get_global_transform_with_canvas() * _pad._cells.raspar.get_center()
	_pad.handle(touch)
	touch.pressed = false
	_pad.handle(touch)
	_check(_pad.take_action() == "raspar" and _pad.take_action() == "", "Toque depois do teclado")
	_pad.free()
	print("Controle de videogame · %d verificações, %d falhas" % [_checks, _errors])
	quit(int(_errors > 0))
