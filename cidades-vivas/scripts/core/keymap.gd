class_name Keymap
extends RefCounted
## Teclas que o jogador pode trocar (Opções > Controles). As ações nascem com a tecla padrão em
## GameRoot._inputs(); aqui ficam as trocas, guardadas em user://controles.cfg, e o nome da tecla
## atual para os avisos da tela. O controle (Pad) não muda por aqui.

const PATH := "user://controles.cfg"
## [seção, [[ação, nome na tela], ...]]
const GROUPS := [
	["Movimento", [["mover_frente", "Andar e acelerar"], ["mover_tras", "Voltar e frear"], ["mover_esq", "Esquerda"],
		["mover_dir", "Direita"], ["correr", "Correr"], ["agachar", "Agachar"], ["freio_mao", "Pular, escalar e freio de mão"]]],
	["Ação", [["interagir", "Interagir"], ["trocar_acao", "Trocar a ação sugerida"], ["veiculo", "Entrar ou sair do veículo"],
		["taxi", "Chamar táxi"], ["binoculo", "Binóculo"], ["buzina", "Buzina e assobio"], ["sirene", "Sirene"], ["armario", "Trocar de roupa"]]],
	["Combate", [["atacar", "Atacar e atirar"], ["mirar", "Mirar e guarda"], ["recarregar", "Recarregar e golpe forte"],
		["modo_tiro", "Modo de tiro e estilo de luta"], ["roda_armas", "Trocar arma e roda de armas"]]],
	["Câmera e telas", [["camera_vista", "Trocar a vista"], ["trocar_ombro", "Trocar de ombro (3ª pessoa)"], ["girar_esq", "Girar para a esquerda"],
		["girar_dir", "Girar para a direita"], ["camera_cima", "Inclinar para cima"], ["camera_baixo", "Inclinar para baixo"],
		["camera_padrao", "Restaurar a câmera"], ["mapa", "Mapa"], ["celular", "Celular"], ["salvar", "Salvar"]]],
]
## Ações que andam juntas: trocar uma troca a outra.
const TWINS := {"mover_frente": "pedal_frente", "mover_tras": "pedal_re"}
## Tecla escrita nos avisos (sempre a padrão) -> ação.
const CAPS := {
	"E": "interagir", "F": "veiculo", "G": "sirene", "Espaço": "freio_mao", "Shift": "correr", "C": "agachar",
	"W": "mover_frente", "S": "mover_tras", "A": "mover_esq", "D": "mover_dir", "X": "recarregar", "N": "modo_tiro",
	"M": "mapa", "B": "binoculo", "T": "taxi", "H": "buzina", "Tab": "roda_armas", "Q": "girar_esq", "R": "girar_dir",
	"J": "celular", "O": "armario", "V": "camera_vista", "Z": "trocar_acao", "K": "trocar_ombro", "Home": "camera_padrao",
	"F5": "salvar", "PgUp": "camera_cima", "PgDn": "camera_baixo", "Clique": "atacar", "Botão dir.": "mirar",
}
const NAMES := {"Space": "Espaço", "Escape": "Esc", "PageUp": "PgUp", "PageDown": "PgDn", "BackSpace": "Backspace",
	"Delete": "Del", "Insert": "Ins", "Up": "↑", "Down": "↓", "Left": "←", "Right": "→", "CapsLock": "Caps"}
## Teclas que não podem ser tomadas: pausa, sair e os atalhos de arma.
const FIXED := [KEY_ESCAPE, KEY_F10, KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9]

static var changed: Dictionary = {}      ## ação -> código ("k69" tecla física, "m3" botão do mouse)
static var _defaults: Dictionary = {}    ## ação -> código


## Depois de GameRoot._inputs(): anota as teclas padrão e aplica as trocas guardadas.
static func setup() -> void:
	for a: String in actions():
		if not _defaults.has(a) and InputMap.has_action(a):
			_defaults[a] = code(_event(a))
	if _is_tool():
		return
	var cf := ConfigFile.new()
	if cf.load(PATH) != OK:
		return
	for a: String in actions():
		var c := String(cf.get_value("teclas", a, ""))
		if from_code(c) != null and c != _defaults.get(a, ""):
			_put(a, c)


static func actions() -> PackedStringArray:
	var out := PackedStringArray()
	for g: Array in GROUPS:
		for row: Array in g[1]:
			out.append(row[0])
	return out


static func title(action: String) -> String:
	for g: Array in GROUPS:
		for row: Array in g[1]:
			if row[0] == action:
				return row[1]
	return action


## Troca a tecla da ação. Se outra ação usava a mesma, ela fica com a tecla antiga desta: nenhum
## comando fica sem tecla. Devolve {"ok": bool, "outra": ação que trocou junto ou ""}.
static func rebind(action: String, ev: InputEvent) -> Dictionary:
	var c := code(ev)
	var k := ev as InputEventKey
	if c == "" or k and k.physical_keycode in FIXED:
		return {"ok": false, "outra": ""}
	var old := code(_event(action))
	if c == old:
		return {"ok": true, "outra": ""}
	var other := ""
	for a: String in actions():
		if a != action and code(_event(a)) == c:
			other = a
			_put(a, old)
	_put(action, c)
	_save()
	return {"ok": true, "outra": other}


static func reset() -> void:
	for a: String in changed.keys():
		_put(a, _defaults[a])
	changed.clear()
	_save()


## Nome da tecla atual da ação ("E", "Espaço", "Botão dir.").
static func label(action: String) -> String:
	return event_label(_event(action)) if InputMap.has_action(action) else ""


static func event_label(ev: InputEvent) -> String:
	if ev is InputEventMouseButton:
		return {MOUSE_BUTTON_LEFT: "Clique", MOUSE_BUTTON_RIGHT: "Botão dir.", MOUSE_BUTTON_MIDDLE: "Botão do meio",
			MOUSE_BUTTON_XBUTTON1: "Lateral 1", MOUSE_BUTTON_XBUTTON2: "Lateral 2"}.get((ev as InputEventMouseButton).button_index, "Mouse")
	if not ev is InputEventKey:
		return ""
	var key := (ev as InputEventKey).physical_keycode
	if DisplayServer.get_name() != "headless":
		# o nome segue o teclado da pessoa (ABNT2, AZERTY), a posição não muda
		var local := DisplayServer.keyboard_get_keycode_from_physical(key)
		if local != KEY_NONE:
			key = local
	var n := OS.get_keycode_string(key)
	return NAMES.get(n, n)


## Texto de um aviso com a tecla padrão ("E", "Shift/C", "WASD", "Tab (segure)") -> teclas atuais.
static func shown(cap: String) -> String:
	if changed.is_empty():
		return cap
	if cap == "WASD":
		for a: String in ["mover_frente", "mover_esq", "mover_tras", "mover_dir"]:
			if changed.has(a):
				return " ".join([label("mover_frente"), label("mover_esq"), label("mover_tras"), label("mover_dir")])
		return cap
	if cap.ends_with(" (segure)"):
		return shown(cap.trim_suffix(" (segure)")) + " (segure)"
	for sep: String in [" / ", "/"]:
		if sep in cap:
			var parts := PackedStringArray()
			for p: String in cap.split(sep):
				parts.append(shown(p))
			return sep.join(parts)
	return label(CAPS[cap]) if CAPS.has(cap) else cap


static func code(ev: InputEvent) -> String:
	if ev is InputEventKey:
		var k := ev as InputEventKey
		var key := k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
		return "k%d" % key if key != KEY_NONE else ""
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index not in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		return "m%d" % (ev as InputEventMouseButton).button_index
	return ""


static func from_code(c: String) -> InputEvent:
	var n := c.substr(1).to_int()
	if n <= 0:
		return null
	if c.begins_with("k"):
		var k := InputEventKey.new()
		k.physical_keycode = n as Key
		return k
	if c.begins_with("m"):
		var m := InputEventMouseButton.new()
		m.button_index = n as MouseButton
		return m
	return null


## A tecla principal da ação (a primeira de teclado ou mouse). As setas continuam como segunda.
static func _event(action: String) -> InputEvent:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey or ev is InputEventMouseButton:
			return ev
	return null


static func _put(action: String, c: String) -> void:
	for a: String in [action, TWINS.get(action, "")]:
		if a == "" or not InputMap.has_action(a):
			continue
		var events := InputMap.action_get_events(a)
		var first := _event(a)
		InputMap.action_erase_events(a)
		InputMap.action_add_event(a, from_code(c))
		for ev in events:
			if ev != first:
				InputMap.action_add_event(a, ev)
	if c == _defaults.get(action, ""):
		changed.erase(action)
	else:
		changed[action] = c


static func _save() -> void:
	if _is_tool():
		return
	var cf := ConfigFile.new()
	for a: String in changed:
		cf.set_value("teclas", a, changed[a])
	cf.save(PATH)


static func _is_tool() -> bool:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--tool="):
			return true
	return false
