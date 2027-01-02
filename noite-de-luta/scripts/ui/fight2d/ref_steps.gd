class_name RefSteps
extends RefCounted
## Os passos do árbitro na vista 3D (4.46). O palco só conhece o eixo da luta: a profundidade e o giro são da
## câmera, e sem isto ele deslizava parado até os dois atletas e de volta para o fundo.
##
## Cada pé fica preso na lona até o corpo se afastar dele; aí dá um passo e pousa adiante, em qualquer direção:
## de frente, de costas, de lado ou girando no lugar. É só desenho: não mexe no sorteio nem no andamento.

## Meia largura da base e folga do pé até pedir um passo, em comprimentos de cabeça do boneco.
const STANCE := 0.46
const SLACK := 0.30
## Salto do corpo num quadro que é corte de câmera, não passo.
const CUT := 1.5
## Menor distância entre os dois pés, de lado, no eixo do corpo: abaixo dela uma perna passaria na frente da outra.
const APART := 0.52
## Andando de lado depressa ninguém arrasta os pés: a bacia vira para o caminho até este ângulo e o rosto fica na luta.
const COURSE := 1.22
## O pé de quem corre não passa disto no ar (11 m/s), e o corpo arranca e freia como gente (15 m/s²), em U do palco.
const SWING := 45.0
const START := 60.0

## Por pé (0 esquerdo, 1 direito): onde está, de onde saiu, para que lado aponta e o andamento do passo (1 = no chão).
var spot: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var yaw := [0.0, 0.0]
var lift := [0.0, 0.0]
var pitch := [0.0, 0.0]
var speed := 0.0
var _from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _yaw_from := [0.0, 0.0]
var _t := [1.0, 1.0]
var _last := 0
var _body := Vector3.ZERO
var _face := 0.0
var _vel := Vector3.ZERO
var _set := false
var _haste := 0.0
var _asked := false
## Rumo dos olhos. O pescoço termina a volta antes da linha dos ombros.
var sight := Vector3.ZERO
## Quanto o caminho vira os pés em relação ao peito, em radianos.
var course := 0.0
## Para onde a bacia aponta: o meio dos dois pés. É no eixo dela que uma perna cruzaria a outra.
var pelvis := 0.0


## Em uma inversão de direção a interpolação linear de vetores opostos
## pode travar. Gira pelo arco menor, com limite de velocidade angular.
static func follow(from: Vector3, to: Vector3, dt: float, rate: float, limit: float) -> Vector3:
	if from == Vector3.ZERO:
		return to
	var arc := atan2(from.cross(to).y, from.dot(to))
	return from.rotated(Vector3.UP, clampf(arc * (1.0 - exp(-dt * rate)), -limit * dt, limit * dt)).normalized()


## O eixo lateral e a profundidade compartilham a mesma passada.
## A última posição já acompanhou a rotação da lona.
func arrive(to: Vector3, pace: float, dt: float) -> Vector3:
	if not _set:
		return to
	if not _asked:
		_haste = _vel.length()
	_asked = true
	var want := minf(pace, sqrt(2.0 * START * _body.distance_to(to)))
	_haste = move_toward(_haste, want, (START if want > _haste else START * 2.0) * dt)
	return _body.move_toward(to, _haste * dt)


func reset() -> void:
	_set = false


static func _home(body: Vector3, face: float, side: int, u: float) -> Vector3:
	var flank := 1.0 if side == 1 else -1.0
	return body + Basis(Vector3.UP, face) * Vector3(0.10 * flank * u, 0, flank * STANCE * u)


## Quanto o pé direito está à direita do esquerdo, no eixo do corpo. Negativo: pernas cruzadas.
func split(face: float, u: float) -> float:
	return (spot[1] - spot[0]).dot(Basis(Vector3.UP, face) * Vector3.BACK) / u


## O lugar de pousar `to`, afastado do pé que está no chão: de lado o passo junta os pés e abre de novo, não cruza.
func _clear(to: Vector3, side: int, face: float, u: float) -> Vector3:
	var axis := Basis(Vector3.UP, face) * Vector3.BACK * (1.0 if side == 1 else -1.0)
	var room := (to - spot[1 - side]).dot(axis)
	return to + axis * maxf(0.0, APART * u - room)


## Anda até `body` (no chão), virado para `face` (radianos em volta do eixo vertical, 0 = +x).
func walk(body: Vector3, face: float, u: float, dt: float) -> void:
	if not _set or body.distance_to(_body) > CUT * u:
		for n in 2:
			spot[n] = _home(body, face, n, u)
			yaw[n] = face
			lift[n] = 0.0
			pitch[n] = 0.0
			_t[n] = 1.0
		_body = body
		_face = face
		pelvis = face
		course = 0.0
		_vel = Vector3.ZERO
		speed = 0.0
		_set = true
		return
	if dt <= 0.0:
		return
	_asked = false
	_vel = _vel.lerp((body - _body) / dt, 1.0 - exp(-32.0 * dt))
	_body = body
	speed = _vel.length() / u
	var bend := 0.0
	if speed > 0.8:
		bend = angle_difference(face, atan2(-_vel.z, _vel.x))
		if absf(bend) > PI * 0.62:
			# Recuando: os pés seguem de costas, quase na linha do caminho.
			bend = angle_difference(PI * signf(bend), bend)
		bend = clampf(bend, -COURSE, COURSE) * smoothstep(1.2, 3.4, speed)
	course += (bend - course) * (1.0 - exp(-9.0 * dt))
	face += course
	_face = face
	var span := clampf(0.44 - 0.034 * speed, 0.18, 0.44)
	var busy := -1
	for n in 2:
		if float(_t[n]) < 1.0:
			busy = n
	if busy < 0:
		# Sai o pé mais longe de onde deveria estar; empatados, o que não deu o último passo.
		var worst := 0.0
		for n in 2:
			var want := _home(body, face, n, u) + _vel * span * 0.5
			var gap := spot[n].distance_to(want) / u
			# Quem abre o passo de lado é o pé do lado para onde ele vai: o outro teria de cruzar.
			gap -= want.distance_to(_clear(want, n, lerp_angle(face, float(yaw[1 - n]), 0.5), u)) / u * 1.5
			gap += absf(angle_difference(float(yaw[n]), face)) * 0.8 + (0.12 if n != _last else 0.0)
			if gap > worst:
				worst = gap
				busy = n
		# Girou ou andou de lado e um pé ficou na frente do outro: descruza já, com o que está do lado errado do corpo.
		var tight := split(pelvis, u) < APART * 0.6
		if tight:
			var side := Basis(Vector3.UP, pelvis) * Vector3.BACK
			busy = 1 if (spot[1] - body).dot(side) < -(spot[0] - body).dot(side) else 0
		elif worst < SLACK + 0.12:
			return
		_t[busy] = 0.0
		_from[busy] = spot[busy]
		_yaw_from[busy] = yaw[busy]
		_last = busy
	# O pé que ficou para trás chama: quanto mais longe ele está, mais depressa este pousa.
	var late := maxf(0.0, spot[1 - busy].distance_to(body) / u - 1.0)
	var t := minf(1.0, float(_t[busy]) + minf(dt / span * (1.0 + 1.6 * late), SWING * dt / maxf(0.01, 1.5 * _from[busy].distance_to(body + _vel * span * 0.5))))
	_t[busy] = t
	# Pousa meio passo à frente do quadril: o corpo passa por cima dele enquanto o outro voa.
	var to := _clear(_home(body, face, busy, u) + _vel * span * (1.0 - t + 0.5), busy, lerp_angle(face, float(yaw[1 - busy]), 0.5), u)
	# Nem o passo mais largo pousa fora do alcance da perna quando o corpo chegar lá.
	var under := body + _vel * span * (1.0 - t)
	to = under + (to - under).limit_length(1.25 * u)
	var go := smoothstep(0.0, 1.0, t)
	spot[busy] = _from[busy].lerp(to, go)
	yaw[busy] = lerp_angle(float(_yaw_from[busy]), face, go)
	pelvis = lerp_angle(float(yaw[0]), float(yaw[1]), 0.5)
	var size := clampf(_from[busy].distance_to(to) / u, 0.25, 1.4)
	lift[busy] = sin(PI * t) * u * (0.12 + 0.16 * size)
	pitch[busy] = (-0.55 * sin(PI * smoothstep(0.0, 0.5, t)) + 0.28 * sin(PI * smoothstep(0.5, 1.0, t))) * minf(1.0, size)


## Quanto o pé `side` está à frente do outro, na direção em que o corpo olha: serve para o balanço dos braços.
func ahead(side: int, face: float, u: float) -> float:
	return (spot[side] - spot[1 - side]).dot(Basis(Vector3.UP, face) * Vector3.RIGHT) / u


## Tornozelo e ponta do pé `side` no mundo.
func foot(side: int, u: float) -> Array:
	var at := spot[side] + Vector3(0, 0.12 * u + float(lift[side]), 0)
	var flank := 1.0 if side == 1 else -1.0
	var tip := Basis(Vector3.UP, float(yaw[side])) * Vector3(0.94, -0.18 + float(pitch[side]), flank * 0.20)
	var toe := at + tip.normalized() * 0.55 * u
	toe.y = maxf(toe.y, 0.02 * u)
	return [at, toe]
