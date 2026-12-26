extends NetCloth
## No vôlei, só as extremidades ficam presas aos postes. O cabo da fita
## transmite uma onda lateral muito mais rápida do que a malha abaixo.
var _hold := 0.0


func setup(width: float, height: float) -> void:
	var left := Vector3(-width, height, 0.0)
	var right := Vector3(width, height, 0.0)
	_build(left, right, right + Vector3.DOWN, left + Vector3.DOWN, {
		"cell": 0.1, "faixa": 0.07, "cor": Color("#293343"), "folga": 0.32,
		"presa": "ed", "barriga": 0.0, "malha": 0.15,
	})


## Um único impulso por passagem. Usa a velocidade de entrada, antes de
## o modelo da prova devolver a bola, mesmo no passo em que ela muda de lado.
func strike(p: Vector3, v: Vector3) -> void:
	if _hold > 0.0 or absf(v.z) < 0.18:
		return
	var gap := p.y - H[0].y
	if gap > 0.113 or gap < -1.11 or absf(p.x) > H[NU - 1].x:
		return
	var top := smoothstep(-0.21, 0.02, gap)
	var weight := 1.0 - smoothstep(0.035, 0.115, gap)
	var incoming := Vector3(v.x * 0.13, v.y * 0.22 - top * absf(v.z) * 0.13, v.z)
	var impulse := incoming.limit_length(23.0) * weight * lerpf(0.45, 0.27, top)
	var at := Vector3(p.x, clampf(p.y, H[-1].y, H[0].y), 0.0)
	for i in P.size():
		if pin[i]:
			continue
		var d := H[i] - at
		var k := exp(-5.2 * d.x * d.x - 10.0 * d.y * d.y)
		Q[i] -= impulse * (_last_dt * k)
	_hold = 0.13
	awake = 1.7


func advance(p: Vector3, v: Vector3, dt: float, pending: bool, upload := true) -> void:
	if dt <= 0.0:
		return
	_hold = maxf(0.0, _hold - dt)
	# Toques incidentais (ex. bola que ricocheteou no bloqueio). Para um
	# toque já previsto pela prova, aguardar o instante exato de strike().
	if not pending and _hold <= 0.0 and absf(v.z) > 0.65 and p.z * v.z <= 0.0 and absf(p.z) < 0.113:
		if _contact(p, v * dt, 0.113).is_finite():
			strike(p, v)
	step_ball(Vector3.ZERO, Vector3.ZERO, 0.11, dt, upload)


func _simulate(dt: float, hit: Vector3, velocity: Vector3, radius: float) -> void:
	# A diferença entre os nós vizinhos propaga a tensão no cabo. Executar
	# antes de Verlet, mantendo fixos os dois últimos nós junto aos postes.
	for i in range(1, NU - 1):
		var curve := P[i - 1] + P[i + 1] - P[i] * 2.0
		var pull := curve * 1740.0 + (H[i] - P[i]) * 320.0
		Q[i] -= pull * (_last_dt * dt)
	super._simulate(dt, hit, velocity, radius)


## A imagem de replay altera somente o desenho. Verlet usa P e Q como
## memória da velocidade e deve encontrá-los intactos ao retomar a prova.
func display(samples: PackedVector3Array) -> void:
	if samples.size() != H.size() or samples.is_empty():
		return
	var live := P
	P = samples
	_draw_mesh()
	P = live
