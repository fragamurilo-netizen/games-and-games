class_name Pad
extends RefCounted
## Controle: DualSense, DualShock, Xbox, 8BitDo (modo XInput, Switch ou D-input) e genéricos.
## O Godot lê todos pelo SDL na mesma posição de botão (embaixo, direita, esquerda, em cima), então
## um mapeamento só serve para todos; aqui só muda o rótulo que aparece na tela.
##
## Guarda qual foi o último aparelho usado (teclado/mouse ou controle) para a mira, os ícones e o
## cursor seguirem quem está jogando, e cuida da vibração e da luz do DualSense.

const DEAD := 0.18                 ## zona morta radial dos analógicos
const LIGHT_IDLE := Color(0.95, 0.55, 0.18)

static var active := false         ## o último comando veio do controle
static var device := -1            ## controle em uso (-1: nenhum ainda)
static var style := "xbox"         ## "ps", "xbox" ou "nintendo": só os rótulos mudam
static var run_latch := false      ## L3 liga a corrida até soltar o analógico
static var captured := false       ## 1ª e 3ª pessoa: o mouse olha em volta, preso na tela
static var _reticle := false       ## a mira do HUD está no lugar da setinha
static var _light_t := 0.0
static var _light_last := Color(-1, -1, -1)

## Mapeamento das ações do jogo no controle (posição SDL). Eixos: [eixo, sinal].
const BUTTONS := {
	"interagir": [JOY_BUTTON_A], "freio_mao": [JOY_BUTTON_A, JOY_BUTTON_RIGHT_SHOULDER],
	"agachar": [JOY_BUTTON_B], "recarregar": [JOY_BUTTON_X], "veiculo": [JOY_BUTTON_Y],
	"correr": [JOY_BUTTON_LEFT_STICK], "camera_padrao": [JOY_BUTTON_RIGHT_STICK],
	"roda_armas": [JOY_BUTTON_LEFT_SHOULDER],
	"binoculo": [JOY_BUTTON_DPAD_UP], "modo_tiro": [JOY_BUTTON_DPAD_DOWN], "sirene": [JOY_BUTTON_DPAD_DOWN],
	"taxi": [JOY_BUTTON_DPAD_LEFT], "buzina": [JOY_BUTTON_DPAD_RIGHT],
	"pausar": [JOY_BUTTON_START], "mapa": [JOY_BUTTON_BACK, JOY_BUTTON_TOUCHPAD],
}
const AXES := {
	"olhar_cima": [JOY_AXIS_RIGHT_Y, -1.0], "olhar_baixo": [JOY_AXIS_RIGHT_Y, 1.0],
	"olhar_esq": [JOY_AXIS_RIGHT_X, -1.0], "olhar_dir": [JOY_AXIS_RIGHT_X, 1.0],
	"mover_frente": [JOY_AXIS_LEFT_Y, -1.0], "mover_tras": [JOY_AXIS_LEFT_Y, 1.0],
	"mover_esq": [JOY_AXIS_LEFT_X, -1.0], "mover_dir": [JOY_AXIS_LEFT_X, 1.0],
	"atacar": [JOY_AXIS_TRIGGER_RIGHT, 1.0], "mirar": [JOY_AXIS_TRIGGER_LEFT, 1.0],
	"acelerar": [JOY_AXIS_TRIGGER_RIGHT, 1.0], "frear": [JOY_AXIS_TRIGGER_LEFT, 1.0],
}

## Teclas que aparecem nos avisos (player.gd) -> botões do controle (ver PadGlyph).
const PROMPT := {
	"E": "a", "F": "y", "G": "dd", "Espaço": "rb", "Shift": "ls", "C": "b", "Shift/C": "ls+b",
	"W": "rt", "S": "lt", "A/D": "lsx", "WASD": "lstick", "Clique": "rt", "X": "x", "N": "dd",
	"Enter": "a", "Esc": "start", "M": "back", "B": "du", "T": "dl", "H": "dr", "Tab": "lb",
}


## Cria as ações do controle ao lado das do teclado (chamado depois de GameRoot._inputs()).
static func bind_actions() -> void:
	for a: String in ["acelerar", "frear"]:
		if not InputMap.has_action(a):
			InputMap.add_action(a, 0.08)
	for a: String in BUTTONS:
		if not InputMap.has_action(a) or _has_pad_event(a):
			continue
		for b: int in BUTTONS[a]:
			var ev := InputEventJoypadButton.new()
			ev.device = -1
			ev.button_index = b as JoyButton
			InputMap.action_add_event(a, ev)
	for a: String in AXES:
		if a.begins_with("olhar_") and not InputMap.has_action(a):
			InputMap.add_action(a, DEAD)
		if a.begins_with("mover_") and InputMap.has_action(a):
			InputMap.action_set_deadzone(a, DEAD)
		if not InputMap.has_action(a) or _has_pad_event(a):
			continue
		var m := InputEventJoypadMotion.new()
		m.device = -1
		m.axis = AXES[a][0] as JoyAxis
		m.axis_value = AXES[a][1]
		InputMap.action_add_event(a, m)
	for a: String in ["atacar", "mirar"]:
		if InputMap.has_action(a):
			InputMap.action_set_deadzone(a, 0.3)


static func _has_pad_event(a: String) -> bool:
	for e in InputMap.action_get_events(a):
		if e is InputEventJoypadButton or e is InputEventJoypadMotion:
			return true
	return false


## Anota de onde veio o comando. Devolve true quando trocou entre teclado/mouse e controle.
static func note(ev: InputEvent) -> bool:
	var was := active
	var motion := ev as InputEventJoypadMotion
	var engaged := motion != null and (motion.axis_value > 0.08 if motion.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT] else absf(motion.axis_value) > DEAD)
	if ev is InputEventJoypadButton and ev.pressed or engaged:
		if device != ev.device:
			device = ev.device
			style = style_for(device)
		active = true
		if ev is InputEventJoypadButton and ev.pressed and (ev as InputEventJoypadButton).button_index == JOY_BUTTON_LEFT_STICK:
			run_latch = true
	elif ev is InputEventKey or ev is InputEventMouseButton:
		active = false
	elif ev is InputEventMouseMotion and (ev as InputEventMouseMotion).relative.length() > 3.0:
		active = false
	if was != active:
		_apply_cursor()
	return was != active


static func capture_cursor(on: bool) -> void:
	if on != captured:
		captured = on
		_apply_cursor()


static func hide_for_reticle(on: bool) -> void:
	if on != _reticle:
		_reticle = on
		_apply_cursor()


## Um só lugar decide o cursor. Preso vence escondido, que vence visível.
static func _apply_cursor() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if captured:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if active or _reticle else Input.MOUSE_MODE_VISIBLE


## Estilo dos rótulos pelo nome que o SDL dá ao controle.
static func style_for(dev: int) -> String:
	var n := Input.get_joy_name(dev).to_lower()
	for k: String in ["dualsense", "ps5", "ps4", "ps3", "dualshock", "playstation", "sony"]:
		if k in n:
			return "ps"
	if "xbox" in n or "xinput" in n:
		return "xbox"
	# 8BitDo em modo Switch/D-input e controles Nintendo: B embaixo, A à direita
	for k: String in ["8bitdo", "nintendo", "switch", "pro controller", "joy-con"]:
		if k in n:
			return "nintendo"
	return "xbox"


## Primeiro controle ligado, se o jogador ainda não apertou nada nele.
static func dev() -> int:
	if device >= 0 and device in Input.get_connected_joypads():
		return device
	var c := Input.get_connected_joypads()
	return c[0] if not c.is_empty() else -1


## Analógico com zona morta radial (0 a 1 de tamanho). right: o da direita.
static func stick(right: bool) -> Vector2:
	var d := dev()
	if d < 0:
		return Vector2.ZERO
	var v := Vector2(Input.get_joy_axis(d, JOY_AXIS_RIGHT_X if right else JOY_AXIS_LEFT_X),
		Input.get_joy_axis(d, JOY_AXIS_RIGHT_Y if right else JOY_AXIS_LEFT_Y))
	var l := v.length()
	if l < DEAD:
		return Vector2.ZERO
	return v / l * clampf((l - DEAD) / (1.0 - DEAD), 0.0, 1.0)


static func button(b: JoyButton) -> bool:
	var d := dev()
	return d >= 0 and Input.is_joy_button_pressed(d, b)


## Corrida do controle: L3 segurado ou o trinco do L3, que solta quando o analógico volta ao centro.
static func running() -> bool:
	if not active:
		return false
	if stick(false).length() < 0.1:
		run_latch = false
	return run_latch


## Vibração curta (0 a 1). Só vibra quem está jogando no controle.
static func rumble(weak: float, strong: float, secs: float) -> void:
	if not active or dev() < 0:
		return
	Input.start_joy_vibration(dev(), clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), secs)


## Luz do DualSense (e de outros que tenham): âmbar parado, vermelho pulsando com pouca vida,
## vermelho e azul piscando com a polícia atrás.
static func update_light(delta: float, health: float, wanted: int) -> void:
	_light_t += delta
	var d := dev()
	if d < 0 or not Input.has_joy_light(d):
		return
	var c := LIGHT_IDLE
	if wanted > 0:
		c = Color(0.9, 0.05, 0.05) if fmod(_light_t, 0.5) < 0.25 else Color(0.05, 0.2, 1.0)
	elif health < 35.0:
		c = Color(0.9, 0.05, 0.03).lerp(Color(0.25, 0.0, 0.0), 0.5 + 0.5 * sin(_light_t * 5.0))
	if c.is_equal_approx(_light_last):
		return
	_light_last = c
	Input.set_joy_light(d, c)


## Troca a tecla de um aviso ("E", "Shift/C") pelo botão do controle ("pad:a", "pad:ls+pad:b").
static func prompt_key(k: String) -> String:
	if not active:
		return Keymap.shown(k)
	if k.begins_with("1-"):
		return "pad:dv+pad:a"
	if PROMPT.has(k):
		var parts: Array = []
		for p: String in String(PROMPT[k]).split("+"):
			parts.append("pad:" + p)
		return "+".join(parts)
	return k


## Texto curto de um botão no estilo do controle em uso ("✕", "A", "R2", "RT", "ZR").
static func label(id: String) -> String:
	var face := {
		"ps": {"a": "✕", "b": "○", "x": "□", "y": "△"},
		"xbox": {"a": "A", "b": "B", "x": "X", "y": "Y"},
		"nintendo": {"a": "B", "b": "A", "x": "Y", "y": "X"},
	}
	var rest := {
		"ps": {"lb": "L1", "rb": "R1", "lt": "L2", "rt": "R2", "ls": "L3", "rs": "R3",
			"start": "OPTIONS", "back": "CREATE", "touch": "TOUCHPAD"},
		"xbox": {"lb": "LB", "rb": "RB", "lt": "LT", "rt": "RT", "ls": "LS", "rs": "RS",
			"start": "MENU", "back": "VIEW", "touch": "VIEW"},
		"nintendo": {"lb": "L", "rb": "R", "lt": "ZL", "rt": "ZR", "ls": "LS", "rs": "RS",
			"start": "+", "back": "−", "touch": "−"},
	}
	if (face[style] as Dictionary).has(id):
		return face[style][id]
	return String((rest[style] as Dictionary).get(id, id.to_upper()))
