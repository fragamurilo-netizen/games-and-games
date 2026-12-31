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


func reset() -> void:
	_set = false


static func _home(body: Vector3, face: float, side: int, u: float) -> Vector3:
	var flank := 1.0 if side == 1 else -1.0
	return body + Basis(Vector3.UP, face) * Vector3(0.10 * flank * u, 0, flank * STANCE * u)


## Anda até `body` (no chão), virado para `face` (radianos em volta do eixo vertical, 0 = +x).
func walk(body: Vector3, face: float, u: float, dt: float) -> void:
	_face = face
	if not _set or body.distance_to(_body) > CUT * u:
		for n in 2:
			spot[n] = _home(body, face, n, u)
			yaw[n] = face
			lift[n] = 0.0
			pitch[n] = 0.0
			_t[n] = 1.0
		_body = body
		_vel = Vector3.ZERO
		speed = 0.0
		_set = true
		return
	if dt <= 0.0:
		return
	_vel = _vel.lerp((body - _body) / dt, 1.0 - exp(-32.0 * dt))
	_body = body
	speed = _vel.length() / u
	var span := clampf(0.44 - 0.034 * speed, 0.18, 0.44)
	var busy := -1
	for n in 2:
		if float(_t[n]) < 1.0:
			busy = n
	if busy < 0:
		# Sai o pé mais longe de onde deveria estar; empatados, o que não deu o último passo.
		var worst := 0.0
		for n in 2:
			var gap := spot[n].distance_to(_home(body, face, n, u) + _vel * span * 0.5) / u
			gap += absf(angle_difference(float(yaw[n]), face)) * 0.8 + (0.12 if n != _last else 0.0)
			if gap > worst:
				worst = gap
				busy = n
		if worst < SLACK + 0.12:
			return
		_t[busy] = 0.0
		_from[busy] = spot[busy]
		_yaw_from[busy] = yaw[busy]
		_last = busy
	var t := minf(1.0, float(_t[busy]) + dt / span)
	_t[busy] = t
	# Pousa meio passo à frente do quadril: o corpo passa por cima dele enquanto o outro voa.
	var to := _home(body, face, busy, u) + _vel * span * (1.0 - t + 0.5)
	var go := smoothstep(0.0, 1.0, t)
	spot[busy] = _from[busy].lerp(to, go)
	yaw[busy] = lerp_angle(float(_yaw_from[busy]), face, go)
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
