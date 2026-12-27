extends RefCounted
## Um toque dá velocidade à bola. Até o próximo toque ela perde velocidade
## pelo atrito do piso e pelo amortecimento da condução. O resultado de um
## passo independe de quantos quadros o desenham.


## x = distância percorrida no intervalo, y = velocidade na saída.
static func roll(speed: float, drag: float, dt: float) -> Vector2:
	if speed <= 0.0:
		return Vector2.ZERO
	var bias := 1.4 / drag
	var moving := minf(dt, log(1.0 + speed / bias) / drag)
	var decay := exp(-drag * moving)
	return Vector2((speed + bias) * (1.0 - decay) / drag - bias * moving, maxf(0.0, (speed + bias) * decay - bias))


## Inversa da integral de roll. Na passada seguinte o pé deve alcançar a
## bola outra vez. A perna mais comprida pode alongar essa passada.
static func impulse(speed: float, gap: float, period: float, drag: float, skill: float) -> float:
	var bias := 1.4 / drag
	var target := lerpf(0.45, 0.32, clampf(skill, 0.0, 1.0))
	var distance := maxf(speed * period + target - gap, 0.0)
	var launch := (distance + bias * period) * drag / (1.0 - exp(-period * drag)) - bias
	return clampf(launch, speed + 0.25, speed + 0.54 + 0.43 * speed)


## Amortece a entrada pelo lado que recebeu a bola e gira ao redor do
## apoio. Fazer a interpolação em linha reta atravessaria a canela quando
## o passe vem de frente e a intenção é girar para o lado oposto.
static func control(state: Dictionary, desired: Vector3, age: float) -> Vector3:
	var start: Vector3 = state.touch_from
	var impulse_vector: Vector3 = state.first_touch
	var target := desired + impulse_vector * smoothstep(0.0, 0.10, age) * (1.0 - smoothstep(0.10, 0.38, age))
	if start.length_squared() < 0.01 or age >= 0.26:
		return target
	var phase := smoothstep(0.0, 0.26, age)
	var heading := start.normalized()
	var angle := heading.signed_angle_to(target, Vector3.UP)
	# Quando o direcional cruza a meia-volta, +179° e -179° são
	# rumos vizinhos. Mantém a curva no mesmo lado da perna.
	var previous := float(state.get("touch_angle", angle))
	angle = previous + angle_difference(previous, angle)
	state.touch_angle = angle
	var radius := lerpf(start.length(), maxf(target.length(), 0.22), phase)
	return heading.rotated(Vector3.UP, angle * phase) * radius
