extends RefCounted
## Goleiro de futebol. O plano é feito ao ler o chute, mas a defesa só vale
## se a bola realmente atingir o corpo ou as luvas na passagem pelo goleiro.


## Bissetriz entre os dois postes. Ao fechar o ângulo, o goleiro ainda
## precisa defender o primeiro pau e ter tempo de voltar para uma cobertura.
static func position(goal: Vector3, ball: Vector3, width: float, rush: bool) -> Vector3:
	var offset := Vector3(ball.x - goal.x, 0, ball.z - goal.z)
	var d := offset.length()
	if d < 0.1:
		return goal
	var post := Vector3.RIGHT * width
	var bisector := ((offset - post).normalized() + (offset + post).normalized()).normalized()
	var depth := lerpf(1.1, 3.7, smoothstep(3.0, 27.0, d))
	if rush:
		bisector = offset.normalized()
		depth = minf(d - 0.45, 12.5)
	var target := goal + bisector * maxf(0.0, minf(depth, d * (0.95 if rush else 0.48)))
	target.x = clampf(target.x, -width * 0.93, width * 0.93) if not rush else clampf(target.x, -10.5, 10.5)
	target.z = signf(goal.z) * minf(absf(goal.z) - 0.25, absf(target.z))
	return target


## Tempo de reação, alcance dos braços e impulso lateral. Um pênalti
## permite antecipar o salto para o lado escolhido, inclusive o lado errado.
static func aim(side: float, height: float, eta: float, ability: float, move: float, error: Vector2, guess: int, reach := 1.0) -> Vector3:
	var penalty := guess != 2
	# De perto o goleiro não espera a bola sair: lê o pé que arma, abre braços e pernas e fecha o que der do gol.
	var reaction := 0.035 if penalty else lerpf(0.235, 0.135, ability) * lerpf(0.42, 1.0, smoothstep(0.16, 0.52, eta))
	var time := maxf(eta - reaction, 0.0)
	var ready := smoothstep(0.0, 0.17, time)
	var edge := (0.28 + 0.46 * ready) * reach + time * lerpf(2.7, 3.9, ability)
	var limit := minf(3.30 * reach, edge) * (1.0 - 0.22 * smoothstep(1.6, 2.55, height))
	var x := side + error.x
	if penalty:
		if guess == 0:
			x = clampf(x, -0.48, 0.48)
		else:
			x = float(guess) * maxf(1.05, absf(x))
	var y := clampf(height + error.y, 0.95 - 0.78 * ready, (1.42 + 0.98 * ready) * reach)
	var drift := clampf(move, -4, 4) * reaction * 0.48
	return Vector3(clampf(x, drift - limit, drift + limit), y, reaction)


## Varredura entre quadros: o centro pode atravessar a luva por inteiro
## em 1/60 s. A terceira componente da mira guarda o atraso de reação.
static func contact(from: Vector3, to: Vector3, plan: Dictionary, now: float, dt := 0.0) -> Vector3:
	var origin: Vector3 = plan.origin
	var along: Vector3 = plan.look
	var a := (from - origin).dot(along)
	var b := (to - origin).dot(along)
	if a < 0.0 or b > 0.0 or a <= b:
		return Vector3.INF
	var fraction := a / (a - b)
	var p := from.lerp(to, fraction)
	var side := (p - origin).dot(Vector3.UP.cross(along))
	var aim_at: Vector3 = plan.aim
	var scale := float(plan.get("scale", 1.0))
	var impact := now - dt * (1.0 - fraction)
	# Usa a mesma curva e o mesmo relógio do mergulho visível. Mesmo
	# uma leitura perfeita não alcança o canto antes da impulsão.
	var keys: Array = plan.get("pose", [])
	var frame := 0.0
	if keys.is_empty():
		keys = Plays.dive(aim_at.x / scale, aim_at.y / scale, 0.30 / scale)
		frame = 0.35 * smoothstep(0.0, 0.24, impact - aim_at.z)
	elif plan.moving:
		frame = maxf(0.0, impact - float(plan.started)) * float(plan.rate)
	var pose := Athlete.sample_keys(keys, frame)
	var point := Vector2(side, p.y) / scale
	var hip := Vector2(pose.hip.x, pose.hip.y)
	var gloves := Vector2.ZERO
	var glove_dist := INF
	for key: String in ["hl", "hr"]:
		var hand := Vector2(pose[key].x, pose[key].y)
		gloves += hand * 0.5
		glove_dist = minf(glove_dist, point.distance_to(hand))
	var glove_radius := 0.104 + 0.11 / scale
	plan["glove"] = glove_dist <= glove_radius
	plan["edge"] = smoothstep(0.08, glove_radius, glove_dist)
	if plan.glove:
		return p
	# Pernas abertas não fecham o espaço entre as chuteiras. Quando
	# o goleiro se estica, o tronco acompanha a inclinação dos braços.
	var lean := smoothstep(0.40, 0.93, absf(gloves.x - hip.x))
	var spine := Vector2(0, 1).lerp(hip.direction_to(gloves), lean).normalized()
	var chest := hip + spine * 0.49
	if point.distance_to(Geometry2D.get_closest_point_to_segment(point, hip, chest)) <= 0.22 + 0.11 / scale:
		return p
	if point.distance_to(chest + spine * 0.21) <= 0.105 + 0.11 / scale:
		return p
	# O antebraço pode desviar um chute entre o peito e a luva,
	# mas esse contato sozinho não permite encaixar a bola.
	var across := Vector2(spine.y, -spine.x)
	for key: String in ["hl", "hr"]:
		var shoulder := chest + across * (0.17 if key == "hl" else -0.17)
		var palm := Vector2(pose[key].x, pose[key].y)
		var arm := Geometry2D.get_closest_point_to_segment(point, shoulder, palm)
		if point.distance_to(arm) <= 0.065 + 0.11 / scale:
			return p
	for key: String in ["fl", "fr"]:
		var shoe := Vector2(pose[key].x, pose[key].y)
		var leg := Geometry2D.get_closest_point_to_segment(point, hip, shoe)
		if point.distance_to(leg) <= 0.089 + 0.11 / scale:
			return p
	return Vector3.INF


## Se não conseguir encaixar, a luva desvia para longe do centro.
## Uma mão esticada na ponta dos dedos não inverte toda a velocidade.
static func parry(speed: Vector3, x: float, goal_side: float, stretch: float) -> Vector3:
	var away := signf(x) if absf(x) > 0.03 else (1.0 if speed.x >= 0.0 else -1.0)
	var out := Vector3(away * lerpf(0.31, 0.55, stretch), lerpf(0.22, 0.13, stretch), goal_side * lerpf(0.55, -0.16, stretch))
	return out.normalized() * speed.length() * lerpf(0.31, 0.52, stretch)


## A posição dos punhos é dada no espaço local do goleiro. Os polegares
## ficam atrás da bola e a perna que recebe o peso acompanha o tronco.
static func hold_pose(height: float, offset: float) -> Array:
	var h := clampf(height,0.22,2.16)
	var crouch := 1.0-smoothstep(0.26,1.13,h)
	var lean := clampf(offset,-0.35,0.35)
	var ready := {"hip":Vector3(lean*0.52,0.88-crouch*0.36,0.02),
		"spine":Vector3(9+crouch*47,0,-lean*25),"head":Vector3(-7-crouch*16,0,lean*10),
		"hl":Vector3(lean+0.108,h,0.44),"hr":Vector3(lean-0.108,h,0.44),
		"fl":Vector3(0.26,0.085,0.10),"fr":Vector3(-0.25,0.085,-0.15)}
	var set := {"hip":Vector3(0,0.86,0),"spine":Vector3(8,0,0),"head":Vector3(-5,0,0),
		"hl":Vector3(0.106,1.21,0.32),"hr":Vector3(-0.106,1.21,0.32),
		"fl":Vector3(0.16,0.085,0.09),"fr":Vector3(-0.16,0.085,-0.13)}
	for hand in ["hl","hr"]:
		var inward := -1.0 if hand=="hl" else 1.0
		ready[hand+"f"] = Vector3(0.17*inward,1.0-2.0*crouch,0.48)
		set[hand+"f"] = Vector3(0.15*inward,0.58,0.96)
		for key: Dictionary in [ready,set]:
			key[hand+"n"] = Vector3(inward,0.18,0.28)
	for key: Dictionary in [ready,set]:
		key["flp"] = Vector3(0.34,0,1)
		key["frp"] = Vector3(-0.34,0,1)
		key["hlp"] = Vector3(0.65,-0.44,-0.70)
		key["hrp"] = Vector3(-0.65,-0.44,-0.70)
	return [[0.0,ready],[0.31+crouch*0.22,set],[6.5,set]]


static func delivery(high: bool) -> Array:
	var wind := {"hip":Vector3(0,0.81,-0.04),"spine":Vector3(-9 if high else 27,32,4),"head":Vector3(2 if high else -18,-22,0),
		"hl":Vector3(0.27,1.37,0.48),"hr":Vector3(-0.40,1.63 if high else 0.66,-0.41),
		"fl":Vector3(0.17,0.085,0.31),"fr":Vector3(-0.18,0.085,-0.26)}
	var send := {"hip":Vector3(0,0.84 if high else 0.53,0.17),"spine":Vector3(14 if high else 52,-14,-8),"head":Vector3(-12 if high else -28,7,3),
		"hl":Vector3(0.41,1.03,-0.08),"hr":Vector3(-0.19,1.93 if high else 0.19,0.64),
		"hrf":Vector3(0,-0.42,1),"hrn":Vector3(0,0.35,0.78),
		"fl":Vector3(0.17,0.085,0.31),"fr":Vector3(-0.18,0.15,-0.26)}
	var finish := {"hip":Vector3(0,0.83,0.10),"spine":Vector3(19,-20,0),"head":Vector3(-14,15,0),
		"hl":Vector3(0.30,0.91,-0.16),"hr":Vector3(0.05,1.23,0.55),
		"fl":Vector3(0.17,0.085,0.31),"fr":Vector3(-0.18,0.085,0.02)}
	for key: Dictionary in [wind,send,finish]:
		key["flp"] = Vector3(0.25,0,1)
		key["frp"] = Vector3(-0.42,0,1)
		key["hlp"] = Vector3(0.75,-0.51,-0.45)
		key["hrp"] = Vector3(-0.8,0.0,-0.52) if high else Vector3(-0.72,-0.18,-0.75)
	return [[0.0,hold_pose(1.21,0.0)[1][1]],[0.16,wind],[0.32,send],[0.63,finish]]


static func can_collect(local: Vector3, speed: float, height: float, wet: float) -> bool:
	if local.z < -0.18 or local.z > 0.94 or local.y > height*1.21+0.27:
		return false
	var spread := 0.55+0.12*smoothstep(0.3,1.3,local.y)
	return absf(local.x)<spread and speed<19.5-2.2*wet and local.y>0.0
