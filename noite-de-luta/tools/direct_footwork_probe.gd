extends "res://tools/direct_openings_probe.gd"
## godot --headless --script res://tools/direct_footwork_probe.gd
## A IA já iniciou a reta no momento do passo. Mesma semente nos dois cantos.

func _avoid(number: int, side: int, axis: Vector2, wind := 0.19) -> FightEngine:
	var e := _fight(number, side)
	var p := e._pilot
	# Comparar a entrada, sem a alternativa de puxar para a guarda.
	e.plans[side].por_baixo = 0
	p.distance = 1.18
	p._preparing = "direto"
	p._winds = wind
	p._decide[1 - side] = 4.0
	e.direct_step(0.04, axis, "esquiva")
	e.direct_step(0.56, Vector2.ZERO)
	return e


func _second_exit(e: FightEngine, axis: Vector2) -> void:
	e.direct_step(0.88, Vector2.ZERO)
	e._pilot._preparing = "direto"
	e._pilot._winds = 0.19
	e.direct_step(0.04, axis, "esquiva")
	e.direct_step(1.23, Vector2.ZERO)


func _paired_pivot() -> void:
	var reads := 0
	var guided := 0
	var flat := 0
	var pulls := 0
	for i in PAIRS:
		var side := i % 2
		var a := _avoid(400 + i, side, Vector2.DOWN)
		if a.direct_opening_kind() == "pivot":
			reads += 1
			_expect(a.direct_opening("queda") > 0.0 and a.direct_opening("gancho") > 0.0, "Gancho ou queda")
			_expect(a.direct_opening("direto") == 0.0, "A reta não ganha pelo lado")
			var b := _avoid(400 + i, side, Vector2.DOWN)
			b._pilot._opening = ""
			for e: FightEngine in [a, b]:
				e.direct_step(0.1, Vector2.ZERO, "queda")
				_expect(e.s[side].total.td_att == 1, "Entrada válida %d, %s, %d / %s" % [i, e.pos, e.s[side].total.td_att, e.beats.back().type])
			guided += int(a.s[side].total.td)
			flat += int(b.s[side].total.td)
		var r := _avoid(400 + i, side, Vector2.LEFT)
		if r.direct_opening_kind() == "pull":
			pulls += 1
			_expect(r._last_defense == "lean" and r.direct_opening("direto") > 0.0, "Recuo e direto")
			_expect(r.direct_opening("queda") == 0.0, "Sem entrada pelo recuo")
			r.direct_step(0.1, Vector2.ZERO, "direto")
			var recorded := false
			for beat: Dictionary in r.beats:
				if beat.type == "golpe" and beat.side == side and beat.get("intercept", "") == "lean":
					recorded = true
			_expect(recorded, "Reprise registra a interceptação")
			_expect(r.direct_opening_kind() == "" and r.s[side].total.sig_att == 1, "Uma volta por oportunidade")
	print("%d pares · %d recuos, %d pivôs, quedas com ângulo %d e sem %d" % [PAIRS,pulls,reads,guided,flat])
	_expect(pulls > 32 and reads > 32 and guided > flat, "Vantagem do ângulo nos pares")


func _signal(side: int) -> void:
	var e := _avoid(480, side, Vector2.UP)
	var rival := 1 - side
	var p := e._pilot
	_expect(e.direct_habit(Vector2.UP) == 0.0, "O rival ainda não sabe")
	_second_exit(e, Vector2.UP)
	_expect(e.s[rival].total.sig_att == 2 and e.direct_habit(Vector2.UP) > 0.0 and e.direct_habit(Vector2.DOWN) == 0.0, "Exige repetição pelo mesmo corredor")
	e._trait[rival] = {"chain":1.0}
	e.plans[rival].jogo = 1
	e.dist = 0
	_expect(p._step.pursuit(e, rival, 0.0) == "direto_passo", "Na longa precisa avançar antes de derrubar")
	e.dist = 1
	_expect(p._step.pursuit(e,rival,0.) == "queda", "O wrestler entra junto")
	e._trait[rival] = {}
	_expect(p._step.pursuit(e,rival,0.).begins_with("gancho"), "O boxeador fecha com o gancho")
	e.t += 22.
	_expect(e.direct_habit(Vector2.UP) == 0.0, "Leitura perde validade")
	var early := _avoid(480, side, Vector2.DOWN, 0.55)
	_expect(early.direct_opening_kind().is_empty(), "Fora de tempo")
	var back := _fight(480, side)
	back.space = back._edge(side, -1.)
	back.cage = true
	back.direct_step(0.04,Vector2.LEFT,"esquiva")
	_expect(back._pilot._step.path == Vector2.ZERO, "Sem recuo atravessando a cerca")
	var draws := 0
	for j in 32:
		var low := _fight(300 + j, side)
		low.direct_step(0.1, Vector2.RIGHT, "finta")
		if low.direct_opening_kind() == "alto":
			draws += 1
		_expect(low.direct_opening_kind() != "baixo", "Finta avançando muda o nível")
	_expect(draws > 1 and draws < 32, "Finta pode funcionar ou falhar")


func _run() -> void:
	var w := GameWorld.new()
	w.rng.seed = 810
	_a = FighterGenerator.make(w, "M70", 72.0, 26, false, "BRA", "boxe")
	_b = FighterGenerator.make(w, "M70", 72.0, 26, false, "NLD", "dutch_kb")
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out=") and DisplayServer.get_name() != "headless":
			await _show(w, arg.trim_prefix("--out="))
			quit(int(_errors > 0))
			return
	_paired_pivot()
	for side in 2:
		_signal(side)
	print("Jogo de pernas · %d verificações, %d falhas" % [_checks, _errors])
	quit(int(_errors > 0))


## Com imagem, acrescentar -- --out=PASTA. Reproduz o controle e a transmissão.
func _show(w: GameWorld, path: String) -> void:
	var tv := preload("res://scripts/ui/fight2d/round_broadcast.gd").new()
	var pad := Pad.new()
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	AppSettings.fight_quality = 1
	DirAccess.make_dir_recursive_absolute(path)
	tv.setup(w, _a, _b)
	root.add_child(tv)
	root.add_child(pad)
	await process_frame
	tv.set_process(false)
	tv.custom_minimum_size = Vector2.ZERO
	tv.position.y = pad.header_height()
	tv.size = Vector2(pad.size.x, pad.size.y - pad.header_height() - pad.tray_height())
	for axis: Vector2 in [Vector2.DOWN, Vector2.LEFT]:
		var n := 400
		var e := _avoid(n, 0, axis)
		while e.direct_opening_kind().is_empty() and n < 452:
			n += 1
			e = _avoid(n, 0, axis)
		var step := e.direct_opening_kind()
		_expect(step in ["pull", "pivot"], "Preparou a saída")
		pad.setup(e, false)
		if pad.size.x < pad.size.y:
			pad._device = Pad.Device.TOUCH
		tv.set_direct_state(e.direct_state())
		if axis == Vector2.DOWN:
			for b: Dictionary in e.beats:
				if b.type == "round":
					tv.add_beat(b)
					tv.skip_intro()
			for j in 85:
				tv._process(1./60.)
		for b: Dictionary in e.beats:
			if b.type == "golpe":
				tv.add_beat(b)
		for j in 14:
			tv._process(1./60.)
		pad._axis = axis
		pad.sync(e, "4:59", false, false, 0.033)
		_expect(not pad._step_reward.is_empty(), "Exibe a resposta")
		await process_frame
		await process_frame
		_expect(root.get_texture().get_image().save_png(path.path_join(step + ".png")) == OK, "Gravou a imagem")
		print("%s · %s · semente %d · %s" % [step, pad.size, n, pad._openings.keys()])
		_second_exit(e, axis)
		for b: Dictionary in e.beats:
			if b.type == "golpe" and b.t > 1.0:
				tv.add_beat(b)
		tv.set_direct_state(e.direct_state())
		for j in 65:
			tv._process(1./60.)
		pad.sync(e, "4:57", false, false, 0.033)
		_expect(pad._step_risk, "Rival antecipou")
		await process_frame
		await process_frame
		_expect(root.get_texture().get_image().save_png(path.path_join(step + "-lido.png")) == OK, "Mostrou a leitura")
	tv.free()
	pad.free()
