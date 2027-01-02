extends Control
## As mãos do jogador nos treinos de trocação. São os botões da luta: cada um é um braço ou uma perna, L1 pede técnica,
## L2 baixa o alvo e o direcional escolhe o golpe daquele membro. Quem aprende aqui já sabe lutar.
signal struck(move: String)
signal dodged(side: float)

const DIRS := {KEY_W: Vector2.UP, KEY_A: Vector2.LEFT, KEY_S: Vector2.DOWN, KEY_D: Vector2.RIGHT,
	KEY_UP: Vector2.UP, KEY_LEFT: Vector2.LEFT, KEY_DOWN: Vector2.DOWN, KEY_RIGHT: Vector2.RIGHT}
const KEYS := {KEY_U: "oeste", KEY_I: "norte", KEY_J: "sul", KEY_K: "leste", KEY_Q: "l1", KEY_E: "l2", KEY_SHIFT: "r1", KEY_C: "r1", KEY_SPACE: "r1"}
const PADS := {JOY_BUTTON_X: "oeste", JOY_BUTTON_Y: "norte", JOY_BUTTON_A: "sul", JOY_BUTTON_B: "leste", JOY_BUTTON_LEFT_SHOULDER: "l1", JOY_BUTTON_RIGHT_SHOULDER: "r1"}
const LIMBS := {"oeste": PadMoves.HAND_LEFT, "norte": PadMoves.HAND_RIGHT, "sul": PadMoves.LEG_LEFT, "leste": PadMoves.LEG_RIGHT}
const KEY_NAMES := {"oeste": "U", "norte": "I", "sul": "J", "leste": "K", "l1": "Q", "l2": "E", "r1": "Shift"}
## O golpe do treino para cada membro e intenção da luta (`PadMoves.STRIKES`).
const MAP := {
	"mao_frente": {"rapido": "jab", "frente": "gancho", "tras": "upper_frente", "lado": "gancho", "tecnico": "cotovelo_frente", "tecnico_frente": "cotovelo_frente", "baixo": "jab_corpo", "baixo_frente": "corpo", "passo": "gancho"},
	"mao_tras": {"rapido": "direto", "frente": "overhand", "tras": "upper", "lado": "gancho_tras", "tecnico": "cotovelo", "tecnico_frente": "cotovelo", "baixo": "direto_corpo", "baixo_frente": "corpo_tras", "passo": "overhand"},
	"perna_frente": {"rapido": "chute_frente", "frente": "frontal_frente", "tras": "chute_frente", "lado": "lateral", "tecnico": "alto_frente", "tecnico_frente": "alto_frente", "baixo": "baixo_frente", "baixo_frente": "baixo_frente", "passo": "lateral"},
	"perna_tras": {"rapido": "chute", "frente": "frontal", "tras": "joelho", "lado": "chute", "tecnico": "chute_alto", "tecnico_frente": "chute_alto", "baixo": "chute_baixo", "baixo_frente": "chute_baixo", "passo": "joelho"},
}
const NAMES := {"jab": "Jab", "jab_corpo": "Jab no corpo", "direto": "Direto", "direto_corpo": "Direto no corpo", "gancho": "Gancho", "gancho_tras": "Cruzado",
	"overhand": "Overhand", "upper": "Uppercut", "upper_frente": "Uppercut", "corpo": "Gancho no corpo", "corpo_tras": "Cruzado no corpo", "cotovelo": "Cotovelada", "cotovelo_frente": "Cotovelada",
	"chute": "Chute no corpo", "chute_frente": "Chute no corpo", "chute_alto": "Chute alto", "alto_frente": "Chute alto", "chute_baixo": "Chute baixo", "baixo_frente": "Chute baixo",
	"frontal": "Chute frontal", "frontal_frente": "Chute frontal", "lateral": "Chute lateral", "joelho": "Joelhada", "esquiva": "Esquiva"}
## Nome que cabe dentro do botão.
const SHORT := {"jab_corpo": "Jab", "direto_corpo": "Direto", "corpo": "Gancho", "corpo_tras": "Cruzado", "cotovelo": "Cotovelo", "cotovelo_frente": "Cotovelo", "chute": "Chute", "chute_frente": "Chute",
	"frontal": "Frontal", "frontal_frente": "Frontal", "lateral": "Lateral"}
const BUTTONS := ["oeste", "norte", "sul", "leste"]
const PUSH := 0.5
const RED := Color("#D20A0A")
const INK := Color(0.045, 0.048, 0.056, 0.86)

var stance := 0 ## 0 ortodoxo, 1 canhoto: muda de que lado está a mão da frente
var ahead := 1.0 ## lado da tela em que o alvo está
var touch := true
var pad := false
var live := true
var ask := "" ## golpe pedido agora: o botão e o modificador acendem
var legs := true ## treino só de mãos esconde os chutes
var slips := false ## mostra o botão de sair da linha
var extras := true ## L1 e L2 valem neste treino
## O golpe que ele está aprendendo: o membro, o gesto e o nome. Sai com técnica + para a frente, como na luta.
var own_limb := ""
var own_move := ""
var own_name := ""
var fresh := false ## o último aperto foi esse golpe
var way := Vector2.ZERO
var _held := {}
var _dirs := {}
var _axis := Vector2.ZERO
var _spots := {}
var _finger := {}
var _base := Vector2.ZERO
var _lit := {}
var _bold := Fonts.cut(900.0, 68.0)
var _mid := Fonts.ui(700, 80)


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	resized.connect(_layout)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_VISIBILITY_CHANGED:
		release()


func release() -> void:
	_held.clear()
	_dirs.clear()
	_finger.clear()
	_axis = Vector2.ZERO
	way = Vector2.ZERO
	queue_redraw()


func step(delta: float) -> void:
	for key: String in _lit.keys():
		_lit[key] = float(_lit[key]) - delta
		if float(_lit[key]) <= 0.0:
			_lit.erase(key)
	queue_redraw()


# --- Golpes ----------------------------------------------------------------------------------

## Para onde o direcional aponta, com x positivo na direção do alvo, como na luta.
func toward() -> Vector2:
	return Vector2(way.x * ahead, way.y)


func _mine(button: String, to: Vector2, technique: bool, low: bool) -> bool:
	return own_limb != "" and PadMoves.limb(int(LIMBS[button]), stance) == own_limb and PadMoves.intent(to, technique, low, false) == "tecnico_frente"


func move_of(button: String, to: Vector2, technique: bool, low: bool) -> String:
	if _mine(button, to, technique, low):
		return own_move
	var limb := PadMoves.limb(int(LIMBS[button]), stance)
	return String(MAP[limb][PadMoves.intent(to, technique, low, false)])


func now(button: String) -> String:
	return move_of(button, toward(), _held.has("l1") and extras, _held.has("l2") and extras)


## O nome do golpe que sai agora deste botão.
func title(button: String, brief := false) -> String:
	if _mine(button, toward(), _held.has("l1") and extras, _held.has("l2") and extras):
		return own_name
	var move := now(button)
	return I18n.t(String(SHORT.get(move, NAMES[move]) if brief else NAMES[move]))


## Como pedir um golpe neste aparelho: [modificador ou "", direção ou "", botão].
func recipe(move: String) -> Array:
	if move == "esquiva":
		return ["", "", "r1"]
	if move == "arma":
		for button: String in BUTTONS:
			if PadMoves.limb(int(LIMBS[button]), stance) == own_limb:
				return ["l1", "frente", button]
	for button: String in BUTTONS:
		for plan: Array in [["", ""], ["", "frente"], ["", "tras"], ["l2", ""], ["l2", "frente"], ["l1", ""], ["", "lado"]]:
			var to: Vector2 = {"": Vector2.ZERO, "frente": Vector2.RIGHT, "tras": Vector2.LEFT, "lado": Vector2.UP}[plan[1]]
			if move_of(button, to, plan[0] == "l1", plan[0] == "l2") == move:
				return [plan[0], plan[1], button]
	return ["", "", "oeste"]


func _press(key: String) -> void:
	_held[key] = true
	queue_redraw()
	if not live:
		return
	if key == "r1":
		_dodge()
		return
	if not LIMBS.has(key) or (not legs and PadMoves.is_leg(int(LIMBS[key]))):
		return
	_lit[key] = 0.14
	fresh = _mine(key, toward(), _held.has("l1") and extras, _held.has("l2") and extras)
	struck.emit(now(key))


func _dodge() -> void:
	dodged.emit(signf(way.x) if absf(way.x) > 0.3 else 0.0)


# --- Entrada ---------------------------------------------------------------------------------

func _input(e: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var took := true
	if e is InputEventKey:
		if e.echo:
			return
		var code: int = e.physical_keycode if e.physical_keycode != 0 else e.keycode
		if DIRS.has(code):
			if e.pressed:
				_dirs[code] = true
			else:
				_dirs.erase(code)
			_mix()
		elif KEYS.has(code):
			if e.pressed:
				_press(KEYS[code])
			else:
				_held.erase(KEYS[code])
		else:
			return
		touch = false
		pad = false
	elif e is InputEventJoypadButton:
		var key := String(PADS.get(e.button_index, ""))
		var dpad: int = [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_RIGHT].find(e.button_index)
		if dpad >= 0:
			var code: int = [KEY_W, KEY_A, KEY_S, KEY_D][dpad]
			if e.pressed:
				_dirs[code] = true
			else:
				_dirs.erase(code)
			_mix()
		elif key != "":
			if e.pressed:
				_press(key)
			else:
				_held.erase(key)
		else:
			return
		touch = false
		pad = true
	elif e is InputEventJoypadMotion:
		match e.axis:
			JOY_AXIS_LEFT_X:
				_axis.x = e.axis_value
			JOY_AXIS_LEFT_Y:
				_axis.y = e.axis_value
			JOY_AXIS_TRIGGER_LEFT:
				if e.axis_value > 0.45:
					_held["l2"] = true
				elif e.axis_value < 0.3:
					_held.erase("l2")
			JOY_AXIS_TRIGGER_RIGHT:
				if e.axis_value > 0.6 and not _held.has("r2"):
					_held["r2"] = true
					if live:
						_dodge()
				elif e.axis_value < 0.3:
					_held.erase("r2")
			_:
				took = false
		if took and absf(e.axis_value) > 0.35:
			touch = false
			pad = true
		_mix()
	else:
		return
	if took:
		get_viewport().set_input_as_handled()
	queue_redraw()


func _mix() -> void:
	var v := Vector2.ZERO
	for code: int in _dirs:
		v += DIRS[code]
	if v == Vector2.ZERO and _axis.length() > 0.28:
		v = _axis
	if _finger.values().has("le"):
		return
	way = v.limit_length(1.0)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		touch = true
		pad = false
		if e.pressed:
			_touch(e.index, e.position)
		else:
			_lift(e.index)
		accept_event()
	elif e is InputEventScreenDrag:
		if _finger.get(e.index, "") == "le":
			_steer(e.position)
		accept_event()
	elif e is InputEventMouseButton and e.device != InputEvent.DEVICE_ID_EMULATION and e.button_index == MOUSE_BUTTON_LEFT:
		# No mouse, a placa do golpe também é botão.
		if e.pressed:
			_touch(-1, e.position)
		else:
			_lift(-1)
		accept_event()


func _touch(finger: int, at: Vector2) -> void:
	var best := ""
	var near := INF
	for key: String in _spots:
		var spot: Dictionary = _spots[key]
		var gap := at.distance_to(spot.at) / (float(spot.r) * (1.5 if key == "le" else 1.25))
		if gap < 1.0 and gap < near:
			near = gap
			best = key
	if best == "" and touch and at.x < size.x * 0.45 and at.y > size.y * 0.45 and not _finger.values().has("le"):
		best = "le"
	if best == "":
		return
	_finger[finger] = best
	if best == "le":
		_base = (_spots["le"] as Dictionary).at if at.distance_to((_spots["le"] as Dictionary).at) < float((_spots["le"] as Dictionary).r) * 1.5 else at
		_steer(at)
	else:
		_press(best)


func _steer(at: Vector2) -> void:
	way = ((at - _base) / (float((_spots["le"] as Dictionary).r) * 0.8)).limit_length(1.0)
	queue_redraw()


func _lift(finger: int) -> void:
	if not _finger.has(finger):
		return
	var key := String(_finger[finger])
	_finger.erase(finger)
	if key == "le":
		way = Vector2.ZERO
		_mix()
	else:
		_held.erase(key)
	queue_redraw()


# --- Desenho ---------------------------------------------------------------------------------

func unit() -> float:
	return size.y / 720.0 if size.x > size.y else size.x / 720.0


func _layout() -> void:
	_spots.clear()
	if size.x < 1.0:
		return
	var wide := size.x > size.y
	var u := unit()
	var w := size.x
	var h := size.y
	if not touch:
		queue_redraw()
		return
	var diamond: Vector2
	if wide:
		_spots["le"] = {"at": Vector2(178 * u, h - 170 * u), "r": 104 * u}
		_spots["l2"] = {"at": Vector2(84 * u, h - 346 * u), "r": 50 * u}
		_spots["l1"] = {"at": Vector2(200 * u, h - 366 * u), "r": 50 * u}
		diamond = Vector2(w - 186 * u, h - 186 * u)
		_spots["r1"] = {"at": Vector2(w - 84 * u, h - 376 * u), "r": 50 * u}
	else:
		_spots["l2"] = {"at": Vector2(66 * u, h - 392 * u), "r": 48 * u}
		_spots["l1"] = {"at": Vector2(184 * u, h - 392 * u), "r": 48 * u}
		_spots["r1"] = {"at": Vector2(w - 66 * u, h - 392 * u), "r": 48 * u}
		_spots["le"] = {"at": Vector2(140 * u, h - 190 * u), "r": 104 * u}
		diamond = Vector2(w - 166 * u, h - 190 * u)
	for key: String in BUTTONS:
		if not legs and PadMoves.is_leg(int(LIMBS[key])):
			continue
		var v: Vector2 = {"oeste": Vector2.LEFT, "norte": Vector2.UP, "sul": Vector2.DOWN, "leste": Vector2.RIGHT}[key]
		if not legs:
			v = Vector2(-0.72, 0.0) if key == "oeste" else Vector2(0.72, 0.0)
		_spots[key] = {"at": diamond + v * (98 if wide else 94) * u, "r": (58 if legs else 66) * u}
	if not slips:
		_spots.erase("r1")
	if not extras:
		_spots.erase("l1")
		_spots.erase("l2")
	queue_redraw()


func _draw() -> void:
	if size.x < 1.0:
		return
	if touch != _was_touch:
		_was_touch = touch
		_layout()
	if touch:
		_draw_touch(unit())
	else:
		_draw_keys()


var _was_touch := true


func _wrap(text: String, at: Vector2, r: float, px: int, tint: Color) -> void:
	var rows: Array[String] = [text]
	if text.length() > 8 and " " in text:
		var cut := text.find(" ", text.length() / 2 - 2)
		if cut < 0:
			cut = text.find(" ")
		rows = [text.left(cut), text.substr(cut + 1)]
	for row in rows:
		while _mid.get_string_size(row, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > r * 1.84 and px > 10:
			px -= 1
	for i in rows.size():
		var wide := _mid.get_string_size(rows[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		draw_string(_mid, at + Vector2(-wide * 0.5, px * 0.36 + (i - (rows.size() - 1) * 0.5) * px * 1.02), rows[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)


func _draw_touch(u: float) -> void:
	var want := recipe(ask) if ask != "" else []
	for key: String in _spots:
		var spot: Dictionary = _spots[key]
		var at: Vector2 = spot.at
		var r: float = spot.r
		if key == "le":
			if _finger.values().has("le"):
				at = _base
			draw_circle(at, r, Color(0.05, 0.06, 0.07, 0.40), true, -1.0, true)
			draw_arc(at, r, 0.0, TAU, 48, Color(1, 1, 1, 0.45), 2.0 * u, true)
			draw_circle(at + way * r * 0.55, r * 0.42, Color(1, 1, 1, 0.88 if way != Vector2.ZERO else 0.5), true, -1.0, true)
			if not want.is_empty() and String(want[1]) != "":
				_arrow(at, _screen_way(String(want[1])), r, 15.0 * u, Color.WHITE)
			continue
		var on := _held.has(key) or _lit.has(key)
		var asked: bool = not want.is_empty() and (String(want[0]) == key or String(want[2]) == key)
		draw_circle(at, r, RED if on else INK, true, -1.0, true)
		draw_arc(at, r - 1.5 * u, 0.0, TAU, 44, Color(1, 1, 1, 1.0 if asked else 0.35), (5.0 if asked else 2.0) * u, true)
		var text := ""
		match key:
			"l1":
				text = I18n.t("Técnica")
			"l2":
				text = I18n.t("Baixo")
			"r1":
				text = I18n.t("Esquiva")
			_:
				text = title(key, true)
		_wrap(text.to_upper(), at, r, roundi((20 if LIMBS.has(key) else 18) * u), Color.WHITE)


func _screen_way(name: String) -> Vector2:
	return {"frente": Vector2(ahead, 0), "tras": Vector2(-ahead, 0), "lado": Vector2.UP}.get(name, Vector2.ZERO)


func _arrow(c: Vector2, to: Vector2, r: float, a: float, tint: Color) -> void:
	var tip := c + to * (r - a * 0.2)
	draw_colored_polygon(PackedVector2Array([tip + to * a, tip - to * a * 0.5 + to.orthogonal() * a, tip - to * a * 0.5 - to.orthogonal() * a]), tint)


## No PC e no controle: as placas dos quatro membros com o golpe que sai agora, e os dois modificadores ao lado.
func _draw_keys() -> void:
	var s := clampf(minf(size.x, size.y) / 600.0, 0.85, 1.9)
	var want := recipe(ask) if ask != "" else []
	var wide := 150.0 * s
	var tall := 46.0 * s
	var gap := 8.0 * s
	var keys: Array = BUTTONS.filter(func(b: String) -> bool: return legs or not PadMoves.is_leg(int(LIMBS[b])))
	var mods: Array = (["l2", "l1"] if extras else []) + (["r1"] if slips else [])
	var small := 112.0 * s
	var total := keys.size() * (wide + gap) + mods.size() * (small + gap) + (16 * s if not mods.is_empty() else 0.0) - gap
	var squeeze := minf(1.0, (size.x - 24 * s) / total)
	wide *= squeeze
	small *= squeeze
	var x := (size.x - total * squeeze) * 0.5
	var y := size.y - tall - 22 * s
	_spots.clear()
	for key: String in mods + keys:
		var is_mod := key in mods
		var w := small if is_mod else wide
		var r := Rect2(x, y, w, tall)
		var on := _held.has(key) or _lit.has(key)
		var asked: bool = not want.is_empty() and (String(want[0]) == key or String(want[2]) == key)
		draw_rect(r, RED if on else INK)
		if asked:
			draw_rect(r, Color.WHITE, false, 2.5 * s)
		var cw := _cap(Vector2(r.position.x + 8 * s, r.position.y + (tall - 28 * s) * 0.5), key, s)
		var text := ""
		match key:
			"l1":
				text = I18n.t("Técnica")
			"l2":
				text = I18n.t("Baixo")
			"r1":
				text = I18n.t("Esquiva")
			_:
				text = title(key)
		var room := w - cw - 22 * s
		var px := UfcTv.fit(_mid, text, roundi(19 * s), room)
		draw_string(_mid, Vector2(r.position.x + cw + 15 * s, r.get_center().y + px * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, room, px, Color.WHITE)
		if not is_mod and asked and String(want[1]) != "":
			var c := Vector2(r.get_center().x, y - 20 * s)
			_arrow(c, _screen_way(String(want[1])), 4 * s, 12 * s, Color.WHITE)
		_spots[key] = {"at": r.get_center(), "r": w * 0.42}
		x += w + gap + (16 * s * squeeze if is_mod and key == mods[mods.size() - 1] else 0.0)


## A tampa da tecla ou o botão do controle. Devolve a largura usada.
func _cap(at: Vector2, key: String, s: float) -> float:
	if pad:
		var wide := PadIcons.width(key, 28 * s)
		PadIcons.paint(self, key, at + Vector2(wide * 0.5, 14 * s), 28 * s)
		return wide
	var text := String(KEY_NAMES.get(key, ""))
	var px := roundi(17 * s)
	var w := maxf(28 * s, _mid.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 12 * s)
	draw_rect(Rect2(at, Vector2(w, 28 * s)), Color.WHITE)
	draw_string(_mid, at + Vector2(0, 20 * s), text, HORIZONTAL_ALIGNMENT_CENTER, w, px, Color("#111111"))
	return w


## Desenha o comando de um golpe em outra camada (a fila do técnico): tecla, seta e modificador.
func cue(on: CanvasItem, move: String, c: Vector2, h: float, tint: Color) -> void:
	var r := recipe(move)
	var parts: Array = []
	if String(r[0]) != "":
		parts.append(String(r[0]))
	if String(r[1]) != "":
		parts.append("seta")
	parts.append(String(r[2]))
	var widths: Array = []
	var total := 0.0
	for part: String in parts:
		var w := h * (0.8 if part == "seta" or not LIMBS.has(part) else 1.0)
		if part != "seta" and not touch:
			w = PadIcons.width(part, h) if pad else maxf(h, _mid.get_string_size(String(KEY_NAMES[part]), HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(h * 0.64)).x + h * 0.4)
		widths.append(w)
		total += w + h * 0.14
	total -= h * 0.14
	var x := c.x - total * 0.5
	for i in parts.size():
		var part: String = parts[i]
		var w: float = widths[i]
		var mid := Vector2(x + w * 0.5, c.y)
		if part == "seta":
			var to := _screen_way(String(r[1]))
			var a := h * 0.34
			on.draw_colored_polygon(PackedVector2Array([mid + to * a * 1.2, mid - to * a * 0.6 + to.orthogonal() * a, mid - to * a * 0.6 - to.orthogonal() * a]), tint)
		elif touch:
			if part in ["l1", "l2", "r1"]:
				on.draw_arc(mid, h * 0.34, 0.0, TAU, 20, tint, h * 0.10, true)
				on.draw_circle(mid, h * 0.13, tint, true, -1.0, true)
			else:
				# Losango em miniatura: qual dos quatro botões.
				for key: String in BUTTONS:
					if not legs and PadMoves.is_leg(int(LIMBS[key])):
						continue
					var v: Vector2 = {"oeste": Vector2.LEFT, "norte": Vector2.UP, "sul": Vector2.DOWN, "leste": Vector2.RIGHT}[key]
					on.draw_circle(mid + v * h * 0.27, h * (0.17 if key == part else 0.10), Color(tint, 1.0 if key == part else 0.45), true, -1.0, true)
		elif pad:
			PadIcons.paint(on, part, mid, h)
		else:
			on.draw_rect(Rect2(x, c.y - h * 0.5, w, h), tint)
			on.draw_string(_mid, Vector2(x, c.y + h * 0.24), String(KEY_NAMES[part]), HORIZONTAL_ALIGNMENT_CENTER, w, roundi(h * 0.64), Color("#111111") if tint.get_luminance() > 0.5 else Color.WHITE)
		x += w + h * 0.14
