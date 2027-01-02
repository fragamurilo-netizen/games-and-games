class_name ReplayDeck
extends Control
## O replay na mão do jogador, aberto pela pausa: toca, volta, adianta, passa quadro a quadro, muda a velocidade e
## leva a câmera para onde quiser. Tem duas fitas, trocadas na hora: `replay`, os últimos segundos da luta, e
## `lances`, os melhores momentos da luta inteira, que passam sozinhos com os cortes da transmissão.
## Nada roda de novo no motor. Os quadros vêm de `FightTape` e a imagem é a da própria luta, emprestada enquanto o
## replay está aberto. Ao sair, `state_keep.gd` devolve a luta ao ponto exato em que ela parou.
##
## Quem abre passa `stage` (o palco), `display` (o Control com a imagem), `mode` e, se quiser, `under` (o que some
## enquanto o replay está na tela).

const Keep := preload("res://scripts/ui/fight2d/state_keep.gd")
const RATES: Array[float] = [0.1, 0.25, 0.5, 1.0, 2.0]
const RATE_WORDS := ["0,1×", "0,25×", "0,5×", "1×", "2×"]
const NORMAL := 3
## Segundos antes do fim em que o replay abre.
const BACK := 8.0
## Velocidade de voltar e adiantar com o botão seguro, e até onde o gatilho do controle leva.
const WIND := 2.5
const WIND_PAD := 5.0
## Quanto antes do contato a fita para quando se pula de um lance para outro.
const RUN_UP := 1.1
const FRAME := 1.0 / 30.0
const FOV := 30.0

## Câmeras em volume: `yaw` em radianos (0 é o lado da transmissão), `pitch` em graus e `near` é o quanto fecha.
## `behind` acompanha as costas de um dos dois. A primeira deixa a escolha com a direção de TV.
const CAMERAS := [
	{"name": "TV"},
	{"name": "De lado", "yaw": 0.0, "pitch": 7.0, "near": 1.0},
	{"name": "De perto", "yaw": 0.35, "pitch": 5.0, "near": 0.8},
	{"name": "Rente à lona", "yaw": -0.45, "pitch": -2.0, "near": 0.9},
	{"name": "De cima", "yaw": 0.0, "pitch": 78.0, "near": 1.0},
	{"name": "Outro lado", "yaw": PI, "pitch": 7.0, "near": 1.0},
	{"name": "Atrás do vermelho", "behind": 0, "pitch": 14.0, "near": 0.8},
	{"name": "Atrás do azul", "behind": 1, "pitch": 14.0, "near": 0.8},
]
const FREE := 8
## Na vista de lado a lente só abre, fecha ou passa para o outro lado do octógono.
const FLAT := [["TV", "aberta", false], ["De perto", "rosto", false], ["Outro lado", "aberta", true]]

var stage: FightStage2D
var display: Control
var view: FightView3D
var tape: FightTape
var mode := "replay"
var under: CanvasItem

var clock := 0.0
var playing := true
var rate := NORMAL
var camera := 0
## Quem a câmera segue: -1 os dois.
var target := -1
var play := 0

## Round e relógio do quadro na tela.
var _bell := [0, ""]
var _from := 0.0
var _to := 0.0
## Direção de TV dos melhores momentos: as tomadas do lance e a que está no ar.
var _takes: Array = []
var _take := 0
var _froze := 0.0
var _directed := false
var _wind := 0.0
var _keys := {}
var _swap := 0
var _mirror := 0.0
var _shown_at := -1.0
var _heard := 0.0

var _yaw := 0.0
var _pitch := 0.12
var _near := 1.0
var _behind := -1
var _look := Vector3.ZERO
var _dist := 0.0
var _cut := true
## Parte da altura que os comandos tapam (-1: ainda não medida).
var _cover := -1.0

var _keep := Keep.new()
var _home: Node
var _seat := 0
var _edges := []
## O palco e a vista andavam sozinhos? No intervalo entre os rounds, sim.
var _ran := [false, false]
var _stepped := false
var _done := false
var _touches := {}
var _pinch := 0.0
var _moved := 0.0
var _dragging := false
var _hud := Control.new()
var _foot: Foot
var _bar: Bar
var _head: Head
var _big: TapeKey
var _options: Array[KeyHint] = []
## Tudo numa linha só, no PC. Se as legendas não couberem (língua comprida, janela menor), elas descem para outra.
var _line: HBoxContainer
var _stacked := false


static func can_replay(s: FightStage2D) -> bool:
	return s != null and s.tape.length() > 1.0


static func can_show(s: FightStage2D) -> bool:
	if s == null:
		return false
	s.tape.settle()
	return not s.tape.plays.is_empty()


static func open(spec: Dictionary) -> ReplayDeck:
	var d := ReplayDeck.new()
	d.stage = spec.stage
	d.display = spec.display
	d.view = d.display as FightView3D
	d.tape = d.stage.tape
	d.mode = spec.get("mode", "replay")
	d.under = spec.get("under")
	d.name = "Replay"
	var turn := d.display.get_global_transform().get_rotation()
	UIManager.show_cover(d)
	if absf(turn) > 0.1:
		# A luta deitada num celular em pé leva o replay junto.
		var room := d.get_viewport_rect().size
		d.set_anchors_preset(Control.PRESET_TOP_LEFT)
		d.rotation = PI * 0.5
		d.position = Vector2(room.x, 0.0)
		d.size = Vector2(room.y, room.x)
	return d


## As duas linhas da pausa. `picture` devolve a imagem da luta na hora do toque (um ajuste pode ter trocado a vista).
static func lines(s: FightStage2D, picture: Callable) -> Array:
	var out: Array = []
	if can_replay(s):
		out.append({"key": "replay", "title": I18n.t("Replay"), "stay": _call_up.bind(s, picture, "replay")})
	if can_show(s):
		out.append({"key": "lances", "title": I18n.t("Melhores momentos"), "stay": _call_up.bind(s, picture, "lances")})
	return out


static func _call_up(s: FightStage2D, picture: Callable, which: String) -> void:
	open({"stage": s, "display": picture.call(), "mode": which, "under": UIManager.top_modal()})


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true


func _ready() -> void:
	tape.settle()
	_keep.take([stage, view] if view != null else [stage])
	_borrow()
	_build()
	resized.connect(func():
		_stacked = false
		_build.call_deferred())
	_load(mode)


# --- A imagem emprestada ---------------------------------------------------------------------------

func _borrow() -> void:
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(black)
	_home = display.get_parent()
	_seat = display.get_index()
	_edges = [display.anchor_left, display.anchor_top, display.anchor_right, display.anchor_bottom,
		display.offset_left, display.offset_top, display.offset_right, display.offset_bottom, display.custom_minimum_size]
	_home.remove_child(display)
	add_child(display)
	display.custom_minimum_size = Vector2.ZERO
	display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if under != null:
		under.visible = false
	# O que só vale ao vivo sai de cena: o golpe em curso, a fila, o intervalo e as legendas.
	stage._act = {}
	stage._queue = []
	stage._between = false
	stage._medical_side = -1
	stage._ann = -1.0
	stage._wipe = 0.0
	stage._caption_t = 0.0
	stage._flash = 0.0
	stage._focus = -1
	_ran = [stage.is_processing(), view != null and view.is_processing()]
	stage.set_process(false)
	if view != null:
		view.deck_lens = _lens
		view._archive_camera = 0
		view.play_motion(true)


func _return() -> void:
	if _done:
		return
	_done = true
	set_process(false)
	tape.rest()
	if not is_instance_valid(display) or not is_instance_valid(stage):
		return
	_keep.give_back()
	if view != null:
		view.deck_lens = Callable()
		view._cam.v_offset = 0.0
		view.set_process(false)
	remove_child(display)
	if is_instance_valid(_home):
		_home.add_child(display)
		_home.move_child(display, mini(_seat, _home.get_child_count() - 1))
	for i in 4:
		display.set_anchor(i, _edges[i], false, false)
	for i in 4:
		display.set_offset(i, _edges[4 + i])
	display.custom_minimum_size = _edges[8]
	if is_instance_valid(under):
		under.visible = true
	# O rosto machucado mora em textura: sai da página que valia na pausa.
	for i in 2:
		var r: Rig2D = stage.rigs[i]
		if r.harm != null and not (stage._harm_page[i] as Array).is_empty():
			r.harm.read(stage._harm_page[i])
	if view != null and view.is_visible_in_tree():
		# Um quadro sem tempo nenhum veste os corpos com a pose da luta parada; o que ele mexer volta de novo.
		view._process(0.0)
		_keep.give_back()
		view.deck_lens = Callable()
	if view != null:
		view.play_motion(_ran[1])
	stage.set_process(_ran[0])
	stage.queue_redraw()


func leave() -> void:
	if _done:
		return
	_return()
	if UIManager.top_modal() == get_parent():
		UIManager.close_modal()


func step_back() -> bool:
	leave()
	return true


func _exit_tree() -> void:
	if not _done and is_instance_valid(stage):
		_done = true
		_keep.give_back()


# --- As fitas ------------------------------------------------------------------------------------

func _load(which: String) -> void:
	mode = which
	_wind = 0.0
	if mode == "lances":
		_open_play(clampi(play, 0, tape.plays.size() - 1))
	else:
		_from = tape.first()
		_to = tape.last()
		_directed = false
		_seek(maxf(_from, _to - BACK))
	playing = true
	_refresh()


func _open_play(i: int, tail := false) -> void:
	play = i
	var item: Dictionary = tape.plays[i]
	_from = item.start
	_to = item.finish
	var best := true
	for other: Dictionary in tape.plays:
		best = best and float(other.score) <= float(item.score)
	_takes = ReplayPlan.angles(item, i, 2 if best else 1, 1.0, view != null)
	_take = 0
	_directed = not tail
	_froze = 0.0
	_seek(_to if tail else float(_takes[0][0]), false)


## Vai direto a um ponto da fita. À mão, a direção de TV larga o lance: a partir dali vale a fita corrida.
func _seek(at: float, by_hand := true) -> void:
	if by_hand:
		_directed = false
	if absf(at - clock) > 0.4:
		_cut = true
		_swap = 1 - _swap
	clock = clampf(at, _from, _to)
	_heard = clock


func _now_rate() -> float:
	return _wind if _wind != 0.0 else (RATES[rate] if playing else 0.0)


func _advance(delta: float) -> void:
	var pace := _now_rate()
	if pace == 0.0:
		return
	var was := clock
	if _directed and _wind == 0.0:
		_direct(delta * pace)
	else:
		_directed = false
		clock += pace * delta
		if clock > _to:
			_ran_out(1)
		elif clock < _from:
			_ran_out(-1)
	if _wind == 0.0 and clock > was and clock - was < 0.2:
		_sound_out(was, clock, clampf(1.0 - (clock - was) / delta, 0.0, 1.0))
	_heard = clock


func _direct(delta: float) -> void:
	var take: Array = _takes[_take]
	var info: Dictionary = take[6]
	var want := clock + delta * ReplayPlan.speed(take, clock)
	var still := float(info.get("freeze", 0.0))
	var hit := float(take[3])
	if still > 0.0 and hit >= clock and want > hit and _froze < still:
		# A imagem para no contato e só a câmera anda em volta dos dois.
		_froze += delta
		want = maxf(clock, hit - 0.0001)
	clock = want
	if clock < float(take[1]):
		return
	if _take + 1 < _takes.size():
		_take += 1
		_froze = 0.0
		_cut = camera == 0
		_swap = 1 - _swap
		clock = float(_takes[_take][0])
	else:
		_ran_out(1)


## Fim da fita. Nos melhores momentos entra o lance vizinho; no replay a imagem para no último quadro.
func _ran_out(way: int) -> void:
	if mode == "lances" and play + way >= 0 and play + way < tape.plays.size():
		_open_play(play + way, way < 0)
		return
	clock = _to if way > 0 else _from
	_directed = false
	if _wind == 0.0:
		playing = false
		_refresh()


func _sound_out(from: float, to: float, slow: float) -> void:
	var list: Array = tape.plays[play].sounds if mode == "lances" else tape.sounds
	for s: Dictionary in list:
		if float(s.at) > from and float(s.at) <= to:
			var beat: Dictionary = (s.beat as Dictionary).duplicate()
			beat["slow"] = slow
			Sfx.fight(s.key, float(s.db) - 2.0 + 2.5 * slow, 0.0, beat)


## O lance da vez: o mais perto do quadro na tela, se ele ainda estiver acontecendo.
func beat_now() -> Dictionary:
	if mode == "lances":
		return tape.plays[play].beat
	var best := {}
	var near := 1.5
	for m: Array in tape.marks:
		var off := float(m[0]) - clock
		if off < 1.1 and off > -1.5 and absf(off) < near:
			near = absf(off)
			best = m[2]
	return best


# --- A tela ----------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _done or stage.size.x < 4.0:
		return
	_stick(delta)
	_advance(delta)
	_film(delta)
	_bar.queue_redraw()
	_head.queue_redraw()


func _film(delta: float) -> void:
	var two := tape.pair(clock)
	var a: Dictionary = two[0]
	var b: Dictionary = two[1]
	_bell = b.bell
	var take: Array
	if _directed:
		take = _takes[_take].duplicate()
		if camera > 0 and view == null:
			take[5] = FLAT[camera][1]
	else:
		var m := beat_now()
		take = [_from, _to, 1.0, -1.0, false, "aberta" if view != null else String(FLAT[camera][1]), ReplayPlan.details(m, 0) if not m.is_empty() else {"side": 0}]
	# Duas tomadas iguais: trocar de uma para a outra é o corte que a vista 3D entende.
	stage.replay = {"deck": true, "frames": [], "win": [take, take], "take": _swap, "t": clock - float(take[0]), "froze": _froze}
	if clock != _shown_at or _cut:
		stage.st = (a.st as Dictionary).duplicate()
		stage._ended = a.over
		var span := float(b.reel) - float(a.reel)
		var flip: bool = view == null and FLAT[camera][2]
		if flip and _cut:
			_mirror = (float(a.x[0]) + float(a.x[1])) * 0.5
		stage._apply_frame(a, b if span > 0.0001 else {}, clampf((clock - float(a.reel)) / span, 0.0, 1.0) if span > 0.0001 else 0.0, flip, _mirror)
		_shown_at = clock
	_make_room(delta)
	stage._time += delta * 0.3
	stage._camera(delta, _cut)
	stage.queue_redraw()
	if view != null:
		if _cut:
			view._snap = true
	else:
		_cut = false


## Os comandos cobrem o pé da imagem. A lente desce um pouco, e a dupla sobe para a parte livre; no corte da direção de
## TV, metade disso, para não perder a cabeça de ninguém no plano fechado.
func _make_room(delta: float) -> void:
	if view == null:
		return
	var goal := clampf((_foot.get_combined_minimum_size().y - 24.0) / maxf(1.0, size.y), 0.0, 0.42) if _hud.visible else 0.0
	_cover = goal if _cover < 0.0 else lerpf(_cover, goal, 1.0 - exp(-9.0 * delta))
	var half := tan(deg_to_rad(view._cam.fov * 0.5))
	var drop := _cover * half * view._cam_pos.distance_to(view._cam_look) * (0.5 if camera == 0 else 1.0)
	# Rente à lona não há para onde descer: por baixo dela se veria o lado de dentro do palco.
	view._cam.v_offset = -clampf(view._cam_pos.y - 0.5, 0.0, drop)


## A câmera de mão. Devolve falso quando a vez é da direção de TV.
func _lens(delta: float, hard: bool) -> bool:
	var cut := _cut or hard
	_cut = false
	if camera == 0:
		_dist = 0.0
		return false
	var figs: Array = view._figs
	if figs.size() != 2 or not figs[0].has("frame_head") or not figs[1].has("frame_head"):
		return false
	cut = cut or _dist <= 0.0
	var ease := 1.0 if cut else 1.0 - exp(-7.0 * delta)
	if _behind >= 0:
		var away: Vector3 = (figs[_behind].frame_hip - figs[1 - _behind].frame_hip) * Vector3(1, 0, 1)
		if away.length() > 0.6:
			_yaw = lerp_angle(_yaw, atan2(away.x, away.z) + 0.42, 1.0 if cut else 1.0 - exp(-3.0 * delta))
	var axis := Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), cos(_yaw) * cos(_pitch))
	var right := Vector3(cos(_yaw), 0.0, -sin(_yaw))
	var up := axis.cross(right)
	var aspect := maxf(0.4, float(view._vp.size.x) / maxf(1.0, float(view._vp.size.y)))
	var half := tan(deg_to_rad(FOV * 0.5))
	var at: Vector3
	var dist: float
	if target in [0, 1]:
		var f: Dictionary = figs[target]
		var h := float(f.rig.height_k)
		at = (f.frame_head as Vector3).lerp(f.frame_hip, 0.45)
		dist = maxf(5.2 * h / (2.0 * half * (1.0 - _cover)), 3.6 * h / (2.0 * half * aspect))
	else:
		at = (figs[0].frame_hip + figs[1].frame_hip) * 0.5
		at.y = maxf(1.4, (maxf((figs[0].frame_head as Vector3).y, (figs[1].frame_head as Vector3).y) + 0.5) * 0.5)
		dist = ReplayCamera._fit(figs, at, axis, right, up, half * (1.0 - _cover), aspect / (1.0 - _cover)) * 1.1
	_look = _look.lerp(at, ease)
	_dist = lerpf(_dist, maxf(2.4, dist * _near), ease)
	view._cam.fov = FOV
	view._cam_look = _look
	var eye := _look + axis * _dist
	eye.y = maxf(eye.y, 0.5)
	view._cam_pos = view._above_crowd(eye)
	view._live_distance = _dist
	return true


## Girar e aproximar largam a câmera pronta no ponto em que ela está.
func orbit(by: Vector2) -> void:
	if view == null:
		return
	_take_lens()
	_yaw = wrapf(_yaw - by.x, -PI, PI)
	_pitch = clampf(_pitch + by.y, deg_to_rad(-4.0), deg_to_rad(86.0))


func zoom(by: float) -> void:
	if view == null:
		return
	_take_lens()
	_near = clampf(_near * by, 0.28, 2.4)


func _take_lens() -> void:
	if camera == FREE:
		return
	if camera == 0:
		var way := view._cam_pos - view._cam_look
		_yaw = atan2(way.x, way.z)
		_pitch = clampf(asin(clampf(way.normalized().y, -1.0, 1.0)), deg_to_rad(-4.0), deg_to_rad(86.0))
		_near = 1.0
	_behind = -1
	camera = FREE
	_refresh()


func set_camera(i: int) -> void:
	if view == null:
		camera = posmod(i, FLAT.size())
		_cut = true
		_refresh()
		return
	camera = posmod(i, CAMERAS.size())
	if camera == 0:
		target = -1
	var c: Dictionary = CAMERAS[camera]
	_behind = int(c.get("behind", -1))
	_yaw = float(c.get("yaw", 0.0))
	_pitch = deg_to_rad(float(c.get("pitch", 7.0)))
	_near = float(c.get("near", 1.0))
	_cut = true
	_swap = 1 - _swap
	_refresh()


func set_target(i: int) -> void:
	if view == null:
		return
	if camera == 0:
		set_camera(1)
	target = posmod(i + 1, 3) - 1
	_refresh()


# --- Comandos --------------------------------------------------------------------------------------

func toggle() -> void:
	playing = not playing
	if playing and clock >= _to - 0.001:
		if mode == "lances":
			_open_play(0)
		else:
			_seek(maxf(_from, _to - BACK))
	_refresh()


func set_rate(i: int) -> void:
	rate = clampi(i, 0, RATES.size() - 1)
	_refresh()


func step_frame(way: int) -> void:
	playing = false
	# Um passo anda sempre um quadro de TV, também onde a fita guardou mais amostras.
	_seek(clock + FRAME * way)
	_refresh()


## Lance anterior ou próximo.
func jump(way: int) -> void:
	if mode == "lances":
		var i := play + way
		if way < 0 and clock - _from > 1.6:
			i = play
		if i >= 0 and i < tape.plays.size():
			_open_play(i)
			playing = true
			_refresh()
		return
	var goal := _to if way > 0 else _from
	for m: Array in tape.marks:
		var at := float(m[0]) - RUN_UP
		if float(m[1]) < FightTape.WORTH:
			continue
		if way > 0 and at > clock + 0.05:
			goal = at
			break
		if way < 0 and at < clock - 0.6:
			goal = at
	_seek(goal)


func wind(way: float) -> void:
	_wind = way
	_refresh()


func swap_mode() -> void:
	if mode == "lances":
		_load("replay")
	elif not tape.plays.is_empty():
		_load("lances")


func show_hud(on: bool) -> void:
	_hud.visible = on


func _stick(delta: float) -> void:
	if Input.get_connected_joypads().is_empty():
		return
	var turn := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if turn.length() > 0.18:
		orbit(Vector2(turn.x, turn.y) * delta * 2.4)
	var close := Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
	if absf(close) > 0.2:
		zoom(exp(close * delta * 1.6))
	var pull := Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) - Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT)
	if absf(pull) > 0.08:
		_wind = signf(pull) * lerpf(0.3, WIND_PAD, pull * pull)
		_stepped = true
	elif _stepped:
		_stepped = false
		_wind = 0.0


func _input(event: InputEvent) -> void:
	if _done or UIManager.top_modal() != get_parent():
		return
	if event is InputEventScreenTouch:
		_touch(event)
		return
	if event is InputEventScreenDrag:
		_spread(event)
		return
	if event is InputEventJoypadButton:
		if event.pressed:
			_button(event.button_index)
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadMotion:
		# Os eixos são lidos a cada quadro: o direcional analógico não pode passar de botão em botão.
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and not event.is_command_or_control_pressed() and not event.alt_pressed:
		if _key(event):
			get_viewport().set_input_as_handled()


func _button(b: JoyButton) -> void:
	match b:
		JOY_BUTTON_A: toggle()
		JOY_BUTTON_B, JOY_BUTTON_START: leave()
		JOY_BUTTON_X: set_target(target + 1)
		JOY_BUTTON_Y: set_camera(camera + 1)
		JOY_BUTTON_LEFT_SHOULDER: jump(-1)
		JOY_BUTTON_RIGHT_SHOULDER: jump(1)
		JOY_BUTTON_DPAD_LEFT: step_frame(-1)
		JOY_BUTTON_DPAD_RIGHT: step_frame(1)
		JOY_BUTTON_DPAD_UP: set_rate(rate + 1)
		JOY_BUTTON_DPAD_DOWN: set_rate(rate - 1)
		JOY_BUTTON_BACK: swap_mode()
		JOY_BUTTON_RIGHT_STICK: show_hud(not _hud.visible)


func _key(event: InputEventKey) -> bool:
	var k := event.keycode
	if k in [KEY_LEFT, KEY_RIGHT]:
		if event.pressed:
			_keys[k] = true
		else:
			_keys.erase(k)
		wind(WIND * (float(_keys.has(KEY_RIGHT)) - float(_keys.has(KEY_LEFT))))
		return true
	if not event.pressed:
		return false
	if k in [KEY_COMMA, KEY_PERIOD]:
		step_frame(1 if k == KEY_PERIOD else -1)
		return true
	if k in [KEY_EQUAL, KEY_KP_ADD, KEY_MINUS, KEY_KP_SUBTRACT]:
		zoom(0.9 if k in [KEY_EQUAL, KEY_KP_ADD] else 1.1)
		return true
	if k in [KEY_W, KEY_A, KEY_S, KEY_D]:
		orbit({KEY_W: Vector2(0, 0.07), KEY_S: Vector2(0, -0.07), KEY_A: Vector2(-0.09, 0), KEY_D: Vector2(0.09, 0)}[k])
		return true
	if event.echo:
		return true
	match k:
		KEY_SPACE, KEY_ENTER, KEY_KP_ENTER: toggle()
		KEY_UP: set_rate(rate + 1)
		KEY_DOWN: set_rate(rate - 1)
		KEY_C: set_camera(camera + 1)
		KEY_F: set_target(target + 1)
		KEY_Q: jump(-1)
		KEY_E: jump(1)
		KEY_TAB: swap_mode()
		KEY_H: show_hud(not _hud.visible)
		KEY_ESCAPE, KEY_BACKSPACE: leave()
		_: return false
	return true


func _touch(event: InputEventScreenTouch) -> void:
	if event.pressed:
		_touches[event.index] = event.position
	else:
		_touches.erase(event.index)
	_pinch = 0.0
	if _touches.size() > 1:
		_moved = 99.0


func _spread(event: InputEventScreenDrag) -> void:
	if not _touches.has(event.index):
		return
	_touches[event.index] = event.position
	if _touches.size() != 2:
		return
	var ends: Array = _touches.values()
	var wide := (ends[0] as Vector2).distance_to(ends[1])
	if _pinch > 0.0 and wide > 8.0:
		zoom(clampf(_pinch / wide, 0.8, 1.25))
	_pinch = wide


## Arrastar na imagem gira a câmera, a roda e a pinça aproximam. Um toque seco esconde ou mostra os comandos.
func _on_glass(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					zoom(0.9 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.1)
			MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT:
				_dragging = event.pressed
				if event.pressed:
					_moved = 0.0
				elif _moved < 9.0 and event.button_index == MOUSE_BUTTON_LEFT:
					if DisplayServer.is_touchscreen_available() or not _hud.visible:
						show_hud(not _hud.visible)
					else:
						toggle()
	elif event is InputEventMouseMotion and _dragging and _touches.size() < 2:
		_moved += event.relative.length()
		if _moved >= 9.0:
			orbit(event.relative * 4.2 / maxf(400.0, minf(size.x, size.y)))


# --- Os comandos na tela -----------------------------------------------------------------------------

func _build() -> void:
	if _done or size.x < 50.0:
		return
	var seen := _hud.visible
	_hud.free()
	_hud = Control.new()
	_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var glass := get_node_or_null(^"Vidro") as Control
	if glass == null:
		glass = Control.new()
		glass.name = "Vidro"
		glass.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		glass.gui_input.connect(_on_glass)
		add_child(glass)
	add_child(_hud)
	_hud.visible = seen
	var safe: Rect2 = UIManager.main.safe_margins() if rotation == 0.0 else Rect2()
	var side := clampf(size.x * 0.035, 18.0, 64.0)
	_head = Head.new()
	_head.deck = self
	_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_head.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_head.offset_left = side + safe.position.x
	_head.offset_right = -side - safe.size.x
	_head.offset_top = 18.0 + safe.position.y
	_head.offset_bottom = _head.offset_top + 96.0
	_hud.add_child(_head)
	var foot := Foot.new()
	foot.add_theme_constant_override(&"margin_left", roundi(side + safe.position.x))
	foot.add_theme_constant_override(&"margin_right", roundi(side + safe.size.x))
	foot.add_theme_constant_override(&"margin_top", 34)
	foot.add_theme_constant_override(&"margin_bottom", roundi(14.0 + safe.size.y))
	_foot = foot
	_hud.add_child(foot)
	var v := UIKit.vbox(6)
	foot.add_child(v)
	_bar = Bar.new()
	_bar.deck = self
	v.add_child(_bar)
	# Deitado no celular a altura é pouca: os botões encolhem para a luta aparecer.
	var tall := 58.0 if AppSettings.only_3d() or size.y < 560.0 else 72.0
	var moves := UIKit.hbox(8)
	moves.alignment = BoxContainer.ALIGNMENT_CENTER
	_big = TapeKey.make("tocar", I18n.t("Tocar ou parar"), tall, toggle)
	moves.add_child(TapeKey.make("lance_antes", I18n.t("Lance anterior"), tall, jump.bind(-1)))
	moves.add_child(TapeKey.make("quadro_antes", I18n.t("Um quadro para trás"), tall, step_frame.bind(-1)))
	moves.add_child(_holder("voltar", I18n.t("Voltar a fita"), tall, -WIND))
	moves.add_child(_big)
	moves.add_child(_holder("adiantar", I18n.t("Adiantar a fita"), tall, WIND))
	moves.add_child(TapeKey.make("quadro_depois", I18n.t("Um quadro para a frente"), tall, step_frame.bind(1)))
	moves.add_child(TapeKey.make("lance_depois", I18n.t("Próximo lance"), tall, jump.bind(1)))
	_options.clear()
	var left := UIKit.hbox(2)
	var right := UIKit.hbox(2)
	_add_option(left, "", func(): set_rate((rate + 1) % RATES.size()), ["↑", "↓"], ["dpad"])
	_add_option(left, "", func(): set_camera(camera + 1), ["C"], ["norte"])
	if view != null:
		_add_option(left, "", func(): set_target(target + 1), ["F"], ["oeste"])
	_add_option(right, "", swap_mode, ["Tab"], ["select"])
	_add_option(right, I18n.t("Voltar"), leave, ["Esc"], ["leste"])
	_line = null
	if size.x > 1100.0 and not _stacked:
		_line = UIKit.hbox(8)
		right.alignment = BoxContainer.ALIGNMENT_END
		for side_box: BoxContainer in [left, right]:
			side_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_line.add_child(left)
		_line.add_child(moves)
		_line.add_child(right)
		v.add_child(_line)
	else:
		v.add_child(moves)
		var row := HFlowContainer.new()
		row.alignment = FlowContainer.ALIGNMENT_CENTER
		for box: BoxContainer in [left, right]:
			for h: Node in box.get_children():
				box.remove_child(h)
				row.add_child(h)
			box.free()
		v.add_child(row)
	foot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	foot.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_refresh()
	if view == null:
		# Na vista de lado os dois ficam embaixo da imagem. Com o celular em pé ela sobe até os comandos não taparem as pernas.
		var lift := maxf(0.0, foot.get_combined_minimum_size().y - 40.0) if size.y > size.x else 0.0
		display.offset_top = -lift
		display.offset_bottom = -lift


func _add_option(row: Container, words: String, go: Callable, keys: Array, pad: Array) -> void:
	var h := KeyHint.make(words, go, keys, pad)
	h.focus_mode = Control.FOCUS_NONE
	row.add_child(h)
	_options.append(h)


func _holder(shape: String, said: String, tall: float, way: float) -> TapeKey:
	var k := TapeKey.make(shape, said, tall, Callable())
	k.button_down.connect(wind.bind(way))
	k.button_up.connect(wind.bind(0.0))
	return k


func camera_name() -> String:
	if view == null:
		return I18n.t(FLAT[camera][0])
	return I18n.t("Livre") if camera == FREE else I18n.t(CAMERAS[camera].name)


func _refresh() -> void:
	if _options.is_empty() or _done:
		return
	var words: Array = ["%s %s" % [I18n.t("Velocidade"), RATE_WORDS[rate]], "%s: %s" % [I18n.t("Câmera"), camera_name()]]
	if view != null:
		words.append("%s: %s" % [I18n.t("Seguir"), I18n.t("os dois") if target < 0 else stage.replay_name(target).capitalize()])
	words.append(I18n.t("Ver o replay") if mode == "lances" else I18n.t("Melhores momentos"))
	words.append(I18n.t("Voltar"))
	for i in words.size():
		_options[i].words = words[i]
		_options[i].accessibility_name = words[i]
		_options[i].visible = not (i == words.size() - 2 and mode == "replay" and tape.plays.is_empty())
		_options[i]._fit()
	_big.shape = "parar" if playing else "tocar"
	_big.queue_redraw()
	if _line != null and _line.get_combined_minimum_size().x > size.x - 2.0 * clampf(size.x * 0.035, 18.0, 64.0):
		_stacked = true
		_build.call_deferred()


## Sombra embaixo dos comandos, para a letra se ler sobre a lona clara.
class Foot:
	extends MarginContainer

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_PASS
		resized.connect(queue_redraw)

	func _draw() -> void:
		var dark := Color(0.02, 0.02, 0.025, 0.86)
		var none := Color(dark, 0.0)
		var h := 34.0
		draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, h), Vector2(0, h)]), PackedColorArray([none, none, dark, dark]))
		draw_rect(Rect2(0, h, size.x, size.y - h), dark)


## O que está passando: a etiqueta em fita, o round e o relógio, e de quem é o lance.
class Head:
	extends Control
	var deck: ReplayDeck

	func _draw() -> void:
		var px := 30
		var words := (I18n.t("Melhores momentos") if deck.mode == "lances" else I18n.t("Replay")).to_upper()
		var bell: Array = deck._bell
		var note := "R%d  %s" % bell if int(bell[0]) > 0 else ""
		if deck.mode == "lances":
			note += "%s%d/%d" % ["   " if note != "" else "", deck.play + 1, deck.tape.plays.size()]
		var font := Fonts.cut(900.0, 92.0)
		var thin := Fonts.cut(800.0, 90.0)
		# Na tela estreita a etiqueta encolhe até o relógio e a conta dos lances caberem ao lado.
		while px > 18 and font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + thin.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 46.0 > size.x:
			px -= 1
		var w := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var base := 21.0 + px * 0.367
		TapeBox.paint(get_canvas_item(), Rect2(0, 0, w + 28.0, 42.0), UIColors.L_RED, 5.0)
		_print(font, Vector2(14.0, base), words, px, Color.WHITE, false)
		_print(thin, Vector2(w + 44.0, base), note, px, UIColors.D_TEXT)
		var beat := deck.beat_now()
		var side := ReplayGraphics.star(beat) if not beat.is_empty() else -1
		if side not in [0, 1]:
			return
		var small := 25
		var who := deck.stage.replay_name(side)
		var heavy := Fonts.cut(850.0, 92.0)
		draw_rect(Rect2(0, 56.0, 6.0, 30.0), UIColors.CORNER_RED if side == 0 else UIColors.CORNER_BLUE)
		_print(heavy, Vector2(16.0, 80.0), who, small, Color.WHITE)
		var x := 16.0 + heavy.get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x + 14.0
		var what := I18n.t(ReplayGraphics.label_for(beat))
		_print(Fonts.cut(600.0, 90.0), Vector2(x, 80.0), TapedButton.clip(what, small, 600.0, 90.0, size.x - x), small, UIColors.D_TEXT)

	## Letra com sombra: ela passa por cima da torcida e da lona.
	func _print(font: Font, at: Vector2, words: String, px: int, ink: Color, shade := true) -> void:
		if shade:
			draw_string(font, at + Vector2(0, 2), words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(0, 0, 0, 0.75))
			draw_string_outline(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color(0, 0, 0, 0.35))
		draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)


## A linha do tempo: arrastar leva a fita. No replay, um risco por lance, na cor de quem fez; nos melhores
## momentos, um pedaço por lance.
class Bar:
	extends Control
	var deck: ReplayDeck
	var _held := false

	func _init() -> void:
		custom_minimum_size.y = 40.0
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			_held = event.pressed
			if _held:
				_go(event.position.x)
			accept_event()
		elif event is InputEventMouseMotion and _held:
			_go(event.position.x)
			accept_event()

	func _go(x: float) -> void:
		var k := clampf(x / maxf(1.0, size.x), 0.0, 1.0)
		if deck.mode == "lances":
			var n := deck.tape.plays.size()
			var i := mini(int(k * n), n - 1)
			if i != deck.play:
				deck._open_play(i)
			k = k * n - i
		deck._seek(lerpf(deck._from, deck._to, k))

	func _draw() -> void:
		var mid := size.y * 0.5
		var k := (deck.clock - deck._from) / maxf(0.01, deck._to - deck._from)
		if deck.mode == "lances":
			var n := deck.tape.plays.size()
			var step := size.x / n
			for i in n:
				var box := Rect2(i * step + 2.0, mid - 4.0, step - 4.0, 8.0)
				draw_rect(box, Color(1, 1, 1, 0.26))
				if i <= deck.play:
					draw_rect(Rect2(box.position, Vector2(box.size.x * (k if i == deck.play else 1.0), box.size.y)), UIColors.L_RED)
				var side := ReplayGraphics.star(deck.tape.plays[i].beat)
				draw_rect(Rect2(box.position + Vector2(0, 13.0), Vector2(minf(26.0, box.size.x), 4.0)), UIColors.CORNER_RED if side == 0 else UIColors.CORNER_BLUE)
			k = (deck.play + k) / n
		else:
			draw_rect(Rect2(0, mid - 4.0, size.x, 8.0), Color(1, 1, 1, 0.26))
			draw_rect(Rect2(0, mid - 4.0, size.x * k, 8.0), UIColors.L_RED)
			for m: Array in deck.tape.marks:
				if float(m[1]) < FightTape.WORTH or float(m[0]) < deck._from:
					continue
				var x := size.x * (float(m[0]) - deck._from) / maxf(0.01, deck._to - deck._from)
				var tall := 11.0 if float(m[1]) < 9.0 else 17.0
				var side := ReplayGraphics.star(m[2])
				draw_rect(Rect2(x - 2.0, mid - tall, 4.0, tall * 2.0), (UIColors.CORNER_RED if side == 0 else UIColors.CORNER_BLUE).lightened(0.18))
		var at := clampf(size.x * k, 5.0, size.x - 5.0)
		draw_rect(Rect2(at - 5.0, mid - 15.0, 10.0, 30.0), Color.WHITE)


## Botão de fita cassete, desenhado: triângulos e barras.
class TapeKey:
	extends TapedButton
	var shape := ""

	static func make(what: String, said: String, tall: float, go: Callable) -> TapeKey:
		var k := TapeKey.new()
		k.shape = what
		k.accessibility_name = said
		k.tooltip_text = said
		k.focus_mode = Control.FOCUS_NONE
		k.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		k.custom_minimum_size = Vector2(tall * (1.25 if what == "tocar" else 1.0), tall)
		if go.is_valid():
			k.pressed.connect(func():
				Sfx.click()
				go.call())
		return k

	func _draw() -> void:
		var on := is_pressed() or shape in ["tocar", "parar"]
		if on or is_hovered():
			TapeBox.paint(get_canvas_item(), Rect2(Vector2.ZERO, size).grow_individual(0, -5, 0, -5), (UIColors.L_RED.darkened(0.16) if is_pressed() else UIColors.L_RED) if on else HOVER, 5.0)
		var c := size * 0.5
		var r := size.y * 0.19
		match shape:
			"tocar": _arrow(c + Vector2(r * 0.15, 0), r * 1.35)
			"parar":
				for s: float in [-1.0, 1.0]:
					draw_rect(Rect2(c + Vector2(s * r * 0.72 - r * 0.32, -r * 1.2), Vector2(r * 0.64, r * 2.4)), Color.WHITE)
			"voltar", "adiantar":
				var way := 1.0 if shape == "adiantar" else -1.0
				_arrow(c + Vector2(-way * r * 0.85, 0), r * way)
				_arrow(c + Vector2(way * r * 0.85, 0), r * way)
			"quadro_antes", "quadro_depois":
				var way := 1.0 if shape == "quadro_depois" else -1.0
				_arrow(c + Vector2(way * r * 0.55, 0), r * way)
				draw_rect(Rect2(c + Vector2(-way * r * 0.95 - r * 0.2, -r), Vector2(r * 0.4, r * 2.0)), Color.WHITE)
			"lance_antes", "lance_depois":
				var way := 1.0 if shape == "lance_depois" else -1.0
				_arrow(c + Vector2(-way * r * 1.0, 0), r * way)
				_arrow(c + Vector2(way * r * 0.5, 0), r * way)
				draw_rect(Rect2(c + Vector2(way * r * 1.65 - r * 0.2, -r), Vector2(r * 0.4, r * 2.0)), Color.WHITE)

	func _arrow(at: Vector2, r: float) -> void:
		var tall := absf(r)
		draw_colored_polygon(PackedVector2Array([at + Vector2(r * 0.9, 0), at + Vector2(-r * 0.75, -tall), at + Vector2(-r * 0.75, tall)]), Color.WHITE)
