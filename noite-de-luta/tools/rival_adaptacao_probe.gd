extends SceneTree
## godot --headless --path . --script res://tools/rival_adaptacao_probe.gd
## Repetir a mesma escolha nos dois cantos. Só a memória das ações
## concluídas muda entre as séries, sem levar os danos de uma para outra.
const N := 512
var _a: Fighter
var _b: Fighter
var _errors := 0
var _checks := 0


func _expect(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_errors += 1
		push_error(label)


func _fight(i: int) -> FightEngine:
	var rng := RandomNumberGenerator.new()
	rng.seed = 411
	var e := FightEngine.new()
	e.setup(_a, _b, 1, false, rng)
	e.begin_round()
	e.set_control(1 - i)
	e.plans[i].jogo = 0
	e.plans[i].distancia = 1
	e.plans[i].alvo = 0
	e.dist = 1
	e._pilot.distance = 1.0
	return e


## Gerar as pistas pelo mesmo caminho dos golpes do jogo. Uma troca
## por segundo, a última no segundo 4. A nova dupla herda só a leitura.
func _seen(i: int, actions: Array, age := 0.6) -> FightEngine:
	var trial := _fight(i)
	var pilot := trial._pilot
	for j in actions.size():
		trial.t = 5.0 - actions.size() + j
		var action: String = actions[j]
		trial.dist = 1
		pilot.distance = 1.0
		if action in ["guarda", "guarda_baixa", "esquiva"]:
			pilot.guard = action
			pilot._act(trial, i, "jab")
		else:
			pilot._act(trial, 1 - i, action)
	var e := _fight(i)
	e.t = 4.0 + age
	e._pilot._rival = pilot._rival
	return e


func _choices(e: FightEngine, i: int) -> PackedStringArray:
	var series := PackedStringArray()
	# Uma nova semente por decisão evita que o consumo variável de
	# sorteios de uma técnica troque a amostra da decisão seguinte.
	for sample in N:
		e.rng.seed = 73901 + sample
		series.append(e._pilot._choose(e, i))
	return series


func _head(series: PackedStringArray) -> int:
	var count := 0
	for kind in series:
		if FightEngine.STRIKES.has(kind) and FightEngine.STRIKES[kind].zone == "head":
			count += 1
	return count


func _defense(i: int, base: PackedStringArray) -> void:
	var high := ["guarda", "guarda"]
	var low := ["guarda_baixa", "guarda_baixa"]
	var vs_high := _choices(_seen(i, high), i)
	var vs_low := _choices(_seen(i, low), i)
	var after := _choices(_seen(i, high, 11.0), i)
	print("Canto %d · cabeça em %d escolhas · neutra %d · alta %d · baixa %d · alta antiga %d" %
		[i, N, _head(base), _head(vs_high), _head(vs_low), _head(after)])
	_expect(_head(vs_high) < _head(base) - 16, "Busca a linha baixa")
	_expect(_head(vs_low) > _head(base) + 16, "Aproveita o rosto descoberto")
	_expect(_choices(_seen(i, ["guarda_baixa"]), i) == base, "Uma cobertura isolada não basta")
	_expect(after == base, "Não persegue uma defesa antiga")
	var e := _seen(i, low)
	for d in 3:
		e.dist = d
		e._pilot.distance = float(d)
		var k := e._pilot._rival.setup_attack(e, i, 0.99)
		_expect(e.POOL[d].has(k) and e.STRIKES[k].zone == "head", "Arma alta dentro do alcance")
	e.plans[i].alvo = 2
	_expect(e._pilot._rival.setup_attack(e, i, 0.99) == "", "Respeita o alvo indicado pelo córner")


func _pattern(i: int, base: PackedStringArray) -> void:
	var straights := ["jab", "direto"]
	var swings := ["gancho", "overhand"]
	var kicks := ["chute_baixo", "chute_corpo"]
	var e := _seen(i, straights)
	var line := _choices(e, i)
	var more := _choices(_seen(i, ["jab", "direto", "jab"]), i)
	var hook := _seen(i, swings)
	var leg := _seen(i, kicks)
	var meet := _choices(hook, i)
	var close := _choices(leg, i)
	print("Canto %d · em %d escolhas · direto com desvio %d/%d/%d · jab de encontro %d/%d · direto com passo %d/%d" %
		[i, N, base.count("direto_desvio"), line.count("direto_desvio"), more.count("direto_desvio"),
		base.count("jab_encontro"), meet.count("jab_encontro"), base.count("direto_passo"), close.count("direto_passo")])
	_expect(line.count("direto_desvio") > base.count("direto_desvio") + 8, "Responde fora do eixo")
	_expect(more.count("direto_desvio") > line.count("direto_desvio"), "Repetição reforça a leitura")
	_expect(meet.count("jab_encontro") > base.count("jab_encontro") + 12, "Intercepta o arco")
	_expect(close.count("direto_passo") > base.count("direto_passo") + 12, "Encurta contra chutes")
	_expect(_choices(_seen(i, ["jab"]), i) == base, "Um golpe não é padrão")
	_expect(_choices(_seen(i, straights, 0.10), i) == base, "Sem resposta instantânea")
	_expect(_choices(_seen(i, straights, 5.5), i) == base, "Leitura expirou")
	_expect(_choices(_seen(i, ["jab", "direto", "gancho"]), i) == base, "Variação despista o rival")
	var state := e.rng.state
	for duel: FightEngine in [e, hook, leg]:
		duel._pilot._rival.recover(duel, i, 1.6, 0.4)
	_expect(absf(e._pilot._rival.exit_arc) > absf(hook._pilot._rival.exit_arc), "Sai da linha das retas")
	_expect(leg._pilot._rival.distance_change > hook._pilot._rival.distance_change, "Respeita o alcance do arco")
	_expect(state == e.rng.state, "Saída sem sorteio")
	leg.plans[i].jogo = 2
	leg._trait[i] = {"chain": 1.0}
	var rival := leg._pilot._rival
	_expect(rival.punish(leg, i, 0.99, 0.0) == "queda", "Lutador de queda aproveita o chute repetido")
	leg.dist = 0
	leg._pilot.distance = 0.0
	_expect(rival.punish(leg, i, 0.99, 0.0) == "direto_passo", "Na longa tem que entrar")
	leg.dist = 1
	leg._pilot.distance = 1.0
	leg.s[i].st = 0.20
	_expect(rival.punish(leg, i, 0.99, 0.0).is_empty(), "Sem fôlego recompõe a base")
	e._pilot.input(Vector2.LEFT, "jab", false)
	var left := _choices(e, i)
	e._pilot.input(Vector2.RIGHT, "queda", false)
	_expect(left == _choices(e, i) and left == line, "Comando futuro não interfere na decisão")
	e._pilot.reset_position(e)
	_expect(_choices(e, i) == base, "Mudança de posição limpa o histórico")


func _initialize() -> void:
	var world := GameWorld.new()
	world.rng.seed = 231
	_a = FighterGenerator.make(world, "M77", 72.0, 28, false, "BRA", "boxe")
	_b = FighterGenerator.make(world, "M77", 72.0, 26, false, "NLD", "dutch_kb")
	for i in 2:
		var base := _choices(_seen(i, []), i)
		_defense(i, base)
		_pattern(i, base)
	print("Adaptação do rival · %d verificações · %d falhas" % [_checks, _errors])
	quit(int(_errors > 0))
