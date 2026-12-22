class_name Ctl
extends RefCounted
## Controles do jogo: teclado, mouse e controle no mesmo conjunto de botões.
## Direções e botões a, b, x, y, l, r. O robô dos testes escreve em bot_dir e bot_btn.

const KEYS := {
	"a": [KEY_SPACE, KEY_J], "b": [KEY_SHIFT, KEY_K], "x": [KEY_E, KEY_L], "y": [KEY_Q, KEY_I],
	"l": [KEY_U, KEY_Z], "r": [KEY_O, KEY_C], "start": [KEY_ESCAPE, KEY_P], "ok": [KEY_ENTER, KEY_SPACE, KEY_J], "back": [KEY_ESCAPE, KEY_BACKSPACE],
}
const PADS := {
	"a": [JOY_BUTTON_A], "b": [JOY_BUTTON_B], "x": [JOY_BUTTON_X], "y": [JOY_BUTTON_Y], "l": [JOY_BUTTON_LEFT_SHOULDER],
	"r": [JOY_BUTTON_RIGHT_SHOULDER], "start": [JOY_BUTTON_START], "ok": [JOY_BUTTON_A], "back": [JOY_BUTTON_B],
}
const KEY_LABEL := {"a": "Espaço", "b": "Shift", "x": "E", "y": "Q", "l": "Z", "r": "C", "start": "Esc", "ok": "Enter", "back": "Esc",
	"left": "◀", "right": "▶", "up": "▲", "down": "▼", "dir": "WASD", "mouse": "Mouse"}
const PAD_LABEL := {"a": "A", "b": "B", "x": "X", "y": "Y", "l": "LB", "r": "RB", "start": "Start", "ok": "A", "back": "B",
	"left": "◀", "right": "▶", "up": "▲", "down": "▼", "dir": "Alavanca", "mouse": "Alavanca"}

static var dir := Vector2.ZERO     # x para a direita, y para cima
static var aim := Vector2.ZERO     # movimento de mira deste passo (mouse ou alavanca)
static var pad := false            # último aparelho usado foi o controle
static var bot_on := false
static var bot_dir := Vector2.ZERO
static var bot_btn := {}
static var bot_aim := Vector2.ZERO
static var mouse_sens := 1.0
static var _now := {}
static var _prev := {}
static var _mouse := Vector2.ZERO
static var _click := false


## Eventos crus: mouse e detecção do aparelho. Chamado pelo jogo.
static func feed(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		_mouse += (e as InputEventMouseMotion).relative
	elif e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_click = e.is_pressed()
		pad = false
	elif e is InputEventKey:
		pad = false
	elif e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf((e as InputEventJoypadMotion).axis_value) > 0.5):
		pad = true


static func poll(dt := 1.0 / 60.0) -> void:
	_prev = _now
	_now = {}
	if bot_on:
		dir = bot_dir.limit_length(1.0)
		aim = bot_aim
		for k: String in bot_btn:
			_now[k] = bool(bot_btn[k])
	else:
		var d := Vector2.ZERO
		d.x = float(_key([KEY_RIGHT, KEY_D])) - float(_key([KEY_LEFT, KEY_A]))
		d.y = float(_key([KEY_UP, KEY_W])) - float(_key([KEY_DOWN, KEY_S]))
		if d == Vector2.ZERO:
			d = Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), -Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
			if d.length() < 0.22:
				d = Vector2.ZERO
			d.x += float(Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_RIGHT)) - float(Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_LEFT))
			d.y += float(Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_UP)) - float(Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_DOWN))
		dir = d.limit_length(1.0)
		for k: String in KEYS:
			var on := _key(KEYS[k])
			for p: int in PADS[k]:
				on = on or Input.is_joy_button_pressed(0, p)
			_now[k] = on
		if _click:
			_now["a"] = true
		var rs := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
		if rs.length() < 0.15:
			rs = Vector2.ZERO
		aim = _mouse * 0.0022 * mouse_sens + (rs + Vector2(dir.x, -dir.y)) * dt * 0.9
		_mouse = Vector2.ZERO
	_now["left"] = dir.x < -0.5
	_now["right"] = dir.x > 0.5
	_now["up"] = dir.y > 0.5
	_now["down"] = dir.y < -0.5


static func clear() -> void:
	_now = {}
	_prev = {}
	bot_btn = {}
	bot_dir = Vector2.ZERO
	bot_aim = Vector2.ZERO
	_click = false


static func _key(list: Array) -> bool:
	for k: int in list:
		if Input.is_physical_key_pressed(k):
			return true
	return false


static func held(b: String) -> bool:
	return bool(_now.get(b, false))


static func hit(b: String) -> bool:
	return bool(_now.get(b, false)) and not bool(_prev.get(b, false))


static func up(b: String) -> bool:
	return not bool(_now.get(b, false)) and bool(_prev.get(b, false))


static func label(b: String) -> String:
	return str((PAD_LABEL if pad else KEY_LABEL).get(b, b))
