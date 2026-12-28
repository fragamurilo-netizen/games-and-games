extends RefCounted
## Um toque dá velocidade à bola. Até o próximo toque ela perde velocidade
## pelo atrito do piso e pelo ar. O resultado de um
## passo independe de quantos quadros o desenham. A condução em si está em Conducao.


## x = distância percorrida no intervalo, y = velocidade na saída. É a mesma rolagem da bola solta.
static func roll(speed: float, drag: float, dt: float) -> Vector2:
	return BolaCampo.rola(speed, drag, dt)


## Inversa da integral de roll. Na passada seguinte o pé deve alcançar a
## bola outra vez. A perna mais comprida pode alongar essa passada.
static func impulse(speed: float, gap: float, period: float, drag: float, skill: float) -> float:
	var b := BolaCampo.B * drag / BolaCampo.FREIO
	var bias := BolaCampo.A / BolaCampo.B
	var target := lerpf(0.45, 0.32, clampf(skill, 0.0, 1.0))
	var distance := maxf(speed * period + target - gap, 0.0)
	var launch := (distance + bias * period) * b / (1.0 - exp(-period * b)) - bias
	return clampf(launch, speed + 0.25, speed + 0.54 + 0.43 * speed)
