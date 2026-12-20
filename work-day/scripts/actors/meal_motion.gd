extends RefCounted
## Talher e copo têm um ponto de contato. A posição do punho sai desse
## ponto e da orientação da mão. O cotovelo é resolvido pelo IK do corpo.
const B = preload("res://scripts/actors/body/bones.gd")
const FORK_LENGTH := 0.119
var table_height := 0.76
var table_distance := 0.43
var progress := 0.0
var dish := ""
var plate := Vector3.ZERO
var mouth := Vector3.ZERO
var tip := Vector3.ZERO
var fork := Basis.IDENTITY
var palm := Vector3.ZERO
var wrist := Vector3.ZERO
var support := Vector3.ZERO
var portion := 1.0
var jaw := 0.0
var chew := 0.0
var grip := 0.0
var bite := 0.0
var lift := 0.0
var sip := 0.0
var cup := Transform3D.IDENTITY


static func _pulse(t: float, start: float, up: float, hold: float, finish: float) -> float:
	return smoothstep(start, up, t) * (1.0 - smoothstep(hold, finish, t))


## O centro dos lábios acompanha as proporções e o giro atual da cabeça,
## incluindo o olhar social e o peso do tronco. Não depende do quadro anterior.
func _lips(a: HumanAnimator, r: Array, root: Vector3) -> Vector3:
	var here := a._rest_root + root
	var rot: Quaternion = r[B.RAIZ]
	for bone: int in [B.COLUNA, B.PEITO, B.PESCOCO, B.CABECA]:
		here += rot * a.sk.get_bone_rest(bone).origin
		rot *= r[bone]
	var anchor: Vector3 = a.j.get("mouth_anchor", Vector3(0, -0.022, 0.055) * a.H)
	return here + rot * anchor


func eat(a: HumanAnimator, r: Array, root: Vector3) -> void:
	var cycle := a.pose_t / lerpf(4.1, 5.1, a._var)
	var phase := fposmod(cycle, 1.0)
	var side := sin(floorf(cycle) * 2.31 + a._var * TAU)
	var pick := _pulse(phase, 0.04, 0.16, 0.215, 0.33)
	var done := smoothstep(0.957, 0.995, progress)
	lift = _pulse(phase, 0.23, 0.495, 0.544, 0.83) * (1.0 - done)
	var open := _pulse(phase, 0.407, 0.482, 0.525, 0.573) * (1.0 - done)
	var chew_cycle := sin((phase - 0.55) * TAU * 7.4)
	chew = _pulse(phase, 0.552, 0.61, 0.89, 0.997) * (1.0 - done)
	jaw = open * 13.0 + chew * (2.4 + 2.2 * chew_cycle)
	bite = _pulse(phase, 0.173, 0.211, 0.501, 0.537) * (1.0 - done)
	grip = smoothstep(0.07, 0.21, a.pose_t) * 0.91
	var lean := 7.0 + pick * 5.5 + lift * 5.2 - chew * 2.8
	r[B.COLUNA] *= a.qx(lean * 0.63)
	r[B.PEITO] *= a.qx(lean * 0.37) * a.qy(-4.0 * pick + 1.9 * lift)
	r[B.CABECA] *= a.qx(8.0 - 11.0 * lift - 6.2 * chew + 1.2 * chew_cycle * chew) * a.qy(-4.5 * pick)
	a._eye_lead = Vector2(-4 * pick, -12.0 + 9 * chew + lift * 6.0)
	mouth = _lips(a, r, root)
	plate = Vector3(0.0, table_height + 0.001, table_distance)
	portion = clampf(1.0 - progress, 0.0, 1.0)
	var spread := sqrt(portion)
	var destination := plate + Vector3(-0.018 + 0.032 * side, 0.018 + 0.017 * spread, -0.025) * Vector3(spread, 1, spread)
	var rest := plate + Vector3(-0.077, 0.11 - done * 0.043, -0.038)
	var low := rest.lerp(destination, pick)
	# Na subida descreve um arco e só então entra entre os lábios.
	var bow := 4.0 * lift * (1.0 - lift)
	tip = low.lerp(mouth + Vector3(0, -0.006, 0.006), lift) + Vector3(-0.017, 0.051, 0.052) * bow
	var direction := Vector3(0.66, -0.46 - 0.21 * pick, 0.34).lerp(Vector3(0.72, 0.235, -0.71), lift).normalized()
	fork = Basis.looking_at(direction, Vector3.UP, true)
	palm = tip - direction * FORK_LENGTH
	var hand := a.qy(30.0 + 62.0 * lift) * a.qx(-64.0 - 44.0 * lift) * a.qz(-8.0)
	wrist = palm - hand * grip_offset(a.H)
	a._reach_handle(r, root, -1, wrist, 1.0, hand, lift)
	# A mão livre descansa junto ao guardanapo, com pequenos ajustes antes da garfada.
	support = plate + Vector3(0.193 - 0.006 * pick, 0.045, -0.088 + 0.009 * pick)
	var left := a.qy(-14) * a.qz(76) * a.qx(-87)
	a._reach_handle(r, root, 1, support - left * Vector3(0, -0.049 * a.H, 0), 1.0, left)


static func grip_offset(height: float) -> Vector3:
	return Vector3(0.023, -0.052 * height, 0.014)


func drink(a: HumanAnimator, r: Array, root: Vector3, mug: bool) -> void:
	var clock := a.pose_t - (1.85 if a.pose == "brew" else 0.0)
	var phase := fposmod(maxf(0.0, clock), 3.9 + 0.7 * a._var)
	sip = _pulse(phase, 0.26, 1.05, 1.68, 2.47)
	var tilt := _pulse(phase, 0.91, 1.38, 1.59, 1.92)
	r[B.CABECA] *= a.qx(-7.0 * tilt)
	mouth = _lips(a, r, root)
	var rim := Vector3(0, 0.044, -0.035) if mug else Vector3(0, 0.045, -0.032)
	var axis := Basis(Vector3.RIGHT, -0.64 * tilt)
	var contact := mouth + Vector3(0, -0.003, 0.01) - axis * rim
	var center := Vector3(-0.115, a.H * 0.655, 0.282).lerp(contact, sip)
	center.z += 0.09 * 4 * sip * (1.0 - sip)
	cup = Transform3D(axis, center)
	var hand := a.qy(32 + 49 * sip) * a.qx(-82 - 35 * sip)
	palm = center - Vector3(0.049 if mug else 0.036, 0.0, 0.0)
	wrist = palm - hand * grip_offset(a.H)
	a._reach_handle(r, root, -1, wrist, smoothstep(-0.05, 0.32, clock), hand, sip)
