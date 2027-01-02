extends "res://scripts/ui/gym3d/drill_strike.gd"
## Pera: duas mãos, um ritmo que só aperta. O anel fecha em volta da mão da vez e o soco entra quando ele encosta. Três
## erros e acabou: a marca é de quem aguenta mais tempo no compasso.
const Pear := preload("res://scripts/ui/gym3d/speed_bag.gd")
const Sounds := preload("res://scripts/ui/gym3d/gym_sounds.gd")
const REF := 15000.0
const LIVES := 3
const SLOW := 0.66
const FAST := 0.34
## Folga do acerto para cada lado, em segundos, e a do soco no ponto.
const ROOM := 0.13
const SWEET := 0.050
const LEFT_KEYS := [KEY_U, KEY_A, KEY_LEFT, KEY_J, KEY_F]
const RIGHT_KEYS := [KEY_I, KEY_D, KEY_RIGHT, KEY_K]
const LEFT_PADS := [JOY_BUTTON_X, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_DPAD_LEFT]
const RIGHT_PADS := [JOY_BUTTON_Y, JOY_BUTTON_B, JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_DPAD_RIGHT]
## Mão de cada soco: 0 esquerda, 1 direita.
const WAYS := [[0, 1], [0, 0, 1, 1], [1, 1, 0, 0], [0, 1, 1, 0], [0, 0, 0, 1, 1, 1], [0, 1, 0, 0, 1, 0, 1, 1]]

var pear: Pear
var lives := LIVES
var gap := SLOW
var sweet := 0
var beat := 0.0 ## segundos até o ponto do próximo soco
var notes: Array = []
var best_gap := SLOW
var _ear: Sounds
var _lit := [0.0, 0.0]
var _rest := 0.0
var _heat := 0
var _turn := 0
var _dead := 0.0


func _setup() -> void:
	title = I18n.t("Pera")
	length = 45.0
	left = length
	pause = 9.0
	tires = false
	pear = ctx.gym.pears[0]
	var c: Vector3 = pear.rest_point()
	_way = pear.away
	hero.place(Vector2(c.x, c.z) - _way * 0.60 * M, _way.angle())
	_ear = Sounds.new()
	add_child(_ear)
	_arm(false, false, false)
	hands.live = false
	hands.visible = false
	hands.set_process_input(false)
	hands.mouse_filter = MOUSE_FILTER_IGNORE
	hero.perform("pera", {"beats": [9.0, 9.0]})
	hero.pose()
	pear.fit(hero.head.y - 0.16 * M)
	c = pear.rest_point()
	var tall := size.y > size.x
	var side := _way.orthogonal() * (-1.0 if southpaw() else 1.0)
	var mid := Vector2(hero.at).lerp(Vector2(c.x, c.z), 0.55)
	_aim = Vector3(mid.x, hero.head.y - (0.30 if tall else 0.20) * M, mid.y)
	_eye = view.frame_shot(_aim + (Vector3(side.x, 0.10, side.y) * 1.0 - Vector3(_way.x, 0, _way.y) * 0.72).normalized() * (2.5 if tall else 1.95) * M, _aim, 46.0 if tall else 33.0, [], true)
	_deal()
	beat = 1.2


func _bank() -> Array:
	return [
		{"k": "chain", "n": 40, "t": I18n.t("40 sem errar")},
		{"k": "ponto", "n": 30, "t": I18n.t("30 no ponto")},
		{"k": "ritmo", "n": 1, "t": I18n.t("Chegar ao ritmo máximo")},
		{"k": "limpo", "n": 25, "t": I18n.t("25 segundos sem perder a pera")},
	]


func _deal() -> void:
	while notes.size() < 6:
		var deep := clampi(1 + _turn / 2 + roundi(skill_k()), 1, WAYS.size())
		notes.append_array(WAYS[rng.randi() % deep] if _turn > 0 else WAYS[0])
		_turn += 1


func _hit(side: int) -> void:
	if not on or over or _rest > 0.0:
		return
	_lit[side] = 0.16
	var off := absf(beat)
	if off > ROOM and beat > 0.0:
		# Muito cedo só vale como erro se a pessoa realmente antecipou o soco da vez.
		if beat < gap * 0.55:
			_lose()
		return
	if side != int(notes[0]):
		_lose()
		return
	_land_on(side, off <= SWEET)


func _land_on(side: int, clean: bool) -> void:
	notes.pop_front()
	_deal()
	landed += 1
	idle = 0.0
	_heat += 1
	var tempo := clampf((SLOW - gap) / (SLOW - FAST), 0.0, 1.0)
	_gain((46.0 if clean else 27.0) * (1.0 + 0.9 * tempo) * mult())
	_grow(1)
	if clean:
		sweet += 1
		_score_goal("ponto", 1)
	# O próximo ponto conta do compasso, não do dedo: quem bate adiantado não empurra a música.
	beat += gap
	if _heat % 6 == 0:
		gap = maxf(FAST, gap * 0.945)
		best_gap = minf(best_gap, gap)
		if gap <= FAST + 0.001:
			_score_goal("ritmo", 1)
	pear.gap = gap
	pear.punch(1.0, 1.0 if side == 1 else -1.0)
	(hero.act_data.beats as Array)[0 if side == 1 else 1] = 0.0
	_ear.hit("pera", -5.0 if clean else -8.0, 0.86)
	AudioManager.play("contato_couro", -11.0 if clean else -15.0, 0.05)
	AudioManager.vibrate(12 if clean else 7)
	view.kick_camera(0.05)
	if clean and sweet % 10 == 0:
		_pop(I18n.t("No ponto"), true, pear.rest_point() + Vector3(0, 0.34 * M, 0))


func _lose() -> void:
	lives -= 1
	_heat = 0
	_drop(I18n.t("Perdeu o ritmo"))
	_pop(I18n.t("Errou"), false, pear.rest_point() + Vector3(0, 0.34 * M, 0))
	AudioManager.play("resvala", -8.0, 0.1)
	AudioManager.vibrate(40)
	view.kick_camera(0.2)
	pear.punch(0.45, 1.0 if rng.randf() > 0.5 else -1.0)
	gap = minf(SLOW, gap * 1.16)
	_rest = 0.85
	beat = 0.85 + gap
	for g: Dictionary in goals:
		if String(g.k) == "limpo" and not bool(g.won):
			g.now = 0
	_dead = length - left
	if lives <= 0:
		stop()


func _run(delta: float) -> void:
	_clock += delta
	_rest = maxf(0.0, _rest - delta)
	beat -= delta
	if beat < -ROOM:
		_lose()
	_score_goal("limpo", int(length - left - _dead), false)
	hero.tired = clampf(0.15 + (length - left) / length * 0.7, 0.0, 0.85)
	_tick_view(delta)


func _tick_view(delta: float) -> void:
	_shown = lerpf(_shown, points, 1.0 - exp(-delta * 12.0))
	_pump = maxf(0.0, _pump - delta * 3.2)
	for i in 2:
		_lit[i] = maxf(0.0, float(_lit[i]) - delta)
		(hero.act_data.beats as Array)[i] = float((hero.act_data.beats as Array)[i]) + delta / maxf(0.2, gap)
	for p: Dictionary in _pops.duplicate():
		p.t = float(p.t) - delta
		if float(p.t) <= 0.0:
			_pops.erase(p)
	for i in pear.tick(delta):
		_ear.hit("pera", -13.0, 1.18 + 0.10 * (i % 2))
	hero.act_data["ball"] = pear.rest_point()
	_breathe(delta)


func step(delta: float) -> void:
	super.step(delta)
	if not on and not over:
		pear.tick(delta)
		hero.act_data["ball"] = pear.rest_point()


func stop() -> void:
	super.stop()
	if lives <= 0:
		flash(I18n.t("Acabou"), false)


# --- Entrada ---------------------------------------------------------------------------------

func _gui_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		touch = true
		if e.pressed:
			_hit(0 if e.position.x < size.x * 0.5 else 1)
		accept_event()
	elif e is InputEventMouseButton and e.device != InputEvent.DEVICE_ID_EMULATION and e.pressed and e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		touch = false
		pad = false
		_hit(0 if e.button_index == MOUSE_BUTTON_LEFT else 1)
		accept_event()


func _input(e: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var side := -1
	if e is InputEventKey and not e.echo:
		var code: int = e.physical_keycode if e.physical_keycode != 0 else e.keycode
		side = 0 if code in LEFT_KEYS else (1 if code in RIGHT_KEYS else -1)
		if side >= 0:
			touch = false
			pad = false
	elif e is InputEventJoypadButton:
		side = 0 if e.button_index in LEFT_PADS else (1 if e.button_index in RIGHT_PADS else -1)
		if side >= 0:
			touch = false
			pad = true
	if side < 0:
		return
	if e.pressed:
		_hit(side)
	get_viewport().set_input_as_handled()


func bot(_at: float) -> void:
	if _rest <= 0.0 and beat < 0.03:
		_hit(int(notes[0]))


func _parts() -> Array:
	return [[I18n.t("Resistência"), clampf(landed / 75.0, 0.0, 1.0), 0.45], [I18n.t("No ponto"), float(sweet) / maxf(1.0, landed), 0.35], [I18n.t("Ritmo"), clampf((SLOW - best_gap) / (SLOW - FAST), 0.0, 1.0), 0.20]]


# --- Desenho ---------------------------------------------------------------------------------

func _paint(s: float) -> void:
	_board(s)
	var tall := size.y > size.x
	var r := (62.0 if tall else 46.0) * s
	var y := size.y - (150.0 if tall else 84.0) * s
	var apart := (size.x * 0.29 if touch else 130.0 * s)
	for side in 2:
		var c := Vector2(size.x * 0.5 + (apart if side == 1 else -apart), y)
		var lit := float(_lit[side]) > 0.0
		draw_circle(c, r, RED if lit else Color(INK, 0.9), true, -1.0, true)
		draw_arc(c, r, 0.0, TAU, 56, Color(1, 1, 1, 0.9), 3.0 * s, true)
		if touch:
			_fist(c, r * 0.52, side, Color.WHITE)
		elif pad:
			PadIcons.paint(self, "oeste" if side == 0 else "norte", c, r * 0.9)
		else:
			draw_string(_bold, c + Vector2(-r, r * 0.34), "U" if side == 0 else "I", HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, roundi(r * 0.95), Color.WHITE)
	# Os anéis que vêm: o da vez fecha no botão; os seguintes ficam mais largos e mais apagados.
	var at := beat
	for i in mini(4, notes.size()):
		var side := int(notes[i])
		var c := Vector2(size.x * 0.5 + (apart if side == 1 else -apart), y)
		var far := clampf(at / 1.25, 0.0, 1.0)
		if far < 1.0 and on and not over:
			var ring := r * (1.0 + 1.9 * far)
			var near := absf(at) <= ROOM
			draw_arc(c, ring, 0.0, TAU, 64, Color(RED if near and i == 0 else Color.WHITE, (1.0 - far) * (1.0 if i == 0 else 0.55)), (6.5 if i == 0 else 3.5) * s, true)
		at += gap
	# Vidas.
	for i in LIVES:
		var box := Rect2(size.x * 0.5 - (LIVES * 22.0 - 6.0) * 0.5 * s + i * 22.0 * s, y + r + 12 * s, 16 * s, 16 * s)
		draw_rect(box, Color.WHITE if i < lives else Color(0, 0, 0, 0.45))
	_floaters(s)


## Punho visto de frente, para quem joga no dedo.
func _fist(c: Vector2, r: float, side: int, tint: Color) -> void:
	var flip := 1.0 if side == 1 else -1.0
	for i in 4:
		var x := c.x + (i - 1.5) * r * 0.46 * flip
		draw_rect(Rect2(x - r * 0.21, c.y - r * 0.55, r * 0.42, r * 0.72), tint)
	draw_rect(Rect2(c.x - r * 0.90, c.y + r * 0.22, r * 1.80, r * 0.42), tint)
	draw_rect(Rect2(c.x - r * 0.62 + (0.0 if flip < 0.0 else r * 0.1), c.y + r * 0.08, r * 1.1, r * 0.22), Color(tint.darkened(0.35), tint.a))
