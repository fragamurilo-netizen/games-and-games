extends "res://scripts/ui/fight2d/tv_scene_3d.gd"
## A placa do round na TV (4.63): ela anda com o passo gravado de quem desfila, por fora da grade no MMA e por dentro das
## cordas no boxe, com as duas mãos na placa acima da cabeça. Depois uma das mãos solta e acena para a arquibancada. A
## câmera acompanha do chão da arena, com o córner trabalhando lá atrás.

const CLIP := "passarela"
## A gravação é de desfile, a quase 2 m/s. Com a placa no alto ela anda sem pressa.
const PACE := 0.72
## Quando troca do plano aberto para o de perto e quando a mão solta a placa.
const CLOSER := 2.75
const WAVE := 3.55

var _head := Vector3.ZERO
var _foot := Vector3.ZERO
var _ahead := Vector3.RIGHT
var _out := Vector3.BACK


func _sides() -> int:
	var st := v.brain
	return 4 if st.ring else (24 if st._circle else st.cage_sides)


## O caminho: uma volta paralela à grade. `s` é a distância andada a partir do meio do lado que fica de frente para a câmera.
func _path(s: float) -> Array[Vector3]:
	if v.brain.ring:
		# No ringue ela cruza de um canto neutro ao outro, um passo para o lado de quem filma.
		var go_to := Vector3(1, 0, -1).normalized()
		return [go_to * s + Vector3(1, 0, 1).normalized() * 2.0 * _lens_side(), go_to]
	var far := v._bowl.apothem + v._bowl.walkway * 0.46
	var half := PI / _sides()
	var edge := 2.0 * far * tan(half)
	var sum := Vector3.ZERO
	var go := Vector3.ZERO
	# A esquina é arredondada: o passo vira aos poucos, não num quadro.
	for i in 5:
		var d := s + (i - 2) * 0.9
		var k := roundf(d / edge)
		var a := k * half * 2.0
		var dir := Vector3(sin(a), 0, cos(a))
		var tangent := Vector3(cos(a), 0, -sin(a))
		sum += dir * far + tangent * (d - k * edge)
		go += tangent
	return [sum / 5.0, go.normalized()]


## No boxe a câmera fica num dos cantos dos atletas e mostra o outro: troca a cada intervalo.
func _lens_side() -> float:
	return 1.0 if v.brain._girl_n % 4 < 2 else -1.0


## Fora do intervalo (a placa do round 1) quem chama diz há quanto tempo ela está no quadro, quem é e o número.
var since := -1.0
var who: Rig2D
var number := 0


## Segundos desde que ela entrou no quadro.
func age() -> float:
	return since if since >= 0.0 else v.brain._bt - 0.8


func _girl() -> Rig2D:
	return who if since >= 0.0 else v.brain.girl


func cast() -> void:
	var st := v.brain
	if _girl() == null or since < 0.0 and not st._girl_live:
		return
	var fig: Dictionary = v._guest(_girl(), 2.1)
	var r: Rig2D = fig.rig
	var u := r.height_k
	var t := maxf(0.0, age())
	var speed := Tape.stride(CLIP) * Gait.legs(r, u) / maxf(0.1, Tape.length(CLIP))
	var side := -st._girl_side() if since < 0.0 else 1.0
	var run := (t - 3.1) * speed * PACE
	var here := _path(run * side)
	_ahead = here[1] * side
	_out = (here[0] * FLAT).normalized()
	if st.ring:
		_out = Vector3(1, 0, 1).normalized() * _lens_side()
	var at := here[0]
	_foot = at
	var f := Tape.read(CLIP, t * PACE + 0.2)
	if side < 0.0:
		f = Tape.mirror(f)
	var where := Actor.spot(at, Actor.yaw_of(_ahead))
	var look := Look.new(Actor.points(r, fig.body, f, where))
	# O peito abre um pouco para quem está na arquibancada; a bacia segue o passo.
	var open := _ahead.slerp(_out, 0.34)
	var c := P.chest_of(look.p)
	_twist(look.p, signf(c.x.cross(open).y) * minf(c.x.slide(Vector3.UP).angle_to(open), 0.52))
	c = P.chest_of(look.p)
	var wave := smoothstep(WAVE, WAVE + 0.55, t)
	# A placa vai no alto, de frente para o público, e balança com os ombros.
	var face := _ahead.slerp(_out, 0.80).normalized()
	var right := Vector3.UP.cross(face).normalized()
	var tilt := (c.y.dot(right)) * 0.55 + 0.05 * sin(t * 3.9 * PACE)
	var up := (Vector3.UP + right * tilt).normalized()
	right = up.cross(face).normalized()
	var mid := look.p[P.NECK] + Vector3.UP * (2.60 + 0.06 * sin(t * 7.8 * PACE)) * u + _ahead * 0.10 * u
	# A mão do lado de trás da placa fica; a da frente solta para acenar.
	var free := 0 if c.z.dot(_ahead) > 0.0 else 1
	for s in 2:
		var z := 1.0 if s == 0 else -1.0
		var edge := 1.0 if c.z.dot(right) * z > 0.0 else -1.0
		var hold := mid + right * edge * 0.99 * u - up * 0.56 * u - face * 0.05 * u
		var pole := c.z * z * 0.9 + Vector3.UP * 0.25 - c.x * 0.35
		if s == free:
			var swing := 0.34 * sin((t - WAVE) * 5.6)
			var salute := look.p[P.SH + s] + (c.z * z * (1.50 + swing * 0.8) + Vector3.UP * (1.52 - absf(swing) * 0.25) + _out * 0.50) * u
			Actor.reach(look.p, r, s, hold.lerp(salute, wave), pole.lerp(c.z * z - Vector3.UP * 0.8, wave))
		else:
			var under := mid - up * 1.02 * u - face * 0.02 * u + right * edge * 0.10 * u
			Actor.reach(look.p, r, s, hold.lerp(under, wave), pole)
	look.palms = Vector2(lerpf(0.22, 0.95, wave), 0.22) if free == 0 else Vector2(0.22, lerpf(0.22, 0.95, wave))
	var glance := (_out * 1.1 + _ahead * lerpf(0.95, 0.30, smoothstep(CLOSER - 0.3, CLOSER + 0.5, t)) + Vector3.UP * 0.05).normalized()
	watch(look, look.p[P.HEAD] + glance * 20.0, 0.9)
	look.mood = PackedFloat32Array([0.05, 0.16 + 0.10 * wave, 0.0, 0.0, 0.10, 0.62 + 0.25 * wave])
	wear(fig, look)
	_head = look.p[P.HEAD]
	_sign(fig, mid, Basis(right, up, face), u)
	if st._girl_cam or since >= 0.0:
		v._subjects = [fig]


func _sign(fig: Dictionary, mid: Vector3, turn_to: Basis, u: float) -> void:
	v._round_sign(fig, number if since >= 0.0 else 0)
	v._board.transform = Transform3D(turn_to.scaled(Vector3.ONE * u), mid)
	v._board._frame.scale.x = 1.0


## O tronco gira em volta da espinha; as pernas continuam no passo.
static func _twist(p: PackedVector3Array, angle: float) -> void:
	var axis := (p[P.NECK] - p[P.HIP]).normalized()
	for n: int in [P.HEAD, P.SH, P.SH + 1, P.EL, P.EL + 1, P.WR, P.WR + 1]:
		p[n] = p[P.NECK] + Basis(axis, angle) * (p[n] - p[P.NECK])


func lens(dt: float, cut: bool) -> void:
	var u: float = _girl().height_k
	var t := age()
	var near := t >= CLOSER
	var crossed := cut or near != (t - dt >= CLOSER)
	var top := _head + Vector3.UP * 3.0 * u
	var narrow := aspect() < 0.8
	if not near:
		v._cam.fov = 34.0
		var from := (_out * 1.0 + _ahead * 0.62 + Vector3.UP * 0.02).normalized()
		shoot(PackedVector3Array([top, _foot + Vector3.DOWN * 0.3, _head + _ahead * 2.4 * u, _head - _ahead * 1.6 * u]),
			_foot + Vector3.UP * 5.0 * u + _ahead * 0.5, from, 0.25, 6.0, dt, crossed, 9.0)
		return
	v._cam.fov = 27.0
	var push := clampf((t - CLOSER) / 3.6, 0.0, 1.0)
	var side := (_out * 1.0 + _ahead * lerpf(0.75, 0.15, push) - Vector3.UP * 0.02).normalized()
	var low := _head - Vector3.UP * lerpf(3.4, 2.7, push) * u
	shoot(PackedVector3Array([top, low, _head + _ahead * (1.9 if not narrow else 1.4) * u, _head - _ahead * 1.4 * u]),
		(top + low) * 0.5 + _ahead * 0.2, side, 0.15, 7.0, dt, crossed, 8.0)
