extends SceneTree
## Prévia de desenvolvimento, com duas duplas fictícias e uma troca coreografada.
## godot --path . --script res://tools/previa_luta.gd
## godot --headless --path . --script res://tools/previa_luta.gd -- --teste

const SIZE := Vector2i(888, 600)
const STEP := 1.0 / 60.0
const PLANS := ["AUTO", "ABERTO", "MÉDIO", "FECHADO", "GRADE"]
# Cada intervalo começa quando o palco termina o lance anterior.
const EXCHANGE := [
	{"wait": 0.87, "side": 0, "k": "chute_frontal", "z": "body", "dmg": 0.56, "quality": 0.73, "space": 0.08},
	{"wait": 0.32, "side": 1, "k": "jab", "z": "head", "dmg": 0.25, "quality": 0.67, "space": 0.16},
	{"wait": 0.00, "side": 0, "k": "direto_cruzado", "z": "head", "def": "slip", "space": 0.22},
	{"wait": 0.28, "side": 0, "type": "estudo", "mover": 0, "move": "cortar", "lane": 0.80, "angle": 0.31, "space": 0.76},
	{"wait": 0.48, "side": 0, "k": "jab_passo", "z": "head", "dmg": 0.27, "quality": 0.66, "space": 0.76, "cage": true},
	{"wait": 0.24, "side": 0, "k": "gancho_pa", "z": "body", "dmg": 0.61, "quality": 0.75, "space": 0.80, "cage": true},
	{"wait": 0.42, "side": 1, "k": "chute_baixo_troca", "z": "legs", "dmg": 0.51, "space": 0.80, "cage": true},
	{"wait": 0.38, "side": 1, "type": "clinch", "pos": "clinch", "control": 0, "grip": "nuca", "tie": 0.72, "plum": true, "cage": true},
	{"wait": 0.38, "side": 0, "k": "joelhada_curta", "z": "body", "dmg": 0.55, "quality": 0.81, "pos": "clinch", "control": 0, "grip": "nuca", "tie": 0.57, "cage": true},
	{"wait": 0.34, "side": 1, "type": "solta", "exit": "giro", "space": 0.72},
	{"wait": 0.32, "side": 1, "type": "estudo", "mover": 1, "move": "circular", "lane": -0.54, "angle": -0.18, "space": 0.34},
	{"wait": 0.28, "side": 1, "k": "chute_frontal", "z": "body", "dmg": 0.56, "quality": 0.71, "space": 0.22},
	{"wait": 0.30, "side": 0, "k": "jab_encontro", "z": "head", "def": "parry", "space": 0.20},
	{"wait": 0.00, "side": 1, "k": "direto", "z": "head", "dmg": 0.60, "quality": 0.83, "space": 0.20},
	{"wait": 0.44, "side": 0, "k": "chute_alto", "z": "head", "dmg": 0.88, "quality": 0.93, "space": 0.04},
]


## Nos planos manuais os próprios movimentos de câmera continuam ativos.
## Só os cortes automáticos (inclusive ao iniciar chutes) ficam suspensos.
class Arena extends FightStage2D:
	var manual := false

	func _director(delta: float) -> void:
		if not manual:
			super._director(delta)

	func _director_on(type: String, k: String) -> void:
		if not manual:
			super._director_on(type, k)


class Shortcuts extends Control:
	signal command(key: int)

	var camera := 0
	var division := "M77"
	var bold := BrandLogo.font(820.0, 85.0)
	var regular := BrandLogo.font(560.0, 94.0)

	func _input(event: InputEvent) -> void:
		if not event is InputEventKey or not event.pressed or event.echo:
			return
		if event.ctrl_pressed or event.alt_pressed or event.meta_pressed:
			return
		var key := int(event.keycode)
		if key >= KEY_KP_0 and key <= KEY_KP_4:
			key = KEY_0 + (key - KEY_KP_0)
		if key in [KEY_0, KEY_1, KEY_2, KEY_3, KEY_4, KEY_SPACE, KEY_N, KEY_R, KEY_ESCAPE]:
			get_viewport().set_input_as_handled()
			command.emit(key)

	func _key(x: float, text: String, width: float, active: bool = false) -> void:
		var rect := Rect2(x, 9, width, 22)
		draw_rect(rect, Color("#E4273F") if active else Color("#242A35"))
		if not active:
			draw_rect(rect, Color("#414854"), false, 1.0)
		draw_string(bold, Vector2(x, 25), text, HORIZONTAL_ALIGNMENT_CENTER, width, 14, Color.WHITE)

	func _label(x: float, text: String) -> void:
		draw_string(regular, Vector2(x, 25), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#E2E5EC"))

	func _draw() -> void:
		var stopped := get_tree().paused
		draw_rect(Rect2(Vector2.ZERO, size), Color("#0A0D13F5"))
		draw_rect(Rect2(0, 0, size.x, 1), Color("#343B48"))
		draw_texture_rect(BrandLogo.EMBLEM, Rect2(14, 5, 30, 30), false)
		draw_string(bold, Vector2(54, 26), division, HORIZONTAL_ALIGNMENT_LEFT, -1, 17)
		draw_rect(Rect2(104, 10, 1, 20), Color("#414854"))
		for i in PLANS.size():
			_key(124 + i * 28, str(i), 23, camera == i)
		draw_string(bold, Vector2(270, 25), PLANS[camera], HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
		_key(365, "ESPAÇO", 64, stopped)
		_label(438, "Retomar" if stopped else "Pausar")
		_key(535, "N", 24)
		_label(568, "Trocar dupla")
		_key(690, "R", 24)
		_label(723, "Repetir")
		_key(801, "ESC", 35)
		_label(845, "Sair")


var host := Control.new()
var keys := Shortcuts.new()
var arena: Arena
var testing := false
var finished := false
var index := 0
var rest := 0.0
var owed := 0.0


func _initialize() -> void:
	call_deferred("_start")


func _start() -> void:
	testing = "--teste" in OS.get_cmdline_user_args()
	OS.low_processor_usage_mode = false
	root.title = "CagePulse MMA  |  Prévia de luta"
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	root.content_scale_size = SIZE
	root.size = SIZE
	if DisplayServer.get_name() != "headless":
		root.move_to_center()
	host.size = Vector2(SIZE)
	root.add_child(host)
	keys.size = Vector2(SIZE.x, 40)
	keys.position.y = SIZE.y - keys.size.y
	keys.process_mode = Node.PROCESS_MODE_ALWAYS
	keys.command.connect(_command)
	host.add_child(keys)
	_restart()
	if testing:
		await process_frame
		_test()
	else:
		var audio := root.get_node("AudioManager")
		audio.crowd_start(0.7)
		audio.crowd(0.42)
		process_frame.connect(_play)


func _restart() -> void:
	if arena != null:
		host.remove_child(arena)
		arena.queue_free()
	# Mundo transitório, separado do GameManager. A semente fixa mantém
	# os mesmos atletas ao comparar um golpe por duas câmeras diferentes.
	var world := GameWorld.new()
	world.rng.seed = 5 if keys.division == "M77" else 11
	var red := FighterGenerator.make(world, keys.division, 74.0, 28, false, "BRA")
	var blue := FighterGenerator.make(world, keys.division, 74.0, 28, false, "USA")
	arena = Arena.new()
	arena.setup(world, red, blue)
	arena.intro = false
	arena.time_scale = AppSettings.FIGHT_MOTION[0]
	arena.production = 2
	arena.apply_identity({"key": "lgc", "logo": "LGC", "c1": Color("#C8102E"), "c2": Color("#111B28")})
	arena.custom_minimum_size = Vector2.ZERO
	arena.size = Vector2(SIZE)
	host.add_child(arena)
	host.move_child(arena, 0)
	# A prévia avança sempre no mesmo passo, até em telas de 30 Hz.
	arena.set_process(false)
	index = 0
	owed = 0.0
	rest = EXCHANGE[0].wait
	arena._process(STEP)
	_camera(keys.camera)


func _camera(number: int) -> void:
	keys.camera = number
	arena.manual = number != 0
	arena._cut(number - 1 if arena.manual else 1)
	arena.queue_redraw()
	keys.queue_redraw()


func _command(key: int) -> void:
	match key:
		KEY_SPACE:
			paused = not paused
			keys.queue_redraw()
		KEY_N:
			keys.division = "F57" if keys.division == "M77" else "M77"
			_restart()
		KEY_R:
			_restart()
		KEY_ESCAPE:
			finished = true
			if not testing:
				quit()
		_:
			_camera(key - KEY_0)


func _play() -> void:
	if paused or finished:
		return
	owed += minf(root.get_process_delta_time(), 0.10)
	while owed >= STEP:
		owed -= STEP
		_tick()


func _tick() -> void:
	if arena.idle():
		rest -= STEP
		if rest <= 0.0:
			if index == EXCHANGE.size():
				_restart()
				return
			var item: Dictionary = EXCHANGE[index]
			var beat := {"r": 1, "t": arena._rt, "type": "golpe", "pos": "solto", "g": "", "top": -1, "cage": false, "dist": 1}
			beat.merge(item, true)
			beat.erase("wait")
			if beat.type == "golpe":
				beat.hit = not beat.has("def")
			arena.add_beat(beat)
			index += 1
			rest = EXCHANGE[index].wait if index < EXCHANGE.size() else 0.89
	arena._process(STEP)


# CI usa a mesma entrada de teclado e o mesmo relógio da janela, sem aguardar
# dezesseis segundos de reprodução nem gravar arquivos de teste.
func _press(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	root.push_input(event, true)


func _gap(beat: Dictionary) -> float:
	var side := int(beat.side)
	var tip := arena._strike_tip(side, beat.k)
	var defender: Rig2D = arena.rigs[1 - side]
	var j := SubScenes.joints_of(defender)
	var a: Vector2 = j.chin
	var b: Vector2 = j.head
	if beat.z == "body":
		a = j.neck
		b = j.hip
	elif beat.z == "leg":
		a = j[defender.lead() + "l_kn"]
		b = j.hip
	return tip.distance_to(Geometry2D.get_closest_point_to_segment(tip, a, b))


func _test() -> void:
	var errors := PackedStringArray()
	for camera in range(1, 5):
		_press((KEY_0 + camera) as Key)
		if not arena.manual or arena._plan != camera - 1:
			errors.append("Câmera %d" % camera)
	_press(KEY_SPACE)
	var before := arena._rt
	_play()
	if not paused or arena._rt != before:
		errors.append("Pausa")
	_press(KEY_SPACE)
	if paused:
		errors.append("Retomada")
	for division in ["M77", "F57"]:
		if division == "F57":
			_press(KEY_N)
			_press(KEY_0)
		var current := arena
		var contacts := 0
		var defenses := 0
		var wall := false
		var returned := false
		var worst := 0.0
		for i in 1500:
			var pending := not bool(arena._act.get("hit", false))
			_tick()
			if arena != current:
				break
			if keys.division != division or arena._fgt[0].division != division or arena._fgt[1].division != division:
				errors.append("Dupla " + division)
				break
			if division == "M77" and arena._plan != 3 or division == "F57" and arena.manual:
				errors.append("Seleção de câmera " + division)
				break
			wall = wall or (arena.st.pos == "clinch" and arena.st.cage)
			returned = returned or (wall and arena.st.pos == "solto" and not arena.st.cage)
			if pending and arena._act.get("hit", false):
				var beat: Dictionary = arena._act.b
				if beat.hit:
					var gap := _gap(beat)
					if not is_finite(gap) or gap > 0.78:
						errors.append("%s %s %.3f U" % [division, beat.k, gap])
					worst = maxf(worst, gap)
					contacts += 1
				else:
					defenses += 1
		print("Prévia %s | %d contatos, %d defesas, maior distância %.3f U" % [division, contacts, defenses, worst])
		if contacts != 9 or defenses != 2 or not returned or arena == current:
			errors.append("Sequência incompleta " + division)
		_tick()
		_press(KEY_R)
		if index != 0 or arena._rt > STEP * 1.01:
			errors.append("Repetição")
	_press(KEY_ESCAPE)
	if not finished or root.get_node("GameManager").world != null:
		errors.append("Saída ou carreira ativa")
	for message in errors:
		push_error(message)
	print("Prévia | 0–4, Espaço, N, R, Esc | falhas ", errors.size())
	quit(int(not errors.is_empty()))
