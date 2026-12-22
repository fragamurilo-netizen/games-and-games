extends RefCounted
## Mão de verdade: palma emendada no anel do pulso do corpo (sem costura), quatro dedos e o polegar
## com três falanges cada, nós dos dedos, almofadas da palma, unhas e a palma mais clara em pele
## escura. Montada no repouso: mão pendida ao lado da coxa, palma para dentro, polegar para a frente
## e dedos meio dobrados, como a mão solta de verdade.
##
## Eixos locais da mão: A = lado do polegar, Nd = dorso (costas da mão), D = para os dedos.

const Bn = preload("res://scripts/actors/body/bones.gd")
const MO = preload("res://scripts/actors/body/mesh_out.gd")

const M_SKIN := 0
const M_NAIL := 12
const KR := 32      # pontos por anel da palma (o mesmo do anel do pulso do corpo)
const KF := 8       # pontos por anel de dedo

## Dedos (indicador a mínimo): [posição na largura (+ = polegar), altura do nó na palma,
## comprimento (x H), raio na base (x H), abertura (rad, + = para o polegar)]
const FING := [[0.36, 0.965, 0.042, 0.0056, 0.04], [0.12, 1.0, 0.0465, 0.0058, 0.0],
	[-0.13, 0.975, 0.0435, 0.0054, -0.035], [-0.36, 0.905, 0.0345, 0.0047, -0.08]]
## Falanges (fração do comprimento do dedo) e dobra de repouso de cada junta (rad).
const PHAL := [0.47, 0.3, 0.23]
const CURL := [0.2, 0.36, 0.2]
## Anéis da palma (fração entre o pulso e os nós).
const PALM_T := [0.15, 0.33, 0.52, 0.7, 0.86, 1.0]


## Medidas e eixos da mão de um lado (s = 1 esquerda, -1 direita).
static func frame(j: Dictionary, g: Array, s: int) -> Dictionary:
	var H: float = j["H"]
	var mb := Bn.MAO_E if s == 1 else Bn.MAO_D
	var fa := Bn.ANTEBRACO_E if s == 1 else Bn.ANTEBRACO_D
	var wr: Vector3 = g[mb]
	var D: Vector3 = (wr - (g[fa] as Vector3)).normalized()
	var A := (Vector3.BACK - D * D.dot(Vector3.BACK)).normalized()
	var Nd := -D.cross(A) * float(s)
	var fem: float = j["fem"]
	var k: float = float(j["child_w"]) * lerpf(1.0, 0.9, fem) * (1.0 + maxf(float(j["wt"]) - 0.4, 0.0) * 0.3) \
			* (1.0 + (float(j["mu"]) - 0.3) * 0.08)
	var kl := lerpf(1.0, 0.95, fem)
	return {"O": wr, "D": D, "A": A, "Nd": Nd, "H": H, "k": k, "kl": kl,
		"Lp": 0.057 * H * kl, "W": 0.046 * H * k, "htd": 0.0072 * H * k, "htp": 0.0085 * H * k, "s": s}


## Juntas de cada dedo no repouso: f 0 polegar (base, nó, junta da ponta, ponta) e 1..4 os outros
## (nó, meio, junta da ponta, ponta). Também dá o eixo de cada falange para a malha.
static func joints(j: Dictionary, g: Array, s: int) -> Dictionary:
	var fr := frame(j, g, s)
	var O: Vector3 = fr["O"]
	var D: Vector3 = fr["D"]
	var A: Vector3 = fr["A"]
	var Nd: Vector3 = fr["Nd"]
	var H: float = fr["H"]
	var k: float = fr["k"]
	var kl: float = fr["kl"]
	var Lp: float = fr["Lp"]
	var W: float = fr["W"]
	var out: Array = []
	# polegar: base na palma perto do pulso, sai para a frente e para a palma
	var c0 := O + A * (0.26 * W) - Nd * (0.3 * float(fr["htp"])) + D * (0.12 * Lp)
	var dt := (D * 0.86 + A * 0.32 - Nd * 0.4).normalized()
	var c1 := c0 + dt * (0.029 * H * kl)
	var dt2 := (dt + D * 0.2 - A * 0.16 - Nd * 0.1).normalized()
	var c2 := c1 + dt2 * (0.019 * H * kl)
	var dt3 := (dt2 + D * 0.15 - A * 0.12 - Nd * 0.12).normalized()
	var c3 := c2 + dt3 * (0.018 * H * kl)
	out.append({"p": [c0, c1, c2, c3], "d": [dt, dt2, dt3], "r": 0.006 * H * k})
	for fi in 4:
		var f: Array = FING[fi]
		var beta: float = f[4]
		var Df := D * cos(beta) + A * sin(beta)
		var Af := A * cos(beta) - D * sin(beta)
		var L: float = float(f[2]) * H * kl
		var m := O + A * (float(f[0]) * W) + Nd * (0.15 * float(fr["htd"])) + D * (float(f[1]) * Lp - 0.004 * H * k)
		var pts := [m]
		var dirs: Array = []
		var ang := 0.0
		var p := m
		for sg in 3:
			ang += float(CURL[sg]) * (1.0 + 0.15 * float(fi))
			var d := Df * cos(ang) - Nd * sin(ang)
			p = p + d * (L * float(PHAL[sg]))
			pts.append(p)
			dirs.append(d)
		out.append({"p": pts, "d": dirs, "r": float(f[3]) * H * k, "A": Af, "D": Df})
	return {"frame": fr, "f": out}


## Monta a mão no buffer do corpo. `wrist` = anel do pulso do corpo (Cage.row(FAM_A, s, 8.0)).
static func build(o: MO, j: Dictionary, lk: Dictionary, g: Array, s: int, wrist: PackedInt32Array) -> void:
	var J := joints(j, g, s)
	var fr: Dictionary = J["frame"]
	var O: Vector3 = fr["O"]
	var D: Vector3 = fr["D"]
	var A: Vector3 = fr["A"]
	var Nd: Vector3 = fr["Nd"]
	var H: float = fr["H"]
	var k: float = fr["k"]
	var Lp: float = fr["Lp"]
	var W: float = fr["W"]
	var htd: float = fr["htd"]
	var htp: float = fr["htp"]
	var mb := Bn.MAO_E if s == 1 else Bn.MAO_D
	var skin: Color = lk["skin"]
	# palma e sola mais claras em pele escura
	var lum := skin.get_luminance()
	var palm_col := skin.lerp(Color(0.86, 0.66, 0.58), clampf((0.5 - lum) * 1.1, 0.0, 0.5))
	var nail_col := skin.lerp(Color(0.93, 0.78, 0.74), 0.55)
	if lk.get("unha_cor", null) is Color:
		nail_col = lk["unha_cor"]
	var fings: Array = J["f"]
	# --- anel do pulso, na ordem da volta (do polegar pelo dorso)
	var wr := _ordered(o, wrist, O, A, Nd)
	if wr.size() != KR:
		return
	var w2: Array = []
	var wl: Array = []
	for i: int in wr:
		var q := o.verts[i] - O
		w2.append(Vector2(q.dot(A), q.dot(Nd)))
		wl.append(q.dot(D))
	# --- anel dos nós: 16 pontos no dorso (polegar -> mínimo) e 16 na palma (mínimo -> polegar)
	var kn2: Array = []
	var knl: Array = []
	for q in KR:
		var dorsal := q < 16
		var jj := q if dorsal else q - 16
		var a := W * 0.5 - (float(jj) + 0.5) * W / 16.0 if dorsal else -W * 0.5 + (float(jj) + 0.5) * W / 16.0
		var u := absf(2.0 * a / W)
		var prof := pow(maxf(1.0 - pow(u, 3.0), 0.0), 1.0 / 3.0)
		var arch := _arch(a / W)
		var n: float
		var l: float
		if dorsal:
			n = htd * (0.25 + 0.75 * prof)
			# Nós não têm todos a mesma altura: indicador/médio sustentam o arco,
			# mínimo tem cabeça menor e desaparece no perfil da palma.
			for fi in 4:
				n += (0.0020 - 0.00023 * fi) * H * k * exp(-pow((a / W - float(FING[fi][0])) / 0.063, 2.0))
			l = Lp * arch
		else:
			n = -htp * (0.25 + 0.75 * prof)
			l = Lp * arch + 0.11 * Lp
		kn2.append(Vector2(a, n))
		knl.append(l)
	# --- anéis da palma
	var rows: Array = [wr]
	var row_l: Array = []
	for t: float in PALM_T:
		var row := PackedInt32Array()
		var e := 1.0 - pow(1.0 - t, 2.2)
		for q in KR:
			var p2: Vector2 = (w2[q] as Vector2).lerp(kn2[q], e)
			var l := lerpf(float(wl[q]), float(knl[q]), t)
			var a := p2.x / (W * 0.5)
			if p2.y < 0.0:
				# almofadas: tenar (polegar), hipotenar (mínimo) e a de baixo dos dedos
				var pad := 0.0045 * exp(-pow((a - 0.55) / 0.35, 2.0) - pow((t - 0.3) / 0.22, 2.0)) \
						+ 0.0032 * exp(-pow((a + 0.6) / 0.35, 2.0) - pow((t - 0.42) / 0.3, 2.0)) \
						+ 0.0016 * exp(-pow((t - 0.86) / 0.1, 2.0))
				p2.y -= pad * H * k * smoothstep(0.0, 0.4, -p2.y / htp)
			else:
				# dorso um pouco abaulado no meio
				p2.y += 0.001 * H * k * sin(PI * t) * (1.0 - a * a)
				# Leve arco longitudinal no dorso, sem invadir o pulso ou os dedos.
				var cord := (a + 0.16 * t) / 0.23
				p2.y += 0.00085 * H * k * sin(PI * t) * exp(-cord * cord)
			var pos := O + A * p2.x + Nd * p2.y + D * l
			var bw: Array = [[mb, 1.0]]
			if t >= 0.86:
				var fi := clampi(int((W * 0.5 - p2.x) / (W * 0.25)), 0, 3)
				var w := 0.35 * smoothstep(0.86, 1.0, t)
				bw = [[mb, 1.0 - w], [Bn.finger(s, fi + 1, 0), w]]
			elif p2.y < 0.0 and a > 0.2 and t < 0.75:
				bw = [[mb, 0.6], [Bn.finger(s, 0, 0), 0.4]]
			var col := skin.lerp(palm_col, smoothstep(0.1, 0.9, -p2.y / htp))
			var circ := float(q) / KR * (2.0 * W + 2.0 * htp)
			row.append(o.add(pos, (pos - O - D * l).normalized(), col, M_SKIN, Vector2(circ, -pos.y), bw, true))
		rows.append(row)
		row_l.append(t)
	# quadrados da palma (menos o buraco do polegar: fileiras 1-3, colunas 30, 31 e 0)
	for r in rows.size() - 1:
		var ra: PackedInt32Array = rows[r]
		var rb: PackedInt32Array = rows[r + 1]
		for q in KR:
			var q1 := (q + 1) % KR
			if (r == 1 or r == 2) and (q == 30 or q == 31):
				continue
			_quad(o, ra[q], ra[q1], rb[q1], rb[q], O, D)
	var rk: PackedInt32Array = rows[rows.size() - 1]
	# --- dedos: cada um nasce de 8 pontos do anel dos nós
	for fi in 4:
		var F: Dictionary = fings[fi + 1]
		var base := PackedInt32Array()
		for q in range(4 * fi, 4 * fi + 4):
			base.append(rk[q])
		for q in range(28 - 4 * fi, 32 - 4 * fi):
			base.append(rk[q])
		_finger(o, base, F, Nd, s, fi + 1, skin, palm_col, nail_col, false)
		# membrana entre este dedo e o próximo
		if fi < 3:
			var a0 := rk[4 * fi + 3]
			var a1 := rk[4 * fi + 4]
			var b0 := rk[28 - 4 * fi]
			var b1 := rk[27 - 4 * fi]
			o.tri_n(a0, a1, b1, D)
			o.tri_n(a0, b1, b0, D)
	# --- polegar: sai do buraco entre as fileiras 1 e 3, do lado do polegar
	var r1: PackedInt32Array = rows[1]
	var r2: PackedInt32Array = rows[2]
	var r3: PackedInt32Array = rows[3]
	var hole := PackedInt32Array([r1[30], r1[31], r1[0], r2[0], r3[0], r3[31], r3[30], r2[30]])
	_finger(o, hole, fings[0], Nd, s, 0, skin, palm_col, nail_col, true)


## Altura do nó dos dedos pela posição na largura (arco: o médio mais alto, o mínimo mais baixo).
static func _arch(x: float) -> float:
	var xs := [0.5, 0.36, 0.12, -0.13, -0.36, -0.5]
	var ys := [0.9, float(FING[0][1]), float(FING[1][1]), float(FING[2][1]), float(FING[3][1]), 0.86]
	for i in 5:
		var x0: float = xs[i]
		var x1: float = xs[i + 1]
		if x <= x0 and x >= x1:
			return lerpf(float(ys[i]), float(ys[i + 1]), (x0 - x) / (x0 - x1))
	return float(ys[0]) if x > 0.0 else float(ys[5])


## Anel do pulso ordenado pela volta: começa do lado do polegar e segue pelo dorso.
static func _ordered(o: MO, ring: PackedInt32Array, O: Vector3, A: Vector3, Nd: Vector3) -> PackedInt32Array:
	var n := ring.size()
	if n == 0:
		return ring
	var ang: Array = []
	for i: int in ring:
		var q := o.verts[i] - O
		ang.append(atan2(q.dot(Nd), q.dot(A)))
	var turn := 0.0
	for k in n:
		turn += wrapf(float(ang[(k + 1) % n]) - float(ang[k]), -PI, PI)
	var out := PackedInt32Array()
	var src := ring.duplicate()
	if turn < 0.0:
		src.reverse()
		ang.reverse()
	# começa no primeiro ponto do dorso depois do ângulo zero
	var start := 0
	var best := 1e9
	for k in n:
		var a: float = ang[k]
		if a >= 0.0 and a < best:
			best = a
			start = k
	for k in n:
		out.append(src[(start + k) % n])
	return out


static func _quad(o: MO, a: int, b: int, c: int, d: int, O: Vector3, D: Vector3) -> void:
	var cen := (o.verts[a] + o.verts[b] + o.verts[c] + o.verts[d]) * 0.25
	var ax := O + D * (cen - O).dot(D)
	var n := cen - ax
	o.tri_n(a, b, c, n)
	o.tri_n(a, c, d, n)


## Tubo de um dedo a partir de 8 pontos de base, pelas juntas de `F`, fechado na ponta, com unha.
static func _finger(o: MO, base: PackedInt32Array, F: Dictionary, Nd: Vector3, s: int, fi: int, skin: Color,
		palm_col: Color, nail_col: Color, thumb: bool) -> void:
	var P: Array = F["p"]
	var dirs: Array = F["d"]
	var r0: float = F["r"]
	# centros, eixos e raios de cada anel: [fração no segmento, raio relativo]
	var plan: Array
	if thumb:
		plan = [[0, 0.35, 1.1], [0, 0.7, 1.04], [0, 1.0, 1.04], [1, 0.4, 0.94], [1, 0.75, 0.92], [1, 1.0, 0.95], [2, 0.35, 0.92], [2, 0.7, 0.86], [2, 0.9, 0.7]]
	else:
		plan = [[0, 0.3, 1.0], [0, 0.65, 0.95], [0, 1.0, 0.98], [1, 0.45, 0.88], [1, 1.0, 0.9], [2, 0.35, 0.84], [2, 0.7, 0.8], [2, 0.9, 0.64]]
	var C0 := Vector3.ZERO
	for i: int in base:
		C0 += o.verts[i]
	C0 /= float(base.size())
	if thumb:
		# a base do polegar fica dentro da palma: o eixo começa um pouco para dentro do buraco
		var hn := Vector3.ZERO
		for kk in base.size():
			var a0 := o.verts[base[kk]] - C0
			var a1 := o.verts[base[(kk + 1) % base.size()]] - C0
			hn += a0.cross(a1)
		hn = hn.normalized()
		if hn.dot((P[1] as Vector3) - C0) < 0.0:
			hn = -hn
		C0 -= hn * r0 * 0.5
	var d0: Vector3 = dirs[0]
	var V0 := _dorsal_of(Nd, d0, thumb, F)
	var U0 := d0.cross(V0).normalized()
	# ângulo de cada ponto da base em volta do eixo, e o mesmo em passos iguais
	var phb: Array = []
	for i: int in base:
		var q := o.verts[i] - C0
		phb.append(atan2(q.dot(V0), q.dot(U0)))
	var turn := 0.0
	for kk in KF:
		turn += wrapf(float(phb[(kk + 1) % KF]) - float(phb[kk]), -PI, PI)
	var sg := 1.0 if turn > 0.0 else -1.0
	var cs := 0.0
	var sn := 0.0
	for kk in KF:
		var off := float(phb[kk]) - sg * kk * TAU / KF
		cs += cos(off)
		sn += sin(off)
	var off0 := atan2(sn, cs)
	var prev := base
	var bones_seg := [Bn.finger(s, fi, 0), Bn.finger(s, fi, 1), Bn.finger(s, fi, 2)]
	var arc := 0.0
	var lengths := PackedFloat32Array([(P[0] as Vector3).distance_to(P[1]), (P[1] as Vector3).distance_to(P[2]), (P[2] as Vector3).distance_to(P[3])])
	var nail_rings: Array = []
	for ri in plan.size():
		var pl: Array = plan[ri]
		var seg: int = pl[0]
		var t: float = pl[1]
		var a: Vector3 = P[seg]
		var b: Vector3 = P[seg + 1]
		var C: Vector3
		if thumb and seg == 0:
			C = C0.lerp(b, t)
		else:
			C = a.lerp(b, t)
		var d: Vector3 = dirs[seg]
		# eixo suave nas juntas
		if t >= 0.99 and seg < 2:
			d = (d + (dirs[seg + 1] as Vector3)).normalized()
		var V := _dorsal_of(Nd, d, thumb, F)
		var U := d.cross(V).normalized()
		var r := r0 * float(pl[2])
		arc = t * lengths[seg]
		for previous in seg:
			arc += lengths[previous]
		var w := minf(1.0, float(ri + 1) / 2.0)
		var bw := _finger_w(bones_seg, seg, t)
		var row := PackedInt32Array()
		for kk in KF:
			var pb: float = phb[kk]
			var ph := pb + wrapf(off0 + sg * kk * TAU / KF - pb, -PI, PI) * w
			var sv := sin(ph)
			# Falange distal é mais plana no dorso; a polpa arredonda por baixo.
			# Forma contínua entre os lados, sem degrau na linha da palma.
			var rn := r * (lerpf(0.94, 0.83, smoothstep(-0.8, 0.8, sv)) + (0.055 * maxf(-sv, 0.0) if seg == 2 else 0.0))
			var ra := r * (1.085 if t >= 0.99 and seg < 2 else 1.0)
			if t >= 0.99 and seg < 2:
				rn *= 1.0 + 0.095 * maxf(sv, 0.0)
			var pos := C + U * cos(ph) * ra + V * sv * rn
			var col := skin.lerp(palm_col, smoothstep(0.14, 0.88, -sv))
			# UV de falange (metros), não altura global: a trama não espreme na dobra.
			row.append(o.add(pos, (pos - C).normalized(), col, M_SKIN, Vector2(ph * r0, arc), bw, true))
		for kk in KF:
			var k1 := (kk + 1) % KF
			var cen := (o.verts[prev[kk]] + o.verts[prev[k1]] + o.verts[row[k1]] + o.verts[row[kk]]) * 0.25
			var nrm := cen - C
			o.tri_n(prev[kk], prev[k1], row[k1], nrm)
			o.tri_n(prev[kk], row[k1], row[kk], nrm)
		prev = row
		if seg == 2:
			nail_rings.append(Vector2(t, r))
	# ponta arredondada
	var dl: Vector3 = dirs[2]
	var tip: Vector3 = P[3] - dl * r0 * 0.12
	var ti := o.add(tip, dl, skin, M_SKIN, Vector2(0, -tip.y), [[bones_seg[2], 1.0]], true)
	for kk in KF:
		o.tri_n(prev[kk], prev[(kk + 1) % KF], ti, dl)
	_nail(o, P[2], P[3], dirs[2], _dorsal_of(Nd, dirs[2], thumb, F), nail_rings, bones_seg[2], nail_col)


## Lado da unha de cada dedo (o polegar fica de lado, virado para a frente).
static func _dorsal_of(Nd: Vector3, d: Vector3, thumb: bool, F: Dictionary) -> Vector3:
	var v := Nd
	if thumb:
		var A := d.cross(Nd).normalized()
		v = (Nd * 0.55 - A * 0.8).normalized()
	return (v - d * v.dot(d)).normalized()


static func _finger_w(b: Array, seg: int, t: float) -> Array:
	# perto das juntas os vértices dividem o peso com o osso vizinho
	if seg > 0 and t < 0.2:
		var w := 0.5 + t * 2.5
		return [[b[seg], w], [b[seg - 1], 1.0 - w]]
	if seg < 2 and t > 0.8:
		var w := (t - 0.8) * 2.5
		return [[b[seg], 1.0 - w], [b[seg + 1], w]]
	return [[b[seg], 1.0]]


## Unha acompanha o afunilamento real da falange: a cutícula entra mais no centro e
## as bordas encostam na pele, sem uma lâmina pairando além do dedo.
static func _nail(o: MO, a: Vector3, b: Vector3, d: Vector3, V: Vector3, rings: Array, bone: int, col: Color) -> void:
	var U := d.cross(V).normalized()
	var L := (b - a).length()
	var rows: Array = []
	var nr := 4
	var nc := 5
	for i in nr:
		var v := float(i) / (nr - 1)
		var row := PackedInt32Array()
		for c in nc:
			var u := lerpf(-1.0, 1.0, float(c) / (nc - 1))
			var shoulder := u * u
			var t := lerpf(0.35 + 0.10 * shoulder, 0.90 - 0.04 * shoulder, v)
			var low: Vector2 = rings[0] if t < 0.7 else rings[1]
			var high: Vector2 = rings[1] if t < 0.7 else rings[2]
			var r := lerpf(low.y, high.y, clampf(inverse_lerp(low.x, high.x, t), 0.0, 1.0))
			var C := a + d * (L * t)
			var ph := PI * 0.5 + u * 0.66
			var lift := r * lerpf(0.029, 0.008, shoulder)
			var n := (U * cos(ph) + V * sin(ph)).normalized()
			var p := C + U * cos(ph) * r * 0.96 + V * (sin(ph) * r * 0.839 + lift)
			var nail_color := col.lerp(Color(0.88, 0.82, 0.77), 0.09 * smoothstep(0.81, 1.0, v))
			row.append(o.add(p, n, nail_color, M_NAIL, Vector2(u * r, t * L), [[bone, 1.0]], true))
		rows.append(row)
	for i in nr - 1:
		var ra: PackedInt32Array = rows[i]
		var rb: PackedInt32Array = rows[i + 1]
		for c in nc - 1:
			# A lâmina subpixel não entra no LOD mais distante.
			o.tri_n(ra[c], ra[c + 1], rb[c + 1], V, 1)
			o.tri_n(ra[c], rb[c + 1], rb[c], V, 1)
