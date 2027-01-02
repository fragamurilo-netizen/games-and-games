extends Control
## Base das cenas jogáveis da semana da luta: fala com legenda, fitas de resposta, pavio, barulho da plateia, gente que anda até a
## marca e câmera que enquadra sem ficar embaixo dos botões. Cada cena só diz o que acontece. Tudo anda por `step(delta)`.
##
## No fim emite `finished` com {"k": escolha, "s": capricho 0 a 1, "mark": marca para o recorde, "head": título, "rows": linhas extras}.
signal finished(result: Dictionary)

const Body := preload("res://scripts/ui/gym3d/walk_body.gd")
const Stage := preload("res://scripts/ui/fightweek/week_stage.gd")
const M := ArenaBowl.METER
const RED := Color("#D20A0A")
const PAPER := Color("#ECEAE4")
const INK := Color("#121110")
const PLATE := Color(0.035, 0.036, 0.042, 0.88)
const GREEN := Color("#3CCB7F")
## Teclas das respostas: 1 a 4 no teclado, os quatro botões da face no controle.
const JOYS := [JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_B, JOY_BUTTON_A, JOY_BUTTON_RIGHT_SHOULDER]
const GLYPHS := ["oeste", "norte", "leste", "sul", "r1"]

var view: Control
var stage: Stage
var w: GameWorld
var f: Fighter
var o: Fighter
var b: Bout
var ev: FightEvent
var n := 1 ## tamanho do evento, 0 a 3
var cast := {} ## "me", "op", "host", "coach"...
var art := {} ## o que o painel devolveu: cores, marca, título
var rng := RandomNumberGenerator.new()

var clock := 0.0
var touch := true
var pad := false
## Respostas na tela: [{"k", "t", "tag", "known"}]
var options: Array = []
var options_t := 0.0
var chosen := -1
var fuse := -1.0 ## 1 cheio, 0 queimado, negativo sem pavio
var held := false ## dedo, espaço ou A seguro
var stick := Vector2.ZERO
var mouse := Vector2.ZERO ## quanto o mouse andou desde a última leitura, em pixels
var noise := 0.12 ## barulho da plateia pedido pela cena, 0 a 1
var loud := 0.0 ## o que se ouve agora
var drawing := 0 ## fotos esperando a placa de vídeo terminar o quadro
var meter := true
var said := "" ## legenda
var said_by := ""
var said_side := 0 ## 0 eu, 1 o outro, 2 terceiro
var _said_n := 0.0
var _said_rate := 46.0
var _said_left := 0.0
var _speaker: RefCounted
var _queue: Array = []
var _walks: Array = []
var _cells: Array = []
var _hover := -1
var _down := -1
var _drag := Vector2.INF
var _flash_rate := 0.0
var _hide_bar := false
var _bold := Fonts.cut(900.0, 72.0)
var _mid := Fonts.ui(750, 86)
var _text := Fonts.ui(650, 92)
var _over := false


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP


func begin() -> void:
	rng.seed = hash([w.seed, b.id, get_script().resource_path, w.week])
	_enter()


# --- O que cada cena escreve ------------------------------------------------------------------

func _enter() -> void:
	pass


func _tick(_delta: float) -> void:
	pass


func _chosen(_k: String, _i: int) -> void:
	pass


## O pavio queimou sem resposta.
func _late() -> void:
	pass


func _tap() -> void:
	pass


func _paint(_s: float) -> void:
	pass


# --- Relógio da cena --------------------------------------------------------------------------

func k() -> float:
	return clampf(minf(size.x, size.y) / 600.0, 0.85, 1.9)


func tall() -> bool:
	return size.y > size.x


## Faz `what` daqui a `sec` segundos de cena.
func after(sec: float, what: Callable) -> void:
	_queue.append([clock + sec, what])


func clear_queue() -> void:
	_queue.clear()


func step(delta: float) -> void:
	if _over:
		return
	clock += delta
	var due: Array = []
	for i in range(_queue.size() - 1, -1, -1):
		if clock >= float(_queue[i][0]):
			due.append(_queue.pop_at(i))
	due.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
	for it: Array in due:
		if (it[1] as Callable).is_valid():
			(it[1] as Callable).call()
		if _over:
			return
	_speak(delta)
	_march(delta)
	if not options.is_empty():
		options_t += delta
	_tick(delta)
	if _over:
		return
	_crowd(delta)
	_film(delta)
	_hold_mics()
	queue_redraw()


func close(result: Dictionary) -> void:
	if _over:
		return
	_over = true
	options = []
	said = ""
	_speaker_off()
	for c: RefCounted in cast.values():
		c.will = Vector2.ZERO
	queue_redraw()
	finished.emit(result)


# --- Plateia ----------------------------------------------------------------------------------

func _crowd(delta: float) -> void:
	loud = lerpf(loud, noise, 1.0 - exp(-delta * (6.0 if noise > loud else 1.1)))
	if stage != null and stage.crowd != null:
		stage.crowd.heat = loud
	AudioManager.crowd(loud)
	if _flash_rate > 0.0 and rng.randf() < _flash_rate * delta:
		var power := rng.randf_range(0.35, 1.0)
		view.pop(power)
		AudioManager.play("flash", lerpf(-30.0, -19.0, power), 0.1)


## Uma reação na hora: a plateia sobe e depois volta ao que a cena pede.
func roar(power: float, kind := "") -> void:
	loud = maxf(loud, power)
	if kind != "":
		AudioManager.react(kind, lerpf(-12.0, -2.0, power))


# --- Fala -------------------------------------------------------------------------------------

## Legenda embaixo e a boca de quem fala. `side`: 0 eu, 1 o rival, 2 terceiro. Devolve quanto tempo a fala dura.
func say(who: RefCounted, name: String, text: String, side: int, rate := 46.0) -> float:
	_speaker_off()
	said = text
	said_by = name
	said_side = side
	_said_n = 0.0
	_said_rate = rate
	var long := text.length() / rate
	_said_left = long + clampf(text.length() * 0.022, 0.9, 2.4)
	_speaker = who
	if who != null:
		who.talk = 1.0
	return long


func hush() -> void:
	said = ""
	_speaker_off()


func _speaker_off() -> void:
	if _speaker != null:
		_speaker.talk = 0.0
	_speaker = null


func _speak(delta: float) -> void:
	if said == "":
		return
	_said_n += delta * _said_rate
	_said_left -= delta
	if _said_n >= said.length():
		_speaker_off()


func spoken() -> bool:
	return said == "" or _said_n >= said.length()


# --- Gente ------------------------------------------------------------------------------------

## Anda até `to` (metros), para virado para `face` e chama `done`.
func walk(who: RefCounted, to: Vector2, face: float, pace := 1.25, done := Callable()) -> void:
	_walks = _walks.filter(func(x: Dictionary) -> bool: return x.who != who)
	who.lead = true
	if who.act != "":
		who.perform("")
	_walks.append({"who": who, "to": to, "face": face, "pace": pace, "done": done})


func walking(who: RefCounted) -> bool:
	return _walks.any(func(x: Dictionary) -> bool: return x.who == who)


func _march(delta: float) -> void:
	for i in range(_walks.size() - 1, -1, -1):
		var q: Dictionary = _walks[i]
		var who: RefCounted = q.who
		var gap: Vector2 = (q.to as Vector2) - (who.at as Vector2) / M
		var left := gap.length()
		if left < 0.05:
			who.will = Vector2.ZERO
			who.turn_to(float(q.face), delta, 5.0)
			if absf(angle_difference(who.yaw, float(q.face))) < 0.12:
				_walks.remove_at(i)
				if (q.done as Callable).is_valid():
					(q.done as Callable).call()
			continue
		who.will = gap / left * minf(float(q.pace), 0.35 + left * 1.9) * M


## Microfone sem fio preso à mão direita. `up` de 0 a 1 mostra quando ele está na boca.
func mic_for(who: RefCounted) -> Node3D:
	var n3 := Node3D.new()
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("#1A1B1F")
	dark.roughness = 0.4
	var grey := StandardMaterial3D.new()
	grey.albedo_color = Color("#8C9097")
	grey.roughness = 0.55
	grey.metallic = 0.4
	var stick_ := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = 0.017 * M
	tube.bottom_radius = 0.012 * M
	tube.height = 0.17 * M
	stick_.mesh = tube
	stick_.material_override = dark
	n3.add_child(stick_)
	var ball := MeshInstance3D.new()
	var round_ := SphereMesh.new()
	round_.radius = 0.026 * M
	round_.height = 0.056 * M
	ball.mesh = round_
	ball.material_override = grey
	ball.position.y = 0.10 * M
	n3.add_child(ball)
	view.room.add_child(n3)
	n3.set_meta(&"who", who)
	_mics.append(n3)
	return n3


var _mics: Array = []


func _hold_mics() -> void:
	for n3: Node3D in _mics:
		var who: RefCounted = n3.get_meta(&"who")
		var hand: Vector3 = who.hands[0]
		var lips: Vector3 = who.head + Vector3(who.facing().x, -0.34, who.facing().y) * 0.34 * M * 0.4
		var up := (lips - hand).normalized()
		n3.position = hand + up * 0.02 * M
		n3.basis = Basis(Quaternion(Vector3.UP, up))


func _exit_tree() -> void:
	for n3: Node3D in _mics:
		if is_instance_valid(n3):
			n3.queue_free()


func stand(who: RefCounted, at: Vector2, face: float) -> void:
	_walks = _walks.filter(func(x: Dictionary) -> bool: return x.who != who)
	who.will = Vector2.ZERO
	who.lead = true
	who.place(at * M, face)


# --- Câmera -----------------------------------------------------------------------------------

var _cam := {}


## Enquadra `at` (metros) com a largura e a altura pedidas dentro da parte livre da tela. `dir` aponta do alvo para a câmera.
## `push`: quanto a câmera chega mais perto durante `sec` segundos. `through`: filma por trás da plateia; sem ele, quem está
## entre a lente e o assunto sai da frente.
func frame(at: Vector3, span: Vector2, dir: Vector3, fov := 30.0, area := Rect2(0, 0, 1, 1), cut := true, push := 0.0, sec := 6.0, through := false) -> void:
	var was := {}
	if not cut and not _cam.is_empty():
		was = _cam.duplicate()
		was.erase("from")
	# No ginásio pequeno não há recuo: a câmera fica na frente das cadeiras e abre a lente.
	_cam = {"at": at, "span": span, "dir": dir.normalized(), "fov": fov, "area": area, "push": push, "sec": maxf(0.1, sec), "t": 0.0, "from": was, "mix": 0.0 if not was.is_empty() else 1.0,
		"stop": Stage.PIT - 0.35 if n == 0 and stage != null and stage.crowd != null else 99.0}
	_shoot(was.is_empty())
	if stage != null and stage.crowd != null:
		var eye: Vector3 = _eye(_cam)[0]
		# Os fotógrafos da beira do palco ficam: são eles que fecham a base do quadro.
		stage.crowd.clear(0.0 if through else maxf(0.0, eye.z / M - Stage.PIT - 0.6))


func _eye(c: Dictionary) -> Array:
	var ratio := size.x / maxf(1.0, size.y)
	var area: Rect2 = c.area
	var half := tan(deg_to_rad(float(c.fov)) * 0.5)
	var span: Vector2 = (c.span as Vector2) * (1.0 - float(c.push) * smoothstep(0.0, 1.0, float(c.t) / float(c.sec)))
	var far := maxf(span.y / (area.size.y * 2.0 * half), span.x / (area.size.x * 2.0 * half * ratio))
	var dir: Vector3 = c.dir
	var fov := float(c.fov)
	var room := (float(c.stop) - (c.at as Vector3).z) / maxf(0.05, dir.z)
	if far > room:
		half *= far / room
		far = room
		fov = minf(84.0, rad_to_deg(atan(half)) * 2.0)
	var right := Vector3.UP.cross(dir).normalized()
	var up := dir.cross(right).normalized()
	var mid := area.get_center()
	var shift := right * (0.5 - mid.x) * 2.0 * far * half * ratio + up * (mid.y - 0.5) * 2.0 * far * half
	var to: Vector3 = (c.at as Vector3) + shift
	return [(to + dir * far) * M, to * M, fov]


func _shoot(cut := false) -> void:
	if _cam.is_empty():
		return
	var now := _eye(_cam)
	if float(_cam.mix) < 1.0 and not (_cam.from as Dictionary).is_empty():
		var was := _eye(_cam.from)
		var q := smoothstep(0.0, 1.0, float(_cam.mix))
		now = [(was[0] as Vector3).lerp(now[0], q), (was[1] as Vector3).lerp(now[1], q), lerpf(was[2], now[2], q)]
	view.shot(now[0], now[1], now[2], cut)
	view._shot_w = 1.0


func _film(delta: float) -> void:
	if _cam.is_empty():
		return
	_cam.t = float(_cam.t) + delta
	_cam.mix = minf(1.0, float(_cam.mix) + delta / 0.9)
	_shoot()


## A parte da tela em que o rosto cabe enquanto há respostas: em cima no celular em pé, à direita no PC.
func free_area(choosing := true) -> Rect2:
	if tall():
		return Rect2(0.03, 0.09, 0.94, 0.44) if choosing else Rect2(0.03, 0.14, 0.94, 0.66)
	return Rect2(0.47, 0.06, 0.50, 0.86) if choosing else Rect2(0.08, 0.05, 0.84, 0.74)


# --- Entrada ----------------------------------------------------------------------------------

func offer(rows: Array, burn := -1.0) -> void:
	options = rows
	options_t = 0.0
	chosen = -1
	fuse = 1.0 if burn > 0.0 else -1.0
	_burn = burn
	_hover = -1


var _burn := -1.0


func _take(i: int) -> void:
	if i < 0 or i >= options.size() or chosen >= 0 or options_t < 0.25:
		return
	chosen = i
	fuse = -1.0
	AudioManager.click()
	AudioManager.vibrate(12)
	var row: Dictionary = options[i]
	_chosen(String(row.k), i)


## Queima o pavio. A cena chama no `_tick` quando o tempo conta.
func burn(delta: float) -> void:
	if fuse < 0.0 or _burn <= 0.0 or chosen >= 0:
		return
	fuse = maxf(0.0, fuse - delta / _burn)
	if fuse <= 0.0:
		fuse = -1.0
		chosen = 99
		_late()


func _hit(at: Vector2) -> int:
	for i in _cells.size():
		if (_cells[i] as Rect2).grow(3.0).has_point(at):
			return i
	return -1


func _gui_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch or (e is InputEventMouseButton and e.device != InputEvent.DEVICE_ID_EMULATION and e.button_index == MOUSE_BUTTON_LEFT):
		touch = e is InputEventScreenTouch
		pad = false
		if e.pressed:
			_down = _hit(e.position)
			if _down < 0:
				held = true
				_drag = e.position
				_tap()
		else:
			if _down >= 0 and _hit(e.position) == _down:
				_take(_down)
			_down = -1
			held = false
			_drag = Vector2.INF
			stick = Vector2.ZERO
		accept_event()
	elif e is InputEventScreenDrag or (e is InputEventMouseMotion and e.device != InputEvent.DEVICE_ID_EMULATION):
		if _drag != Vector2.INF:
			stick = ((e.position - _drag) / (110.0 * k())).limit_length(1.0)
		elif e is InputEventMouseMotion:
			_hover = _hit(e.position)
			mouse += e.relative
			touch = false
		accept_event()


func _input(e: InputEvent) -> void:
	if not is_visible_in_tree() or _over or UIManager.has_modal():
		return
	var ate := false
	if e is InputEventKey and not e.echo:
		var code: int = e.physical_keycode if e.physical_keycode != 0 else e.keycode
		var i: int = code - KEY_1
		if e.pressed and i >= 0 and i < options.size():
			touch = false
			pad = false
			_take(i)
			ate = true
		elif e.pressed and not options.is_empty() and code in [KEY_UP, KEY_DOWN]:
			touch = false
			_hover = posmod(_hover + (1 if code == KEY_DOWN else -1), options.size()) if _hover >= 0 else (0 if code == KEY_DOWN else options.size() - 1)
			ate = true
		elif code in [KEY_SPACE, KEY_E, KEY_ENTER, KEY_KP_ENTER]:
			touch = false
			pad = false
			if not options.is_empty():
				if e.pressed and _hover >= 0:
					_take(_hover)
			else:
				held = e.pressed
				if e.pressed:
					_tap()
			ate = true
	elif e is InputEventJoypadButton:
		var i := JOYS.find(e.button_index)
		if i >= 0:
			touch = false
			pad = true
			if not options.is_empty():
				# Com menos de quatro respostas, os botões seguem a ordem X, A, B.
				if e.pressed:
					_take(_slot_of(i))
			elif e.button_index == JOY_BUTTON_A:
				held = e.pressed
				if e.pressed:
					_tap()
			ate = true
	if ate:
		get_viewport().set_input_as_handled()


func _slot_of(joy: int) -> int:
	return joy if joy < options.size() else -1


## Direcional de agora, somando teclado, analógico e arrasto.
func steer() -> Vector2:
	var v := stick
	v.x += float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)) + float(Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_LEFT))
	v.y += float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)) + float(Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_UP))
	var j := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	var q := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	for a: Vector2 in [j, q]:
		if a.length() > 0.18:
			v += a
	return v.limit_length(1.0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		held = false
		stick = Vector2.ZERO
		_drag = Vector2.INF


# --- Desenho ----------------------------------------------------------------------------------

func _draw() -> void:
	var s := k()
	if meter and not _hide_bar:
		_sound_bar(s)
	_paint(s)
	_cells.clear()
	var foot := size.y - (30.0 if tall() else 20.0) * s
	if not options.is_empty():
		foot = _strips(s, foot)
	if said != "":
		_caption(s, foot - 12.0 * s)


## Barulho da plateia: as barras de um medidor de som, no alto.
func _sound_bar(s: float) -> void:
	var bars := 40 if tall() else 56
	var wide := minf(size.x - 40.0 * s, 560.0 * s)
	var x0 := (size.x - wide) * 0.5
	var y := (62.0 if tall() else 22.0) * s
	var step_x := wide / bars
	for i in bars:
		var d := absf(i - (bars - 1) * 0.5) / (bars * 0.5)
		var q := clampf(loud * 1.25 - d * 0.75, 0.0, 1.0) * (0.55 + 0.45 * absf(sin(clock * (7.0 + 3.1 * fposmod(i * 0.37, 1.0)) + i * 1.9)))
		var h := maxf(2.0 * s, 24.0 * s * q)
		draw_rect(Rect2(x0 + i * step_x, y - h * 0.5, step_x * 0.56, h), (RED if q > 0.62 else Color.WHITE) * Color(1, 1, 1, 0.35 + 0.65 * minf(1.0, q * 2.0)))


func _strips(s: float, foot: float) -> float:
	var wide := size.x - 32.0 * s if tall() else minf(size.x * 0.47, 640.0 * s)
	var x := 16.0 * s if tall() else 26.0 * s
	var px := roundi((21.0 if tall() else 20.0) * s)
	var gap := 7.0 * s
	var boxes: Array = []
	var total := 0.0
	for row: Dictionary in options:
		var key := 0.0 if touch else 34.0 * s
		var inner := wide - 30.0 * s - key
		var h := _text.get_multiline_string_size(String(row.t), HORIZONTAL_ALIGNMENT_LEFT, inner, px, 3).y
		var tag := 17.0 * s if String(row.get("tag", "")) != "" else 0.0
		h = maxf((52.0 if touch else 42.0) * s, h + tag + 18.0 * s)
		boxes.append([h, inner, key, tag])
		total += h + gap
	var y := foot - total + gap
	var top := y
	for i in options.size():
		var row: Dictionary = options[i]
		var h: float = boxes[i][0]
		var slide := 1.0 - pow(1.0 - clampf((options_t - 0.05 * i) / 0.20, 0.0, 1.0), 3.0)
		var r := Rect2(x, y, wide, h)
		_cells.append(r)
		var hot := chosen == i or _down == i or (_hover == i and chosen < 0)
		var faded := chosen >= 0 and chosen != i
		var tape := RED if hot else PAPER
		if bool(row.get("off", false)):
			tape = Color("#8D8B85")
		tape.a = 0.28 if faded else 0.97
		TapeBox.paint(get_canvas_item(), r, tape, 6.0 * s, 0.0, 0.0, not faded, Vector2.ZERO, slide)
		if slide > 0.55:
			var ink := Color.WHITE if hot else INK
			ink.a = 0.45 if faded else 1.0
			var at := Vector2(x + 16.0 * s, y + 9.0 * s)
			if not touch:
				var c := Vector2(at.x + 11.0 * s, y + h * 0.5)
				if pad:
					PadIcons.paint(self, GLYPHS[i], c, 27.0 * s)
				else:
					draw_string(_bold, Vector2(at.x, c.y + 8.0 * s), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 22.0 * s, roundi(23.0 * s), ink)
				at.x += boxes[i][2]
			var tag := String(row.get("tag", ""))
			if tag != "":
				var tint := Color(1, 1, 1, 0.85) if hot else Color(INK, 0.62)
				tint.a *= ink.a
				draw_string(_bold, Vector2(at.x, at.y + 12.0 * s), tag.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(15.0 * s), tint)
				if bool(row.get("known", false)):
					var w0 := _bold.get_string_size(tag.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(15.0 * s)).x
					_tick_mark(Vector2(at.x + w0 + 14.0 * s, at.y + 7.0 * s), 6.0 * s, Color("#1E8A4C") if not hot else Color.WHITE)
				at.y += boxes[i][3]
			var th := _text.get_multiline_string_size(String(row.t), HORIZONTAL_ALIGNMENT_LEFT, boxes[i][1], px, 3).y
			var free: float = h - 18.0 * s - boxes[i][3] - th
			draw_multiline_string(_text, Vector2(at.x, at.y + maxf(0.0, free * 0.5) + _text.get_ascent(px)), String(row.t), HORIZONTAL_ALIGNMENT_LEFT, boxes[i][1], px, 3, ink)
		y += h + gap
	if fuse >= 0.0:
		var bar := Rect2(x, top - 12.0 * s, wide, 5.0 * s)
		draw_rect(bar, Color(0, 0, 0, 0.55))
		draw_rect(Rect2(bar.position, Vector2(wide * fuse, bar.size.y)), RED if fuse < 0.35 else Color.WHITE)
		if fuse < 0.35:
			draw_circle(Vector2(x + wide * fuse, bar.get_center().y), (5.0 + 2.0 * sin(clock * 30.0)) * s, Color("#FFC56B"))
		top -= 18.0 * s
	return top


func _tick_mark(at: Vector2, r: float, tint: Color) -> void:
	draw_polyline(PackedVector2Array([at + Vector2(-r, 0), at + Vector2(-r * 0.25, r * 0.7), at + Vector2(r, -r * 0.8)]), tint, maxf(1.5, r * 0.42), true)


## Legenda de transmissão: nome na cor de quem fala e a frase entrando.
func _caption(s: float, foot: float) -> void:
	var wide := size.x - 32.0 * s if tall() else (minf(size.x * 0.47, 640.0 * s) if not options.is_empty() else minf(size.x * 0.62, 780.0 * s))
	var x := 16.0 * s if tall() else (26.0 * s if not options.is_empty() else (size.x - wide) * 0.5)
	var px := roundi((25.0 if tall() else 23.0) * s)
	var inner := wide - 34.0 * s
	var h := _text.get_multiline_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, inner, px, 4).y
	var head := 25.0 * s if said_by != "" else 0.0
	var box := Rect2(x, foot - h - head - 22.0 * s, wide, h + head + 22.0 * s)
	draw_rect(box, PLATE)
	var ink: Color = [art.get("left", RED), art.get("right", Color("#2F6BD8")), Color("#C9C6BC")][said_side]
	while ink.get_luminance() < 0.42:
		ink = ink.lightened(0.15)
	draw_rect(Rect2(box.position, Vector2(5.0 * s, box.size.y)), ink)
	if said_by != "":
		draw_string(_bold, Vector2(x + 20.0 * s, box.position.y + 27.0 * s), said_by.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, inner, roundi(20.0 * s), ink.lightened(0.25))
	draw_multiline_string(_text, Vector2(x + 20.0 * s, box.position.y + 11.0 * s + head + _text.get_ascent(px)), said.left(int(_said_n)), HORIZONTAL_ALIGNMENT_LEFT, inner, px, 4, Color.WHITE)


## Letra grande no meio do quadro: o momento.
func shout(s: float, text: String, t: float, tint := Color.WHITE, high := 0.30, px := 64.0) -> void:
	if t < 0.0 or t > 1.5:
		return
	var a := smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(1.1, 1.5, t))
	var grow := 1.0 + 0.5 * (1.0 - smoothstep(0.0, 0.14, t)) if not AppSettings.reduce_motion else 1.0
	var box := Rect2(size.x * 0.05, size.y * high - px * s, size.x * 0.9, px * 2.0 * s)
	PosterLabel.print_line(self, Rect2(box.position + Vector2(0, 3.0 * s), box.size), text.to_upper(), roundi(px * s * grow), Color(0, 0, 0, 0.55 * a), 110.0, HORIZONTAL_ALIGNMENT_CENTER)
	PosterLabel.print_line(self, box, text.to_upper(), roundi(px * s * grow), Color(tint, a), 110.0, HORIZONTAL_ALIGNMENT_CENTER)
