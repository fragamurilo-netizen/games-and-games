class_name Ragdoll
extends RefCounted
## Corpo que cai com física: 15 pontos ligados pelos ossos, com peso, chão, atrito e juntas que não dobram ao
## contrário. Roda no espaço do atleta: quando o jogo move ou freia o atleta, a diferença de velocidade vai para os
## pontos, e o corpo sente a freada. Enquanto está acordado o atleta se protege: leva as mãos ao chão e recolhe a cabeça.

const Bn := preload("res://scripts/athlete/bones.gd")
enum { HEAD, SH_E, SH_D, EL_E, EL_D, HA_E, HA_D, HI_E, HI_D, KN_E, KN_D, AN_E, AN_D, TO_E, TO_D, N }
## Raio de cada ponto (m): altura em que ele encosta no chão.
const R := [0.105, 0.10, 0.10, 0.05, 0.05, 0.035, 0.035, 0.11, 0.11, 0.065, 0.065, 0.075, 0.075, 0.03, 0.03]
const MASS := [0.6, 1.0, 1.0, 0.35, 0.35, 0.25, 0.25, 1.4, 1.4, 0.7, 0.7, 0.4, 0.4, 0.2, 0.2]
const STEP := 1.0 / 120.0

var p := PackedVector3Array()
var o := PackedVector3Array()      # posição um passo antes
var _links: Array = []             # [a, b, distância, rigidez, tipo]: 0 igual, 1 no mínimo, 2 no máximo
var _acc := 0.0
var t := 0.0
var calm := 0.0                    # tempo com o corpo parado
var awake := 1.0                   # 1 se protege, 0 desacordado
var fall := Vector3.BACK           # para onde cai (espaço do atleta, no plano)
var _u := 1.0
var speed := 0.0
var hit_v := 0.0                   # velocidade da última pancada no chão (m/s), para som e reação
var _f := 0.0
var _tone := 0.0                   # quanto o músculo já voltou a trabalhar depois da pancada
var _leg := -1                     # perna que dobra quando ele fica de costas
var _down := false                 # as costas ou o peito já chegaram ao chão


## Sai da pose atual (P e Q: posição e giro globais dos ossos) com velocidades v0 (a do corpo) e push no tronco.
func start(a: Athlete, P: PackedVector3Array, Q: Array[Quaternion], before: PackedVector3Array, dt: float, push: Vector3) -> void:
	_u = a.hip_h / 0.95
	p = points(P, Q, _u)
	o = p.duplicate()
	var ov := points(before, Q, _u) if before.size() == P.size() and dt > 1e-4 else PackedVector3Array()
	for i in N:
		var v := Vector3.ZERO
		if not ov.is_empty():
			v = ((p[i] - ov[i]) / dt).limit_length(6.0)
		# o empurrão pega mais em cima: o corpo roda em torno dos pés
		var h := clampf(p[i].y / (1.45 * _u), 0.0, 1.1)
		o[i] = p[i] - (v + push * h) * STEP
	fall = Vector3(push.x, 0, push.z)
	fall = fall.normalized() if fall.length() > 0.2 else Vector3(0, 0, -1)
	var L := func(i: int, j: int, k: float, kind := 0, d := -1.0) -> void:
		_links.append([i, j, d if d > 0.0 else p[i].distance_to(p[j]), k, kind])
	_links = []
	var g: Array = a.gp
	var ln := func(b: int, c: int) -> float: return (g[b] as Vector3).distance_to(g[c])
	for s in 2:
		L.call(SH_E + s, EL_E + s, 1.0, 0, ln.call(6 + 4 * s, 7 + 4 * s))
		L.call(EL_E + s, HA_E + s, 1.0, 0, ln.call(7 + 4 * s, 8 + 4 * s))
		L.call(HI_E + s, KN_E + s, 1.0, 0, ln.call(13 + 3 * s, 14 + 3 * s))
		L.call(KN_E + s, AN_E + s, 1.0, 0, ln.call(14 + 3 * s, 15 + 3 * s))
		L.call(AN_E + s, TO_E + s, 1.0, 0, 0.15 * _u)
		# tronco: comprido fixo, com alguma dobra de coluna
		L.call(SH_E + s, HI_E + s, 0.55, 2, 0.50 * _u)
		L.call(SH_E + s, HI_E + s, 0.6, 1, 0.36 * _u)
		L.call(SH_E + s, HI_D - s, 0.45, 2, 0.60 * _u)
		L.call(SH_E + s, HI_D - s, 0.5, 1, 0.43 * _u)
		L.call(HEAD, SH_E + s, 0.8, 0, 0.30 * _u)
		L.call(HEAD, HI_E + s, 0.4, 1, 0.56 * _u)
		# joelho e cotovelo não fecham de todo nem ficam retos como vara
		L.call(HI_E + s, AN_E + s, 0.5, 1, 0.34 * _u)
		L.call(HI_E + s, AN_E + s, 0.12, 2, 0.80 * _u)
		L.call(SH_E + s, HA_E + s, 0.5, 1, 0.20 * _u)
		L.call(SH_E + s, HA_E + s, 0.12, 2, 0.50 * _u)
		L.call(HA_E + s, HI_E + s, 0.4, 1, 0.16 * _u)
		L.call(EL_E + s, HI_E + s, 0.4, 1, 0.17 * _u)
		L.call(KN_E + s, SH_E + s, 0.4, 1, 0.42 * _u)
		L.call(TO_E + s, KN_E + s, 0.5, 1, 0.36 * _u)
		L.call(TO_E + s, KN_E + s, 0.5, 2, 0.50 * _u)
	L.call(SH_E, SH_D, 1.0, 0, 0.36 * _u)
	L.call(HI_E, HI_D, 1.0, 0, ln.call(13, 16))
	L.call(KN_E, KN_D, 0.5, 1, 0.15 * _u)
	L.call(KN_E, KN_D, 0.3, 2, 0.75 * _u)
	L.call(AN_E, AN_D, 0.5, 1, 0.14 * _u)
	L.call(AN_E, AN_D, 0.25, 2, 0.85 * _u)
	L.call(HA_E, HA_D, 0.5, 1, 0.12 * _u)
	t = 0.0
	calm = 0.0


static func points(P: PackedVector3Array, Q: Array[Quaternion], u: float) -> PackedVector3Array:
	var r := PackedVector3Array()
	r.resize(N)
	r[HEAD] = P[4] + Q[4] * Vector3(0, 0.09, 0.02) * u
	for s in 2:
		r[SH_E + s] = P[6 + 4 * s]
		r[EL_E + s] = P[7 + 4 * s]
		r[HA_E + s] = P[8 + 4 * s]
		r[HI_E + s] = P[13 + 3 * s]
		r[KN_E + s] = P[14 + 3 * s]
		r[AN_E + s] = P[15 + 3 * s]
		r[TO_E + s] = P[28 + s]
	return r


## dv: quanto a velocidade do atleta (espaço dele) mudou neste quadro; turn: quanto ele girou (rad).
func step(dt: float, dv := Vector3.ZERO, turn := 0.0) -> void:
	if turn != 0.0:
		var q := Quaternion(Vector3.UP, -turn)
		for i in N:
			p[i] = q * p[i]
			o[i] = q * o[i]
		fall = q * fall
	if dv.length_squared() > 1e-6:
		for i in N:
			o[i] += dv * STEP
	_acc = minf(_acc + dt, 0.05)
	while _acc >= STEP:
		_acc -= STEP
		_sub()
	t += dt
	calm = calm + dt if speed < 0.22 else 0.0


func _sub() -> void:
	_f += STEP
	# os músculos ainda seguram parte do peso até o corpo tocar o chão: ninguém despenca como um saco
	var g := Vector3(0, -9.8 * (1.0 if _down else 0.62) * STEP * STEP, 0)
	var chest := (p[SH_E] + p[SH_D]) * 0.5
	var air := chest.y > 0.32 * _u
	var sum := 0.0
	hit_v = 0.0
	for i in N:
		var v := p[i] - o[i]
		sum += v.length()
		o[i] = p[i]
		var floor_y: float = R[i] * _u
		p[i] += v * 0.997 + g
		if p[i].y < floor_y:
			if i < 3 or i in [HI_E, HI_D]:
				hit_v = maxf(hit_v, -v.y / STEP)
			p[i].y = floor_y
			# atrito forte: o corpo não patina no chão, e a batida quase não volta
			o[i].x = lerpf(o[i].x, p[i].x, 0.22 if i < HA_E else 0.34)
			o[i].z = lerpf(o[i].z, p[i].z, 0.22 if i < HA_E else 0.34)
			o[i].y = p[i].y + v.y * 0.08
	speed = sum / N / STEP
	if awake > 0.0 and air and _f < 0.9:
		# proteção: as mãos vão para o chão do lado em que cai, os joelhos dobram e a cabeça se afasta do chão
		var k := awake * 0.030
		var trunk := (chest - (p[HI_E] + p[HI_D]) * 0.5).normalized()
		# a mão procura o chão ao lado do corpo: com o tronco já deitado, ela não passa da cabeça
		var ahead := fall * 0.42 * _u
		ahead -= trunk * maxf(ahead.dot(trunk) - 0.06 * _u, 0.0)
		for s in 2:
			var side := (p[SH_E + s] - chest)
			var tgt := chest + ahead + side * 1.5
			tgt.y = maxf(0.05, chest.y - 0.50 * _u)
			p[HA_E + s] = p[HA_E + s].lerp(tgt, k)
		var up := (chest - (p[HI_E] + p[HI_D]) * 0.5).normalized()
		p[HEAD] = p[HEAD].lerp(chest + (up - fall * 0.45).normalized() * 0.27 * _u, k * 1.5)
	if awake > 0.0 and _down:
		_settle(chest)
	for it in 5:
		for l: Array in _links:
			var a: int = l[0]
			var b: int = l[1]
			var d := p[b] - p[a]
			var len := d.length()
			var want: float = l[2]
			if l[4] == 1 and len >= want or l[4] == 2 and len <= want or len < 1e-5:
				continue
			var ma: float = MASS[a]
			var mb: float = MASS[b]
			var c := d * ((len - want) / len * float(l[3]) / (ma + mb))
			p[a] += c * mb
			p[b] -= c * ma
		_joints()
		for i in N:
			if p[i].y < R[i] * _u:
				p[i].y = R[i] * _u
	# depois da batida o corpo é peso morto: carne absorve a pancada, então nada volta para cima nem sai patinando.
	# (sem isto a correção das juntas contra o chão devolve energia e o corpo quica)
	if (p[SH_E].y + p[SH_D].y) * 0.5 < 0.34 * _u or _down:
		_down = true
		var lim := 0.35 * STEP
		for i in N:
			var v := p[i] - o[i]
			v.x *= 0.955
			v.z *= 0.955
			v.y = minf(v.y * (0.97 if v.y < 0.0 else 0.85), lim)
			o[i] = p[i] - v


## Já no chão e acordado: os braços voltam para perto do corpo e, de costas, um joelho dobra com a sola no chão.
## É devagar, com o músculo voltando a trabalhar; quem apagou fica como caiu.
func _settle(chest: Vector3) -> void:
	_tone = minf(_tone + STEP * 1.6, 1.0)
	var hips := (p[HI_E] + p[HI_D]) * 0.5
	var trunk := (chest - hips).normalized()
	var back := face_up()
	var k := awake * _tone * 0.012
	for s in 2:
		var side := (p[SH_E + s] - chest).normalized()
		# de bruços a mão fica ao lado do ombro, pronta para empurrar; de costas, ao lado do quadril
		var tgt := p[SH_E + s] + side * 0.20 * _u + trunk * ((-0.36 if back else -0.04) * _u)
		tgt.y = maxf(R[HA_E] * _u, tgt.y - 0.10 * _u)
		var d := (tgt - p[HA_E + s]) * k
		p[HA_E + s] += d
		o[HA_E + s] += d
	if back:
		if _leg < 0:
			_leg = 0 if p[KN_E].y >= p[KN_D].y else 1
		var leg := _leg
		var h := p[HI_E + leg]
		var foot := h - trunk * 0.50 * _u
		foot.y = R[AN_E] * _u
		var d := (foot - p[AN_E + leg]) * k
		p[AN_E + leg] += d
		o[AN_E + leg] += d
		# o joelho fica em pé, sem tombar para o lado
		d = (h - trunk * 0.24 * _u + Vector3.UP * 0.34 * _u - p[KN_E + leg]) * k * 1.5
		p[KN_E + leg] += d
		o[KN_E + leg] += d


## Joelho só dobra para trás e cotovelo só para a frente do corpo.
func _joints() -> void:
	var side := (p[HI_E] - p[HI_D]).normalized()
	var up := ((p[SH_E] + p[SH_D]) - (p[HI_E] + p[HI_D])).normalized()
	var fw := side.cross(up).normalized()
	for s in 2:
		var h := p[HI_E + s]
		var a := p[AN_E + s]
		var m := (h + a) * 0.5
		# frente da perna: perpendicular à linha quadril-tornozelo, do lado da frente do corpo
		var ax := (a - h).normalized()
		var f := fw - ax * fw.dot(ax)
		if f.length_squared() < 0.04:
			f = up - ax * up.dot(ax)
		f = f.normalized()
		var k := (p[KN_E + s] - m).dot(f)
		if k < 0.015:
			p[KN_E + s] += f * (0.015 - k) * 0.6
			p[AN_E + s] -= f * (0.015 - k) * 0.3
		# a ponta do pé fica para a frente da canela
		var sh := (p[AN_E + s] - p[KN_E + s]).normalized()
		var tf := f - sh * f.dot(sh)
		if tf.length_squared() > 0.01:
			var kt := (p[TO_E + s] - p[AN_E + s]).dot(tf.normalized())
			if kt < 0.05 * _u:
				p[TO_E + s] += tf.normalized() * (0.05 * _u - kt) * 0.5
		var sh2 := p[SH_E + s]
		var ha := p[HA_E + s]
		var ax2 := (ha - sh2).normalized()
		var bk := -fw - up * 0.4 + side * (0.5 if s == 0 else -0.5)
		bk = bk - ax2 * bk.dot(ax2)
		if bk.length_squared() > 0.04:
			bk = bk.normalized()
			var ke := (p[EL_E + s] - (sh2 + ha) * 0.5).dot(bk)
			if ke < 0.01:
				p[EL_E + s] += bk * (0.01 - ke) * 0.5


## De barriga para cima?
func face_up() -> bool:
	var side := p[HI_E] - p[HI_D] + p[SH_E] - p[SH_D]
	var up := (p[SH_E] + p[SH_D]) - (p[HI_E] + p[HI_D])
	return side.cross(up).y > 0.0


## Monta a pose dos ossos a partir dos pontos.
func write(a: Athlete, pose: Pose) -> void:
	var hc := (p[HI_E] + p[HI_D]) * 0.5
	var sc := (p[SH_E] + p[SH_D]) * 0.5
	var up := (sc - hc).normalized()
	var hx := (p[HI_E] - p[HI_D]).normalized()
	var sx := (p[SH_E] - p[SH_D]).normalized()
	var qh := _frame(hx, up)
	var qs := _frame(sx, up)
	for i in Pose.N:
		pose.q[i] = Quaternion.IDENTITY
	pose.q[0] = qh
	var rel := qh.inverse() * qs
	pose.q[1] = Quaternion.IDENTITY.slerp(rel, 0.5)
	pose.q[2] = pose.q[1].inverse() * rel
	# quadril: o osso fica acima da linha das coxas
	var gp: Array = a.gp
	var mid := ((gp[13] as Vector3) + (gp[16] as Vector3)) * 0.5
	var hip := hc + qh * ((gp[0] as Vector3) - mid)
	var f := a.fk(hip, pose.q[0])
	var P: PackedVector3Array = f["P"]
	# acerta o tronco para os ombros caírem nos pontos
	var sh := (P[6] + P[10]) * 0.5
	hip += (sc - sh) * 0.35
	pose.hip = hip / a.hip_h
	f = a.fk(hip, pose.q[0])
	P = f["P"]
	var Q: Array[Quaternion] = f["Q"]
	var neck := P[3]
	var hd := (p[HEAD] - neck).normalized()
	var hq := Quaternion.IDENTITY
	var hu := Q[2] * Vector3.UP
	if hu.dot(hd) < 0.9999 and hu.dot(hd) > -0.99:
		hq = Quaternion(hu, hd)
	var loc := Q[2].inverse() * hq * Q[2]
	pose.q[3] = Quaternion.IDENTITY.slerp(loc, 0.5)
	pose.q[4] = pose.q[3].inverse() * loc
	for s in 2:
		var left := s == 0
		var ar := 6 + 4 * s
		var lg := 13 + 3 * s
		a._limb(ar, {"pos": p[HA_E + s], "polo": p[EL_E + s] - (p[SH_E + s] + p[HA_E + s]) * 0.5, "palma_no_alvo": false}, 1.0, Q, P, true, left)
		a._limb(lg, {"pos": p[AN_E + s], "polo": p[KN_E + s] - (p[HI_E + s] + p[AN_E + s]) * 0.5, "dedos": p[TO_E + s] - p[AN_E + s] + Vector3(0, 0.05, 0) * _u,
			"palma": p[AN_E + s] - p[KN_E + s]}, 1.0, Q, P, false, left)


static func _frame(x: Vector3, up: Vector3) -> Quaternion:
	var z := x.cross(up).normalized()
	var y := z.cross(x).normalized()
	return Basis(x, y, z).orthonormalized().get_rotation_quaternion()
