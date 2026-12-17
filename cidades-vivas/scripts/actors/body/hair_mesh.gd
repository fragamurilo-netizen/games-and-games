extends RefCounted
## Cabelo por cima da cabeça esculpida: uma calota que nasce na linha da raiz (a mesma da pintura do
## couro cabeludo) e engrossa até o topo, mais uma cortina que cai pelos lados e pelas costas nos
## cortes compridos (duas camadas, por fora e por dentro), rabo, coque e tranças. O tipo de fio
## (liso, ondulado, cacheado, crespo) muda volume, ondas e cachos. Tudo em unidades da cabeça.

const Bn = preload("res://scripts/actors/body/bones.gd")
const MO = preload("res://scripts/actors/body/mesh_out.gd")
const Head = preload("res://scripts/actors/body/head_mesh.gd")

const M_HAIR := 4
const NCAP := 14

# corte: [espessura em cima, espessura dos lados, fim da cortina dos lados (y), fim atrás (y), volume redondo, franja, caimento]
# (y em unidades da cabeça a partir do queixo; sem cortina = 9; franja = 0 sem, 1 até a sobrancelha;
# caimento dos fios: 0 do redemoinho para fora, 1 risca no meio, 2 puxado para trás)
const STYLES := {
	"militar": [0.014, 0.008, 9.0, 9.0, 0.0, 0.0, 0],
	"curto": [0.04, 0.011, 9.0, 9.0, 0.0, 0.0, 0],
	"topete": [0.05, 0.02, 9.0, 9.0, 0.0, 0.0, 2],
	"medio": [0.05, 0.035, 0.22, 0.05, 0.0, 0.75, 0],
	"chanel": [0.045, 0.035, 0.08, 0.02, 0.0, 1.0, 0],
	"longo": [0.04, 0.03, -0.25, -1.15, 0.0, 0.0, 1],
	"rabo": [0.016, 0.012, 9.0, 9.0, 0.0, 0.0, 2],
	"coque": [0.016, 0.012, 9.0, 9.0, 0.0, 0.0, 2],
	"trancas": [0.02, 0.014, 9.0, 9.0, 0.0, 0.0, 1],
	"cacheado": [0.1, 0.08, -0.1, -0.45, 0.25, 0.0, 0],
	"cacheado_curto": [0.065, 0.045, 9.0, 9.0, 0.1, 0.0, 0],
	"black": [0.2, 0.17, 9.0, 9.0, 0.85, 0.0, 0],
}
const M_CURLY := 15
## UV.y dos vértices de cabelo: a borda é desfiada por pixel no shader (some onde CUSTOM0.a, a
## distância até a borda em metros, fica abaixo de -CUSTOM1.r x mecha).
const FRAY := 1024
const ROOT_UNDER := 0.045   # a calota começa um pouco abaixo da linha da raiz, desfiada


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
	var flow := int(st[6])
	var fringe_amt: float = st[5]
	var mat := M_CURLY if (tex == "cacheado" or tex == "crespo") else M_HAIR
	var receding := Head.receding_of(j)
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
		var yh := Head.hairline_at(hl_tab, absf(thk)) - ROOT_UNDER
		yh += 0.009 * sin(thk * 7.0) + 0.004 * sin(thk * 19.0 + 1.2)
		if flow == 1:
			# risca no meio: o cabelo cai da risca por cima dos cantos da testa e da têmpora
			var drape := Head.hairline_at(hl_tab, 0.0) + 0.012 - (Head.hairline_at(hl_tab, 0.0) - float(q["y_br"]) + 0.01) * smoothstep(0.08, 0.82, absf(thk))
			yh = minf(yh, drape)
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
			var thick := 0.004 + lerpf(t_side, t_top, w_top) * smoothstep(0.03, 0.4, fv)
			if flow != 1 and fringe_amt <= 0.0:
				# na frente o cabelo curto sobe logo da raiz (penteado para cima), em vez de deitar na testa
				thick += t_top * 0.75 * (1.0 - smoothstep(0.5, 1.0, th)) * smoothstep(0.0, 0.14, fv) * (1.0 - smoothstep(0.3, 0.75, fv))
			if style == "topete":
				thick += 0.06 * _g(th, fv - 0.55, 0.5, 0.25)
			# Mechas inclinadas variam de largura, afinam nas pontas e se unem na coroa.
			var sweep := thk + (0.32 if flow == 0 else 0.13) * sin(fv * PI) + 0.05 * sin(4.0 * thk + fv * 5.0)
			var envelope := smoothstep(0.0, 0.2, fv) * (1.0 - smoothstep(0.69, 1.0, fv))
			var ridge := 0.14 * sin(sweep * 12.0) + 0.09 * sin(sweep * 19.0 + 1.3)
			var part := 0.0
			if flow == 1:
				part = 0.66 * _g(base.x, minf(base.z, 0.0), 0.038, 0.15)
			elif flow == 0 and amp == 0.0:
				part = 0.48 * _g(thk + 0.48 - fv * 0.22, fv - 0.55, 0.115, 0.36)
			thick *= 1.0 + envelope * (ridge - part)
			var p := base + n * thick
			if vol > 0.0:
				var dirc := (p - center).normalized()
				var rv := 0.47 + t_top
				var sph := center + dirc * maxf(rv, (p - center).length())
				p = p.lerp(sph, vol * 0.68 * smoothstep(0.1, 0.6, fv))
			if amp > 0.0:
				p += n * amp * _curl(p, 34.0 if tex == "cacheado" else 60.0) * smoothstep(0.0, 0.25, fv)
			# fio liso e ondulado não fecha num capacete: a borda ondula de coluna em coluna
			if vol < 0.45 and tex != "crespo":
				var wob := sin(th * 8.0 + float(k) * 0.85) * 0.011 * smoothstep(0.2, 0.8, fv)
				p += Vector3(cos(th), 0.12, -sin(th) * 0.6) * wob
			(cap_pos[v] as Array).append(p)
	# cor e ossos
	var root_col := col.darkened(0.22)
	var fray_root := ROOT_UNDER * hh
	for v in NCAP + 1:
		var fv := float(v) / NCAP
		var c := root_col.lerp(col, smoothstep(0.0, 0.45, fv))
		var row := PackedInt32Array()
		for k in NC:
			var p: Vector3 = (cap_pos[v] as Array)[k]
			var bp := Head.to_body(q, p)
			var n := (p - center).normalized()
			var th := atan2(p.x, p.z)
			var vi := o.add(bp, n, c, mat, Vector2(_flow_u(p, flow), -bp.y), [[Bn.CABECA, 1.0]], true)
			# distância até a linha da raiz (negativa abaixo dela), pelo comprimento da coluna
			var along: float = p.distance_to((cap_pos[0] as Array)[k]) * hh
			_fray(o, vi, along - fray_root, fray_root)
			row.append(vi)
		cap_rows.append(row)
	o.grid(cap_rows, true, true)
	var top := Head.to_body(q, ((cap_pos[NCAP] as Array)[0] as Vector3).lerp((cap_pos[NCAP] as Array)[NC / 2], 0.5))
	var ti := o.add(top, Vector3.UP, col, mat, Vector2(_flow_u(Vector3(0.001, 1.0, -0.02), flow), -top.y), [[Bn.CABECA, 1.0]], true)
	_fray(o, ti, 1.0, 0.0)
	o.fan(cap_rows[NCAP], ti)
	# --- mechas por cima: uma segunda camada mais curta, com a borda de baixo desfiada
	if not (style in ["militar", "rabo", "coque", "trancas"]):
		_locks(o, q, cap_pos, NC, col, center, t_top, 3, 0.028, 0.006, 17.0, flow, mat)
		_locks(o, q, cap_pos, NC, col.lightened(0.04), center, t_top, 5, 0.04, 0.012, 41.0, flow, mat)
	var fringe: float = st[5]
	if fringe > 0.0 and tex != "crespo":
		_fringe(o, q, head, cap_pos, NC, col, fringe, mat)
	# --- cortina (cortes compridos)
	var y_side: float = st[2]
	var y_back: float = st[3]
	if tex == "cacheado" or tex == "crespo":
		# cacho encolhe: o comprimento cai
		y_side = lerpf(y_side, 0.4, 0.3) if y_side < 5.0 else y_side
		y_back = lerpf(y_back, 0.4, 0.3) if y_back < 5.0 else y_back
	if y_side < 5.0:
		_curtain(o, q, cap_pos, NC, col, y_side, y_back, t_side, amp, wave, tex, body_pos, flow, mat)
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


## Coordenada "através dos fios" (UV2.x, em metros): as linhas de mesmo valor são os fios. Sai do
## caimento do corte, não da malha: assim os fios não convergem todos no alto da cabeça.
static func _flow_u(p: Vector3, flow: int) -> float:
	match flow:
		1:
			# risca no meio: os fios saem da risca para os lados e, atrás do redemoinho, descem em leque
			var zc := -0.16
			var u := p.z
			if p.z < zc:
				u = zc - (PI * 0.5 - atan2(absf(p.x), zc - p.z)) * 0.3
			return (u + (0.0 if p.x >= 0.0 else 3.7)) * 0.23
		2:
			# puxado para trás, na direção do rabo ou do coque
			return atan2(p.x, p.y - 0.6) * 0.09
	# do redemoinho (atrás do alto da cabeça) para fora
	return atan2(p.x, p.z + 0.16) * 0.09


## Marca o vértice como cabelo de borda desfiada: `dist` = metros até a borda (negativo do lado
## que só aparece em fios), `fray` = comprimento do desfiado.
static func _fray(o: MO, i: int, dist: float, fray: float) -> void:
	o.uvs[i] = Vector2(o.uvs[i].x, FRAY)
	o.set_custom(i, Color(0, 0, 0, dist), Color(fray, 0, 0, 0))


## Camada de mechas sobre a calota: da fileira `v0` até o topo, um pouco levantada, com a borda de
## baixo desfiada. `seed_u` desloca o padrão das mechas (cada camada desfia num lugar).
static func _locks(o: MO, q: Dictionary, cap_pos: Array, NC: int, col: Color, center: Vector3, t_top: float,
		v0: int, fray: float, lift: float, seed_u: float, flow: int, mat: int) -> void:
	var hh: float = q["hh"]
	var rows: Array = []
	for v in range(v0 - 2, NCAP + 1):
		var row := PackedInt32Array()
		for k in NC:
			var p: Vector3 = (cap_pos[v] as Array)[k]
			var n := (p - center).normalized()
			var up := smoothstep(float(v0 - 2), float(v0 + 2), float(v))
			var fv := float(v) / NCAP
			var a := TAU * k / NC + 0.2 * sin(PI * fv) + seed_u
			var lock := 0.5 + 0.32 * sin(13.0 * a) + 0.18 * sin(23.0 * a)
			var taper := 1.0 - smoothstep(0.72, 1.0, fv)
			var height := lerpf(1.0, 0.69 + lock * 0.56 * up, taper)
			var pp := p + n * lift * height * minf(1.3, 0.5 + t_top * 10.0)
			var bp := Head.to_body(q, pp)
			var tint := col.darkened(0.23 * (1.0 - lock) * taper)
			var vi := o.add(bp, n, tint, mat, Vector2(_flow_u(p, flow) + seed_u, -bp.y), [[Bn.CABECA, 1.0]], true)
			var along: float = p.distance_to((cap_pos[v0 - 2] as Array)[k]) * hh
			_fray(o, vi, along - fray * (1.35 - 0.7 * lock), fray)
			row.append(vi)
		rows.append(row)
	o.grid(rows, true, true)
	var top := Head.to_body(q, ((cap_pos[NCAP] as Array)[0] as Vector3).lerp((cap_pos[NCAP] as Array)[NC / 2], 0.5) + Vector3(0, lift, 0))
	var ti := o.add(top, Vector3.UP, col, mat, Vector2(_flow_u(Vector3(0.001, 1.0, -0.02), flow) + seed_u, -top.y), [[Bn.CABECA, 1.0]], true)
	_fray(o, ti, 1.0, 0.0)
	o.fan(rows[rows.size() - 1], ti)


## Franja: do alto da calota cai para a frente, sobre a testa, até perto da sobrancelha.
static func _fringe(o: MO, q: Dictionary, head: Dictionary, cap_pos: Array, NC: int, col: Color, amount: float, mat: int) -> void:
	var P: PackedVector3Array = head["grid"]
	var nr: int = head["rows"]
	var hh: float = q["hh"]
	var y_br: float = q["y_br"]
	var ks: Array = []
	for k in NC:
		var p0: Vector3 = (cap_pos[0] as Array)[k]
		if absf(atan2(p0.x, p0.z)) < 0.92:
			ks.append(k)
	if ks.size() < 4:
		return
	ks.sort_custom(func(a: int, b: int) -> bool:
		return ((cap_pos[0] as Array)[a] as Vector3).x < ((cap_pos[0] as Array)[b] as Vector3).x)
	var v_start := int(NCAP * 0.6)
	var NRW := 9
	var fray := 0.022
	var cols: Array = []
	for k: int in ks:
		var col_ids := PackedInt32Array()
		var s0: Vector3 = (cap_pos[v_start] as Array)[k]
		var root: Vector3 = (cap_pos[2] as Array)[k]
		var th := atan2(root.x, root.z)
		var ath := absf(th)
		# ponta: na testa, mais comprida para os lados (acompanha a têmpora)
		var y_end := lerpf(float(q["ey"]) + 0.34 * (1.0 - amount) + 0.105, y_br - 0.03, smoothstep(0.45, 0.92, ath)) + 0.012 * sin(th * 9.0)
		var e := root
		for r2 in range(nr - 1, 0, -1):
			var g := P[r2 * NC + k]
			if g.y <= y_end:
				e = g
				break
		var out := Vector3(e.x, 0, e.z).normalized()
		e += out * 0.024
		var ctrl := root + Vector3(root.x, 0, root.z).normalized() * 0.05 + Vector3(0, 0.02, 0)
		var len := (s0.distance_to(ctrl) + ctrl.distance_to(e)) * hh
		for ri in NRW + 1:
			var t := float(ri) / NRW
			var a := s0.lerp(ctrl, t)
			var b := ctrl.lerp(e, t)
			var p := a.lerp(b, t)
			var n := Vector3(p.x, 0.25, p.z).normalized()
			var bp := Head.to_body(q, p)
			var c := col.lerp(col.lightened(0.07), t)
			var vi := o.add(bp, n, c, mat, Vector2(th * 0.09 + 5.3, -bp.y), [[Bn.CABECA, 1.0]], true)
			_fray(o, vi, (1.0 - t) * len - fray, fray)
			col_ids.append(vi)
		cols.append(col_ids)
	var rows: Array = []
	for ri in NRW + 1:
		var row := PackedInt32Array()
		for ci in cols.size():
			row.append((cols[ci] as PackedInt32Array)[ri])
		rows.append(row)
	o.grid(rows, false, false)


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
		t_side: float, amp: float, wave: float, tex: String, body_pos: PackedVector3Array, flow: int, mat: int) -> void:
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
		if absf(atan2(sp[k].x, sp[k].z)) >= 0.86:
			ks.append(k)
	if ks.size() < 3:
		return
	# ordena pela volta, começando de um lado do rosto até o outro (pelas costas)
	ks.sort_custom(func(a: int, b: int) -> bool:
		return fposmod(atan2(sp[a].x, sp[a].z), TAU) < fposmod(atan2(sp[b].x, sp[b].z), TAU))
	var back := _back_table(body_pos, org.y - 1.4 * hh, org.y + 0.2 * hh, 32)
	var NRW := 20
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
			# Comprimentos escalonados e pontas viradas para dentro.
			y_end += 0.081 * sin(11.0 * th + 0.8) + 0.05 * sin(19.0 * th)
			y_end += 0.19 * (1.0 - smoothstep(0.9, 1.6, ath))
			var y := lerpf(s0.y, y_end, fr)
			var r0 := Vector2(s0.x, s0.z).length() - 0.004
			# perto do rosto o cabelo cai rente à bochecha e entra para o pescoço
			var r := (r0 + t_side * 0.3 * fr) * lerpf(1.0, 0.86, smoothstep(0.15, 0.9, fr) * (1.0 - smoothstep(1.0, 1.45, ath)))
			if tex == "cacheado" or tex == "crespo":
				r += 0.06 * fr
			var fall := smoothstep(0.0, 0.4, fr)
			th += fall * (0.07 * sin(5.0 * th + y * 4.0) + 0.03 * sin(y * 9.0))
			r += fall * (0.017 * sin(th * 13.0 + y * 3.0) + 0.013 * sin(th * 21.0))
			r += 0.035 * sin(fr * PI) - 0.035 * smoothstep(0.8, 1.0, fr)
			var p := Vector3(sin(th) * r, y, cos(th) * r)
			if wave > 0.0:
				p += Vector3(sin(th), 0, cos(th)) * wave * sin(y * 28.0 + th * 3.0)
			if amp > 0.0:
				p += Vector3(sin(th), 0, cos(th)) * amp * _curl(p, 30.0)
			# atrás das costas e dos ombros
			var bp := Head.to_body(q, p)
			var bi := clampi(roundi((bp.y - (org.y - 1.4 * hh)) / (1.6 * hh / 32.0)), 0, 32)
			var bz := back[bi]
			if bz < 0.0 and y < 0.12:
				# As mechas da frente passam por cima dos ombros. Só a nuca segue as costas.
				var drape := smoothstep(1.24, 2.0, ath) * (1.0 - smoothstep(-0.32, 0.12, y))
				bp.z = lerpf(bp.z, minf(bp.z, bz - 0.012), drape)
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
			var tip: Vector3 = (loop_rows[NRW][0] as PackedVector3Array)[i]
			# borda: a ponta e as duas beiradas da frente se desfazem em mechas
			var edge := float(mini(i, outer.size() - 1 - i)) * 0.009 + 0.006 + 0.03 * (1.0 - smoothstep(0.0, 0.25, fr))
			var dist := minf((p.y - tip.y) * hh, edge * 1.35) - 0.025
			# Coordenada fixa ao longo de cada mecha, sem a emenda angular nas costas.
			var uu := float(i) * 0.009 + 0.002 * sin(p.y * 6.0 + i * 0.6)
			var tint := c.darkened(0.13 * (0.5 + 0.5 * sin(2.25 * i)))
			var vo := o.add(bp, dir, tint, mat, Vector2(uu, -bp.y), _bones_at(p.y), true)
			_fray(o, vo, dist, 0.025)
			ro.append(vo)
			var pi_ := inner[i]
			var bpi := Head.to_body(q, pi_)
			var vn := o.add(bpi, -dir, c.darkened(0.2), mat, Vector2(uu + 2.1, -bpi.y), _bones_at(pi_.y), true)
			_fray(o, vn, dist, 0.025)
			rin.append(vn)
		outs.append(ro)
		ins.append(rin)
	o.grid(outs, false, false)
	o.grid(ins, false, false)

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
		path.append(Vector3(0.035 * sin(t * 5.0), y, z - 0.04 * sin(t * 6.0)))
		radii.append(lerpf(0.072, 0.018, t) * (1.6 if curly else 1.0) * (1.0 + 0.4 * sin(t * PI)))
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
