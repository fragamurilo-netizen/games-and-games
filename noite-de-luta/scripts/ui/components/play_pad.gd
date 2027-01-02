extends Control
## Controle de jogo de luta, no desenho dos simuladores de MMA de console: cada botão é um
## membro, L1 pede técnica, L2 baixa o alvo, R1 e R2 bloqueiam, o analógico direito agarra.
## Serve para DualSense, Xbox, Switch, teclado e toque. A tela conversa com ele pela mesma
## interface do painel de ações, e quem decide a luta é o `FightEngine`.

signal command(key: String)

enum Device { TOUCH, KEYBOARD, GAMEPAD }

const ActionPanel := preload("res://scripts/ui/components/fight_pad.gd")
const Ring := preload("res://scripts/ui/components/sub_ring.gd")
const Essential := preload("res://scripts/ui/fight2d/essential_tv.gd")
const PADS := {JOY_BUTTON_X: "oeste", JOY_BUTTON_Y: "norte", JOY_BUTTON_A: "sul", JOY_BUTTON_B: "leste",
	JOY_BUTTON_LEFT_SHOULDER: "l1", JOY_BUTTON_RIGHT_SHOULDER: "r1", JOY_BUTTON_LEFT_STICK: "l3", JOY_BUTTON_RIGHT_STICK: "r3",
	JOY_BUTTON_DPAD_UP: "dpad", JOY_BUTTON_DPAD_DOWN: "dpad", JOY_BUTTON_DPAD_LEFT: "dpad", JOY_BUTTON_DPAD_RIGHT: "dpad",
	JOY_BUTTON_START: "start", JOY_BUTTON_BACK: "select", JOY_BUTTON_TOUCHPAD: "select"}
const KEYS := {KEY_U: "oeste", KEY_I: "norte", KEY_J: "sul", KEY_K: "leste", KEY_Q: "l1", KEY_E: "l2", KEY_SHIFT: "r1", KEY_C: "r2",
	KEY_X: "l3", KEY_F: "r3", KEY_T: "dpad", KEY_SPACE: "start", KEY_P: "start", KEY_V: "select"}
const KEY_NAMES := {"oeste": "U", "norte": "I", "sul": "J", "leste": "K", "l1": "Q", "l2": "E", "r1": "Shift", "r2": "C", "l3": "X", "r3": "F",
	"le_frente": "D", "le_tras": "A", "le_gira": "WASD", "ld_frente": "→", "ld_cima": "↑", "ld_baixo": "↓", "ld_tras": "←", "ld_gira": "↑→↓←",
	"ld_no": "↑", "ld_ne": "↑", "ld_so": "↓", "ld_se": "↓"}
const MOVE_KEYS := [KEY_W, KEY_A, KEY_S, KEY_D]
const GRAB_KEYS := [KEY_UP, KEY_LEFT, KEY_DOWN, KEY_RIGHT]
const LIMBS := {"oeste": PadMoves.HAND_LEFT, "norte": PadMoves.HAND_RIGHT, "sul": PadMoves.LEG_LEFT, "leste": PadMoves.LEG_RIGHT}
## Soco no analógico direito: a mão, a linha e a peça que a dica mostra.
const FLICKS := [[PadMoves.HAND_LEFT, "reto", "ld_no"], [PadMoves.HAND_RIGHT, "reto", "ld_ne"], [PadMoves.HAND_LEFT, "arco", "ld_tras"],
	[PadMoves.HAND_RIGHT, "arco", "ld_frente"], [PadMoves.HAND_LEFT, "sobe", "ld_so"], [PadMoves.HAND_RIGHT, "sobe", "ld_se"]]
## Segundos em que o soco seguinte ainda é da mesma série e troca de mão sozinho.
const SERIES := 1.15
const DEAD := 0.18
const STEP_ON := 0.40
const RED := Color("#ef3648")
const BLUE := Color("#3f8cff")
const INK := Color("#0c0f15")
const STEEL := Color("#aeb6c4")
const GOLD := Color("#ffd274")
const OPEN := Color("#65e2bf")
## O que o juiz do ringue diz, e por quanto tempo fica na tela: para quem joga e sobre o rival.
const CALL_S := 1.9
const RING_CALL := {"solta": ["Solta! Um passo atrás", ""], "responda": ["Responda ou o juiz para!", ""],
	"advertencia": ["Advertência por amarrar", "Ele foi advertido por amarrar"], "ponto": ["Menos um ponto por amarrar", "Ele perdeu um ponto por amarrar"]}

var _e: FightEngine
var _player := -1
var _device := Device.KEYBOARD
var _joy := -1
var _down := {}
## Eixos por aparelho. Só um dirige, o que se mexeu por último.
var _sticks := [Vector2.ZERO, Vector2.ZERO]
var _left := PadGestures.new()
var _right := PadGestures.new()
var _queued := ""
var _lean := Vector2.ZERO
## Girou o analógico com a guarda alta: a cabeça segue o polegar até ele soltar.
var _rolling := false
## Já tirou a cabeça do lugar nesta luta. A dica do ringue não volta.
var _ducked := false
var _hand := -1
var _hand_time := 0.0
var _stepping := 0.0
var _spun := 0.0
var _waiting := false
var _stopped := false
## A tela avisa quando a imagem é reprise: some o painel, fica só o selo e o corte.
var replaying := false:
	set(on):
		if on != replaying:
			replaying = on
			clear_input()
			queue_redraw()
var _view3d := false
## Luta de cinturão: o placar leva o filete dourado.
var belt_fight := false
## O palco desta luta: dele vêm a marca da noite, o ranking, a cor dos calções e a linha da categoria no placar.
var tv: FightStage2D
## No computador, câmera e pausa só aparecem enquanto o mouse se mexe.
const POINTER_S := 2.2
var _pointer := Vector2.INF
var _pointer_t := 0.0
var _clock := ""
var _round := 1
var _names := ["", ""]
var _gas := [1.0, 1.0]
var _notice := ""
var _notice_color := Color.WHITE
var _context := ""
var _hint_left := 0.0
var _hints: Array = []
var _captions := {}
var _links := {}
var _guide := ""
var _spots := {}
var _touches := {}
var _origin := [Vector2.ZERO, Vector2.ZERO]
## O traço em curso no vidro: até onde o dedo foi e em que rumo.
var _far := Vector2.ZERO
var _course := Vector2.ZERO
var _ring: Ring
var _rumble := 0.0
var _flash := {}


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	Input.joy_connection_changed.connect(_connection)
	_ring = Ring.new()
	add_child(_ring)
	resized.connect(func():
		clear_input()
		_layout())


func setup(e: FightEngine, spatial: bool) -> void:
	_e = e
	_player = e.control_side
	_names = [e.f[0].short_name().to_upper(), e.f[1].short_name().to_upper()]
	if _device != Device.GAMEPAD:
		var pads := Input.get_connected_joypads()
		if not pads.is_empty():
			# Quem já ligou o controle começa com os desenhos dele.
			_device = Device.GAMEPAD
		else:
			_device = Device.TOUCH if DisplayServer.is_touchscreen_available() else Device.KEYBOARD
	_context = ""
	clear_input()
	_ring.setup(e)
	_light_up()
	_layout()
	sync(e, Fmt.clock(e.round_s - e.t), spatial, false, 0.0)


## DualSense e DualShock acendem na cor do canto.
func _light_up() -> void:
	for id: int in Input.get_connected_joypads():
		if Input.has_method(&"has_joy_light") and Input.has_joy_light(id):
			Input.set_joy_light(id, RED if _player == 0 else BLUE)


func clear_input() -> void:
	_links.clear()
	_guide = ""
	if _e != null:
		_e.direct_release()
	_down.clear()
	_sticks = [Vector2.ZERO, Vector2.ZERO]
	_left.clear()
	_right.clear()
	_queued = ""
	_lean = Vector2.ZERO
	_rolling = false
	_hand = -1
	_stepping = 0.0
	_spun = 0.0
	_touches.clear()
	_flash.clear()


func uses_gamepad() -> bool:
	return _device == Device.GAMEPAD


# --- O que o motor recebe ------------------------------------------------------------------

## Frente é sempre a direção do adversário. O canto azul luta da direita para a esquerda.
func _oriented(v: Vector2) -> Vector2:
	return Vector2(-v.x if _player == 1 else v.x, v.y)


## O pé segue a tela. O motor conta a frente e o lado a partir do corpo, então quem está virado para
## a esquerda inverte os dois eixos. Inverter só a frente levava o canto azul para cima quando o
## polegar apontava para baixo.
func _ground(v: Vector2) -> Vector2:
	return -v if _player == 1 else v


## Luta de boxe: só existem as mãos, e o analógico direito soca sempre, com qualquer preferência.
func in_ring() -> bool:
	return _e != null and _e.boxe != null


## A voz do juiz do ringue, enquanto ainda vale.
func _referee(e: FightEngine) -> String:
	if not in_ring() or e.t - e.boxe.call_at > CALL_S or not RING_CALL.has(e.boxe.call):
		return ""
	return RING_CALL[e.boxe.call][1 if e.boxe.call_to == 1 - e.control_side else 0]


## A contagem está aberta. Só o equilíbrio de quem caiu responde.
func counting() -> bool:
	return in_ring() and _e.boxe.counting()


## Em pé, com a preferência de boxe, o analógico direito soca e os botões das mãos agarram.
func boxing() -> bool:
	return in_ring() or AppSettings.pad_right == "socar" and _e != null and _e.pos == "solto" and not _dueling()


func _stick(i: int) -> Vector2:
	var v: Vector2 = _sticks[i]
	if v.length() <= DEAD:
		return Vector2.ZERO
	return v.normalized() * minf(1.0, inverse_lerp(DEAD, 0.94, v.length()))


func direction() -> Vector2:
	if counting():
		var left := _stick(0)
		var right := _stick(1)
		return _ground(left if left.length() >= right.length() else right)
	if _queued in ["esquiva", "passo"]:
		return _lean
	if _e != null and _e.direct_duel != null or lean() != Vector2.ZERO:
		return Vector2.ZERO
	# A borda do analógico aciona a esquiva. Segurar o direcional depois
	# permite andar protegido, com o custo e o limite de velocidade da guarda.
	if _held("r1") and _e != null and _e.pos == "solto" and _e.direct_guard == "esquiva":
		return Vector2.ZERO
	return _ground(_stick(0)).limit_length()


## Cabeça solta: com R1 e R2 juntos, ou girando o analógico com a guarda alta, o tronco segue o
## polegar e os pés ficam plantados. No ringue o L2 basta, com as mãos livres para responder.
func lean() -> Vector2:
	return _ground(_stick(0)) if frees_head() else Vector2.ZERO


func frees_head() -> bool:
	if _waiting or _dueling() or _e == null or _e.pos != "solto" or counting():
		return false
	if _held("r1"):
		# No vidro o polegar direito já está na guarda. O esquerdo leva a cabeça direto, sem gesto.
		return _held("r2") or _rolling or in_ring() and _touching()
	return in_ring() and _held("l2") and not _held("r2")


## O alvo é o corpo. No ringue o L2 também leva a cabeça: fora da linha o soco volta no rosto, e por baixo vai na costela.
func _low() -> bool:
	if not _held("l2") or not in_ring() or _e.pos != "solto":
		return _held("l2")
	var v := lean()
	return v.length() < 0.35 or v.x > 0.6 * absf(v.y)


## O direcional como passo do golpe. Com a cabeça solta os pés estão plantados e o soco sai sem variação de passo.
func _way() -> Vector2:
	return Vector2.ZERO if in_ring() and lean() != Vector2.ZERO else _ground(_stick(0))


## Nocaute do jogador: até o árbitro chegar, qualquer botão de golpe leva o atleta para cima.
var finishing := false


func take_action() -> String:
	var action := _queued
	_queued = ""
	if action.is_empty() and not _dueling():
		if _held("r1"):
			return "guarda"
		if _held("r2"):
			return "guarda_baixa"
	return action


## Direção de tela para o anel. Vale o analógico que estiver mais empurrado.
func aim() -> Vector2:
	var a := _stick(0)
	var b := _stick(1)
	return a if a.length() >= b.length() else b


func anchored() -> bool:
	if boxing():
		return _held("l2") and _held("r2")
	return not _dueling() and _oriented(_stick(1)).x < -0.55 and absf(_stick(1).y) < 0.60


func spin() -> float:
	var v := _spun
	_spun = 0.0
	return v


func _dueling() -> bool:
	return _e != null and _e.direct_duel != null


func _held(key: String) -> bool:
	return _down.has(key)


# --- Gestos e botões -----------------------------------------------------------------------

func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	_stepping = maxf(0.0, _stepping - dt)
	_hand_time = maxf(0.0, _hand_time - dt)
	var at := get_local_mouse_position()
	_pointer_t = POINTER_S if _pointer != Vector2.INF and at.distance_squared_to(_pointer) > 4.0 else maxf(0.0, _pointer_t - dt)
	_pointer = at
	for key: String in _flash.keys():
		_flash[key] = float(_flash[key]) - dt
		if _flash[key] <= 0.0:
			_flash.erase(key)
	_read(dt)


func _read(dt: float) -> void:
	for gesture in _left.feed(_ground(_stick(0)), dt):
		_left_gesture(gesture.get_slice(":", 0), gesture.get_slice(":", 1))
	if not _left.engaged or not _held("r1"):
		_rolling = false
	elif in_ring():
		# A saída curta ainda está no ar e o polegar mudou de rumo: daí em diante a cabeça vai com ele.
		if _e.direct_evading() and absf(_left.axis.angle_to(_lean)) > 0.6:
			_rolling = true
	elif _e != null and _e.pos == "solto" and _e.direct_guard == "esquiva" and WAYS[PadGestures.name_of(_left.axis)] != _lean:
		_rolling = true
	for gesture in _right.feed(_oriented(_stick(1)), dt):
		if not boxing():
			_right_gesture(gesture.get_slice(":", 0), gesture.get_slice(":", 1))
		elif gesture.begins_with("empurra"):
			_flick(_stick(1))
	_left.spin()
	_spun += _right.spin()


const WAYS := {"frente": Vector2.RIGHT, "tras": Vector2.LEFT, "cima": Vector2.UP, "baixo": Vector2.DOWN}


func _left_gesture(kind: String, what: String) -> void:
	if _waiting or _dueling() or _e == null or not WAYS.has(what):
		return
	if _e.pos == "solto":
		if frees_head():
			return
		if kind == "empurra" and _held("r1"):
			_send("esquiva")
			_lean = _left.pushed_from() if in_ring() else WAYS[what]
		elif kind == "toque" and not _held("r1"):
			_send("passo")
			_lean = WAYS[what]
			_stepping = STEP_ON
	elif kind == "toque":
		_send(PadMoves.posture(_e, WAYS[what]))


func _right_gesture(kind: String, what: String) -> void:
	if _waiting or _dueling() or _e == null or what == "tras":
		return
	var pro := AppSettings.pad_level == "pro" and _e.pos != "solto"
	if pro and _e.pos == "clinch" and what == "frente" and (_held("l1") or _held("l2")):
		# O mesmo início pode virar um quarto de volta. Confirmar a queda
		# no retorno seco evita derrubar antes da disputa de braço.
		if kind == "toque":
			_send(PadMoves.grapple(_e, what, _held("l1"), _held("l2")))
		return
	if kind == "empurra":
		if _e.pos == "solto" and what == "frente" and _held("r1") and _held("r2"):
			_send("finta_queda")
		elif not pro or what == "frente":
			if what == "frente" and _e.pos == "chao":
				return
			_send(PadMoves.grapple(_e, what, _held("l1"), _held("l2")))
	elif kind == "quarto" and pro:
		_send(PadMoves.grapple(_e, what, _held("l1"), _held("l2")))


func _flick(v: Vector2) -> void:
	if _waiting or counting():
		return
	if _held("r1") and _held("r2"):
		_send("finta")
		return
	var cut := PadMoves.cut(v, _e.direct_stance(), _hand if _hand_time > 0.0 else -1)
	_hand = cut.hand
	_hand_time = SERIES
	if _e.pos == "clinch":
		_send(PadMoves.inside(cut.line, _held("l2")))
		return
	_send(PadMoves.punch(_e, cut.hand, cut.line, _way(), _held("l1"), _low(), _stepping > 0.0))


## O comando de um dos quatro botões com o que está apertado agora.
func _limb(key: String) -> String:
	var way := _ground(_stick(0))
	if in_ring():
		if lean() != Vector2.ZERO:
			# Puxada para trás a cabeça, a curva continua subindo pelo meio.
			way = Vector2.LEFT if way.x <= -PadMoves.PUSH and key in ["sul", "leste"] else Vector2.ZERO
		return PadMoves.ring_button(_e, LIMBS[key], way, _held("l1"), _low(), _stepping > 0.0)
	if boxing():
		return PadMoves.grip_button(_e, LIMBS[key], way, _held("l1"), _held("l2"), _stepping > 0.0, _held("r1"), _held("r2"))
	return PadMoves.button(_e, LIMBS[key], way, _held("l1"), _held("l2"), _stepping > 0.0)


func _send(action: String) -> void:
	# O retorno do analógico no mesmo quadro gera um passo. Não apague
	# um golpe que o polegar direito já pediu.
	if not action.is_empty() and (action != "passo" or _queued.is_empty()):
		_queued = action
		queue_redraw()


func _press(key: String) -> void:
	_flash[key] = 0.14
	if replaying:
		if not _down.has(key):
			_down[key] = true
			if key in ["sul", "start", "leste"]:
				command.emit("cut")
		return
	if key == "start":
		command.emit("pause")
		return
	if key == "select":
		command.emit("view")
		return
	if _down.has(key):
		return
	_down[key] = true
	if finishing and key in ["oeste", "norte", "sul", "leste", "r1", "r2", "l1", "l2"]:
		_queued = "segue"
		return
	if _waiting or _e == null or counting():
		return
	if _dueling():
		if key == "r3":
			_send("finalizar")
		elif key == "l3" and _e.direct_attacker == _player:
			_send("soltar")
		return
	match key:
		"r1", "r2":
			_e.direct_cover_down()
			if _queued.is_empty() or _e.STRIKES.has(FightEngine.Pilot.Striking.family(_queued)) or _queued in ["guarda", "guarda_baixa"]:
				_queued = "guarda" if _held("r1") else "guarda_baixa"
		"l3":
			_send(PadMoves.left_click(_e))
			if _queued == "arrancada":
				_stepping = STEP_ON
		"r3": _send(PadMoves.right_click(_e, _held("l1")))
		"dpad":
			if _e.pos == "solto":
				_send("trocar_base" if in_ring() else "provocar")
		"oeste", "norte", "sul", "leste":
			if _e.pos == "solto" and _held("r1") and _held("r2"):
				_send("finta_queda" if boxing() and not in_ring() and key == "norte" else "finta")
				return
			_send(_limb(key))


func _release(key: String) -> void:
	_down.erase(key)


func _connection(id: int, connected: bool) -> void:
	if connected:
		if _joy < 0 and is_visible_in_tree():
			_device = Device.GAMEPAD
			_light_up()
			_layout()
		return
	if id != _joy and not (_joy < 0 and uses_gamepad()):
		return
	_joy = -1
	if uses_gamepad():
		clear_input()
		_device = Device.TOUCH if DisplayServer.is_touchscreen_available() else Device.KEYBOARD
		_layout()
		if is_visible_in_tree():
			command.emit("pause")


func _from_joy(event: InputEvent) -> bool:
	if _joy >= 0 and event.device != _joy:
		return true
	if event is InputEventJoypadMotion:
		var axis: int = event.axis
		var value: float = event.axis_value
		match axis:
			JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y:
				_sticks[0][axis - JOY_AXIS_LEFT_X] = value
			JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y:
				_sticks[1][axis - JOY_AXIS_RIGHT_X] = value
			JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT:
				var key := "l2" if axis == JOY_AXIS_TRIGGER_LEFT else "r2"
				# O gatilho solta mais embaixo do que prende: não treme no meio do curso.
				if value > 0.45:
					_press(key)
				elif value < 0.28:
					_release(key)
			_: return false
		if absf(value) < 0.30:
			return true
	else:
		var key: String = PADS.get(event.button_index, "")
		if key.is_empty():
			return false
		if event.pressed:
			_adopt(event.device)
			_press(key)
		else:
			_release(key)
		return true
	_adopt(event.device)
	return true


func _adopt(device: int) -> void:
	_joy = device
	if _device != Device.GAMEPAD:
		_device = Device.GAMEPAD
		_touches.clear()
		_light_up()
		_layout()


func _from_keys(event: InputEventKey) -> bool:
	var k: int = event.keycode
	var move := k in MOVE_KEYS
	var grab := k in GRAB_KEYS
	if not move and not grab and not KEYS.has(k):
		return false
	if event.pressed and (event.is_command_or_control_pressed() or event.alt_pressed):
		return false
	if event.echo:
		return true
	if event.pressed and _device != Device.KEYBOARD:
		_device = Device.KEYBOARD
		_layout()
	if move or grab:
		if event.pressed:
			_down[k] = true
		else:
			_down.erase(k)
		var keys: Array = MOVE_KEYS if move else GRAB_KEYS
		var v := Vector2(int(_down.has(keys[3])) - int(_down.has(keys[1])), int(_down.has(keys[2])) - int(_down.has(keys[0])))
		_sticks[0 if move else 1] = v.normalized()
		return true
	if event.pressed:
		_press(KEYS[k])
	else:
		_release(KEYS[k])
	return true


func handle(event: InputEvent) -> bool:
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		var used := _from_joy(event)
		# Um toque inteiro pode caber entre dois quadros.
		_read(0.0)
		return used
	if event is InputEventKey:
		var typed := _from_keys(event)
		if typed:
			_read(0.0)
		return typed
	if event.device == InputEvent.DEVICE_ID_EMULATION and (event is InputEventMouseButton or event is InputEventMouseMotion):
		return false
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		if _device != Device.TOUCH:
			_device = Device.TOUCH
			_layout()
		var at: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		if event is InputEventScreenTouch:
			_touch(event.index, at, event.pressed)
		else:
			_drag(event.index, at)
		_read(0.0)
		return true
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		# No computador o mouse serve à pausa e à câmera, sem trocar o aparelho.
		var at: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		for key: String in ["start", "select"]:
			if _spots.has(key) and at.distance_to(_spots[key].at) <= _spots[key].r * 1.3:
				_press(key)
				return true
	return false


# --- Toque ---------------------------------------------------------------------------------

func _touch(id: int, at: Vector2, pressed: bool) -> void:
	if replaying:
		if pressed:
			command.emit("cut")
		return
	if not pressed:
		var role: String = _touches.get(id, "")
		_touches.erase(id)
		if role == "le" or role == "ld":
			_sticks[0 if role == "le" else 1] = Vector2.ZERO
		elif not role.is_empty():
			_release(role)
		return
	# O alvo mais perto ganha, com folga em volta: polegar não olha onde pisa.
	var best := ""
	var near := INF
	for key: String in _spots:
		var spot: Dictionary = _spots[key]
		var reach: float = float(spot.r) * (1.45 if key in ["le", "ld"] else 1.22)
		var away: float = at.distance_to(spot.at) / reach
		if away < 1.0 and away < near:
			near = away
			best = key
	if best.is_empty():
		return
	_touches[id] = best
	if best in ["le", "ld"]:
		var i := 0 if best == "le" else 1
		# O soco é um traço: vale de onde o dedo encostou, não do centro do desenho.
		_origin[i] = at if best == "ld" and boxing() else _spots[best].at
		_drag(id, at)
	else:
		_press(best)


func _drag(id: int, at: Vector2) -> void:
	var role: String = _touches.get(id, "")
	if role in ["r1", "r2", "l1", "l2"] and not _dueling():
		# O dedo da esquerda continua no analógico. Deslizar da defesa
		# ao membro solta a guarda e dispara uma única resposta. Para a
		# técnica ou o nível baixo, o modificador vale até entrar o golpe.
		for key: String in LIMBS:
			if _spots.has(key) and at.distance_to(_spots[key].at) <= float(_spots[key].r):
				_touches[id] = key
				if role.begins_with("r"):
					_release(role)
				_press(key)
				if role.begins_with("l"):
					_release(role)
				return
		return
	if role not in ["le", "ld"]:
		return
	var i := 0 if role == "le" else 1
	var reach := float(_spots[role].r) * 0.80
	if i == 1 and boxing():
		_swipe(at, reach * 0.52)
		return
	_sticks[i] = (at - _origin[i]).limit_length(reach) / reach


## Traços emendados sem levantar o dedo. Virar de lado começa outro soco no ponto da virada. Voltar
## pelo mesmo caminho é só recolher a mão, e o soco oposto sai depois de cruzar o começo do traço.
func _swipe(at: Vector2, reach: float) -> void:
	var v: Vector2 = at - _origin[1]
	if _right.engaged:
		var gone: Vector2 = at - _far
		var turn := absf(_course.angle_to(gone))
		if turn < 0.55:
			_far = at
		elif turn < 2.3:
			if gone.length() < reach * 0.34:
				return
			_origin[1] = _far
			_sticks[1] = Vector2.ZERO
			_read(0.0)
			v = gone
	if not _right.engaged:
		_far = at
		_course = v.normalized()
	_sticks[1] = v.limit_length(reach) / reach


# --- Retrato da luta -----------------------------------------------------------------------

func sync(e: FightEngine, time: String, spatial: bool, waiting: bool, dt: float, stopped: bool = false) -> void:
	_e = e
	_view3d = spatial
	if (waiting or stopped) and not _waiting:
		clear_input()
	_waiting = waiting or stopped
	_stopped = stopped
	_clock = time
	_round = e.round_no
	_ring.gamepad = uses_gamepad()
	_ring.sync(e, dt)
	for i in 2:
		_gas[i] = float(e.s[i].st)
	var context := "%s/%s%s/%d/%d/%s" % [e.pos, e.gpos, FightEngine.Holds.current(e), e.top, e.tie_owner, _dueling()]
	context += "/%d/%d/%s/%s" % [AppSettings.pad_size, AppSettings.pad_position, AppSettings.pad_right, counting()]
	if context != _context:
		_queued = ""
		_stepping = 0.0
		_context = context
		_layout()
		_hint_left = 5.0
		_hints = _hint_list()
	_hint_left = maxf(0.0, _hint_left - dt)
	if not _ducked and not waiting and e.direct_evading():
		_ducked = true
		_hint_left = minf(_hint_left, 0.6)
	_notice = ""
	_notice_color = Color.WHITE
	if finishing:
		_notice = I18n.t("Bata para continuar")
		_notice_color = GOLD
	elif stopped:
		_notice = I18n.t("Luta interrompida")
	elif _dueling() or _waiting or counting():
		pass
	elif _referee(e) != "":
		_notice = I18n.t(_referee(e))
		_notice_color = GOLD
	elif e.direct_scramble() > 0.0 and e.pos == "solto":
		_notice = I18n.t("Gire o analógico direito e insista")
		_notice_color = GOLD
	elif e.direct_feedback_time > 0.0:
		_notice = e.direct_feedback
		_notice_color = OPEN if not e.direct_opening_kind().is_empty() else Color.WHITE
	if _device == Device.TOUCH:
		_name_buttons()
	_read_links()
	if _dueling() and uses_gamepad() and AppSettings.vibration and _joy >= 0:
		# A pegada apertando treme na mão, mais forte quanto mais coberta.
		_rumble -= dt
		if _rumble <= 0.0 and e.direct_duel.cover > 0.05:
			_rumble = 0.12
			Input.start_joy_vibration(_joy, 0.10 + 0.25 * e.direct_duel.cover, 0.05 + 0.40 * e.direct_duel.meter * e.direct_duel.cover, 0.14)
	queue_redraw()


func contact_feedback(beat: Dictionary, blocked: bool) -> void:
	if not AppSettings.vibration:
		return
	var v := ActionPanel.feedback(beat, blocked, _player)
	if v.z <= 0.0:
		return
	if uses_gamepad():
		if _joy >= 0 and Input.get_connected_joypads().has(_joy):
			Input.start_joy_vibration(_joy, v.x, v.y, v.z)
	elif _device == Device.TOUCH and maxf(v.x, v.y) > 0.40:
		Input.vibrate_handheld(roundi(v.z * 260.0))


static func title_of(e: FightEngine, action: String) -> String:
	match action:
		"montar": return I18n.t("Montar")
		"agarrar": return I18n.t("Agarrar golpe")
		"empurrar": return I18n.t("Empurrar")
		"arrancada": return I18n.t("Avançar")
		"provocar": return I18n.t("Provocar")
		"soltar": return I18n.t("Soltar")
		"cabeca": return I18n.t("Mover a cabeça")
		"saida": return I18n.t("Esquiva curta")
	if ActionPanel.TEXT.has(action):
		return I18n.t(ActionPanel.TEXT[action])
	return I18n.t(e.direct_school_label(action)) if e.STRIKES.has(FightEngine.Pilot.Striking.family(action)) else I18n.t(action.capitalize())


## O que cada peça faz agora, para quem ainda não decorou.
func _hint_list() -> Array:
	var e := _e
	if in_ring() and e.pos == "solto" and not counting():
		# Só no primeiro round, até a pessoa mexer a cabeça uma vez.
		return [["l2,le_gira", "cabeca"], ["r1,le_gira", "saida"]] if _round == 1 and not _ducked else []
	if _dueling() or e.pos == "solto":
		return []
	var out: Array = []
	if in_ring():
		return [["oeste", "soco_curto"], ["sul", "gancho_costela"], ["r3", "soltar"]]
	var pro := AppSettings.pad_level == "pro"
	var minor := PadMoves.grapple(e, "cima", false, false)
	var major := PadMoves.grapple(e, "baixo", false, false)
	var special := PadMoves.grapple(e, "baixo", true, false)
	var turn := "ld_gira" if pro else "ld_baixo"
	out.append(["ld_gira" if pro else "ld_cima", minor])
	if major != minor:
		out.append(["ld_gira" if pro else "ld_baixo", major])
	if special != major and special != minor:
		out.append(["l1," + turn, special])
	for what: String in ["cima", "baixo"]:
		var shift := PadMoves.grapple(e, what, false, true)
		if shift.begins_with(FightEngine.Holds.ORDER) or shift == "nuca":
			out.append(["l2," + ("ld_gira" if pro else "ld_" + what), shift])
	var click := PadMoves.right_click(e)
	if not click.is_empty():
		out.append(["r3", click])
	out.append(["l3", PadMoves.left_click(e)])
	return out


## As pistas usam o mesmo mapeamento do botão naquele instante, inclusive
## base canhota e modificadores. O relógio vem da brecha real no motor.
func _read_links() -> void:
	_links.clear()
	_guide = ""
	if not AppSettings.pad_hints or _waiting or replaying or finishing or _dueling() or not _e.round_live:
		return
	if _e.direct_ready() > FightEngine.Pilot.REPLY_BUFFER or not _e.direct_buffered().is_empty():
		return
	if _e.pos in ["solto", "clinch"]:
		if _e.pos == "solto" and _held("r1") and _held("r2"):
			return
		if _e.pos == "clinch" and not in_ring():
			var pro := AppSettings.pad_level == "pro"
			if _touching():
				# No toque, acenda primeiro o modificador. Com ele pressionado
				# o arco passa ao membro ou ao analógico que completa a ação.
				if not _held("l1") and not _held("l2"):
					_mark_link("l2", "esgrima")
					_mark_link("l1", "trip")
					_mark_link("l1", "joelhada_puxada")
					if not _links.has("l2"):
						_mark_link("l2", "gancho_costela")
					if not _links.has("l1"):
						_mark_link("l1", "soco_curto")
				_mark_link("ld_baixo", PadMoves.grapple(_e, "baixo", _held("l1"), _held("l2")))
				_mark_link("ld_cima", PadMoves.grapple(_e, "cima", _held("l1"), _held("l2")))
			else:
				if _e.tie_owner != _player and absf(_stick(0).y) > 0.24:
					_mark_link("ld_frente", "dominar")
				# A mão que entra por dentro pede uma resposta diferente da joelhada presa.
				_mark_link("l2," + ("ld_gira" if pro else "ld_baixo"), "esgrima")
				_mark_link("l1," + ("ld_gira" if pro else "ld_cima"), "trip")
				_mark_link("l2,oeste", "gancho_costela")
				_mark_link("l1,oeste", "soco_curto")
				_mark_link("l1,sul", "joelhada_puxada")
			_mark_link("l3", "soltar")
		var way := _way()
		for key: String in LIMBS:
			_mark_link(key, _limb(key))
		if boxing() and _e.pos == "solto":
			for cut: Array in FLICKS:
				_mark_link(cut[2], PadMoves.punch(_e, cut[0], cut[1], way, _held("l1"), _low(), _stepping > 0.0))
			if not _held("l1") and not _held("l2") and (_guide.is_empty() or not _links[_guide].reply):
				for cut: Array in FLICKS:
					_mark_link("l2" if _touching() else "l2," + cut[2], PadMoves.punch(_e, cut[0], cut[1], way, false, true, false))
		elif _e.pos == "solto" and _e.direct_opening_kind() == "weave":
			_weave_hint(way)
	elif _e.pos == "chao":
		_mark_link("l3", PadMoves.left_click(_e))
		if AppSettings.pad_level != "pro":
			_mark_link("ld_baixo", PadMoves.grapple(_e, "baixo", _held("l1"), _held("l2")))


## Após o pêndulo as mãos sem modificador podem não ter resposta.
## Indicar o gatilho no toque acende a mão certa assim que ele baixar.
func _weave_hint(way: Vector2) -> void:
	if _held("l1") or _held("l2") or (not _guide.is_empty() and _links[_guide].reply):
		return
	var rear := "norte" if _e.direct_stance() == 0 else "oeste"
	if not _touching() and _stepping <= 0.0:
		var back := "le_tras," if _player == 0 else "le_frente,"
		_mark_link(back + rear, PadMoves.button(_e, LIMBS[rear], Vector2.LEFT, false, false, false))
	_mark_link("l2" if _touching() else "l2," + rear, PadMoves.button(_e, LIMBS[rear], way, false, true, false))


func _mark_link(key: String, action: String) -> void:
	var left := _e.direct_opening(action)
	var reply := left > 0.0
	if not reply:
		left = _e.direct_chain(action)
	if left <= 0.0 or not _e.direct_can_buffer(action):
		return
	_links[key] = {"action": action, "left": left, "reply": reply}
	# Uma só indicação no teclado e no controle. Priorize a resposta à defesa.
	if _guide.is_empty() or (reply and not _links[_guide].reply) or (reply == _links[_guide].reply and action == "direto"):
		_guide = key


func _name_buttons() -> void:
	_captions.clear()
	if _e == null:
		return
	if _dueling():
		_captions.r3 = I18n.t("Trocar") if _e.direct_attacker == _player else ""
		_captions.l3 = I18n.t("Soltar") if _e.direct_attacker == _player else ""
		return
	var feint := _e.pos == "solto" and _held("r1") and _held("r2")
	for key: String in LIMBS:
		_captions[key] = I18n.t("Finta") if feint else title_of(_e, _limb(key))
	_captions.l1 = I18n.t("Técnica")
	_captions.l2 = I18n.t("Baixo")
	_captions.r1 = I18n.t("Bloqueio alto")
	_captions.r2 = I18n.t("Bloqueio baixo")
	_captions.l3 = title_of(_e, PadMoves.left_click(_e))
	var click := PadMoves.right_click(_e)
	_captions.r3 = title_of(_e, click) if not click.is_empty() else ""
	if in_ring():
		_captions.l1 = I18n.t("Força")
		_captions.l2 = I18n.t("Corpo")
		_captions.r3 = I18n.t("Soltar") if _e.pos == "clinch" else (I18n.t("Empurrar") if _held("l1") else I18n.t("Amarrar"))
		_captions.ld = I18n.t("Socar")
		if _e.pos == "solto":
			_captions.r1 = I18n.t("Guarda e cabeça")
		return
	_captions.ld = (I18n.t("Socar") if boxing() else I18n.t("Agarrar")) if _e.pos == "solto" else I18n.t("Transição")
	if _e.pos == "clinch":
		if _held("l1"):
			_captions.ld = I18n.t("↑ Calço  ↓ Cintura")
		elif _held("l2"):
			_captions.ld = I18n.t("↑ Nuca  ↓ Braço")


# --- Lugar e desenho -----------------------------------------------------------------------

func _touching() -> bool:
	return _device == Device.TOUCH


## Deitado, a luta ocupa a tela inteira. Em pé, os comandos têm a faixa de baixo só para eles.
func header_height() -> float:
	return 0.0


## Reserve espaço abaixo do relógio e do último comando aceito.
func caption_top() -> float:
	var wide := size.x > size.y
	if not TvSkin.complete():
		return 10.0 if _strip_low() and not TvSkin.now().high_up else Essential.head(size.x, size.y)
	return 148.0 * (size.y if wide else size.x) / 720.0 if _touching() or not wide else 10.0


func tray_height() -> float:
	if size.x > size.y:
		return 0.0
	var u := size.x / 720.0
	return clampf(size.y * 0.33, 452.0 * u, 540.0 * u) if _touching() else 0.0


func _layout() -> void:
	_spots.clear()
	if size.x < 1.0:
		return
	var wide := size.x > size.y
	var u := (size.y / 720.0) if wide else size.x / 720.0
	var w := size.x
	var h := size.y
	_spots.start = {"at": Vector2(w - 42 * u, 42 * u), "r": 28 * u}
	_spots.select = {"at": Vector2(w - 112 * u, 42 * u), "r": 28 * u}
	if _touching():
		var y := h - tray_height()
		var diamond: Vector2
		if wide:
			_spots.le = {"at": Vector2(178 * u, h - 170 * u), "r": 108 * u}
			_spots.l2 = {"at": Vector2(84 * u, h - 352 * u), "r": 50 * u}
			_spots.l1 = {"at": Vector2(200 * u, h - 372 * u), "r": 50 * u}
			_spots.l3 = {"at": Vector2(350 * u, h - 72 * u), "r": 44 * u}
			diamond = Vector2(w - 186 * u, h - 186 * u)
			_spots.r2 = {"at": Vector2(w - 84 * u, h - 386 * u), "r": 50 * u}
			_spots.r1 = {"at": Vector2(w - 208 * u, h - 398 * u), "r": 50 * u}
			_spots.ld = {"at": Vector2(w - 452 * u, h - 112 * u), "r": 78 * u}
			_spots.r3 = {"at": Vector2(w - 400 * u, h - 248 * u), "r": 44 * u}
		else:
			_spots.l2 = {"at": Vector2(66 * u, y + 62 * u), "r": 48 * u}
			_spots.l1 = {"at": Vector2(184 * u, y + 62 * u), "r": 48 * u}
			_spots.l3 = {"at": Vector2(300 * u, y + 62 * u), "r": 44 * u}
			_spots.r3 = {"at": Vector2(420 * u, y + 62 * u), "r": 44 * u}
			_spots.r1 = {"at": Vector2(536 * u, y + 62 * u), "r": 48 * u}
			_spots.r2 = {"at": Vector2(654 * u, y + 62 * u), "r": 48 * u}
			var low := y + 62 * u + (tray_height() - 62 * u) * 0.56
			_spots.le = {"at": Vector2(134 * u, low), "r": 104 * u}
			_spots.ld = {"at": Vector2(338 * u, low + 52 * u), "r": 74 * u}
			diamond = Vector2(w - 158 * u, low)
		var gap := (98 if wide else 94) * u
		for key: String in ["oeste", "norte", "sul", "leste"]:
			var v: Vector2 = {"oeste": Vector2.LEFT, "norte": Vector2.UP, "sul": Vector2.DOWN, "leste": Vector2.RIGHT}[key]
			_spots[key] = {"at": diamond + v * gap, "r": 58 * u}
		if boxing():
			# O polegar direito risca o soco num alvo grande. Os quatro botões ficam ao redor dele.
			var target := diamond + (Vector2(0, -14) if wide else Vector2(18, 6)) * u
			var big := (124 if wide else 108) * u
			var small := (44 if wide else 40) * u
			_spots.ld = {"at": target, "r": big}
			for k in 4:
				var around := deg_to_rad([50.0, 17.0, -17.0, -50.0][k])
				_spots[["norte", "oeste", "sul", "leste"][k]] = {"at": target - Vector2(cos(around), sin(around)) * (big + small + 9 * u), "r": small}
			if wide:
				_spots.r3 = {"at": Vector2(w - 456 * u, h - 110 * u), "r": 44 * u}
		if counting():
			# Na lona só as pernas importam: um analógico grande, sem mais nada para apertar.
			_spots = {"start": _spots.start, "select": _spots.select, "le": _spots.le}
		if _dueling():
			# Na disputa só existem os dois analógicos e o que se pode fazer com a chave.
			var stick: Dictionary = _spots.le
			var keep := {"start": _spots.start, "select": _spots.select, "le": stick, "ld": {"at": diamond, "r": stick.r}}
			if _e.direct_attacker == _player:
				var lift := Vector2(0, float(stick.r) + 74 * u)
				keep.l3 = {"at": stick.at - lift, "r": 54 * u}
				keep.r3 = {"at": diamond - lift, "r": 54 * u}
			_spots = keep
		# Um só cálculo tanto para desenho quanto para colisão do toque.
		var factor := float([0.85, 1.0, 1.05][AppSettings.pad_size])
		var offset := (AppSettings.pad_position - 1) * (23.0 if wide else 10.0) * u
		var fit := minf(1.0, w / (960.0 * u)) if wide else 1.0
		for key: String in _spots:
			if key in ["start", "select"]:
				continue
			var spot: Dictionary = _spots[key]
			var point: Vector2 = spot.at
			var anchor := Vector2(0.0 if key in ["le", "l1", "l2", "l3"] else w, h)
			point = anchor.lerp(point, fit)
			spot.r = float(spot.r) * factor * fit
			spot.at = Vector2(point.x, clampf(point.y + offset, float(spot.r), h - float(spot.r)))
	queue_redraw()


func _draw() -> void:
	if _player < 0 or size.x < 1.0:
		return
	var wide := size.x > size.y
	var u := (size.y / 720.0) if wide else size.x / 720.0
	if replaying:
		_draw_replay(u)
		return
	if tray_height() > 0.0:
		draw_rect(Rect2(0, size.y - tray_height(), size.x, tray_height()), INK)
	if counting() and int(_e.boxe.count.side) == _player:
		# Na lona a tela é só a contagem e o equilíbrio.
		pass
	elif not TvSkin.complete():
		_draw_strip()
	elif _broadcast():
		_draw_broadcast(u)
	else:
		_draw_seal(u, wide)
	if _e != null and AppSettings.pad_hints and not _e.direct_command.is_empty() and not _waiting and not _dueling():
		var top := _touching() or not wide
		var label := title_of(_e, _e.direct_command).to_upper()
		var at_cmd := Vector2(160 * u, 128 * u if top else size.y - 148 * u)
		var color := GOLD if not _e.direct_buffered().is_empty() else OPEN
		_text(Fonts.ui(860, 74), label, at_cmd, maxi(12, roundi(19 * u)), color, true)
	var tools := 1.0 if _touching() or not wide else clampf(_pointer_t / 0.3, 0.0, 1.0)
	for key: String in ["start", "select"] if tools > 0.0 else []:
		var spot: Dictionary = _spots[key]
		draw_circle(spot.at, spot.r, Color(INK, 0.55 * tools), true, -1.0, true)
		draw_arc(spot.at, spot.r, 0.0, TAU, 32, Color(STEEL, 0.55 * tools), 1.5, true)
		var white := Color(1, 1, 1, tools)
		if key == "start":
			for x: float in [-0.22, 0.22]:
				draw_line(spot.at + Vector2(x, -0.36) * spot.r, spot.at + Vector2(x, 0.36) * spot.r, white, spot.r * 0.17)
		else:
			_text(Fonts.ui(860, 74), "CAM" if AppSettings.only_3d() else ("2D" if _view3d else "3D"), spot.at, roundi(spot.r * (0.62 if AppSettings.only_3d() else 0.86)), white)
	if _touching():
		_draw_touch(u)
	elif not _guide.is_empty():
		_draw_hints(u, [[_guide, _links[_guide].action]])
	elif AppSettings.pad_hints and not _hints.is_empty() and _hint_left > 0.0 and not _waiting:
		_draw_hints(u, _hints)
	if not _notice.is_empty() and not _ring.visible:
		var y := size.y - tray_height() - (54 if tray_height() > 0.0 else 116) * u
		if _strip_low() and AppSettings.pad_hints and (_hint_left > 0.0 or not _guide.is_empty()):
			y -= 52 * u
		_text(Fonts.ui(880, 74), _notice.to_upper(), Vector2(size.x * 0.5, y), roundi(26 * u), _notice_color, true)


func _draw_replay(u: float) -> void:
	var font := Fonts.ui(860, 74)
	var text := I18n.t("Toque para pular") if _touching() else I18n.t("Pular")
	var n := roundi(22 * u)
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x
	var y := size.y - 44 * u
	var x := size.x - 34 * u - wide
	_text(font, text, Vector2(x + wide * 0.5, y), n, Color.WHITE, true)
	if uses_gamepad():
		PadIcons.paint(self, "sul", Vector2(x - 26 * u, y), 34 * u)
	elif not _touching():
		_text(font, KEY_NAMES.sul, Vector2(x - 24 * u, y), n, GOLD, true)


## Com o teclado ou o controle, a faixa estreita deixa livre o canto dos
## comandos. No toque e nas telas estreitas, mantém o relógio junto do polegar.
func _broadcast() -> bool:
	return not _touching() and size.x >= 1.32 * size.y and AppSettings.desktop_build


## O placar está no pé da tela e os avisos sobem para não cair em cima dele.
func _strip_low() -> bool:
	return _broadcast() if TvSkin.complete() else not _touching() and size.x > size.y


## O mesmo placar de quem assiste, com o fôlego de cada um. No toque ele fica no alto: o pé da tela é dos dedos.
func _draw_strip() -> void:
	if not AppSettings.theater_score or _e == null or _e.finished:
		return
	var burst := [1.0, 1.0]
	for i in 2:
		burst[i] = 1.0 - clampf(float(_e.s[i].effort), 0.0, 1.0)
	var d := {"a": _names[0], "b": _names[1], "title": belt_fight}
	if is_instance_valid(tv):
		d.merge(Essential.frame(tv), true)
	d.merge({"r": _round, "clock": _clock, "gas": _gas, "burst": burst, "mine": _player, "accent": Essential.corner(_player)}, true)
	if not _strip_low():
		# No toque a linha de baixo só diz o round, na volta dele: o resto do alto é da luta.
		d.erase("line")
	# Um placar de pacote que mora no alto fica no meio: os cantos de cima são da câmera e da pausa.
	Essential.score(self, size.x, size.y, d, 1.0, not _strip_low() or TvSkin.now().high_up)


func _draw_broadcast(u: float) -> void:
	var center := Vector2(size.x * .5, size.y - 37.0 * u)
	var font := Fonts.condensed(700)
	var panel := Rect2(center - Vector2(268, 25) * u, Vector2(536, 50) * u)
	draw_rect(panel, Color("#090B0FF2"))
	for i in 2:
		var tint := RED if i == 0 else BLUE
		var dir := -1.0 if i == 0 else 1.0
		var middle := center + Vector2(161 * dir, -5) * u
		var edge := center.x + dir * 264.0 * u
		draw_rect(Rect2(edge - 4 * u, panel.position.y, 8 * u, panel.size.y), tint)
		var px := roundi(22 * u)
		while px > 10 and font.get_string_size(_names[i], 0, -1, px).x > 172 * u:
			px -= 1
		_text(font, _names[i], middle, px, Color.WHITE if _player == i else Color("#C4CAD5"))
		# As duas reservas esvaziam em direção ao relógio. O tom dourado
		# avisa quando um novo ataque já compromete o fôlego do atleta.
		var gas := clampf(_gas[i], 0.0, 1.0)
		var burst := 1.0 - clampf(float(_e.s[i].effort), 0.0, 1.0) if _e != null else 1.0
		for k in 2:
			var value := gas if k == 0 else burst
			var r := Rect2(middle.x - 94*u, center.y + (11 + 7*k)*u, 188*u, (5 if k == 0 else 2)*u)
			draw_rect(r, Color("#353A42"))
			if i == 0:
				r.position.x += r.size.x * (1.0 - value)
			r.size.x *= value
			draw_rect(r, GOLD if value < .30 else (tint if k == 0 else OPEN))
	draw_rect(Rect2(center - Vector2(54, 25)*u, Vector2(108, 50)*u), Color("#E5E7EB"))
	_text(font, _clock, center + Vector2(0, -7)*u, roundi(25*u), INK)
	_text(Fonts.condensed(650, 1), I18n.t("ROUND %d") % _round, center + Vector2(0, 14)*u, roundi(12*u), INK)


## Selo do relógio, no canto, como numa transmissão: octógono, tempo e round. Ao lado, o fôlego.
func _draw_seal(u: float, wide: bool) -> void:
	var r := 46.0 * u
	var at := Vector2(24 * u + r, 20 * u + r) if _touching() or not wide else Vector2(34 * u + r, size.y - 34 * u - r)
	var shell := PackedVector2Array()
	var inner := PackedVector2Array()
	for k in 9:
		var v := Vector2.from_angle(TAU * (k + 0.5) / 8.0)
		shell.append(at + v * r)
		inner.append(at + v * r * 0.88)
	var x := at.x + r + 12 * u
	var long := 208.0 * u
	var font := Fonts.ui(860, 74)
	# Uma placa só, escura, por trás dos nomes e das barras: lê-se igual sobre a lona clara e a torcida.
	var plate := PackedVector2Array([Vector2(at.x + r * 0.70, at.y - 44 * u), Vector2(x + long + 22 * u, at.y - 44 * u),
		Vector2(x + long + 10 * u, at.y + 44 * u), Vector2(at.x + r * 0.70, at.y + 44 * u)])
	draw_colored_polygon(plate, Color(INK, 0.66))
	draw_colored_polygon(shell.slice(0, 8), Color(INK, 0.86))
	draw_polyline(shell, RED if _player == 0 else BLUE, 3.0 * u, true)
	draw_polyline(inner, Color(STEEL, 0.5), 1.2 * u, true)
	_text(Fonts.condensed(700), _clock, at + Vector2(0, -r * 0.14), roundi(r * 0.62), Color.WHITE)
	_text(Fonts.ui(860, 74), I18n.t("ROUND %d") % _round, at + Vector2(0, r * 0.42), maxi(11, roundi(r * 0.29)), GOLD)
	for i in 2:
		var y := at.y - 23 * u + i * 41 * u
		var color := RED if i == 0 else BLUE
		var n := roundi(20 * u)
		var name: String = _names[i]
		while font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x > long and n > 10:
			n -= 1
		draw_string_outline(font, Vector2(x, y), name, HORIZONTAL_ALIGNMENT_LEFT, -1, n, roundi(5 * u), Color(INK, 0.8))
		draw_string(font, Vector2(x, y), name, HORIZONTAL_ALIGNMENT_LEFT, -1, n, Color.WHITE)
		var bar := Rect2(x, y + 5 * u, long, 9 * u)
		draw_rect(bar.grow(1.5 * u), Color(INK, 0.80))
		bar.size.x *= clampf(_gas[i], 0.0, 1.0)
		draw_rect(bar, GOLD if _gas[i] < 0.3 else color)
		# Filete de explosão para distinguir o descanso curto da reserva do round.
		if _e != null:
			var burst := 1.0 - clampf(float(_e.s[i].effort), 0.0, 1.0)
			var strip := Rect2(x, y + 16 * u, long, maxf(2.0, 4.0 * u))
			draw_rect(strip, Color(INK, 0.76))
			strip.size.x *= burst
			draw_rect(strip, GOLD if burst < 0.32 else Color(OPEN, 0.90))


func _draw_touch(u: float) -> void:
	var dim := 0.45 if _waiting else 1.0
	var solid := 0.90 if tray_height() > 0.0 else 0.50
	for key: String in _spots:
		if key in ["start", "select"]:
			continue
		var spot: Dictionary = _spots[key]
		var at: Vector2 = spot.at
		var r: float = spot.r
		var hot := _down.has(key) or _flash.has(key)
		var mark := key
		if key == "ld":
			mark = "ld_cima" if _links.has("ld_cima") else "ld_baixo"
		if _links.has(mark):
			var link: Dictionary = _links[mark]
			var start := PI * 0.5 if key == "ld" else -PI * 0.5
			draw_arc(at, r + 4*u, start, start + TAU * link.left, 44, OPEN if link.reply else GOLD, 3.5*u, true)
		if key in ["le", "ld"]:
			var i := 0 if key == "le" else 1
			draw_circle(at, r, Color(Color("#1d232d"), solid * dim), true, -1.0, true)
			draw_arc(at, r, 0.0, TAU, 48, Color(STEEL, 0.60 * dim), 2.0 * u, true)
			var v: Vector2 = _sticks[i]
			draw_circle(at + v * r * 0.52, r * 0.46, Color(Color.WHITE if v != Vector2.ZERO else Color("#5a6373"), 0.92 * dim), true, -1.0, true)
			if key == "ld" and v == Vector2.ZERO:
				_text(Fonts.ui(860, 74), String(_captions.get("ld", "")).to_upper(), at, roundi(17 * u), Color(Color.WHITE, dim), true)
			continue
		var caption := String(_captions.get(key, ""))
		if key in ["l3", "r3"] and caption.is_empty():
			continue
		var tint := RED if _player == 0 else BLUE
		var gold: bool = key == "r3" and _e != null and _e.pos == "chao" and _e.direct_grip() >= 1.0 or key == "r3" and _dueling() and _e.direct_duel.can_switch()
		draw_circle(at, r, Color(tint.darkened(0.15) if hot else Color("#1d232d"), (0.95 if hot else solid) * dim), true, -1.0, true)
		draw_arc(at, r, 0.0, TAU, 40, Color(GOLD if gold else STEEL, (1.0 if gold else 0.65) * dim), (4.0 if gold else 2.0) * u, true)
		_wrapped(caption.to_upper(), at, r, u, Color(Color.WHITE, dim))


func _wrapped(text: String, at: Vector2, r: float, u: float, color: Color) -> void:
	var font := Fonts.ui(860, 74)
	var lines: Array[String] = [text]
	if text.length() > 8 and " " in text:
		var cut := -1
		for i in text.length():
			if text[i] == " " and (cut < 0 or absi(i - text.length() / 2) < absi(cut - text.length() / 2)):
				cut = i
		lines = [text.left(cut), text.substr(cut + 1)]
	var n := roundi(21 * u)
	for line in lines:
		while font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x > r * 1.80 and n > 11:
			n -= 1
	for k in lines.size():
		_text(font, lines[k], at + Vector2(0, (k - (lines.size() - 1) * 0.5) * n * 1.02), n, color)


func _draw_hints(u: float, hints: Array) -> void:
	var font := Fonts.ui(820, 74)
	var n := roundi(21 * u)
	var h := 32.0 * u
	var total := 0.0
	var parts: Array = []
	for hint: Array in hints:
		var text := title_of(_e, hint[1])
		var keys: PackedStringArray = String(hint[0]).split(",")
		var mark := " + ".join(Array(keys).map(func(k: String) -> String: return KEY_NAMES.get(k, "")))
		var icon: float = PadIcons.width(keys[0], h) + (0.0 if keys.size() < 2 else PadIcons.width(keys[1], h) + 6 * u) if uses_gamepad() else font.get_string_size(mark, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x + 16 * u
		var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x
		parts.append([keys, text, mark, icon, wide])
		total += icon + wide + 34 * u
	var x := maxf(14 * u, (size.x - total) * 0.5 + 14 * u)
	var y := size.y - (104 if _strip_low() else 50) * u
	var fade := clampf(_hint_left / 0.6, 0.0, 1.0) if _guide.is_empty() else 1.0
	var strip := Rect2(x - 14 * u, y - h * 0.8, total, h * 1.6)
	draw_rect(strip, Color(INK, (0.62 if _guide.is_empty() else 0.88) * fade))
	if not _guide.is_empty():
		var link: Dictionary = _links[_guide]
		draw_rect(Rect2(strip.position.x, strip.end.y - 4*u, total * link.left, 4*u), OPEN if link.reply else GOLD)
	for part: Array in parts:
		if uses_gamepad():
			var at := x
			for key: String in part[0]:
				var w := PadIcons.width(key, h)
				PadIcons.paint(self, key, Vector2(at + w * 0.5, y), h, -1, fade)
				at += w + 6 * u
		else:
			draw_rect(Rect2(x, y - h * 0.45, part[3], h * 0.9), Color(STEEL, 0.85 * fade), false, 1.5 * u)
			_text(font, part[2], Vector2(x + part[3] * 0.5, y), n, Color(Color.WHITE, fade))
		x += part[3] + 8 * u
		_text(font, part[1], Vector2(x + part[4] * 0.5, y), n, Color(Color.WHITE, fade))
		x += part[4] + 26 * u


func _text(font: Font, text: String, at: Vector2, n: int, color: Color, outline := false) -> void:
	n = maxi(9, n)
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x
	var spot := at + Vector2(-wide * 0.5, (font.get_ascent(n) - font.get_descent(n)) * 0.5)
	if outline:
		draw_string_outline(font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, n, maxi(4, n / 5), Color(INK, 0.85 * color.a))
	draw_string(font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, n, color)
