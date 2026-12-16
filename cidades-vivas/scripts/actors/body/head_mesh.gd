extends RefCounted
## Cabeça esculpida, emendada no pescoço do corpo (sem costura): crânio, mandíbula, queixo,
## nariz, lábios, maçãs do rosto, bochechas, órbitas, globos oculares com íris, pálpebras que
## piscam, cílios e orelhas. Pintura em camadas como a roupa: lábios (camada de baixo) e
## sobrancelha, barba e couro cabeludo (camada de cima) com borda cortada por pixel.
##
## Unidade: a altura da cabeça (do queixo ao topo). Origem embaixo do queixo, z = 0 na linha do
## ouvido, +z para a frente, +x para a esquerda da pessoa. A forma sai de 13 "linhas-chave" (corte
## da frente, do lado e de trás, ligados por superelipse) passadas por Catmull-Rom, e o relevo do
## rosto (nariz, lábios, queixo, arcada, maçãs, sulcos) entra pela normal. Os genes do rosto
## (Anatomy.FACE_GENES), idade, sexo, gordura e músculo mexem nas duas coisas.

const Bn = preload("res://scripts/actors/body/bones.gd")
const MO = preload("res://scripts/actors/body/mesh_out.gd")

const NC := 64          # colunas: as mesmas do anel do topo do pescoço
const WARP := 0.66      # quanto as colunas se juntam na frente (mais detalhe no rosto)

const M_SKIN := 0
const M_HAIR := 4
const M_EYE := 5
const M_FUZZ := 9       # pelo curto no rosto: sobrancelha, barba, cabelo raspado

# [r frente, y frente, r lado, y lado, r atrás, y atrás, expoente frente, expoente atrás, divisões]
const KEYS := [
	[0.27, -0.005, 0.225, 0.16, 0.23, 0.37, 1.5, 2.0, 3],   # K1 pescoço / papada
	[0.385, 0.0, 0.25, 0.185, 0.27, 0.43, 1.6, 2.0, 3],     # K2 borda da mandíbula (mento ... gônio)
	[0.405, 0.065, 0.258, 0.24, 0.33, 0.49, 1.75, 2.0, 3],  # K3 queixo
	[0.413, 0.135, 0.266, 0.30, 0.37, 0.55, 1.95, 2.0, 4],  # K4 sulco do queixo
	[0.42, 0.21, 0.278, 0.36, 0.395, 0.6, 2.15, 2.0, 5],    # K5 boca
	[0.428, 0.29, 0.29, 0.42, 0.41, 0.66, 2.35, 2.0, 5],    # K6 base do nariz
	[0.432, 0.38, 0.308, 0.46, 0.415, 0.71, 2.5, 2.1, 5],   # K7 meio do nariz, maçãs
	[0.43, 0.5, 0.31, 0.53, 0.41, 0.76, 2.6, 2.1, 4],       # K8 olhos
	[0.452, 0.575, 0.305, 0.6, 0.40, 0.81, 2.6, 2.1, 4],    # K9 arcada, têmpora
	[0.45, 0.69, 0.33, 0.69, 0.37, 0.87, 2.4, 2.1, 3],      # K10 testa
	[0.405, 0.81, 0.32, 0.8, 0.31, 0.92, 2.2, 2.1, 3],      # K11 alto da testa
	[0.29, 0.92, 0.25, 0.92, 0.21, 0.965, 2.1, 2.1, 2],     # K12
	[0.145, 0.982, 0.13, 0.983, 0.11, 0.99, 2.0, 2.0, 0],   # K13
]
const SUB0 := 2         # divisões do anel do pescoço até K1


# ------------------------------------------------------------------ parâmetros por pessoa

static func _gene(j: Dictionary, k: String) -> float:
	return float((j["f"] as Dictionary).get(k, 0.0))


## Tudo o que a forma da cabeça precisa, em unidades da cabeça, e a moldura no corpo.
static func params(j: Dictionary) -> Dictionary:
	var H: float = j["H"]
	var hh: float = j["head_h"]
	var mat: float = j["mat"]
	var fdev: float = j["fdev"]
	var mdev: float = j["mdev"]
	var old: float = j["old"]
	var kid: float = j["kid"]
	var wt: float = j["wt"]
	var q := {}
	q["hh"] = hh
	q["origin"] = Vector3(0, float(j["chin"]), (-0.004 + 0.042 * float(j["kyph"])) * H)
	q["sx"] = 1.0 + 0.05 * _gene(j, "cabeca_larg") + 0.03 * maxf(wt - 0.4, 0.0)
	q["sz"] = 1.0 + 0.05 * _gene(j, "cabeca_comp")
	var fx := maxf(wt - 0.35, 0.0) * 1.6
	q["fx"] = fx
	var mr := float(j["mu"]) - lerpf(0.12, lerpf(0.44, 0.3, float(j["fem"])), float(j["dev"]))
	var fsv := lerpf(0.84, 1.0, mat) * (1.0 + 0.05 * _gene(j, "rosto_comp"))
	q["fsv"] = fsv
	# linhas-chave desta pessoa. Os ajustes do lado vêm em perfis suaves por linha (um ajuste só
	# numa linha faz sulco na bochecha).
	var W_JAW := [1.0, 1.0, 1.0, 0.9, 0.7, 0.45, 0.2, 0.05, 0.0, 0.0, 0.0, 0.0, 0.0]
	var W_CHEEK := [0.2, 0.45, 0.75, 1.0, 1.0, 0.85, 0.6, 0.35, 0.15, 0.0, 0.0, 0.0, 0.0]
	var W_KID := [0.0, 0.2, 0.45, 0.7, 0.85, 0.95, 1.0, 1.0, 1.0, 1.0, 0.85, 0.6, 0.3]
	var W_MAS := [0.0, 0.4, 0.9, 1.0, 0.7, 0.3, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	var jaw_g := 0.06 * _gene(j, "mandibula") + 0.05 * mdev - 0.035 * fdev + 0.01 * old - 0.1 * (1.0 - mat)
	var keys: Array = []
	for i in KEYS.size():
		var k: Array = (KEYS[i] as Array).duplicate()
		if i <= 8:
			k[1] = float(k[1]) * fsv
			k[3] = lerpf(float(k[3]), float(k[3]) * fsv, 0.8)
		var rs: float = k[2]
		rs *= 1.0 + jaw_g * float(W_JAW[i])
		rs += (0.035 * fx + 0.012 * _gene(j, "bochechas")) * float(W_CHEEK[i])
		rs += 0.02 * kid * float(W_KID[i])
		rs += 0.008 * maxf(mr, 0.0) * float(W_MAS[i])
		rs += 0.01 * _gene(j, "macas") * _g(float(i) - 6.0, 0, 1.3, 1)
		rs -= 0.008 * old * _g(float(i) - 8.5, 0, 1.2, 1)
		k[2] = rs
		k[0] = float(k[0]) - 0.035 * (1.0 - mat) * float(W_JAW[i]) + 0.03 * kid * _g(float(i) - 9.5, 0, 1.2, 1)
		match i:
			0:
				k[0] = float(k[0]) + 0.05 * fx + 0.02 * old
				k[1] = float(k[1]) - 0.035 * fx - 0.012 * old
			1:
				k[0] = float(k[0]) + 0.012 * _gene(j, "queixo_proj") * mat + 0.02 * fx
				k[1] = float(k[1]) - 0.01 * fx
			2:
				k[0] = float(k[0]) + 0.022 * _gene(j, "queixo_proj") * mat + 0.008 * mdev
				k[1] = float(k[1]) * (1.0 + 0.15 * _gene(j, "queixo"))
			8:
				k[0] = float(k[0]) + 0.004 * mdev - 0.004 * fdev
			9, 10:
				k[0] = float(k[0]) + 0.015 * _gene(j, "testa") + 0.012 * fdev
		keys.append(k)
	q["keys"] = keys
	# pontos do rosto
	var nl := (1.0 + 0.12 * _gene(j, "nariz_comp")) * (1.0 + 0.06 * old)
	var y_sn := 0.29 * fsv
	q["y_sn"] = y_sn
	q["y_nas"] = y_sn + 0.225 * fsv * nl
	q["y_tip"] = y_sn + (0.045 + 0.01 * _gene(j, "nariz_ponta")) * fsv * nl
	q["nw"] = (1.0 + 0.16 * _gene(j, "nariz_larg")) * lerpf(0.8, 1.0, mat) * (1.0 + 0.05 * mdev) * (1.0 + 0.06 * old)
	q["npr"] = 0.11 * lerpf(0.45, 1.0, mat) * (1.0 + 0.1 * mdev - 0.06 * fdev) * (1.0 + 0.1 * _gene(j, "nariz_comp") + 0.06 * _gene(j, "nariz_ponte"))
	q["nbr"] = (0.03 + 0.028 * _gene(j, "nariz_ponte")) * lerpf(0.25, 1.0, mat)
	var lsup := _gene(j, "labio_sup")
	q["y_st"] = y_sn - 0.075 * fsv * (1.0 + 0.12 * lsup)
	q["mw"] = 0.102 * (1.0 + 0.08 * _gene(j, "boca_larg")) * lerpf(0.78, 1.0, mat)
	var lab := _gene(j, "labios")
	q["la"] = (0.022 + 0.012 * lab) * (1.0 - 0.35 * old) * lerpf(0.7, 1.0, mat) * (1.0 + 0.08 * fdev)
	q["hu"] = (0.028 + 0.008 * lab) * (1.0 + 0.15 * lsup) * lerpf(0.75, 1.0, mat) * (1.0 - 0.3 * old)
	q["hl"] = (0.034 + 0.01 * lab) * lerpf(0.75, 1.0, mat) * (1.0 - 0.25 * old)
	q["ey"] = float(q["y_nas"]) - 0.035 * fsv
	q["ex"] = lerpf(0.158, 0.137, mat) * (1.0 + 0.05 * _gene(j, "olhos_dist"))
	q["y_br"] = float(q["ey"]) + 0.078 * fsv
	q["y_ch"] = 0.065 * fsv
	# o globo ocular quase não cresce: 8,5 mm no bebê, 12 mm no adulto
	q["re"] = lerpf(0.0092, 0.012, sqrt(mat)) / hh
	q["eye_fundo"] = _gene(j, "olhos_fundo")
	# olho aberto (graus): metade da largura, canto, altura das pálpebras
	var ot := _gene(j, "olhos_tam")
	var pal := _gene(j, "palpebra")
	# fenda do olho (graus no globo): canto de dentro e de fora, inclinação, altura das pálpebras.
	# A fenda é mais larga que o globo visto de frente (os cantos dão a volta nele).
	q["eye_am"] = -48.0 * (1.0 + 0.06 * ot) * lerpf(1.05, 1.0, mat) * (1.0 - 0.08 * maxf(pal, 0.0))
	q["eye_al"] = 56.0 * (1.0 + 0.06 * ot) * lerpf(1.05, 1.0, mat)
	q["eye_bm"] = -4.0
	q["eye_tilt"] = 4.0 + 7.0 * _gene(j, "olhos_incl") + 2.0 * maxf(pal, 0.0)
	q["eye_hu"] = (24.0 + 3.0 * ot - 5.0 * maxf(pal, 0.0)) * lerpf(1.1, 1.0, mat) * (1.0 - 0.15 * old)
	q["eye_hl"] = (21.0 + 2.0 * ot) * lerpf(1.05, 1.0, mat)
	q["pal"] = pal
	q["ear_h"] = 0.265 * (1.0 + 0.1 * _gene(j, "orelhas")) * (1.0 + 0.12 * old) * lerpf(0.78, 1.0, mat)
	q["ear_open"] = deg_to_rad(14.0 + 12.0 * _gene(j, "orelhas_abertas") + 6.0 * kid)
	q["genes"] = j["f"]
	q["old"] = old
	q["mat"] = mat
	q["mdev"] = mdev
	q["fdev"] = fdev
	q["kid"] = kid
	q["baby"] = j["baby"]
	return q


## Ponto da cabeça (unidades da cabeça) para o corpo.
static func to_body(q: Dictionary, p: Vector3) -> Vector3:
	var hh: float = q["hh"]
	return (q["origin"] as Vector3) + Vector3(p.x * float(q["sx"]), p.y, p.z * float(q["sz"])) * hh


static func from_body(q: Dictionary, p: Vector3) -> Vector3:
	var hh: float = q["hh"]
	var d := (p - (q["origin"] as Vector3)) / hh
	return Vector3(d.x / float(q["sx"]), d.y, d.z / float(q["sz"]))


## Centro do olho (unidades da cabeça), s = 1 esquerdo.
static func eye_center(q: Dictionary, s: int) -> Vector3:
	var ex: float = q["ex"]
	var ey: float = q["ey"]
	var re: float = q["re"]
	# fundo da órbita: superfície-base na altura do olho menos quase um raio do globo
	var zf := _key_r(q, 7, atan2(ex, 0.4)) * cos(atan2(ex, 0.4))
	return Vector3(ex * s, ey, zf - re * (0.95 + 0.25 * float(q["eye_fundo"])))


## Pontos dos ossos do rosto, no corpo.
static func landmarks(j: Dictionary) -> Dictionary:
	var q := params(j)
	var out := {}
	out["mandibula"] = to_body(q, Vector3(0, 0.42, 0.05))
	for s: int in [1, -1]:
		var e := eye_center(q, s)
		out["olho_%d" % s] = to_body(q, e)
		out["sobrancelha_%d" % s] = to_body(q, Vector3(float(q["ex"]) * s, float(q["y_br"]), e.z + float(q["re"]) * 1.4))
		out["boca_%d" % s] = to_body(q, Vector3(float(q["mw"]) * s, float(q["y_st"]), 0.4))
	out["topo"] = to_body(q, Vector3(0, 1, -0.02))
	out["centro"] = to_body(q, Vector3(0, 0.55, 0.02))
	var hh: float = q["hh"]
	out["raios"] = Vector3(0.335 * hh * float(q["sx"]), 0.5 * hh, 0.43 * hh * float(q["sz"]))
	return out


# ------------------------------------------------------------------ forma-base

## Raio e altura de uma linha-chave no azimute th (0 = frente).
static func _key(q: Dictionary, i: int, th: float) -> Vector2:
	var k: Array = (q["keys"] as Array)[i]
	var c := cos(th)
	var s := sin(th)
	var F: float = float(k[0]) if c >= 0.0 else float(k[4])
	var n: float = float(k[6]) if c >= 0.0 else float(k[7])
	var W: float = k[2]
	var r := 1.0 / pow(pow(absf(c) / F, n) + pow(absf(s) / W, n), 1.0 / n)
	var y: float = (float(k[1]) if c >= 0.0 else float(k[5])) * c * c + float(k[3]) * s * s
	return Vector2(r, y)


static func _key_r(q: Dictionary, i: int, th: float) -> float:
	return _key(q, i, th).x


static func _cr(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)


static func _g(dx: float, dy: float, sx: float, sy: float) -> float:
	return exp(-(dx * dx) / (sx * sx) - (dy * dy) / (sy * sy))


## Linha da raiz do cabelo (y em unidades da cabeça) pelo azimute absoluto.
static func hairline(q: Dictionary, a: float, receding: float) -> float:
	return hairline_at(hairline_table(q, receding), a)


## Pontos [ângulo, y] da linha da raiz para uma pessoa (monte uma vez, consulte com hairline_at).
static func hairline_table(q: Dictionary, receding: float) -> PackedVector2Array:
	var fsv: float = q["fsv"]
	var sb := lerpf(0.6, 0.5, float(q["mdev"]))
	var front := lerpf(0.86, 0.83, float(q["mat"])) * lerpf(1.0, fsv, 0.5) + receding * 0.07
	var temple := 0.765 * lerpf(1.0, fsv, 0.5) + receding * 0.1
	return PackedVector2Array([Vector2(0.0, front), Vector2(0.38, front - 0.005), Vector2(0.8, temple), Vector2(1.1, 0.7),
		Vector2(1.21, sb + 0.03), Vector2(1.32, sb), Vector2(1.42, 0.62), Vector2(1.78, 0.64), Vector2(2.15, 0.47),
		Vector2(2.6, 0.39), Vector2(PI, 0.38)])


static func hairline_at(pts: PackedVector2Array, a: float) -> float:
	for i in pts.size() - 1:
		if a <= pts[i + 1].x:
			return lerpf(pts[i].y, pts[i + 1].y, smoothstep(pts[i].x, pts[i + 1].x, a))
	return pts[pts.size() - 1].y


# ------------------------------------------------------------------ montagem

## Escreve a cabeça em `o`. `ring` = índices do anel do topo do pescoço (64, pela volta, de trás pela
## direita até a frente e de volta); `V` = posições do corpo. Devolve dados para o cabelo.
static func build(o: MO, j: Dictionary, lk: Dictionary, ring: PackedInt32Array, V: PackedVector3Array) -> Dictionary:
	var q := params(j)
	var hh: float = q["hh"]
	var nk: int = KEYS.size()
	# azimute e (r, y) do anel no espaço da cabeça
	var ring_th := PackedFloat32Array()
	var ring_ry: Array = []
	var prev_th := -INF
	for k in NC:
		var p := from_body(q, V[ring[k]])
		var th := atan2(p.x, p.z)
		while th < prev_th - PI:
			th += TAU
		prev_th = th
		ring_th.append(th)
		ring_ry.append(Vector2(Vector2(p.x, p.z).length(), p.y))
	# fileiras: (linha-chave inicial, t)
	var rows_def: Array = []
	for t in SUB0:
		rows_def.append([-1, float(t + 1) / SUB0])
	for i in nk - 1:
		var sub: int = (KEYS[i] as Array)[8]
		for t in sub:
			rows_def.append([i, float(t + 1) / sub])
	var nr := rows_def.size() + 1
	# grade de pontos-base: as fileiras da cabeça usam colunas juntas na frente (mais detalhe no
	# rosto); o anel do pescoço é costurado nelas em zíper
	var col_th := PackedFloat32Array()
	for k in NC:
		col_th.append(ring_th[k] - WARP * sin(ring_th[k]))
	var G := PackedVector3Array()
	G.resize(nr * NC)
	var ring_col: Array = []
	for k in NC:
		G[k] = from_body(q, V[ring[k]])
		ring_col.append(_ring_at(ring_th, ring_ry, col_th[k]))
	# linhas-chave por coluna (iguais em todas as fileiras da coluna)
	var kc: Array = []
	for k in NC:
		var th: float = col_th[k]
		var r0: Vector2 = ring_col[k]
		var col := PackedVector2Array()
		for m in nk:
			var kp := _key(q, m, th)
			if m <= 1:
				# o pescoço desta pessoa pode ser mais grosso que a papada da tabela: a borda
				# da mandíbula fica sempre por fora dele
				kp.x = maxf(kp.x, r0.x + (0.01 if m == 0 else 0.022))
				kp.y = maxf(kp.y, r0.y + (0.04 if m == 0 else 0.075))
			col.append(kp)
		col.append(col[nk - 1] + Vector2(-0.05, 0.01))
		kc.append(col)
	for ri in range(1, nr):
		var d: Array = rows_def[ri - 1]
		var ki: int = d[0]
		var t: float = d[1]
		for k in NC:
			var th: float = col_th[k]
			var r0: Vector2 = ring_col[k]
			var col: PackedVector2Array = kc[k]
			var p1: Vector2 = r0 if ki < 0 else col[ki]
			var p2: Vector2 = col[ki + 1]
			var p3: Vector2 = col[mini(ki + 2, nk)]
			var p0: Vector2 = r0 + (r0 - p2) * 0.3 if ki < 0 else (r0 if ki == 0 else col[ki - 1])
			var ry := _cr(p0, p1, p2, p3, t)
			G[ri * NC + k] = Vector3(sin(th) * ry.x, ry.y, cos(th) * ry.x)
	# normais-base pela grade
	var N := PackedVector3Array()
	N.resize(nr * NC)
	for ri in nr:
		for k in NC:
			var a := G[ri * NC + (k + 1) % NC] - G[ri * NC + (k + NC - 1) % NC]
			var b := G[mini(ri + 1, nr - 1) * NC + k] - G[maxi(ri - 1, 0) * NC + k]
			var n := b.cross(a)
			var c := G[ri * NC + k]
			if n.dot(c - Vector3(0, 0.5, 0)) < 0.0:
				n = -n
			N[ri * NC + k] = n.normalized()
	# relevo do rosto
	var P := PackedVector3Array()
	P.resize(nr * NC)
	for i in nr * NC:
		P[i] = G[i] + N[i] * _relief(q, G[i], N[i]) if i >= NC else G[i]
	# órbitas: na fenda a pele recua para trás do globo; em volta sobe aos poucos por cima das
	# cascas das pálpebras (a dobra aparece onde a pele cruza a casca)
	var re: float = q["re"]
	var eyes := [eye_center(q, 1), eye_center(q, -1)]
	for si in 2:
		var e: Vector3 = eyes[si]
		var s := 1 if si == 0 else -1
		for i in range(NC, nr * NC):
			var v := P[i] - e
			var rho := v.length()
			if rho > re * 2.4 or v.z < 0.0:
				continue
			var dir := v / rho
			var dl := _outside(q, v, s)
			if dl > 40.0:
				continue
			var rt := re * lerpf(0.9, 1.26, smoothstep(-2.0, 24.0, dl))
			var kk := re * 0.1
			var h := clampf(0.5 + 0.5 * (rt - rho) / kk, 0.0, 1.0)
			var rn := lerpf(rt, rho, h) - kk * h * (1.0 - h)
			# longe da fenda a pele volta ao lugar (só a órbita perto do olho afunda)
			var w := 1.0 - smoothstep(14.0, 40.0, dl)
			rn = lerpf(rho, rn, w)
			if rn < rho:
				P[i] = e + dir * rn
	# no corpo, com cor, camadas e ossos
	var paint := _paint(q, j, lk)
	var ids: Array = [ring]
	for ri in range(1, nr):
		var row := PackedInt32Array()
		for k in NC:
			var hp := P[ri * NC + k]
			var bp := to_body(q, hp)
			var nb := N[ri * NC + k]
			var pc: Array = paint.call(hp, ri)
			var th := atan2(hp.x, hp.z)
			var vi := o.add(bp, Vector3(nb.x / float(q["sx"]), nb.y, nb.z / float(q["sz"])), pc[0], M_SKIN,
				Vector2(th * 0.3 * hh, -bp.y), _weights(q, hp, ri), true)
			o.set_layers(vi, M_FUZZ + 16 * M_SKIN, pc[1], pc[2])
			row.append(vi)
		ids.append(row)
	_zip(o, ring, ring_th, ids[1], col_th)
	o.grid(ids.slice(1), true, true)
	# topo
	var top := to_body(q, Vector3(0, 1.0, -0.02))
	var pc_top: Array = paint.call(Vector3(0, 1.0, -0.02), nr)
	var ti := o.add(top, Vector3.UP, pc_top[0], M_SKIN, Vector2(0, -top.y), [[Bn.CABECA, 1.0]], true)
	o.set_layers(ti, M_FUZZ + 16 * M_SKIN, pc_top[1], pc_top[2])
	o.fan(ids[nr - 1], ti)
	for si in 2:
		var s := 1 if si == 0 else -1
		_eye(o, q, j, lk, s, eyes[si])
		_ear(o, q, lk, s, P, nr)
	return {"q": q, "grid": P, "rows": nr, "ids": ids}


## (r, y) do anel do pescoço no azimute th (interpolado entre os pontos do anel).
static func _ring_at(ths: PackedFloat32Array, ry: Array, th: float) -> Vector2:
	var n := ths.size()
	var t0: float = ths[0]
	var t := fposmod(th - t0, TAU) + t0
	for k in n:
		var a: float = ths[k]
		var b: float = ths[(k + 1) % n] + (TAU if k == n - 1 else 0.0)
		if t >= a and t <= b:
			return (ry[k] as Vector2).lerp(ry[(k + 1) % n], (t - a) / maxf(b - a, 1e-6))
	return ry[0]


## Costura dois anéis fechados com amostragens diferentes (ângulos crescentes, mesma volta).
static func _zip(o: MO, a: PackedInt32Array, ta: PackedFloat32Array, b: PackedInt32Array, tb: PackedFloat32Array) -> void:
	var na := a.size()
	var nb := b.size()
	var i := 0
	var k := 0
	var off := tb[0] - ta[0]
	while i < na or k < nb:
		var an: float = ta[(i + 1) % na] + (TAU if i + 1 >= na else 0.0)
		var bn: float = tb[(k + 1) % nb] + (TAU if k + 1 >= nb else 0.0) - off
		if k >= nb or (i < na and an <= bn):
			o.tri(a[i % na], b[k % nb], a[(i + 1) % na])
			i += 1
		else:
			o.tri(a[i % na], b[k % nb], b[(k + 1) % nb])
			k += 1


# ------------------------------------------------------------------ relevo

static func _relief(q: Dictionary, p: Vector3, n: Vector3) -> float:
	if p.z < -0.12:
		return 0.0
	var front := smoothstep(0.02, 0.22, p.z)
	var x := p.x
	var ax := absf(x)
	var y := p.y
	var d := 0.0
	var fsv: float = q["fsv"]
	var y_sn: float = q["y_sn"]
	var y_nas: float = q["y_nas"]
	var y_tip: float = q["y_tip"]
	var nw: float = q["nw"]
	var npr: float = q["npr"]
	var nbr: float = q["nbr"]
	var y_st: float = q["y_st"]
	var mw: float = q["mw"]
	var ey: float = q["ey"]
	var ex: float = q["ex"]
	var y_br: float = q["y_br"]
	var old: float = q["old"]
	var fx: float = q["fx"]
	var mat: float = q["mat"]
	var mdev: float = q["mdev"]
	var kid: float = q["kid"]
	# nariz: dorso do nasion à ponta, ponta arredondada, columela até a base, asas
	if ax < 0.14 * nw and y > y_sn - 0.03 and y < y_nas + 0.06:
		var prot := 0.0
		var w := 0.0
		if y >= y_tip:
			var t := clampf((y - y_tip) / (y_nas - y_tip), 0.0, 1.4)
			prot = lerpf(npr, nbr, pow(minf(t, 1.0), 0.75))
			# a ponta (bulbo) arredonda
			prot += 0.012 * _g(0, y - y_tip - 0.012, 1, 0.02) * npr / 0.11
			if t > 1.0:
				prot *= 1.0 - smoothstep(1.0, 1.35, t)
			w = lerpf(0.058, 0.044, smoothstep(0.0, 0.5, t)) * nw
		else:
			var u := clampf((y_tip - y) / maxf(y_tip - y_sn, 0.01), 0.0, 1.6)
			prot = lerpf(npr, 0.03, pow(minf(u, 1.0), 1.6))
			if u > 1.0:
				prot *= 1.0 - smoothstep(1.0, 1.5, u)
			w = lerpf(0.058, 0.05, u) * nw
		var qx := ax / maxf(w, 0.001)
		d += prot * pow(maxf(1.0 - qx * qx, 0.0), 1.4)
		# asas do nariz
		d += 0.03 * nw * _g(ax - 0.056 * nw, y - y_sn - 0.016 * fsv, 0.024 * nw, 0.02)
	# arcada e glabela
	var a_br := (0.01 + 0.02 * mdev * (1.0 + 0.6 * _sg(q, "sobrancelha_osso")) + 0.008 * _sg(q, "sobrancelha_osso")) * mat
	d += a_br * _g(ax - 0.11, y - y_br - 0.004, 0.13, 0.032)
	d += 0.6 * a_br * _g(x, y - y_br + 0.012, 0.05, 0.035)
	var side := smoothstep(-0.12, 0.12, p.z) / maxf(front, 0.05)
	# maçãs do rosto (na frente e no lado)
	d += side * (0.02 + 0.016 * _sg(q, "macas")) * lerpf(0.5, 1.0, mat) * _g(ax - 0.205, y - ey + 0.075 * fsv, 0.08, 0.045)
	# bochechas: gordura, bebê
	var cheek := 0.012 * _sg(q, "bochechas") + 0.035 * fx + 0.03 * kid - 0.012 * old * maxf(0.4 - fx, 0.0)
	d += side * cheek * _g(ax - 0.19, y - y_st - 0.035, 0.09, 0.07)
	# boca: projeção, lábios, linha da boca, cantos, filtro
	var la: float = q["la"]
	var hu: float = q["hu"]
	var hl: float = q["hl"]
	d += 0.012 * (1.0 + 0.5 * _sg(q, "labios")) * _g(x, y - y_st, 0.13, 0.06)
	if ax < mw * 1.3:
		var qx := ax / mw
		var xs := maxf(1.0 - qx * qx, 0.0)
		d += la * pow(xs, 0.5) * _g(0, y - y_st - hu * 0.45, 1, hu * 0.6)
		d += la * 1.15 * pow(xs, 0.6) * _g(0, y - y_st + hl * 0.42, 1, hl * 0.62)
		d -= 0.012 * pow(xs, 0.3) * _g(0, y - y_st, 1, 0.006)
	d -= 0.012 * _g(ax - mw, y - y_st, 0.016, 0.013)
	if y > y_st + hu * 0.8 and y < y_sn:
		d -= 0.005 * _g(x, 0, 0.011, 1)
	# queixo e sulco abaixo do lábio
	d += (0.016 + 0.02 * _sg(q, "queixo_proj") + 0.012 * mdev) * mat * _g(x, y - float(q["y_ch"]), 0.085 * (1.0 + 0.15 * _sg(q, "mandibula") + 0.1 * mdev), 0.045)
	d -= 0.011 * _g(x, y - (y_st - hl - 0.028 * fsv), 0.085, 0.016)
	# sulco nasogeniano
	var a := Vector2(0.075 * nw + 0.015, y_sn + 0.02)
	var b := Vector2(mw + 0.022, y_st - 0.035)
	var pp := Vector2(ax, y)
	var ab := b - a
	var tt := clampf((pp - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	var dist := (pp - (a + ab * tt)).length()
	d -= (0.004 + 0.012 * old + 0.004 * fx) * exp(-pow(dist / 0.011, 2.0)) * mat
	# olheira e bolsa, têmpora, papada lateral
	d -= 0.006 * (0.4 + old) * _g(ax - ex * 0.85, y - ey + 0.058 * fsv, 0.05, 0.014)
	d += 0.006 * old * _g(ax - ex, y - ey + 0.045 * fsv, 0.05, 0.014)
	d -= side * 0.012 * (0.3 + old) * _g(ax - 0.29, y - y_br - 0.03, 0.05, 0.06)
	d += side * 0.025 * old * (0.4 + fx) * _g(ax - 0.2, y - 0.09 * fsv, 0.06, 0.05)
	return d * front


static func _sg(q: Dictionary, k: String) -> float:
	return float((q.get("genes", {}) as Dictionary).get(k, 0.0))


# ------------------------------------------------------------------ pintura e ossos

static func _paint(q: Dictionary, j: Dictionary, lk: Dictionary) -> Callable:
	var skin: Color = lk["skin"]
	var hair: Color = lk["hair"]
	var lips: Color = lk["lips"]
	var style: String = lk["hair_style"]
	var beard: String = lk["beard"]
	var male_adult: bool = float(j["mdev"]) > 0.85
	if not male_adult:
		beard = "nenhuma"
	var old: float = q["old"]
	var receding := 0.0
	if male_adult:
		receding = clampf(float(j["age"]) / 60.0 - 0.35, 0.0, 1.0) * 0.8
	var brow_col := hair.darkened(0.12)
	if hair.get_luminance() > 0.6:
		brow_col = hair.darkened(0.3)
	var top_col := hair
	if style == "raspado":
		top_col = hair.lerp(skin, 0.35)
	var scalp := style != "careca"
	var fringe := style == "careca" and float(j["age"]) > 45.0
	var stubble := 0.0
	if male_adult:
		stubble = 0.1 if beard == "nenhuma" else (0.38 if beard == "rala" else 0.0)
	var y_sn: float = q["y_sn"]
	var y_st: float = q["y_st"]
	var mw: float = q["mw"]
	var hu: float = q["hu"]
	var hl: float = q["hl"]
	var ex: float = q["ex"]
	var y_br: float = q["y_br"]
	var fsv: float = q["fsv"]
	var mat: float = q["mat"]
	var thick := (1.0 + 0.35 * _gene(j, "sobrancelha_grossa")) * lerpf(1.0, 0.78, float(j["fdev"])) * lerpf(0.6, 1.0, mat)
	var x0 := 0.035
	var x1 := ex + 0.105
	var hl_tab := hairline_table(q, receding)
	var red := Color(0.78, 0.36, 0.33)
	return func(p: Vector3, _ri: int) -> Array:
		var ax := absf(p.x)
		var y := p.y
		var th := absf(atan2(p.x, p.z))
		var col := skin
		# lábios: contorno do vermelhão
		var sl := -1.0
		if p.z > 0.2 and ax < mw * 1.2:
			var qx := clampf(ax / mw, 0.0, 1.2)
			var xs := maxf(1.0 - qx * qx, 0.0)
			var bow := 1.0 + 0.16 * _g(ax - 0.028, 0, 0.02, 1) - 0.12 * _g(ax, 0, 0.012, 1)
			var yu := y_st + hu * pow(xs, 0.5) * bow
			var yl := y_st - hl * pow(xs, 0.65)
			sl = minf(yu - y, y - yl)
			if qx >= 1.0:
				sl = minf(sl, (mw - ax))
		# bochecha corada de leve
		if p.z > 0.15:
			col = col.lerp(red, 0.05 * _g(ax - 0.19, y - y_st - 0.07, 0.08, 0.07))
		# sombra da barba
		var beard_line := _beard_line(th, y_sn, y_st)
		var in_beard := minf(beard_line - y, (1.42 - th) * 0.3)
		if stubble > 0.0:
			var w := smoothstep(-0.02, 0.03, in_beard) * (1.0 - smoothstep(-0.01, 0.01, sl + 0.004))
			col = col.lerp(hair.darkened(0.2), stubble * w)
		# camada de cima: sobrancelha, barba, couro cabeludo
		var st := -1.0
		if p.z > 0.1 and ax < x1 + 0.03 and ax > x0 - 0.03:
			var ur := (ax - x0) / (x1 - x0)
			var u := clampf(ur, 0.0, 1.0)
			var yb := y_br - 0.004 + 0.016 * sin(PI * pow(u, 0.8)) - 0.012 * u
			# grossa e reta perto do nariz, afina até a ponta de fora
			var tb := lerpf(0.016, 0.004, u) * thick * sqrt(clampf(ur / 0.08, 0.0, 1.0)) * clampf((1.0 - ur) / 0.2, 0.0, 1.0)
			st = tb - absf(y - yb)
		match beard:
			"cheia":
				st = maxf(st, minf(in_beard, -(sl + 0.006)))
			"bigode", "cavanhaque":
				var mu := minf(minf(y_sn - 0.006 - y, y - (y_st + hu * 0.5)), mw + 0.012 - ax)
				st = maxf(st, minf(mu, p.z - 0.2))
				if beard == "cavanhaque":
					var gt := minf(minf(y_st - hl - 0.004 - y, 0.085 - ax), y + 0.02)
					st = maxf(st, minf(gt, p.z - 0.15))
		if scalp:
			var hl_y := hairline_at(hl_tab, th)
			var sc := y - hl_y
			if fringe:
				sc = minf(sc, minf(0.66 - y, (th - 1.0) * 0.4))
			st = maxf(st, sc)
		var tc := brow_col if (p.z > 0.1 and y > y_br - 0.06 and y < y_br + 0.06 and th < 1.0 and st < 0.04) else top_col
		if beard == "cheia" and y < y_sn:
			tc = hair
		return [col, Color(tc.r, tc.g, tc.b, st), Color(lips.r, lips.g, lips.b, sl)]


static func _beard_line(th: float, y_sn: float, y_st: float) -> float:
	var pts := [[0.0, y_sn - 0.008], [0.2, y_sn - 0.012], [0.32, y_st + 0.05], [0.6, y_st + 0.1], [0.95, 0.4], [1.25, 0.5], [1.45, 0.5]]
	for i in pts.size() - 1:
		if th <= float(pts[i + 1][0]):
			return lerpf(float(pts[i][1]), float(pts[i + 1][1]), smoothstep(float(pts[i][0]), float(pts[i + 1][0]), th))
	return 0.5


static func _weights(q: Dictionary, p: Vector3, ri: int) -> Array:
	var y_st: float = q["y_st"]
	var mw: float = q["mw"]
	var th := absf(atan2(p.x, p.z))
	var w := []
	# mandíbula: tudo abaixo da boca na frente e embaixo do queixo
	var wj := (1.0 - smoothstep(y_st - 0.04, y_st + 0.004, p.y)) * (1.0 - smoothstep(1.1, 1.6, th))
	wj *= 1.0 - smoothstep(0.32, 0.4, p.y)
	# pescoço perto do anel
	var wn := 0.35 * (1.0 - smoothstep(1.0, 3.0, float(ri)))
	# cantos da boca e sobrancelhas
	var s := 1 if p.x >= 0.0 else -1
	var wc := 0.7 * _g(absf(p.x) - mw, p.y - y_st, 0.03, 0.022) * float(p.z > 0.2)
	var wb := 0.6 * _g(absf(p.x) - float(q["ex"]), p.y - float(q["y_br"]), 0.07, 0.035) * float(p.z > 0.15)
	var wh := maxf(1.0 - wj - wn - wc - wb, 0.0)
	w.append([Bn.CABECA, wh])
	if wj > 0.01:
		w.append([Bn.MANDIBULA, wj])
	if wn > 0.01:
		w.append([Bn.PESCOCO, wn])
	if wc > 0.01:
		w.append([Bn.BOCA_E if s == 1 else Bn.BOCA_D, wc])
	if wb > 0.01:
		w.append([Bn.SOBRANCELHA_E if s == 1 else Bn.SOBRANCELHA_D, wb])
	if w.size() > 4:
		# fica com os 4 maiores (MeshOut normaliza)
		var lo := 0
		for i in w.size():
			if float(w[i][1]) < float(w[lo][1]):
				lo = i
		w.remove_at(lo)
	return w


# ------------------------------------------------------------------ olhos e pálpebras

## Borda das pálpebras (graus): x = de cima, y = de baixo, no ângulo horizontal a (+ para fora).
## Fora dos cantos as duas se encontram.
static func lid_edges(q: Dictionary, a: float) -> Vector2:
	var am: float = q["eye_am"]
	var al: float = q["eye_al"]
	var bm: float = q["eye_bm"]
	var bl: float = bm + float(q["eye_tilt"])
	var u := clampf((a - am) / (al - am), 0.0, 1.0)
	var base := lerpf(bm, bl, u)
	if a > al:
		base = bl + (a - al) * 0.25
	elif a < am:
		base = bm - (am - a) * 0.1
	return Vector2(base + float(q["eye_hu"]) * pow(sin(PI * pow(u, 0.85)), 0.7),
		base - float(q["eye_hl"]) * pow(sin(PI * pow(u, 1.15)), 0.85))


## Quanto (graus) um ponto do olho está fora da fenda (negativo = dentro).
static func _outside(q: Dictionary, v: Vector3, s: int) -> float:
	var a := rad_to_deg(atan2(v.x * s, v.z))
	var b := rad_to_deg(atan2(v.y, Vector2(v.x, v.z).length()))
	var ed := lid_edges(q, clampf(a, -120.0, 120.0))
	var d := maxf(b - ed.x, ed.y - b)
	d = maxf(d, maxf(float(q["eye_am"]) - a, a - float(q["eye_al"])))
	return d

## Direção no olho: alfa (horizontal, + para fora), beta (vertical), em radianos.
static func _edir(a: float, b: float, s: int) -> Vector3:
	return Vector3(sin(a) * cos(b) * s, sin(b), cos(a) * cos(b))


static func _eye(o: MO, q: Dictionary, j: Dictionary, lk: Dictionary, s: int, e: Vector3) -> void:
	var re: float = q["re"]
	var eb := Bn.OLHO_E if s == 1 else Bn.OLHO_D
	var lb := Bn.PALPEBRA_E if s == 1 else Bn.PALPEBRA_D
	var iris: Color = lk["eye_col"]
	var skin: Color = lk["skin"]
	# globo: polo na frente (a córnea sobe um pouco sobre a íris)
	var gams := [0.0, 9.0, 18.0, 25.0, 31.0, 38.0, 52.0, 72.0, 100.0, 140.0, 180.0]
	var nseg := 16
	var rows: Array = []
	var front := -1
	for gi in gams.size():
		var gam := deg_to_rad(float(gams[gi]))
		var bulge := 1.0 + 0.07 * maxf(1.0 - pow(gam / deg_to_rad(33.0), 2.0), 0.0)
		if gi == 0:
			var p := to_body(q, e + Vector3(0, 0, re * bulge))
			front = o.add(p, Vector3.BACK, iris, M_EYE, Vector2(0, 0), [[eb, 1.0]])
			continue
		var row := PackedInt32Array()
		for k in nseg:
			var ph := TAU * float(k) / nseg
			var dl := Vector3(sin(gam) * cos(ph), sin(gam) * sin(ph), cos(gam))
			var p := to_body(q, e + dl * re * bulge)
			var uv := Vector2(dl.x, dl.y) if gam < PI * 0.5 else Vector2(1.0, 1.0)
			row.append(o.add(p, dl, iris, M_EYE, uv, [[eb, 1.0]]))
		rows.append(row)
	o.fan(rows[0], front)
	o.grid(rows, true, false)
	# pálpebras: duas cascas sobre o globo; a de cima gira com o osso para piscar
	var am: float = q["eye_am"]
	var al: float = q["eye_al"]
	var cols := [-100.0, -78.0, am - 9.0, am, am + 8.0, am + 18.0, am + 31.0, 4.0, al - 31.0, al - 18.0, al - 8.0, al, al + 10.0, 84.0, 104.0]
	var up_edge := PackedFloat32Array()
	var lo_edge := PackedFloat32Array()
	for a: float in cols:
		var ed := lid_edges(q, a)
		up_edge.append(ed.x)
		lo_edge.append(ed.y)
	var lid := skin.darkened(0.05).lerp(Color(0.7, 0.4, 0.38), 0.06)
	var lash := (lk["hair"] as Color).darkened(0.55).lerp(Color(0.05, 0.04, 0.04), 0.5)
	var rim := skin.lerp(Color(0.75, 0.45, 0.42), 0.35)
	for upper: bool in [true, false]:
		var bones := [[lb, 1.0]] if upper else [[Bn.CABECA, 1.0]]
		var lrows: Array = []
		# fileiras: margem por dentro (r = 1.0), borda (1.075), e a casca até lá em cima/embaixo
		var fr := [[0.0, 1.0], [0.0, 1.075], [0.18, 1.085], [0.45, 1.09], [0.75, 1.09], [1.0, 1.08]]
		for f: Array in fr:
			var row := PackedInt32Array()
			for ci in cols.size():
				var a := deg_to_rad(float(cols[ci]))
				var be: float = up_edge[ci] if upper else lo_edge[ci]
				var b_end := 84.0 if upper else -80.0
				var bdeg := lerpf(be, b_end, float(f[0]))
				if float(f[0]) == 0.0 and float(f[1]) < 1.05:
					bdeg += -1.5 if upper else 1.5
				var dl := _edir(a, deg_to_rad(bdeg), s)
				var r: float = re * float(f[1])
				var p := to_body(q, e + dl * r)
				var c := lid
				var m := M_SKIN
				if float(f[1]) < 1.05:
					c = lash if upper else rim
					m = M_HAIR if upper else M_SKIN
				row.append(o.add(p, dl, c, m, Vector2(a * re, bdeg * 0.01 * re), bones))
			lrows.append(row)
		o.grid(lrows, false, false)
		if upper:
			# cílios: uma tira que sai da borda para a frente e para cima
			var r0: PackedInt32Array = lrows[1]
			var lrow := PackedInt32Array()
			for ci in cols.size():
				var a := deg_to_rad(float(cols[ci]))
				var w := clampf(1.0 - absf(float(cols[ci]) - 4.0) / (0.5 * (al - am) + 6.0), 0.0, 1.0)
				var dl := _edir(a, deg_to_rad(float(up_edge[ci]) + 6.0 * w), s)
				var p := to_body(q, e + dl * re * (1.075 + 0.16 * w))
				lrow.append(o.add(p, dl, lash, M_HAIR, Vector2(a * re, 0), bones))
			o.grid([r0, lrow], false, false)


# ------------------------------------------------------------------ orelhas

static func _ear(o: MO, q: Dictionary, lk: Dictionary, s: int, P: PackedVector3Array, nr: int) -> void:
	var eh: float = q["ear_h"]
	var ew := eh * 0.56
	var y_e := (float(q["y_br"]) + float(q["y_sn"])) * 0.5 - 0.015
	var side := _side_x(P, nr, y_e)
	var oc := Vector3((side - 0.012) * s, y_e, -0.035)
	var prot: float = q["ear_open"]
	var tilt := deg_to_rad(14.0)
	var nrm := Vector3(cos(prot) * s, 0, sin(prot))
	var back := Vector3(sin(prot) * s, 0, -cos(prot))
	var up := Vector3.UP
	var up2 := up * cos(tilt) + back * sin(tilt)
	var back2 := back * cos(tilt) - up * sin(tilt)
	var skin: Color = lk["skin"]
	var c_out := skin.lerp(Color(0.78, 0.42, 0.4), 0.08)
	var c_in := skin.darkened(0.12).lerp(Color(0.7, 0.35, 0.33), 0.1)
	var bones := [[Bn.CABECA, 1.0]]
	var nu := 15
	var phis := PackedFloat32Array()
	for k in nu:
		phis.append(deg_to_rad(lerpf(108.0, -112.0, float(k) / (nu - 1))))
	var outline := func(ph: float) -> Vector2:
		var w := ew * 0.5 * (0.85 if ph < -0.5 else 1.0)
		var bb := cos(ph) * w + ew * 0.42
		var yy := sin(ph) * eh * 0.5 * (1.05 if ph < 0.0 else 1.0)
		return Vector2(bb, yy)
	var conch := Vector2(ew * 0.25, -eh * 0.05)
	# frente: v = 0 borda, 1 concha; [v, altura para fora]
	var fv := [[0.0, 0.0], [0.08, 0.04], [0.2, 0.05], [0.36, 0.022], [0.55, 0.04], [0.78, 0.012], [1.0, -0.005]]
	var rows: Array = []
	for f: Array in fv:
		var row := PackedInt32Array()
		for k in nu:
			var ol: Vector2 = outline.call(phis[k])
			var v: float = f[0]
			var pp := ol.lerp(conch, v)
			var hgt: float = float(f[1]) * eh
			# a hélice não fecha embaixo: o lóbulo é liso e mais grosso
			if phis[k] < -1.0 and v > 0.0:
				hgt = lerpf(hgt, 0.035 * eh, smoothstep(-1.0, -1.6, phis[k]))
			var p := oc + back2 * pp.x + up2 * pp.y + nrm * (hgt + 0.03 * eh)
			var c := c_out if v < 0.3 else c_in
			row.append(o.add(to_body(q, p), nrm, c, M_SKIN, Vector2(pp.x, pp.y) * float(q["hh"]), bones, true))
		rows.append(row)
	o.grid(rows, false, false)
	# costas da orelha: da borda volta para a cabeça
	var bv := [0.0, 0.25, 0.6, 1.0]
	var brows: Array = []
	for bi in bv.size():
		var row := PackedInt32Array()
		for k in nu:
			var ol: Vector2 = outline.call(phis[k])
			var v: float = bv[bi]
			var pp := ol.lerp(Vector2(ew * 0.1, 0.0), v * 0.8)
			var p := oc + back2 * pp.x + up2 * pp.y + nrm * (0.03 * eh * (1.0 - v) - 0.03 * v * eh)
			row.append(o.add(to_body(q, p), -nrm, c_out, M_SKIN, Vector2(pp.x, pp.y) * float(q["hh"]), bones, true))
		brows.append(row)
	o.grid(brows, false, false)


static func _side_x(P: PackedVector3Array, nr: int, y: float) -> float:
	# meia largura da cabeça na altura y, perto da linha do ouvido
	var w := 0.25
	for i in range(NC, nr * NC):
		var p := P[i]
		if absf(p.y - y) < 0.03 and absf(p.z + 0.03) < 0.08:
			w = maxf(w, absf(p.x))
	return w
