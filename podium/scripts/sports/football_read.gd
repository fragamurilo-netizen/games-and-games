extends RefCounted
## Leitura de espaços no futebol. Tempos em segundos, posições no plano do
## gramado. Não usa o esqueleto nem sorteios. A habilidade do passador e
## a pressão da defesa ainda definem a dispersão depois de escolhida a mira.

const Keeper := preload("res://scripts/sports/keeper.gd")


## Destino e tempo dependem um do outro. Refaz a estimativa com o atrito
## deste piso e evita pedir uma segunda arrancada a quem está freando.
static func pass_target(s: TeamSport, passer: Mover, receiver: Mover, air_speed: float, through: bool) -> Vector3:
	var start := s.bp.slide(Vector3.UP)
	var target := receiver.p
	var direction := Vector3(0, 0, s.dz(int(passer.data.s)))
	var open := (receiver.goal - receiver.p).slide(Vector3.UP)
	var velocity := receiver.v.slide(Vector3.UP)
	var speed := velocity.length()
	var turning := 1.0 - maxf(0.0, velocity.normalized().dot(open.normalized()))
	var sprint := float(s.C.sprint)
	var free := float(receiver.data.get("run", 0.0))
	var run := through or free > 0.0
	var heading := direction
	if through:
		# A enfiada diagonal acompanha a passada do ponta. O apoio volta
		# ao eixo do ataque se o companheiro vinha pedir a bola de costas.
		var diagonal := velocity.normalized()
		if diagonal.dot(direction) > -0.25:
			heading = direction.lerp(diagonal, 0.62 * smoothstep(0.7, 4.0, speed)).normalized()
	for i in 3:
		var distance := start.distance_to(target)
		var flight := distance / air_speed if air_speed > 0.0 else TeamSport.ground_pass(distance, through, s.turf_drag).y
		flight = clampf(flight, 0.10, 1.95 if s.pitch == "campo" else 1.42)
		var coast := flight * (0.96 - 0.22 * smoothstep(0.72, 1.85, flight))
		if not run:
			# O vetor de velocidade sozinho prolongaria a corrida através
			# da linha mesmo quando a meta de deslocamento já foi atingida.
			var braking := speed * speed / maxf(2.0 * receiver.acc, 1.0)
			coast = minf(coast, maxf(open.length(), braking) / maxf(speed, 0.1))
			coast *= 1.0 - 0.52 * turning
		target = receiver.p + velocity * coast
		if through:
			var runway := minf(flight, maxf(0.0, (sprint - speed) / maxf(receiver.acc, 1.0)))
			var room := speed * runway + 0.5 * receiver.acc * runway * runway + sprint * (flight - runway)
			var depth := clampf(1.0 + distance * 0.16, 1.25, 5.8 if s.pitch == "campo" else 3.0)
			var advance := velocity * (0.43 * coast) + heading * depth
			target = receiver.p + advance.limit_length(room + 0.55)
		target.x = clampf(target.x, -s.HW + 1.0, s.HW - 1.0)
		target.z = clampf(target.z, -s.HL + 1.0, s.HL - 1.0)
	return target


## Tempo para chegar à bola, incluindo a frenagem quando ela vem pelas
## costas. A fórmula tem dois trechos, aceleração constante e corrida.
static func arrival(player: Mover, spot: Vector3, speed: float, reach: float) -> float:
	var gap := (spot - player.p).slide(Vector3.UP)
	var distance := gap.length() - reach
	if distance <= 0.0:
		return 0.0
	var closing := clampf(player.v.dot(gap.normalized()), -speed, speed)
	var acc := maxf(2.0, player.acc)
	var until_run := (speed - closing) / acc
	var first := (speed + closing) * 0.5 * until_run
	if distance <= first:
		return (sqrt(closing * closing + 2.0 * acc * distance) - closing) / acc
	return until_run + (distance - first) / speed


static func intercept(s: TeamSport, player: Mover) -> Vector2:
	var side: int = player.data.s
	var goalie: bool = player.data.gk
	var hands: bool = goalie and s.last != null and s.last.data.s != side
	var height := float(player.a.info.get("spec", {}).get("altura", 1.82))
	var speed := float(s.C.sprint) * player.pace
	var goal_z := s.goal_of(1 - side).z
	for i in s.path.size():
		var point: Vector3 = s.path[i]
		if absf(point.x) > s.HW or absf(point.z) > s.HL:
			break
		var catch := hands and s._box(point, goal_z)
		if point.y > (height * 1.21 + 0.27 if catch else s.reach_h()):
			continue
		var time := float(i) * 0.15
		var reach := 0.78 if catch else 0.58
		if i + 1 < s.path.size() and player.dist(point) > speed * time + reach:
			continue
		var eta := arrival(player, point, speed, reach)
		if eta <= time or i + 1 == s.path.size():
			return Vector2(maxf(time, eta), i)
	# Um passe prestes a sair ainda pode ser salvo na linha. Não manda
	# ninguém correr para trás da rede ou abandonar o campo.
	var index := 0
	for i in s.path.size():
		var point: Vector3 = s.path[i]
		if absf(point.x) > s.HW or absf(point.z) > s.HL:
			break
		index = i
	return Vector2(maxf(index * 0.15, arrival(player, s.path[index], speed, 0.58)), index)


## Abandona a linha só se chegar antes do atacante. O avanço manual pode
## assumir mais risco, sem mandar o goleiro para fora em um cruzamento.
static func sweep(s: TeamSport, side: int, manual: bool) -> bool:
	if s.own != null or not s.shot.is_empty() or s.st != "jogo" or s.chase[side] != s.M[side][0]:
		return false
	var target: Vector3 = s.chase_p[side]
	var goal := s.goal_of(1 - side)
	var legal := s._box(target, goal.z)
	var backpass: bool = s.rcv == s.M[side][0]
	var depth := (target.z - goal.z) * s.dz(side)
	if depth < 0.0 or absf(target.x) > s.HW:
		return false
	if not legal and not (manual or backpass):
		return false
	if target.distance_to(goal) > (19.5 if s.pitch == "campo" else (10.5 if s.pitch == "areia" else 7.5)):
		return false
	var margin := 0.08 if s.pitch == "campo" else 0.04
	return manual or backpass or s.chase_time[side] + margin < s.chase_time[1 - side]


## No mano a mano a saída depende da direção da corrida, de quem ainda
## cobre o atacante e da largura do gol. Em ângulo fechado, protege o poste.
static func guard(s: TeamSport, side: int, manual: bool) -> void:
	var gk: Mover = s.M[side][0]
	var goal := s.goal_of(1 - side)
	var point := s.own.p if s.own != null else s.bp
	var rush := manual
	var width := float(s.C.gw)
	var depth := (point.z - goal.z) * s.dz(side)
	var distance := point.distance_to(goal)
	if s.own != null and s.own.data.s != side:
		var limit := 11.5 if s.pitch == "campo" else (7.5 if s.pitch == "areia" else 5.8)
		var approaching := s.own.v.dot(point.direction_to(goal))
		var isolated := s._pressure(s.own) < 0.32
		var direct := absf(point.x) < width + maxf(0.0, depth) * 0.55
		var threat := approaching > 0.45 or distance < limit * 0.63
		if isolated and direct and threat and depth > 0.6 and distance < limit:
			rush = true
		# Primeiro passo na trajetória prevista, antes de a bola sair do pé.
		point += s.own.v * (0.17 if rush else 0.09)
		point.z = clampf(point.z, -s.HL + 0.2, s.HL - 0.2)
	var target := Keeper.position(goal, point, width, rush)
	if not rush and s.pitch != "campo":
		var scale := 0.56 if s.pitch == "futsal" else 0.72
		target.z = lerpf(goal.z, target.z, scale)
	if rush and not manual:
		# Não mergulha nos pés do atacante antes de ele adiantar a bola.
		var block := 1.15 if s.pitch == "campo" else 0.82
		target = goal + (target - goal).limit_length(maxf(0.20, distance - block))
	gk.go(target, float(s.C.sprint) if rush else 5.2)
	gk.face = point


## No encaixe incompleto perto do peito as duas mãos ainda podem orientar
## o rebote. Evita o lado com atacantes chegando à pequena área.
static func parry_side(s: TeamSport, gk: Mover, original: float) -> float:
	var risk := Vector2.ZERO
	var side := int(gk.data.s)
	var depth := Vector3(0, 0, s.dz(side) * 2.7)
	for rival: Mover in s.M[1 - side]:
		if rival.data.has("fora") or rival.data.gk:
			continue
		var approach := rival.p + rival.v * 0.36 - gk.p - depth
		risk.x += 1.0 / (1.0 + approach.distance_squared_to(Vector3.LEFT * 2.5))
		risk.y += 1.0 / (1.0 + approach.distance_squared_to(Vector3.RIGHT * 2.5))
	if absf(risk.x - risk.y) < 0.038:
		return original
	return 1.0 if risk.x > risk.y else -1.0
