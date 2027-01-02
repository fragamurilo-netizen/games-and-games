extends "res://scripts/ui/fight2d/tv_scene_3d.gd"
## A placa do round na TV (4.63): ela anda com o passo gravado de quem desfila, por fora da grade no MMA e por dentro das
## cordas no boxe, com a placa acima da cabeça, as mãos nas bordas da metade de baixo e os braços quase esticados. No plano de
## perto ela gira a placa para um lado e para o outro. De vez em quando leva a placa numa mão só e acena com a outra. A câmera acompanha do chão da arena, com o córner trabalhando lá atrás.

const CLIP := "passarela"
## A gravação é de desfile, a quase 2 m/s. Com a placa no alto ela anda sem pressa.
const PACE := 0.72
## Quando troca do plano aberto para o de perto e quando ela começa a girar a placa para a arquibancada.
const CLOSER := 2.75
const WAVE := 3.2
## Onde cada mão segura a placa (`ceremony_props_3d.gd`), a partir do meio dela: na borda inclinada, perto do canto de lado,
## com os dedos na frente e o polegar atrás.
const GRIP := Vector3(1.0, 0.54, -0.068)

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
	# O passo é o da gravação. O tronco abre para a arquibancada e, no plano de perto, abre mais: ela mostra a placa para
	# um lado e para o outro com o corpo, e não só com os braços.
	var wave := smoothstep(WAVE, WAVE + 0.9, t)
	var show := 0.36 + wave * (0.10 + 0.12 * sin((t - WAVE) * 1.25))
	var c := P.chest_of(look.p)
	var open := _ahead.slerp(_out, show)
	_twist(look.p, signf(c.x.cross(open).y) * minf(c.x.slide(Vector3.UP).angle_to(open), 0.78))
	c = P.chest_of(look.p)
	# A placa vai no alto, de frente para o peito dela, um pouco mais virada para o público, e balança com os ombros.
	var face := (c.x * FLAT).normalized().slerp(_out, 0.30).normalized()
	var right := Vector3.UP.cross(face).normalized()
	var tilt := (c.y.dot(right)) * 0.55 + 0.045 * sin(t * 3.9 * PACE)
	var up := (Vector3.UP + right * tilt - face * 0.04).normalized()
	right = up.cross(face).normalized()
	var mid := look.p[P.NECK] + Vector3.UP * (3.45 + 0.05 * sin(t * 7.8 * PACE)) * u + face * 0.30 * u
	# As duas mãos na borda de baixo, na mesma altura: dedos esticados atrás, polegar na frente.
	var body: Human3D = fig.body
	var wrists: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var free := _free(right, c, number if since >= 0.0 else st._girl_n)
	for s in 2:
		var edge := 1.0 if c.z.dot(right) * (1.0 if s == 0 else -1.0) > 0.0 else -1.0
		body.waves[s] = s == free
		body.clasp[s] = _palm(up, right, face, edge)
		wrists[s] = mid + (right * edge * GRIP.x - up * GRIP.y + face * GRIP.z) * u - (body.clasp[s] as Basis) * Human3D.PINCH_AT * u
	# Baixa a placa até os dois braços alcançarem sem esticar de todo: cotovelo travado não é de quem anda.
	var most := (r.upper_arm + r.forearm) * u * 0.965
	for n in 24:
		var short := 0.0
		for s in 2:
			if s == free:
				continue
			short = maxf(short, look.p[P.SH + s].distance_to(wrists[s]) - most)
		if short <= 0.0:
			break
		var by := Vector3.DOWN * maxf(short * 0.6, 0.01 * u)
		mid += by
		wrists[0] += by
		wrists[1] += by
	for s in 2:
		var z := 1.0 if s == 0 else -1.0
		if s == free:
			# O aceno: cotovelo aberto na altura do ombro, a palma para o público e o antebraço indo e voltando.
			var away := c.z * z
			var sway := sin(t * 5.2) * 0.20
			var elbow := look.p[P.SH + s] + (away * 0.92 + Vector3.UP * 0.20 + face * 0.32).normalized() * r.upper_arm * u
			var along := (Vector3.UP + away * (0.26 + sway) + face * 0.18).normalized()
			wrists[s] = elbow + along * r.forearm * u * 0.97
			var hand := (along + away * sway * 0.5).normalized()
			var back := (-face).slide(hand).normalized()
			body.clasp[s] = Basis(back, hand, back.cross(hand))
			Actor.reach(look.p, r, s, wrists[s], elbow - (look.p[P.SH + s] + wrists[s]) * 0.5)
			continue
		Actor.reach(look.p, r, s, wrists[s], c.z * z * 0.9 + c.x * 0.45 - Vector3.UP * 0.1)
	look.palms = Vector2(0.3, 0.3)
	var glance := (_out * 1.1 + _ahead * lerpf(0.95, 0.30, smoothstep(CLOSER - 0.3, CLOSER + 0.5, t)) + Vector3.UP * 0.05).normalized()
	watch(look, look.p[P.HEAD] + glance * 20.0, 0.9)
	# Sorriso de foto: canto da boca erguido com os dentes de cima à mostra.
	look.mood = PackedFloat32Array([0.0, 0.03 + 0.10 * wave, 0.84, 0.0, 0.0, 0.56 + 0.10 * wave])
	wear(fig, look)
	_head = look.p[P.HEAD]
	_sign(fig, mid, Basis(right, up, face), u)
	# A placa fica onde as mãos ficaram: se o passe de contato mexer nela, a placa vai junto.
	v._tv.contact.late(func() -> void: _settle_sign(fig, Basis(right, up, face), u))
	if st._girl_cam or since >= 0.0:
		v._subjects = [fig]


func _sign(fig: Dictionary, mid: Vector3, turn_to: Basis, u: float) -> void:
	v._round_sign(fig, number if since >= 0.0 else 0)
	v._board.transform = Transform3D(turn_to.scaled(Vector3.ONE * u), mid)


## A mão que acena (0 ou 1), ou -1 com as duas na placa. Muda de um round para o outro, sempre igual na mesma noite.
func _free(right: Vector3, c: Basis, n: int) -> int:
	if oneh >= 0:
		return oneh - 1
	if n % 3 != 0:
		return -1
	return 0 if c.z.dot(right) > 0.0 else 1


## Para as ferramentas: 0 com as duas mãos, 1 ou 2 com uma livre. -1 deixa o round decidir.
var oneh := -1


## A mão pela frente da placa, a palma contra ela, os dedos para cima e para dentro.
static func _palm(up: Vector3, right: Vector3, face: Vector3, edge: float) -> Basis:
	var y := (up - right * edge * 0.80).normalized()
	return Basis(face, y, face.cross(y)).orthonormalized()


func _settle_sign(fig: Dictionary, turn_to: Basis, u: float) -> void:
	var body: Human3D = fig.body
	var spots: Array[Vector3] = []
	var held: Array[int] = []
	for s in 2:
		if body.clasp[s] == null:
			return
		if not body.waves[s]:
			held.append(s)
			spots.append((body._world[Human3D.B_HAND + s] as Transform3D).origin + (body.clasp[s] as Basis) * Human3D.PINCH_AT * u)
	if held.size() == 1:
		var edge := signf((spots[0] - v._board.global_position).dot(turn_to.x))
		v._board.transform = Transform3D(turn_to.scaled(Vector3.ONE * u), spots[0] - turn_to * Vector3(GRIP.x * edge, -GRIP.y, GRIP.z) * u)
		return
	# As bordas passam pelas duas mãos, sempre.
	var x := (spots[1] - spots[0]).normalized()
	x *= signf(x.dot(turn_to.x))
	var z := x.cross(turn_to.y).normalized()
	var fixed := Basis(x, z.cross(x), z)
	v._board.transform = Transform3D(fixed.scaled(Vector3.ONE * u), (spots[0] + spots[1]) * 0.5 - fixed * Vector3(0.0, -GRIP.y, GRIP.z) * u)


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
