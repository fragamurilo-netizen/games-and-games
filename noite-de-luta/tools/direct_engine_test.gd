extends SceneTree
## godot --headless --path . --script res://tools/direct_engine_test.gd
## A luta de teste é gerada uma vez. Variar a leitura de entrada e o FPS
## não deve mudar nenhuma decisão do árbitro nem os lances da reprise.

var _checks := 0
var _errors := 0
var _a: Fighter
var _b: Fighter
var _grappler: Fighter


func _expect(ok: bool, tag: String) -> void:
	_checks += 1
	if not ok:
		_errors += 1
		push_error("Falhou: " + tag)


func _fight(side: int, number := 73, opts := {}) -> FightEngine:
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	var e := FightEngine.new()
	e.setup(_a, _b, 1, false, rng, opts)
	e.begin_round()
	e.set_control(side)
	return e


func _input_test() -> bool:
	for i in 2:
		var e := _fight(i)
		e.plans[1-i].distancia = 1
		e.plans[1-i].jogo = 0
		var base := e.direct_stance()
		e.direct_step(1.0 / 60.0, Vector2.RIGHT, "trocar_base")
		e.direct_step(1.0 / 60.0, Vector2.RIGHT)
		_expect(e.direct_stance() == 1 - base and e.direct_state().stances[i] == 1 - base, "troca de base")
		e.direct_step(0.9, Vector2(1.0, 1.0))
		_expect(e.direct_range > 1.0 and e._edge(i, e.space) > 0.0 and e._edge(i, e.lane) > 0.0, "sentido %d" % i)
		e = _fight(i)
		e.direct_step(0.1, Vector2.ZERO, "jab")
		var beat: Dictionary = e.beats.back()
		_expect(beat.get("direct", false) and beat.side == i and beat.get("k") == "jab", "jab do canto %d" % i)
		_expect(e.s[i].total.sig_att == 1 and e.s[1-i].total.sig_att == 0 and e.s[i].st < 1.0, "estatística e custo")
		var lock := e.direct_ready()
		e.set_control(1 - i)
		e.set_control(-1)
		e.set_control(i)
		_expect(e.direct_ready() == lock, "troca preserva recuperação")
		e.direct_step(0.05, Vector2.ZERO, "direto")
		_expect(e.s[i].total.sig_att == 1 and e.direct_feedback_time > 0.0, "sem ataque simultâneo")
		e.direct_step(maxf(0.0, e.direct_ready() - 0.12), Vector2.ZERO)
		e.direct_step(0.21, Vector2.ZERO, "direto")
		_expect(e.s[i].total.sig_att == 2 and e.beats.back().get("k") == "direto", "sequência guardada")
		e = _fight(i)
		e.direct_step(0.2, Vector2.ZERO, "guarda")
		_expect(e.direct_guard == "guarda", "manter guarda")
		e.direct_step(0.1, Vector2.ZERO)
		_expect(e.direct_guard == "", "soltar guarda")
		e.direct_step(0.1, Vector2.ZERO, "esquiva")
		_expect(e.direct_guard == "esquiva" and e._unstable[i] > 0.0, "esquiva desloca base")
		e = _fight(i)
		e.direct_step(1.2, Vector2.ZERO)
		_expect(not e.direct_threat.is_empty() and e.s[1 - i].total.sig_att == 0, "preparação antes do golpe")
		e = _fight(i)
		e.direct_step(1.0, Vector2.LEFT)
		e.direct_step(0.05, Vector2.ZERO, "clinch")
		_expect(e.pos == "solto" and e.direct_feedback_time > 0.0, "clinch fora do alcance")
		e = _fight(i)
		# O rival mantém distância. Se ele recuasse, o centro da dupla mudaria.
		e.plans[1-i].distancia = 1
		e.plans[1-i].jogo = 0
		e.space = e._edge(i, -1.0)
		e.cage = true
		e.direct_step(0.4, Vector2.LEFT)
		_expect(e._edge(i, e.space) == -1.0, "grade barra o recuo")
		e.direct_step(0.65, Vector2.DOWN)
		_expect(not e.cage and e.s[i].total.escapes == 1, "saída lateral da grade")
		e = _fight(i)
		e.direct_step(0.1, Vector2.ZERO, "clinch")
		_expect(e.pos == "clinch" and e.tie_owner == i, "entrada no clinch")
		e.direct_step(1.0, Vector2.RIGHT)
		e.direct_step(0.1, Vector2.ZERO, "trip")
		_expect(e.s[i].total.td_att >= 1, "calço")
		e.set_control(1 - i)
		_expect(e.control_side == 1 - i, "troca de lado")
		e.set_control(-1)
		_expect(e.direct_state().is_empty() and e.direct_actions().is_empty(), "devolver à IA")
		while e.step_round():
			pass
		_expect(e.finalize().has("winner") and e.round_stats.size() == 1, "concluir o mesmo round")
	return true


func _boundaries() -> bool:
	for i in 2:
		var e := _fight(i)
		e.space = e._edge(i, -0.95)
		e.cage = true
		e.direct_step(0.10, Vector2.ZERO, "clinch")
		_expect(e.pos == "clinch" and e.cage and e._edge(i, e.space) < -0.83, "amarração preserva o lado da grade")
		_expect(e.tie_owner == 1 - i and e.beats.back().control == 1 - i, "clinch não inverte o controle sem disputa")
		# A guarda volta quando o atleta recupera os braços da entrada.
		e.direct_step(0.3, Vector2.ZERO, "guarda")
		_expect(e.direct_guard.is_empty(), "braços ainda ocupados na entrada do clinch")
		e.direct_step(0.65, Vector2.ZERO, "guarda")
		_expect(e.direct_guard == "guarda" and e.s[i].total.ctrl == 0.0 and e.s[1-i].total.ctrl > 0.0, "guarda de costas para a grade")
		e._switch_clinch(i)
		_expect(e.tie_owner == i and e._edge(i, e.space) > 0.83, "inversão ganha o lado de fora")
		e = _fight(i, 73, {"rules": {"cage": false}})
		e.space = e._edge(i, -1.0)
		e.direct_step(1.0 / 30.0, Vector2.LEFT, "guarda")
		_expect(e._edge(i, e.space) < -0.94 and not e.cage, "cordas não teleportam ao centro")
		e.direct_step(0.65, Vector2.LEFT, "guarda")
		_expect(absf(e.space) < 0.9 and not e.cage and e.s[i].total.escapes == 0, "cordas cedem sem dar fuga da grade")
	return true


func _state(pos: String, top: int, elbows: bool) -> FightEngine:
	var e := _fight(0, 617, {"rules": {"elbows": elbows}})
	if top >= 0:
		e.pos = "chao"
		e.top = top
		e.gpos = pos
	elif pos == "clinch":
		e._enter_clinch(1)
	return e


func _contexts() -> bool:
	var choices := 0
	for pos: String in ["solto", "clinch", "guarda", "meia", "lateral", "montada", "costas"]:
		for top: int in ([-1] if pos in ["solto", "clinch"] else [0, 1]):
			for elbows: bool in [false, true]:
				var ref := _state(pos, top, elbows)
				var list := ref.direct_actions() + ref.direct_actions(true)
				_expect(not list.is_empty() and (elbows or not list.has("cotovelada")), "regra " + pos)
				for a: String in list:
					var e := _state(pos, top, elbows)
					e.direct_step(0.1, Vector2.ZERO, a)
					_expect((e.direct_ready() > 0.0 or e.direct_attacker == 0) and e.s[0].st < 1.0, "%s em %s (%d)" % [a, pos, top])
					if top == 0 and a in ["martelo", "cotovelada", "soco", "joelhada"]:
						_expect(e.beats.back().get("gk", "") == a, "golpe por cima " + a)
						if a == "joelhada":
							_expect(e.beats.back().z == "body", "joelhada só no corpo sob regras unificadas")
					choices += 1
	var idle := _state("guarda", 0, true)
	idle.ground_warned = true
	idle.ground_idle = 65.0
	idle.direct_step(0.10, Vector2.ZERO)
	_expect(idle.pos == "solto" and idle.direct_actions().has("jab"), "árbitro mandou levantar")
	var restart := _state("meia", 0, true)
	restart._pilot._preparing = "raspar"
	restart._pilot._winds = 0.50
	restart.incidents._due = [0, "ilegal"]
	restart.direct_step(1.0 / 30.0, Vector2.ZERO)
	_expect(restart.pos == "solto" and restart.direct_range == 1.0 and restart._pilot._preparing.is_empty(), "reinício sem raspagem em pé")
	print("Comandos por contexto e regulamento: ", choices)
	return true


func _lock_for_test() -> FightEngine:
	for attempt in 100:
		var e := _fight(0, attempt)
		e.pos = "chao"
		e.top = 0
		e.gpos = "costas"
		e.direct_step(0.1, Vector2.ZERO, "finalizar")
		if e.direct_attacker == 0:
			return e
	return null


func _submissions() -> bool:
	for command: String in ["soltar", "apertar", "escapar", "ponte", "guarda", "simular"]:
		var e := _lock_for_test()
		if e == null:
			return false
		_expect(e.s[0].total.sub_att == 1 and e.s[0].total.sub_lock == 1 and e.beats.back().type == "fin", "encaixe antes do aperto")
		if command == "simular":
			e.set_control(-1)
			e.step_round()
		else:
			if command in ["escapar", "ponte", "guarda"]:
				e.set_control(1)
			_expect(e.direct_actions().has(command) or command == "guarda", "resposta " + command)
			e.direct_step(0.2, Vector2.ZERO, command)
			_expect(e.direct_attacker == 0 and e.direct_actions(true).is_empty(), "ajuste em andamento")
			e.direct_step(0.60, Vector2.ZERO, command)
		if command == "soltar":
			_expect(e.beats.back().type == "escapa" and e.direct_attacker == -1 and e.top == 0, "soltar sem perder a posição")
			e._pilot._decide[1] = 60.0
			e.direct_step(3.0, Vector2.ZERO)
			e.direct_step(0.1, Vector2.ZERO, "finalizar")
			_expect(e.direct_ready() == 0.0 and e.direct_grip() < 1.0 and e.s[0].total.sub_att == 1, "chave precisa de nova pegada")
			var grip := e.direct_grip()
			e.direct_step(0.1, Vector2.ZERO, "dominar")
			_expect(e.direct_grip() > grip + 0.04, "controle ajuda a recuperar a pegada")
			e.direct_step(20.0, Vector2.ZERO)
			_expect(e.direct_grip() == 1.0, "pegada recuperada")
		else:
			_expect(e.beats.any(func(b): return b.type == "aperta"), "ajuste " + command)
			if command == "simular":
				while e.direct_attacker >= 0 and e.round_live:
					e.step_round()
			else:
				e.direct_step(1.6, Vector2.ZERO)
			_expect(e.direct_submission.is_empty(), "conclusão " + command)
	return true


func _record(fps: int, narrate := true) -> FightEngine:
	var e := _fight(1, 914, {"narrate": narrate, "timeline": true, "capture": true, "adjustments": true})
	var press := ["jab", "direto", "clinch", "chute_corpo", "finta", "queda", "trocar_base"]
	for frame in 40 * fps:
		var a := ""
		if frame % fps == 0:
			var tick := frame / fps
			var current := e.direct_actions()
			a = press[tick % press.size()] if e.pos == "solto" else current[tick % current.size()]
		elif frame % fps >= fps / 2:
			a = "guarda"
		if not e.direct_step(1.0 / fps, Vector2(0.27, -0.42), a):
			break
	return e


func _guarding(number: int) -> FightEngine:
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	var e := FightEngine.new()
	e.setup(_a, _grappler, 1, false, rng, {"narrate": false, "timeline": true, "adjustments": true})
	e.begin_round()
	e.set_control(0)
	for n in 300:
		if not e.direct_step(1.0, Vector2.ZERO, "guarda"):
			break
	return e


func _determinism() -> bool:
	var first := _record(30)
	for fps in [60, 120]:
		var other := _record(fps)
		_expect(first.beats == other.beats and first.timeline == other.timeline and first.rng.state == other.rng.state, "lances a %d FPS" % fps)
	var cpu := _record(60, false)
	_expect(first.round_stats == cpu.round_stats and first.reel.pack() == cpu.reel.pack(), "controle sem palco")
	# Só guardar contra um lutador de chão pode acabar em finalização, ou durar o round todo até os três juízes.
	# A semente de cada caso muda quando o gerador de atletas muda, por isso a prova procura as duas.
	var held: FightEngine
	var complete: FightEngine
	for number in range(88, 128):
		var e := _guarding(number)
		if held == null and e.finished and e.finalize().method == "FIN":
			held = e
		elif complete == null and not e.finished:
			complete = e
		if held != null and complete != null:
			break
	if held == null or complete == null:
		_expect(false, "40 lutas só na guarda sem os dois desfechos")
		return true
	_expect(held.finished and held.t < 300.0 and held.s[0].total.sig_att == 0, "interrupção antes da buzina")
	_expect(held.result.method == "FIN" and held.result.winner == 1, "finalização em guarda passiva")
	print("Luta em guarda: %.2f s, %s, %d ataques do rival" % [held.t, held.result.method, held.s[1].total.sig_att])
	_expect(not complete.round_live and complete.t == 300.0, "duração regulamentar")
	_expect(complete.timeline[0][0] + complete.timeline[0][1] + complete.timeline[0][2] == roundi(complete.t), "tempo por fase")
	_expect(complete.s[0].total.sig_att == 0 and complete.s[1].total.sig_att > 0, "sem ataques automáticos do jogador")
	_expect(complete.finalize().method == "DEC" and complete.result.winner == 1, "arbitragem")
	print("Luta em guarda: %.2f s, %s, %d ataques do rival" % [complete.t, complete.result.method, complete.s[1].total.sig_att])
	return true


func _initialize() -> void:
	var w := GameWorld.new()
	w.rng.seed = 907
	_a = FighterGenerator.make(w, "M77", 67.0)
	_b = FighterGenerator.make(w, "M77", 67.0)
	_grappler = FighterGenerator.make(w, "M77", 67.0, 0, false, "", "bjj")
	for test: Callable in [_input_test, _boundaries, _contexts, _submissions, _determinism]:
		_expect(test.call() == true, test.get_method())
	print("Controle direto: %d verificações, %d falhas" % [_checks, _errors])
	quit(1 if _errors > 0 else 0)
