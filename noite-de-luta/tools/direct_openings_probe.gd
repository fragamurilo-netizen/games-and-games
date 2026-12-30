extends SceneTree
## godot --headless --script res://tools/direct_openings_probe.gd
## Pares com os mesmos atletas, comandos, tempo e sorteios. Na segunda
## execução de cada par, desligar só o ganho de precisão da brecha.
const Pad := preload("res://scripts/ui/components/fight_pad.gd")
const PAIRS := 144
var _a: Fighter
var _b: Fighter
var _errors := 0
var _checks := 0


func _expect(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_errors += 1
		push_error(label)


func _fight(number: int, side: int) -> FightEngine:
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	var e := FightEngine.new()
	e.setup(_a, _b, 1, false, rng)
	e.begin_round()
	e.set_control(side)
	for p: Dictionary in e.plans:
		p.jogo = 0
		p.distancia = 1
		p.alvo = 0
		p.contra = 1
	return e


func _exchange(number: int, feint: bool, enabled: bool) -> int:
	var mine := number % 2
	var e := _fight(number, mine)
	var p := e._pilot
	var key := "chute_baixo" if feint else "direto"
	if feint:
		e.direct_step(0.1, Vector2.ZERO, "finta")
		_expect(e.s[1 - mine].total.sig_att == 0, "O rival não bate no instante da finta")
		e.direct_step(0.49, Vector2.ZERO)
	else:
		# O direto já está a caminho ao pressionar Esquiva.
		p._preparing = "direto"
		p._winds = 0.19
		e.direct_step(0.6, Vector2.ZERO, "esquiva")
	if e.direct_opening(key) <= 0.0:
		return -1
	_expect(e.direct_ready() <= 0.0, "Já pode responder")
	_expect(e.direct_opening("direto" if feint else "chute_baixo") == 0.0, "Brecha depende da arma")
	if not enabled:
		p._opening = ""
	e.direct_step(0.1, Vector2.ZERO, key)
	_expect(e.s[mine].total.sig_att == 1 and e.direct_opening(key) == 0.0, "Uma única tentativa")
	return int(e.s[mine].total.sig_land)


func _paired(feint: bool) -> bool:
	var used := 0
	var hits := 0
	var control := 0
	for i in PAIRS:
		var timed := _exchange(820 + i, feint, true)
		var base := _exchange(820 + i, feint, false)
		_expect((timed < 0) == (base < 0), "Mesma oportunidade nos dois ensaios")
		if timed >= 0:
			used += 1
			hits += timed
			control += base
	print("%s · %d pares, %d brechas, %d acertos com bônus e %d sem" % [
		"Finta e chute baixo" if feint else "Esquiva e direto", PAIRS, used, hits, control])
	_expect(used > 26 and hits > control, "Benefício real e mensurável")
	return true


func _timing() -> bool:
	for side in 2:
		var e := _fight(924, side)
		var ai := 1 - side
		var p := e._pilot
		p._preparing = "direto"
		p._winds = 0.57
		e.direct_step(0.67, Vector2.ZERO, "esquiva")
		_expect(e.direct_opening("direto") == 0.0, "Esquiva cedo demais não abre resposta")
		p._offer(e, "contra", 0.0)
		p._decide[ai] = 5.0
		e.direct_step(0.34, Vector2.ZERO)
		var pad := Pad.new()
		root.add_child(pad)
		pad.setup(e, false)
		pad.sync(e, "4:59", false, false, 0.1)
		_expect(pad._openings.has("direto") and not pad._openings.has("chute_baixo"), "Borda da mão")
		_expect(e.direct_opening("direto") < 0.6, "Barra diminuindo")
		e.direct_step(0.35, Vector2.ZERO)
		pad.sync(e, "4:58", false, false, 0.1)
		_expect(pad._openings.is_empty(), "Janela terminou")
		pad.free()
		p._offer(e, "alto", 0.0)
		e.set_control(ai)
		_expect(e.direct_opening("direto") == 0.0, "Trocar de lado encerra a janela")
		p._offer(e, "baixo", 0.0)
		p.reset_position(e)
		_expect(e.direct_opening("chute_baixo") == 0.0, "Transição encerra a janela")
		p._preparing = "jab"
		p._winds = 0.10
		p._counter[side] = 0.9
		e.direct_step(0.25, Vector2.ZERO)
		_expect(not e.beats.back().get("ctr", true), "Ataque armado não vira resposta retroativa")
	return true


func _choice(e: FightEngine, defense: String) -> Vector3i:
	e.rng.seed = 7453
	var p := e._pilot
	p._rival = FightEngine.Pilot.Rival.new()
	for j in 2:
		p._rival.observe(defense)
	var counts := Vector3i.ZERO
	for j in 256:
		var kind := p._choose(e, 1 - e.control_side)
		if kind == "finta":
			counts.x += 1
		elif kind in ["queda", "clinch"]:
			counts.y += 1
		elif e.STRIKES[kind].zone != "head":
			counts.z += 1
	return counts


func _opponent() -> bool:
	var e := _fight(307, 0)
	var p := e._pilot
	var base := _choice(e, "")
	var high := _choice(e, "guarda")
	var slips := _choice(e, "esquiva")
	print("256 decisões · linha baixa %d, contra guarda alta %d · fintas %d, contra esquiva %d" % [base.z, high.z, base.x, slips.x])
	_expect(high.z > base.z + 15, "Abandona cabeça contra guarda repetida")
	_expect(slips.x > base.x + 20, "Atrai a esquiva com a finta")
	p._counter[1] = 1.0
	var rng_before := e.rng.state
	p.input(Vector2.RIGHT, "jab", false)
	p._prepare(e, 1)
	var intent := p._preparing
	var delay := p._winds
	p._cancel()
	e.rng.state = rng_before
	p.input(Vector2.LEFT, "queda", false)
	p._prepare(e, 1)
	_expect(p._preparing == intent and p._winds == delay and delay >= 0.32, "Decisão sem ler comando e com tempo de resposta")
	var r := p._rival
	e.dist = 1
	e.plans[1].jogo = 2
	e._trait[1] = {"chain": 1.0}
	_expect(r.answer(e, 1, 0.0, 0.2) == "queda", "Wrestling ataca a perna exposta")
	e._trait[1] = {"counter": 0.9}
	_expect(r.answer(e, 1, 0.0, 0.2) == e._counters[1][1], "Resposta da escola na média")
	e.s[1].rock = 0.55
	_expect(r.answer(e, 1, 0.0, 0.2).is_empty(), "Abalado não força a resposta")
	e.s[1].rock = 0.0
	r.recover(e, 1, 1.5, 0.6)
	_expect(r.distance_change < 0.0 and absf(r.exit_arc) > 0.0, "Recuo no ângulo ao terminar a série")
	e.space = e._edge(1, -0.92)
	r.recover(e, 1, 1.5, 0.6)
	_expect(r.distance_change >= 0.0, "Grade impede o recuo")
	return true


func _level_change() -> bool:
	var close := 0
	for number in range(108, 132):
		var e := _fight(number, 0)
		e._pilot.distance = 2.0
		e.direct_step(0.1, Vector2.ZERO, "finta")
		var signal_beat: Dictionary = e.beats.back()
		_expect(signal_beat.type == "finta" and signal_beat.z == "body", "Finta no corpo na curta")
		if signal_beat.ok:
			close += 1
			_expect(e.direct_opening("gancho") > 0.0 and e.direct_opening("chute_baixo") == 0.0, "Abriu o rosto")
	_expect(close > 1 and close < 24, "O rival nem sempre reage")
	var e := _fight(101, 0)
	e.plans[1].jogo = 2
	e._trait[1] = {"chain": 1.0}
	var p := e._pilot
	for j in 120:
		p._prepare(e, 1)
		if p._preparing == "finta_queda":
			break
	_expect(p._preparing == "finta_queda" and e.direct_state().entry, "Wrestler ameaça entrar")
	e.direct_step(0.31, Vector2.ZERO)
	e.direct_step(0.35, Vector2.ZERO, "sprawl")
	_expect(p._rival.drew_sprawl and e.s[1].total.td_att == 0 and e.pos == "solto", "Sprawl induzido sem queda")
	var high := 0
	for j in 128:
		if p._choose(e, 1) in ["direto", "jab", "uppercut"]:
			high += 1
	_expect(high > 60, "Mudança de nível atrai resposta por cima")
	print("Finta de queda · %d de 128 respostas de mão após o sprawl" % high)
	return true


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var w := GameWorld.new()
	w.rng.seed = 810
	_a = FighterGenerator.make(w, "M70", 72.0, 26, false, "BRA", "boxe")
	_b = FighterGenerator.make(w, "M70", 72.0, 26, false, "NLD", "dutch_kb")
	_expect(_timing(), "Janelas")
	_expect(_opponent(), "Rival")
	_expect(_level_change(), "Mudança de nível")
	for feint: bool in [false, true]:
		_expect(_paired(feint), "Ensaios pareados")
	print("Controle direto · %d verificações, %d falhas" % [_checks, _errors])
	quit(int(_errors > 0))
