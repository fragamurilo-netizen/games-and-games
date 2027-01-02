extends Node
## O treino de sparring na tela do jogo, com o controle na mão: a academia em volta do octógono, a finalização que recomeça,
## o descanso, o resumo entregue uma vez só, a pausa, a saída no meio e a entrada pelo Duelo de estilos.
## godot --headless --path . --script res://tools/design_shots.gd -- --runner=sparring_runner

const Training := preload("res://scripts/systems/fight_training.gd")
const DT := 1.0 / 30.0
var out_dir := "user://sparring"
var prefix := ""
var failures := 0
var checks := 0
var _told: Array = []
var _pair: Array[Fighter] = []


func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(text)


func _open(opts: Dictionary) -> Control:
	_told = []
	var base := {"round_s": 30.0, "rounds": 2, "intensity": 0.4, "done": func(r: Dictionary): _told.append(r),
		"gym": {"name": "Alto da Serra", "tier": 1, "c1": Color("#1F6FB2"), "c2": Color.WHITE}}
	base.merge(opts, true)
	Training.open(_pair[0], _pair[1], base)
	await get_tree().process_frame
	var scr: Control = UIManager.current()
	_check(scr.screen_name == "sparring", "o treino não abriu: %s" % scr.screen_name)
	scr.set_process(false)
	return scr


func _step(scr: Control, n := 1) -> void:
	for i in n:
		scr._process(DT)
		if is_instance_valid(scr._stage):
			scr._stage._process(DT)


func _tap(scr: Control, button: JoyButton) -> void:
	for down: bool in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = button
		ev.pressed = down
		scr._pad.handle(ev)


func _walk(scr: Control, x: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = JOY_AXIS_LEFT_X
	ev.axis_value = x
	scr._pad.handle(ev)


func _fight(scr: Control, limit := 3000) -> void:
	for n in limit:
		if scr._phase not in ["luta", "bateu", "fecha"]:
			return
		if scr._pad != null and scr._phase == "luta":
			_walk(scr, clampf(1.1 - scr._e.direct_range, -0.9, 0.9) if scr._e.pos == "solto" else 0.0)
			if n % 24 == 0:
				_tap(scr, [JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_X, JOY_BUTTON_B][(n / 24) % 4])
		_step(scr)
	_check(false, "o round não acabou")


func _whole() -> void:
	var scr: Control = await _open({"behavior": "jab", "goals": [{"k": "jab", "n": 2}]})
	if AppSettings.fight_view != "2d":
		var view: FightView3D = scr._view
		_check(view._ref_fig.is_empty(), "há um juiz no treino")
		_check(view._hall.get_child_count() < 12, "o ginásio do evento foi montado no treino: %d peças" % view._hall.get_child_count())
		_check(scr._hall != null and scr._hall._coats.size() > 0, "a academia não foi montada")
		for k in 4:
			var out: Vector3 = scr._hall.WAYS[k] * 60.0
			scr._hall.follow(scr._hall.to_global(out + Vector3.UP * 12.0))
			_check(not scr._hall._sides[k].visible and scr._hall._sides[(k + 2) % 4].visible, "a parede %d ficou na frente da câmera" % k)
	_step(scr, 40)
	_check(scr._phase == "luta" and scr._pad != null, "o round não começou")
	# Bateu: a imagem segura e os dois voltam para o meio, com o relógio de onde parou.
	scr._e._finish(0, "FIN", "", {"sub": "mata_leao"})
	_step(scr, 2)
	_check(scr._phase == "bateu", "bater não parou a imagem")
	var at: float = scr._clock
	_step(scr, 45)
	_check(scr._phase == "luta" and not scr._e.finished and scr._clock - at < 1.0, "depois de bater: %s, %.2f s" % [scr._phase, scr._clock - at])
	_check(scr._stage.st.pos == "solto", "a imagem recomeçou em %s" % scr._stage.st.pos)
	_fight(scr)
	_check(scr._phase == "descanso" and scr._card != null and scr._pad == null, "faltou o descanso: %s" % scr._phase)
	_check(_told.is_empty(), "o resumo saiu antes do fim")
	scr._again()
	_check(scr._phase == "luta" and scr._e.round_no == 2 and scr._pad != null and scr._card == null, "o 2º round não abriu")
	_fight(scr)
	_check(scr._phase == "fim", "faltou o fim: %s" % scr._phase)
	scr._finish()
	_check(_told.size() == 1, "o resumo saiu %d vezes" % _told.size())
	if _told.size() == 1:
		var r: Dictionary = _told[0]
		_check(r.finished and r.rounds == 2 and r.seconds > 55.0 and r.seconds < 62.0, "resumo errado: %s" % r)
		_check(r.thrown[0] > 5 and r.points > 0 and r.taps[0] == 1, "o treino não contou: %s" % r)
	for i in 3:
		await get_tree().process_frame
	_check(UIManager.current().screen_name == "menu", "a saída foi para %s" % UIManager.current().screen_name)


## Quem continua depois do último round, quem nocauteia e quem larga no meio.
func _ways_out() -> void:
	var scr: Control = await _open({"rounds": 1, "intensity": 1.0, "behavior": "por_cima"})
	_step(scr, 20)
	_check(scr._e.pos == "chao" and scr._stage.st.pos == "chao", "por cima: motor em %s, imagem em %s" % [scr._e.pos, scr._stage.st.pos])
	scr._e._finish(0, "KO", "")
	for n in 240:
		if scr._phase == "fim":
			break
		_step(scr)
	_check(scr._phase == "fim", "o nocaute não fechou o treino: %s" % scr._phase)
	scr._again()
	_check(scr._phase == "luta" and not scr._e.finished and scr._e.round_no == 1, "outro treino depois do nocaute não abriu")
	_step(scr, 10)
	_check(UIManager.current().editor_back() and UIManager.has_modal() and scr._held, "voltar não abriu a pausa")
	var clock: float = scr._clock
	_step(scr, 10)
	_check(scr._clock == clock, "o relógio andou na pausa")
	UIManager.close_modal()
	for i in 4:
		await get_tree().process_frame
	_check(not scr._held, "a pausa não fechou")
	scr._leave()
	_check(_told.size() == 1 and not _told[0].finished, "sair no meio: %s" % [_told])
	for i in 3:
		await get_tree().process_frame


func _door() -> void:
	UIManager.push("free_fight")
	await get_tree().process_frame
	var desk: Control = UIManager.current()
	desk._spar()
	await get_tree().process_frame
	_check(UIManager.has_modal(), "o Duelo de estilos não mostrou os treinos")
	var lines := UIManager.top_modal().find_children("*", "ProgrammeLine", true, false)
	_check(lines.size() == Training.BEHAVIORS.size(), "%d treinos na lista" % lines.size())
	UIManager.close_modal()
	UIManager.goto("menu")


func _ready() -> void:
	Portraits.process_mode = Node.PROCESS_MODE_DISABLED
	AppSettings.fight_controls = "jogo"
	AppSettings.fight_level = 0
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	for i in 8:
		await get_tree().process_frame
	UIManager.goto("menu")
	var w := GameWorld.new()
	w.rng.seed = 12
	_pair = [FighterGenerator.make(w, "M77", 76.0, 26, false, "BRA", "boxe"), FighterGenerator.make(w, "M77", 76.0, 26, false, "USA", "mma")]
	_pair[0].id = 900001
	_pair[1].id = 900002
	for view: String in ["octagon3d", "2d"]:
		AppSettings.fight_view = view
		await _whole()
		await _ways_out()
	await _door()
	print("Sparring na tela • %d verificações, %d falhas" % [checks, failures])
	UIManager.goto("menu")
	for frame in 12:
		await get_tree().process_frame
	get_tree().quit(1 if failures else 0)
