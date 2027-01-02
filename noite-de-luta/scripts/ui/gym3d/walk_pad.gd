extends Control
## Mãos do jogador andando pelo lugar: polegar esquerdo em qualquer ponto do lado esquerdo vira o direcional, o resto
## da tela gira a câmera e um toque curto manda andar até ali. No PC: WASD ou setas, mouse e E; no controle, os dois
## analógicos e A. Só lê a entrada e desenha o direcional.
signal act
signal tapped(at: Vector2)
signal turned(by: Vector2)
signal back
signal phone

const KNOB := 76.0
const DEAD := 0.14

var active := true:
	set(on):
		if on != active:
			active = on
			if not on:
				release()
			queue_redraw()
var stick := Vector2.ZERO
var spin := Vector2.ZERO
var touch := OS.has_feature("mobile") ## o último gesto foi na tela
var stickpad := false ## o último comando veio do controle
var hud: Control ## quem está por cima e recebe o toque primeiro
var _base := Vector2.INF
var _knob := Vector2.ZERO
var _thumb := -1
var _eye := -1
var _from := Vector2.ZERO
var _born := 0
var _moved := 0.0
var _drag := false
var _keys := {}
var _axes := [0.0, 0.0, 0.0, 0.0]


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	focus_mode = FOCUS_NONE


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_VISIBILITY_CHANGED:
		release()


func release() -> void:
	_thumb = -1
	_eye = -1
	_base = Vector2.INF
	_knob = Vector2.ZERO
	_keys.clear()
	_axes = [0.0, 0.0, 0.0, 0.0]
	_mix()
	queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if not active:
		return
	if e is InputEventScreenTouch:
		touch = true
		stickpad = false
		if hud == null or not hud.grab(e.position, e.pressed):
			_press(e.index, e.position, e.pressed)
		accept_event()
	elif e is InputEventScreenDrag:
		_slide(e.index, e.position, e.relative)
		accept_event()
	elif e is InputEventMouseButton and e.device != InputEvent.DEVICE_ID_EMULATION:
		if e.button_index == MOUSE_BUTTON_LEFT and hud != null and not _drag and hud.grab(e.position, e.pressed):
			accept_event()
			return
		if e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			touch = false
			stickpad = false
			_drag = e.pressed
			if e.pressed:
				_from = e.position
				_moved = 0.0
				_born = Time.get_ticks_msec()
			elif _moved < 9.0 and e.button_index == MOUSE_BUTTON_LEFT:
				tapped.emit(e.position)
			accept_event()
	elif e is InputEventMouseMotion and e.device != InputEvent.DEVICE_ID_EMULATION:
		if _drag:
			_moved += e.relative.length()
			if _moved > 6.0:
				turned.emit(Vector2(e.relative.x, e.relative.y) * 0.0052)
			accept_event()


func _press(finger: int, at: Vector2, on: bool) -> void:
	if on:
		if at.x < size.x * 0.46 and at.y > size.y * 0.42 and _thumb < 0:
			_thumb = finger
			_base = at
			_knob = Vector2.ZERO
			_from = at
			_born = Time.get_ticks_msec()
			_moved = 0.0
		elif _eye < 0:
			_eye = finger
			_from = at
			_born = Time.get_ticks_msec()
			_moved = 0.0
	else:
		if finger == _thumb:
			if _knob.length() < 12.0 and Time.get_ticks_msec() - _born < 240:
				tapped.emit(at)
			_thumb = -1
			_base = Vector2.INF
			_knob = Vector2.ZERO
		elif finger == _eye:
			if _moved < 12.0 and Time.get_ticks_msec() - _born < 320:
				tapped.emit(at)
			_eye = -1
	_mix()
	queue_redraw()


func _slide(finger: int, at: Vector2, by: Vector2) -> void:
	if finger == _thumb:
		_knob = at - _base
		if _knob.length() > KNOB:
			# O direcional vem junto quando o dedo passa do aro.
			_base += _knob - _knob.limit_length(KNOB)
			_knob = _knob.limit_length(KNOB)
		_mix()
		queue_redraw()
	elif finger == _eye:
		_moved += by.length()
		if _moved > 8.0:
			turned.emit(by * 0.0074)


func _unhandled_input(e: InputEvent) -> void:
	if not active or not is_visible_in_tree() or not (e is InputEventKey) or e.echo:
		return
	var code: int = e.physical_keycode if e.physical_keycode != 0 else e.keycode
	if code in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_Q, KEY_R]:
		if e.pressed:
			_keys[code] = true
		else:
			_keys.erase(code)
		_mix()
	elif e.pressed and code in [KEY_E, KEY_ENTER, KEY_SPACE, KEY_KP_ENTER]:
		act.emit()
	elif e.pressed and code in [KEY_C, KEY_TAB]:
		phone.emit()
	else:
		return
	touch = false
	stickpad = false
	get_viewport().set_input_as_handled()


## O controle entra por aqui, antes da navegação dos menus, que também escuta os analógicos.
func _input(e: InputEvent) -> void:
	if not active or not is_visible_in_tree():
		return
	if e is InputEventJoypadMotion:
		var at := [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y].find(e.axis)
		if at < 0:
			return
		if absf(e.axis_value) > 0.3:
			touch = false
			stickpad = true
		_axes[at] = e.axis_value
		_mix()
		get_viewport().set_input_as_handled()
	elif e is InputEventJoypadButton:
		var does: Signal
		match int(e.button_index):
			JOY_BUTTON_A, JOY_BUTTON_X:
				does = act
			JOY_BUTTON_Y:
				does = phone
			JOY_BUTTON_B:
				does = back
			_:
				return
		get_viewport().set_input_as_handled()
		touch = false
		stickpad = true
		if e.pressed:
			does.emit()


func _mix() -> void:
	var out := Vector2(_axes[0], _axes[1])
	out = Vector2.ZERO if out.length() < DEAD else out
	var keys := Vector2(float(_keys.has(KEY_D) or _keys.has(KEY_RIGHT)) - float(_keys.has(KEY_A) or _keys.has(KEY_LEFT)),
		float(_keys.has(KEY_S) or _keys.has(KEY_DOWN)) - float(_keys.has(KEY_W) or _keys.has(KEY_UP)))
	if keys != Vector2.ZERO:
		out = keys.normalized()
	if _thumb >= 0:
		out = _knob / KNOB
	stick = out.limit_length(1.0)
	var eye := Vector2(_axes[2], _axes[3])
	eye.x += float(_keys.has(KEY_R)) - float(_keys.has(KEY_Q))
	spin = Vector2.ZERO if eye.length() < DEAD else eye


func _draw() -> void:
	if not active or not touch:
		return
	var home := Vector2(maxf(124.0, size.x * 0.11), size.y - maxf(140.0, size.y * 0.11))
	var at := home if _base == Vector2.INF else _base
	var on := _thumb >= 0
	draw_circle(at, KNOB, Color(0.05, 0.06, 0.07, 0.34 if on else 0.22))
	draw_arc(at, KNOB, 0.0, TAU, 56, Color(1, 1, 1, 0.62 if on else 0.34), 2.4, true)
	draw_circle(at + _knob, 32.0, Color(1, 1, 1, 0.88 if on else 0.46))
	for k in 4:
		var way := Vector2.from_angle(PI * 0.5 * k)
		var tip := at + way * (KNOB - 13.0)
		var flat := way.orthogonal() * 6.5
		if not on:
			draw_colored_polygon(PackedVector2Array([tip + way * 6.0, tip - way * 3.5 + flat, tip - way * 3.5 - flat]), Color(1, 1, 1, 0.42))
