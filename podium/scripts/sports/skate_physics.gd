extends RefCounted
## Contato do skate em metros. O ponto de referência é a projeção do
## centro entre os trucks, na altura das quatro bandas de rodagem.
const AXLE := 0.207
const TRACK := 0.087
const RADIUS := 0.029
const GRAVITY := 9.8
const DRIVE_IN := 0.32
const DRIVE_OUT := 0.44

var normal := Vector3.UP
var height := 0.0
var blocked := false
var touching := 4
var turn_rate := 0.0
var steer := 0.0
var slip := 0.0
var side_load := 0.0
var normal_load := 1.0
var stroke := -1.0
var foot_span := 0.0
var foot_distance := 0.0
var wheel_angle := Vector4.ZERO
var wheel_speed := Vector4.ZERO


## O perfil do centro é só uma estimativa inicial. Ajustamos o plano
## pela distância entre as rodas, inclusive quando cada eixo se apoia
## em uma peça diferente. Uma parede não vira uma rampa invisível.
func sample(track: Pista, pos: Vector3, heading: float) -> void:
	var center := track.altura(pos.x, pos.z)
	var surface := track.normal(pos.x, pos.z)
	var forward := Vector3(sin(heading), 0.0, cos(heading)).slide(surface).normalized()
	var right := surface.cross(forward)
	var nose := forward * AXLE
	var edge := right * TRACK
	var floor_y := Vector4.ZERO
	var lowest := 0.0
	var highest := 0.0
	blocked = false
	touching = 0
	for i in 4:
		var offset := (nose if i >= 2 else -nose) + (edge if i % 2 else -edge)
		var dy := track.altura(pos.x + offset.x, pos.z + offset.z) - center - offset.y
		# O contato das rodas dianteiras detecta a quina antes do corpo.
		if i >= 2 and dy > 0.11 and surface.y > 0.9:
			var mid := track.altura(pos.x + offset.x * 0.5, pos.z + offset.z * 0.5)
			var other := track.normal(pos.x + offset.x, pos.z + offset.z)
			if other.y > 0.92 and absf(mid - center - (offset.y + dy) * 0.5) > 0.046:
				blocked = true
		if absf(dy) > 0.11:
			continue
		floor_y[i] = dy
		lowest = minf(lowest, dy)
		highest = maxf(highest, dy)
		touching += 1
	height = center
	normal = surface
	if touching < 3 or highest - lowest < 0.0001:
		return
	var along := (floor_y.z + floor_y.w - floor_y.x - floor_y.y) * 0.25
	var across := (floor_y.y + floor_y.w - floor_y.x - floor_y.z) * 0.25
	var plane := (nose + Vector3.UP * along).cross(edge + Vector3.UP * across)
	if plane.y > 0.001:
		normal = plane.normalized()
		# A diagonal mais alta sustenta a tábua quando a pista torce.
		height += maxf(floor_y.x + floor_y.w, floor_y.y + floor_y.z) * 0.5


## Tração lateral limitada pela carga. Se a curva pedir mais força do
## que as rodas conseguem transmitir, a tábua deriva e perde velocidade.
func carve(speed: float, input: float, plan: float, dt: float) -> float:
	var requested := input * (1.0 - 0.17 * plan)
	var wheelbase := AXLE * 2.0
	var lock := minf(0.212, atan(1.68 * wheelbase / maxf(speed, 0.1)))
	steer = lock * requested
	var desired := 2.0 * speed * tan(steer) / wheelbase
	var grip := GRAVITY * clampf(normal_load, 0.62, 1.55) * (1.12 + 0.05 * plan)
	turn_rate = clampf(desired, -grip / maxf(speed, 0.1), grip / maxf(speed, 0.1))
	var excess := desired - turn_rate
	slip = lerpf(slip, clampf(excess * 0.135, -0.29, 0.29), 1.0 - exp(-dt * 11.0))
	side_load = lerpf(side_load, speed * turn_rate / grip, 1.0 - exp(-dt * 8.5))
	return exp(-dt * (absf(requested) * 0.035 + absf(excess) * 0.105))


## O relógio da remada pertence à simulação, inclusive quando a imagem
## está desligada. O pé percorre um passo fixo durante a fase de apoio.
## A integral da curva de força evita perder a impulsão em quadros longos.
func push(speed: float, target: float, allow: bool, dt: float) -> float:
	if not allow:
		stroke = -1.0
		return 0.0
	if stroke < 0.0:
		if target - speed < 0.32:
			return 0.0
		stroke = 0.0
	var delta_v := 0.0
	if stroke < DRIVE_IN:
		stroke = minf(DRIVE_IN, stroke + dt * 1.15)
		if stroke >= DRIVE_IN:
			foot_distance = 0.0
			foot_span = clampf(speed * 0.12, 0.36, 0.68)
	elif stroke < DRIVE_OUT:
		var before := foot_distance / foot_span
		foot_distance = minf(foot_span, foot_distance + maxf(1.6, speed) * dt)
		var after := foot_distance / foot_span
		stroke = lerpf(DRIVE_IN, DRIVE_OUT, after)
		var impulse := (smoothstep(0.0, 1.0, after) - smoothstep(0.0, 1.0, before)) * 1.92
		delta_v = minf(maxf(target - speed, 0.0), minf(impulse, dt * 12.5))
		if after >= 1.0:
			stroke = DRIVE_OUT
	else:
		stroke += dt * 1.14
		if stroke >= 1.0:
			stroke = -1.0
	return delta_v


## Cada roda percorre o próprio arco. No ar e no corrimão ela continua
## girando por inércia. No manual, apenas o eixo apoiado ganha tração.
func roll(speed: float, grounded: bool, axle: int, dt: float) -> void:
	for i in 4:
		if grounded and (axle < 0 or i / 2 == axle):
			var across := TRACK if i % 2 else -TRACK
			wheel_speed[i] = (speed - turn_rate * across) / RADIUS
		else:
			wheel_speed[i] *= exp(-0.38 * dt)
		wheel_angle[i] = fposmod(wheel_angle[i] + wheel_speed[i] * dt, TAU)
