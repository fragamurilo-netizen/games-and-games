class_name Acabamento
extends RefCounted
## Última camada do movimento, por cima de qualquer animação: o que o corpo faz sem querer.
##  * a mão livre tem peso: atrasa, cai com a gravidade e acompanha o braço; os dedos abrem e fecham um pouco junto;
##  * na corrida a cabeça fica estável, porque o pescoço desconta o balanço do tronco para o olhar não tremer;
##  * o braço livre que muda de alvo de um quadro para o outro leva o embalo que tinha, em vez de saltar;
##  * o peito e a barriga enchem e esvaziam (AthleteBody.flex manda para o shader).
## Mão ocupada, apoio e gesto técnico conservam os seus alvos.

const Bn := preload("res://scripts/athlete/bones.gd")
const BRACOS := [Bn.OMBRO_E, Bn.BRACO_E, Bn.ANTEBRACO_E, Bn.OMBRO_D, Bn.BRACO_D, Bn.ANTEBRACO_D]
const SALTO := 20.0                  # mudança de giro (rad/s) de um quadro para o outro que nenhum braço solto faz
const ASSENTA := 0.17                # segundos até o embalo morrer

static var ligado := true

var dedos := Vector2.ZERO            # quanto a mão solta fecha (+) ou abre (−), por lado
var ar := 0.0                        # −1 vazio a 1 cheio

var _pos: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _vel: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _phi: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _dphi: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _peso := Vector2.ZERO
var _n := 0
var _cab := Quaternion.IDENTITY
var _cab_w := 0.0
var _t := Athlete.rv.randf() * 10.0
var _posta := {}                     # osso -> [o que veio, o que saiu]: se a pose não foi refeita, não soma duas vezes
var _q1: Array[Quaternion] = []
var _q2: Array[Quaternion] = []
var _dt1 := 0.0
var _nb := 0
var _x: Array[Vector3] = []
var _v: Array[Vector3] = []
var _idade := PackedFloat32Array()
var _assist := Vector2.ZERO          # segundos para reassumir o gesto depois de soltar um alvo parcial


func _init() -> void:
	for i in BRACOS.size():
		_x.append(Vector3.ZERO)
		_v.append(Vector3.ZERO)
		_q1.append(Quaternion.IDENTITY)
		_q2.append(Quaternion.IDENTITY)
	_idade.resize(BRACOS.size())
	_idade.fill(9.0)


func esquece() -> void:
	_n = 0
	_nb = 0
	_peso = Vector2.ZERO
	_cab_w = 0.0
	dedos = Vector2.ZERO
	_phi = [Vector3.ZERO, Vector3.ZERO]
	_dphi = [Vector3.ZERO, Vector3.ZERO]
	_idade.fill(9.0)
	_assist = Vector2.ZERO


func aplica(a: Athlete, hip: Vector3, q0: Quaternion, dt: float) -> void:
	if not ligado:
		return
	if dt > 0.10:
		esquece()
		return
	_respira(a, dt)
	var q := a.pose.q
	var solto := a.mode == 1 or a.mode == 3 or (a.mode == 0 and (Athlete.STAND.has(a.clip) or Athlete.LOCO.has(a.clip)))
	if a.overlay != "":
		solto = false
	_sem_salto(a, q, dt, solto)
	var gp := a.gp
	var Q1 := q0 * q[1]
	var Q2 := Q1 * q[2]
	var P2 := hip + q0 * ((gp[1] as Vector3) - (gp[0] as Vector3)) + Q1 * ((gp[2] as Vector3) - (gp[1] as Vector3))
	_cabeca(a, q, Q2, dt)
	var gt := a.global_transform
	var gq := gt.basis.get_rotation_quaternion()
	for s in 2:
		var o: int = Bn.OMBRO_E if s == 0 else Bn.OMBRO_D
		var m := o + 3
		var Qo := Q2 * q[o]
		var Qb := Qo * q[o + 1]
		var Qa := Qb * q[o + 2]
		var punho := gt * (P2 + Q2 * ((gp[o] as Vector3) - (gp[2] as Vector3)) + Qo * ((gp[o + 1] as Vector3) - (gp[o] as Vector3))
			+ Qb * ((gp[o + 2] as Vector3) - (gp[o + 1] as Vector3)) + Qa * ((gp[m] as Vector3) - (gp[o + 2] as Vector3)))
		var livre: bool = solto and not a.held[s] and not a.ik.has("mao_e" if s == 0 else "mao_d")
		# quem corre no máximo firma o punho; andando ou parado ele fica solto
		var tonus := 1.0 - 0.58 * smoothstep(2.0, 9.0, a._stride_speed())
		var quer := (tonus if a.grip[s] < 0.75 else 0.35 * tonus) if livre else 0.0
		if dt > 0.0:
			_peso[s] = move_toward(_peso[s], quer, dt * 5.0)
			var v := (punho - _pos[s]) / dt
			if _n >= 1 and v.length_squared() > 900.0:
				v = _vel[s]                       # atleta levado para outro lugar
			if _n >= 2:
				# a mão é um pêndulo curto preso ao punho: gravidade e aceleração giram, o tônus traz de volta
				var f := (gq * Qa).inverse() * (Vector3(0, -9.8, 0) - ((v - _vel[s]) / dt).limit_length(90.0))
				var torque := Vector3(0, -1, 0).cross(f) * 3.6
				torque.y = 0.0
				var h := dt / 2.0
				for i in 2:
					_dphi[s] += (torque - _phi[s] * 520.0 - _dphi[s] * 23.0) * h
					_phi[s] += _dphi[s] * h
				_phi[s] = _phi[s].limit_length(0.40)
			_vel[s] = v if _n >= 1 else Vector3.ZERO
			_pos[s] = punho
		var w := _peso[s]
		dedos[s] = clampf(_phi[s].x * 0.5, -0.10, 0.14) * w
		if w > 0.001:
			var r := _phi[s] * w
			var ang := r.length()
			if ang > 1e-4:
				_poe(q, m, _veio(q, m) * Quaternion(r / ang, ang))
	if dt > 0.0:
		_n += 1


## O que a animação mandou para o osso neste quadro, sem o que esta camada já tinha somado.
func _veio(q: Array[Quaternion], b: int) -> Quaternion:
	var p: Array = _posta.get(b, [])
	return p[0] if not p.is_empty() and q[b] == (p[1] as Quaternion) else q[b]


func _poe(q: Array[Quaternion], b: int, novo: Quaternion) -> void:
	var base := _veio(q, b)
	novo = novo.normalized()
	_posta[b] = [base, novo]
	q[b] = novo


func _respira(a: Athlete, dt: float) -> void:
	if a.arfar > 0.03:
		_t = a._pant_t + 0.17             # a mesma fase do tronco e da boca de quem está ofegante
	else:
		_t += dt * 0.25
	var f := fposmod(_t, 1.0)
	# inspira mais depressa do que solta, com uma pausa curta no fim
	var ciclo := smoothstep(0.0, 0.40, f) * (1.0 - smoothstep(0.44, 0.92, f))
	ar = (ciclo * 2.0 - 1.0) * (0.34 + 0.66 * a.arfar)
	if a.manner.recovery > 0.0:
		ar = lerpf(ar, a.manner.breath, a.manner.recovery)


## Quem corre olha para a frente: o pescoço desconta a maior parte do balanço que vem do tronco.
func _cabeca(a: Athlete, q: Array[Quaternion], Q2: Quaternion, dt: float) -> void:
	var corre := 0.0
	if a.mode == 3 or (a.mode == 0 and Athlete.LOCO.has(a.clip) and a.overlay == ""):
		corre = smoothstep(1.0, 3.5, a._stride_speed()) * 0.72
	var Qp := Q2 * q[3]
	var Qh := Qp * _veio(q, 4)
	if dt > 0.0:
		_cab_w = move_toward(_cab_w, corre, dt * 2.5)
		_cab = Qh if _n < 1 or _cab_w <= 0.0 else _cab.slerp(Qh, 1.0 - exp(-dt * 6.5)).normalized()
	if _cab_w > 0.001:
		_poe(q, 4, Qp.inverse() * Qh.slerp(_cab, _cab_w))


static func _rv(q: Quaternion) -> Vector3:
	var s := -1.0 if q.w < 0.0 else 1.0
	var im := Vector3(q.x, q.y, q.z) * s
	var l := im.length()
	return im * 2.0 if l < 1e-5 else im * (2.0 * atan2(l, q.w * s) / l)


## Depois da cinemática inversa ninguém mais alisa o braço. Aqui a diferença entre onde ele estava indo e o alvo novo morre
## como mola amortecida.
func _sem_salto(a: Athlete, q: Array[Quaternion], dt: float, solto: bool) -> void:
	if dt <= 0.0:
		return
	var livre := false
	var release := false
	for i in BRACOS.size():
		var b: int = BRACOS[i]
		var s := 0 if i < 3 else 1
		var alvo := q[b]
		if i % 3 == 0:
			# Uma guarda ou sinal do árbitro recebe um alvo parcial
			# de um quadro para o outro. Leva o braço até lá e de
			# volta. Uma pegada firme ou uma condução têm hora exata.
			var g: Dictionary = a.ik.get("mao_e" if s == 0 else "mao_d", {})
			var guided := not g.is_empty() and not g.has("alcance") and not g.has("polo") and float(g.get("w", 1.0)) < 0.99
			_assist[s] = ASSENTA if guided else maxf(0.0, _assist[s] - dt)
			release = _assist[s] > 0.0
			livre = not a.held[s] and (guided or g.is_empty() and (solto or release))
		if livre and _nb >= 2 and _dt1 > 0.0001 and dt > 0.0001:
			var y := 44.0 if release else 5.5 / ASSENTA
			var antes := _rv(_q2[i].inverse() * _q1[i]) / _dt1
			_idade[i] += dt
			var sai := alvo
			if _idade[i] < ASSENTA * 1.5:
				var e := exp(-y * _idade[i])
				sai = alvo * _giro(_x[i] * e * (1.0 + y * _idade[i]) + _v[i] * e * _idade[i])
			var agora := _rv(_q1[i].inverse() * sai) / dt
			if (agora - antes).length() > SALTO * clampf(30.0 * (dt + _dt1), 0.6, 1.2):
				_x[i] = _rv(alvo.inverse() * _q1[i])
				_v[i] = antes.limit_length(12.0)
				_idade[i] = dt
				var e := exp(-y * dt)
				sai = alvo * _giro(_x[i] * e * (1.0 + y * dt) + _v[i] * e * dt)
			q[b] = sai.normalized()
		else:
			_idade[i] = 9.0
		_q2[i] = _q1[i]
		_q1[i] = q[b]
	_dt1 = dt
	_nb += 1


static func _giro(r: Vector3) -> Quaternion:
	var l := r.length()
	return Quaternion(r / l, l) if l > 1e-5 else Quaternion.IDENTITY
