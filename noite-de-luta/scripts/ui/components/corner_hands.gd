extends Control
## O minuto do canto com a mão de quem joga (4.63): pelos olhos do cutman, ferro gelado no inchaço, cotonete no corte,
## vaselina onde a luva pega e água na pausa da respiração. A conta é de `cutman.gd`; aqui ficam o comando, o rosto que
## responde e o pouco que a tela precisa dizer. Serve à luta jogada e ao empresário que cuida do atleta pelo painel.
##
## Controle: analógico esquerdo leva a mão, R2 (ou A) aperta, L1 e R1 trocam a ferramenta, Y volta para a luta.
## Teclado: WASD ou setas, espaço, Q e E ou 1 a 4, Enter. Mouse e toque: o dedo é a mão.

## O intervalo acabou. `care` é o registro do trabalho; `onward` diz se é para tocar o gongo já.
signal done(care: Array, onward: bool)
## Quer mexer no plano antes do round.
signal plan

enum Device { TOUCH, MOUSE, KEYBOARD, GAMEPAD }

const Cutman := preload("res://scripts/systems/cutman.gd")
const Tv := preload("res://scripts/ui/fight2d/essential_tv.gd")
const Corner := preload("res://scripts/ui/fight2d/corner_ring.gd")
const NAMES := {"ferro": "Ferro gelado", "cotonete": "Cotonete", "vaselina": "Vaselina", "agua": "Água"}
const TIPS := {"ferro": "Aperte parado. Levante para gelar de novo", "cotonete": "Aperte dentro do corte e não solte",
	"vaselina": "Passe de leve onde a luva pega", "agua": "Água na pausa, depois que ele soltar o ar"}
## O que o canto grita quando a mão erra.
const SHOUTS := {"esfrega": "Não esfregue!", "dor": "Mais leve!", "solta": "Soltou antes de fechar", "tosse": "Espere ele soltar o ar"}
const BREATHS := {"puxa": "Puxa o ar", "solta": "Solta", "espera": "Agora"}
const COLD := Color("#8fd0ff")
const WARM := Color("#ff9a62")
const BLOOD := Color("#ff5a66")
const GREASE := Color("#ffd98a")
const GOOD := Color("#65e2bf")
const TINT := {"ferro": COLD, "cotonete": BLOOD, "vaselina": GREASE, "agua": COLD}
const KEYS := {KEY_A: Vector2.LEFT, KEY_LEFT: Vector2.LEFT, KEY_D: Vector2.RIGHT, KEY_RIGHT: Vector2.RIGHT, KEY_W: Vector2.UP, KEY_UP: Vector2.UP,
	KEY_S: Vector2.DOWN, KEY_DOWN: Vector2.DOWN}
## Rosto por segundo com o direcional no fim do curso, e o freio de quem está em cima da ferida.
const REACH := 1.7
const SETTLE := 0.50
const DEAD := 0.16
## A mão de quem só tem um botão: pesa o certo, sem doer.
const PRESS := 0.68
## O dedo trabalha abaixo da ferida, para não escondê-la.
const THUMB := 74.0
## Até onde a mão sobe: a testa, antes do cabelo.
const HIGH := 0.84
const ENTER_S := 0.75
const LEAVE_S := 1.55

var cut: Cutman
var view: FightView3D
var side := 0
var next_round := 2
## A tela pode pôr os botões dela no lugar dos meus (painel do empresário).
var label_go := ""
var _rig: Rig2D
var _ring: Control
var _base := {}
var _phase := ""
var _t := 0.0
var _at := Vector2(0.15, 0.05)
var _force := 0.0
var _trigger := 0.0
var _pressed := false
var _stick := Vector2.ZERO
var _dpad := {}
var _device := Device.TOUCH
var _joy := -1
var _finger := -1
var _pointer := Vector2.INF
var _tip_left := 0.0
var _shout := ""
var _shout_left := 0.0
var _glow: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _last_breath := ""
var _held := false
var _bye := false
var _tabs: Array[Rect2] = []
## O desenho fica por cima da vista, que é filha desta tela quando o canto é montado à parte.
var _ink := Control.new()
var _go: Button
var _plan: Button
var _tipped := {}
var _soak := 0.0
var _voice := "sopro_m"
## O rosto que o round deixou, ponto por ponto, e quanto falta para a tela mostrar o cuidado de novo.
var _hurt: Rig2D.Wounds
var _shown_at := 0.0


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ink.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ink.draw.connect(_paint)
	add_child(_ink)
	resized.connect(_layout)


## A luta jogada: o palco já está no ar com o rosto que o round deixou. `boxers` são os do circuito. Com a luta em 2D o
## canto é montado à parte, com as mesmas feridas.
func open(shown: Control, stage: FightStage2D, w: GameWorld, boxers: Array, who: int, round_no: int) -> void:
	if not shown is FightView3D:
		open_alone(w, stage._fgt[0], stage._fgt[1], "ranked", boxers, who, round_no)
		for i in 2:
			_ring.stage.rigs[i].wear.sides = (stage.rigs[i] as Rig2D).wear.sides
		return
	side = who
	next_round = round_no + 1
	view = shown
	_rig = stage.rigs[who]
	_voice = "sopro_f" if (stage._fgt[who] as Fighter).is_female() else "sopro_m"
	_ready_up(boxers[who])


## Sem luta aberta, ou com a luta em 2D: o canto é montado só para isto.
func open_alone(w: GameWorld, a: Fighter, b: Fighter, kind: String, boxers: Array, who: int, round_no: int) -> void:
	side = who
	next_round = round_no + 1
	_ring = Corner.new()
	add_child(_ring)
	move_child(_ring, 0)
	_ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ring.setup(w, a, b, kind, round_no, who)
	view = _ring.view
	_rig = _ring.stage.rigs[who]
	_voice = "sopro_f" if (a if who == 0 else b).is_female() else "sopro_m"
	for i in 2:
		_dress(_ring.stage.rigs[i], boxers[i])
		_ring.stage._strain[i] = clampf(1.0 - float(boxers[i].stamina), 0.0, 1.0)
	_ready_up(boxers[who])


## Com as feridas do boxeador vai o rosto inteiro; só com os números da simulação, o palco escolhe o lugar de cada uma.
static func _dress(r: Rig2D, boxer: RefCounted) -> void:
	if boxer.wounds != null:
		r.harm = boxer.wounds.twin()
	else:
		r.harm = Rig2D.Wounds.new("boxe", hash([boxer.who, "canto"]))
		r.harm.skin_of(boxer.who, boxer.miles)
		r.harm.adopt({"sites": boxer.sites, "flows": boxer.flows, "marks": boxer.marked, "swell": boxer.swell}, 0)
	r.wear.sides = r.harm.old_sides()
	r.cut = boxer.cut
	r.swelling = clampf(float(boxer.swell) / 1.5, 0.0, 1.0)
	r.face_marks = Vector4(boxer.marked[0], boxer.marked[1], boxer.marked[2], boxer.marked[3])
	r.bruise = maxf(r.swelling * 0.83, float(boxer.head))
	r.sites = boxer.sites.duplicate()
	r.flows = boxer.flows.duplicate()
	r.bleed = boxer.active
	r.sheen = 0.6


func _ready_up(boxer: RefCounted) -> void:
	cut = Cutman.new()
	# A mão trabalha no rosto que está na tela.
	_hurt = boxer.wounds.twin() if boxer.wounds != null else (_rig.harm.twin() if _rig.harm != null else null)
	cut.setup(boxer.swell, boxer.marked, boxer.sites, boxer.flows, boxer.stamina, boxer.body, _hurt)
	_base = {"swell": float(boxer.swell), "marks": boxer.marked.duplicate()}
	_shown_at = 0.0
	_phase = "entra"
	_t = 0.0
	_force = 0.0
	_bye = false
	view.corner_open(side, true)
	view._tv.corner.lean_in = 0.82
	# Placar, legenda e estatística esperam: aqui só o rosto importa.
	view._hud.visible = false
	view.corner_tool(cut.tool)
	var pads := Input.get_connected_joypads()
	_device = Device.GAMEPAD if not pads.is_empty() else (Device.TOUCH if DisplayServer.is_touchscreen_available() else Device.MOUSE)
	_joy = pads[0] if not pads.is_empty() else -1
	_buttons()
	_aim_first()
	_say_tip()
	_layout()


## A mão já chega perto do que mais precisa dela.
func _aim_first() -> void:
	_sides()
	var best := 0.0
	for i in Cutman.SITES:
		var w := cut.weight(cut.tool, i)
		if w > best:
			best = w
			_at = cut.place(cut.tool, i) * Vector2(0.55, 0.55)


## Sem as feridas ponto por ponto, o lado de cada lesão vem do corpo do atleta.
func _sides() -> void:
	if _hurt != null:
		return
	var s := view.corner_sides(side)
	for i in [0, 1, 3]:
		cut.spots[i].x = absf(cut.spots[i].x) * s[i]
		if i < 2:
			cut.lumps[i] = cut.spots[i]


func _buttons() -> void:
	_plan = UIKit.button(I18n.t("Plano"), "InkButton", func(): plan.emit())
	_go = UIKit.button(label_go if not label_go.is_empty() else "Round %d" % next_round, "PrimaryButton", finish)
	for b: Button in [_plan, _go]:
		b.focus_mode = Control.FOCUS_NONE
		# Mesma placa das ferramentas: aqui é transmissão, não menu.
		for state: String in ["normal", "hover", "pressed"]:
			var plate := StyleBoxFlat.new()
			plate.bg_color = (Color(Tv.PLATE, 0.90) if b == _plan else Color("#d00c12")).lightened(0.0 if state == "normal" else (0.10 if state == "hover" else 0.18))
			b.add_theme_stylebox_override(StringName(state), plate)
		for ink: String in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(StringName(ink), Tv.SNOW)
		b.add_theme_font_override(&"font", UfcTv.heavy())
		add_child(b)
	# Quem veio do painel já está no plano.
	_plan.visible = label_go.is_empty()


# --- Medida -------------------------------------------------------------------------------

func _u() -> float:
	return Tv.unit(size.x, size.y)


func _tall() -> bool:
	return size.x < size.y * 0.8


func _layout() -> void:
	if _go == null or size.x < 10.0:
		return
	var u := _u()
	var safe := maxf(size.y * 0.035, 14.0 * u)
	var high := 58.0 * u
	var gap := 6.0 * u
	var room := size.x - safe * 2.0
	var side_w := 168.0 * u
	var low := size.y - safe
	for b: Button in [_plan, _go]:
		b.add_theme_font_size_override(&"font_size", roundi(23.0 * u))
		b.custom_minimum_size = Vector2.ZERO
		b.size = Vector2(side_w, high)
	if _tall():
		_plan.size.x = room * 0.34
		_go.size.x = room - _plan.size.x - gap if _plan.visible else room
		_go.position = Vector2(size.x - safe - _go.size.x, low - high)
		_plan.position = Vector2(safe, low - high)
		low -= high + gap * 2.0
	else:
		_plan.position = Vector2(safe, low - high)
		_go.position = Vector2(size.x - safe - side_w, low - high)
		room = minf(room - (side_w + gap * 4.0) * 2.0, 760.0 * u)
	_tabs.clear()
	var n := Cutman.TOOLS.size()
	var cell := (room - gap * (n - 1)) / n
	for i in n:
		_tabs.append(Rect2(size.x * 0.5 - room * 0.5 + (cell + gap) * i, low - high, cell, high))
	_ink.queue_redraw()


# --- O minuto -----------------------------------------------------------------------------

func _process(dt: float) -> void:
	if _held or cut == null or _phase.is_empty():
		return
	_t += dt
	_tip_left = maxf(0.0, _tip_left - dt)
	_shout_left = maxf(0.0, _shout_left - dt)
	for i in 4:
		_glow[i] = maxf(0.0, _glow[i] - dt * 1.4)
	var goal := maxf(_trigger, PRESS if _pressed else 0.0) if _phase == "trabalha" else 0.0
	_force = move_toward(_force, goal, dt * (7.0 if goal > _force else 9.0))
	_move(dt)
	match _phase:
		"entra":
			if _t >= ENTER_S:
				_phase = "trabalha"
				_t = 0.0
		"trabalha":
			_sides()
			cut.work(dt, _at, _force)
			_hear()
			if cut.left <= 0.0:
				_wrap(cut.worked)
		"sai":
			if _t >= (LEAVE_S if cut.worked else 0.25):
				_phase = ""
				set_process(false)
				view.corner_tool("")
				done.emit(cut.care(), _bye)
				return
	_heal(dt)
	_show_face()
	_ink.queue_redraw()


func _move(dt: float) -> void:
	if _device in [Device.TOUCH, Device.MOUSE]:
		if _pointer != Vector2.INF:
			_at = _at.lerp(_face_from(_pointer), 1.0 - exp(-dt * 24.0))
		return
	var v := _stick if _device == Device.GAMEPAD else _keys()
	var k := v.length()
	if k > DEAD:
		k = minf(1.0, (k - DEAD) / (1.0 - DEAD))
		var slow := lerpf(1.0, SETTLE, cut.fit)
		_at += Vector2(v.x, -v.y).normalized() * pow(k, 1.5) * REACH * slow * dt
	_at = Vector2(clampf(_at.x, -0.95, 0.95), clampf(_at.y, -0.95, HIGH))


func _keys() -> Vector2:
	var v := Vector2.ZERO
	for k: int in _dpad:
		v += KEYS[k]
	return v.limit_length(1.0)


## O ponto do rosto debaixo do dedo. A vista sabe ir do rosto para a tela; aqui se volta por aproximação.
func _face_from(px: Vector2) -> Vector2:
	var q := _at
	for n in 4:
		var here := view.corner_point(q)
		if not here.is_finite():
			return _at
		var miss := px - here
		if miss.length_squared() < 0.5:
			break
		var dx := (view.corner_point(q + Vector2(0.05, 0.0)) - here) / 0.05
		var dy := (view.corner_point(q + Vector2(0.0, 0.05)) - here) / 0.05
		var det := dx.x * dy.y - dx.y * dy.x
		if absf(det) < 1.0:
			return _at
		q += Vector2(miss.x * dy.y - miss.y * dy.x, dx.x * miss.y - dx.y * miss.x) / det
		q = Vector2(clampf(q.x, -0.95, 0.95), clampf(q.y, -0.95, HIGH))
	return q


## O rosto responde na hora: o olho desincha debaixo do ferro, o corte seca debaixo do cotonete.
func _show_face() -> void:
	view.corner_aim(_at, _force if _phase == "trabalha" else 0.0)
	_soak = minf(1.0, _soak + (0.006 * _force * cut.fit * (0.3 + cut.bleeding(cut.on)) if cut.tool == "cotonete" and cut.on >= 0 else 0.0))
	view.corner_state(cut.cold, _soak)
	var row := cut.care()
	_rig.swelling = clampf(Cutman.eased(_base.swell, _base.marks, row) / 1.5, 0.0, 1.0)
	var live := 0.0
	var flows := []
	for i in Cutman.SITES:
		flows.append(cut.bleeding(i))
		live += cut.bleeding(i)
	_rig.flows = flows
	_rig.bleed = clampf(live, 0.0, 1.0)
	var touch := [0.0, 0.0, 0.0, 0.0]
	if cut.on >= 0:
		touch[cut.on] = cut.fit * smoothstep(0.1, 0.5, _force)
	var iron := cut.tool == "ferro"
	var swab := cut.tool == "cotonete"
	for i in Cutman.SITES:
		var chill := cut.ice[i] * 0.55 if i < 2 else 0.0
		_rig.care_cold[i] = maxf(_rig.care_cold[i], maxf(chill, touch[i] * cut.cold if iron else 0.0))
		_rig.care_press[i] = maxf(cut.clot[i], touch[i] * 0.7 if swab else 0.0)
		_rig.care_gel[i] = maxf(_rig.care_gel[i], cut.gel[i])


## O corte e o olho de verdade respondem ao cuidado, com a mesma conta que a luta usa no round seguinte. Enquanto a mão trabalha
## a toalha limpa e o sangue continua correndo por baixo. Refazer dez vezes por segundo basta para o olho.
func _heal(dt: float) -> void:
	if _hurt == null:
		return
	_hurt.step(dt, 0.25, false, true)
	_hurt.mop(1.0 - exp(-dt * Rig2D.Wounds.MOP))
	_shown_at -= dt
	if _shown_at > 0.0:
		return
	_shown_at = 0.10
	var now: Rig2D.Wounds = _hurt.twin()
	now.tend(cut.care())
	_rig.harm = now
	_rig.wear.sides = now.old_sides()


func _hear() -> void:
	for e: Array in cut.events:
		var what := String(e[0])
		var site := int(e[1])
		if SHOUTS.has(what):
			_shout = SHOUTS[what]
			_shout_left = 1.5
		match what:
			"fecha":
				if site >= 0:
					_glow[site] = 1.0
				Sfx.play("toggle_on", -7.0)
				_buzz(0.25, 0.45, 0.09)
			"gela":
				Sfx.play("tab", -12.0, 0.04)
			"gole":
				Sfx.play("tab", -8.0, 0.06)
				_buzz(0.10, 0.25, 0.06)
			"dor", "esfrega", "tosse":
				view.corner_hurt()
				Sfx.play(_voice, -4.0, 0.05)
				_buzz(0.55, 0.30, 0.16)
			"solta":
				_buzz(0.30, 0.10, 0.12)
	# Ele respira alto: quem cuida da água se guia pelo ouvido.
	var now := cut.breathing()
	if now != _last_breath:
		_last_breath = now
		if now == "solta":
			Sfx.play(_voice, -8.0 if cut.tool == "agua" else -17.0, 0.05)
			if cut.tool == "agua":
				_buzz(0.0, 0.16, 0.10)


func _buzz(low: float, high: float, seconds: float) -> void:
	if not AppSettings.vibration:
		return
	if _device == Device.GAMEPAD and _joy >= 0 and Input.get_connected_joypads().has(_joy):
		Input.start_joy_vibration(_joy, low, high, seconds)
	elif _device == Device.TOUCH and maxf(low, high) > 0.3:
		Input.vibrate_handheld(roundi(seconds * 240.0))


func take(what: String) -> void:
	if what == cut.tool:
		return
	cut.take(what)
	_soak = 0.0
	view.corner_tool(what)
	Sfx.play("tab", -6.0)
	_shout_left = 0.0
	_say_tip()


func _shift(way: int) -> void:
	var n := Cutman.TOOLS.size()
	take(Cutman.TOOLS[posmod(Cutman.TOOLS.find(cut.tool) + way, n)])


## A dica de cada ferramenta aparece nas duas primeiras vezes e depois confia em quem joga.
func _say_tip() -> void:
	_tipped[cut.tool] = int(_tipped.get(cut.tool, 0)) + 1
	_tip_left = 3.4 if int(_tipped[cut.tool]) <= 2 else 0.0


## Pronto antes da hora.
func finish() -> void:
	if _phase in ["entra", "trabalha"]:
		_wrap(true)


func _wrap(onward: bool) -> void:
	_bye = onward
	_phase = "sai"
	_t = 0.0
	_go.hide()
	_plan.hide()
	# As mãos largam a ferramenta e firmam o rosto dele uma última vez.
	view.corner_tool("")
	if cut.worked:
		Sfx.play("batida_10s", -7.0)


func working() -> bool:
	return not _phase.is_empty()


func hold(on: bool) -> void:
	_held = on
	_drop()


func close() -> void:
	_phase = ""
	_drop()
	if view != null and _ring == null:
		view.corner_close()
		view._tv.corner.lean_in = 1.0
		view._hud.visible = true


func _drop() -> void:
	_pressed = false
	_trigger = 0.0
	_stick = Vector2.ZERO
	_dpad.clear()
	_finger = -1


# --- Comando ------------------------------------------------------------------------------

func handle(event: InputEvent) -> bool:
	if _held or cut == null or _phase.is_empty() or not is_visible_in_tree():
		return false
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		return _from_joy(event)
	if event is InputEventKey:
		return _from_keys(event)
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return false
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		return _from_touch(event)
	if event is InputEventMouse:
		return _from_mouse(event)
	return false


func _from_joy(event: InputEvent) -> bool:
	if event is InputEventJoypadMotion:
		match int(event.axis):
			JOY_AXIS_LEFT_X: _stick.x = event.axis_value
			JOY_AXIS_LEFT_Y: _stick.y = event.axis_value
			JOY_AXIS_TRIGGER_RIGHT: _trigger = event.axis_value if event.axis_value > 0.06 else 0.0
			_: return false
		if absf(event.axis_value) > 0.3:
			_adopt(Device.GAMEPAD, event.device)
		return true
	_adopt(Device.GAMEPAD, event.device)
	match int(event.button_index):
		JOY_BUTTON_A:
			_pressed = event.pressed
			return true
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_DPAD_LEFT:
			if event.pressed:
				_shift(-1)
			return true
		JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_DPAD_RIGHT:
			if event.pressed:
				_shift(1)
			return true
		JOY_BUTTON_Y:
			if event.pressed:
				finish()
			return true
		JOY_BUTTON_X:
			if event.pressed and _plan.visible:
				plan.emit()
			return true
	return false


func _from_keys(event: InputEventKey) -> bool:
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
	if k in [KEY_SPACE, KEY_J]:
		_adopt(Device.KEYBOARD)
		_pressed = event.pressed
		return true
	if not event.pressed or event.echo:
		return false
	match k:
		KEY_Q: _shift(-1)
		KEY_E: _shift(1)
		KEY_1, KEY_2, KEY_3, KEY_4: take(Cutman.TOOLS[k - KEY_1])
		KEY_ENTER, KEY_KP_ENTER: finish()
		_: return false
	return true


func _adopt(device: int, joy := -1) -> void:
	if joy >= 0:
		_joy = joy
	if _device == device:
		return
	_device = device
	_pointer = Vector2.INF
	_finger = -1
	if device != Device.GAMEPAD:
		_trigger = 0.0


func _local(at: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * at


## Os botões do pé e as abas vêm antes da mão.
func _on_button(at: Vector2) -> bool:
	for b: Button in [_plan, _go]:
		if b.visible and Rect2(b.position, b.size).grow(4.0).has_point(at):
			return true
	return false


func _tab_at(at: Vector2) -> int:
	for i in _tabs.size():
		if _tabs[i].grow(3.0).has_point(at):
			return i
	return -1


func _from_touch(event: InputEvent) -> bool:
	var at := _local(event.position)
	if event is InputEventScreenDrag:
		if event.index != _finger:
			return false
		_pointer = at - Vector2(0, THUMB * _u())
		return true
	if event.pressed:
		if _on_button(at):
			return false
		_adopt(Device.TOUCH)
		var tab := _tab_at(at)
		if tab >= 0:
			take(Cutman.TOOLS[tab])
			return true
		if _finger < 0:
			_finger = event.index
			_pointer = at - Vector2(0, THUMB * _u())
			_pressed = true
			# O dedo pousa onde quer: a mão vai direto para lá.
			_at = _face_from(_pointer)
		return true
	if event.index == _finger:
		_finger = -1
		_pressed = false
		return true
	return false


func _from_mouse(event: InputEventMouse) -> bool:
	var at := _local(event.position)
	if event is InputEventMouseMotion:
		if _device == Device.MOUSE or event.relative.length() > 2.0:
			_adopt(Device.MOUSE)
			_pointer = at
		return false
	if event is InputEventMouseButton:
		match int(event.button_index):
			MOUSE_BUTTON_LEFT:
				if not event.pressed:
					_pressed = false
					return false
				if _on_button(at):
					return false
				_adopt(Device.MOUSE)
				var tab := _tab_at(at)
				if tab >= 0:
					take(Cutman.TOOLS[tab])
				else:
					_pointer = at
					_pressed = true
				return true
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					_shift(-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
				return true
	return false


# --- Desenho ------------------------------------------------------------------------------

func _paint() -> void:
	if cut == null:
		return
	var u := _u()
	var k := smoothstep(0.0, 0.5, _t) if _phase == "entra" else (1.0 if _phase == "trabalha" else 0.0)
	if _phase == "sai":
		_draw_bye(u)
		return
	if k <= 0.0:
		return
	_draw_clock(u, k)
	if _phase == "trabalha" or _t > 0.45:
		_draw_wounds(u, k)
		if cut.tool == "agua":
			_draw_breath(u, k)
		else:
			_draw_hand(u, k)
	_draw_tabs(u, k)
	_draw_line(u, k)


func _draw_clock(u: float, k: float) -> void:
	var secs := ceili(cut.clock())
	var late := secs <= 20
	var font := UfcTv.num()
	var px := roundi(40.0 * u)
	var text := "%d:%02d" % [secs / 60, secs % 60]
	var wide := UfcTv.tw(font, text, px)
	var box := Rect2(size.x * 0.5 - wide * 0.5 - 20.0 * u, size.y * Tv.SAFE * 0.6, wide + 40.0 * u, 50.0 * u)
	_ink.draw_rect(box, Color(Tv.PLATE, 0.86 * k))
	_ink.draw_rect(Rect2(box.position.x, box.end.y - 4.0 * u, box.size.x, 4.0 * u), Color(Tv.NIGHT, k))
	_ink.draw_rect(Rect2(box.position.x, box.end.y - 4.0 * u, box.size.x * clampf(cut.left / Cutman.WORK_S, 0.0, 1.0), 4.0 * u), Color(Tv.LATE if late else Tv.corner(side), k))
	Tv._mid(_ink, font, Rect2(box.position, box.size - Vector2(0, 4.0 * u)), text, px, Color(Tv.LATE if late else Tv.SNOW, k))


func _spot(site: int) -> Vector2:
	return view.corner_point(cut.place(cut.tool, site))


## Um anel em cada ferida que pede a ferramenta da mão: vazio, enchendo, fechado.
func _draw_wounds(u: float, k: float) -> void:
	if cut.tool == "agua":
		return
	for i in Cutman.SITES:
		var got := cut.done(cut.tool, i)
		if not cut.needs(cut.tool, i) and _glow[i] <= 0.0:
			continue
		var at := _spot(i)
		if not at.is_finite():
			continue
		var tint: Color = TINT[cut.tool]
		var shut := got >= 1.0
		var r := (25.0 + 9.0 * _glow[i]) * u
		var a := k * (0.35 + 0.65 * _glow[i] if shut else 1.0)
		_ink.draw_arc(at, r, 0.0, TAU, 48, Color(Tv.NIGHT, 0.55 * a), 7.0 * u, true)
		_ink.draw_arc(at, r, 0.0, TAU, 48, Color(Tv.SNOW, 0.30 * a), 2.0 * u, true)
		if got > 0.005:
			_ink.draw_arc(at, r, -PI * 0.5, -PI * 0.5 + TAU * minf(got, 1.0), 48, Color(GOOD if shut else tint, a), 4.5 * u, true)
		if shut:
			_ink.draw_polyline(PackedVector2Array([at + Vector2(-8, 0) * u, at + Vector2(-2, 7) * u, at + Vector2(9, -7) * u]), Color(GOOD, a), 3.5 * u, true)
		elif cut.tool == "vaselina" and cut.bleeding(i) > 0.06:
			# Molhado não gruda: a gota lembra que falta o cotonete.
			_ink.draw_circle(at, 5.0 * u, Color(BLOOD, a), true, -1.0, true)


## A ponta da ferramenta: temperatura no ferro, peso no cotonete.
func _draw_hand(u: float, k: float) -> void:
	var at := view.corner_point(_at)
	if not at.is_finite():
		return
	var on := _force > Cutman.TOUCH
	_ink.draw_circle(at, 4.0 * u, Color(Tv.NIGHT, 0.7 * k), true, -1.0, true)
	_ink.draw_circle(at, 2.6 * u, Color(Color.WHITE, k), true, -1.0, true)
	var r := 13.0 * u
	match cut.tool:
		"ferro":
			var tint := WARM.lerp(COLD, smoothstep(0.15, 0.65, cut.cold))
			_ink.draw_arc(at, r, -PI * 0.5, -PI * 0.5 + TAU * maxf(0.02, cut.cold), 32, Color(tint, k), 3.5 * u, true)
		"cotonete":
			if on and _device == Device.GAMEPAD:
				var hard := _force > Cutman.HARD
				_ink.draw_arc(at, r, -PI * 0.5, -PI * 0.5 + TAU * _force, 32, Color(BLOOD if hard else (GOOD if _force > 0.35 else Tv.SNOW), k), 3.5 * u, true)
	if _device == Device.TOUCH and _finger >= 0:
		# Do dedo até a ponta, como quem segura o cabo.
		var hold_at := at + Vector2(0, THUMB * u)
		_ink.draw_line(at + Vector2(0, 16.0 * u), hold_at - Vector2(0, 26.0 * u), Color(Color.WHITE, 0.28 * k), 2.0 * u, true)


## O peito dele: enche, esvazia e para. A água entra na parada.
func _draw_breath(u: float, k: float) -> void:
	var at := view.corner_point(Vector2(0.0, -0.62))
	if not at.is_finite():
		return
	var now := cut.breathing()
	var ready := now == "espera" and cut.air < 1.0
	var tint := GOOD if ready or cut.air >= 1.0 else COLD
	var r := lerpf(30.0, 62.0, cut.chest()) * u
	_ink.draw_arc(at, r, 0.0, TAU, 56, Color(Tv.NIGHT, 0.5 * k), 7.0 * u, true)
	_ink.draw_arc(at, r, 0.0, TAU, 56, Color(tint, 0.95 * k), (4.5 if ready else 2.5) * u, true)
	for i in Cutman.SIPS:
		var dot := at + Vector2((i - (Cutman.SIPS - 1) * 0.5) * 20.0, 92.0) * u
		_ink.draw_circle(dot, 6.5 * u, Color(Tv.NIGHT, 0.75 * k), true, -1.0, true)
		_ink.draw_circle(dot, 4.5 * u, Color(GOOD if cut.air * Cutman.SIPS > i + 0.6 else Color(1, 1, 1, 0.35), k), true, -1.0, true)
	if cut.air < 1.0:
		var font := UfcTv.heavy()
		var px := roundi(21.0 * u)
		var text := I18n.t(BREATHS[now]).to_upper()
		_words(font, text, at + Vector2(76.0 * u + UfcTv.tw(font, text, px) * 0.5, 0.0), px, Color(tint if ready else Tv.SNOW, k))


func _draw_tabs(u: float, k: float) -> void:
	var font := UfcTv.heavy()
	for i in _tabs.size():
		var what := Cutman.TOOLS[i]
		var box := _tabs[i]
		var on := what == cut.tool
		var idle := what != "agua" and not _wanted(what)
		_ink.draw_rect(box, Color(Tv.SNOW if on else Tv.PLATE, (0.96 if on else 0.80) * k))
		var bar := Rect2(box.position.x, box.end.y - 5.0 * u, box.size.x, 5.0 * u)
		_ink.draw_rect(bar, Color(Tv.NIGHT, 0.9 * k))
		var got := cut.job(what)
		if not idle and got > 0.0:
			_ink.draw_rect(Rect2(bar.position, Vector2(bar.size.x * got, bar.size.y)), Color(GOOD if got >= 0.995 else TINT[what], k))
		var text := I18n.t(NAMES[what]).to_upper()
		var px := UfcTv.fit(font, text, roundi(22.0 * u), box.size.x - 16.0 * u)
		var ink := Color(Tv.NIGHT) if on else (Color(Tv.SNOW, 0.34) if idle else Tv.SNOW)
		Tv._mid(_ink, font, Rect2(box.position, box.size - Vector2(0, 5.0 * u)), text, px, Color(ink, ink.a * k))
	if _device == Device.GAMEPAD and not _tabs.is_empty():
		var h := 34.0 * u
		var first := _tabs[0]
		var last := _tabs[-1]
		var mid := first.get_center().y
		if _tall():
			PadIcons.paint(_ink, "l1", Vector2(first.position.x + 24.0 * u, first.position.y - 26.0 * u), h, -1, k)
			PadIcons.paint(_ink, "r1", Vector2(last.end.x - 24.0 * u, first.position.y - 26.0 * u), h, -1, k)
		else:
			PadIcons.paint(_ink, "l1", Vector2(first.position.x - 30.0 * u, mid), h, -1, k)
			PadIcons.paint(_ink, "r1", Vector2(last.end.x + 30.0 * u, mid), h, -1, k)
		if _go.visible:
			PadIcons.paint(_ink, "norte", _go.position + Vector2(_go.size.x * 0.5, -22.0 * u), h, -1, k)
		if _plan.visible:
			PadIcons.paint(_ink, "oeste", _plan.position + Vector2(_plan.size.x * 0.5, -22.0 * u), h, -1, k)


func _wanted(what: String) -> bool:
	for i in Cutman.SITES:
		if cut.needs(what, i):
			return true
	return false


## Uma frase de cada vez acima das ferramentas: o grito do canto ou a dica.
func _draw_line(u: float, k: float) -> void:
	var loud := _shout_left > 0.0
	var a := clampf((_shout_left if loud else _tip_left) / 0.35, 0.0, 1.0) * k
	if a <= 0.0 or _tabs.is_empty():
		return
	var font := UfcTv.heavy()
	var text := I18n.t(_shout if loud else TIPS[cut.tool])
	var px := UfcTv.fit(font, text, roundi((26.0 if loud else 23.0) * u), size.x - 40.0 * u)
	_words(font, text, Vector2(size.x * 0.5, _tabs[0].position.y - (26.0 + (34.0 if _device == Device.GAMEPAD and _tall() else 0.0)) * u), px, Color(BLOOD.lightened(0.25) if loud else Tv.SNOW, a))


func _words(font: Font, text: String, at: Vector2, px: int, ink: Color) -> void:
	var wide := UfcTv.tw(font, text, px)
	var spot := (at + Vector2(-wide * 0.5, px * 0.35)).round()
	_ink.draw_string_outline(font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, maxi(4, px / 4), Color(Tv.NIGHT, 0.85 * ink.a))
	_ink.draw_string(font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)


## "Segundos fora": o juiz chama e o canto diz em uma linha como ficou o serviço.
func _draw_bye(u: float) -> void:
	if not cut.worked:
		return
	var a := smoothstep(0.0, 0.18, _t) * (1.0 - smoothstep(LEAVE_S - 0.25, LEAVE_S, _t))
	var font := UfcTv.heavy()
	var got := cut.grade()
	var verdict := "Rosto em ordem" if got >= 0.80 else ("Deu para segurar" if got >= 0.45 else "Ficou serviço por fazer")
	var at := Vector2(size.x * 0.5, size.y * 0.80)
	_words(font, I18n.t("Segundos fora!").to_upper(), at, roundi(46.0 * u), Color(Tv.SNOW, a))
	_words(font, I18n.t(verdict), at + Vector2(0, 46.0 * u), roundi(25.0 * u), Color(GOOD if got >= 0.80 else (Tv.GOLD if got >= 0.45 else BLOOD.lightened(0.2)), a))
