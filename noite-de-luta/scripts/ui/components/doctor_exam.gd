extends Control
## O exame do médico na luta jogada (4.63), no MMA e no boxe. Ele sobe, olha a ferida e diz o que viu. Na dúvida sobre a vista
## ou a cabeça acende a lanterna: quem joga vê pelos olhos do atleta e tem de seguir a luz, com a pancada que levou turvando a
## vista e o inchaço tapando um lado. Depois ele responde: segue, último aviso ou acabou.
##
## A conta é de `ring_doctor.gd`, a cena é de `tv_corner_3d.gd`. Com a luta em 2D a mesma prova acontece no escuro, só com a luz.
## Controle: qualquer analógico aponta os olhos. Teclado: setas ou WASD. Mouse: o ponteiro. Toque: o dedo arrasta o olhar.

## O médico já respondeu e a cena acabou. `answer` é o de `RingDoctor.judge`.
signal done(answer: Dictionary)

enum Device { TOUCH, MOUSE, KEYBOARD, GAMEPAD }

const Doctor := preload("res://scripts/systems/ring_doctor.gd")
const Tv := preload("res://scripts/ui/fight2d/essential_tv.gd")
const Bench := preload("res://scripts/ui/fight2d/tv_corner_3d.gd")
const Vision := preload("res://scripts/ui/components/exam_vision.gdshader")
const KEYS := {KEY_A: Vector2.LEFT, KEY_LEFT: Vector2.LEFT, KEY_D: Vector2.RIGHT, KEY_RIGHT: Vector2.RIGHT, KEY_W: Vector2.UP, KEY_UP: Vector2.UP,
	KEY_S: Vector2.DOWN, KEY_DOWN: Vector2.DOWN}
const GOOD := Color("#65e2bf")
const BAD := Color("#ff5a66")
const WORDS := {Doctor.GO: "Liberado", Doctor.WATCH: "Último aviso", Doctor.STOP: "Luta encerrada"}
const TINTS := {Doctor.GO: GOOD, Doctor.WATCH: Tv.GOLD, Doctor.STOP: BAD}
## Segundos de cada parte: a ferida, o dedo que o rival segue, a piscada que leva aos olhos dele e a resposta.
const LOOK_S := 2.5
const FINGER_S := 1.7
const BLINK_S := 0.55
const SAY_S := 2.3
## Antes disso ninguém pula: dá para ler a frase.
const READ_S := 0.9
const DEAD := 0.14
## O fim do curso do analógico passa um pouco da ponta da luz.
const FULL := 1.22

var light: Doctor.Light
var found := {}
var answer := {}
var mine := false
var live := false
var view: Control
var side := 0
## O relógio parado, para quem tem round em andamento.
var clock_text := ""
var _stage: FightStage2D
var _decide := Callable()
var _rival := 1.0
var _phase := ""
var _t := 0.0
var _flat := false
var _held := false
var _device := Device.TOUCH
var _joy := -1
var _sticks := [Vector2.ZERO, Vector2.ZERO]
var _dpad := {}
var _pad := Vector2.ZERO
var _pointer := Vector2.INF
var _finger := -1
var _from := Vector2.ZERO
var _base := Vector2.ZERO
var _look := Vector2.ZERO
var _at := Vector2.INF
var _thump := 0.0
var _on := 0.0
var _eyes := ColorRect.new()
var _glass := ShaderMaterial.new()
var _ink := Control.new()
var _back := ColorRect.new()


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_back.color = Color("#07080b")
	_glass.shader = Vision
	_eyes.material = _glass
	for c: Control in [_back, _eyes, _ink]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(c)
	_back.visible = false
	_eyes.visible = false
	_ink.draw.connect(_paint)


## `f` é o achado do médico (`RingDoctor.find`). `decide` recebe a nota da luz e devolve a resposta; `rival` é a nota de quem
## não está na mão de ninguém. `on_feet`: o árbitro parou o relógio no meio do round.
func open(shown: Control, stage: FightStage2D, f: Dictionary, yours: bool, on_feet: bool, decide: Callable, rival := 1.0) -> void:
	view = shown
	_stage = stage
	found = f
	side = int(f.side)
	mine = yours
	live = on_feet
	_decide = decide
	_rival = rival
	_flat = not view is FightView3D
	_phase = "olha"
	_t = 0.0
	answer = {}
	var pads := Input.get_connected_joypads()
	_device = Device.GAMEPAD if not pads.is_empty() else (Device.TOUCH if DisplayServer.is_touchscreen_available() else Device.MOUSE)
	_joy = pads[0] if not pads.is_empty() else -1
	_back.visible = _flat
	if not _flat:
		view.exam_open(side, live)
		view._hud.visible = false
	# A cabine anuncia e a torcida cala para ouvir.
	_stage.event_shown.emit({"type": "medico", "side": side, "stop": false})
	_show(0.0)


func working() -> bool:
	return not _phase.is_empty()


func hold(on: bool) -> void:
	_held = on
	_drop()


func close() -> void:
	_phase = ""
	_drop()
	_eyes.visible = false
	if int(answer.get("answer", Doctor.GO)) == Doctor.STOP:
		# Daqui o palco leva a cena até o anúncio.
		_stage._medical_side = side
		_stage.exam_told = true
	if not _flat:
		view.exam_close()
		view._hud.visible = true


func _drop() -> void:
	_sticks = [Vector2.ZERO, Vector2.ZERO]
	_dpad.clear()
	_finger = -1


# --- A cena --------------------------------------------------------------------------------

func _process(dt: float) -> void:
	if _held or _phase.is_empty():
		return
	_t += dt
	match _phase:
		"olha":
			_show(minf(_t, Bench.LAMP - 0.25))
			if _t >= LOOK_S:
				_after_look()
		"dedo":
			_show(Bench.LAMP + 0.2 + _t)
			if _t >= FINGER_S:
				_say(_rival)
		"pisca":
			if _t >= BLINK_S * 0.5 and not _eyes.visible:
				_eyes.visible = true
				_see(0.0)
			if _t >= BLINK_S:
				_phase = "luz"
				_t = 0.0
		"luz":
			_see(dt)
			if light.over():
				_eyes.visible = false
				if not _flat:
					view.exam_eyes(false, Vector2.ZERO, Vector2.ZERO)
				_say(light.score())
		"fala":
			_show(Bench.FINGER + _t)
			if _t >= SAY_S:
				_leave()
				return
	_ink.queue_redraw()


func _show(at: float) -> void:
	if not _flat:
		view.exam_show(at, int(answer.get("answer", Doctor.GO)) == Doctor.STOP)


func _after_look() -> void:
	_t = 0.0
	if not found.lamp:
		_say(1.0)
	elif not mine:
		_phase = "dedo"
	else:
		_phase = "pisca"
		light = Doctor.Light.new()
		light.setup(found.chart, _lid_side(), absi(hash([found.risk, side, "luz"])))
		if AppSettings.reduce_motion:
			light.daze *= 0.5


## O inchaço está do lado em que o rosto foi machucado: o olho direito dele é a direita da tela.
func _lid_side() -> float:
	if found.chart.has("eye"):
		return float(found.chart.eye)
	if _flat:
		return 1.0 if absi(hash([side, "olho"])) % 2 == 0 else -1.0
	return 1.0 if view.corner_sides(side).x < 0.0 else -1.0


func _say(score: float) -> void:
	answer = _decide.call(score)
	_phase = "fala"
	_t = 0.0
	match int(answer.answer):
		Doctor.STOP:
			Sfx.react("vaia", -9.0)
		_:
			Sfx.react("aplauso", -11.0)
	_buzz(0.5, 0.3, 0.22)


func _leave() -> void:
	_phase = ""
	done.emit(answer)


## Pular: a frase já foi lida, a resposta já foi dada.
func _hurry() -> void:
	if _t < READ_S:
		return
	match _phase:
		"olha": _after_look()
		"dedo": _say(_rival)
		"fala": _leave()


# --- Os olhos dele -------------------------------------------------------------------------

func _see(dt: float) -> void:
	_look = _want(dt)
	if dt > 0.0:
		light.step(dt, _look)
	_on = move_toward(_on, 1.0 if light.on() and light.t > light.GRACE else 0.0, dt * 7.0)
	var lamp := light.at
	if _flat:
		_at = size * 0.5 + (lamp - light.gaze) * Vector2(size.x * 0.40, -size.y * 0.42)
	else:
		_at = view.exam_eyes(true, light.gaze, lamp)
	var hidden := light.hidden()
	_glass.set_shader_parameter("daze", light.daze)
	_glass.set_shader_parameter("lid", light.lid)
	_glass.set_shader_parameter("lid_side", light.lid_side)
	_glass.set_shader_parameter("blood", clampf(float(found.chart.wet[0]) * 1.3, 0.0, 1.0))
	_glass.set_shader_parameter("lamp", (_at if _at.is_finite() else Vector2(-9, -9)) / size.max(Vector2.ONE))
	_glass.set_shader_parameter("glare", 1.0 - 0.85 * hidden)
	_glass.set_shader_parameter("clock", fmod(light.t, 600.0))
	_glass.set_shader_parameter("aspect", size.x / maxf(1.0, size.y))
	# O coração na mão: mais forte em quem está pior.
	_thump -= dt
	if _thump <= 0.0 and dt > 0.0:
		_thump = lerpf(0.95, 0.60, light.daze)
		_buzz(0.10 + 0.30 * light.daze, 0.0, 0.07)


## Para onde quem joga aponta, de -1 a 1, direita e cima.
func _want(dt: float) -> Vector2:
	match _device:
		Device.GAMEPAD:
			var v: Vector2 = _sticks[0] if (_sticks[0] as Vector2).length() >= (_sticks[1] as Vector2).length() else _sticks[1]
			var k := v.length()
			return Vector2(v.x, -v.y) / k * minf(1.0, (k - DEAD) / (0.92 - DEAD)) * FULL if k > DEAD else Vector2.ZERO
		Device.KEYBOARD:
			var v := Vector2.ZERO
			for k: int in _dpad:
				v += KEYS[k]
			_pad = _pad.move_toward(Vector2(clampf(v.x, -1.0, 1.0), -clampf(v.y, -1.0, 1.0)), dt * 5.5)
			return _pad
		Device.MOUSE:
			if _pointer == Vector2.INF:
				return Vector2.ZERO
			return ((_pointer - size * 0.5) / (minf(size.x, size.y) * 0.40) * Vector2(1, -1)).limit_length(1.5)
	return _base


func _buzz(low: float, high: float, seconds: float) -> void:
	if not AppSettings.vibration:
		return
	if _device == Device.GAMEPAD and _joy >= 0 and Input.get_connected_joypads().has(_joy):
		Input.start_joy_vibration(_joy, low, high, seconds)
	elif _device == Device.TOUCH and maxf(low, high) > 0.3:
		Input.vibrate_handheld(roundi(seconds * 200.0))


# --- Comando -------------------------------------------------------------------------------

func handle(event: InputEvent) -> bool:
	if _held or _phase.is_empty() or not is_visible_in_tree():
		return false
	if event is InputEventJoypadMotion:
		match int(event.axis):
			JOY_AXIS_LEFT_X: _sticks[0].x = event.axis_value
			JOY_AXIS_LEFT_Y: _sticks[0].y = event.axis_value
			JOY_AXIS_RIGHT_X: _sticks[1].x = event.axis_value
			JOY_AXIS_RIGHT_Y: _sticks[1].y = event.axis_value
			_: return false
		if absf(event.axis_value) > 0.3:
			_adopt(Device.GAMEPAD, event.device)
		return true
	if event is InputEventJoypadButton:
		_adopt(Device.GAMEPAD, event.device)
		if event.pressed and int(event.button_index) in [JOY_BUTTON_A, JOY_BUTTON_Y]:
			_hurry()
			return true
		return false
	if event is InputEventKey:
		if event.is_command_or_control_pressed() or event.alt_pressed:
			return false
		var k: int = event.keycode
		if KEYS.has(k):
			_adopt(Device.KEYBOARD)
			if event.pressed:
				_dpad[k] = true
			else:
				_dpad.erase(k)
			return true
		if event.pressed and not event.echo and k in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
			_hurry()
			return true
		return false
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return false
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		return _from_touch(event)
	if event is InputEventMouse:
		var at := get_global_transform_with_canvas().affine_inverse() * (event.position as Vector2)
		if event is InputEventMouseMotion and (_device == Device.MOUSE or event.relative.length() > 2.0):
			_adopt(Device.MOUSE)
			_pointer = at
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_adopt(Device.MOUSE)
			_pointer = at
			_hurry()
			return true
	return false


## O dedo pousa onde quiser e arrasta o olhar a partir dali. Solto, o olhar fica onde estava.
func _from_touch(event: InputEvent) -> bool:
	var at := get_global_transform_with_canvas().affine_inverse() * (event.position as Vector2)
	var reach := 104.0 * _u()
	if event is InputEventScreenDrag:
		if event.index != _finger:
			return false
		_base = (_look_from + (at - _from) / reach * Vector2(1, -1)).limit_length(1.45)
		return true
	if event.pressed:
		_adopt(Device.TOUCH)
		_hurry()
		if _finger < 0:
			_finger = event.index
			_from = at
			_look_from = _base
		return true
	if event.index == _finger:
		_finger = -1
		return true
	return false


var _look_from := Vector2.ZERO


func _adopt(device: int, joy := -1) -> void:
	if joy >= 0:
		_joy = joy
	if _device == device:
		return
	_device = device
	_pointer = Vector2.INF
	_finger = -1
	_base = Vector2.ZERO


# --- Desenho -------------------------------------------------------------------------------

func _u() -> float:
	return Tv.unit(size.x, size.y)


func _paint() -> void:
	if _phase.is_empty():
		return
	var u := _u()
	match _phase:
		"olha":
			_draw_clock(u, smoothstep(0.1, 0.4, _t))
			_draw_line(u, I18n.t(found.text), smoothstep(0.30, 0.60, _t) * (1.0 - smoothstep(LOOK_S - 0.2, LOOK_S, _t)), Tv.SNOW)
			_draw_hurry(u)
		"dedo":
			_draw_clock(u, 1.0)
			_draw_line(u, I18n.t("Segue a luz. Só com os olhos."), smoothstep(0.0, 0.25, _t), Tv.SNOW)
			_draw_hurry(u)
		"pisca":
			_draw_blink(1.0 - absf(_t / BLINK_S * 2.0 - 1.0))
		"luz":
			_draw_target(u)
			_draw_line(u, I18n.t("Segue a luz. Só com os olhos."), smoothstep(0.0, 0.3, _t) * (1.0 - smoothstep(2.0, 2.5, _t)), Tv.SNOW)
			_draw_blink(1.0 - smoothstep(0.0, 0.16, _t))
		"fala":
			_draw_answer(u)
			_draw_hurry(u)


func _words(font: Font, text: String, at: Vector2, px: int, ink: Color) -> void:
	var wide := UfcTv.tw(font, text, px)
	var spot := (at + Vector2(-wide * 0.5, px * 0.35)).round()
	_ink.draw_string_outline(font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, maxi(4, px / 4), Color(Tv.NIGHT, 0.85 * ink.a))
	_ink.draw_string(font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)


## As pálpebras: a vista fecha e abre do outro lado.
func _draw_blink(k: float) -> void:
	if k <= 0.0:
		return
	var h := size.y * 0.5 * smoothstep(0.0, 1.0, k) + 1.0
	_ink.draw_rect(Rect2(0, 0, size.x, h), Color.BLACK)
	_ink.draw_rect(Rect2(0, size.y - h, size.x, h), Color.BLACK)


func _draw_clock(u: float, k: float) -> void:
	if clock_text.is_empty() or k <= 0.0:
		return
	var font := UfcTv.num()
	var px := roundi(38.0 * u)
	var tag := I18n.t("TEMPO")
	var small := UfcTv.heavy()
	var tag_px := roundi(20.0 * u)
	var tag_w := UfcTv.tw(small, tag, tag_px) + 24.0 * u
	var wide := UfcTv.tw(font, clock_text, px) + 28.0 * u
	var box := Rect2(size.x * 0.5 - (wide + tag_w) * 0.5, size.y * Tv.SAFE * 0.6, wide + tag_w, 46.0 * u)
	_ink.draw_rect(box, Color(Tv.PLATE, 0.86 * k))
	_ink.draw_rect(Rect2(box.position, Vector2(tag_w, box.size.y)), Color(Tv.LATE, 0.95 * k))
	Tv._mid(_ink, small, Rect2(box.position, Vector2(tag_w, box.size.y)), tag, tag_px, Color(Tv.NIGHT, k))
	Tv._mid(_ink, font, Rect2(box.position + Vector2(tag_w, 0), Vector2(wide, box.size.y)), clock_text, px, Color(Tv.SNOW, k))


## Uma frase dele de cada vez, com a cruz ao lado: quem fala é o médico.
func _draw_line(u: float, text: String, k: float, ink: Color, low := 0.0) -> void:
	if k <= 0.0 or text.is_empty():
		return
	var font := UfcTv.heavy()
	var mark := 30.0 * u
	var room := size.x - 60.0 * u - mark
	var px := roundi(29.0 * u)
	var rows := [text]
	if UfcTv.tw(font, text, px) > room:
		rows = Tv.fold(font, text, px, room)
	var line := px * 1.22
	var y := size.y * (1.0 - Tv.SAFE) - 46.0 * u - line * (rows.size() - 1) - low
	var wide := 0.0
	for row: String in rows:
		wide = maxf(wide, UfcTv.tw(font, row, px))
	for n in rows.size():
		_words(font, String(rows[n]), Vector2(size.x * 0.5 + mark * 0.62, y + line * n), px, Color(ink, k))
	var at := Vector2(size.x * 0.5 - wide * 0.5 - mark * 0.62, y + line * (rows.size() - 1) * 0.5)
	_ink.draw_rect(Rect2(at - Vector2.ONE * mark * 0.5, Vector2.ONE * mark), Color(Tv.SNOW, k))
	for r: Vector2 in [Vector2(0.64, 0.22), Vector2(0.22, 0.64)]:
		_ink.draw_rect(Rect2(at - r * mark * 0.5, r * mark), Color("#d00c12", k))


## O anel na lanterna fecha com o tempo em que os olhos estão nela. Longe dela, uma seta diz para que lado ela foi.
func _draw_target(u: float) -> void:
	var mid := size * 0.5
	var k := smoothstep(0.0, 0.3, _t)
	# Para onde ele olha: duas marcas pequenas no meio da vista.
	for s: float in [-1.0, 1.0]:
		var from := (0.0 if s > 0.0 else PI) - 0.5
		_ink.draw_arc(mid, 25.0 * u, from - 0.06, from + 1.06, 12, Color(Tv.NIGHT, 0.40 * k), 6.0 * u, true)
		_ink.draw_arc(mid, 25.0 * u, from, from + 1.0, 12, Color(Tv.SNOW, (0.55 + 0.40 * _on) * k), 3.0 * u, true)
	if not _at.is_finite():
		return
	var r := lerpf(40.0, 34.0, _on) * u
	var a := k * (1.0 - 0.8 * light.hidden())
	_ink.draw_arc(_at, r, 0.0, TAU, 56, Color(Tv.NIGHT, 0.45 * a), 7.0 * u, true)
	_ink.draw_arc(_at, r, 0.0, TAU, 56, Color(Tv.SNOW, 0.34 * a), 2.0 * u, true)
	var got := light.share()
	if got > 0.004:
		_ink.draw_arc(_at, r, -PI * 0.5, -PI * 0.5 + TAU * minf(got, 1.0), 56, Color(GOOD if _on > 0.4 else Color(GOOD, 0.55), a), 4.5 * u, true)
	var far := _at - mid
	if far.length() > 88.0 * u:
		var way := far.normalized()
		var tip := mid + way * 62.0 * u
		var wing := way.orthogonal() * 11.0 * u
		_ink.draw_polyline(PackedVector2Array([tip - way * 12.0 * u + wing, tip, tip - way * 12.0 * u - wing]), Color(Tv.SNOW, 0.85 * k), 4.0 * u, true)
	if _t < 1.4 and _device == Device.GAMEPAD:
		PadIcons.paint(_ink, "ld", mid + Vector2(0, 86.0 * u), 42.0 * u, -1, k * (1.0 - smoothstep(1.0, 1.4, _t)))


func _draw_answer(u: float) -> void:
	var k := smoothstep(0.15, 0.45, _t) * (1.0 - smoothstep(SAY_S - 0.22, SAY_S, _t))
	if k <= 0.0:
		return
	var which := int(answer.answer)
	var tint: Color = TINTS[which]
	var font := UfcTv.heavy()
	var text := I18n.t(String(WORDS[which])).to_upper()
	var px := UfcTv.fit(font, text, roundi(56.0 * u), size.x - 60.0 * u)
	var low := size.y * (1.0 - Tv.SAFE)
	var y := low - 142.0 * u
	_words(font, text, Vector2(size.x * 0.5, y), px, Color(tint, k))
	var wide := UfcTv.tw(font, text, px) * smoothstep(0.15, 0.6, _t)
	_ink.draw_rect(Rect2(size.x * 0.5 - wide * 0.5, y + px * 0.52, wide, 4.0 * u), Color(tint, k))
	_draw_line(u, I18n.t(String(answer.text)), smoothstep(0.30, 0.60, _t) * k, Tv.SNOW)


func _draw_hurry(u: float) -> void:
	var k := smoothstep(READ_S, READ_S + 0.3, _t) * 0.75
	if k <= 0.0:
		return
	var safe := maxf(size.y * Tv.SAFE, 16.0 * u)
	var at := Vector2(size.x - safe - 16.0 * u, size.y - safe - 14.0 * u)
	for n in 2:
		var q := at + Vector2((n - 1) * 13.0 * u, 0)
		_ink.draw_polyline(PackedVector2Array([q + Vector2(-6, -9) * u, q + Vector2(4, 0) * u, q + Vector2(-6, 9) * u]), Color(Tv.SNOW, k), 3.5 * u, true)
	if _device == Device.GAMEPAD:
		PadIcons.paint(_ink, "sul", at - Vector2(46.0 * u, 0), 32.0 * u, -1, k)
