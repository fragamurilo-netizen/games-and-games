extends Node
## Exercita os controles de cobrança na escala regulamentar. Avança o
## relógio apenas depois da bola em jogo para testar intervalo e desempate.
const DT := 1.0 / 60.0
var bad := 0
var count := 0


func _ready() -> void:
	Cast.stub = true
	Sport.draw_anim = false
	var duration: int = Save.opt("dur")
	Save.d.opcoes.dur = 3
	for id in ["fut_m", "fut_f", "futsal_m", "areia_m"]:
		_run(id)
	Save.d.opcoes.dur = duration
	print("Controles, grupos e relógio · %d verificações, %d falhas" % [count, bad])
	get_tree().quit(int(bad > 0))


func _check(ok: bool, label: String) -> void:
	count += 1
	if not ok:
		print("FALHA ", label)
		bad += 1


func _frame(s: TeamSport) -> void:
	if Ctl.bot_on:
		s._bot(DT)
	Ctl.poll(DT)
	s.t += DT
	s._tick(DT)


func _run(id: String) -> void:
	seed(917)
	var ev := Tournament.configure(Roster.event(id))
	var s := TeamSport.new()
	var hud := Hud.new()
	add_child(s)
	add_child(hud)
	hud.sport = s
	hud.set_process(false)
	s.setup(ev, Roster.make(ev, "BRA", 917), hud, 91)
	Cast.wait(Cast.start(s.specs()))
	s.build()
	Ctl.clear()
	Ctl.bot_on = false
	s.phase = "play"
	s._open()
	_check(s.T_reg == float(s.C.min) * 60.0, id + " · minutos regulamentares")
	var start := s.first_ko
	for controller in ["manual", "bot", "sem comando"]:
		Ctl.clear()
		Ctl.bot_on = controller == "bot"
		s._kickoff(0)
		var support: Mover = s.kick.support
		var before := s.tm
		var possessed := float(s.stats.posse[0])
		var released := false
		var first_press := INF
		var toque := false
		for frame in 540:
			if controller == "manual" and s.own != null and s.pend.is_empty():
				var pad := InputEventJoypadButton.new()
				pad.button_index = Ctl.button("a")
				# um toque: aperta num quadro e solta no seguinte. O passe sai ao soltar, com a força do tempo apertado
				toque = not toque
				pad.pressed = toque
				Ctl.feed(pad)
			_frame(s)
			if not s.pend.is_empty():
				first_press = minf(first_press, s.own_t)
			if s.rcv != null:
				released = true
				if controller == "manual":
					_check(s.rcv == support, id + " · apoio sem direcional")
				break
		_check(released, id + " · saída sem travar " + controller)
		_check(is_equal_approx(s.tm, before), id + " · relógio no contato " + controller)
		_check(is_equal_approx(float(s.stats.posse[0]), possessed), id + " · espera sem posse " + controller)
		_frame(s)
		_check(is_equal_approx(s.tm, before + DT), id + " · relógio após o toque " + controller)
		if controller == "manual":
			_check(first_press < DT * 2.5, id + " · primeira leitura do botão")
		elif controller == "sem comando":
			_check(first_press >= 3.95, id + " · espera pelo comando")
	Ctl.clear()
	Ctl.bot_on = true
	for action in ["lateral", "tiro", "escanteio", "falta"]:
		for side in 2:
			var p := Vector3(s.HW, 0, 0)
			if action == "tiro":
				p = s.goal_of(1 - side) + Vector3.RIGHT * 4.2
			elif action == "escanteio":
				p += s.goal_of(side)
			elif action == "falta":
				p = s.goal_of(side) * 0.27
			s._restart(side, p, action)
			var before := s.tm
			var attempts := s.shots
			for frame in 1080:
				_frame(s)
				if s.shots > attempts:
					break
			if s.pitch != "campo":
				_check(is_equal_approx(s.tm, before), "%s · relógio parado em %s" % [id, action])
			_check(s.shots > attempts, "%s · robô %d não travou em %s" % [id, side, action])
	s._kickoff(start)
	s.st = "jogo"
	s.tm = s.T_reg / float(s._regulation().n) - DT * 0.5
	_frame(s)
	_check(s.per == 1 and s.kick.s == 1 - start, id + " · troca de saída no intervalo")
	s.st = "jogo"
	s.tm = s.T_reg - DT * 0.5
	s.pts = [1, 1]
	if s.pitch != "campo":
		# o futsal também começa em grupos, onde o empate vale; aqui interessa a prorrogação do mata-mata
		s.cup = null
	_frame(s)
	if s.pitch == "campo":
		_check(not s.live and s.extra == 0 and s.stage == "g1" and s.cup.stage == "g2", id + " · empate nos grupos")
		_check(s.cup != null and s.cup.table[s.me].points == 1, id + " · um ponto pelo empate")
		s._swap()
		_check(s.live and s.stage == "g2" and s.tm == 0.0 and s.st == "parada" and s.kick.tipo == "saida", id + " · nova partida")
	else:
		_check(s.extra == 1 and s.T_all == s.T_reg + 60 * int(s._regulation().min_extra), id + " · empate no mata-mata")
	print("RELÓGIO %s · %.0f s · %s" % [id, s.T_reg, s.stage])
	Ctl.clear()
	s.free()
	hud.free()
