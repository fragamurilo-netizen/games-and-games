class_name GymRitCena
extends RefCounted
## Desenho e painéis da rítmica com arco, bola e maças. O aparelho segue a simulação de gym_rit.gd (posição, voltas, altura) e
## as mãos vão até ele; quando ele voa, o caminho é o do lançamento, e a ginasta corre para onde ele cai.
## Espaço da atleta: +X esquerda, +Z frente. Palma da mão esquerda olha para -X, da direita para +X.

const Bn := preload("res://scripts/athlete/bones.gd")
const RA := GymRit.RA
const RB := GymRit.RB
const FY := GymRit.FY
const LC := 0.43                   # comprimento da maça


# ------------------------------------------------------------------ peças

static func _pecas(s: Routine, v: Routine.View) -> Array:
	if v.has_meta("pecas"):
		return v.get_meta("pecas")
	var out: Array = []
	for k in (2 if s.kind == "macas" else 1):
		var b := Build.new()
		match s.kind:
			"arco":
				b.color(Color("#ff3f7f"), 0.35).mat("plastico")
				b.ring(Vector3.ZERO, RA, 0.0105, Vector3(0, 0, 1), 56, 8)
				b.color(Color("#ffe27a"), 0.3).mat("plastico")
				for j in 8:
					var pts: Array = []
					for q in 5:
						var an := TAU * (j + 0.09 * q) / 8.0
						pts.append(Vector3(cos(an), sin(an), 0) * RA)
					b.tube(pts, 0.0118, 8)
			"bola":
				b.color(Color("#d3264f"), 0.28).mat("borracha")
				b.ball(Vector3.ZERO, RB, 28)
				b.color(Color("#ffd9e4"), 0.3)
				b.ring(Vector3.ZERO, RB - 0.0008, 0.0022, Vector3(0.3, 1, 0.1).normalized(), 36, 5)
			_:
				# origem na cabeça da maça, corpo para +Y
				b.color(Color("#17b8a8") if k == 0 else Color("#ff8a3d"), 0.32).mat("plastico")
				b.lathe(Vector3.ZERO, [Vector2(0.0, -0.014), Vector2(0.012, -0.008), Vector2(0.015, 0.004), Vector2(0.010, 0.018), Vector2(0.0075, 0.05), Vector2(0.009, 0.16), Vector2(0.017, 0.24), Vector2(0.026, 0.32), Vector2(0.027, 0.36), Vector2(0.021, 0.40), Vector2(0.010, 0.418), Vector2(0.0, 0.421)], 18)
				b.color(Color.WHITE, 0.35)
				b.cyl(Vector3(0, 0.19, 0), Vector3(0, 0.20, 0), 0.0145, 16)
		var n := b.node()
		s.add_child(n)
		out.append(n)
	v.set_meta("pecas", out)
	v.set_meta("giro", [0.0, 0.0])
	return out


static func _aro(n: Node3D, c: Vector3, eixo: Vector3, gira := 0.0) -> void:
	var z := eixo.normalized()
	var x := Vector3.UP.cross(z)
	x = x.normalized() if x.length() > 0.05 else Vector3.RIGHT
	n.transform = Transform3D(Basis(x, z.cross(x), z) * Basis(Vector3(0, 0, 1), gira), c)


static func _maca(n: Node3D, cabeca: Vector3, eixo: Vector3) -> void:
	var y := eixo.normalized()
	var x := y.cross(Vector3(0, 0, 1))
	x = x.normalized() if x.length() > 0.05 else Vector3.RIGHT
	n.transform = Transform3D(Basis(x, y, x.cross(y)), cabeca)


## Palma que olha para cima, com a mão pronta para sustentar a bola.
static func _mao(p: Vector3, k: int, palma := Vector3.UP, dedos := Vector3(0, 0, 1)) -> Dictionary:
	return {"pos": p, "w": 1.0, "palma": palma, "dedos": dedos, "polo": Vector3(0.5 if k == 0 else -0.5, -0.7, -0.4)}


# ------------------------------------------------------------------ corpo

## Corpo do elemento: pivô, arabesque, passos ou parado. u de 0 a 1.
static func _corpo(s: Routine, v: Routine.View, c: String, lv: int, u: float, T: float, novo: bool) -> void:
	var a := v.a
	var d := v.d
	if novo:
		d["yaw0"] = float(d.get("yaw", 45.0))
	match c:
		"pivo":
			var ang := 360.0 * lv * smoothstep(0.06, 0.94, u)
			a.rotation_degrees = Vector3(0, float(d["yaw0"]) + ang, 0)
			a.set_rig(s._spin_rig(a, lv >= 2), 0.2)
		"arab", "arab3":
			if novo:
				var cl := "arabesque" if c == "arab" else "equilibrio"
				a.play(cl, {"blend": 0.25, "loop": false, "speed": Clips.length(cl) / T})
		"onda":
			var w := sin(u * TAU * 1.5)
			a.set_rig(s._stand(a, 0.22 + 0.2 * w, {"spine": Vector3(-14.0 + 22.0 * w, 8.0 * cos(u * TAU), 0), "head": Vector3(-10.0 - 8.0 * w, 0, 0), "al": Vector3(20, 70, 0), "ar": Vector3(80, 25, 0), "el": 10.0, "er": 12.0}), 0.15)
		"passo":
			var w := sin(u * TAU * 2.0)
			a.set_rig(s._stand(a, 0.10 + 0.07 * w, {"spine": Vector3(4, 0, 0), "al": Vector3(25, 62, 0), "ar": Vector3(60, 20, 0), "el": 12.0, "er": 20.0}), 0.15)
		_:
			var w := sin(u * TAU * 2.0)
			a.set_rig(s._stand(a, 0.06 + 0.05 * w, {"hip": Vector3(0, a.hip_h * (1.03 - 0.02 * absf(w)), 0), "alk": 30.0, "ark": 30.0, "spine": Vector3(-6, 0, 0), "al": Vector3(70, 12, 0), "ar": Vector3(70, 12, 0), "el": 25.0, "er": 25.0}), 0.15)


static func desenha(s: Routine, v: Routine.View, dt: float) -> void:
	var p := v.p as GymRit
	var a := v.a
	var d := v.d
	var pc := _pecas(s, v)
	var k := a.hip_h
	a.layers = {}
	a.ik = {}
	var novo := str(d.get("st", "")) != p.st or int(d.get("el", -9)) != p.i
	d["el"] = p.i
	if not d.has("init"):
		d["init"] = 1
		d["yaw"] = 45.0
		a.position = Vector3(-3.0, FY, -3.0)
		a.rotation_degrees = Vector3(0, 45, 0)
	for n: Node3D in pc:
		n.visible = true
	match p.st:
		"ini":
			a.set_rig(s._stand(a, 0.0, {"al": Vector3(20, 75, 0), "ar": Vector3(150, 24, 0), "el": 6.0, "er": 8.0, "tr": Vector3(-22, 8, 0), "ark": 50.0, "head": Vector3(-10, -12, 0)}), 0.3)
			_segura(s, v, pc, dt)
		"prep":
			if novo:
				s._commit(a, d)
				d["yaw_to"] = s._face_space(a, d, 3.6)
				a.play("danca", {"blend": 0.25})
			a.rotation_degrees = Vector3(0, s._yaw_to(d, float(d["yaw_to"]), dt, 6.0), 0)
			_segura(s, v, pc, dt)
		"faz":
			match str(p.e["t"]):
				"rolo": _d_rolo(s, v, p, pc[0])
				"palma": _d_palma(s, v, p, pc[0], novo)
				"quica": _d_quica(s, v, p, pc[0], novo)
				"corda": _d_corda(s, v, p, pc[0], dt)
				"gira": _d_gira(s, v, p, pc[0], novo)
				"moinho": _d_moinho(s, v, p, pc, novo)
				"malab": _d_malab(s, v, p, pc)
		"carga":
			if novo:
				s._commit(a, d)
			var c := minf(p.charge, 1.2)
			a.set_rig(s._stand(a, 0.32 * c, {"al": Vector3(30, 60, 0), "ar": Vector3(-20, 20, 0), "spine": Vector3(12 * c, -16 * c, 0)}), 0.2)
			var ch: bool = p.e.has("chao")
			var m := Vector3(-0.32, k * lerpf(1.05, 0.62, c), lerpf(0.30, -0.12 if not ch else 0.36, c))
			a.ik = {"mao_d": _mao(m, 1, Vector3.UP if s.kind == "bola" else Vector3(1, 0, 0), Vector3(0, 0, 1))}
			if s.kind == "macas":
				a.ik["mao_e"] = _mao(Vector3(0.30, m.y, m.z), 0, Vector3(-1, 0, 0), Vector3(0, 0, 1))
			_segura(s, v, pc, dt)
		"voa":
			_d_voa(s, v, p, pc, novo, dt)
		"perde":
			_d_perde(s, v, p, pc, novo, dt)
		"fim":
			if not d.has("fim"):
				d["fim"] = 1
				s._commit(a, d)
				a.play_keys([[0.0, {"hip": Vector3(0, k, 0), "al": Vector3(30, 20, 0), "ar": Vector3(30, 20, 0), "fl": Vector3(0.09, 0.085, 0), "fr": Vector3(-0.09, 0.085, 0)}],
					[0.9, {"hip": Vector3(0, k * 0.62, -0.05), "spine": Vector3(-14, 25, 0), "head": Vector3(-14, 0, 0), "al": Vector3(60, 60, 0), "ar": Vector3(150, 24, 0), "el": 8.0, "er": 8.0, "fl": Vector3(0.12, 0.085, 0.34), "fr": Vector3(-0.12, 0.14, -0.42), "frf": Vector3(0, -0.7, 0.7)}],
					[6.0, {"hip": Vector3(0, k * 0.60, -0.05), "spine": Vector3(-18, 28, 0), "head": Vector3(-18, 0, 0), "al": Vector3(70, 70, 0), "ar": Vector3(154, 20, 0), "el": 5.0, "er": 5.0, "fl": Vector3(0.12, 0.085, 0.34), "fr": Vector3(-0.12, 0.14, -0.42), "frf": Vector3(0, -0.7, 0.7)}]], {"blend": 0.3})
			_segura(s, v, pc, dt)
		_:
			_segura(s, v, pc, dt)


## Aparelho na mão, sem manejo: arco à frente da mão direita, bola na palma, uma maça em cada mão.
static func _segura(s: Routine, v: Routine.View, pc: Array, dt: float) -> void:
	var a := v.a
	match s.kind:
		"arco":
			var m := a.palm(1)
			var f := a.global_basis.orthonormalized()
			# pende da mão e se afasta do corpo; com a mão alta, fica em volta do braço erguido
			var fora := (f.z * 0.55 - f.x * 0.45 + Vector3.UP * (0.55 if m.y > a.position.y + a.hip_h * 1.2 else -0.10)).normalized()
			var c := m + fora * (RA - 0.005)
			c.y = maxf(c.y, FY + RA + 0.01)
			_aro(pc[0], _suave(v, "aro", c, dt), fora.cross(Vector3.UP).normalized())
			a.grip = [0.3, 0.95]
		"bola":
			var n := (a.bone_xf(Bn.MAO_D).basis.orthonormalized() * Vector3(1, 0, 0))
			var c := a.palm(1) + (n * 0.75 + Vector3.UP * 0.5).normalized() * (RB + 0.012)
			(pc[0] as Node3D).position = _suave(v, "bola", c, dt)
			a.grip = [0.3, 0.30]
		_:
			for q in 2:
				_na_mao(a, pc[q], q)
			a.grip = [0.95, 0.95]


static func _na_mao(a: Athlete, n: Node3D, q: int) -> void:
	var b := a.bone_xf(Bn.MAO_E if q == 0 else Bn.MAO_D).basis.orthonormalized()
	# a cabeça fica na palma e o corpo da maça continua a linha do antebraço, um pouco para fora
	var fore := (a.palm(q) - a.bone_pos(Bn.ANTEBRACO_E if q == 0 else Bn.ANTEBRACO_D)).normalized()
	var ax := (fore + b * Vector3(0, 0, 0.45)).normalized()
	_maca(n, a.palm(q) - ax * 0.02, ax)


## Troca de manejo sem salto: o aparelho persegue o lugar novo.
static func _suave(v: Routine.View, nome: String, c: Vector3, dt: float) -> Vector3:
	var u: Array = v.get_meta("ult", ["", Vector3.ZERO])
	var q: Vector3 = u[1]
	if str(u[0]) == "" or q.distance_to(c) > 1.6:
		q = c
	q = q.lerp(c, 1.0 - exp(-dt * 16.0))
	v.set_meta("ult", [nome, q])
	return q


static func _marca(v: Routine.View, c: Vector3) -> void:
	v.set_meta("ult", ["x", c])


# ------------------------------------------------------------------ manejos

static func _d_rolo(s: Routine, v: Routine.View, p: GymRit, n: Node3D) -> void:
	var a := v.a
	var ida := p.volta % 2 == 0
	var sg := 1.0 if ida else -1.0
	# da mão direita para a esquerda na ida: quem parte está mais alta
	var t := 7.0 + 11.0 * p.incl * sg
	a.set_rig(s._stand(a, 0.05, {"hip": Vector3(0, a.hip_h * 1.02, 0), "alk": 24.0, "ark": 24.0, "spine": Vector3(-9.0 + 6.0 * p.ly, 0, 0), "head": Vector3(-14, 28.0 * (p.sx - 0.5) * -sg, 0),
		"al": Vector3(6, 84.0 - t, 0), "ar": Vector3(6, 84.0 + t, 0), "el": 2.0, "er": 2.0}), 0.10)
	a.grip = [0.05, 0.05]
	var up := Vector3.UP
	var fz := a.global_basis.z.normalized()
	var o1 := a.bone_pos(Bn.BRACO_D)
	var o0 := a.bone_pos(Bn.BRACO_E)
	var pts: Array = [a.palm(1) + up * 0.02, o1 + up * 0.055, (o0 + o1) * 0.5 + up * 0.03, o0 + up * 0.055, a.palm(0) + up * 0.02]
	if not ida:
		pts.reverse()
	var L := 0.0
	for j in 4:
		L += (pts[j + 1] as Vector3).distance_to(pts[j])
	var x := clampf(p.sx, 0.0, 1.0) * L
	var q: Vector3 = pts[4]
	for j in 4:
		var l := (pts[j + 1] as Vector3).distance_to(pts[j])
		if x <= l:
			q = (pts[j] as Vector3).lerp(pts[j + 1], x / l)
			break
		x -= l
	var meio := sin(PI * clampf(p.sx, 0.0, 1.0))
	if s.kind == "arco":
		# o aro passa em pé por trás da cabeça, apoiado nos braços e na nuca
		var ax := (pts[4] as Vector3) - (pts[0] as Vector3)
		var z := ax.cross(up).normalized() * -1.0
		var tomba := Basis(ax.normalized(), 0.42 * p.ly)
		var c := q + tomba * (up * (RA + 0.008)) - fz * (0.13 * meio * meio)
		_aro(n, c, tomba * z, -p.sx * L / RA * sg)
		_marca(v, c)
	else:
		# a bola passa pela frente do peito
		var c := q + (up * (1.0 - 0.45 * meio * meio) + fz * (0.95 * meio * meio + 0.5 * p.ly)).normalized() * (RB + 0.012 + 0.045 * meio * meio)
		n.position = c
		n.basis = Basis(fz, -p.sx * L / RB * sg)
		_marca(v, c)


static func _d_palma(s: Routine, v: Routine.View, p: GymRit, n: Node3D, novo: bool) -> void:
	var a := v.a
	var e := p.e
	var T := float(e["T"])
	var u := clampf(p.tt / T, 0.0, 1.0)
	_corpo(s, v, str(e["c"]), int(e.get("v", 1)), u, T, novo)
	var k := a.hip_h
	var m := Vector3(-0.30, k + 0.42, 0.40)
	if str(e["c"]) == "pivo":
		m = Vector3(-0.22, k + (0.50 if int(e["v"]) == 1 else 0.88), 0.34 if int(e["v"]) == 1 else 0.16)
	elif str(e["c"]) == "onda":
		m = Vector3(-0.34 + 0.12 * sin(u * TAU), k + 0.30 + 0.22 * sin(u * TAU * 1.5), 0.42)
	var incl := Vector3(p.bp.x * 0.35, 1.0, -p.bp.y * 0.35).normalized()
	if str(e["c"]) in ["arab", "arab3"]:
		# no arabesque o tronco desce: a palma acompanha o ombro
		var o := a.global_transform.affine_inverse() * a.bone_pos(Bn.BRACO_D)
		m = o + Vector3(-0.10, 0.02, 0.50)
	a.ik = {"mao_d": _mao(m, 1, incl, Vector3(0, 0, 1))}
	a.grip = [0.3, 0.12 if p.gt > 0.5 else 0.75]
	var c := a.palm(1) + a.global_basis * (Vector3(-p.bp.x * 0.055, 0, p.bp.y * 0.055)) + Vector3.UP * (RB + 0.014 - 0.02 * p.bp.length_squared())
	n.basis = Basis(Vector3(p.bp.y, 0, p.bp.x + 0.001).normalized(), p.bp.length() * 0.7)
	n.position = c
	_marca(v, c)


static func _d_quica(s: Routine, v: Routine.View, p: GymRit, n: Node3D, novo: bool) -> void:
	var a := v.a
	var k := a.hip_h
	var d := v.d
	if novo:
		d["yaw0"] = float(d.get("yaw", 45.0))
		d["gq"] = 0.0
	var sobe := p.alto and p.bz > 0.3
	if sobe:
		# embaixo do quique alto, uma volta inteira
		d["gq"] = minf(1.0, float(d["gq"]) + 1.0 / 60.0 / 0.85)
	elif float(d["gq"]) > 0.0 and not p.alto:
		d["gq"] = 0.0
	var gira := 360.0 * smoothstep(0.0, 1.0, float(d["gq"]))
	var yaw0 := deg_to_rad(float(d["yaw0"]))
	a.rotation = Vector3(0, yaw0 + deg_to_rad(gira), 0)
	var base := Basis(Vector3.UP, yaw0)
	var c := a.position + base * Vector3(-0.30, p.bz + 0.0, 0.42)
	c.y = a.position.y + maxf(p.bz, RB)
	var esm := 1.0 - 0.18 * smoothstep(2.0, 6.0, absf(p.bvz)) * (1.0 - smoothstep(RB, RB + 0.08, p.bz))
	n.transform = Transform3D(Basis(Vector3.RIGHT, p.T * 2.0).scaled(Vector3(1.0 / sqrt(esm), esm, 1.0 / sqrt(esm))), c)
	_marca(v, c)
	if gira > 4.0 and gira < 356.0:
		a.set_rig(s._spin_rig(a, false), 0.12)
		a.grip = [0.3, 0.2]
		return
	var perto := clampf((p.bz + RB - 0.62) / 0.4, 0.0, 1.0)
	a.set_rig(s._stand(a, 0.16 + 0.16 * (1.0 - perto), {"spine": Vector3(14, 0, 0), "head": Vector3(12, -6, 0), "al": Vector3(20, 66, 0), "ar": Vector3(55, 14, 0), "el": 10.0, "er": 40.0, "tl": Vector3(26, 5, 0)}), 0.12)
	# a palma desce com a bola e espera por ela na altura do quadril
	var my := clampf(p.bz + RB + 0.012, k * 0.92, HM_MAX * k)
	a.ik = {"mao_d": _mao(Vector3(-0.30, my, 0.42), 1, Vector3.DOWN, Vector3(0, 0, 1))}
	a.grip = [0.3, 0.12]


const HM_MAX := 1.32


static func _d_corda(s: Routine, v: Routine.View, p: GymRit, n: Node3D, dt: float) -> void:
	var a := v.a
	var k := a.hip_h
	var alt := 0.0
	if p.jt >= 0.0:
		alt = 0.5 * 9.8 * p.jt * (GymRit.TJ - p.jt) * 1.25
	var ar := clampf(alt / 0.2, 0.0, 1.0)
	var y := float(v.d.get("yaw", 45.0))
	a.rotation_degrees = Vector3(0, y, 0)
	a.position.y = FY
	# anda um pouco a cada salto, virando para dentro do tablado
	var fw := a.global_basis.z.normalized()
	if maxf(absf(a.position.x + fw.x), absf(a.position.z + fw.z)) < 5.0:
		a.position += fw * 0.7 * dt * (0.4 + ar)
	var r := s._stand(a, 0.22 * (1.0 - ar) if p.jt < 0.0 else 0.0, {"spine": Vector3(6, 0, 0), "head": Vector3(-4, 0, 0)})
	var hip: Vector3 = r["hip"]
	r["hip"] = hip + Vector3(0, alt, 0)
	# no ar, um joelho sobe e a outra perna estica para trás (gazela)
	r["tl"] = Vector3(74.0 * ar, 4, 0)
	r["kl"] = 88.0 * ar + 8.0
	r["tr"] = Vector3(-16.0 * ar, 3, 0)
	r["kr"] = 14.0 * ar + 6.0
	r["alk"] = 45.0 * ar
	r["ark"] = 45.0 * ar
	a.set_rig(r, 0.06)
	# 0 = aro embaixo dos pés; vem de trás, por cima da cabeça, e desce pela frente
	var th := TAU * float(p.ra[0])
	var cen := Vector3(0, k + 0.30 + alt * 0.5, 0.02)
	var dir := Vector3(0, -cos(th), -sin(th) * -1.0)
	var mr := 0.44
	var m := cen + dir * mr
	m.z = maxf(m.z, 0.14 if m.y < k + 0.5 else 0.0)
	var c := m + dir * (RA - 0.02)
	c.y = maxf(c.y, 0.02 + RA * absf(dir.y))
	a.ik = {"mao_e": _mao(m + Vector3(0.17, 0.02, 0), 0, Vector3(-0.4, 0.2, 0.4).normalized(), (dir + Vector3(-0.3, 0, 0)).normalized()), "mao_d": _mao(m + Vector3(-0.17, 0.02, 0), 1, Vector3(0.4, 0.2, 0.4).normalized(), (dir + Vector3(0.3, 0, 0)).normalized())}
	a.grip = [0.95, 0.95]
	var B := a.global_basis
	var wc := a.global_transform * c
	var x := B.x.normalized()
	var yy := (B * -dir).normalized()
	n.transform = Transform3D(Basis(x, yy, x.cross(yy)), wc)
	_marca(v, wc)


static func _d_gira(s: Routine, v: Routine.View, p: GymRit, n: Node3D, novo: bool) -> void:
	var a := v.a
	var e := p.e
	var T := float(e["T"])
	var lv := int(e["v"])
	_corpo(s, v, "pivo", lv, clampf(p.tt / T, 0.0, 1.0), T, novo)
	a.rotation.z = -0.10 * p.lean
	var k := a.hip_h
	var alto := lv >= 2
	var m := Vector3(-0.20, k + 0.92, 0.06) if alto else Vector3(-0.40, k + 0.34, 0.40)
	var th := TAU * float(p.ra[0])
	var dir := Vector3(sin(th), -cos(th), 0) if not alto else Vector3(sin(th), 0.10, -cos(th))
	a.ik = {"mao_d": _mao(m + dir * 0.03, 1, Vector3(0.2, 0.2, 1).normalized() if not alto else Vector3(0.3, 0.6, 0.3).normalized(), Vector3(0, 0.9, 0.4).normalized())}
	a.grip = [0.3, 0.7]
	var g := a.global_basis.orthonormalized()
	var c := a.palm(1) + g * dir.normalized() * (RA - 0.03)
	var eixo := g * (Vector3(0, 0, 1) if not alto else Vector3(0, 1, 0.1).normalized())
	if alto:
		var x := g.x
		n.transform = Transform3D(Basis(x, eixo.cross(x).normalized(), eixo), c)
	else:
		_aro(n, c, eixo, th * 0.2)
	_marca(v, c)


static func _d_moinho(s: Routine, v: Routine.View, p: GymRit, pc: Array, novo: bool) -> void:
	var a := v.a
	var e := p.e
	var T := float(e["T"])
	_corpo(s, v, str(e["c"]), int(e.get("v", 1)), clampf(p.tt / T, 0.0, 1.0), T, novo)
	var k := a.hip_h
	var cen := Vector3(0, k + 0.46, 0.44)
	if str(e["c"]) in ["arab", "arab3"]:
		var inv := a.global_transform.affine_inverse()
		cen = (inv * a.bone_pos(Bn.BRACO_D) + inv * a.bone_pos(Bn.BRACO_E)) * 0.5 + Vector3(0, 0.0, 0.46)
	var g := a.global_basis.orthonormalized()
	for q in 2:
		var th := TAU * float(p.ra[q]) * 1.0
		var sg := 1.0 if q == 0 else -1.0
		# os punhos se cruzam: quem está em cima passa à frente
		var m := cen + Vector3(sg * 0.055 + 0.05 * sin(th) * 1.0, 0.045 * -cos(th), 0.03 * sg)
		a.ik["mao_e" if q == 0 else "mao_d"] = _mao(m, q, Vector3(-sg, 0.1, 0.2).normalized(), Vector3(-sg * 0.25, 0.1, 1).normalized())
		# 0 = maça embaixo; os círculos ficam de frente para o público, inclinados para fora da roupa
		var dir := Vector3(sin(th), -cos(th), 0.42).normalized()
		_maca(pc[q], a.palm(q), g * dir)
	a.grip = [0.9, 0.9]


static func _d_malab(s: Routine, v: Routine.View, p: GymRit, pc: Array) -> void:
	var a := v.a
	var k := a.hip_h
	_corpo(s, v, "passo", 1, fposmod(p.tt * 0.35, 1.0), 1.0, false)
	var g := a.global_basis.orthonormalized()
	for q in 2:
		var m: Dictionary = p.mal[q]
		var T := float(m["T"])
		var t := clampf(float(m["t"]), 0.0, T + 0.25)
		var sg := 1.0 if q == 0 else -1.0
		var alt := 4.9 * t * (T - t)
		# a mão desce um pouco para receber e sobe com o lançamento
		var ph := clampf(minf(t, T - t) / 0.16, 0.0, 1.0)
		var mao := Vector3(sg * 0.25, k + 0.16 + 0.05 * (1.0 - ph) - 0.04 * ph, 0.40)
		a.ik["mao_e" if q == 0 else "mao_d"] = _mao(mao, q, Vector3(-sg * 0.35, 0.9, 0).normalized(), Vector3(0, 0.15, 1).normalized())
		var voltas := 1.0 if T < 1.0 else 2.0
		var th := TAU * voltas * clampf(t / T, 0.0, 1.0) if float(m["t"]) >= 0.0 else 0.0
		var ax0 := Vector3(0, 0.45, 0.9).normalized()
		var ax := Basis(Vector3(1, 0, 0), -th) * ax0
		var base := a.palm(q) if ph < 0.6 else a.global_transform * mao
		# gira em torno do meio da maça, não da cabeça
		var c := base + g * (ax0 * LC * 0.5) + Vector3.UP * maxf(alt, -0.4)
		_maca(pc[q], c - g * ax * (LC * 0.5), g * ax)
		a.grip[q] = 0.9 if ph < 0.35 else 0.3


## Voo do lançamento. O aparelho sobe da mão e cai onde o erro manda; a ginasta gira, rola e corre para lá.
static func _d_voa(s: Routine, v: Routine.View, p: GymRit, pc: Array, novo: bool, dt: float) -> void:
	var a := v.a
	var d := v.d
	var e := p.e
	var k := a.hip_h
	var Tr := float(e["Tr"])
	var u := clampf(p.fl_t / Tr, 0.0, 1.3)
	var rol := int(e["rol"])
	var chao: bool = e.has("chao")
	if novo:
		d["p0"] = (pc[0] as Node3D).position
		d["p1"] = (pc[-1] as Node3D).position
		d["yaw0"] = float(d.get("yaw", 45.0))
		d["rolled"] = 0
		d["offv"] = p.off0
		if rol > 0:
			a.play("rolamento", {"blend": 0.12, "loop": false, "speed": Clips.length("rolamento") * rol / (Tr * 0.52), "root": true})
		elif str(e.get("c", "")) == "estrela":
			a.play("estrela", {"blend": 0.12, "loop": false, "speed": Clips.length("estrela") / (Tr * 0.62), "root": true})
	var g := Basis(Vector3.UP, a.rotation.y)
	# correr para baixo do aparelho muda o lugar do corpo
	var ov: Vector2 = d["offv"]
	if p.off != ov:
		var q := p.off - ov
		a.position -= g * Vector3(-q.x, 0, q.y)
		a.position.x = clampf(a.position.x, -6.2, 6.2)
		a.position.z = clampf(a.position.z, -6.2, 6.2)
		d["offv"] = p.off
	var clipando := a.mode == 0 and a.clip in ["rolamento", "estrela"]
	if clipando and a.is_done():
		s._commit(a, d)
		d["rolled"] = int(d["rolled"]) + 1
		if int(d["rolled"]) < rol:
			d["yaw"] = float(d["yaw"]) + 180.0
			a.rotation_degrees = Vector3(0, float(d["yaw"]), 0)
			a.play("rolamento", {"blend": 0.1, "loop": false, "speed": Clips.length("rolamento") * rol / (Tr * 0.52), "root": true})
		else:
			a.play("parado", {"blend": 0.15})
			clipando = false
	var pega := u > 0.72 and not clipando
	if not clipando:
		if rol == 0 and not chao and u < 0.72:
			a.rotation_degrees = Vector3(0, float(d["yaw0"]) + 360.0 * smoothstep(0.08, 0.68, u), 0)
			a.set_rig(s._spin_rig(a, false), 0.15)
		elif p.off.distance_to(p.off0) > 0.15 and p.off.length() > 0.15:
			a.run_at(2.0)
		else:
			a.set_rig(s._stand(a, 0.12 + (0.30 if chao and u > 0.7 else 0.0), {"spine": Vector3(-8 if not chao else 24, 0, 0), "head": Vector3(-26 if not chao else 10, 0, 0), "al": Vector3(130 if not chao else 40, 30, 0), "ar": Vector3(130 if not chao else 40, 24, 0), "el": 15.0, "er": 15.0}), 0.14)
	a.grip = [0.2, 0.2]
	var gb := a.global_basis.orthonormalized()
	var raiz := a.position
	if clipando and a.root_motion:
		var h := a.pose.hip * k
		raiz += a.basis * Vector3(h.x, 0, h.z)
	# lugar da pegada em volta do corpo
	var alvo := raiz + gb * Vector3(-0.28, 0, 0.36) + Vector3(0, k + (0.62 if not chao else -0.32), 0)
	alvo += gb * Vector3(-p.off.x, 0, p.off.y)
	if pega and p.off.length() < 0.6:
		var inv := a.global_transform.affine_inverse()
		var pm := inv * (alvo + Vector3(0, (0.0 if s.kind != "bola" else -RB), 0))
		a.ik = {"mao_d": _mao(pm, 1, Vector3.UP if s.kind == "bola" else Vector3(0.5, 0.6, 0.4).normalized(), Vector3(0, 0.5, 1).normalized())}
		if s.kind == "macas":
			a.ik["mao_e"] = _mao(pm + Vector3(0.56, 0, 0), 0, Vector3(-0.5, 0.6, 0.4).normalized(), Vector3(0, 0.5, 1).normalized())
	for j in pc.size():
		var ini: Vector3 = d["p0" if j == 0 else "p1"]
		if s.kind == "macas":
			ini = d["p1" if j == 0 else "p0"]
		var Tj := Tr if j == 0 else Tr + 0.34
		if s.kind == "macas" and j == 0 and p.pegas > 0:
			# a primeira já está na mão direita
			_na_mao(a, pc[1], 1)
			a.grip[1] = 0.9
			continue
		var uj := p.fl_t / Tj
		var uc := minf(uj, 1.0)
		var fim := alvo + (gb * Vector3(0.56, 0, 0) if j == 1 else Vector3.ZERO)
		var n: Node3D = pc[j] if s.kind != "macas" else pc[1 - j]
		if chao:
			# arco com efeito: escorrega para longe girando para trás, para e volta rolando
			var chs := 3.4 + 0.5 * Tr
			var fora := chs * sin(PI * pow(uc, 0.8))
			var solo := Vector3(ini.x, 0, ini.z).lerp(Vector3(fim.x, 0, fim.z), uc)
			solo += Basis(Vector3.UP, deg_to_rad(float(d["yaw0"]))) * Vector3(0, 0, 1) * fora
			solo.x = clampf(solo.x, -6.6, 6.6)
			solo.z = clampf(solo.z, -6.6, 6.6)
			var yc := FY + RA + maxf(0.0, (ini.y - FY - RA) * (1.0 - uc * 6.0))
			var pt := Vector3(solo.x, yc + (0.12 * smoothstep(0.93, 1.0, uc)), solo.z)
			_aro(n, pt, Basis(Vector3.UP, deg_to_rad(float(d["yaw0"]))) * Vector3(1, 0, 0.12 * sin(uc * 9.0)), -p.fl_t * 9.0)
			_marca(v, pt)
			continue
		var pos := ini.lerp(fim, uc) + Vector3(0, 0.78 * 9.8 * Tj * Tj / 8.0 * 4.0 * uc * (1.0 - uc), 0)
		if uj > 1.0:
			var tb := (uj - 1.0) * Tj
			pos = fim + Vector3(0, -4.6 * Tj * 0.78 * tb - 4.9 * tb * tb, 0)
			pos.y = maxf(pos.y, FY + 0.03)
		match s.kind:
			"arco":
				# em pé e girando no próprio eixo, abre para cair na mão
				_aro(n, pos + Vector3(0, (RA - 0.02) * smoothstep(0.7, 1.0, uc), 0), gb.z.rotated(Vector3.UP, 0.5 * sin(p.fl_t * 3.0)), -p.fl_t * 11.0)
			"bola":
				n.position = pos + Vector3(0, 0.012, 0)
				n.basis = Basis(gb.x, p.fl_t * 6.0)
			_:
				var ax := Basis(gb.x, -TAU * roundf(Tj * 1.7) * uc) * (gb.z * 0.8 + Vector3.UP * 0.6).normalized()
				_maca(n, pos - ax * LC * 0.4 * (1.0 - smoothstep(0.85, 1.0, uc)), ax)
		_marca(v, pos)


static func _d_perde(s: Routine, v: Routine.View, p: GymRit, pc: Array, novo: bool, dt: float) -> void:
	var a := v.a
	var d := v.d
	var q := 0
	if s.kind == "macas":
		q = int(p.e.get("mao_p", 1))
	var n: Node3D = pc[q]
	if novo:
		s._commit(a, d)
		var c := n.position
		var fora := Vector3(c.x - a.position.x, 0, c.z - a.position.z)
		fora = fora.normalized() if fora.length() > 0.15 else a.basis.z
		var alvo := a.position + fora * (0.55 + p.pd)
		d["fpos"] = Vector3(clampf(alvo.x, -6.6, 6.6), FY, clampf(alvo.z, -6.6, 6.6))
		d["from"] = a.position
		d["cai0"] = c
		d["yaw1"] = float(d.get("yaw", 45.0))
	var fp: Vector3 = d["fpos"]
	var fr: Vector3 = d["from"]
	var T := 1.5 + 0.55 * p.pd
	var anda := T - 1.1
	var ate := fp - (fp - fr).normalized() * 0.42
	ate.y = fr.y
	if p.tt < 0.4:
		if a.clip != "parado" or a.mode != 0:
			a.play("parado", {"blend": 0.2})
	elif p.tt < anda + 0.3:
		a.position = fr.lerp(ate, smoothstep(0.4, anda + 0.3, p.tt))
		d["yaw"] = rad_to_deg(atan2(fp.x - fr.x, fp.z - fr.z))
		a.rotation_degrees = Vector3(0, s._yaw_to(d, float(d["yaw"]), dt, 10.0), 0)
		a.run_at(1.7 + p.pd * 0.5)
	elif a.clip != "pegar" or a.mode != 0:
		a.play("pegar", {"blend": 0.15, "loop": false})
	if p.tt > T - 0.35:
		_segura(s, v, pc, dt)
		return
	# cai, quica e rola até parar
	var u := clampf(p.tt / 0.9, 0.0, 1.0)
	var c0: Vector3 = d["cai0"]
	var r := {"arco": RA, "bola": RB}.get(s.kind, 0.03) as float
	var t0 := sqrt(maxf(0.01, c0.y - FY - r) / 4.9)
	var y := c0.y - 4.9 * p.tt * p.tt
	if p.tt > t0:
		var tb := p.tt - t0
		y = FY + r + maxf(0.0, 0.32 * absf(sin(tb * 7.0)) * exp(-tb * 3.6))
	var pos := Vector3(lerpf(c0.x, fp.x, smoothstep(0.0, 1.0, u)), y, lerpf(c0.z, fp.z, smoothstep(0.0, 1.0, u)))
	var dir := (fp - Vector3(c0.x, FY, c0.z)).normalized()
	match s.kind:
		"arco":
			# deita girando como moeda
			var deita := smoothstep(0.5, 1.3, p.tt)
			var eixo := (dir.cross(Vector3.UP)).lerp(Vector3.UP, deita * 0.985).normalized()
			pos.y = lerpf(pos.y, FY + 0.015, deita)
			_aro(n, pos, eixo, -p.tt * 6.0 * (1.0 - 0.7 * deita))
		"bola":
			n.position = pos
			n.basis = Basis(dir.cross(Vector3.DOWN).normalized(), u * p.pd / RB)
		_:
			var ax := Basis(Vector3.UP, p.tt * 5.0 * (1.0 - u)) * (dir + Vector3.UP * 0.6 * (1.0 - smoothstep(0.1, 0.5, p.tt))).normalized()
			_maca(n, pos, ax)
			_na_mao(a, pc[1 - q], 1 - q)
			a.grip[1 - q] = 0.9
	_marca(v, pos)


# ------------------------------------------------------------------ painéis

static func painel(s: Routine, h: Hud, p: GymRit) -> void:
	var cx := h.W * 0.5
	var e := p.e
	if p.aviso_t < 1.1 and p.st != "perde":
		h.text(Vector2(cx, h.H - 330), p.aviso, 28, Color(Hud.GOLD, clampf(1.6 - p.aviso_t * 1.5, 0.0, 1.0)), "destaque", 0, 6)
	match p.st:
		"carga":
			var zw := 0.09 * p.margin(0) * float(e["wf"])
			var tz := float(e["tz"])
			h.bar(Rect2(cx - 260, h.H - 150, 520, 22), p.charge / 1.25, Hud.TEAL, Vector2((tz - zw - 0.1) / 1.25, (tz + zw + 0.1) / 1.25), Vector2((tz - zw) / 1.25, (tz + zw) / 1.25), "EFEITO NO ARCO" if e.has("chao") else "FORÇA DO LANÇAMENTO")
			h.hint("Segure {a} e solte no verde: a força decide onde o aparelho cai", h.H - 50, 22)
			return
		"voa":
			_h_voa(h, p, cx)
			return
		"perde":
			h.text(Vector2(cx, h.H - 190), p.aviso, 26, Hud.WHITE, "destaque", 0, 6)
			h.text(Vector2(cx, h.H - 150), "PERDA DO APARELHO  -%s" % Sport.num(0.5 if p.pd < 0.6 else (0.7 if p.pd < 1.7 else 1.0), 1), 30, Hud.CORAL, "destaque", 0, 6)
			return
		"faz":
			pass
		_:
			return
	match str(e["t"]):
		"rolo":
			var mx := 2.0
			h.bar(Rect2(cx - 260, h.H - 150, 520, 22), p.vx / mx, Hud.TEAL, Vector2(0.55 / mx, 1.35 / mx), Vector2(0.75 / mx, 1.15 / mx), "VELOCIDADE DO ROLAMENTO")
			# o corpo visto de frente: onde o aparelho está e para onde está tombando
			var y := h.H - 222.0
			h.rect(Rect2(cx - 230, y - 34, 460, 56), Color(Hud.NAVY, 0.88), 12)
			h.draw_line(Vector2(cx - 205, y), Vector2(cx + 205, y), Color(1, 1, 1, 0.35), 4.0)
			h.draw_circle(Vector2(cx, y - 8), 9, Color(1, 1, 1, 0.45), true, -1, true)
			var px := lerpf(-205.0, 205.0, clampf(p.sx, 0.0, 1.0))
			h.draw_circle(Vector2(cx + px, y + p.ly * 20.0), 12, Hud.GOLD if absf(p.ly) < 0.6 else Hud.CORAL, true, -1, true)
			h.text(Vector2(cx + 262, y - 6), "%d/%d" % [p.volta + 1, int(e["vz"])], 24, Hud.WHITE, "numero")
			h.hint("{right} acelera  {left} freia: sobe até o peito, desce depois dele  ·  {up}{down} equilibra", h.H - 50, 22)
		"palma":
			_h_palma(h, p, cx)
		"quica":
			var f := p.falta_quique()
			if p.seg_t >= 0.0:
				var full := 0.8
				var jan := 0.30 * p.wk * float(e["wf"])
				h.bar(Rect2(cx - 260, h.H - 150, 520, 22), p.seg_t / full, Hud.TEAL, Vector2((0.42 - jan * 0.6) / full, (0.42 + jan * 0.6) / full), Vector2((0.42 - jan * 0.25) / full, (0.42 + jan * 0.25) / full), "QUIQUE ALTO: SOLTE NO VERDE")
			elif not p.pumped:
				h.ring(1.0 - maxf(f, 0.0) / 0.55, absf(f) < 0.10, "a", "PALMA!")
			var qs: Array = e["qs"]
			for j in qs.size():
				var c := Vector2(cx + (j - (qs.size() - 1) * 0.5) * 46.0, h.H - 200)
				h.draw_circle(c, 15 if int(qs[j]) == 1 else 10, Hud.TEAL if j < p.qk else (Hud.GOLD if j == p.qk else Color(1, 1, 1, 0.25)), true, -1, true)
			h.hint("{a} quando a bola parar na palma  ·  no círculo grande, segure para um quique alto", h.H - 50, 22)
		"corda":
			var f := p.falta_aro() - GymRit.TJ * 0.5
			h.ring(1.0 - f / 0.6 if f > -0.12 else 0.0, absf(f) < 0.10, "a", "SALTE!")
			var mx := 2.0
			h.bar(Rect2(cx - 260, h.H - 150, 520, 22), float(p.rw[0]) / mx, Hud.TEAL, Vector2(float(e["lo"]) / mx, float(e["hi"]) / mx), Vector2(-1, -1), "GIRO DO ARCO  ·  %d DE %d" % [mini(p.volta + 1, int(e["vz"])), int(e["vz"])])
			h.hint("{a} salta antes de o aro passar pelos pés  ·  {up}{down} giram mais depressa ou mais devagar", h.H - 50, 22)
		"gira":
			var c := Vector2(cx - 340, h.H - 170)
			_rotor(h, c, 58.0, float(p.ra[0]), absf(wrapf(float(p.ra[0]), -0.5, 0.5)) < 0.12, "a")
			var mx := 3.0
			h.bar(Rect2(cx - 260, h.H - 150, 520, 22), float(p.rw[0]) / mx, Hud.TEAL, Vector2(float(e["lo"]) / mx, float(e["hi"]) / mx), Vector2(-1, -1), "GIRO DO ARCO")
			s._hud_eq(h, p, "EQUILÍBRIO", 232.0)
			h.hint("{a} quando o arco passa embaixo dá embalo  ·  {left}{right} equilibra o pivô", h.H - 50, 22)
		"moinho":
			for q in 2:
				var w := float(p.rw[q])
				var ok := w >= float(e["lo"]) and w <= float(e["hi"])
				_rotor(h, Vector2(cx + (-95.0 if q == 0 else 95.0), h.H - 250), 50.0, float(p.ra[q]), absf(wrapf(float(p.ra[q]), -0.5, 0.5)) < 0.12, "left" if q == 0 else "right", Hud.TEAL if ok else Hud.CORAL)
			var df := p.desencontro()
			h.bar(Rect2(cx - 200, h.H - 150, 400, 18), 0.5 + df, Hud.TEAL if absf(df) < 0.14 else Hud.CORAL, Vector2(0.36, 0.64), Vector2(0.43, 0.57), "ALTERNÂNCIA DAS MAÇAS")
			h.hint("{left} e {right} quando cada maça passa embaixo: cedo adianta o círculo, tarde atrasa", h.H - 50, 22)
		"malab":
			var w := p.janela_malab()
			for q in 2:
				var m: Dictionary = p.mal[q]
				var c := Vector2(cx + (-110.0 if q == 0 else 110.0), h.H - 220)
				var f := float(m["T"]) - float(m["t"])
				var ok := absf(f) < w * 0.45
				h.draw_circle(c, 34, Color(Hud.NAVY, 0.85), true, -1, true)
				h.draw_arc(c, 34.0 + 70.0 * clampf(f / maxf(0.3, float(m["T"])), 0.0, 1.0), 0, TAU, 40, Hud.GOLD if ok else Hud.WHITE, 5.0 if ok else 3.0, true)
				h.arrow(c, "◀" if q == 0 else "▶", 16, Hud.GOLD if ok else Hud.WHITE)
			h.text(Vector2(cx, h.H - 112), "%d/%d" % [p.volta, int(e["vz"])], 30, Hud.WHITE, "numero")
			h.hint("{left} e {right} quando cada maça volta à mão: a pegada cedo joga mais alto, a atrasada mais baixo", h.H - 50, 21)


## Círculo com o ponteiro que anda: 0 = embaixo, a hora de empurrar.
static func _rotor(h: Hud, c: Vector2, r: float, volta: float, on: bool, tecla: String, cor := Hud.TEAL) -> void:
	h.draw_circle(c, r + 10, Color(Hud.NAVY, 0.85), true, -1, true)
	h.draw_arc(c, r, 0, TAU, 48, Color(1, 1, 1, 0.25), 4.0, true)
	h.draw_arc(c, r, PI * 0.5 - TAU * 0.11, PI * 0.5 + TAU * 0.11, 16, Hud.GOLD, 7.0, true)
	var th := TAU * volta
	var pt := c + Vector2(-sin(th), cos(th)) * r
	h.draw_line(c, pt, Color(cor, 0.8), 4.0, true)
	h.draw_circle(pt, 9 if on else 7, Hud.GOLD if on else Hud.WHITE, true, -1, true)
	if tecla == "a":
		h.key(c - Vector2(h.key_w("a", 26.0) * 0.5, 0), "a", 26.0, on)
	else:
		h.arrow(c, "◀" if tecla == "left" else "▶", 14, Hud.GOLD if on else Hud.WHITE)


static func _h_palma(h: Hud, p: GymRit, cx: float) -> void:
	var c := Vector2(cx - 330, h.H - 250)
	var R := 92.0
	h.draw_circle(c, R + 12, Color(Hud.NAVY, 0.86), true, -1, true)
	h.draw_circle(c, R, Color(1, 1, 1, 0.10), true, -1, true)
	h.draw_circle(c, R * 0.34, Color(Hud.TEAL, 0.30), true, -1, true)
	h.draw_arc(c, R, 0, TAU, 48, Hud.CORAL if p.bp.length() > 0.7 else Color(1, 1, 1, 0.5), 4.0, true)
	# o próximo balanço do corpo, avisado antes
	for q: Array in p.emp:
		var f := float(q[0]) - p.tt
		if f > -0.4 and f < 0.6:
			var dir := (q[1] as Vector2).normalized()
			var ad := Vector2(dir.x, -dir.y)
			var al := clampf(1.0 - maxf(f, 0.0) / 0.6, 0.25, 1.0)
			h.draw_line(c - ad * (R + 34), c - ad * (R + 6), Color(Hud.GOLD, al), 9.0, true)
			h.draw_circle(c - ad * (R + 4), 9, Color(Hud.GOLD, al), true, -1, true)
	h.draw_circle(c + Vector2(p.bp.x, -p.bp.y) * R, 19, Hud.GOLD if p.bp.length() < 0.7 else Hud.CORAL, true, -1, true)
	h.text(c + Vector2(0, R + 34), "%s s" % Sport.num(maxf(0.0, float(p.e["T"]) - p.tt), 1), 24, Hud.WHITE, "numero", 0, 5)
	h.hint("{left}{right}{up}{down} inclinam a palma: responda ao balanço do corpo  ·  {a} agarra e perde 0,1", h.H - 50, 22)


static func _h_voa(h: Hud, p: GymRit, cx: float) -> void:
	var e := p.e
	var Tr := float(e["Tr"])
	# radar da pegada: o alvo é a mão, o ponto é onde o aparelho vai cair
	var c := Vector2(cx - 300, h.H - 215)
	var R := 84.0
	var esc := R / 1.9
	h.draw_circle(c, R + 10, Color(Hud.NAVY, 0.86), true, -1, true)
	h.draw_circle(c, 0.5 * esc, Color(Hud.TEAL, 0.35), true, -1, true)
	h.draw_arc(c, 0.5 * esc, 0, TAU, 32, Hud.TEAL, 3.0, true)
	var o := c + Vector2(p.off.x, -p.off.y) * esc
	h.draw_line(c, o, Color(1, 1, 1, 0.35), 3.0, true)
	h.draw_circle(o, 11, Hud.GOLD if p.off.length() < 0.35 else Hud.CORAL, true, -1, true)
	h.text(c + Vector2(0, R + 26), "ONDE CAI", 17, Hud.WHITE, "texto_forte", 0, 4)
	if p.pegas == 0:
		h.ring(1.0 - (Tr - p.fl_t) / 1.1, absf(p.fl_t - Tr) < 0.07, "a", "PEGA!")
	else:
		h.ring(1.0 - (Tr + 0.34 - p.fl_t) / 0.34, absf(p.fl_t - Tr - 0.34) < 0.07, "b", "A OUTRA!")
	h.hint("%s  ·  {a} quando o anel fechar%s" % ["{left}{right}{up}{down} corre para onde cai" if p.livre() else "Rolando: a corrida vem depois", "  ·  {b} na segunda maça" if e.has("duas") else ""], h.H - 50, 22)
