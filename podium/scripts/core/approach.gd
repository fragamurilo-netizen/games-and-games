extends RefCounted
## Percurso de um atleta entre a área de espera e o início de uma tentativa.
## A velocidade da passada acompanha a distância percorrida, inclusive ao acelerar a TV.

var points: Array[Vector3] = []
var yaw: float
var arrival: Callable
var speed := 0.0
var _corner := 0
var _pace: float


func _init(a: Athlete, target: Vector3, angle: float, callback: Callable, via: Vector3, route: Array[Vector3]) -> void:
	yaw = angle
	arrival = callback
	points.append_array(route)
	if via.is_finite():
		points.append(via)
	points.append(target)
	_pace = lerpf(1.65, 4.6, smoothstep(1.5, 10.0, a.position.distance_to(target)))
	a.emote_stop()
	a.ik = {}
	a.layers = {}
	a.hip_offset = Vector3.ZERO
	a.hip_turn = Quaternion.IDENTITY
	a.grip = [0.24, 0.24]
	a.play("parado", {"blend": 0.28})


func advance(a: Athlete, dt: float, rate: float) -> bool:
	var step := dt * rate
	var to := points[_corner] - a.position
	var d := to.length()
	var last := _corner == points.size() - 1
	var moving := d > 0.0001
	var facing := atan2(to.x, to.z) if moving else yaw
	if last:
		facing = lerp_angle(yaw, facing, smoothstep(0.0, 0.65, d))
	a.rotation.y = rotate_toward(a.rotation.y, facing, 5.8 * step)
	# Tira o peso do pé de apoio antes de partir em outra direção.
	var turn := absf(angle_difference(a.rotation.y, facing))
	var cap := minf(_pace, sqrt(14.0 * d + (0.0 if last else 1.2)))
	speed = move_toward(speed, cap * (1.0 - smoothstep(0.45, 1.7, turn)), 7.5 * step)
	var travel := minf(d, speed * step)
	if moving:
		a.position = a.position.move_toward(points[_corner], travel)
	a.run_at(travel / maxf(0.00001, step))
	if travel > 0.0:
		a.speed *= rate
	if d - travel > 0.0001:
		return false
	a.position = points[_corner]
	if not last:
		_corner += 1
		return false
	if turn > 0.001:
		return false
	a.run_at(0.0)
	return true
