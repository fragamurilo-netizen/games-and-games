extends SceneTree
## godot --headless --script res://tools/direct_grapple_probe.gd
## Mesma dupla, entradas e sorteios. No segundo ensaio, o preparatório
## custa o mesmo, mas a alavanca se desfaz antes do movimento seguinte.
const PAIRS := 112
var _errors := 0
var _checks := 0
var _fighters: Array[Fighter] = []


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_errors += 1
		push_error(label)


func _state(number: int, position: String, owner: int, side: int) -> FightEngine:
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	var e := FightEngine.new()
	e.setup(_fighters[0], _fighters[1], 1, false, rng, {"capture":true})
	e.begin_round()
	e.set_control(side)
	if position == "clinch":
		e.space = e._edge(owner, 0.92)
		e.cage = true
		e._enter_clinch(owner)
	else:
		e.pos = "chao"
		e.gpos = position
		e.top = owner
	e._pilot._decide[1 - side] = 10.0
	return e


func _trial(number: int, kind: String, linked: bool) -> int:
	var side := number % 2
	var above := side if kind in ["postura", "dominar"] else 1 - side
	var position := "clinch" if kind == "esgrima" else ("montada" if kind == "ponte" else "guarda")
	var e := _state(number, position, above, side)
	var p := e._pilot
	var move: String = {"esgrima":"dominar", "postura":"martelo", "prender":"raspar", "ponte":"repor", "dominar":"passar"}[kind]
	_check(kind in e.direct_actions(), "Botão disponível na posição")
	var start := e.beats.size()
	e.direct_step(0.10, Vector2.ZERO, kind)
	# Uma colisão na entrada pode gerar falta no fim do mesmo passo.
	var beat: Dictionary = e.beats[start]
	if kind == "esgrima":
		_check(beat.type == "clinch" and beat.grip == kind and beat.control == above and beat.side == side, "Braço por dentro não inverte")
		if e.pos != "clinch":
			_check(e.beats.back().type == "falta" and p._grapple.owner < 0, "Separação pelo árbitro limpa a alavanca")
	else:
		_check(beat.type == "disputa" and beat.side == 1 - above, "Disputa não troca o dono")
		if kind in ["prender", "postura"]:
			_check(beat.attempt == kind, "Postura chega ao palco")
	_check(e.s[side].total.adv == 0 and e.s[side].total.rev == 0 and e.s[side].total.td == 0, "Preparar não pontua")
	if e.direct_opening(move) <= 0.0:
		return -1
	# Segurar o oponente fora da troca nos dois ensaios isola a segunda ação.
	p._decide[1 - side] = 10.0
	e.direct_step(0.92, Vector2.ZERO)
	_check(e.direct_ready() == 0.0 and e.direct_opening(move) > 0.0, "Janela útil de " + kind)
	if not linked:
		p._grapple.reset()
	e.direct_step(0.08, Vector2.ZERO, move)
	_check(e.direct_opening(move) == 0.0, "Tentativa consome a vantagem")
	match kind:
		"esgrima":
			_check(e._edge(e.tie_owner, e.space) > 0.83, "Inversão mantém o lado da grade")
			return int(e.tie_owner == side)
		"postura": return int(e.s[side].total.sig_land)
		"prender": return int(e.s[side].total.rev)
		"ponte": return int(e.gpos == "meia")
		_: return int(e.s[side].total.adv)


func _pairs(kind: String) -> bool:
	var attempts := 0
	var improved := 0
	var isolated := 0
	for i in PAIRS:
		var with_setup := _trial(i + 180, kind, true)
		var without := _trial(i + 180, kind, false)
		_check((with_setup < 0) == (without < 0), "Mesmo preparatório no par")
		if with_setup < 0:
			continue
		attempts += 1
		improved += with_setup
		isolated += without
	print("%s · %d pares com apoio, êxitos com e sem janela %d / %d" % [kind, attempts, improved, isolated])
	_check(attempts > PAIRS / 3 and improved > isolated, "Benefício de " + kind)
	return true


func _counterplay(side: int) -> bool:
	var ai := 1 - side
	var e := _state(227, "meia", ai, side)
	var p := e._pilot
	var g := p._grapple
	g.give(e, ai, "postura")
	_check(e.direct_opening("prender") > 0.0 and e.direct_opening("raspar") > 0.0, "Postura expõe o quadril")
	_check(p._choose(e, ai) in ["bater", "martelo"], "Rival usa a postura")
	g.give(e, side, "prender")
	_check(e.direct_opening("finalizar") > 0.0 and e.direct_opening("levantar") > 0.0, "Amarração permite mudar de objetivo")
	p._grip[side] = 0.35
	_check(e.direct_opening("finalizar") == 0.0 and e.direct_opening("levantar") > 0.0, "Sem pegada, a chave não acende")
	_check(g.choice(e, ai, 0.02, 1.0) == "passar", "Aproveita braços ocupados")
	e.direct_step(2.2, Vector2.ZERO)
	_check(e.direct_opening("levantar") == 0.0, "Apoio expira")
	g.give(e, ai, "postura")
	e.set_control(ai)
	_check(e.direct_opening("bater") == 0.0, "Troca de controle limpa a preparação")
	e = _state(228, "clinch", ai, side)
	p = e._pilot
	g = p._grapple
	g.give(e, ai, "esgrima")
	e.plans[ai].jogo = 2
	_check(p._choose(e, ai) in ["trip", "corpo"], "Rival emenda a queda")
	p._prepare(e, ai)
	_check(e.direct_state().entry and p._winds > 0.43, "Tronco armado dá tempo para o sprawl")
	e.direct_step(0.34, Vector2.ZERO)
	e.direct_step(0.44, Vector2.ZERO, "sprawl")
	_check(e.s[ai].total.td_att >= 1, "Resolvida pela queda do motor")
	p.reset_position(e)
	_check(g.owner == -1, "Mudança de posição limpa a preparação")
	return true


func _tie_down() -> bool:
	var lowered := 0
	for i in 56:
		var side := i % 2
		var e := _state(490 + i, "guarda", 1 - side, side)
		var p := e._pilot
		p._grapple.give(e, 1 - side, "postura")
		p._preparing = "martelo"
		p._winds = 0.64
		e.direct_step(0.21, Vector2.ZERO)
		e.direct_step(0.68, Vector2.ZERO, "prender")
		var hold: Dictionary = e.beats[1]
		var strike: Dictionary = e.beats[2]
		_check(hold.attempt == "prender" and strike.type == "gnp" and strike.gk == "martelo", "Defesa não troca o ataque anunciado")
		if hold.ok:
			lowered += 1
			_check(strike.posture < 0.33, "Amarração quebra a postura")
		else:
			_check(strike.posture > 0.58, "Falha permite descer o braço")
		_check(p._grapple.owner < 0, "Golpe de cima encerra a sequência")
	print("Amarrações no tempo da martelada · %d em 56" % lowered)
	_check(lowered > 18 and lowered < 56, "Resposta depende da disputa")
	return true


func _initialize() -> void:
	var w := GameWorld.new()
	w.rng.seed = 157
	_fighters.append(FighterGenerator.make(w, "M77", 72.0, 28, false, "BRA", "bjj"))
	_fighters.append(FighterGenerator.make(w, "M77", 72.0, 28, false, "USA", "wrestling"))
	for side in 2:
		_check(_counterplay(side), "Contrajogo")
	_check(_tie_down(), "Amarração")
	for kind: String in ["esgrima", "postura", "prender", "ponte", "dominar"]:
		_check(_pairs(kind), kind)
	print("Clinch e solo · %d verificações, %d falhas" % [_checks, _errors])
	quit(int(_errors > 0))
