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
static func aim(side: float, height: float, eta: float, ability: float, move: float, error: Vector2, guess: int) -> Vector3:
	var penalty := guess != 2
	var reaction := 0.035 if penalty else lerpf(0.235, 0.135, ability)
	var time := maxf(eta - reaction, 0.0)
	var ready := smoothstep(0.0, 0.17, time)
	var edge := 0.28 + 0.46 * ready + time * lerpf(4.0, 5.7, ability)
	var limit := minf(3.30, edge) * (1.0 - 0.22 * smoothstep(1.6, 2.55, height))
	var x := side + error.x
	if penalty:
		if guess == 0:
			x = clampf(x, -0.48, 0.48)
		else:
			x = float(guess) * maxf(1.05, absf(x))
	var y := clampf(height + error.y, 0.95 - 0.78 * ready, 1.42 + 0.98 * ready)
	var drift := clampf(move, -4, 4) * reaction * 0.48
	return Vector3(clampf(x, drift - limit, drift + limit), y, reaction)


## Varredura entre quadros: o centro pode atravessar a luva por inteiro
## em 1/60 s. A terceira componente da mira guarda o atraso de reação.
static func contact(from: Vector3, to: Vector3, plan: Dictionary, now: float) -> Vector3:
	var origin: Vector3 = plan["origin"]
	var along: Vector3 = plan["look"]
	var a := (from - origin).dot(along)
	var b := (to - origin).dot(along)
	if a < 0.0 or b > 0.0 or a <= b:
		return Vector3.INF
	var p := from.lerp(to, a / (a - b))
	var side := (p - origin).dot(Vector3.UP.cross(along))
	var aim_at: Vector3 = plan["aim"]
	var travel := smoothstep(0.0, 0.24, now - aim_at.z)
	var center := Vector2(aim_at.x * travel * 0.58, 0.92)
	var chest := Vector2(aim_at.x * travel * 0.82, lerpf(1.39, aim_at.y, travel * 0.58))
	var point := Vector2(side, p.y)
	var torso := Geometry2D.get_closest_point_to_segment(point, center, chest)
	if point.distance_to(torso) <= 0.325 or (absf(side - center.x) < 0.30 and p.y < center.y):
		return p
	var reach := smoothstep(0.0, 0.125, now - aim_at.z)
	var glove := Vector2(aim_at.x * reach, lerpf(0.95, aim_at.y, reach))
	return p if point.distance_to(glove) <= 0.225 else Vector3.INF


## Se não conseguir encaixar, a luva desvia para longe do centro.
## Uma mão esticada na ponta dos dedos não inverte toda a velocidade.
static func parry(speed: Vector3, x: float, goal_side: float, stretch: float) -> Vector3:
	var away := signf(x) if absf(x) > 0.03 else (1.0 if speed.x >= 0.0 else -1.0)
	var out := Vector3(away * lerpf(0.31, 0.55, stretch), lerpf(0.22, 0.13, stretch), goal_side * lerpf(0.55, -0.16, stretch))
	return out.normalized() * speed.length() * lerpf(0.31, 0.52, stretch)
