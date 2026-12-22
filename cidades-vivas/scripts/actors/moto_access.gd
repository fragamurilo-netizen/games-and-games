class_name MotoAccess
extends CarAccess
## Montar e descer da moto. Segura as manoplas, passa a perna por cima da rabeta, senta e recolhe o
## descanso. Trancada, antes mexe na ignição com uma ferramenta. Com piloto, empurra a pessoa para o
## outro lado (ou, de arma na mão, espera ela descer) e só então monta.

const STAND := 0.44              ## metros do meio da moto até onde a pessoa fica em pé
const SWING := 0.95


func _init(v: Vehicle, feet: Vector3, yaw: float, getting_in: bool, armed := false) -> void:
	super()
	car = v
	entering = getting_in
	occupied = entering and v.mode == Vehicle.AI
	locked = entering and not occupied and v.locked
	side = 1.0 if v.to_local(feet).x >= 0.0 else -1.0
	outside = feet
	seat = v.parts.seats[0]
	_start_yaw = yaw
	_approach = clampf(v.to_local(feet).distance_to(_spot()) / 2.5, 0.2, 0.55) if entering else 0.0
	if occupied:
		method = RENDER if armed else PUXAR
	elif locked:
		method = GAZUA
	_prep = [0.1, 1.5, 1.5, 0.95, 1.75][method]
	_slide = _prep
	_shut = _slide + SWING
	_start_len = KEY if entering and not occupied else 0.12
	v.set_meta("boarding", true)
	v.set_meta("boarding_side", side)
	if occupied:
		v.set_meta("driver_mood", "rendido" if method == RENDER else "arrancado")
	v.speed = 0.0
	v.velocity = Vector3.ZERO
	v.set_brake(true)


func _spot() -> Vector3:
	return Vector3(side * STAND, car.to_local(outside).y, (seat.p as Vector3).z + 0.02)


func _grip(s: int) -> Vector3:
	var m: Dictionary = seat["moto"]
	var pivot: Vector3 = m["head"]
	var at := Vector3(s * (m["grip"] as Vector3).x, (m["grip"] as Vector3).y, (m["grip"] as Vector3).z)
	return _cabin(pivot + Basis(m["axis"], car.front_angle()) * (at - pivot))


func step(p: Player, dt: float) -> bool:
	elapsed += dt
	_hands.clear()
	var ahead := car.global_basis.z
	var left := car.global_basis.x
	var near := int(side)
	var spot := _spot()
	var lean := 0.0
	var point: Vector3
	var yaw: float
	var done: bool
	if entering:
		var t := elapsed - _approach
		var walk := smoothstep(0.0, _approach, elapsed)
		seated = smoothstep(_slide, _slide + SWING, t)
		if occupied:
			spot.x += side * 0.20 * (1.0 - smoothstep(_prep - 0.3, _prep, t))
		point = outside.lerp(car.to_global(spot), walk)
		yaw = lerp_angle(_start_yaw, car.rotation.y, walk)
		match method:
			PUXAR:
				var progress := smoothstep(0.24, _prep - 0.1, t)
				car.set_meta("driver_exit", progress)
				# de frente para o piloto, as duas mãos no ombro
				yaw = lerp_angle(yaw, car.rotation.y - side * PI * 0.5, _pulse(t, -0.2, 0.1, 0.5, _prep))
				var on := _pulse(t, 0.0, 0.2, 0.52, 0.74)
				var body := _cabin(Vector3(side * 0.16, float(seat["h"]) + 0.46, 0.05)) - left * side * 0.34 * smoothstep(0.2, 0.55, t)
				_hold(near, body + ahead * 0.1, -left * side, Vector3.UP, on)
				_hold(-near, body - ahead * 0.12, -left * side, Vector3.UP, on)
				lean = 14.0 * on
				if _once("empurrou", t, 0.26):
					Pad.rumble(0.4, 0.6, 0.18)
				if progress >= 1.0 and _once("fora", t, 0.0):
					p.game.crew.throw_out(car, p.global_position, true)
			RENDER:
				var progress := smoothstep(0.5, _prep - 0.1, t)
				car.set_meta("driver_exit", progress)
				yaw = lerp_angle(yaw, car.rotation.y - side * PI * 0.5, _pulse(t, -0.2, 0.1, _prep - 0.35, _prep))
				var shoulder := p.body.global_transform * Vector3(-0.17, 1.38, 0.05)
				var dir := (_cabin(Vector3(-side * 0.8 * progress, 1.45, 0.05)) - shoulder).normalized()
				_hold(-1, shoulder + dir * 0.52, dir, Vector3.UP, _pulse(t, -0.1, 0.2, _prep - 0.3, _prep - 0.05))
				if progress >= 1.0 and _once("fora", t, 0.0):
					p.game.crew.throw_out(car, p.global_position, false)
			GAZUA:
				var on := _pulse(t, -0.05, 0.2, _prep - 0.25, _prep - 0.05)
				var m: Dictionary = seat["moto"]
				var lock := _cabin(Vector3(0, (m["grip"] as Vector3).y - 0.07, (m["grip"] as Vector3).z + 0.06))
				_hold(-near, lock, ahead - Vector3.UP * 0.5, left * sin(t * 15.0) * 0.6 + Vector3.UP, on)
				lean = 17.0 * on
				for i in 3:
					if _once("gazua%d" % i, t, 0.25 + 0.38 * i):
						CarSounds.play(car, "fechadura", -12.0)
		var held := smoothstep(_slide - 0.24, _slide + 0.02, t)
		_hold(near, _grip(near), ahead - Vector3.UP * 0.25, left * -near, held, Vector3(0, -0.7, 0) + left * near * 0.75)
		_hold(-near, _grip(-near), ahead - Vector3.UP * 0.25, left * near, smoothstep(_slide - 0.1, _slide + 0.3, t), Vector3(0, -0.7, 0) - left * near * 0.75)
		if _start_len >= KEY:
			var key := _cabin(Vector3(0, (seat["moto"]["grip"] as Vector3).y - 0.05, (seat["moto"]["grip"] as Vector3).z + 0.05))
			var turn := _pulse(t, _shut - 0.06, _shut + 0.14, _shut + 0.3, _shut + KEY)
			if turn > 0.0:
				_hands.erase(-1)
				_hold(-1, _grip(-1).lerp(key, turn), ahead - Vector3.UP * 0.4, left, 1.0, Vector3.DOWN - left)
			if _once("partida", t, _shut + 0.16):
				CarSounds.play(car, "eletrico" if car.power.kind == "eletrico" else "arranque_moto", -7.0)
		done = t >= _shut + _start_len
	else:
		var t := elapsed
		seated = 1.0 - smoothstep(0.08, 0.92, t)
		point = car.to_global(spot).lerp(outside, smoothstep(0.86, 1.2, t))
		yaw = car.rotation.y
		var held := 1.0 - smoothstep(0.72, 1.02, t)
		_hold(near, _grip(near), ahead - Vector3.UP * 0.25, left * -near, held, Vector3(0, -0.7, 0) + left * near * 0.75)
		_hold(-near, _grip(-near), ahead - Vector3.UP * 0.25, left * near, 1.0 - smoothstep(0.42, 0.7, t), Vector3(0, -0.7, 0) - left * near * 0.75)
		done = t >= 1.2
	if not occupied and car.parts.stand:
		car.lean_on_stand(1.0 - smoothstep(0.80, 1.0, seated))
	opened = 0.0
	# o quadril atravessa junto com a perna, não antes
	var over := smoothstep(0.30, 0.92, seated)
	var rest := car.parts.root.global_transform * Transform3D(Basis.IDENTITY, seat.p)
	var stand := Transform3D(Basis(Vector3.UP, yaw), point)
	p.global_position = point.lerp(rest.origin, over)
	p.rotation.y = yaw
	p.body.global_transform = Transform3D(stand.basis.slerp(rest.basis.orthonormalized(), over), p.global_position)
	p.anim.mount_moto(seat, side, seated, lean, _in_body(p.body.global_transform), side * STAND * (1.0 - over))
	return done
