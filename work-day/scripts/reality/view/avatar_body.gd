extends RefCounted
## CÓPIA de scripts/actors/body/mh_body.gd para o reality (a original é do escritório e não muda).
## Diferenças: divide os dados já carregados com a MhBody, regata e alça com borda lisa (malha
## subdividida e corte por posição), raiz do cabelo sem capacete, pele com faixa de tom própria.
##
## Corpo base MakeHuman (MPFB2, ativos CC0) no lugar da malha feita por código. A malha base tem
## anatomia de verdade (13 mil vértices de pele, olhos, dentes, língua) e muda de forma por alvos:
## sexo, idade, músculo, peso, altura e etnia (o sistema "macro" do MakeHuman) e os genes de rosto e
## corpo da Anatomy (nariz, boca, olhos, queixo, maçãs, orelhas, ombros, quadril, cintura...).
##
## Os 163 ossos do MakeHuman já vêm somados nos 60 do Work Day (tools/content/gerar_makehuman.py),
## então o HumanAnimator, as expressões e as poses de sempre mexem este corpo sem mudança. A malha
## base está em pose "A" (braços abertos a ~40°); aqui ela é levada para a pose de descanso do jogo
## (braços caídos ao lado do corpo, pernas retas) por skinning antes de montar o esqueleto.
##
## Roupa: a "malha justa" do MakeHuman (um macacão colado ao corpo) vira a casca da peça de cima, da
## de baixo e do calçado, cortada por pixel na gola, manga, cava, barra e cano (o mesmo shader das
## peças antigas); a "saia" do MakeHuman faz saia e vestido. Cabelo sai do molde de cabelo do
## MakeHuman cortado no comprimento do penteado.
##
## Dados: assets/humanos/makehuman (gerados) e data/makehuman.json (genes -> alvos).

const Bn = preload("res://scripts/actors/body/bones.gd")
const Atelier = preload("res://scripts/reality/view/atelier.gd")
const Rig = preload("res://scripts/actors/body/rig.gd")
const MO = preload("res://scripts/actors/body/mesh_out.gd")
const Wear = preload("res://scripts/actors/body/wear.gd")
const Tailoring = preload("res://scripts/actors/body/tailoring.gd")
const Hair = preload("res://scripts/reality/view/avatar_hair.gd")
const Groom = preload("res://scripts/reality/view/avatar_groom.gd")
const DIR := "res://assets/humanos/makehuman/"

const M_SKIN := 0
const M_HAIR := 4
const M_EYE := 5
const M_MOUTH := 18
const M_METAL := 6
const M_NAIL := 12
const M_CURLS := 15
const M_SHOE := 16
const CUT := 512

## Cabeça lisa de perto e expressões por textura
const Fine = preload("res://scripts/reality/view/avatar_head.gd")
## Penteados em fitas de fios e pelos curtos (barba e máquina)
const Fitas = preload("res://scripts/reality/view/avatar_fitas.gd")
const Tenis = preload("res://scripts/reality/view/avatar_tenis.gd")
const Tecido = preload("res://scripts/reality/view/avatar_tecido.gd")
const Pelos = preload("res://scripts/reality/view/avatar_pelos.gd")
## Comprimento da barba em metros; as que não estão aqui ficam só na pele
const BEARD := {"lenhador": 0.026, "cheia": 0.013, "cavanhaque": 0.010, "ancora": 0.008, "costeletas": 0.006, "bigode": 0.007, "mosca": 0.007,
	"circular": 0.008, "ferradura": 0.008, "desenhada": 0.0042, "curta": 0.0055, "vandyke": 0.012}

static var _ok := -1
static var _base := PackedVector3Array()
static var _bones := PackedInt32Array()
static var _weights := PackedFloat32Array()
static var _regions := PackedByteArray()
static var _parts: Dictionary = {}
static var _joints: Dictionary = {}
static var _vref: Dictionary = {}
static var _masks: Dictionary = {}
static var _lip_indices := PackedInt32Array()
static var _tindex: Dictionary = {}
static var _tbuf := PackedByteArray()
static var _tcache: Dictionary = {}
static var _cfg: Dictionary = {}
static var _lock := Mutex.new()
static var _cards: Dictionary = {}
static var _clothes: Dictionary = {}
static var _cloth_mats: Dictionary = {}
## Peça do jogo -> roupa modelada do MakeHuman [mulher, homem]; o resto continua casca feita aqui
const TOPS := {"blazer": ["male_elegantsuit01", "male_elegantsuit01"]}
const BOTTOMS := {}
## Como cada pano responde na física: rigidez, quanto o ar empurra, quanto absorve de água.
const FABRICS := {"malha": Vector3(1.0, 1.0, 0.69), "moletom": Vector3(1.35, 0.55, 0.9), "tecido": Vector3(1.15, 0.9, 0.5),
	"jeans": Vector3(1.55, 0.4, 0.7), "couro": Vector3(1.7, 0.3, 0.05), "elastano": Vector3(1.2, 0.3, 0.3)}
const DENIM := ["calca_jeans", "bermuda_jeans", "short_jeans"]
static var _skin_arr: Texture2DArray = null
const SKIN_LAYERS := ["jovem_f", "jovem_m", "meia_f", "meia_m", "velho_f", "velho_m"]


## Dados prontos? Carrega na primeira chamada (chame na thread principal: HumanBuilder.warm_up).
static func available() -> bool:
	if _ok == -1:
		_ok = 1 if _load() else 0
	return _ok == 1 and bool(_cfg.get("ativo", true))


static func _load() -> bool:
	# os mesmos vetores da MhBody (só leitura, sem copiar a memória)
	if not MhBody.available():
		return false
	_base = MhBody._base
	_bones = MhBody._bones
	_weights = MhBody._weights
	_regions = MhBody._regions
	_parts = MhBody._parts
	_joints = MhBody._joints
	_vref = MhBody._vref
	_masks = MhBody._masks
	_lip_indices = MhBody._lip_indices
	_tindex = MhBody._tindex
	_tbuf = MhBody._tbuf
	_tcache = MhBody._tcache
	_lock = MhBody._lock
	_cfg = MhBody._cfg
	_cards = MhBody._cards
	_clothes = MhBody._clothes
	MhBody.skin_detail()
	_skin_arr = MhBody._skin_arr
	Fine.warm_up()
	Tecido.warm_up(_parts["justa"], _bones, _weights, _regions)
	# corpo de referência para sortear onde nascem os pelos
	var P := morph({"realista/male": 1.0, "macrodetails/universal-male-young-averagemuscle-averageweight": 1.0,
		"macrodetails/african-male-young": 0.33, "macrodetails/asian-male-young": 0.33, "macrodetails/caucasian-male-young": 0.34})
	var lo := INF
	var hi := -INF
	for i: int in _parts["pele"]["v"]:
		lo = minf(lo, P[i].y)
		hi = maxf(hi, P[i].y)
	for i in P.size():
		P[i] = (P[i] - Vector3(0, lo, 0)) * (1.75 / (hi - lo))
	Pelos.warm_up(P, {"l-eye": _joint(P, "l-eye"), "head": _joint(P, "head")}, 1.75)
	return true


static func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}


## Alvo decodificado: [índices, deltas]. Vazio se não existir. Seguro entre threads.
static func target(name: String) -> Array:
	_lock.lock()
	var got: Variant = _tcache.get(name)
	_lock.unlock()
	if got != null:
		return got
	if name.begins_with("vig/"):
		return _shape(name)
	if not _tindex.has(name):
		return []
	var span: Array = _tindex[name]
	var start := int(span[0])
	var count := int(span[1])
	var idx := PackedInt32Array()
	var dl := PackedVector3Array()
	idx.resize(count)
	dl.resize(count)
	const Q := 0.00005
	for e in count:
		var o := (start + e) * 8
		idx[e] = _tbuf.decode_u16(o)
		dl[e] = Vector3(_tbuf.decode_s16(o + 2), _tbuf.decode_s16(o + 4), _tbuf.decode_s16(o + 6)) * Q
	var r := [idx, dl]
	_lock.lock()
	_tcache[name] = r
	_lock.unlock()
	return r


## Formas extras do criador (tools/reality/gerar_formas.py): mesmo formato dos alvos do MakeHuman.
static var _sindex: Dictionary = {}
static var _sbuf := PackedByteArray()


static func _shape(name: String) -> Array:
	_lock.lock()
	if _sindex.is_empty():
		_sindex = _read_json("res://assets/reality/corpos/formas_indice.json")
		_sbuf = FileAccess.get_file_as_bytes("res://assets/reality/corpos/formas.bin")
	var span: Array = _sindex.get(name, [])
	_lock.unlock()
	if span.is_empty():
		return []
	var start := int(span[0])
	var count := int(span[1])
	var idx := PackedInt32Array()
	var dl := PackedVector3Array()
	idx.resize(count)
	dl.resize(count)
	for e in count:
		var o := (start + e) * 8
		idx[e] = _sbuf.decode_u16(o)
		dl[e] = Vector3(_sbuf.decode_s16(o + 2), _sbuf.decode_s16(o + 4), _sbuf.decode_s16(o + 6)) * 0.00005
	var r := [idx, dl]
	_lock.lock()
	_tcache[name] = r
	_lock.unlock()
	return r


# ------------------------------------------------------------------ forma (sistema macro)

## O que o criador escolheu para a pele, no formato que o shader lê (ver reality_body.gdshaderinc).
static var _pele: Dictionary = {}


static func _creator_params(p: Dictionary, age: float) -> Dictionary:
	_lock.lock()
	if _pele.is_empty():
		_pele = _read_json("res://data/reality/pele.json")
	_lock.unlock()
	var d: Dictionary = p.get("pele_det", {})
	var m: Dictionary = p.get("make", {})
	var ink := func(k: String) -> Vector4:
		var v: Array = m.get(k, [])
		if v.size() < 2 or float(v[1]) <= 0.0:
			return Vector4.ZERO
		var c := HumanBuilder._c(v[0])
		return Vector4(c.r, c.g, c.b, clampf(float(v[1]), 0.0, 1.0))
	var pos := func(list: String, id: String) -> int:
		var l: Array = _pele.get(list, [])
		for i in l.size():
			if l[i][0] == id:
				return i
		return -1
	var liner: float = {"fino": 0.35, "gatinho": 0.8, "grosso": 1.0, "esfumado": 0.5}.get(str(m.get("delineado", "")), 0.0)
	var out := {"face_b": ink.call("blush"), "face_c": ink.call("sombra"),
		"face_d": Vector4(float(d.get("sardas", 0.0)), float(d.get("pintas", 0.15)), float(d.get("olheiras", 0.0)), clampf(float(d.get("rugas", 0.0)) + smoothstep(46.0, 78.0, age) * 0.55, 0.0, 1.0)),
		"face_e": Vector4(float(d.get("vermelhidao", 0.0)), float(d.get("oleosidade", 0.25)), float(d.get("vitiligo", 0.0)), float(d.get("manchas", 0.0))),
		"face_f": Vector4(liner, float(m.get("contorno", 0.0)), float(m.get("gloss", 0.0)), float(maxi(0, pos.call("cicatrizes", str(d.get("cicatriz", "")))))),
		"face_h": Vector4.ZERO, "face_i": Vector4.ZERO, "face_j": Vector4.ZERO, "face_k": Vector4.ZERO}
	var keys := ["face_h", "face_i", "face_j", "face_k"]
	var ts: Array = p.get("tatuagens", [])
	for i in mini(ts.size(), 4):
		var t: Dictionary = ts[i]
		var a: int = pos.call("desenhos", str(t.get("desenho", "")))
		var b: int = pos.call("lugares", str(t.get("lugar", "")))
		if a >= 0 and b >= 0:
			out[keys[i]] = Vector4(a + 32 * b, clampf(float(t.get("tam", 0.04)), 0.012, 0.11), deg_to_rad(float(t.get("giro", 0.0))), clampf(float(t.get("forca", 0.9)), 0.05, 0.99) + 2.0 * maxi(0, pos.call("tinta", str(t.get("tinta", "preto")))))
	return out


## Meia largura e meia profundidade do quadril vestido: o braço que balança passa por fora dele.
static func _hip_extent(P: PackedVector3Array, j: Dictionary, fit: Dictionary) -> Vector2:
	var out := Vector2.ZERO
	var crotch := float(j["crotch"])
	var band := 0.10 * float(j["H"])
	for i: int in _parts["pele"]["v"]:
		if _regions[i] != 1 and P[i].y > crotch and P[i].y < crotch + band:
			out = out.max(Vector2(absf(P[i].x), absf(P[i].z)))
	var ease := maxf(float((fit["top"] as Dictionary).get("folga", 0.0)), float((fit["bottom"] as Dictionary).get("folga", 0.0)))
	return out + Vector2.ONE * ease


## Pesos dos alvos para uma aparência: {nome do alvo: peso}.
static func target_weights(p: Dictionary, j: Dictionary) -> Dictionary:
	var out := {}
	var male := 1.0 - float(j["fem"])
	var g := {"female": 1.0 - male, "male": male}
	var am: Dictionary = _cfg.get("idade_mh", {})
	var y0 := float(am.get("jovem_anos", 25.0))
	var y1 := float(am.get("velho_anos", 90.0))
	var t_old := clampf((float(j["age"]) - y0) / (y1 - y0), 0.0, 1.0)
	var a := {"young": 1.0 - t_old, "old": t_old}
	var b: Dictionary = j["b"]
	var mus := clampf(0.5 + (float(b.get("musculo", 0.35)) - 0.35) * 1.25, 0.0, 1.0)
	var wt := clampf(0.5 + (float(b.get("gordura", 0.4)) - 0.4) * 1.15, 0.0, 1.0)
	var m := _tri(mus, "muscle")
	var w := _tri(wt, "weight")
	for gk: String in g:
		for ak: String in a:
			var ga := float(g[gk]) * float(a[ak])
			if ga <= 0.0:
				continue
			for mk: String in m:
				for wk: String in w:
					var ww := ga * float(m[mk]) * float(w[wk])
					if ww > 0.0001:
						out["macrodetails/universal-%s-%s-%s-%s" % [gk, ak, mk, wk]] = ww
			# etnia
			var eth := ethnicity(j)
			for e: String in eth:
				var ew := ga * float(eth[e])
				if ew > 0.0001:
					out["macrodetails/%s-%s-%s" % [e, gk, ak]] = ew
			# altura relativa à média do sexo (o resto da altura sai da escala)
			var mean := 1.75 if gk == "male" else 1.62
			var hv := clampf((float(j["H"]) - mean) / 0.36, -1.0, 1.0)
			if absf(hv) > 0.01:
				out["macrodetails/height/%s-%s-averagemuscle-averageweight-%s" % [gk, ak, "maxheight" if hv > 0.0 else "minheight"]] = ga * absf(hv)
	# busto
	if float(j["fem"]) > 0.5:
		var bust := clampf(float(b.get("busto", 0.0)) + (wt - 0.5) * 0.6, -1.0, 1.0) * float((_cfg.get("busto", {}) as Dictionary).get("forca", 0.8))
		for ak: String in a:
			if absf(bust) > 0.02:
				out["breast/female-%s-averagemuscle-averageweight-%s-averagefirmness" % [ak, "maxcup" if bust > 0.0 else "mincup"]] = float(a[ak]) * absf(bust)
	# genes de rosto e corpo
	var genes: Dictionary = (j["f"] as Dictionary).duplicate()
	# lábio de verdade tem uns 16 a 19 mm de altura fechado; o da malha base passa disso e parece borracha.
	# O gene cheio continua cheio, só não dobra de tamanho.
	# olho da malha base é pequeno para a cabeça: a fenda real tem uns 30 mm
	genes["olhos_tam"] = float(genes.get("olhos_tam", 0.0)) * 0.8 + 0.34
	var thick: float = ethnicity(j)["asian"] if ethnicity(j).has("asian") else 0.0      # o alvo asiático dobra o lábio
	for lip: String in ["labios", "labio_sup"]:
		var lv := float(genes.get(lip, 0.0))
		genes[lip] = (lv * 0.72 if lv > 0.0 else lv) - (0.30 if float(j["fem"]) > 0.5 else 0.14) - 0.4 * thick
	genes.merge(b)
	for gene: String in _cfg.get("genes", {}):
		if not genes.has(gene):
			continue
		var v := float(genes[gene])
		if absf(v) < 0.02:
			continue
		var spec: Dictionary = _cfg["genes"][gene]
		var ts: Array = spec["alvos"]
		var k := float(spec.get("forca", 0.7)) * absf(v)
		for pair in range(0, ts.size(), 2):
			var tn: String = ts[pair + (1 if v > 0.0 else 0)]
			out[tn] = float(out.get(tn, 0.0)) + k
	# corpo e rosto esculpidos a partir de anatomia real (Human Base Meshes, CC0). A escultura antiga fica só num resto,
	# para quem já tinha rosto salvo continuar parecido.
	out["realista/female"] = 1.0 - male
	out["realista/male"] = male
	var lean := clampf(0.22 + 1.05 * mus - 0.95 * maxf(wt - 0.42, 0.0), 0.0, 1.2)
	out["musculos/female"] = (1.0 - male) * lean * 0.30
	out["musculos/male"] = male * lean * 0.45
	var extra: Dictionary = p.get("formas", {})
	for id: String in extra:
		var v := clampf(float(extra[id]), -1.3, 1.3)
		if absf(v) > 0.015:
			out["vig/%s-%s" % [id, "mais" if v > 0.0 else "menos"]] = absf(v)
	return out


static func _tri(v: float, word: String) -> Dictionary:
	if v < 0.5:
		return {"min" + word: 1.0 - v / 0.5, "average" + word: v / 0.5}
	return {"average" + word: 1.0 - (v - 0.5) / 0.5, "max" + word: (v - 0.5) / 0.5}


## Mistura african/asian/caucasian: pela ancestralidade quando a aparência tem, senão pelo tom
## de pele (pele escura puxa african) com um pouco de asian sorteado pela pessoa.
static func ethnicity(j: Dictionary) -> Dictionary:
	var out := {"african": 0.0, "asian": 0.0, "caucasian": 0.0}
	var anc: Dictionary = j.get("anc", {})
	var map: Dictionary = _cfg.get("etnia", {})
	var tot := 0.0
	if not anc.is_empty():
		for k: String in anc:
			for e: String in (map.get(k, {}) as Dictionary):
				out[e] += float(anc[k]) * float(map[k][e])
	else:
		var skin: Color = j.get("skin_col", Color(0.8, 0.6, 0.45))
		var dark := 1.0 - smoothstep(0.28, 0.72, skin.v)
		var asian := float(j.get("asian_hint", 0.0))
		out["african"] = dark
		out["asian"] = asian * (1.0 - dark)
		out["caucasian"] = (1.0 - dark) * (1.0 - asian)
	for e: String in out:
		tot += float(out[e])
	if tot <= 0.0:
		return {"caucasian": 1.0}
	for e: String in out:
		out[e] = float(out[e]) / tot
	return out


static func morph(weights: Dictionary) -> PackedVector3Array:
	var P := _base.duplicate()
	for name: String in weights:
		var w := float(weights[name])
		var t := target(name)
		if t.is_empty():
			continue
		var idx: PackedInt32Array = t[0]
		var dl: PackedVector3Array = t[1]
		for e in idx.size():
			P[idx[e]] += dl[e] * w
	return P


static func _centroid(P: PackedVector3Array, ids: PackedInt32Array) -> Vector3:
	var c := Vector3.ZERO
	for i in ids:
		c += P[i]
	return c / maxf(ids.size(), 1)


static func _joint(P: PackedVector3Array, name: String) -> Vector3:
	return _centroid(P, _joints.get(name, PackedInt32Array()))


# ------------------------------------------------------------------ pose de descanso do jogo

## Leva a pose "A" do MakeHuman para a de descanso do jogo: braço caído com o cotovelo um pouco para
## fora, antebraço reto e a palma virada para a coxa; perna reta. Skinning nos ossos do Work Day.
static func _repose(P: PackedVector3Array, J: Dictionary) -> void:
	var T := {}   # osso -> Transform3D
	for s: int in [1, -1]:
		var sd := "l" if s == 1 else "r"
		var S: Vector3 = J[sd + "-shoulder"]
		var E: Vector3 = J[sd + "-elbow"]
		var W: Vector3 = J[sd + "-hand"]
		var up := (E - S)
		var r1 := Quaternion(up.normalized(), Vector3(s * 0.1, -1.0, 0.0).normalized())
		var t1 := _rot_about(S, r1)
		var E2 := t1 * E
		var W1 := t1 * W
		var fore := (W1 - E2)
		var r2 := Quaternion(fore.normalized(), Vector3(s * 0.06, -1.0, 0.07).normalized())
		var t2 := _rot_about(E2, r2) * t1
		# palma para dentro: gira mão e dedos no eixo do antebraço até a palma olhar para a coxa
		var W2 := t2 * W
		var i1 := t2 * (J[sd + "-finger-2-1"] as Vector3)
		var i5 := t2 * (J[sd + "-finger-5-1"] as Vector3)
		var axis := (W2 - E2).normalized()
		var across := (i5 - i1)
		across -= axis * across.dot(axis)
		# palma voltada para o corpo: o mindinho fica para trás (-z) do indicador
		var want := Vector3(0, 0, -1)
		want -= axis * want.dot(axis)
		var ang := across.normalized().signed_angle_to(want.normalized(), axis) if across.length() > 0.001 else 0.0
		var t3 := _rot_about(W2, Quaternion(axis, ang)) * t2
		var t_half := _rot_about(W2, Quaternion(axis, ang * 0.45)) * t2
		T[Bn.OMBRO_E if s == 1 else Bn.OMBRO_D] = _rot_about(S, Quaternion.IDENTITY.slerp(r1, 0.12))
		T[Bn.BRACO_E if s == 1 else Bn.BRACO_D] = t1
		T[Bn.ANTEBRACO_E if s == 1 else Bn.ANTEBRACO_D] = t_half
		T[Bn.MAO_E if s == 1 else Bn.MAO_D] = t3
		for f in 5:
			for sg in 3:
				T[Bn.finger(s, f, sg)] = t3
		# perna
		var Hp: Vector3 = J[sd + "-upper-leg"]
		var K: Vector3 = J[sd + "-knee"]
		var A: Vector3 = J[sd + "-ankle"]
		var l1 := Quaternion((K - Hp).normalized(), Vector3(-s * 0.03, -1.0, 0.01).normalized())
		var tl1 := _rot_about(Hp, l1)
		var K2 := tl1 * K
		var A1 := tl1 * A
		var l2 := Quaternion((A1 - K2).normalized(), Vector3(-s * 0.01, -1.0, -0.02).normalized())
		var tl2 := _rot_about(K2, l2) * tl1
		T[Bn.COXA_E if s == 1 else Bn.COXA_D] = tl1
		T[Bn.CANELA_E if s == 1 else Bn.CANELA_D] = tl2
		T[Bn.PE_E if s == 1 else Bn.PE_D] = tl2
		T[Bn.DEDOS_PE_E if s == 1 else Bn.DEDOS_PE_D] = tl2
	# vértices
	for i in P.size():
		var p := P[i]
		var acc := Vector3.ZERO
		var tw := 0.0
		var moved := false
		for k in 4:
			var w := _weights[i * 4 + k]
			if w <= 0.0:
				continue
			var b := _bones[i * 4 + k]
			if T.has(b):
				acc += (T[b] as Transform3D) * p * w
				moved = true
			else:
				acc += p * w
			tw += w
		if moved and tw > 0.0:
			P[i] = acc / tw
	# juntas: cada uma vai com o osso que ela comanda
	for name: String in J:
		var bone := _joint_bone(name)
		if bone >= 0 and T.has(bone):
			J[name] = (T[bone] as Transform3D) * (J[name] as Vector3)


static func _rot_about(c: Vector3, q: Quaternion) -> Transform3D:
	var b := Basis(q)
	return Transform3D(b, c - b * c)


static func _joint_bone(name: String) -> int:
	var s := 1 if name.begins_with("l-") else (-1 if name.begins_with("r-") else 0)
	if s == 0:
		return -1
	var n := name.substr(2)
	if n == "elbow":
		return Bn.BRACO_E if s == 1 else Bn.BRACO_D
	if n == "hand" or n.begins_with("hand-"):
		return Bn.ANTEBRACO_E if s == 1 else Bn.ANTEBRACO_D
	if n.begins_with("finger"):
		return Bn.MAO_E if s == 1 else Bn.MAO_D
	if n == "knee":
		return Bn.COXA_E if s == 1 else Bn.COXA_D
	if n == "ankle" or n.begins_with("toe") or n.begins_with("foot"):
		return Bn.CANELA_E if s == 1 else Bn.CANELA_D
	return -1


# ------------------------------------------------------------------ montagem

## Mesma saída do HumanBuilder.build_arrays: superfícies (pele numa, roupa e cabelo na outra), j e face.
static func build_arrays(p: Dictionary) -> Dictionary:
	var j := Rig.proportions(p)
	var lk := HumanBuilder._look(p, j)
	var fx := Hair.resolve(p)
	lk["hair_style"] = fx["base"]
	lk["ids"] = [p.get("blusa", ""), p.get("calca", ""), str(p.get("estilo", "")) in ["esportivo", "urbano"]]
	lk["man"] = str(p.get("sexo", "f")) == "m"
	lk["fx"] = fx
	if str(p.get("olhos_cor2", "")) != "":
		lk["eye_col2"] = HumanBuilder._c(p["olhos_cor2"])
	j["homem"] = lk["man"]
	var lean := clampf(1.15 - 1.3 * float(p.get("peso", 0.4)), 0.0, 1.0)
	var strong := clampf(float(p.get("musculo", 0.4)), 0.0, 1.0)
	j["pele_corpo"] = Vector3(1.0, (0.10 + 0.90 * smoothstep(0.35, 0.9, strong)) * lean, smoothstep(0.55, 1.0, strong) * lean * (1.0 if lk["man"] else 0.4))
	lk["beard_len"] = float(p.get("barba_comp", 0.0))
	var own_face: Dictionary = p.get("rosto", {})
	lk["iris"] = Color(float(own_face.get("iris_raio", 0.5)), float(own_face.get("iris_anel", 0.5)), float(own_face.get("iris_dourado", 0.4)), float(own_face.get("pupila", 0.44)))
	lk["beard_dens"] = clampf(float(p.get("barba_densidade", 0.8)), 0.0, 1.0)
	lk["band_col"] = HumanBuilder._c(p.get("cor_elastico", "#17171a"))
	var make: Dictionary = p.get("make", {})
	if str(make.get("batom", "")) != "":
		lk["lips"] = HumanBuilder._c(make["batom"]).lerp(lk["skin"], 0.12)
	var fit := HumanBuilder._outfit(p, j, lk)
	if p.get("atelie") is Dictionary:
		Atelier.cut(fit, p["atelie"], str(p.get("blusa", "")), str(p.get("calca", "")), lk)
	if fit["bottom"].has("cava") and p.has("cava"):
		fit["bottom"] = (fit["bottom"] as Dictionary).duplicate()
		fit["bottom"]["cava"] = clampf(float(p["cava"]), 0.0, 1.0)
	# cropped termina abaixo do busto em qualquer corpo; mais alto que isto, só roupa de praia
	var hem := float(fit["top"].get("barra", 0.0))
	if hem > 2.95 and hem < 4.0:
		fit["top"] = (fit["top"] as Dictionary).duplicate()
		fit["top"]["barra"] = 2.95
	# blusa justa com saia entra no cós: por fora, as duas malhas coladas ao corpo se cruzavam em serrilha
	if fit["bottom"].has("saia") and not fit["top"].is_empty() and not fit["top"].has("saia") and str(fit["top"].get("tecido", "")) == "elastano":
		fit["top"] = (fit["top"] as Dictionary).duplicate()
		fit["top"]["para_dentro"] = true
	j["skin_col"] = lk["skin"]
	j["anc"] = p.get("ancestralidade", {})
	j["asian_hint"] = clampf(float(absi(str(p.get("nome", "")).hash()) % 100) / 100.0 - 0.7, 0.0, 0.3) * 2.0
	var P := morph(target_weights(p, j))
	# escala para a altura exata, pés no chão, quadril no meio
	var skin_v: PackedInt32Array = _parts["pele"]["v"]
	var lo := INF
	var hi := -INF
	for i in skin_v:
		lo = minf(lo, P[i].y)
		hi = maxf(hi, P[i].y)
	var H := float(j["H"])
	var k := H / maxf(hi - lo, 0.1)
	var pelvis := _joint(P, "pelvis")
	var shift := Vector3(-pelvis.x, -lo, -pelvis.z)
	for i in P.size():
		P[i] = (P[i] + shift) * k
	var J := {}
	for name: String in _joints:
		J[name] = _joint(P, name)
	_repose(P, J)
	# O risório marca a bochecha. Mede a boca no contorno real dos lábios
	# deformados pelos genes, preservando o pivô da mandíbula e os 60 ossos.
	var lip_bounds := AABB()
	if not _lip_indices.is_empty():
		lip_bounds.position = P[_lip_indices[0]]
		for i in _lip_indices:
			lip_bounds = lip_bounds.expand(P[i])
	J["mouth_c"] = lip_bounds.get_center() if lip_bounds.has_volume() else (J.mouth as Vector3) - Vector3.UP * 0.035
	J["mouth_width"] = maxf(0.018, lip_bounds.size.x * 0.5)
	J["eye_center"] = ((J["l-eye"] as Vector3) + (J["r-eye"] as Vector3)) * 0.5
	J["brow_width"] = float(j.f.get("sobrancelha_grossa", 0.0))
	J["hair_style"] = lk.hair_style
	J["hair_fx"] = fx
	J["streaks"] = lk.streaks if str(fx["tinta"]) == "luzes" else lk.hair
	J["tint2"] = lk.streaks
	J["skin_tone"] = lk.skin
	J["part_side"] = 1.0 if int(lk.badge_code) % 2 else -1.0
	var persona := _portrait_spec(p, j)
	Fine.personalize(P, J, persona)
	J["persona"] = persona
	J["lip"] = P[int(Fine.mouth["labio"])]
	J["olho"] = Fine.fit(P, H, 0.12)
	var g := _skeleton(J, P)
	_fill_j(j, J, g, P)
	j["envelope"] = _hip_extent(P, j, fit)
	# normais por vértice do MakeHuman (as costuras de UV não quebram a normal)
	var N := _normals(P, ["pele"])
	var ob := MO.new()
	var ow := MO.new()
	# roupas modeladas: o que tiver peça do MakeHuman sai da casca e esconde a pele por baixo
	var pj := p.duplicate()
	pj["_j"] = j
	var plan := _garment_plan(pj, fit, lk)
	lk["blazer"] = p.get("blusa", "") == "blazer" and not plan.is_empty() and plan[0].slot == "top"
	lk["top_loose"] = "sim" if not (fit["top"] as Dictionary).is_empty() and not bool((fit["top"] as Dictionary).get("para_dentro", false)) and float((fit["top"] as Dictionary).get("barra", 1.0)) < 2.2 else ""
	var fit_shell := fit.duplicate()
	for g2: Dictionary in plan:
		fit_shell[g2["slot"]] = {} if g2["slot"] != "shoe" else {"forma": ""}
	var cover := _coverage(P, J, j, fit_shell, lk)
	cover["lining"] = (fit_shell["bottom"] as Dictionary).has("saia") or (fit_shell["top"] as Dictionary).has("saia")
	cover["hide_base"] = _hidden_base(P, j, plan)
	J["ossos"] = g
	var skin_part := _skin(ob, P, N, j, lk, cover, J)
	var skin_t := ob.idx.size()
	_eyes(ob, P, J, lk)
	_mouth_parts(ob, P, J)
	var NT := _normals(P, ["justa"])
	var cloth := _garments(ow, P, NT, J, j, lk, fit_shell, cover)
	if fit_shell.shoe.get("forma", "") == "salto":
		_raise_heels(ob, ow, g, j, fit_shell.shoe, lk.shoe_col)
	var skirt_bones := _skirt(ow, P, j, lk, fit_shell, g)
	var strands := Groom.Strips.new()
	_hair(strands, ob, P, N, J, j, lk)
	_face_hair(strands, P, p, J, lk)
	if J.has("scalp"):
		if not J.has("couro"):
			Hair.grow(ow, J["scalp"], fx, lk, J, Groom.has(fx))
		if J.has("groom"):
			Groom.escape(strands, J["groom"], J["scalp"].lines)
		Hair.headwear(ow, J["scalp"], fx, HumanBuilder._c(p.get("cor_cabeca", "#1c1c22")), HumanBuilder._c(p.get("cor_cabeca2", "#d8d2c4")), H)
	_glasses(ow, J, j, lk)
	_accessories(ow, P, NT, J, j, lk, fit, g, not plan.is_empty() and (plan[0] as Dictionary)["slot"] == "top")
	# A borda da calça já vestida define onde a camisa vai entrar.
	var garments := {}
	var waist := -INF
	for entry: Dictionary in plan:
		if entry.slot == "bottom":
			var trousers := _modeled_piece(P, J, entry, fit)
			garments.bottom = trousers
			Tailoring.finish_bottom(trousers, j, lk.bottom_style)
			if fit.top.get("para_dentro", false):
				waist = Tailoring.waist_height(trousers, j)
				Tailoring.waistband(ow, trousers, waist, H, lk)
	for entry: Dictionary in plan:
		if entry.slot == "bottom":
			continue
		if entry.has("tuck") and is_finite(waist):
			entry.tuck = waist
		var garment := _modeled_piece(P, J, entry, fit)
		garments[entry.slot] = garment
		if entry.slot == "top":
			Tailoring.finish_top(ow, garment, j, J.neck, fit.top, lk, g)
	ob.normals_from_tris()
	ow.normals_from_tris()
	Fine.spread(ob)
	var arr := ob.to_arrays()
	# de longe a cabeça volta para a malha base; de perto entra a fina
	var skin_lods := {0.0011: arr[Mesh.ARRAY_INDEX]}
	var far := _lods(arr)
	for q: float in far:
		skin_lods[maxf(q, 0.0022)] = far[q]
	var close: PackedInt32Array = skin_part["close"]
	close.append_array(ob.idx.slice(skin_t))          # olhos e boca
	var rows := Fine.skin_ids().duplicate()
	rows.resize(ob.verts.size())
	var skin_fmt := MO.FORMAT | Fine.attach(arr, rows, (_parts["pele"]["v"] as PackedInt32Array).size())
	arr[Mesh.ARRAY_INDEX] = close
	var fur := _fur(ob, arr, j, J, lk)
	var surfaces: Array = [{"arrays": arr, "lods": skin_lods, "wear": false, "fmt": skin_fmt}]
	if ow.verts.size() > 0:
		var arr2 := ow.to_arrays()
		surfaces.append({"arrays": arr2, "lods": _lods(arr2), "wear": true})
	for sf: Dictionary in cloth:
		if sf["card"] == "":
			sf.erase("card")
		surfaces.append(sf)
	for g3: Dictionary in plan:
		var og: MO = garments[g3.slot]
		if g3["slot"] == "shoe" and str((fit["shoe"] as Dictionary).get("forma", "")) == "tenis":
			surfaces.append(_sneaker(og, p, lk, j))
		elif og.verts.size() > 0:
			var cloth_arrays := og.to_arrays()
			surfaces.append({"arrays": cloth_arrays, "lods": _lods(cloth_arrays), "wear": true, "card": "roupa:" + str(g3["outfit"])})
	if strands.count > 0:
		_face_rows(strands, ob)
		surfaces.append(strands.surface())
	if J.has("fitas"):
		surfaces.append(J["fitas"])
	if not fur.is_empty():
		surfaces.append(fur)
	var face := {}
	if _skin_arr != null:
		var age := float(p.get("idade", 30))
		var band := 0 if age < 36.0 else (1 if age < 56.0 else 2)
		face["skin_layer"] = float(band * 2 + (1 if str(p.get("sexo", "f")) == "m" else 0))
		# Os mesmos parâmetros de instância do corpo procedural. A íris e a
		# barba acompanham a cor e o formato que a pessoa tem no editor.
		var hair: Color = lk.beard_col
		if lk.beard == "bigode":
			hair = hair.darkened(0.25)
		var seed_v := float(lk.badge_code) / 2048.0
		face["face_a"] = Vector4(absf(J["l-eye"].x), J.mouth_c.y - J.eye_center.y, J.mouth_width, smoothstep(24.0, 68.0, age))
		face["face_g"] = Vector4(hair.r, hair.g, hair.b, seed_v)
		face.merge(_creator_params(p, age))
	if J.has("scalp") and str(fx["chapeu"]) in ["bone", "bone_tras", "bucket", "gorro", "country", "palha", "turbante"]:
		_press_hair(surfaces, J["scalp"])
	return {"surfaces": surfaces, "j": j, "face": face, "bones": g, "extra_bones": skirt_bones + _loose_hair(surfaces, J, g, Bn.TOTAL + skirt_bones.size())}


## Debaixo do chapéu o cabelo achata: nada atravessa a copa.
static func _press_hair(surfaces: Array, s: Object) -> void:
	var room: Vector3 = (s.r + Vector3.ONE * 0.012) * 0.93
	for sf: Dictionary in surfaces:
		var card := str(sf.get("card", ""))
		if not sf["wear"] or card.begins_with("roupa") or card.begins_with("pano") or card in ["pelos", "tenis"]:
			continue
		var arr: Array = sf["arrays"]
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		var kinds: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM0]
		for i in vs.size():
			var d: Vector3 = vs[i] - s.c
			if d.y < 0.004:
				continue
			if card == "":
				var m := int(uv[i].x + 0.5)
				if m != M_HAIR and m != M_CURLS:
					continue
			elif kinds[i * 4 + 3] > 0.5:
				continue                      # sobrancelha, cílio e barba ficam no rosto
			var e := d / room
			if e.length() > 1.0:
				vs[i] = s.c + d.lerp(e.normalized() * room, smoothstep(0.004, 0.030, d.y))
		arr[Mesh.ARRAY_VERTEX] = vs
		sf["arrays"] = arr


## Cabelo que cai abaixo da orelha ganha três ossos soltos (atrás, esquerda, direita), com peso que cresce
## até a ponta. O animador balança esses ossos como pêndulos (ver AvatarAnimator.hair_step).
static func _loose_hair(surfaces: Array, J: Dictionary, g: Array, first: int) -> Array:
	var eye: Vector3 = J.eye_center
	var head: Vector3 = g[Bn.CABECA]
	var from := eye.y - 0.025
	var moved := 0
	for sf: Dictionary in surfaces:
		var card := str(sf.get("card", ""))
		if not sf["wear"] or card.begins_with("roupa") or card.begins_with("pano") or card in ["pelos", "tenis"]:
			continue
		var arr: Array = sf["arrays"]
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		var bs: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var ws: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var kinds: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM0]
		for i in vs.size():
			var v := vs[i]
			if v.y > from:
				continue
			if card == "":
				var m := int(uv[i].x + 0.5)
				if m != M_HAIR and m != M_CURLS:
					continue
			elif kinds[i * 4 + 3] > 0.5:
				continue
			var k := 0.92 * smoothstep(0.0, 0.20, from - v.y)
			if k < 0.01:
				continue
			var l := smoothstep(0.015, 0.075, v.x)
			var r := smoothstep(0.015, 0.075, -v.x)
			for q in 4:
				bs[i * 4 + q] = [Bn.CABECA, first, first + 1, first + 2][q]
				ws[i * 4 + q] = [1.0 - k, k * (1.0 - l - r), k * l, k * r][q]
			moved += 1
		arr[Mesh.ARRAY_BONES] = bs
		arr[Mesh.ARRAY_WEIGHTS] = ws
		sf["arrays"] = arr
	if moved < 12:
		return []
	return [{"nome": "mecha_t", "pai": Bn.CABECA, "pos": Vector3(0.0, from, head.z - 0.055)}, {"nome": "mecha_e", "pai": Bn.CABECA, "pos": Vector3(0.068, from, head.z + 0.005)}, {"nome": "mecha_d", "pai": Bn.CABECA, "pos": Vector3(-0.068, from, head.z + 0.005)}]


## Quanto cada ponto do braço pertence ao bíceps (0..1), somado a 2 no esquerdo e 4 no direito.
static func _biceps(p: Vector3, n: Vector3, g: Array) -> float:
	for s: int in [1, -1]:
		var a: Vector3 = g[Bn.BRACO_E if s == 1 else Bn.BRACO_D]
		var b: Vector3 = g[Bn.ANTEBRACO_E if s == 1 else Bn.ANTEBRACO_D]
		if p.x * s < absf(a.x) * 0.72:
			continue
		var d := b - a
		var u := (p - a).dot(d) / d.length_squared()
		if u < 0.12 or u > 0.98 or (p - a - d * u).length() > 0.10:
			continue
		var w := exp(-pow((u - 0.56) / 0.20, 2.0)) * (0.22 + 0.78 * maxf(0.0, n.z))
		if w > 0.03:
			return (2.0 if s == 1 else 4.0) + minf(w, 0.99)
	return 0.0


## Texturas de detalhe da pele (uma camada por idade e sexo). Monta na thread principal.
static func skin_detail() -> Texture2DArray:
	if _skin_arr == null and available():
		var imgs: Array[Image] = []
		for n: String in SKIN_LAYERS:
			var img := _image(DIR + "pele_%s.png" % n)
			if img == null:
				return null
			imgs.append(img)
		var arr := Texture2DArray.new()
		if arr.create_from_images(imgs) == OK:
			_skin_arr = arr
	return _skin_arr


## Imagem de material: a da importação, se já veio comprimida; senão uma cópia com mipmaps.
static func _textura(path: String) -> Texture2D:
	if not ResourceLoader.exists(path):
		return null
	var t: Texture2D = load(path)
	if Mats.pronta(t):
		return t
	var img := _image(path)
	return ImageTexture.create_from_image(img) if img != null else null


static func _image(path: String) -> Image:
	if not ResourceLoader.exists(path):
		return null
	var t: Texture2D = load(path)
	var img: Image = t.get_image() if t != null else null
	if img == null or img.is_empty():
		return null
	if img.is_compressed() and img.has_mipmaps():
		return img
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	img.generate_mipmaps()
	return img


## Roupas modeladas desta pessoa: [{slot, outfit, parts, col, mode}]. A parte de cima e a de baixo
## podem vir de roupas diferentes (cada roupa do MakeHuman tem as duas como malhas separadas).
static func _garment_plan(p: Dictionary, fit: Dictionary, lk: Dictionary) -> Array:
	var out: Array = []
	if _clothes.is_empty() or not bool(_cfg.get("roupas_modeladas", true)):
		return out
	var si := 1 if str(p.get("sexo", "f")) == "m" else 0
	var top_id := str(p.get("blusa", "camiseta"))
	var bot_id := str(p.get("calca", "calca_jeans"))
	if TOPS.has(top_id) and not (fit["top"] as Dictionary).is_empty():
		out.append({"slot": "top", "outfit": TOPS[top_id][si], "parts": [0], "col": (lk["top_style"] as Dictionary)["col"], "mode": 0.0})
	# bermuda e short de homem são casca: a peça modelada é um shortinho feminino
	if BOTTOMS.has(bot_id) and BOTTOMS[bot_id][si] != "" and not (fit["bottom"] as Dictionary).is_empty() and not (fit["top"] as Dictionary).has("saia"):
		var outfit: String = BOTTOMS[bot_id][si]
		var mode := 0.5 if bot_id in DENIM else 0.0
		out.append({"slot": "bottom", "outfit": outfit, "parts": [1], "col": (lk["bottom_style"] as Dictionary)["col"], "mode": mode})
	var forma := str((fit["shoe"] as Dictionary).get("forma", ""))
	var shoe_col: Color = lk["shoe_col"]
	var shoe := ""
	match forma:
		"sapato":
			shoe = "shoes04" if shoe_col.get_luminance() < 0.25 else "shoes01"
		"tenis":
			shoe = "shoes05" if shoe_col.get_luminance() > 0.5 else "shoes06"
		"bota":
			shoe = "shoes03"
	if shoe != "" and _clothes.has(shoe):
		out.append({"slot": "shoe", "outfit": shoe, "parts": [2, 3], "col": shoe_col, "mode": 1.0 if shoe != "shoes05" and shoe != "shoes06" else 0.0})
	for g: Dictionary in out:
		if not _clothes.has(g["outfit"]):
			return []
	var j: Dictionary = p["_j"]
	var crotch := float(j.crotch)
	var waist := lerpf(crotch, float(j.waist), 1.9 / 2.35)
	var tucked := bool(fit.top.get("para_dentro", false))
	for g: Dictionary in out:
		if g.slot == "top":
			if not fit.bottom.is_empty() and (tucked or fit.bottom.has("saia") or not BOTTOMS.has(bot_id)):
				g.tuck = lerpf(crotch, float(j.waist), float(fit.bottom.get("cos", 1.9)) / 2.35)
			# A camisa curta compartilha a malha comprida. O corte entre ombro e
			# cotovelo acompanha a altura e a proporção dos braços de cada pessoa.
			if top_id in ["camisa_curta", "farda"]:
				g.sleeve = lerpf(float(j.shoulder), float(j.elbow), float(fit.top.manga) / 4.0)
		if g.slot == "bottom" and not tucked and not fit.top.is_empty():
			g.pull = [waist - 0.12, waist + 0.15, 0.7]
	return out


static func _modeled_piece(P: PackedVector3Array, J: Dictionary, piece: Dictionary, fit: Dictionary) -> MO:
	var out := MO.new()
	_proxy(out, P, J, _clothes[piece.outfit], piece.col, piece.parts, float(piece.mode),
		piece, Wear.fabric(fit[piece.slot]))
	return out


## Vértices da malha base escondidos pelas roupas modeladas (lista de cada roupa, só na faixa da peça).
static func _hidden_base(P: PackedVector3Array, j: Dictionary, plan: Array) -> PackedByteArray:
	var hb := PackedByteArray()
	if plan.is_empty():
		return hb
	hb.resize(P.size())
	var crotch := float(j["crotch"])
	var waist := crotch + 1.9 * (float(j["waist"]) - crotch) / 2.35
	var ank := float(j["ankle"])
	for g: Dictionary in plan:
		var del: Array = (_clothes[g["outfit"]] as Dictionary).get("apaga", [])
		for vi: int in del:
			if vi >= P.size():
				continue
			var y := P[vi].y
			var ok := true
			match str(g["slot"]):
				"top":
					if _regions[vi] == 1:
						ok = y > float(g.get("sleeve", -INF)) + 0.03
					else:
						ok = y > waist - 0.05
				"bottom":
					# "apaga" inclui a camisa do conjunto original. No repouso os
					# antebraços estão à altura do cós e precisam ficar de fora.
					ok = _regions[vi] != 1 and y < waist + 0.05 and y > ank - 0.02
				"shoe":
					ok = y < ank + (0.025 if g["outfit"] in ["shoes05", "shoes06"] else 0.12)
			if ok:
				hb[vi] = 1
	return hb


## Material de uma roupa modelada (textura cinza de dobras e relevo, cor do personagem).
static func cloth_material(outfit: String) -> ShaderMaterial:
	if not _cloth_mats.has(outfit):
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/reality_wear_modelada.gdshader")
		# Reutiliza o detalhe em mipmaps das cascas do corpo procedural.
		for weave: String in ["malha", "tecido", "jeans", "couro"]:
			if HumanBuilder._tex_cache.has(weave):
				m.set_shader_parameter("tex_" + weave, HumanBuilder._tex_cache[weave])
		var img := _textura(DIR + "roupa_%s.png" % outfit)
		if img != null:
			m.set_shader_parameter("tex", img)
		var nimg := _textura(DIR + "roupa_%s_n.png" % outfit)
		if nimg != null:
			m.set_shader_parameter("tex_n", nimg)
			m.set_shader_parameter("use_n", true)
		_cloth_mats[outfit] = m
	return _cloth_mats[outfit]


## Quais cartões esta pessoa usa e com que cor: cabelo pelo penteado, sobrancelha e cílios.
## Pontos de um cartão do MakeHuman já deformados por este corpo: [posições, ossos]. Cada um é a soma de três
## vértices da malha base com pesos, mais um deslocamento na escala da cabeça (o formato .mhclo).
static func _card_points(P: PackedVector3Array, cd: Dictionary) -> Array:
	var refs: Array = cd["refs"]
	var s := _card_scale(P, cd)
	var pos := PackedVector3Array()
	var bw: Array = []
	for k in range(0, refs.size(), 9):
		pos.append(P[int(refs[k])] * float(refs[k + 3]) + P[int(refs[k + 1])] * float(refs[k + 4]) + P[int(refs[k + 2])] * float(refs[k + 5])
			+ Vector3(float(refs[k + 6]), float(refs[k + 7]), float(refs[k + 8])) * s)
		bw.append(_card_bones(refs, k))
	return [pos, bw]


static func _card_scale(P: PackedVector3Array, cd: Dictionary) -> Vector3:
	var sc: Dictionary = cd["escala"]
	var s := Vector3.ONE
	for ax: String in ["x", "y", "z"]:
		if sc.has(ax):
			var e: Array = sc[ax]
			var q := ["x", "y", "z"].find(ax)
			s[q] = absf((P[int(e[0])] - P[int(e[1])])[q]) / maxf(float(e[2]), 1e-5)
	return s


static func _card_bones(refs: Array, k: int) -> Array:
	var acc := {}
	for m in 3:
		var vi := int(refs[k + m])
		var ww := float(refs[k + 3 + m])
		if absf(ww) < 1e-6:
			continue
		for q in 4:
			var bwt := _weights[vi * 4 + q] * ww
			if bwt > 0.0:
				var hb := Fine.head_bone(_bones[vi * 4 + q])
				acc[hb] = float(acc.get(hb, 0.0)) + bwt
	var lst: Array = []
	for bb: int in acc:
		lst.append([bb, acc[bb]])
	lst.sort_custom(func(x, y): return x[1] > y[1])
	return lst.slice(0, 4) if not lst.is_empty() else [[Bn.CABECA, 1.0]]


## Cílios e sobrancelhas fio a fio.
static func _face_hair(o: Groom.Strips, P: PackedVector3Array, p: Dictionary, J: Dictionary, lk: Dictionary) -> void:
	if not _cards.has("cilios"):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = int(lk.badge_code) + 31
	var fem := str(p.get("sexo", "")) == "f"
	var hair: Color = lk["hair"]
	var lash: Array = _card_points(P, _cards["cilios"])
	var dark := Color(0.075, 0.055, 0.045).lerp(hair.darkened(0.55), 0.35)
	Groom.lashes(o, rng, lash[0], lash[1], dark, 1.0 if fem else 0.78)
	var kind := str(p.get("sobrancelha", ""))
	if kind == "raspada":
		return
	var thin := kind == "fina" if kind != "" else fem
	var card := "sobrancelha_fina" if thin else "sobrancelha"
	if not _cards.has(card):
		return
	var pts: Array = _card_points(P, _cards[card])
	var tone := hair.darkened(0.28) if str(p.get("sobrancelha_cor", "")) == "" else HumanBuilder._c(p["sobrancelha_cor"])
	Groom.brows(o, rng, card, pts[0], pts[1], tone, clampf(float(J.brow_width), -1.0, 1.0) * 0.6)


## Barba e cabelo de máquina, fio a fio sobre a cabeça fina. O material (avatar_skin.gd) lê as medidas em j["pelos"].
static func _fur(skin: MO, arr: Array, j: Dictionary, J: Dictionary, lk: Dictionary) -> Dictionary:
	var persona: Dictionary = J["persona"]
	var kind := str(lk.get("beard", "nenhuma"))
	var beard := float(BEARD.get(kind, 0.0)) * (1.0 + 0.75 * clampf(float(lk.get("beard_len", 0.0)), -0.7, 1.4))
	var short_: float = J.get("maquina", 0.0)
	if beard <= 0.0 and short_ <= 0.0:
		return {}
	var mask := PackedColorArray()
	mask.resize(skin.verts.size())
	var sc: PackedFloat32Array = J.get("couro", PackedFloat32Array())
	var nb: int = (_parts["pele"]["v"] as PackedInt32Array).size()
	for r in mini(nb + Fine.n, mask.size()):
		var k := 0.0
		if short_ > 0.0 and not sc.is_empty():
			if r < nb:
				k = sc[r]
			else:
				for q in 4:
					k += sc[Fine.par[(r - nb) * 4 + q]] * Fine.pwt[(r - nb) * 4 + q]
		mask[r] = Color(0, 0, k, maxf(skin.lay_top[r * 4], 0.0))
	var hair: Color = lk["hair"]
	j["pelos"] = {"comp_barba": beard, "comp_couro": short_, "altura": float(j["H"]), "hair_col": hair, "beard_col": lk.beard_col, "dens": lerpf(0.72, 1.0, float(lk.get("beard_dens", 0.8))),
		"lados": {"lenhador": 0.45, "ancora": 0.55}.get(kind, 0.72), "chevron": 1.0 if kind == "bigode" else 0.0,
		"crespo": 1.0 if str(lk["textura"]) == "crespo" else (0.4 if str(lk["textura"]) == "cacheado" else 0.0),
		"groom": Vector3(float(persona["retrato"]["fase"]), float(persona["retrato"]["bigode"]), 0.0)}
	return Pelos.build(arr, mask, beard > 0.0, short_ > 0.0)


static func _proxy(o: MO, P: PackedVector3Array, J: Dictionary, cd: Dictionary, col: Color, parts: Array, mode: float,
		piece: Dictionary = {}, fabric := 0) -> void:
	var pull: Array = piece.get("pull", [])
	var tuck := float(piece.get("tuck", -INF))
	var sleeve := float(piece.get("sleeve", -INF))
	var refs: Array = cd["refs"]
	var part_of: Array = cd.get("parte", [])
	var s := _card_scale(P, cd)
	var nv := refs.size() / 9
	var pos := PackedVector3Array()
	pos.resize(nv)
	var bw: Array = []
	bw.resize(nv)
	for i in nv:
		# Um arquivo do MakeHuman pode reunir blusa, calça e calçados.
		# Não interpola os ossos das peças que ficarão de fora deste lote.
		if not parts.is_empty() and not int(part_of[i]) in parts:
			continue
		var k := i * 9
		var a := int(refs[k])
		var b := int(refs[k + 1])
		var c := int(refs[k + 2])
		var w0 := float(refs[k + 3])
		var w1 := float(refs[k + 4])
		var w2 := float(refs[k + 5])
		var off := Vector3(float(refs[k + 6]), float(refs[k + 7]), float(refs[k + 8]))
		var skin_p := P[a] * w0 + P[b] * w1 + P[c] * w2
		pos[i] = skin_p + off * s
		if skin_p.y < tuck + 0.115 and _region_of(a) != 1:
			# Mantém todas as faces da bainha. A compressão gradual põe o
			# tecido dentro do cós sem cortar punhos nem abrir o tronco.
			var compression := 1.0 - smoothstep(tuck - 0.016, tuck + 0.115, skin_p.y)
			var v := pos[i]
			v.x *= 1.0 - 0.20 * compression
			v.z *= 1.0 - 0.20 * compression
			pos[i] = v
		if not pull.is_empty() and skin_p.y > float(pull[0]) and skin_p.y < float(pull[1]):
			# por baixo de outra peça: encosta no corpo para não atravessar a de cima
			pos[i] = skin_p + off * s * (1.0 - float(pull[2]))
		bw[i] = _card_bones(refs, k)
	var pv: Array = cd["pv"]
	var uvf: Array = cd["uv"]
	var tri: Array = cd["tri"]
	var fn := PackedVector3Array()
	fn.resize(pv.size())
	for t in range(0, tri.size(), 3):
		var a := int(pv[int(tri[t])])
		var b := int(pv[int(tri[t + 1])])
		var c := int(pv[int(tri[t + 2])])
		if bw[a] == null or bw[b] == null or bw[c] == null:
			continue
		var n := (pos[b] - pos[a]).cross(pos[c] - pos[a])
		for q in 3:
			fn[int(tri[t + q])] += n
	var c2 := Color(col.r, col.g, col.b, mode)
	var keep_r := PackedInt32Array()
	keep_r.resize(pv.size())
	keep_r.fill(-1)
	for r in pv.size():
		var vi := int(pv[r])
		if bw[vi] == null:
			continue
		var p := pos[vi]
		var n := fn[r].normalized()
		var vertex := o.add(p, n, c2, fabric, Vector2(float(uvf[r * 2]), float(uvf[r * 2 + 1])), bw[vi])
		keep_r[r] = vertex
		if is_finite(sleeve) and _region_of(int(refs[vi * 9])) == 1:
			# Zero é o padrão para as peças sem corte (distância 1 m).
			o.uvs[vertex].y = p.y - sleeve - 1.0
	for t in range(0, tri.size(), 3):
		var a0 := keep_r[int(tri[t])]
		var b0 := keep_r[int(tri[t + 1])]
		var c0 := keep_r[int(tri[t + 2])]
		if a0 < 0 or b0 < 0 or c0 < 0:
			continue
		var tt := PackedInt32Array([a0, c0, b0])
		o.add_tris(tt, tt, tt)


## Níveis de detalhe: o simplificador do Godot reduz a malha para longe da câmera (mesmo formato do
## corpo antigo: {erro de tela: índices}).
static func _lods(arrays: Array) -> Dictionary:
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, null, "", MO.FORMAT)
	im.generate_lods(60.0, 25.0, [])
	var out := {}
	for l in im.get_surface_lod_count(0):
		var idx := im.get_surface_lod_indices(0, l)
		if idx.size() >= 3 and idx.size() < (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size():
			out[im.get_surface_lod_size(0, l)] = idx
	return out


## Posições de descanso dos 60 ossos a partir das juntas do MakeHuman.
static func _skeleton(J: Dictionary, P: PackedVector3Array) -> Array:
	var g: Array = []
	g.resize(Bn.TOTAL)
	g[Bn.RAIZ] = J["pelvis"]
	g[Bn.COLUNA] = J["spine-3"]
	g[Bn.PEITO] = J["spine-1"]
	g[Bn.PESCOCO] = J["neck"]
	g[Bn.CABECA] = J["head"]
	for s: int in [1, -1]:
		var sd := "l" if s == 1 else "r"
		g[Bn.OMBRO_E if s == 1 else Bn.OMBRO_D] = J[sd + "-clavicle"]
		g[Bn.BRACO_E if s == 1 else Bn.BRACO_D] = J[sd + "-shoulder"]
		g[Bn.ANTEBRACO_E if s == 1 else Bn.ANTEBRACO_D] = J[sd + "-elbow"]
		g[Bn.MAO_E if s == 1 else Bn.MAO_D] = J[sd + "-hand"]
		g[Bn.COXA_E if s == 1 else Bn.COXA_D] = J[sd + "-upper-leg"]
		g[Bn.CANELA_E if s == 1 else Bn.CANELA_D] = J[sd + "-knee"]
		g[Bn.PE_E if s == 1 else Bn.PE_D] = J[sd + "-ankle"]
		g[Bn.DEDOS_PE_E if s == 1 else Bn.DEDOS_PE_D] = ((J[sd + "-toe-2-1"] as Vector3) + (J[sd + "-toe-4-1"] as Vector3)) * 0.5
		g[Bn.OLHO_E if s == 1 else Bn.OLHO_D] = J[sd + "-eye"]
		g[Bn.PALPEBRA_E if s == 1 else Bn.PALPEBRA_D] = J[sd + "-eye"]
		var L := ".L" if s == 1 else ".R"
		var brow_v: int = _vref.get("oculi01" + L + ".head", -1)
		g[Bn.SOBRANCELHA_E if s == 1 else Bn.SOBRANCELHA_D] = P[brow_v] if brow_v >= 0 else (J[sd + "-eye"] as Vector3) + Vector3(0, 0.025, 0.01)
		var mouth_v: int = _vref.get("risorius03" + L + ".tail", -1)
		g[Bn.BOCA_E if s == 1 else Bn.BOCA_D] = P[mouth_v] if mouth_v >= 0 else (J["mouth"] as Vector3) + Vector3(s * 0.025, 0, 0)
		for f in 5:
			for sg in 3:
				var key := "%s-finger-%d-%d" % [sd, f + 1, sg + 1]
				g[Bn.finger(s, f, sg)] = J.get(key, g[Bn.MAO_E if s == 1 else Bn.MAO_D])
	# mandíbula: gira perto da orelha, não na boca
	var eye_y := ((J["l-eye"] as Vector3).y + (J["r-eye"] as Vector3).y) * 0.5
	# mesmo eixo em que a expressão abre a boca: os dentes de baixo giram com a pele
	var ax: Vector2 = Fine.mouth["eixo"]
	var mk: float = (J["olho"] as Vector4).y
	g[Bn.MANDIBULA] = Vector3(0.0, (J["lip"] as Vector3).y + ax.x * mk, (J["lip"] as Vector3).z + ax.y * mk)
	return g


## Medidas que o animador e o resto do jogo leem (quadril, joelho, tornozelo, peito, queixo...).
static func _fill_j(j: Dictionary, J: Dictionary, g: Array, P: PackedVector3Array) -> void:
	var H := float(j["H"])
	j["hip"] = ((J["l-upper-leg"] as Vector3).y + (J["r-upper-leg"] as Vector3).y) * 0.5
	j["knee"] = ((J["l-knee"] as Vector3).y + (J["r-knee"] as Vector3).y) * 0.5
	j["ankle"] = ((J["l-ankle"] as Vector3).y + (J["r-ankle"] as Vector3).y) * 0.5
	j["chest"] = (J["spine-1"] as Vector3).y
	j["waist"] = (J["spine-3"] as Vector3).y
	j["neck"] = (J["neck"] as Vector3).y
	j["shoulder"] = (J["l-shoulder"] as Vector3).y
	j["elbow"] = (J["l-elbow"] as Vector3).y
	j["wrist"] = (J["l-hand"] as Vector3).y
	j["crotch"] = j["hip"] - 0.045 * H
	var chin := (J["mouth_c"] as Vector3).y - 0.042 * H / 1.7
	j["chin"] = chin
	j["mouth_anchor"] = (J["mouth_c"] as Vector3) - (J["head"] as Vector3)
	j["head_h"] = H - chin
	j["sh_x"] = absf((J["l-shoulder"] as Vector3).x)
	j["hip_x"] = absf((J["l-upper-leg"] as Vector3).x)
	j["mh"] = true
	j["olho"] = J["olho"]
	# mão: eixo de dobra dos dedos e do polegar (HumanAnimator.setup)
	var hands := {}
	for s: int in [1, -1]:
		var sd := "l" if s == 1 else "r"
		var w: Vector3 = J[sd + "-hand"]
		var i1: Vector3 = J[sd + "-finger-2-1"]
		var i5: Vector3 = J[sd + "-finger-5-1"]
		var t1: Vector3 = J[sd + "-finger-1-1"]
		var t2: Vector3 = J[sd + "-finger-1-2"]
		var along := ((i1 + i5) * 0.5 - w).normalized()
		var across := (i5 - i1).normalized()
		var palm := along.cross(across).normalized() * float(s)
		hands[s] = {"A": across * float(s), "N": palm, "dt": (t2 - t1).normalized()}
	j["mh_hand"] = hands


static func _normals(P: PackedVector3Array, parts: Array) -> PackedVector3Array:
	var N := PackedVector3Array()
	N.resize(P.size())
	for pn: String in parts:
		var pd: Dictionary = _parts[pn]
		var v: PackedInt32Array = pd["v"]
		var tri: PackedInt32Array = pd["tri"]
		for t in range(0, tri.size(), 3):
			var a := v[tri[t]]
			var b := v[tri[t + 1]]
			var c := v[tri[t + 2]]
			var fn := (P[b] - P[a]).cross(P[c] - P[a])
			N[a] += fn
			N[b] += fn
			N[c] += fn
	for i in N.size():
		if N[i].length_squared() > 1e-14:
			N[i] = N[i].normalized()
	return N


# ------------------------------------------------------------------ cobertura das peças

## Distância (m) até a borda de cada peça para todo vértice do MakeHuman: positiva = coberto.
## {top, bottom, shoe} (PackedFloat32Array, vazio quando a pessoa não usa a peça).
static func _coverage(P: PackedVector3Array, J: Dictionary, j: Dictionary, fit: Dictionary, lk: Dictionary) -> Dictionary:
	var n := P.size()
	var H := float(j["H"])
	var top: Dictionary = fit["top"]
	var bottom: Dictionary = fit["bottom"]
	var shoe: Dictionary = fit["shoe"]
	var crotch := float(j["crotch"])
	var waist := float(j["waist"])
	var unit := (waist - crotch) / 2.35
	var neck_y := (J["neck"] as Vector3).y
	var neck_z := (J["neck"] as Vector3).z
	var out := {"top": PackedFloat32Array(), "bottom": PackedFloat32Array(), "shoe": PackedFloat32Array()}
	if top.is_empty() and bottom.is_empty() and str(shoe.get("forma", "")) in ["", "descalco"]:
		return out
	var arm := {}
	var leg := {}
	for s: int in [1, -1]:
		var sd := "l" if s == 1 else "r"
		arm[s] = [J[sd + "-shoulder"], J[sd + "-elbow"], J[sd + "-hand"]]
		leg[s] = [J[sd + "-upper-leg"], J[sd + "-knee"], J[sd + "-ankle"]]
	var region := _regions      # 0 tronco, 1 braço, 2 perna, 3 cabeça/pescoço, 4 pé
	var along := PackedFloat32Array()    # metros do ombro (braço) ou do quadril (perna)
	along.resize(n)
	for i in n:
		var r := region[i]
		if r == 1 or r == 2 or r == 4:
			var s := 1 if P[i].x > 0.0 else -1
			var ch: Array = arm[s] if r == 1 else leg[s]
			along[i] = _along(P[i], ch[0], ch[1], ch[2])
	if not top.is_empty():
		var d := PackedFloat32Array()
		d.resize(n)
		var hem := crotch + float(top.get("barra", 1.25)) * unit
		if bool(top.get("para_dentro", false)) and not bottom.is_empty() and not top.has("saia"):
			# por dentro do cós só entra um dedo de pano: o resto ninguém vê e furava a calça ao mexer o quadril
			hem = maxf(hem, crotch + float(bottom.get("cos", 1.85)) * unit - 0.008 * H)
		var sleeve := float(top.get("manga", 2.6))
		var arm_len := ((arm[1][1] as Vector3) - (arm[1][0] as Vector3)).length() + ((arm[1][2] as Vector3) - (arm[1][1] as Vector3)).length()
		var gola := str(top.get("gola", "redonda"))
		var strappy := gola in ["alca", "regata"]
		if strappy:
			out["corte"] = {"gola": gola, "neck_y": neck_y, "neck_z": neck_z, "sh_y": (arm[1][0] as Vector3).y,
				"hem": -INF if top.has("saia") else hem, "H": H}
		var hip_too: bool = not top.has("saia") and not bool(top.get("para_dentro", false))
		for i in n:
			var p := P[i]
			var r := region[i]
			var v := -1.0
			if strappy:
				if r == 2:
					v = minf(_strap(p, out["corte"]), p.y - crotch - 0.012 * H) if hip_too else -1.0
				elif r in [0, 1, 3] and not (r == 1 and p.y < (arm[1][0] as Vector3).y - 0.045 * H):
					v = _strap(p, out["corte"])
					if r == 1:
						v = minf(v, (0.067 if gola == "alca" else 0.083) * H - absf(p.x))
				d[i] = v
				continue
			if r == 0 or r == 3:
				var below_neck := _neckline(p, neck_y, neck_z, gola, H)
				var above_hem := p.y - hem
				if top.has("saia"):
					above_hem = 1.0
				v = minf(below_neck, above_hem)
				if gola in ["alca", "regata"]:
					# cava: o ombro fica de fora (alça é mais estreita)
					var sx := absf(p.x) - (0.075 if gola == "alca" else 0.11) * H / 1.7
					v = minf(v, maxf(-sx, (neck_y - 0.11 * H) - p.y))
				if gola == "um_ombro" and p.x < 0.0:
					v = minf(v, (neck_y - 0.075 * H) - p.y)
			elif r == 2 and hip_too:
				# a lateral do quadril já conta como perna: sem isto a barra subia ali, em degrau
				v = p.y - maxf(hem, crotch + 0.012 * H)
			elif r == 1:
				if gola in ["tomara", "frente_unica"] or (gola == "um_ombro" and p.x < 0.0):
					v = -0.02
				elif gola == "ombro":
					v = minf(minf(sleeve / 7.8 * arm_len - along[i], 0.4), along[i] - 0.045)
				elif sleeve < 0.0:
					v = -0.02 - along[i]
				else:
					v = minf(sleeve / 7.8 * arm_len - along[i], 0.4)
			d[i] = v
		out["top"] = d
	# saia e vestido levam um forro justo por baixo (até o meio da coxa): onde a saia abre ao andar
	# aparece o forro da mesma cor, nunca a pele do quadril
	var lining := bottom.has("saia") or top.has("saia")
	if (not bottom.is_empty() and not bottom.has("saia")) or lining:
		var d := PackedFloat32Array()
		d.resize(n)
		var wy := crotch + float(bottom.get("cos", 1.85)) * unit
		if top.has("saia"):
			wy = crotch + 2.6 * unit
		var leg_len := ((leg[1][1] as Vector3) - (leg[1][0] as Vector3)).length() + ((leg[1][2] as Vector3) - (leg[1][1] as Vector3)).length()
		var hem_t := float(bottom.get("perna", 8.0)) / 8.0 * leg_len
		if lining:
			# o forro termina bem antes da barra da saia
			var skirt: Dictionary = top["saia"] if top.has("saia") else bottom["saia"]
			hem_t = clampf(float(skirt.get("ate", 3.0)) - 1.15, 0.35, 2.2) / 8.0 * leg_len
		for i in n:
			var p := P[i]
			var r := region[i]
			var v := -1.0
			if r == 0:
				v = wy - p.y
			elif r == 2 or r == 4:
				v = minf(wy - p.y, hem_t - along[i] + 0.04 * (1.0 if r == 2 else -1.0))
			d[i] = v
		out["bottom"] = d
	if str(shoe.get("forma", "")) not in ["", "descalco"]:
		var d := PackedFloat32Array()
		d.resize(n)
		var ank := float(j["ankle"])
		var cano := float(shoe.get("cano", 0.0))
		var shape := str(shoe.forma)
		var origin := (J["l-ankle"] as Vector3).z
		var span := maxf(0.08, (J["l-toe-2-1"] as Vector3).z - origin)
		d.fill(-1.0)
		for i in n:
			var p := P[i]
			if region[i] != 4 and (region[i] != 2 or p.y >= ank + 0.25):
				continue
			# O eixo segue a medida do próprio pé. O cabedal volta a subir
			# antes dos dedos, deixando o peito do pé à mostra.
			var u := (p.z - origin) / span
			var v := ank + 0.01 + cano - p.y
			if shape in ["salto", "sapatilha"]:
				var rim := 0.79 - 0.48 * smoothstep(-0.14, 0.44, u)
				rim += 0.65 * smoothstep(0.55 if shape == "salto" else 0.63, 0.92, u)
				v = ank * rim - p.y
			elif shape in ["chinelo", "sandalia"]:
				# A tira é mais estreita que a grade da malha. Conserve a
				# pele visível e recorte o couro no shader do personagem.
				v = minf(0.01, ank * 1.18 - p.y)
			d[i] = v
		out["shoe"] = d
	return out


static func _region_of(i: int) -> int:
	return _regions[i]


static func _bone_region(i: int) -> int:
	var best := -1
	var bw := 0.0
	var acc := {}
	for k in 4:
		var b := _bones[i * 4 + k]
		var w := _weights[i * 4 + k]
		var r := 0
		if b == Bn.BRACO_E or b == Bn.BRACO_D or b == Bn.ANTEBRACO_E or b == Bn.ANTEBRACO_D or b == Bn.MAO_E or b == Bn.MAO_D or b >= Bn.DEDOS_E:
			r = 1
		elif b == Bn.COXA_E or b == Bn.COXA_D or b == Bn.CANELA_E or b == Bn.CANELA_D:
			r = 2
		elif b == Bn.PE_E or b == Bn.PE_D or b == Bn.DEDOS_PE_E or b == Bn.DEDOS_PE_D:
			r = 4
		elif b == Bn.PESCOCO or b == Bn.CABECA or (b >= Bn.MANDIBULA and b <= Bn.BOCA_D):
			r = 3
		acc[r] = float(acc.get(r, 0.0)) + w
	for r: int in acc:
		if float(acc[r]) > bw:
			bw = acc[r]
			best = r
	return best


static func _along(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> float:
	var ab := b - a
	var t1 := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
	var d1 := p.distance_to(a + ab * t1)
	var bc := c - b
	var t2 := clampf((p - b).dot(bc) / maxf(bc.length_squared(), 1e-6), -0.2, 1.6)
	var d2 := p.distance_to(b + bc * clampf(t2, 0.0, 1.0))
	if d1 <= d2 and t1 < 1.0:
		return t1 * ab.length()
	return ab.length() + t2 * bc.length()


## Recorte de regata e de alça só pela posição (distância para dentro da peça, em metros): decote
## redondo na frente, mais alto atrás, e cava que desce do ombro até embaixo do braço.
static func _strap(p: Vector3, c: Dictionary) -> float:
	var H: float = c["H"]
	var thin: bool = c["gola"] == "alca"
	var x := absf(p.x)
	var front := smoothstep(float(c["neck_z"]) - 0.02, float(c["neck_z"]) + 0.05, p.z)
	var inner := (0.052 if thin else 0.043) * H
	var outer := (0.067 if thin else 0.083) * H
	var top_y: float = c["neck_y"]
	var pit := float(c["sh_y"]) - 0.052 * H
	# cava: aberta embaixo do braço, fecha até a alça
	var cava := lerpf(0.30 * H, outer, smoothstep(pit - 0.004 * H, pit + (0.030 if thin else 0.052) * H, p.y)) - x
	# decote em U
	var scoop := top_y - lerpf(0.050 if thin else 0.030, 0.088 if thin else 0.066, front) * H
	var bowl := scoop + 0.026 * H * pow(clampf(x / inner, 0.0, 1.0), 3.0)
	# o decote encontra a alça em curva, não em quina
	var na := bowl - p.y
	var nb := x - inner
	var round_k := 0.022 * H
	var nh := maxf(round_k - absf(na - nb), 0.0) / round_k
	var neck := maxf(na, nb) + nh * nh * round_k * 0.25
	return minf(minf(cava, neck), p.y - float(c["hem"]))


static func _neckline(p: Vector3, neck_y: float, neck_z: float, gola: String, H: float) -> float:
	var front := smoothstep(neck_z - 0.02, neck_z + 0.06, p.z)
	# A curva se fecha antes dos ombros, mesmo quando a manga e o tronco
	# têm pesos diferentes na base do braço.
	var shoulder := smoothstep(0.036 * H, 0.073 * H, absf(p.x))
	var base := neck_y - 0.012 * H + shoulder * 0.053 * H
	match gola:
		"v":
			base -= front * (0.07 * H / 1.7) * (1.0 - smoothstep(0.0, 0.06, absf(p.x)))
			base -= front * 0.02
		"canoa":
			base -= 0.012 + 0.025 * smoothstep(0.05, 0.12, absf(p.x))
		"camisa", "polo":
			base += 0.03 * (1.0 - front * 0.6)
			base -= front * 0.035 * (1.0 - smoothstep(0.0, 0.025, absf(p.x)))
		"regata", "alca":
			base -= front * 0.06 + 0.01
		"alta":
			base = neck_y + 0.036 * H + 0.006 * (1.0 - front)
		"decote":
			base -= front * (0.150 * H / 1.7) * (1.0 - smoothstep(0.0, 0.072, absf(p.x)))
			base -= front * 0.012
		"tomara":
			base = neck_y - 0.112 * H + 0.008 * front
		"ombro":
			base = neck_y - 0.062 * H + 0.004 * cos(p.x * 9.0)
		"um_ombro":
			base = neck_y - 0.052 * H + clampf(p.x, -0.16, 0.16) * 0.52
		"frente_unica":
			# sobe até o pescoço na frente e deixa as costas de fora
			var neckhole := neck_y - 0.004 * H - smoothstep(0.036 * H, 0.095 * H, absf(p.x)) * 0.115 * H
			base = lerpf(neck_y - 0.200 * H, neckhole, front)
		_:
			base -= front * 0.025
	return base - p.y


# ------------------------------------------------------------------ partes

static func _skin(o: MO, P: PackedVector3Array, N: PackedVector3Array, j: Dictionary, lk: Dictionary, cover: Dictionary, J: Dictionary) -> Dictionary:
	var mouth: Vector3 = J.mouth_c
	var eye: Vector3 = J.eye_center
	var pd: Dictionary = _parts["pele"]
	var v: PackedInt32Array = pd["v"]
	var uv: PackedVector2Array = pd["uv"]
	var tri: PackedInt32Array = pd["tri"]
	var skin: Color = lk["skin"]
	var lips: Color = lk["lips"]
	var nails := skin.lightened(0.25).lerp(Color(0.92, 0.78, 0.74), 0.4)
	var hair: Color = lk["hair"]
	var brow_col := hair.darkened(0.15).lerp(skin, 0.15)
	var mlip: PackedFloat32Array = _masks.get("labios", PackedFloat32Array())
	var mnail: PackedFloat32Array = _masks.get("unhas", PackedFloat32Array())
	var mlid: PackedFloat32Array = _masks.get("palpebras", PackedFloat32Array())
	var base := o.verts.size()
	var hidden := PackedByteArray()
	hidden.resize(v.size())
	var top: PackedFloat32Array = cover["top"]
	var bot: PackedFloat32Array = cover["bottom"]
	var shoe: PackedFloat32Array = cover["shoe"]
	const HIDE := 0.02
	var hb: PackedByteArray = cover.get("hide_base", PackedByteArray())
	var brows := _brow_lines(P)
	var face_mask: PackedFloat32Array = _masks.get("rosto", PackedFloat32Array())
	var beard := str(lk.get("beard", "nenhuma"))
	var tint: Color = lk.beard_col
	var beard_scale := 0.024 / float(J.mouth_width)
	var has_beard := beard not in ["nenhuma", ""]
	var has_brows := _cards.has("sobrancelha")
	var brow_scale := clampf(1.0 + float(J.brow_width) * 0.44, 0.65, 1.45)
	var gj: Array = J.get("ossos", [])
	var back := {}
	for r: int in Fine.mouth["fundo"]:
		back[r] = true
	for r in v.size():
		var i := v[r]
		var c := skin
		if mlip.size() > r:
			c = c.lerp(lips, smoothstep(0.15, 0.7, mlip[r]))
		if mnail.size() > r:
			c = c.lerp(nails, smoothstep(0.2, 0.7, mnail[r]))
		if mlid.size() > r:
			c = c.darkened(0.06 * smoothstep(0.2, 0.8, mlid[r]))
		var delta := P[i] - eye
		var face_k := face_mask[r] if r < face_mask.size() else 0.0
		var brow := 0.0
		if face_k > 0.0 and delta.y > -0.002 and delta.y < 0.045:
			brow = _brow_weight(P[i], brows, brow_scale)
			c = c.lerp(brow_col, brow * (0.09 if has_brows else 0.78))
		var beard_k := 0.0
		var lip := mlip[r] if r < mlip.size() else 0.0
		if has_beard and absf(P[i].y - mouth.y) < 0.09:
			var relative := P[i] - mouth
			relative.x *= beard_scale
			beard_k = _beard_weight(relative, beard) * (1.0 - smoothstep(0.0, 0.35, lip))
			# Densidade da barba, sem tingir a pele nas pontas. A camada de
			# pelos no material usa a coordenada do rosto em repouso.
			c = c.lerp(tint, beard_k * 0.38)
		if absf(P[i].y - mouth.y) < 0.022 and absf(P[i].x) < float(J.mouth_width):
			# céu da boca, gengiva e bochecha por dentro: vermelho escuro, senão a boca aberta mostra pele
			var inside := smoothstep(0.009, 0.016, mouth.z - P[i].z) * (1.0 - smoothstep(0.045, 0.060, mouth.z - P[i].z)) * (1.0 - smoothstep(0.80, 1.0, absf(P[i].x) / float(J.mouth_width))) * (1.0 - smoothstep(0.014, 0.022, absf(P[i].y - mouth.y)))
			c = c.lerp(Color(0.30, 0.10, 0.10), inside)
		if back.has(r):
			c = Color(0.27, 0.085, 0.085) if P[i].y < (J["lip"] as Vector3).y + 0.012 else skin.darkened(0.45)      # fundo da boca e da narina
		var bwv := []
		for k in 4:
			var w := _weights[i * 4 + k]
			if w > 0.0:
				bwv.append([_bones[i * 4 + k], w])
		var pos := P[i]
		var n := N[i]
		var sv := o.add(pos, n, c, M_SKIN, uv[r] * 1.9, bwv)
		var lid := mlid[r] if r < mlid.size() else 0.0
		if face_k <= 0.0 and beard_k <= 0.0 and lid <= 0.0 and not gj.is_empty():
			lid = _biceps(P[i], N[i], gj)
			if top.size() > i:           # a manga não incha: perto dela o músculo também não, senão fura o pano
				var side := floorf(lid)
				lid = side + (lid - side) * (1.0 - smoothstep(-0.06, -0.006, top[i]))
		o.set_custom(sv, Color(beard_k, lip, face_k, lid), Color(delta.x, delta.y, delta.z, brow))
		if _skin_arr != null:
			o.uvs[sv] = Vector2(M_SKIN, 4096.0)
		var cov := -1.0
		if top.size() > i:
			cov = maxf(cov, top[i])
		if bot.size() > i:
			cov = maxf(cov, bot[i])
		if shoe.size() > i:
			cov = maxf(cov, shoe[i])
		hidden[r] = 1 if cov > HIDE or (hb.size() > i and hb[i] == 1) else 0
	Fine.refine(o, P, eye)
	# perto da câmera: corpo da malha base e cabeça fina (a de longe sai dos triângulos de sempre)
	var close := PackedInt32Array()
	var all := Fine.idx
	for t in range(0, all.size(), 3):
		var a0 := all[t]
		if a0 < hidden.size() and hidden[a0] and hidden[all[t + 1]] and hidden[all[t + 2]]:
			continue
		close.append(a0)
		close.append(all[t + 1])
		close.append(all[t + 2])
	for t in range(0, tri.size(), 3):
		if hidden[tri[t]] and hidden[tri[t + 1]] and hidden[tri[t + 2]]:
			continue
		# MakeHuman é anti-horário; o Godot desenha a frente horária
		var tt := PackedInt32Array([base + tri[t], base + tri[t + 2], base + tri[t + 1]])
		o.add_tris(tt, tt, tt)
	return {"close": close}


static func _brow_lines(P: PackedVector3Array) -> Array:
	var out := []
	for L: String in [".L", ".R"]:
		var a: int = _vref.get("oculi02" + L + ".head", -1)
		var b: int = _vref.get("oculi01" + L + ".head", -1)
		var c: int = _vref.get("oculi01" + L + ".tail", -1)
		var pts := []
		for idx: int in [a, b, c]:
			if idx >= 0:
				pts.append(P[idx])
		if pts.size() >= 2:
			out.append(pts)
	return out


## Sobrancelha pintada na pele: faixa de ~8 mm ao longo da linha do osso da sobrancelha.
static func _brow_weight(p: Vector3, lines: Array, thickness: float) -> float:
	var best := 0.0
	for pts: Array in lines:
		for k in pts.size() - 1:
			var a: Vector3 = pts[k]
			var b: Vector3 = pts[k + 1]
			var ab := b - a
			var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-8), -0.15, 1.1)
			var q := a + ab * t
			var d := p - q
			if d.z < -0.012 or absf(d.x) > 0.03:
				continue
			var dy := (d.y + 0.001) / thickness
			var w := (1.0 - smoothstep(0.003, 0.0055, absf(dy))) * (1.0 - smoothstep(0.85, 1.1, t))
			best = maxf(best, w)
	return best


## Máscara relativa ao centro real da boca. Deixa lábios, base do nariz e pescoço livres.
static func _beard_weight(p: Vector3, kind: String) -> float:
	var x := absf(p.x)
	var front := smoothstep(-0.062, -0.035, p.z) * (1.0 - smoothstep(0.056, 0.072, x))
	var upper := smoothstep(0.002, 0.008, p.y + x * 0.18) * (1.0 - smoothstep(0.015, 0.022, p.y + x * 0.29))
	var moustache := upper * (1.0 - smoothstep(0.022, 0.031, x)) * (0.68 + 0.32 * smoothstep(0.0, 0.005, x))
	if kind == "bigode":
		return front * moustache
	if kind == "mosca":
		return front * (1.0 - smoothstep(0.004, 0.010, x)) * (1.0 - smoothstep(-0.014, -0.009, p.y)) * smoothstep(-0.034, -0.026, p.y)
	if kind == "ferradura":
		var legs := (1.0 - smoothstep(0.004, 0.0075, absf(x - 0.0285))) * (1.0 - smoothstep(0.0, 0.010, p.y)) * smoothstep(-0.046, -0.034, p.y)
		return front * maxf(moustache, legs)
	if kind == "costeletas":
		var sideburn := smoothstep(0.042, 0.057, x) * smoothstep(-0.09, -0.064, p.z)
		var taper := smoothstep(-0.015, 0.024, p.y) * (1.0 - smoothstep(0.054, 0.067, p.y))
		return sideburn * taper * (1.0 - smoothstep(-0.041, -0.016, p.z))
	var chin := (1.0 - smoothstep(-0.025, -0.009, p.y + x * 0.12)) * (1.0 - smoothstep(0.018, 0.034, x))
	var center := (1.0 - smoothstep(0.002, 0.008, x)) * (1.0 - smoothstep(-0.015, -0.009, p.y))
	chin = maxf(chin, center * 0.84)
	var sides := smoothstep(0.018, 0.029, x) * (1.0 - smoothstep(-0.013, 0.007, p.y - (x - 0.026) * 1.24))
	if kind == "cavanhaque":
		var band := absf(x - (0.021 + minf(0.003, -p.y * 0.23)))
		sides = (1.0 - smoothstep(0.002, 0.01, band)) * (1.0 - smoothstep(0.0, 0.01, p.y))
		chin *= 1.0 - smoothstep(0.018, 0.03, x)
	elif kind == "ancora":
		var sweep := absf(p.y + 0.034 - 0.5 * x)
		var arc := (1.0 - smoothstep(0.004, 0.009, sweep)) * (1.0 - smoothstep(0.026, 0.036, x))
		chin = maxf(arc, chin * (1.0 - smoothstep(0.003, 0.012, x)))
		sides = 0.0
	elif kind == "vandyke":
		sides = 0.0
		chin *= 1.0 - smoothstep(0.013, 0.022, x)
	elif kind == "circular":
		var circ := absf(Vector2(x, p.y + 0.012).length() - 0.031)
		sides = (1.0 - smoothstep(0.003, 0.0085, circ))
		chin = maxf(chin * (1.0 - smoothstep(0.022, 0.032, x)), sides)
	elif kind == "desenhada":
		var jaw := absf(p.y + 0.040 - maxf(0.0, x - 0.022) * 0.92)
		sides = (1.0 - smoothstep(0.003, 0.0075, jaw)) * smoothstep(0.004, 0.012, x)
		chin = maxf(sides, center * 0.7)
	elif kind == "lenhador":
		sides = maxf(sides, smoothstep(0.022, 0.031, x) * (1.0 - smoothstep(0.002, 0.021, p.y - (x - 0.03))))
	var edge := smoothstep(-0.055, -0.037, p.y + minf(p.z, 0.0) * 0.54)
	return front * edge * maxf(moustache, maxf(chin, sides)) * (0.52 if kind == "rala" else 1.0)


static func _eyes(o: MO, P: PackedVector3Array, J: Dictionary, lk: Dictionary) -> void:
	var both: Color = lk["eye_col"]
	var other: Color = lk.get("eye_col2", both)
	for s: int in [1, -1]:
		var iris := both if s == 1 else other
		var pd: Dictionary = _parts["olho_e" if s == 1 else "olho_d"]
		var v: PackedInt32Array = pd["v"]
		var tri: PackedInt32Array = pd["tri"]
		var c := _centroid(P, v)
		var base := o.verts.size()
		var bone := Bn.OLHO_E if s == 1 else Bn.OLHO_D
		for r in v.size():
			var p := P[v[r]]
			var d := p - c
			var nrm := d.normalized()
			# UV2 = direção no olho; a íris (5,75 mm) fica no raio 0,47
			var e2 := Vector2(d.x, d.y + 0.00065) * (0.47 / 0.00575) if d.z > 0.0 else Vector2(3, 3)
			# Pequena calota da córnea. O reflexo se move com o osso ocular.
			var bulge := 1.0 - smoothstep(0.07, 0.53, e2.length())
			p.z += bulge * 0.00048
			nrm = nrm.lerp(Vector3.BACK, bulge * 0.14).normalized()
			var ev := o.add(p, nrm, iris, M_EYE, e2, [[bone, 1.0]])
			o.set_custom(ev, lk["iris"], Color(float(s), 0.0, 0.0, 0.0))
		for t in range(0, tri.size(), 3):
			var tt := PackedInt32Array([base + tri[t], base + tri[t + 2], base + tri[t + 1]])
			o.add_tris(tt, tt, PackedInt32Array())


static func _mouth_parts(o: MO, P: PackedVector3Array, J: Dictionary) -> void:
	var mo := Fine.mouth
	var k: float = (J["olho"] as Vector4).y
	var lip: Vector3 = J["lip"]
	lip.x = 0.0
	# língua da malha base, um pouco mais baixa e recuada
	var pd: Dictionary = _parts["lingua"]
	var v: PackedInt32Array = pd["v"]
	var tri: PackedInt32Array = pd["tri"]
	var c := _centroid(P, v)
	var base := o.verts.size()
	for i in v:
		var p := P[i] + Vector3(0, -0.0057, -0.0068) * k
		var a := o.add(p, P[i] - c, Color(0.5, 0.2, 0.2), M_MOUTH, Vector2(clampf((lip.z - p.z) / (0.05 * k), 0.0, 1.0), 2), [[Bn.MANDIBULA, 1.0]])
		o.lay_bot[a * 4] = p.x
		o.lay_bot[a * 4 + 1] = p.z
	for t in range(0, tri.size(), 3):
		var tt := PackedInt32Array([base + tri[t], base + tri[t + 2], base + tri[t + 1]])
		o.add_tris(tt, tt, PackedInt32Array())
	# dentes e gengiva modelados (tools/content/gerar_boca.py do Podium), presos à linha dos lábios
	var mp: PackedVector3Array = mo["p"]
	var mn: PackedVector3Array = mo["n"]
	var mc: PackedFloat32Array = mo["cor"]
	var side: PackedFloat32Array = mo["lateral"]
	var mt: PackedInt32Array = mo["tri"]
	base = o.verts.size()
	for i in mp.size():
		var q := mp[i] - Vector3(0.0, 0.0010, 0.0014)
		var upper := mc[i * 4 + 3] < 0.5
		if mc[i * 4 + 1] < 0.5:
			var edge := pow(absf(side[i] * 2.0 - 1.0), 3.0)
			var tip := 1.0 - smoothstep(0.05, 0.52, mc[i * 4])
			q.y += (1.0 if upper else -1.0) * tip * (edge * 0.00028 - (0.00068 if upper else 0.00024) * (1.0 - smoothstep(0.007, 0.017, absf(q.x))))
		o.add(lip + q * k, mn[i], Color(mc[i * 4], mc[i * 4 + 1], mc[i * 4 + 2], side[i]), M_MOUTH, Vector2(clampf(-q.z / 0.05, 0.0, 1.0), mc[i * 4 + 3]), [[Bn.CABECA if upper else Bn.MANDIBULA, 1.0]])
	for t in range(0, mt.size(), 3):
		var tt := PackedInt32Array([base + mt[t], base + mt[t + 2], base + mt[t + 1]])
		o.add_tris(tt, tt, PackedInt32Array())


## Cílio, sobrancelha e barba seguem a expressão da pele onde nasceram.
static func _face_rows(s: Groom.Strips, skin: MO) -> void:
	var pts := PackedVector3Array()
	for q: Array in s.face:
		pts.append(q[2])
	var near := Fine.nearest(pts, skin)
	var fine: PackedInt32Array = Fine.ids["fina"]
	for i in near.size():
		(s.face[i] as Array).append(fine[near[i]] if near[i] >= 0 else 0)


## Traços finos do retrato, sorteados pela pessoa (os genes do criador continuam mandando).
static func _portrait_spec(p: Dictionary, j: Dictionary) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = absi((str(p.get("nome", "")) + str(p.get("semente", 0))).hash())
	var b: Dictionary = j["b"]
	var r := {}
	for k: String in ["face", "queixo", "zigoma", "arco", "boca", "ponte", "narina", "perfil", "tempora", "masseter", "ponta", "columela", "cupido", "cantos"]:
		r[k] = clampf(rng.randfn(0.0, 0.78), -1.35, 1.35)
	r["fase"] = rng.randf() * TAU
	for k: String in ["onda", "volume", "risca", "bigode"]:
		r[k] = clampf(rng.randfn(0.0, 0.4), -0.9, 0.9)
	r["implantacao"] = clampf(rng.randfn(0.0, 0.0014), -0.003, 0.003)
	r["degrade"] = rng.randf_range(0.2, 0.9)
	r["costeleta"] = rng.randf_range(-0.5, 0.5)
	r["sulco"] = maxf(0.0, rng.randfn(-0.2, 0.4))
	r["covinha"] = maxf(0.0, rng.randfn(-0.3, 0.5))
	return {"genes": j["f"], "retrato": r, "altura": float(j["H"]), "idade": float(j["age"]), "sexo": "f" if float(j["fem"]) > 0.5 else "m",
		"musculo": float(b.get("musculo", 0.35)), "gordura": float(b.get("gordura", 0.4)), "sobrancelha": 0.5}


## Casca de uma peça sobre a malha justa: offset pela folga, corte por pixel na borda (CUSTOM0.a).
static func _shell(o: MO, P: PackedVector3Array, NT: PackedVector3Array, dist: PackedFloat32Array, off: float,
		col: Color, col2: Color, mat: int, pattern: int, scale: float, H: float, extra := {}) -> void:
	var pd: Dictionary = _parts["justa"]
	var v: PackedInt32Array = pd["v"]
	var uv: PackedVector2Array = pd["uv"]
	var tri: PackedInt32Array = pd["tri"]
	var keep := PackedByteArray()
	keep.resize(v.size())
	for r in v.size():
		keep[r] = 1 if dist[v[r]] > -Wear.MARGIN else 0
	var map := PackedInt32Array()
	map.resize(v.size())
	map.fill(-1)
	var need := PackedByteArray()
	need.resize(v.size())
	for t in range(0, tri.size(), 3):
		if keep[tri[t]] + keep[tri[t + 1]] + keep[tri[t + 2]] > 0:
			need[tri[t]] = 1
			need[tri[t + 1]] = 1
			need[tri[t + 2]] = 1
	var finish := float(extra.get("finish", 0.0))
	# cós por baixo da camiseta solta encosta no corpo para não aparecer por fora dela
	var pinch := float(extra.get("pinch", INF))
	var code := float(CUT + pattern + (Wear.FINISH if finish > 0.0 else 0))
	if extra.get("belt", false):
		code += 8192.0
	if extra.has("lay"):
		code = float(extra["lay"])
	for r in v.size():
		if need[r] == 0:
			continue
		var i := v[r]
		var p := P[i] + NT[i] * off * (1.0 - 0.8 * smoothstep(pinch - 0.07, pinch - 0.015, P[i].y))
		var bwv := []
		for k in 4:
			if _weights[i * 4 + k] > 0.0:
				bwv.append([_bones[i * 4 + k], _weights[i * 4 + k]])
		var crease_x := p.x
		var front := NT[i].z
		if finish == 1.0:
			crease_x -= signf(p.x) * float(extra["hip_x"])
			front *= 1.0 - smoothstep(0.42, 0.51, p.y / H)
		var vi := o.add(p, NT[i], col, mat, uv[r] * 1.9, bwv)
		o.uvs[vi] = Vector2(mat, code)
		if mat == M_SHOE:
			o.uv2s[vi] = Vector2(uv[r].x * 1.9, -p.y)
			var u := (p.z - float(extra.origin)) / float(extra.span)
			o.set_custom(vi, Color(float(extra.upper), u, float(extra.straps), dist[i]), Color(col2.r, col2.g, col2.b, float(extra.sole)))
		else:
			o.set_custom(vi, Color(col2.r, col2.g, col2.b, dist[i]), Color(scale, finish, crease_x, front))
		map[r] = vi
	var cut_spec: Dictionary = extra.get("corte", {})
	var mids := {}
	if not cut_spec.is_empty():
		for r in v.size():
			if need[r] == 1 and _region_of(v[r]) == 1:
				mids[-map[r] - 1] = 0
	for t in range(0, tri.size(), 3):
		if keep[tri[t]] + keep[tri[t + 1]] + keep[tri[t + 2]] == 0:
			continue
		var tt := PackedInt32Array([map[tri[t]], map[tri[t + 2]], map[tri[t + 1]]])
		if not cut_spec.is_empty() and minf(dist[v[tri[t]]], minf(dist[v[tri[t + 1]]], dist[v[tri[t + 2]]])) < 0.045:
			# perto do decote e da cava: divide em 16 e recalcula o corte em cada ponto
			for level in 2:
				var finer := PackedInt32Array()
				for q in range(0, tt.size(), 3):
					var a := tt[q]
					var b := tt[q + 1]
					var c := tt[q + 2]
					var ab := _mid(o, mids, a, b, cut_spec, off)
					var bc := _mid(o, mids, b, c, cut_spec, off)
					var ca := _mid(o, mids, c, a, cut_spec, off)
					finer.append_array(PackedInt32Array([a, ab, ca, ab, b, bc, ca, bc, c, ab, bc, ca]))
				tt = finer
		o.add_tris(tt, tt, tt)


## Vértice no meio de uma aresta da casca, com o corte recalculado no lugar.
static func _mid(o: MO, mids: Dictionary, a: int, b: int, spec: Dictionary, off: float) -> int:
	var key := (mini(a, b) << 24) | maxi(a, b)
	if mids.has(key):
		return mids[key]
	var bw := {}
	for i: int in [a, b]:
		for k in 4:
			var w: float = o.weights[i * 4 + k]
			if w > 0.0:
				bw[o.bones[i * 4 + k]] = float(bw.get(o.bones[i * 4 + k], 0.0)) + w * 0.5
	var lst: Array = []
	for q: int in bw:
		lst.append([q, bw[q]])
	lst.sort_custom(func(x, y): return x[1] > y[1])
	lst = lst.slice(0, 4)
	var p := (o.verts[a] + o.verts[b]) * 0.5
	var n := (o.norms[a] + o.norms[b]).normalized()
	var vi := o.add(p, n, o.cols[a], int(o.uvs[a].x), (o.uv2s[a] + o.uv2s[b]) * 0.5, lst)
	o.uvs[vi] = o.uvs[a]
	var d := _strap(p - n * off, spec)
	if mids.has(-a - 1) or mids.has(-b - 1):
		# lado do braço: a peça não pode virar uma tira em volta dele
		d = minf(d, (0.067 if spec["gola"] == "alca" else 0.083) * float(spec["H"]) - absf(p.x))
		if mids.has(-a - 1) and mids.has(-b - 1):
			mids[-vi - 1] = 0
	o.set_custom(vi, Color(o.lay_top[a * 4], o.lay_top[a * 4 + 1], o.lay_top[a * 4 + 2], d),
		Color(o.lay_bot[a * 4], o.lay_bot[a * 4 + 1], (o.lay_bot[a * 4 + 2] + o.lay_bot[b * 4 + 2]) * 0.5, (o.lay_bot[a * 4 + 3] + o.lay_bot[b * 4 + 3]) * 0.5))
	mids[key] = vi
	return vi


## Roupa que não é colante: afasta a casca da pele para a perna da calça cair reta a partir do
## joelho e a manga não grudar no antebraço. amount 0 = colado, 1 = cai reto.
static func _loosen(P: PackedVector3Array, J: Dictionary, j: Dictionary, limb: int, amount: float) -> PackedVector3Array:
	var Q := P.duplicate()
	if amount <= 0.01:
		return Q
	var H := float(j["H"])
	var pd: Dictionary = _parts["justa"]
	for i in pd["v"] as PackedInt32Array:
		if _region_of(i) != limb and not (limb == 2 and _region_of(i) == 4):
			continue
		var s := "l" if P[i].x > 0.0 else "r"
		var a: Vector3 = J[s + ("-upper-leg" if limb == 2 else "-shoulder")]
		var b: Vector3 = J[s + ("-knee" if limb == 2 else "-elbow")]
		var c: Vector3 = J[s + ("-ankle" if limb == 2 else "-hand")]
		var p := P[i]
		# ponto mais perto no eixo do membro e quanto dele já passou (0 = raiz, 1 = junta do meio, 2 = ponta)
		var ab := b - a
		var t1 := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var bc := c - b
		var t2 := clampf((p - b).dot(bc) / bc.length_squared(), 0.0, 1.0)
		var on1 := a + ab * t1
		var on2 := b + bc * t2
		var axis := on1
		var k := t1
		if p.distance_squared_to(on2) < p.distance_squared_to(on1):
			axis = on2
			k = 1.0 + t2
		var d := p - axis
		var r := d.length()
		if r < 1e-5:
			continue
		var R: float
		var w: float
		if limb == 2:
			R = (0.052 + 0.012 * amount) * H / 1.7
			w = smoothstep(0.35, 1.0, k) * amount
		else:
			R = (0.036 + 0.008 * amount) * H / 1.7
			w = smoothstep(0.6, 1.2, k) * amount * (1.0 - smoothstep(1.8, 1.95, k))
		if r < R:
			Q[i] = axis + d / r * lerpf(r, R, w)
	return Q


static func _garments(o: MO, P: PackedVector3Array, NT: PackedVector3Array, J: Dictionary, j: Dictionary, lk: Dictionary, fit: Dictionary, cover: Dictionary) -> Array:
	var H := float(j["H"])
	var bot: PackedFloat32Array = cover["bottom"]
	var top: PackedFloat32Array = cover["top"]
	var shoe: PackedFloat32Array = cover["shoe"]
	var out: Array = []
	var below := {}                      # calça, short ou saia já montados, para a blusa cair por cima
	var waist := lerpf(j["crotch"], j["waist"], float(fit["bottom"].get("cos", 1.85)) / 2.35)
	if bot.size() > 0 and cover["lining"]:
		var st: Dictionary = lk["top_style"] if (fit["top"] as Dictionary).has("saia") else lk["bottom_style"]
		_shell(o, P, NT, bot, 0.0015, st["col"], st["col2"], st["mat"], int(st.get("pattern", 0)), float(st.get("scale", 1.0)), H)
	elif bot.size() > 0:
		var pc: Dictionary = fit["bottom"]
		var st: Dictionary = lk["bottom_style"]
		var belted: bool = lk.get("cinto", false) and fit["top"].get("para_dentro", false)
		var g := Tecido.build(P, NT, J, j, bot, _cloth_spec(pc, st, {"cos": waist, "cima": false, "solto": float(pc.get("reto", 0.3)), "cinto": belted,
			"aperta": lerpf(j["crotch"], j["waist"], float(fit["top"].get("barra", 1.2)) / 2.35) + 0.05 * H / 1.75 if str(lk.get("top_loose", "")) != "" else INF, "acab": 1.0 if pc.get("vinco", false) else 0.0,
			"elastico": str(pc.get("tecido", "")) == "moletom" and float(pc.get("perna", 0.0)) > 6.0}))
		if belted:
			Tailoring.buckle_on(g["o"], 0, waist - 0.011 * H, H, lk["metal_col"])
		below = g
		out.append(_cloth_surface("pano:baixo", g, pc, J, j, _cloth_details("baixo", str(lk["ids"][1]), pc, st, int(lk["badge_code"]), lk["ids"][2])))
	if top.size() > 0:
		var pc: Dictionary = fit["top"]
		var st: Dictionary = lk["top_style"]
		var corte: Dictionary = cover.get("corte", {})
		var extra := {"cima": true, "solto": float(pc.get("caimento", 0.4)), "dentro": pc.get("para_dentro", false), "cos": waist, "barra": lerpf(j["crotch"], j["waist"], float(pc.get("barra", 1.2)) / 2.35),
			"acab": 2.0 if int(pc.get("botoes", 0)) > 0 else 0.0, "punho": pc.get("punho", false), "corte": corte}
		if not corte.is_empty():
			extra["recorte"] = func(p: Vector3, arm: bool) -> float:
				var d := _strap(p, corte)
				return minf(d, (0.067 if corte["gola"] == "alca" else 0.083) * H - absf(p.x)) if arm else d
		var g := Tecido.build(P, NT, J, j, top, _cloth_spec(pc, st, extra))
		Tailoring.shirt(g["o"], 0, j, J["neck"], pc, st, "gravata" in lk["acc"])
		if not below.is_empty() and not bool(pc.get("para_dentro", false)):
			var hips: Vector3 = J["l-upper-leg"]
			Tecido.over(g, below, j["crotch"], hips.z, H / 1.75)
		out.append(_cloth_surface("pano:cima", g, pc, J, j, _cloth_details("cima", str(lk["ids"][0]), pc, st, int(lk["badge_code"]), lk["ids"][2])))
	if shoe.size() > 0:
		var sh: Dictionary = fit["shoe"]
		var upper := 3 if str(sh.get("tecido", "couro")) == "couro" else (11 if str(sh.get("tecido", "")) == "borracha" else 7)
		var sole_col := Color(0.92, 0.91, 0.88) if str(sh.get("forma", "")) == "tenis" else Color(0.08, 0.07, 0.06)
		var straps := 2 if sh.forma == "sandalia" else (1 if sh.forma == "chinelo" else 0)
		var origin := (J["l-ankle"] as Vector3).z
		var span := maxf(0.08, (J["l-toe-2-1"] as Vector3).z - origin)
		_shell(o, P, NT, shoe, 0.005, lk["shoe_col"], sole_col, M_SHOE, 0, 1.0, H,
			{"upper": upper, "sole": float(sh.get("sola", 0.01)) + 0.004, "lay": CUT,
			"straps": straps, "origin": origin, "span": span})
	return out


## Tênis com cadarço, entressola e recortes. O modelo sai do estilo da pessoa e a cor de destaque combina com a roupa.
static func _sneaker(og: MO, p: Dictionary, lk: Dictionary, j: Dictionary) -> Dictionary:
	var a := og.to_arrays()
	a[Mesh.ARRAY_TEX_UV] = a[Mesh.ARRAY_TEX_UV2]
	for k in [Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_CUSTOM1]:
		a[k] = null
	var rng := RandomNumberGenerator.new()
	rng.seed = int(lk["badge_code"]) * 31 + 5
	var kinds: Array = {"esportivo": [0, 7, 7, 3], "urbano": [8, 6, 8, 0], "alternativo": [6, 8], "fashion": [8, 7, 6]}.get(str(p.get("estilo", "")), [0, 6, 3, 0])
	var style: int = kinds[rng.randi() % kinds.size()]
	var col: Color = lk["shoe_col"]
	var tops: Dictionary = lk["top_style"]
	var accent: Color = tops["col"] if rng.randf() < 0.45 else [Color("#1c1d22"), Color("#e9e6df"), Color("#b3472e"), Color("#2f5d8a"), Color("#6c7a4f"), Color("#c9a24b")][rng.randi() % 6]
	if Vector3(accent.r - col.r, accent.g - col.g, accent.b - col.b).length() < 0.25:
		accent = col.darkened(0.6) if col.get_luminance() > 0.4 else col.lightened(0.7)
	j["tenis"] = {"col": col, "col2": accent, "model": style, "edition": rng.randi() % 3, "sock_tint": Color(0.93, 0.92, 0.90) if rng.randf() < 0.7 else Color(0.06, 0.06, 0.07)}
	var sf: Dictionary = Tenis.new().fit({"arrays": a}, style)
	return {"arrays": sf["arrays"], "lods": {}, "wear": true, "card": "tenis", "fmt": Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT}


static func _cloth_spec(pc: Dictionary, st: Dictionary, extra: Dictionary) -> Dictionary:
	var kind := str(pc.get("tecido", "malha"))
	var s := {"folga": float(pc.get("folga", 0.006)), "col": st["col"], "col2": st["col2"], "mat": st["mat"], "padrao": int(st.get("pattern", 0)),
		"escala": float(st.get("scale", 1.0)), "colante": kind == "elastano",
		"grosso": {"moletom": 0.0035, "jeans": 0.0012, "couro": 0.0022}.get(kind, 0.0)}
	s.merge(extra)
	return s


static func _cloth_surface(id: String, g: Dictionary, pc: Dictionary, J: Dictionary, j: Dictionary, det: Dictionary) -> Dictionary:
	var kind := str(pc.get("tecido", "malha"))
	var o: MO = g["o"]
	if kind != "elastano":
		var d := Tecido.particles(g, id == "pano:cima", J, j)
		d.merge(det)
		d["medida"] = g["medida"]
		d["eixo"] = g["eixo"]
		d["tecido"] = FABRICS.get(kind, FABRICS["malha"])
		j[id] = d
	var a := o.to_arrays()
	if not j.has(id):
		return {"arrays": a, "lods": _lods(a), "wear": true, "card": ""}
	a[Mesh.ARRAY_CUSTOM2] = Tecido.pattern_points(g)
	# sem malha simplificada: são poucos triângulos, e a simplificação comia a barra a poucos metros da câmera
	return {"arrays": a, "lods": {}, "wear": true, "card": id, "fmt": MO.FORMAT | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT)}


## Detalhes desenhados em cada peça (T_* de reality_pano_detalhe.gdshaderinc), sorteados com a pessoa e a cor.
static func _cloth_details(slot: String, id: String, pc: Dictionary, st: Dictionary, seed_v: int, sport: bool) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(seed_v * 7919 + id.hash() + (st["col"] as Color).to_rgba32())
	var kind := str(pc.get("tecido", "malha"))
	var col: Color = st["col"]
	var t := 0
	var ink := Color(0.93, 0.92, 0.88) if col.get_luminance() < 0.45 else Color(0.09, 0.10, 0.13)
	if rng.randf() < 0.35:
		ink = [Color("#e4572e"), Color("#f2b705"), Color("#2ab7a9"), Color("#d6336c")][rng.randi() % 4]
	if slot == "baixo":
		t = 1024
		if kind == "jeans":
			t |= 1 | 8
		elif pc.get("vinco", false):
			t |= 8
		else:
			t |= 8 if pc.get("bolsos", false) or id in ["bermuda", "calca_linho", "calca_larga", "short_alto"] else 0
			if kind == "moletom" or id in ["short", "short_tactel", "short_treino", "calca_malha", "bermuda"]:
				t |= 64
			if id in ["short_tactel", "short_treino", "calca_moletom", "bermuda_moletom"] and (sport or rng.randf() < 0.45):
				t |= 16
		if id in ["calca_cargo", "bermuda_cargo"]:
			t |= 4
		if kind == "moletom":
			t |= 512
	else:
		if kind == "moletom":
			t |= 512
			if id.begins_with("moletom"):
				t |= 64 | (2 if id == "moletom" else 0)
				t |= 32 if rng.randf() < 0.45 else 0
		elif id in ["camiseta", "oversized", "camiseta_longa", "regata_cavada", "cropped", "baby_look"] and int(st.get("pattern", 0)) == 0:
			t |= 512
			var x := rng.randf()
			t |= 32 if x < 0.42 else (128 if x < 0.54 and id != "cropped" else 0)
		elif id in ["regata_treino"] and sport:
			t |= 32
		elif id == "jaqueta_couro":
			t |= 256 | 8
		elif id in ["jaqueta_jeans", "camisa_curta", "camisao"]:
			t |= 8
	if t & 1 == 0 and slot == "baixo" and (t & 64) and not (t & 16):
		ink = col.lightened(0.55) if col.get_luminance() < 0.4 else col.darkened(0.45)
	if pc.has("recorte"):
		t |= int(pc["recorte"])
		ink = Color.from_string(str(pc["vivo"]), ink)
	return {"tipo": t, "tinta": Vector4(pow(ink.r, 2.2), pow(ink.g, 2.2), pow(ink.b, 2.2), rng.randf())}


## Eleva o calcanhar e o pivô do tornozelo juntos. Mantém a base dos
## dedos no piso e a altura do joelho usada pela cinemática das pernas.
static func _raise_heels(body: MO, clothes: MO, bones: Array, j: Dictionary, shoe: Dictionary, col: Color) -> void:
	var rise := float(shoe.salto)
	var ankle: Vector3 = bones[Bn.PE_E]
	var span := (bones[Bn.DEDOS_PE_E] as Vector3).z - ankle.z
	for part: MO in [body, clothes]:
		for i in part.verts.size():
			var p := part.verts[i]
			if p.y < j.knee:
				var instep := 1.0 - smoothstep(ankle.z + span * 0.04, ankle.z + span, p.z)
				p.y += rise * instep * (1.0 - smoothstep(ankle.y * 1.4, j.knee, p.y))
				part.verts[i] = p
	j.ankle += rise
	for bone: int in [Bn.PE_E, Bn.PE_D]:
		bones[bone].y += rise
		var a: Vector3 = bones[bone]
		var rows := []
		# Base de borracha, haste e encaixe que se alarga sob a palmilha.
		for spec: Vector3 in [Vector3(0, 0.08, 0.02), Vector3(0.09, 0.08, 0.02),
				Vector3(0.44, 0.087, 0.0), Vector3(0.78, 0.16, -0.045), Vector3(1.08, 0.23, -0.06)]:
			var row := PackedInt32Array()
			for k in 12:
				var axis := Vector3(cos(k * TAU / 12), 0.0, sin(k * TAU / 12))
				var point := Vector3(a.x, spec.x * rise, a.z + span * spec.z) + axis * span * spec.y
				row.append(clothes.add(point, axis, col.darkened(0.25), 3, Vector2(k / 12.0, spec.x), [[bone, 1.0]]))
			rows.append(row)
		clothes.grid(rows, true, false)
		for k in range(1, 11):
			clothes.tri_n(rows[0][0], rows[0][k], rows[0][k + 1], Vector3.DOWN)


static func _skirt(o: MO, P: PackedVector3Array, j: Dictionary, lk: Dictionary, fit: Dictionary, g: Array) -> Array:
	## Devolve os ossos soltos da saia (vazio para quem não usa).
	var spec: Dictionary = {}
	var st: Dictionary = {}
	var top_y := 0.0
	var crotch := float(j["crotch"])
	var unit := (float(j["waist"]) - crotch) / 2.35
	if (fit["bottom"] as Dictionary).has("saia"):
		spec = fit["bottom"]["saia"]
		st = lk["bottom_style"]
		top_y = crotch + float((fit["bottom"] as Dictionary).get("cos", 2.35)) * unit
	elif (fit["top"] as Dictionary).has("saia"):
		spec = fit["top"]["saia"]
		st = lk["top_style"]
		top_y = crotch + 2.6 * unit
	else:
		return []
	var hip: Vector3 = ((g[Bn.COXA_E] as Vector3) + (g[Bn.COXA_D] as Vector3)) * 0.5
	var knee: Vector3 = ((g[Bn.CANELA_E] as Vector3) + (g[Bn.CANELA_D] as Vector3)) * 0.5
	var pd: Dictionary = _parts["saia"]
	var v: PackedInt32Array = pd["v"]
	var uv: PackedVector2Array = pd["uv"]
	var tri: PackedInt32Array = pd["tri"]
	var leg_len := float(j["hip"]) - float(j["ankle"])
	var hem_y := float(j["hip"]) - float(spec.get("ate", 3.6)) / 8.0 * leg_len
	var roda := float(spec.get("roda", 0.1))
	var base := o.verts.size()
	var map := PackedInt32Array()
	map.resize(v.size())
	var N := PackedVector3Array()
	N.resize(v.size())
	for t in range(0, tri.size(), 3):
		var fn := (P[v[tri[t + 1]]] - P[v[tri[t]]]).cross(P[v[tri[t + 2]]] - P[v[tri[t]]])
		for q in 3:
			N[tri[t + q]] += fn
	for r in v.size():
		var i := v[r]
		var p := P[i]
		# abre na roda: mais embaixo, mais longe do eixo
		var down := clampf((top_y - p.y) / maxf(top_y - hem_y, 0.05), 0.0, 1.5)
		var radial := Vector3(p.x, 0, p.z * 0.6).normalized() * roda * 0.12 * down * down
		var q := p + radial + N[r].normalized() * 0.0085      # o forro e a blusa ficam por baixo
		var acc := {}
		for k in 4:
			var bw := _weights[i * 4 + k]
			if bw > 0.0:
				var bb := _bones[i * 4 + k]
				acc[bb] = float(acc.get(bb, 0.0)) + bw
		# da virilha para baixo o pano é dos ossos da saia (ver AvatarAnimator.skirt_step): a frente anda com a
		# perna que vai na frente, as costas com a que fica atrás, e do joelho para baixo o pano cai solto.
		var legs := 0.0
		for bb: int in [Bn.COXA_E, Bn.COXA_D, Bn.CANELA_E, Bn.CANELA_D]:
			legs += float(acc.get(bb, 0.0))
			acc.erase(bb)
		var want := maxf(legs, smoothstep(crotch + 0.055, crotch - 0.045, p.y))
		if want > 0.0:
			var rest := 0.0
			for bb: int in acc:
				rest += float(acc[bb])
			for bb: int in acc:
				acc[bb] = float(acc[bb]) / maxf(rest, 0.0001) * (1.0 - want)
			var n := N[r].normalized()
			var front := smoothstep(-0.95, 0.95, n.z)
			var low := smoothstep(knee.y + 0.06, knee.y - 0.06, p.y)
			var own := 0.86 * smoothstep(0.1, 0.8, absf(n.x)) * smoothstep(knee.y - 0.10, knee.y + 0.10, p.y)      # de lado, a coxa leva o pano
			acc[Bn.COXA_E if p.x > 0.0 else Bn.COXA_D] = want * own
			var free := want * (1.0 - own)
			acc[Bn.TOTAL] = free * front * (1.0 - low)
			acc[Bn.TOTAL + 1] = free * (1.0 - front) * (1.0 - low)
			acc[Bn.TOTAL + 2] = free * front * low
			acc[Bn.TOTAL + 3] = free * (1.0 - front) * low
		var bwv := []
		for bb: int in acc:
			if float(acc[bb]) > 0.0:
				bwv.append([bb, acc[bb]])
		bwv.sort_custom(func(a, b): return a[1] > b[1])
		bwv = bwv.slice(0, 4)
		var vi := o.add(q, N[r], st["col"], st["mat"], uv[r] * 1.9, bwv)
		var dist := minf(top_y - p.y + 0.01, p.y - hem_y)
		o.uvs[vi] = Vector2(st["mat"], float(CUT + int(st.get("pattern", 0))))
		o.set_custom(vi, Color((st["col2"] as Color).r, (st["col2"] as Color).g, (st["col2"] as Color).b, dist), Color(float(st.get("scale", 1.0)), 0, q.x, N[r].normalized().z))
		map[r] = vi
	for t in range(0, tri.size(), 3):
		var tt := PackedInt32Array([map[tri[t]], map[tri[t + 2]], map[tri[t + 1]]])
		o.add_tris(tt, tt, tt)
	return [{"nome": "saia_f", "pai": Bn.RAIZ, "pos": hip}, {"nome": "saia_t", "pai": Bn.RAIZ, "pos": hip},
		{"nome": "saia_fb", "pai": Bn.RAIZ, "pos": knee}, {"nome": "saia_tb", "pai": Bn.RAIZ, "pos": knee}]


## Deforma a base e as mechas pelo mesmo campo contínuo. Os pontos junto
## às têmporas permanecem presos ao couro cabeludo enquanto a parte de cima
## acompanha o penteado escolhido, com a risca estável para cada pessoa.
## Cabelo: acha a linha da raiz em volta da cabeça, pinta o couro cabeludo na própria pele e planta as mechas
## (avatar_groom.gd). Tranças, dreads e chapéus saem depois, em avatar_hair.gd.
static func _hair(o: Groom.Strips, skin: MO, P: PackedVector3Array, NS: PackedVector3Array, J: Dictionary, j: Dictionary, lk: Dictionary) -> void:
	var fx: Dictionary = lk["fx"]
	var bald := str(lk.get("hair_style", "curto")) in ["careca", "nenhum", ""]
	if bald and str(fx["chapeu"]) == "":
		return
	var k := float(j["H"]) / 1.7
	var man: bool = lk["man"]
	var head: Vector3 = J["head"]
	var eye_y := (J["eye_center"] as Vector3).y
	var mouth_y := (J["mouth_c"] as Vector3).y
	var own := float(int(lk.badge_code) % 97) / 96.0
	var front := eye_y + (0.0560 + 0.006 * own + (0.002 if man else 0.0)) * k
	var temple := (0.003 + 0.008 * pow(float(int(lk.badge_code) % 31) / 30.0, 2.0) if man else 0.002) * k
	var side_y := eye_y - (0.010 if man else 0.002) * k
	var nape := mouth_y + (0.006 if man else -0.006) * k
	var cz := head.z + 0.01
	var pd: Dictionary = _parts["pele"]
	var sv: PackedInt32Array = pd["v"]
	var ear: PackedFloat32Array = _masks.get("orelhas", PackedFloat32Array())
	var neck_cut := (J["neck"] as Vector3).y + 0.01
	# distância de cada ponto da pele até a linha do cabelo: positiva onde nasce fio
	var dist := PackedFloat32Array()
	dist.resize(sv.size())
	for r in sv.size():
		var p := P[sv[r]]
		if p.y < neck_cut or _region_of(sv[r]) != 3:
			dist[r] = -1.0
			continue
		var az := absf(atan2(p.x - head.x, p.z - cz))
		# testa arredondada, entrada na têmpora, costeleta na frente da orelha e nuca
		var line := front + temple * exp(-pow((az - 0.56) / 0.17, 2.0)) - 0.002 * k * exp(-pow(az / 0.12, 2.0))
		line = lerpf(line, side_y, smoothstep(0.64, 1.10, az))
		if man:      # costeleta: desce na frente da orelha
			line -= 0.020 * k * exp(-pow((az - 1.13) / 0.11, 2.0))
		line = lerpf(line, nape, smoothstep(2.0, 2.75, az))
		# a linha de verdade é irregular: pequenas ondas de poucos milímetros, diferentes de cada lado
		var saz := atan2(p.x - head.x, p.z - cz)
		line += (sin(saz * 17.0 + own * 40.0) * 0.0011 + sin(saz * 31.0 + own * 90.0) * 0.0009) * k
		var d := p.y - line
		if ear.size() > r and ear[r] > 0.3:
			d = minf(d, -0.02 * (ear[r] - 0.3) / 0.7 - 0.004)
		# na testa inclinada um milímetro de altura vale mais de pele
		var n := NS[sv[r]]
		dist[r] = d / maxf(0.40, sqrt(maxf(0.0, 1.0 - n.y * n.y)))
	J["scalp"] = Hair.scalp_of(P, NS, sv, dist, J, int(lk.badge_code) + 7)
	if bald:
		return
	if Fitas.CUTS.has(str(fx["id"])) or Fitas.SHORT.has(str(fx["id"])):
		_ribbons(skin, P, J, j, lk, fx)
		return
	# couro cabeludo: a pele escurece onde há raiz; reality_body desenha os pontos e desfaz a borda por pixel
	var root := (lk.skin as Color).darkened(0.30).lerp((lk["hair"] as Color).darkened(0.25), 0.72)
	for r in sv.size():
		if dist[r] < -0.02:
			continue
		var tone := root
		if str(fx["tinta"]) != "luzes":
			tone = Hair.tint(root, (lk["streaks"] as Color).darkened(0.35), fx, P[sv[r]], J)
		skin.cols[r] = skin.cols[r].lerp(tone, smoothstep(-0.001, 0.010, dist[r]) * 0.90)
		if skin.lay_top[r * 4] <= 0.0:
			skin.lay_top[r * 4] = -(clampf(dist[r] / 0.04, -0.5, 0.5) + 0.5)
	var h := Groom.Head.new()
	h.s = J["scalp"]
	h.c = h.s.c
	h.eye = J["eye_center"]
	h.mouth = J["mouth_c"]
	h.neck_y = (J["neck"] as Vector3).y
	h.part = J["part_side"]
	h.rng.seed = int(lk.badge_code) + 7
	h.fill_trunk(P, sv, dist)
	h.fill(P, sv, dist, ear, str(fx["base"]) == "puxado")
	J["groom"] = h
	Groom.grow(o, h, fx, lk, J, P, NS, sv, pd["tri"], dist)
	Groom.tail(o, h, fx, lk, J)


## Penteado em fitas de fios: couro na mesma linha das raízes, máquina nos lados e as fitas por cima.
static func _ribbons(skin: MO, P: PackedVector3Array, J: Dictionary, j: Dictionary, lk: Dictionary, fx: Dictionary) -> void:
	var id := str(fx["id"])
	var spec: Dictionary = (J["persona"] as Dictionary).duplicate()
	var pt: Dictionary = (spec["retrato"] as Dictionary).duplicate()
	spec["retrato"] = pt
	var cut := str(Fitas.CUTS.get(id, id))
	spec["cabelo"] = cut
	spec["comp"] = float(fx["comp"]) if id != "long_bob" else 0.0
	pt["volume"] = clampf(float(pt["volume"]) * 0.5 + float(fx["volume"]) + 0.5 * float(fx["topo"]), -1.0, 1.4)
	pt["risca"] = clampf(float(pt["risca"]) + float(fx["lado"]), -1.0, 1.0)
	pt["onda"] = clampf(float(pt.get("onda", 0.0)) + 1.6 * float(fx["onda"]), -1.0, 2.0)
	match id:
		"risca_lateral": pt["risca"] = 0.9 * float(J.part_side)
		"rabo_lateral": pt["risca"] = 1.0 * float(J.part_side)
		"curto_cheio", "black_power": pt["volume"] = 0.8
		"cachos_longos": spec["comp"] = float(spec["comp"]) + 0.6
	var sc := Fitas.scalp(P, J, float(j["H"]), spec)
	J["couro"] = sc
	var shave := str(fx["raspa"])
	J["maquina"] = float(Fitas.SHORT.get(id, Fitas.SIDES.get(cut, 0.003 if shave != "" else 0.0)))
	var hair: Color = lk["hair"]
	var streak: Color = lk["streaks"]
	# sob fitas compridas o couro quase não aparece: claro, ele virava uma falha marrom na risca
	var long_ := not Fitas.SHORT.has(id) and float(J["maquina"]) <= 0.0
	var root := (lk.skin as Color).darkened(0.30).lerp(hair.darkened(0.25), 0.93 if long_ else 0.72)
	var full := 0.55 if Fitas.SHORT.has(id) else (0.98 if long_ else 0.92)
	var sv: PackedInt32Array = _parts["pele"]["v"]
	for r in sv.size():
		if sc[r] < 0.02:
			continue
		var tone := root
		if str(fx["tinta"]) != "luzes":
			tone = Hair.tint(root, streak.darkened(0.35), fx, P[sv[r]], J)
		skin.cols[r] = skin.cols[r].lerp(tone, sc[r] * full)
		if skin.lay_top[r * 4] <= 0.0:
			skin.lay_top[r * 4] = -(0.3 + 0.4 * sc[r] * (1.0 if full > 0.6 else 0.75))
	if not Fitas.CUTS.has(id):
		return
	var two := streak != hair
	var full_n := lerpf(0.84, 1.16, float(fx["densidade"]))      # parte das mechas some quando o cabelo é ralo
	spec["pinta"] = func(p: Vector3, from: Vector3, k: float, along: float) -> Color:
		var c := hair
		if two:
			if str(fx["tinta"]) == "luzes":
				c = hair.lerp(streak, smoothstep(0.50, 0.75, fposmod(k * 317.0, 1.0)) * smoothstep(0.05, 0.5, along) * 0.85)
			else:
				c = Hair.tint(hair, streak, fx, p, J, along)
		c = Hair.grey(c, fx, fposmod(k * 191.0, 1.0))
		c.a = 1.0 - smoothstep(0.35, 0.65, Hair.shaved(from, J, fx)) if shave != "" else 1.0
		if fposmod(k * 83.0, 1.0) > full_n:
			c.a = 0.0
		return c
	J["fitas"] = Fitas.build(str(Fitas.FIOS[cut]), P, J, float(j["H"]), hair, 0.0, spec)


## Relógio, crachá, gravata, brincos, colar e headset: os mesmos do corpo antigo, apoiados nos
## pontos deste corpo (frente da roupa, orelhas e topo da cabeça).
static func _accessories(o: MO, P: PackedVector3Array, NT: PackedVector3Array, J: Dictionary, j: Dictionary, lk: Dictionary, fit: Dictionary, g: Array, modeled_top := false) -> void:
	if (lk.get("acc", []) as Array).is_empty():
		return
	if str((fit["top"] as Dictionary).get("gola", "")) == "alta":      # gola alta cobre o pescoço: o colar fica por dentro
		lk = lk.duplicate()
		lk["acc"] = (lk["acc"] as Array).filter(func(k: String) -> bool: return k not in ["colar", "gargantilha"])
	var off := 0.004 + float((fit["top"] as Dictionary).get("folga", 0.007)) * 0.6 + 0.0015 if not (fit["top"] as Dictionary).is_empty() else 0.001
	if modeled_top:
		off = 0.016
	var V := P.duplicate()
	var torso := PackedInt32Array()
	for i in _parts["justa"]["v"] as PackedInt32Array:
		if _region_of(i) == 0:
			V[i] = P[i] + NT[i] * off
			torso.append(i)
	var eye_y := ((J["l-eye"] as Vector3).y + (J["r-eye"] as Vector3).y) * 0.5
	var mouth: Vector3 = J["mouth_c"]
	var head: Vector3 = J["head"]
	var top_y := -INF
	var hp := {"lobe": {}, "ear": {}, "arc": []}
	var ear := {1: Vector3.ZERO, -1: Vector3.ZERO}
	for i in _parts["pele"]["v"] as PackedInt32Array:
		if _region_of(i) != 3:
			continue
		var p := P[i]
		top_y = maxf(top_y, p.y)
		if p.y > mouth.y and p.y < eye_y + 0.01:
			var s := 1 if p.x > 0.0 else -1
			if absf(p.x) > absf((ear[s] as Vector3).x):
				ear[s] = p
	for s: int in [1, -1]:
		var e: Vector3 = ear[s]
		# o lóbulo: ponto mais baixo da orelha, perto da borda de fora
		var lobe := e
		for i in _parts["pele"]["v"] as PackedInt32Array:
			var p := P[i]
			if p.x * s > absf(e.x) - 0.012 and p.y < lobe.y and p.y > mouth.y - 0.01 and absf(p.z - e.z) < 0.03:
				lobe = p
		hp["lobe"][s] = lobe + Vector3(0.002 * s, -0.003, 0)
		hp["ear"][s] = e + Vector3(0.006 * s, 0, -0.004)
	var lift := 0.014 + (0.01 if str(lk.get("hair_style", "")) not in ["careca", "raspado", ""] else 0.002)
	var ez := ((ear[1] as Vector3).z + (ear[-1] as Vector3).z) * 0.5
	var ex := absf((ear[1] as Vector3).x) + 0.008
	var ey := ((ear[1] as Vector3).y + (ear[-1] as Vector3).y) * 0.5
	for k in 11:
		var t := PI * float(k) / 10.0
		(hp["arc"] as Array).append(Vector3(ex * cos(t), ey + (top_y + lift - ey) * sin(t), ez - 0.004))
	hp["cup"] = Vector3(ex + 0.004, ey - 0.012, ez + 0.006)
	hp["mouth"] = mouth + Vector3(0.028, -0.004, 0.02)
	var plain := lk
	if "brincos" in (lk["acc"] as Array) or "colar" in (lk["acc"] as Array):
		plain = lk.duplicate()
		plain["acc"] = (lk["acc"] as Array).filter(func(k: String) -> bool: return k not in ["brincos", "colar"])
	HumanBuilder.accessories_on(o, j, plain, g, V, torso, hp)
	if "colar" in (lk["acc"] as Array):
		_necklace(o, V, torso, J, j, lk, not (fit["top"] as Dictionary).is_empty())
	_jewels(o, P, J, lk, hp, eye_y)


## Corrente fina deitada na base do pescoço. Em cada direção mede até onde a pele (ou a roupa) chega e sobe pelo
## trapézio quando o ombro é largo demais: assim ela nunca vira um bambolê solto no ar.
static func _necklace(o: MO, V: PackedVector3Array, torso: PackedInt32Array, J: Dictionary, j: Dictionary, lk: Dictionary, dressed: bool) -> void:
	const N := 48
	const BAND := 0.008
	const ROWS := 26
	var H := float(j["H"]) / 1.7
	var neck: Vector3 = J["neck"]
	var low := neck.y - 0.085 * H
	var far := PackedFloat32Array()
	far.resize(N * ROWS)
	var ids := torso.duplicate()
	for i in _parts["pele"]["v"] as PackedInt32Array:
		if _region_of(i) in [0, 3]:
			ids.append(i)
	for i in ids:
		var p := V[i]
		var r := int((p.y - low) / BAND)
		if r < 0 or r >= ROWS:
			continue
		var d := Vector2(p.x, p.z - neck.z)
		var l := d.length()
		if l > 0.17:
			continue
		var a := roundi(atan2(d.x, d.y) / TAU * N)
		for da: int in [-1, 0, 1]:
			var k := r * N + posmod(a + da, N)
			far[k] = maxf(far[k], l)
	var drop := (0.040 + 0.018 * float(int(lk.badge_code) % 13) / 12.0) * H
	var rad := PackedFloat32Array()
	var ys := PackedFloat32Array()
	for k in N:
		var c := cos(TAU * k / N)                       # 1 = frente, -1 = nuca
		var y := lerpf(neck.y + 0.030 * H, neck.y - drop, pow(maxf(0.0, c * 0.5 + 0.5), 1.4))
		var lim := lerpf(0.074, 0.125, smoothstep(0.35, 0.95, c)) * H
		var got := 0.0
		for turn in 14:
			var r := clampi(int((y - low) / BAND), 0, ROWS - 1)
			got = far[r * N + k]
			if got < 0.02:
				got = far[clampi(r + 1, 0, ROWS - 1) * N + k]
			if got <= lim and got > 0.02:
				break
			y += 0.005
		rad.append(clampf(got, 0.045, lim))
		ys.append(y)
	for turn in 3:                                      # a corrente é esticada pelo peso: sem degraus
		var r0 := rad.duplicate()
		var y0 := ys.duplicate()
		for k in N:
			rad[k] = maxf(r0[k] - 0.0015, (r0[posmod(k - 1, N)] + 2.0 * r0[k] + r0[(k + 1) % N]) * 0.25)
			ys[k] = (y0[posmod(k - 1, N)] + 2.0 * y0[k] + y0[(k + 1) % N]) * 0.25
	var pts: Array = []
	for k in N + 1:
		var a := TAU * (k % N) / N
		pts.append(Vector3(sin(a) * (rad[k % N] + 0.0016), ys[k % N], neck.z + cos(a) * (rad[k % N] + 0.0016)))
	var bw := [[Bn.PEITO, 0.7], [Bn.PESCOCO, 0.3]]
	var metal: Color = lk["metal_col"]
	HumanBuilder._tube(o, pts, 0.00085, metal, M_METAL, bw, 1.0, 5)
	if int(lk.badge_code) % 3 != 0 and not dressed or int(lk.badge_code) % 3 == 1:
		var tip: Vector3 = pts[0]
		HumanBuilder._blob(o, tip + Vector3(0, -0.0065, 0.0008), Vector3(0.0036, 0.0052, 0.0014), metal.lightened(0.1), M_METAL, bw, 8, 16)


## Argola, alargador, piercings e gargantilha, medidos na pele deste corpo.
static func _jewels(o: MO, P: PackedVector3Array, J: Dictionary, lk: Dictionary, hp: Dictionary, eye_y: float) -> void:
	var acc: Array = lk["acc"]
	var metal: Color = lk["metal_col"]
	var hb := [[Bn.CABECA, 1.0]]
	var mouth: Vector3 = J["mouth_c"]
	for s: int in [1, -1]:
		var lobe: Vector3 = hp["lobe"][s]
		if "brincos" in acc:
			match int(lk.badge_code) % 3:
				0:
					_blob(o, lobe + Vector3(0.0008 * s, 0.0022, 0.0004), Vector3(0.0021, 0.0025, 0.0025), metal, M_METAL)
				1:
					_ring(o, lobe + Vector3(0.0006 * s, -0.0052, 0.0), 0.0072, 0.0007, Vector3(0, 0, 1), Vector3(0, 1, 0), metal, hb, TAU)
				_:
					_ring(o, lobe + Vector3(0.0006 * s, -0.0022, 0.0), 0.0038, 0.0004, Vector3(0, 0, 1), Vector3(0, 1, 0), metal, hb, TAU)
					_blob(o, lobe + Vector3(0.0006 * s, -0.0112, 0.0), Vector3(0.0022, 0.0056, 0.0022), metal, M_METAL)
		if "argola" in acc:
			_ring(o, lobe + Vector3(0.001 * s, -0.0135, 0.0), 0.0145, 0.0011, Vector3(0, 0, 1), Vector3(0, 1, 0), metal, hb, TAU)
		if "alargador" in acc:
			_ring(o, lobe + Vector3(0.0, 0.003, 0.0), 0.0058, 0.0016, Vector3(0, 0, 1), Vector3(0, 1, 0), Color("17171b"), hb, TAU)
	var tip := Vector3(0, 0, -INF)
	var brow := Vector3(0, 0, -INF)
	var neck_y := ((J["neck"] as Vector3).y * 0.62 + mouth.y * 0.38) - 0.012
	var round := PackedVector3Array()
	round.resize(20)
	var far := PackedFloat32Array()
	far.resize(20)
	var mid := Vector2((J["neck"] as Vector3).x, (J["neck"] as Vector3).z)
	for i in _parts["pele"]["v"] as PackedInt32Array:
		var p := P[i]
		if absf(p.x) < 0.012 and p.y > mouth.y + 0.008 and p.y < eye_y and p.z > tip.z:
			tip = p
		if p.x > 0.036 and p.x < 0.046 and p.y > eye_y + 0.012 and p.y < eye_y + 0.024 and p.z > brow.z:
			brow = p
		if absf(p.y - neck_y) < 0.011 and absf(p.x) < 0.11:
			var d := Vector2(p.x, p.z) - mid
			var k := posmod(roundi(d.angle() / TAU * 20.0), 20)
			if d.length() > far[k] and d.length() < 0.1:
				far[k] = d.length()
	if "piercing_nariz" in acc and is_finite(tip.z):
		_ring(o, tip + Vector3(0.0105, -0.0035, -0.0095), 0.0042, 0.0006, Vector3(0.75, 0, 0.66), Vector3(0, 1, 0), metal, hb, TAU)
	if "septo" in acc and is_finite(tip.z):
		_ring(o, tip + Vector3(0, -0.0085, -0.0075), 0.0050, 0.0008, Vector3(1, 0, 0), Vector3(0, 1, 0), metal, hb, TAU)
	if "piercing_sobrancelha" in acc and is_finite(brow.z):
		for dy: float in [0.0045, -0.0045]:
			_blob(o, brow + Vector3(0, dy, 0.001), Vector3(0.0015, 0.0015, 0.0015), metal, HumanBuilder.M_METAL)
	if "piercing_labio" in acc:
		_ring(o, mouth + Vector3(0.011, -0.0085, 0.0035), 0.0046, 0.0007, Vector3(0, 0, 1), Vector3(0, 1, 0), metal, hb, TAU)
	if "gargantilha" in acc:
		var pts: Array = []
		for k in 21:
			var a := TAU * (k % 20) / 20.0
			var rad := maxf(far[k % 20], (far[(k + 19) % 20] + far[(k + 1) % 20]) * 0.5)
			if rad < 0.02:
				rad = 0.052
			pts.append(Vector3(mid.x + cos(a) * (rad + 0.0022), neck_y, mid.y + sin(a) * (rad + 0.0022)))
		for dy: float in [-0.0035, 0.0, 0.0035]:
			HumanBuilder._tube(o, pts.map(func(q: Vector3) -> Vector3: return q + Vector3(0, dy, 0)), 0.0022, Color("121216"), HumanBuilder.M_CLOTH, [[Bn.PESCOCO, 1.0]], 1.0, 5)


static func _ring(o: MO, c: Vector3, rad: float, thick: float, u: Vector3, v: Vector3, col: Color, bw: Array, arc: float) -> void:
	var pts: Array = []
	for k in 29:
		var a := arc * k / 28.0 + PI * 0.5
		pts.append(c + (u.normalized() * cos(a) + v.normalized() * sin(a)) * rad)
	HumanBuilder._tube(o, pts, thick, col, HumanBuilder.M_METAL, bw, 1.0, 6)


## Cada triângulo vira quatro (pontos médios compartilhados entre vizinhos).
static func _blob(o: MO, c: Vector3, r: Vector3, col: Color, mat: int) -> void:
	var rows := 9
	var segs := 18
	var base := o.verts.size()
	for a in rows + 1:
		var th := PI * a / rows
		for b in segs + 1:
			var ph := TAU * b / segs
			var n := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
			o.add(c + n * r, n, col, mat, Vector2(b / float(segs) * 0.3, a / float(rows) * 0.3), [[Bn.CABECA, 1.0]])
	for a in rows:
		for b in segs:
			var i0 := base + a * (segs + 1) + b
			var i1 := i0 + 1
			var i2 := i0 + segs + 1
			var i3 := i2 + 1
			o.tri(i0, i2, i1)
			o.tri(i1, i2, i3)


## Aro fechado com volume próprio. Mede a distância entre pupilas para
## acertar a ponte e apoia a haste atrás de cada orelha.
static func _glasses(o: MO, J: Dictionary, j: Dictionary, lk: Dictionary) -> void:
	var kind := str(lk.get("glasses", ""))
	if kind in ["", "nenhum"]:
		return
	var sun := kind == "sol"
	var col := Color("352821") if sun else Color("242936")
	if kind == "redondo":
		col = (lk.metal_col as Color).darkened(0.27)
	var metal: Color = lk.metal_col
	var hb := [[Bn.CABECA, 1.0]]
	var el: Vector3 = J["l-eye"]
	var er: Vector3 = J["r-eye"]
	var front := maxf(el.z, er.z) + 0.03
	var width := clampf(el.distance_to(er) * 0.395, 0.021, 0.027)
	var height := width * (0.8 if sun else 0.67)
	var radius := 0.0014 if sun else 0.0010
	var exponent := 0.76
	if kind == "quadrado":
		exponent = 0.45
		radius = 0.0015
		height = width * 0.73
	elif kind == "redondo":
		exponent = 1.0
		width *= 0.87
		height = width
		radius = 0.0007
	var bridge: Array = []
	for side: int in [1, -1]:
		var eye := el if side == 1 else er
		var center := Vector3(eye.x, eye.y - 0.003, front)
		var rim := []
		for k in 41:
			var a := TAU * float(k) / 40.0
			var x := signf(cos(a)) * pow(absf(cos(a)), exponent)
			var y := signf(sin(a)) * pow(absf(sin(a)), exponent)
			rim.append(center + Vector3(x * width, y * height, -0.002 * x * x))
		HumanBuilder._tube(o, rim, radius, col, M_METAL, hb, 1.0, 8)
		if sun:
			HumanBuilder._blob(o, center, Vector3(width, height, 0.002), Color("1e2736"), M_METAL, hb, 5, 16)
		bridge.append(center + Vector3(-side * width, 0.004, -0.002))
		var hinge := center + Vector3(side * width, 0.005, -0.002)
		var temple := eye + Vector3(side * 0.043, 0.007, -0.056) * float(j.H) / 1.7
		HumanBuilder._tube(o, [hinge, hinge + Vector3(side * 0.007, 0, -0.003), temple,
			temple + Vector3(0, -0.011, -0.018)], radius, col, M_METAL, hb, 1.25, 6)
		HumanBuilder._box(o, hinge, Vector3(0.0014, 0.0011, 0.0014), metal, M_METAL, hb)
	var peak := (bridge[0] as Vector3).lerp(bridge[1], 0.5) + Vector3(0, 0.003, 0.003)
	HumanBuilder._tube(o, [bridge[0], peak, bridge[1]], radius, col, M_METAL, hb)
