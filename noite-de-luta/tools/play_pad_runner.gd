extends "res://tools/menus_navegacao_runner.gd"
## O modo jogo por dentro da tela da luta: controle, teclado, toque, anel da finalização.
## XDG_DATA_HOME isolado, para não tocar na carreira de quem executa.
## godot --headless --path . --script res://tools/design_shots.gd -- --runner=play_pad_runner
## Com tela (xvfb) grava as capturas em --out. `--vista=2d` ou `--vista=octagon3d`.
const PlayPad := preload("res://scripts/ui/components/play_pad.gd")
const DT := 1.0 / 30.0
var _s: FightScreen
var _still := true


func _button(b: JoyButton, down: bool) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = b
	ev.pressed = down
	get_viewport().push_input(ev, true)


func _axis(a: JoyAxis, value: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = a
	ev.axis_value = value
	get_viewport().push_input(ev, true)


func _key(k: Key, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.pressed = down
	get_viewport().push_input(ev, true)


func _finger(id: int, at: Vector2, down: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = id
	ev.device = 0
	ev.pressed = down
	ev.position = _s._pad.get_global_transform_with_canvas() * at
	get_viewport().push_input(ev, true)


## Só a captura desenha. Sem placa de vídeo, desenhar a espera tomava quase todo o tempo da prova.
func _shot(name: String) -> void:
	RenderingServer.render_loop_enabled = true
	await super._shot(name)
	RenderingServer.render_loop_enabled = DisplayServer.get_name() == "headless"


## Anda a tela e o palco no mesmo relógio, sem depender da máquina.
func _run_for(secs: float) -> void:
	for i in roundi(secs / DT):
		_s._pad._process(DT)
		_s._process(DT)
		_s._stage._process(DT)


## Volta os dois à média distância, prontos, com o rival parado.
func _stand(dist := 1) -> void:
	var e := _s._e
	var p := e._pilot
	e.pos = "solto"
	e.top = -1
	e.tie_owner = -1
	e.space = 0.0
	e.cage = false
	e.dist = dist
	p.distance = dist
	p.reset_position(e)
	for i in 2:
		p._cool[i] = 0.0
		p.rebase[i] = 0.0
		p._decide[i] = 30.0
		p._link[i] = 0.0
		e.s[i].rock = 0.0
	p._shared = 0.0
	p._queued = ""
	p.guard = ""
	_s._pad.clear_input()
	_s._stage._queue.clear()


func _last(side: int) -> String:
	for k in range(_s._e.beats.size() - 1, -1, -1):
		if int(_s._e.beats[k].get("side", -1)) == side:
			return String(_s._e.beats[k].get("k", _s._e.beats[k].type))
	return ""


func _strike(b: JoyButton, want: String, what: String, dist := 1) -> void:
	_stand(dist)
	var mine := _s._e.control_side
	_button(b, true)
	_run_for(0.1)
	_button(b, false)
	_check(_last(mine) == want, "%s: esperava %s, veio %s" % [what, want, _last(mine)])


func _force_ring(side: int, attacker: int, hold: String, sid: String) -> void:
	var e := _s._e
	for k in 30:
		_stand()
		e.pos = "chao"
		e.gpos = hold
		e.top = attacker
		e._pilot._grip = [1.0, 1.0]
		# O palco também precisa saber que a dupla já está no chão.
		_s._stage.st.merge({"pos": "chao", "g": hold, "top": attacker}, true)
		e._sub_attempt(attacker, sid)
		if e.direct_duel != null:
			return
	_check(false, "Disputa não abriu")


## Abre uma luta de carreira pela porta de sempre. Devolve se a tela da luta entrou.
func _enter() -> bool:
	var view := "2d"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--vista="):
			view = arg.trim_prefix("--vista=")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(5)
	await UIManager.screens_ready()
	AppSettings.fight_view = view
	AppSettings.fight_controls = "jogo"
	AppSettings.pad_level = "amador"
	AppSettings.no_rigs = false
	AppSettings.fight_speed = 0
	AppSettings.reduce_motion = _still
	RenderingServer.render_loop_enabled = DisplayServer.get_name() == "headless"
	if GameManager.has_save():
		printerr("Use uma pasta de dados vazia para o ensaio.")
		return false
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
	var fa := FighterGenerator.make(w, "M70", 74.0, 27, false, "BRA", "muay_thai")
	var fb := FighterGenerator.make(w, "M70", 72.0, 29, false, "USA", "bjj")
	fa.team_id = w.user_team_id
	fa.southpaw = false
	fa.contract = {"cut": 0.2, "fights": 5}
	w.fighters[fa.id] = fa
	w.fighters[fb.id] = fb
	var b := Matchmaker.make_bout(w, ev, fa, fb)
	w.pops.clear()
	GameManager.start_career(w)
	UIManager.goto("hub")
	UIManager.push("fight_plan", {"bout": b.id})
	await _frames(5)
	for button: Button in UIManager.current().footer().find_children("*", "Button", true, false):
		if button.text.to_lower() == "lutar":
			button.pressed.emit()
			break
	if not UIManager.current() is FightScreen:
		_check(false, "Botão Lutar")
		return false
	_s = UIManager.current() as FightScreen
	return true


func _run() -> void:
	if not await _enter():
		get_tree().quit(1)
		return
	_s.set_process(false)
	await _frames(5)
	var e := _s._e
	var pad: Control = _s._pad
	pad.set_process(false)
	_s._stage.set_process(false)
	_check(pad is PlayPad, "O modo jogo é o padrão")
	_check(e.play_rules, "Regras de jogo ligadas pela tela")
	_run_for(0.2)
	var mine := e.control_side
	var toward := 1.0 if mine == 0 else -1.0
	e.set_plan(mine, e.plans[mine].merged({"base": 0}, true))
	_check(e.direct_stance() == 0, "Base ortodoxa no ensaio")

	# Mão e perna de cada lado, força, técnica e altura.
	_strike(JOY_BUTTON_X, "jab", "Soco da esquerda")
	_strike(JOY_BUTTON_Y, "direto", "Soco da direita")
	_strike(JOY_BUTTON_B, "chute_corpo", "Chute da direita")
	_strike(JOY_BUTTON_A, "chute_redondo_frente", "Chute da esquerda")
	_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	_stand()
	_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	_button(JOY_BUTTON_B, true)
	_run_for(0.1)
	_check(_last(mine) == "chute_baixo", "L2 baixa o chute: " + _last(mine))
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	_button(JOY_BUTTON_B, false)
	_stand()
	_button(JOY_BUTTON_LEFT_SHOULDER, true)
	_button(JOY_BUTTON_B, true)
	_run_for(0.1)
	_check(_last(mine) == "chute_alto", "L1 pede técnica: " + _last(mine))
	_stand()
	_axis(JOY_AXIS_LEFT_X, toward)
	_button(JOY_BUTTON_X, true)
	_run_for(0.1)
	_check(_last(mine) == "gancho", "Direção pede força: " + _last(mine))
	_button(JOY_BUTTON_X, false)
	_axis(JOY_AXIS_LEFT_X, 0.0)

	# Movimento e defesa.
	_stand(0)
	var before := e.direct_range
	_axis(JOY_AXIS_LEFT_X, toward)
	_run_for(0.07)
	_axis(JOY_AXIS_LEFT_X, 0.0)
	# O passo é de quem tocou: o rival que mede a distância cede terreno logo depois, e isso não é do comando.
	var stepped := 0.0
	for k in 10:
		_run_for(0.034)
		stepped = maxf(stepped, e.direct_range - before)
	_check(stepped > 0.10, "Toque seco dá um passo: %.2f" % stepped)
	_stand(0)
	before = e.direct_range
	_button(JOY_BUTTON_LEFT_STICK, true)
	_run_for(0.45)
	_check(e.direct_range - before > stepped, "Clique avança mais que o passo")
	_stand()
	_button(JOY_BUTTON_RIGHT_SHOULDER, true)
	_run_for(0.1)
	_check(e.direct_guard == "guarda", "R1 bloqueia em cima")
	_axis(JOY_AXIS_LEFT_X, -toward)
	_run_for(0.07)
	_check(e.direct_guard == "esquiva", "R1 com o analógico esquiva: " + e.direct_guard)
	_stand()
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_run_for(0.1)
	_check(e.direct_guard == "guarda_baixa", "R2 bloqueia embaixo")
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_stand()
	_axis(JOY_AXIS_RIGHT_X, -toward)
	_run_for(0.1)
	_check(e._pilot.anchored, "Para trás tranca a base")
	e._pilot._preparing = "queda"
	e._pilot._winds = 0.30
	_run_for(0.1)
	_check(e.direct_guard == "sprawl", "Base trancada responde à entrada: " + e.direct_guard)
	_axis(JOY_AXIS_RIGHT_X, 0.0)

	# O analógico direito agarra.
	_stand()
	_axis(JOY_AXIS_RIGHT_X, toward)
	_run_for(0.1)
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	_check(e.beats.any(func(row: Dictionary): return row.type in ["clinch", "solta"] and int(row.side) in [0, 1]), "Clinch no analógico direito")
	_stand()
	var shots := int(e.s[mine].total.td_att)
	_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	_axis(JOY_AXIS_RIGHT_X, toward)
	_run_for(0.1)
	_check(int(e.s[mine].total.td_att) == shots + 1, "L2 com o analógico direito derruba")
	_stand()
	await _shot("1-em-pe")

	# Anel, dos dois lados, com o analógico dirigindo a barra certa.
	for role in 2:
		var attacker := mine if role == 0 else 1 - mine
		_force_ring(mine, attacker, "costas" if role else "lateral", "mata_leao" if role else "kimura")
		_run_for(0.1)
		var duel := e.direct_duel
		_check(pad._ring.active(), "Anel aparece")
		_check(e.direct_state().side == mine, "Quem joga não muda")
		if role == 0:
			# Quem ataca segue a barra do outro.
			for k in 80:
				if duel.best > 0.62 or e.direct_duel == null:
					break
				var goal := Vector2.from_angle(float(duel.at[1]) * TAU)
				_axis(JOY_AXIS_LEFT_X, goal.x)
				_axis(JOY_AXIS_LEFT_Y, goal.y)
				_run_for(DT)
			_check(duel.best > 0.5, "Analógico leva a barra: %.2f" % duel.best)
			await _shot("2-anel-ataque")
		else:
			for k in 30:
				if e.direct_duel == null:
					break
				var goal := Vector2.from_angle((float(duel.at[0]) + 0.5) * TAU)
				_axis(JOY_AXIS_RIGHT_X, goal.x)
				_axis(JOY_AXIS_RIGHT_Y, goal.y)
				_run_for(DT)
			_check(duel.meter < 0.5, "Fugir baixa a barra: %.2f" % duel.meter)
			await _shot("3-anel-defesa")
		for axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y]:
			_axis(axis, 0.0)
		if e.finished:
			break
		e._submission = null
	if not e.finished:
		_stand()
		e.pos = "chao"
		e.gpos = "meia"
		e.top = mine
		_run_for(0.1)
		_axis(JOY_AXIS_RIGHT_Y, -1.0)
		var tries := int(e.s[mine].total.adv)
		_run_for(0.1)
		_axis(JOY_AXIS_RIGHT_Y, 0.0)
		_check(int(e.s[mine].total.adv) >= tries and e.pos == "chao", "Transição menor no chão")
		await _shot("4-chao")

		# Teclado e toque chegam às mesmas ações.
		_stand()
		_key(KEY_I, true)
		_run_for(0.1)
		_key(KEY_I, false)
		_check(_last(mine) == "direto", "Teclado: " + _last(mine))
		_check(not pad.uses_gamepad(), "Teclado assume")
		_stand()
		_finger(0, Vector2(4, 4), true)
		_finger(0, Vector2(4, 4), false)
		_check(pad._spots.has("oeste"), "Toque mostra os botões")
		_finger(1, pad._spots.oeste.at, true)
		_run_for(0.1)
		_finger(1, pad._spots.oeste.at, false)
		_check(_last(mine) == "jab", "Toque: " + _last(mine))
		_stand()
		_finger(2, pad._spots.r1.at, true)
		_finger(3, pad._spots.le.at + Vector2(0, -float(pad._spots.le.r) * 0.7), true)
		_run_for(0.07)
		_check(e.direct_guard == "esquiva", "Dois dedos esquivam: " + e.direct_guard)
		_finger(2, pad._spots.r1.at, false)
		_finger(3, pad._spots.le.at, false)
		_run_for(0.4)
		_check(pad.direction() == Vector2.ZERO, "Soltar o dedo solta o analógico")
		_stand()
		_run_for(0.1)
		await _shot("5-toque")
		var gap := false
		var keys: Array = pad._spots.keys()
		for i in keys.size():
			for j in range(i + 1, keys.size()):
				var one: Dictionary = pad._spots[keys[i]]
				var two: Dictionary = pad._spots[keys[j]]
				if (one.at as Vector2).distance_to(two.at) < one.r + two.r:
					gap = true
					printerr("Botões encostados: ", keys[i], " ", keys[j])
		_check(not gap, "Botões não se sobrepõem")
		_force_ring(mine, mine, "lateral", "kimura")
		_run_for(0.5)
		await _shot("6-anel-toque")
		e._submission = null
		_stand()
		_s._pause_menu()
		await _frames(3)
		await _shot("7-pausa")
		ControlGuide.open()
		await _frames(3)
		await _shot("8-guia")
		UIManager.close_modal()
		await _frames(2)
		if UIManager.has_modal():
			UIManager.close_modal()
		await _frames(2)
		AppSettings.fight_controls = "painel"
		_s._swap_pad()
		_check(_s._pad != null and not _s._pad is PlayPad and e.control_side == mine, "Trocar de comandos mantém o atleta")
		AppSettings.fight_controls = "jogo"
	GameManager.close_career()
	GameManager.delete_save()
	print("Modo jogo · %d falhas" % fails)
	get_tree().quit(int(fails > 0))
