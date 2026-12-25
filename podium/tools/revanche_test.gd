extends Node
## Controles, ritmo e revanche em uma prova livre. Não grava progresso.
## godot --headless --path . -- --tool=revanche_test
var bad := 0
var g: Node


func check(ok: bool, msg: String) -> void:
	if not ok:
		print("FALHOU: ", msg)
		bad += 1


func key(code: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Ctl.feed(e)


func button(b: JoyButton) -> void:
	for down: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		e.pressed = down
		Ctl.feed(e)


func controls() -> void:
	Ctl.clear()
	key(KEY_SPACE)
	Ctl.poll()
	check(Ctl.hit("a") and Ctl.hit("ok"), "toque de teclado entre quadros")
	key(KEY_SPACE)
	Ctl.poll()
	check(Ctl.hit("a"), "toques rápidos em quadros seguidos")
	Ctl.poll()
	check(Ctl.up("a") and not Ctl.held("ok"), "toque não fica preso")
	Ctl.load_map({"botoes": {"a": JOY_BUTTON_Y, "y": JOY_BUTTON_A}})
	button(JOY_BUTTON_Y)
	Ctl.poll()
	check(Ctl.hit("a") and not Ctl.hit("y"), "toque remapeado")
	Ctl.defaults()
	var axis := InputEventJoypadMotion.new()
	axis.axis = JOY_AXIS_TRIGGER_LEFT
	axis.axis_value = 0.65
	Ctl.feed(axis)
	axis.axis_value = 0.0
	Ctl.feed(axis)
	Ctl.poll()
	check(Ctl.hit("l"), "toque curto no gatilho")
	Ctl.poll()
	check(Ctl.up("l"), "gatilho solto")
	button(JOY_BUTTON_X)
	Ctl.release()
	Ctl.poll()
	check(not Ctl.hit("retry"), "a pausa descarta o toque pendente")
	for down: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		Ctl.feed(click)
	Ctl.poll()
	check(Ctl.hit("a"), "clique entre quadros")
	Ctl.auto_run = true
	key(KEY_D)
	Ctl.poll()
	check(Ctl.sprint() and not Ctl.hit("r"), "correr sozinho não aperta o ombro")
	Ctl.auto_run = false
	Ctl.toggle = true
	button(JOY_BUTTON_LEFT_SHOULDER)
	button(JOY_BUTTON_RIGHT_SHOULDER)
	Ctl.poll()
	check(Ctl.held("l") and Ctl.held("r"), "toque com as duas mãos parado")
	Ctl.toggle = false
	Ctl.clear()


func rhythm() -> void:
	var grades := []
	var r := Rhythm.new(func(i: int) -> Dictionary: return {"b": float(i), "k": "left" if i % 2 == 0 else "right"},
		func(_n: Dictionary, _q: float, grade: String) -> void: grades.append(grade), 4.0)
	r.window = 0.28
	button(JOY_BUTTON_LEFT_SHOULDER)
	button(JOY_BUTTON_DPAD_LEFT)
	Ctl.poll()
	r.step(0.0)
	check(grades == ["perfeito"], "direcional e ombro julgam a mesma nota só uma vez")
	Ctl.poll()
	r.step(0.20)
	key(KEY_RIGHT)
	Ctl.poll()
	r.step(0.05)
	check(grades == ["perfeito", "perfeito"] and r.streak == 2, "julgamento no centro da janela")
	Ctl.clear()
	r.pos = 2.9
	r.step(0.0)
	r._press("right")
	check(grades.slice(-2) == ["perdeu", "perfeito"] and r.streak == 1, "recupera a batida sem perder duas notas")


func wait_event() -> bool:
	for i in 900:
		if g.state == "prova" and g.sport != null:
			return true
		await get_tree().process_frame
	check(false, "a prova não abriu")
	return false


func rematch() -> void:
	g = (load("res://scripts/core/game.gd") as Script).new()
	get_tree().root.add_child.call_deferred(g)
	for i in 5:
		await get_tree().process_frame
	g.open_event(Roster.event("100m"), "livre")
	if not await wait_event():
		return
	var draw: Array = g.people.map(func(p: Dictionary) -> int: return p["semente"])
	var replay_seed: int = g.sport.rng.seed
	var old: int = g.sport.get_instance_id()
	g.sport.gun = 1.80
	g.sport._split(9.90, 10.10, 0.02)
	check(g.sport.attempt_splits.size() == 1 and is_equal_approx(g.sport.attempt_splits[0], 1.79), "parcial entre quadros")
	var row := {"p": g.people[0], "txt": "DQ", "valor": 5000.0}
	check(not Save.record(g.ev, row), "desclassificação não vira recorde")
	g._on_finished([{"p": g.people[1], "txt": "9,88", "valor": 9.88}, {"p": g.people[0], "txt": "9,94", "valor": 9.94}])
	g.t = 1.0
	g.fade = 0.0
	key(KEY_R)
	g._process(0.016)
	if not await wait_event():
		return
	check(g.sport.get_instance_id() != old and g.attempt == 2, "a revanche reinicia a prova")
	check(g.sport.attempt_splits.is_empty() and g.sport.previous_splits == PackedFloat32Array([1.79]), "parcial anterior disponível")
	check(g.previous == "2º lugar  ·  9,94", "a revanche guarda o resultado")
	check(g.sport.rng.seed == replay_seed and draw == g.people.map(func(p: Dictionary) -> int: return p["semente"]), "mesmos atletas e sorteio")
	button(JOY_BUTTON_X)
	g._joy(Ctl.dev, false)
	Ctl.poll()
	check(g.paused and not Ctl.hit("retry"), "desconexão pausa e descarta o toque")
	g.paused = false
	g.mode = "jogos"
	g.state = "resultado"
	g.t = 1.0
	g.fade = 0.0
	button(JOY_BUTTON_X)
	g._process(0.016)
	check(g.attempt == 2 and g.fade == 0.0, "campanha sem revanche")
	g._clear_scene()
	g.queue_free()
	await get_tree().process_frame
	# Dê ao servidor de áudio tempo de liberar as últimas vozes do menu.
	await get_tree().create_timer(0.25).timeout


func _ready() -> void:
	Save.dry = true
	Cast.stub = true
	controls()
	rhythm()
	await rematch()
	print("revanche e controles: ", "tudo certo" if bad == 0 else "%d falhas" % bad)
	get_tree().quit(0 if bad == 0 else 1)
