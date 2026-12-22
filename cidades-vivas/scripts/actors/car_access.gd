extends RefCounted
## Uma única sequência em coordenadas do carro. O mesmo relógio comanda porta,
## mãos, deslocamento do corpo e, em um roubo, a saída do motorista.

var car: Vehicle
var entering: bool
var taxi: bool
var occupied: bool
var locked: bool
var side: float
var seat: Dictionary
var outside: Vector3
var elapsed := 0.0
var opened := 0.0
var seated := 0.0
var _start_yaw: float
var _approach: float
var _sounded := false


func _init(v: Vehicle, feet: Vector3, yaw: float, getting_in: bool, hiring: bool, index: int) -> void:
	car = v
	entering = getting_in
	taxi = hiring
	occupied = entering and not taxi and v.mode == Vehicle.AI
	locked = entering and not taxi and not occupied and v.locked
	side = signf(v.to_local(feet).x)
	outside = feet
	seat = v.parts.seats[index]
	_start_yaw = yaw
	_approach = clampf(v.to_local(feet).distance_to(_handle()) / 2.5, 0.21, 0.52) if entering else 0.0
	v.set_meta("boarding", true)
	v.set_meta("boarding_side", side)
	v.speed = 0.0
	v.velocity = Vector3.ZERO
	v.set_brake(true)


func _handle() -> Vector3:
	return Vector3(side * (car.width * 0.5 + 0.44), car.to_local(outside).y, car.parts.front_door_rear + 0.09)


func clear() -> void:
	if not is_instance_valid(car):
		return
	car.set_front_door(side, 0.0)
	for key: String in ["boarding", "boarding_side", "driver_exit"]:
		if car.has_meta(key):
			car.remove_meta(key)
	car.set_brake(false)


func step(p: Player, dt: float) -> bool:
	elapsed += dt
	var handle := _handle()
	var seat_pos: Vector3 = seat.p
	var face := car.rotation.y - side * PI * 0.5
	var point: Vector3
	var yaw: float
	var reach: float
	var force := 0.0
	var done: bool
	if entering:
		var t := elapsed - _approach
		var walk := smoothstep(0.0, _approach, elapsed)
		var start := 0.42 if locked else 0.04
		var slide := start + (0.94 if occupied else 0.32)
		var move := smoothstep(slide, slide + 0.56, t)
		opened = smoothstep(start, start + 0.34, t) * (1.0 - smoothstep(slide + 0.52, slide + 0.87, t))
		seated = smoothstep(slide + 0.04, slide + 0.52, t)
		reach = smoothstep(-0.16, 0.06, t) * (1.0 - smoothstep(slide, slide + 0.24, t))
		reach += 0.78 * smoothstep(slide + 0.35, slide + 0.56, t) * (1.0 - smoothstep(slide + 0.56, slide + 0.9, t))
		if occupied and t >= start + 0.3:
			car.set_meta("driver_exit", smoothstep(start + 0.3, slide, t))
		if locked or occupied:
			var tug := t - (0.22 if occupied else 0.0)
			force = smoothstep(0.04, 0.21, tug) * (1.0 - smoothstep(0.21, 0.43, tug))
			if not _sounded and tug >= 0.21:
				_sounded = true
				Pad.rumble(0.35, 0.55, 0.14)
		# Recuar junto à coluna deixa livre o arco da porta e a passagem do condutor.
		var back := handle
		back.z = seat_pos.z - (0.65 if occupied else 0.4)
		back.x += side * 0.12
		var stance := handle.lerp(back, smoothstep(start, start + 0.26, t))
		point = outside.lerp(car.to_global(stance), walk)
		yaw = lerp_angle(_start_yaw, face, walk)
		point = point.lerp(car.parts.root.to_global(seat_pos), move)
		yaw = lerp_angle(yaw, car.rotation.y, smoothstep(slide - 0.03, slide + 0.49, t))
		done = t >= slide + 0.9
	else:
		var t := elapsed
		opened = smoothstep(0.08, 0.41, t) * (1.0 - smoothstep(0.94, 1.28, t))
		seated = 1.0 - smoothstep(0.38, 0.86, t)
		reach = smoothstep(0.0, 0.14, t) * (1.0 - smoothstep(0.32, 0.58, t))
		reach += smoothstep(0.65, 0.94, t) * (1.0 - smoothstep(1.0, 1.34, t))
		handle.z = seat_pos.z - 0.39
		point = car.parts.root.to_global(seat_pos).lerp(car.to_global(handle), smoothstep(0.32, 0.91, t))
		point = point.lerp(outside, smoothstep(0.95, 1.36, t))
		yaw = lerp_angle(car.rotation.y, face, smoothstep(0.38, 0.93, t))
		done = t >= 1.36
	car.set_front_door(side, opened)
	p.global_position = point
	p.rotation.y = yaw
	var seated_basis := car.parts.root.global_basis * Basis(Vector3.UP, float(seat.get("yaw", 0.0)))
	var basis := Basis(Vector3.UP, yaw).slerp(seated_basis.orthonormalized(), seated)
	p.body.global_transform = Transform3D(basis, point)
	p.anim.car_transition(seat, side, seated, reach, force)
	return done
