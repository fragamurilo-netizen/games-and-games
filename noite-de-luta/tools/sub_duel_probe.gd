extends SceneTree
## godot --headless --script res://tools/sub_duel_probe.gd
## O anel da finalização: a conta das barras, a leitura da máquina, a troca de chave,
## o fim pelo árbitro e a volta às regras comuns quando o controle é largado.
const Duel := preload("res://scripts/systems/sub_duel.gd")
const DT := 1.0 / 30.0
var _errors := 0
var _checks := 0
var _fighters: Array[Fighter] = []


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_errors += 1
		push_error(label)


func _math() -> void:
	_check(is_equal_approx(Duel.gap(0.95, 0.05), 0.10), "Distância passa pelo zero")
	_check(is_equal_approx(Duel.overlap(0.2, 0.3, 0.2, 0.15), 1.0), "Barra menor toda coberta")
	_check(Duel.overlap(0.0, 0.3, 0.5, 0.15) == 0.0, "Lados opostos não se tocam")


## Sem se mexer, quem defende perde. Fugindo para o lado contrário, atravessa o tempo.
func _play() -> void:
	var r := RandomNumberGenerator.new()
	var still := 0
	var away := 0
	var lazy := 0
	for n in 60:
		for mode in 3:
			r.seed = 900 + n
			var d: SubDuel = Duel.new()
			d.setup(0, 0.0, 0.5, 0.5, r)
			while not d.tapped() and not d.escaped():
				var run := Vector2.RIGHT.rotated((float(d.at[0]) + 0.5) * TAU)
				var aim := [Vector2.INF, Vector2.ZERO] if mode == 0 else ([Vector2.INF, run] if mode == 1 else [Vector2.ZERO, Vector2.INF])
				d.step(DT, aim, r)
			still += int(mode == 0 and d.tapped())
			away += int(mode == 1 and d.tapped())
			lazy += int(mode == 2 and d.tapped())
	print("parado bate %d/60  fugindo bate %d/60  atacante parado finaliza %d/60" % [still, away, lazy])
	_check(still >= 57, "Defesa parada é finalizada")
	_check(away <= 12, "Fuga bem lida escapa")
	_check(lazy <= 3, "Atacante parado não finaliza")


func _rate(edge: float, a: float, b: float) -> float:
	var r := RandomNumberGenerator.new()
	var taps := 0
	for n in 100:
		r.seed = 77 * n + 5
		var d: SubDuel = Duel.new()
		d.setup(0, edge, a, b, r)
		while not d.tapped() and not d.escaped():
			d.step(DT, [Vector2.INF, Vector2.INF], r)
		_check(d.age <= Duel.LIMIT + DT, "Disputa tem fim")
		taps += int(d.tapped())
	return taps / 100.0


func _ground(number: int, side: int, attacker: int, hold: String = "lateral") -> FightEngine:
	var r := RandomNumberGenerator.new()
	r.seed = number
	var e := FightEngine.new()
	e.setup(_fighters[0], _fighters[1], 1, false, r, {"capture": true})
	e.begin_round()
	e.play_rules = true
	e.set_control(side)
	e.pos = "chao"
	e.gpos = hold
	e.top = attacker
	e._pilot._decide[1 - side] = 10.0
	return e


func _open(number: int, side: int, attacker: int, hold: String = "lateral") -> FightEngine:
	for k in 40:
		var e := _ground(number + 1000 * k, side, attacker, hold)
		e._sub_attempt(attacker, "kimura" if hold == "lateral" else "mata_leao")
		if e.direct_duel != null:
			return e
	_check(false, "Disputa não abriu")
	return null


func _engine() -> void:
	var ends := {"bate": 0, "escapa": 0}
	var opened := 0
	for n in 60:
		var e := _ground(3000 + n, n % 2, n % 2)
		e._sub_attempt(n % 2, "kimura")
		opened += int(e.direct_duel != null)
	_check(opened >= 45, "Entrada vira disputa na maioria das vezes: %d/60" % opened)
	for n in 48:
		var side := n % 2
		var att := (n / 2) % 2
		var e := _open(50 + n, side, att, "lateral" if n % 3 else "costas")
		var guard := 0
		while e.direct_duel != null and guard < 900:
			var before := e.t
			e.direct_step(DT, Vector2.ZERO)
			_check(e.t > before or not e.round_live, "Relógio segue na disputa")
			guard += 1
		_check(guard < 900, "Disputa termina")
		if e.finished:
			ends.bate += 1
			_check(e.result.method == "FIN" and e.result.winner == att, "Batida é de quem atacou")
			_check(e.beats.back().type == "fim" and e.beats.back().has("sub"), "O fim leva a chave ao palco")
		else:
			ends.escapa += 1
			_check(e.pos == "chao", "Escapar continua a luta no chão")
	print("motor: ", ends)
	_check(ends.bate > 3 and ends.escapa > 3, "Os dois desfechos acontecem")
	# Largar por vontade própria mantém a posição.
	var kept := _open(7, 0, 0)
	kept.direct_step(DT, Vector2.ZERO, "soltar")
	_check(kept.direct_duel == null and not kept.finished and kept.top == 0 and kept.gpos == "lateral", "Soltar mantém a posição")
	# Trocar de chave só com a janela aberta.
	var chained := _open(11, 0, 0)
	var first := chained.direct_submission
	chained.direct_step(DT, Vector2.ZERO, "finalizar")
	_check(chained.direct_submission == first, "Sem janela não troca")
	chained.direct_duel.switch_left = 1.0
	chained.direct_step(DT, Vector2.ZERO, "finalizar")
	_check(chained.direct_submission != first and chained.direct_duel != null, "Janela emenda outra chave")
	# O jogador larga o controle: as regras comuns assumem sem travar.
	var left := _open(19, 0, 1)
	left.set_control(-1)
	_check(left.direct_duel == null and not left.direct_submission.is_empty(), "Encaixe continua sem o jogador")
	for n in 40:
		if left.direct_submission.is_empty():
			break
		left.step_round()
	_check(left.direct_submission.is_empty(), "Encaixe comum se resolve")


## Ligar o anel sem ninguém no controle não muda um sorteio sequer.
func _untouched() -> void:
	var seen: Array[String] = []
	for ring in [false, true]:
		var text := ""
		for n in 12:
			var r := RandomNumberGenerator.new()
			r.seed = 4400 + n
			var e := FightEngine.new()
			e.setup(_fighters[n % 2], _fighters[2 + n % 2], 3, false, r, {})
			e.play_rules = ring
			for k in 3:
				if e.finished:
					break
				e.begin_round()
				while e.step_round():
					pass
			text += str(e.result) + str(e.cards) + str(r.state)
		seen.append(text)
	_check(seen[0] == seen[1], "Luta da máquina intacta")


func _initialize() -> void:
	var w := GameWorld.new()
	w.rng.seed = 157
	for school in ["bjj", "wrestling", "judo", "bjj"]:
		_fighters.append(FighterGenerator.make(w, "M77", 72.0, 28, false, "BRA", school))
	_math()
	_play()
	var even := _rate(0.0, 0.5, 0.5)
	var strong := _rate(0.7, 0.6, 0.5)
	var weak := _rate(-0.7, 0.4, 0.5)
	print("batida: igual %.2f  vantagem %.2f  desvantagem %.2f" % [even, strong, weak])
	_check(even > 0.12 and even < 0.45, "Entre iguais o ataque não é regra")
	_check(strong > even + 0.2 and weak < even, "Vantagem inclina a disputa")
	_engine()
	_untouched()
	print("SUB DUEL checks=%d errors=%d" % [_checks, _errors])
	quit(1 if _errors else 0)
