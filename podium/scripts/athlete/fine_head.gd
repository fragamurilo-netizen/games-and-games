class_name FineHead
extends RefCounted
## Cabeça subdividida e expressões do rosto.
##
## A cabeça do atleta é a malha base com uma subdivisão a mais (receita em assets/humanos/makehuman/rosto_fino,
## feita por tools/content/gerar_rosto_fino.py), então segue todos os traços e continua lisa de perto.
##
## As expressões não são ossos nem blend shapes: o deslocamento de cada vértice em 16 canais fica numa textura só, igual
## para todo mundo (assets/humanos/makehuman/expressoes, por tools/content/gerar_expressoes.py), e rosto.gdshaderinc soma os
## canais ligados. Pele, dentes, língua, sobrancelha, cílios e barba leem a mesma textura, então andam juntos.
## O valor de cada canal é do MeshInstance3D (instance uniform): ligue com `FineHead.express(sk, {"sorriso_e": 0.8})`.

const CHANNELS := ["piscar_e", "piscar_d", "olhos_abertos", "aperta", "testa_dentro", "testa_fora", "franzir", "nariz",
	"sorriso_e", "sorriso_d", "triste", "boca", "labios_apertados", "labios_estica", "bico", "bochecha"]
const PARAMS := ["expr_a", "expr_b", "expr_c", "expr_d"]
# pálpebra de cima e de baixo no meio do olho esquerdo (vértices da malha base): a abertura do olho de cada pessoa
const LID_UP := 6785
const LID_DOWN := 13370
const LID_GAP := 0.0106            # a mesma abertura no rosto em que a piscada foi feita, com 1,75 m

static var _face_points := PackedInt32Array()     # cada vértice uma vez, mesmo nas costuras da textura
static var n := 0
static var ini := PackedInt32Array()
static var ref := PackedInt32Array()
static var wgt := PackedFloat32Array()
static var par := PackedInt32Array()
static var pwt := PackedFloat32Array()
static var tri := PackedInt32Array()     # já no sentido do jogo
static var weld := PackedInt32Array()
static var weld_n := 0
static var solo := PackedByteArray()     # 1: vértice da emenda com o corpo
static var idx := PackedInt32Array()     # triângulos da pele inteira: corpo e cabeça fina
static var bones := PackedInt32Array()
static var weights := PackedFloat32Array()
static var uv := PackedVector2Array()
static var ids: Dictionary = {}          # peça -> linha da textura de cada vértice
static var tex: ImageTexture
static var mouth: Dictionary = {}        # dentes e gengiva (tools/content/gerar_boca.py)
static var map_size := Vector2i(1024, 1)


## Lê a receita e a textura das expressões (thread principal, depois de MhBase.available()).
static func warm_up() -> void:
	if n > 0:
		return
	var d: Dictionary = MhBase._read_json(MhBase.DIR + "rosto_fino.json")
	var b := FileAccess.get_file_as_bytes(MhBase.DIR + "rosto_fino.bin")
	ini = _cut(b, d["ini"]).to_int32_array()
	ref = _cut(b, d["idx"]).to_int32_array()
	wgt = _cut(b, d["pes"]).to_float32_array()
	par = _cut(b, d["pais"]).to_int32_array()
	pwt = _cut(b, d["pesos"]).to_float32_array()
	weld = _cut(b, d["solda"]).to_int32_array()
	var t0 := _cut(b, d["tri"]).to_int32_array()
	var faces := _cut(b, d["faces"]).to_int32_array()
	weld_n = int(d["solda_n"])
	var nf := int(d["n"])
	tri.resize(t0.size())
	for t in range(0, t0.size(), 3):
		tri[t] = t0[t]
		tri[t + 1] = t0[t + 2]
		tri[t + 2] = t0[t + 1]
	var pd: Dictionary = MhBase._parts["pele"]
	var v: PackedInt32Array = pd["v"]
	var nb := v.size()
	# Só o domínio subdividido. Construído uma vez antes das tarefas paralelas.
	var seen := {}
	for i in ref:
		if not seen.has(i):
			seen[i] = true
			_face_points.append(i)
	var gone := PackedByteArray()
	var bidx: PackedInt32Array = pd["idx"]
	gone.resize(bidx.size() / 6)
	for f in faces:
		gone[f] = 1
	for f in gone.size():
		if gone[f] == 0:
			for k in 6:
				idx.append(bidx[f * 6 + k])
	for t in tri:
		idx.append(nb + t)
	# ossos, pesos e uv não dependem da pessoa
	uv = (pd["uv"] as PackedVector2Array).duplicate()
	bones = (pd["bones"] as PackedInt32Array).duplicate()
	weights = (pd["weights"] as PackedFloat32Array).duplicate()
	uv.resize(nb + nf)
	bones.resize((nb + nf) * 4)
	weights.resize((nb + nf) * 4)
	solo.resize(nf)
	for i in nf:
		solo[i] = 1 if ini[i + 1] - ini[i] == 1 else 0
		var q := Vector2.ZERO
		var acc := {}
		for k in 4:
			var w := pwt[i * 4 + k]
			if w <= 0.0:
				continue
			var p := par[i * 4 + k]
			q += uv[p] * w
			for z in 4:
				var bw := weights[p * 4 + z] * w
				if bw > 0.0:
					acc[bones[p * 4 + z]] = float(acc.get(bones[p * 4 + z], 0.0)) + bw
		uv[nb + i] = q
		var lst: Array = []
		for bb: int in acc:
			lst.append([bb, acc[bb]])
		lst.sort_custom(func(x: Array, y: Array) -> bool: return x[1] > y[1])
		var tot := 0.0
		for z in mini(4, lst.size()):
			tot += float(lst[z][1])
		for z in 4:
			bones[(nb + i) * 4 + z] = int(lst[z][0]) if z < lst.size() else 0
			weights[(nb + i) * 4 + z] = float(lst[z][1]) / tot if z < lst.size() else 0.0
	var e: Dictionary = MhBase._read_json(MhBase.DIR + "expressoes.json")
	map_size = Vector2i(int(e["largura"]), int(e["linhas"]))
	for k: String in e["ids"]:
		ids[k] = PackedInt32Array(e["ids"][k])
	tex = ImageTexture.create_from_image(Image.create_from_data(map_size.x, map_size.y * 32, false, Image.FORMAT_RGBAH,
		FileAccess.get_file_as_bytes(MhBase.DIR + "expressoes.bin")))
	_open_mouth()
	n = nf


static func _open_mouth() -> void:
	var d: Dictionary = MhBase._read_json(MhBase.DIR + "boca.json")
	var b := FileAccess.get_file_as_bytes(MhBase.DIR + "boca.bin")
	var out := {"labio": int(d["labio"]), "angulo": float(d["angulo"]), "eixo": Vector2(d["eixo"][0], d["eixo"][1]), "tri": _cut(b, d["tri"]).to_int32_array(),
		"cor": _cut(b, d["c"]).to_float32_array(), "fundo": _cut(b, d["fundo"]).to_int32_array()}
	for k: String in ["p", "n"]:
		var f := _cut(b, d[k]).to_float32_array()
		var v := PackedVector3Array()
		v.resize(f.size() / 3)
		for i in v.size():
			v[i] = Vector3(f[i * 3], f[i * 3 + 1], f[i * 3 + 2])
		out[k] = v
	out["lateral"] = _tooth_axis(out["cor"])
	mouth = out


## Cada coroa em gerar_boca.py tem sete anéis de 14 amostras e o
## centro da ponta. A gengiva é outra superfície. A coordenada vai de
## zero a um através da largura, inclusive nos molares inclinados.
static func _tooth_axis(colors: PackedFloat32Array) -> PackedFloat32Array:
	const SIDES := 14
	const COUNT := SIDES * 7 + 1
	var coord := PackedFloat32Array()
	coord.resize(colors.size() / 4)
	coord.fill(0.5)
	var i := 0
	while i + COUNT <= coord.size():
		if colors[i * 4 + 1] > 0.5:
			i += 1
			continue
		for j in COUNT - 1:
			var arc := cos(TAU * float(j % SIDES) / SIDES)
			coord[i + j] += 0.5 * signf(arc) * pow(absf(arc), 0.72)
		i += COUNT
	return coord


static func _cut(b: PackedByteArray, span: Array) -> PackedByteArray:
	return b.slice(int(span[0]), int(span[0]) + int(span[1]))


## Reforça a identidade no repouso, antes da subdivisão e do encaixe de pelos e
## acessórios. As mesmas proporções acompanham a pessoa em todas as provas.
## O referencial são as órbitas e a linha dos lábios. As regiões se sobrepõem
## aos poucos e não deslocam o globo ocular nem as bordas das pálpebras.
static func personalize(P: PackedVector3Array, J: Dictionary, spec: Dictionary) -> void:
	var genes: Dictionary = spec.get("genes", {})
	if genes.is_empty() or mouth.is_empty():
		return
	var center := ((J["l-eye"] as Vector3) + (J["r-eye"] as Vector3)) * 0.5
	var scale := float(spec.get("altura", 1.75)) / 1.75
	var lips := (P[int(mouth["labio"])].y - center.y) / scale
	var eye_x := absf((J["l-eye"] as Vector3).x - center.x) / scale
	var jaw := float(genes.get("mandibula", 0.0))
	var chin := float(genes.get("queixo", 0.0))
	var chin_z := float(genes.get("queixo_proj", 0.0))
	var cheeks := float(genes.get("macas", 0.0))
	var fullness := float(genes.get("bochechas", 0.0)) * 0.54
	var bridge := float(genes.get("nariz_ponte", 0.0))
	var nose := float(genes.get("nariz_larg", 0.0))
	var brow := float(genes.get("sobrancelha_osso", 0.0))
	var lip := float(genes.get("labios", 0.0))
	# Assimetrias independentes e pequenas, sem consumir o sorteio da prova.
	var pitch := float(genes.get("olhos_incl", 0.0))
	var slant := float(genes.get("orelhas_abertas", 0.0))
	var shift := float(genes.get("nariz_ponta", 0.0))
	var arch := float(spec.get("sobrancelha", 0.5)) - 0.5
	# A largura da mandíbula e o comprimento do terço inferior podem variar
	# separadamente. As medidas de deslocamento abaixo estão em milímetros.
	var portrait: Dictionary = spec.get("retrato", {})
	var length := float(portrait.get("face", 0.0))
	var taper := float(portrait.get("queixo", 0.0))
	var curve := float(portrait.get("zigoma", 0.0))
	var ridge := float(portrait.get("arco", 0.0))
	var mouth_w := float(portrait.get("boca", 0.0))
	var dorsum := float(portrait.get("ponte", 0.0))
	var ala := float(portrait.get("narina", 0.0))
	var cleft := float(portrait.get("sulco", 0.0))
	var projection := float(portrait.get("perfil", 0.0))
	var temple := float(portrait.get("tempora", 0.0))
	var jaw_angle := float(portrait.get("masseter", 0.0))
	var elevation := float(portrait.get("ponta", 0.0))
	var column := float(portrait.get("columela", 0.0))
	var cupid := float(portrait.get("cupido", 0.0))
	var corners := float(portrait.get("cantos", 0.0))
	var dimple := float(portrait.get("covinha", 0.0))
	var nose_axis := float(portrait.get("eixo_nariz", 0.0))
	var jaw_axis := float(portrait.get("eixo_maxilar", 0.0))
	var cheek_tilt := float(portrait.get("desnivel_maca", 0.0))
	var side_volume := float(portrait.get("lateral_face", 0.0))
	var bridge_curve := float(portrait.get("curva_nasal", 0.0))
	var lip_pillar := float(portrait.get("arco_labial", 0.0))
	var chin_corner := float(portrait.get("angulo_queixo", 0.0))
	var orbit_depth := float(portrait.get("sulco_orbital", 0.0))
	var brow_plane := float(portrait.get("arco_frontal", 0.0))
	var jaw_width := float(portrait.get("largura_maxilar", 0.0))
	var cheek_depth := float(portrait.get("projecao_malar", 0.0))
	var radix := float(portrait.get("raiz_nasal", 0.0))
	var mouth_depth := float(portrait.get("projecao_labios", 0.0))
	# O volume da gordura bucal ocupa a região abaixo da maçã, até o
	# masseter. A depressão nessa faixa aparece aos poucos com a idade.
	var female := str(spec.get("sexo", "m")) == "f"
	var age := smoothstep(20.0, 41.0, float(spec.get("idade", 25)))
	var leanness := clampf(float(spec.get("musculo", 0.5)) - float(spec.get("gordura", 0.3)), -0.5, 0.85)
	var pad := clampf(0.73 + 0.24 * fullness - 0.26 * leanness - 0.26 * age, 0.28, 1.0)
	var bridge_len := 1.35 + 0.61 * bridge + 0.41 * dorsum
	for i in _face_points:
		var p := (P[i] - center) / scale
		if p.z < -0.068 or p.y > 0.065 or p.y < -0.137:
			continue
		var x := absf(p.x)
		var side := signf(p.x)
		var front := smoothstep(-0.068, -0.020, p.z)
		var plane := smoothstep(-0.012, 0.016, p.z)
		var low := p.y - lips
		var orbit := Vector2((x - eye_x) / 0.020, p.y / 0.010)
		var socket := smoothstep(1.0, 2.6, orbit.length_squared())
		var corner := Vector2((x - 0.023) / 0.013, low / 0.010)
		var chin_mask := Vector2(x / 0.030, (low + 0.032) / 0.020)
		var malar := Vector2((x - 0.043) / 0.025, (p.y + 0.025) / 0.023)
		var bone := Vector2((x - 0.059) / 0.022, (low + 0.010) / 0.029)
		var brow_mask := Vector2((x - 0.035) / 0.022, (p.y - 0.018) / 0.011)
		var tip := Vector2(x / 0.017, (p.y + 0.036) / 0.016)
		var cheek := exp(-malar.length_squared()) * front
		var jawline := exp(-bone.length_squared()) * front
		var base := exp(-chin_mask.length_squared()) * front
		var arch_mask := exp(-brow_mask.length_squared()) * front
		var nose_mask := exp(-tip.length_squared()) * plane
		var lip_mask := exp(-pow(low / 0.009, 2.0) - pow(x / 0.023, 2.0)) * plane
		var hollow := Vector2((x - 0.043) / 0.021, (low - 0.007) / 0.025)
		var wing := Vector2((x - 0.014) / 0.008, (p.y + 0.042) / 0.009)
		var dorsal := Vector2(x / 0.011, (p.y + 0.019) / 0.020)
		var philtrum := Vector2(x / 0.0038, (low - 0.014) / 0.007)
		var muscle := exp(-hollow.length_squared()) * front
		var nasal := exp(-wing.length_squared()) * plane
		var mouth_arc := exp(-corner.length_squared()) * plane
		var d := Vector3.ZERO
		d.x = jawline * (side * (5.5 * jaw + 1.8 * fullness) + 0.9 * slant)
		d.x += cheek * (side * 2.25 * cheeks + 0.7 * pitch) + base * shift * 1.1
		d.x += nose_mask * (x / 0.016 * side * 2.3 * nose + 0.9 * shift)
		d.y = -base * 3.0 * chin + cheek * (1.8 * cheeks + 0.65 * side * slant)
		d.y += arch_mask * (1.3 * side * pitch + 2.1 * arch)
		d.y += mouth_arc * (0.65 + side * slant)
		d.z = jawline * 1.9 * jaw + base * 3.8 * chin_z
		d.z += cheek * (1.95 * cheeks + fullness) + arch_mask * (1.15 * brow - 0.40)
		d.z += nose_mask * (1.5 * bridge + 0.7 * shift) + lip_mask * (0.8 + 0.9 * lip)
		# Maçã arredondada ou alta e marcada. A depressão abaixo recua
		# gradualmente até o masseter. O queixo pode ser largo ou afilado.
		d.x += side * (cheek * 1.95 * curve + jawline * (2.2 * taper - 1.3 * length))
		d.x += (p.x / 0.020) * base * 2.7 * taper
		d.z += (cheek * 1.86 - muscle * 0.95) * curve + muscle * fullness * 1.90
		d.y += cheek * curve * 2.3 - length * 4.3 * smoothstep(0.025, 0.093, -p.y) * front
		d.z += base * (2.8 * projection - 2.3 * maxf(cleft, 0.0) * exp(-pow(x / 0.005, 2.0)))
		# Ponte, asas do nariz e arco do lábio têm perfis distintos. O
		# filtro orbital mantém as pálpebras encaixadas nos olhos originais.
		d.z += exp(-dorsal.length_squared()) * (2.5 * dorsum + bridge) * front
		d.x += side * (1.95 * nasal * ala + 2.4 * mouth_arc * mouth_w)
		d.y += nasal * (0.85 * ala - 0.5 * shift)
		d.z += nose_mask * 2.5 * projection - nasal * 1.25 * ala
		d.z -= exp(-philtrum.length_squared()) * (0.50 + 0.5 * cleft) * plane
		d.y += arch_mask * 2.3 * ridge * clampf((x - eye_x) / 0.014, -1.0, 1.0)
		d.z += arch_mask * 1.5 * ridge
		# A têmpora recua acima do arco zigomático, sem deslocar a raiz
		# do cabelo. O ângulo do maxilar não depende da largura do queixo.
		var hollow_t := Vector2((x - 0.064) / 0.012, (p.y - 0.013) / 0.023)
		d.x += side * 3.4 * temple * exp(-hollow_t.length_squared()) * front
		d.y -= 4.3 * jaw_angle * jawline
		d.z -= 2.2 * jaw_angle * jawline
		# Rodar a ponta não alonga a base inteira do nariz.
		var septum := Vector2(x / 0.0045, (p.y + 0.043) / 0.008)
		d.y += (elevation * 2.45 - bridge_len) * nose_mask - 1.45 * column * exp(-septum.length_squared()) * plane
		d.z += column * 1.2 * exp(-septum.length_squared()) * plane
		# A ponta avança à frente da asa e recobre a columela. Dar
		# projeção somente à parte central preserva a abertura das narinas.
		d.z += (1.36 - 0.46 * elevation) * nose_mask - 0.52 * nasal
		# O arco entre os cantos da boca se abre suavemente nas laterais.
		# A linha inteira acompanha a largura, inclusive o lábio inferior.
		d.x += side * 1.55 * mouth_arc
		d.y += 1.05 * mouth_arc
		# Desenha os dois picos do arco do cupido acima da linha da boca.
		# Os cantos sobem juntos para que os lábios continuem selados.
		var bow := Vector2((x - 0.005) / 0.004, (low - 0.006) / 0.005)
		var dip := Vector2((x - 0.032) / 0.006, (low - 0.004) / 0.007)
		d.y += (1.55 * corners * mouth_arc + 1.25 * cupid * exp(-bow.length_squared()) * plane)
		d.z -= 1.25 * dimple * exp(-dip.length_squared()) * plane
		# O arco zigomático chega à têmpora. A borda inferior fica
		# definida com pouca gordura subcutânea. A massa do queixo
		# desce em direção ao ângulo da mandíbula, sem alargar a boca.
		var ridge_y := p.y + 0.023 - 0.31 * (x - 0.039)
		var arc := exp(-pow((x - 0.049) / 0.023, 2.0) - pow(ridge_y / 0.014, 2.0)) * front
		var cheek_pad := cheek * (1.0 - smoothstep(-0.044, -0.013, p.y))
		var mandibular := exp(-pow((x - 0.048) / 0.021, 2.0) - pow((low + 0.020 - 0.27 * (x - 0.046)) / 0.014, 2.0)) * front
		d.x += side * (-1.15 + 0.51 * curve) * arc
		d.x += side * (0.58 + 0.81 * jaw_angle) * mandibular
		d.y -= 1.52 * age * cheek_pad
		d.z += (-0.67 + 0.59 * leanness) * arc - (0.59 * leanness + 0.44 * age) * muscle
		# Transição contínua do zigoma à bochecha e desta ao
		# maxilar. A face externa recua menos em atletas jovens.
		var outer := exp(-pow((x - 0.061) / 0.017, 2.0) - pow((p.y + 0.049) / 0.024, 2.0)) * front
		d.z += (1.20 + 2.10 * pad) * muscle
		d.x += side * (0.38 + 2.05 * pad) * outer
		# O ângulo do maxilar pode ser largo, mas o osso converge
		# abaixo dele, onde termina o masseter e começa o queixo.
		d.x -= side * (1.06 if female else 0.41) * mandibular
		d.z += mandibular * (0.82 + 0.40 * jaw_angle)
		# Cada hemiface tem relevo próprio. Deslocamentos em milímetros,
		# sob as máscaras contínuas do nariz, zigoma e ângulo da mandíbula.
		d.x += jaw_axis * (1.52 * mandibular + 0.86 * base)
		d.x += nose_axis * (1.05 * nose_mask + 0.55 * nasal)
		d.y += cheek_tilt * side * (1.40 * arc + 0.61 * cheek_pad)
		d.z += side_volume * side * (1.32 * outer + 0.89 * muscle)
		# A crista do nariz muda de perfil sem alargar as narinas.
		# O filtro encontra as duas cristas acima do arco do cupido.
		var bridge_tip := exp(-dorsal.length_squared()) * plane
		d.z += bridge_curve * (2.3 * bridge_tip - 0.82 * nose_mask)
		var crest := exp(-pow((x - 0.0047) / 0.0033, 2.0) - pow((low - 0.011) / 0.0066, 2.0))
		d.z += lip_pillar * (0.87 * crest * plane + 0.65 * lip_mask)
		# O queixo pode terminar em curva ou em dois ângulos suaves.
		var edge := smoothstep(0.004, 0.023, x)
		d.x += side * chin_corner * base * edge * 2.9
		d.y += chin_corner * base * (0.55 - 2.45 * edge)
		d.z += chin_corner * base * (2.45 * edge - 0.71)
		# Passagem da pálpebra inferior à maçã. A máscara orbital no
		# fim da função mantém o encaixe e a animação do olho.
		var tear := Vector2((x - eye_x + 0.006) / 0.016, (p.y + 0.016 - (x-eye_x)*0.21) / 0.006)
		d.z -= orbit_depth * exp(-tear.length_squared()) * front * 1.15
		# O perfil acima do olho varia de modo independente da ponta
		# nasal. A glabela une o arco frontal à raiz, abaixo da testa.
		var glabella := exp(-pow(x / 0.015, 2.0) - pow((p.y - 0.011) / 0.013, 2.0)) * plane
		d.z += brow_plane * (2.4 * arch_mask + 1.2 * glabella)
		d.z += radix * (2.4 * glabella + 1.1 * bridge_tip)
		d.x += side * radix * 0.85 * bridge_tip
		# Varia a base e a frente da face sem deslocar a linha que
		# fecha a boca. A projeção dos lábios acompanha as comissuras.
		d.x += side * jaw_width * (3.05 * jawline + 1.49 * mandibular)
		d.z += cheek_depth * (2.55 * cheek + 1.65 * arc - 0.85 * muscle)
		d.y += cheek_depth * (0.86 * arc - 0.54 * cheek_pad)
		d.z += mouth_depth * (1.78 * lip_mask + 0.75 * mouth_arc)
		# As maçãs já têm volume na base. Limita só a soma dos ajustes
		# extremos, deixando espaço para o movimento do sorriso.
		var peak := smoothstep(0.0, 1.0, cheek)
		d = d.lerp(d.limit_length(4.5), peak)
		P[i] += d * (0.001 * scale * socket)


## Troca a cabeça da superfície da pele pela subdividida. `a` são os vetores da malha base; P, os pontos do corpo todo.
static func refine(a: Array, P: PackedVector3Array) -> void:
	var pos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var nrm: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var col: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var u2: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	var c0: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM0]
	var c1: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM1]
	var nb := pos.size()
	pos.resize(nb + n)
	nrm.resize(nb + n)
	col.resize(nb + n)
	u2.resize(nb + n)
	c0.resize((nb + n) * 4)
	c1.resize((nb + n) * 4)
	for i in n:
		var p := Vector3.ZERO
		for k in range(ini[i], ini[i + 1]):
			p += P[ref[k]] * wgt[k]
		pos[nb + i] = p
		var c := Color(0, 0, 0, 0)
		var q := Vector2.ZERO
		var v0 := Vector4.ZERO
		var v1 := Vector4.ZERO
		for k in 4:
			var w := pwt[i * 4 + k]
			if w <= 0.0:
				break
			var r := par[i * 4 + k]
			c += col[r] * w
			q += u2[r] * w
			var o := r * 4
			v0 += Vector4(c0[o], c0[o + 1], c0[o + 2], c0[o + 3]) * w
			v1 += Vector4(c1[o], c1[o + 1], c1[o + 2], c1[o + 3]) * w
		col[nb + i] = c
		u2[nb + i] = q
		var j := (nb + i) * 4
		c0[j] = v0.x; c0[j + 1] = v0.y; c0[j + 2] = v0.z; c0[j + 3] = v0.w
		c1[j] = v1.x; c1[j + 1] = v1.y; c1[j + 2] = v1.z; c1[j + 3] = v1.w
	var ns := PackedVector3Array()
	ns.resize(weld_n)
	for t in range(0, tri.size(), 3):
		var i0 := tri[t]
		var i1 := tri[t + 1]
		var i2 := tri[t + 2]
		var o := pos[nb + i0]
		var f := (pos[nb + i2] - o).cross(pos[nb + i1] - o)
		ns[weld[i0]] += f
		ns[weld[i1]] += f
		ns[weld[i2]] += f
	for i in n:
		nrm[nb + i] = nrm[par[i * 4]] if solo[i] == 1 else ns[weld[i]].normalized()
	a[Mesh.ARRAY_VERTEX] = pos
	a[Mesh.ARRAY_NORMAL] = nrm
	a[Mesh.ARRAY_COLOR] = col
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = u2
	a[Mesh.ARRAY_CUSTOM0] = c0
	a[Mesh.ARRAY_CUSTOM1] = c1
	a[Mesh.ARRAY_BONES] = bones
	a[Mesh.ARRAY_WEIGHTS] = weights
	a[Mesh.ARRAY_INDEX] = idx


## Tangente tirada só da normal, igual a rosto_tangente() no shader: com as duas ele descobre quanto a cabeça girou.
static func tangent(v: Vector3) -> Vector3:
	var ax := Vector3(0, 1, 0) if absf(v.x) > 0.7 else Vector3(1, 0, 0)
	return (ax - v * v.dot(ax)).normalized()


## Liga a superfície às expressões: tangente e CUSTOM2 = (normal em repouso, linha da textura).
## Até o vértice `body` (o corpo, na pele), quem não tem expressão é pulado: ali o shader não usa nada disto.
static func attach(a: Array, id: PackedInt32Array, body := 0) -> int:
	var nrm: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var tg := PackedFloat32Array()
	var c2 := PackedFloat32Array()
	tg.resize(nrm.size() * 4)
	c2.resize(nrm.size() * 4)
	tg.fill(0.0)
	c2.fill(0.0)
	for i in nrm.size():
		if i < body and id[i] == 0:
			continue
		var v := nrm[i]
		var t := tangent(v)
		var j := i * 4
		tg[j] = t.x; tg[j + 1] = t.y; tg[j + 2] = t.z; tg[j + 3] = 1.0
		c2[j] = v.x; c2[j + 1] = v.y; c2[j + 2] = v.z
		c2[j + 3] = id[i] if i < id.size() else 0
	a[Mesh.ARRAY_TANGENT] = tg
	a[Mesh.ARRAY_CUSTOM2] = c2
	return Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT


## Linhas da textura para a pele com a cabeça fina.
static func skin_ids() -> PackedInt32Array:
	if not ids.has("_pele"):
		var out: PackedInt32Array = (ids["pele"] as PackedInt32Array).duplicate()
		out.append_array(ids["fina"])
		ids["_pele"] = out
	return ids["_pele"]


## Abertura do olho desta pessoa em relação à do rosto em que a piscada foi feita, a escala do corpo e a pálpebra em repouso.
static func fit(P: PackedVector3Array, H: float, rest := 0.18) -> Vector4:
	var k := H / 1.75
	var gap := (P[LID_UP].y - P[LID_DOWN].y) / (LID_GAP * k)
	# Uma órbita estreita pede menos fechamento de repouso. A pálpebra
	# ainda percorre a abertura completa no último instante da piscada.
	# A expressão e a direção do olhar também descem a pálpebra.
	# Preserve a abertura da íris em repouso, sobretudo nos olhos estreitos.
	var lowered := rest * lerpf(0.29, 0.61, smoothstep(0.78, 1.28, gap))
	# O centro da órbita esculpida pode estar até 2 mm abaixo
	# do centro do globo. Calibre a íris de repouso pela abertura
	# de cada rosto. A pálpebra superior cobre um pouco mais a íris.
	var eye := MhBase._centroid(P, MhBase._parts["olho_e"]["v"])
	var center := (P[LID_UP].y + P[LID_DOWN].y) * 0.5
	center -= (P[LID_UP].y - P[LID_DOWN].y) * 0.35 * lowered
	var bias := clampf(center - eye.y + 0.00054 * k, -0.00175 * k, 0.00028 * k)
	# UV2 mede 0,5 em 6,1 mm. A compensação acompanha a rotação
	# dos olhos, sem mover a geometria das pálpebras ou a lágrima.
	return Vector4(clampf(gap, 0.6, 1.7), k, lowered, bias * (0.5 / 0.0061))


static func setup(m: ShaderMaterial) -> void:
	m.set_shader_parameter("expr_tex", tex)
	m.set_shader_parameter("expr_rows", map_size.y)


## Expressão do rosto: canais de CHANNELS com valor de 0 a 1 (os que faltam ficam em 0).
static func express(sk: Skeleton3D, e: Dictionary) -> void:
	var mi := sk.get_node_or_null("Mesh") as MeshInstance3D
	if mi == null:
		return
	var v := PackedFloat32Array()
	v.resize(16)
	for k: String in e:
		var i := CHANNELS.find(k)
		if i >= 0:
			v[i] = float(e[k])
	express_v(mi, v)


## O mesmo, com os 16 valores já na ordem de CHANNELS (sem procurar nomes a cada quadro).
static func express_v(mi: MeshInstance3D, v: PackedFloat32Array) -> void:
	for g in 4:
		mi.set_instance_shader_parameter(PARAMS[g], Vector4(v[g * 4], v[g * 4 + 1], v[g * 4 + 2], v[g * 4 + 3]))
