extends "res://tools/direct_striking_probe.gd"
## godot --headless --script res://tools/boxe_pendulo_probe.gd
## Mesmo sorteio, mesma mão e só uma decisão diferente em cada par.
const Console := preload("res://scripts/ui/components/play_pad.gd")


func _armed(number: int, side: int, kind: String, wind := 0.23) -> FightEngine:
	var e := _fight(number, side)
	e.play_rules = true
	e.dist = 1
	e._pilot.distance = 1.30
	e._pilot._preparing = kind
	e._pilot._winds = wind
	e._pilot._decide[1 - side] = 5.0
	return e


func _dip(kind: String) -> void:
	var high := 0
	var low := 0
	var replies := 0
	for n in PAIRS:
		var side := n % 2
		for moving: bool in [false, true]:
			var e := _armed(5400 + n, side, kind)
			e.direct_step(1.0/30.0, Vector2.RIGHT if moving else Vector2.ZERO, "esquiva" if moving else "")
			e.direct_step(0.24, Vector2.ZERO)
			var card: Dictionary = e.s[1 - side].total
			_expect(card.sig_att == 1, "Ataque único " + kind)
			if not moving:
				high += card.sig_land
				continue
			low += card.sig_land
			if e.direct_opening_kind() != "weave":
				continue
			_expect(kind == "overhand" and card.sig_land == 0 and e._last_defense == "roll", "Só responde sob o arco evitado")
			_expect(e.direct_opening("direto") == 0.0 and e.direct_opening("direto_corpo") > 0.0, "Alvo da resposta")
			_expect(e.direct_opening("uppercut") > 0.0, "Uppercut na subida")
			e.direct_step(0.04, Vector2.ZERO, "uppercut")
			e.direct_step(0.43, Vector2.ZERO)
			_expect(e.s[side].total.sig_att == 1 and e.direct_opening_kind().is_empty(), "Executa uma única resposta")
			for beat: Dictionary in e.beats:
				if beat.get("intercept", "") == "roll":
					replies += 1
	if kind == "overhand":
		_expect(high > low + 10 and replies > PAIRS / 3, "O arco passa por cima e permite a devolução")
	else:
		_expect(low > high + 6 and replies == 0, "A mão que sobe pune a decisão errada")
	print("%s recebido em pé e no pêndulo · %d/%d · respostas %d" % [kind, high, low, replies])


func _jab() -> void:
	var stopped := 0
	var through := 0
	for n in PAIRS:
		var side := n % 2
		var e := _armed(9900 + n, side, "overhand")
		var hands := e._pilot._striking
		for left: float in [0.07, 0.39]:
			_expect(not hands.can_stop(e, side, "jab", "overhand", left), "Fora do tempo de encontro")
		_expect(not hands.can_stop(e, side, "jab", "direto", 0.20), "Não corta reta")
		e.direct_step(0.04, Vector2.ZERO, "jab")
		var cut := int(e.s[side].total.intercepts) > 0
		if cut:
			_expect(e._impact_kind == "clean" and e._pilot._preparing.is_empty(), "Só o jab em cheio desarma o gancho")
			stopped += 1
		e.direct_step(0.50, Vector2.ZERO)
		var attempted := int(e.s[1 - side].total.sig_att)
		if cut:
			_expect(attempted == 0, "A mão cortada não vai para o placar")
		else:
			through += attempted
	_expect(stopped > 5 and through > 5, "Há risco ao tentar interceptar")
	print("Jab de encontro · %d cortes · %d golpes seguiram" % [stopped, through])


func _heights() -> void:
	for i in 2:
		var e := _armed(333, i, "")
		var hands := e._pilot._striking
		var neutral := hands.adjust(e, i, "direto_corpo", "body")
		e._last_defense = "block"
		for j in 3:
			hands.connect_strike(e, i, "jab", false, 0.0)
			_expect(not hands.changing_level(e, i, "jab_corpo_passo"), "Trocar a mão é necessário")
			for frame in 10:
				_expect(hands.anticipated(e, i, "direto_corpo") == (j == 2), "Dicas não entregam a intenção")
			var gain := hands.adjust(e, i, "direto_corpo", "body")
			if j < 2:
				_expect(e.direct_chain("direto_corpo") > 0.0 and gain > neutral, "A luva alta deixa o corpo aberto")
			else:
				_expect(e.direct_chain("direto_corpo") == 0.0 and gain < neutral, "O rival leu a sequência")
			hands.target[i] = "body"
			hands.observe(e, i, "direto_corpo", true)
			hands.break_series(i)
			e.t += 1.0
		e.t += 10.0
		hands.connect_strike(e, i, "jab", false, 0.0)
		_expect(e.direct_chain("direto_corpo") > 0.0, "A leitura expira")
		e.t += 0.40
		_expect(not hands.changing_level(e, i, "direto_corpo"), "A cobertura volta")
		hands.connect_strike(e, i, "jab", true, 0.0, "body")
		_expect(hands.changing_level(e, i, "direto"), "Vale o alvo real da primeira mão")
		e._last_defense = "slip"
		hands.connect_strike(e, i, "jab", false, 0.0)
		_expect(not hands.changing_level(e, i, "direto_corpo"), "Não abriu a guarda no vazio")


func _high_low(n: int, use_link: bool) -> int:
	var i := n % 2
	var e := _armed(5700 + n, i, "")
	var lead := PadMoves.HAND_LEFT if e.direct_stance() == 0 else PadMoves.HAND_RIGHT
	var first := PadMoves.button(e, lead, Vector2.ZERO, false, false, false)
	e.direct_step(0.65, Vector2.ZERO, first)
	# Um golpe que abala o rival também pode atrasar a próxima troca.
	if e.direct_ready() > 0.0:
		e.direct_step(e.direct_ready() + FightEngine.Pilot.STEP, Vector2.ZERO)
	var second := PadMoves.button(e, 1 - lead, Vector2.ZERO, false, true, false)
	if e.direct_chain(second) <= 0.0:
		return -1
	_expect(first == "jab" and second == "direto_corpo", "L2 baixa a outra mão")
	var before := int(e.s[i].total.sig_land)
	if not use_link:
		e._pilot._striking.break_series(i)
	e.direct_step(0.16, Vector2.ZERO, second)
	_expect(e.s[i].total.sig_att == 2, "As duas mãos saíram na semente %d" % (5700 + n))
	return int(e.s[i].total.sig_land) - before


func _change_target() -> void:
	var linked := 0
	var plain := 0
	var pairs := 0
	for n in PAIRS:
		var hit := _high_low(n, true)
		if hit < 0:
			continue
		var isolated := _high_low(n, false)
		_expect(isolated >= 0 and hit >= isolated, "Repetição determinística da série")
		linked += hit
		plain += isolated
		pairs += 1
	_expect(pairs > 30 and linked > plain, "O jab prepara o direto no corpo")
	print("Jab e direto baixo · %d pares · acertos com série %d e sem %d" % [pairs, linked, plain])


func _controllers() -> void:
	var hints := AppSettings.pad_hints
	AppSettings.pad_hints = true
	for side in 2:
		var e := _armed(321, side, "")
		var pad := Console.new()
		root.add_child(pad)
		pad.setup(e, true)
		var r1 := InputEventJoypadButton.new()
		r1.button_index = JOY_BUTTON_RIGHT_SHOULDER
		r1.pressed = true
		pad.handle(r1)
		var stick := InputEventJoypadMotion.new()
		stick.axis = JOY_AXIS_LEFT_X
		stick.axis_value = 1.0 if side == 0 else -1.0
		pad.handle(stick)
		e.direct_step(0.20, pad.direction(), pad.take_action())
		_expect(e.direct_state().weave > 0.0, "Pêndulo pelo controle")
		e._pilot._offer(e, "weave", 0.2)
		pad.sync(e, "4:59", true, false, 0.0)
		var back := "le_tras," if side == 0 else "le_frente,"
		var rear := "norte" if e.direct_stance() == 0 else "oeste"
		_expect(pad._guide == back + rear, "O ícone da resposta respeita o canto e a base")
		r1.pressed = false
		pad.handle(r1)
		stick.axis_value *= -1
		pad.handle(stick)
		var button := InputEventJoypadButton.new()
		button.button_index = JOY_BUTTON_Y if rear == "norte" else JOY_BUTTON_X
		button.pressed = true
		pad.handle(button)
		_expect(pad.take_action() == "uppercut", "A dica executa o uppercut")
		pad.clear_input()
		pad.set_anchors_preset(Control.PRESET_TOP_LEFT)
		pad.size = Vector2(1280, 720)
		pad._device = Console.Device.TOUCH
		pad._layout()
		pad.sync(e, "4:59", true, false, 0.0)
		_expect(pad._links.has("l2"), "Dica de abaixar o alvo pelo toque")
		var touch := InputEventScreenTouch.new()
		touch.pressed = true
		touch.position = pad.get_global_transform_with_canvas() * Vector2(pad._spots.l2.at)
		pad.handle(touch)
		var drag := InputEventScreenDrag.new()
		drag.position = pad.get_global_transform_with_canvas() * Vector2(pad._spots[rear].at)
		pad.handle(drag)
		_expect(pad.take_action() == "direto_corpo", "Deslizar do gatilho à mão de trás mira o corpo")
		pad.free()
		e = _armed(410, side, "")
		e.play_rules = false
		var panel := Pad.new()
		root.add_child(panel)
		panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
		panel.size = Vector2(1180, 660)
		panel.setup(e, true)
		for k: int in [KEY_D if side == 0 else KEY_A, KEY_E]:
			var ev := InputEventKey.new()
			ev.keycode = k
			ev.pressed = true
			panel.handle(ev)
		panel.sync(e, "5:00", true, false, 0.0)
		_expect(panel._step_hint == I18n.t("Pêndulo"), "O painel mostra o gesto")
		e.direct_step(0.17, panel.direction(), panel.take_action())
		_expect(e.direct_state().weave > 0.0, "Pêndulo pelo painel")
		e._pilot._offer(e, "weave", 0.2)
		panel.sync(e, "4:59", true, false, 0.0)
		_expect(panel._next_reply > 0.0 and panel._page == 0, "A dica não troca a página sozinha")
		panel._press("more", -1)
		panel.sync(e, "4:59", true, false, 0.0)
		_expect(panel._openings.has("uppercut") and panel._openings.has("direto_corpo"), "Duas respostas na página de golpes")
		panel.free()
	AppSettings.pad_hints = hints


func _input_sides() -> void:
	for i in 2:
		var e := _armed(502, i, "overhand", 0.56)
		var pad := Console.new()
		root.add_child(pad)
		pad.setup(e, true)
		for k: int in [KEY_SHIFT, KEY_D if i == 0 else KEY_A]:
			var ev := InputEventKey.new()
			ev.keycode = k
			ev.pressed = true
			_expect(pad.handle(ev), "Tecla de esquiva")
		var way := pad.direction()
		var action := pad.take_action()
		_expect(way == Vector2.RIGHT and action == "esquiva", "Entra de frente nos dois cantos")
		e.direct_step(1.0/30.0, way, action)
		var start: float = e.direct_state().weave
		e.direct_step(0.13, Vector2.ZERO)
		_expect(start > 0.0 and e.direct_state().weave > start, "Fase de animação acompanha o motor")
		var step := e._pilot._step
		step.observe(e)
		step.observe(e)
		_expect(step.pursuit(e, 1 - i, 0.0) == "uppercut", "Repetir deixa o pêndulo previsível")
		e.direct_step(0.48, Vector2.ZERO)
		_expect(e.direct_state().weave == 0.0 and e.direct_opening_kind() != "weave", "Entrou cedo demais")
		pad.free()


func _run() -> void:
	var w := GameWorld.new()
	w.rng.seed = 810
	_a = FighterGenerator.make(w, "M70", 72.0, 26, false, "BRA", "boxe")
	_b = FighterGenerator.make(w, "M70", 72.0, 26, false, "NLD", "dutch_kb")
	_input_sides()
	_controllers()
	_heights()
	_change_target()
	_dip("overhand")
	_dip("uppercut")
	_jab()
	print("Boxe · %d verificações · %d falhas" % [_checks, _errors])
	quit(int(_errors > 0))
