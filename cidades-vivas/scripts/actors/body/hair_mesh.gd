extends RefCounted
## Cabelo por cima da cabeça esculpida: uma calota que nasce na linha da raiz (a mesma da pintura do
## couro cabeludo) e engrossa até o topo, mais uma cortina que cai pelos lados e pelas costas nos
## cortes compridos (duas camadas, por fora e por dentro), rabo, coque e tranças. O tipo de fio
## (liso, ondulado, cacheado, crespo) muda volume, ondas e cachos. Tudo em unidades da cabeça.

const Bn = preload("res://scripts/actors/body/bones.gd")
const MO = preload("res://scripts/actors/body/mesh_out.gd")
const Head = preload("res://scripts/actors/body/head_mesh.gd")

const M_HAIR := 4
const NCAP := 10

# corte: [espessura em cima, espessura dos lados, fim da cortina dos lados (y), fim atrás (y), volume redondo]
# (y em unidades da cabeça a partir do queixo; sem cortina = 9)
const STYLES := {
	"militar": [0.014, 0.008, 9.0, 9.0, 0.0],
	"curto": [0.045, 0.022, 9.0, 9.0, 0.0],
	"topete": [0.05, 0.02, 9.0, 9.0, 0.0],
	"medio": [0.05, 0.035, 0.22, 0.05, 0.0],
	"chanel": [0.045, 0.035, 0.08, 0.02, 0.0],
	"longo": [0.04, 0.03, -0.25, -1.15, 0.0],
	"rabo": [0.016, 0.012, 9.0, 9.0, 0.0],
	"coque": [0.016, 0.012, 9.0, 9.0, 0.0],
	"trancas": [0.02, 0.014, 9.0, 9.0, 0.0],
	"cacheado": [0.1, 0.08, -0.1, -0.45, 0.25],
	"cacheado_curto": [0.065, 0.045, 9.0, 9.0, 0.1],
	"black": [0.2, 0.17, 9.0, 9.0, 0.85],
}


static func build(o: MO, head: Dictionary, j: Dictionary, lk: Dictionary, body_pos: PackedVector3Array) -> void:
	var style: String = lk["hair_style"]
	if style == "careca" or style == "raspado" or not STYLES.has(style):
		return
	var q: Dictionary = head["q"]
	var P: PackedVector3Array = head["grid"]
	var nr: int = head["rows"]
	var NC: int = Head.NC
	var hh: float = q["hh"]
	var tex: String = lk.get("textura", "liso")
	var st: Array = STYLES[style]
	var t_top: float = st[0]
	var t_side: float = st[1]
	var vol: float = st[4]
	var amp := 0.0          # cachos (relevo)
	var wave := 0.0
	match tex:
		"ondulado":
			t_top *= 1.15
			t_side *= 1.15
			wave = 0.012
		"cacheado":
			t_top *= 1.5
			t_side *= 1.5
			amp = 0.014
			vol = maxf(vol, 0.15)
		"crespo":
			t_top *= 1.8
			t_side *= 1.8
			amp = 0.01
			vol = maxf(vol, 0.3)
	if style in ["rabo", "coque", "trancas", "militar"]:
		amp *= 0.3
		vol = 0.0
	var col: Color = lk["hair"]
	var receding := 0.0
	if float(j["mdev"]) > 0.85:
		receding = clampf(float(j["age"]) / 60.0 - 0.35, 0.0, 1.0) * 0.8
	var N := _normals(P, nr, NC)
	var hl_tab := Head.hairline_table(q, receding)
	var center := Vector3(0, 0.6, -0.03)
	# --- calota: por coluna, da linha da raiz até o topo
	var cap_rows: Array = []
	var cap_pos: Array = []      # posição (unidades da cabeça) por [fileira][coluna]
	for v in NCAP + 1:
		cap_pos.append([])
	for k in NC:
		var th := absf(atan2(P[k + NC * (nr - 1)].x, P[k + NC * (nr - 1)].z))
		var thk := atan2(P[NC * 8 + k].x, P[NC * 8 + k].z)
		var yh := Head.hairline_at(hl_tab, absf(thk))
		# polilinha da coluna a partir da raiz
		var pts := PackedVector3Array()
		var nrm := PackedVector3Array()
		var started := false
		for ri in range(1, nr):
			var p := P[ri * NC + k]
			if not started:
				if p.y >= yh and ri > 1:
					var a := P[(ri - 1) * NC + k]
					var t := clampf((yh - a.y) / maxf(p.y - a.y, 1e-5), 0.0, 1.0)
					pts.append(a.lerp(p, t))
					nrm.append(N[(ri - 1) * NC + k].lerp(N[ri * NC + k], t).normalized())
					started = true
				else:
					continue
			pts.append(p)
			nrm.append(N[ri * NC + k])
		pts.append(Vector3(0, 1.0, -0.02))
		nrm.append(Vector3.UP)
		if pts.size() < 2:
			pts = PackedVector3Array([P[(nr - 1) * NC + k], Vector3(0, 1.0, -0.02)])
			nrm = PackedVector3Array([N[(nr - 1) * NC + k], Vector3.UP])
		var cum := PackedFloat32Array([0.0])
		for i in range(1, pts.size()):
			cum.append(cum[i - 1] + pts[i].distance_to(pts[i - 1]))
		var total := cum[cum.size() - 1]
		var seg := 0
		for v in NCAP + 1:
			var fv := float(v) / NCAP
			# fileiras mais juntas perto da raiz (a borda afina)
			var target := total * (fv * fv * 0.35 + fv * 0.65)
			while seg < pts.size() - 2 and cum[seg + 1] < target:
				seg += 1
			var tt := clampf((target - cum[seg]) / maxf(cum[seg + 1] - cum[seg], 1e-6), 0.0, 1.0)
			var base := pts[seg].lerp(pts[seg + 1], tt)
			var n := nrm[seg].lerp(nrm[seg + 1], tt).normalized()
			var w_top := smoothstep(0.2, 0.75, fv)
			var thick := lerpf(t_side, t_top, w_top) * lerpf(0.12, 1.0, smoothstep(0.0, 0.3, fv))
			if style == "topete":
				thick += 0.06 * _g(th, fv - 0.55, 0.5, 0.25)
			var p := base + n * thick
			if vol > 0.0:
				var dirc := (p - center).normalized()
				var rv := 0.47 + t_top
				var sph := center + dirc * maxf(rv, (p - center).length())
				p = p.lerp(sph, vol * smoothstep(0.1, 0.6, fv))
			if amp > 0.0:
				p += n * amp * _curl(p, 34.0 if tex == "cacheado" else 60.0) * smoothstep(0.0, 0.25, fv)
			(cap_pos[v] as Array).append(p)
	# cor e ossos
	var root_col := col.darkened(0.12)
	for v in NCAP + 1:
		var fv := float(v) / NCAP
		var c := root_col.lerp(col, smoothstep(0.0, 0.5, fv))
		var row := PackedInt32Array()
		for k in NC:
			var p: Vector3 = (cap_pos[v] as Array)[k]
			var bp := Head.to_body(q, p)
			var n := (p - center).normalized()
			var th := atan2(p.x, p.z)
			row.append(o.add(bp, n, c, M_HAIR, Vector2(th * 0.09, -bp.y), [[Bn.CABECA, 1.0]], true))
		cap_rows.append(row)
	o.grid(cap_rows, true, true)
	var top := Head.to_body(q, ((cap_pos[NCAP] as Array)[0] as Vector3).lerp((cap_pos[NCAP] as Array)[NC / 2], 0.5))
	var ti := o.add(top, Vector3.UP, col, M_HAIR, Vector2(0, -top.y), [[Bn.CABECA, 1.0]], true)
	o.fan(cap_rows[NCAP], ti)
	# --- cortina (cortes compridos)
	var y_side: float = st[2]
	var y_back: float = st[3]
	if tex == "cacheado" or tex == "crespo":
		# cacho encolhe: o comprimento cai
		y_side = lerpf(y_side, 0.4, 0.3) if y_side < 5.0 else y_side
		y_back = lerpf(y_back, 0.4, 0.3) if y_back < 5.0 else y_back
	if y_side < 5.0:
		_curtain(o, q, cap_pos, NC, col, y_side, y_back, t_side, amp, wave, tex, body_pos)
	match style:
		"rabo":
			_tail(o, q, col, tex, body_pos)
		"coque":
			_bun(o, q, col, tex)
		"trancas":
			for s: int in [1, -1]:
				_braid(o, q, col, s, body_pos)


static func _g(dx: float, dy: float, sx: float, sy: float) -> float:
	return exp(-(dx * dx) / (sx * sx) - (dy * dy) / (sy * sy))


static func _curl(p: Vector3, f: float) -> float:
	return sin(p.x * f + 1.3) * sin(p.y * f * 1.13 + 0.4) * sin(p.z * f * 0.91 + 2.1) \
		+ 0.5 * sin(p.x * f * 2.1 + 0.7) * sin(p.y * f * 1.9 + 1.9) * sin(p.z * f * 2.3 + 0.2)


static func _normals(P: PackedVector3Array, nr: int, nc: int) -> PackedVector3Array:
	var N := PackedVector3Array()
	N.resize(nr * nc)
	for ri in nr:
		for k in nc:
			var a := P[ri * nc + (k + 1) % nc] - P[ri * nc + (k + nc - 1) % nc]
			var b := P[mini(ri + 1, nr - 1) * nc + k] - P[maxi(ri - 1, 0) * nc + k]
			var n := b.cross(a)
			if n.dot(P[ri * nc + k] - Vector3(0, 0.5, 0)) < 0.0:
				n = -n
			N[ri * nc + k] = n.normalized()
	return N


## Costas do corpo: z mínimo (mais atrás) perto do meio, por altura (no corpo).
static func _back_table(body_pos: PackedVector3Array, y0: float, y1: float, steps: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(steps + 1)
	out.fill(0.0)
	var dy := (y1 - y0) / steps
	for p in body_pos:
		if absf(p.x) > 0.14:
			continue
		var i := roundi((p.y - y0) / dy)
		if i >= 0 and i <= steps and p.z < out[i]:
			out[i] = p.z
	return out


static func _bones_at(y: float) -> Array:
	# y em unidades da cabeça: a cortina de baixo segue o pescoço e o peito
	if y > 0.15:
		return [[Bn.CABECA, 1.0]]
	if y > -0.35:
		var t := (0.15 - y) / 0.5
		return [[Bn.CABECA, 1.0 - t], [Bn.PESCOCO, t]]
	var t2 := clampf((-0.35 - y) / 0.5, 0.0, 1.0)
	return [[Bn.PESCOCO, 1.0 - t2], [Bn.PEITO, t2]]


static func _curtain(o: MO, q: Dictionary, cap_pos: Array, NC: int, col: Color, y_side: float, y_back: float,
		t_side: float, amp: float, wave: float, tex: String, body_pos: PackedVector3Array) -> void:
	var hh: float = q["hh"]
	var org: Vector3 = q["origin"]
	# colunas da cortina: lados e costas (o rosto fica livre)
	# cada coluna cai do ponto mais largo da calota (atrás é o occipital, dos lados acima da orelha)
	var ks: Array = []
	var sp := PackedVector3Array()
	sp.resize(NC)
	for k in NC:
		var best := 0
		var br := 0.0
		for v in int(NCAP * 0.6):
			var pv: Vector3 = (cap_pos[v] as Array)[k]
			var rv := Vector2(pv.x, pv.z).length()
			if rv > br:
				br = rv
				best = v
		sp[k] = (cap_pos[best] as Array)[k]
		if absf(atan2(sp[k].x, sp[k].z)) >= 0.95:
			ks.append(k)
	if ks.size() < 3:
		return
	# ordena pela volta, começando de um lado do rosto até o outro (pelas costas)
	ks.sort_custom(func(a: int, b: int) -> bool:
		return fposmod(atan2(sp[a].x, sp[a].z), TAU) < fposmod(atan2(sp[b].x, sp[b].z), TAU))
	var back := _back_table(body_pos, org.y - 1.4 * hh, org.y + 0.2 * hh, 32)
	var NRW := 12
	var th_l := 0.02 + t_side * 0.4
	var loop_rows: Array = []
	for ri in NRW + 1:
		var fr := float(ri) / NRW
		var outer := PackedVector3Array()
		var inner := PackedVector3Array()
		for k: int in ks:
			var s0 := sp[k]
			var th := atan2(s0.x, s0.z)
			var ath := absf(th)
			var y_end := lerpf(y_side, y_back, smoothstep(1.7, 2.5, ath))
			var y := lerpf(s0.y, y_end, fr)
			var r0 := Vector2(s0.x, s0.z).length() - 0.004
			var r := r0 + t_side * 0.3 * fr
			if tex == "cacheado" or tex == "crespo":
				r += 0.06 * fr
			var p := Vector3(sin(th) * r, y, cos(th) * r)
			if wave > 0.0:
				p += Vector3(sin(th), 0, cos(th)) * wave * sin(y * 28.0 + th * 3.0)
			if amp > 0.0:
				p += Vector3(sin(th), 0, cos(th)) * amp * _curl(p, 30.0)
			# atrás das costas e dos ombros
			var bp := Head.to_body(q, p)
			var bi := clampi(roundi((bp.y - (org.y - 1.4 * hh)) / (1.6 * hh / 32.0)), 0, 32)
			var bz := back[bi]
			if bz < 0.0 and bp.y < org.y + 0.05 * hh:
				bp.z = minf(bp.z, bz - 0.012)
				p = Head.from_body(q, bp)
			outer.append(p)
			var dir := Vector3(p.x, 0, p.z).normalized()
			inner.append(p - dir * th_l)
		loop_rows.append([outer, inner])
	var outs: Array = []
	var ins: Array = []
	for ri in NRW + 1:
		var outer: PackedVector3Array = loop_rows[ri][0]
		var inner: PackedVector3Array = loop_rows[ri][1]
		var fr := float(ri) / NRW
		var c := col.lerp(col.lightened(0.08), fr * 0.6)
		var ro := PackedInt32Array()
		var rin := PackedInt32Array()
		for i in outer.size():
			var p := outer[i]
			var bp := Head.to_body(q, p)
			var dir := Vector3(p.x, 0, p.z).normalized()
			ro.append(o.add(bp, dir, c, M_HAIR, Vector2(atan2(p.x, p.z) * 0.09, -bp.y), _bones_at(p.y), true))
			var pi_ := inner[i]
			var bpi := Head.to_body(q, pi_)
			rin.append(o.add(bpi, -dir, c, M_HAIR, Vector2(atan2(p.x, p.z) * 0.09, -bpi.y), _bones_at(pi_.y), true))
		outs.append(ro)
		ins.append(rin)
	o.grid(outs, false, false)
	o.grid(ins, false, false)
	# bordas: as duas da frente (ao lado do rosto) e a ponta
	var n := (outs[0] as PackedInt32Array).size()
	for ri in NRW:
		for e: int in [0, n - 1]:
			var a: int = (outs[ri] as PackedInt32Array)[e]
			var b: int = (outs[ri + 1] as PackedInt32Array)[e]
			var c2: int = (ins[ri] as PackedInt32Array)[e]
			var d: int = (ins[ri + 1] as PackedInt32Array)[e]
			var nb: int = (outs[ri] as PackedInt32Array)[1 if e == 0 else n - 2]
			var en := o.verts[a] - o.verts[nb]
			o.tri_n(a, b, c2, en)
			o.tri_n(c2, b, d, en)
	var lo: PackedInt32Array = outs[NRW]
	var li: PackedInt32Array = ins[NRW]
	for i in n - 1:
		o.tri_n(lo[i], lo[i + 1], li[i], Vector3.DOWN)
		o.tri_n(li[i], lo[i + 1], li[i + 1], Vector3.DOWN)


static func _tube(o: MO, q: Dictionary, path: Array, radii: Array, col: Color, bones: Array, bulge := 0.0) -> void:
	var rows: Array = []
	var n := 10
	for i in path.size():
		var c: Vector3 = path[i]
		var d: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		var a := d.cross(Vector3.RIGHT).normalized()
		if a.length_squared() < 0.1:
			a = d.cross(Vector3.BACK).normalized()
		var b := d.cross(a).normalized()
		var row := PackedInt32Array()
		var r: float = radii[i]
		if bulge > 0.0:
			r *= 1.0 + bulge * absf(sin(float(i) * PI * 0.5))
		for k in n:
			var ph := TAU * float(k) / n
			var dir := a * cos(ph) + b * sin(ph)
			var p := c + dir * r
			var bp := Head.to_body(q, p)
			row.append(o.add(bp, dir, col, M_HAIR, Vector2(ph * r * 0.2, -bp.y), bones[i], true))
		rows.append(row)
	o.grid(rows, true, false)
	var hh: float = q["hh"]
	var tip := Head.to_body(q, path[path.size() - 1] + (path[path.size() - 1] - path[path.size() - 2]).normalized() * 0.02)
	o.fan(rows[rows.size() - 1], o.add(tip, Vector3.DOWN, col, M_HAIR, Vector2(0, -tip.y), bones[path.size() - 1], true))
	var root := Head.to_body(q, path[0] - (path[1] - path[0]).normalized() * 0.02)
	o.fan(rows[0], o.add(root, Vector3.FORWARD, col, M_HAIR, Vector2(0, -root.y), bones[0], true))


static func _tail(o: MO, q: Dictionary, col: Color, tex: String, body_pos: PackedVector3Array) -> void:
	var path: Array = []
	var radii: Array = []
	var bones: Array = []
	var curly := tex == "cacheado" or tex == "crespo"
	for i in 9:
		var t := float(i) / 8.0
		var y := lerpf(0.62, -0.35 if not curly else -0.1, t)
		var z := lerpf(-0.47, -0.52, t) - 0.08 * sin(t * PI * 0.8)
		path.append(Vector3(0, y, z))
		radii.append(lerpf(0.06, 0.03, t) * (1.6 if curly else 1.0) * (1.0 + 0.4 * sin(t * PI)))
		bones.append(_bones_at(y))
	_tube(o, q, path, radii, col, bones)
	# prendedor
	_tube(o, q, [Vector3(0, 0.66, -0.43), Vector3(0, 0.62, -0.47), Vector3(0, 0.58, -0.5)], [0.045, 0.05, 0.045], col.darkened(0.5), [[[Bn.CABECA, 1.0]], [[Bn.CABECA, 1.0]], [[Bn.CABECA, 1.0]]])


static func _bun(o: MO, q: Dictionary, col: Color, tex: String) -> void:
	var c := Vector3(0, 0.74, -0.47)
	var r := 0.13 * (1.3 if tex == "cacheado" or tex == "crespo" else 1.0)
	var path: Array = []
	var radii: Array = []
	var bones: Array = []
	for i in 7:
		var t := float(i) / 6.0
		path.append(c + Vector3(0, 0.02 - t * 0.04, -r * (t * 2.0 - 1.0) * 0.8))
		radii.append(r * sqrt(maxf(1.0 - pow(t * 2.0 - 1.0, 2.0), 0.04)))
		bones.append([[Bn.CABECA, 1.0]])
	_tube(o, q, path, radii, col, bones)


static func _braid(o: MO, q: Dictionary, col: Color, s: int, body_pos: PackedVector3Array) -> void:
	var path: Array = []
	var radii: Array = []
	var bones: Array = []
	for i in 13:
		var t := float(i) / 12.0
		var y := lerpf(0.42, -0.9, t)
		path.append(Vector3(s * lerpf(0.24, 0.12, t), y, lerpf(-0.36, -0.5, smoothstep(0.0, 0.4, t))))
		radii.append(lerpf(0.04, 0.026, t))
		bones.append(_bones_at(y))
	_tube(o, q, path, radii, col, bones, 0.35)
