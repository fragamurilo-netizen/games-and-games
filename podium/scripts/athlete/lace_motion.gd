extends RefCounted
## A aceleração de cada ponto de repouso inclui a rotação do pé no arranque.
## Quatro massas por pé: duas alças curtas e as duas ponteiras, mais livres.
## O cabedal, os ilhoses e o nó não recebem o deslocamento do shader.
const Footwear := preload("res://scripts/athlete/footwear.gd")

var _pos := PackedVector3Array()
var _speed := PackedVector3Array()
var _offset := PackedVector3Array()
var _drift := PackedVector3Array()
var _move := PackedVector3Array()
var _frames := 0


static func applies(spec: Dictionary) -> bool:
	return bool(spec.get("tenis", true)) and not int(spec.get("solado", 0)) in [Footwear.Style.ROAD, Footwear.Style.RIDING]


func _init() -> void:
	for data: PackedVector3Array in [_pos, _speed, _offset, _drift, _move]:
		data.resize(8)


func sleep(mat: ShaderMaterial) -> void:
	if _frames:
		_frames = 0
		_move.fill(Vector3.ZERO)
		mat.set_shader_parameter("lace_move", _move)


func tick(a: Athlete, dt: float, x: Transform3D, reset: bool) -> void:
	if reset:
		_frames = 0
	var u := a.height() / 1.75
	var inverse := x.basis.inverse()
	var wet := float(a.body.get("cloth_water", 0.0))
	var steps := ceili(120.0 * dt)
	for side in 2:
		var bone := AthleteBody.Bn.PE_E if side == 0 else AthleteBody.Bn.PE_D
		var foot := x * a.sk.get_bone_global_pose(bone)
		var frame := foot.basis.orthonormalized()
		for i in range(4 * side, 4 * side + 4):
			var end := i % 4 >= 2
			var sign_x := (-1 if i % 2 == 0 else 1) * (1 if side == 0 else -1)
			var rest := Vector3(0.027 * sign_x, -0.017, 0.041) if end else Vector3(0.031 * sign_x, -0.003, 0.003)
			var goal := foot * ((Vector3(0.0, 0.020, 0.052) + rest) * u)
			var velocity := (goal - _pos[i]) / dt
			if _frames == 0:
				_drift[i] = Vector3.ZERO
				_offset[i] = Vector3.ZERO
			elif _frames >= 2:
				var accel := (velocity - _speed[i]) / dt
				var force := Vector3.DOWN * 9.81 - accel.limit_length(82.0)
				# O ar relativo acompanha o giro da chuteira. O nó abriga
				# as alças e o cordão encharcado oferece menos área ao vento.
				var air := (Cloth.wind - velocity - _drift[i]).limit_length(22.0)
				force += air * air.length() * (0.044 if end else 0.014) * (1.0 - wet * 0.64)
				_step(i, end, frame, u, rest, force, wet, dt / steps, steps)
			_pos[i] = goal
			_speed[i] = velocity
			_move[i] = inverse * _offset[i]
	_frames = mini(2, _frames + 1)
	(a.body["shoe"] as ShaderMaterial).set_shader_parameter("lace_move", _move)


## Mola amortecida com integração implícita e curso limitado em metros.
## A língua do tênis forma um plano de apoio inclinado sob o cadarço.
func _step(i: int, end: bool, frame: Basis, u: float, rest: Vector3, force: Vector3, wet: float, h: float, steps: int) -> void:
	var k := 1510.0 if end else 3200.0
	var drag := (19.0 if end else 30.0) + wet * 15.0
	var p := _offset[i]
	var v := _drift[i]
	for j in steps:
		v = (v + (force - k * p) * h) / (1.0 + h * (drag + h * k))
		p += v * h
	var q := frame.transposed() * p / u
	q = (rest + q).limit_length(rest.length() * 1.22) - rest
	q = q.limit_length(0.019 if end else 0.010)
	q.z = maxf(q.z, -0.009)
	q.y = maxf(q.y, -0.003 - 0.34 * q.z)
	_offset[i] = frame * (q * u)
	var contact := p - _offset[i]
	if contact.length_squared() > 1e-10 and contact.dot(v) > 0.0:
		v = v.slide(contact.normalized())
	_drift[i] = v
