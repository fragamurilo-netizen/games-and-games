class_name AthleteBody
extends RefCounted
## Monta o corpo de um atleta: malha MakeHuman com a forma da pessoa (altura, músculo, gordura,
## etnia, rosto), a casca do uniforme (justa ou solta), cabelo e tênis. O desenho do uniforme é
## feito no shader pela posição de repouso, então a troca de país é só cor.
## Pés em y = 0, frente em +Z, esquerda da pessoa em +X.
##
## `spec`: {sexo, idade, altura, musculo, gordura, etnia, genes, pele, cabelo, cabelo_cor, barba,
##          olhos, folga_cima, folga_baixo, tenis}

const Bn = preload("res://scripts/athlete/bones.gd")
const FMT := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
const POLISH := ["#00000000", "#bc1539", "#68152e", "#e65a4c", "#66396d", "#1e3c83", "#207e75", "#efe6df", "#ce897f"]
const HAIRS := {
	"curto1": "short01", "curto2": "short02", "curto3": "short03", "curto4": "short04", "baguncado": "curto_baguncado",
	"rabo": "ponytail01", "tranca": "tranca_francesa", "coque": "coque_solto", "afro": "afro01", "chanel": "blunt_bob",
	"chanel2": "bob_curvo", "ondulado": "bob01", "topete": "hair_05",
	"coque2": "coque_liso", "tranca2": "tranca_lisa", "longo": "long01",
	"franja": "blunt_bob_franja", "invertido": "bob_invertido", "bob2": "bob02", "trancinha": "braid01",
}
# penteados em fitas de fios (HairCards); os de HAIRS que não estão aqui são os cartões do MakeHuman
const FIOS := {
	"taper_baixo":"curto", "risca_curva":"social", "franja_partida":"franjinha", "afro_taper":"afro",
	"cachos_moicano":"cacheado", "bob_curto":"chanel", "ondas_longas":"longo", "coque_no":"coque",
	"rabo_longo":"rabo_alto", "rabo_gomos":"rabo_alto", "tranca_longa":"tranca", "trancas_boxe":"tranca",
	"ivy":"social", "topo_plano":"afro", "afro_lateral":"afro", "frances":"franjinha", "quiff":"escovado",
	"cachos_laterais":"cacheado", "chanel_a":"chanel", "shag":"medio", "camadas":"longo", "coque_leque":"coque",
	"crop":"franjinha", "pompa":"escovado", "burst":"afro", "franja_cacheada":"cacheado", "lob":"chanel", "bixie":"medio",
	"moicano":"escovado", "cortina":"franjinha", "mullet":"medio", "repicado":"chanel", "surf":"longo",
	"crespo_fade":"afro", "halo":"afro", "nago_longo":"nago", "rabos_duplos":"rabo", "trancas_duplas":"tranca", "coques_duplos":"coque",
	"curto1": "curto", "curto2": "social", "curto3": "franjinha", "curto4": "curto", "baguncado": "medio", "topete": "escovado", "ondulado": "medio",
	"degrade": "social", "pixie": "medio", "bob_ondas": "chanel", "crespo_alto": "afro", "crespo_curto": "afro",
	"cacheado": "cacheado", "rabo": "rabo", "rabo_alto": "rabo_alto", "tranca": "tranca", "tranca2": "tranca", "coque": "coque", "coque2": "coque_baixo",
	"chanel": "chanel", "chanel2": "chanel", "invertido": "chanel", "longo": "longo", "nago": "nago", "trancinha": "nago", "afro": "afro",
}
# cabelo cortado rente, fio por fio sobre o couro (Strands): comprimento em metros
const CUTS := {"raspado": 0.0022, "maquina": 0.0075}
# nos cortes curtos em fios, os lados e a nuca são de máquina: os mesmos fios, por baixo das fitas do topo
const SIDES := {"ivy":0.006, "topo_plano":0.003, "frances":0.0028, "quiff":0.0035,
	"taper_baixo":0.0042, "risca_curva":0.005, "franja_partida":0.009, "afro_taper":0.0031, "cachos_moicano":0.0029,
	"crop":0.003, "pompa":0.005, "burst":0.0028, "moicano":0.003, "cortina":0.008, "crespo_fade":0.0035, "curto1": 0.0058, "curto2": 0.0070, "curto3": 0.0085, "curto4": 0.0035, "topete": 0.0045, "degrade": 0.0055}

static var _topo: Dictionary = {}
static var _lods: Dictionary = {}
static var _lod_locks: Dictionary = {}
static var _tex: Dictionary = {}
static var _glyphs := {}
static var _mutex := Mutex.new()
static var _oculta: ShaderMaterial


## Prepara o que é igual para todos (chamar na thread principal).
static func warm_up() -> void:
	if not _topo.is_empty():
		return
	MhBase.available()
	var n := MhBase._base.size()
	var arm := PackedFloat32Array()
	var head := PackedFloat32Array()
	var foot := PackedFloat32Array()
	var hand := PackedFloat32Array()
	for a: PackedFloat32Array in [arm, head, foot, hand]:
		a.resize(n)
	arm.resize(n); head.resize(n); foot.resize(n); hand.resize(n)
	for i in n:
		for k in 4:
			var b := MhBase._bones[i * 4 + k]
			var w := MhBase._weights[i * 4 + k]
			if w <= 0.0:
				continue
			if b in [Bn.BRACO_E, Bn.BRACO_D, Bn.ANTEBRACO_E, Bn.ANTEBRACO_D, Bn.MAO_E, Bn.MAO_D] or b >= Bn.DEDOS_E:
				arm[i] += w
			if b == Bn.MAO_E or b == Bn.MAO_D or b >= Bn.DEDOS_E:
				hand[i] += w
			elif b in [Bn.PE_E, Bn.PE_D, Bn.DEDOS_PE_E, Bn.DEDOS_PE_D]:
				foot[i] += w
			elif b == Bn.CABECA or (b >= Bn.MANDIBULA and b <= Bn.BOCA_D):
				head[i] += w
	_topo = {"arm": arm, "head": head, "foot": foot, "hand": hand}
	for part: String in ["pele", "justa"]:
		var pd: Dictionary = MhBase._parts[part]
		var tri: PackedInt32Array = pd["tri"]
		var ft := PackedInt32Array()
		ft.resize(tri.size())
		for t in range(0, tri.size(), 3):
			ft[t] = tri[t]
			ft[t + 1] = tri[t + 2]
			ft[t + 2] = tri[t + 1]
		pd["idx"] = ft
		var v: PackedInt32Array = pd["v"]
		var bo := PackedInt32Array()
		var we := PackedFloat32Array()
		bo.resize(v.size() * 4)
		we.resize(v.size() * 4)
		for r in v.size():
			for k in 4:
				bo[r * 4 + k] = MhBase._bones[v[r] * 4 + k]
				we[r * 4 + k] = MhBase._weights[v[r] * 4 + k]
		pd["bones"] = bo
		pd["weights"] = we
	# arestas da pele, para medir sulcos e volumes
	var seen := {}
	var ea := PackedInt32Array()
	var eb := PackedInt32Array()
	var cnt := PackedInt32Array()
	cnt.resize(n)
	var sp: Dictionary = MhBase._parts["pele"]
	var sv: PackedInt32Array = sp["v"]
	var st: PackedInt32Array = sp["tri"]
	for t in range(0, st.size(), 3):
		for k in 3:
			var a := sv[st[t + k]]
			var b := sv[st[t + (k + 1) % 3]]
			var key := mini(a, b) * n + maxi(a, b)
			if not seen.has(key):
				seen[key] = true
				ea.append(a)
				eb.append(b)
				cnt[a] += 1
				cnt[b] += 1
	FineHead.warm_up()
	_topo["ea"] = ea
	_topo["eb"] = eb
	_topo["cnt"] = cnt
	# peças de roupa, recortadas num corpo de referência
	var sh := _shape({"altura": 1.75})
	var tq := PackedFloat32Array()
	tq.resize(n)
	for i in n:
		tq[i] = ((sh[0] as PackedVector3Array)[i].y - float(sh[3]["crotch"])) / float(sh[3]["torso"])
	var xs := PackedFloat32Array()
	for q in (sh[0] as PackedVector3Array):
		xs.append(q.x)
	_prepare_digits(sh[0], sv, hand, foot)
	Garment.warm_up(tq, arm, head, foot, xs, sh[0])
	HairSim.warm_up(sh[0], sh[3], arm, head)
	HairCards.warm_up(sh[0], sh[1])
	Strands.warm_up(sh[0], sh[1], 1.75)
	Build.relief("pele_fina")
	texture("pele_zonas")
	texture("musculos")
	glyphs()
	glyphs(true)


## As duas faces de cada aresta compartilham o ponto novo. As máscaras
## de peso terminam antes do punho e do tornozelo. No contorno, um ou
## dois cortes bastam para não abrir uma fenda no meio do triângulo.
static func _prepare_digits(P: PackedVector3Array, sv: PackedInt32Array, hand: PackedFloat32Array, foot: PackedFloat32Array) -> void:
	var table := {}
	var edges := PackedVector2Array()
	var tri := PackedInt32Array()
	var uv := FineHead.uv.duplicate()
	var bones := FineHead.bones.duplicate()
	var weights := FineHead.weights.duplicate()
	var base := FineHead.idx
	var split := [-1, -1, -1]
	for t in range(0, base.size(), 3):
		var count := 0
		for i in 3:
			split[i] = -1
			var a := base[t + i]
			var b := base[t + (i + 1) % 3]
			if a >= sv.size() or b >= sv.size():
				continue
			var va := sv[a]
			var vb := sv[b]
			if maxf(hand[va], foot[va]) < 0.88 or maxf(hand[vb], foot[vb]) < 0.88:
				continue
			if P[va].distance_squared_to(P[vb]) < 0.0055 * 0.0055:
				continue
			count += 1
			var key := Vector2i(mini(a,b), maxi(a,b))
			if not table.has(key):
				table[key] = uv.size()
				edges.append(Vector2(a,b))
				uv.append(uv[a].lerp(uv[b], 0.5))
				var mix := {}
				for end: int in [a,b]:
					for k in range(end * 4, end * 4 + 4):
						if weights[k] > 0.0:
							var bone := bones[k]
							mix[bone] = float(mix.get(bone, 0.0)) + weights[k]
				var ids := mix.keys()
				ids.sort_custom(func(u: int, v: int) -> bool: return mix[u] > mix[v])
				var total := 0.0
				for j in mini(ids.size(), 4):
					total += float(mix[ids[j]])
				for j in 4:
					bones.append(int(ids[j]) if j < ids.size() else 0)
					weights.append(float(mix[ids[j]]) / total if j < ids.size() else 0.0)
			split[i] = table[key]
		if count == 0:
			tri.append(base[t])
			tri.append(base[t+1])
			tri.append(base[t+2])
			continue
		var start := 0
		if count == 1:
			while split[start] < 0:
				start += 1
		elif count == 2:
			start = (split.find(-1) + 1) % 3
		var x := base[t + start]
		var y := base[t + (start + 1) % 3]
		var z := base[t + (start + 2) % 3]
		var xy: int = split[start]
		var yz: int = split[(start + 1) % 3]
		var zx: int = split[(start + 2) % 3]
		match count:
			1: tri.append_array(PackedInt32Array([x,xy,z, xy,y,z]))
			2: tri.append_array(PackedInt32Array([x,xy,z, xy,yz,z, xy,y,yz]))
			3: tri.append_array(PackedInt32Array([x,xy,zx, xy,y,yz, yz,z,zx, xy,yz,zx]))
	_topo["tips"] = {"edges":edges, "idx":tri, "bones":bones, "weights":weights, "uv":uv}


## Projeta o ponto médio nos planos tangentes das duas pontas. O limite
## de 0,8 mm mantém unha e pele juntas e preserva o vão entre os dedos.
static func _digits(a: Array) -> void:
	var tips: Dictionary = _topo["tips"]
	var edges: PackedVector2Array = tips["edges"]
	var pos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var nrm: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var col: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var uv2: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	var c0: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM0]
	var c1: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM1]
	var c2: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM2]
	var tg: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
	var first := pos.size()
	var size := first + edges.size()
	pos.resize(size)
	nrm.resize(size)
	col.resize(size)
	uv2.resize(size)
	c0.resize(size * 4)
	c1.resize(size * 4)
	c2.resize(size * 4)
	tg.resize(size * 4)
	for i in edges.size():
		var x := int(edges[i].x)
		var y := int(edges[i].y)
		var r := first + i
		var normal := (nrm[x] + nrm[y]).normalized()
		var offset := clampf((pos[y]-pos[x]).dot(nrm[y]-nrm[x]) * 0.125, -0.0008, 0.0008)
		pos[r] = (pos[x] + pos[y]) * 0.5 + normal * offset
		nrm[r] = normal
		col[r] = col[x].lerp(col[y], 0.5)
		uv2[r] = uv2[x].lerp(uv2[y], 0.5)
		for j in 4:
			c0[r*4+j] = (c0[x*4+j] + c0[y*4+j]) * 0.5
			c1[r*4+j] = (c1[x*4+j] + c1[y*4+j]) * 0.5
	a[Mesh.ARRAY_VERTEX] = pos
	a[Mesh.ARRAY_NORMAL] = nrm
	a[Mesh.ARRAY_COLOR] = col
	a[Mesh.ARRAY_TEX_UV] = tips["uv"]
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_CUSTOM0] = c0
	a[Mesh.ARRAY_CUSTOM1] = c1
	a[Mesh.ARRAY_CUSTOM2] = c2
	a[Mesh.ARRAY_TANGENT] = tg
	a[Mesh.ARRAY_BONES] = tips["bones"]
	a[Mesh.ARRAY_WEIGHTS] = tips["weights"]
	a[Mesh.ARRAY_INDEX] = tips["idx"]


## Curvatura por vértice, suavizada: + sulco, - saliência.
static func _cavity(P: PackedVector3Array, N: PackedVector3Array) -> PackedFloat32Array:
	var ea: PackedInt32Array = _topo["ea"]
	var eb: PackedInt32Array = _topo["eb"]
	var cnt: PackedInt32Array = _topo["cnt"]
	var c := PackedFloat32Array()
	c.resize(P.size())
	for e in ea.size():
		var a := ea[e]
		var b := eb[e]
		var d := P[b] - P[a]
		var l := maxf(d.length(), 1e-5)
		c[a] += d.dot(N[a]) / l
		c[b] -= d.dot(N[b]) / l
	for i in c.size():
		c[i] /= maxf(cnt[i], 1.0)
	for pass_ in 2:
		var s := c.duplicate()
		for e in ea.size():
			s[ea[e]] += c[eb[e]]
			s[eb[e]] += c[ea[e]]
		for i in c.size():
			c[i] = s[i] / (cnt[i] + 1.0)
	return c


static func texture(n: String) -> Texture2D:
	if not _tex.has(n):
		var img := MhBase._image(MhBase.DIR + n + ".png")
		_tex[n] = ImageTexture.create_from_image(img) if img != null else null
	return _tex[n]


## Um único mapa de altura por nível, compartilhado por todos os atletas.
## Esta função roda na montagem da primeira pessoa, na thread principal.
## Lê o canal R sem conversão de cor e cria os níveis até 1 × 1 uma vez.
static func extremity_map() -> Texture2D:
	const PATH := "res://assets/texturas/extremidades_4k.png"
	var width := 4096 if Gfx.at(Gfx.ALTA) else (2048 if Gfx.at(Gfx.MEDIA) else 1024)
	var key := "extremidades_" + str(width)
	if not _tex.has(key):
		var source := load(PATH) as Texture2D
		var img := source.get_image()
		if img.is_compressed():
			img.decompress()
		img.clear_mipmaps()
		img.convert(Image.FORMAT_R8)
		if width < img.get_width():
			img.resize(width, width, Image.INTERPOLATE_TRILINEAR)
		img.generate_mipmaps()
		_tex[key] = ImageTexture.create_from_image(img)
	return _tex[key]


## Atlas de letras do uniforme (A-Z e 0-9, 8 colunas por 5 linhas).
## Alfabeto dos números e nomes: o do jogo ou o de bloco, das camisas de basquete.
static func glyphs(bloco := false) -> Texture2D:
	if not _glyphs.has(bloco):
		var arq := "res://assets/ui/letras_bloco.png" if bloco else "res://assets/ui/letras.png"
		var img: Image = (load(arq) as Texture2D).get_image() if ResourceLoader.exists(arq) else null
		if img == null:
			img = Image.create(8, 5, false, Image.FORMAT_R8)
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_R8)
		img.generate_mipmaps()
		_glyphs[bloco] = ImageTexture.create_from_image(img)
	return _glyphs[bloco]


static func _normals(P: PackedVector3Array, part: String) -> PackedVector3Array:
	var N := PackedVector3Array()
	N.resize(P.size())
	var pd: Dictionary = MhBase._parts[part]
	var v: PackedInt32Array = pd["v"]
	var tri: PackedInt32Array = pd["tri"]
	for t in range(0, tri.size(), 3):
		var a := v[tri[t]]
		var b := v[tri[t + 1]]
		var c := v[tri[t + 2]]
		var f := (P[b] - P[a]).cross(P[c] - P[a])
		N[a] += f
		N[b] += f
		N[c] += f
	for i in v:
		N[i] = N[i].normalized()
	return N


## Vetores da malha (pode rodar fora da thread principal, depois de warm_up).
static func build(spec: Dictionary) -> Dictionary:
	var sh := _shape(spec)
	var P: PackedVector3Array = sh[0]
	var J: Dictionary = sh[1]
	var g: Array = sh[2]
	var L: Dictionary = sh[3]
	var fem := 1.0 if str(spec.get("sexo", "m")) == "f" else 0.0
	var N := _normals(P, "pele")
	var out := {"bones": g, "L": L, "surfaces": []}
	var surf: Array = out["surfaces"]
	var base := _skin_surface(P, N, J, L, spec)
	# a pele ganha a cabeça subdividida, e a barba e o cabelo raspado nascem nela
	var pos_n := (base["arrays"][Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	FineHead.refine(base["arrays"], P)
	base["fmt"] = int(base["fmt"]) | FineHead.attach(base["arrays"], FineHead.skin_ids(), pos_n)
	base["lods"] = _lod("pele", base["arrays"], int(base["fmt"]))
	surf.append(base)
	var fur := Strands.build(base["arrays"], _beard_len(spec) > 0.0, _cut_len(spec) > 0.0, _edge_only(spec))
	# Strands lê a cabeça no fim dos vetores. Refine as extremidades
	# depois de extrair os pelos para manter os índices de expressão.
	if Gfx.level >= Gfx.ALTA:
		_digits(base["arrays"])
	var stature := float(spec.get("altura", 1.75))
	var opening := (P[FineHead.LID_UP].y - P[FineHead.LID_DOWN].y) * 1.75 / stature
	var repose := float(spec.get("palpebra", 0.18)) + 0.012 + 0.11 * smoothstep(0.0098, 0.014, opening)
	out["olho"] = FineHead.fit(P, stature, clampf(repose, 0.06, 0.40))
	if not fur.is_empty():
		surf.append(fur)
	var fc := float(spec.get("folga_cima", 0.0))
	var fb := float(spec.get("folga_baixo", 0.0))
	var NJ := _normals(P, "justa")
	var molde := Garment.encosta(P, N, NJ)
	NJ = _normals(molde, "justa")
	var o := spec.duplicate()   # o molde usa também as medidas do cós, da gola e o caimento escolhido
	for q: Array in [["cima", fc], ["baixo", fb]]:
		if bool(spec.get("tem_" + str(q[0]), true)):
			o["folga"] = q[1]
			surf.append(Garment.build(str(q[0]) + ("_s" if float(q[1]) > 0.0 else "_j"), molde, NJ, L, o))
	if spec.has("saia"):
		o["folga"] = 1.0
		o["barra"] = spec["saia"]
		surf.append(Garment.build("saia", molde, NJ, L, o))
	surf.append(_eyes(P, float(spec.get("altura", 1.75))))
	if int(spec.get("piercing", 0)) > 0 and bool(spec.get("stud_allowed", false)) and not spec.get("casco", false):
		surf.append(_studs(P, N))
	var hair := str(spec.get("cabelo", "curto2"))
	var hc: Color = _fio(spec.get("cabelo_cor", "#1a120d"))
	if FIOS.has(hair):
		var back := {}
		if HairCards.LONG_TAILS.has(hair):
			back = HairSim.measure(P, L, g)
			back["origin"] = g[Bn.PEITO]
		surf.append(HairCards.build(FIOS[hair], P, J, float(spec.get("altura", 1.75)), hc, float(spec.get("altura", 1.75)) if bool(spec.get("casco", false)) else 0.0, spec, back))
		var sw: Dictionary = surf[-1]["balanco"]
		if not sw.is_empty():
			var hb: Vector3 = g[Bn.CABECA]
			var nos: PackedVector3Array = sw["nos"]
			for i in nos.size():
				nos[i] -= hb
			sw["nos"] = nos
			sw["corpo"] = back if not back.is_empty() else HairSim.measure(P, L, g)
			out["balanco"] = sw
	elif HAIRS.has(hair) and MhBase._cards.has(HAIRS[hair]):
		surf.append(_proxy(P, J, MhBase._cards[HAIRS[hair]], hc, [], true, "cartao_" + str(HAIRS[hair]), float(spec.get("altura", 1.75)) if bool(spec.get("casco", false)) else 0.0))
	# Mesmo quando a pessoa descolore o cabelo, os pelos da sobrancelha
	# conservam a pigmentação natural, também usada nas raízes e na barba.
	var natural := _fio(spec.get("barba_cor", spec.get("cabelo_cor", "#1a120d")))
	var bc := natural.darkened(0.19).lerp(_c(spec.get("pele", "#c98")), 0.06)
	var brow := "sobrancelha_fina" if float(spec.get("sobrancelha", 0.5)) < (0.66 if fem > 0.5 else 0.15) else "sobrancelha"
	surf.append(_proxy(P, J, MhBase._cards[brow], bc, [], true, "cartao_" + brow))
	surf.append(_proxy(P, J, MhBase._cards["cilios"], Color(0.05, 0.04, 0.035), [], true, "cartao_cilios"))
	if bool(spec.get("tenis", true)):
		var shoe := _proxy(P, J, MhBase._clothes["shoes05"], Color.WHITE, [2, 3], false, "tenis")
		surf.append(preload("res://scripts/athlete/footwear.gd").new().fit(shoe, int(spec.get("solado", 0))))
	return out


## Forma do corpo: pontos, juntas, ossos e medidas.
static func _shape(spec: Dictionary) -> Array:
	var fem := 1.0 if str(spec.get("sexo", "m")) == "f" else 0.0
	var H := float(spec.get("altura", 1.75))
	var q := {"fem": fem, "idade": float(spec.get("idade", 25)), "altura": H, "musculo": float(spec.get("musculo", 0.7)),
		"gordura": float(spec.get("gordura", 0.35)), "etnia": spec.get("etnia", {"caucasian": 1.0}), "genes": spec.get("genes", {}),
		"busto": spec.get("busto", -0.35), "definicao": spec.get("definicao", 0.0)}
	# A malha da bochecha também participa do sorriso e do esforço.
	# Reserva espaço para a contração sem achatar maçãs salientes.
	var face_genes: Dictionary = q["genes"].duplicate()
	var cheek := float(face_genes.get("bochechas", 0.0))
	face_genes["bochechas"] = cheek * (0.32 if cheek > 0.0 else 0.78)
	face_genes["macas"] = 0.72 * float(face_genes.get("macas", 0.0))
	q["genes"] = face_genes
	var P := MhBase.morph(MhBase.target_weights(q))
	var skin: Dictionary = MhBase._parts["pele"]
	var sv: PackedInt32Array = skin["v"]
	var lo := INF
	var hi := -INF
	for i in sv:
		lo = minf(lo, P[i].y)
		hi = maxf(hi, P[i].y)
	var k := H / maxf(hi - lo, 0.1)
	var pelvis := MhBase._joint(P, "pelvis")
	var shift := Vector3(-pelvis.x, -lo, -pelvis.z)
	for i in P.size():
		P[i] = (P[i] + shift) * k
	var J := {}
	for nm: String in MhBase._joints:
		J[nm] = MhBase._joint(P, nm)
	MhBase._repose(P, J)
	MhBase.fit_limbs(P, J, _topo["arm"], spec.get("porte", {}), H)
	FineHead.personalize(P, J, spec)
	var g := MhBase._skeleton(J, P)
	# Distância do plano dos ombros à superfície do peitoral deste atleta.
	var L := _landmarks(P, J, H)
	L["phalanges"] = preload("res://scripts/athlete/hand_pose.gd").directions(g, J)
	var center := ((J["l-shoulder"] as Vector3) + (J["r-shoulder"] as Vector3)) * 0.5
	var scale := H / 1.75
	var depth := 0.09 * scale
	for i in sv:
		var v := P[i] - center
		if absf(v.x) < 0.115 * scale and v.y < -0.025 * scale and v.y > -0.145 * scale:
			depth = maxf(depth, v.z)
	L["chest"] = depth
	L["volume"] = Volume.measure(P, sv, _topo["arm"], _topo["head"], J, H)
	return [P, J, g, L]


## Cor de cabelo como o fio devolve a luz: o ruivo escolhido na paleta vira cobre, não laranja de tinta.
static func _fio(v: Variant) -> Color:
	var c := _c(v)
	var cobre := smoothstep(0.55, 0.72, c.s) * smoothstep(0.42, 0.62, c.v) * (1.0 - smoothstep(0.085, 0.115, c.h)) * smoothstep(0.01, 0.03, c.h)
	return Color.from_hsv(c.h + 0.008 * cobre, c.s * (1.0 - 0.21 * cobre), c.v * (1.0 - 0.17 * cobre), c.a)


static func _c(v: Variant) -> Color:
	return v if v is Color else Color.html(str(v))


static func _landmarks(P: PackedVector3Array, J: Dictionary, H: float) -> Dictionary:
	var L := {"H": H}
	for s: String in ["l", "r"]:
		L["sh_" + s] = J[s + "-shoulder"]
		L["el_" + s] = J[s + "-elbow"]
		L["wr_" + s] = J[s + "-hand"]
		L["hp_" + s] = J[s + "-upper-leg"]
		L["kn_" + s] = J[s + "-knee"]
		L["an_" + s] = J[s + "-ankle"]
	L["hip"] = (J["l-upper-leg"] as Vector3).y
	L["crotch"] = float(L["hip"]) - 0.045 * H
	L["neck"] = (J["neck"] as Vector3).y
	L["neck_z"] = (J["neck"] as Vector3).z
	L["sh_x"] = absf((J["l-shoulder"] as Vector3).x)
	L["torso"] = float(L["neck"]) - float(L["crotch"])
	L["arm"] = ((J["l-elbow"] as Vector3) - (J["l-shoulder"] as Vector3)).length() + ((J["l-hand"] as Vector3) - (J["l-elbow"] as Vector3)).length()
	L["leg"] = ((J["l-knee"] as Vector3) - (J["l-upper-leg"] as Vector3)).length() + ((J["l-ankle"] as Vector3) - (J["l-knee"] as Vector3)).length()
	L["eye_y"] = (J["l-eye"] as Vector3).y
	L["head"] = J["head"]
	var cl: int = MhBase._vref.get("risorius03.L.tail", -1)
	var cr: int = MhBase._vref.get("risorius03.R.tail", -1)
	L["mouth"] = (P[cl] + P[cr]) * 0.5
	L["lip_y"] = P[int(FineHead.mouth["labio"])].y
	L["ankle"] = (J["l-ankle"] as Vector3).y
	return L


static func _along(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> float:
	var ab := b - a
	var bc := c - b
	var t1 := (p - a).dot(ab) / ab.length_squared()
	var t2 := (p - b).dot(bc) / bc.length_squared()
	var l1 := ab.length()
	var l2 := bc.length()
	var d := t1 * l1 if t1 < 1.0 or t2 < 0.0 else l1 + t2 * l2
	return d / (l1 + l2)


## CUSTOM0/1 de um vértice (ver athlete.gdshaderinc).
static func _customs(i: int, p: Vector3, L: Dictionary, c0: PackedFloat32Array, c1: PackedFloat32Array, r: int) -> void:
	var s := "l" if p.x > 0.0 else "r"
	c0[r * 4] = p.x / float(L["sh_x"])
	c0[r * 4 + 1] = p.z - float(L["neck_z"])
	c0[r * 4 + 2] = (_topo["arm"] as PackedFloat32Array)[i]
	c0[r * 4 + 3] = (_topo["head"] as PackedFloat32Array)[i]
	c1[r * 4] = _along(p, L["sh_" + s], L["el_" + s], L["wr_" + s])
	c1[r * 4 + 1] = _along(p, L["hp_" + s], L["kn_" + s], L["an_" + s])
	c1[r * 4 + 2] = (p.y - float(L["crotch"])) / float(L["torso"])
	c1[r * 4 + 3] = (_topo["hand"] as PackedFloat32Array)[i] - (_topo["foot"] as PackedFloat32Array)[i]


static func customs(i: int, p: Vector3, L: Dictionary) -> Array:
	var s := "l" if p.x > 0.0 else "r"
	return [Vector4(p.x / float(L["sh_x"]), p.z - float(L["neck_z"]), (_topo["arm"] as PackedFloat32Array)[i], (_topo["head"] as PackedFloat32Array)[i]),
		Vector4(_along(p, L["sh_" + s], L["el_" + s], L["wr_" + s]), _along(p, L["hp_" + s], L["kn_" + s], L["an_" + s]),
			(p.y - float(L["crotch"])) / float(L["torso"]), (_topo["hand"] as PackedFloat32Array)[i] - (_topo["foot"] as PackedFloat32Array)[i])]


static func _arrays(pos: PackedVector3Array, nrm: PackedVector3Array, uv: PackedVector2Array, idx: PackedInt32Array, bo: PackedInt32Array, we: PackedFloat32Array) -> Array:
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = pos
	a[Mesh.ARRAY_NORMAL] = nrm
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = idx
	a[Mesh.ARRAY_BONES] = bo
	a[Mesh.ARRAY_WEIGHTS] = we
	return a


static func _lod(key: String, a: Array, fmt := -1) -> Dictionary:
	# A primeira escalação pede a mesma topologia em várias tarefas.
	# Uma tarefa por peça simplifica os índices. As outras aguardam só essa peça.
	_mutex.lock()
	if not _lod_locks.has(key):
		_lod_locks[key] = Mutex.new()
	var gate: Mutex = _lod_locks[key]
	_mutex.unlock()
	gate.lock()
	_mutex.lock()
	var got: Variant = _lods.get(key)
	_mutex.unlock()
	if got != null:
		gate.unlock()
		return got
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, "", fmt if fmt >= 0 else (FMT if a[Mesh.ARRAY_CUSTOM0] != null else 0))
	im.generate_lods(60.0, 25.0, [])
	var out := {}
	for l in im.get_surface_lod_count(0):
		var idx := im.get_surface_lod_indices(0, l)
		if idx.size() >= 3 and idx.size() < (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size():
			out[im.get_surface_lod_size(0, l)] = idx
	_mutex.lock()
	_lods[key] = out
	_mutex.unlock()
	gate.unlock()
	return out


static func _skin_surface(P: PackedVector3Array, N: PackedVector3Array, J: Dictionary, L: Dictionary, spec: Dictionary) -> Dictionary:
	var pd: Dictionary = MhBase._parts["pele"]
	var v: PackedInt32Array = pd["v"]
	var n := v.size()
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var col := PackedColorArray()
	var c0 := PackedFloat32Array()
	var c1 := PackedFloat32Array()
	pos.resize(n)
	nrm.resize(n)
	col.resize(n)
	c0.resize(n * 4)
	c1.resize(n * 4)
	var mlip: PackedFloat32Array = MhBase._masks["labios"]
	var mnail: PackedFloat32Array = MhBase._masks["unhas"]
	var mear: PackedFloat32Array = MhBase._masks["orelhas"]
	var head: PackedFloat32Array = _topo["head"]
	var eye_y := float(L["eye_y"])
	var hc: Vector3 = L["head"]
	var u := float(L["H"]) / 1.75
	var cav := _cavity(P, N)
	var bstyle := str(spec.get("barba_tipo", ""))
	var has_beard: bool = bstyle != "" or float(spec.get("barba", 0.0)) > 0.0 or float(spec.get("barba_rala", 0.0)) > 0.0
	var lip_y := float(L["lip_y"])
	var cut := str(spec.get("cabelo", "curto2"))
	var rooted := FIOS.has(cut)
	var line_profile := HairCards.line_profile(spec)
	var fade := HairCards.fade(spec)
	var profile: Dictionary = spec.get("retrato", {})
	var jaw_h := float(profile.get("costeleta", 0.0))
	var whisker := float(profile.get("bigode", 0.0))
	var u2 := PackedVector2Array()
	u2.resize(n)
	for r in n:
		var i := v[r]
		var p := P[i]
		pos[r] = p
		u2[r] = Vector2(clampf((cav[i] + 0.035) * 9.0, -1.0, 1.0), 0)
		nrm[r] = N[i]
		_customs(i, p, L, c0, c1, r)
		var sc := 0.0
		var be := 0.0
		if head[i] > 0.3:
			# linha do cabelo: testa, têmpora, por cima da orelha e nuca
			var theta := atan2(p.x, p.z - hc.z - 0.01)
			var th := absf(theta)
			var dy := (p.y - eye_y) / u
			var line := HairCards.hairline(theta, line_profile)
			if rooted:
				line -= 0.003
			sc = smoothstep(line - 0.004, line + 0.010, dy) * (1.0 - smoothstep(0.1, 0.5, mear[r]))
			if fade > 0.0:
				# A máquina sobe pela têmpora e contorna a orelha até a nuca.
				var temple := smoothstep(0.65, 1.14, th)
				var rim := 0.009 + 0.043 * fade - 0.066 * smoothstep(1.5, 2.75, th)
				sc *= 1.0 - temple * fade * (1.0 - smoothstep(rim - 0.037, rim + 0.023, dy)) * 0.94
			if has_beard and th < 1.70:
				# Costeleta contínua entre a barba e a máquina. No alto
				# quem dá a textura é o pelo curto do couro cabeludo.
				if bstyle in ["cheia", "longa", "sem_bigode", "costeleta", "caixa", "italiana", "maxilar", "pontuda", "lenhador", "costeleta_larga", "degrade_curto", "verdi"]:
					var outer := smoothstep(0.95, 1.15, th) * (1.0 - smoothstep(1.29, 1.42, th))
					var tail := smoothstep(-0.033, -0.005, dy) * (1.0 - smoothstep(0.019, 0.043, dy))
					sc = maxf(sc, outer * tail * 0.93 * (1.0 - smoothstep(0.04, 0.33, mear[r])))
				be = _beard_mask(bstyle, absf(p.x) / u, (p.y - lip_y) / u, th, jaw_h, whisker)
				be *= (1.0 - smoothstep(0.02, 0.28, mlip[r])) * (1.0 - smoothstep(0.10, 0.36, mear[r]))
		col[r] = Color(smoothstep(0.15, 0.7, mlip[r]), smoothstep(0.2, 0.7, mnail[r]), sc, be)
	for r: int in FineHead.mouth["fundo"]:
		col[r].g = 1.0                        # unha na mão, fundo da boca na cabeça
	var a := _arrays(pos, nrm, pd["uv"], pd["idx"], pd["bones"], pd["weights"])
	a[Mesh.ARRAY_COLOR] = col
	a[Mesh.ARRAY_TEX_UV2] = u2
	a[Mesh.ARRAY_CUSTOM0] = c0
	a[Mesh.ARRAY_CUSTOM1] = c1
	return {"arrays": a, "lods": {}, "mat": "skin", "fmt": FMT}


## A linha da bochecha sobe até a costeleta. O arco do bigode cresce
## do filtro para os cantos da boca, separado do tufo sob o lábio inferior.
## As medidas em metros partem do lábio de cada pessoa, na escala de 1,75 m.
static func _beard_mask(style: String, x: float, y: float, th: float, jaw_h: float, whisker: float) -> float:
	var temple := smoothstep(0.67, 1.43, th)
	var side := smoothstep(0.79, 1.24, th) * (1.0 - smoothstep(1.40, 1.68, th))
	var top := -0.007 + 0.054 * temple + 0.009 * jaw_h + 0.004 * sin(th * 6.0 + 0.32)
	var neck := -0.048 + 0.023 * smoothstep(0.49, 1.44, th)
	var outline := smoothstep(neck - 0.013, neck + 0.005, y) * (1.0 - smoothstep(1.36, 1.66, th))
	var cheek := smoothstep(0.020, 0.037, x) * (1.0 - smoothstep(top - 0.009, top + 0.008, y))
	var chin := (1.0 - smoothstep(-0.024, -0.011, y)) * (1.0 - smoothstep(0.026, 0.055, x))
	var soul := (1.0 - smoothstep(0.004, 0.013, x)) * (1.0 - smoothstep(-0.014, -0.005, y))
	var width := 0.027 + 0.004 * whisker
	var arc := smoothstep(0.007, width, x)
	var upper := 0.017 + 0.002 * whisker - 0.010 * arc
	var lower := 0.0053 - 0.0093 * arc
	var moustache := smoothstep(lower - 0.003, lower + 0.002, y) * (1.0 - smoothstep(upper - 0.004, upper + 0.002, y))
	moustache *= (1.0 - smoothstep(width - 0.004, width + 0.005, x)) * (0.54 + 0.46 * smoothstep(0.0, 0.005, x))
	var bridge := smoothstep(0.017, 0.023, x) * (1.0 - smoothstep(width, width + 0.006, x)) * (1.0 - smoothstep(-0.001, 0.008, y))
	# O volume diminui junto ao pescoço. A costeleta transita
	# para o desenho do maxilar sem um degrau horizontal.
	var taper_neck := smoothstep(neck - 0.004, neck + 0.014, y)
	# A costeleta é estreita junto à orelha e se abre antes de
	# alcançar a mandíbula. Antes a barba acabava numa ponta solta.
	var temple_line := 0.84 + 0.13 * smoothstep(0.018, 0.064, y)
	var ear_line := 1.24 + 0.041 * smoothstep(0.014, 0.043, y)
	var burns := smoothstep(temple_line, temple_line + 0.16, th)
	burns *= (1.0 - smoothstep(ear_line, ear_line + 0.10, th))
	burns *= smoothstep(-0.007, 0.018, y) * (1.0 - smoothstep(0.050, 0.078, y))
	var jaw := maxf(cheek, maxf(chin, soul * 0.86)) * (0.63 + 0.37 * taper_neck)
	jaw = maxf(jaw, 0.87 * burns)
	match style:
		"degrade_curto":
			# Uma linha baixa de bochecha e uma transição rente na têmpora.
			var trim := 1.0 - smoothstep(top - 0.012, top - 0.006, y)
			var grad := 1.0 - 0.82 * smoothstep(0.40, 1.38, th)
			return maxf(moustache, maxf(bridge * 0.66, maxf(jaw * trim, burns) * grad)) * taper_neck * outline
		"barba_circular":
			var ring := Vector2(x / (width - 0.002), (y + 0.012) / 0.024).length()
			var curve := 1.0 - smoothstep(0.15, 0.36, absf(ring - 1.0))
			return maxf(moustache, curve) * outline
		"verdi":
			# Bigode separado da barba. Pontas ascendentes junto às bochechas.
			var edge := 0.006 + 0.005 * smoothstep(width - 0.001, width + 0.010, x)
			var curl := (1.0 - smoothstep(0.003, 0.007, absf(y-edge))) * smoothstep(0.014, 0.022, x)
			curl *= 1.0 - smoothstep(width + 0.004, width + 0.011, x)
			var low := 1.0 - smoothstep(-0.019, -0.009, y)
			var rounded := jaw * maxf(low, smoothstep(width+0.008, width+0.020, x)) * taper_neck
			return maxf(rounded, maxf(curl, moustache)) * outline
		"bigode_fino":
			var line := 0.009 - 0.003 * arc - 0.006 * smoothstep(width-0.003, width+0.007, x)
			var band := 1.0 - smoothstep(0.0015, 0.0035, absf(y - line))
			return band * (1.0 - smoothstep(width+0.001, width+0.007, x)) * outline
		"queixo_marcado":
			var base := (1.0 - smoothstep(0.014, 0.021, x)) * smoothstep(-0.048, -0.043, y)
			var tuft := maxf(base * (1.0 - smoothstep(-0.025, -0.018, y)), 0.72 * soul)
			return maxf(tuft, 0.17 * cheek) * outline
		"lapis":
			# Faixa fina, desenhada no alto do lábio.
			var line := 0.013 - 0.009 * arc + 0.002 * whisker
			var edge := 1.0 - smoothstep(0.002, 0.004, absf(y - line))
			return edge * (1.0 - smoothstep(width, width + 0.003, x)) * smoothstep(0.001, 0.004, x) * outline
		"ferradura":
			var ends := 1.0 - smoothstep(0.003, 0.007, absf(x - width + 0.002 * arc))
			ends *= smoothstep(-0.036, -0.030, y) * (1.0 - smoothstep(0.002, 0.009, y))
			return maxf(moustache, ends) * outline
		"mosca":
			return soul * smoothstep(-0.032, -0.021, y) * outline
		"van_dyke":
			var point := 0.005 + 0.019 * smoothstep(-0.048, -0.022, y)
			var peak := maxf(soul, chin * (1.0 - smoothstep(point - 0.004, point + 0.002, x)))
			return maxf(moustache, peak) * outline
		"maxilar":
			# Faixa fina sob a mandíbula até a linha da orelha.
			var edge := 1.0 - smoothstep(0.005, 0.012, absf(y - neck - 0.010 - 0.004 * jaw_h))
			return maxf(burns, edge) * outline
		"costeleta_larga":
			var wedge := smoothstep(0.030, 0.043, x + 0.008 * (1.0 - temple))
			var height := -0.028 + 0.016 * temple + 0.005 * jaw_h
			return maxf(burns, cheek * wedge * smoothstep(height - 0.006, height, y)) * outline
		"pontuda":
			var taper := smoothstep(0.0, 0.97, th)
			jaw *= smoothstep(-0.048 + 0.045 * taper, -0.038 + 0.045 * taper, y)
			jaw = maxf(jaw, burns)
		"lenhador":
			var high := top + 0.017 * smoothstep(0.021, 0.039, x)
			var full := (1.0 - smoothstep(high - 0.006, high + 0.004, y)) * smoothstep(0.015, 0.028, x)
			jaw = maxf(jaw, full)
		"chevron":
			# Cheio no centro, abre em V sobre os cantos do lábio.
			var tip := smoothstep(0.003, width + 0.003, x)
			var line := 0.019 - 0.012 * tip + 0.002 * whisker
			var band := smoothstep(line - 0.019, line - 0.012, y) * (1.0 - smoothstep(line - 0.004, line + 0.002, y))
			return band * (1.0 - smoothstep(width - 0.001, width + 0.007, x)) * outline
		"balbo":
			# Bigode solto, queixo largo e conexão curta sob o lábio.
			var wing := 1.0 - smoothstep(0.032, 0.047, x)
			var gap := 1.0 - smoothstep(-0.022 + arc * 0.008, -0.010, y)
			return maxf(moustache, maxf(soul, wing * gap) * (1.0 - smoothstep(0.59, 0.87, th))) * outline
		"ancora":
			# Haste central e duas curvas finas que sobem pelo maxilar.
			var bend := smoothstep(0.006, 0.041, x)
			var curve := -0.036 + 0.021 * bend
			var hook := (1.0 - smoothstep(0.005, 0.013, absf(y - curve))) * (1.0 - smoothstep(0.029, 0.044, x))
			var stem := soul * (1.0 - smoothstep(0.002, 0.010, x))
			return maxf(moustache, maxf(stem, hook) * (1.0 - smoothstep(0.52, 0.77, th))) * outline
		"caixa":
			var straight := -0.012 + 0.036 * smoothstep(0.52, 1.29, th) + 0.003 * jaw_h
			var edge := 1.0 - smoothstep(straight - 0.004, straight + 0.004, y)
			jaw = maxf(jaw * edge, burns * 0.75)
		"italiana":
			var fade := smoothstep(0.27, 1.32, th)
			jaw *= (1.0 - 0.61 * fade) * taper_neck
		"bigode": return moustache * outline
		"costeleta": return side * smoothstep(-0.018 + jaw_h * 0.016, 0.004 + jaw_h * 0.016, y) * cheek * outline
		"queixo": return maxf(chin, soul) * (1.0 - smoothstep(0.019, 0.031, x)) * outline * (1.0 - smoothstep(0.42, 0.78, th))
		"sem_bigode": return jaw * outline * (1.0 - smoothstep(-0.016, 0.002, y) * (1.0 - temple))
		"cavanhaque":
			var taper := 0.023 + 0.005 * jaw_h + 0.005 * smoothstep(-0.045, -0.012, y)
			jaw = maxf(bridge, maxf(chin, soul) * (1.0 - smoothstep(taper - 0.005, taper + 0.004, x))) * (1.0 - smoothstep(0.54, 0.86, th))
	return maxf(moustache, maxf(jaw, 0.85 * bridge)) * outline


static func _edge_only(spec: Dictionary) -> bool:
	var style := str(spec.get("cabelo", ""))
	return FIOS.has(style) and not SIDES.has(style)


static func _cut_len(spec: Dictionary) -> float:
	if _edge_only(spec):
		return 0.009
	var style := str(spec.get("cabelo", ""))
	return float(CUTS.get(style, SIDES.get(style, 0.0)))


static func _beard_len(spec: Dictionary) -> float:
	# Fios tão curtos já viram textura na pele, sem lâminas escuras no rosto.
	if spec.get("barba_tipo", "") == "por_fazer":
		return 0.0
	return float(spec.get("barba_comp", 0.0)) if float(spec.get("barba", 0.0)) > 0.05 else 0.0


## A barba por fazer é desenhada na pele. Comprimento e densidade
## controlam a sombra entre os folículos, sem gerar tufos submilimétricos.
static func _stubble(spec: Dictionary) -> float:
	var shade := clampf(float(spec.get("barba_rala", 0.0)), 0.0, 1.0)
	if spec.get("barba_tipo", "") == "por_fazer":
		var growth := smoothstep(0.00025, 0.0036, float(spec.get("barba_comp", 0.002)))
		var density := clampf(float(spec.get("barba", 0.9)), 0.0, 1.0)
		shade = maxf(shade, sqrt(density) * (0.33 + 0.67 * growth))
	return shade


static func _axis_point(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var ab := b - a
	var bc := c - b
	var t1 := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	var t2 := clampf((p - b).dot(bc) / bc.length_squared(), 0.0, 1.0)
	return a + ab * t1 if t2 <= 0.0 else b + bc * t2


## Botão sem haste saliente. Cada lado acompanha o lóbulo modelado pelos
## genes da pessoa. Os dois compartilham uma superfície ligada à cabeça.
static func _studs(P: PackedVector3Array, N: PackedVector3Array) -> Dictionary:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var weights := PackedFloat32Array()
	var bones := PackedInt32Array()
	var indices := PackedInt32Array()
	var uv := PackedVector2Array()
	for anchor in [12013, 5414]:
		var axis := N[anchor].normalized()
		var center := P[anchor] + axis * 0.00055
		var right := Vector3.UP.cross(axis).normalized()
		var up := axis.cross(right)
		for j in 5:
			var angle := PI * 0.5 * j / 4.0
			for i in 14:
				var phi := TAU * i / 14.0
				var ray := right * cos(phi) + up * sin(phi)
				var radius := 0.00245 * cos(angle)
				if j == 0:
					radius *= 0.86
				var k := points.size()
				points.append(center + ray * radius + axis * (-0.0012 if j == 0 else 0.0018 * sin(angle)))
				normals.append((ray * cos(angle) + axis * sin(angle) * 1.3).normalized())
				uv.append(Vector2(i / 14.0, j / 4.0))
				bones.append_array(PackedInt32Array([Bn.CABECA, 0, 0, 0]))
				weights.append_array(PackedFloat32Array([1, 0, 0, 0]))
				if j > 0:
					var other := k + 1 if i < 13 else k - 13
					indices.append_array(PackedInt32Array([k-14, k, other-14]))
					if j < 4:
						indices.append_array(PackedInt32Array([k, other, other-14]))
	return {"arrays":_arrays(points, normals, uv, indices, bones, weights), "lods":{}, "mat":"stud", "fmt":0}


## Olhos, dentes, gengiva e língua numa superfície só (eye.gdshader). UV2: nos olhos, o ponto na íris (0,5 = borda);
## na boca, (10 + fundura atrás dos lábios, 0 dentes de cima, 1 de baixo, 2 língua). UV: nos olhos, qual deles;
## nos dentes, o ponto a partir do eixo da mandíbula, para o shader girar junto com o canal `boca`.
static func _eyes(P: PackedVector3Array, H: float) -> Dictionary:
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	var bo := PackedInt32Array()
	var we := PackedFloat32Array()
	var ids := PackedInt32Array()
	var mo := FineHead.mouth
	var k := H / 1.75
	var lip := P[int(mo["labio"])]
	lip.x = 0.0
	for part: String in ["olho_e", "olho_d", "lingua"]:
		ids.append_array(FineHead.ids.get(part, _zeros((MhBase._parts[part]["v"] as PackedInt32Array).size())))
		var pd: Dictionary = MhBase._parts[part]
		var v: PackedInt32Array = pd["v"]
		var tri: PackedInt32Array = pd["tri"]
		var c := MhBase._centroid(P, v)
		var base := pos.size()
		var eye := part.begins_with("olho")
		var down := Vector3.ZERO if eye else Vector3(0, -0.0057, -0.0068) * k
		for r in v.size():
			var d := P[v[r]] - c
			pos.append(P[v[r]] + down)
			nrm.append(d.normalized())
			if eye:
				uv.append(Vector2(1, 0) if part == "olho_e" else Vector2(0, 1))
				uv2.append(Vector2(d.x, d.y) * (0.5 / 0.0061) if d.z > 0.0 else Vector2(3, 3))
				bo.append_array([Bn.OLHO_E if part == "olho_e" else Bn.OLHO_D, 0, 0, 0])
			else:
				# Coordenada da língua em repouso para o sulco e as papilas.
				uv.append(Vector2(d.x, d.z) / k)
				uv2.append(Vector2(10.0 + clampf((lip.z - pos[base + r].z) / (0.05 * k), 0.0, 0.996), 2))
				bo.append_array([Bn.CABECA, 0, 0, 0])
			we.append_array([1.0, 0.0, 0.0, 0.0])
			col.append(Color(0.5, 0.2, 0.2))
		for t in range(0, tri.size(), 3):
			idx.append_array([base + tri[t], base + tri[t + 2], base + tri[t + 1]])
	var mp: PackedVector3Array = mo["p"]
	var mn: PackedVector3Array = mo["n"]
	var mc: PackedFloat32Array = mo["cor"]
	var side: PackedFloat32Array = mo["lateral"]
	var mt: PackedInt32Array = mo["tri"]
	var ax: Vector2 = mo["eixo"]
	var b0 := pos.size()
	for i in mp.size():
		# Folga entre o incisivo e o lábio em repouso. A abertura da
		# mandíbula usa o mesmo recuo, inclusive nos lábios mais finos.
		var q := mp[i] - Vector3(0.0, 0.0010, 0.0014)
		# Incisivos centrais mais compridos, com os dois cantos arredondados.
		# A face externa não avança contra os lábios.
		if mc[i * 4 + 1] < 0.5:
			var edge := pow(absf(side[i] * 2.0 - 1.0), 3.0)
			var upper := mc[i * 4 + 3] < 0.5
			var reach := 0.00068 if upper else 0.00024
			var tip := 1.0 - smoothstep(0.05, 0.52, mc[i * 4])
			q.y += (1.0 if upper else -1.0) * tip * (edge * 0.00028 - reach * (1.0 - smoothstep(0.007, 0.017, absf(q.x))))
		pos.append(lip + q * k)
		nrm.append(mn[i])
		uv.append((Vector2(q.y, q.z) - ax) * k)
		uv2.append(Vector2(10.0 + clampf(-q.z / 0.05, 0.0, 0.996), mc[i * 4 + 3]))
		col.append(Color(mc[i * 4], mc[i * 4 + 1], mc[i * 4 + 2], side[i]))
		bo.append_array([Bn.CABECA, 0, 0, 0])
		we.append_array([1.0, 0.0, 0.0, 0.0])
	for t in range(0, mt.size(), 3):
		idx.append_array([b0 + mt[t], b0 + mt[t + 2], b0 + mt[t + 1]])
	var a := _arrays(pos, nrm, uv, idx, bo, we)
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_COLOR] = col
	var fmt := FineHead.attach(a, ids)
	return {"arrays": a, "lods": _lod("olhos", a, fmt), "mat": "eye", "fmt": fmt}


static func _zeros(n: int) -> PackedInt32Array:
	var z := PackedInt32Array()
	z.resize(n)
	return z


## Peça presa à malha (cabelo, sobrancelha, tênis), no formato .mhclo.
static func _proxy(P: PackedVector3Array, J: Dictionary, cd: Dictionary, color: Color, parts: Array, round_n: bool, mat: String, casco := 0.0) -> Dictionary:
	var pk := _packed(cd)
	var refs_i: PackedInt32Array = pk["ri"]
	var refs_w: PackedFloat32Array = pk["rw"]
	var sc: Dictionary = cd["escala"]
	var s := Vector3.ONE
	for ax in 3:
		var nm: String = ["x", "y", "z"][ax]
		if sc.has(nm):
			var e: Array = sc[nm]
			s[ax] = absf((P[int(e[0])] - P[int(e[1])])[ax]) / maxf(float(e[2]), 1e-5)
	var nv := refs_i.size() / 3
	var vp := PackedVector3Array()
	vp.resize(nv)
	for i in nv:
		vp[i] = P[refs_i[i * 3]] * refs_w[i * 6] + P[refs_i[i * 3 + 1]] * refs_w[i * 6 + 1] + P[refs_i[i * 3 + 2]] * refs_w[i * 6 + 2] \
			+ Vector3(refs_w[i * 6 + 3], refs_w[i * 6 + 4], refs_w[i * 6 + 5]) * s
	var pv: PackedInt32Array = pk["pv"]
	var tri: PackedInt32Array = pk["tri"]
	var part_of: PackedInt32Array = pk["parte"]
	if casco > 0.0:
		# capacete ou boné: o cabelo que passaria do casco (medidas de Gear.helmet) é achatado para dentro
		var hd: Vector3 = J["head"]
		var r := (casco - hd.y) * 0.48
		var o := hd + Vector3(0, r * 1.09, 0.012 - r * 0.20)
		var e := Vector3(1.10, 1.12, 1.34) * r
		for i in nv:
			var d := vp[i] - o
			var u := (d / e).length()
			if u > 1.0 and d.y > -r * 0.20 and part_ok(pk, i):
				vp[i] = o + d / u
	var center: Vector3 = (J["head"] as Vector3) + Vector3(0, 0.03, 0)
	var n := pv.size()
	var nrm := PackedVector3Array()
	nrm.resize(n)
	var acc := PackedVector3Array()
	acc.resize(nv)
	for t in range(0, tri.size(), 3):
		var a0 := pv[tri[t]]
		var b0 := pv[tri[t + 1]]
		var c0 := pv[tri[t + 2]]
		var f := (vp[b0] - vp[a0]).cross(vp[c0] - vp[a0])
		if round_n and part_of[a0] != 9:       # 9: mecha modelada (coque, trança), com volume próprio
			var mid := (vp[a0] + vp[b0] + vp[c0]) / 3.0 - center
			if f.dot(mid) < 0.0:
				f = -f
		acc[a0] += f
		acc[b0] += f
		acc[c0] += f
	var pos := PackedVector3Array()
	var col := PackedColorArray()
	var cu := PackedFloat32Array()
	pos.resize(n)
	col.resize(n)
	col.fill(color)
	cu.resize(n * 4)
	for r in n:
		var p := vp[pv[r]]
		pos[r] = p
		var nn := acc[pv[r]].normalized()
		if round_n and part_of[pv[r]] != 9:
			nn = (nn + (p - center).normalized() * 1.5).normalized()
		nrm[r] = nn
		cu[r * 4] = p.y
	if "sobrancelha" in mat:                # fica logo acima da pele, não enterrada nela
		for r in n:
			pos[r] += Vector3(signf(pos[r].x) * 0.0010, 0.0010, 0.0032)
			# Distância à linha média em frações da distância entre os olhos.
			# A textura rareia por dentro, inclusive em órbitas próximas.
			cu[r * 4 + 1] = pos[r].x / maxf(0.02, absf((J["l-eye"] as Vector3).x))
			cu[r * 4 + 2] = 1.0
	var idx := PackedInt32Array()
	for t in range(0, tri.size(), 3):
		if not parts.is_empty() and not part_of[pv[tri[t]]] in parts:
			continue
		idx.append_array([tri[t], tri[t + 2], tri[t + 1]])
	var a := _arrays(pos, nrm, pk["uv"], idx, pk["bones"], pk["weights"])
	a[Mesh.ARRAY_COLOR] = col
	a[Mesh.ARRAY_CUSTOM0] = cu
	var fmt := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	var face := mat.trim_prefix("cartao_")
	if FineHead.ids.has(face):
		return {"arrays": a, "lods": {}, "mat": mat, "fmt": fmt | FineHead.attach(a, FineHead.ids[face])}
	return {"arrays": a, "lods": _lod(mat, a, fmt), "mat": mat, "fmt": fmt}


## Falso para mechas com volume próprio (coque e trança saem por baixo do casco).
static func part_ok(pk: Dictionary, i: int) -> bool:
	return (pk["parte"] as PackedInt32Array)[i] != 9


static func _packed(cd: Dictionary) -> Dictionary:
	_mutex.lock()
	if not cd.has("_pk"):
		var refs: Array = cd["refs"]
		var nv := refs.size() / 9
		var ri := PackedInt32Array()
		var rw := PackedFloat32Array()
		var vb := PackedInt32Array()
		var vw := PackedFloat32Array()
		for i in nv:
			for c in 3:
				ri.append(int(refs[i * 9 + c]))
			for c in 6:
				rw.append(float(refs[i * 9 + 3 + c]))
			var m := {}
			for c in 3:
				var w := float(refs[i * 9 + 3 + c])
				for q in 4:
					var bw := MhBase._weights[int(refs[i * 9 + c]) * 4 + q] * w
					if bw > 0.0:
						var b := MhBase._bones[int(refs[i * 9 + c]) * 4 + q]
						m[b] = float(m.get(b, 0.0)) + bw
			var lst: Array = []
			for b: int in m:
				lst.append([b, m[b]])
			lst.sort_custom(func(x: Array, y: Array) -> bool: return x[1] > y[1])
			var tot := 0.0
			for q in mini(4, lst.size()):
				tot += float(lst[q][1])
			for q in 4:
				vb.append(int(lst[q][0]) if q < lst.size() else 0)
				vw.append(float(lst[q][1]) / tot if q < lst.size() else 0.0)
		var pv := PackedInt32Array(cd["pv"])
		var uvf: Array = cd["uv"]
		var uv := PackedVector2Array()
		var bo := PackedInt32Array()
		var we := PackedFloat32Array()
		for r in pv.size():
			uv.append(Vector2(float(uvf[r * 2]), float(uvf[r * 2 + 1])))
			for q in 4:
				bo.append(vb[pv[r] * 4 + q])
				we.append(vw[pv[r] * 4 + q])
		cd["_pk"] = {"ri": ri, "rw": rw, "pv": pv, "uv": uv, "tri": PackedInt32Array(cd["tri"]), "parte": PackedInt32Array(cd["parte"]),
			"bones": bo, "weights": we}
	_mutex.unlock()
	return cd["_pk"]


# ------------------------------------------------------------------ nó pronto

## Monta malha, esqueleto e materiais a partir de build() (thread principal).
static func assemble(r: Dictionary, spec: Dictionary) -> Dictionary:
	var sk := Skeleton3D.new()
	sk.name = "Skeleton"
	var gp: Array = r["bones"]
	for i in Bn.TOTAL:
		sk.add_bone(Bn.NAMES[i])
		var par: int = Bn.PARENTS[i]
		if par >= 0:
			sk.set_bone_parent(i, par)
		var base: Vector3 = gp[par] if par >= 0 else Vector3.ZERO
		var rest := Transform3D(Basis.IDENTITY, (gp[i] as Vector3) - base)
		sk.set_bone_rest(i, rest)
		sk.set_bone_pose(i, rest)
	var L: Dictionary = r["L"]
	var skin := ShaderMaterial.new()
	skin.shader = load("res://assets/shaders/athlete_skin.gdshader")
	var kits: Array[ShaderMaterial] = []
	for i in 3:
		var km := ShaderMaterial.new()
		km.shader = load("res://assets/shaders/athlete_kit.gdshader")
		kits.append(km)
	var shoe := ShaderMaterial.new()
	shoe.shader = load("res://assets/shaders/shoe.gdshader")
	shoe.set_shader_parameter("tex", texture("roupa_shoes05"))
	var fem := str(spec.get("sexo", "m")) == "f"
	for m: ShaderMaterial in [skin] + kits:
		m.set_shader_parameter("limbs_m", L["leg"])
		m.set_shader_parameter("torso_m", L["torso"])
		m.set_shader_parameter("arm_m", L["arm"])
		m.set_shader_parameter("glyphs", glyphs())
	# Eixos dos membros em repouso. A tinta acompanha a pele em qualquer
	# nível de detalhe, inclusive quando o relevo muscular está desativado.
	var nz := float(L["neck_z"])
	var ab := Vector3((L["sh_l"] as Vector3).z - nz, (L["el_l"] as Vector3).z - nz, (L["wr_l"] as Vector3).z - nz)
	var ap := Vector3((L["hp_l"] as Vector3).z - nz, (L["kn_l"] as Vector3).z - nz, (L["an_l"] as Vector3).z - nz)
	var ax := Vector3((L["sh_l"] as Vector3).x, (L["el_l"] as Vector3).x, (L["wr_l"] as Vector3).x)
	var lx := Vector3((L["hp_l"] as Vector3).x, (L["kn_l"] as Vector3).x, (L["an_l"] as Vector3).x)
	for m: ShaderMaterial in [skin] + kits:
		m.set_shader_parameter("eixo_braco", ab)
		m.set_shader_parameter("eixo_perna", ap)
		m.set_shader_parameter("arm_axis_x", ax)
		m.set_shader_parameter("leg_axis_x", lx)
		m.set_shader_parameter("ombro_m", L["sh_x"])
	var frame: Dictionary = spec.get("porte", {})
	var traits: Dictionary = spec.get("genes", {})
	var phase := float(spec.get("retrato", {}).get("fase", 0.0))
	var soft := clampf(float(spec.get("gordura", 0.3)), 0.0, 1.0)
	var tone := clampf(float(spec.get("musculo", 0.7)), 0.0, 1.0)
	# Microtextura individual, estável no movimento. As depressões perdem
	# relevo quando a pele está esticada, mesmo em atletas de grande porte.
	var dimples := clampf(0.63 * soft + 0.18 * sin(phase * 4.0) + (0.34 if fem else 0.10), 0.04, 0.95)
	skin.set_shader_parameter("derme", Vector4(phase, dimples, 0.72 + 0.26 * cos(phase * 3.0), tone * (1.0 - soft * 0.61)))
	if Gfx.at(Gfx.ALTA):
		var mass := lerpf(0.0036, 0.0112, tone) * float(L["H"]) / 1.75 * (1.0 - 0.42 * soft)
		var shape := Vector4(1.0 + 0.20 * float(traits.get("m_bracos", 0.0)),
			1.0 + 1.8 * float(frame.get("quadriceps", 0.0)),
			1.0 + 1.6 * float(frame.get("extensores", 0.0)),
			1.0 + 1.45 * float(frame.get("panturrilha", 0.0)))
		# Peças de compressão diminuem o movimento secundário. Pele e tecido
		# usam exatamente a mesma resposta, inclusive na borda de cada peça.
		var ease := Vector2(float(spec.get("folga_cima", 0.0)), float(spec.get("folga_baixo", 0.0))).clampf(0.0, 1.0)
		var support := (Vector2(0.66, 0.73) + ease * 0.26) * clampf(0.93 + 0.20 * soft - 0.10 * tone, 0.80, 1.0)
		for m: ShaderMaterial in [skin] + kits:
			m.set_shader_parameter("apoio_muscular", support)
			m.set_shader_parameter("massa", mass)
			m.set_shader_parameter("arm_axis_x", ax)
			m.set_shader_parameter("leg_axis_x", lx)
			m.set_shader_parameter("volume", shape.clampf(0.75, 1.25))
	for kit in kits:
		kit.set_shader_parameter("dobras", Build.relief("dobras"))
		kit.set_shader_parameter("malha", Build.relief("malha"))
		kit.set_shader_parameter("seed", fmod(float(spec.get("altura", 1.75)) * 37.7, 1.0))
	skin.set_shader_parameter("meia_perna", Build.relief("tecido_jersey"))
	skin.set_shader_parameter("meia_punho", Build.relief("tecido_canelado"))
	skin.set_shader_parameter("folgas", Vector2(clampf(float(spec.get("folga_cima", 0.0)) * 1.5, 0.0, 1.0), clampf(float(spec.get("folga_baixo", 0.0)) * 1.5, 0.0, 1.0)))
	skin.set_shader_parameter("pele_fina", Build.relief("pele_fina"))
	skin.set_shader_parameter("extremity_relief", extremity_map())
	skin.set_shader_parameter("sole_level", float(L["crotch"]))
	skin.set_shader_parameter("ridge_offset", Vector2(sin(phase * 4.91), cos(phase * 3.71)))
	skin.set_shader_parameter("pele_zonas", texture("pele_zonas"))
	skin.set_shader_parameter("pele_relevo", texture("pele_relevo_f" if fem else "pele_relevo_m"))
	skin.set_shader_parameter("musculos", texture("musculos"))
	var seco := float(spec.get("definicao", 0.0))
	var cut := MhBase.definition(tone, soft, fem, seco)
	skin.set_shader_parameter("definicao", cut)
	var zones: Dictionary = spec.get("porte", {}).get("relevo", {})
	if not zones.is_empty():
		skin.set_shader_parameter("upper_detail", Vector3(zones.get("ombro",0.0), zones.get("peito",0.0), zones.get("costas",0.0)))
		skin.set_shader_parameter("lower_detail", Vector3(zones.get("coxa",0.0), zones.get("panturrilha",0.0), zones.get("abdome",0.0)))
	# veia aparece em quem é seco e forte; varia de pessoa para pessoa
	skin.set_shader_parameter("veias", clampf(1.25 * tone - 1.5 * soft + 0.22 * sin(phase * 5.0) - (0.45 if fem else 0.0) + 0.42 * seco, 0.0, 1.0))
	skin.set_shader_parameter("vincos", clampf((float(spec.get("idade", 25)) - 24.0) / 16.0, 0.0, 1.0))
	skin.set_shader_parameter("cicatriz", float(spec.get("cicatriz", 0.0)))
	skin.set_shader_parameter("eye_t", (float(L["eye_y"]) - float(L["crotch"])) / float(L["torso"]))
	# Desfaz a normalização pela largura dos ombros e ancora os tons
	# da pele na distância entre os olhos e na altura da boca deste rosto.
	var half_gap := ((gp[Bn.OLHO_E] as Vector3).x - (gp[Bn.OLHO_D] as Vector3).x) * 0.5
	skin.set_shader_parameter("face_dims", Vector3(L["sh_x"], half_gap, float(L["eye_y"]) - float(L["lip_y"])))
	var sc := _c(spec.get("pele", "#c98f64"))
	skin.set_shader_parameter("skin_col", sc)
	var lab := float(spec.get("labio", 0.5))
	var rose := Color(0.61, 0.29, 0.31).lerp(sc, 0.59 * (1.0 - smoothstep(0.19, 0.64, sc.get_luminance())))
	skin.set_shader_parameter("lip_col", sc.darkened(0.15).lerp(rose, (0.31 + 0.15 * lab) if not fem else (0.42 + 0.24 * lab)))
	skin.set_shader_parameter("freckles", float(spec.get("sardas", 0.0)))
	var close_cut: bool = spec.get("barba_tipo", "") == "por_fazer"
	skin.set_shader_parameter("stubble", _stubble(spec))
	var pt: Array = spec.get("pintas", [0, 0, 0, 0, 0])
	skin.set_shader_parameter("moles", Vector4(float(pt[0]), float(pt[1]), float(pt[2]), float(pt[3])) if float(pt[4]) > 0.5 else Vector4(9, 9, 9, 9))
	var hair_col := _fio(spec.get("cabelo_cor", "#1a120d"))
	var beard_col := _fio(spec.get("barba_cor", spec.get("cabelo_cor", "#1a120d")))
	var root_col := hair_col.lerp(beard_col, 0.39)
	var portrait: Dictionary = spec.get("retrato", {})
	skin.set_shader_parameter("complexion", Vector3(portrait.get("sulco_orbital",0.0), portrait.get("oleosidade",0.0), portrait.get("arco_labial",0.0)))
	skin.set_shader_parameter("response_skin", Vector4(portrait.get("subtom",0.0), portrait.get("poros",0.0), portrait.get("rubor",0.0), portrait.get("transpiracao",0.0)))
	skin.set_shader_parameter("hair_col", root_col)
	skin.set_shader_parameter("pigmento", float(portrait.get("pigmento", 0.0)))
	# A fase já pertence à pessoa. Nenhum sorteio extra na escalação.
	var pelos := clampi(int(spec.get("pelos", -1)), -1, 3)
	var natural_hair := smoothstep(0.25, 0.97, float(portrait.get("fase", 0.0)) / TAU)
	skin.set_shader_parameter("polish", Color(POLISH[clampi(int(spec.get("esmalte", 0)), 0, POLISH.size() - 1)]))
	skin.set_shader_parameter("body_hair", natural_hair * (0.44 if fem else 0.89) if pelos < 0 else pelos / 3.0)
	var hairn := str(spec.get("cabelo", ""))
	var bcomp := float(spec.get("barba_comp", 0.004))
	# por baixo dos fios a pele fica sombreada; em cabelo claro quase não se nota
	var shade := 1.0 - 0.19 * smoothstep(0.12, 0.45, beard_col.get_luminance())
	skin.set_shader_parameter("scalp", float(spec.get("raiz", 0.12 if hairn == "careca" else (0.85 * shade if hairn == "raspado" else (1.0 if SIDES.has(hairn) or CUTS.has(hairn) else 0.9)))))
	skin.set_shader_parameter("beard", float(spec.get("barba", 0.0)) * (0.25 if close_cut else clampf(0.55 + bcomp * 75.0, 0.60, 0.98)) * shade)
	var fur := ShaderMaterial.new()
	fur.shader = load("res://assets/shaders/barba.gdshader")
	# O tom segue o fio no movimento. Mechas claras isoladas ficam
	# mais frequentes com a idade, sem mudar a tintura do editor.
	var fiber_tone := float(portrait.get("reflexo_fios", 0.0))
	var silver := smoothstep(26.0, 51.0, float(spec.get("idade", 25))) * (0.085 + 0.06 * fiber_tone)
	fur.set_shader_parameter("fiber_tone", Vector2(fiber_tone, silver * 1.55))
	fur.set_shader_parameter("farto", Gfx.pick([1.5, 1.4, 1.0]))
	fur.set_shader_parameter("comp_barba", _beard_len(spec))
	fur.set_shader_parameter("comp_couro", _cut_len(spec))
	var beard_style := str(spec.get("barba_tipo", ""))
	var sides := float({"longa":0.35, "caixa":0.84, "italiana":0.29, "ancora":0.53,
		"degrade_curto":0.20, "barba_circular":0.85, "verdi":0.62, "queixo_marcado":0.12,
		"pontuda":0.21, "lenhador":0.93, "maxilar":0.66, "costeleta_larga":0.91}.get(beard_style, 0.72))
	fur.set_shader_parameter("lados", sides)
	fur.set_shader_parameter("chevron", 1.0 if beard_style == "chevron" else 0.0)
	fur.set_shader_parameter("altura", float(spec.get("altura", 1.75)))
	fur.set_shader_parameter("hair_col", root_col if _edge_only(spec) else hair_col)
	fur.set_shader_parameter("groom", Vector3(float(portrait.get("fase", 0.0)), float(portrait.get("bigode", 0.0)), 1.0 if _edge_only(spec) else 0.0))
	fur.set_shader_parameter("beard_col", beard_col)
	skin.set_shader_parameter("beard_col", beard_col)
	fur.set_shader_parameter("dens", clampf(float(spec.get("barba", 0.8)), 0.20, 1.0))
	var coils: bool = FIOS.get(hairn, "") in ["afro", "cacheado"] or float(portrait.get("onda", 0.0)) > 0.72
	fur.set_shader_parameter("crespo", 1.0 if coils else 0.0)
	skin.set_shader_parameter("shod", 1.0 if bool(spec.get("tenis", true)) else 0.0)
	var fios := ShaderMaterial.new()
	fios.shader = load("res://assets/shaders/fios.gdshader")
	fios.set_shader_parameter("fiber_tone", Vector2(fiber_tone, silver))
	fios.set_shader_parameter("tex", texture("cartao_fios"))
	fios.set_shader_parameter("hair_col", hair_col)
	fios.set_shader_parameter("root_col", root_col)
	var highlights := str(spec.get("luzes", ""))
	if not highlights.is_empty():
		fios.set_shader_parameter("accent", _c(highlights))
	fios.set_shader_parameter("crespo", 1.0 if coils else 0.0)
	fios.set_shader_parameter("nasce", 0.016 if FIOS.get(hairn, "") in ["rabo", "rabo_alto", "tranca", "coque", "coque_baixo"] else (0.05 if FIOS.get(hairn, "") in ["longo", "chanel", "medio"] else 0.095))
	fios.set_shader_parameter("curl", 1.0 if FIOS.get(hairn, "") in ["afro","cacheado"] else 0.0)
	var mesh := ArrayMesh.new()
	var pieces: Array = []
	var tira: Array[int] = []          # tênis e cabelo solto: somem na natação do triatlo
	var k := 0
	for sf: Dictionary in r["surfaces"]:
		var a: Array = sf["arrays"]
		if (a[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
			continue
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], sf["lods"], int(sf["fmt"]))
		var m: Material
		match str(sf["mat"]):
			"skin": m = skin
			"stud":
				var metal := StandardMaterial3D.new()
				var design := clampi(int(spec.get("piercing", 1)), 1, 3)
				metal.albedo_color = [Color("#b8c7d4"), Color("#e7b564"), Color("#f0ddd1")][design - 1]
				metal.metallic = 0.74 if design != 3 else 0.09
				metal.roughness = 0.24 if design != 3 else 0.34
				m = metal
			"kit0", "kit1", "kit2":
				m = kits[int(str(sf["mat"]).right(1))]
				if not (sf["sim"] as PackedByteArray).is_empty():
					pieces.append({"topo": sf["topo"], "sim": sf["sim"], "mat": m})
			"tenis": m = shoe
			"eye":
				var em := ShaderMaterial.new()
				em.shader = load("res://assets/shaders/eye.gdshader")
				em.set_shader_parameter("jaw", FineHead.mouth["angulo"])
				em.set_shader_parameter("iris_col", _c(spec.get("olhos", "#4a2c18")))
				var genes: Dictionary = spec.get("genes", {})
				em.set_shader_parameter("iris_shape", Vector2(float(portrait.get("iris", 0.0)), float(portrait.get("limbo", 0.0))))
				em.set_shader_parameter("iris_seed", float(genes.get("olhos_incl", 0.0)) * 21.1 + float(genes.get("olhos_tam", 0.0)) * 71.4)
				m = em
			"pelo": m = fur
			"fios": m = fios
			_:
				m = _hair_mat(str(sf["mat"]))
				if "sobrancelha" in str(sf["mat"]) and spec.has("sobrancelha"):
					# sobrancelha mais cheia ou mais fina, de pessoa para pessoa
					m = m.duplicate()
					(m as ShaderMaterial).set_shader_parameter("cheia", lerpf(0.72, 1.35, float(spec["sobrancelha"])) * (1.55 if "fina" in str(sf["mat"]) else 1.0))
		if m is ShaderMaterial and int(sf["fmt"]) >> Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT & 7 != 0:
			FineHead.setup(m)
		mesh.surface_set_material(k, m)
		var nome := str(sf["mat"])
		if nome in ["tenis", "fios"] or nome.begins_with("cartao_") and not ("sobrancelha" in nome or "cilios" in nome):
			tira.append(k)
		k += 1
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = mesh
	sk.add_child(mi)
	mi.skeleton = NodePath("..")
	mi.skin = sk.create_skin_from_rest_transforms()
	if r.has("balanco"):
		mi.extra_cull_margin = 0.35       # o cabelo que balança passa da caixa da malha
	mi.set_instance_shader_parameter("expr_k", r.get("olho", Vector4(1, 1, 0, 0)))
	return {"skeleton": sk, "mesh": mi, "skin": skin, "fur": fur, "fios": fios, "kits": kits, "pieces": pieces, "shoe": shoe, "tira": tira, "L": L, "bones": gp, "balanco": r.get("balanco", {})}


static func _hair_mat(n: String) -> ShaderMaterial:
	var key := "mat_" + n
	if not _tex.has(key):
		var m := ShaderMaterial.new()
		var hairlet := "sobrancelha" in n or n == "cartao_cilios"
		m.shader = load("res://assets/shaders/%s.gdshader" % ("pelinhos" if hairlet else "hair"))
		m.set_shader_parameter("tex", texture("cartao_ponytail01" if n in ["cartao_coque_liso", "cartao_tranca_lisa"] else n))
		m.set_shader_parameter("alpha_cut", 0.14 if n == "cartao_cilios" else (0.10 if "sobrancelha" in n else 0.48))
		# quanto do fio o shader desenha: medido na textura, menos nas que são claras demais para os fios aparecerem
		m.set_shader_parameter("proc", float({"cartao_long01": 0.75, "cartao_ponytail01": 0.45, "cartao_coque_solto": 0.8, "cartao_bob_invertido": 0.8}.get(n, _hair_proc(m.get_shader_parameter("tex")))))
		_tex[key] = m
	return _tex[key]


## Quanto o shader precisa desenhar os fios: 1 quando a textura do cabelo é lisa, pouco quando ela já traz os fios.
static func _hair_proc(tx: Texture2D) -> float:
	if tx == null:
		return 1.0
	var img := tx.get_image()
	if img == null:
		return 1.0
	if img.is_compressed():
		img.decompress()
	img = img.duplicate()
	img.resize(48, 48, Image.INTERPOLATE_BILINEAR)
	var sum := 0.0
	var sq := 0.0
	var n := 0.0
	for y in 48:
		for x in 48:
			var c := img.get_pixel(x, y)
			if c.a > 0.5:
				sum += c.r
				sq += c.r * c.r
				n += 1.0
	if n < 8.0:
		return 1.0
	var sd := sqrt(maxf(sq / n - (sum / n) * (sum / n), 0.0))
	return lerpf(1.0, 0.18, smoothstep(0.015, 0.06, sd))


## Mede no esqueleto final, depois da IK e também no replay. A velocidade
## angular distingue a flexão da extensão mesmo quando o ângulo é igual.
## Os últimos ângulos brutos não dependem do limiar de envio ao shader.
static func flex(b: Dictionary, last: Array, dt := 0.0, effort := 0.0, air := 0.0, detail := 1.0) -> void:
	var sk: Skeleton3D = b["skeleton"]
	var gp: Array = b["bones"]
	var a := Vector4.ZERO
	var c := Vector4.ZERO
	var angles := Vector4.ZERO
	var load := Vector4(0.0, 0.0, clampf(effort, 0.0, 1.0), 0.0)
	var tension := Vector4.ZERO
	for s in 2:
		var arm := Bn.BRACO_E if s == 0 else Bn.BRACO_D
		var leg := Bn.COXA_E if s == 0 else Bn.COXA_D
		angles[s] = _bend(sk, gp, arm)
		angles[s + 2] = _bend(sk, gp, leg)
		a[s] = smoothstep(0.35, 2.1, angles[s])
		a[s + 2] = smoothstep(0.25, 1.9, angles[s + 2])
		c[s] = smoothstep(0.05, 0.75, sk.get_bone_pose_rotation(leg + 2).get_euler().x)
		c[s + 2] = smoothstep(0.25, 0.9, (sk.get_bone_pose_rotation(leg) * Vector3.DOWN).z) * 0.8
		var upper := sk.get_bone_pose_rotation(arm - 1) * sk.get_bone_pose_rotation(arm)
		# até 1 é o braço subindo à altura do ombro; de 1 a 2, passando por cima da cabeça
		var rise := (upper * Vector3.DOWN).y
		load[s] = smoothstep(-0.95, 0.20, rise) + smoothstep(0.20, 0.92, rise)
		# A preensão fecha os flexores do antebraço. A flexão dos dedos
		# do pé acompanha a propulsão da panturrilha na saída do apoio.
		var middle := Bn.finger(1 if s == 0 else -1, 2, 1)
		var bend := Quaternion.IDENTITY.angle_to(sk.get_bone_pose_rotation(middle))
		tension[s] = smoothstep(0.28, 1.16, bend)
		tension[s + 2] = smoothstep(0.10, 0.66, -sk.get_bone_pose_rotation(Bn.DEDOS_PE_E + s).get_euler().x)
	# A caixa torácica trabalha em relação à bacia. Girar o atleta
	# inteiro não deve contrair o abdômen nem vincar a camisa.
	var chest := sk.get_bone_pose_rotation(Bn.COLUNA) * sk.get_bone_pose_rotation(Bn.PEITO)
	var up := chest * Vector3.UP
	var front := chest * Vector3.BACK
	var brace := clampf(0.38 * load.z + 0.24 * maxf(tension.x, tension.y) + 0.55 * absf(up.z) + 0.37 * absf(front.x), 0.0, 1.0)
	var trunk := Vector4(1.85 * up.z, 2.85 * up.x, 1.65 * front.x, brace).clampf(-1.0, 1.0)
	var first := last.size() != 12
	var drive := Vector4.ZERO
	if first:
		last.assign([a, c, drive, load, angles, drive, tension, c, load, tension, trunk, trunk])      # enviados; depois o estado de cada ativação
	elif dt > 0.0 and dt <= 0.16:
		# o músculo liga em uns 40 ms e leva o triplo para soltar
		trunk = _activate(last[11], trunk, dt)
		tension = _activate(last[9], tension, dt)
		c = _activate(last[7], c, dt)
		load = _activate(last[8], load, dt)
		var rate := (angles - (last[4] as Vector4)) / (dt * 8.0)
		drive = _activate(last[5], rate.clampf(-1.0, 1.0), dt)
	last[4] = angles
	last[5] = drive
	last[7] = c
	last[8] = load
	load.w = air                     # peito cheio ou vazio (Acabamento)
	last[9] = tension
	last[11] = trunk
	var mi: MeshInstance3D = b["mesh"]
	_flex_param(mi, last, 0, &"dobra", a * detail, first)
	_flex_param(mi, last, 1, &"forca", c * detail, first)
	_flex_param(mi, last, 2, &"impulso", drive * detail, first)
	_flex_param(mi, last, 3, &"carga", load * detail, first)
	_flex_param(mi, last, 6, &"pegada", tension * detail, first)
	_flex_param(mi, last, 10, &"torso_load", trunk * detail, first)


static func _activate(from: Vector4, to: Vector4, dt: float) -> Vector4:
	var on := 1.0 - exp(-dt * 25.0)
	var off := 1.0 - exp(-dt * 8.5)
	for i in 4:
		var rising := absf(to[i]) > absf(from[i]) or to[i] * from[i] < 0.0
		from[i] = lerpf(from[i], to[i], on if rising else off)
	return from


static func _flex_param(mi: MeshInstance3D, last: Array, i: int, key: StringName, value: Vector4, first: bool) -> void:
	if first or (last[i] as Vector4).distance_squared_to(value) > 0.0002:
		last[i] = value
		mi.set_instance_shader_parameter(key, value)


## Ângulo entre o osso i e o seguinte, em radianos (0 = reto).
static func _bend(sk: Skeleton3D, gp: Array, i: int) -> float:
	var u: Vector3 = (gp[i + 1] as Vector3) - (gp[i] as Vector3)
	var d: Vector3 = (gp[i + 2] as Vector3) - (gp[i + 1] as Vector3)
	return u.angle_to(sk.get_bone_pose_rotation(i + 1) * d)


## Expressão simples do rosto. e: sorriso (-1 boca caída .. 1 sorriso), boca (0 fechada .. 1 aberta),
## testa (-1 franzida .. 1 erguida), olhos (0 abertos .. 1 fechados). Para os 16 canais use FineHead.express().
static func face(sk: Skeleton3D, e: Dictionary) -> void:
	var sm := float(e.get("sorriso", 0.0))
	var op := float(e.get("boca", 0.0))
	var br := float(e.get("testa", 0.0))
	var ly := float(e.get("olhos", 0.0))
	var up := maxf(sm, 0.0)
	FineHead.express(sk, {"piscar_e": ly, "piscar_d": ly, "aperta": 0.45 * up, "sorriso_e": 0.75 * up, "sorriso_d": 0.72 * up, "triste": maxf(-sm, 0.0) * 0.6,
		"boca": op * 0.55, "labios_estica": 0.2 * up, "testa_dentro": maxf(br, 0.0) * 0.8, "testa_fora": maxf(br, 0.0) * 0.8,
		"franzir": maxf(-br, 0.0), "nariz": maxf(-br, 0.0) * 0.35, "olhos_abertos": maxf(br, 0.0) * 0.4 * (1.0 - ly)})


## Pronto para nadar: descalço e de touca, com o cabelo preso dentro dela. A roupa continua a mesma.
static func banhista(b: Dictionary, on: bool, kit: Dictionary) -> void:
	if _oculta == null:
		_oculta = ShaderMaterial.new()
		_oculta.shader = load("res://assets/shaders/oculta.gdshader")
	for k: int in b["tira"]:
		(b["mesh"] as MeshInstance3D).set_surface_override_material(k, _oculta if on else null)
	(b["skin"] as ShaderMaterial).set_shader_parameter("shod", 0.0 if on else 1.0)
	dress(b, {"cap": 1.0 if on else 0.0, "cap_col": kit.get("top_col", Color.WHITE), "sock": 0.0 if on else float(kit.get("sock", 0.0))})


## Aplica um uniforme (parâmetros dos shaders athlete_*).
static func dress(b: Dictionary, kit: Dictionary) -> void:
	if kit.has("design"):
		# camisa e regata de jogo em malha com furinhos, calção em sarja de microfibra, compressão em jersey
		var jogo := float(kit.get("tela", 0.0)) > 0.0
		var solto := float(kit.get("elastico", 0.0)) > 0.0
		var basquete := int(kit["design"]) == Kits.Cut.BASKETBALL
		var panos := ["furos" if jogo else "jersey", "jersey" if not solto else ("furos" if basquete else "sarja"), "jersey"]
		var pano := str(kit.get("pano", ""))
		if pano != "":
			panos = [pano, pano if pano in ["cetim", "canelado"] else panos[1], pano]
		for i in 3:
			(b["kits"][i] as ShaderMaterial).set_shader_parameter("tecido", Build.relief("tecido_" + str(panos[i])))
	for key: String in kit:
		if key == "pano":
			continue
		if key.begins_with("shoe_"):
			(b["shoe"] as ShaderMaterial).set_shader_parameter(key.substr(5), kit[key])
			continue
		for m: ShaderMaterial in [b["skin"]] + (b["kits"] as Array):
			m.set_shader_parameter(key, kit[key])
		if key in ["cap", "wet", "suor", "headband"] and b.has("fur"):
			(b["fur"] as ShaderMaterial).set_shader_parameter(key, kit[key])
			(b["fios"] as ShaderMaterial).set_shader_parameter(key, kit[key])
