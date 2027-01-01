extends SceneTree
## godot --headless --path . --script res://tools/grappling_real_probe.gd
## Mesmo ataque e mesmo sorteio na raspagem. No segundo caso retiramos
## só a oportunidade de aproveitar o braço que acabou de bater.
const TRIALS := 160
var _roster: Array[Fighter] = []
var checks := 0
var errors := 0


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		if errors < 6:
			push_error(what)


func _bout(side: int, number: int) -> FightEngine:
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	var e := FightEngine.new()
	e.setup(_roster[0], _roster[1], 1, false, rng, {"capture":true})
	e.begin_round()
	e.play_rules = true
	e.set_control(side)
	e.pos = "chao"
	e.gpos = "meia"
	e.top = 1 - side
	e._balance_ground(0.0)
	e._pilot._decide[e.top] = 20.0
	return e


func _hit(side: int, number: int, hz: int) -> FightEngine:
	var e := _bout(side, number)
	var p := e._pilot
	p._grapple.give(e, e.top, "postura")
	p._preparing = "martelo"
	p._winds = 0.20
	for frame in int(hz * 0.30):
		e.direct_step(1.0 / hz, Vector2.ZERO, "guarda")
	p._decide[e.top] = 20.0
	return e


func _pairs() -> void:
	var defended := 0
	var offered := 0
	var won := [0, 0]
	for n in TRIALS:
		var side := n % 2
		for k in 2:
			var e := _hit(side, 3043 + n, 30)
			var beat: Dictionary = e.beats.back()
			_check(beat.type == "gnp" and beat.gk == "martelo", "Martelo chegou à lona")
			if beat.hit:
				_check(e.direct_opening("raspar") == 0.0, "Golpe que entrou não abre resposta")
				continue
			if k == 0:
				defended += 1
				offered += int(e.direct_opening("raspar") > 0.0)
				_check(e.direct_feedback_time > 0.0 and e.direct_opening("finalizar") == 0.0, "Avisar só a saída")
			_check(e.top != side and int(e.s[side].total.rev) == 0, "Defesa sozinha não raspa")
			e.direct_step(0.40, Vector2.ZERO)
			if k == 1:
				e._pilot._grapple.reset()
			var move := PadMoves.grapple(e, "baixo", false, false)
			_check(move == "raspar", "Analógico direito para baixo na meia-guarda")
			e.direct_step(0.10, Vector2.ZERO, move)
			won[k] += int(e.s[side].total.rev)
			_check(e.direct_opening("raspar") == 0.0, "Uma tentativa consome a resposta")
	print("Martelo na meia-guarda · %d tentativas, %d defendidos, %d janelas, raspagens com e sem janela %d / %d" % [TRIALS, defended, offered, won[0], won[1]])
	_check(defended > 40 and offered == defended, "Abrir no golpe defendido")
	_check(won[0] > won[1] and won[0] < defended, "Raspagem favorecida sem automatizar")


func _reply(side: int) -> void:
	var e := _bout(side, 551)
	var g := e._pilot._grapple
	e._impact_kind = "miss"
	g.follow_strike(e, e.top, true)
	_check(e.direct_opening("raspar") == 0.0, "Mão baixa não recebe janela")
	e._pilot.guard = "guarda"
	g.follow_strike(e, e.top, false)
	_check(e.direct_opening("raspar") == 0.0, "Soco curto mantém o peso")
	e.gpos = "montada"
	g.follow_strike(e, e.top, true)
	_check(e.direct_opening("repor") > 0.0 and e.direct_opening("raspar") == 0.0 and e.direct_opening("levantar") == 0.0, "Montada só permite recuperar a guarda")
	var first := g.bonus(e, side, "repor")
	e.t += 1.20
	_check(g.bonus(e, side, "repor") > 0.0 and g.bonus(e, side, "repor") < first, "Abertura diminui")
	e.t += 0.35
	_check(e.direct_opening("repor") == 0.0, "Fechar sem comando")
	g.follow_strike(e, e.top, true)
	e.set_control(e.top)
	_check(e.direct_opening("dominar") == 0.0, "Mudança de canto encerra a resposta")
	g.follow_strike(e, e.top, true)
	_check(e.direct_opening("dominar") > 0.0 and g.choice(e, side, 0.0, 1.0) == "repor", "Mesma abertura para a máquina")
	e.direct_step(0.1, Vector2.ZERO, "dominar")
	_check(g.opening(e, side, "repor") == 0.0 and g.bonus(e, side, "repor") < 0.0, "Fechar a passagem com o peso")


func _wall(side: int) -> void:
	var reached := []
	for kind in ["solto", "pressao", "lesao"]:
		var e := _bout(side, 1176)
		var g := e._pilot._grapple
		e.space = e._edge(e.top, 0.67)
		if kind == "pressao":
			g.give(e, e.top, "pressao")
		elif kind == "lesao":
			e.s[side].legs = 0.85
			e.s[side].st = 0.35
		e.direct_step(0.10, Vector2.ZERO, "ponte")
		reached.append(snappedf(e._edge(e.top, e.space), 0.001))
		if kind != "solto":
			_check(not e.cage, "Pressão ou pernas cansadas impedem alcançar o painel")
			continue
		var drive := g.bonus(e, side, "levantar")
		_check(g.wall(e) and drive > 0.0, "Chegou à grade com apoio")
		e.direct_step(0.95, Vector2.ZERO)
		e.direct_step(0.1, Vector2.ZERO, "ponte")
		_check(g.bonus(e, side, "levantar") < drive * 0.9, "Ponte repetida perde força")
		e.space = 0.0
		e.cage = false
		_check(e.direct_opening("levantar") == 0.0 and g.bonus(e, side, "levantar") == 0.0, "Afastar da grade desfaz o apoio")
	print("Canto %d · distância do centro em fração do raio, livre / preso / pernas cansadas %s" % [side, reached])


func _switch(hz: int, sign_v: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 111
	var d := SubDuel.new()
	d.setup(0, 0.0, 0.5, 0.5, r)
	d.at = [0.81, 0.27] if sign_v > 0 else [0.19, 0.73]
	var start := float(d.at[0])
	var defender := float(d.at[1])
	d.switch_left = 1.0
	d.change_hold()
	var jump := absf(SubDuel.gap(start, d.at[0])) * 360.0
	_check(jump < 0.001 and float(d.at[1]) == defender, "Troca de chave sem salto")
	var largest := 0.0
	for tick in int(hz * 0.6):
		var last := float(d.at[0])
		d.step(1.0 / hz, [Vector2.ZERO, Vector2.ZERO], r)
		largest = maxf(largest, absf(SubDuel.gap(last, d.at[0])))
	_check(largest * hz <= float(d.pace[0]) + 0.00001, "Velocidade do anel respeitada")
	_check(SubDuel.gap(start, d.at[0]) * sign_v > 0.16, "Arco inicial avança pelo lado escolhido")
	# Trocar de direção cancela o arco inicial. Ao soltar o analógico,
	# a mão desacelera sem voltar ao alvo antigo.
	var manual := SubDuel.new()
	manual.setup(0, 0.0, 0.5, 0.5, r)
	manual.at = [start, defender]
	manual.switch_left = 1.0
	manual.change_hold()
	for tick in int(hz * 0.6):
		var aim := Vector2.from_angle((start - 0.20 * sign_v) * TAU) if tick < hz * 0.2 else Vector2.ZERO
		manual.step(1.0 / hz, [aim, Vector2.ZERO], r)
	_check(SubDuel.gap(start, manual.at[0]) * sign_v < -0.05, "A direção manual prevalece")
	print("Troca de chave a %d Hz · lado %d · salto %.2f° · maior passo %.2f°" % [hz, sign_v, jump, largest * 360.0])


func _initialize() -> void:
	var w := GameWorld.new()
	w.rng.seed = 657
	for school in ["bjj", "wrestling"]:
		_roster.append(FighterGenerator.make(w, "M77", 72.0, 28, false, "BRA", school))
	for side in 2:
		_reply(side)
		_wall(side)
		for hz in [30, 60, 120]:
			_switch(hz, 1 - 2 * side)
		var incoming := _hit(side, 3124, 30)
		for hz in [60, 120]:
			var other := _hit(side, 3124, hz)
			_check(incoming.direct_state() == other.direct_state() and incoming.rng.state == other.rng.state and incoming.direct_opening("raspar") == other.direct_opening("raspar"), "Mesma guarda entre frequências")
	_pairs()
	print("Apoio e resposta no chão · %d verificações · %d falhas" % [checks, errors])
	quit(int(errors > 0))
