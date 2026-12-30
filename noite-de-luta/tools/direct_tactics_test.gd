extends SceneTree
## godot --headless --script res://tools/direct_tactics_test.gd
## O mesmo par, de ambos os lados, com leituras opostas do último round.

var _checks := 0
var _errors := 0


func _expect(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_errors += 1
		push_error(label)


func _choice_count(e: FightEngine, i: int, action: String) -> int:
	var n := 0
	e.rng.seed = 3127
	for j in 128:
		if e._pilot._choose(e, i) == action:
			n += 1
	return n


func _match(a: Fighter, b: Fighter, i: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var e := FightEngine.new()
	e.setup(a, b, 3, false, rng)
	e.round_no = 2
	e.begin_round()
	e.set_control(1 - i)
	var pilot := e._pilot
	var plan: Dictionary = e.plans[i]
	plan.distancia = 1
	plan.jogo = 0
	plan.postura = 2
	e.corner_balance[i] = 2
	e.t = 185.0
	e._read_clock()
	_expect(pilot._target_distance(e, i) == 1, "Ainda há tempo para medir a distância")
	e.t = 285.0
	e._read_clock()
	_expect(pilot._target_distance(e, i) == 2, "Aperta o passo para buscar o desfecho")
	e.s[i].st = 0.16
	e._read_clock()
	_expect(pilot._target_distance(e, i) == 1, "Sem reserva, não acelera a aproximação")
	e.s[i].st = 1.0
	e.corner_balance[i] = -2
	e._read_clock()
	_expect(pilot._target_distance(e, i) == 0, "O atleta em vantagem mede de fora")
	e.space = e._edge(i, -0.96)
	_expect(pilot._target_distance(e, i) == 1, "Sem saída junto da grade")
	e.space = 0.0
	plan.jogo = 2
	_expect(pilot._target_distance(e, i) == 2, "Especialista em quedas mantém a pressão")
	e.s[i].rock = 0.59
	e._read_clock()
	_expect(pilot._target_distance(e, i) == 0, "Atordoado, respeita o risco")
	e.s[i].rock = 0.0
	e._read_clock()
	var before := rng.state
	pilot.input(Vector2.LEFT, "jab", false)
	var first := pilot._choose(e, i)
	rng.state = before
	pilot.input(Vector2.RIGHT, "queda", false)
	_expect(pilot._choose(e, i) == first, "Não lê o comando pendente")
	e.pos = "chao"
	e.top = i
	e.gpos = "montada"
	plan.por_cima = 3
	_expect(_choice_count(e, i, "levantar") == 0, "Preserva a montada quando está vencendo")
	plan.por_cima = 2
	var ahead := _choice_count(e, i, "dominar")
	e.ground_warned = true
	_expect(_choice_count(e, i, "dominar") == 0, "Responde à advertência por inatividade")
	e.ground_warned = false
	e.corner_balance[i] = 2
	e._read_clock()
	var behind := _choice_count(e, i, "dominar")
	_expect(ahead > behind + 24, "A desvantagem reduz a amarração")
	plan.por_cima = 1
	e.t = FightEngine.ROUND_S - 1.0
	_expect(_choice_count(e, i, "bater") == 128, "Sem tempo para apertar uma chave no último segundo")


func _footwork(a: Fighter, b: Fighter, i: int) -> void:
	var e := FightEngine.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 106
	e.setup(a, b, 3, false, rng)
	e.begin_round()
	e.set_control(1 - i)
	e.plans[i].distancia = 1
	e.plans[i].jogo = 0
	var pilot := e._pilot
	var before := rng.state
	_expect(pilot._read_exit(e, i) == 0.0, "Sem perigo mede de frente")
	pilot._repeated[1 - i] = 1.0
	_expect(absf(pilot._read_exit(e, i)) > 0.0, "Circula ao reconhecer a sequência")
	pilot._repeated[1 - i] = 0.0
	e.space = e._edge(i, -0.90)
	e.cage = true
	pilot._pivot_goal = pilot._read_exit(e, i)
	var angle := pilot._pivot_goal
	pilot._circle(e, i, 0.07)
	var first := absf(pilot._pivot_speed)
	_expect(first > 0.0 and first < absf(angle), "Primeiro passo ganha velocidade com apoio")
	pilot._pivot_goal = -angle
	pilot._circle(e, i, 0.03)
	_expect(angle * pilot._pivot_speed > 0.0, "Freia antes da inversão")
	pilot._pivot_goal = angle
	for step in 60:
		pilot._move(e, 1.0 / 60.0)
	_expect(absf(e.space) < 0.83 and absf(e.lane) > 0.06 and e.s[i].total.escapes == 1, "Sai da grade uma vez")
	_expect(before == rng.state, "Passo não consome sorteios")
	var healthy := absf(pilot._pivot_speed)
	e.s[i].legs = 1.0
	e.s[i].sting = 0.86
	for step in 30:
		pilot._circle(e, i, 1.0 / 60.0)
	_expect(absf(pilot._pivot_speed) < healthy, "Perna castigada limita a saída")
	e.s[i].legs = 0.0
	e.s[i].sting = 0.0
	e.space = e._edge(i, -0.96)
	e.dist = 2
	var clinches := _choice_count(e, i, "clinch")
	e.s[i].rock = 0.86
	_expect(_choice_count(e, i, "clinch") > clinches + 20, "Abalado procura a amarração")
	e.dist = 0
	_expect(_choice_count(e, i, "clinch") == 0, "Fora do alcance não tenta agarrar")
	pilot.switch_to(i)
	_expect(pilot._pivot_goal == 0.0 and pilot._pivot_speed == 0.0, "Trocar de lado encerra a saída")


func _initialize() -> void:
	var w := GameWorld.new()
	w.rng.seed = 701
	var a := FighterGenerator.make(w, "M77", 72.0)
	var b := FighterGenerator.make(w, "M77", 72.0)
	for i in 2:
		_match(a, b, i)
		_footwork(a, b, i)
	print("Leitura tática no controle direto · %d verificações, %d falhas" % [_checks, _errors])
	quit(int(_errors > 0))
