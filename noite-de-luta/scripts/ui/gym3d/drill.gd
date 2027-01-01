extends Control
## Base dos treinos jogáveis: botões no polegar, teclado ou controle, relógio, gongo e a nota no fim. Cada treino diz o
## que aparece e o que vale; aqui só entram a entrada e o desenho comum.
signal finished(score: float, parts: Array)

const RED := Color("#D20A0A")
const GREEN := Color("#3CCB7F")
const INK := Color(0.045, 0.048, 0.056, 0.90)
## Teclas na mesma ordem dos golpes na luta: Y U I O / H J K L.
const KEYS := [KEY_Y, KEY_U, KEY_I, KEY_O, KEY_H, KEY_J, KEY_K, KEY_L]
const KEY_NAMES := ["Y", "U", "I", "O", "H", "J", "K", "L"]
const JOYS := [JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_B, JOY_BUTTON_A, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]
const JOY_NAMES := ["X", "Y", "B", "A", "LB", "RB"]

var view: Control
var hero: RefCounted
var title := ""
var length := 24.0
var left := 24.0
var ready_t := 1.5
var on := false
var over := false
var touch := true
var pad := false
## Botões desta vez: [[id, rótulo], ...]. Até seis.
var buttons: Array = []
var level := 50.0 ## habilidade do atleta no que o treino pede
var rng := RandomNumberGenerator.new()
## O que há em volta: "gym" (place_gym), "coach" e "mates" (corpos), "w", "f".
var ctx := {}
var held := "" ## botão seguro agora
var _cells := {}
var _finger := {}
var _flash := ""
var _flash_t := 0.0
var _flash_ok := true
## Altura do aviso grande na tela deitada, de 0 a 1.
var flash_at := 0.36
## Em pé, a altura em linhas do desenho; negativo usa um quinto da tela.
var flash_line := -1.0
var _bold := Fonts.cut(900.0, 68.0)
var _mid := Fonts.ui(700, 80)
var _text := Fonts.ui(600, 88)
var _tail := 0.0


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP


func begin(v: Control, h: RefCounted, skill: float, sown: int) -> void:
	view = v
	hero = h
	level = skill
	rng.seed = sown
	left = length
	_setup()


## Monta a cena do treino: posição, câmera, botões.
func _setup() -> void:
	pass


## Um quadro com o treino valendo.
func _run(_delta: float) -> void:
	pass


func _pressed(_id: String) -> void:
	pass


func _released(_id: String) -> void:
	pass


## Partes da nota: [[nome, 0 a 1, peso], ...].
func _parts() -> Array:
	return []


func _paint(_s: float) -> void:
	pass


func k() -> float:
	return clampf(minf(size.x, size.y) / 600.0, 0.85, 1.9)


func step(delta: float) -> void:
	_flash_t = maxf(0.0, _flash_t - delta)
	if over:
		_tail -= delta
		_run_out(delta)
		if _tail <= 0.0 and on:
			on = false
			var sum := 0.0
			var weight := 0.0
			for p: Array in _parts():
				sum += float(p[1]) * float(p[2])
				weight += float(p[2])
			finished.emit(clampf(sum / maxf(0.01, weight), 0.0, 1.0), _parts())
	elif not on:
		ready_t -= delta
		if ready_t <= 0.0:
			on = true
			AudioManager.play("sino_round", -8.0)
	else:
		left = maxf(0.0, left - delta)
		_run(delta)
		if left <= 0.0:
			stop()
	queue_redraw()


## Enquanto toca o gongo final.
func _run_out(_delta: float) -> void:
	pass


func stop() -> void:
	if over:
		return
	over = true
	_tail = 0.9
	held = ""
	AudioManager.play("sino_fim", -8.0)


func flash(text: String, good: bool) -> void:
	_flash = text
	_flash_ok = good
	_flash_t = 0.55


func skill_k() -> float:
	return clampf((level - 35.0) / 55.0, 0.0, 1.0)


# --- Entrada ---------------------------------------------------------------------------------

func _down(id: String) -> void:
	held = id
	if on and not over:
		_pressed(id)


func _up(id: String) -> void:
	if held == id:
		held = ""
	if on and not over:
		_released(id)


func _cell_at(at: Vector2) -> String:
	for id: String in _cells:
		if (_cells[id] as Rect2).grow(5.0).has_point(at):
			return id
	return ""


func _gui_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		touch = true
		if e.pressed:
			var id := _cell_at(e.position)
			if id == "" and buttons.size() == 1:
				id = String(buttons[0][0])
			if id != "":
				_finger[e.index] = id
				_down(id)
		elif _finger.has(e.index):
			_up(_finger[e.index])
			_finger.erase(e.index)
		accept_event()
	elif e is InputEventMouseButton and e.device != InputEvent.DEVICE_ID_EMULATION and e.button_index == MOUSE_BUTTON_LEFT:
		touch = false
		if e.pressed:
			var id := _cell_at(e.position)
			if id == "" and buttons.size() == 1:
				id = String(buttons[0][0])
			if id != "":
				_finger[-1] = id
				_down(id)
		elif _finger.has(-1):
			_up(_finger[-1])
			_finger.erase(-1)
		accept_event()


func _input(e: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var slot := -1
	var press := false
	if e is InputEventKey and not e.echo:
		var code: int = e.physical_keycode if e.physical_keycode != 0 else e.keycode
		slot = KEYS.find(code)
		if buttons.size() == 1 and code in [KEY_SPACE, KEY_E, KEY_ENTER]:
			slot = 0
		press = e.pressed
		if slot >= 0:
			touch = false
			pad = false
	elif e is InputEventJoypadButton:
		slot = JOYS.find(e.button_index)
		if buttons.size() == 1 and e.button_index == JOY_BUTTON_A:
			slot = 0
		press = e.pressed
		if slot >= 0:
			touch = false
			pad = true
	if slot < 0 or slot >= buttons.size():
		return
	var id := String(buttons[slot][0])
	if press:
		_down(id)
	else:
		_up(id)
	get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		held = ""
		_finger.clear()


# --- Desenho ---------------------------------------------------------------------------------

func _draw() -> void:
	var s := k()
	# Relógio: nome do treino e barra que esvazia.
	var wide := minf(size.x - 44 * s, 430 * s)
	var x := (size.x - wide) * 0.5
	var y := 24.0 * s
	draw_rect(Rect2(x, y, wide, 44 * s), INK)
	var name_px := UfcTv.fit(_bold, title.to_upper(), roundi(23 * s), wide - 96 * s)
	draw_string(_bold, Vector2(x + 14 * s, y + 30 * s), title.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, name_px, Color.WHITE)
	draw_string(_bold, Vector2(x, y + 30 * s), "%d:%02d" % [int(ceilf(left)) / 60, int(ceilf(left)) % 60], HORIZONTAL_ALIGNMENT_RIGHT, wide - 14 * s, roundi(23 * s), Color.WHITE)
	draw_rect(Rect2(x, y + 44 * s, wide * left / maxf(0.1, length), 4 * s), RED)
	_paint(s)
	_pad(s)
	if not on and not over:
		var text := I18n.t("Prepare-se")
		var line := size.y * (0.22 if size.y > size.x else 0.36)
		draw_string(_bold, Vector2(0, line + 2), text.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, size.x, roundi(52 * s), Color(0, 0, 0, 0.6))
		draw_string(_bold, Vector2(0, line), text.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, size.x, roundi(52 * s), Color.WHITE)
	if _flash_t > 0.0:
		var a := minf(1.0, _flash_t * 4.0)
		var at := Vector2(0, ((size.y * 0.20 if flash_line < 0.0 else flash_line * s) if size.y > size.x else size.y * flash_at) - (0.55 - _flash_t) * 46 * s)
		draw_string(_bold, at + Vector2(0, 2 * s), _flash.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, size.x, roundi(36 * s), Color(0, 0, 0, 0.6 * a))
		draw_string(_bold, at, _flash.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, size.x, roundi(36 * s), Color(1, 1, 1, a) if _flash_ok else Color(1.0, 0.42, 0.38, a))


## Botões: no celular, duas fileiras na altura do polegar direito; no PC, uma fileira baixa com as teclas.
func _pad(s: float) -> void:
	_cells.clear()
	var n := buttons.size()
	if n == 0:
		return
	var tall := size.y > size.x
	var gap := 8.0 * s
	if n == 1:
		var big := (70.0 if touch else 54.0) * s
		var c := Vector2(size.x - 30 * s - big if touch and not tall else size.x * 0.5, size.y - (62.0 if tall else 34.0) * s - big)
		_cells[String(buttons[0][0])] = Rect2(c - Vector2(big, big), Vector2(big, big) * 2.0)
		var on_it := held == String(buttons[0][0])
		draw_circle(c, big * (0.94 if on_it else 1.0), RED.darkened(0.22) if on_it else RED, true, -1.0, true)
		var label := String(buttons[0][1])
		var fs := UfcTv.fit(_bold, label.to_upper(), roundi(25 * s), big * 1.7)
		draw_string(_bold, c + Vector2(-big, fs * 0.36), label.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, big * 2.0, fs, Color.WHITE)
		if not touch:
			_key(Vector2(c.x, c.y + big + 6 * s), "A" if pad else I18n.t("Espaço"), s)
		return
	var cols := 3 if touch else n
	var w := minf((size.x - 44 * s - gap * (cols - 1)) / cols, 176 * s) if tall else (128.0 if touch else 124.0) * s
	var h := (84.0 if tall else 68.0) * s if touch else 52 * s
	var rows := ceili(float(n) / cols)
	var x0 := (size.x - (w * cols + gap * (cols - 1))) * 0.5 if tall or not touch else size.x - 26 * s - (w * cols + gap * (cols - 1))
	var y0 := size.y - (42.0 if tall else 20.0) * s - (h * rows + gap * (rows - 1)) - (30 * s if not touch else 0.0)
	for i in n:
		var id := String(buttons[i][0])
		var r := Rect2(x0 + (i % cols) * (w + gap), y0 + floorf(float(i) / cols) * (h + gap), w, h)
		_cells[id] = r
		var lit := held == id
		draw_rect(r, RED if lit else INK)
		draw_rect(r, Color(1, 1, 1, 0.9 if _wanted(id) else 0.16), false, 2.4 * s if _wanted(id) else 1.2 * s)
		var fs := UfcTv.fit(_mid, String(buttons[i][1]), roundi(22 * s), w - 12 * s)
		draw_string(_mid, Vector2(r.position.x, r.get_center().y + fs * 0.35), String(buttons[i][1]), HORIZONTAL_ALIGNMENT_CENTER, w, fs, Color.WHITE)
		if not touch:
			_key(Vector2(r.get_center().x, r.end.y + 4 * s), JOY_NAMES[i] if pad else KEY_NAMES[i], s)


## Marca o botão que a cena está pedindo (só quando o treino ensina).
func _wanted(_id: String) -> bool:
	return false


func _key(top: Vector2, text: String, s: float) -> void:
	var w := maxf(26 * s, _mid.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(16 * s)).x + 12 * s)
	draw_rect(Rect2(top.x - w * 0.5, top.y, w, 24 * s), Color.WHITE)
	draw_string(_mid, Vector2(top.x - w * 0.5, top.y + 17.5 * s), text, HORIZONTAL_ALIGNMENT_CENTER, w, roundi(16 * s), Color("#111111"))
