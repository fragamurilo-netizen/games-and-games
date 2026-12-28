class_name Ctl
extends RefCounted
## Controles do jogo: teclado, mouse e controle no mesmo conjunto de botões.
## Direções e botões a, b, x, y, l, r, que o jogador pode trocar. O robô dos testes escreve em bot_dir e bot_btn.

const KEYS := {
	"a": [KEY_SPACE, KEY_J], "b": [KEY_SHIFT, KEY_K], "x": [KEY_E, KEY_L], "y": [KEY_Q, KEY_I],
	"l": [KEY_Z, KEY_U], "r": [KEY_C, KEY_O], "start": [KEY_ESCAPE, KEY_P],
}
const PADS := {
	"a": JOY_BUTTON_A, "b": JOY_BUTTON_B, "x": JOY_BUTTON_X, "y": JOY_BUTTON_Y, "l": JOY_BUTTON_LEFT_SHOULDER,
	"r": JOY_BUTTON_RIGHT_SHOULDER, "start": JOY_BUTTON_START,
}
## Gatilhos entram na lista de botões como 100 (esquerdo) e 101 (direito).
const LT := 100
const RT := 101
const ACTIONS := ["a", "b", "x", "y", "l", "r", "start"]
## Nome dos botões em cada marca de controle: xbox, ps, nintendo.
const PAD_NAMES := {
	JOY_BUTTON_A: ["A", "cruz", "B"], JOY_BUTTON_B: ["B", "bola", "A"], JOY_BUTTON_X: ["X", "quadrado", "Y"], JOY_BUTTON_Y: ["Y", "triangulo", "X"],
	JOY_BUTTON_LEFT_SHOULDER: ["LB", "L1", "L"], JOY_BUTTON_RIGHT_SHOULDER: ["RB", "R1", "R"], LT: ["LT", "L2", "ZL"], RT: ["RT", "R2", "ZR"],
	JOY_BUTTON_START: ["Menu", "Options", "+"], JOY_BUTTON_BACK: ["View", "Create", "-"], JOY_BUTTON_LEFT_STICK: ["LS", "L3", "LS"], JOY_BUTTON_RIGHT_STICK: ["RS", "R3", "RS"],
	JOY_BUTTON_DPAD_UP: ["▲", "▲", "▲"], JOY_BUTTON_DPAD_DOWN: ["▼", "▼", "▼"], JOY_BUTTON_DPAD_LEFT: ["◀", "◀", "◀"], JOY_BUTTON_DPAD_RIGHT: ["▶", "▶", "▶"],
	JOY_BUTTON_PADDLE1: ["P1", "P1", "P1"], JOY_BUTTON_PADDLE2: ["P2", "P2", "P2"], JOY_BUTTON_PADDLE3: ["P3", "P3", "P3"], JOY_BUTTON_PADDLE4: ["P4", "P4", "P4"], JOY_BUTTON_TOUCHPAD: ["Touch", "Touch", "Touch"],
}
const PAD_COLS := {
	JOY_BUTTON_A: ["#5fc24a", "#7fa8ff", "#f4f6ff"], JOY_BUTTON_B: ["#ef5a4c", "#ff6a70", "#f4f6ff"], JOY_BUTTON_X: ["#4aa0f0", "#f08ad0", "#f4f6ff"], JOY_BUTTON_Y: ["#f6c83a", "#4fd8b0", "#f4f6ff"],
}

## Comandos de apoio, fora da lista de troca: "m" muda o jeito da jogada (RB nos jogos de bola), "g" protege a bola ou cerca (LT).
const EXTRA_KEYS := {"m": [KEY_CTRL, KEY_X], "g": [KEY_F, KEY_ALT]}
const EXTRA_PADS := {"m": JOY_BUTTON_RIGHT_SHOULDER, "g": LT}

## Perfis de fábrica. Qualquer mapeamento salvo pelo jogador tem prioridade. Nos jogos de bola os botões são os que quem joga
## futebol e basquete no console já conhece, e mudam com a posse: o perfil "_def" vale sem a bola.
## Futebol com a bola: A passe, Y em profundidade, X por cima, B chute, RT arranca, RB muda o jeito, LB finta, LT protege.
## Sem ela: A cerca, B bote, X carrinho, Y goleiro, LB troca, RB chama ajuda.
## Basquete com a bola: A passe, X arremesso, Y por cima, B picado, LB jogada. Sem ela: A troca, X rouba, Y toco.
const SPORT_PAD := {
	"futebol": {"a": JOY_BUTTON_A, "b": JOY_BUTTON_LEFT_SHOULDER, "x": JOY_BUTTON_B, "y": JOY_BUTTON_X, "l": JOY_BUTTON_Y, "r": RT},
	"futebol_def": {"a": JOY_BUTTON_B, "b": JOY_BUTTON_LEFT_SHOULDER, "x": JOY_BUTTON_X, "y": JOY_BUTTON_A, "l": JOY_BUTTON_Y, "r": RT},
	"basquete": {"a": JOY_BUTTON_A, "b": JOY_BUTTON_B, "x": JOY_BUTTON_X, "y": JOY_BUTTON_Y, "l": JOY_BUTTON_LEFT_SHOULDER, "r": RT},
	"basquete_def": {"a": JOY_BUTTON_X, "b": JOY_BUTTON_A, "x": JOY_BUTTON_Y, "y": JOY_BUTTON_B, "l": JOY_BUTTON_LEFT_SHOULDER, "r": RT},
	"boxe": {"a": JOY_BUTTON_X, "b": JOY_BUTTON_Y, "x": JOY_BUTTON_A, "y": JOY_BUTTON_B},
	"tkd": {"a": JOY_BUTTON_A, "b": JOY_BUTTON_B, "x": JOY_BUTTON_Y, "y": JOY_BUTTON_X},
}
static var layout := ""
static var flick := Vector2.ZERO
static var pes := Vector2.ZERO     # alavanca direita inteira (y para cima), ou o teclado numérico; o skate lê os pés nela
static var bot_pes := Vector2.ZERO
static var _centered := true
static var dir := Vector2.ZERO     # x para a direita, y para cima
static var _recent_dir := Vector2.ZERO
static var _dir_age := 1.0
static var input_epoch := 0
static var aim := Vector2.ZERO     # movimento de mira deste passo (mouse ou alavanca)
static var pad := false            # último aparelho usado foi o controle
static var bot_on := false
static var bot_dir := Vector2.ZERO
static var bot_btn := {}
static var bot_aim := Vector2.ZERO
static var bot_pad := false        # testes: o robô joga mandando eventos de um controle, e o jogo lê como leria os de uma pessoa
static var bot_gain := 9.0         # escala que a prova em teste dá à alavanca de mira
static var mouse_sens := 1.0
## Cada eixo mede intervenção acima ou abaixo da calibragem competitiva.
## Os perfis são processados ao mudar as opções, fora do passo de física.
const GUIDES := ["Acessível", "Competitivo", "Simulação"]
const LEVELS := ["Do perfil", "Mínimo", "Baixo", "Padrão", "Alto", "Máximo"]
const AXES := ["aux_pos", "aux_dir", "aux_exec", "aux_tempo", "aux_eq"]
enum Aid { POSITION, DIRECTION, ACTION, TIMING, BALANCE }
static var _guidance := PackedFloat32Array([0.0,0.0,0.0,0.0,0.0])


static func configure_aids(options: Dictionary) -> void:
	var preset := clampi(int(options.get("ajuda",1)),0,2)
	options["ajuda"] = preset
	for i in AXES.size():
		var key: String = AXES[i]
		var choice := clampi(int(options.get(key,0)),0,LEVELS.size()-1)
		options[key] = choice
		_guidance[i] = float(1-preset) if choice == 0 else (choice-3)*0.5


static func aid(axis: Aid) -> float:
	return 0.0 if bot_on else _guidance[axis]


static func flick_threshold() -> float:
	return 0.68 - 0.16 * aid(Aid.ACTION)


## Só para decidir um comando pontual (lado do golpe ou alvo da bola).
## O deslocamento, a guarda e o menu continuam com o eixo instantâneo.
static func intent_direction() -> Vector2:
	if bot_on or dir.length_squared() > 0.04 or _dir_age > 0.073 + 0.037 * aid(Aid.DIRECTION):
		return dir
	return _recent_dir


static func _reset_intent() -> void:
	input_epoch += 1
	_dir_age = 1.0
	_recent_dir = Vector2.ZERO


## Um só toque, com horário no relógio da prova e a direção que o acompanhou.
## Menus, pausas e mudanças de controle invalidam comandos já recebidos.
class Command:
	var key := ""
	var direction := Vector2.ZERO
	var started := 0.0
	var epoch := -1

	func put(action: String, axis: Vector2, now: float) -> void:
		key = action
		direction = axis
		started = now
		epoch = Ctl.input_epoch

	func active(now: float) -> bool:
		var limit := 0.0 if Ctl.bot_on else 0.115 + 0.055 * Ctl.aid(Ctl.Aid.ACTION)
		if epoch != Ctl.input_epoch or now < started or now - started > limit:
			key = ""
		return not key.is_empty()


## Peso da direção intencional e do corredor livre, sem alterar a velocidade da bola.
static func pass_score(angle: float, distance_k: float, gap: float, controlled: bool) -> float:
	var guide := aid(Aid.DIRECTION) if controlled else 0.0
	return -angle * (3.2 - 0.85 * guide) - distance_k * 1.2 + minf(gap,2.5) * (0.25 + 0.20 * guide)


static var stick_sens := 1.0
const CURVES := ["Linear", "Progressiva", "Rápida"]
static var curve := 1
static var dead := 0.18            # zona morta das alavancas
static var invert := false         # mira vertical invertida
static var vibra := 0.8            # força da vibração (0 desliga)
static var icons := 0              # 0 automático, 1 Xbox, 2 PlayStation, 3 Nintendo
static var dev := 0                # último controle usado
static var keys := {}              # teclas em uso
static var pads := {}              # botões em uso
static var bind := {}              # troca de botão em andamento: {act, pad}
static var bound := ""             # ação que acabou de ser trocada
static var toggle := false         # arrancar liga e desliga em vez de segurar
static var auto_run := false       # corre sozinho quando a direção está no máximo
static var _tog := {"r": false, "l": false}
# Um toque completo pode caber entre dois quadros. Guardamos só até a próxima leitura.
static var _key_down := {}
static var _button_down := {}
static var _mouse_down := false
static var _triggers := {}
static var _retaps := {}
static var _mudo := {}             # ação cujo botão mudou com a posse e continua apertado: só vale depois de solto
static var _pad_t := -9.0          # quando o controle foi usado pela última vez (s)
static var _mouse_t := -9.0        # último movimento do mouse
static var _mouse_d := 0.0         # quanto ele andou sem parar
static var _hold := false          # espera soltar tudo antes de ler de novo
static var _now := {}
static var _prev := {}
static var _mouse := Vector2.ZERO
static var _click := false
static var _axis := {"left": false, "right": false, "up": false, "down": false}
static var _sent := {}
static var _bind_t := 0.0


## Quem joga é uma pessoa, ou o robô pelo controle: a mira tem a escala da alavanca.
static func human() -> bool:
	return not bot_on or bot_pad


## Depois de fechar a pausa: o que já estava apertado só vale quando for solto.
static func release() -> void:
	clear()
	_hold = true


static func defaults() -> void:
	keys = KEYS.duplicate(true)
	pads = PADS.duplicate(true)


## Botões guardados pelo jogador (Save): {"teclas": {a: n}, "botoes": {a: n}}.
static func load_map(m: Dictionary) -> void:
	defaults()
	for k: String in m.get("teclas", {}):
		if keys.has(k):
			keys[k] = [int(m["teclas"][k])]
	for k: String in m.get("botoes", {}):
		if pads.has(k):
			pads[k] = int(m["botoes"][k])


static func save_map() -> Dictionary:
	var out := {"teclas": {}, "botoes": {}}
	for k: String in ACTIONS:
		if keys[k] != KEYS[k]:
			out["teclas"][k] = keys[k][0]
		if pads[k] != PADS[k]:
			out["botoes"][k] = pads[k]
	return out


## Marca do controle em uso: 0 Xbox, 1 PlayStation, 2 Nintendo.
static func brand() -> int:
	if icons > 0:
		return icons - 1
	var n := Input.get_joy_name(dev).to_lower()
	for w: String in ["ps3", "ps4", "ps5", "dualshock", "dualsense", "sony", "playstation"]:
		if w in n:
			return 1
	for w: String in ["nintendo", "switch", "joy-con", "joycon"]:
		if w in n:
			return 2
	return 0


static func pad_name() -> String:
	return Input.get_joy_name(dev) if dev in Input.get_connected_joypads() else ""


static func _agora() -> float:
	return Time.get_ticks_msec() * 0.001


## Controle ligado ao abrir o jogo ou no meio dele: tudo passa a mostrar e a ler os botões dele na mesma hora.
static func ligou(d: int) -> void:
	if not Input.is_joy_known(d):
		_mapa_generico(d)
	dev = d
	pad = true
	_pad_t = _agora()


## Mapas da comunidade para controles que o motor ainda não conhece (data/controles.txt).
static func carrega_mapas() -> void:
	var f := FileAccess.open("res://data/controles.txt", FileAccess.READ)
	if f == null:
		return
	var so := "platform:Windows" if OS.get_name() == "Windows" else "platform:Linux"
	while not f.eof_reached():
		var l := f.get_line()
		if not l.begins_with("#") and l.contains(so):
			Input.add_joy_mapping(l, false)


## Controle sem mapa nenhum: assume a ordem do XInput, que a maioria dos genéricos segue. O resto se ajusta em Controles.
static func _mapa_generico(d: int) -> void:
	var id := Input.get_joy_guid(d)
	if id == "" or id.begins_with("__"):
		return
	var so := "Windows" if OS.get_name() == "Windows" else "Linux"
	Input.add_joy_mapping(id + ",Controle,a:b0,b:b1,x:b2,y:b3,leftshoulder:b4,rightshoulder:b5,back:b6,start:b7,leftstick:b8,rightstick:b9,"
		+ "leftx:a0,lefty:a1,rightx:a2,righty:a3,lefttrigger:a4,righttrigger:a5,dpup:h0.1,dpright:h0.2,dpdown:h0.4,dpleft:h0.8,platform:%s," % so, true)


## O teclado e o mouse só tomam o lugar do controle quando alguém os usa de propósito. Esbarrão na mesa, o cursor que o
## sistema reposiciona e as teclas que o Steam e o DS4Windows mandam junto com cada botão não contam.
static func _sai_do_controle(e: InputEvent) -> bool:
	if not pad or not dev in Input.get_connected_joypads():
		return true
	var a := _agora()
	if e is InputEventMouseMotion:
		if a - _mouse_t > 0.25:
			_mouse_d = 0.0
		_mouse_t = a
		_mouse_d += (e as InputEventMouseMotion).relative.length()
		return _mouse_d > 260.0 and a - _pad_t > 1.2
	return a - _pad_t > 0.35


## Vibração: motor fino, motor forte, duração.
static func rumble(weak: float, strong: float, sec: float) -> void:
	if pad and not bot_on and vibra > 0.0:
		Input.start_joy_vibration(dev, clampf(weak * vibra, 0, 1), clampf(strong * vibra, 0, 1), sec)


## Eventos crus: mouse, aparelho em uso e troca de botões. Chamado pelo jogo.
static func feed(e: InputEvent) -> void:
	if not bind.is_empty():
		_feed_bind(e)
		return
	if e is InputEventMouseMotion:
		_mouse += (e as InputEventMouseMotion).relative
		if (e as InputEventMouseMotion).relative.length() > 1.0 and _sai_do_controle(e):
			pad = false
	elif e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_click = e.is_pressed()
		_mouse_down = _mouse_down or _click
		if _sai_do_controle(e):
			pad = false
	elif e is InputEventKey:
		if e.is_pressed() and not e.is_echo():
			_key_down[(e as InputEventKey).physical_keycode] = true
			if _sai_do_controle(e):
				pad = false
	elif e is InputEventJoypadButton or e is InputEventJoypadMotion:
		if e is InputEventJoypadMotion:
			var axis := e as InputEventJoypadMotion
			if axis.axis == JOY_AXIS_TRIGGER_LEFT or axis.axis == JOY_AXIS_TRIGGER_RIGHT:
				if axis.axis_value <= 0.45:
					return
			elif absf(axis.axis_value) <= 0.5:
				return
		elif not e.is_pressed():
			return
		# alavanca gasta de um segundo aparelho não rouba o comando de quem está jogando
		if dev != e.device and e is InputEventJoypadMotion and pad and _agora() - _pad_t < 1.5 and dev in Input.get_connected_joypads():
			return
		_pad_t = _agora()
		if dev != e.device:
			_button_down.clear()
			_triggers.clear()
		pad = true
		dev = e.device
		if e is InputEventJoypadButton:
			_button_down[int((e as InputEventJoypadButton).button_index)] = true
		elif (e as InputEventJoypadMotion).axis >= JOY_AXIS_TRIGGER_LEFT:
			_button_down[LT if (e as InputEventJoypadMotion).axis == JOY_AXIS_TRIGGER_LEFT else RT] = true


## Próxima tecla ou botão apertado passa a valer para a ação; se já era de outra, as duas trocam.
static func _feed_bind(e: InputEvent) -> void:
	var act: String = bind["act"]
	if not bind["pad"] and e is InputEventJoypadButton and e.is_pressed():
		# quem abriu a troca de tecla com o controle também sai dela com o controle
		bind = {}
		_hold = true
		return
	if e is InputEventKey and e.is_pressed() and not e.is_echo():
		var c := (e as InputEventKey).physical_keycode
		if bind["pad"] or c == KEY_ESCAPE:
			if c == KEY_ESCAPE:
				bind = {}
				_hold = true
			return
		for k: String in ACTIONS:
			if k != act and c in keys[k]:
				keys[k] = [keys[act][0]]
		keys[act] = [c]
	elif bind["pad"] and (e is InputEventJoypadButton and e.is_pressed() or e is InputEventJoypadMotion and (e as InputEventJoypadMotion).axis_value > 0.6 and (e as InputEventJoypadMotion).axis >= JOY_AXIS_TRIGGER_LEFT):
		var c := int((e as InputEventJoypadButton).button_index) if e is InputEventJoypadButton else (LT if (e as InputEventJoypadMotion).axis == JOY_AXIS_TRIGGER_LEFT else RT)
		if c >= JOY_BUTTON_DPAD_UP and c <= JOY_BUTTON_DPAD_RIGHT or c == JOY_BUTTON_GUIDE:
			return
		dev = e.device
		for k: String in ACTIONS:
			if k != act and pads[k] == c:
				pads[k] = pads[act]
		pads[act] = c
	else:
		return
	bound = act
	bind = {}
	_hold = true


static func _pad_on(b: int) -> bool:
	if b == LT or b == RT:
		# Dois limiares impedem que a vibração do gatilho solte e aperte o botão.
		var v := Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_LEFT if b == LT else JOY_AXIS_TRIGGER_RIGHT)
		_triggers[b] = v > (0.30 if _triggers.get(b, false) else 0.45)
		return _triggers[b] or _button_down.has(b)
	return _button_down.has(b) or Input.is_joy_button_pressed(dev, b as JoyButton)


## Alavanca com zona morta redonda e resposta suave.
static func _stick(ax: JoyAxis, ay: JoyAxis, linear: bool = false) -> Vector2:
	var v := Vector2(Input.get_joy_axis(dev, ax), Input.get_joy_axis(dev, ay))
	return stick_vector(v, 0 if linear else curve, dead)


## A curva altera a força sem desviar o ângulo nas diagonais. A borda
## de saturação dá curso completo mesmo com um controle gasto.
static func stick_vector(v: Vector2, response: int, zone: float) -> Vector2:
	var inner := clampf(zone, 0.0, 0.70)
	var length := v.length()
	if length <= inner:
		return Vector2.ZERO
	var power := minf(1.0, (length - inner) / (0.95 - inner))
	return v / length * power * (1.0 + _bend(response) * (power - 1.0))


static func _bend(response: int) -> float:
	return 0.42 if response == 1 else (-0.48 if response == 2 else 0.0)


## Inversa para o controle simulado pelos testes. Evita cancelar casas
## decimais perto do centro e também vale para a resposta linear.
static func _raw(power: float) -> float:
	var k := _bend(curve)
	var a := 1.0 - k
	var travel := 2.0 * power / (a + sqrt(a * a + 4.0 * k * power))
	return lerpf(dead, 0.95, travel)


static func button(k: String) -> int:
	return _botao(k, layout)


static func _botao(k: String, perfil: String) -> int:
	if EXTRA_PADS.has(k):
		# com os botões trocados pelo jogador, quem muda o jeito da jogada é o de arrancar
		return int(EXTRA_PADS[k]) if pads == PADS or k != "m" else int(pads["r"])
	if not bot_on and SPORT_PAD.has(perfil) and pads == PADS:
		return int(SPORT_PAD[perfil].get(k, pads[k]))
	return int(pads[k])


## Segura o botão que muda o jeito da jogada. Com os botões trocados pelo jogador, o de arrancar faz esse papel.
static func jeito() -> bool:
	return held("m") or pad and not perfil() and not bot_on and held("r")


static func perfil_de(tipo: String) -> String:
	return "basquete" if tipo == "3x3" else tipo


## O perfil da prova está valendo? Então ombro e gatilho são comandos diferentes.
static func perfil() -> bool:
	return pad and not bot_on and SPORT_PAD.has(layout) and pads == PADS and SPORT_PAD[layout].has("r")


## Troca o perfil quando a posse muda. O botão que já estava apertado e mudou de sentido espera ser solto: o chute que
## perdeu a bola no meio não vira bote.
static func set_layout(novo: String) -> void:
	if novo == layout:
		return
	_reset_intent()
	var antes := {}
	for k: String in ACTIONS:
		antes[k] = button(k)
	layout = novo
	if not pad or bot_on:
		return
	for k: String in ACTIONS:
		if button(k) != antes[k]:
			_mudo[k] = true


## Um gesto por saída do centro. A histerese filtra o retorno da mola da alavanca.
static func gesture(v: Vector2) -> void:
	flick = Vector2.ZERO
	if v.length() < 0.35:
		_centered = true
	elif v.length() >= flick_threshold() and _centered:
		_centered = false
		if not _hold:
			flick = Vector2(v.x, -v.y).normalized()


static func poll(dt := 1.0 / 60.0, menu := false) -> void:
	if keys.is_empty():
		defaults()
	_prev = _now
	_now = {}
	_retaps.clear()
	flick = Vector2.ZERO
	pes = bot_pes if bot_on else _numerico()
	if bot_on and bot_pad:
		_as_pad(dt)
	if bot_on and not bot_pad:
		dir = bot_dir.limit_length(1.0)
		aim = bot_aim
		for k: String in bot_btn:
			_now[k] = bool(bot_btn[k])
	else:
		var d := Vector2.ZERO
		d.x = float(_key([KEY_RIGHT, KEY_D])) - float(_key([KEY_LEFT, KEY_A]))
		d.y = float(_key([KEY_UP, KEY_W])) - float(_key([KEY_DOWN, KEY_S]))
		if d == Vector2.ZERO:
			d.x = float(_pad_on(JOY_BUTTON_DPAD_RIGHT)) - float(_pad_on(JOY_BUTTON_DPAD_LEFT))
			d.y = float(_pad_on(JOY_BUTTON_DPAD_UP)) - float(_pad_on(JOY_BUTTON_DPAD_DOWN))
			if d == Vector2.ZERO:
				# Menus têm o mesmo limiar nas três curvas. A zona morta
				# ainda protege a navegação de alavancas gastas.
				var ls := _stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, menu)
				d = Vector2(ls.x, -ls.y)
		dir = d.limit_length(1.0)
		for k: String in ACTIONS:
			_now[k] = _key(keys[k]) or _pad_on(button(k))
		if perfil():
			for k: String in EXTRA_PADS:
				_now[k] = _key(EXTRA_KEYS[k]) or _pad_on(EXTRA_PADS[k])
		else:
			for k: String in EXTRA_KEYS:
				_now[k] = _key(EXTRA_KEYS[k])
			# os gatilhos repetem os botões de ombro enquanto estiverem livres
			if not LT in pads.values():
				_now["l"] = _now["l"] or _pad_on(LT)
			if not RT in pads.values():
				_now["r"] = _now["r"] or _pad_on(RT)
		for k: String in _mudo.keys():
			if _now.get(k, false):
				_now[k] = false
			else:
				_mudo.erase(k)
		_now["guide"] = _key([KEY_TAB]) or _pad_on(JOY_BUTTON_BACK)
		_now["retry"] = _key([KEY_R]) or _pad_on(JOY_BUTTON_X)
		_now["expression"] = _key([KEY_N]) or _pad_on(JOY_BUTTON_LEFT_STICK)
		_now["cam"] = _key([KEY_V]) or _pad_on(JOY_BUTTON_RIGHT_STICK)
		_now["ok"] = _key([KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]) or _pad_on(JOY_BUTTON_A)
		_now["back"] = _key([KEY_ESCAPE, KEY_BACKSPACE]) or _pad_on(JOY_BUTTON_B)
		if _click or _mouse_down:
			_now["a"] = true
		var rs := _stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
		gesture(rs)
		if not bot_on and pes == Vector2.ZERO:
			var cru := _stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y, true)
			pes = Vector2(cru.x, -cru.y)
		rs = rs * (0.35 + 0.65 * rs.length()) * stick_sens
		var st := (rs + Vector2(dir.x, -dir.y) * (stick_sens if pad else 1.0)) * dt * 0.9
		aim = _mouse * 0.0022 * mouse_sens + (Vector2(st.x, -st.y) if invert and pad else st)
		_mouse = Vector2.ZERO
		# Dois toques em quadros vizinhos não têm quadro solto no meio.
		# Gatilhos e alavancas continuam usando os limiares analógicos.
		if not _key_down.is_empty() or not _button_down.is_empty() or _mouse_down:
			for k: String in ACTIONS:
				if _prev.get(k, false) and not _mudo.has(k):
					_retaps[k] = _tapped(keys[k], button(k)) or (k == "a" and _mouse_down)
			_retaps["left"] = _tapped([KEY_LEFT, KEY_A], JOY_BUTTON_DPAD_LEFT)
			_retaps["right"] = _tapped([KEY_RIGHT, KEY_D], JOY_BUTTON_DPAD_RIGHT)
			_retaps["up"] = _tapped([KEY_UP, KEY_W], JOY_BUTTON_DPAD_UP)
			_retaps["down"] = _tapped([KEY_DOWN, KEY_S], JOY_BUTTON_DPAD_DOWN)
	_flush_taps()
	# a alavanca precisa voltar um pouco antes de contar outro toque: tremor em volta do meio do curso não repete
	for k: Array in [["left", -dir.x], ["right", dir.x], ["up", dir.y], ["down", -dir.y]]:
		_axis[k[0]] = float(k[1]) > (0.5 if bot_on or not _axis[k[0]] else 0.35)
		_now[k[0]] = _axis[k[0]]
	if _hold:
		var any := false
		for k: String in _now:
			any = any or (bool(_now[k]) and not _axis.has(k))
		if any:
			_now = {}
		else:
			_hold = false
	if menu or _hold or bot_on:
		if menu or _dir_age < 1.0:
			_reset_intent()
	elif dir.length_squared() > 0.20:
		_recent_dir = dir
		_dir_age = 0.0
	else:
		_dir_age += dt
	for k: String in ["r", "l"]:
		if not toggle or dir.length() < 0.2 or _hold:
			_tog[k] = false
		elif hit(k):
			_tog[k] = not _tog[k]


## As ajudas de arrancada só valem quando o esporte pede corrida. Ombros, gatilhos
## e botões remapeados continuam livres para nadar, defender, chamar jogadas e navegar.
static func sprint(left_also := false) -> bool:
	if _hold:
		return false
	if auto_run and dir.length() > 0.95:
		return true
	if toggle:
		return _tog["r"] or (left_also and _tog["l"])
	return held("r") or (left_also and held("l"))


## O robô pelo controle: transforma o que ele quer fazer em eventos do aparelho 0, só quando algo muda.
static func _as_pad(dt: float) -> void:
	pad = true
	dev = 0
	for k: String in ACTIONS:
		var on := bool(bot_btn.get(k, false))
		if bool(_sent.get(k, false)) != on:
			_sent[k] = on
			var b := int(pads[k])
			if b >= LT:
				_send_axis(JOY_AXIS_TRIGGER_LEFT if b == LT else JOY_AXIS_TRIGGER_RIGHT, 1.0 if on else 0.0)
				continue
			var e := InputEventJoypadButton.new()
			e.device = 0
			e.button_index = b as JoyButton
			e.pressed = on
			Input.parse_input_event(e)
	var d := bot_dir.limit_length(1.0)
	var raw := d.normalized() * _raw(d.length()) if d.length() > 0.001 else Vector2.ZERO
	_send_axis(JOY_AXIS_LEFT_X, raw.x)
	_send_axis(JOY_AXIS_LEFT_Y, -raw.y)
	# a mira do robô vem em passos; aqui vira o quanto a alavanca teria de inclinar (no máximo, toda)
	var want := bot_aim / maxf(dt * 0.9 * bot_gain * stick_sens, 0.0001)
	var m := minf(want.length(), 1.0)
	var v := (-0.35 + sqrt(0.1225 + 2.6 * m)) / 1.3
	raw = want.normalized() * _raw(v) if m > 0.001 else Vector2.ZERO
	_send_axis(JOY_AXIS_RIGHT_X, raw.x)
	_send_axis(JOY_AXIS_RIGHT_Y, raw.y)
	Input.flush_buffered_events()


static func _send_axis(a: JoyAxis, v: float) -> void:
	if is_equal_approx(float(_sent.get(a, 0.0)), v):
		return
	_sent[a] = v
	var e := InputEventJoypadMotion.new()
	e.device = 0
	e.axis = a
	e.axis_value = v
	Input.parse_input_event(e)


static func _tapped(codes: Array, button: int) -> bool:
	for code: int in codes:
		if _key_down.has(code):
			return true
	return button < LT and _button_down.has(button)


## O teclado numérico faz a volta da alavanca direita: 8 para a frente, 2 para trás, 1 e 3 nas diagonais.
static func _numerico() -> Vector2:
	var v := Vector2.ZERO
	for q: Array in [[KEY_KP_8, 0, 1], [KEY_KP_2, 0, -1], [KEY_KP_4, -1, 0], [KEY_KP_6, 1, 0], [KEY_KP_7, -1, 1], [KEY_KP_9, 1, 1], [KEY_KP_1, -1, -1], [KEY_KP_3, 1, -1]]:
		if Input.is_physical_key_pressed(q[0]):
			v += Vector2(q[1], q[2])
	return v.limit_length(1.0)


static func _flush_taps() -> void:
	_key_down.clear()
	_button_down.clear()
	_mouse_down = false


static func clear() -> void:
	_reset_intent()
	_flush_taps()
	_retaps.clear()
	_triggers.clear()
	_mudo.clear()
	_centered = true
	flick = Vector2.ZERO
	_tog = {"r": false, "l": false}
	_mouse = Vector2.ZERO
	dir = Vector2.ZERO
	aim = Vector2.ZERO
	_hold = false
	for k: String in _axis:
		_axis[k] = false
	_now = {}
	_prev = {}
	bot_btn = {}
	bot_dir = Vector2.ZERO
	bot_aim = Vector2.ZERO
	bot_pes = Vector2.ZERO
	pes = Vector2.ZERO
	_click = false


static func _key(list: Array) -> bool:
	for k: int in list:
		if _key_down.has(k) or Input.is_physical_key_pressed(k):
			return true
	return false


## O intervalo de leitura já foi consumido. Mantém eixos e botões
## sustentados sem repetir toque, soltura, toque duplo ou gesto da alavanca.
static func continue_sample() -> void:
	# O deslocamento acumulado pertence ao mesmo instante do disparo.
	# A mira precisa estar inteira no primeiro passo, inclusive na soltura.
	aim = Vector2.ZERO
	_prev = _now
	_retaps.clear()
	flick = Vector2.ZERO


static func held(b: String) -> bool:
	return bool(_now.get(b, false))


static func hit(b: String) -> bool:
	return held(b) and (not bool(_prev.get(b, false)) or bool(_retaps.get(b, false)))


static func up(b: String) -> bool:
	return not bool(_now.get(b, false)) and bool(_prev.get(b, false))


static func key_name(c: int) -> String:
	match c:
		KEY_SPACE: return "Espaço"
		KEY_SHIFT: return "Shift"
		KEY_ESCAPE: return "Esc"
		KEY_CTRL: return "Ctrl"
	var q := DisplayServer.keyboard_get_keycode_from_physical(c) if DisplayServer.get_name() != "headless" else c
	return OS.get_keycode_string(q if q != 0 else c)


## Como desenhar um comando: tipo (tecla, face, ombro, seta, alavanca), texto e cor.
static func glyph(b: String) -> Dictionary:
	if keys.is_empty():
		defaults()
	var ar := {"left": "◀", "right": "▶", "up": "▲", "down": "▼"}
	if ar.has(b):
		return {"k": "seta", "t": ar[b]}
	if not pad:
		var t: String = {"ok": "Enter", "cam": "V", "expression": "N", "retry": "R", "guide": "Tab", "back": "Esc", "dir": "WASD", "mouse": "Mouse", "m": "Ctrl", "g": "F", "rs": "8 4 6 2"}.get(b, "")
		return {"k": "tecla", "t": t if t != "" else key_name(keys[b][0])}
	if b == "dir" or b == "mouse" or b == "rs":
		return {"k": "alavanca", "t": "L" if b == "dir" else "R"}
	if b == "expression":
		return pad_glyph(JOY_BUTTON_LEFT_STICK)
	if b == "cam":
		return pad_glyph(JOY_BUTTON_RIGHT_STICK)
	if b == "guide":
		return pad_glyph(JOY_BUTTON_BACK)
	if b == "retry":
		return pad_glyph(JOY_BUTTON_X)
	return pad_glyph(JOY_BUTTON_A if b == "ok" else (JOY_BUTTON_B if b == "back" else button(b)))


static func pad_glyph(c: int) -> Dictionary:
	var br := brand()
	var t: String = (PAD_NAMES[c] as Array)[br] if PAD_NAMES.has(c) else str(c)
	if PAD_COLS.has(c):
		return {"k": "face", "t": t, "c": Color(str(PAD_COLS[c][br]))}
	return {"k": "ombro", "t": t}


static func label(b: String) -> String:
	return str(glyph(b)["t"])
