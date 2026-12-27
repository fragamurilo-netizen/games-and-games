class_name Inertia
extends RefCounted
## Troca de movimento com inércia: em vez de misturar duas poses, guarda a diferença (e a velocidade) entre o corpo
## como estava e o movimento novo, e deixa essa diferença morrer como uma mola amortecida. O corpo continua o embalo
## que tinha e assenta no movimento novo, sem parar nem dar tranco.

## Ossos que os movimentos mexem (o rosto fica de fora).
const BONES := [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 28, 29]
## Velocidade de giro (rad/s) acima da qual uma mudança de um quadro para o outro é tranco, não movimento.
const JOLT := 26.0
const JOLT_BONES := [0, 2, 6, 7, 10, 11, 13, 14, 16, 17]
const JOINTS := [1, 2, 3, 4, 6, 7, 10, 11, 13, 14, 16, 17]

var on := false
var _x: Array[Vector3] = []        # diferença de cada osso (eixo vezes ângulo)
var _v: Array[Vector3] = []
var _hx := Vector3.ZERO
var _hv := Vector3.ZERO
var _t := 0.0
var _y := 20.0
var _len := 0.2
# os dois últimos quadros mostrados, antes das camadas
var _q1: Array[Quaternion] = []
var _q2: Array[Quaternion] = []
var _h1 := Vector3.ZERO
var _h2 := Vector3.ZERO
var _dt1 := 0.0
var _n := 0
var _spin := 0.0                   # maior giro do quadro anterior (rad/s)


func _init() -> void:
	_x.resize(BONES.size())
	_v.resize(BONES.size())


static func _rv(q: Quaternion) -> Vector3:
	# giro curto como eixo vezes ângulo
	var s := -1.0 if q.w < 0.0 else 1.0
	var im := Vector3(q.x, q.y, q.z) * s
	var l := im.length()
	if l < 1e-5:
		return im * 2.0
	return im * (2.0 * atan2(l, q.w * s) / l)


## Esquece o que veio antes (corte seco, atleta levado para outro lugar).
func reset() -> void:
	on = false
	_n = 0
	_spin = 0.0


## O atleta mudou de lugar ou de frente de um quadro para o outro, mas o corpo que se vê é o mesmo: o que se lembra dele
## passa para o referencial novo. q e d levam do referencial velho ao novo (d em alturas de quadril).
func rebase(q: Quaternion, d: Vector3) -> void:
	if _n < 1:
		return
	_q1[0] = (q * _q1[0]).normalized()
	_h1 = q * _h1 + d
	if _n > 1:
		_q2[0] = (q * _q2[0]).normalized()
		_h2 = q * _h2 + d


## O movimento novo entra agora. p: pose nova; now e before: o movimento novo agora e um instante (dt) antes, para
## medir a velocidade dele, ou null se ele começa parado.
func start(p: Pose, now: Pose, before: Pose, dt: float, length: float) -> void:
	if _n < 1:
		return
	var moving := _n > 1 and _dt1 > 1e-4
	for i in BONES.size():
		var b: int = BONES[i]
		_x[i] = _rv(p.q[b].inverse() * _q1[b])
		var w := Vector3.ZERO
		if moving:
			w = _rv(_q2[b].inverse() * _q1[b]) / _dt1
			if now != null and dt > 1e-4:
				w -= _rv(before.q[b].inverse() * now.q[b]) / dt
		_v[i] = w.limit_length(9.0)
	_hx = _h1 - p.hip
	_hv = Vector3.ZERO
	if moving:
		_hv = (_h1 - _h2) / _dt1
		if now != null and dt > 1e-4:
			_hv -= (now.hip - before.hip) / dt
		_hv = _hv.limit_length(2.0)
	_len = maxf(length, 0.04)
	_y = 5.5 / _len
	_t = 0.0
	on = true


## Soma o que resta da diferença na pose.
func apply(p: Pose, dt: float) -> void:
	_t += dt
	if _t > _len * 1.5:
		on = false
		return
	var e := exp(-_y * _t)
	var kx := e * (1.0 + _y * _t)
	var kv := e * _t
	for i in BONES.size():
		var r := _x[i] * kx + _v[i] * kv
		var a := r.length()
		if a > 1e-4:
			var b: int = BONES[i]
			p.q[b] = p.q[b] * Quaternion(r / a, a)
	p.hip += _hx * kx + _hv * kv


## A pose p saltou em relação ao quadro anterior? Só vale fora de uma troca já em curso.
func jolt(p: Pose, dt: float) -> bool:
	if _n < 2 or dt <= 1e-4:
		return false
	var m := 0.0
	for b: int in JOLT_BONES:
		m = maxf(m, 1.0 - absf(p.q[b].dot(_q1[b])))
	var w := 2.0 * acos(clampf(1.0 - m, -1.0, 1.0)) / dt
	var hit := w > JOLT and w > 2.5 * _spin
	_spin = w if not hit else _spin
	return hit


## A troca de apoio e a marionete podem mudar o plano do joelho ou cotovelo em
## um quadro. Amortece só mudanças bruscas, antes dos alvos de mãos e pés.
## Sem filtro no giro normal, no corte seco, na queda ou ao pular muitos quadros.
func ease_limbs(p: Pose, dt: float, running: bool, guarding := false, action := false) -> void:
	if _n < 2 or dt <= 0.0001 or _dt1 <= 0.0001 or maxf(dt, _dt1) > 0.055:
		return
	# O deslocamento em guarda admite mais amortecimento que o contato com a bola.
	var interval := (dt + _dt1) * 0.5
	var limit := (640.0 if guarding else 780.0) * interval
	var gain := 1.0 - exp(-dt * (21.0 if guarding else 41.5))
	for b: int in JOINTS:
		# Na corrida gravada, a ciclagem das pernas já vem no tempo
		# das passadas. Filtrá-la atrasaria os joelhos em relação ao chão.
		if running and b >= 13:
			continue
		var prev := _q1[b]
		var delta := prev.inverse() * p.q[b]
		if absf(delta.w) > 0.9995:
			continue
		var want := _rv(delta) / dt
		# Só intervém num salto brusco. Preserva o embalo na
		# direção do gesto, inclusive num golpe já acelerado.
		# Se a direção inverte, o membro parte mais devagar.
		if b < 6 or action:
			var ceiling := 13.0 if b < 6 else 32.0
			if want.length_squared() > ceiling * ceiling:
				var prior := _rv(_q2[b].inverse() * prev) / _dt1
				var along := maxf(0.0, prior.dot(want.normalized()))
				var speed := minf(ceiling, along + interval * (550.0 if b < 6 else 930.0))
				p.q[b] = prev.slerp(p.q[b], speed / want.length()).normalized()
			continue
		var change := want - _rv(_q2[b].inverse() * prev) / _dt1
		if change.length_squared() <= limit * limit:
			continue
		# Não extrapola: quando o alvo parou, o osso para junto. Em um gesto
		# rápido não bloqueia a recuperação da pose por mais alguns quadros.
		var weight := minf(maxf(limit / change.length(), gain), (17.0 if guarding else 22.0) / want.length())
		p.q[b] = prev.slerp(p.q[b], weight).normalized()


func store(p: Pose, dt: float) -> void:
	_q2 = _q1
	_h2 = _h1
	_q1 = p.q.duplicate()
	_h1 = p.hip
	_dt1 = dt
	_n = mini(_n + 1, 2)


## Quanto braços e pernas giraram no último quadro (rad/s, média de coxas e braços).
func work(dt: float) -> float:
	if _n < 2 or dt <= 1e-4:
		return 0.0
	var m := 0.0
	for b: int in [6, 10, 13, 16]:
		m += 2.0 * acos(clampf(absf(_q1[b].dot(_q2[b])), 0.0, 1.0))
	return m * 0.25 / _dt1 if _dt1 > 1e-4 else 0.0
