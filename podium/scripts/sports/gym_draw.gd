class_name GymDraw
extends RefCounted
## Desenho comum da ginástica: mãos presas ao aparelho (o corpo é que se ajusta), voo com o giro da simulação e chegada
## que se equilibra. Serve a routine.gd e aos aparelhos de gym_*.gd.

const Bn := preload("res://scripts/athlete/bones.gd")
const SHAPES := {"gru": Routine.TUCK, "car": Routine.PIKE, "est": Routine.TIGHT, "flic": Routine.ARCH, "afa": Routine.STRAD, "duplo": Routine.TUCK}

static var _p := Pose.new()


## Mãos (m), cotovelos (c), ombros (o) e quadris (q) de uma pose, no espaço do atleta. Não mexe no atleta.
static func maos(a: Athlete, r: Dictionary) -> Dictionary:
	a.solve_rig(r, _p)
	var antes := a.pose
	a.pose = _p
	var f := a.fk(_p.hip * a.hip_h, _p.q[0])
	a.pose = antes
	var P: PackedVector3Array = f["P"]
	var Q: Array[Quaternion] = f["Q"]
	var de: Array = []
	var pa: Array = []
	for k in 2:
		var b := Bn.MAO_E if k == 0 else Bn.MAO_D
		de.append(Q[b] * ((a.gp[Bn.finger(1 if k == 0 else -1, 2, 0)] as Vector3) - (a.gp[b] as Vector3)))
		pa.append(Q[b] * Vector3(-1 if k == 0 else 1, 0, 0))
	return {"de": de, "pa": pa, "m": [P[Bn.MAO_E] + Q[Bn.MAO_E] * a.palm_local(0), P[Bn.MAO_D] + Q[Bn.MAO_D] * a.palm_local(1)], "c": [P[Bn.ANTEBRACO_E], P[Bn.ANTEBRACO_D]], "o": [P[Bn.BRACO_E], P[Bn.BRACO_D]], "p": [P[Bn.PE_E], P[Bn.PE_D]]}


## Pose r com as palmas exatamente nos dois pontos (mundo). O atleta já está no lugar; o cotovelo dobra como na pose.
static func agarra(a: Athlete, r: Dictionary, alvo: Array, f: Dictionary, blend := 0.04, fecha := 1.0) -> void:
	a.set_rig(r, blend)
	var inv := a.transform.affine_inverse()
	var m: Array = f["m"]
	var o: Array = f["o"]
	var c: Array = f["c"]
	var ik := {}
	for k in 2:
		var pole: Vector3 = (c[k] as Vector3) - ((o[k] as Vector3) + (m[k] as Vector3)) * 0.5
		if pole.length() < 0.012:
			# braço reto: o cotovelo aponta para trás do corpo
			pole = a_tras(r) * 0.1
		ik["mao_e" if k == 0 else "mao_d"] = {"pos": inv * (alvo[k] as Vector3), "w": 1.0, "polo": pole, "apoio": true, "dedos": f["de"][k], "palma": f["pa"][k]}
	a.ik = ik
	a.grip = [fecha, fecha]


static func a_tras(r: Dictionary) -> Vector3:
	return Quaternion.from_euler(Vector3(deg_to_rad((r["rot"] as Vector3).x), deg_to_rad((r["rot"] as Vector3).y), 0)) * Vector3(0, 0, -1)


## Leva o corpo (sem mexer na pose) até o meio das palmas cair no meio dos alvos.
static func pendura(a: Athlete, r: Dictionary, e: Vector3, d: Vector3, blend := 0.04) -> void:
	r["hip"] = Vector3.ZERO
	var f := maos(a, r)
	var m: Array = f["m"]
	a.position = (e + d) * 0.5 - a.basis * (((m[0] as Vector3) + (m[1] as Vector3)) * 0.5)
	agarra(a, r, [e, d], f, blend)


## Ângulos da marionete (rot) para uma orientação qualquer do corpo.
static func rot_de(b: Basis) -> Vector3:
	var e := b.get_euler(EULER_ORDER_YXZ)
	return Vector3(rad_to_deg(e.x), rad_to_deg(e.y), -rad_to_deg(e.z))


## Corpo no ar com o giro da simulação. gp = chão embaixo do corpo; y0, y1 = altura dos pés na saída e na chegada;
## sg = 1 para a frente; rot0 = inclinação com que largou.
static func voa(v: Routine.View, gp: Vector3, yaw: float, sg: float, y0: float, y1: float, rot0 := 0.0, base := {}) -> void:
	var p := v.p
	var a := v.a
	var m := p.voo
	var t := minf(m.t, m.T)
	var u := t / m.T
	var frac := m.ang / m.need
	var fim := sg * m.need
	var r := Moves.mix(Routine.Air_open() if base.is_empty() else base, Routine.TIGHT, m.twk)
	r = Moves.mix(r, SHAPES[m.sh], m.fecho)
	# braços altos na impulsão, depois ao lado do corpo aberto
	if m.fecho < 0.5 and m.twk < 0.5:
		var w := smoothstep(0.1, 0.35, u) * (1.0 - m.fecho * 2.0) * (1.0 - m.twk * 2.0)
		r["al"] = (r["al"] as Vector3).lerp(Vector3(28, 14, 0), w)
		r["ar"] = r["al"]
	r["rot"] = Vector3(rot0 + (fim - rot0) * frac, 0, 0)
	r["roll"] = m.tw
	r["hip"] = Vector3.ZERO
	a.layers = {}
	a.ik = {}
	a.firme = false
	a.rotation_degrees = Vector3(0, yaw, 0)
	a.position = gp + Vector3(0, a.hip_h + lerpf(y0, y1, u) + 0.5 * 8.8 * t * (m.T - t), 0)
	a.set_rig(r, 0.05)
	a.grip = [0.3, 0.3]
	var meia := fposmod(m.twn, 360.0) > 90.0
	v.d["res"] = clampf(sg * (m.ang - m.need) * (1.0 - absf(rot0) / m.need), -110.0, 110.0) * (-1.0 if meia else 1.0)
	v.d["yawf"] = yaw + (180.0 if meia else 0.0)
	v.d["sgl"] = sg * (-1.0 if meia else 1.0)


## Saída de um aparelho: larga em p0 (quadril) e chega ao colchão de altura y1, dz à frente.
static func sai(_s: Routine, v: Routine.View, p0: Vector3, a0: float, sg: float, y1: float, dz: float) -> void:
	var u := clampf(v.p.voo.t / v.p.voo.T, 0.0, 1.0)
	voa(v, Vector3(p0.x * (1.0 - u), 0, p0.z + dz * u), 0.0, sg, p0.y - v.a.hip_h, y1, a0)
	v.d["endp"] = Vector3(0, y1, p0.z + dz)


## Chegada que se equilibra: o corpo inclina o que a simulação manda, os braços giram, o pé dá o passo.
static func pousa(s: Routine, v: Routine.View, gp: Vector3, yaw: float, sg: float, dt: float, anda := true) -> void:
	var p := v.p
	var a := v.a
	var d := v.d
	var po := p.po
	a.ik = {}
	a.layers = {}
	a.firme = false
	a.grip = [0.3, 0.3]
	if int(d.get("pg", -1)) != p.gid:
		d["pg"] = p.gid
		d["pt"] = 0.0
		d["pp"] = 0
		d["pdx"] = 0.0
		d["pvx"] = 0.0
		d["pst"] = 9.0
		d["pf"] = 0.0
	d["pt"] = float(d["pt"]) + dt
	d["pst"] = float(d["pst"]) + dt
	var t := float(d["pt"])
	yaw = float(d.get("yawf", yaw))
	sg = float(d.get("sgl", sg))
	if po.is_empty():
		a.rotation_degrees = Vector3(0, yaw, 0)
		a.position = gp
		a.set_rig(s._stand(a, 0.0, {"al": Vector3(172, 14, 0), "ar": Vector3(172, 14, 0), "el": 4.0, "er": 4.0}), 0.1)
		return
	if int(po["passos"]) > int(d["pp"]):
		d["pp"] = po["passos"]
		d["pst"] = 0.0
		d["pgr"] = p.grade
		if anda:
			d["pdx"] = float(d["pdx"]) + sg * p.sgn * (0.62 if p.grade >= 2 else 0.28)
	d["pvx"] = lerpf(float(d["pvx"]), float(d["pdx"]), 1.0 - exp(-dt * 9.0))
	a.rotation_degrees = Vector3(0, yaw, 0)
	a.position = gp + a.basis.z * float(d["pvx"])
	var gr := int(po["g"])
	var res := float(d.get("res", 0.0))
	if gr == 4:
		a.set_rig(s._fall_rig(a, t, res if absf(res) > 4.0 else 30.0 * sg * p.sgn), 0.0)
		return
	if bool(po["fim"]) or p.st == "fim":
		d["pf"] = minf(1.0, float(d["pf"]) + dt * 2.2)
	var f := smoothstep(0.0, 1.0, float(d["pf"]))
	var x := clampf(float(po["x"]), -1.1, 1.1) * (1.0 - f)
	var sq := 0.66 * (1.0 - smoothstep(0.0, 0.5, t)) + 0.24 * absf(x)
	var roda := 60.0 * sin(t * 14.0) * clampf(absf(x) * 1.8, 0.0, 1.0)
	var r := s._stand(a, sq * (1.0 - f), {"al": Vector3(lerpf(78.0 + roda, 172.0, f), lerpf(26.0, 14.0, f), 0), "ar": Vector3(lerpf(78.0 - roda, 172.0, f), lerpf(26.0, 14.0, f), 0), "el": lerpf(14.0, 4.0, f), "er": lerpf(14.0, 4.0, f), "head": Vector3(-8.0 * f, 0, 0)})
	if gr == 3:
		var dn := smoothstep(0.0, 0.2, t) * (1.0 - smoothstep(0.62, 1.1, t))
		r = s._stand(a, maxf(0.6 * (1.0 - smoothstep(0.0, 0.9, t)), dn), {"al": Vector3(lerpf(lerpf(80, 48, dn), 172, f), 12, 0), "ar": Vector3(lerpf(lerpf(80, 48, dn), 172, f), 12, 0), "el": 5.0, "er": 5.0})
		r["spine"] = Vector3(22 + 50 * dn, 0, 0) * (1.0 - f)
	var ps := float(d["pst"])
	if ps < 0.5:
		var k := sin(clampf(ps / 0.42, 0.0, 1.0) * PI) * (30.0 if int(d.get("pgr", 1)) >= 2 else 18.0)
		var perna := "l" if int(d["pp"]) % 2 == 1 else "r"
		r["t" + perna] = (r["t" + perna] as Vector3) + Vector3(k * sg * p.sgn, 0, 0)
		r["k" + perna] = float(r["k" + perna]) + absf(k) * 1.3
	var toque := 1.0 - smoothstep(0.0, 0.26, t)
	var incl := clampf(res, -55.0, 55.0) * toque + x * 27.0 * sg * (1.0 - toque)
	r["rot"] = Vector3(incl, 0, 0)
	# a sola continua no chão enquanto o corpo inclina
	var hy := (r["hip"] as Vector3).y
	r["hip"] = Vector3(0, hy * cos(deg_to_rad(incl)), hy * sin(deg_to_rad(incl)))
	a.set_rig(r, 0.0)


## Corpo inteiro a partir dos ombros: S = meio dos ombros, t = direção do tronco (ombro ao quadril), pe e pd = direção de cada
## perna, frente = para onde o peito olha, mao = palmas no mundo.
static func corpo(a: Athlete, S: Vector3, t: Vector3, pe: Vector3, pd: Vector3, frente: Vector3, mao: Array, fecha: Array, blend := 0.03) -> void:
	var u := -t.normalized()
	var n := frente - u * frente.dot(u)
	n = n.normalized() if n.length() > 0.02 else Vector3.UP
	var B := Basis(u.cross(n), u, n)
	var tronco := (((a.gp[Bn.BRACO_E] as Vector3) + (a.gp[Bn.BRACO_D] as Vector3)) * 0.5 - (a.gp[0] as Vector3))
	S = _alcanca(a, S, B, mao)
	a.rotation = Vector3.ZERO
	a.position = S - B * tronco
	var perna := ((a.gp[Bn.CANELA_E] as Vector3) - (a.gp[Bn.COXA_E] as Vector3)).length() + ((a.gp[Bn.PE_E] as Vector3) - (a.gp[Bn.CANELA_E] as Vector3)).length()
	var r := Routine.R({"hip": Vector3.ZERO, "rot": GymDraw.rot_de(B), "spine": Vector3.ZERO, "head": Vector3(-14, 0, 0)})
	for k in 2:
		var dir: Vector3 = (pe if k == 0 else pd).normalized()
		var q: Vector3 = B * ((a.gp[Bn.COXA_E if k == 0 else Bn.COXA_D] as Vector3) - (a.gp[0] as Vector3))
		var nm := "fl" if k == 0 else "fr"
		r[nm] = q + dir * perna * 0.998
		r[nm + "p"] = n if absf(n.dot(dir)) < 0.9 else Vector3.UP
		r[nm + "f"] = dir
	a.set_rig(r, blend)
	var ik := {}
	for k in 2:
		var g: Array = mao[k]
		ik["mao_e" if k == 0 else "mao_d"] = {"pos": (g[0] as Vector3) - a.position, "w": 1.0, "apoio": true, "polo": -n + B.x * (0.5 if k == 0 else -0.5), "dedos": g[1], "palma": g[2]}
	a.ik = ik
	a.grip = fecha
	# a mão manda: sem isto o desvio da pele afastava o punho da coxa e a palma saía do aparelho
	a.firme = true


## O braço não estica: se uma palma apoiada ficaria fora do alcance, o corpo todo chega mais perto. mao[k][3] = 0 no ar.
static func _alcanca(a: Athlete, S: Vector3, B: Basis, mao: Array) -> Vector3:
	var meio := ((a.gp[Bn.BRACO_E] as Vector3) + (a.gp[Bn.BRACO_D] as Vector3)) * 0.5
	var pun: Array[Vector3] = []
	var omb: Array[Vector3] = []
	var lim: Array[float] = []
	for k in 2:
		var g: Array = mao[k]
		var b := Bn.MAO_E if k == 0 else Bn.MAO_D
		var ref := Athlete._basis_from((a.gp[Bn.finger(1 if k == 0 else -1, 2, 0)] as Vector3) - (a.gp[b] as Vector3), Vector3(-1 if k == 0 else 1, 0, 0))
		pun.append((g[0] as Vector3) - (Athlete._basis_from(g[1], g[2]) * ref.transposed()) * a.palm_local(k))
		omb.append(B * ((a.gp[Bn.BRACO_E if k == 0 else Bn.BRACO_D] as Vector3) - meio))
		var l := ((a.gp[Bn.ANTEBRACO_E] as Vector3) - (a.gp[Bn.BRACO_E] as Vector3)).length() + ((a.gp[Bn.MAO_E] as Vector3) - (a.gp[Bn.ANTEBRACO_E] as Vector3)).length()
		lim.append(l * 0.997 + 9.0 * (1.0 - float(g[3]) if g.size() > 3 else 0.0))
	for j in 5:
		for k in 2:
			var v := pun[k] - S - omb[k]
			if v.length() > lim[k]:
				S += v.normalized() * (v.length() - lim[k])
	return S


static func braco(a: Athlete) -> float:
	return ((a.gp[Bn.ANTEBRACO_E] as Vector3) - (a.gp[Bn.BRACO_E] as Vector3)).length() + ((a.gp[Bn.MAO_E] as Vector3) - (a.gp[Bn.ANTEBRACO_E] as Vector3)).length() + a.palm_local(0).length() * 0.55


## Do quadril ao meio dos ombros, em pé.
static func tronco(a: Athlete) -> float:
	return (((a.gp[Bn.BRACO_E] as Vector3) + (a.gp[Bn.BRACO_D] as Vector3)) * 0.5 - (a.gp[0] as Vector3)).length()
