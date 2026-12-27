class_name Pernas
extends RefCounted
## Jogo de pernas de quem está em guarda ou à espera da bola. Cada pé fica preso ao chão onde pisou; quando o corpo se
## afasta dele, o pé do lado para onde se vai sai primeiro e o outro vem atrás, nunca cruzando. Parado, o atleta troca o
## peso, ajeita a base e saltita no ritmo do esporte. Quem usa dá a base (onde o corpo está), a velocidade e o lugar de cada
## pé em relação ao corpo, e recebe de volta os tornozelos, as pontas dos pés e quanto o quadril sobe, desce e balança.

var hz := 1.8                       # saltitos por segundo
var salto := 0.012                  # altura do saltito (m); acima de uns 2,5 cm os pés saem do chão
var quadril := Vector3.ZERO         # quanto o quadril se desloca (m, espaço do atleta)
var p: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]      # tornozelos no mundo
var d: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]      # pontas dos pés no mundo
var desliza := 0.0                  # 1: os pés no chão escorregam junto com o corpo, sem dar passo
var _de: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _dd: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _u := PackedFloat32Array([1.0, 1.0])                  # 0 a 1: pé no ar; 1: no chão
var _dur := PackedFloat32Array([0.18, 0.18])
var _alto := PackedFloat32Array([0.0, 0.0])
var _ajuste: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _sobra := PackedFloat32Array([0.0, 0.0])              # altura que o pé ainda tinha ao assumir
var _novo := false
var _ini := 1.0                      # 0 a 1: quanto o apoio já mandou na perna desde que assumiu
var _espera := 0.6
var _ph := 0.0
var _peso := 0.0
var _peso_alvo := 0.0
var _on := false
var _r := RandomNumberGenerator.new()


func _init(semente := 1) -> void:
	_r.seed = semente
	_ph = _r.randf()
	hz *= _r.randf_range(0.92, 1.08)


func solta() -> void:
	_on = false


func ligado() -> bool:
	return _on


## Assume os pés de onde eles estão agora (fim de um chute, de uma corrida, de um afundo): dali em diante é passo a passo.
func comeca(a: Athlete) -> void:
	for s in 2:
		p[s] = a.bone_pos(15 if s == 0 else 18)
		d[s] = a.bone_pos(28 if s == 0 else 29) - p[s]
		d[s].y = minf(d[s].y, 0.0)
		_u[s] = 1.0
	_on = true
	_novo = true
	_ini = 0.0


## base: transform do atleta; v: velocidade no mundo; oe, od: tornozelos no espaço do atleta; pe, pd: para onde apontam.
func passo(dt: float, base: Transform3D, v: Vector3, oe: Vector3, od: Vector3, pe: Vector3, pd: Vector3) -> void:
	var o := [oe, od]
	var pt := [pe, pd]
	var sp := Vector2(v.x, v.z).length()
	var ideal := [Vector3.ZERO, Vector3.ZERO]
	for s in 2:
		ideal[s] = base * ((o[s] as Vector3) + _ajuste[s]) + Vector3(v.x, 0, v.z) * 0.13
	if not _on or p[0].distance_to(ideal[0]) > 1.1 or p[1].distance_to(ideal[1]) > 1.1:
		for s in 2:
			p[s] = ideal[s]
			d[s] = base.basis * (pt[s] as Vector3)
			_u[s] = 1.0
			_sobra[s] = 0.0
		_novo = false
		_on = true
	if dt <= 0.0:
		return
	if desliza > 0.0:
		for s in 2:
			if _u[s] >= 1.0:
				p[s] += Vector3(v.x, 0, v.z) * dt * desliza
	# quem está parado ajeita a base de vez em quando
	_espera -= dt
	if _espera <= 0.0:
		_espera = _r.randf_range(0.45, 1.3)
		_ajuste[_r.randi() % 2] = Vector3(_r.randf_range(-0.035, 0.035), 0, _r.randf_range(-0.05, 0.05))
		_peso_alvo = _r.randf_range(-1.0, 1.0)
	var erro := [0.0, 0.0]
	for s in 2:
		var e: Vector3 = (ideal[s] as Vector3) - p[s]
		erro[s] = Vector2(e.x, e.z).length()
	var lim := 0.085 + 0.045 * minf(sp, 2.5)
	for s in 2:
		# salto pedido pelo gesto (saque, cortada): o pé no ar acompanha o corpo
		if (o[s] as Vector3).y > 0.155:
			p[s] = p[s].lerp(ideal[s], 1.0 - exp(-dt * 16.0))
			d[s] = _vira(d[s], base.basis * (pt[s] as Vector3), 1.0 - exp(-dt * 16.0))
			_u[s] = 1.0
			erro[s] = 0.0
	for k in 2:
		var s := 0 if float(erro[0]) + _frente(base, v, oe) >= float(erro[1]) + _frente(base, v, od) else 1
		if k == 1:
			s = 1 - s
		if _u[s] < 1.0 or float(erro[s]) < lim * (0.45 if sp < 0.15 else 1.0):
			continue
		var outro := 1 - s
		if _u[outro] < 0.62 or (_u[outro] < 1.0 and float(erro[s]) < 0.24):
			continue
		_u[s] = 0.0
		_de[s] = p[s]
		_dd[s] = d[s]
		_dur[s] = clampf(0.21 - 0.035 * sp, 0.115, 0.21) + 0.05 * absf(angle_difference(atan2(d[s].x, d[s].z), atan2((base.basis * (pt[s] as Vector3)).x, (base.basis * (pt[s] as Vector3)).z)))
		_alto[s] = 0.022 + 0.075 * minf(float(erro[s]), 0.5)
	if _novo:
		# pé que vinha no ar desce até o chão no lugar certo, sem estalo
		_novo = false
		for s in 2:
			_sobra[s] = clampf(p[s].y - base.origin.y - (o[s] as Vector3).y, -0.05, 1.0)
			if _sobra[s] > 0.05 and _u[s] >= 1.0:
				_u[s] = 0.0
				_de[s] = p[s]
				_dd[s] = d[s]
				_dur[s] = clampf(0.13 + 0.20 * _sobra[s] + 0.12 * float(erro[s]), 0.14, 0.32)
				_alto[s] = 0.0
	_ini = minf(1.0, _ini + dt / 0.22)
	_ph += dt * hz * (1.0 + 0.10 * minf(sp, 2.0))
	var b := absf(sin(PI * _ph))
	var ar := maxf(0.0, b - 0.45) / 0.55 * maxf(0.0, salto - 0.016) * 1.15
	var piso := base.origin.y
	for s in 2:
		var h: float = (o[s] as Vector3).y
		if _u[s] < 1.0:
			_u[s] = minf(1.0, _u[s] + dt / _dur[s])
			var u: float = _u[s]
			var k := u * u * (3.0 - 2.0 * u)
			p[s] = _de[s].lerp(ideal[s], k)
			d[s] = _vira(_dd[s], base.basis * (pt[s] as Vector3), k)
			h += _alto[s] * sin(u * PI)
		else:
			# o calcanhar solta um pouco no alto do saltito
			h += minf(salto, 0.02) * 0.55 * b
		_sobra[s] *= exp(-dt * 13.0)
		p[s].y = piso + h + ar + _sobra[s]
	# o peso vai para o pé que está no chão; sem passo em curso, balança devagar de um para o outro
	var alvo := _peso_alvo * 0.6
	if _u[0] < 1.0:
		alvo = -1.0
	elif _u[1] < 1.0:
		alvo = 1.0
	_peso = lerpf(_peso, alvo, 1.0 - exp(-dt * (9.0 if absf(alvo) >= 1.0 else 2.6)))
	var meio := (oe - od) * 0.5
	quadril = smoothstep(0.0, 1.0, _ini) * (Vector3(meio.x, 0, meio.z) * _peso * 0.16 + Vector3(0, salto * (b * 1.5 - 0.95) - 0.010 * absf(_peso), 0))


## Gira a ponta do pé em volta do tornozelo. Misturar as duas direções direto passaria pelo zero quando o pé vem virado para trás.
static func _vira(a: Vector3, b: Vector3, k: float) -> Vector3:
	var pa := atan2(a.y, maxf(0.05, Vector2(a.x, a.z).length()))
	var pb := atan2(b.y, maxf(0.05, Vector2(b.x, b.z).length()))
	var y := lerp_angle(atan2(a.x, a.z), atan2(b.x, b.z), k)
	var pit := lerpf(pa, pb, k)
	return Vector3(sin(y) * cos(pit), sin(pit), cos(y) * cos(pit))


## Vantagem do pé que está do lado para onde o corpo vai.
func _frente(base: Transform3D, v: Vector3, o: Vector3) -> float:
	if v.length_squared() < 0.03:
		return 0.0
	return 0.10 if (base.basis * Vector3(o.x, 0, o.z)).dot(v) > 0.0 else 0.0


## Tornozelo e ponta do pé no espaço do atleta. s: 0 esquerdo, 1 direito.
func pe(s: int, inv: Transform3D) -> Vector3:
	return inv * p[s]


func ponta(s: int, inv: Transform3D) -> Vector3:
	return inv.basis * d[s]


## Alvo para `Athlete.ik`.
func alvo(s: int, inv: Transform3D, w := 1.0) -> Dictionary:
	var f := ponta(s, inv)
	# o joelho dobra para onde o pé aponta, mesmo quando o corpo ainda está virado (fim de um chute, por exemplo)
	var k := smoothstep(0.0, 1.0, _ini)
	# até onde o quadril deixa a coxa girar; o resto do giro é do pé, enquanto pivota de volta
	var y := atan2(f.x, f.z)
	y = clampf(y, -0.95, 0.95) * (1.0 - smoothstep(2.0, 3.0, absf(y)))
	var h := Vector3(sin(y), 0.0, cos(y))
	return {"pos": pe(s, inv), "dedos": f, "polo": h + Vector3(0.10 if s == 0 else -0.10, 0.05, 0.12), "w": w * k, "polo_w": w * k}
