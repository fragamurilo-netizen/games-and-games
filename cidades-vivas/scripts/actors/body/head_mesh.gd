extends RefCounted
## Cabeça esculpida, emendada no pescoço do corpo (sem costura): crânio, mandíbula, queixo,
## nariz com asas, lábios, maçãs do rosto, bochechas, órbitas, globos oculares com íris, pálpebras
## que piscam, cílios e orelhas.
##
## Unidade: a altura da cabeça (do queixo ao topo). Origem embaixo do queixo, z = 0 na linha do
## ouvido, +z para a frente, +x para a esquerda da pessoa. A forma sai de 13 "linhas-chave" (corte
## da frente, do lado e de trás, ligados por superelipse) passadas por Catmull-Rom, e o relevo do
## rosto entra pela normal. As medidas seguem a antropometria de um adulto (olhos no meio da
## cabeça, fenda do olho de 29 mm, nariz de 52 mm, boca de 50 mm) e mudam com os genes do rosto
## (Anatomy.FACE_GENES), a idade, o sexo, a gordura e o músculo.
##
## A pintura do rosto (sobrancelha, lábios, barba, couro cabeludo, corado, sardas, rugas) é feita
## no shader, por pixel, a partir da posição de repouso de cada ponto na cabeça (CUSTOM0) e dos
## parâmetros da pessoa (`face`, uniformes por instância): não depende da malha, então a borda
## sai nítida de perto.

const Bn = preload("res://scripts/actors/body/bones.gd")
const MakeHuman = preload("res://scripts/actors/body/makehuman.gd")
const MO = preload("res://scripts/actors/body/mesh_out.gd")
const Parts = preload("res://scripts/actors/body/hm08_parts.gd")

const NC := 64          # colunas: as mesmas do anel do topo do pescoço
const WARP := 0.66      # quanto as colunas se juntam na frente (mais detalhe no rosto)

const M_SKIN := 0
const M_HAIR := 4
const M_EYE := 5
const M_FACE := 10      # pele do rosto pintada no shader

# [r frente, y frente, r lado, y lado, r atrás, y atrás, expoente frente, expoente atrás, divisões até a próxima]
# O expoente diz o corte visto de cima: 2 é elipse; mais alto fica mais reto na frente (olhos e
# testa, onde o rosto é plano de lado a lado); mais baixo fica mais em ponta (boca e queixo).
const KEYS := [
	[0.36, 0.0, 0.278, 0.142, 0.305, 0.39, 1.55, 2.15, 3],    # 0 borda da mandíbula (mento estreito, gônio aberto)
	[0.386, 0.062, 0.262, 0.22, 0.34, 0.47, 1.65, 2.05, 3],   # 1 queixo
	[0.382, 0.138, 0.258, 0.285, 0.375, 0.53, 1.72, 2.05, 8], # 2 sulco do queixo
	[0.396, 0.214, 0.268, 0.348, 0.4, 0.585, 1.88, 2.05, 10], # 3 boca (a fileira passa na linha dos lábios)
	[0.404, 0.3, 0.286, 0.41, 0.415, 0.65, 2.05, 2.05, 7],    # 4 base do nariz
	[0.398, 0.39, 0.308, 0.46, 0.42, 0.7, 2.25, 2.15, 8],     # 5 meio do nariz, maçãs
	[0.388, 0.5, 0.318, 0.525, 0.418, 0.75, 2.4, 2.15, 7],    # 6 olhos (um pouco mais fundos e largos)
	[0.41, 0.575, 0.338, 0.595, 0.41, 0.8, 2.35, 2.15, 6],    # 7 arcada; têmpora preenchida
	[0.418, 0.688, 0.342, 0.685, 0.385, 0.86, 2.25, 2.15, 3], # 8 testa
	[0.378, 0.808, 0.328, 0.795, 0.33, 0.91, 2.15, 2.15, 3],  # 9 alto da testa
	[0.255, 0.915, 0.228, 0.915, 0.22, 0.958, 2.05, 2.15, 2], # 10 crânio menos em bulbo
	[0.118, 0.978, 0.112, 0.98, 0.105, 0.988, 2.0, 2.1, 0],   # 11 topo
]
const SUBJ := 4         # fileiras por baixo da mandíbula, do anel do pescoço até a borda
const K_EYE := 6
const K_MOUTH := 3


# ------------------------------------------------------------------ parâmetros por pessoa

static func _gene(j: Dictionary, k: String) -> float:
	return float((j["f"] as Dictionary).get(k, 0.0))


## Tudo o que a forma da cabeça precisa, em unidades da cabeça, e a moldura no corpo.
## Fica guardado em `j` (uma conta por pessoa).
static func params(j: Dictionary) -> Dictionary:
	if j.has("_hq"):
		return j["_hq"]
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
	var lean := maxf(0.3 - wt, 0.0) * 2.5
	q["lean"] = lean
	var mr := float(j["mu"]) - lerpf(0.12, lerpf(0.44, 0.3, float(j["fem"])), float(j["dev"]))
	var fsv := lerpf(0.84, 1.0, mat) * (1.0 + 0.05 * _gene(j, "rosto_comp"))
	q["fsv"] = fsv
	# linhas-chave desta pessoa. Os ajustes do lado vêm em perfis suaves por linha (um ajuste só
	# numa linha faz sulco na bochecha).
	var W_JAW := [1.0, 1.0, 0.9, 0.7, 0.45, 0.2, 0.05, 0.0, 0.0, 0.0, 0.0, 0.0]
	var W_CHEEK := [0.45, 0.75, 1.0, 1.0, 0.85, 0.6, 0.35, 0.15, 0.0, 0.0, 0.0, 0.0]
	var W_KID := [0.2, 0.45, 0.7, 0.85, 0.95, 1.0, 1.0, 1.0, 1.0, 0.85, 0.6, 0.3]
	var W_MAS := [0.4, 0.9, 1.0, 0.7, 0.3, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	var jaw_g := 0.06 * _gene(j, "mandibula") + 0.05 * mdev - 0.03 * fdev + 0.01 * old - 0.1 * (1.0 - mat)
	var keys: Array = []
	for i in KEYS.size():
		var k: Array = (KEYS[i] as Array).duplicate()
		if i <= 7:
			k[1] = float(k[1]) * fsv
			k[3] = lerpf(float(k[3]), float(k[3]) * fsv, 0.8)
		var rs: float = k[2]
		rs *= 1.0 + jaw_g * float(W_JAW[i])
		rs += (0.035 * fx + 0.012 * _gene(j, "bochechas") - 0.008 * lean + 0.006 * fdev) * float(W_CHEEK[i])
		rs += 0.02 * kid * float(W_KID[i])
		rs += 0.008 * maxf(mr, 0.0) * float(W_MAS[i])
		rs += 0.01 * _gene(j, "macas") * _g(float(i) - 5.0, 0, 1.3, 1)
		rs -= 0.008 * old * _g(float(i) - 7.5, 0, 1.2, 1)
		k[2] = rs
		k[0] = float(k[0]) - 0.035 * (1.0 - mat) * float(W_JAW[i]) + 0.03 * kid * _g(float(i) - 8.5, 0, 1.2, 1)
		# o rosto feminino é mais oval (queixo mais estreito); o masculino, mais quadrado
		k[6] = float(k[6]) + (0.12 * mdev - 0.04 * fdev + 0.1 * _gene(j, "mandibula")) * float(W_JAW[i]) + 0.25 * kid * float(W_CHEEK[i])
		match i:
			0:
				k[0] = float(k[0]) + 0.012 * _gene(j, "queixo_proj") * mat + 0.02 * fx
				k[1] = float(k[1]) - 0.01 * fx
			1:
				k[0] = float(k[0]) + 0.022 * _gene(j, "queixo_proj") * mat + 0.008 * mdev
				k[1] = float(k[1]) * (1.0 + 0.15 * _gene(j, "queixo"))
			7:
				k[0] = float(k[0]) + 0.004 * mdev - 0.004 * fdev
			8, 9:
				k[0] = float(k[0]) + 0.015 * _gene(j, "testa") + 0.01 * fdev
		keys.append(k)
	q["keys"] = keys
	# pontos do rosto
	var nl := (1.0 + 0.12 * _gene(j, "nariz_comp")) * (1.0 + 0.06 * old)
	var y_sn := 0.3 * fsv
	q["y_sn"] = y_sn
	q["y_nas"] = y_sn + 0.228 * fsv * nl
	q["y_tip"] = y_sn + (0.055 + 0.012 * _gene(j, "nariz_ponta")) * fsv * nl
	q["nw"] = (1.0 + 0.16 * _gene(j, "nariz_larg")) * lerpf(0.78, 1.0, mat) * (1.0 + 0.05 * mdev) * (1.0 + 0.06 * old)
	q["npr"] = 0.09 * lerpf(0.5, 1.0, mat) * (1.0 + 0.08 * mdev - 0.06 * fdev) * (1.0 + 0.1 * _gene(j, "nariz_comp") + 0.06 * _gene(j, "nariz_ponte"))
	q["nbr"] = (0.022 + 0.014 * _gene(j, "nariz_ponte")) * lerpf(0.3, 1.0, mat)
	var lsup := _gene(j, "labio_sup")
	q["y_st"] = y_sn - 0.088 * fsv * (1.0 + 0.1 * lsup)
	# a linha-chave da boca passa exatamente na linha dos lábios, que sobe um pouco para os cantos
	(keys[K_MOUTH] as Array)[1] = q["y_st"]
	q["dm"] = float((keys[K_MOUTH] as Array)[3]) - float(q["y_st"])
	q["mw"] = 0.108 * (1.0 + 0.08 * _gene(j, "boca_larg")) * lerpf(0.76, 1.0, mat)
	var lab := _gene(j, "labios")
	q["la"] = (0.016 + 0.009 * lab) * (1.0 - 0.35 * old) * lerpf(0.75, 1.0, mat) * (1.0 + 0.12 * fdev)
	q["hu"] = (0.031 + 0.01 * lab) * (1.0 + 0.12 * lsup) * lerpf(0.75, 1.0, mat) * (1.0 - 0.3 * old) * (1.0 + 0.08 * fdev)
	q["hl"] = (0.04 + 0.012 * lab) * lerpf(0.75, 1.0, mat) * (1.0 - 0.25 * old) * (1.0 + 0.08 * fdev)
	q["ey"] = float(q["y_nas"]) - 0.03 * fsv
	q["ex"] = lerpf(0.156, 0.137, mat) * (1.0 + 0.05 * _gene(j, "olhos_dist"))
	q["y_br"] = float(q["ey"]) + (0.07 + 0.008 * fdev) * fsv
	q["y_ch"] = 0.065 * fsv
	# Olhos. As pálpebras são a própria pele do rosto assentada numa esfera (raio `rl`) em volta
	# do globo (raio `re`, um pouco maior que o real, como em boneco: a esclera enche a fenda e o
	# rosto não precisa afundar tanto nos cantos). A fenda é recortada por pixel no shader. O globo
	# quase não cresce com a idade: por isso o olho da criança parece grande.
	var rl := lerpf(0.0150, 0.0175, sqrt(mat)) / hh
	var gap := 0.0012 / hh
	q["rl"] = rl
	q["re"] = rl - gap
	q["eye_fundo"] = _gene(j, "olhos_fundo")
	var ot := _gene(j, "olhos_tam")
	var pal := _gene(j, "palpebra")
	var esc := (1.0 + 0.06 * ot) * (1.0 + 0.04 * fdev)
	# ângulos em graus na esfera das pálpebras: canto de fora (o de dentro é o oposto), inclinação
	# da fenda, altura da pálpebra de cima e da de baixo, dobra da pálpebra
	var al := rad_to_deg(asin(clampf(0.066 * esc / rl, 0.2, 0.92)))
	q["eye_al"] = al
	q["eye_am"] = -al * (1.0 - 0.07 * maxf(pal, 0.0))
	q["eye_bm"] = -3.0
	q["eye_tilt"] = 5.5 + 6.0 * _gene(j, "olhos_incl") + 2.0 * maxf(pal, 0.0) + 1.5 * fdev
	q["eye_hu"] = (15.0 + 3.0 * ot - 4.0 * maxf(pal, 0.0) + 1.5 * fdev) * lerpf(1.12, 1.0, mat) * (1.0 - 0.2 * old)
	q["eye_hl"] = (14.0 + 2.0 * ot) * lerpf(1.05, 1.0, mat)
	q["eye_crease"] = maxf(8.0 - 9.0 * maxf(pal, 0.0) + 3.0 * maxf(-pal, 0.0), 0.0) * (1.0 - 0.3 * old)
	q["pal"] = pal
	q["ear_h"] = 0.265 * (1.0 + 0.1 * _gene(j, "orelhas")) * (1.0 + 0.12 * old) * lerpf(0.78, 1.0, mat)
	q["ear_open"] = deg_to_rad(9.0 + 9.0 * _gene(j, "orelhas_abertas") + 4.0 * kid)
	q["genes"] = j["f"]
	q["old"] = old
	q["mat"] = mat
	q["mdev"] = mdev
	q["fdev"] = fdev
	q["kid"] = kid
	q["baby"] = j["baby"]
	q["mr"] = mr
	# córnea: quase rente à superfície do rosto na altura do olho; centro do globo atrás dela
	var az := atan2(float(q["ex"]), 0.37)
	var z_cor := _key_r(q, K_EYE, az) * cos(az) + 0.002 + 0.004 * fdev - 0.007 * float(q["eye_fundo"])
	q["ez"] = z_cor + (gap - rl) / float(q["sz"])
	j["_hq"] = q
	return q


## Ponto da cabeça (unidades da cabeça) para o corpo.
static func to_body(q: Dictionary, p: Vector3) -> Vector3:
	var hh: float = q["hh"]
	return (q["origin"] as Vector3) + Vector3(p.x * float(q["sx"]), p.y, p.z * float(q["sz"])) * hh


static func from_body(q: Dictionary, p: Vector3) -> Vector3:
	var hh: float = q["hh"]
	var d := (p - (q["origin"] as Vector3)) / hh
	return Vector3(d.x / float(q["sx"]), d.y, d.z / float(q["sz"]))


## Centro do globo ocular (unidades da cabeça), s = 1 esquerdo.
static func eye_center(q: Dictionary, s: int) -> Vector3:
	return Vector3(float(q["ex"]) * s, q["ey"], q["ez"])


## O mesmo ponto em medida real (unidades da cabeça já com a largura e o comprimento da pessoa):
## é nesse espaço que o globo e as pálpebras são esferas e que o shader pinta o rosto.
static func eye_center_m(q: Dictionary, s: int) -> Vector3:
	return Vector3(float(q["ex"]) * float(q["sx"]) * s, q["ey"], float(q["ez"]) * float(q["sz"]))


## Pontos dos ossos do rosto, no corpo.
static func landmarks(j: Dictionary) -> Dictionary:
	var q := params(j)
	var out := {}
	out["mandibula"] = to_body(q, Vector3(0, 0.42, 0.05))
	for s: int in [1, -1]:
		var e := eye_center(q, s)
		out["olho_%d" % s] = to_body(q, e)
		out["sobrancelha_%d" % s] = to_body(q, Vector3(float(q["ex"]) * s, float(q["y_br"]), e.z + float(q["rl"]) * 1.15))
		out["boca_%d" % s] = to_body(q, Vector3(float(q["mw"]) * s, float(q["y_st"]), 0.37))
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
	var s2 := s * s
	if i == K_MOUTH and c >= 0.0:
		# a linha dos lábios é quase reta na frente e só sobe de verdade na bochecha
		s2 *= 0.25 + 0.75 * s2
	var y: float = (float(k[1]) if c >= 0.0 else float(k[5])) * (1.0 - s2) + float(k[3]) * s2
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
## Os ângulos são fixos (o shader usa os mesmos); só as alturas mudam.
static func hairline_table(q: Dictionary, receding: float) -> PackedVector2Array:
	var hp := hairline_params(q, receding)
	return PackedVector2Array([Vector2(0.0, hp.x), Vector2(0.38, hp.x - 0.012), Vector2(0.8, hp.y), Vector2(1.1, 0.645),
		Vector2(1.21, hp.z + 0.03), Vector2(1.32, hp.z), Vector2(1.42, 0.62), Vector2(1.78, 0.64), Vector2(2.15, 0.47),
		Vector2(2.6, 0.39), Vector2(PI, 0.38)])


## (altura na frente, na têmpora, da costeleta).
static func hairline_params(q: Dictionary, receding: float) -> Vector3:
	var fsv: float = q["fsv"]
	var sb := lerpf(0.6, 0.5, float(q["mdev"]))
	var front := lerpf(0.83, 0.8, float(q["mat"])) * lerpf(1.0, fsv, 0.5) - 0.012 * float(q["fdev"]) + receding * 0.075
	var temple := 0.725 * lerpf(1.0, fsv, 0.5) + receding * 0.11
	return Vector3(front, temple, sb)


static func hairline_at(pts: PackedVector2Array, a: float) -> float:
	for i in pts.size() - 1:
		if a <= pts[i + 1].x:
			return lerpf(pts[i].y, pts[i + 1].y, smoothstep(pts[i].x, pts[i + 1].x, a))
	return pts[pts.size() - 1].y


## Entradas do cabelo (0 a 0,8): homem adulto, com a idade.
static func receding_of(j: Dictionary) -> float:
	if float(j["mdev"]) > 0.85:
		var progression := clampf(float(j["age"]) / 60.0 - 0.35, 0.0, 1.0)
		return progression * clampf(0.64 + 0.47 * _gene(j, "testa"), 0.23, 0.92)
	return 0.0


# ------------------------------------------------------------------ montagem

## Escreve a cabeça em `o`. `ring` = índices do anel do topo do pescoço (64, pela volta, de trás pela
## direita até a frente e de volta); `V` = posições do corpo. Devolve dados para o cabelo, os
## parâmetros de pintura do rosto (`face`) e a emenda com o pescoço (`seam`, para igualar as normais).
static func build(o: MO, j: Dictionary, lk: Dictionary, ring: PackedInt32Array, V: PackedVector3Array, driver_only := false) -> Dictionary:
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
	# fileiras: (linha-chave inicial, t); -1 = por baixo da mandíbula
	var rows_k := PackedInt32Array()
	var rows_t := PackedFloat32Array()
	for t in SUBJ:
		rows_k.append(-1)
		rows_t.append(float(t + 1) / SUBJ)
	for i in nk - 1:
		var sub: int = (KEYS[i] as Array)[8]
		for t in sub:
			rows_k.append(i)
			rows_t.append(float(t + 1) / sub)
	var nr := rows_k.size() + 1
	# grade de pontos-base: as fileiras da cabeça usam colunas juntas na frente (mais detalhe no
	# rosto); o anel do pescoço é costurado nelas em zíper
	var col_th := PackedFloat32Array()
	var col_sin := PackedFloat32Array()
	var col_cos := PackedFloat32Array()
	for k in NC:
		var th := ring_th[k] - WARP * sin(ring_th[k])
		col_th.append(th)
		col_sin.append(sin(th))
		col_cos.append(cos(th))
	var G := PackedVector3Array()
	G.resize(nr * NC)
	var fx: float = q["fx"]
	for k in NC:
		G[k] = from_body(q, V[ring[k]])
		var th: float = col_th[k]
		var ath := absf(angle_difference(0.0, th))
		var r0 := _ring_at(ring_th, ring_ry, th)
		var col := PackedVector2Array()
		for m in nk:
			col.append(_key(q, m, th))
		# o pescoço desta pessoa pode ser mais grosso que a mandíbula da tabela: a borda fica
		# sempre um pouco por fora e acima dele
		col[0] = Vector2(maxf(col[0].x, r0.x + 0.014), maxf(col[0].y, r0.y + 0.03))
		col.append(col[nk - 1] + Vector2(-0.05, 0.01))
		var sn := col_sin[k]
		var cs := col_cos[k]
		var back := smoothstep(1.4, 2.4, ath)
		var front_w := 1.0 - smoothstep(0.6, 1.6, ath)
		for ri in range(1, nr):
			var ki := rows_k[ri - 1]
			var t := rows_t[ri - 1]
			var ry: Vector2
			if ki < 0:
				ry = _under_jaw(r0, col[0], t, back, fx * front_w)
			else:
				var p0: Vector2 = col[0] * 2.0 - col[1] if ki == 0 else col[ki - 1]
				ry = _cr(p0, col[ki], col[ki + 1], col[mini(ki + 2, nk)], t)
			G[ri * NC + k] = Vector3(sn * ry.x, ry.y, cs * ry.x)
	var N := _grid_normals(G, nr)
	# relevo do rosto
	var row_m := SUBJ
	for i in K_MOUTH:
		row_m += int((KEYS[i] as Array)[8])
	var P := _sculpt(q, G, N, nr, row_m)
	MakeHuman.face(P, j)
	# daqui em diante em medida real (x e z já com a largura e o comprimento da pessoa)
	var sx: float = q["sx"]
	var sz: float = q["sz"]
	var n_all := nr * NC
	var M := PackedVector3Array()
	M.resize(n_all)
	for i in n_all:
		var pp := P[i]
		M[i] = Vector3(pp.x * sx, pp.y, pp.z * sz)
	var lidw := PackedFloat32Array()
	lidw.resize(n_all)
	_orbits(q, M, nr, lidw)
	for i in range(NC, n_all):
		var pm := M[i]
		P[i] = Vector3(pm.x / sx, pm.y, pm.z / sz)
	if driver_only:
		var org: Vector3 = q["origin"]
		for pt in M:
			o.verts.append(org + pt * hh)
		return {"q": q, "grid": P, "rows": nr, "face": _face_params(q, j, lk)}
	var N2 := _grid_normals(M, nr)
	# --- vértices
	var org: Vector3 = q["origin"]
	var skin: Color = lk["skin"]
	# o anel do pescoço entra de novo, como vértices da cabeça (mesma posição e mesmos ossos do
	# corpo): o material do rosto não se mistura com o do corpo na emenda
	var copy := PackedInt32Array()
	for k in NC:
		var bi := ring[k]
		var ci := o.add(V[bi], o.norms[bi], skin, M_FACE, o.uv2s[bi], [[Bn.CABECA, 1.0]], true)
		for s2 in 4:
			o.bones[ci * 4 + s2] = o.bones[bi * 4 + s2]
			o.weights[ci * 4 + s2] = o.weights[bi * 4 + s2]
		var hp0 := (V[bi] - org) / hh
		o.set_custom(ci, Color(hp0.x, hp0.y, hp0.z, 1.0), Color(0, 0, 0, 0))
		copy.append(ci)
	var base := o.verts.size()
	var n_new := (nr - 1) * NC
	var pv := PackedVector3Array()
	var pn := PackedVector3Array()
	var pu2 := PackedVector2Array()
	var pb := PackedInt32Array()
	var pw := PackedFloat32Array()
	var pl := PackedFloat32Array()
	pv.resize(n_new)
	pn.resize(n_new)
	pu2.resize(n_new)
	pb.resize(n_new * 4)
	pw.resize(n_new * 4)
	pl.resize(n_new * 4)
	var y_st: float = q["y_st"]
	var mw: float = q["mw"]
	var ex: float = q["ex"]
	var y_br: float = q["y_br"]
	var B_HEAD := Bn.CABECA
	var w := 0
	for i in range(NC, n_all):
		var hp := P[i]
		var pm := M[i]
		var bp := org + pm * hh
		pv[w] = bp
		pn[w] = N2[i]
		pu2[w] = Vector2(atan2(hp.x, hp.z) * 0.3 * hh, -bp.y)
		var k4 := w * 4
		pl[k4] = pm.x
		pl[k4 + 1] = pm.y
		pl[k4 + 2] = pm.z
		pl[k4 + 3] = 1.0
		# ossos: cabeça; perto do anel, pescoço; no rosto, mandíbula, canto da boca, sobrancelha
		# e pálpebra de cima
		var ri := i / NC
		var wn := 0.0
		if ri <= SUBJ:
			wn = 0.4 * (1.0 - float(ri) / (SUBJ + 1))
		var wj := 0.0
		var wc := 0.0
		var wb := 0.0
		var wl := lidw[i]
		if hp.z > 0.05 and hp.y < y_br + 0.1:
			var ax := absf(hp.x)
			if hp.y < y_st + 0.01:
				var th := absf(atan2(hp.x, hp.z))
				wj = (1.0 - smoothstep(y_st - 0.04, y_st + 0.004, hp.y)) * (1.0 - smoothstep(1.1, 1.6, th))
				wj *= 1.0 - smoothstep(0.32, 0.4, hp.y)
			if hp.z > 0.2:
				var dx := (ax - mw) / 0.032
				var dy := (hp.y - y_st) / 0.024
				var e2 := dx * dx + dy * dy
				if e2 < 6.0:
					wc = 0.7 * exp(-e2)
				dx = (ax - ex) / 0.075
				dy = (hp.y - y_br) / 0.032
				e2 = dx * dx + dy * dy
				if e2 < 6.0:
					wb = 0.65 * exp(-e2) * (1.0 - wl)
		var wh := maxf(1.0 - wj - wn - wc - wb - wl, 0.0)
		pb[k4] = B_HEAD
		pw[k4] = wh
		var slot := 1
		if wl > 0.01:
			pb[k4 + slot] = Bn.PALPEBRA_E if hp.x >= 0.0 else Bn.PALPEBRA_D
			pw[k4 + slot] = wl
			slot += 1
		if wj > 0.01:
			pb[k4 + slot] = Bn.MANDIBULA
			pw[k4 + slot] = wj
			slot += 1
		if wn > 0.01:
			pb[k4 + slot] = Bn.PESCOCO
			pw[k4 + slot] = wn
			slot += 1
		if wc > 0.01 and slot < 4:
			pb[k4 + slot] = Bn.BOCA_E if hp.x >= 0.0 else Bn.BOCA_D
			pw[k4 + slot] = wc
			slot += 1
		if wb > 0.01 and slot < 4:
			pb[k4 + slot] = Bn.SOBRANCELHA_E if hp.x >= 0.0 else Bn.SOBRANCELHA_D
			pw[k4 + slot] = wb
			slot += 1
		var tot := 0.0
		for s2 in slot:
			tot += pw[k4 + s2]
		for s2 in slot:
			pw[k4 + s2] /= tot
		w += 1
	o.verts.append_array(pv)
	o.norms.append_array(pn)
	o.uv2s.append_array(pu2)
	o.bones.append_array(pb)
	o.weights.append_array(pw)
	o.lay_top.append_array(pl)
	var pc := PackedColorArray()
	pc.resize(n_new)
	pc.fill(skin)
	o.cols.append_array(pc)
	var pu := PackedVector2Array()
	pu.resize(n_new)
	pu.fill(Vector2(M_FACE, 0))
	o.uvs.append_array(pu)
	var sm := PackedByteArray()
	sm.resize(n_new)
	sm.fill(1)
	o.smooth.append_array(sm)
	var lb := PackedFloat32Array()
	lb.resize(n_new * 4)
	lb.fill(0.0)
	o.lay_bot.append_array(lb)
	var ids: Array = [copy]
	for ri in range(1, nr):
		var row := PackedInt32Array()
		row.resize(NC)
		var b0 := base + (ri - 1) * NC
		for k in NC:
			row[k] = b0 + k
		ids.append(row)
	_zip(o, copy, ring_th, ids[1], col_th)
	o.grid_fast(ids.slice(1), true)
	# topo
	var top := to_body(q, Vector3(0, 1.0, -0.02))
	var ti := o.add(top, Vector3.UP, skin, M_FACE, Vector2(0, -top.y), [[Bn.CABECA, 1.0]], true)
	o.set_custom(ti, Color(0, 1.0, -0.02 * sz, 1.0), Color(0, 0, 0, 0))
	o.fan(ids[nr - 1], ti)
	for s: int in [1, -1]:
		_eye(o, q, j, lk, s)
		_ear(o, q, lk, s, P, nr)
	return {"q": q, "grid": P, "rows": nr, "ids": ids, "face": _face_params(q, j, lk), "seam": [ring, copy]}


## Iguala as normais dos dois lados da emenda do pescoço (chame depois de `normals_from_tris`).
static func weld_seam(o: MO, head: Dictionary) -> void:
	var seam: Array = head.get("seam", [])
	if seam.size() < 2:
		return
	var a: PackedInt32Array = seam[0]
	var b: PackedInt32Array = seam[1]
	for k in a.size():
		var n := (o.norms[a[k]] + o.norms[b[k]]).normalized()
		o.norms[a[k]] = n
		o.norms[b[k]] = n


## Por baixo da mandíbula: do anel do pescoço (r0) até a borda (kb), em (raio, altura). Sobe pelo
## pescoço e chega na borda quase na horizontal (a quina do queixo e do maxilar); atrás vira a
## nuca, sem quina. `fat` enche a papada.
static func _under_jaw(r0: Vector2, kb: Vector2, t: float, back: float, fat: float) -> Vector2:
	var d := kb - r0
	var len := maxf(d.length(), 1e-5)
	var t0 := Vector2(0.0, 0.9 * len)
	var t1 := Vector2(0.8, 0.6).lerp(d / len, back).normalized() * (1.0 * len)
	var t2 := t * t
	var t3 := t2 * t
	var p := r0 * (2.0 * t3 - 3.0 * t2 + 1.0) + t0 * (t3 - 2.0 * t2 + t) + kb * (-2.0 * t3 + 3.0 * t2) + t1 * (t3 - t2)
	return p + Vector2(0.6, -0.8) * (0.06 * fat * sin(PI * t))


static func _grid_normals(G: PackedVector3Array, nr: int) -> PackedVector3Array:
	var N := PackedVector3Array()
	N.resize(nr * NC)
	var mid := Vector3(0, 0.5, 0)
	for ri in nr:
		var up := mini(ri + 1, nr - 1) * NC
		var dn := maxi(ri - 1, 0) * NC
		var r0 := ri * NC
		for k in NC:
			var a := G[r0 + (k + 1) % NC] - G[r0 + (k + NC - 1) % NC]
			var b := G[up + k] - G[dn + k]
			var n := b.cross(a)
			if n.dot(G[r0 + k] - mid) < 0.0:
				n = -n
			N[r0 + k] = n.normalized()
	return N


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

## Relevo do rosto: desloca cada ponto da grade pela normal (nariz, órbita, arcada, maçãs,
## bochechas, boca, queixo, sulcos). Um laço só, com tudo em variáveis locais.
static func _sculpt(q: Dictionary, G: PackedVector3Array, N: PackedVector3Array, nr: int, row_m: int) -> PackedVector3Array:
	var P := G.duplicate()
	var gn: Dictionary = q.get("genes", {})
	var fsv: float = q["fsv"]
	var y_sn: float = q["y_sn"]
	var y_nas: float = q["y_nas"]
	var y_tip: float = q["y_tip"]
	var nw: float = q["nw"]
	var npr: float = q["npr"]
	var nbr: float = q["nbr"]
	var y_st: float = q["y_st"]
	var dm: float = q["dm"]
	var mw: float = q["mw"]
	var ey: float = q["ey"]
	var ex: float = q["ex"]
	var y_br: float = q["y_br"]
	var y_ch: float = q["y_ch"]
	var old: float = q["old"]
	var fx: float = q["fx"]
	var lean: float = q["lean"]
	var mat: float = q["mat"]
	var mdev: float = q["mdev"]
	var fdev: float = q["fdev"]
	var kid: float = q["kid"]
	var la: float = q["la"]
	var hu: float = q["hu"]
	var hl: float = q["hl"]
	var g_brow := float(gn.get("sobrancelha_osso", 0.0))
	var g_macas := float(gn.get("macas", 0.0))
	var g_boch := float(gn.get("bochechas", 0.0))
	var g_lab := float(gn.get("labios", 0.0))
	var g_qp := float(gn.get("queixo_proj", 0.0))
	var g_mand := float(gn.get("mandibula", 0.0))
	var g_ponte := float(gn.get("nariz_ponte", 0.0))
	var g_fundo := float(gn.get("olhos_fundo", 0.0))
	var soft := lerpf(0.55, 1.0, mat)       # criança tem tudo mais suave
	var a_br := (0.008 + 0.02 * mdev * (1.0 + 0.6 * g_brow) + 0.007 * g_brow) * mat
	var a_orb := (0.01 + 0.006 * g_fundo + 0.005 * old + 0.004 * mdev) * lerpf(0.6, 1.0, mat)
	var a_zyg := (0.011 + 0.012 * g_macas + 0.004 * lean) * soft
	var a_apple := 0.008 + 0.01 * g_boch + 0.022 * fx + 0.02 * kid - 0.006 * lean - 0.004 * old
	var a_hollow := 0.006 * lean + 0.007 * old * maxf(0.5 - fx, 0.0) + 0.004 * mdev * maxf(0.4 - fx, 0.0)
	var a_chin := (0.018 + 0.02 * g_qp + 0.012 * mdev) * mat
	var chin_w := 0.085 * (1.0 + 0.15 * g_mand + 0.12 * mdev - 0.08 * fdev)
	var nl_a := Vector2(0.078 * nw + 0.012, y_sn + 0.024)
	var nl_b := Vector2(mw + 0.024, y_st - 0.04)
	var nl_ab := nl_b - nl_a
	var nl_len2 := nl_ab.length_squared()
	var a_nl := (0.003 + 0.01 * old + 0.004 * fx) * mat
	var y_ala := y_sn + 0.024 * fsv
	var nose_top := y_nas + 0.07
	var nose_bot := y_sn - 0.04
	for i in range(NC, nr * NC):
		var p := G[i]
		if p.z < -0.12:
			continue
		var front := smoothstep(0.02, 0.22, p.z)
		var x := p.x
		var ax := absf(x)
		var y := p.y
		var d := 0.0
		# --- nariz: dorso (do násio à ponta), ponta em bola e asas; vale o maior dos três, emendado
		if ax < 0.16 * nw + 0.02 and y > nose_bot and y < nose_top:
			var hd := 0.0
			var t := (y - y_tip) / (y_nas - y_tip)
			if t > -0.25:
				var tc := clampf(t, 0.0, 1.0)
				var prot := lerpf(npr * 0.97, nbr, pow(tc, 0.85)) + 0.007 * g_ponte * exp(-pow((t - 0.62) / 0.22, 2.0)) * mat
				if t > 1.0:
					prot *= 1.0 - smoothstep(1.0, 1.45, t)
				elif t < 0.0:
					prot *= 1.0 - smoothstep(0.0, 0.25, -t)
				var wd := lerpf(0.062, 0.05, tc) * nw + 0.006
				hd = prot * (1.0 - smoothstep(lerpf(0.3, 0.2, tc), 1.0, ax / wd))
			var dyt := (y - y_tip) / (0.04 if y > y_tip else 0.03)
			var ht := npr * exp(-pow(ax / (0.047 * nw), 2.0) - dyt * dyt)
			var dax := (ax - 0.055 * nw) / (0.027 * nw)
			var day := (y - y_ala) / 0.028
			var ha := 0.04 * nw * soft * exp(-dax * dax - day * day) * smoothstep(y_sn - 0.014, y_sn + 0.01, y)
			# o maior dos três, com emenda suave (norma 4: zero onde os três são zero)
			var h4 := hd * hd * hd * hd + ht * ht * ht * ht + ha * ha * ha * ha
			d += sqrt(sqrt(h4))
		# --- órbita: a pele afunda em volta do olho, entre a arcada, o nariz e a maçã
		var ox := (ax - ex) / 0.082
		var oy := (y - ey) / 0.05
		var oe := ox * ox + oy * oy
		if oe < 6.0:
			d -= a_orb * exp(-oe)
			# olheira (sulco embaixo) e bolsa com a idade
			var uy := (y - ey + 0.06 * fsv) / 0.022
			var ux := (ax - ex * 0.9) / 0.055
			d -= 0.004 * (0.4 + 1.2 * old) * exp(-ux * ux - uy * uy)
			uy = (y - ey + 0.046 * fsv) / 0.02
			d += 0.006 * old * exp(-ox * ox * 2.0 - uy * uy)
		# --- arcada da sobrancelha e glabela
		var by := (y - y_br - 0.006) / 0.03
		if absf(by) < 2.6:
			var bx := (ax - 0.115) / 0.12
			d += a_br * exp(-bx * bx - by * by)
			var gx := x / 0.05
			var gy := (y - y_br + 0.01) / 0.034
			d += 0.6 * a_br * exp(-gx * gx - gy * gy)
		var side := smoothstep(-0.12, 0.12, p.z) / maxf(front, 0.05)
		# --- maçã do rosto (osso), maçã da bochecha (gordura) e fundo da bochecha
		var zy := (y - ey + 0.09 * fsv) / 0.062
		if absf(zy) < 2.6:
			var zx := (ax - 0.212) / 0.078
			d += side * a_zyg * exp(-zx * zx - zy * zy)
		var cy := (y - y_sn - 0.03) / 0.055
		if absf(cy) < 2.6:
			var cx := (ax - 0.15) / 0.072
			d += a_apple * exp(-cx * cx - cy * cy)
		var hy := (y - y_st - 0.02) / 0.065
		if absf(hy) < 2.6:
			var hx := (ax - 0.205) / 0.062
			d -= side * a_hollow * exp(-hx * hx - hy * hy)
		# --- boca: volume em volta, lábios, cantos, filtro. A linha dos lábios é a fileira `row_m`
		# (afunda só ela: o vinco sai certo, sem depender de onde as fileiras caem).
		var ms2 := (x * x) / maxf(x * x + p.z * p.z, 1e-6)
		var my := y - y_st - dm * ms2 * (0.25 + 0.75 * ms2)
		if absf(my) < 0.2 and ax < 0.3:
			var mx2 := (x / 0.125) * (x / 0.125)
			d += 0.013 * (1.0 + 0.5 * g_lab) * soft * exp(-mx2 - pow((my - 0.012) / 0.07, 2.0))
			if ax < mw * 1.25:
				var qx2 := ax / mw
				var xs := maxf(1.0 - qx2 * qx2, 0.0)
				var bow := 1.0 + 0.22 * exp(-pow((ax - 0.03) / 0.022, 2.0)) - 0.2 * exp(-pow(ax / 0.016, 2.0))
				d += la * sqrt(xs) * bow * exp(-pow((my - hu * 0.5) / (hu * 0.6), 2.0))
				d += la * 1.25 * pow(xs, 0.6) * exp(-pow((my + hl * 0.48) / (hl * 0.62), 2.0))
				if i / NC == row_m:
					d -= (0.6 * la + 0.004) * pow(xs, 0.3)
			var kx := (ax - mw) / 0.022
			d -= 0.009 * exp(-kx * kx - pow(my / 0.018, 2.0))
			if my > hu * 0.85 and y < y_sn:
				d -= 0.004 * exp(-pow(x / 0.016, 2.0))
				d += 0.0025 * exp(-pow((ax - 0.027) / 0.012, 2.0))
			# sulco embaixo do lábio
			d -= 0.011 * exp(-pow(x / 0.085, 2.0) - pow((my + hl + 0.028 * fsv) / 0.02, 2.0))
		# --- queixo
		var qy := (y - y_ch) / 0.048
		if absf(qy) < 2.6:
			d += a_chin * exp(-pow(x / chin_w, 2.0) - qy * qy)
		# --- sulco nasogeniano
		if y < y_sn + 0.06 and y > y_st - 0.08 and ax < mw + 0.08:
			var pp := Vector2(ax, y)
			var tt := clampf((pp - nl_a).dot(nl_ab) / nl_len2, 0.0, 1.0)
			var dist := (pp - (nl_a + nl_ab * tt)).length()
			d -= a_nl * exp(-pow(dist / 0.02, 2.0))
		# --- têmpora e papada lateral
		if old > 0.0 or lean > 0.0:
			d -= side * 0.012 * (0.3 * lean + old) * exp(-pow((ax - 0.29) / 0.05, 2.0) - pow((y - y_br - 0.03) / 0.06, 2.0))
			d += side * 0.025 * old * (0.4 + fx) * exp(-pow((ax - 0.2) / 0.06, 2.0) - pow((y - 0.09 * fsv) / 0.05, 2.0))
		P[i] = p + N[i] * (d * front)
	# Nuca, mastoide e occipital: a superelipse deixa a parte de trás reta e o topo em bulbo.
	for i in range(NC, nr * NC):
		var p := G[i]
		if p.z > 0.02:
			continue
		var back := smoothstep(0.04, -0.22, p.z)
		var d2 := 0.0
		d2 += 0.022 * back * exp(-pow((p.y - 0.2) / 0.16, 2.0) - pow(p.x / 0.2, 2.0))
		d2 -= 0.016 * back * exp(-pow((p.y - 0.86) / 0.1, 2.0) - pow(p.x / 0.18, 2.0))
		d2 += 0.012 * exp(-pow((absf(p.x) - 0.24) / 0.055, 2.0) - pow((p.y - 0.36) / 0.07, 2.0)) * smoothstep(0.08, -0.12, p.z)
		P[i] = P[i] + N[i] * d2
	return P


static func _smax(a: float, b: float, k: float) -> float:
	var h := maxf(k - absf(a - b), 0.0) / k
	return maxf(a, b) + h * h * k * 0.25


## Na região dos olhos a pele assenta na esfera das pálpebras (em medida real, `M`): por dentro da
## fenda, que o shader recorta, e em volta dela, com a dobra da pálpebra de cima. Também devolve em
## `lidw` quanto cada ponto acompanha o osso da pálpebra (piscar): a de cima inteira, e a parte de
## dentro da fenda de modo que a borda de cima desça até a de baixo.
static func _orbits(q: Dictionary, M: PackedVector3Array, nr: int, lidw: PackedFloat32Array) -> void:
	var rl: float = q["rl"]
	var am: float = q["eye_am"]
	var al: float = q["eye_al"]
	var cr: float = q["eye_crease"]
	var hood := 0.03 + 0.05 * maxf(float(q["pal"]), 0.0) + 0.045 * float(q["old"])
	for s: int in [1, -1]:
		var c := eye_center_m(q, s)
		for i in range(NC, nr * NC):
			var v := M[i] - c
			var rho := v.length()
			if rho < rl:
				# nenhum ponto da pele fica por dentro da esfera (o globo apareceria atravessando)
				v *= rl / maxf(rho, 1e-5)
				rho = rl
				M[i] = c + v
			if v.z < rl * 0.15 or absf(v.x) > rl * 1.5 or absf(v.y) > rl * 1.45:
				continue
			var a := rad_to_deg(atan2(v.x * s, v.z))
			var b := rad_to_deg(asin(clampf(v.y / rho, -1.0, 1.0)))
			var ed := lid_edges(q, a)
			var top := ed.x + cr + 4.0
			var bot := ed.y - 8.0
			var ea := maxf(maxf(a - al, am - a), 0.0) / 18.0
			var eb := maxf(b - top, 0.0) / 26.0 + maxf(bot - b, 0.0) / 17.0
			var e := sqrt(ea * ea + eb * eb)
			if e >= 1.0:
				continue
			# só a pele perto da esfera assenta nela: o dorso do nariz e a arcada ficam onde estão
			var w := (1.0 - smoothstep(0.0, 1.0, e)) * (1.0 - smoothstep(1.4, 2.0, rho / rl))
			if w <= 0.0:
				continue
			# acima da dobra a pele fica um pouco para fora (a pálpebra entra por baixo dela)
			var target := rl * (1.0 + hood * smoothstep(ed.x + cr - 1.5, ed.x + cr + 3.5, b))
			M[i] = c + v * maxf(lerpf(1.0, target / rho, w), rl / rho)
			var u := (a - am) / (al - am)
			var wc := smoothstep(-0.04, 0.14, u) * smoothstep(-0.04, 0.14, 1.0 - u)
			var wv := 0.0
			if b >= ed.x:
				wv = 1.0 - smoothstep(ed.x + cr + 1.0, ed.x + cr + 14.0, b)
			else:
				wv = clampf((b - ed.y) / maxf(0.6 * (ed.x - ed.y), 0.5), 0.0, 1.0)
			lidw[i] = wv * wc * w


# ------------------------------------------------------------------ pintura (parâmetros do shader)

## Parâmetros da pintura do rosto para o shader (uniformes por instância), em medida real.
## Cor da sobrancelha: a do cabelo um pouco mais escura; cabelo claro ou branco puxa para o castanho.
## `gray` = parte dos fios brancos do cabelo: a sobrancelha embranquece junto, mais devagar.
static func brow_color(hair: Color, gray := 0.0) -> Color:
	var base := hair.darkened(0.15)
	if hair.get_luminance() > 0.55:
		if hair.s < 0.14:
			# cabelo branco ou cinza: sobrancelha grisalha, não castanha
			return hair.darkened(0.32)
		base = hair.darkened(0.4).lerp(Color(0.35, 0.3, 0.26), 0.4)
	return base.lerp(Color(0.6, 0.59, 0.57), 0.75 * smoothstep(0.25, 0.95, gray))


static func _face_params(q: Dictionary, j: Dictionary, lk: Dictionary) -> Dictionary:
	var skin: Color = lk["skin"]
	var hair: Color = lk["hair"]
	var lips: Color = lk["lips"]
	var style: String = lk["hair_style"]
	var beard: String = lk["beard"]
	var male_adult: bool = float(j["mdev"]) > 0.85
	if not male_adult:
		beard = "nenhuma"
	var receding := receding_of(j)
	var brow_col := brow_color(hair, float(lk.get("gray", 0.0)))
	var stubble := 0.0
	if male_adult:
		stubble = 0.16 if beard == "nenhuma" else (0.55 if beard == "rala" else 0.0)
		var mm := float(lk.get("beard_mm", -1.0))
		if mm >= 0.0 and beard in ["nenhuma", "rala"]:
			stubble = clampf(mm / 2.25, 0.0, 1.0)
		elif mm >= 0.0:
			# Com barba definida, o mesmo canal informa o volume do corte.
			stubble = clampf(mm / 25.0, 0.0, 1.0)
	var beard_id := 0.0
	match beard:
		"cheia": beard_id = 1.0
		"bigode": beard_id = 2.0
		"cavanhaque": beard_id = 3.0
	var scalp := 0.0
	match style:
		"careca": scalp = 2.0 if float(j["age"]) > 45.0 else 0.0
		"raspado": scalp = 0.6 + 0.4 * clampf(float(lk.get("hair_growth_mm", 0.0)) / 2.0, 0.0, 1.0)
		_: scalp = 1.0
	var fdev: float = j["fdev"]
	var mat: float = q["mat"]
	var sx: float = q["sx"]
	var thick := (1.0 + 0.35 * _gene(j, "sobrancelha_grossa")) * lerpf(1.0, 0.8, fdev) * lerpf(0.6, 1.0, mat)
	var hp := hairline_params(q, receding)
	var makeup := float(lk.get("makeup", 0.0))
	var mel := 1.0 - skin.get_luminance()
	var lash := (0.5 + 0.3 * fdev + 0.35 * makeup) * lerpf(0.6, 1.0, mat)
	return {
		"face_a": Vector4(float(q["ex"]) * sx, q["ey"], q["y_br"], thick),
		"face_b": Vector4(float(q["mw"]) * sx, q["y_st"], q["hu"], q["hl"]),
		"face_c": Vector4(q["y_sn"], stubble, beard_id, scalp),
		"face_d": Vector4(hp.x, hp.y, hp.z, q["old"]),
		"face_e": Vector4(brow_col.r, brow_col.g, brow_col.b, 0.5 + 0.5 * fdev - 0.2 * float(j["mdev"])),
		"face_f": Vector4(lips.r, lips.g, lips.b, makeup),
		"face_g": Vector4(hair.r, hair.g, hair.b, float(lk.get("freckles", 0.0))),
		"face_h": Vector4(q["nw"], q["fsv"], mel, float(q["kid"])),
		"face_i": Vector4(float(q["ez"]) * float(q["sz"]), q["eye_al"], q["eye_am"], q["eye_tilt"]),
		"face_j": Vector4(q["eye_hu"], q["eye_hl"], q["eye_crease"], lash),
		"face_k": Vector4(q["rl"], q["dm"], _gene(j, "sobrancelha_osso"), _gene(j, "olhos_incl")),
		"face_l": lk.get("details", Vector4.ZERO),
		"face_m": Parts.brow_box(float(lk.get("brow", 0.0))),
	}


# ------------------------------------------------------------------ olhos e pálpebras

## Borda das pálpebras (graus na esfera das pálpebras): x = de cima, y = de baixo, no ângulo
## horizontal a (+ para fora). Fora dos cantos as duas se encontram. O shader tem a mesma conta.
static func lid_edges(q: Dictionary, a: float) -> Vector2:
	var am: float = q["eye_am"]
	var al: float = q["eye_al"]
	var bm: float = q["eye_bm"]
	var bl: float = bm + float(q["eye_tilt"])
	var u := clampf((a - am) / (al - am), 0.0, 1.0)
	var base := lerpf(bm, bl, u)
	if a > al:
		base = bl + (a - al) * 0.3
	elif a < am:
		base = bm - (am - a) * 0.1
	return Vector2(base + float(q["eye_hu"]) * pow(sin(PI * pow(u, 0.82)), 0.72),
		base - float(q["eye_hl"]) * pow(sin(PI * pow(u, 1.12)), 0.9))


## Direção: alfa (horizontal, + para fora), beta (vertical), em graus.
static func _edir(a: float, b: float, s: int) -> Vector3:
	var ar := deg_to_rad(a)
	var br := deg_to_rad(b)
	return Vector3(sin(ar) * cos(br) * s, sin(br), cos(ar) * cos(br))


## `wear` (opcional) recebe os cílios como tiras de fios com transparência; sem ele, a pálpebra
## de cima leva só uma aba escura.
static func _eye(o: MO, q: Dictionary, j: Dictionary, lk: Dictionary, s: int, wear: MO = null) -> void:
	var re: float = q["re"]
	var rl: float = q["rl"]
	var eb := Bn.OLHO_E if s == 1 else Bn.OLHO_D
	var lb := Bn.PALPEBRA_E if s == 1 else Bn.PALPEBRA_D
	var iris: Color = lk["eye_col"]
	var skin: Color = lk["skin"]
	var hh: float = q["hh"]
	var org: Vector3 = q["origin"]
	var c := eye_center_m(q, s)
	# O raio da íris é independente da estatura.
	var iris_ang := asin(clampf(0.0059 / (re * hh), 0.1, 0.9))
	var uvk := 0.47 / sin(iris_ang)
	var gams := [0.0, 6.0, 12.0, 17.0, 21.0, 25.0, 31.0, 40.0, 52.0, 66.0, 82.0, 100.0]
	var nseg := 20
	var rows: Array = []
	var front := -1
	for gi in gams.size():
		var gam := deg_to_rad(float(gams[gi]))
		var bulge := 1.0 + 0.035 * maxf(1.0 - pow(gam / (iris_ang * 1.15), 2.0), 0.0)
		if gi == 0:
			front = o.add(org + (c + Vector3(0, 0, re * bulge)) * hh, Vector3.BACK, iris, M_EYE, Vector2(0, 0), [[eb, 1.0]])
			continue
		var row := PackedInt32Array()
		for k in nseg:
			var ph := TAU * float(k) / nseg
			var dl := Vector3(sin(gam) * cos(ph), sin(gam) * sin(ph), cos(gam))
			var uv := Vector2(dl.x, dl.y) * uvk if gam < PI * 0.5 else Vector2(1.5, 1.5)
			row.append(o.add(org + (c + dl * re * bulge) * hh, dl, iris, M_EYE, uv, [[eb, 1.0]]))
		rows.append(row)
	o.fan(rows[0], front)
	o.grid(rows, true, false)
	# --- margem das pálpebras: uma tira da borda (rente à pele) até encostar no globo. A de cima
	# gira com o osso da pálpebra e leva os cílios.
	var am: float = q["eye_am"]
	var al: float = q["eye_al"]
	var fem: float = j["fdev"]
	var makeup := float(lk.get("makeup", 0.0))
	var lash := (lk["hair"] as Color).darkened(0.6).lerp(Color(0.035, 0.03, 0.028), 0.7)
	var rim := skin.darkened(0.2).lerp(Color(0.62, 0.38, 0.36), 0.22)
	var lash_layer := float(Parts.PARTS.get_meta("lash_layer"))
	var lash_len := rl * (0.26 + 0.16 * fem + 0.3 * makeup) * lerpf(0.6, 1.0, float(q["mat"]))
	var na := 22
	var len_k := (0.035 + 0.05 * fem + 0.07 * makeup) * lerpf(0.6, 1.0, float(q["mat"]))
	for upper: bool in [true, false]:
		var r_out := PackedInt32Array()
		var r_in := PackedInt32Array()
		var r_lash := PackedInt32Array()
		var w_root := PackedInt32Array()
		var w_tip := PackedInt32Array()
		var sg := 1.0 if upper else -1.0
		var bones := [[lb, 1.0]] if upper else [[Bn.CABECA, 1.0]]
		for k in na + 1:
			var u := float(k) / na
			var a := lerpf(am + 0.3, al - 0.3, u)
			var ed := lid_edges(q, a)
			var be := ed.x if upper else ed.y
			var col := lash if upper else rim
			# afina nos cantos, onde as duas bordas se encontram
			var tp := minf(1.0, 0.5 * absf(ed.x - ed.y))
			var d_out := _edir(a, be + sg * 1.4 * tp, s)
			var d_in := _edir(a, be - sg * (2.6 if upper else 1.0) * tp, s)
			r_out.append(o.add(org + (c + d_out * (rl - 0.0025)) * hh, d_out, col, M_SKIN, Vector2.ZERO, bones))
			r_in.append(o.add(org + (c + d_in * (re - 0.004)) * hh, d_in, col.darkened(0.25), M_SKIN, Vector2.ZERO, bones))
			if wear != null:
				# Cílios: da borda da pálpebra para a frente (de frente parecem curtos, colados
				# à pálpebra; é de perfil que se vê o comprimento), os de cima virados para o alto e mais
				# compridos do meio para o canto de fora; os de baixo curtos e ralos.
				var reach := pow(sin(PI * clampf(u, 0.03, 0.97)), 0.5) * lerpf(0.7, 1.15, u) * (1.0 if upper else 0.45)
				var root := c + d_out * (rl - 0.0015)
				var way := (d_out * 0.9 + Vector3(0.12 * s * (u - 0.3), 0.26 * sg, 0.22)).normalized()
				var ir := wear.add(org + root * hh, Vector3(0, 0.3, 0.95), lash, Parts.M_FIBER, Vector2.ZERO, bones)
				var it := wear.add(org + (root + way * lash_len * reach) * hh, Vector3(0, 0.3, 0.95), lash, Parts.M_FIBER, Vector2.ZERO, bones)
				wear.set_tex(ir, Vector2(u, 0.5 - 0.004 * sg), lash_layer)
				wear.set_tex(it, Vector2(u, 0.5 - 0.47 * sg), lash_layer)
				w_root.append(ir)
				w_tip.append(it)
			elif upper:
				var wsh := pow(sin(PI * clampf(u, 0.0, 1.0)), 0.6) * lerpf(0.7, 1.2, u)
				var d_l := _edir(a, be + 1.4 * tp + 4.0 * wsh, s)
				r_lash.append(o.add(org + (c + d_l * rl * (1.0 + len_k * wsh)) * hh, Vector3(0, -0.6, 0.8), lash, M_HAIR, Vector2(a * 0.004, 0), bones))
		for k in na:
			var nrm := Vector3(0, -sg, 0.4)
			o.tri_n(r_out[k], r_in[k], r_out[k + 1], nrm)
			o.tri_n(r_out[k + 1], r_in[k], r_in[k + 1], nrm)
			if wear != null:
				wear.tri_n(w_root[k], w_tip[k], w_root[k + 1], Vector3(0, 0.3, 0.95))
				wear.tri_n(w_root[k + 1], w_tip[k], w_tip[k + 1], Vector3(0, 0.3, 0.95))
			elif upper:
				o.tri_n(r_out[k], r_lash[k], r_out[k + 1], Vector3(0, -0.5, 0.85))
				o.tri_n(r_out[k + 1], r_lash[k], r_lash[k + 1], Vector3(0, -0.5, 0.85))
	# carúncula: o cantinho rosado de dentro, entre a pálpebra e o globo
	var pink := Color(0.6, 0.36, 0.33)
	var ca := am + 4.5
	var cb: float = float(q["eye_bm"]) + 0.3
	var cd := _edir(ca, cb, s)
	var cen := o.add(org + (c + cd * (re + 0.003)) * hh, cd, pink, M_SKIN, Vector2.ZERO, [[Bn.CABECA, 1.0]])
	var cring := PackedInt32Array()
	for k in 8:
		var ph := TAU * float(k) / 8.0
		var dd := _edir(ca + cos(ph) * 6.5, cb + sin(ph) * 5.0, s)
		cring.append(o.add(org + (c + dd * (re - 0.002)) * hh, dd, pink.darkened(0.12), M_SKIN, Vector2.ZERO, [[Bn.CABECA, 1.0]]))
	for k in 8:
		o.tri_n(cring[k], cen, cring[(k + 1) % 8], cd)


# ------------------------------------------------------------------ orelhas

static func _ear(o: MO, q: Dictionary, lk: Dictionary, s: int, P: PackedVector3Array, nr: int) -> void:
	var eh: float = q["ear_h"]
	var ew := eh * 0.56
	var y_e := (float(q["y_br"]) + float(q["y_sn"])) * 0.5 - 0.015
	var side := _side_x(P, nr, y_e)
	var oc := Vector3((side - 0.022) * s, y_e, -0.009)
	var prot: float = q["ear_open"]
	var tilt := deg_to_rad(14.0)
	var nrm := Vector3(cos(prot) * s, 0, sin(prot))
	var back := Vector3(sin(prot) * s, 0, -cos(prot))
	var up := Vector3.UP
	var up2 := up * cos(tilt) + back * sin(tilt)
	var back2 := back * cos(tilt) - up * sin(tilt)
	var skin: Color = lk["skin"]
	var c_out := skin.lerp(Color(0.78, 0.42, 0.4), 0.1)
	var c_in := skin.darkened(0.16).lerp(Color(0.7, 0.35, 0.33), 0.14)
	var bones := [[Bn.CABECA, 1.0]]
	var nu := 17
	var phis := PackedFloat32Array()
	for k in nu:
		phis.append(deg_to_rad(lerpf(112.0, -116.0, float(k) / (nu - 1))))
	var outline := func(ph: float) -> Vector2:
		var w := ew * 0.5 * (0.82 if ph < -0.5 else 1.0)
		var bb := cos(ph) * w + ew * 0.42
		var yy := sin(ph) * eh * 0.5 * (1.05 if ph < 0.0 else 1.0)
		return Vector2(bb, yy)
	var conch := Vector2(ew * 0.25, -eh * 0.05)
	var thick := 0.058 * eh
	# frente: v = 0 borda, 1 concha; [v, altura para fora]: hélice enrolada, fossa, anti-hélice, concha funda
	var fv := [[0.0, 0.0], [0.07, 0.07], [0.16, 0.095], [0.26, 0.048], [0.36, 0.022], [0.48, 0.062], [0.62, 0.05], [0.78, -0.018], [1.0, -0.07]]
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
				hgt = lerpf(hgt, 0.035 * eh * (1.0 - v * 0.5), smoothstep(-1.0, -1.6, phis[k]))
			var p := oc + back2 * pp.x + up2 * pp.y + nrm * (hgt + thick)
			var c := c_out.lerp(c_in, smoothstep(0.2, 0.75, v))
			row.append(o.add(to_body(q, p), nrm, c, M_SKIN, Vector2(pp.x, pp.y) * float(q["hh"]), bones, true))
		rows.append(row)
	o.grid(rows, false, false)
	# costas da orelha: da borda volta para a cabeça
	var bv := [0.0, 0.2, 0.5, 0.8, 1.0]
	var brows: Array = []
	for bi in bv.size():
		var row := PackedInt32Array()
		for k in nu:
			var ol: Vector2 = outline.call(phis[k])
			var v: float = bv[bi]
			var pp := ol.lerp(Vector2(ew * 0.12, 0.0), v * 0.8)
			var p := oc + back2 * pp.x + up2 * pp.y + nrm * (thick * (1.0 - v) * cos(v * 1.2) - 0.035 * v * eh)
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
