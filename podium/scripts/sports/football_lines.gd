extends RefCounted
## Coordenação sem bola no campo de onze. A leitura coletiva escolhe os
## apoios e a cobertura algumas vezes por segundo. A passada continua
## na física do Mover, inclusive quando o destino muda no meio da corrida.

const Read := preload("res://scripts/sports/football_read.gd")

var side: int
var presser: Mover
var cover: Mover
var threat: Mover
var pivot: Mover
var relay: Mover
var wide: Mover
var overlap: Mover
var reset_marking := false
var switch_play := 0.0
var trap := 0.0
var _cover_at := Vector3.ZERO
var _support_at := Vector3.ZERO
var _relay_at := Vector3.ZERO
var _holder: Mover
var _controlled: Mover
var _next := 0.0
var _attack := false
var _previous := -1
var _push := 0.0
var _width := 0.0
var _underlap := false
var _overlap_wait := 0.0
var _carry_top := -1.0


func _init(team: int) -> void:
	side = team


func reset() -> void:
	_holder = null
	_controlled = null
	presser = null
	cover = null
	threat = null
	pivot = null
	relay = null
	wide = null
	overlap = null
	_next = 0.0
	_previous = -1
	switch_play = 0.0
	trap = 0.0
	_overlap_wait = 0.0
	_carry_top = -1.0


func _free(m: Mover) -> bool:
	return m != null and m != _controlled and not m.data.gk and not m.data.has("fora") and float(m.data.stun) <= 0.0 and not m.busy()


func read(g: TeamSport, dt: float, press: float) -> void:
	var owner := g.own
	var control := g.ctl if side == 0 else null
	reset_marking = false
	if owner == null:
		return
	_next -= dt
	_overlap_wait = maxf(0.0, _overlap_wait - dt)
	if _next > 0.0 and _holder == owner and control == _controlled:
		if _attack or (_free(presser) and _free(cover)):
			return
	_next = 0.20
	_controlled = control
	_attack = int(owner.data.s) == side
	var last := presser
	if _previous != int(owner.data.s):
		# Desfaz intenções da posse anterior. Um jogador que começou um
		# facão não retoma a mesma corrida ao recuperar a bola mais tarde.
		for m: Mover in g.M[side]:
			m.data.erase("rompe")
			m.data.erase("rompe_x")
			m.data.erase("des")
			m.data.erase("bote")
			if not _attack:
				m.data.run = 0.0
		_previous = int(owner.data.s)
		reset_marking = true
	if _holder != owner:
		_carry_top = -1.0
	_holder = owner
	_push = press
	_width = g.side_plan(side)
	pivot = null
	relay = null
	wide = null
	overlap = null
	switch_play = 0.0
	if _attack:
		presser = null
		cover = null
		threat = null
		_support(g, owner)
	else:
		var old_cover := cover
		_protect(g, owner, last)
		if last != presser or old_cover != cover:
			reset_marking = true
			if last != null and last != presser:
				last.data.erase("bote")


## Em vez de seguir o portador em fila, o primeiro cerca pelo lado de
## dentro e o segundo fecha a diagonal para o gol ou para o corredor
## atacado. A memória curta evita trocas de marcador a cada passada.
func _protect(g: TeamSport, owner: Mover, last: Mover) -> void:
	var goal := g.goal_of(1 - side)
	var ball := owner.p + owner.v * 0.24
	var towards := ball.direction_to(goal)
	var depth := g.prog(side, ball)
	var sprint := float(g.C.sprint)
	var sideline := smoothstep(0.52, 0.89, absf(ball.x) / g.HW)
	var back := maxf(0.0, -Vector3(sin(owner.yaw), 0, cos(owner.yaw)).dot(towards))
	trap = clampf(0.38 * back + 0.42 * sideline + 0.42 * _push, 0.0, 1.0)
	var best := INF
	presser = null
	cover = null
	threat = null
	for m: Mover in g.M[side]:
		if not _free(m):
			continue
		var at := Read.arrival(m, ball, sprint * m.pace, 0.85)
		at += 0.18 * (1.0 - float(m.data.get("gas", 1.0)))
		# O zagueiro evita abandonar a linha por uma disputa de
		# meio-campo alcançável por um volante no mesmo instante.
		if (m.data.base as Vector2).y < 0.30 and depth > 0.35:
			at += 0.24
		if m == last:
			at -= 0.21
		if at < best:
			best = at
			presser = m
	var danger := 0.0
	for o: Mover in g.M[1 - side]:
		if o == owner or o.data.gk or o.data.has("fora") or float(o.data.stun) > 0.1:
			continue
		var projected := o.p + o.v * 0.48
		if projected.distance_squared_to(ball) > 29.0 * 29.0:
			continue
		var score := (ball.distance_to(goal) - projected.distance_to(goal)) * 0.092
		score += 0.58 * smoothstep(0.5, 5.0, o.v.dot(o.p.direction_to(goal)))
		score -= absf(projected.x) / g.HW * 0.46
		if score > danger:
			danger = score
			threat = o
	var gap := minf(ball.distance_to(goal) * 0.53, lerpf(6.3, 4.1, trap))
	_cover_at = ball + towards * gap
	if threat != null:
		var route := ball.direction_to(threat.p + threat.v * 0.38)
		_cover_at = _cover_at.lerp(ball + route * gap, clampf(danger * 0.48, 0.0, 0.72))
	best = INF
	for m: Mover in g.M[side]:
		if m == presser or not _free(m):
			continue
		var at := Read.arrival(m, _cover_at, sprint * m.pace, 0.55)
		if (m.p - ball).dot(towards) < 0.0:
			at += 0.30
		if at < best:
			best = at
			cover = m


## Uma opção de segurança na diagonal e outra entre linhas. A equipe
## evita dois apoios do mesmo lado da sombra do marcador. A escolha
## acompanha a função da vaga na formação em vigor, sem fixar camisas.
func _support(g: TeamSport, owner: Mover) -> void:
	var ball := owner.p + owner.v * 0.28
	var depth := g.prog(side, ball)
	var front := Vector3(0, 0, g.dz(side))
	var flank := signf(ball.x) if absf(ball.x) > 3.0 else (-1.0 if owner.v.x < 0.0 else 1.0)
	var shift := 0.0
	for o: Mover in g.M[1 - side]:
		if not o.data.gk and not o.data.has("fora"):
			shift += clampf(o.p.x * flank / 13.0, -1.0, 1.0)
	switch_play = smoothstep(0.22, 0.65, absf(ball.x) / g.HW) * smoothstep(0.8, 4.0, shift)
	# Quando o portador é o último homem, o volante se mostra à
	# frente dele. A partir do meio, oferece o passe de retorno.
	_support_at = ball - Vector3.RIGHT * flank * 8.6 + front * lerpf(7.7, -8.8, smoothstep(0.24, 0.44, depth))
	_support_at.x *= 0.82
	_relay_at = ball + front * lerpf(11.5, 6.0, smoothstep(0.52, 0.81, depth))
	_relay_at.x = clampf(ball.x + flank * 8.0, -g.HW + 4.0, g.HW - 4.0)
	if absf(ball.x) > 0.53 * g.HW:
		_relay_at.x = ball.x * 0.55
	var cost := INF
	var width_cost := INF
	var back_count := 0
	_underlap = absf(ball.x) > 0.72 * g.HW
	for m: Mover in g.M[side]:
		if m == owner or not _free(m) or float(m.data.get("rompe", 0.0)) > 0.0:
			continue
		var base: Vector2 = m.data.base
		var wing := base.x * -g.dz(side) * flank
		if base.y < 0.34 and absf(base.x) < 0.55 and g.prog(side, m.p) < depth - 0.07:
			back_count += 1
		if base.y < 0.35 and wing > 0.60 and depth > 0.48 and depth < 0.82 and absf(ball.x) > 0.22 * g.HW:
			overlap = m
		if wing < -0.52 and base.y > 0.35:
			var dist := absf(base.y - depth)
			if dist < width_cost:
				width_cost = dist
				wide = m
		if base.y < 0.34 or base.y > 0.62 or absf(base.x) > 0.55:
			continue
		var d := m.dist(_support_at) + 19.0 * absf(base.y - 0.39)
		if d < cost:
			cost = d
			pivot = m
	cost = INF
	for m: Mover in g.M[side]:
		if m == owner or m == pivot or m == wide or not _free(m) or float(m.data.get("rompe", 0.0)) > 0.0:
			continue
		var base: Vector2 = m.data.base
		if base.y < 0.40 or base.y > 0.68:
			continue
		var d := m.dist(_relay_at) + 8.0 * absf(base.y - 0.54)
		if m == g.tat.veio:
			d -= 3.5
		if d < cost:
			cost = d
			relay = m
	if pivot != null:
		_support_at = _clear_lane(g, owner, _support_at)
	if relay != null:
		_relay_at = _clear_lane(g, owner, _relay_at)
	# A passagem do lateral exige proteção para a perda. Perto da
	# bandeira, ele entra por dentro e deixa a faixa externa para o ponta.
	if overlap != null and _overlap_wait <= 0.0 and g.own != null and g.own_t > 0.28 and back_count >= 2:
		if float(overlap.data.run) <= 0.0 and float(overlap.data.get("gas", 1.0)) > 0.35 and overlap.dist(ball) < 32.0:
			var channel := Vector3(flank * g.HW * (0.55 if _underlap else 0.88), 0, ball.z + g.dz(side) * 7.5)
			if g._lane(owner, channel) > 1.25 and g._pressure(owner) < 0.72:
				overlap.data.run = 3.2
				_overlap_wait = 4.8


func _clear_lane(g: TeamSport, owner: Mover, target: Vector3) -> Vector3:
	var original := g._lane(owner, target)
	if original > 2.0:
		return target
	var across := owner.p.direction_to(target).cross(Vector3.UP) * 3.1
	var left := target - across
	var right := target + across
	var a := g._lane(owner, left)
	var b := g._lane(owner, right)
	return target if original >= maxf(a, b) else (left if a > b else right)


func attack(g: TeamSport, m: Mover, base_at: Vector3, depth: float) -> Vector3:
	var b: Vector2 = m.data.base
	if m == pivot:
		var support := _support_at
		# Mantém um homem à frente dos dois zagueiros para a perda.
		if depth > 0.65:
			support.x *= 0.62
			support.z -= g.dz(side) * 4.2
		return base_at.lerp(support, 0.72)
	if m == relay and depth < 0.76:
		return base_at.lerp(_relay_at, 0.70 if g.tat.modo != "contra" else 0.42)
	if m == wide and depth < 0.74:
		var width := signf(base_at.x) * g.HW * (0.76 + 0.11 * _width)
		base_at.x = lerpf(base_at.x, width, 0.36 + 0.50 * switch_play)
		base_at.z = lerpf(base_at.z, _holder.p.z + 8.0 * g.dz(side), 0.48 * switch_play)
	if overlap != null and float(overlap.data.run) > 0.1:
		if m == overlap:
			base_at.x = signf(_holder.p.x) * g.HW * (0.55 if _underlap else 0.88)
		elif b.y < 0.35 and absf(b.x) > 0.6:
			base_at.x *= 0.64
			base_at.z -= g.dz(side) * 3.0
	return base_at


func defend(g: TeamSport, m: Mover, at: Vector3, ball: Vector3, depth: float) -> Vector3:
	if m == presser:
		if float(m.data.get("bote", 0.0)) > 0.0:
			return at
		var goal := g.goal_of(1 - side)
		var gap := at.distance_to(ball) * (1.0 - trap * 0.17)
		var inside := Vector3.RIGHT * -clampf(ball.x / 8.0, -1.0, 1.0)
		var force_wide := ball.direction_to(goal).lerp(inside, 0.23 * smoothstep(0.12, 0.39, depth))
		return ball + force_wide.normalized() * gap + _holder.v * 0.16
	if m == cover:
		return _cover_at
	var base: Vector2 = m.data.base
	if base.y < 0.34:
		var far := signf(at.x) != signf(ball.x)
		if far:
			at.x *= 1.0 - smoothstep(0.19, 0.67, absf(ball.x) / g.HW) * 0.21
		# Linha compacta. Nas costas do lateral, o zagueiro mais
		# próximo acompanha o corredor em vez de subir em bloco.
		var height := clampf(depth * 0.66 + (_push - 0.5) * 0.11 - 0.035, 0.064, 0.48)
		if threat != null and absf(threat.p.x - m.p.x) < 9.0 and threat.v.z * g.dz(side) < -2.0:
			height = minf(height, maxf(0.046, g.prog(side, threat.p + threat.v * 0.38) - 0.017))
		at.z = lerpf(at.z, (height * 2.0 - 1.0) * g.HL * g.dz(side), 0.51)
	elif base.y < 0.62 and absf(base.x) < 0.55:
		var goal := g.goal_of(1 - side)
		var shield := ball.move_toward(goal, minf(9.0, ball.distance_to(goal) * 0.48))
		shield.x = lerpf(shield.x, base.x * g.HW * -g.dz(side), 0.48)
		at = at.lerp(shield, 0.37)
	return at


## A tabela só existe com o corredor aberto. A inversão também perde
## prioridade se o ponta já está marcado quando a bola chega.
func pass_bonus(g: TeamSport, m: Mover, receiver: Mover, lane: float, pressure: float, free: float) -> float:
	if m != _holder or not _attack:
		return 0.0
	var window := smoothstep(0.78, 2.48, lane) * (0.17 + 0.83 * free)
	if receiver == pivot:
		return window * (0.12 + 1.12 * pressure)
	if receiver == relay:
		var forward := (receiver.p.z - m.p.z) * g.dz(side)
		var give_back := 0.82 if receiver == g.tat.veio and forward > 2.0 else 0.0
		return window * (0.36 + give_back)
	if receiver == wide:
		return window * switch_play * 1.30
	if receiver == overlap and float(receiver.data.run) > 0.2:
		return window * 0.64
	return 0.0


## Passe e movimento. O zagueiro que inverte o jogo não sai por
## reflexo rumo à área, o meia pode acelerar pela frente do marcador.
func follow_pass(g: TeamSport, m: Mover, receiver: Mover, distance: float) -> void:
	var base: Vector2 = m.data.base
	if base.y < 0.38 or m == pivot or distance > 20.0 or distance < 2.5:
		return
	var heading := m.p.direction_to(receiver.p)
	if heading.z * g.dz(side) < -0.55 or float(m.data.get("gas", 1.0)) < 0.18:
		return
	var meet := m.p + Vector3(heading.x * 2.8, 0.0, g.dz(side) * 6.0)
	if g._lane(receiver, meet) > 1.3 and g._pressure(m) < 0.75:
		m.data.run = maxf(float(m.data.run), 1.38)


## O primeiro ajuste é da passada. Mudanças pequenas no alvo são
## amortecidas, mas uma bola solta, o receptor e quem o jogador
## controla não entram neste filtro.
func steer(m: Mover, at: Vector3, dt: float) -> Vector3:
	var fast := m == presser or m == cover or float(m.data.run) > 0.0
	if not fast and m.dist(at) < 0.32 and m.v.length_squared() < 1.0:
		return m.p
	var angle := (m.goal - at).limit_length(1.0 if fast else 2.8)
	return at + angle * exp(-dt * (16.0 if fast else 8.0))


## O limite de ritmo sobe antes da aceleração da passada. A freada
## começa com o giro, sem alterar diretamente a velocidade do corpo.
func tempo(g: TeamSport, m: Mover, at: Vector3, top: float, dt: float) -> float:
	var delta := at - m.p
	var gap := delta.length()
	var run := float(g.C.run)
	var sprint := float(g.C.sprint)
	var gas := smoothstep(0.16, 0.77, float(m.data.get("gas", 1.0)))
	var breakaway := float(m.data.run) > 0.0
	var emergency := not _attack and (m == presser or m == cover or g.tat.modo == "contra")
	if emergency:
		if m == cover:
			top = maxf(top, lerpf(run * 0.62, sprint * 0.98, smoothstep(1.2, 7.5, gap)))
		elif m == presser and not breakaway:
			var chase := smoothstep(2.2, 6.3, gap)
			top *= lerpf(0.68 + trap * 0.30, 1.0, chase) if float(m.data.get("bote", 0.0)) <= 0.0 else 1.0
	elif breakaway:
		top = lerpf(run, top, 0.50 + 0.50 * gas)
	elif (m == pivot or m == relay) and g.own != null:
		var help := smoothstep(1.0, 7.5, gap)
		top = maxf(top, run * help * (0.76 + 0.28 * _push))
	if not emergency and not breakaway:
		top = minf(top, run + (sprint - run) * gas)
	var facing := m.v.normalized().dot(delta.normalized())
	if m.v.length_squared() > 4.0 and facing < 0.76:
		top = minf(top, lerpf(run * 0.54, sprint, smoothstep(-0.42, 0.76, facing)))
	if not breakaway:
		top = minf(top, lerpf(1.10, sprint, smoothstep(0.2, 4.5 if emergency else 5.7, gap)) + (1.4 if emergency else 0.0))
	var rate := 18.0 if emergency or breakaway else 10.5
	return move_toward(m.top, top, rate * dt)


## Ao conduzir, dá um toque mais longo no espaço livre e recolhe a
## passada antes do duelo. O gesto de drible conserva a sua própria curva.
func carry(g: TeamSport, m: Mover, desired: Array, dt: float, runway: float) -> Array:
	if m != _holder or not _attack or m.data.gk or m.data.has("cut") or float(m.data.get("burst", 0.0)) > 0.0:
		return desired
	var to: Vector3 = desired[0]
	var top := float(desired[1])
	var direction := m.p.direction_to(to)
	var depth := g.prog(side, m.p)
	var forward := direction.z * g.dz(side)
	var pressure := g._pressure(m)
	var room := runway * (1.0 - pressure) * smoothstep(0.26, 0.82, forward)
	var launch := smoothstep(0.22, 0.66, g.own_t) * (1.0 - smoothstep(0.78, 0.92, depth))
	if top > float(g.C.run) * 0.55 and room > 0.18:
		var gas := smoothstep(0.14, 0.68, float(m.data.get("gas", 1.0)))
		var burst := launch * room * gas
		top = lerpf(top, maxf(top, float(g.C.sprint) * 0.91), burst)
		# A meta da condução tem de ficar além do espaço de frenagem
		# do Mover, ou uma reta livre nunca chega ao ritmo de arrancada.
		to += direction * (2.5 * burst)
	elif pressure > 0.2 and forward > 0.1:
		top *= 1.0 - 0.21 * pressure
	# Guarda a intenção antes do fator de dificuldade e dos botões.
	# Usar m.top aqui aplicaria o fator outra vez a cada quadro.
	if _carry_top < 0.0:
		_carry_top = float(desired[1])
	_carry_top = move_toward(_carry_top, top, dt * (13.0 if top < _carry_top else 9.5))
	desired[0] = to
	desired[1] = _carry_top
	return desired
