extends RefCounted


var lag := Vector2.ZERO
var velocity := Vector2.ZERO
var pelvis := 0.0
var pelvic_velocity := 0.0
var hem := 0.0
var hem_rate := 0.0
var fabric := Vector2.ZERO
var fabric_speed := Vector2.ZERO
var last_support := Vector2.ZERO
var previous := 0.0
var running := false


static func _pack(a: float, b: float, c: float, d: float) -> float:
	return roundf(clampf(a, 0, 1) * 63) + 64 * roundf(clampf(b, 0, 1) * 63) + 4096 * roundf(clampf(c, 0, 1) * 63) + 262144 * roundf(clampf(d, 0, 1) * 63)


static func sun_code(sun: Vector4) -> float:
	if sun.w <= 0.0 or sun.y <= 0.0:
		return 0.0
	var az := roundf((0.5 + atan2(sun.x, sun.z) / TAU) * 255.0)
	return az + roundf(clampf(sun.y, 0, 1) * 255) * 256 + roundf(clampf(sun.w, 0, 1) * 255) * 65536


func step(anim, st: Dictionary, looks: Dictionary, dt: float, snap: bool, wet_hair: float) -> Vector4:
	var skin: Dictionary = looks.get("pele_det", {})
	var marks := _pack(skin.get("celulite", 0.28), skin.get("estrias", 0.16), skin.get("sardas_corpo", 0.14), skin.get("foliculos", 0.35))
	var speed := maxf(anim.speed, anim.tread)
	var phase := TAU * float(anim._phase)
	var active := clampf(speed / 2.9, 0.0, 1.0)
	var mass := clampf(float(anim.j.get("wt", 0.4)), 0, 1)
	var elapsed := clampf(dt, 0, 0.16)
	var support := Vector2(anim._cur_root.x, anim._cur_root.z)
	var kick := (support - last_support) / maxf(0.012, elapsed)
	last_support = support
	var wet := clampf(float(st.get("wet", 0.0)), 0, 1)
	if snap or not running:
		velocity = Vector2.ZERO
		pelvis = 0.0
		pelvic_velocity = 0.0
		lag = Vector2.ZERO
		hem = 0.0
		hem_rate = 0.0
		previous = speed
		kick = Vector2.ZERO
		fabric = Vector2.ZERO
		fabric_speed = Vector2.ZERO
		running = true
	var brake := clampf((previous - speed) / maxf(elapsed, 0.01) * 0.12, -1, 1)
	previous = speed
	var drive := Vector2(cos(phase * 2.0) * active + brake * 0.46, sin(phase) * active - clampf(anim.yaw_rate * 0.23, -1, 1))
	var omega := lerpf(25, 16, mass)
	var hip_rate := omega * 1.23
	var transfer := 0.77 * drive.x + 0.23 * drive.y
	var body: Dictionary = looks.get("corpo", {})
	var softness := 1.38 * clampf(float(body.get("elasticidade", 0.66)), 0, 1)
	var chest := (0.88 + 0.26 * float(body.get("busto", 0))) if looks.get("sexo", "f") == "f" else 0.36
	var hip := 0.81 + 0.26 * float(body.get("gluteo", 0))
	var count := maxi(1, ceili(elapsed * 120))
	var h := elapsed / count
	var pull := Vector2(0.42 * drive.y - 0.19 * anim.yaw_rate, -0.77 * brake + active * 0.31 * sin(phase * 2.0 - 0.6))
	pull = (pull + kick.limit_length(0.83) * 1.28).limit_length(1.0) * (1.0 - wet * 0.38)
	var grip := smoothstep(0.17, 0.79, anim.dressing)
	for i in count:
		fabric_speed += ((pull - fabric) * 138.0 - fabric_speed * (12.1 + wet * 9.8)) * h
		fabric += fabric_speed * h
		hem_rate += ((grip - hem) * 1024.0 - hem_rate * 41.0) * h
		hem += hem_rate * h
		velocity += ((drive - lag) * omega * omega - velocity * (omega * 1.46)) * h
		lag += velocity * h
		pelvic_velocity += ((transfer - pelvis) * hip_rate * hip_rate - pelvic_velocity * (hip_rate * 1.26)) * h
		pelvis += pelvic_velocity * h
	var effort := maxf(anim._load, clampf(float(st.get("exertion", 0.0)), 0, 1))
	var breath := sin(anim._recovery_phase + anim._var * TAU) * (0.29 + 0.71 * effort)
	var motion := _pack(0.5 + 0.5 * breath, 0.5 + lag.x * 0.48 * chest * softness, 0.5 + lag.y * 0.43 * softness, 0.5 + pelvis * hip * 0.49 * softness)
	var water := 3.0 + clampf(float(st.get("burn", 0.0)), 0, 1) + 4.0 * roundf(clampf(wet_hair, 0, 1) * 63)
	water += 256.0 * roundf(clampf(anim._seal, 0, 1) * 15) + 4096.0 * roundf(clampf(anim._tongue, 0, 1) * 15)
	water += roundf(clampf(hem, 0, 1) * 15) * 65536.0
	return Vector4(water, marks, sun_code(st.get("sunlight", Vector4.ZERO)), motion)


func fabric_code() -> float:
	var x := roundi(clampf(fabric.x, -1, 1) * 15)
	var y := roundi(clampf(fabric.y, -1, 1) * 15)
	return 32.0 * float((x & 31) + 32 * (y & 31))
