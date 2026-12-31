extends SceneTree
## Nocaute disputado (4.47): quem caiu quase apagado ainda luta para ficar na luta, e quem derrubou decide se vai buscar.
## godot --headless --path . --script res://tools/nocaute_disputado_probe.gd
## - o jogador que bate por cima encerra mais lutas do que o que fica olhando;
## - o jogador que caiu e se defende sobrevive mais do que o que não faz nada;
## - quem sobrevive volta a si e a luta segue;
## - no apagão de verdade, cada toque do jogador é um golpe a mais até o árbitro entrar, e sem toque não há golpe.

const DT := 1.0 / 60.0
var bad := 0


func _ok(cond: bool, text: String) -> void:
	print("%s %s" % ["ok   " if cond else "FALHA", text])
	if not cond:
		bad += 1


func _initialize() -> void:
	AppSettings.reduce_motion = false
	var hunt := _batch(0, true)
	var wait := _batch(0, false)
	_ok(hunt.x > wait.x + 0.15, "por cima: batendo encerra %.0f%%, parado %.0f%%" % [hunt.x * 100.0, wait.x * 100.0])
	_ok(hunt.x > 0.35 and hunt.x < 0.92, "quem caiu ainda escapa às vezes: %.0f%% encerradas" % (hunt.x * 100.0))
	var guard := _batch(1, true)
	var limp := _batch(1, false)
	_ok(guard.x < limp.x - 0.10, "por baixo: se defendendo perde %.0f%%, sem reagir %.0f%%" % [guard.x * 100.0, limp.x * 100.0])
	_ok(hunt.y == 0.0 and wait.y == 0.0 and guard.y == 0.0 and limp.y == 0.0, "quem não foi parado voltou a si")
	for touches in [0, 1, 6]:
		await _stage(touches)
	print("Nocaute disputado | falhas %d" % bad)
	quit(1 if bad else 0)


## x: fração encerrada em 14 s; y: quantos seguiram apagados depois disso.
func _batch(role: int, act: bool) -> Vector2:
	var ended := 0
	var stuck := 0
	var n := 90
	for sd in n:
		var w := GameWorld.new()
		w.rng.seed = 40 + sd
		var fa := FighterGenerator.make(w, "M77", 72.0, 0, false, "BRA")
		var fb := FighterGenerator.make(w, "M77", 72.0, 0, false, "USA")
		var e := FightEngine.new()
		var r := RandomNumberGenerator.new()
		r.seed = 900 + sd
		e.setup(fa, fb, 3, false, r, {"narrate": true})
		e.begin_round()
		e.play_rules = true
		e.set_control(0)
		e.direct_step(DT, Vector2.ZERO)
		e._hurt_down(role, "cruzado" if e.STRIKES.has("cruzado") else "gancho", 1.3)
		var secs := 0.0
		while secs < 14.0 and not e.finished:
			var a := ""
			if act and role == 0:
				a = "bater" if e.pos == "chao" and e.top == 0 else ""
			elif act:
				a = "guarda" if fmod(secs, 1.6) < 1.2 else ("repor" if e.pos == "chao" and e.top == 1 else "")
			e.direct_step(DT, Vector2.ZERO, a)
			secs += DT
		if e.finished:
			ended += 1
		elif float(e.s[1 - role].fade) > 0.0:
			stuck += 1
	return Vector2(float(ended) / n, stuck)


func _stage(touches: int) -> void:
	var w := GameWorld.new()
	w.rng.seed = 5
	var fa := FighterGenerator.make(w, "M77", 72.0, 0, false, "BRA")
	var fb := FighterGenerator.make(w, "M77", 72.0, 0, false, "USA")
	var st := FightStage2D.new()
	st.setup(w, fa, fb)
	st.size = Vector2(480, 320)
	st.intro = false
	root.add_child(st)
	await process_frame
	st.set_process(false)
	var base := {"r": 1, "g": "", "pos": "solto", "dist": 1, "top": -1, "cage": false}
	var e := FightEngine.new()
	var r := RandomNumberGenerator.new()
	r.seed = 3
	e.setup(fa, fb, 3, false, r, {"narrate": true})
	e.begin_round()
	e.set_control(0)
	st.set_direct_state(e.direct_state())
	for n in 30:
		st._process(DT)
	st.add_beat({"t": 0.0, "type": "golpe", "side": 0, "k": "direto", "z": "head", "hit": true, "dmg": 1.6}.merged(base))
	var fim := {"t": 0.4, "type": "fim", "side": 0, "m": "KO", "ko": "costas", "follow": 2, "shock": 2.0}.merged(base)
	st.add_beat(fim)
	var left := touches
	var arrived := -1.0
	var opened := false
	var next := 0.0
	for n in 60 * 9:
		st._process(DT)
		opened = opened or st.finishing()
		if left > 0 and st.finishing() and st._end_t > 0.4 and st._end_t >= next:
			if st.pounce():
				left -= 1
			next = st._end_t + 0.2
		if arrived < 0.0 and st.ref_cross().x > 0.5:
			arrived = st._end_t
	_ok(opened, "%d toques: a janela abre" % touches)
	_ok(arrived > 0.0, "%d toques: o árbitro encerra com o X em %.1f s" % [touches, arrived])
	var want := mini(touches, st._hunt)
	_ok(st._follow == want and st._follow_hit == want, "%d toques: %d golpes, %d certos" % [touches, st._follow, st._follow_hit])
	_ok(int(fim.follow) == want, "%d toques: o lance guarda %d para o replay" % [touches, int(fim.follow)])
	_ok(not st.pounce(), "%d toques: depois do árbitro ninguém bate" % touches)
	st.queue_free()
	await process_frame
