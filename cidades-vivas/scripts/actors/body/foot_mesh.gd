extends RefCounted
## Pé e calçado. O pé nasce do anel do tornozelo do corpo (sem costura): calcanhar, peito do pé,
## arco, bola e cinco dedos com unha, a sola mais clara em pele escura. A forma sai de um campo de
## distância (calcanhar, tálus, meio do pé e bola unidos com suavidade, chão reto) e a grade de
## colunas do tornozelo é projetada nele, então a malha não dobra.
## O calçado é uma casca por cima do mesmo campo, um pouco maior, com biqueira, cortada na boca
## (gola) por pixel. Sola, salto e cor da sola saem no shader (material 16, pela altura de repouso).
##
## Eixos locais: m = para dentro (lado do dedão), y = para cima, f = para a frente.

const Bn = preload("res://scripts/actors/body/bones.gd")
const MO = preload("res://scripts/actors/body/mesh_out.gd")

const M_SKIN := 0
const M_NAIL := 12
const M_SHOE := 16
const CUT := 512
const LACES := 32       # UV.y do material 16
const KC := 40          # colunas (pontos do anel do tornozelo)
const ROWS := 9         # fileiras entre o tornozelo e o anel dos dedos
## Dedos (dedão ao mínimo): [largura relativa, comprimento (x L), raio (x L)]
const TOES := [[0.3, 0.2, 0.05], [0.19, 0.155, 0.031], [0.18, 0.14, 0.029], [0.17, 0.125, 0.027], [0.16, 0.11, 0.026]]
const SOLE_UP := {"tenis": "#f2f0ea", "sapatenis": "#efe9df", "sapato": "#1e1a17", "bota": "#2a241f", "coturno": "#141414",
	"chinelo": "", "sandalia": "#3a2a1f", "sapatilha": "#2b2522", "salto": "#1a1714"}


static func frame(j: Dictionary, g: Array, s: int) -> Dictionary:
	var H: float = j["H"]
	var pb := Bn.PE_E if s == 1 else Bn.PE_D
	var an: Vector3 = g[pb]
	var fem: float = j["fem"]
	var L := H * lerpf(0.151, 0.145, fem) * lerpf(1.05, 1.0, float(j["dev"]))
	# ponta do pé um pouco para fora
	var toe_out := 0.12
	var Fw := Vector3(sin(toe_out) * float(s), 0.0, cos(toe_out))
	var M := Vector3(-float(s), 0.0, 0.0).rotated(Vector3.UP, toe_out * float(s))
	var wk := float(j["child_w"]) * (1.0 + maxf(float(j["wt"]) - 0.45, 0.0) * 0.25)
	return {"G": Vector3(an.x, 0.0, an.z), "Fw": Fw, "M": M, "L": L, "wk": wk, "H": H, "s": s}


## Posição de repouso do osso dos dedos (na bola do pé).
static func toe_joint(j: Dictionary, g: Array, s: int) -> Vector3:
	var fr := frame(j, g, s)
	var L: float = fr["L"]
	return _w(fr, Vector3(0.03 * L, 0.05 * L, 0.45 * L))


static func _w(fr: Dictionary, p: Vector3) -> Vector3:
	return (fr["G"] as Vector3) + (fr["M"] as Vector3) * p.x + Vector3.UP * p.y + (fr["Fw"] as Vector3) * p.z


static func _loc(fr: Dictionary, w: Vector3) -> Vector3:
	var q := w - (fr["G"] as Vector3)
	return Vector3(q.dot(fr["M"]), q.y, q.dot(fr["Fw"]))


static func _ell(p: Vector3, c: Vector3, r: Vector3) -> float:
	var q := (p - c) / r
	return (q.length() - 1.0) * minf(r.x, minf(r.y, r.z))


static func _smin(a: float, b: float, k: float) -> float:
	var h := clampf(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
	return lerpf(b, a, h) - k * h * (1.0 - h)


## Campo de distância do pé (coordenadas locais, em metros). `box` > 0 acrescenta a biqueira do calçado.
static func sdf(p: Vector3, L: float, wk: float, grow: float, box: float) -> float:
	var w := wk
	var d := _ell(p, Vector3(0.0, 0.085 * L, -0.135 * L), Vector3(0.115 * L * w, 0.085 * L, 0.095 * L))       # calcanhar
	d = _smin(d, _ell(p, Vector3(0.0, 0.19 * L, -0.02 * L), Vector3(0.11 * L * w, 0.13 * L, 0.13 * L)), 0.05 * L)  # tálus / tornozelo
	d = _smin(d, _ell(p, Vector3(0.015 * L, 0.085 * L, 0.16 * L), Vector3(0.155 * L * w, 0.09 * L, 0.27 * L)), 0.05 * L)  # meio do pé
	d = _smin(d, _ell(p, Vector3(0.03 * L, 0.055 * L, 0.42 * L), Vector3(0.195 * L * w, 0.06 * L, 0.11 * L)), 0.05 * L)  # bola
	d = _smin(d, _ell(p, Vector3(0.0, 0.34 * L, -0.02 * L), Vector3(0.1 * L * w, 0.22 * L, 0.11 * L)), 0.04 * L)  # canela baixa
	if box > 0.0:
		d = _smin(d, _ell(p, Vector3(0.035 * L, 0.05 * L, 0.6 * L + box), Vector3(0.18 * L * w, 0.055 * L, 0.17 * L)), 0.06 * L)
	d -= grow
	# chão reto (sola)
	return maxf(d, -(p.y + grow * 0.6) + 0.0)


static func _project(p: Vector3, L: float, wk: float, grow: float, box: float, it := 3) -> Vector3:
	var e := 0.0008 * L
	for k in it:
		var d := sdf(p, L, wk, grow, box)
		if absf(d) < 0.0002 * L:
			break
		var gx := sdf(p + Vector3(e, 0, 0), L, wk, grow, box) - d
		var gy := sdf(p + Vector3(0, e, 0), L, wk, grow, box) - d
		var gz := sdf(p + Vector3(0, 0, e), L, wk, grow, box) - d
		var gr := Vector3(gx, gy, gz) / e
		var gl := gr.length_squared()
		if gl < 1e-12:
			break
		p -= gr * (d / gl)
	return p


## Grade do pé: colunas do tornozelo até o anel dos dedos (coordenadas locais). Linha 0 = tornozelo.
static func _grid(fr: Dictionary, ankle_loc: Array, grow: float, box: float) -> Array:
	var L: float = fr["L"]
	var wk: float = fr["wk"]
	var toe := _toe_ring(fr)
	var rows: Array = []
	for r in ROWS + 2:
		var t := float(r) / float(ROWS + 1)
		var row: Array = []
		for q in KC:
			var a: Vector3 = ankle_loc[q]
			var b: Vector3 = toe[q]
			var phi := atan2(a.x, a.z)
			var front := maxf(cos(phi), 0.0)
			var back := maxf(-cos(phi), 0.0)
			# caminho inicial (curva de Bézier) que já passa perto do pé; a projeção acerta a forma
			var c1 := a + Vector3(a.x * 0.6, -a.y * lerpf(0.75, 0.3, front) - 0.02 * L * back, 0.14 * L * front - 0.12 * L * back)
			var c2 := b + Vector3(b.x * 0.15, lerpf(-0.6 * b.y, 0.04 * L, smoothstep(0.03 * L, 0.08 * L, b.y)), -0.3 * L)
			var u := 1.0 - t
			var p := a * (u * u * u) + c1 * (3.0 * u * u * t) + c2 * (3.0 * u * t * t) + b * (t * t * t)
			if r > 0:
				var pp := _project(p, L, wk, grow, box)
				# perto do tornozelo a grade casa com o anel do corpo
				p = p.lerp(pp, smoothstep(0.0, 0.3, t)) if r < ROWS + 1 else pp
				if grow > 0.0 and r < 3:
					p += (p - Vector3(0, p.y, 0)).normalized() * grow * (1.0 - smoothstep(0.0, 0.3, t))
			row.append(p)
		rows.append(row)
	return rows


## Grade do calçado fechado: colunas do tornozelo até um polo na ponta da biqueira, projetadas
## no campo do pé um pouco maior. A última "fileira" devolvida é só o polo.
static func _shoe_grid(fr: Dictionary, ankle_loc: Array, grow: float, box: float) -> Array:
	var L: float = fr["L"]
	var wk: float = fr["wk"]
	var pole := _project(Vector3(0.035 * L, 0.045 * L, 0.9 * L + box), L, wk, grow, box, 8)
	var n := 13
	var rows: Array = []
	for r in n + 1:
		var t := float(r) / float(n + 1)
		var row: Array = []
		for q in KC:
			var a: Vector3 = ankle_loc[q]
			var phi := atan2(a.x, a.z)
			var front := maxf(cos(phi), 0.0)
			var back := maxf(-cos(phi), 0.0)
			var c1 := a + Vector3(a.x * 0.8, -a.y * lerpf(0.8, 0.3, front), 0.16 * L * front - 0.14 * L * back)
			var dirp := Vector3(sin(phi) * 0.16 * L * wk, cos(phi) * 0.07 * L, 0.0)
			var c2 := pole + dirp + Vector3(0.0, 0.0, -0.3 * L)
			var u := 1.0 - t
			var p := a * (u * u * u) + c1 * (3.0 * u * u * t) + c2 * (3.0 * u * t * t) + pole * (t * t * t)
			p.y = maxf(p.y, -0.01 * L)
			if r > 0:
				var pp := _project(p, L, wk, grow, box)
				p = p.lerp(pp, smoothstep(0.0, 0.2, t))
				if t < 0.4:
					p += (p - Vector3(0, p.y, 0.02 * L)).normalized() * grow * 1.4 * (1.0 - smoothstep(0.0, 0.4, t))
			else:
				p += (p - Vector3(0, p.y, 0.02 * L)).normalized() * grow * 1.4
			row.append(p)
		rows.append(row)
	rows.append([pole])
	return rows


## Anel na base dos dedos (40 pontos): 20 no peito do pé (de fora para dentro) e 20 na sola (de dentro para fora).
static func _toe_ring(fr: Dictionary) -> Array:
	var L: float = fr["L"]
	var wk: float = fr["wk"]
	var W := 0.39 * L * wk
	var m0 := -W * 0.5 + 0.03 * L
	var out: Array = []
	out.resize(KC)
	# limites de cada dedo na largura (do dedão, dentro, ao mínimo, fora)
	var edges: Array = [m0 + W]
	for i in 5:
		edges.append(float(edges[i]) - W * float(TOES[i][0]))
	for i in 5:
		var e0: float = edges[i]
		var e1: float = edges[i + 1]
		for kk in 4:
			var m := lerpf(e0, e1, (float(kk) + 0.5) / 4.0)
			var u := (m - m0) / W     # 0 fora, 1 dentro
			var prof := pow(maxf(1.0 - pow(absf(2.0 * u - 1.0), 3.0), 0.0), 1.0 / 3.0)
			var f := lerpf(0.39, 0.5, u) * L
			var yd := (0.035 + 0.075 * prof + 0.012 * u) * L
			# peito do pé: índice 19 - (4i + kk) (de fora para dentro)
			out[19 - (4 * i + kk)] = Vector3(m, yd, f)
			out[20 + 4 * i + kk] = Vector3(m, 0.012 * L * (1.0 - prof), f + 0.05 * L)
	return out


## Pé no corpo (`ob`) e calçado na roupa (`ow`). `ankle` = Cage.row(FAM_L, s, 8.0).
static func build(ob: MO, ow: MO, j: Dictionary, lk: Dictionary, g: Array, s: int, ankle: PackedInt32Array, shoe_only := false) -> void:
	if ankle.size() != KC:
		return
	var fr := frame(j, g, s)
	var L: float = fr["L"]
	var H: float = fr["H"]
	var pb := Bn.PE_E if s == 1 else Bn.PE_D
	var tb := Bn.DEDOS_PE_E if s == 1 else Bn.DEDOS_PE_D
	var shin := Bn.CANELA_E if s == 1 else Bn.CANELA_D
	var shoe: Dictionary = lk.get("shoe", {})
	var form := str(shoe.get("forma", "descalco"))
	var open := form in ["descalco", "chinelo", "sandalia"]
	var skin: Color = lk["skin"]
	var lum := skin.get_luminance()
	var sole_skin := skin.lerp(Color(0.86, 0.68, 0.6), clampf((0.5 - lum) * 1.1, 0.0, 0.5))
	var nail_col := skin.lerp(Color(0.93, 0.8, 0.76), 0.5)
	# anel do tornozelo pela volta: frente, dentro, trás, fora; começa na lateral
	var ring := _ordered(ob, ankle, fr)
	var aloc: Array = []
	for i: int in ring:
		aloc.append(_loc(fr, ob.verts[i]))
	if shoe_only:
		if form != "descalco":
			_shoe(ow, fr, aloc, shoe, form, lk, pb, tb, shin, s)
		return
	var grid := _grid(fr, aloc, 0.0, 0.0)
	# --- pé nu
	var rows: Array = [ring]
	for r in range(1, grid.size()):
		var t := float(r) / float(grid.size() - 1)
		var row := PackedInt32Array()
		for q in KC:
			var lp: Vector3 = (grid[r] as Array)[q]
			var wp := _w(fr, lp)
			var bw: Array
			if t < 0.25:
				bw = [[pb, 0.75 + t], [shin, 0.25 - t]]
			elif t > 0.8:
				bw = [[pb, 1.0 - (t - 0.8) * 2.5], [tb, (t - 0.8) * 2.5]]
			else:
				bw = [[pb, 1.0]]
			var col := sole_skin if lp.y < 0.02 * L else skin
			row.append(ob.add(wp, Vector3.UP, col, M_SKIN, Vector2(float(q) / KC * 0.25, -wp.y), bw, true))
		rows.append(row)
	for r in rows.size() - 1:
		var ra: PackedInt32Array = rows[r]
		var rb: PackedInt32Array = rows[r + 1]
		for q in KC:
			var q1 := (q + 1) % KC
			_quad(ob, ra[q], ra[q1], rb[q1], rb[q], fr)
	var tr: PackedInt32Array = rows[rows.size() - 1]
	if open:
		for i in 5:
			var base := PackedInt32Array()
			for q in range(16 - 4 * i, 20 - 4 * i):
				base.append(tr[q])
			for q in range(20 + 4 * i, 24 + 4 * i):
				base.append(tr[q])
			_toe(ob, fr, base, i, tb, skin, sole_skin, nail_col)
			if i < 4:
				var a0 := tr[16 - 4 * i]
				var a1 := tr[15 - 4 * i]
				var b0 := tr[20 + 4 * i + 3]
				var b1 := tr[20 + 4 * i + 4]
				var fwd: Vector3 = fr["Fw"]
				ob.tri_n(a0, a1, b1, fwd)
				ob.tri_n(a0, b1, b0, fwd)
	else:
		# dentro do calçado: fecha o anel dos dedos
		var cen := Vector3.ZERO
		for i: int in tr:
			cen += ob.verts[i]
		cen /= float(KC)
		var ci := ob.add(cen + (fr["Fw"] as Vector3) * 0.05 * L, fr["Fw"], skin, M_SKIN, Vector2.ZERO, [[tb, 1.0]], true)
		for q in KC:
			ob.tri_n(tr[q], tr[(q + 1) % KC], ci, fr["Fw"])
	if form != "descalco":
		_shoe(ow, fr, aloc, shoe, form, lk, pb, tb, shin, s)


static func _ordered(o: MO, ring: PackedInt32Array, fr: Dictionary) -> PackedInt32Array:
	var n := ring.size()
	var ang: Array = []
	for i: int in ring:
		var q := _loc(fr, o.verts[i])
		ang.append(atan2(q.x, q.z))
	var turn := 0.0
	for k in n:
		turn += wrapf(float(ang[(k + 1) % n]) - float(ang[k]), -PI, PI)
	var src := ring.duplicate()
	if turn < 0.0:
		src.reverse()
		ang.reverse()
	# o anel dos dedos começa na lateral do peito do pé: ângulo logo acima de -90°
	var start := 0
	var best := 1e9
	for k in n:
		var a: float = wrapf(float(ang[k]) + PI * 0.5, 0.0, TAU)
		if a < best:
			best = a
			start = k
	var out := PackedInt32Array()
	for k in n:
		out.append(src[(start + k) % n])
	return out


static func _quad(o: MO, a: int, b: int, c: int, d: int, fr: Dictionary) -> void:
	var cen := (o.verts[a] + o.verts[b] + o.verts[c] + o.verts[d]) * 0.25
	var L: float = fr["L"]
	var ax := _w(fr, Vector3(0.0, 0.06 * L, clampf(_loc(fr, cen).z, -0.1 * L, 0.45 * L)))
	ax.y = minf(ax.y, cen.y + 0.3)
	var n := cen - ax
	if _loc(fr, cen).y > 0.16 * L:
		n = cen - _w(fr, Vector3(0.0, _loc(fr, cen).y, -0.02 * L))
	o.tri_n(a, b, c, n)
	o.tri_n(a, c, d, n)


## Dedo do pé: tubo curto a partir de 8 pontos do anel, ponta para baixo, unha em cima.
static func _toe(o: MO, fr: Dictionary, base: PackedInt32Array, i: int, bone: int, skin: Color, sole: Color, nail: Color) -> void:
	var L: float = fr["L"]
	var Fw: Vector3 = fr["Fw"]
	var tl: float = float(TOES[i][1]) * L
	var r: float = float(TOES[i][2]) * L * float(fr["wk"])
	var C0 := Vector3.ZERO
	for v: int in base:
		C0 += o.verts[v]
	C0 /= 8.0
	var spread := (fr["M"] as Vector3) * (0.04 - 0.02 * float(i)) * tl
	var pts := [C0, C0 + Fw * tl * 0.45 + Vector3(0, -0.004 * L, 0) + spread * 0.5, C0 + Fw * tl * 0.85 + Vector3(0, -0.014 * L, 0) + spread]
	var rr := [1.0, 0.95, 0.85]
	var V0 := Vector3.UP
	var U0 := Fw.cross(V0).normalized()
	var phb: Array = []
	for v: int in base:
		var q := o.verts[v] - C0
		phb.append(atan2(q.dot(V0), q.dot(U0)))
	var turn := 0.0
	for kk in 8:
		turn += wrapf(float(phb[(kk + 1) % 8]) - float(phb[kk]), -PI, PI)
	var sg := 1.0 if turn > 0.0 else -1.0
	var cs := 0.0
	var sn := 0.0
	for kk in 8:
		var off := float(phb[kk]) - sg * kk * TAU / 8.0
		cs += cos(off)
		sn += sin(off)
	var off0 := atan2(sn, cs)
	var prev := base
	for ri in range(1, 3):
		var C: Vector3 = pts[ri]
		var d: Vector3 = ((pts[ri] as Vector3) - (pts[ri - 1] as Vector3)).normalized()
		var V := (Vector3.UP - d * d.y).normalized()
		var U := d.cross(V).normalized()
		var rad: float = r * float(rr[ri])
		var w := minf(1.0, float(ri) / 1.5)
		var row := PackedInt32Array()
		for kk in 8:
			var pb: float = phb[kk]
			var ph := pb + wrapf(off0 + sg * kk * TAU / 8.0 - pb, -PI, PI) * w
			var sv := sin(ph)
			var pos := C + U * cos(ph) * rad + V * sv * rad * (0.78 if sv > 0.0 else 0.7)
			row.append(o.add(pos, pos - C, sole if sv < -0.4 else skin, M_SKIN, Vector2(ph * rad, -pos.y), [[bone, 1.0]], true))
		for kk in 8:
			var k1 := (kk + 1) % 8
			var cen := (o.verts[prev[kk]] + o.verts[prev[k1]] + o.verts[row[k1]] + o.verts[row[kk]]) * 0.25
			o.tri_n(prev[kk], prev[k1], row[k1], cen - C)
			o.tri_n(prev[kk], row[k1], row[kk], cen - C)
		prev = row
	var dl: Vector3 = ((pts[2] as Vector3) - (pts[1] as Vector3)).normalized()
	var tip: Vector3 = (pts[2] as Vector3) + dl * r * 0.55 + Vector3(0, -0.15 * r, 0)
	var ti := o.add(tip, dl, skin, M_SKIN, Vector2(0, -tip.y), [[bone, 1.0]], true)
	for kk in 8:
		o.tri_n(prev[kk], prev[(kk + 1) % 8], ti, dl)
	# unha
	var a: Vector3 = pts[1]
	var b: Vector3 = (pts[2] as Vector3) + dl * r * 0.35
	var U := dl.cross(Vector3.UP).normalized()
	var nr: Array = []
	for ii in 3:
		var t := lerpf(0.25, 1.0, float(ii) / 2.0)
		var C := a.lerp(b, t)
		var row := PackedInt32Array()
		for c in 4:
			var u := lerpf(-1.0, 1.0, float(c) / 3.0)
			var ph := PI * 0.5 + u * 0.7
			var edge := 1.0 if (c == 0 or c == 3 or ii == 0) else 0.0
			var p := C + U * cos(ph) * r * 0.8 + Vector3.UP * (sin(ph) * r * 0.8 * 0.78 + r * (0.07 - 0.05 * edge))
			row.append(o.add(p, Vector3.UP, nail, M_NAIL, Vector2(u * r, t), [[bone, 1.0]], true))
		nr.append(row)
	for ii in 2:
		for c in 3:
			var ra: PackedInt32Array = nr[ii]
			var rb: PackedInt32Array = nr[ii + 1]
			o.tri_n(ra[c], ra[c + 1], rb[c + 1], Vector3.UP)
			o.tri_n(ra[c], rb[c + 1], rb[c], Vector3.UP)


## Calçado: casca por cima do pé (mais a biqueira), cortada na boca. Sola pelo shader.
static func _shoe(o: MO, fr: Dictionary, aloc: Array, spec: Dictionary, form: String, lk: Dictionary, pb: int, tb: int, shin: int, s: int) -> void:
	var L: float = fr["L"]
	var H: float = fr["H"]
	var wk: float = fr["wk"]
	var col: Color = lk["shoe_col"]
	var sole_h := float(spec.get("sola", 0.01)) * H
	var code := CUT | (LACES if spec.get("cadarco", false) else 0)
	var heel := float(spec.get("salto", 0.0)) * H
	var cano := float(spec.get("cano", 0.0)) * H
	var up_mat := {"couro": 3, "tecido": 7, "borracha": 11, "malha": 1}.get(str(spec.get("tecido", "couro")), 3) as int
	var sole_hex: String = SOLE_UP.get(form, "#202020")
	var sole_col := col.darkened(0.1) if sole_hex == "" else Color(sole_hex)
	if form == "tenis" and col.get_luminance() > 0.75:
		sole_col = Color(0.95, 0.94, 0.9)
	var grow := 0.0045 * H if form != "chinelo" else 0.0012 * H
	var box := 0.07 * L
	var sandal := form in ["chinelo", "sandalia"]
	if sandal:
		box = 0.33 * L
	# boca do calçado: altura de repouso (em metros) pelo ângulo em volta do tornozelo
	var collar := func(phi: float) -> float:
		var front := maxf(cos(phi), 0.0)
		match form:
			"tenis", "sapatenis":
				return 0.04 * H + cano + 0.012 * H * front
			"sapato":
				return 0.035 * H - 0.004 * H * front
			"bota", "coturno":
				return 0.05 * H + cano
			"sapatilha", "salto":
				return 0.029 * H - 0.006 * H * front
			_:
				return sole_h * 0.85
	if sandal:
		_slab(o, fr, col, sole_h, pb, tb)
		_strap(o, fr, lk, sole_h * 0.35, pb, tb, form)
		return
	var all_rows := _shoe_grid(fr, aloc, grow, box)
	var tip_l: Vector3 = all_rows.pop_back()[0]
	var grid: Array = all_rows
	# a sola passa um pouco do chão (afunda no piso)
	var sink := sole_h * 0.3
	# cano da bota: fileiras para cima, pelo formato do tornozelo
	var shaft: Array = []
	if cano > 0.03 * H:
		var a0: Array = grid[0]
		var nsh := 4
		for k in range(nsh, 0, -1):
			var row: Array = []
			var hy := cano * float(k) / float(nsh) + 0.01 * H
			for q in KC:
				var p: Vector3 = a0[q]
				var rad := Vector3(p.x, 0.0, p.z + 0.01 * L)
				row.append(p + rad.normalized() * grow * 1.6 + rad * (0.1 * float(k) / float(nsh)) + Vector3(0, hy, 0))
			shaft.append(row)
		shaft.append_array(all_rows)
		all_rows = shaft
	var ids: Array = []
	var nr := all_rows.size()
	for r in nr:
		var row := PackedInt32Array()
		var t := float(r) / float(nr - 1)
		for q in KC:
			var lp: Vector3 = (all_rows[r] as Array)[q]
			var phi := atan2(lp.x, lp.z)
			# sola desce abaixo do chão; salto levanta o calcanhar por dentro da sola
			if lp.y < 0.02 * L:
				lp.y -= sink * (1.0 - lp.y / (0.02 * L))
			var top_y := sole_h * 0.7 + (heel * smoothstep(0.1 * L, -0.12 * L, lp.z))
			if lp.y < top_y and not sandal:
				# sola um pouco mais larga que o cabedal
				var out := Vector3(lp.x - 0.02 * L, 0.0, (lp.z - clampf(lp.z, -0.05 * L, 0.4 * L)) * 1.0)
				if out.length() > 1e-5:
					lp += out.normalized() * 0.0035 * H * smoothstep(top_y, top_y * 0.4, lp.y)
			var wp := _w(fr, lp)
			var edge: float = float(collar.call(phi)) - lp.y
			if form in ["sapatilha", "salto", "sapato"]:
				# biqueira sempre coberta; a boca abre só no peito do pé e no calcanhar
				edge = maxf(edge, minf(lp.z - (0.36 if form == "sapato" else 0.3) * L, 0.13 * L - lp.y))
			if sandal:
				edge = sole_h * 0.9 - lp.y
			var bw: Array
			if lp.z > 0.36 * L:
				bw = [[pb, 0.5], [tb, 0.5]]
			elif lp.y > 0.12 * L:
				bw = [[pb, 0.6], [shin, 0.4]]
			else:
				bw = [[pb, 1.0]]
			var vi := o.add(wp, Vector3.UP, col, M_SHOE, Vector2(float(q) / KC * 0.3, -wp.y), bw, true)
			# CUSTOM0.gb acompanha o peito do pé em repouso, inclusive ao dobrar os dedos.
			o.uvs[vi] = Vector2(M_SHOE, code)
			o.set_custom(vi, Color(float(up_mat), lp.x / (L * wk), lp.z / L, edge), Color(sole_col.r, sole_col.g, sole_col.b, top_y))
			row.append(vi)
		ids.append(row)
	for r in nr - 1:
		var ra: PackedInt32Array = ids[r]
		var rb: PackedInt32Array = ids[r + 1]
		for q in KC:
			var q1 := (q + 1) % KC
			_quad(o, ra[q], ra[q1], rb[q1], rb[q], fr)
	var last: PackedInt32Array = ids[nr - 1]
	tip_l.y -= 0.0
	var tip_w := _w(fr, tip_l)
	var ti := o.add(tip_w, fr["Fw"], col, M_SHOE, Vector2.ZERO, [[pb, 0.5], [tb, 0.5]], true)
	o.uvs[ti] = Vector2(M_SHOE, code)
	o.set_custom(ti, Color(float(up_mat), tip_l.x / (L * wk), tip_l.z / L, float(collar.call(0.0)) - tip_l.y), Color(sole_col.r, sole_col.g, sole_col.b, sole_h * 0.7))
	for q in KC:
		o.tri_n(last[q], last[(q + 1) % KC], ti, fr["Fw"])
	if form == "chinelo" or form == "sandalia":
		_strap(o, fr, lk, sole_h, pb, tb, form)


## Solado do chinelo e da sandália: placa com a forma do pé, um pouco maior, cantos arredondados.
static func _slab(o: MO, fr: Dictionary, col: Color, sole_h: float, pb: int, tb: int) -> void:
	var L: float = fr["L"]
	var wk: float = fr["wk"]
	var c := Vector3(0.02 * L, 0.012 * L, 0.16 * L)
	var top := sole_h * 0.55
	var bot := -sole_h * 0.45
	var outline: Array = []
	for k in KC:
		var a := TAU * float(k) / KC
		var d := Vector3(sin(a), 0.0, cos(a))
		var lo := 0.0
		var hi := 0.7 * L
		for it in 14:
			var mid := (lo + hi) * 0.5
			if sdf(c + d * mid, L, wk, 0.035 * L, 0.0) < 0.0:
				lo = mid
			else:
				hi = mid
		outline.append(Vector3(c.x, 0.0, c.z) + d * lo)
	var side_col := col.lerp(Color(0.95, 0.94, 0.9), 0.5)
	var rings: Array = []
	for lev: Array in [[top, 0.92, col], [top, 1.0, col], [top - (top - bot) * 0.25, 1.02, side_col], [bot, 1.02, side_col]]:
		var row := PackedInt32Array()
		for k in KC:
			var p: Vector3 = outline[k]
			var q := Vector3(c.x, 0.0, c.z) + (p - Vector3(c.x, 0.0, c.z)) * float(lev[1])
			q.y = float(lev[0])
			var wp := _w(fr, q)
			row.append(o.add(wp, Vector3.UP, lev[2], 11, Vector2(float(k) / KC * 0.5, -wp.y), [[pb, 0.7 if q.z < 0.36 * L else 0.4], [tb, 0.3 if q.z < 0.36 * L else 0.6]], true))
		rings.append(row)
	var ci := o.add(_w(fr, Vector3(c.x, top, c.z)), Vector3.UP, col, 11, Vector2.ZERO, [[pb, 1.0]], true)
	var r0: PackedInt32Array = rings[0]
	for k in KC:
		o.tri_n(r0[k], r0[(k + 1) % KC], ci, Vector3.UP)
	for i in 3:
		var ra: PackedInt32Array = rings[i]
		var rb: PackedInt32Array = rings[i + 1]
		for k in KC:
			var k1 := (k + 1) % KC
			var n := o.verts[ra[k]] - _w(fr, Vector3(c.x, o.verts[ra[k]].y, c.z))
			o.tri_n(ra[k], ra[k1], rb[k1], n + Vector3.UP * (0.02 if i == 0 else 0.0))
			o.tri_n(ra[k], rb[k1], rb[k], n + Vector3.UP * (0.02 if i == 0 else 0.0))


## Tira do chinelo: do meio dos dedos até os dois lados do pé.
static func _strap(o: MO, fr: Dictionary, lk: Dictionary, sole_h: float, pb: int, tb: int, form: String) -> void:
	var L: float = fr["L"]
	var wk: float = fr["wk"]
	var col: Color = lk["shoe_col"]
	if form == "chinelo":
		col = col.lightened(0.15)
	var start := Vector3(0.075 * L, sole_h * 0.8, 0.53 * L)
	var post := Vector3(0.07 * L, 0.06 * L, 0.42 * L)
	for side: float in [1.0, -1.0]:
		var end := Vector3((0.15 if side > 0.0 else -0.13) * L * wk, sole_h * 0.9, 0.12 * L)
		var mid := Vector3(lerpf(post.x, end.x, 0.5), 0.095 * L, 0.27 * L)
		var path := [start, post, mid, end]
		var prev := PackedInt32Array()
		for i in 4:
			var p: Vector3 = path[i]
			if i == 2:
				p = _project(p, L, wk, 0.003 * L, 0.0) + Vector3(0, 0.008 * L, 0)
			var d: Vector3 = ((path[mini(i + 1, 3)] as Vector3) - (path[maxi(i - 1, 0)] as Vector3)).normalized()
			var n := Vector3.UP if i < 2 else (p - Vector3(0.0, 0.05 * L, p.z)).normalized()
			var u := d.cross(n).normalized()
			var row := PackedInt32Array()
			for k in 4:
				var a := TAU * float(k) / 4.0 + PI * 0.25
				var q := p + u * cos(a) * 0.017 * L + n * sin(a) * 0.006 * L
				row.append(o.add(_w(fr, q), _wdir(fr, u * cos(a) + n * sin(a)), col, 11, Vector2(float(k) * 0.01, float(i) * 0.03), [[pb, 1.0]], true))
			if prev.size() > 0:
				for k in 4:
					var k1 := (k + 1) % 4
					var cc := (o.verts[prev[k]] + o.verts[row[k1]]) * 0.5
					var axis := _w(fr, p)
					o.tri_n(prev[k], prev[k1], row[k1], cc - axis)
					o.tri_n(prev[k], row[k1], row[k], cc - axis)
			prev = row


static func _wdir(fr: Dictionary, d: Vector3) -> Vector3:
	return (fr["M"] as Vector3) * d.x + Vector3.UP * d.y + (fr["Fw"] as Vector3) * d.z
