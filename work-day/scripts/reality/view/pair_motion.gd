extends RefCounted
## Interações de duas pessoas. `placement` diz onde cada um fica (distância pelo volume real dos dois
## corpos) e `apply` põe mãos, tronco e cabeça no parceiro por IK, um pouco a cada quadro.
##
## anim.pair = {kind, role: "a"|"b", t: 0..1, w: 0..1, other: animador do parceiro,
##              xf: Transform3D do esqueleto do parceiro para o meu, beat}

const B = preload("res://scripts/actors/human_builder.gd")
const KINDS := ["abraco", "beijo", "aperto_mao", "danca_junto", "consolar", "discussao", "high_five", "maos_dadas", "sussurrar", "beijo_longo", "agarrado", "cara_a_cara", "empurrao", "copo_na_cara", "separar", "cocegas", "cafune", "beijo_rosto", "tapinha", "tapa"]
## Pares em que as mãos (ou bocas) precisam mesmo encostar.
const TOUCH := ["abraco", "beijo", "aperto_mao", "danca_junto", "consolar", "high_five", "maos_dadas", "sussurrar", "beijo_longo", "agarrado"]


static func weight(kind: String, t: float) -> float:
	var a := 0.16
	var b := 0.86
	if kind in ["danca_junto", "maos_dadas", "discussao", "beijo_longo", "agarrado", "cara_a_cara", "separar", "cafune"]:
		a = 0.08
		b = 0.94
	elif kind == "high_five":
		a = 0.3
		b = 0.7
	elif kind in ["empurrao", "copo_na_cara", "tapa"]:
		a = 0.1
		b = 0.88
	return smoothstep(0.0, a, t) * (1.0 - smoothstep(b, 1.0, t))


static func _vg(an: Object, k: String, def: float) -> float:
	return float((an.j.get("vg", {}) as Dictionary).get(k, def * an.H))


## Distância entre os centros dos dois, conforme a grossura de cada um.
static func distance(kind: String, a: Object, b: Object) -> float:
	var chest := _vg(a, "torax", 0.085) + _vg(b, "torax", 0.085)
	var belly := _vg(a, "ventre", 0.08) + _vg(b, "ventre", 0.08)
	var front := maxf(chest, belly)
	match kind:
		"abraco":
			return front + 0.015
		"beijo":
			return front + 0.075
		"danca_junto":
			return front + 0.05
		"beijo_longo":
			return front + 0.045
		"agarrado":
			return front + 0.025
		"cara_a_cara":
			return front + 0.24
		"empurrao":
			return front + 0.40
		"copo_na_cara":
			return front + 0.62
		"separar":
			return _vg(a, "torax", 0.085) + _vg(b, "torax", 0.085) + 0.30
		"tapa", "cocegas":
			return front + 0.24
		"cafune":
			return front + 0.15
		"beijo_rosto":
			return _vg(a, "torax", 0.085) + _vg(b, "largura", 0.11) + 0.10
		"tapinha":
			return _vg(a, "torax", 0.085) + _vg(b, "largura", 0.11) + 0.20
		"aperto_mao":
			return maxf(0.74, front + 0.34) * (a.H + b.H) / 3.4
		"high_five":
			return maxf(0.68, front + 0.30) * (a.H + b.H) / 3.4
		"maos_dadas":
			return _vg(a, "largura", 0.11) + _vg(b, "largura", 0.11) + 0.20
		"consolar":
			return _vg(a, "torax", 0.085) + _vg(b, "largura", 0.11) + 0.21
		"sussurrar":
			return _vg(a, "torax", 0.085) + _vg(b, "largura", 0.11) + 0.115
	return maxf(1.04, front + 0.55)


## Onde fica cada um: {pos, yaw}. pa/pb são os pontos que a simulação mandou.
static func placement(kind: String, role: String, pa: Vector3, ya: float, pb: Vector3, yb: float, a: Object, b: Object) -> Dictionary:
	var d := distance(kind, a, b)
	var mid := (pa + pb) * 0.5
	var dir := pb - pa
	dir.y = 0.0
	if dir.length() < 0.08:
		dir = Vector3(sin(ya), 0, cos(ya))
	dir = dir.normalized()
	match kind:
		"maos_dadas":
			# lado a lado, mesma direção: B à esquerda de A
			var left := Vector3(cos(ya), 0, -sin(ya))
			return {"pos": mid + left * d * (-0.5 if role == "a" else 0.5), "yaw": ya}
		"consolar", "sussurrar", "tapinha", "beijo_rosto":
			# B fica onde está; A chega pelo lado
			if role == "b":
				return {"pos": pb, "yaw": yb}
			var bx := Vector3(cos(yb), 0, -sin(yb))
			var bz := Vector3(sin(yb), 0, cos(yb))
			var side := 1.0 if (pa - pb).dot(bx) >= 0.0 else -1.0
			var ang := 0.62 if kind in ["consolar", "tapinha", "beijo_rosto"] else 0.22
			var at := pb + (bx * side * cos(ang) + bz * sin(ang)) * d
			var to := pb + bz * (0.05 if kind in ["consolar", "tapinha", "beijo_rosto"] else 0.0) - at
			return {"pos": at, "yaw": atan2(to.x, to.z)}
	var yaw := atan2(dir.x, dir.z)
	if role == "a":
		return {"pos": mid - dir * d * 0.5, "yaw": yaw}
	return {"pos": mid + dir * d * 0.5, "yaw": yaw + PI}


## Ponto num osso do parceiro, no meu esqueleto.
static func _their(o: Object, xf: Transform3D, bone: int, local: Vector3) -> Vector3:
	return xf * (o.fk(o._cur_rot, o._cur_root, bone) * local)


## Se o braço não chega em `far` (gente larga, altura diferente), escorrega o alvo até `near`.
static func _within(an: Object, r: Array, root: Vector3, side: int, far: Vector3, near: Vector3) -> Vector3:
	var arm := B.BRACO_E if side == 1 else B.BRACO_D
	var sh: Transform3D = an.fk(r, root, arm)
	var span: float = (an.sk.get_bone_rest(arm + 1).origin as Vector3).length() + (an.sk.get_bone_rest(arm + 2).origin as Vector3).length() + 0.045 * float(an.H)
	var radius := span * 0.92
	var diff := far - sh.origin
	if diff.length_squared() <= radius * radius:
		return far
	var step := near - far
	var l2 := step.length_squared()
	if l2 < 0.0000001: return near
	var proj := -diff.dot(step) / l2
	var chord := radius * radius - (diff + step * proj).length_squared()
	if chord < 0.0:
		# nem assim alcança: a mão para no ar, no meio do caminho, em vez de esticar o braço
		return sh.origin + sh.origin.direction_to(near) * radius
	return far + step * clampf(proj - sqrt(maxf(0.0, chord) / l2), 0.0, 1.0)


static func apply(an: Object, r: Array, root: Vector3, p: String) -> Vector3:
	var d: Dictionary = an.pair
	var o: Object = d.get("other")
	var w := float(d.get("w", 0.0))
	# o par trocou de roupa ou saiu de cena: o esqueleto que o animador dele guardava já não existe
	if o == null or w <= 0.001 or not is_instance_valid(o.sk) or not (o.sk as Node).is_inside_tree():
		return root
	var xf: Transform3D = d["xf"]
	var me_a: bool = str(d.get("role", "a")) == "a"
	var H: float = an.H
	var t: float = an.t
	var tt := float(d.get("t", 0.5))
	var sit: bool = an.seated(p)
	var fwd := xf.origin                     # direção do parceiro no meu corpo
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.BACK
	var taller: float = H - float(o.H)
	if not sit and not an.speed > 0.1:
		# o braço que não participa descansa (o relógio e os braços cruzados da pose de base somem)
		for s: int in [1, -1]:
			var up := B.BRACO_E if s == 1 else B.BRACO_D
			var keep := [r[up - 1], r[up], r[up + 1], r[up + 2]]
			an._arm(r, s, 3, 6, 13)
			r[up] = (keep[1] as Quaternion).slerp(r[up], w)
			r[up + 1] = (keep[2] as Quaternion).slerp(r[up + 1], w)
			r[up + 2] = (keep[3] as Quaternion).slerp(Quaternion.IDENTITY, w)
			r[up - 1] = (keep[0] as Quaternion).slerp(Quaternion.IDENTITY, w)
	match str(d["kind"]):
		"abraco":
			var sync := TAU * tt
			var sway := (1.0 if me_a else -1.0) * 1.55 * sin(2.0 * sync)
			var pat := pow(maxf(0.0, sin((tt - 0.27) * 34.0)), 2.0) * smoothstep(0.28, 0.36, tt) * (1.0 - smoothstep(0.6, 0.71, tt))
			var settle := smoothstep(0.08, 0.31, tt) * (1.0 - smoothstep(0.74, 0.95, tt))
			if not sit:
				var bend := clampf((taller - 0.045) * 0.29, 0.0, 0.081)
				var sink := Vector3(-0.015, -0.009 - bend, 0.013) * (w * settle)
				for s: int in [1, -1]:
					var foot: Transform3D = an.fk(r, root, B.PE_E if s == 1 else B.PE_D)
					an.foot(r, root + sink, s, foot.origin.x, foot.origin.z, 0.0, 0.0, 5.0)
				root += sink
			# cada um põe a cabeça para o próprio lado direito: nunca batem de frente
			r[B.COLUNA] *= an.qx((3.0 + clampf(taller * 45.0, -4.0, 12.0)) * w) * an.qz((3.5 + sway) * w)
			r[B.PEITO] *= an.qx((2.0 + clampf(taller * 30.0, -3.0, 9.0)) * w) * an.qz(2.0 * w)
			r[B.PESCOCO] *= an.qz(6.0 * w) * an.qx(clampf(-taller * 50.0, -12.0, 9.0) * w)
			r[B.CABECA] *= an.qz(8.0 * w) * an.qy(24.0 * w) * an.qx(clampf(-taller * 30.0, -8.0, 5.0) * w)
			an.eyes_shut = maxf(an.eyes_shut, 0.75 * w)
			var bk := _vg(o, "costas", 0.075)
			var over := _their(o, xf, B.PEITO, Vector3(0.041, 0.063 * o.H + 0.011 * pat, -bk - 0.014 - 0.022 * pat))
			var under := _their(o, xf, B.PEITO, Vector3(-0.06, -0.037 * o.H + 0.009 * sin(sync), -bk - 0.014))
			var back := xf.basis * Vector3(0, 0, 1)
			over = _within(an, r, root, -1, over, _their(o, xf, B.OMBRO_E, Vector3(0.064 * o.H, 0.02 * o.H, -0.024)))
			var half := _vg(o, "largura", 0.11)
			var side_back := _their(o, xf, B.PEITO, Vector3(-half, -0.04 * o.H, -0.015))
			var side_front := _their(o, xf, B.PEITO, Vector3(-half * 0.86, 0.001, _vg(o, "torax", 0.085) * 0.67))
			under = _within(an, r, root, 1, under, side_back)
			under = _within(an, r, root, 1, under, side_front)
			var flank := smoothstep(0.0, 0.145, under.distance_to(side_back))
			var side_n := back.lerp(xf.basis.x, 1.0 - flank).normalized()
			an.reach(r, root, -1, over, Vector3(0.75, -0.65, 0.1), back, Vector3(-0.9, 0.35 + clampf(-taller * 2.0, -0.6, 0.4), 0.2), w)
			an.reach(r, root, 1, under, Vector3(-0.85, 0.35, 0.1).lerp(Vector3(0, 0.35, 1), 1.0 - flank), side_n, Vector3(1.0, -0.55, 0.0), w)
			_curl(an, 0.12, 0.12, w)
		"beijo":
			var near := smoothstep(0.18, 0.42, tt) * (1.0 - smoothstep(0.72, 0.9, tt))
			var mouth := _mouth_goal(an, o, xf, me_a)
			an.lip_contact = near * w
			r[B.CABECA] *= an.qz((10.5 + 1.7 * sin(PI * tt)) * w) * an.qx(1.2 * near * w)
			root = _lean_to(an, r, root, mouth, w * near)
			an.eyes_shut = maxf(an.eyes_shut, near)
			var waist := _vg(o, "largura", 0.11)
			var tall_role: bool = me_a if absf(taller) < 0.03 else taller > 0.0
			if tall_role:
				# mãos na cintura de quem é mais baixo
				for s: int in [1, -1]:
					var pt := _their(o, xf, B.COLUNA, Vector3(-s * (waist * 0.90), 0.015 * o.H, 0.004))
					an.reach(r, root, s, pt, Vector3(-0.62 * s, 0.12, 0.78), Vector3(-0.8 * s, 0, -0.55), Vector3(s, -0.7, -0.3), w)
			else:
				# uma mão no rosto, outra no peito
				var hd := _their(o, xf, B.CABECA, Vector3(0.064, -0.012, 0.028))
				an.reach(r, root, -1, hd, Vector3(0.25, 0.85, 0.35), Vector3(1, 0, 0.1), Vector3(-1, -0.7, 0.0), w)
				var ch := _their(o, xf, B.PEITO, Vector3(-0.07, 0.035 * o.H, _vg(o, "torax", 0.085) + 0.002))
				an.reach(r, root, 1, ch, Vector3(-0.3, 0.8, 0.45), Vector3(0, 0, 1), Vector3(1, -0.7, -0.2), w)
			_curl(an, 0.16, 0.16, w)
		"beijo_longo", "agarrado":
			# o beijo respira: aproxima, troca o lado da cabeça, para um instante com as testas juntas e volta
			var cyc := t * (0.62 if str(d["kind"]) == "beijo_longo" else 0.42)
			var tilt := clampf(sin(cyc) * 3.0, -1.0, 1.0)
			var rest := smoothstep(0.55, 0.9, sin(cyc * 0.73 + 1.0)) if str(d["kind"]) == "agarrado" else 0.0
			var on := smoothstep(0.06, 0.16, tt) * (1.0 - smoothstep(0.88, 0.97, tt))
			var near := on * (0.93 + 0.07 * sin(t * 1.9)) * (1.0 - 0.55 * (1.0 - absf(tilt))) * (1.0 - rest)
			var mouth := _mouth_goal(an, o, xf, me_a)
			r[B.CABECA] *= an.qz(13.0 * tilt * w * (1.0 - rest)) * an.qx(3.0 * sin(t * 1.35) * near * w)
			root = _lean_to(an, r, root, mouth - xf.origin.normalized() * Vector3(1, 0, 1) * 0.034 * rest, w * maxf(near, rest * on))
			r[B.CABECA] *= an.qx(11.0 * rest * w)          # testa com testa
			an.eyes_shut = maxf(an.eyes_shut, maxf(near, rest * 0.8))
			an.lip_contact = near * w * (0.82 + 0.18 * cos(t * 2.7))
			an.jaw_open = maxf(an.jaw_open, (1.4 + 1.1 * sin(t * 2.7)) * near * w)
			var sway := 1.8 * sin(t * 0.8)
			r[B.COLUNA] *= an.qz(sway * w * (1.0 if me_a else -1.0))
			var tall_role: bool = me_a if absf(taller) < 0.03 else taller > 0.0
			var bk := _vg(o, "costas", 0.075)
			var back := xf.basis * Vector3(0, 0, 1)
			var slide := 0.030 * sin(t * 0.55)
			if tall_role:
				# um braço nas costas, a outra mão entre o rosto e a nuca
				var pt := _their(o, xf, B.PEITO, Vector3(0.02, (-0.045 + slide) * o.H, -bk - 0.012))
				pt = _within(an, r, root, 1, pt, _their(o, xf, B.COLUNA, Vector3(-_vg(o, "largura", 0.11) - 0.008, 0.04 * o.H, 0.0)))
				an.reach(r, root, 1, pt, Vector3(-0.9, 0.25, 0.1), back, Vector3(1.0, -0.5, 0.0), w)
				var nape := _their(o, xf, B.CABECA, Vector3(0.070, -0.026 + 0.010 * sin(t * 1.1), -0.018))
				an.reach(r, root, -1, nape, Vector3(0.45, 0.72, 0.5), Vector3(1, 0, 0.15), Vector3(-1, -0.7, 0.0), w)
			else:
				# braços em volta do pescoço
				for s: int in [1, -1]:
					var nk := _their(o, xf, B.PESCOCO, Vector3(-0.030 * s, 0.028 * o.H + 0.006 * sin(t * 0.9 + s), -0.062))
					nk = _within(an, r, root, s, nk, _their(o, xf, B.OMBRO_D if s == 1 else B.OMBRO_E, Vector3(-0.055 * s * o.H, 0.034 * o.H, 0.0)))
					an.reach(r, root, s, nk, Vector3(-0.85 * s, 0.25, 0.45), Vector3(0, -0.4, -0.9), Vector3(s, -0.25, 0.1), w)
			_curl(an, 0.2, 0.16, w)
		"cara_a_cara":
			# peito com peito, dedo na cara, ninguém recua
			var mine := sin(t * 0.8 + (0.0 if me_a else PI))
			var lead := smoothstep(-0.2, 0.3, mine)
			var jab := maxf(0.0, sin(t * 6.2)) * lead
			r[B.COLUNA] *= an.qx((7.0 + 5.0 * lead) * w) * an.qy(2.0 * sin(t * 2.3) * w)
			r[B.PEITO] *= an.qx(-5.0 * w)
			r[B.PESCOCO] *= an.qx((9.0 + 4.0 * jab) * w)
			r[B.CABECA] *= an.qx((-11.0 + clampf(-taller * 55.0, -14.0, 10.0)) * w) * an.qz(2.5 * sin(t * 5.1) * lead * w)
			var hand := int(an.style.get("mao", -1))
			var face_at := _their(o, xf, B.CABECA, Vector3(0.0, -0.02, 0.17 - 0.035 * jab))
			var low := Vector3(0.17 * hand, 0.60 * H, 0.16)
			an.reach(r, root, hand, low.lerp(face_at, lead), Vector3(-0.1 * hand, 0.35, 0.95).lerp((face_at - low).normalized(), lead), Vector3(-0.8 * hand, -0.55, 0), Vector3(hand, -0.8, -0.3), w)
			an.Poses.put(an, r, root, -hand, an.Poses.G["solta" if lead < 0.5 else "quadril"], w)
			var pointing := -0.92 * smoothstep(0.35, 0.6, lead) + 0.9 * (1.0 - smoothstep(0.35, 0.6, lead))
			_curl(an, pointing if hand == 1 else 0.9, pointing if hand == -1 else 0.9, w)
			root.z += 0.018 * jab * w
		"empurrao":
			var hit := smoothstep(0.24, 0.36, tt)
			if me_a:
				var wind := smoothstep(0.08, 0.22, tt) * (1.0 - hit)
				var off2 := smoothstep(0.46, 0.7, tt)
				r[B.COLUNA] *= an.qx((-7.0 * wind + 17.0 * hit * (1.0 - off2)) * w)
				r[B.PEITO] *= an.qx((-4.0 * wind + 6.0 * hit * (1.0 - off2)) * w)
				root.z += 0.13 * hit * (1.0 - 0.5 * off2) * w
				for s: int in [1, -1]:
					var chest := _their(o, xf, B.PEITO, Vector3(-0.075 * s, 0.02 * o.H, _vg(o, "torax", 0.085)))
					var cock := Vector3(0.15 * s, 0.70 * H, 0.10)
					an.reach(r, root, s, cock.lerp(chest + Vector3(0, 0, 0.05 * hit), hit), Vector3(-0.1 * s, 0.95, 0.35), Vector3(0, 0.1, 1), Vector3(s, -0.7, -0.4), w * (1.0 - off2))
					an.foot(r, root, s, 0.085 * H * s, 0.17 * hit if s == 1 else -0.14, 0.02 * sin(PI * clampf((tt - 0.2) / 0.2, 0.0, 1.0)) if s == 1 else 0.0, 0.0 if s == 1 else 14.0 * hit)
				_curl(an, 0.05, 0.05, w)
			else:
				var fly := smoothstep(0.30, 0.42, tt)
				var back2 := smoothstep(0.62, 0.86, tt)
				var kn := fly * (1.0 - back2)
				r[B.COLUNA] *= an.qx((-19.0 * kn) * w)
				r[B.PEITO] *= an.qx(9.0 * kn * w)
				r[B.CABECA] *= an.qx(15.0 * sin(PI * clampf((tt - 0.30) / 0.16, 0.0, 1.0)) * w)
				root.z -= 0.34 * fly * (1.0 - 0.45 * back2) * w
				root.y -= 0.035 * kn * w
				for s: int in [1, -1]:
					# dois passos de tropeço para não cair
					var st := sin(PI * clampf((tt - 0.30 - (0.0 if s == 1 else 0.09)) / 0.14, 0.0, 1.0))
					an.foot(r, root, s, 0.10 * H * s, root.z + (-0.10 if s == 1 else 0.06) * kn, 0.06 * st, -10.0 * st)
					an.Poses.put(an, r, root, s, an.Poses.G["cima" if s == 1 else "aberta"], kn * w, Vector3(0.10, -0.12, 0.05) * H * 0.6)
				an.eyes_shut = maxf(an.eyes_shut, 0.7 * sin(PI * clampf((tt - 0.28) / 0.14, 0.0, 1.0)))
		"copo_na_cara":
			if me_a:
				var sw := smoothstep(0.22, 0.34, tt)
				var after2 := smoothstep(0.5, 0.72, tt)
				var hand := int(an.style.get("mao", -1))
				var from := Vector3(0.20 * hand, 0.62 * H, 0.05)
				var to := Vector3(-0.02 * hand, 0.84 * H, 0.42)
				var at := from.lerp(to, sw).lerp(Vector3(0.20 * hand, 0.46 * H, 0.06), after2)
				at.y += 0.05 * sin(PI * sw)
				r[B.PEITO] *= an.qy((-16.0 * (1.0 - sw) + 20.0 * sw * (1.0 - after2)) * hand * w)
				r[B.COLUNA] *= an.qx(8.0 * sw * (1.0 - after2) * w)
				an.reach(r, root, hand, at, Vector3(-0.4 * hand, 0.25, 0.9), Vector3(-hand, 0, 0.1), Vector3(hand, -0.7, -0.3), w)
				_curl(an, 0.62 if hand == 1 else 0.3, 0.62 if hand == -1 else 0.3, w)
				an.items.append(["copo", hand])
			else:
				var hit := smoothstep(0.32, 0.38, tt)
				var wipe := smoothstep(0.50, 0.62, tt) * (1.0 - smoothstep(0.84, 0.95, tt))
				r[B.COLUNA] *= an.qx(-11.0 * hit * (1.0 - wipe) * w)
				r[B.CABECA] *= an.qx((-13.0 * hit * (1.0 - wipe) + 9.0 * wipe) * w) * an.qy(16.0 * hit * (1.0 - wipe) * w)
				an.eyes_shut = maxf(an.eyes_shut, hit * (1.0 - smoothstep(0.8, 0.95, tt)))
				an.jaw_open = maxf(an.jaw_open, 9.0 * hit * (1.0 - wipe))
				for s: int in [1, -1]:
					an.Poses.put(an, r, root, s, an.Poses.G["pare"], hit * (1.0 - wipe) * 0.8 * w)
				an.Poses._hands_face(an, r, root, 1, wipe * w)
				an.Poses._hands_face(an, r, root, -1, wipe * w)
		"separar":
			var tug := sin(t * 3.1) * 0.5 + 0.5
			if me_a:
				# corpo no meio, uma mão no peito, outra no ombro, conduzindo para fora
				r[B.COLUNA] *= an.qx(8.0 * w) * an.qz(2.0 * sin(t * 1.7) * w)
				r[B.CABECA] *= an.qx(-3.0 * w) * an.qz(4.0 * w)
				var chest := _their(o, xf, B.PEITO, Vector3(0.045, 0.015 * o.H, _vg(o, "torax", 0.085) + 0.004))
				var sh := _their(o, xf, B.OMBRO_D, Vector3(-0.085 * o.H, 0.018 * o.H, 0.035))
				sh = _within(an, r, root, 1, sh, _their(o, xf, B.PEITO, Vector3(-0.055, 0.02 * o.H, _vg(o, "torax", 0.085) + 0.004)))
				an.reach(r, root, -1, chest, Vector3(0.15, 0.9, 0.4), Vector3(0, 0, 1), Vector3(-1, -0.7, -0.2), w)
				an.reach(r, root, 1, sh, Vector3(-0.15, 0.55, 0.85), Vector3(-0.5, -0.4, 0.6), Vector3(1, -0.6, -0.1), w)
				_curl(an, 0.25, 0.08, w)
				root.z += 0.012 * tug * w
			else:
				# força contra as mãos, olha por cima do ombro de quem segura e aponta para o outro
				var yaw := 22.0 * sin(t * 0.7)
				var push := smoothstep(0.35, 0.9, sin(t * 0.9 + 0.6))
				r[B.COLUNA] *= an.qx((5.0 + 7.0 * push * tug) * w)
				r[B.CABECA] *= an.qy(yaw * w) * an.qx(-6.0 * push * w)
				root.z += 0.03 * push * tug * w
				var hand := int(an.style.get("mao", -1))
				var over := Vector3(0.16 * hand, 0.86 * H, 0.46)
				an.reach(r, root, hand, Vector3(0.18 * hand, 0.55 * H, 0.12).lerp(over, push), Vector3(0, 0.15, 1), Vector3(-0.6 * hand, -0.8, 0), Vector3(hand, -0.7, -0.2), w)
				an.Poses.put(an, r, root, -hand, an.Poses.G["aberta"], 0.8 * w)
				_curl(an, -0.9 * push if hand == 1 else 0.3, -0.9 * push if hand == -1 else 0.3, w)
		"aperto_mao":
			var shake := sin(tt * TAU * 4.0) * 0.022 * smoothstep(0.2, 0.32, tt) * (1.0 - smoothstep(0.62, 0.75, tt))
			var y: float = (H + float(o.H)) * 0.5 * 0.585 + shake
			var meet := xf.origin * 0.5 + Vector3(0, 0, 0)
			meet.y = y
			r[B.COLUNA] *= an.qx(5.0 * w)
			r[B.PEITO] *= an.qy(9.0 * w)
			r[B.CABECA] *= an.qx((3.0 + 4.0 * sin(t * 4.0) * (1.0 - tt)) * w)
			an.reach(r, root, -1, meet + Vector3(0.012, 0, -0.012), Vector3(0.12, 0.02, 1), Vector3(1, 0, 0), Vector3(-0.5, -1, -0.4), w)
			_curl(an, 0.24, 0.42, w)
		"high_five":
			var hit := smoothstep(0.3, 0.46, tt)
			var after := smoothstep(0.5, 0.72, tt)
			var y := minf(H, float(o.H)) * 1.02 + absf(taller) * 0.25
			var meet := xf.origin * 0.5
			meet.y = y
			var cock := meet * Vector3(1, 1, 0.25) + Vector3(-0.17, -0.03, -0.02)
			var at := cock.lerp(meet + Vector3(-0.01, 0, 0), hit).lerp(meet + Vector3(-0.08, -0.22, -0.10), after)
			r[B.PEITO] *= an.qy((-10.0 * (1.0 - hit) + 14.0 * hit) * w)
			r[B.COLUNA] *= an.qx(4.0 * hit * w)
			an.reach(r, root, -1, at, Vector3(0.02, 1, 0.12), Vector3(0, 0, 1), Vector3(-1, -0.7, 0.0), w, hit > 0.98 and after < 0.02)
			_curl(an, 0.3, 0.03, w)
		"maos_dadas":
			var s := 1 if me_a else -1           # B está à esquerda de A
			var sw: float = 0.028 * sin(tt * TAU * 3.0) if an.speed < 0.1 else 0.045 * sin(an._phase * TAU if me_a else o._phase * TAU)
			var meet := xf.origin * 0.5
			meet.y = maxf((H + float(o.H)) * 0.5 * 0.455, maxf(H, float(o.H)) * 0.448)
			meet.z += sw
			an.reach(r, root, s, meet + Vector3(-0.010 * s, 0, 0.010 * s), Vector3(0.22 * s, -1, 0.22), Vector3(0.75 * s, 0, 0.6 if me_a else -0.6), Vector3(0.5 * s, -0.2, -1), w)
			_curl(an, 0.46 if me_a else 0.24, 0.24 if me_a else 0.46, w)
			if an.speed < 0.1:
				r[B.CABECA] *= an.qy(17.0 * s * maxf(0.0, sin(t * 0.7)) * w)
		"danca_junto":
			root = _dance(an, o, xf, r, root, me_a, float(d.get("beat", 0.0)), w)
		"consolar":
			if me_a:
				r[B.COLUNA] *= an.qx((9.0 + (14.0 if o.seated(o.pose) and not sit else 0.0)) * w)
				r[B.CABECA] *= an.qx(5.0 * w) * an.qz(6.0 * w)
				var rub := 0.022 * sin(t * 2.4)
				# mão de trás nas costas ou no ombro mais longe, a outra no braço de perto
				var side := 1 if fwd.dot(xf.basis * Vector3(1, 0, 0)) < 0.0 else -1       # lado do B em que estou
				var bx := (xf.basis * Vector3(0, 0, 1)).x
				var rear := -1 if bx > 0.0 else 1      # minha mão do lado das costas dele
				var bk := _vg(o, "costas", 0.075)
				var pt := _their(o, xf, B.PEITO, Vector3(0.028 * side, 0.055 * o.H + rub, -bk - 0.004))
				pt = _within(an, r, root, rear, pt, _their(o, xf, B.OMBRO_E if side == 1 else B.OMBRO_D, Vector3(0.075 * o.H * side, 0.035 * o.H, -0.02)))
				an.reach(r, root, rear, pt, fwd + Vector3(0, 0.25, 0), xf.basis * Vector3(0, 0, 1), Vector3(rear, -0.45, 0.0), w)
				var arm := B.BRACO_E if side == 1 else B.BRACO_D
				var up := _their(o, xf, arm, Vector3(0.050 * side, -0.075 * o.H, 0.012))
				an.reach(r, root, -rear, up, fwd * 0.5 + Vector3(0.6 * rear, 0.45, 0), fwd, Vector3(-rear, -0.9, -0.1), w)
				_curl(an, 0.18, 0.18, w)
			else:
				an.cry = maxf(an.cry, 0.7 * w)
				r[B.COLUNA] *= an.qx(9.0 * w)
				r[B.PEITO] *= an.qx(6.0 * w)
				r[B.CABECA] *= an.qx(13.0 * w)
				an.Poses._hands_face(an, r, root, 1 if an._var < 0.5 else -1, w)
		"sussurrar":
			if me_a:
				var side := 1.0 if (xf.affine_inverse() * Vector3.ZERO).x > 0.0 else -1.0
				var ear := _their(o, xf, B.CABECA, Vector3(0.085 * side, 0.02, 0.022))
				var goal := ear - fwd * 0.055 + Vector3(0, -0.01, 0)
				root = _lean_to(an, r, root, goal, w)
				var m: Vector3 = an.mouth_at(r, root)
				# mão em concha entre a boca e o resto da casa (lado da frente do ouvinte)
				var front := xf.basis * Vector3(0, 0, 1)
				var s := 1 if front.x > 0.0 else -1
				an.reach(r, root, s, m + front * 0.055 + fwd * 0.012, Vector3(0, 0.75, 0) + fwd * 0.65, -front, Vector3(s, -0.8, -0.1), w)
				_curl(an, 0.2, 0.2, w)
				an.jaw_open = maxf(an.jaw_open, 2.5 + 2.5 * sin(t * 13.0))
			else:
				var s := 1.0 if xf.origin.x > 0.0 else -1.0
				r[B.CABECA] *= an.qz(-9.0 * s * w) * an.qy(-9.0 * s * w)
				r[B.PEITO] *= an.qz(-2.0 * s * w)
		"discussao":
			var mine := sin(t * 0.55 + (0.0 if me_a else PI))
			var lead := smoothstep(-0.25, 0.35, mine) * w
			r[B.COLUNA] *= an.qx((9.0 * lead - 3.0 * (1.0 - lead)) * w)
			r[B.CABECA] *= an.qx(-4.0 * w) * an.qy(8.0 * sin(t * 7.0) * (1.0 - lead) * smoothstep(0.6, 1.0, sin(t * 1.3)) * w)
			if not sit:
				var G: Dictionary = an.Poses.G
				var rest: Array = G[["ombro_opp", "quadril", "aberta"][posmod(int(an.style.get("var", 0)) + int(t / 4.5), 3)]]
				for s: int in [1, -1]:
					an.Poses.put(an, r, root, s, rest, w)
				an.Poses.cycle(an, r, root, [["solta", "aponta"], ["aberta", "aberta"], ["corta", "corta"], ["quadril", "aponta"], ["peito", "aberta"]], 1.35, lead, Vector3(0, 0.045, 0.035))
		"cocegas":
			var wig := sin(t * 17.0)
			if me_a:
				r[B.COLUNA] *= an.qx(13.0 * w) * an.qz(4.0 * sin(t * 2.7) * w)
				r[B.CABECA] *= an.qx(-7.0 * w)
				for s: int in [1, -1]:
					var wv := 0.02 * sin(t * 15.0 + s) * H
					var rib := _their(o, xf, B.COLUNA, Vector3((_vg(o, "largura", 0.11) + 0.010) * -s, 0.075 * o.H + wv, 0.035))
					rib = _within(an, r, root, s, rib, _their(o, xf, B.COLUNA, Vector3(_vg(o, "largura", 0.11) * -0.55 * s, 0.03 * o.H + wv, _vg(o, "torax", 0.085) + 0.012)))
					an.reach(r, root, s, rib, Vector3(-0.2 * s, 0.25, 0.95), Vector3(-s, 0, 0.1), Vector3(s, -0.7, -0.3), w)
				_curl(an, 0.32 + 0.22 * wig, 0.32 - 0.22 * wig, w)
				an.laugh = maxf(an.laugh, 0.45 * w)
			else:
				# encolhe, torce e tenta segurar as mãos do outro
				r[B.COLUNA] *= an.qx(9.0 * w) * an.qz(9.0 * sin(t * 4.1) * w) * an.qy(12.0 * sin(t * 2.9 + 1.0) * w)
				r[B.PEITO] *= an.qx(7.0 * w)
				r[B.CABECA] *= an.qx((-13.0 + 9.0 * sin(t * 3.3)) * w) * an.qz(-8.0 * sin(t * 4.1) * w)
				root.y -= 0.014 * H * w * (1.0 + sin(t * 4.1))
				for s: int in [1, -1]:
					var fa := B.ANTEBRACO_D if s == 1 else B.ANTEBRACO_E
					var grab := _within(an, r, root, s, _their(o, xf, fa, Vector3(0, -0.10 * o.H, 0.045)), _their(o, xf, fa, Vector3(0, -0.14 * o.H, 0.03)))
					an.reach(r, root, s, grab, Vector3(-0.4 * s, -0.2, 0.8), Vector3(0, -1, 0), Vector3(s, -0.8, -0.2), 0.85 * w, false)
				_curl(an, 0.5, 0.5, w)
				an.laugh = maxf(an.laugh, w)
		"cafune":
			var stroke := sin(t * 1.35)
			if me_a:
				r[B.CABECA] *= an.qz(7.0 * w) * an.qx(3.0 * w)
				var near := B.CABECA
				var pt := _their(o, xf, near, Vector3(0.068, 0.085 + 0.030 * stroke, -0.028 - 0.022 * stroke))
				# quem é bem mais baixo passa a mão no rosto e no pescoço em vez do cabelo
				pt = _within(an, r, root, -1, pt, _their(o, xf, near, Vector3(0.078, -0.03, 0.05)))
				pt = _within(an, r, root, -1, pt, _their(o, xf, B.OMBRO_E, Vector3(0.07 * o.H, 0.03 * o.H, 0.04)))
				an.reach(r, root, -1, pt, Vector3(0.25, 0.75, 0.55), Vector3(0.9, -0.2, 0.2), Vector3(-1, -0.6, -0.1), w)
				var arm := _within(an, r, root, 1, _their(o, xf, B.BRACO_D, Vector3(-0.047, -0.075 * o.H, 0.012)), _their(o, xf, B.ANTEBRACO_D, Vector3(-0.03, -0.03 * o.H, 0.03)))
				an.reach(r, root, 1, arm, Vector3(-0.1, 0.5, 0.85), Vector3(-1, 0, 0.1), Vector3(1, -0.8, -0.1), w)
				_curl(an, 0.2, 0.22 + 0.08 * stroke, w)
			else:
				r[B.CABECA] *= an.qz((-10.0 + 1.5 * stroke) * w) * an.qx(6.0 * w)
				r[B.COLUNA] *= an.qx(clampf(taller * 70.0, 0.0, 15.0) * w)        # o mais alto se abaixa para ganhar o carinho
				an.eyes_shut = maxf(an.eyes_shut, 0.85 * w)
				var hold_at := _within(an, r, root, 1, _their(o, xf, B.COLUNA, Vector3(-_vg(o, "largura", 0.11) - 0.008, 0.02 * o.H, 0.03)), _their(o, xf, B.COLUNA, Vector3(-_vg(o, "largura", 0.11) * 0.6, 0.06 * o.H, _vg(o, "torax", 0.085))))
				an.reach(r, root, 1, hold_at, Vector3(-0.1, 0.1, 1), Vector3(-1, 0, 0), Vector3(1, -0.8, -0.2), w)
				_curl(an, 0.2, 0.24, w)
		"beijo_rosto":
			if me_a:
				var side := 1.0 if (xf.affine_inverse() * Vector3.ZERO).x > 0.0 else -1.0
				var near := smoothstep(0.26, 0.42, tt) * (1.0 - smoothstep(0.58, 0.76, tt))
				var cheek := _their(o, xf, B.CABECA, Vector3(0.060 * side, -0.012, 0.052))
				root = _lean_to(an, r, root, cheek - fwd * 0.012, near * w)
				an.eyes_shut = maxf(an.eyes_shut, near)
				var arm := _their(o, xf, B.BRACO_E if side > 0.0 else B.BRACO_D, Vector3(0.046 * side, -0.05 * o.H, 0.012))
				var s := 1 if (xf.basis * Vector3(0, 0, 1)).x > 0.0 else -1
				an.reach(r, root, s, arm, fwd * 0.7 + Vector3(0, 0.6, 0), fwd, Vector3(s, -0.8, -0.1), w)
				_curl(an, 0.2, 0.2, w)
			else:
				var s := 1.0 if xf.origin.x > 0.0 else -1.0
				var near := smoothstep(0.26, 0.42, tt)
				r[B.CABECA] *= an.qz(-7.0 * s * near * w) * an.qx(-3.0 * near * w)
				an.eyes_shut = maxf(an.eyes_shut, 0.7 * near * (1.0 - smoothstep(0.6, 0.8, tt)))
		"tapinha":
			if me_a:
				r[B.COLUNA] *= an.qx(5.0 * w)
				r[B.CABECA] *= an.qz(4.0 * w)
				var side := 1 if fwd.dot(xf.basis * Vector3(1, 0, 0)) < 0.0 else -1
				var rear := -1 if (xf.basis * Vector3(0, 0, 1)).x > 0.0 else 1
				var tap := absf(sin(t * 7.0)) * 0.05 * (1.0 - smoothstep(0.7, 0.8, tt))
				var pt := _their(o, xf, B.PEITO, Vector3(0.030 * side, 0.075 * o.H, -_vg(o, "costas", 0.075) - 0.004 - tap))
				pt = _within(an, r, root, rear, pt, _their(o, xf, B.OMBRO_E if side == 1 else B.OMBRO_D, Vector3(0.075 * o.H * side, 0.035 * o.H + tap, -0.02)))
				an.reach(r, root, rear, pt, fwd + Vector3(0, 0.3, 0), xf.basis * Vector3(0, 0, 1), Vector3(rear, -0.45, 0.0), w)
				_curl(an, 0.14, 0.14, w)
			else:
				var tap := absf(sin(t * 7.0))
				r[B.COLUNA] *= an.qx((3.0 + 1.6 * tap) * w)
				r[B.CABECA] *= an.qx((5.0 - 2.0 * tap) * w)
		"tapa":
			var hit := smoothstep(0.30, 0.38, tt)
			var after := smoothstep(0.46, 0.66, tt)
			if me_a:
				var cheek := _their(o, xf, B.CABECA, Vector3(0.085, -0.02, 0.045))
				var cock := Vector3(-0.42, 0.86 * H, 0.10)
				var past := cheek + Vector3(0.30, -0.06, -0.10)
				var at := cock.lerp(cheek, hit).lerp(past, smoothstep(0.38, 0.47, tt)).lerp(Vector3(-0.17, 0.48 * H, 0.05), after)
				r[B.PEITO] *= an.qy((-20.0 * (1.0 - hit) + 22.0 * hit * (1.0 - after)) * w)
				r[B.COLUNA] *= an.qx(6.0 * hit * (1.0 - after) * w)
				an.reach(r, root, -1, at, Vector3(0.25, 0.8, 0.5).lerp(Vector3(0, -1, 0.1), after), Vector3(1, 0, 0.1), Vector3(-1, -0.5, -0.2), w, false)
				_curl(an, 0.5, 0.05 + 0.2 * after, w)
			else:
				var hold2 := smoothstep(0.46, 0.60, tt)
				r[B.CABECA] *= an.qy(-38.0 * hit * (1.0 - 0.5 * after) * w) * an.qx(8.0 * hit * w)
				r[B.PEITO] *= an.qy(-10.0 * hit * (1.0 - after) * w)
				r[B.COLUNA] *= an.qz(4.0 * hit * (1.0 - after) * w)
				an.eyes_shut = maxf(an.eyes_shut, hit * (1.0 - smoothstep(0.5, 0.62, tt)))
				an.jaw_open = maxf(an.jaw_open, 6.0 * hit)
				var hd: Transform3D = an.fk(r, root, B.CABECA)
				an.reach(r, root, 1, hd * Vector3(0.080, -0.022, 0.030), hd.basis * Vector3(-0.1, 0.9, -0.2), hd.basis * Vector3(-1, 0, 0), Vector3(1, -0.7, 0.2), hold2 * w, false)
				_curl(an, 0.1, 0.3, hold2 * w)
	return root


static func _curl(an: Object, l: float, rr: float, w: float) -> void:
	an.curl = (an.curl as Vector2).lerp(Vector2(l, rr), w)


## Ponto entre as duas bocas, na altura do meio (quem é mais alto se abaixa mais).
static func _mouth_goal(an: Object, o: Object, xf: Transform3D, _me_a: bool) -> Vector3:
	var mine: float = an.mouth_height
	var theirs: float = o.mouth_height + xf.origin.y
	var mid := xf.origin * 0.5
	var rise := minf(0.042, absf(mine - theirs) * 0.25)
	mid.y = minf(mine, theirs) - 0.02 + rise
	return mid - xf.origin.normalized() * Vector3(1, 0, 1) * 0.007


## Dobra coluna, peito e pescoço (só para a frente e para trás) até a boca chegar em `goal`; quem é
## baixo sobe na ponta do pé. A cabeça compensa para o rosto ficar de frente.
static func _lean_to(an: Object, r: Array, root: Vector3, goal: Vector3, w: float) -> Vector3:
	if w <= 0.001:
		return root
	var keep := r.duplicate()
	var tot := [0.0, 0.0, 0.0]
	const LIM := [[-7.0, 34.0], [-6.0, 24.0], [-14.0, 26.0]]
	var bones := [B.COLUNA, B.PEITO, B.PESCOCO]
	for it in 5:
		for n in 3:
			var piv: Transform3D = an.fk(r, root, bones[n])
			var m: Vector3 = an.mouth_at(r, root) - piv.origin
			var g := goal - piv.origin
			var delta := rad_to_deg(wrapf(atan2(g.z, g.y) - atan2(m.z, m.y), -PI, PI)) * 0.6
			var want := clampf(float(tot[n]) + delta, LIM[n][0], LIM[n][1])
			delta = want - float(tot[n])
			tot[n] = want
			r[bones[n]] = (r[bones[n]] as Quaternion) * an.qx(delta)
	# levanta o queixo o bastante para olhar o outro
	var sum: float = float(tot[0]) + float(tot[1]) + float(tot[2])
	r[B.CABECA] = (r[B.CABECA] as Quaternion) * an.qx(-sum * 0.62)
	# acerto final: desloca o corpo de leve, sem tirar os pés do chão
	var err: Vector3 = goal - an.mouth_at(r, root)
	for i: int in bones + [B.CABECA]:
		r[i] = (keep[i] as Quaternion).slerp(r[i], w)
	var push := Vector3(clampf(err.x, -0.05, 0.05), clampf(err.y, -0.265, 0.10), clampf(err.z, -0.07, 0.13)) * w
	if an.seated(an.pose):
		return root + push * Vector3(1, 0.2, 1)
	for s: int in [1, -1]:
		var b := B.PE_E if s == 1 else B.PE_D
		var ft: Transform3D = an.fk(r, root, b)
		var tip := clampf(push.y / (0.10 * an.H), 0.0, 1.0) * 34.0
		an.foot(r, root + push, s, ft.origin.x, ft.origin.z, 0.0, tip, 5.0)
	return root + push


## Dois pra lá, dois pra cá: A conduz (mão direita nas costas, esquerda segurando), B acompanha.
static func _dance(an: Object, o: Object, xf: Transform3D, r: Array, root: Vector3, me_a: bool, beat: float, w: float) -> Vector3:
	var H: float = an.H
	var c := fposmod(beat, 4.0)
	var side := (smoothstep(0.0, 1.0, c) - smoothstep(2.0, 3.0, c)) * 2.0 - 1.0
	var m := 1.0 if me_a else -1.0           # espelhados: o mesmo lado do mundo
	var sub := sin(PI * beat)
	var off := Vector3(side * 0.05 * m, -0.002 - 0.006 * absf(sub), 0.0) * minf(H, float(o.H)) * w
	root = root.lerp(Vector3.ZERO, w) + off
	r[B.RAIZ] = (r[B.RAIZ] as Quaternion).slerp(an.qz(5.0 * sub * m), w)
	r[B.COLUNA] = (r[B.COLUNA] as Quaternion).slerp(an.qz(-4.0 * sub * m) * an.qx(2.0), w)
	for s: int in [1, -1]:
		var ph := fposmod(beat + (0.0 if s * m > 0.0 else 1.0), 2.0)
		var lift := sin(PI * ph) if ph < 1.0 else 0.0
		an.foot(r, root, s, (0.066 * s + side * 0.045 * m) * H, 0.0, 0.012 * H * lift * w, 9.0 * lift * w, 5.0)
	r[B.CABECA] *= an.qy(16.0 * w) * an.qz(4.0 * w)
	var hold := xf.origin * 0.5
	hold.y = (H + float(o.H)) * 0.5 * 0.765 + 0.012 * sub
	hold.x = (0.205 * (H + float(o.H)) * 0.5 + 0.05) * m         # esquerda de A, direita de B
	var back := xf.basis * Vector3(0, 0, 1)
	if me_a:
		an.reach(r, root, 1, hold + Vector3(-0.004, 0, -0.012), Vector3(0.25, 0.75, 0.45), Vector3(-0.1, 0.1, 1), Vector3(1, -1, -0.1), w)
		var pt := _their(o, xf, B.PEITO, Vector3(0.035, -0.06 * o.H, -_vg(o, "costas", 0.075) - 0.012))
		pt = _within(an, r, root, -1, pt, _their(o, xf, B.COLUNA, Vector3(_vg(o, "largura", 0.11) - 0.009, 0.06 * o.H, 0.08)))
		an.reach(r, root, -1, pt, Vector3(0.95, 0.15, 0.1), back, Vector3(-1, -0.45, 0), w)
		_curl(an, 0.4, 0.13, w)
	else:
		an.reach(r, root, -1, hold + Vector3(0.004, 0, -0.012), Vector3(-0.25, 0.75, 0.45), Vector3(0.1, 0.1, 1), Vector3(-1, -1, -0.1), w)
		var sh := _their(o, xf, B.OMBRO_D, Vector3(-0.085 * o.H, 0.030 * o.H, -0.018))
		sh = _within(an, r, root, 1, sh, _their(o, xf, B.BRACO_D, Vector3(-0.045, -0.06 * o.H, 0.02)))
		an.reach(r, root, 1, sh, Vector3(-0.1, 0.35, 0.95), Vector3(0, -0.85, -0.3), Vector3(1, -0.35, 0.0), w)
		_curl(an, 0.16, 0.4, w)
	return root
