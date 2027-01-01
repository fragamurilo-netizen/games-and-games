extends Control
## Controle da luta ao vivo. A lista de ações e o tempo de recuperação pertencem
## ao motor. Trocar a câmera não recria o direcional, o atleta ou o relógio.

signal command(key: String)

enum Device { TOUCH, KEYBOARD, GAMEPAD }

const KEYS := [KEY_Y, KEY_U, KEY_I, KEY_O, KEY_H, KEY_J, KEY_K, KEY_L]
const SHORTCUTS := {"checar": KEY_G, "sprawl": KEY_T, "guarda": KEY_Q, "esquiva": KEY_E, "trocar_base": KEY_R, "more": KEY_F, "view": KEY_V, "pause": KEY_SPACE}
const FACES := [JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_A, JOY_BUTTON_B]
const BUTTONS := {
	JOY_BUTTON_RIGHT_SHOULDER: "guarda", JOY_BUTTON_LEFT_STICK: "trocar_base",
	JOY_BUTTON_RIGHT_STICK: "sprawl", JOY_BUTTON_START: "pause", JOY_BUTTON_BACK: "view"
}
const JOY_HINT := {
	"checar":"LB+RT", "sprawl":"R3", "guarda":"RB", "esquiva":"RT", "trocar_base":"L3", "more":"LT", "view":"Back", "pause":"Start"
}
const Ring := preload("res://scripts/ui/components/sub_ring.gd")
const Footwork := preload("res://scripts/systems/direct_footwork.gd")
const DEAD_ZONE := 0.2
const CHAIN := Color("#55caf8")
const TEXT := {
	"checar":"Checar", "esgrima":"Esgrima", "nuca":"Nuca", "postura":"Postura", "prender":"Amarrar",
	"jab":"Jab", "direto":"Direto", "gancho":"Gancho", "chute_baixo":"Chute baixo",
	"chute_alto":"Chute alto", "clinch":"Clinch", "queda":"Queda", "finta":"Finta",
	"jab_corpo_passo":"Jab no corpo", "direto_corpo":"Direto baixo", "uppercut":"Upper",
	"overhand":"Overhand", "chute_corpo":"Chute médio", "chute_frontal":"Frontal",
	"chute_giratorio":"Giratório", "joelhada_voadora":"Voadora", "joelhada":"Joelhada",
	"cotovelada":"Cotovelada", "soco_curto":"Soco curto", "gancho_costela":"Costela",
	"dominar":"Dominar", "soltar":"Soltar", "uppercut_curto":"Upper curto", "joelhada_coxa":"Na coxa",
	"joelhada_puxada":"Puxar joelho", "trip":"Calço", "corpo":"Cinturada",
	"bater":"Bater", "passar":"Passar", "finalizar":"Finalizar", "levantar":"Levantar",
	"raspar":"Raspar", "repor":"Repor", "ponte":"Ponte", "soco":"Soco",
	"apertar":"Apertar", "escapar":"Escapar", "martelo":"Martelo", "pegar_costas":"Costas", "guarda":"Defender", "esquiva":"Esquiva",
	"sprawl":"Sprawl", "pesar":"Peso", "enquadrar":"Espaço",
	"muda_aberta":"Abrir guarda", "muda_borboleta":"Borboleta", "muda_em_pe":"Ficar de pé", "muda_norte_sul":"Norte-sul",
	"muda_joelho":"Joelho", "muda_alta":"Montada alta", "muda_tartaruga":"Virar de 4", "muda_brucos":"Achatar",
	"muda_ganchos":"Ganchos", "muda_base":"Firmar",
	"trocar_base":"Base", "more":"Mais", "view":"3D", "pause":"Pausar"
}
const RED := Color("#ef3648")
const BLUE := Color("#479cff")
const INK := Color("#0c0e12")
const MUTED := Color("#c1c6d1")
const PANEL := Color("#242931")
const GOLD := Color("#ffd274")
const OPEN := Color("#65e2bf")
const PAD := 10.0
const GAP := 5.0

var _bold := Fonts.ui(800, 74)
var _small := Fonts.ui(650, 88)
var _sides: Array[String] = []
var _player := -1
var _clock := ""
var _gas := [1.0, 1.0]
var _position := ""
var _notice := ""
var _threat := false
var _openings := {}
var _chains := {}
var _check_wait := 0.0
var _low_threat := false
var _step_route := Vector2.ZERO
var _step_hint := ""
var _next_reply := 0.0
var _step_risk := false
var _level := false
var _step_reward := ""
var _stance := 0
var _page := 0
var _school: Array[String] = []
var _captions := {}
var _signature := ""
var _extra: Array[String] = []
var _primary: Array[String] = []
var _actions: Array[String] = []
var _standing := false
var _can_sprawl := false
var _defense_wait := 0.0
var _pressure := 0.0
var _active_guard := ""
var _entry := false
var _view3d := false
var _recovery := 0.0
var _grip := 1.0
var _longest := 0.0
var _cells := {}
var _stick: Rect2
var _finger := -1
var _protect := -1
var _keys := {}
var _axis := Vector2.ZERO
var _queued := ""
var _engine: FightEngine
var _flash := ""
var _light := 0.0
var _device := Device.TOUCH
var _joy_id := -1
var _stick_axis := Vector2.ZERO
var _buttons := {}
var _triggers := {}
var _waiting := false
var _locking := false
var _last_context := ""
var _ring: Ring


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_ring = Ring.new()
	add_child(_ring)
	Input.joy_connection_changed.connect(_connection_changed)
	resized.connect(func():
		clear_input()
		_layout())


func setup(e: FightEngine, spatial: bool) -> void:
	_engine = e
	_player = e.control_side
	_sides = [e.f[0].short_name().to_upper(), e.f[1].short_name().to_upper()]
	if not uses_gamepad():
		_device = Device.TOUCH if DisplayServer.is_touchscreen_available() else Device.KEYBOARD
	_last_context = ""
	_ring.setup(e)
	_page = 0
	clear_input()
	sync(e, Fmt.clock(FightEngine.ROUND_S - e.t), spatial, false, 0.0)


func clear_input() -> void:
	if _engine != null:
		_engine.direct_release()
	_axis = Vector2.ZERO
	_keys.clear()
	_clear_joy()
	_finger = -1
	_protect = -1
	_queued = ""
	_flash = ""
	_light = 0.0


func direction() -> Vector2:
	# O canto azul fica à direita, virado para a esquerda. O motor conta a frente e o lado a partir do
	# corpo: inverter só a frente levaria o atleta para cima quando o dedo aponta para baixo.
	var v := aim()
	return -v if _player == 1 else v


## Direção de tela, também para o anel da finalização.
func aim() -> Vector2:
	var v := Vector2(float(_down(KEY_D, KEY_RIGHT)) - float(_down(KEY_A, KEY_LEFT)),
		float(_down(KEY_S, KEY_DOWN)) - float(_down(KEY_W, KEY_UP)))
	if v == Vector2.ZERO:
		v = _axis
	if v == Vector2.ZERO:
		v = Vector2(int(_buttons.has(JOY_BUTTON_DPAD_RIGHT)) - int(_buttons.has(JOY_BUTTON_DPAD_LEFT)),
			int(_buttons.has(JOY_BUTTON_DPAD_DOWN)) - int(_buttons.has(JOY_BUTTON_DPAD_UP)))
	if v == Vector2.ZERO and _stick_axis.length() > DEAD_ZONE:
		v = _stick_axis.normalized() * inverse_lerp(DEAD_ZONE, 1.0, _stick_axis.length())
	return v.limit_length()


## O painel não segura a cabeça fora da linha: a esquiva dele é o botão.
func lean() -> Vector2:
	return Vector2.ZERO


func anchored() -> bool:
	return false


func spin() -> float:
	return 0.0


func _down(first: int, second: int) -> bool:
	return _keys.has(first) or _keys.has(second)


## Nocaute do jogador: até o árbitro chegar, qualquer botão de golpe leva o atleta para cima.
var finishing := false


func take_action() -> String:
	var action := _queued
	_queued = ""
	if action == "guarda" or (action.is_empty() and _blocking()):
		if _engine != null and _engine.pos == "clinch" and aim().y > 0.50:
			return "guarda_baixa"
		return "guarda"
	return action


func _blocking() -> bool:
	return not _locking and (_keys.has(KEY_Q) or _protect != -1 or _buttons.has(JOY_BUTTON_RIGHT_SHOULDER))


func _step_label() -> String:
	if _step_route == Footwork.WEAVE:
		return I18n.t("Pêndulo")
	return I18n.t("Recuo" if _step_route == Footwork.PULL else "Pivô")


func sync(e: FightEngine, time: String, spatial: bool, waiting: bool, dt: float, stopped: bool = false) -> void:
	_clock = "R%d   %s" % [e.round_no, time]
	_view3d = spatial
	_ring.offset_top = header_height()
	_ring.offset_bottom = -tray_height()
	_ring.sync(e, dt)
	_openings.clear()
	_next_reply = 0.0
	_chains.clear()
	if waiting or stopped:
		_waiting = true
		_notice = I18n.t("Bata para continuar" if finishing else ("Luta interrompida" if stopped else "Fim da troca"))
		_threat = false
		queue_redraw()
		return
	_gas[0] = float(e.s[0].st)
	_gas[1] = float(e.s[1].st)
	_stance = e.direct_stance()
	_light = maxf(0.0, _light - dt)
	_recovery = e.direct_ready()
	_grip = e.direct_grip()
	_defense_wait = e.direct_defense_ready()
	_check_wait = e.direct_check_ready()
	_pressure = e.direct_control_edge()
	_active_guard = e.direct_guard
	_entry = false
	_low_threat = false
	if not e.direct_threat.is_empty():
		var state := e.direct_state()
		_entry = bool(state.get("entry", false))
		var kind: String = state.get("preparing", "")
		_low_threat = e.STRIKES.has(kind) and e.STRIKES[kind].zone == "legs" and e.STRIKES[kind].skill == "chutes"
	if _recovery <= 0.0:
		_longest = 0.0
	else:
		_longest = maxf(_longest, _recovery)
	_waiting = waiting
	var context := "%s/%s%s/%d/%d/%s/%d" % [e.pos, e.gpos, FightEngine.Holds.current(e), e.top, e.tie_owner, e.direct_submission, e.direct_attacker]
	if context != _last_context:
		_last_context = context
		_standing = e.pos == "solto"
		_can_sprawl = e.pos in ["solto", "clinch"]
		_locking = e.direct_attacker == _player
		_primary = e.direct_actions()
		_extra = e.direct_actions(true)
		_school = e.direct_school_actions()
		_captions.clear()
		for kind: String in _school:
			_captions[kind] = e.direct_school_label(kind)
		_signature = e.sigs[_player]
		_page = 0
		_queued = ""
		_layout()
	_step_hint = ""
	_step_reward = ""
	_step_risk = false
	_step_route = Vector2.ZERO
	_level = false
	match e.pos:
		"solto":
			var axis := direction()
			_level = axis.x >= 0.55 or e.dist==2 or e.plans[_player].alvo==2
			_step_route = Footwork.route(axis)
			if _step_route!=Vector2.ZERO:
				_step_hint = _step_label()
				if Footwork.clearance(e,_step_route)<0.15:
					_step_hint = I18n.t("Sem espaço")
					_step_risk = true
				elif e.direct_habit(_step_route)>0.24:
					_step_hint = I18n.t("Saída lida")
					_step_risk = true
			_position = I18n.t(["Longa distância", "Média distância", "Curta distância"][e.dist])
		"clinch":
			_position = I18n.t("Clinch") + ("  ·  " + I18n.t("Controle") if e.tie_owner == _player else "")
		"chao":
			_position = place_of(e) + "  ·  " + I18n.t("Por cima" if e.top == _player else "Por baixo")
	if e.cage:
		_position += "  ·  " + I18n.t("Grade")
	if _recovery <= FightEngine.Pilot.REPLY_BUFFER and e.direct_buffered().is_empty():
		for key: String in _actions:
			if not e.direct_can_buffer(key):
				continue
			var window := e.direct_opening(key)
			if window > 0.0:
				_openings[key] = window
			elif _standing:
				var chain := e.direct_chain(key)
				if chain > 0.0:
					_chains[key] = chain
		# A primeira página não tem uppercut nem soco baixo. Mostrar a
		# página de resposta sem trocar os botões sob o dedo do jogador.
		if _standing and _page == 0 and e.direct_opening_kind() == "weave":
			for key: String in _extra:
				if e.direct_can_buffer(key):
					_next_reply = maxf(_next_reply, e.direct_opening(key))
	if _standing and (not _openings.is_empty() or _next_reply > 0.0):
		if e.direct_opening_kind() == "pull":
			_step_reward = I18n.t("Resposta")
		elif e.direct_opening_kind() == "pivot":
			_step_reward = I18n.t("Ângulo")
		elif e.direct_opening_kind() == "weave":
			_step_reward = I18n.t("Pêndulo")
	_threat = not e.direct_threat.is_empty()
	if e.direct_attacker >= 0:
		_threat = true
		_notice = I18n.t(Styles.sub(e.direct_submission).name)
	elif _threat:
		_notice = e.direct_threat
	elif e.direct_feedback_time > 0.0:
		_notice = e.direct_feedback
	elif _blocking():
		_notice = I18n.t("Guarda alta")
	elif not _chains.is_empty():
		_notice = I18n.t("Combine os golpes")
	elif _standing:
		_notice = I18n.t("Base canhota" if _stance else "Base ortodoxa")
	else:
		_notice = ""
	queue_redraw()


## O nome da posição, com a variação quando há uma.
static func place_of(e: FightEngine) -> String:
	var held := FightEngine.Holds.current(e)
	return I18n.t(FightEngine.GPOS_NAME.get(e.gpos, "Chão") if held == "" else FightEngine.Holds.NAMES[held])


func header_height() -> float:
	return 76.0 if size.x > size.y else 90.0


func tray_height() -> float:
	return clampf(size.y * 0.29, 172.0, 222.0) if size.x > size.y else clampf(size.y * 0.29, 300.0, 370.0)


func _layout() -> void:
	if size.x < 1.0:
		return
	_cells.clear()
	_actions = _school if _page == 2 else (_extra if _page == 1 else _primary)
	var wide := size.x > size.y
	var y := size.y - tray_height()
	var bar := 46.0 if wide else 62.0
	_cells.pause = Rect2(size.x - PAD - 98, y + 2, 98, bar - 5)
	_cells.view = Rect2(size.x - PAD - 163, y + 2, 60, bar - 5)
	var h := (tray_height() - bar - PAD - (GAP if wide else 2 * GAP)) / (2 if wide else 3)
	y += bar
	var stick_width := minf(size.x * 0.255, h * 2.0 + 30.0)
	_stick = Rect2(PAD, y, stick_width, 2.0 * h + GAP)
	var x := _stick.end.x + PAD
	var tool_x := size.x - PAD - minf(size.x * 0.28, 360.0) if wide else PAD
	var right := tool_x - PAD if wide else size.x - PAD
	var columns := clampi(_actions.size(), 1, 4)
	if _actions.size() in [5, 6]:
		columns = 3
	for i in _actions.size():
		var row := i / columns
		var n := mini(columns, _actions.size() - row * columns)
		var w := (right - x + GAP) / n
		var height := h if _actions.size() > columns else h * 2.0 + GAP
		_cells[_actions[i]] = Rect2(x + (i % columns) * w, y + row * (h + GAP), w - GAP, height)
	var utility := ["guarda"] if not _locking else []
	if _locking:
		# Em ataque, escolher soltar em vez de se defender.
		for key: String in _actions:
			var cell: Rect2 = _cells[key]
			if wide:
				cell.size.x = (size.x - x - PAD - GAP) * 0.5
				cell.position.x = x + _actions.find(key) * (cell.size.x + GAP)
			else:
				cell.size.y += h + GAP
			_cells[key] = cell
		queue_redraw()
		return
	if _standing:
		utility.append_array(["esquiva", "trocar_base", "checar"])
	if _can_sprawl:
		utility.append("sprawl")
	if not _extra.is_empty():
		utility.append("more")
	var cols := mini(3 if utility.size() > 4 else 2, utility.size()) if wide else utility.size()
	var high := h * 2.0 + GAP if wide and utility.size() <= 2 else h
	for i in utility.size():
		var line := i / cols if wide else 2
		var count := mini(cols, utility.size() - line * cols) if wide else cols
		var unit := (size.x - PAD - tool_x + GAP) / count
		_cells[utility[i]] = Rect2(tool_x + (i % cols) * unit, y + line * (h + GAP), unit - GAP, high)
	queue_redraw()


func _press(key: String, finger: int) -> void:
	if key in ["pause", "view"]:
		command.emit(key)
		return
	if finishing and key not in ["more", "guarda"]:
		_queued = "segue"
		_flash = key
		_light = 0.16
		queue_redraw()
		return
	if _waiting or not _cells.has(key):
		return
	if key == "more":
		_page = (_page + 1) % (2 if _school.is_empty() else 3)
		_layout()
		return
	if key == "guarda":
		if _engine != null:
			_engine.direct_cover_down()
			if _queued.is_empty() or _engine.STRIKES.has(_queued):
				_queued = key
		if finger != -1:
			_protect = finger
	else:
		_queued = key
	_flash = key
	_light = 0.16
	queue_redraw()


## Força, motor grave e duração seguem o mesmo contato exibido pelo palco.
static func feedback(beat:Dictionary, blocked:bool, player:int) -> Vector3:
	var taken := int(beat.get("side",-1)) != player
	var power := clampf(float(beat.get("dmg",0.))*.6+.22*float(beat.get("quality",.7)),.15,1.)
	if blocked:
		return Vector3(.19,.09 if taken else .035,.037)
	if not beat.get("hit",false):
		return Vector3.ZERO
	var body := String(beat.get("z","")) == "body"
	return Vector3(.13+.51*power, (.34+.52*power if taken else .06+.19*power), .042+power*(.12 if taken else .05)+(.024 if body else 0.))


func contact_feedback(beat:Dictionary, blocked:bool) -> void:
	if not AppSettings.vibration or not uses_gamepad() or _joy_id < 0 or not Input.get_connected_joypads().has(_joy_id):
		return
	var v := feedback(beat,blocked,_player)
	if v.z > 0.:
		Input.start_joy_vibration(_joy_id,v.x,v.y,v.z)


func uses_gamepad() -> bool:
	return _device == Device.GAMEPAD


func _clear_joy() -> void:
	_buttons.clear()
	_triggers.clear()
	_stick_axis = Vector2.ZERO


func _connection_changed(id: int, connected: bool) -> void:
	if connected or id != _joy_id:
		return
	_joy_id = -1
	if uses_gamepad():
		clear_input()
		_device = Device.TOUCH if DisplayServer.is_touchscreen_available() else Device.KEYBOARD
		if is_visible_in_tree():
			command.emit("pause")
	else:
		_clear_joy()


func _joy(event: InputEvent) -> bool:
	# Só um controle dirige a luta. A zona morta impede que a deriva do
	# analógico tome o lugar do teclado ou esconda as dicas de toque.
	if _joy_id >= 0 and event.device != _joy_id:
		return true
	var key := ""
	if event is InputEventJoypadMotion:
		var axis: int = event.axis
		var value: float = event.axis_value
		if axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
			_stick_axis[0 if axis == JOY_AXIS_LEFT_X else 1] = value
			if _stick_axis.length() <= DEAD_ZONE:
				return true
		elif axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
			# Um toque por aperto, mesmo se o gatilho oscilar no limiar.
			if value < 0.28:
				_triggers.erase(axis)
			if value < 0.62 or _triggers.has(axis):
				return true
			_triggers[axis] = true
			if axis == JOY_AXIS_TRIGGER_LEFT:
				key = "more"
			else:
				key = "checar" if _standing and _buttons.has(JOY_BUTTON_LEFT_SHOULDER) else "esquiva"
		else:
			return false
	else:
		var b: int = event.button_index
		if not event.pressed:
			_buttons.erase(b)
			return true
		_buttons[b] = true
		if b in BUTTONS:
			key = BUTTONS[b]
		elif b in FACES:
			var i := FACES.find(b) + (4 if _buttons.has(JOY_BUTTON_LEFT_SHOULDER) else 0)
			if i < _actions.size():
				key = _actions[i]
	# O diálogo de pausa já abre com as dicas certas se Start for o primeiro comando.
	_device = Device.GAMEPAD
	_joy_id = event.device
	if not key.is_empty():
		_press(key, -1)
	return true


func handle(event: InputEvent) -> bool:
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		return _joy(event)
	if event is InputEventKey:
		var k: int = event.keycode
		if not event.pressed:
			_keys.erase(k)
			return false
		if event.alt_pressed or event.is_command_or_control_pressed():
			return false
		var move := k in [KEY_A, KEY_D, KEY_W, KEY_S, KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]
		if not move and k not in KEYS and k not in SHORTCUTS.values():
			return false
		_device = Device.KEYBOARD
		if move:
			_keys[k] = true
		elif not event.echo:
			var i := KEYS.find(k)
			if i < 0:
				_keys[k] = true
				_press(SHORTCUTS.find_key(k), -1)
			elif i < _actions.size():
				_press(_actions[i], -1)
		return true
	# O toque original conserva o índice do dedo. Ignorar a cópia emulada
	# impede um segundo golpe e deixa segurar a defesa enquanto se circula.
	if event.device == InputEvent.DEVICE_ID_EMULATION and (event is InputEventMouseButton or event is InputEventMouseMotion):
		return false
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		_device = Device.TOUCH
		var pos: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		_pointer(event.index, pos, event is InputEventScreenTouch, event is InputEventScreenTouch and event.pressed)
		return true
	if event is InputEventMouseButton or event is InputEventMouseMotion:
		if event is InputEventMouseButton and event.button_index != MOUSE_BUTTON_LEFT:
			return false
		if event is InputEventMouseButton and event.pressed and uses_gamepad():
			_device = Device.KEYBOARD
		var pos: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		_pointer(-2, pos, event is InputEventMouseButton, event is InputEventMouseButton and event.pressed)
		return true
	return false


func _pointer(id: int, pos: Vector2, click: bool, pressed: bool) -> void:
	if click:
		if not pressed:
			if _finger == id:
				_finger = -1
				_axis = Vector2.ZERO
			if _protect == id:
				_protect = -1
			return
		if _stick.has_point(pos):
			_finger = id
		else:
			for key: String in _cells:
				if _cells[key].has_point(pos):
					_press(key, id)
					return
	if _finger == id:
		var v := (pos - _stick.get_center()) / (_stick.size[_stick.size.min_axis_index()] * 0.36)
		_axis = v.limit_length() if v.length() > 0.18 else Vector2.ZERO


func _label(rect: Rect2, value: String, px: int, color: Color = Color.WHITE, align := HORIZONTAL_ALIGNMENT_CENTER, font: Font = null) -> void:
	if font == null:
		font = _bold
	while px > 14 and font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > rect.size.x:
		px -= 1
	var at := rect.position + Vector2(0, (rect.size.y + font.get_ascent(px) - font.get_descent(px)) * 0.5)
	draw_string(font, at.round(), value, align, rect.size.x, px, color)


## Golpes da escola às vezes têm três palavras. Preservar o nome
## e o atalho no celular em pé sem reduzir tudo ao tamanho de legenda.
func _button_text(box: Rect2, caption: String, px: int, color: Color) -> void:
	if box.size.y >= 36 and caption.length() > 7 and _bold.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x > box.size.x:
		var cut := -1
		var center := caption.length() / 2
		for i in caption.length():
			if caption[i] == " " and (cut < 0 or absi(i - center) < absi(cut - center)):
				cut = i
		if cut > 0:
			var height := minf(box.size.y * 0.5, 24.0)
			var line := Rect2(box.position.x, box.get_center().y - height, box.size.x, height)
			_label(line, caption.left(cut).strip_edges(), mini(px, int(height)), color)
			line.position.y += height
			_label(line, caption.substr(cut + 1).strip_edges(), mini(px, int(height)), color)
			return
	_label(box, caption, px, color)


func _draw() -> void:
	if _player < 0 or _cells.is_empty():
		return
	var wide := size.x > size.y
	var width := size.x
	var top := header_height()
	draw_rect(Rect2(0, 0, width, top), INK)
	var center := 154.0 if wide else 132.0
	var wing := (width - center) * 0.5
	for i in 2:
		var x := 0.0 if i == 0 else width - wing
		var color := RED if i == 0 else BLUE
		draw_rect(Rect2(x, 0, wing, 5), color)
		var align := HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT
		var side := Rect2(x + 12, 6, wing - 24, top * 0.45)
		_label(side, _sides[i], 28, Color.WHITE, align)
		side.position.y += side.size.y - 4
		side.size.y = top * 0.29
		var readout := I18n.t("Fôlego %d%%") % roundi(_gas[i] * 100.0)
		if i == _player:
			readout = I18n.t("Você") + "    " + readout
		_label(side, readout.to_upper(), 17, color.lightened(0.25) if i == _player else MUTED, align, _small)
		var bar := Rect2(x + 12, top - 11, wing - 24, 5)
		draw_rect(bar, PANEL)
		bar.size.x *= clampf(_gas[i], 0.0, 1.0)
		if i:
			bar.position.x = width - 12 - bar.size.x
		draw_rect(bar, GOLD if _gas[i] < 0.3 else color)
	var middle := Rect2(wing, 0, center, top)
	draw_rect(middle, Color("#191c22"))
	_label(Rect2(wing, 0, center, top * 0.64), _clock, 31)
	var title := Rect2(wing, top * 0.54, center, top * 0.36)
	if _standing or _waiting:
		if not _waiting and not _step_reward.is_empty():
			_label(title, _step_reward.to_upper(), 18, OPEN)
		elif not _waiting and not _step_hint.is_empty():
			_label(title, _step_hint.to_upper(), 18, GOLD if _step_risk else CHAIN)
		else:
			_label(title, I18n.t("AO VIVO"), 16, MUTED, HORIZONTAL_ALIGNMENT_CENTER, _small)
	else:
		_label(title, I18n.t("Pressão").to_upper(), 16, MUTED, HORIZONTAL_ALIGNMENT_CENTER, _small)
		# A barra avança para o canto de quem está cedendo posição.
		var half := center * 0.5 - 5
		var delta := _pressure * half * (1 if _player == 0 else -1)
		var mid := width * 0.5
		draw_rect(Rect2(mid - half, top - 6, 2 * half, 4), INK)
		draw_rect(Rect2(mid + minf(delta, 0), top - 6, absf(delta), 4), RED if delta > 0 else BLUE)
		draw_rect(Rect2(mid - 1, top - 8, 2, 8), Color.WHITE)
	var y := size.y - tray_height()
	draw_rect(Rect2(0, y, width, tray_height()), INK)
	var area := Rect2(PAD, y, _cells.view.position.x - PAD * 2, _cells.view.size.y)
	if wide:
		area.size.x *= 0.54
		_label(area, _position.to_upper(), 23, MUTED, HORIZONTAL_ALIGNMENT_LEFT)
		area.position.x += area.size.x
		area.size.x *= 0.84
	else:
		area.size.y *= 0.5
		_label(area, _position.to_upper(), 22, MUTED, HORIZONTAL_ALIGNMENT_LEFT)
		area.position.y += area.size.y
	var ink := OPEN if not _openings.is_empty() else (CHAIN if not _chains.is_empty() else Color.WHITE)
	_label(area, _notice.to_upper(), 22, GOLD if _threat else ink, HORIZONTAL_ALIGNMENT_LEFT)
	for key: String in _cells:
		var rect: Rect2 = _cells[key]
		var brace := key in ["sprawl", "pesar", "enquadrar"]
		var hot := ((brace or key == "checar") and _active_guard == key) or (_light > 0.0 and key == _flash) or (key == "guarda" and _blocking()) or (key == "more" and _page > 0)
		var move := key in _actions
		var base := PANEL if move else Color("#181c23")
		draw_rect(rect, (RED if _player == 0 else BLUE).darkened(0.24) if hot else base)
		var caption := I18n.t(TEXT.get(key, key))
		if key == "esquiva" and _step_route!=Vector2.ZERO:
			caption = _step_label()
		elif key=="finta" and _level:
			caption = I18n.t("Finta baixa")
		elif key == "view":
			caption = "CAM" if AppSettings.only_3d() else ("2D" if _view3d else "3D")
		elif key == "more" and _page > 0:
			caption = I18n.t("Escola" if _page == 1 and not _school.is_empty() else "Voltar")
		elif _page == 2 and move:
			caption = _captions[key]
		if move and key == _signature:
			draw_colored_polygon(PackedVector2Array([rect.position, rect.position + Vector2(15, 0), rect.position + Vector2(0, 15)]), GOLD)
		var isolating := key == "finalizar" and _grip < 1.0
		var recovering := move and _recovery > 0.22 and not hot and not _openings.has(key) and not _chains.has(key)
		var faded := _waiting or isolating or (key == "checar" and _check_wait > 0.0 and not hot) or (brace and _defense_wait > 0.0 and not hot) or recovering
		var label := rect.grow(-3)
		if uses_gamepad():
			var i := _actions.find(key)
			var hint: String = JOY_HINT.get(key, "")
			if move:
				hint = ("LB+" if i >= 4 else "") + ["X", "Y", "A", "B"][i % 4]
			var lines := 40 if label.size.y >= 56 and caption.length() > 10 else 20
			var y_hint := label.get_center().y - (lines + 16) * 0.5
			_label(Rect2(label.position.x, y_hint, label.size.x, 16), hint.to_upper(), 16, MUTED if faded else GOLD)
			label.position.y = y_hint + 16
			label.size.y = lines
		elif _device == Device.KEYBOARD and key not in ["pause", "view"]:
			var k: int = KEYS[_actions.find(key)] if move else SHORTCUTS[key]
			caption = OS.get_keycode_string(k) + "  " + caption
		_button_text(label, caption.to_upper(), 22 if wide else 21, MUTED if faded else Color.WHITE)
		if key == "esquiva" and _step_route!=Vector2.ZERO and not _waiting:
			draw_rect(rect.grow(-1.5), GOLD if _step_risk else CHAIN, false, 2.0)
		elif key == "checar" and not _waiting:
			if _check_wait > 0.0:
				var filled := clampf(1.0 - _check_wait / FightEngine.Pilot.Striking.RESET, 0, 1)
				draw_rect(Rect2(rect.position.x, rect.end.y - 4, rect.size.x * filled, 4), MUTED)
			elif _low_threat:
				draw_rect(rect.grow(-1.5), GOLD, false, 3)
		elif brace and not _waiting:
			if _defense_wait > 0.0:
				# Relógio separado dos golpes. Ainda pode haver tempo de recuperação da base.
				draw_rect(Rect2(rect.position.x, rect.end.y - 4, rect.size.x * clampf(1.0 - _defense_wait / 2.72, 0, 1), 4), MUTED)
			elif key == "sprawl" and _entry:
				draw_rect(rect.grow(-1.5), GOLD, false, 3)
			else:
				draw_rect(Rect2(rect.position.x, rect.end.y - 4, rect.size.x, 4), GOLD)
		elif (move and _openings.has(key)) or (key == "more" and _next_reply > 0.0):
			var window := _next_reply if key == "more" else float(_openings[key])
			draw_rect(rect.grow(-1.5), OPEN, false, 3)
			draw_rect(Rect2(rect.position.x, rect.end.y - 6, rect.size.x * window, 6), OPEN)
		elif move and _chains.has(key):
			draw_rect(rect.grow(-1.0), CHAIN, false, 2)
			draw_rect(Rect2(rect.position.x, rect.end.y - 5, rect.size.x * _chains[key], 5), CHAIN)
		elif isolating:
			draw_rect(Rect2(rect.position.x, rect.end.y - 4, rect.size.x * _grip, 4), GOLD)
		elif move and _longest > 0.0:
			draw_rect(Rect2(rect.position.x, rect.end.y - 4, rect.size.x * (1.0 - _recovery / _longest), 4), GOLD)
	var c := _stick.get_center()
	var radius := minf(_stick.size.x, _stick.size.y) * 0.43
	draw_circle(c, radius, PANEL)
	draw_arc(c, radius, 0.0, TAU, 64, Color("#636b79"), 2.0, true)
	for i in 4:
		var v := Vector2.RIGHT.rotated(PI * 0.5 * i)
		var p := c + v * radius * 0.85
		draw_polyline(PackedVector2Array([p - v * 7 + v.orthogonal() * 7, p, p - v * 7 - v.orthogonal() * 7]), MUTED, 3.0, true)
	if _standing and not _waiting and _step_route!=Vector2.ZERO:
		var way := -_step_route if _player == 1 else _step_route
		draw_arc(c, radius+3.0, way.angle()-.55, way.angle()+.55, 16, GOLD if _step_risk else CHAIN, 4.0, true)
	var d := aim()
	draw_circle(c + d * radius * 0.6, radius * 0.44, Color("#505967") if d == Vector2.ZERO else Color.WHITE)
	if _device != Device.TOUCH and d == Vector2.ZERO:
		_label(_stick, "L" if uses_gamepad() else "WASD", 15)
