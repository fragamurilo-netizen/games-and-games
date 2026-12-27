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


func _initialize() -> void:
	var w := GameWorld.new()
	w.rng.seed = 701
	var a := FighterGenerator.make(w, "M77", 72.0)
	var b := FighterGenerator.make(w, "M77", 72.0)
	for i in 2:
		_match(a, b, i)
	print("Leitura tática no controle direto · %d verificações, %d falhas" % [_checks, _errors])
	quit(int(_errors > 0))
