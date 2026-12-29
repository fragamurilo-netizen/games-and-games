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

static var dir := Vector2.ZERO     # x para a direita, y para cima
static var aim := Vector2.ZERO     # movimento de mira deste passo (mouse ou alavanca)
static var pad := false            # último aparelho usado foi o controle
static var bot_on := false
static var bot_dir := Vector2.ZERO
static var bot_btn := {}
static var bot_real := false      # o robô joga, mas a leitura vem do controle de verdade (tools/pad_play.gd)
static var bot_aim := Vector2.ZERO
static var mouse_sens := 1.0
static var stick_sens := 1.0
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
static var aiming := false         # prova de mira: gatilho direito dispara e o esquerdo faz a segunda ação
static var _tog := {"r": false, "l": false}
static var _raw := {"r": false, "l": false}
static var _hold := false          # espera soltar tudo antes de ler de novo
static var _now := {}
static var _prev := {}
static var _mouse := Vector2.ZERO
static var _click := false
static var _mute := {}             # botões ignorados até serem soltos
static var _frozen := {}           # o que estava apertado quando a prova pausou
static var _dirs := {}             # direções ligadas (ligam em 0,5 e só desligam em 0,35)
static var _trig := {}             # gatilhos ligados
static var _rum := [0.0, 0]        # vibração em curso: [força, até quando]
static var _brand := ["", 0]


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
	if n != _brand[0]:
		_brand = [n, _find_brand(n)]
	return _brand[1]


static func _find_brand(n: String) -> int:
	# pelo fabricante primeiro: muitos controles se apresentam só como "Wireless Controller"
	match str(Input.get_joy_info(dev).get("vendor_id", "")).to_lower().trim_prefix("0x"):
		"1356", "054c": return 1
		"1406", "057e": return 2
	if n == "wireless controller":
		return 1
	for w: String in ["ps3", "ps4", "ps5", "dualshock", "dualsense", "sony", "playstation"]:
		if w in n:
			return 1
	for w: String in ["nintendo", "switch", "joy-con", "joycon"]:
		if w in n:
			return 2
	return 0


static func pad_name() -> String:
	return Input.get_joy_name(dev) if dev in Input.get_connected_joypads() else ""


## Vibração: motor fino, motor forte, duração.
static func rumble(weak: float, strong: float, sec: float) -> void:
	if pad and not bot_on and vibra > 0.0:
		# um toque leve não corta uma pancada que ainda está vibrando
		var now := Time.get_ticks_msec()
		var f := maxf(weak * 0.6, strong)
		if now < int(_rum[1]) and f < float(_rum[0]):
			return
		_rum = [f, now + int(sec * 1000.0)]
		Input.start_joy_vibration(dev, clampf(weak * vibra, 0, 1), clampf(strong * vibra, 0, 1), sec)


static func rumble_stop() -> void:
	_rum = [0.0, 0]
	Input.stop_joy_vibration(dev)


## Eventos crus: mouse, aparelho em uso e troca de botões. Chamado pelo jogo.
static func feed(e: InputEvent) -> void:
	if not bind.is_empty():
		_feed_bind(e)
		return
	if e is InputEventMouseMotion:
		_mouse += (e as InputEventMouseMotion).relative
		if (e as InputEventMouseMotion).relative.length() > 6.0:
			pad = false
	elif e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_click = e.is_pressed()
		pad = false
	elif e is InputEventKey:
		pad = false
	elif e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf((e as InputEventJoypadMotion).axis_value) > 0.5):
		pad = true
		dev = e.device


const BIND_T := 6.0
## Começa a troca de um botão. Desiste sozinha depois de alguns segundos, para ninguém ficar preso na tela.
static func start_bind(act: String, on_pad: bool) -> void:
	bind = {"act": act, "pad": on_pad, "t": Time.get_ticks_msec()}


static func bind_left() -> float:
	return maxf(0.0, BIND_T - (Time.get_ticks_msec() - int(bind.get("t", 0))) / 1000.0)


static func cancel_bind() -> void:
	bind = {}
	_hold = true


## Próxima tecla ou botão apertado passa a valer para a ação; se já era de outra, as duas trocam.
static func _feed_bind(e: InputEvent) -> void:
	var act: String = bind["act"]
	if e is InputEventKey and e.is_pressed() and not e.is_echo():
		var c := (e as InputEventKey).physical_keycode
		if bind["pad"] or c == KEY_ESCAPE:
			if c == KEY_ESCAPE:
				cancel_bind()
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
	elif not bind["pad"] and e is InputEventJoypadButton and e.is_pressed():
		cancel_bind()      # quem está só com o controle consegue sair da troca de tecla
		return
	else:
		return
	bound = act
	bind = {}
	_hold = true


static func _pad_on(b: int) -> bool:
	if b == LT or b == RT:
		var v := Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_LEFT if b == LT else JOY_AXIS_TRIGGER_RIGHT)
		_trig[b] = v > (0.28 if _trig.get(b, false) else 0.45)
		return _trig[b]
	return Input.is_joy_button_pressed(dev, b as JoyButton)


## Botões de confirmar e voltar: no Nintendo o A fica à direita, e é ele que confirma.
static func ok_btn() -> int:
	return JOY_BUTTON_B if brand() == 2 else JOY_BUTTON_A


static func back_btn() -> int:
	return JOY_BUTTON_A if brand() == 2 else JOY_BUTTON_B


## Ombro (e o gatilho do mesmo lado, enquanto estiver livre).
static func _shoulder(k: String) -> bool:
	var g := LT if k == "l" else RT
	return _pad_on(pads[k]) or (not g in pads.values() and _pad_on(g))


## Alavanca sem tratamento, para a tela de teste: 0 esquerda, 1 direita.
static func raw_stick(i: int) -> Vector2:
	return Vector2(Input.get_joy_axis(dev, (JOY_AXIS_LEFT_X if i == 0 else JOY_AXIS_RIGHT_X)), Input.get_joy_axis(dev, (JOY_AXIS_LEFT_Y if i == 0 else JOY_AXIS_RIGHT_Y)))


## Alavanca com zona morta redonda e resposta suave.
static func _stick(ax: JoyAxis, ay: JoyAxis) -> Vector2:
	var v := Vector2(Input.get_joy_axis(dev, ax), Input.get_joy_axis(dev, ay))
	var l := v.length()
	if l <= dead:
		return Vector2.ZERO
	return v / l * minf((l - dead) / (0.95 - dead), 1.0)


static func poll(dt := 1.0 / 60.0) -> void:
	if keys.is_empty():
		defaults()
	_prev = _now
	_now = {}
	if bot_on and not bot_real:
		dir = bot_dir.limit_length(1.0)
		aim = bot_aim
		for k: String in bot_btn:
			_now[k] = bool(bot_btn[k])
	else:
		var d := Vector2.ZERO
		d.x = float(_key([KEY_RIGHT, KEY_D])) - float(_key([KEY_LEFT, KEY_A]))
		d.y = float(_key([KEY_UP, KEY_W])) - float(_key([KEY_DOWN, KEY_S]))
		var da := d                    # direção que também move a mira
		if d == Vector2.ZERO:
			var ls := _stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)
			var dp := Vector2(float(_pad_on(JOY_BUTTON_DPAD_RIGHT)) - float(_pad_on(JOY_BUTTON_DPAD_LEFT)), float(_pad_on(JOY_BUTTON_DPAD_UP)) - float(_pad_on(JOY_BUTTON_DPAD_DOWN)))
			d = Vector2(ls.x, -ls.y) + dp
			# na mira, a alavanca começa devagar e o direcional faz o ajuste fino
			da = Vector2(ls.x, -ls.y) * (0.35 + 0.65 * ls.length()) + dp * 0.22
		dir = d.limit_length(1.0)
		da = da.limit_length(1.0)
		for k: String in ACTIONS:
			_now[k] = _key(keys[k]) or _pad_on(pads[k])
		# os gatilhos repetem os botões de ombro enquanto estiverem livres
		_now["l"] = _now["l"] or _shoulder("l")
		_now["r"] = _now["r"] or _shoulder("r")
		if aiming:
			# mirar com o polegar e disparar com o indicador, sem largar a alavanca
			_now["a"] = _now["a"] or _shoulder("r")
			_now["b"] = _now["b"] or _shoulder("l")
		for k: String in ["r", "l"]:
			var on: bool = _now[k]
			if toggle:
				if on and not _raw[k]:
					_tog[k] = not _tog[k]
				if dir.length() < 0.2:
					_tog[k] = false
				_now[k] = _tog[k]
			_raw[k] = on
		if auto_run and dir.length() > 0.95:
			_now["r"] = true
		_now["cam"] = _key([KEY_V])
		for c: int in ([JOY_BUTTON_BACK] if aiming else [JOY_BUTTON_BACK, JOY_BUTTON_RIGHT_STICK]):
			if not c in pads.values() and _pad_on(c):
				_now["cam"] = true
		_now["ok"] = _key([KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]) or _pad_on(ok_btn())
		_now["back"] = _key([KEY_ESCAPE, KEY_BACKSPACE]) or _pad_on(back_btn())
		if _click:
			_now["a"] = true
		var rs := _stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
		rs = rs * (0.35 + 0.65 * rs.length()) * stick_sens
		var st := (rs + Vector2(da.x, -da.y) * (stick_sens if pad else 1.0)) * dt * 0.9
		aim = _mouse * 0.0022 * mouse_sens + (Vector2(st.x, -st.y) if invert and pad else st)
		_mouse = Vector2.ZERO
	for q: Array in [["left", -dir.x], ["right", dir.x], ["up", dir.y], ["down", -dir.y]]:
		# folga entre ligar e desligar: a alavanca parada perto do limite não repete o comando
		_dirs[q[0]] = float(q[1]) > (0.35 if pad and _dirs.get(q[0], false) else 0.5)
		_now[q[0]] = _dirs[q[0]]
	for k: String in _mute.keys():
		if _now.get(k, false):
			_now[k] = false
		else:
			_mute.erase(k)
	if _hold:
		var any := false
		for k: String in _now:
			any = any or bool(_now[k])
		if any:
			_now = {}
		else:
			_hold = false


## Ignora o que está apertado agora até ser solto: o botão que escolheu no menu não vira comando da prova.
static func mute() -> void:
	for k: String in _now:
		if _now[k] and not _frozen.get(k, false):
			_mute[k] = true
			_now[k] = false


## Guarda o que estava apertado quando a prova pausou.
static func freeze() -> void:
	if _frozen.is_empty():
		_frozen = _now.duplicate()
		_frozen["start"] = false


## Volta da pausa: quem ainda segura (ou voltou a segurar) continua de onde parou; quem soltou, solta agora.
static func thaw() -> void:
	for k: String in _frozen:
		_now[k] = _frozen[k] or _now.get(k, false)
	_frozen = {}


static func clear() -> void:
	_mute = {}
	_frozen = {}
	_dirs = {}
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


static func key_name(c: int) -> String:
	match c:
		KEY_SPACE: return "Espaço"
		KEY_SHIFT: return "Shift"
		KEY_ESCAPE: return "Esc"
		KEY_CTRL: return "Ctrl"
	var q := DisplayServer.keyboard_get_keycode_from_physical(c) if DisplayServer.get_name() != "headless" else c
	return OS.get_keycode_string(q if q != 0 else c)


## Escala da mira: uma para o mouse, outra para a alavanca. O robô mira direto.
static func aim_k(mouse_k: float, pad_k: float) -> float:
	if bot_on and not bot_real:
		return 1.0
	return pad_k if pad else mouse_k


## Botão do controle que mostra uma ação. Na mira, os gatilhos, se o jogador não escolheu outro botão.
static func _pad_for(b: String) -> int:
	if aiming and (b == "l" or pads.get(b, -1) == PADS.get(b, -2)) and b in ["a", "b", "l"]:
		var g := RT if b == "a" else LT
		return g if not g in pads.values() else int(pads["r" if b == "a" else "l"])
	return int(pads[b])


## Como desenhar um comando: tipo (tecla, face, ombro, seta, alavanca), texto e cor.
static func glyph(b: String) -> Dictionary:
	if keys.is_empty():
		defaults()
	var ar := {"left": "◀", "right": "▶", "up": "▲", "down": "▼"}
	if ar.has(b):
		return {"k": "seta", "t": ar[b]}
	if not pad:
		var t: String = {"ok": "Enter", "back": "Esc", "dir": "WASD", "mouse": "Mouse", "cam": "V"}.get(b, "")
		return {"k": "tecla", "t": t if t != "" else key_name(keys[b][0])}
	if b == "dir" or b == "mouse":
		return {"k": "alavanca", "t": "L" if b == "dir" else "R"}
	match b:
		"ok": return pad_glyph(ok_btn())
		"back": return pad_glyph(back_btn())
		"cam": return pad_glyph(JOY_BUTTON_BACK)
	return pad_glyph(_pad_for(b))


static func pad_glyph(c: int) -> Dictionary:
	var br := brand()
	var t: String = (PAD_NAMES[c] as Array)[br] if PAD_NAMES.has(c) else str(c)
	if PAD_COLS.has(c):
		return {"k": "face", "t": t, "c": Color(str(PAD_COLS[c][br]))}
	return {"k": "ombro", "t": t}


static func label(b: String) -> String:
	return str(glyph(b)["t"])
