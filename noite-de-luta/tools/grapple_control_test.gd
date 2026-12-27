extends SceneTree
## godot --headless --path . --script res://tools/grapple_control_test.gd
## Mesmo par e mesma intenção armada, com defesa a tempo ou em repouso.

var _checks := 0
var _errors := 0
var _red: Fighter
var _blue: Fighter


func _expect(ok: bool, description: String) -> void:
	_checks += 1
	if not ok:
		_errors += 1
		push_error(description)


func _bout(side: int, seed_value: int, where := "solto") -> FightEngine:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var e := FightEngine.new()
	e.setup(_red, _blue, 1, false, rng)
	e.begin_round()
	e.set_control(side)
	e._pilot._decide[1 - side] = 8.0
	if where == "clinch":
		e._enter_clinch(1 - side)
	elif where in ["pesar", "enquadrar"]:
		e.pos = "chao"
		e.top = side if where == "pesar" else 1 - side
		e.gpos = "guarda"
		e._balance_ground(0.0)
	return e


func _paired(side: int, where: String, attack: String) -> void:
	var defense := "sprawl" if where in ["solto", "clinch"] else where
	var successes := [0, 0]
	var pressures := [0.0, 0.0]
	for n in 256:
		for active in 2:
			var e := _bout(side, n + 801, where)
			e._pilot._preparing = attack
			e._pilot._winds = 0.26
			e.direct_step(0.30, Vector2.ZERO, defense if active == 1 else "")
			if attack == "clinch" and e.pos == "clinch":
				successes[active] += 1
			elif attack == "queda" and e.pos == "chao" and e.top != side:
				successes[active] += 1
			elif attack == "levantar" and e.pos != "chao":
				successes[active] += 1
			elif attack == "passar" and e.gpos != "guarda":
				successes[active] += 1
			pressures[active] += e.direct_control_edge()
	var tag := "Canto %d, %s x %s em %s" % [side, defense, attack, where]
	print("%s · êxitos do atacante sem/com defesa em 256 pares %s" % [tag, successes])
	_expect(successes[0] > successes[1] + 3, tag)
	if defense != "sprawl":
		_expect(pressures[1] > pressures[0], "Leitura do quadril favorece a próxima disputa")


func _window(side: int) -> void:
	var e := _bout(side, 620)
	e._pilot._preparing = "clinch"
	e._pilot._winds = 0.65
	e.direct_step(0.1, Vector2.ZERO, "sprawl")
	var state := e.direct_state()
	_expect(state.entry and state.brace > 0.0 and state.guard == "sprawl", "Aviso e reação no palco")
	_expect(e.s[side].st < 1.0 and e.direct_defense_ready() > 1.5, "Reação consome fôlego e requer base")
	var delta := e._pilot.accuracy(e, 1 - side, "jab", "head")
	e.direct_step(0.46, Vector2.ZERO)
	_expect(e.direct_guard == "" and delta > e._pilot.accuracy(e, 1 - side, "jab", "head"), "Abaixar cedo expõe o rosto e perde a janela")
	e.direct_step(0.2, Vector2.ZERO)
	_expect(e.pos == "clinch", "O clinch entra após a janela")
	e = _bout(side, 501)
	e.direct_step(1.0, Vector2.ZERO, "sprawl")
	var remaining := e.direct_defense_ready()
	e.set_control(1 - side)
	e.set_control(side)
	e.direct_step(0.10, Vector2.ZERO, "sprawl")
	_expect(e.direct_guard == "" and e.direct_defense_ready() < remaining, "Trocar de canto e repetir não rearma a base")
	e.direct_step(1.05, Vector2.ZERO)
	e.direct_step(0.10, Vector2.ZERO, "sprawl")
	_expect(e.direct_guard == "sprawl", "Nova defesa após recuperar a base")
	e.set_control(-1)
	_expect(e.direct_state().is_empty() and e.direct_defense_ready() == 0.0 and e.direct_control_edge() == 0.0, "Devolve o combate ao automático")


func _pressure(side: int) -> void:
	for defense: String in ["pesar", "enquadrar"]:
		var axis := Vector2.RIGHT if defense == "pesar" else Vector2.UP
		var pushing := _bout(side, 372, defense)
		var resting := _bout(side, 372, defense)
		pushing.direct_step(1.0, axis)
		resting.direct_step(1.0, Vector2.ZERO)
		_expect(pushing.direct_actions().has(defense) and pushing.direct_actions().size() <= 8, "Ação de solo por papel")
		_expect(pushing.direct_control_edge() > resting.direct_control_edge(), "Trabalho de quadril em " + defense)
		_expect(pushing.s[side].st < resting.s[side].st, "Custo de deslocar o peso")
		var other := _bout(side, 372, defense)
		for frame in 120:
			other.direct_step(1.0 / 120.0, axis)
		_expect(pushing.direct_state() == other.direct_state() and pushing.rng.state == other.rng.state, "Mesma disputa a 30 e 120 Hz")


func _memory(side: int) -> void:
	var e := _bout(side, 370)
	var ai := 1 - side
	e.plans[ai].distancia = 1
	e.plans[ai].jogo = 0
	var pilot := e._pilot
	pilot.input(Vector2.ZERO, "queda", false)
	_expect(pilot.shot_read(e, side, false) == 0.0, "A IA ignora a fila")
	e.direct_step(0.1, Vector2.ZERO)
	_expect(pilot.shot_read(e, side, false) > pilot.shot_read(e, side, true), "Disfarçar a entrada reduz a pista")
	e = _bout(side, 530, "enquadrar")
	pilot = e._pilot
	e.plans[ai].por_cima = 1
	var attacks := [0, 0]
	for stage in 2:
		e.rng.seed = 812
		for n in 128:
			if pilot._choose(e, ai) == "bater":
				attacks[stage] += 1
		for n in 3:
			e.direct_step(2.2, Vector2.ZERO, "enquadrar")
	_expect(attacks[1] > attacks[0] + 18, "Rival pune o apoio repetido com golpes")


func _initialize() -> void:
	var world := GameWorld.new()
	world.rng.seed = 701
	_red = FighterGenerator.make(world, "M77", 72.0)
	_blue = FighterGenerator.make(world, "M77", 72.0)
	for i in 2:
		_window(i)
		_pressure(i)
		_memory(i)
		_paired(i, "solto", "queda")
		_paired(i, "clinch", "queda")
		_paired(i, "solto", "clinch")
		_paired(i, "pesar", "levantar")
		_paired(i, "enquadrar", "passar")
	print("Defesa de quedas e controle do quadril · %d verificações, %d falhas" % [_checks, _errors])
	quit(int(_errors > 0))
