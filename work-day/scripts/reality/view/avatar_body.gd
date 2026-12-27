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
const Rig = preload("res://scripts/actors/body/rig.gd")
const MO = preload("res://scripts/actors/body/mesh_out.gd")
const Wear = preload("res://scripts/actors/body/wear.gd")
const Atelier = preload("res://scripts/reality/view/atelier.gd")
const Tailoring = preload("res://scripts/actors/body/tailoring.gd")
const Groom = preload("res://scripts/reality/view/avatar_groom.gd")
const Hair = preload("res://scripts/reality/view/avatar_hair.gd")
const DIR := "res://assets/humanos/makehuman/"

const M_SKIN := 0
const M_HAIR := 4
const M_EYE := 5
const M_METAL := 6
const M_SHORT_HAIR := 9
const M_NAIL := 12
const M_CURLS := 15
const M_SHOE := 16
const CUT := 512
const HAIR_EDGE := 1024

static var _ok := -1
static var _base := PackedVector3Array()
static var _bones := PackedInt32Array()
static var _weights := PackedFloat32Array()
static var _regions := PackedByteArray()
static var _visibility := PackedByteArray()
static var _parts: Dictionary = {}
static var _joints: Dictionary = {}
static var _vref: Dictionary = {}
static var _masks: Dictionary = {}
static var _lip_indices := PackedInt32Array()
static var _lower_lip := PackedFloat32Array()
static var _tindex: Dictionary = {}
static var _tbuf := PackedByteArray()
static var _tcache: Dictionary = {}
static var _cfg: Dictionary = {}
static var _lock := Mutex.new()
static var _cards: Dictionary = {}
static var _clothes: Dictionary = {}
static var _cloth_mats: Dictionary = {}
## Peça do jogo -> roupa modelada do MakeHuman [mulher, homem]; o resto continua casca feita aqui
const TOPS := {
	"blazer": ["male_elegantsuit01", "male_elegantsuit01"],
	"camiseta": ["female_casualsuit01", "male_casualsuit06"], "camiseta_longa": ["female_casualsuit01", "male_casualsuit02"],
	"baby_look": ["female_casualsuit02", "male_casualsuit04"], "cropped": ["female_casualsuit02", "male_casualsuit04"],
	"camisa_polo": ["female_casualsuit01", "male_casualsuit04"], "camisa": ["female_elegantsuit01", "male_casualsuit03"],
	"camisa_curta": ["female_elegantsuit01", "male_casualsuit03"], "farda": ["female_elegantsuit01", "male_casualsuit03"],
	"blusa_social": ["female_elegantsuit01", "male_casualsuit03"], "moletom": ["male_casualsuit05", "male_casualsuit05"],
}
const BOTTOMS := {
	"calca_jeans": ["female_casualsuit01", "male_casualsuit03"], "calca_social": ["male_elegantsuit01", "male_elegantsuit01"],
	"calca_moletom": ["female_casualsuit01", "male_casualsuit03"], "bermuda": ["female_casualsuit02", ""],
	"bermuda_jeans": ["female_casualsuit02", ""], "short": ["female_casualsuit02", ""],
	"short_jeans": ["female_casualsuit02", "female_casualsuit02"], "saia_social": ["female_elegantsuit01", "female_elegantsuit01"],
}
## Como a textura da peça entra: 0 só dobras e relevo (cor lisa), 0.5 com o desbotado do jeans,
## 1 terno (o escuro pega a cor, camisa e gravata ficam como são)
const DENIM := ["calca_jeans", "bermuda_jeans", "short_jeans"]
static var _skin_arr: Texture2DArray = null
static var _card_mats: Dictionary = {}
const SKIN_LAYERS := ["jovem_f", "jovem_m", "meia_f", "meia_m", "velho_f", "velho_m"]
## Penteado do jogo -> cartão de cabelo do MakeHuman (lista: escolhe pelo nome da pessoa)
const HAIR_CARDS := {
	"degrade": ["short02"], "risca_lateral": ["short04"], "ondulado": ["long01"],
	"franja": ["blunt_bob_franja"], "pixie": ["short03"], "tranca_lateral": ["braid01"],
	"curto": ["short02", "short01", "short04"], "social": ["short02"], "militar": ["short02"], "rente": ["short02"],
	"topete": ["short04", "hair_05"], "chanel": ["blunt_bob_franja"], "medio": ["bob_curvo", "bob_invertido", "blunt_bob"],
	"repicado": ["bob02"], "longo": ["long01"], "solto": ["long01"], "liso_longo": ["long01"], "comprido": ["long01"],
	"rabo": ["ponytail01"], "black": ["afro01"], "afro": ["afro01"], "cacheado": ["afro01"],
	"cacheado_curto": ["short01"], "baguncado": ["curto_baguncado"], "trancas": ["tranca_francesa"], "coque": ["coque_solto"],
}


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
	const VISIBILITY := "res://data/reality/visibilidade_mh.bin"
	if FileAccess.file_exists(VISIBILITY):
		_visibility = FileAccess.get_file_as_bytes(VISIBILITY)
	_parts = MhBody._parts
	_joints = MhBody._joints
	_vref = MhBody._vref
	_masks = MhBody._masks
	_lip_indices = MhBody._lip_indices
	_lower_lip = _lip_weights()
	_tindex = MhBody._tindex
	_tbuf = MhBody._tbuf
	_tcache = MhBody._tcache
	_lock = MhBody._lock
	_cfg = MhBody._cfg
	_cards = MhBody._cards
	_clothes = MhBody._clothes
	MhBody.skin_detail()
	_skin_arr = MhBody._skin_arr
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
		if gene == "pescoco": k *= 0.52
		if gene in ["queixo", "mandibula", "nariz_ponta", "macas"]:
			k *= 0.76
		if gene in ["macas", "bochechas", "nariz_ponta", "labios", "queixo_proj"]:
			k *= 1.0 - 0.23 * smoothstep(0.36, 1.0, absf(v))
		for pair in range(0, ts.size(), 2):
			var tn: String = ts[pair + (1 if v > 0.0 else 0)]
			out[tn] = float(out.get(tn, 0.0)) + k
	var extra: Dictionary = p.get("formas", {})
	for id: String in extra:
		var v := clampf(float(extra[id]), -1.3, 1.3)
		if id in ["assim_boca", "assim_nariz", "assim_olho", "assim_sobr"]:
			v *= 0.63 + 0.14 * smoothstep(0.5, 1.0, absf(v))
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


static func _contours(points: PackedVector3Array, joints: Dictionary, rig: Dictionary) -> void:
	var muscle := clampf(rig.b.get("musculo", 0.35), 0.0, 1.0)
	var fat := clampf(rig.b.get("gordura", 0.4), 0.0, 1.0)
	var relief := (0.2 + 1.26 * muscle) * (1.0 - 0.66 * fat)
	var definition := smoothstep(0.14, 0.94, muscle) * (1.0 - smoothstep(0.18, 0.77, fat))
	var volume := clampf(float(rig.b.get("busto", 0.0)), -1.0, 1.0)
	var fullness := clampf(float(rig.b.get("gluteo", 0.0)), -1.0, 1.0)
	var torso: Vector3 = joints["spine-1"]
	var shoulder: Vector3 = joints["l-shoulder"]
	var elbow: Vector3 = joints["l-elbow"]
	var hand: Vector3 = joints["l-hand"]
	var hip: Vector3 = joints["l-upper-leg"]
	var knee: Vector3 = joints["l-knee"]
	var heel: Vector3 = joints["l-ankle"]
	var h: float = rig.H
	for i in points.size():
		var p := points[i]
		if p.y > shoulder.y + 0.045 * h or p.y < heel.y + 0.025 * h: continue
		var r := _region_of(i)
		var side := signf(p.x)
		var mirror := Vector3(side, 1.0, 1.0)
		var q := p * mirror
		if r == 1 and q.y > hand.y:
			var upper := q.y >= elbow.y
			var a := shoulder if upper else elbow
			var b := elbow if upper else hand
			var u := clampf((a.y - q.y) / (a.y - b.y), 0.0, 1.0)
			var axis := a.lerp(b, u)
			var delta := Vector3(q.x - axis.x, 0, q.z - axis.z)
			var amount := 0.11 * exp(-pow((u - 0.54) / 0.21, 2)) if upper else 0.125 * exp(-pow((u - 0.29) / 0.21, 2))
			if upper:
				amount += 0.16 * exp(-pow((u - 0.12) / 0.15, 2)) * smoothstep(0.0, 0.14, u)
				amount += 0.08 * exp(-pow((u - 0.39) / 0.23, 2)) * smoothstep(0.0, 0.04, -delta.z)
			if upper:
				var front := smoothstep(-0.003, 0.036, delta.z)
				amount += 0.079 * definition * front * exp(-pow((u - 0.58) / 0.17, 2))
				amount -= 0.024 * definition * exp(-pow((u - 0.32) / 0.057, 2))
			q += delta * (amount * relief * smoothstep(0.0, 0.11, u) * (1.0 - smoothstep(0.74, 1.0, u)))
		elif r == 2 and q.y < hip.y:
			var thigh := q.y > knee.y
			var a := hip if thigh else knee
			var b := knee if thigh else heel
			var u := clampf((a.y - q.y) / (a.y - b.y), 0.0, 1.0)
			var axis := a.lerp(b, u)
			var radial := Vector3(q.x - axis.x, 0, q.z - axis.z)
			var size := 0.069 * exp(-pow((u - 0.55) / 0.26, 2)) if thigh else 0.126 * exp(-pow((u - 0.37) / 0.19, 2))
			var back := smoothstep(-0.03, 0.03, radial.z * (1.0 if thigh else -1.0))
			var inner := smoothstep(-0.032, 0.032, -radial.x)
			var center := lerpf(0.49, 0.76, inner) if thigh else lerpf(0.29, 0.41, inner)
			size += definition * back * 0.058 * exp(-pow((u - center) / 0.15, 2))
			q += radial * size * relief * (0.48 + back * 0.66) * smoothstep(0.0, 0.23, u) * (1.0 - smoothstep(0.72, 1.0, u))
		elif r == 0 and q.y < shoulder.y + 0.022 * h and q.y > hip.y:
			var u := (q.y - hip.y) / (shoulder.y - hip.y)
			var rib := exp(-pow((u - 0.69) / 0.21, 2))
			var waist := exp(-pow((u - 0.28) / 0.19, 2))
			q.x *= 1.0 + 0.046 * rib * relief + (fat - 0.41) * 0.12 * waist
			q.z += smoothstep(0.0, 0.064, q.z - torso.z) * waist * (fat - 0.25) * 0.018
			var ridge := (q.y - shoulder.y + 0.026 - 0.15 * q.x) / 0.009
			q.z += 0.0038 * relief * exp(-ridge * ridge) * smoothstep(0.012, 0.058, q.x) * (1.0 - smoothstep(0.104, 0.165, q.x)) * smoothstep(0.0, 0.057, q.z - torso.z)
			var dorsal := smoothstep(0.02, 0.078, torso.z - q.z)
			var lats := exp(-pow((q.x / h - 0.046 - u * 0.023) / 0.024, 2) - pow((u - 0.64) / 0.22, 2))
			var back_line := exp(-pow((q.x / h - 0.014) / 0.011, 2) - pow((u - 0.45) / 0.37, 2))
			q.z -= h * definition * dorsal * (0.0056 * lats + 0.0032 * back_line)
			var ventral := smoothstep(0.02, 0.083, q.z - torso.z)
			var core := exp(-pow((q.x / h - 0.021) / 0.018, 2))
			var line := exp(-pow(q.x / (0.005 * h), 2))
			var rows := exp(-pow((u - 0.32) / 0.075, 2)) + exp(-pow((u - 0.47) / 0.07, 2)) + exp(-pow((u - 0.6) / 0.063, 2))
			var flank := exp(-pow((q.x / h - 0.05 - u * 0.023) / 0.013, 2) - pow((u - 0.45) / 0.25, 2))
			q.z += h * definition * ventral * (0.0046 * rows * (core - 0.17 * line) + 0.0032 * flank)
			var chest := exp(-pow((q.x / h - 0.043) / 0.037, 2) - pow((u - 0.749) / 0.132, 2)) * ventral
			if float(rig.fem) > 0.5:
				q.y -= chest * h * (0.0048 + 0.003 * volume + 0.002 * fat)
				q.z += chest * h * clampf((0.74 - u) * 0.062, -0.005, 0.005)
			else:
				q.z += h * definition * chest * 0.008
		if r in [0, 2] and q.z < hip.z:
			var mass := exp(-pow((q.x - hip.x) / (h * 0.047), 2) - pow((q.y - hip.y - 0.007 * h) / (h * 0.056), 2))
			mass *= smoothstep(0.0, 0.029 * h, q.x) * smoothstep(0.01, 0.06, hip.z - q.z)
			q.z -= mass * h * (0.006 + 0.005 * fullness + 0.004 * muscle)
			q.y += mass * h * (0.003 * muscle - 0.003 * fat)
		points[i] = q * mirror


static func _suit_pressure(points: PackedVector3Array, joints: Dictionary, h: float) -> void:
	var shoulder: Vector3 = joints["l-shoulder"]
	var skin: Dictionary = _parts.pele
	var ids: PackedInt32Array = skin.v
	var tris: PackedInt32Array = skin.tri
	var ring := {}
	for i in ids:
		var p := points[i]
		if p.y < shoulder.y - 0.165 * h or p.y > shoulder.y - 0.015 * h: continue
		if p.z < shoulder.z + 0.033 * h or absf(p.x) > 0.087 * h or _region_of(i) != 0: continue
		ring[i] = PackedInt32Array()
	for i in range(0, tris.size(), 3):
		var a := ids[tris[i]]
		var b := ids[tris[i + 1]]
		var c := ids[tris[i + 2]]
		if ring.has(a): ring[a].append(b)
		if ring.has(b): ring[b].append(c)
		if ring.has(c): ring[c].append(a)
	for step in 5:
		var base := points.duplicate()
		for i: int in ring:
			var around: PackedInt32Array = ring[i]
			if around.is_empty(): continue
			var p := base[i]
			var front := smoothstep(0.033 * h, 0.068 * h, p.z - shoulder.z)
			var z := 0.0
			for j in around: z += base[j].z
			points[i].z = lerpf(p.z, z / around.size(), 0.76 * front)


static func _landmarks(P: PackedVector3Array, J: Dictionary, rig: Dictionary, extra: Dictionary) -> void:
	var center: Vector3 = J.eye_center
	var half := clampf(absf(J["l-eye"].x), 0.026, 0.039)
	var scale := half / 0.032
	var mouth: Vector3 = J.mouth_c
	var neck: Vector3 = J.neck
	var f: Dictionary = rig.f
	var fat := clampf(rig.wt, 0.0, 1.0)
	var muscle := clampf(rig.mu, 0.0, 1.0)
	var angle := tanh(0.91 * float(f.mandibula) + 0.5 * extra.get("maxilar_ang", 0.0))
	var height := tanh(0.93 * float(f.rosto_comp) + 0.52 * extra.get("queixo_comp", 0.0))
	var chin := tanh(0.72 * float(f.queixo) - 0.48 * extra.get("queixo_ponta", 0.0))
	var cheek := tanh(0.78 * float(f.macas) + 0.39 * float(f.bochechas))
	var nasal := tanh(0.71 * float(f.nariz_larg) + 0.69 * extra.get("narina_larg", 0.0))
	var bridge := tanh(0.76 * float(f.nariz_ponte) + 0.57 * extra.get("nariz_dorso", 0.0))
	var tip := tanh(0.49 * float(f.nariz_ponta) + 0.78 * extra.get("nariz_proj", 0.0))
	var up := tanh(0.92 * extra.get("nariz_emp", 0.0) - 0.46 * float(f.nariz_comp))
	var shift := tanh(0.96 * extra.get("assim_nariz", 0.0))
	var skew := tanh(0.82 * extra.get("assim_boca", 0.0) - 0.45 * extra.get("assim_nariz", 0.0))
	var opening := tanh(0.84 * extra.get("olho_abert", 0.0) + 0.62 * float(f.olhos_tam))
	var slope := tanh(1.06 * float(f.olhos_incl) - 0.48 * extra.get("olho_interno", 0.0))
	var deep := tanh(0.87 * float(f.olhos_fundo) + 0.38 * float(f.sobrancelha_osso))
	var unequal := tanh(1.02 * extra.get("assim_olho", 0.0))
	var span := tanh(0.81 * float(f.olhos_dist))
	var cervical := tanh(0.74 * extra.get("pescoco_gros", 0.0) + 0.41 * muscle + 0.42 * fat)
	var neck_band := maxf(0.063, mouth.y - neck.y)
	var vertical := clampf(center.y - mouth.y, 0.051, 0.08)
	var ids: PackedInt32Array = _parts.pele.v
	var done := PackedByteArray()
	done.resize(P.size())
	for i in ids:
		if done[i]: continue
		done[i] = 1
		var pt := P[i]
		var d := (pt - center) / scale
		if d.y > 0.077 or pt.y < neck.y - 0.034 or absf(d.x) > 0.096: continue
		var x := absf(d.x)
		var side := signf(d.x)
		var move := Vector3.ZERO
		var t := (pt.y - neck.y) / neck_band
		if t < 0.97:
			var fade := smoothstep(-0.017, 0.017, pt.y - neck.y) * (1.0 - smoothstep(0.32, 0.97, t))
			var radial := (pt - neck) * Vector3(1, 0, 1)
			var girth := fade * (1.0 - smoothstep(0.065, 0.094, radial.length()))
			var tendon := exp(-pow((x - 0.015 - 0.032 * t) / 0.009, 2)) * smoothstep(-0.009, 0.033, radial.z)
			move += radial.normalized() * girth * (0.0018 + 0.0048 * cervical + 0.0026 * tendon)
			move.x += side * 0.0045 * girth * (1.0 - t)
		if d.z > -0.085 and d.y > -0.151:
			var front := smoothstep(-0.065, 0.001, d.z)
			var outer := smoothstep(0.01, 0.051, x) * (1.0 - smoothstep(0.057, 0.081, x))
			var q := (pt - mouth) / scale
			var cheek_mask := exp(-pow((d.y + 0.031) / 0.027, 2))
			var side_jaw := exp(-pow((q.y + 0.013) / 0.034, 2)) * smoothstep(-0.083, -0.021, d.z)
			var lower := smoothstep(0.004, 0.032, -q.y) * front
			var broad := exp(-pow(x / 0.042, 2))
			move.x += outer * side * (0.0046 * cheek * cheek_mask + 0.0056 * angle * side_jaw)
			move.x += lower * (d.x * 0.16 * chin * broad + 0.0033 * skew)
			move.y -= lower * (0.008 * height + 0.0018 * skew * side) * broad
			move.z += lower * broad * 0.0038 * float(f.queixo_proj)
			var nose_y := (center.y - pt.y) / vertical
			if x < 0.031 and nose_y > -0.43 and nose_y < 0.88:
				var dorsum := exp(-pow(x / 0.0086, 2) - pow((nose_y - 0.17) / 0.3, 2))
				var apex := exp(-pow(x / 0.012, 2) - pow((nose_y - 0.49) / 0.21, 2))
				var wings := exp(-pow((x - 0.014) / 0.009, 2) - pow((nose_y - 0.58) / 0.142, 2))
				move.x += front * (0.0028 * side * nasal * wings + 0.0029 * shift * (apex + 0.42 * dorsum))
				move.z += front * (0.0038 * bridge * dorsum + 0.0045 * tip * apex)
				move.y += front * (0.0039 * up * apex + 0.0014 * shift * wings * side)
			var dx := x - 0.032
			var orbit := exp(-pow(dx / 0.021, 2) - pow(d.y / 0.016, 2)) * front
			var lid := exp(-pow(dx / 0.017, 2) - pow(d.y / 0.009, 2)) * front
			move.x += side * 0.0025 * span * orbit
			move.y += orbit * (dx * 0.21 * slope + side * 0.0013 * unequal) + lid * d.y * 0.27 * opening
			move.z -= 0.0025 * deep * orbit
		P[i] += scale * move.limit_length(0.0095)
	for side: int in [1, -1]:
		var key := "l-eye" if side == 1 else "r-eye"
		var delta := Vector3(0.0025 * span * side, 0.0013 * unequal * side, -0.0025 * deep) * scale
		J[key] += delta
		var vertices: PackedInt32Array = _parts["olho_e" if side == 1 else "olho_d"].v
		for idx in vertices:
			if not done[idx]:
				P[idx] += delta
				done[idx] = 1
	J.eye_center = (J["l-eye"] + J["r-eye"]) * 0.5


static func _facial_surface(P: PackedVector3Array, J: Dictionary) -> void:
	var ids: PackedInt32Array = _parts.pele.v
	var tri: PackedInt32Array = _parts.pele.tri
	var center: Vector3 = J.eye_center
	var mouth: Vector3 = J.mouth_c
	var sums := PackedVector3Array()
	var counts := PackedInt32Array()
	sums.resize(P.size())
	counts.resize(P.size())
	for t in range(0, tri.size(), 3):
		var a := ids[tri[t]]
		if P[a].y < center.y - 0.157 or P[a].y > center.y + 0.069: continue
		var b := ids[tri[t + 1]]
		var c := ids[tri[t + 2]]
		sums[a] += P[b] + P[c]
		sums[b] += P[c] + P[a]
		sums[c] += P[b] + P[a]
		counts[a] += 2
		counts[b] += 2
		counts[c] += 2
	for i in ids:
		if counts[i] < 4: continue
		var d := P[i] - center
		if d.z < -0.073: continue
		var x := absf(d.x)
		var jaw := smoothstep(0.027, 0.049, x) * (1.0 - smoothstep(0.056, 0.073, x))
		jaw *= smoothstep(0.009, 0.032, -d.y) * (1.0 - smoothstep(0.088, 0.133, -d.y))
		var chin := smoothstep(0.009, 0.023, mouth.y - P[i].y) * smoothstep(-0.041, 0.016, d.z)
		var tip := smoothstep(0.014, 0.033, d.z) * (1.0 - smoothstep(0.013, 0.022, x))
		var strength := maxf(0.62 * jaw, maxf(0.44 * chin, 0.34 * tip))
		if strength > 0.002:
			var shift := (sums[i] / counts[i] - P[i]).limit_length(0.0035)
			P[i] += shift * strength
		counts[i] = 0


static func _face_planes(P: PackedVector3Array, J: Dictionary, features: Dictionary, j: Dictionary) -> void:
	var zygoma := float(features.get("relevo_maca", 0.0))
	var sulcus := float(features.get("sulco", 0.0))
	var jaw := float(features.get("arco_mandibula", 0.0))
	var chin := float(features.get("fenda_queixo", 0.0))
	var center: Vector3 = J.eye_center
	var mouth: Vector3 = J.mouth_c
	var half := maxf(0.025, absf(float(J["l-eye"].x)))
	var aging := smoothstep(44.0, 80.0, float(j.age))
	var fat := float(j.wt)
	for i in P.size():
		var d := P[i] - center
		if d.y > -0.008 or d.y < -0.147 or d.z < -0.065 or _region_of(i) != 3: continue
		var x := absf(d.x)
		var cheek := exp(-pow((x - 1.31 * half) / 0.022, 2) - pow((d.y + 0.028) / 0.021, 2))
		var angle := exp(-pow((x - 1.59 * half) / 0.02, 2) - pow((d.y + 0.078) / 0.027, 2))
		var smile := P[i] - mouth
		var fold_x := x - float(J.mouth_width) * 0.97 + smile.y * 0.49
		var fold := exp(-pow(fold_x / 0.0085, 2) - pow((smile.y - 0.017) / 0.013, 2))
		var pit := exp(-pow(x / 0.0046, 2) - pow((smile.y + 0.024) / 0.006, 2))
		var front := smoothstep(-0.04, 0.003, d.z) * smoothstep(0.008, 0.018, -d.y)
		var tissue := (fat - 0.32) * 0.004 + 0.0011
		var lip := exp(-pow(x / (float(J.mouth_width) * 0.89), 4) - pow(smile.y / 0.018, 2))
		P[i].y -= smile.y * 0.13 * lip * front
		P[i].z -= 0.00155 * lip * front
		P[i].x += signf(d.x) * ((jaw * 0.0034 + 0.0015 * fat) * angle + cheek * 0.0023 * zygoma * front)
		P[i].z += front * (cheek * (zygoma * 0.005 + tissue) - fold * (0.00042 + 0.00096 * aging + 0.0011 * sulcus) - pit * chin * 0.0028)
		P[i].y -= aging * (cheek * 0.0028 + angle * 0.0018) * front


# ------------------------------------------------------------------ montagem

## Mesma saída do HumanBuilder.build_arrays: superfícies (pele numa, roupa e cabelo na outra), j e face.
static func build_arrays(p: Dictionary) -> Dictionary:
	var j := Rig.proportions(p)
	var lk := HumanBuilder._look(p, j)
	j["condicionamento"] = clampf(float(p.get("condicionamento", p.get("musculo", 0.4))), 0.0, 1.0)
	j["jeito"] = (p.get("jeito", {}) as Dictionary).duplicate() if p.get("jeito") is Dictionary else {}
	var fx := Hair.resolve(p)
	lk["hair_style"] = fx["base"]
	lk["fx"] = fx
	if str(p.get("olhos_cor2", "")) != "":
		lk["eye_col2"] = HumanBuilder._c(p["olhos_cor2"])
	var eyes: Dictionary = p.get("rosto", {})
	lk.eye_marks = Color(clampf(float(eyes.get("iris_raio", 0.5)), 0.0, 1.0),
			clampf(float(eyes.get("iris_anel", 0.5)), 0.0, 1.0), clampf(float(eyes.get("iris_dourado", 0.4)), 0.0, 1.0))
	lk.eye_optics = Color(clampf(float(eyes.get("pupila", 0.44)), 0.0, 1.0),
		clampf(float(eyes.get("esclera", 0.5)), 0.0, 1.0), clampf(float(eyes.get("reflexo_ocular", 0.54)), 0.0, 1.0))
	var dermis: Dictionary = p.get("pele_det", {})
	lk.pore_mark = clampf(float(dermis.get("poros", 0.5)), 0.0, 1.0)
	lk.transmission = clampf(float(dermis.get("translucidez", 0.5)), 0.0, 1.0)
	lk.temperature = clampf(float(dermis.get("subtom", 0.5)), 0.0, 1.0)
	lk["beard_density"] = clampf(float(p.get("barba_densidade", 0.5)), 0.0, 1.0)
	lk["beard_len"] = float(p.get("barba_comp", 0.0))
	lk["band_col"] = HumanBuilder._c(p.get("cor_elastico", "#17171a"))
	var make: Dictionary = p.get("make", {})
	var skin_tone: Color = lk.skin
	var depth := smoothstep(0.08, 0.6, skin_tone.get_luminance())
	var lip_tone := skin_tone * Color(1.02 - 0.1 * depth, 0.76, 0.82)
	lip_tone.b += 0.018
	if "batom" in p.get("acessorios", []):
		lip_tone = lip_tone.lerp(lk.lips, 0.43)
	if str(make.get("batom", "")) != "":
		lip_tone = lip_tone.lerp(HumanBuilder._c(make.batom), 0.78)
	lk.lips = lip_tone
	var fit := HumanBuilder._outfit(p, j, lk)
	if p.get("atelie") is Dictionary:
		Atelier.size_shell(fit, p.atelie, str(p.get("calca", "")))
	if fit.bottom.has("cava") and p.has("cava"):
		fit.bottom = fit.bottom.duplicate()
		fit.bottom.cava = clampf(float(p.cava), 0.0, 1.0)
	if p.get("_sculpt", false) and int(p.get("idade", 0)) >= 22:
		fit["shoe"] = {"forma": ""}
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
	var shoulder_y := (_joint(P, "l-shoulder").y + _joint(P, "r-shoulder").y) * 0.5
	var eye_y := (_joint(P, "l-eye").y + _joint(P, "r-eye").y) * 0.5
	var long_neck := maxf(0.0, (eye_y - shoulder_y) - (hi - lo) * 0.128)
	if long_neck > 0.0001:
		var reduction := minf((hi - lo) * 0.017, long_neck * 0.65)
		var start := shoulder_y + 0.012 * (hi - lo)
		var end := eye_y - 0.061 * (hi - lo)
		for i in P.size():
			if P[i].y > start: P[i].y -= reduction * smoothstep(start, end, P[i].y)
		hi -= reduction
	var k := H / maxf(hi - lo, 0.1)
	var pelvis := _joint(P, "pelvis")
	var shift := Vector3(-pelvis.x, -lo, -pelvis.z)
	for i in P.size():
		P[i] = (P[i] + shift) * k
	var J := {}
	for name: String in _joints:
		J[name] = _joint(P, name)
	_repose(P, J)
	_contours(P, J, j)
	if fit.top.get("tecido", "") == "elastano":
		_suit_pressure(P, J, H)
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
	_landmarks(P, J, j, p.get("formas", {}))
	_face_planes(P, J, eyes, j)
	_facial_surface(P, J)
	J.brow_arc = float(eyes.get("arco_sobrancelha", 0.0))
	J.brow_tilt = float(eyes.get("inclinacao_sobrancelha", 0.0))
	J["brow_width"] = float(j.f.get("sobrancelha_grossa", 0.0))
	J["hair_style"] = lk.hair_style
	J["hair_fx"] = fx
	j["cabelo_fx"] = fx
	J["streaks"] = lk.streaks if str(fx["tinta"]) == "luzes" else lk.hair
	J["tint2"] = lk.streaks
	J["skin_tone"] = lk.skin
	J["part_side"] = 1.0 if int(lk.badge_code) % 2 else -1.0
	var g := _skeleton(J, P)
	_fill_j(j, J, g, P)
	# normais por vértice do MakeHuman (as costuras de UV não quebram a normal)
	var N := _normals(P, ["pele"])
	_blend_planes(P, N, J)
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
	J["ossos"] = g
	var garments := {}
	var tailoring: Dictionary = p.get("atelie", {}) if p.get("atelie") is Dictionary else {}
	var waist := -INF
	for entry: Dictionary in plan:
		if entry.slot == "bottom":
			var trousers := _modeled_piece(P, J, entry, fit)
			garments.bottom = trousers
			var cut: Dictionary = tailoring if p.calca in Atelier.BOTTOM else {}
			Atelier.adjust(trousers, cut, j, g, false)
			Tailoring.finish_bottom(trousers, j, lk.bottom_style)
			Atelier.finish(trousers, cut, j, false, bool(lk.bottom_style.pattern))
			waist = Tailoring.waist_height(trousers, j)
			if is_finite(waist) and (not fit_shell.top.is_empty() or p.get("blusa", "") == "cropped"):
				entry.cover_limit = waist - 0.009 * H
				cover.waist_seam = waist
	cover["hide_base"] = _hidden_base(P, j, plan)
	var beard_detail := _skin(ob, P, N, j, lk, cover, J)
	var skin_count := ob.idx.size()
	_eyes(ob, P, J, lk)
	_mouth_parts(ob, P, J.mouth_c)
	var NT := _normals(P, ["justa"])
	cover.surface_normals = N
	cover.eye = J.eye_center
	_garments(ow, P, NT, J, j, lk, fit_shell, cover)
	if fit_shell.shoe.get("forma", "") == "salto":
		_raise_heels(ob, ow, g, j, fit_shell.shoe, lk.shoe_col)
	_skirt(ow, P, j, lk, fit_shell)
	_hair(ow, ob, P, N, J, j, lk)
	if J.has("scalp"):
		Hair.grow(ow, J["scalp"], fx, lk, J)
		Hair.headwear(ow, J["scalp"], fx, HumanBuilder._c(p.get("cor_cabeca", "#1c1c22")), HumanBuilder._c(p.get("cor_cabeca2", "#d8d2c4")), H)
	_glasses(ow, J, j, lk)
	_accessories(ow, P, NT, J, j, lk, fit, g, not plan.is_empty() and (plan[0] as Dictionary)["slot"] == "top")
	if (fit.top.get("para_dentro", false) or cover.has("waist_seam")) and is_finite(waist):
		Tailoring.waistband(ow, garments.bottom, waist, H, lk)
	for entry: Dictionary in plan:
		if entry.slot == "bottom":
			continue
		if entry.has("tuck") and fit.top.get("para_dentro", false) and is_finite(waist):
			entry.tuck = waist
		var garment := _modeled_piece(P, J, entry, fit)
		garments[entry.slot] = garment
		if entry.slot == "top":
			var cut: Dictionary = tailoring if p.blusa in Atelier.TOP else {}
			Atelier.adjust(garment, cut, j, g, true)
			Tailoring.finish_top(ow, garment, j, J.neck, fit.top, lk, g)
			Atelier.finish(garment, cut, j, true, bool(lk.top_style.pattern))
		elif entry.slot == "shoe":
			Atelier.outsole(garment, tailoring, g, fit.shoe.get("forma", "") == "tenis")
	Atelier.measure(garments, j)
	ob.normals_from_tris()
	ow.normals_from_tris()
	var arr := ob.to_arrays()
	var skin_lods := _lods(arr)
	j["fios_barba"] = 0
	# Na visão do escritório basta o material da barba. Fios só na
	# malha cheia evita preservar centenas de ilhas no simplificador.
	if not beard_detail.is_empty():
		arr.clear()
		if beard_detail.growth > 0.001:
			preload("res://scripts/actors/body/facial_hair.gd").grow(ob, beard_detail.triangles, J.mouth_c, lk.beard_col, beard_detail.growth, int(lk.badge_code), true, float(p.get("idade", 30)))
		j.fios_barba = Hair.beard_fibers(ob, beard_detail, J.mouth_c, lk, float(j.age))
	var middle: PackedInt32Array = ob.idx
	if j.fios_barba > 0:
		middle = ob.idx.slice(0, ob.idx.size() - 3 * int(j.fios_barba))
	var close := preload("res://scripts/reality/view/close_mesh.gd")
	arr.clear()
	j["detail_vertices"] = close.refine(ob, skin_count, float(J.eye_center.y) - H * 0.085)
	arr = ob.to_arrays()
	var gate := 0.0028
	for level: float in skin_lods.keys():
		if level <= gate: skin_lods.erase(level)
	skin_lods[gate] = middle
	var surfaces: Array = [{"arrays": arr, "lods": skin_lods, "wear": false}]
	if ow.verts.size() > 0:
		var arr2 := ow.to_arrays()
		surfaces.append({"arrays": arr2, "lods": _lods(arr2), "wear": true})
	for g3: Dictionary in plan:
		var og: MO = garments[g3.slot]
		if og.verts.size() > 0:
			var cloth_arrays := og.to_arrays()
			surfaces.append({"arrays": cloth_arrays, "lods": _lods(cloth_arrays), "wear": true, "card": "roupa:" + str(g3["outfit"])})
	var fly := MO.new()
	j["guide_vertices"] = Groom.new().dress(fly, J, lk)
	for cd: Array in _card_list(p, lk):
		var oc := MO.new()
		_card(oc, P, J, str(cd[0]), cd[1], cd.size() > 2 and bool(cd[2]))
		if oc.verts.size() > 0:
			var hair_lods := {}
			if cd[0] != "cilios" and not str(cd[0]).begins_with("sobrancelha") and str(fx["chapeu"]) == "":
				Hair.surface_strands(fly, oc, J, int(lk.badge_code))
				if oc.idx.size() < 12000:
					var original := oc.idx
					var base := oc.verts.size()
					var below := -0.29 if J.hair_style in Groom.LONG else 0.036
					if close.refine(oc, original.size(), float(J.eye_center.y) + below) > 0:
						for i in range(base, oc.verts.size()):
							var d := oc.verts[i] - (J.head as Vector3)
							oc.uvs[i] = Vector2(atan2(d.x, d.z) * 0.1, oc.verts[i].y - J.eye_center.y)
						hair_lods[0.0014] = original
			surfaces.append({"arrays": oc.to_arrays(), "lods": hair_lods, "wear": true, "card": cd[0]})
	if fly.verts.size() > 0:
		surfaces.append({"arrays": fly.to_arrays(), "lods": {0.0012: fly.lod1, 0.0036: fly.lod2}, "wear": true, "card": "fios"})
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
	return {"surfaces": surfaces, "j": j, "face": face, "bones": g, "extra_bones": _loose_hair(surfaces, J, g)}


## Debaixo do chapéu o cabelo achata: nada atravessa a copa.
static func _press_hair(surfaces: Array, s: Object) -> void:
	var room: Vector3 = (s.r + Vector3.ONE * 0.012) * 0.93
	for sf: Dictionary in surfaces:
		var card := str(sf.get("card", ""))
		if not sf["wear"] or card.begins_with("roupa"):
			continue
		var arr: Array = sf["arrays"]
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		for i in vs.size():
			var d: Vector3 = vs[i] - s.c
			if d.y < 0.004:
				continue
			if card == "":
				var m := int(uv[i].x + 0.5)
				if m != M_HAIR and m != M_CURLS and m != 9:
					continue
			var e := d / room
			if e.length() > 1.0:
				vs[i] = s.c + d.lerp(e.normalized() * room, smoothstep(0.004, 0.030, d.y))
		arr[Mesh.ARRAY_VERTEX] = vs
		sf["arrays"] = arr


## Cabelo que cai abaixo da orelha ganha três ossos soltos (atrás, esquerda, direita), com peso que cresce
## até a ponta. O animador balança esses ossos como pêndulos (ver AvatarAnimator.hair_step).
static func _loose_hair(surfaces: Array, J: Dictionary, g: Array) -> Array:
	var eye: Vector3 = J.eye_center
	var head: Vector3 = g[Bn.CABECA]
	var from := eye.y - 0.018
	var first := Bn.TOTAL
	var moved := false
	for sf: Dictionary in surfaces:
		var card := str(sf.get("card", ""))
		if not sf.wear or card.begins_with("roupa") or card == "cilios" or card.begins_with("sobrancelha"):
			continue
		var arr: Array = sf.arrays
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		var bs: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var ws: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var line: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM0]
		for i in vs.size():
			var v := vs[i]
			if card == "":
				var m := int(uv[i].x + 0.5)
				if m != M_HAIR and m != M_CURLS: continue
			var depth := from - v.y
			var off := i * 4
			if depth < 0.024:
				if card != "fios": continue
				var movement := smoothstep(0.05, 0.68, line[off + 1]) * (1.0 - smoothstep(-0.026, 0.024, depth))
				movement *= 0.39 + 0.21 * line[off + 2]
				if movement < 0.001: continue
				var left := smoothstep(-0.018, 0.018, v.x)
				bs[off] = Bn.CABECA
				bs[off + 1] = first + 6
				bs[off + 2] = first + 7
				ws[off] = 1.0 - movement
				ws[off + 1] = movement * left
				ws[off + 2] = movement * (1.0 - left)
				ws[off + 3] = 0.0
			else:
				var side := 1 if v.x > 0.0 else 2
				var lateral := smoothstep(0.008, 0.066, absf(v.x))
				var blend := smoothstep(0.023, 0.125, depth)
				var tail := smoothstep(0.125, 0.252, depth)
				bs[off] = Bn.CABECA if depth < 0.125 else first + 3
				bs[off + 1] = first
				bs[off + 2] = first + side
				bs[off + 3] = first + 3 + side
				ws[off] = 1.0 - blend + tail * (1.0 - lateral)
				ws[off + 1] = blend * (1.0 - lateral) * (1.0 - tail)
				ws[off + 2] = blend * lateral * (1.0 - tail)
				ws[off + 3] = lateral * tail
			moved = true
		arr[Mesh.ARRAY_BONES] = bs
		arr[Mesh.ARRAY_WEIGHTS] = ws
		sf.arrays = arr
	if not moved: return []
	var out := []
	var pivots := [Vector3(0.0, from, head.z - 0.055), Vector3(0.068, from, head.z + 0.005), Vector3(-0.068, from, head.z + 0.005)]
	for part: String in ["mecha_", "ponta_"]:
		for i in 3:
			var pos: Vector3 = pivots[i]
			if part == "ponta_": pos.y -= 0.106
			out.append({"nome": part + ["t", "e", "d"][i], "pai": Bn.CABECA, "pos": pos})
	for side: int in [1, -1]:
		out.append({"nome": "franja_e" if side > 0 else "franja_d", "pai": Bn.CABECA, "pos": eye + Vector3(0.035 * side, 0.063, -0.053)})
	return out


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


static func _image(path: String) -> Image:
	if not ResourceLoader.exists(path):
		return null
	var t: Texture2D = load(path)
	var img: Image = t.get_image() if t != null else null
	if img == null or img.is_empty():
		return null
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	img.generate_mipmaps()
	return img


## Material de um cartão (cabelo, sobrancelha, cílios), um por textura, compartilhado.
static func card_material(name: String) -> ShaderMaterial:
	if name.begins_with("roupa:"):
		return cloth_material(name.substr(6))
	if not _card_mats.has(name):
		var m := ShaderMaterial.new()
		if name == "fios":
			m.shader = load("res://assets/shaders/reality_locks.gdshader")
			_card_mats[name] = m
			return m
		m.shader = load("res://assets/shaders/character_cards.gdshader")
		m.set_shader_parameter("studio", true)
		var img := _image(DIR + "cartao_%s.png" % name)
		if img != null:
			m.set_shader_parameter("tex", ImageTexture.create_from_image(img))
		if name == "cilios":
			m.set_shader_parameter("alpha_cut", 0.66)
			m.set_shader_parameter("aniso", 0.0)
		elif name.begins_with("sobrancelha"):
			m.set_shader_parameter("alpha_cut", 0.34)
			m.set_shader_parameter("aniso", 0.2)
			m.set_shader_parameter("base_spec", 0.2)
		else:
			# cabelo: corte mais alto (mechas mais finas) e as pontas numa segunda passada macia
			m.set_shader_parameter("alpha_cut", 0.45)
			var soft := ShaderMaterial.new()
			soft.shader = load("res://assets/shaders/character_cards_soft.gdshader")
			soft.set_shader_parameter("studio", true)
			soft.set_shader_parameter("tex", m.get_shader_parameter("tex"))
			soft.set_shader_parameter("alpha_cut", 0.45)
			var curly := name == "afro01"
			for material: ShaderMaterial in [m, soft]:
				material.set_shader_parameter("is_hair", true)
				material.set_shader_parameter("base_rough", 0.79 if curly else 0.645)
				material.set_shader_parameter("aniso", 0.18 if curly else 0.41)
				material.set_shader_parameter("base_spec", 0.135 if curly else 0.205)
				material.set_shader_parameter("strand_map", HumanBuilder._tex_cache.get("cachos" if curly else "cabelo"))
			m.next_pass = soft
		_card_mats[name] = m
	return _card_mats[name]


## Roupas modeladas desta pessoa: [{slot, outfit, parts, col, mode}]. A parte de cima e a de baixo
## podem vir de roupas diferentes (cada roupa do MakeHuman tem as duas como malhas separadas).
static func _garment_plan(p: Dictionary, fit: Dictionary, lk: Dictionary) -> Array:
	var out: Array = []
	if _clothes.is_empty() or not bool(_cfg.get("roupas_modeladas", true)):
		return out
	var si := 1 if str(p.get("sexo", "f")) == "m" else 0
	var top_id := str(p.get("blusa", "camiseta"))
	var bot_id := str(p.get("calca", "calca_jeans"))
	if bot_id in Atelier.SHORTS and p.get("atelie") is Dictionary and p.atelie.has("comprimento"):
		bot_id = "calca_jeans" if bot_id.ends_with("jeans") else "calca_moletom"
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
			g.ombro = j.shoulder
			g.largura = j.sh_x
			if not fit.bottom.is_empty() and (tucked or fit.bottom.has("saia") or not BOTTOMS.has(bot_id)):
				g.tuck = lerpf(crotch, float(j.waist), float(fit.bottom.get("cos", 1.9)) / 2.35)
			# A camisa curta compartilha a malha comprida. O corte entre ombro e
			# cotovelo acompanha a altura e a proporção dos braços de cada pessoa.
			if top_id in ["camisa_curta", "farda"]:
				g.sleeve = lerpf(float(j.shoulder), float(j.elbow), float(fit.top.manga) / 4.0)
		if g.slot == "bottom" and not tucked and not fit.top.is_empty():
			g.pull = [waist - 0.12, waist + 0.15, 0.7]
		Atelier.cut_at(g, p, j)
	return out


static func _modeled_piece(P: PackedVector3Array, J: Dictionary, piece: Dictionary, fit: Dictionary) -> MO:
	var out := MO.new()
	_proxy(out, P, J, _clothes[piece.outfit], piece.col, piece.parts, float(piece.mode), false,
		piece, Wear.fabric(fit[piece.slot]))
	if piece.has("hem"):
		for i in out.verts.size():
			out.uvs[i].y = out.verts[i].y - float(piece.hem) - 1.0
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
		var limit: float = g.get("cover_limit", waist + 0.05)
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
						ok = y > maxf(waist - 0.05, float(g.get("hem", -INF)) + 0.035)
				"bottom":
					ok = _regions[vi] != 1 and y < limit and y > maxf(ank - 0.02, float(g.get("hem", -INF)) + 0.035)
				"shoe":
					ok = y < ank + 0.12
			if ok:
				hb[vi] = 1
	return hb


## Material de uma roupa modelada (textura cinza de dobras e relevo, cor do personagem).
static func cloth_material(outfit: String) -> ShaderMaterial:
	if not _cloth_mats.has(outfit):
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/character_cloth.gdshader")
		m.set_shader_parameter("tex_trama", load("res://assets/reality/atelie/trama.png"))
		m.set_shader_parameter("studio", true)
		# Reutiliza o detalhe em mipmaps das cascas do corpo procedural.
		for weave: String in ["malha", "tecido", "jeans", "couro"]:
			if HumanBuilder._tex_cache.has(weave):
				m.set_shader_parameter("tex_" + weave, HumanBuilder._tex_cache[weave])
		var img := _image(DIR + "roupa_%s.png" % outfit)
		if img != null:
			m.set_shader_parameter("tex", ImageTexture.create_from_image(img))
		var nimg := _image(DIR + "roupa_%s_n.png" % outfit)
		if nimg != null:
			m.set_shader_parameter("tex_n", ImageTexture.create_from_image(nimg))
			m.set_shader_parameter("use_n", true)
		_cloth_mats[outfit] = m
	return _cloth_mats[outfit]


## Quais cartões esta pessoa usa e com que cor: cabelo pelo penteado, sobrancelha e cílios.
static func _card_list(p: Dictionary, lk: Dictionary) -> Array:
	var out: Array = []
	if _cards.is_empty():
		return out
	var hair: Color = lk["hair"]
	var style := str(lk.get("hair_style", "curto"))
	var opts: Array = HAIR_CARDS.get(style, [])
	if str(p.get("sexo", "")) == "f" and style == "curto":
		opts = ["short03"]
	var chosen: Variant = (lk["fx"] as Dictionary)["cards"]
	if chosen != null:
		# o catálogo diz exatamente quais cartões; "@" marca o que só vale atrás da orelha
		for c: String in chosen:
			var only_back := c.begins_with("@")
			if _cards.has(c.trim_prefix("@")):
				out.append([c.trim_prefix("@"), hair, only_back])
	elif not opts.is_empty():
		var pick: String = opts[absi(str(p.get("nome", "")).hash()) % opts.size()]
		if _cards.has(pick):
			out.append([pick, hair])
	var thin := str(p.get("sexo", "")) == "f"
	if str(p.get("sobrancelha", "")) != "":
		thin = str(p["sobrancelha"]) == "fina"
	var brow_col := hair if str(p.get("sobrancelha_cor", "")) == "" else HumanBuilder._c(p["sobrancelha_cor"])
	if str(p.get("sobrancelha_cor", "")) == "":
		var luminance := brow_col.get_luminance()
		var base := Color(0.17, 0.112, 0.087).lerp(Color(0.48, 0.343, 0.242), smoothstep(0.08, 0.76, luminance))
		brow_col = brow_col.lerp(base, 0.35 + 0.59 * smoothstep(0.2, 0.63, luminance))
	if str(p.get("sobrancelha", "")) != "raspada":
		out.append(["sobrancelha_fina" if thin else "sobrancelha", brow_col.darkened(0.28).lerp(lk["skin"], 0.065)])
	out.append(["cilios", Color(0.05, 0.04, 0.035)])
	return out


## Monta um cartão do MakeHuman preso à malha deste corpo: cada vértice é a soma de três vértices
## da malha base com pesos, mais um deslocamento na escala da cabeça (o formato .mhclo).
static func _card(o: MO, P: PackedVector3Array, J: Dictionary, name: String, col: Color, only_back := false) -> void:
	_proxy(o, P, J, _cards[name], col, [], 1.0, true, {"card": name, "atras": only_back})


## Peça presa à malha base (cartão de cabelo ou roupa modelada). parts: só essas partes da malha
## (0 cima, 1 baixo, 2 meia, 3 sapato; vazio = tudo); mode vai no alfa da cor do vértice.
## round_n: normal puxada para fora do centro da cabeça (cabelo).
static func _proxy(o: MO, P: PackedVector3Array, J: Dictionary, cd: Dictionary, col: Color, parts: Array, mode: float, round_n: bool,
		piece: Dictionary = {}, fabric := 0) -> void:
	var pull: Array = piece.get("pull", [])
	var tuck := float(piece.get("tuck", -INF))
	var sleeve := float(piece.get("sleeve", -INF))
	var card := str(piece.get("card", ""))
	var brow := card.begins_with("sobrancelha")
	var hair := round_n and not brow and card != "cilios"
	var hfx: Dictionary = J.get("hair_fx", {}) if hair else {}
	var only_back := bool(piece.get("atras", false))
	var eye: Vector3 = J.eye_center
	var refs: Array = cd["refs"]
	var part_of: Array = cd.get("parte", [])
	var sc: Dictionary = cd["escala"]
	var s := Vector3.ONE
	for ax: String in ["x", "y", "z"]:
		if sc.has(ax):
			var e: Array = sc[ax]
			var d := absf((P[int(e[0])] - P[int(e[1])])[["x", "y", "z"].find(ax)])
			s[["x", "y", "z"].find(ax)] = d / maxf(float(e[2]), 1e-5)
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
		if piece.has("ombro"):
			var span := maxf(0.09, piece.largura)
			var horizontal := absf(skin_p.x) / span
			var shoulder := smoothstep(0.33, 0.68, horizontal) * (1.0 - smoothstep(1.17, 1.52, horizontal))
			var crown := smoothstep(-0.042, 0.035, skin_p.y - float(piece.ombro))
			pos[i].y += 0.0095 * shoulder * crown
			pos[i].x += signf(skin_p.x) * 0.0024 * shoulder * crown
		if brow:
			# A camada segue a expressão da pele. Afasta os fios do osso
			# frontal e deixa o gene de espessura atuar também na geometria.
			var point := pos[i]
			point.z += 0.00142
			var thickness := float(J.brow_width) * 0.22 + (0.04 if card == "sobrancelha" else 0.12)
			var progress := smoothstep(0.012, 0.054, absf(point.x))
			point.y += (point.y - eye.y - 0.018) * thickness + 0.0018 * sin(progress*PI)
			point.y += 0.0042 * float(J.brow_arc) * sin(progress * PI) + 0.006 * float(J.brow_tilt) * (progress - 0.55)
			pos[i] = point
		elif card == "cilios":
			var scale := lerpf(0.48, 0.87, smoothstep(-0.003, 0.003, skin_p.y - eye.y))
			pos[i] = skin_p.lerp(pos[i], scale)
		elif hair:
			# Evita que a testa e a base opaca atravessem a raiz da mecha.
			var radial := (pos[i] - (J.head as Vector3)).normalized()
			var lift := smoothstep(0.008, 0.05, pos[i].y - eye.y)
			var volume := _hair_volume(pos[i], J)
			# As mechas acompanham o limite da raiz também no topo.
			var raised := 0.0035 - minf(0.0, volume.dot(radial))
			var crown := smoothstep(0.042, 0.102, pos[i].y - eye.y)
			raised += crown * (0.0018 * sin(85.0 * pos[i].x + 32.0 * pos[i].z) + 0.0014 * cos(63.0 * pos[i].z))
			raised -= (1.0 - crown) * 0.0023
			pos[i] += volume + radial * raised * lift
			if not hfx.is_empty():
				if not Hair.keep(pos[i], J, hfx, only_back):
					continue
				pos[i] = Hair.shape(pos[i], J, hfx)
				if J.has("scalp") and Groom.supported(J.hair_style):
					pos[i] = Groom.fit(pos[i], J.scalp, hfx)
		if skin_p.y < tuck + 0.115 and _region_of(a) != 1:
			var compression := 1.0 - smoothstep(tuck - 0.059, tuck + 0.043, skin_p.y)
			var v := pos[i]
			v.y -= 0.036 * (1.0 - smoothstep(tuck + 0.012, tuck + 0.084, skin_p.y))
			v.x *= 1.0 - 0.20 * compression
			v.z *= 1.0 - 0.20 * compression
			pos[i] = v
		if not pull.is_empty() and skin_p.y > float(pull[0]) and skin_p.y < float(pull[1]):
			# por baixo de outra peça: encosta no corpo para não atravessar a de cima
			pos[i] = skin_p + off * s * (1.0 - float(pull[2]))
		var acc := {}
		for pair: Array in [[a, w0], [b, w1], [c, w2]]:
			var vi: int = pair[0]
			var ww: float = pair[1]
			if absf(ww) < 1e-6:
				continue
			for q in 4:
				var bwt := _weights[vi * 4 + q] * ww
				if bwt > 0.0:
					acc[_bones[vi * 4 + q]] = float(acc.get(_bones[vi * 4 + q], 0.0)) + bwt
		var lst: Array = []
		for bb: int in acc:
			lst.append([bb, acc[bb]])
		lst.sort_custom(func(x, y): return x[1] > y[1])
		bw[i] = lst.slice(0, 4) if not lst.is_empty() else [[Bn.CABECA, 1.0]]
	var pv: Array = cd["pv"]
	var uvf: Array = cd["uv"]
	var tri: Array = cd["tri"]
	if hair: Hair.soften_crown(pos, pv, tri, bw, eye.y, J.hair_style in Groom.LONG)
	# normal: metade da face, metade para fora do centro da cabeça (luz contínua entre os cartões)
	var center: Vector3 = (J["head"] as Vector3) + Vector3(0, 0.03, 0)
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
		if round_n:
			var out := (p - center).normalized()
			if n.dot(out) < 0.0:
				n = -n
			n = (n + out * 1.5).normalized()
		var vcol := c2
		if hair and J.hair_style == "degrade":
			var side_k := smoothstep(0.030, 0.062, absf(p.x)) if p.z > (J.head as Vector3).z - 0.03 else 1.0
			var fade := (1.0 - smoothstep(-0.006, 0.050, p.y - eye.y)) * side_k
			var sk_c: Color = J.skin_tone
			vcol = Color(lerpf(c2.r, sk_c.r * 0.72, fade * 0.8), lerpf(c2.g, sk_c.g * 0.70, fade * 0.8), lerpf(c2.b, sk_c.b * 0.70, fade * 0.8), c2.a)
		if hair and not hfx.is_empty() and str(hfx["tinta"]) != "luzes":
			vcol = Hair.tint(vcol, J.tint2, hfx, p, J)
		var vertex := o.add(p, n, vcol, fabric, Vector2(float(uvf[r * 2]), float(uvf[r * 2 + 1])), bw[vi])
		keep_r[r] = vertex
		if hair:
			var d := p - (J.head as Vector3)
			o.uvs[vertex] = Vector2(atan2(d.x, d.z) * 0.1, p.y - eye.y)
			var highlight: Color = J.streaks
			highlight.a = 0.0 if highlight == col else 1.0
			var short := 1.0 if J.hair_style in Groom.SHORT else 0.0
			o.set_custom(vertex, highlight, Color(short, J.part_side, 0, 0))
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
	g[Bn.MANDIBULA] = J["mouth"]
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
			if pn == "pele" and fn.length_squared() > 0.00000000000001:
				fn *= 0.01 / sqrt(fn.length())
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
		var bathing: bool = top.get("tecido", "") == "elastano" and float(top.get("barra", 0)) > 3.5
		if bathing:
			var shoulder := float(j.shoulder)
			var depth := -INF
			var apex := shoulder - 0.083 * H
			for vtx: int in _parts["pele"].v as PackedInt32Array:
				var probe := P[vtx]
				if region[vtx] != 0 or probe.z <= depth: continue
				if absf(probe.x) > 0.081 * H or absf(probe.x) < 0.022 * H: continue
				if probe.y < shoulder - 0.117 * H or probe.y > shoulder - 0.038 * H: continue
				depth = probe.z
				apex = probe.y
			var support := 0.059 + 0.008 * float(j.b.get("busto", 0.0))
			hem = clampf(apex - H * support, shoulder - 0.14 * H, shoulder - 0.117 * H)
			if top.get("gola") == "regata": hem -= 0.015 * H
		var sleeve := float(top.get("manga", 2.6))
		var arm_len := ((arm[1][1] as Vector3) - (arm[1][0] as Vector3)).length() + ((arm[1][2] as Vector3) - (arm[1][1] as Vector3)).length()
		var gola := str(top.get("gola", "redonda"))
		var strappy := gola in ["alca", "regata"] or (gola == "alta" and sleeve < 0.0)
		if strappy:
			out["corte"] = {"gola": gola, "neck_y": neck_y, "neck_z": neck_z, "sh_y": (arm[1][0] as Vector3).y,
				"hem": -INF if top.has("saia") else hem, "H": H, "banho": bathing}
		for i in n:
			var p := P[i]
			var r := region[i]
			var v := -1.0
			if strappy:
				if r in [0, 1, 3] and not (r == 1 and p.y < (arm[1][0] as Vector3).y - 0.045 * H):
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
			hem_t = 2.2 / 8.0 * leg_len
		for i in n:
			var p := P[i]
			var r := region[i]
			var v := -1.0
			if bottom.has("cava") and not lining and r in [0, 2]:
				var cut := float(bottom.cava)
				var side := smoothstep(0.01 * H, maxf(0.075 * H, float(j.hip_x) * 1.51), absf(p.x))
				var rear := 1.0 - smoothstep(-0.06, 0.02, p.z)
				var rise := side * H * (0.012 + 0.023 * cut)
				var edge := crotch + H * (side * (0.044 + 0.045 * cut) - 0.011 - 0.031 * rear)
				v = minf(wy + rise - p.y, p.y - minf(edge, wy + rise - H * 0.021))
			elif r == 0:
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
	if c["gola"] == "alta":
		var collar := _neckline(p, top_y, float(c["neck_z"]), "alta", H)
		return minf(minf(cava, collar), p.y - float(c["hem"]))
	# decote em U
	var scoop := top_y - lerpf(0.050 if thin else 0.030, 0.088 if thin else 0.066, front) * H
	var bowl := scoop + 0.026 * H * pow(clampf(x / inner, 0.0, 1.0), 3.0)
	var hem := float(c.hem)
	if c.get("banho", false):
		var support := exp(-pow((x / H - 0.044) / 0.032, 2))
		hem += H * (0.008 - 0.01 * support) * front
		bowl -= H * (0.016 if thin else 0.008) * front * (1.0 - support)
		cava = minf(cava, (0.113 * H - x) + H * 0.16 * (1.0 - smoothstep(hem, hem + 0.03 * H, p.y)))
	var neck := maxf(bowl - p.y, x - inner)
	return minf(minf(cava, neck), p.y - hem)


static func _neckline(p: Vector3, neck_y: float, neck_z: float, gola: String, H: float) -> float:
	var front := smoothstep(neck_z - 0.02, neck_z + 0.06, p.z)
	var shoulder := smoothstep(0.033 * H, 0.061 * H, absf(p.x))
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
			base = neck_y + 0.022 * H + 0.006 * (1.0 - front)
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
	var seam: float = cover.get("waist_seam", -INF)
	var band := 0.028 * float(j.H)
	var brows := _brow_lines(P)
	var face_mask: PackedFloat32Array = _masks.get("rosto", PackedFloat32Array())
	var beard := str(lk.get("beard", "nenhuma"))
	var growth := float({"lenhador": 0.017, "cheia": 0.008, "cavanhaque": 0.005,
		"ancora": 0.004, "costeletas": 0.0035, "bigode": 0.0026, "mosca": 0.003, "circular": 0.0042, "ferradura": 0.0034, "desenhada": 0.0022, "curta": 0.0035, "vandyke": 0.0052}.get(beard, 0.001))
	growth *= 1.0 + clampf(float(lk.get("beard_len", 0.0)), -0.8, 1.6)
	var tint: Color = lk.beard_col
	var beard_scale := clampf(0.024 / float(J.mouth_width), 0.84, 1.18)
	var grain := float(lk.badge_code) * 0.437
	var patina := maxf(0.52 * float(lk.fx.grisalho), 0.43 * smoothstep(38.0, 78.0, float(j.age)))
	var fringe := PackedInt32Array()
	var has_beard := beard not in ["nenhuma", ""]
	var has_brows := _cards.has("sobrancelha")
	var brow_scale := clampf(1.0 + float(J.brow_width) * 0.44, 0.65, 1.45)
	var skin_code := 4096.0 + roundf(lk.pore_mark * 127.0)
	var optical := 64.0 * roundf(lk.transmission * 63.0) + roundf(lk.temperature * 63.0)
	var skin_tag := Vector2(M_SKIN + optical / 10000.0, skin_code)
	var calibrated := _visibility.size() == v.size()
	var gj: Array = J.get("ossos", [])
	for r in v.size():
		var i := v[r]
		var c := skin
		if mlip.size() > r:
			c = c.lerp(lips, smoothstep(0.055, 0.95, mlip[r]))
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
			var irregular := sin(213.0 * relative.x + 104.0 * relative.y + grain) * sin(311.0 * relative.y + 47.0 * relative.z)
			var patch := 0.5 + 0.5 * sin(104.0 * relative.x + grain) * cos(82.0 * relative.y + relative.z * 36.0)
			var thickness := lerpf(0.48, 1.25, lk.beard_density) + 0.13 * irregular - 0.14 * patch
			beard_k = clampf(beard_k * thickness, 0.0, 1.0)
			beard_k *= 0.46 + 0.54 * smoothstep(0.02, 0.61, beard_k)
			var salt := patina * patch * smoothstep(0.017, 0.044, absf(relative.x))
			c = c.lerp(tint.lerp(Color("b6ada2"), salt), beard_k * (0.23 + 0.13 * beard_k))
		var bwv := []
		for k in 4:
			var w := _weights[i * 4 + k]
			if w > 0.0:
				bwv.append([_bones[i * 4 + k], w])
		if face_k > 0.0 or _lower_lip[i] > 0.001:
			bwv = _mouth_corner(bwv, P[i], J, _lower_lip[i])
		var pos := P[i]
		var n := N[i]
		if absf(pos.y - seam) < band * 2.0 and _regions[i] != 1:
			var press := 1.0 - smoothstep(seam - band * 0.32, seam + band, pos.y)
			pos.x *= 1.0 - press * 0.2
			pos.z *= 1.0 - press * 0.2
		if beard_k > 0.0:
			# A massa acompanha o maxilar. O queixo ganha comprimento
			# gradual, o bigode permanece curto e a boca pode abrir.
			var down := smoothstep(0.011, 0.038, mouth.y - pos.y)
			var chin := down * (1.0 - smoothstep(0.008, 0.055, absf(pos.x)))
			var tufts := sin(pos.x * 433.0 + pos.y * 91.0) * 0.055
			var depth := (0.32 + 0.44 * down + 0.24 * chin + tufts) if growth > 0.004 else 1.0
			pos += n * depth * beard_k * growth
			pos.y -= beard_k * chin * growth * 0.84
			n = n.lerp(Vector3.DOWN, beard_k * chin * 0.24).normalized()
		c.a = float(_visibility[r]) / 255.0 if calibrated else 1.0
		var sv := o.add(pos, n, c, M_SKIN, uv[r] * 1.9, bwv)
		var lid := mlid[r] if r < mlid.size() else 0.0
		if face_k <= 0.0 and beard_k <= 0.0 and lid <= 0.0 and not gj.is_empty():
			lid = _biceps(P[i], N[i], gj)
		o.set_custom(sv, Color(beard_k, lip, face_k, lid), Color(delta.x, delta.y, delta.z, brow))
		if _skin_arr != null:
			o.uvs[sv] = skin_tag
		var cov := -1.0
		if top.size() > i:
			cov = maxf(cov, top[i])
		if bot.size() > i:
			cov = maxf(cov, bot[i])
		if shoe.size() > i:
			cov = maxf(cov, shoe[i])
		hidden[r] = 1 if cov > HIDE or (hb.size() > i and hb[i] == 1) else 0
	for t in range(0, tri.size(), 3):
		if hidden[tri[t]] and hidden[tri[t + 1]] and hidden[tri[t + 2]]:
			continue
		# MakeHuman é anti-horário; o Godot desenha a frente horária
		var tt := PackedInt32Array([base + tri[t], base + tri[t + 2], base + tri[t + 1]])
		o.add_tris(tt, tt, tt)
		if has_beard and growth > 0.0 and maxf(o.lay_top[tt[0] * 4], maxf(o.lay_top[tt[1] * 4], o.lay_top[tt[2] * 4])) > 0.1:
			fringe.append_array(tt)
	return {} if fringe.is_empty() else {"triangles": fringe, "growth": growth}


static func _lip_weights() -> PackedFloat32Array:
	var result := PackedFloat32Array()
	result.resize(_base.size())
	if _lip_indices.is_empty(): return result
	var box := AABB(_base[_lip_indices[0]], Vector3.ZERO)
	for id in _lip_indices: box = box.expand(_base[id])
	var center := box.get_center()
	var width := box.size.x * 0.5
	var half := box.size.y * 0.5
	var dist := {}
	var pending := PackedInt32Array()
	for id in _lip_indices:
		var offset := _base[id] - center
		if absf(offset.x) < width * 0.12 and offset.y > -half * 0.47 and offset.y < -half * 0.025:
			pending.append(id)
			dist[id] = 0.0
	var v: PackedInt32Array = _parts.pele.v
	var triangles: PackedInt32Array = _parts.pele.tri
	var edges := {}
	for i in range(0, triangles.size(), 3):
		var origin := _base[v[triangles[i]]] - center
		if absf(origin.x) > width * 1.35 or absf(origin.y) > width * 1.45 or absf(origin.z) > width: continue
		for k in 3:
			var id := v[triangles[i + k]]
			var neighbor := v[triangles[i + (k + 1) % 3]]
			if not edges.has(id): edges[id] = []
			if not edges.has(neighbor): edges[neighbor] = []
			edges[id].append(neighbor)
			edges[neighbor].append(id)
	var cursor := 0
	while cursor < pending.size():
		var id := pending[cursor]
		cursor += 1
		var path: float = dist[id]
		result[id] = 0.58 * (1.0 - smoothstep(0.23, 1.06, path / width))
		for other: int in edges.get(id, []):
			var step := path + _base[id].distance_to(_base[other])
			if step < dist.get(other, width * 1.06) - 0.00001:
				dist[other] = step
				pending.append(other)
	return result


static func _mouth_corner(bwv: Array, p: Vector3, J: Dictionary, lower: float) -> Array:
	var m: Vector3 = J.mouth_c
	var half: float = J.mouth_width
	var side := 1.0 if p.x >= 0.0 else -1.0
	var dx := (absf(p.x - m.x) - half) / (half * (0.56 if absf(p.x - m.x) < half else 0.84))
	var dy := (p.y - m.y) / (0.013 if p.y < m.y else 0.019)
	var lift := exp(-pow((absf(p.x - m.x) - half * 1.57) / 0.018, 2) - pow((p.y - m.y - 0.025) / 0.016, 2))
	var k := minf(0.88, 0.84 * exp(-dx * dx - dy * dy) + 0.305 * lift)
	if k < 0.04 or p.z < m.z - 0.055:
		k = 0.0
	var bone := Bn.BOCA_E if side > 0.0 else Bn.BOCA_D
	var out: Array = []
	var rest := 0.0
	for q: Array in bwv:
		if q[0] == Bn.BOCA_E or q[0] == Bn.BOCA_D:
			# o peso antigo na bochecha fica pela metade
			rest += float(q[1]) * 0.5
			out.append([q[0], float(q[1]) * 0.5 * (1.0 - k)])
		else:
			out.append([q[0], float(q[1]) * (1.0 - k)])
	if rest > 0.0:
		out.append([Bn.CABECA, rest * (1.0 - k)])
	if k > 0.0:
		out.append([bone, k])
	var sum := {}
	for q: Array in out:
		sum[q[0]] = float(sum.get(q[0], 0.0)) + float(q[1])
	if lower > 0.001:
		for id: int in sum: sum[id] *= 1.0 - lower
		sum[Bn.MANDIBULA] = sum.get(Bn.MANDIBULA, 0.0) + lower
	var lst: Array = []
	for b: int in sum:
		lst.append([b, sum[b]])
	lst.sort_custom(func(x, y): return x[1] > y[1])
	return lst.slice(0, 4)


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


static func _blend_planes(points: PackedVector3Array, normals: PackedVector3Array, joints: Dictionary) -> void:
	var pd: Dictionary = _parts.pele
	var v: PackedInt32Array = pd.v
	var tri: PackedInt32Array = pd.tri
	var low: float = joints.eye_center.y - 0.139
	var blended := normals.duplicate()
	for t in range(0, tri.size(), 3):
		var x := v[tri[t]]
		if points[x].y < low: continue
		var y := v[tri[t + 1]]
		var z := v[tri[t + 2]]
		var xy := smoothstep(0.33, 0.92, normals[x].dot(normals[y])) * 0.186
		var xz := smoothstep(0.33, 0.92, normals[x].dot(normals[z])) * 0.186
		var yz := smoothstep(0.33, 0.92, normals[y].dot(normals[z])) * 0.186
		blended[x] += normals[y] * xy + normals[z] * xz
		blended[y] += normals[x] * xy + normals[z] * yz
		blended[z] += normals[x] * xz + normals[y] * yz
	for i in v:
		if points[i].y >= low: normals[i] = blended[i].normalized()


static func _eyes(o: MO, P: PackedVector3Array, J: Dictionary, lk: Dictionary) -> void:
	const DIVS := 28
	const STEPS := [0, 5, 10, 14, 18, 22, 25, 28, 32, 39, 48, 59, 73, 92, 117, 143, 165, 180]
	for side: int in [1, -1]:
		var iris: Color = lk.eye_col if side == 1 else lk.get("eye_col2", lk.eye_col)
		var v: PackedInt32Array = _parts["olho_e" if side == 1 else "olho_d"].v
		var center: Vector3 = _centroid(P, v).lerp(J["l-eye" if side == 1 else "r-eye"], 0.12)
		var radii := Vector3.ZERO
		for i in v: radii = radii.max((P[i] - center).abs())
		var radius := clampf(radii.z, 0.0102, 0.0192)
		radii.x = clampf(radii.x * 1.024, 0.91 * radius, 1.04 * radius)
		radii.y = clampf(radii.y * 1.024, 0.91 * radius, 1.04 * radius)
		radii.z = radius * 0.976
		var optics: Color = lk.eye_optics
		optics.a = 1.0 if side == 1 else -1.0
		var bone := Bn.OLHO_E if side == 1 else Bn.OLHO_D
		var weights := [[bone, 1.0]]
		var pupil_size := 0.00591 * lerpf(0.9, 1.1, lk.eye_marks.r)
		var prev := 0
		for band in STEPS.size():
			var theta := deg_to_rad(STEPS[band])
			var start := o.verts.size()
			var end := band == STEPS.size() - 1
			var n := 1 if band == 0 or end else DIVS
			for k in n:
				var phi := TAU * k / DIVS
				var normal := Vector3(sin(theta) * cos(phi), sin(theta) * sin(phi), cos(theta))
				var point := normal * radii
				var polar := Vector2(point.x, point.y)
				var coord := (polar + Vector2(0.0, 0.00018)) * (0.46 / pupil_size)
				if normal.z < 0.0: coord = Vector2(cos(phi), sin(phi)) * 1.44
				var q := clampf(1.0 - polar.length_squared() / pow(pupil_size * 1.11, 2), 0.0, 1.0)
				point.z += q * q * 0.00074
				var slope := polar * q * 0.00296 / pow(pupil_size * 1.11, 2)
				normal = ((normal / radii).normalized() + Vector3(slope.x, slope.y, 0)).normalized()
				var vi := o.add(center + point, normal, iris, M_EYE, coord, weights)
				o.set_custom(vi, lk.eye_marks, optics)
			if band > 0:
				for k in DIVS:
					var a := prev + (0 if band == 1 else k)
					var b := prev + (0 if band == 1 else (k + 1) % DIVS)
					var c := start + (0 if end else k)
					var d := start + (0 if end else (k + 1) % DIVS)
					if not end: o.tri(a, c, d, 1)
					if band > 1: o.tri(a, d, b, 1)
			prev = start


static func _mouth_parts(o: MO, P: PackedVector3Array, center: Vector3) -> void:
	for spec: Array in [["dentes", Color(0.84, 0.813, 0.755), 18], ["lingua", Color(0.55, 0.235, 0.216), 19]]:
		var pd: Dictionary = _parts[spec[0]]
		var v: PackedInt32Array = pd["v"]
		var tri: PackedInt32Array = pd["tri"]
		var base := o.verts.size()
		var N := PackedVector3Array()
		N.resize(v.size())
		for t in range(0, tri.size(), 3):
			var fn := (P[v[tri[t + 1]]] - P[v[tri[t]]]).cross(P[v[tri[t + 2]]] - P[v[tri[t]]])
			for q in 3:
				N[tri[t + q]] += fn
		for r in v.size():
			var i := v[r]
			var bwv := []
			for k in 4:
				if _weights[i * 4 + k] > 0.0:
					bwv.append([_bones[i * 4 + k], _weights[i * 4 + k]])
			var pos := P[i]
			var margin := (1.0 - smoothstep(0.012, 0.034, absf(pos.x - center.x))) * smoothstep(-0.044, -0.016, pos.z - center.z)
			pos.y -= 0.0035 * margin
			var local := pos - center
			var vi := o.add(pos, N[r].normalized(), spec[1], spec[2], Vector2(local.x, local.z), bwv)
			o.set_custom(vi, Color(0, 0, 0, 0), Color(local.x, local.y, local.z, 0.0))
		for t in range(0, tri.size(), 3):
			var tt := PackedInt32Array([base + tri[t], base + tri[t + 2], base + tri[t + 1]])
			o.add_tris(tt, PackedInt32Array(), PackedInt32Array())


## Casca de uma peça sobre a malha justa: offset pela folga, corte por pixel na borda (CUSTOM0.a).
static func _shell(o: MO, P: PackedVector3Array, NT: PackedVector3Array, dist: PackedFloat32Array, off: float,
		col: Color, col2: Color, mat: int, pattern: int, scale: float, H: float, extra := {}) -> void:
	var stretch := mat == Wear.M_LYCRA and extra.has("surface_normals")
	var pd: Dictionary = _parts["pele" if stretch else "justa"]
	if stretch:
		NT = extra.surface_normals
		off = 0.0034 if extra.has("ombro") else 0.0026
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
		if stretch:
			var seam := 1.0 - smoothstep(0.001, 0.009, dist[i])
			var tension := smoothstep(0.0, 0.048, dist[i])
			var fold := 0.0006 * sin(155.0 * p.y + 32.0 * absf(p.x)) * (1.0 - tension)
			p += NT[i] * (seam * 0.00065 + fold)
		elif extra.has("ombro"):
			var ratio := absf(p.x) / H
			var cap := smoothstep(0.046, 0.078, ratio) * (1.0 - smoothstep(0.141, 0.19, ratio))
			cap *= smoothstep(-0.046, 0.019, p.y - float(extra.ombro))
			p += (NT[i] + Vector3.UP) * 0.0039 * cap
		var bwv := []
		for k in 4:
			if _weights[i * 4 + k] > 0.0:
				bwv.append([_bones[i * 4 + k], _weights[i * 4 + k]])
		var crease_x := p.x
		var front := NT[i].z
		if finish == 1.0:
			crease_x -= signf(p.x) * float(extra["hip_x"])
			front *= 1.0 - smoothstep(0.42, 0.51, p.y / H)
		var texel := Vector2(P[i].x + P[i].z * 0.42, -P[i].y) if extra.get("dress", false) else uv[r] * 1.9
		var vi := o.add(p, NT[i], col, mat, texel, bwv)
		o.uvs[vi] = Vector2(mat, code)
		if mat == M_SHOE:
			o.uv2s[vi] = Vector2(uv[r].x * 1.9, -p.y)
			var u := (p.z - float(extra.origin)) / float(extra.span)
			o.set_custom(vi, Color(float(extra.upper), u, float(extra.straps), dist[i]), Color(col2.r, col2.g, col2.b, float(extra.sole)))
		elif mat == Wear.M_LYCRA:
			o.set_custom(vi, Color(col2.r, col2.g, col2.b, dist[i]), Color(scale, P[i].x, P[i].y - float(extra.eye.y), P[i].z - float(extra.eye.z)))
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
		Color(o.lay_bot[a * 4], (o.lay_bot[a * 4 + 1] + o.lay_bot[b * 4 + 1]) * 0.5, (o.lay_bot[a * 4 + 2] + o.lay_bot[b * 4 + 2]) * 0.5, (o.lay_bot[a * 4 + 3] + o.lay_bot[b * 4 + 3]) * 0.5))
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


static func _garments(o: MO, P: PackedVector3Array, NT: PackedVector3Array, J: Dictionary, j: Dictionary, lk: Dictionary, fit: Dictionary, cover: Dictionary) -> void:
	var H := float(j["H"])
	var bot: PackedFloat32Array = cover["bottom"]
	var top: PackedFloat32Array = cover["top"]
	var shoe: PackedFloat32Array = cover["shoe"]
	if bot.size() > 0:
		var st: Dictionary = lk["bottom_style"]
		if (fit["top"] as Dictionary).has("saia"):
			st = lk["top_style"]
		var first := o.verts.size()
		var belted: bool = lk.get("cinto", false) and not cover["lining"] and fit["top"].get("para_dentro", false)
		var reto := float((fit["bottom"] as Dictionary).get("reto", 0.3)) if not bool(cover.get("lining", false)) else 0.0
		_shell(o, _loosen(P, J, j, 2, reto), NT, bot, 0.0035 + float((fit["bottom"] as Dictionary).get("folga", 0.004)) * 0.6, st["col"], st["col2"], st["mat"], int(st.get("pattern", 0)), float(st.get("scale", 1.0)), H, {"surface_normals": cover.surface_normals, "eye": cover.eye, "dress": cover.lining, "belt": belted, "pinch": lerpf(j["crotch"], j["waist"], float(fit["bottom"].get("cos", 1.85)) / 2.35) if str(lk.get("top_loose", "")) != "" and not cover["lining"] else INF, "hip_x": j["hip_x"], "finish": 1.0 if fit["bottom"].get("vinco", false) else 0.0})
		if belted:
			var waist := lerpf(j["crotch"], j["waist"], float(fit["bottom"].get("cos", 1.85)) / 2.35)
			Tailoring.buckle_on(o, first, waist - 0.011 * H, H, lk["metal_col"])
	if top.size() > 0:
		var st: Dictionary = lk["top_style"]
		var tucked: bool = (fit["top"] as Dictionary).get("para_dentro", false)
		# a peça de cima passa por cima da de baixo (por dentro dela, se está para dentro)
		var off := 0.004 + float((fit["top"] as Dictionary).get("folga", 0.007)) * 0.6
		if bot.size() > 0 and tucked:
			off = minf(off, 0.0055)
		var first := o.verts.size()
		var cai := float((fit["top"] as Dictionary).get("caimento", 0.4))
		_shell(o, _loosen(P, J, j, 1, cai), NT, top, off, st["col"], st["col2"], st["mat"], int(st.get("pattern", 0)), float(st.get("scale", 1.0)), H, {"surface_normals": cover.surface_normals, "eye": cover.eye, "dress": fit.top.has("saia"), "ombro": j.shoulder, "corte": cover.get("corte", {}), "finish": 2.0 if int(fit["top"].get("botoes", 0)) > 0 else 0.0})
		Tailoring.shirt(o, first, j, J["neck"], fit["top"], st, "gravata" in lk["acc"])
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


static func _skirt(o: MO, P: PackedVector3Array, j: Dictionary, lk: Dictionary, fit: Dictionary) -> void:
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
		return
	var pd: Dictionary = _parts["saia"]
	var v: PackedInt32Array = pd["v"]
	var tri: PackedInt32Array = pd["tri"]
	var leg_len := float(j["hip"]) - float(j["ankle"])
	var hem_y := float(j["hip"]) - float(spec.get("ate", 3.6)) / 8.0 * leg_len
	var roda := float(spec.get("roda", 0.1))
	var pleat := float(spec.get("pregas", 0.0))
	var welded := {}
	var map := PackedInt32Array()
	map.resize(v.size())
	var N := PackedVector3Array()
	N.resize(P.size())
	for t in range(0, tri.size(), 3):
		var fn := (P[v[tri[t + 1]]] - P[v[tri[t]]]).cross(P[v[tri[t + 2]]] - P[v[tri[t]]])
		for q in 3:
			N[v[tri[t + q]]] += fn
	for r in v.size():
		var i := v[r]
		if welded.has(i):
			map[r] = welded[i]
			continue
		var p := P[i]
		# abre na roda: mais embaixo, mais longe do eixo
		var down := clampf((top_y - p.y) / maxf(top_y - hem_y, 0.05), 0.0, 1.5)
		var angle := atan2(p.z * 1.32, p.x)
		var wave := 0.55 + 0.45 * cos(12.0 * angle + 0.54 * down)
		var fold := 0.016 * pleat * wave * smoothstep(0.13, 0.83, down)
		var radial := Vector3(p.x, 0, p.z * 0.6).normalized() * (roda * 0.12 * down * down + fold)
		var drape := smoothstep(-0.01, 0.115, top_y - p.y)
		var q := p + radial + N[i].normalized() * (0.006 + 0.011 * drape)
		# a saia segue o quadril e, mais embaixo, a média das duas coxas: o meio da frente e de trás
		# fica dividido igual entre as pernas e o tecido não rasga ao andar
		var acc := {}
		for k in 4:
			var bw := _weights[i * 4 + k]
			if bw > 0.0:
				var bb := _bones[i * 4 + k]
				acc[bb] = float(acc.get(bb, 0.0)) + bw
		var below := smoothstep(0.0, 0.18 * leg_len, float(j.hip) - p.y)
		if below > 0.0:
			var radius := leg_len * lerpf(0.135, 0.24, smoothstep(0.15, 0.98, down))
			var left := smoothstep(-radius, radius, p.x)
			var shin := smoothstep(-0.14 * leg_len, 0.22 * leg_len, float(j.knee) - p.y)
			for bb: int in acc: acc[bb] *= 1.0 - below
			for bb: int in [Bn.COXA_E, Bn.COXA_D, Bn.CANELA_E, Bn.CANELA_D]:
				var side := left if bb == Bn.COXA_E or bb == Bn.CANELA_E else 1.0 - left
				var part := shin if bb == Bn.CANELA_E or bb == Bn.CANELA_D else 1.0 - shin
				acc[bb] = float(acc.get(bb, 0.0)) + below * side * part
		var bwv := []
		for bb: int in acc:
			if float(acc[bb]) > 0.0:
				bwv.append([bb, acc[bb]])
		bwv.sort_custom(func(a, b): return a[1] > b[1])
		bwv = bwv.slice(0, 4)
		var texel := Vector2(p.x + p.z * 0.42, -p.y)
		var vi := o.add(q, N[i], st["col"], st["mat"], texel, bwv)
		var dist := minf(top_y - p.y + 0.01, p.y - hem_y)
		o.smooth[vi] = 1
		o.uvs[vi] = Vector2(st["mat"], float(CUT + 32 + int(st.get("pattern", 0))))
		o.set_custom(vi, Color((st["col2"] as Color).r, (st["col2"] as Color).g, (st["col2"] as Color).b, dist), Color(float(st.get("scale", 1.0)), down, q.x, q.z))
		map[r] = vi
		welded[i] = vi
	for t in range(0, tri.size(), 3):
		var tt := PackedInt32Array([map[tri[t]], map[tri[t + 2]], map[tri[t + 1]]])
		o.add_tris(tt, tt, tt)


## Deforma a base e as mechas pelo mesmo campo contínuo. Os pontos junto
## às têmporas permanecem presos ao couro cabeludo enquanto a parte de cima
## acompanha o penteado escolhido, com a risca estável para cada pessoa.
static func _hair_volume(p: Vector3, J: Dictionary) -> Vector3:
	var delta := p - (J.eye_center as Vector3)
	var side: float = J.part_side
	if J.hair_style == "ondulado":
		var fall := 1.0 - smoothstep(-0.18, 0.073, delta.y)
		var wave := sin(delta.y * 31.0 + delta.x * 15.0 + side)
		return Vector3(tanh(delta.x * 27.0) * (0.007 + wave * 0.007), wave * 0.002, 0.008 * wave) * fall
	if J.hair_style == "tranca_lateral":
		var fall := smoothstep(0.038, 0.232, -delta.y)
		return Vector3(side * (0.158 + sin(delta.y * 24.0) * 0.016), 0.019, 0.038) * fall
	if delta.y <= 0.016:
		return Vector3.ZERO
	var lift := smoothstep(0.016, 0.103, delta.y)
	match str(J.hair_style):
		"risca_lateral":
			var part := delta.x * side + 0.034 + 0.14 * delta.z
			var groove := 1.0 - smoothstep(0.0015, 0.011, absf(part))
			var volume := smoothstep(-0.002, 0.042, part) * (1.0 - smoothstep(0.056, 0.115, part))
			return Vector3(side * 0.021 * volume, volume * 0.017 - groove * 0.009, volume * 0.006) * lift
		"pixie":
			var sweep := smoothstep(-0.1, -0.016, delta.z)
			return Vector3(0.012 * side, 0.008 + 0.004 * sin(delta.x * 121.0), 0.009 * sweep) * lift
		"degrade":
			return Vector3(0, 0.014, 0.005) * lift
		"franja":
			return Vector3(0, -0.006, 0.004) * smoothstep(-0.02, 0.025, delta.z) * lift
		"topete":
			var sweep := smoothstep(-0.105, -0.02, delta.z) * lift
			var arch := 1.0 - smoothstep(0.004, 0.076, absf(delta.x + 0.018 * side))
			return Vector3(side * 0.014, 0.013 + 0.023 * arch, 0.007) * sweep
		"cacheado", "cacheado_curto", "black", "afro":
			var wave := sin(p.x * 186.0 + side) * cos(delta.z * 182.0 + delta.y * 112.0)
			var depth := 0.011 if J.hair_style == "cacheado_curto" else 0.018
			var dir := (p - (J.head as Vector3)).normalized()
			return dir * lift * (depth + 0.006 * wave + 0.0035 * sin(p.x*67.0 + delta.y*42.0))
		"social", "curto":
			# A linha da testa permanece estável sob as mechas da frente.
			var height := smoothstep(0.078, 0.136, delta.y)
			var part := sin(delta.x*54.0 + side + delta.z*19.0)
			return Vector3(side*0.009, -0.012*height + part*0.0037, part*0.003) * lift
		"longo", "liso_longo", "solto", "comprido":
			var crown := smoothstep(0.032,0.101,delta.y)
			return Vector3(0.008*side,0.004 + 0.002*sin(delta.x*75.0),0.001) * crown
		"militar":
			return Vector3(0, -0.006, 0) * lift
	return Vector3.ZERO


static func _wisps(o: MO, scalp: PackedInt32Array, dist: PackedFloat32Array, style: String, seed_v: int) -> void:
	if style in ["raspado", "careca"]: return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_v, "coroa"])
	var curly := style in ["black", "afro", "cacheado", "cacheado_curto"]
	var part := rng.randf_range(-0.046, 0.034)
	var count := 0
	for k in scalp.size():
		var idx := scalp[k]
		if idx < 0 or dist[k] < 0.003 or dist[k] > 0.082: continue
		var n := o.norms[idx]
		if n.y < -0.22 or n.z < -0.53: continue
		var from := o.verts[idx]
		var dir := signf(from.x - part)
		var tangent := Vector3(dir * 0.55, 0.23 + n.z, -0.66).slide(n).normalized()
		var across := tangent.cross(n).normalized()
		if across.length_squared() < 0.5: continue
		var c := o.cols[idx]
		var swirl := rng.randf_range(-0.44, 0.44)
		for hair in 3:
			var start := from + across * rng.randf_range(-0.0033, 0.0033) - n * 0.00046
			var length := rng.randf_range(0.009, 0.025)
			var radius := rng.randf_range(0.00011, 0.00029)
			var lift := rng.randf_range(0.0025, 0.0085)
			var tone := c.darkened(rng.randf_range(0.03, 0.27))
			var first := o.verts.size()
			for j in 4:
				var t := j / 3.0
				var curve := sin(PI * t)
				var center := start + tangent * length * t + n * (lift * curve - 0.0024 * t)
				center += across * length * (swirl * t * t + (0.14 * sin(7.0 * t) if curly else 0.0))
				for side: float in [-1.0, 1.0]:
					var point := center + side * across * radius * (1.0 - 0.89 * t)
					o.add(point, (n + tangent * (t - 0.45)).normalized(), tone, M_SHORT_HAIR, Vector2(from.x, t * length), [[Bn.CABECA, 1.0]])
				if j == 0: continue
				var a := first + (j - 1) * 2
				o.tri_n(a, a + 1, a + 2, n, 0)
				o.tri_n(a + 1, a + 3, a + 2, n, 0)
			count += 1
		if count >= 570: break


static func _hair_edge(o: MO, indices: PackedInt32Array, distances: Vector3, rng: RandomNumberGenerator, front: PackedVector3Array) -> void:
	var ends := PackedVector3Array()
	var normals := PackedVector3Array()
	var shade := Color.BLACK
	for j in 3:
		var k := (j + 1) % 3
		if (distances[j] > 0.0) == (distances[k] > 0.0):
			continue
		var a := indices[j]
		var b := indices[k]
		var f := distances[j] / (distances[j] - distances[k])
		ends.append(o.verts[a].lerp(o.verts[b], f))
		normals.append(o.norms[a].lerp(o.norms[b], f).normalized())
		shade = o.cols[a].lerp(o.cols[b], f)
	if ends.size() != 2:
		return
	for i in 2:
		if normals[i].z > 0.25: front.append(ends[i])
	var count := mini(52, roundi(ends[0].distance_to(ends[1]) * 3010.0))
	for i in count:
		var t := (i + rng.randf()) / count
		var p := ends[0].lerp(ends[1], t)
		var n := normals[0].lerp(normals[1], t).normalized()
		var up := Vector3.UP.slide(n).normalized()
		if up.length_squared() < 0.5:
			continue
		var side := up.cross(n).normalized()
		var spread := rng.randf_range(-0.0017, 0.0017) + 0.0023 * sin(76 * p.x)
		var reach := rng.randf_range(0.00048, 0.0054) * (0.86 + 0.32 * cos(168.0 * p.x + 61.0 * p.z))
		var width := rng.randf_range(0.000062, 0.000171)
		var pigment := shade.darkened(rng.randf_range(0.15, 0.46))
		var base := o.verts.size()
		for step in 3:
			var f := step * 0.5
			var along := lerpf(0.007, -reach, f)
			var q := p + up * along + side * (spread * sin(1.9 * f) + 0.0022 * signf(p.x) * f * f) + n * (0.00012 + 0.00115 * sin(PI * f))
			for s: float in [-1.0, 1.0]:
				var edge := q + side * s * width * (1.0 - 0.96 * f)
				o.add(edge, n, pigment, M_SHORT_HAIR, Vector2(edge.x, along), [[Bn.CABECA, 1.0]])
		for j in [base, base + 2]:
			o.tri_n(j, j + 1, j + 2, n, 0)
			o.tri_n(j + 1, j + 3, j + 2, n, 0)


## Cabelo: o molde do MakeHuman (vai do couro cabeludo até o meio das costas) cortado na altura do
## penteado, com volume pelo tipo de fio. Careca não tem.
static func _hair(o: MO, skin: MO, P: PackedVector3Array, NS: PackedVector3Array, J: Dictionary, j: Dictionary, lk: Dictionary) -> void:
	var style := str(lk.get("hair_style", "curto"))
	var fx: Dictionary = lk["fx"]
	var bald := style in ["careca", "nenhum", ""]
	if bald and str(fx["chapeu"]) == "":
		return
	var H := float(j["H"])
	var head: Vector3 = J["head"]
	var eye_y := ((J["l-eye"] as Vector3).y + (J["r-eye"] as Vector3).y) * 0.5
	var mouth_y := (J["mouth_c"] as Vector3).y
	var neck_y := (J["neck"] as Vector3).y
	var chest_y := float(j["chest"])
	var cut := eye_y + 0.02     # curto: acima da orelha
	var fringe := style in ["chanel", "repicado", "franja"]
	var vol := 0.004
	var mat := M_HAIR
	match style:
		"raspado":
			cut = eye_y + 0.035
			vol = 0.0015
			mat = M_SHORT_HAIR
		"curto", "social", "topete", "militar", "rente", "pixie", "risca_lateral", "degrade":
			cut = eye_y - 0.005
			vol = 0.006
		"chanel", "medio", "repicado", "franja":
			cut = mouth_y - 0.015
			vol = 0.009
		"longo", "solto", "liso_longo", "comprido", "ondulado":
			cut = chest_y + 0.02
			vol = 0.01
		"rabo", "coque":
			cut = eye_y
			vol = 0.006
		"black", "afro":
			cut = eye_y - 0.02
			vol = 0.035
			mat = M_CURLS
		"cacheado", "cacheado_curto":
			cut = mouth_y if style == "cacheado" else eye_y - 0.01
			vol = 0.022
			mat = M_CURLS
		"trancas", "tranca_lateral":
			cut = neck_y - 0.04
			vol = 0.008
			mat = M_CURLS
		_:
			cut = eye_y
	var carded := not _cards.is_empty() and HAIR_CARDS.has(style)
	if carded:
		vol *= 0.18
	# Linha do cabelo em volta da cabeça: testa na frente, acima da orelha dos lados, nuca atrás.
	# Penteado curto para na nuca; comprido segue até "cut".
	var hairline := eye_y + (0.033 if fringe else 0.058) * H / 1.7
	if carded and style in ["black", "afro", "cacheado", "ondulado", "longo", "medio", "topete", "risca_lateral", "coque", "cacheado_curto"]:
		hairline += (0.016 if style in ["black", "afro", "cacheado", "topete", "ondulado", "longo"] else 0.010) * H / 1.7
	if carded and style == "curto": hairline += 0.009 * H / 1.7
	if style in ["black", "afro", "cacheado", "cacheado_curto"]:
		hairline -= 0.014 * clampf(-float(fx.volume), 0.0, 1.0) * H / 1.7
	var side_y := eye_y + 0.014
	var nape := mouth_y - 0.005
	if style == "raspado":
		side_y = eye_y + 0.02
		nape = mouth_y + 0.01
	var long := cut < nape
	if long and not carded:
		side_y = minf(side_y, cut)
		nape = cut
	var col: Color = lk["hair"]
	if carded:
		col = col.darkened(0.08)
	var cz := head.z + 0.01
	var line_at := func(p: Vector3) -> float:
		var az := absf(atan2(p.x - head.x, p.z - cz))
		var temple := 0.006 * sin(minf(az, 0.8) * 3.8)
		temple += 0.00094 * sin(320.0 * p.x + 5.4 * cos(20.0 * p.z))
		temple += 0.0017 * sin(139.0 * p.x + 1.4 * cos(46.0 * p.z)) * smoothstep(0.0, 0.035, p.z - head.z)
		if carded and not fringe:
			temple -= 0.009 * (1.0 - smoothstep(0.6, 1.1, az))
		var l := lerpf(hairline + temple, side_y, smoothstep(0.55, 1.25, az))
		return lerpf(l, nape, smoothstep(1.85, 2.6, az))
	# 1) couro cabeludo: a casca sai da própria pele da cabeça, rente ao crânio (com volume pelo tipo de fio)
	var pd: Dictionary = _parts["pele"]
	var sv: PackedInt32Array = pd["v"]
	var stri: PackedInt32Array = pd["tri"]
	var ear: PackedFloat32Array = _masks.get("orelhas", PackedFloat32Array())
	var neck_cut := neck_y + 0.01
	var map := PackedInt32Array()
	map.resize(sv.size())
	map.fill(-1)
	var dist := PackedFloat32Array()
	dist.resize(sv.size())
	for r in sv.size():
		var p := P[sv[r]]
		if p.y < neck_cut or _region_of(sv[r]) != 3:
			dist[r] = -1.0
			continue
		var d: float = p.y - float(line_at.call(p))
		if ear.size() > r and ear[r] > 0.3:
			d = minf(d, -0.02 * (ear[r] - 0.3) / 0.7 - 0.004)
		dist[r] = d
	if str(fx["gen"]) != "" or str(fx["chapeu"]) != "" or Groom.supported(style):
		J["scalp"] = Hair.scalp_of(P, NS, sv, dist, J, int(lk.badge_code) + 7)
	if bald:
		return
	for r in sv.size():
		if dist[r] < -0.03:
			continue
		var i := sv[r]
		var p := P[i]
		var n := NS[i]
		var off := 0.0018 + (0.00065 + vol * smoothstep(-0.01, 0.07, p.y - eye_y)) * smoothstep(-0.005, 0.022, dist[r])
		var around := atan2(p.x - head.x, p.z - head.z) * 0.09
		var root_col := col
		if style not in ["raspado", "degrade"]:
			var grain := sin(311.0 * p.x + 197.0 * p.z) * cos(149.0 * p.y + float(lk.badge_code))
			var fall := smoothstep(-0.006, 0.016, dist[r] + grain * 0.0027)
			root_col = (lk.skin as Color).lerp(col.darkened(0.09), 0.18 + fall * 0.82)
		if style == "raspado":
			root_col = (lk.skin as Color).lerp(col, 0.42 + 0.22 * smoothstep(0.0, 0.03, dist[r]))
		elif style == "degrade":
			var fade := smoothstep(0.0, 0.039, dist[r])
			root_col = (lk.skin as Color).lerp(col, 0.51 + 0.49 * fade)
		# A coroa nunca pode entrar no crânio ao comprimir ou repartir o
		# cabelo. A base acompanha a pele sob as mechas mesmo em LODs
		# distintos. A ordem dos vértices da pele é a mesma de sv.
		var volume := _hair_volume(p, J)
		if style in Groom.CURL: volume *= 0.42
		if style == "topete": volume *= 0.31
		if style == "pixie": volume *= 0.57
		if str(fx["tinta"]) != "luzes":
			root_col = Hair.tint(root_col, lk["streaks"], fx, p, J)
		var cut_side := Hair.shaved(p, J, fx)
		if cut_side > 0.0:
			# lado raspado: rente, com a pele aparecendo entre os fios
			off = lerpf(off, 0.0009, cut_side)
			root_col = root_col.lerp((lk.skin as Color).lerp(col, 0.50), cut_side)
			volume *= 1.0 - cut_side
		var root := volume * smoothstep(-0.001, 0.018, dist[r])
		root -= n * minf(0.0, n.dot(root))
		if dist[r] > -0.004:
			var strength := smoothstep(-0.004, 0.008, dist[r]) * (0.62 if style == "raspado" else 1.0)
			skin.cols[r] = skin.cols[r].lerp(root_col, strength)
		var vi := o.add(p + n * off + root, n, root_col, mat, Vector2(around, -p.y), [[Bn.CABECA, 1.0]])
		o.uvs[vi] = Vector2(mat, float(HAIR_EDGE))
		o.set_custom(vi, Color(col.r, col.g, col.b, dist[r]), Color(0.0025 if style == "raspado" else 0.005, 0, 0, 0))
		map[r] = vi
	J.front_roots = PackedVector3Array()
	var edge_rng := RandomNumberGenerator.new()
	edge_rng.seed = int(lk.badge_code) + 281
	for t in range(0, stri.size(), 3):
		var a0 := map[stri[t]]
		var b0 := map[stri[t + 1]]
		var c0 := map[stri[t + 2]]
		if a0 < 0 or b0 < 0 or c0 < 0:
			continue
		if maxf(dist[stri[t]], maxf(dist[stri[t + 1]], dist[stri[t + 2]])) < -0.012:
			continue
		var tt := PackedInt32Array([a0, c0, b0])
		o.add_tris(tt, tt, tt)
		if not fringe and style != "raspado" and o.verts[a0].y > eye_y - 0.024:
			var distances := Vector3(dist[stri[t]], dist[stri[t + 2]], dist[stri[t + 1]])
			if distances[distances.min_axis_index()] <= 0 and distances[distances.max_axis_index()] > 0:
				_hair_edge(o, tt, distances, edge_rng, J.front_roots)
	if str(fx.get("chapeu", "")) == "":
		_wisps(o, map, dist, style, int(lk.badge_code))
	# 2) comprido: o molde de cabelo do MakeHuman dá o que cai abaixo da cabeça (atrás e dos lados)
	if not long or carded:
		if not (carded and style in ["rabo", "coque"]):
			_hair_extras(o, head, style, col, mat)
		return
	var hd: Dictionary = _parts["cabelo"]
	var hv: PackedInt32Array = hd["v"]
	var pos := PackedVector3Array()
	for i in hv:
		pos.append(P[i])
	var tri: PackedInt32Array = hd["tri"]
	for k in 2:
		var rr := _subdivide(pos, tri)
		pos = rr[0]
		tri = rr[1]
	var N := PackedVector3Array()
	N.resize(pos.size())
	for t in range(0, tri.size(), 3):
		var fn := (pos[tri[t + 1]] - pos[tri[t]]).cross(pos[tri[t + 2]] - pos[tri[t]])
		for q in 3:
			N[tri[t + q]] += fn
	var hmap := PackedInt32Array()
	hmap.resize(pos.size())
	var top_y := eye_y + 0.01
	for r in pos.size():
		var p := pos[r]
		var n := N[r].normalized()
		var az := absf(atan2(p.x - head.x, p.z - cz))
		# só a parte que cai: do alto da orelha para baixo e nunca na frente do rosto
		var d := minf(p.y - cut, top_y - p.y)
		if az < 1.0:
			d = minf(d, (az - 1.0) * 0.2)
		var vi := o.add(p + n * vol * 0.5, n, col, mat, Vector2(atan2(p.x - head.x, p.z - head.z) * 0.09, -p.y), [[Bn.CABECA, 1.0]])
		o.uvs[vi] = Vector2(mat, float(HAIR_EDGE))
		o.set_custom(vi, Color(col.r, col.g, col.b, d), Color(0.012, 0, 0, 0))
		hmap[r] = vi
	for t in range(0, tri.size(), 3):
		var tt := PackedInt32Array([hmap[tri[t]], hmap[tri[t + 2]], hmap[tri[t + 1]]])
		o.add_tris(tt, tt, tt)
	_hair_extras(o, head, style, col, mat)


static func _hair_extras(o: MO, head: Vector3, style: String, col: Color, mat: int) -> void:
	if style in ["rabo", "coque"]:
		var back := head + Vector3(0, -0.01 if style == "coque" else -0.04, -0.11)
		var mb_r := 0.045 if style == "coque" else 0.035
		_blob(o, back + (Vector3(0, 0.04, -0.01) if style == "coque" else Vector3.ZERO), Vector3(mb_r, mb_r, mb_r), col, mat)
		if style == "rabo":
			_blob(o, back + Vector3(0, -0.09, -0.02), Vector3(0.03, 0.09, 0.03), col, mat)


## Relógio, crachá, gravata, brincos, colar e headset: os mesmos do corpo antigo, apoiados nos
## pontos deste corpo (frente da roupa, orelhas e topo da cabeça).
static func _accessories(o: MO, P: PackedVector3Array, NT: PackedVector3Array, J: Dictionary, j: Dictionary, lk: Dictionary, fit: Dictionary, g: Array, modeled_top := false) -> void:
	if (lk.get("acc", []) as Array).is_empty():
		return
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
	HumanBuilder.accessories_on(o, j, lk, g, V, torso, hp)
	_jewels(o, P, J, lk, hp, eye_y)


## Argola, alargador, piercings e gargantilha, medidos na pele deste corpo.
static func _jewels(o: MO, P: PackedVector3Array, J: Dictionary, lk: Dictionary, hp: Dictionary, eye_y: float) -> void:
	var acc: Array = lk["acc"]
	var metal: Color = lk["metal_col"]
	var hb := [[Bn.CABECA, 1.0]]
	var mouth: Vector3 = J["mouth_c"]
	for s: int in [1, -1]:
		var lobe: Vector3 = hp["lobe"][s]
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
	for k in 19:
		var a := arc * k / 18.0 + PI * 0.5
		pts.append(c + (u.normalized() * cos(a) + v.normalized() * sin(a)) * rad)
	HumanBuilder._tube(o, pts, thick, col, HumanBuilder.M_METAL, bw, 1.0, 6)


## Cada triângulo vira quatro (pontos médios compartilhados entre vizinhos).
static func _subdivide(pos: PackedVector3Array, tri: PackedInt32Array) -> Array:
	var out := pos.duplicate()
	var mids := {}
	var nt := PackedInt32Array()
	for t in range(0, tri.size(), 3):
		var m := []
		for e in 3:
			var a := tri[t + e]
			var b := tri[t + (e + 1) % 3]
			var key := Vector2i(mini(a, b), maxi(a, b))
			if not mids.has(key):
				mids[key] = out.size()
				out.append((out[a] + out[b]) * 0.5)
			m.append(mids[key])
		var a0 := tri[t]
		var b0 := tri[t + 1]
		var c0 := tri[t + 2]
		nt.append_array(PackedInt32Array([a0, m[0], m[2], m[0], b0, m[1], m[2], m[1], c0, m[0], m[1], m[2]]))
	return [out, nt]


static func _blob(o: MO, c: Vector3, r: Vector3, col: Color, mat: int) -> void:
	var rows := 7
	var segs := 12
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
	var radius := 0.0021 if sun else 0.0015
	var exponent := 0.76
	if kind == "quadrado":
		exponent = 0.45
		radius = 0.0022
		height = width * 0.73
	elif kind == "redondo":
		exponent = 1.0
		width *= 0.87
		height = width
		radius = 0.0012
	var bridge: Array = []
	for side: int in [1, -1]:
		var eye := el if side == 1 else er
		var center := Vector3(eye.x, eye.y - 0.003, front)
		var rim := []
		for k in 25:
			var a := TAU * float(k) / 24.0
			var x := signf(cos(a)) * pow(absf(cos(a)), exponent)
			var y := signf(sin(a)) * pow(absf(sin(a)), exponent)
			rim.append(center + Vector3(x * width, y * height, -0.002 * x * x))
		HumanBuilder._tube(o, rim, radius, col, M_METAL, hb, 1.0, 6)
		if sun:
			HumanBuilder._blob(o, center, Vector3(width, height, 0.002), Color("1e2736"), M_METAL, hb, 5, 16)
		bridge.append(center + Vector3(-side * width, 0.004, -0.002))
		var hinge := center + Vector3(side * width, 0.005, -0.002)
		var temple := eye + Vector3(side * 0.043, 0.007, -0.056) * float(j.H) / 1.7
		HumanBuilder._tube(o, [hinge, hinge + Vector3(side * 0.007, 0, -0.003), temple,
			temple + Vector3(0, -0.011, -0.018)], radius, col, M_METAL, hb, 1.25, 6)
		HumanBuilder._box(o, hinge, Vector3(0.0023, 0.0013, 0.002), metal, M_METAL, hb)
	var peak := (bridge[0] as Vector3).lerp(bridge[1], 0.5) + Vector3(0, 0.003, 0.003)
	HumanBuilder._tube(o, [bridge[0], peak, bridge[1]], radius, col, M_METAL, hb)
