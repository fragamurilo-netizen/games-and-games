class_name SubDuel
extends RefCounted
## A briga pela finalização na luta jogada. Duas barras correm num anel de oito lados:
## quem ataca precisa cobrir a barra de quem defende e segurar em cima dela. A barra do
## ataque encolhe com o tempo, então a defesa fica mais fácil a cada segundo.
## Só faz a conta. Quem desenha é `sub_ring.gd` e quem decide o fim é o `FightEngine`.
##
## Posições em voltas (0 a 1), zero à direita da tela e crescendo no sentido do relógio.

const LIMIT := 13.0
## A luta sai do empate. Coberta, a barra sobe; solta, desce.
const START := 0.42
const RISE := 0.40
const FALL := 0.076
## Sem aperto nenhum nesta altura, a janela da troca de golpe se abre.
const SWITCH_AT := 0.36
const SWITCH_WINDOW := 1.15
const REGRIP := 0.72

var attacker := 0
var meter := START
var age := 0.0
var cover := 0.0
var best := START
var pressed := 0.0
## 0 é quem ataca, 1 é quem defende.
var at := [0.5, 0.0]
var vel := [0.0, 0.0]
var span := [0.27, 0.17]
var pace := [0.6, 0.6]
var spent := [0.0, 0.0]
var switch_left := 0.0
var switches := 0
## O motor diz se ainda existe outra chave a partir da mesma posição.
var may_switch := false
## A máquina enxerga a outra barra com atraso e às vezes erra o lado.
var _full := 0.27
var _wits := [0.5, 0.5]
var _seen := [[], []]
var _plan := [Vector2.ZERO, Vector2.ZERO]
var _think := [0.0, 0.0]
var _side_pick := [1.0, 1.0]
var _switch_done := false
var _settle := 0.0
var _line := -1.0


## `edge` junta técnica, posição, fôlego e abalo, de -1 (o defensor manda) a 1.
func setup(who: int, edge: float, wits_attack: float, wits_defend: float, r: RandomNumberGenerator) -> void:
	attacker = who
	# Entre iguais o ataque bate perto de um terço das vezes. A vantagem inclina, não decide.
	var k := 0.36 + 0.58 * clampf(edge, -1.0, 1.0)
	_full = 0.265 + 0.085 * k
	span = [_full, 0.17 + 0.035 * k]
	pace = [0.67 + 0.07 * k, 0.575 - 0.06 * k]
	meter = START + 0.10 * k
	best = meter
	# A diferença de leitura pesa, sem decidir sozinha.
	_wits = [lerpf(0.36, 0.68, clampf(wits_attack, 0.0, 1.0)), lerpf(0.30, 0.74, clampf(wits_defend, 0.0, 1.0))]
	# As duas começam em lados opostos. Quem encaixou com vantagem sai mais perto.
	at[1] = 0.0 if r.randf() < 0.5 else 0.5
	at[0] = fposmod(float(at[1]) + 0.5 + r.randf_range(-0.05, 0.05) + 0.14 * maxf(0.0, k), 1.0)


static func gap(a: float, b: float) -> float:
	return fposmod(b - a + 0.5, 1.0) - 0.5


static func overlap(a: float, wide_a: float, b: float, wide_b: float) -> float:
	var reach := (wide_a + wide_b) * 0.5 - absf(gap(a, b))
	return clampf(reach / maxf(0.001, minf(wide_a, wide_b)), 0.0, 1.0)


## `aim` traz os analógicos em direção de tela. Vector2.INF deixa a barra com a máquina.
func step(dt: float, aim: Array, r: RandomNumberGenerator) -> void:
	age += dt
	_settle = maxf(0.0, _settle - dt)
	switch_left = maxf(0.0, switch_left - dt)
	# A pegada cansa. No começo quase não se percebe, no fim sobra um pedaço da barra.
	var tired := smoothstep(1.0, LIMIT, age)
	span[0] = _full * lerpf(1.0, 0.40, tired)
	for i in 2:
		var seen: Array = _seen[i]
		seen.append(float(at[1 - i]))
		if seen.size() > 16:
			seen.pop_front()
	for i in 2:
		var v: Vector2 = aim[i]
		if not v.is_finite():
			v = _drive(i, dt, r)
		_steer(i, v, dt)
	cover = overlap(at[0], span[0], at[1], span[1])
	if cover > 0.02:
		pressed += dt * cover
	# Encostar já segura a queda. Só cobrir bem é que aperta.
	# No começo da troca ainda falta firmar o punho para apertar.
	var grip := smoothstep(0.0, 0.40, REGRIP - _settle)
	meter += dt * (grip * RISE * cover * cover - FALL * (1.0 - cover) * (1.0 + 0.75 * tired))
	meter = clampf(meter, 0.0, 1.0)
	best = maxf(best, meter)
	if may_switch and not _switch_done and _settle <= 0.0 and age > 1.6 and cover < 0.15 and meter < SWITCH_AT:
		_switch_done = true
		switch_left = SWITCH_WINDOW


func tapped() -> bool:
	return meter >= 0.999


func escaped() -> bool:
	return meter <= 0.001 or age >= LIMIT


## Quem quase não deixou encostar sai por cima da situação.
func clean_escape() -> bool:
	return escaped() and pressed < 0.55


func can_switch() -> bool:
	return switch_left > 0.0


## Trocar de chave no meio do caminho renova a pegada, menos do que da primeira vez.
func change_hold() -> void:
	if not can_switch() or switches >= 2:
		return
	switches += 1
	switch_left = 0.0
	# Trocar a pegada exige recolher os braços. A defesa continua
	# andando e o atacante não pode encadear duas chaves no mesmo gesto.
	_settle = REGRIP
	vel[0] *= 0.45
	spent[0] = minf(1.0, float(spent[0]) + 0.09)
	age = minf(age, 6.0)
	_full *= 0.94
	meter = maxf(meter, 0.36)
	# Memorizar a linha que se abriu, sem saltar de uma barra até a
	# outra. Se a defesa inverter a direção, a chave pode ficar no vazio.
	_line = fposmod(float(at[0]) + 0.55 * gap(at[0], at[1]), 1.0)
	span[0] = _full * lerpf(1.0, 0.40, smoothstep(1.0, LIMIT, age))
	cover = overlap(at[0], span[0], at[1], span[1])
	_switch_done = switches >= 2


func _steer(i: int, aim: Vector2, dt: float) -> void:
	var want := 0.0
	if aim.length() > 0.24:
		if i == 0:
			_line = -1.0
		var goal := fposmod(aim.angle() / TAU, 1.0)
		var way := gap(at[i], goal)
		# Perto do lado oposto os dois caminhos empatam. Vale continuar girando.
		if absf(way) > 0.38 and signf(way) != signf(float(vel[i])) and absf(float(vel[i])) > 0.08:
			way = signf(float(vel[i])) * (1.0 - absf(way))
		want = clampf(way * 9.0, -1.0, 1.0) * minf(1.0, aim.length() * 1.1)
	elif i == 0 and _settle > 0.0 and _line >= 0.0:
		# A troca acompanha o arco até o jogador escolher outra direção.
		want = clampf(gap(at[0], _line) * 9.0, -1.0, 1.0) * smoothstep(0.0, 0.15, _settle)
	var top := float(pace[i]) * (1.0 - 0.30 * float(spent[i]))
	vel[i] = move_toward(float(vel[i]), want * top, dt * (3.4 + 1.6 * float(_wits[i])))
	at[i] = fposmod(float(at[i]) + float(vel[i]) * dt, 1.0)
	# Correr sem parar custa caro. Quem para respira um pouco.
	var load := absf(float(vel[i])) / maxf(0.1, float(pace[i]))
	spent[i] = clampf(float(spent[i]) + dt * (0.085 * load - 0.05 * (1.0 - load)), 0.0, 1.0)


func _drive(i: int, dt: float, r: RandomNumberGenerator) -> Vector2:
	_think[i] = float(_think[i]) - dt
	if float(_think[i]) > 0.0:
		return _plan[i]
	var wits := float(_wits[i])
	_think[i] = lerpf(0.34, 0.12, wits) * r.randf_range(0.75, 1.35)
	var seen: Array = _seen[i]
	var delay := clampi(roundi(lerpf(12.0, 4.0, wits)), 1, seen.size())
	var other := float(seen[seen.size() - delay])
	var drift := gap(float(seen[maxi(0, seen.size() - delay - 3)]), other)
	var way := gap(at[i], other)
	var goal := 0.0
	if i == 0:
		# Mira um pouco adiante de quem foge e às vezes corta pelo outro lado.
		goal = other + drift * lerpf(0.4, 2.4, wits)
		if absf(way) > 0.30 and r.randf() < 0.16 * wits:
			goal = float(at[0]) - signf(way) * 0.30
		goal += r.randf_range(-1.0, 1.0) * lerpf(0.09, 0.015, wits)
	else:
		var near := absf(way) < 0.31
		if near:
			_side_pick[i] = -signf(way) if way != 0.0 else 1.0
			# Sob pressão falta frieza. Atravessar por baixo da outra barra custa caro.
			if r.randf() < lerpf(0.30, 0.05, wits):
				_side_pick[i] = -float(_side_pick[i])
			goal = float(at[1]) + 0.27 * float(_side_pick[i])
		elif r.randf() < lerpf(0.45, 0.14, wits):
			return _hold(i)
		else:
			goal = other + 0.5
	_plan[i] = Vector2.RIGHT.rotated(fposmod(goal, 1.0) * TAU)
	return _plan[i]


func _hold(i: int) -> Vector2:
	_plan[i] = Vector2.ZERO
	return Vector2.ZERO
