class_name Corpo
extends Node3D
## Corpo humano (MakeHuman, medidas reais) dirigido por pontos: a pose diz onde estão quadril, mãos
## e pés; a cinemática inversa acha joelhos e cotovelos sem passar do tamanho do osso. Na queda o
## mesmo esqueleto vira boneco solto (partículas ligadas por distância) levado pela água.

const B = preload("res://scripts/actors/human_builder.gd")
const Bn = preload("res://scripts/actors/body/bones.gd")
const NJ := 15                              # pontos do boneco solto

var sk: Skeleton3D
var malha: MeshInstance3D
var medidas := {}
var alt := 1.78
var pose := Pose.new()
var perna := 0.86                           # quadril ao tornozelo
var braco := 0.56                           # ombro ao punho
var tornozelo := 0.08
var _r: Array[Vector3] = []                 # descanso (posição global de cada osso)
var _eixo_dedo := [Vector3.BACK, Vector3.BACK]
var _eixo_pol := [Vector3.BACK, Vector3.BACK]
var _pisca := 2.0
var _t := 0.0
var _g: Array[Quaternion] = []
var _p: Array[Vector3] = []
# boneco solto
var solto := false
var pts: Array[Vector3] = []
var ant: Array[Vector3] = []
var _liga: Array = []
## O ar e a água em volta, para o cabelo e o calção (quem anima o corpo preenche)
var ar := {"vento": Vector3(1.4, 0, -2.0), "p": Vector3(0, -1000, 0), "n": Vector3.UP, "corrente": Vector3.ZERO, "molhado": 0.0}
var solto_v := {}
var _molha := 0.0
var _seco_h := 0.0


## Monta o corpo da ficha (mesmos campos do gerador: altura, sexo, pele, cabelo, blusa, calca...).
func montar(f: Dictionary) -> void:
	Vento.largar(self)
	for c in get_children():
		c.queue_free()
	HumanBuilder.warm_up()          # texturas da pele prontas antes do primeiro corpo
	var r := HumanBuilder.build(f)
	var raiz := HumanBuilder.assemble(r)
	add_child(raiz)
	sk = r["skeleton"]
	malha = sk.get_node("malha")
	malha.extra_cull_margin = 1.5
	malha.layers = 1 | HumanBuilder.BODY_LAYER
	medidas = r["j"]
	alt = float(medidas["H"])
	_r.clear(); _g.clear(); _p.clear()
	for i in sk.get_bone_count():
		var par := sk.get_bone_parent(i)
		_r.append(sk.get_bone_rest(i).origin + (_r[par] if par >= 0 else Vector3.ZERO))
		_g.append(Quaternion.IDENTITY)
		_p.append(_r[i])
	perna = _r[Bn.COXA_E].distance_to(_r[Bn.CANELA_E]) + _r[Bn.CANELA_E].distance_to(_r[Bn.PE_E])
	braco = _r[Bn.BRACO_E].distance_to(_r[Bn.ANTEBRACO_E]) + _r[Bn.ANTEBRACO_E].distance_to(_r[Bn.MAO_E])
	tornozelo = _r[Bn.PE_E].y
	if medidas.has("mh_hand"):
		for k in 2:
			var hd: Dictionary = (medidas["mh_hand"] as Dictionary)[1 if k == 0 else -1]
			_eixo_dedo[k] = hd["A"]
			_eixo_pol[k] = (hd["dt"] as Vector3).cross(-(hd["N"] as Vector3) - (hd["A"] as Vector3) * 0.6).normalized()
	Vento.vestir(self, r.get("soltos", []))


func _notification(o_que: int) -> void:
	if o_que == NOTIFICATION_PREDELETE:
		Vento.largar(self)


## Diz ao cabelo e ao calção que passaram `dt` segundos.
func ventar(dt: float) -> void:
	if not solto_v.is_empty():
		solto_v["dt"] = float(solto_v["dt"]) + dt


static func _quadro(x: Vector3, y: Vector3) -> Basis:
	var a := x.normalized()
	var b := (y - a * y.dot(a)).normalized()
	return Basis(a, b, a.cross(b))


## Giro que leva o par (direção, eixo) de descanso para o par pedido.
static func _leva(d0: Vector3, h0: Vector3, d: Vector3, h: Vector3) -> Quaternion:
	return (_quadro(d, h) * _quadro(d0, h0).transposed()).get_rotation_quaternion()


## Dois ossos até o alvo. Devolve [giro de cima, giro de baixo, junta do meio, ponta].
func _dois_ossos(a: int, b: int, c: int, p0: Vector3, alvo: Vector3, polo: Vector3, polo0: Vector3) -> Array:
	var r1 := _r[b] - _r[a]
	var r2 := _r[c] - _r[b]
	var L1 := r1.length()
	var L2 := r2.length()
	var v := alvo - p0
	var d := clampf(v.length(), absf(L1 - L2) + 0.03, (L1 + L2) * 0.997)
	var dir := v.normalized() if v.length() > 1e-4 else Vector3.DOWN
	var pl := polo - dir * polo.dot(dir)
	if pl.length() < 1e-3:
		pl = dir.cross(Vector3(0.3, 0.2, 0.9))
	pl = pl.normalized()
	var ca := clampf((L1 * L1 + d * d - L2 * L2) / (2.0 * L1 * d), -1.0, 1.0)
	var meio := p0 + (dir * ca + pl * sqrt(maxf(1.0 - ca * ca, 0.0))) * L1
	var fim := p0 + dir * d
	var h := dir.cross(pl)
	var h0 := r1.normalized().cross(polo0).normalized()
	return [_leva(r1, h0, meio - p0, h), _leva(r2, h0, fim - meio, h), meio, fim]


static func _gira(de: Vector3, para: Vector3) -> Quaternion:
	var a := de.normalized()
	var b := para.normalized()
	if a.dot(b) < -0.9995:
		return Quaternion(Vector3.UP, PI)
	return Quaternion(a, b)


## Limita um giro a `max_` radianos.
static func _limita(q: Quaternion, max_: float) -> Quaternion:
	var a := q.get_angle()
	if a > PI:
		a -= TAU
	if absf(a) <= max_:
		return q
	return Quaternion(q.get_axis(), signf(a) * max_)


func aplicar(dt: float) -> void:
	_t += dt
	if sk == null:
		return
	if solto:
		_ossos_do_boneco()
	else:
		_ossos_da_pose()
	_rosto(dt)
	for i in range(1, Bn.MAIN):
		sk.set_bone_pose_rotation(i, _g[sk.get_bone_parent(i)].inverse() * _g[i])
	sk.set_bone_pose_rotation(0, _g[0])
	sk.set_bone_pose_position(0, _p[0])
	ventar(dt)


func _fk(i: int) -> void:
	var par := sk.get_bone_parent(i)
	_p[i] = _p[par] + _g[par] * (_r[i] - _r[par])


func _ossos_da_pose() -> void:
	var o := pose
	_p[0] = o.quadril
	_g[0] = o.q
	_fk(Bn.COLUNA)
	_g[Bn.COLUNA] = _g[0] * o.coluna
	_fk(Bn.PEITO)
	_g[Bn.PEITO] = _g[Bn.COLUNA] * o.peito
	# pescoço e cabeça dividem o giro até o olhar, com limite de gente
	var gp := _g[Bn.PEITO]
	var ol := o.olhar.normalized()
	var ci := (o.cima * 0.65 + (gp * Vector3.UP) * 0.35)
	var ex := ci.cross(ol)
	if ex.length() < 0.05:
		ex = gp * Vector3.RIGHT
	ex = ex.normalized()
	var alvo := Basis(ex, ol.cross(ex), ol).get_rotation_quaternion()
	var rel := _limita(gp.inverse() * alvo, 1.35)
	_fk(Bn.PESCOCO)
	_g[Bn.PESCOCO] = gp * Quaternion.IDENTITY.slerp(rel, 0.42)
	_fk(Bn.CABECA)
	_g[Bn.CABECA] = gp * rel
	for k in 2:
		var s := 1 if k == 0 else -1
		var om := Bn.OMBRO_E if k == 0 else Bn.OMBRO_D
		_fk(om)
		_g[om] = gp
		_fk(om + 1)
		# a clavícula acompanha um pouco a mão: ombro sobe e avança como o de verdade
		var de := gp * (_r[om + 1] - _r[om])
		var ate: Vector3 = (o.mao[k] as Vector3) - _p[om + 1]
		var sobe := clampf(ate.normalized().dot(gp * Vector3.UP) + 0.35, 0.0, 1.3)
		var frente := clampf(ate.normalized().dot(gp * Vector3.BACK), -0.6, 1.0)
		_g[om] = Quaternion(gp * Vector3.BACK, 0.34 * sobe * s) * Quaternion(gp * Vector3.UP, -0.24 * frente * s) * gp
		_fk(om + 1)
		var ik := _dois_ossos(om + 1, om + 2, om + 3, _p[om + 1], o.mao[k], o.cotovelo[k], Vector3(0, 0, -1))
		_g[om + 1] = ik[0]
		_g[om + 2] = ik[1]
		_p[om + 2] = ik[2]
		_p[om + 3] = ik[3]
		var gm: Quaternion = (ik[1] as Quaternion).slerp(o.q_mao[k], o.w_mao[k])
		# metade da torção do punho fica no antebraço (rádio sobre ulna)
		var eixo := (_p[om + 3] - _p[om + 2]).normalized()
		var dif := gm * (ik[1] as Quaternion).inverse()
		var tw := 2.0 * atan2(Vector3(dif.x, dif.y, dif.z).dot(eixo), dif.w)
		tw = wrapf(tw, -PI, PI)
		_g[om + 2] = Quaternion(eixo, clampf(tw * 0.5, -1.2, 1.2)) * (ik[1] as Quaternion)
		_g[om + 3] = gm
		var cx := Bn.COXA_E if k == 0 else Bn.COXA_D
		_fk(cx)
		var ip := _dois_ossos(cx, cx + 1, cx + 2, _p[cx], o.pe[k], o.joelho[k], Vector3(0, 0, 1))
		_g[cx] = ip[0]
		_g[cx + 1] = ip[1]
		_p[cx + 1] = ip[2]
		_p[cx + 2] = ip[3]
		_g[cx + 2] = o.q_pe[k]


func _rosto(dt: float) -> void:
	var o := pose
	_pisca -= dt
	var lid := o.olhos * 34.0
	if _pisca < 0.0:
		lid = maxf(lid, 34.0 * sin(PI * clampf(-_pisca / 0.15, 0.0, 1.0)))
		if _pisca < -0.15:
			_pisca = 1.6 + fposmod(_t * 7.31, 3.4)
	var lq := Quaternion(Vector3.RIGHT, deg_to_rad(lid))
	sk.set_bone_pose_rotation(Bn.PALPEBRA_E, lq)
	sk.set_bone_pose_rotation(Bn.PALPEBRA_D, lq)
	sk.set_bone_pose_rotation(Bn.MANDIBULA, Quaternion(Vector3.RIGHT, deg_to_rad(o.boca * 16.0)))
	for k in 2:
		var s := 1 if k == 0 else -1
		var bb := Bn.BOCA_E if k == 0 else Bn.BOCA_D
		sk.set_bone_pose_position(bb, sk.get_bone_rest(bb).origin + Vector3(0.006 * s, 0.008, -0.004) * o.sorriso * 0.7)
		for f in range(1, 5):
			for sg in 3:
				sk.set_bone_pose_rotation(Bn.finger(s, f, sg), Quaternion(_eixo_dedo[k], -float(s) * deg_to_rad([62.0, 78.0, 48.0][sg]) * o.dedos[k] * (0.85 + 0.05 * f)))
		for sg in 3:
			sk.set_bone_pose_rotation(Bn.finger(s, 0, sg), Quaternion(_eixo_pol[k], 0.45 * maxf(o.dedos[k] - 0.2, 0.0)))


# ------------------------------------------------------------------ boneco solto

## 0 quadril 1 peito 2 cabeça | 3 ombro E 4 cotovelo E 5 punho E | 6 7 8 direito | 9 coxa E 10 joelho E 11 pé E | 12 13 14 direito
const _OSSO := [0, 2, 4, 6, 7, 8, 10, 11, 12, 13, 14, 15, 16, 17, 18]


## Larga o corpo com a velocidade que ele tinha; `giro` em rad/s derruba de um lado.
func soltar(vel: Vector3, giro: Vector3, dt: float) -> void:
	var gt := global_transform
	pts.clear(); ant.clear()
	var c := gt * _p[2]
	for i in NJ:
		var p := gt * _p[_OSSO[i]]
		if i == 2:
			p = gt * (_p[4] + _g[4] * Vector3(0, 0.10 * alt / 1.78, 0.02))
		pts.append(p)
		ant.append(p - (vel + giro.cross(p - c)) * dt)
	_liga.clear()
	for par: Array in [[0, 1], [1, 2], [1, 3], [1, 6], [3, 6], [0, 3], [0, 6], [0, 9], [0, 12], [9, 12], [1, 9], [1, 12], [3, 4], [4, 5], [6, 7], [7, 8], [9, 10], [10, 11], [12, 13], [13, 14], [2, 3], [2, 6]]:
		_liga.append([par[0], par[1], pts[par[0]].distance_to(pts[par[1]])])
	solto = true


## Um passo do boneco. `agua` diz para cada ponto: [submerso 0..1, velocidade da água].
func passo_solto(dt: float, agua: Callable, chao: Callable) -> void:
	for i in NJ:
		var p := pts[i]
		var v := (p - ant[i]) / dt
		var w: Array = agua.call(p)
		var sub: float = w[0]
		var a := Vector3(0, -9.81, 0) * (1.0 - sub * (1.045 if i != 2 else 1.10))   # corpo quase neutro, cabeça boia
		var va: Vector3 = w[1]
		var k := lerpf(0.05, 5.5 if i in [5, 8, 11, 14, 4, 7] else 4.0, sub)
		v += a * dt
		v += (va - v) * (1.0 - exp(-k * dt))
		v = v.limit_length(16.0)
		ant[i] = p
		pts[i] = p + v * dt
	for it in 7:
		for l: Array in _liga:
			var d := pts[l[1]] - pts[l[0]]
			var n := maxf(d.length(), 1e-4)
			var c := d * (0.5 * (n - float(l[2])) / n)
			pts[l[0]] += c
			pts[l[1]] -= c
		# juntas que não fecham demais nem dobram ao contrário
		for tr: Array in [[3, 5, 0.17], [6, 8, 0.17], [9, 11, 0.28], [12, 14, 0.28], [2, 0, 0.52], [10, 13, 0.14], [11, 14, 0.12], [5, 2, 0.17], [8, 2, 0.17]]:
			var d := pts[tr[1]] - pts[tr[0]]
			var n := maxf(d.length(), 1e-4)
			var m: float = float(tr[2]) * alt / 1.78
			if n < m:
				var c := d * (0.5 * (n - m) / n)
				pts[tr[0]] += c
				pts[tr[1]] -= c
		for i in NJ:
			var y: float = chao.call(pts[i].x, pts[i].z) + 0.07
			if pts[i].y < y:
				pts[i].y = y
				ant[i] = ant[i].lerp(pts[i], 0.25)


func centro_solto() -> Vector3:
	return (pts[0] + pts[1]) * 0.5 if solto and pts.size() > 1 else global_position


func _ossos_do_boneco() -> void:
	global_transform = Transform3D(Basis.IDENTITY, pts[0])
	var o := pts[0]
	var L: Array[Vector3] = []
	for p in pts:
		L.append(p - o)
	_p[0] = Vector3.ZERO
	var lado := (L[9] - L[12]).normalized()
	_g[0] = _leva(_r[Bn.PEITO] - _r[0], Vector3.RIGHT, L[1] - L[0], lado)
	_p[0] = L[0] + _g[0] * Vector3.ZERO
	var omb := (L[3] - L[6]).normalized()
	var gp := _leva(_r[Bn.PESCOCO] - _r[Bn.PEITO], Vector3.RIGHT, (L[1] - L[0]).normalized() * 0.6 + (L[2] - L[1]).normalized() * 0.4, omb)
	_fk(Bn.COLUNA); _g[Bn.COLUNA] = _g[0].slerp(gp, 0.45)
	_fk(Bn.PEITO); _g[Bn.PEITO] = gp
	_fk(Bn.PESCOCO)
	var gc := gp * _limita(gp.inverse() * _leva(Vector3.UP, Vector3.RIGHT, L[2] - _p[Bn.PESCOCO], omb), 0.9)
	_g[Bn.PESCOCO] = gp.slerp(gc, 0.5)
	_fk(Bn.CABECA); _g[Bn.CABECA] = gc
	for k in 2:
		var om := Bn.OMBRO_E if k == 0 else Bn.OMBRO_D
		var i := 3 if k == 0 else 6
		_fk(om); _g[om] = gp
		_fk(om + 1)
		var polo := (L[i + 1] - (L[i] + L[i + 2]) * 0.5)
		if polo.length() < 0.02:
			polo = gp * Vector3(0, -0.2, -1)
		var ik := _dois_ossos(om + 1, om + 2, om + 3, _p[om + 1], _p[om + 1] + (L[i + 2] - L[i]), polo, Vector3(0, 0, -1))
		_g[om + 1] = ik[0]; _g[om + 2] = ik[1]; _g[om + 3] = ik[1]
		_p[om + 2] = ik[2]; _p[om + 3] = ik[3]
		var cx := Bn.COXA_E if k == 0 else Bn.COXA_D
		var c := 9 if k == 0 else 12
		_fk(cx)
		var pj := (L[c + 1] - (L[c] + L[c + 2]) * 0.5)
		var fr := _g[0] * Vector3(0, 0, 1)
		if pj.dot(fr) < 0.0 or pj.length() < 0.02:
			pj = fr + pj * 0.5       # joelho humano só dobra para a frente
		var ip := _dois_ossos(cx, cx + 1, cx + 2, _p[cx], _p[cx] + (L[c + 2] - L[c]), pj, Vector3(0, 0, 1))
		_g[cx] = ip[0]; _g[cx + 1] = ip[1]
		_g[cx + 2] = (ip[1] as Quaternion) * Quaternion(Vector3.RIGHT, 0.6)
		_p[cx + 1] = ip[2]; _p[cx + 2] = ip[3]


## Leva os pontos do boneco de volta para uma pose (acabou o caldo).
func prender() -> void:
	solto = false


## Pele e roupa: 0 seco .. 1 encharcado; suor 0..1. A água escorre e seca de cima para baixo.
func molhado(m: float, suor: float) -> void:
	if malha != null:
		malha.set_instance_shader_parameter("soak", minf(m * 1.25, 1.0))
		malha.set_instance_shader_parameter("soak_h", 0.10 + 3.2 * m)
		malha.set_instance_shader_parameter("suor", suor)
		ar["molhado"] = m
