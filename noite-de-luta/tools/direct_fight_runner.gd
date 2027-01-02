extends "res://tools/menus_navegacao_runner.gd"
## Integração de entrada, troca de câmera, pausa, canto, estatística e carreira.
## XDG_DATA_HOME isolado para não substituir a carreira de quem executa a prova.
## godot --headless --script res://tools/design_shots.gd -- --runner=direct_fight_runner

func _key(k: Key, pressed := true) -> void:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.pressed = pressed
	get_viewport().push_input(ev, true)


func _touch(pad: Control, id: int, at: Vector2, pressed: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = id
	ev.device = 0
	ev.pressed = pressed
	ev.position = pad.get_global_transform_with_canvas() * at
	get_viewport().push_input(ev, true)


## Os olhos seguem a lanterna até o médico responder.
func _follow(screen: FightScreen) -> Dictionary:
	var exam: Control = screen._exam
	exam.set_process(false)
	for i in 900:
		if exam._phase == "luz":
			for axis: int in 2:
				var ev := InputEventJoypadMotion.new()
				ev.axis = JOY_AXIS_LEFT_X if axis == 0 else JOY_AXIS_LEFT_Y
				ev.axis_value = (exam.light.at.x if axis == 0 else -exam.light.at.y) / exam.FULL
				exam.handle(ev)
		exam._process(1.0 / 30.0)
		screen._stage._process(1.0 / 30.0)
		if screen._exam != exam:
			break
	return exam.answer


func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(5)
	await UIManager.screens_ready()
	AppSettings.fight_view = "2d"
	AppSettings.fight_controls = "painel"
	AppSettings.no_rigs = false
	AppSettings.fight_speed = 2
	AppSettings.fight_theater = false
	AppSettings.fight_panels = true
	AppSettings.reduce_motion = DisplayServer.get_name() == "headless"
	if GameManager.has_save():
		printerr("Use uma pasta de dados vazia para o ensaio de carreira.")
		get_tree().quit(1)
		return
	var w := Career.new_career("Vale", "VAL", "BRA", "Recife", Color.RED, Color.WHITE, 250000, 2027)
	Tutorial.skip(w)
	var ev := FightEvent.new()
	ev.id = w.new_id()
	ev.name = "CagePulse"
	ev.city = "Recife"
	ev.nation = "BRA"
	ev.tier = 1
	ev.week = w.week
	w.events[ev.id] = ev
	var fa := FighterGenerator.make(w, "M70", 74.0)
	var fb := FighterGenerator.make(w, "M70", 72.0)
	fa.team_id = w.user_team_id
	fa.contract = {"cut": 0.2, "fights": 5}
	w.fighters[fa.id] = fa
	w.fighters[fb.id] = fb
	var b := Matchmaker.make_bout(w, ev, fa, fb)
	var mine := 0 if b.a == fa.id else 1
	var history := fa.history.size()
	w.pops.clear()
	GameManager.start_career(w)
	UIManager.goto("hub")
	UIManager.push("fight_plan", {"bout":b.id})
	await _frames(5)
	await _shot("plano")
	# Pare no primeiro quadro para a velocidade da máquina não interferir no teste.
	for button: Button in UIManager.current().footer().find_children("*", "Button", true, false):
		if button.text.to_lower() == "lutar":
			button.pressed.emit()
			break
	if not UIManager.current() is FightScreen:
		_check(false, "Botão Lutar")
		get_tree().quit(1)
		return
	var screen := UIManager.current() as FightScreen
	screen.set_process(false)
	await _frames(5)
	var e := screen._e
	var pad := screen._pad
	print("Luta em ", pad.size, " palco ", screen._stage.size)
	_check(e.control_side == mine and e.t < 3.0, "Começo no próprio canto, velocidade real")
	_check(screen._stage.size.y > 200 and screen._stage.get_global_rect().end.y <= pad.get_global_rect().end.y - pad.tray_height() + 1.0, "Comandos fora da lona")
	_check(pad._cells.has("jab"), "Golpes em pé")
	var clock := e.t
	screen._stage._queue.append({"type": "falta", "secs": 20})
	_key(KEY_Y)
	_key(KEY_Y, false)
	screen._process(0.1)
	_check(e.t == clock and pad._waiting and pad.take_action().is_empty(), "Atendimento interrompe a luta e descarta o golpe")
	screen._stage._queue.pop_back()
	screen._sync_pad(0.0)
	var stick: Vector2 = pad._stick.get_center() + Vector2(0, -50)
	_touch(pad, 1, stick, true)
	_touch(pad, 2, pad._cells.guarda.get_center(), true)
	screen._process(0.1)
	# Para cima na tela é para cima nos dois cantos: a faixa é a do ringue, não a de quem joga.
	_check(e.direct_guard == "guarda" and e.lane < 0.0, "Dois dedos para circular protegendo")
	_touch(pad, 2, pad._cells.guarda.get_center(), false)
	_touch(pad, 1, stick, false)
	_key(KEY_Y)
	_key(KEY_Y, false)
	screen._process(0.1)
	_check(e.beats.any(func(row: Dictionary): return row.side == mine and row.get("k") == "jab"), "Teclado lança o jab de quem joga")
	_check(e.direct_guard == "" and pad.direction().is_zero_approx(), "Soltou guarda e direcional")
	await _shot("controle-2d")
	_key(KEY_F)
	_key(KEY_F, false)
	_check(pad._cells.has("uppercut"), "Segunda página de golpes")
	var stamp := e.t
	_key(KEY_V)
	_key(KEY_V, false)
	await _frames(6)
	_check(screen._view3d != null and pad._view3d and screen._e == e and e.t == stamp, "Câmera 3D preserva o instante e o motor")
	await _shot("controle-3d")
	_key(KEY_SPACE)
	_key(KEY_SPACE, false)
	await _frames(3)
	screen._process(0.1)
	_check(UIManager.has_modal() and e.t == stamp, "Pausa congela o relógio")
	await _shot("pausa")
	await _tap("Trocar de lado")
	await _tap(fb.short_name())
	_check(e.control_side == 1 - mine and screen._side == mine, "Trocar de lutador preserva o vínculo da academia")
	_key(KEY_V)
	_key(KEY_V, false)
	await _frames(4)
	_check(screen._view3d == null, "Voltar ao 2D")
	_key(KEY_Q)
	screen.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _frames(2)
	_check(UIManager.has_modal() and screen._desk_paused and pad.take_action().is_empty(), "Perder foco pausa e solta a guarda")
	await _tap("Trocar de lado")
	await _tap("Treinador")
	_check(e.control_side == -1 and screen._pad == null, "Devolveu o controle à IA")
	screen._speed = 0
	screen._process(0.05)
	screen._set_control(mine)
	for i in 300:
		screen._process(0.05)
		screen._stage._process(0.05)
		if not screen._handover:
			break
	_check(not screen._handover, "Terminou só a troca pendente")
	var start := e.t
	for i in 15:
		screen._process(1.0 / 30.0)
	_check(absf(e.t - start - 0.5) < 0.035, "Relógio volta a tempo real")
	# Sangue no olho: o árbitro para o relógio, o médico olha e o comando volta para a mão.
	var hurt: RefCounted = e.hurt.skin[mine]
	hurt.strike("cotovelada", 0.7, 1.0, -1.0, false, 0.0, 0.70, -1, Vector2(0.36, 0.31))
	for i in 1500:
		if screen._exam != null or e.finished:
			break
		hurt.eyes.x = 0.95
		screen._process(1.0 / 30.0)
		screen._stage._process(1.0 / 30.0)
	_check(screen._exam != null and screen._exam.live and not screen._pad.visible, "Corte que cega chama o médico no meio do round")
	if screen._exam != null:
		var stopped := e.t
		await _shot("medico")
		var answer := _follow(screen)
		_check(answer.get("answer", -1) in [0, 1] and answer.get("kind") == "corte", "Quem enxerga segue: %s" % [answer])
		_check(screen._state == "round" and e.t == stopped and screen._pad != null and screen._pad.visible and not e.examining(), "O round volta do mesmo ponto, com o comando na mão")
		hurt.clear()
	AppSettings.reduce_motion = true
	screen._pause_menu("lado")
	await _frames(2)
	await _tap("Simular o resto do round")
	# O exame do médico anda no relógio de verdade: numa máquina rápida ele passa de 180 quadros. Só os outros contam.
	var spent := 0
	var limit := Time.get_ticks_msec() + 40000
	while spent < 180 and Time.get_ticks_msec() < limit:
		spent += int(screen._state != "exam")
		if screen._state == "done":
			break
		if screen._state == "corner":
			var buttons := screen.footer().find_children("*", "Button", true, false)
			if not buttons.is_empty():
				buttons[0].pressed.emit()
		if screen._state == "round":
			screen._clock = 99999.0
			screen._skip = true
			screen._process(0.1)
			screen._stage._process(0.1)
		await get_tree().process_frame
	_check(b.status == "feita" and not b.result.is_empty() and not b.reel.is_empty(), "Resultado oficial e replay")
	_check(fa.history.size() == history + 1, "Resultado lançado uma vez no histórico")
	_check(e.s[mine].total.sig_att > 0, "Ações manuais entram nas estatísticas")
	await _shot("resultado")
	GameManager.close_career()
	GameManager.delete_save()
	print("Controle direto · %d falhas" % fails)
	get_tree().quit(int(fails > 0))
