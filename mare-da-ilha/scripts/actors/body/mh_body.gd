class_name MhBody
extends RefCounted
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
static var _parts: Dictionary = {}
static var _joints: Dictionary = {}
static var _vref: Dictionary = {}
static var _masks: Dictionary = {}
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
	"camiseta": ["female_casualsuit01", "male_casualsuit06"], "camiseta_longa": ["female_casualsuit01", "male_casualsuit02"],
	"baby_look": ["female_casualsuit02", "male_casualsuit04"], "cropped": ["female_casualsuit02", "male_casualsuit04"],
	"camisa_polo": ["female_casualsuit01", "male_casualsuit04"], "camisa": ["female_elegantsuit01", "male_casualsuit03"],
	"camisa_curta": ["female_elegantsuit01", "male_casualsuit03"], "farda": ["female_elegantsuit01", "male_casualsuit03"],
	"blusa_social": ["female_elegantsuit01", "male_casualsuit03"], "moletom": ["male_casualsuit05", "male_casualsuit05"],
}
const BOTTOMS := {
	"calca_jeans": ["female_casualsuit01", "male_casualsuit03"], "calca_social": ["male_elegantsuit01", "male_elegantsuit01"],
	"calca_moletom": ["female_casualsuit01", "male_casualsuit03"], "bermuda": ["female_casualsuit02", "female_casualsuit02"],
	"bermuda_jeans": ["female_casualsuit02", "female_casualsuit02"], "short": ["female_casualsuit02", "female_casualsuit02"],
	"short_jeans": ["female_casualsuit02", "female_casualsuit02"], "saia_social": ["female_elegantsuit01", "female_elegantsuit01"],
}
## Como a textura da peça entra: 0 só dobras e relevo (cor lisa), 0.5 com o desbotado do jeans,
## 1 terno (o escuro pega a cor, camisa e gravata ficam como são)
const DENIM := ["calca_jeans", "bermuda_jeans", "short_jeans"]
static var _skin_arr: Texture2DArray = null
static var _card_mats: Dictionary = {}
## Física do cabelo (tools/humanos/fisica_cabelo.py): por ponto, pai, ordem, distância ao couro e 4 ligações
static var _fis: Dictionary = {}
static var _fisb := PackedInt32Array()
static var _viz_cartao: Dictionary = {}
## Cabeça subdividida (tools/humanos/rosto_fino.py): receita dos vértices novos sobre a malha base
static var _fino: Dictionary = {}
static var _justa: Dictionary = {}      # o mesmo para a roupa colada
static var _trava := Mutex.new()
## Quanto o penteado se segura: [rigidez entre pontos vizinhos, volta ao penteado]. Vale para a ponta.
const FIO_ESC := {"long01": 3.2, "ponytail01": 1.5}
const FIOS := {
	"long01": [0.030, 0.004], "ponytail01": [0.045, 0.006], "braid01": [0.16, 0.008], "tranca_francesa": [0.16, 0.008],
	"bob01": [0.08, 0.02], "bob02": [0.08, 0.02], "blunt_bob": [0.08, 0.02], "blunt_bob_franja": [0.08, 0.02], "bob_curvo": [0.10, 0.025], "bob_invertido": [0.10, 0.025],
	"surf_curto": [0.45, 0.14], "surf_medio": [0.16, 0.030], "surf_rabo": [0.06, 0.008], "surf_tranca": [0.20, 0.010], "surf_longo": [0.035, 0.005],
	"curto_baguncado": [0.20, 0.035], "coque_solto": [0.35, 0.10], "afro01": [0.45, 0.12],
}
const SKIN_LAYERS := ["jovem_f", "jovem_m", "meia_f", "meia_m", "velho_f", "velho_m"]
## Penteado do jogo -> cartão de cabelo do MakeHuman (lista: escolhe pelo nome da pessoa)
const HAIR_CARDS := {
	"curto": ["short02", "short01", "curto_baguncado"], "social": ["short02"], "militar": ["short02"], "rente": ["short02"],
	"topete": ["short04", "hair_05"], "chanel": ["blunt_bob_franja", "bob02"], "medio": ["bob_curvo", "bob_invertido", "blunt_bob"],
	"repicado": ["bob01"], "longo": ["long01"], "solto": ["long01"], "liso_longo": ["long01"], "comprido": ["long01"],
	"rabo": ["ponytail01"], "black": ["afro01"], "afro": ["afro01"], "cacheado": ["afro01"],
	"cacheado_curto": ["short01"], "trancas": ["tranca_francesa"], "coque": ["coque_solto"],
}


## Dados prontos? Carrega na primeira chamada (chame na thread principal: HumanBuilder.warm_up).
static func available() -> bool:
	if _ok == -1:
		_ok = 1 if _load() else 0
	return _ok == 1 and bool(_cfg.get("ativo", true))


static func _load() -> bool:
	_cfg = _read_json("res://data/makehuman.json")
	if _cfg.is_empty() or not FileAccess.file_exists(DIR + "malha.json"):
		return false
	var mesh: Dictionary = _read_json(DIR + "malha.json")
	if mesh.is_empty():
		return false
	var n := int(mesh["vertices"])
	var raw := FileAccess.get_file_as_bytes(DIR + "base.bin")
	var f := raw.to_float32_array()
	_base.resize(n)
	for i in n:
		_base[i] = Vector3(f[i * 3], f[i * 3 + 1], f[i * 3 + 2])
	var wb := FileAccess.get_file_as_bytes(DIR + "pesos.bin")
	_bones.resize(n * 4)
	_weights.resize(n * 4)
	for i in n:
		var o := i * 32
		for k in 4:
			_bones[i * 4 + k] = wb.decode_s32(o + k * 4)
			_weights[i * 4 + k] = wb.decode_float(o + 16 + k * 4)
	for k: String in mesh["partes"]:
		var pd: Dictionary = mesh["partes"][k]
		var uvf := PackedFloat32Array(pd["uv"])
		var uv := PackedVector2Array()
		uv.resize(uvf.size() / 2)
		for i in uv.size():
			uv[i] = Vector2(uvf[i * 2], uvf[i * 2 + 1])
		_parts[k] = {"v": PackedInt32Array(pd["v"]), "uv": uv, "tri": PackedInt32Array(pd["tri"])}
	for k: String in mesh["juntas"]:
		_joints[k] = PackedInt32Array(mesh["juntas"][k])
	_vref = mesh.get("vertices_ref", {})
	for k: String in mesh.get("mascaras", {}):
		_masks[k] = PackedFloat32Array(mesh["mascaras"][k])
	_cards = _read_json(DIR + "cartoes.json")
	_fis = _read_json(DIR + "cabelo_fisica.json")
	_fisb = FileAccess.get_file_as_bytes(DIR + "cabelo_fisica.bin").to_int32_array()
	_fino = _carrega_fino("rosto_fino", "pele")
	_justa = _carrega_fino("justa_fina", "justa")
	_clothes = _read_json(DIR + "roupas.json")
	_tindex = _read_json(DIR + "alvos.json")
	_tbuf = FileAccess.get_file_as_bytes(DIR + "alvos.bin")
	return not _tindex.is_empty() and _tbuf.size() > 0


static func _carrega_fino(nome: String, parte: String) -> Dictionary:
	var d := _read_json(DIR + nome + ".json")
	if d.is_empty():
		return {}
	var b := FileAccess.get_file_as_bytes(DIR + nome + ".bin")
	var r := {"n": int(d["n"]), "solda_n": int(d["solda_n"])}
	for k: String in ["ini", "idx", "pes", "pais", "pesos", "tri", "solda", "faces"]:
		var f := b.slice(int(d[k][0]), int(d[k][0]) + int(d[k][1]))
		if k in ["pes", "pesos"]:
			r[k] = f.to_float32_array()
		else:
			r[k] = f.to_int32_array()
	var tira := PackedByteArray()          # faces da malha base que a cabeça fina substitui
	tira.resize((_parts[parte]["tri"] as PackedInt32Array).size() / 6)
	for q: int in r["faces"] as PackedInt32Array:
		tira[q] = 1
	r["tira"] = tira
	return r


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


# ------------------------------------------------------------------ forma (sistema macro)

const FEMININO := {"mandibula": -0.30, "queixo": -0.25, "sobrancelha_osso": -0.40, "pescoco": -0.35, "olhos_tam": 0.22, "labios": 0.20, "labio_sup": 0.25, "nariz_larg": -0.15}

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
	if float(j["fem"]) > 0.5:             # corpo de atleta endurece o rosto: devolve o traço feminino
		for g3: String in FEMININO:
			genes[g3] = float(genes.get(g3, 0.0)) + float(FEMININO[g3])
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
	# rosto em repouso: boca fechada (sem fresta de dente) e pálpebra encostando na íris
	T[Bn.MANDIBULA] = _rot_about(J["mouth"], Quaternion(Vector3.RIGHT, deg_to_rad(-0.8)))
	T[Bn.PALPEBRA_E] = _rot_about(J["l-eye"], Quaternion(Vector3.RIGHT, deg_to_rad(1.5)))
	T[Bn.PALPEBRA_D] = _rot_about(J["r-eye"], Quaternion(Vector3.RIGHT, deg_to_rad(1.5)))
	# expressão neutra: canto da boca e começo da sobrancelha um pouco mais altos (sem cara fechada)
	T[Bn.BOCA_E] = Transform3D(Basis.IDENTITY, Vector3(0.0006, 0.0016, 0))
	T[Bn.BOCA_D] = Transform3D(Basis.IDENTITY, Vector3(-0.0006, 0.0016, 0))
	T[Bn.SOBRANCELHA_E] = Transform3D(Basis.IDENTITY, Vector3(0, 0.0022, 0))
	T[Bn.SOBRANCELHA_D] = T[Bn.SOBRANCELHA_E]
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
	var fit := HumanBuilder._outfit(p, j, lk)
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
	# "joint-mouth" do MakeHuman é o pivô da mandíbula; a boca de verdade fica entre os cantos
	var cl: int = _vref.get("risorius03.L.tail", -1)
	var cr: int = _vref.get("risorius03.R.tail", -1)
	J["mouth_c"] = (P[cl] + P[cr]) * 0.5 if cl >= 0 and cr >= 0 else (J["mouth"] as Vector3) - Vector3(0, 0.035, 0)
	var g := _skeleton(J, P)
	_fill_j(j, J, g, P)
	# normais por vértice do MakeHuman (as costuras de UV não quebram a normal)
	var N := _normals(P, ["pele"])
	var ob := MO.new()
	var ow := MO.new()
	# roupas modeladas: o que tiver peça do MakeHuman sai da casca e esconde a pele por baixo
	var pj := p.duplicate()
	pj["_j"] = j
	var plan := _garment_plan(pj, fit, lk)
	var fit_shell := fit.duplicate()
	for g2: Dictionary in plan:
		fit_shell[g2["slot"]] = {} if g2["slot"] != "shoe" else {"forma": ""}
	var hide_base := _hidden_base(P, j, plan)
	var cover := _coverage(P, J, j, fit_shell, lk)
	cover["lining"] = (fit_shell["bottom"] as Dictionary).has("saia") or (fit_shell["top"] as Dictionary).has("saia")
	cover["hide_base"] = hide_base
	cover["solto"] = (fit_shell["bottom"] as Dictionary).get("solto", false)
	var com_cartao := _tem_cartao(p, lk)
	if com_cartao:
		lk["linha_cabelo"] = _linha_cabelo(J, _borda_do_cartao(P, J, p, lk), str(p.get("cartao", "")).begins_with("surf_"))
	_skin(ob, P, N, J, j, lk, cover)
	_eyes(ob, P, J, lk)
	_mouth_parts(ob, P)
	var NT := _normals(P, ["justa"])
	_garments(ow, P, NT, J, j, lk, fit_shell, cover)
	_skirt(ow, P, j, lk, fit_shell)
	if not com_cartao:
		_hair(ow, P, N, J, j, lk)
	_glasses(ow, J, j, lk)
	_accessories(ow, P, NT, J, j, lk, fit, g, not plan.is_empty() and (plan[0] as Dictionary)["slot"] == "top")
	ob.normals_from_tris()
	ow.normals_from_tris()
	var arr := ob.to_arrays()
	var surfaces: Array = [{"arrays": arr, "lods": _lods(arr), "wear": false}]
	if ow.verts.size() > 0:
		var arr2 := ow.to_arrays()
		surfaces.append({"arrays": arr2, "lods": _lods(arr2), "wear": true})
	for g3: Dictionary in plan:
		var og := MO.new()
		_proxy(og, P, J, _clothes[g3["outfit"]], g3["col"], g3["parts"], float(g3["mode"]), false,
			float(g3.get("clip", -INF)), g3.get("pull", []))
		if og.verts.size() > 0:
			surfaces.append({"arrays": og.to_arrays(), "lods": _lods(og.to_arrays()), "wear": true, "card": "roupa:" + str(g3["outfit"])})
	for cd: Array in _card_list(p, lk):
		var oc := MO.new()
		_card(oc, P, J, str(cd[0]), cd[1])
		if oc.verts.size() > 0:
			var sf := {"arrays": oc.to_arrays(), "lods": {}, "wear": true, "card": cd[0]}
			var sim := _sim_cabelo(str(cd[0]), P, oc)
			if not sim.is_empty():
				sf["sim"] = sim
			surfaces.append(sf)
	if (fit_shell["bottom"] as Dictionary).get("solto", false):
		var ob2 := MO.new()
		var simc := _calcao(ob2, P, NT, J, j, lk, fit_shell["bottom"], cover["bottom"])
		surfaces.append({"arrays": ob2.to_arrays(), "lods": {}, "wear": true, "sim": simc})
	j["cranio"] = _cranio(P, J)
	var face := {}
	if _skin_arr != null:
		var age := float(p.get("idade", 30))
		var band := 0 if age < 46.0 else (1 if age < 56.0 else 2)
		face["skin_layer"] = float(band * 2 + (1 if str(p.get("sexo", "f")) == "m" else 0))
	return {"surfaces": surfaces, "j": j, "face": face, "bones": g}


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
		m.shader = load("res://assets/shaders/character_cards.gdshader")
		# os penteados feitos no Blender (surf_*) dividem uma textura de fios
		var img := _image(DIR + "cartao_%s.png" % ("surf" if name.begins_with("surf_") else name))
		if img != null:
			m.set_shader_parameter("tex", ImageTexture.create_from_image(img))
		if name == "cilios":
			m.set_shader_parameter("alpha_cut", 0.3)
			m.set_shader_parameter("aniso", 0.0)
		elif name.begins_with("sobrancelha"):
			m.set_shader_parameter("alpha_cut", 0.35)
			m.set_shader_parameter("aniso", 0.2)
			m.set_shader_parameter("base_spec", 0.2)
		else:
			# cabelo: corte mais alto (mechas mais finas) e as pontas numa segunda passada macia
			m.set_shader_parameter("alpha_cut", 0.5)
			if name in ["braid01", "tranca_francesa", "coque_solto"]:
				m.set_shader_parameter("fio_k", 0.45)
			m.set_shader_parameter("fio_esc", FIO_ESC.get(name, 1.0))
			var soft := ShaderMaterial.new()
			soft.set_shader_parameter("fio_esc", FIO_ESC.get(name, 1.0))
			soft.shader = load("res://assets/shaders/character_cards_soft.gdshader")
			soft.set_shader_parameter("tex", m.get_shader_parameter("tex"))
			soft.set_shader_parameter("alpha_cut", 0.5)
			soft.set_shader_parameter("fio_k", 0.45 if name in ["braid01", "tranca_francesa", "coque_solto"] else 1.0)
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
	if TOPS.has(top_id) and not (fit["top"] as Dictionary).is_empty():
		out.append({"slot": "top", "outfit": TOPS[top_id][si], "parts": [0], "col": (lk["top_style"] as Dictionary)["col"], "mode": 0.0})
	if BOTTOMS.has(bot_id) and not (fit["bottom"] as Dictionary).is_empty() and not (fit["top"] as Dictionary).has("saia"):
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
	# camisa para dentro: a barra some abaixo da cintura (fica dentro da calça ou da saia).
	# Camiseta por fora: a calça encosta no corpo onde a barra passa por cima.
	var j: Dictionary = p.get("_j", {})
	var crotch := float(j.get("crotch", 0.8))
	var waist := crotch + 1.9 * (float(j.get("waist", 1.0)) - crotch) / 2.35
	var tucked := bool((fit["top"] as Dictionary).get("para_dentro", false))
	var has_bottom := not (fit["bottom"] as Dictionary).is_empty()
	for g: Dictionary in out:
		var bottom_modeled := false
		for g5: Dictionary in out:
			bottom_modeled = bottom_modeled or g5["slot"] == "bottom"
		# por cima de casca (legging, saia feita aqui) a barra também vai para dentro: a casca é
		# colada no corpo e a camiseta atravessaria
		if g["slot"] == "top" and has_bottom and (tucked or (fit["bottom"] as Dictionary).has("saia") or not bottom_modeled):
			# some um pouco abaixo do cós da peça de baixo
			var cos := crotch + float((fit["bottom"] as Dictionary).get("cos", 1.9)) * (float(j.get("waist", 1.0)) - crotch) / 2.35
			var modeled_bottom := false
			for g4: Dictionary in out:
				modeled_bottom = modeled_bottom or g4["slot"] == "bottom"
			g["clip"] = (waist if modeled_bottom else maxf(waist, cos)) - 0.03
		if g["slot"] == "bottom" and not tucked and not (fit["top"] as Dictionary).is_empty():
			g["pull"] = [waist - 0.12, waist + 0.15, 0.7]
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
					ok = y > waist - 0.05
				"bottom":
					ok = y < waist + 0.05 and y > ank - 0.02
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
		var img := _image(DIR + "roupa_%s.png" % outfit)
		if img != null:
			m.set_shader_parameter("tex", ImageTexture.create_from_image(img))
		var nimg := _image(DIR + "roupa_%s_n.png" % outfit)
		if nimg != null:
			m.set_shader_parameter("tex_n", ImageTexture.create_from_image(nimg))
			m.set_shader_parameter("use_n", true)
		var leather := outfit.begins_with("shoes")
		m.set_shader_parameter("base_rough", 0.45 if leather else 0.85)
		m.set_shader_parameter("base_spec", 0.45 if leather else 0.25)
		_cloth_mats[outfit] = m
	return _cloth_mats[outfit]


## Cabelo em cartões: o couro vai pintado na pele e não precisa da casca por baixo.
static func _tem_cartao(p: Dictionary, lk: Dictionary) -> bool:
	for cd: Array in _card_list(p, lk):
		if not str(cd[0]).begins_with("sobrancelha") and str(cd[0]) != "cilios":
			return true
	return false


## Onde o cartão de cabelo começa na testa, por ângulo (24 faixas de 5 graus de cada lado da frente):
## o ponto mais baixo do cartão que ainda está rente à pele. INF onde não dá para saber.
static func _borda_do_cartao(P: PackedVector3Array, J: Dictionary, p: Dictionary, lk: Dictionary) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(24)
	out.fill(INF)
	var nome := ""
	for cd: Array in _card_list(p, lk):
		if not str(cd[0]).begins_with("sobrancelha") and str(cd[0]) != "cilios":
			nome = str(cd[0])
	if nome == "":
		return out
	var c := (J["head"] as Vector3) + Vector3(0, 0.05, 0.01)
	var pele := {}
	for i in _parts["pele"]["v"] as PackedInt32Array:
		var d := P[i] - c
		if d.y > -0.05 and d.z > -0.02:
			var ch := Vector2i(int(floor(rad_to_deg(atan2(d.x, d.z)) / 6.0)), int(floor(rad_to_deg(asin(clampf(d.y / d.length(), -1.0, 1.0))) / 6.0)))
			pele[ch] = maxf(float(pele.get(ch, 0.0)), d.length())
	for q: Vector3 in _proxy_pontos(P, _cards[nome]):
		var d := q - c
		if d.z < 0.0 or d.y < 0.0:
			continue
		var az := rad_to_deg(atan2(d.x, d.z))
		var ch := Vector2i(int(floor(az / 6.0)), int(floor(rad_to_deg(asin(clampf(d.y / d.length(), -1.0, 1.0))) / 6.0)))
		if d.length() - float(pele.get(ch, 0.0)) < 0.016:
			var k := clampi(int(absf(az) / 5.0), 0, 23)
			out[k] = minf(out[k], q.y)
	return out


## Linha do cabelo em volta da cabeça: testa com as entradas, costeleta, por cima da orelha e nuca.
## Devolve a distância com sinal (positiva = tem cabelo).
static func _linha_cabelo(J: Dictionary, borda: PackedFloat32Array, surf := false) -> Callable:
	var head: Vector3 = J["head"]
	var eye_y := ((J["l-eye"] as Vector3).y + (J["r-eye"] as Vector3).y) * 0.5
	var mouth_y := (J["mouth_c"] as Vector3).y
	var cz := head.z + 0.01
	if surf:                # os penteados do Blender medem o ângulo pelo meio do crânio
		cz = (J["l-eye"] as Vector3).z - 0.072
	# na frente, a raiz nasce 4 mm abaixo de onde o cartão começa
	var tab := PackedFloat32Array()
	for k in 24:
		var y := eye_y + 0.066
		if k < borda.size() and borda[k] < INF:
			y = clampf(borda[k] - 0.004, eye_y + 0.050, eye_y + 0.086)
		tab.append(y)
	for it in 2:
		var t2 := tab.duplicate()
		for k in 24:
			t2[k] = (tab[maxi(k - 1, 0)] + tab[k] * 2.0 + tab[mini(k + 1, 23)]) * 0.25
		tab = t2
	return func(p: Vector3) -> float:
		var az := absf(atan2(p.x - head.x, p.z - cz))
		var f := clampf(rad_to_deg(az) / 5.0 - 0.5, 0.0, 22.99)
		var l := lerpf(tab[int(f)], tab[int(f) + 1], f - int(f))
		l = lerpf(l, eye_y + (-0.010 if surf else 0.012), smoothstep(0.80, 1.18, az))
		l = lerpf(l, eye_y + (0.004 if surf else 0.022), smoothstep(1.30, 1.55, az))
		l = lerpf(l, mouth_y - 0.004, smoothstep(1.75, 2.5, az))
		return p.y - l


## Quais cartões esta pessoa usa e com que cor: cabelo pelo penteado, sobrancelha e cílios.
static func _card_list(p: Dictionary, lk: Dictionary) -> Array:
	var out: Array = []
	if _cards.is_empty():
		return out
	var hair: Color = lk["hair"]
	var style := str(lk.get("hair_style", "curto"))
	var opts: Array = HAIR_CARDS.get(style, [])
	if p.has("cartao"):
		opts = [str(p["cartao"])]
	elif str(p.get("sexo", "")) == "f" and style == "curto":
		opts = ["short03"]
	if not opts.is_empty():
		var pick: String = opts[absi(str(p.get("nome", "")).hash()) % opts.size()]
		if _cards.has(pick):
			out.append([pick, hair])
	var thin := str(p.get("sexo", "")) == "f"
	out.append(["sobrancelha_fina" if thin else "sobrancelha", _cor_raiz(lk.get("brow", hair)).darkened(0.18)])
	out.append(["cilios", Color(0.05, 0.04, 0.035)])
	return out


## Monta um cartão do MakeHuman preso à malha deste corpo: cada vértice é a soma de três vértices
## da malha base com pesos, mais um deslocamento na escala da cabeça (o formato .mhclo).
static func _card(o: MO, P: PackedVector3Array, J: Dictionary, name: String, col: Color) -> void:
	_proxy(o, P, J, _cards[name], col, [], 1.0, true)


## Medidas do crânio desta pessoa, para o cabelo não atravessar a cabeça.
static func _cranio(P: PackedVector3Array, J: Dictionary) -> Dictionary:
	var ey := ((J["l-eye"] as Vector3).y + (J["r-eye"] as Vector3).y) * 0.5
	var c := {"topo": -INF, "rx": 0.0, "zf": -INF, "zt": INF}
	for i in _parts["pele"]["v"] as PackedInt32Array:
		var p := P[i]
		if p.y < ey + 0.03:
			continue
		c["topo"] = maxf(c["topo"], p.y)
		c["rx"] = maxf(c["rx"], absf(p.x))
		c["zf"] = maxf(c["zf"], p.z)
		c["zt"] = minf(c["zt"], p.z)
	return c


## Dados do cabelo para o vento: onde cada ponto pende, quanto o fio mede e quanto o penteado segura.
static func _sim_cabelo(nome: String, P: PackedVector3Array, o: MO) -> Dictionary:
	if not _fis.has(nome):
		return {}
	var cd: Dictionary = _cards[nome]
	var pos := _proxy_pontos(P, cd)
	var n := pos.size()
	var ini := int(_fis[nome]["ini"]) * 7
	var pv: Array = cd["pv"]
	var nr := pv.size()
	var rend := PackedFloat32Array()
	rend.resize(nr * 4)
	var de := PackedInt32Array()          # um vértice de cada ponto (para pesos e normal)
	de.resize(n)
	de.fill(0)
	var ids := PackedInt32Array()
	ids.resize(nr)
	for r in nr:
		var i := int(pv[r])
		ids[r] = i
		de[i] = r
		var m := o.norms[r]
		rend[r * 4] = m.x
		rend[r * 4 + 1] = m.y
		rend[r * 4 + 2] = m.z
	var idb := ids.to_byte_array().to_float32_array()      # o índice viaja nos bits do quarto número
	for r in nr:
		rend[r * 4 + 3] = idb[r]
	var fio: Array = FIOS.get(nome, [0.45, 0.10])
	var rest := PackedFloat32Array()
	rest.resize(n * 12)
	var lig := PackedInt32Array()
	lig.resize(n * 4)
	var L := PackedFloat32Array()
	L.resize(n)
	var raiz := PackedInt32Array()
	raiz.resize(n)
	var dist := _fisb.slice(ini, ini + n * 7).to_byte_array().to_float32_array()
	for k in n:
		var i := _fisb[ini + k * 7 + 1]
		var pai := _fisb[ini + i * 7]
		raiz[i] = i if pai < 0 else raiz[pai]
		L[i] = 0.0 if pai < 0 else L[pai] + pos[i].distance_to(pos[pai]) * 1.02
		var d := dist[i * 7 + 2]
		var r := de[i]
		var m := o.norms[r]
		var solta := smoothstep(0.006, 0.030, d) * smoothstep(0.0, 0.05, L[i])
		var q := i * 12
		rest[q] = pos[i].x
		rest[q + 1] = pos[i].y
		rest[q + 2] = pos[i].z
		rest[q + 3] = L[i]
		rest[q + 4] = m.x
		rest[q + 5] = m.y
		rest[q + 6] = m.z
		rest[q + 7] = minf(d, 0.12)
		rest[q + 8] = L[i]
		rest[q + 9] = lerpf(0.75, fio[0], solta)
		rest[q + 10] = lerpf(0.55, fio[1], solta)
		rest[q + 11] = 0.35 + 0.65 * solta
		lig[i * 4] = pai
		lig[i * 4 + 1] = raiz[i]
		_pesos_em_bytes(o, r, lig, i * 4 + 2)
	_trava.lock()
	if not _viz_cartao.has(nome):
		var adj := PackedInt32Array()
		adj.resize(n * 16)
		adj.fill(-1)
		var cnt := PackedByteArray()
		cnt.resize(n)
		var tri: Array = cd["tri"]
		var viu := {}
		for t in range(0, tri.size(), 3):
			for k in 3:
				var a := ids[int(tri[t + k])]
				var b := ids[int(tri[t + (k + 1) % 3])]
				var ch := mini(a, b) * n + maxi(a, b)
				if a == b or viu.has(ch):
					continue
				viu[ch] = true
				if cnt[a] < 12:
					adj[a * 16 + cnt[a]] = b
					cnt[a] += 1
				if cnt[b] < 12:
					adj[b * 16 + cnt[b]] = a
					cnt[b] += 1
		for i in n:
			for k in 4:
				adj[i * 16 + 12 + k] = _fisb[ini + i * 7 + 3 + k]
		_viz_cartao[nome] = adj
	var viz: PackedInt32Array = _viz_cartao[nome]
	_trava.unlock()
	return {"cabelo": true, "nome": nome, "n": n, "nr": nr, "rest": rest, "lig": lig, "rend": rend, "adj": viz}


## Quatro ossos e quatro pesos de um vértice em dois inteiros (ossos do rosto viram cabeça, dedos viram mão).
static func _pesos_em_bytes(o: MO, r: int, lig: PackedInt32Array, em: int) -> void:
	var b := PackedByteArray()
	b.resize(8)
	for k in 4:
		var os := o.bones[r * 4 + k]
		while os >= Bn.MAIN:
			os = Bn.PARENTS[os]
		b[k] = os
		b[k + 4] = int(round(o.weights[r * 4 + k] * 255.0))
	lig[em] = b.decode_s32(0)
	lig[em + 1] = b.decode_s32(4)


## Calção de surf de verdade: cós justo, perna larga e reta que balança. Malha própria, mais fina que
## a do corpo, com os dados da física. Devolve o sim do Vento.
static func _calcao(o: MO, P: PackedVector3Array, NT: PackedVector3Array, J: Dictionary, j: Dictionary, lk: Dictionary, b: Dictionary, dist: PackedFloat32Array) -> Dictionary:
	var st: Dictionary = lk["bottom_style"]
	var u := float(j["H"]) / 1.75
	var pd: Dictionary = _parts["justa"]
	var v: PackedInt32Array = pd["v"]
	var uv: PackedVector2Array = pd["uv"]
	var tri: PackedInt32Array = pd["tri"]
	var off := 0.0045 + float(b.get("folga", 0.01)) * 0.40
	var perna := float(b.get("perna", 3.5)) / 8.0 * (float(j["hip"]) - float(j["ankle"]))
	var larg := float(b.get("largura", 1.0))
	# pontos (sem as costuras de UV) e vértices desenhados
	var no := {}                       # índice do molde -> ponto
	var C := PackedVector3Array()
	var ex := PackedVector4Array()     # distância até a borda, folga livre, x de repouso, z da normal
	var pe: Array = []                 # pesos por ponto
	var B := PackedVector3Array()      # pele (ou lycra) por baixo e a normal dela
	var BN := PackedVector3Array()
	var rv := {}                       # vértice do molde -> vértice novo
	var rn := PackedInt32Array()       # vértice novo -> ponto
	var ru := PackedVector2Array()
	var T := PackedInt32Array()
	for t in range(0, tri.size(), 3):
		if maxf(dist[v[tri[t]]], maxf(dist[v[tri[t + 1]]], dist[v[tri[t + 2]]])) <= -Wear.MARGIN:
			continue
		for k in 3:
			var r := tri[t + k]
			var i := v[r]
			if not no.has(i):
				no[i] = C.size()
				var p := P[i]
				var nn := NT[i]
				var q := p + nn * off
				var livre := 0.003
				var rg := _region_of(i)
				if rg == 2 or rg == 4:
					var s := "l" if p.x > 0.0 else "r"
					var a: Vector3 = J[s + "-upper-leg"]
					var kn: Vector3 = J[s + "-knee"]
					var ab := kn - a
					var tt := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
					var al := (p - a).dot(ab) / ab.length()
					var fz := clampf(al / perna, 0.0, 1.1)
					var on := a + ab * tt
					var dv := p - on
					var rr := dv.length()
					var quer := maxf(lerpf(0.092, 0.112, smoothstep(0.1, 1.0, fz)) * u * larg, rr + lerpf(off, 0.012, fz))
					if rr > 1e-4:
						q = p.lerp(on + dv / rr * quer, smoothstep(0.0, 0.35, fz)) if quer > rr else q
						if absf(q.x) < 0.004 or signf(q.x) != signf(p.x):
							q.x = signf(p.x) * 0.004
					livre = 0.003 + smoothstep(0.02, 1.0, fz) * 0.060 * u
				else:
					var cos_ := dist[i]
					livre = 0.0 if cos_ < 0.035 else 0.010 * smoothstep(0.035, 0.12, cos_)
				C.append(q)
				B.append(p)
				BN.append(nn)
				ex.append(Vector4(dist[i], livre, p.x, nn.z))
				var acc := {}
				for w in 4:
					if _weights[i * 4 + w] > 0.0:
						acc[_bones[i * 4 + w]] = _weights[i * 4 + w]
				pe.append(acc)
			if not rv.has(r):
				rv[r] = rn.size()
				rn.append(no[i])
				ru.append(uv[r] * 1.9)
			T.append(rv[r])
	# subdivisão no meio das arestas, com uma passada de alisamento
	var pm := {}
	var rm := {}
	var F := PackedInt32Array()
	for t in range(0, T.size(), 3):
		var m := [0, 0, 0]
		for k in 3:
			var a := T[t + k]
			var c := T[t + (k + 1) % 3]
			var ch := Vector2i(mini(a, c), maxi(a, c))
			if not rm.has(ch):
				var na := rn[a]
				var nc := rn[c]
				var cn := Vector2i(mini(na, nc), maxi(na, nc))
				if not pm.has(cn):
					pm[cn] = C.size()
					C.append((C[na] + C[nc]) * 0.5)
					B.append((B[na] + B[nc]) * 0.5)
					BN.append((BN[na] + BN[nc]).normalized())
					ex.append((ex[na] + ex[nc]) * 0.5)
					var acc := {}
					for q: Dictionary in [pe[na], pe[nc]]:
						for os: int in q:
							acc[os] = float(acc.get(os, 0.0)) + float(q[os]) * 0.5
					pe.append(acc)
				rm[ch] = rn.size()
				rn.append(pm[cn])
				ru.append((ru[a] + ru[c]) * 0.5)
			m[k] = rm[ch]
		F.append_array([T[t], m[0], m[2], m[0], T[t + 1], m[1], m[2], m[1], T[t + 2], m[0], m[1], m[2]])
	var n := C.size()
	var nr := rn.size()
	var soma := PackedVector3Array()
	var qt := PackedFloat32Array()
	soma.resize(n)
	qt.resize(n)
	for t in range(0, F.size(), 3):
		for k in 3:
			var a := rn[F[t + k]]
			var c := rn[F[t + (k + 1) % 3]]
			soma[a] += C[c]
			soma[c] += C[a]
			qt[a] += 1.0
			qt[c] += 1.0
	for i in n:
		if qt[i] >= 8.0 and absf(ex[i].x) > 0.004:
			C[i] = C[i].lerp(soma[i] / qt[i], 0.45)
	# nunca mais perto da pele do que a folga mínima (cabe a lycra por baixo do cós)
	for i in n:
		var fo := (C[i] - B[i]).dot(BN[i])
		if fo < off:
			C[i] += BN[i] * (off - fo)
	var N := PackedVector3Array()
	N.resize(n)
	var adj := PackedInt32Array()
	adj.resize(n * 16)
	adj.fill(-1)
	var cnt := PackedByteArray()
	cnt.resize(n)
	for t in range(0, F.size(), 3):
		var ids := [rn[F[t]], rn[F[t + 1]], rn[F[t + 2]]]
		var fn := (C[ids[1]] - C[ids[0]]).cross(C[ids[2]] - C[ids[0]])
		for k in 3:
			var a: int = ids[k]
			N[a] += fn
			if cnt[a] < 8:
				adj[a * 16 + cnt[a] * 2] = ids[(k + 2) % 3]
				adj[a * 16 + cnt[a] * 2 + 1] = ids[(k + 1) % 3]
				cnt[a] += 1
	var rest := PackedFloat32Array()
	rest.resize(n * 12)
	var lig := PackedInt32Array()
	lig.resize(n * 4)
	lig.fill(-1)
	var rend := PackedFloat32Array()
	rend.resize(nr * 4)
	var idb := rn.to_byte_array().to_float32_array()
	var col2: Color = st["col2"]
	for r in nr:
		var i := rn[r]
		var m := N[i].normalized()
		var bw := []
		for os: int in pe[i]:
			bw.append([os, pe[i][os]])
		bw.sort_custom(func(x: Array, y: Array) -> bool: return x[1] > y[1])
		var vi := o.add(C[i], m, st["col"], st["mat"], ru[r], bw.slice(0, 4))
		o.uvs[vi] = Vector2(st["mat"], float(CUT + int(st.get("pattern", 0))))
		o.set_custom(vi, Color(col2.r, col2.g, col2.b, ex[i].x), Color(float(st.get("scale", 1.0)), 0, ex[i].z, ex[i].w))
		rend[r * 4] = m.x
		rend[r * 4 + 1] = m.y
		rend[r * 4 + 2] = m.z
		rend[r * 4 + 3] = idb[r]
		var q := i * 12
		rest[q] = C[i].x
		rest[q + 1] = C[i].y
		rest[q + 2] = C[i].z
		rest[q + 3] = ex[i].y if ex[i].y > 0.001 else 0.0
		rest[q + 4] = m.x
		rest[q + 5] = m.y
		rest[q + 6] = m.z
		rest[q + 7] = clampf((C[i] - B[i]).dot(m) - off, 0.0, 0.040)
		rest[q + 10] = 0.02
		_pesos_em_bytes(o, vi, lig, i * 4 + 2)
	for t in range(0, F.size(), 3):
		var tt := PackedInt32Array([F[t], F[t + 2], F[t + 1]])
		o.add_tris(tt, tt, tt)
	return {"cabelo": false, "n": n, "nr": nr, "rest": rest, "lig": lig, "rend": rend, "adj": adj}


## Só as posições dos pontos de uma peça presa à malha.
static func _proxy_pontos(P: PackedVector3Array, cd: Dictionary) -> PackedVector3Array:
	var refs: Array = cd["refs"]
	var s := _proxy_escala(P, cd)
	var pos := PackedVector3Array()
	pos.resize(refs.size() / 9)
	for i in pos.size():
		var k := i * 9
		pos[i] = P[int(refs[k])] * float(refs[k + 3]) + P[int(refs[k + 1])] * float(refs[k + 4]) + P[int(refs[k + 2])] * float(refs[k + 5]) + Vector3(float(refs[k + 6]), float(refs[k + 7]), float(refs[k + 8])) * s
	return pos


static func _proxy_escala(P: PackedVector3Array, cd: Dictionary) -> Vector3:
	var sc: Dictionary = cd["escala"]
	var s := Vector3.ONE
	for ax: String in ["x", "y", "z"]:
		if sc.has(ax):
			var e: Array = sc[ax]
			var d := absf((P[int(e[0])] - P[int(e[1])])[["x", "y", "z"].find(ax)])
			s[["x", "y", "z"].find(ax)] = d / maxf(float(e[2]), 1e-5)
	return s


## Peça presa à malha base (cartão de cabelo ou roupa modelada). parts: só essas partes da malha
## (0 cima, 1 baixo, 2 meia, 3 sapato; vazio = tudo); mode vai no alfa da cor do vértice.
## round_n: normal puxada para fora do centro da cabeça (cabelo).
static func _proxy(o: MO, P: PackedVector3Array, J: Dictionary, cd: Dictionary, col: Color, parts: Array, mode: float, round_n: bool,
		clip_y := -INF, pull: Array = []) -> void:
	var refs: Array = cd["refs"]
	var part_of: Array = cd.get("parte", [])
	var s := _proxy_escala(P, cd)
	var nv := refs.size() / 9
	var pos := PackedVector3Array()
	pos.resize(nv)
	var bw: Array = []
	bw.resize(nv)
	for i in nv:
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
	# normal: metade da face, metade para fora do centro da cabeça (luz contínua entre os cartões)
	var center: Vector3 = (J["head"] as Vector3) + Vector3(0, 0.03, 0)
	var fn := PackedVector3Array()
	fn.resize(pv.size())
	for t in range(0, tri.size(), 3):
		var p0 := pos[int(pv[int(tri[t])])]
		var n := (pos[int(pv[int(tri[t + 1])])] - p0).cross(pos[int(pv[int(tri[t + 2])])] - p0)
		for q in 3:
			fn[int(tri[t + q])] += n
	var base := o.verts.size()
	var c2 := Color(col.r, col.g, col.b, mode)
	var keep_r := PackedInt32Array()
	keep_r.resize(pv.size())
	keep_r.fill(-1)
	for r in pv.size():
		var vi := int(pv[r])
		if not parts.is_empty() and not int(part_of[vi]) in parts:
			continue
		var p := pos[vi]
		if p.y < clip_y:
			continue
		var n := fn[r].normalized()
		if round_n:
			var out := (p - center).normalized()
			if n.dot(out) < 0.0:
				n = -n
			n = (n + out * 1.5).normalized()
		keep_r[r] = o.add(p, n, c2, 0, Vector2(float(uvf[r * 2]), float(uvf[r * 2 + 1])), bw[vi])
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
	var arm := {}
	var leg := {}
	for s: int in [1, -1]:
		var sd := "l" if s == 1 else "r"
		arm[s] = [J[sd + "-shoulder"], J[sd + "-elbow"], J[sd + "-hand"]]
		leg[s] = [J[sd + "-upper-leg"], J[sd + "-knee"], J[sd + "-ankle"]]
	var region := PackedByteArray()      # 0 tronco, 1 braço, 2 perna, 3 cabeça/pescoço, 4 pé
	var along := PackedFloat32Array()    # metros do ombro (braço) ou do quadril (perna)
	region.resize(n)
	along.resize(n)
	for i in n:
		var r := _region_of(i)
		region[i] = r
		if r == 1 or r == 2 or r == 4:
			var s := 1 if P[i].x > 0.0 else -1
			var ch: Array = arm[s] if r == 1 else leg[s]
			along[i] = _along(P[i], ch[0], ch[1], ch[2])
	if not top.is_empty():
		var d := PackedFloat32Array()
		d.resize(n)
		var hem := crotch + float(top.get("barra", 1.25)) * unit
		var sleeve := float(top.get("manga", 2.6))
		var arm_len := ((arm[1][1] as Vector3) - (arm[1][0] as Vector3)).length() + ((arm[1][2] as Vector3) - (arm[1][1] as Vector3)).length()
		var gola := str(top.get("gola", "redonda"))
		for i in n:
			var p := P[i]
			var r := region[i]
			var v := -1.0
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
			elif r == 1:
				if sleeve < 0.0:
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
		var open := str(shoe.get("forma", "")) in ["chinelo", "sandalia"]
		for i in n:
			var p := P[i]
			var top_y := ank + 0.01 + cano
			if str(shoe.get("forma", "")) in ["salto", "sapatilha"]:
				# sapato baixo: o peito do pé aparece
				top_y = ank - 0.025 + (p.z - (J["l-ankle"] as Vector3).z) * -0.15
			var v := top_y - p.y
			if open:
				v = 0.012 - p.y
			d[i] = v if region[i] == 4 or (region[i] == 2 and p.y < ank + 0.25) else -1.0
		out["shoe"] = d
	return out


static func _region_of(i: int) -> int:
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


static func _neckline(p: Vector3, neck_y: float, neck_z: float, gola: String, H: float) -> float:
	var front := smoothstep(neck_z - 0.02, neck_z + 0.06, p.z)
	var base := neck_y - 0.012 * H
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
			base += 0.038 * H / 1.7 - front * 0.016
		_:
			base -= front * 0.025
	return base - p.y


# ------------------------------------------------------------------ partes

## Raiz e sobrancelha de quem é loiro são castanhas, puxadas para o cinza (o sol só clareia a ponta).
static func _cor_raiz(c: Color) -> Color:
	var claro := smoothstep(0.35, 0.85, c.v)
	return c.lerp(Color(0.40, 0.29, 0.20), 0.62 * claro)


## Onde o rosto cora, brilha e escurece, medido pelos pontos do próprio rosto.
static func _pele_viva(p: Vector3, J: Dictionary) -> Color:
	var le: Vector3 = J["l-eye"]
	var re: Vector3 = J["r-eye"]
	var m: Vector3 = J["mouth_c"]
	var ey := (le.y + re.y) * 0.5
	var ex := absf(le.x - re.x) * 0.5
	var u := (ey - m.y) / 0.066               # tamanho do rosto em relação ao médio
	var x := absf(p.x) / u
	var y := (p.y - m.y) / u
	var fr := smoothstep(m.z - 0.075, m.z - 0.04, p.z)
	var g := func(dx: float, dy: float) -> float: return exp(-dx * dx - dy * dy)
	var rubor: float = 0.85 * g.call((x - 0.043) / 0.018, (y - 0.030) / 0.014) + 0.95 * g.call(x / 0.013, (y - 0.031) / 0.012) + 0.35 * g.call(x / 0.016, (y + 0.030) / 0.012) + 0.30 * g.call(x / 0.045, (y - 0.115) / 0.018)
	var oleo: float = 0.9 * g.call(x / 0.012, (y - 0.045) / 0.028) + 0.75 * g.call(x / 0.040, (y - 0.105) / 0.020) + 0.5 * g.call((x - 0.040) / 0.014, (y - 0.046) / 0.010) + 0.4 * g.call(x / 0.014, (y + 0.030) / 0.010)
	var olh: float = g.call((x - ex / u) / 0.019, (p.y - ey + 0.010 * u) / u / 0.009) * 0.8 + g.call((x - 0.017) / 0.008, (p.y - ey) / u / 0.011) * 0.7
	return Color(clampf(rubor * fr, 0.0, 1.0), clampf(oleo * fr, 0.0, 1.0), 0.0, clampf(olh * fr, 0.0, 1.0))


static func _skin(o: MO, P: PackedVector3Array, N: PackedVector3Array, J: Dictionary, j: Dictionary, lk: Dictionary, cover: Dictionary) -> void:
	var pd: Dictionary = _parts["pele"]
	var v: PackedInt32Array = pd["v"]
	var uv: PackedVector2Array = pd["uv"]
	var tri: PackedInt32Array = pd["tri"]
	var skin: Color = lk["skin"]
	var lips: Color = lk["lips"]
	var nails := skin.lightened(0.25).lerp(Color(0.92, 0.78, 0.74), 0.4)
	var hair := _cor_raiz(lk["hair"])
	var brow := _cor_raiz(lk.get("brow", lk["hair"]))
	var brow_col := brow.darkened(0.15).lerp(skin, 0.15)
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
	var solto := bool(cover.get("solto", false))
	var hb: PackedByteArray = cover.get("hide_base", PackedByteArray())
	var brows := _brow_lines(P)
	var brow_g := 0.44 if bool(lk.get("fem", false)) else 0.86
	var beard := str(lk.get("beard", "nenhuma"))
	var bf := _beard_frame(P)
	var linha: Callable = lk["linha_cabelo"] if lk.has("linha_cabelo") else Callable()
	var mear: PackedFloat32Array = _masks.get("orelhas", PackedFloat32Array())
	for r in v.size():
		var i := v[r]
		var c := skin
		if mlip.size() > r:
			c = c.lerp(lips, smoothstep(0.15, 0.7, mlip[r]))
		if mnail.size() > r:
			c = c.lerp(nails, smoothstep(0.2, 0.7, mnail[r]))
		if mlid.size() > r:
			c = c.darkened(0.06 * smoothstep(0.2, 0.8, mlid[r]))
		var bw := _brow_weight(P[i], brows, brow_g)
		if bw > 0.0:
			c = c.lerp(brow_col, bw * (0.12 if _cards.has("sobrancelha") else 0.85))
		var bd := 0.0
		if beard != "nenhuma" and beard != "":
			bd = _beard_weight(P[i], bf, beard) * (1.0 - (smoothstep(0.10, 0.45, mlip[r]) if mlip.size() > r else 0.0))
			if mear.size() > r:
				bd *= 1.0 - smoothstep(0.02, 0.2, mear[r])
			c = c.lerp(hair.darkened(0.1), bd * 0.50)
		var bwv := []
		for k in 4:
			var w := _weights[i * 4 + k]
			if w > 0.0:
				bwv.append([_bones[i * 4 + k], w])
		c.a = 1.0 - bd      # o shader desenha os fios da barba onde o alfa cai
		var sv := o.add(P[i] + N[i] * bd * float({"cheia": 0.005, "cavanhaque": 0.003}.get(beard, 0.0)), N[i], c, M_SKIN, uv[r] * 1.9, bwv)
		if _skin_arr != null:
			o.uvs[sv] = Vector2(M_SKIN, 4096.0)
		# couro cabeludo pintado: distância com sinal até a linha do cabelo (o shader desenha os fios)
		var dl := -1.0
		if linha.is_valid() and _region_of(i) == 3:
			dl = linha.call(P[i])
			if mear.size() > r and mear[r] > 0.05:
				dl = minf(dl, -0.05 * mear[r])
		# CUSTOM1: rubor (bochecha, nariz, orelha, junta), oleosidade, sobrancelha e olheira
		var viva := Color(0, 0, 0, 0)
		if _region_of(i) == 3:
			viva = _pele_viva(P[i], J)
			viva.b = bw
			if mear.size() > r:
				viva.r = maxf(viva.r, mear[r] * 0.75)
		# longe da testa o couro pega a cor do próprio cabelo, para a risca não virar mancha
		var raiz := brow if viva.b > 0.01 else hair.lerp((lk["hair"] as Color).lightened(0.12), smoothstep(0.006, 0.030, dl))
		o.set_custom(sv, Color(raiz.r, raiz.g, raiz.b, dl), viva)
		var cov := -1.0
		if top.size() > i:
			cov = maxf(cov, top[i])
		if bot.size() > i:
			# calção solto abre na perna: a coxa continua desenhada lá dentro
			cov = maxf(cov, bot[i] - (0.13 if solto else 0.0))
		if shoe.size() > i:
			cov = maxf(cov, shoe[i])
		hidden[r] = 1 if cov > HIDE or (hb.size() > i and hb[i] == 1) else 0
	var tira: PackedByteArray = _fino.get("tira", PackedByteArray())
	if not tira.is_empty():
		_cabeca_fina(o, P, base, hidden, {"brows": brows, "brow_g": brow_g})
	for t in range(0, tri.size(), 3):
		if not tira.is_empty() and tira[t / 6] == 1:
			continue
		if hidden[tri[t]] and hidden[tri[t + 1]] and hidden[tri[t + 2]]:
			continue
		# MakeHuman é anti-horário; o Godot desenha a frente horária
		var tt := PackedInt32Array([base + tri[t], base + tri[t + 2], base + tri[t + 1]])
		o.add_tris(tt, tt, tt)


## Cabeça com uma subdivisão a mais: silhueta redonda, pálpebra, nariz e lábio sem quina. Posição pela
## receita; cor, ossos e máscaras pela média dos vértices de origem, já escritos em `o` a partir de `base`.
static func _cabeca_fina(o: MO, P: PackedVector3Array, base: int, hidden: PackedByteArray, r: Dictionary) -> void:
	var n: int = _fino["n"]
	var ini: PackedInt32Array = _fino["ini"]
	var idx: PackedInt32Array = _fino["idx"]
	var pes: PackedFloat32Array = _fino["pes"]
	var pais: PackedInt32Array = _fino["pais"]
	var pw: PackedFloat32Array = _fino["pesos"]
	var tri: PackedInt32Array = _fino["tri"]
	var solda: PackedInt32Array = _fino["solda"]
	var V := PackedVector3Array()
	V.resize(n)
	for i in n:
		var p := Vector3.ZERO
		for k in range(ini[i], ini[i + 1]):
			p += P[idx[k]] * pes[k]
		V[i] = p
	var NS := PackedVector3Array()
	NS.resize(int(_fino["solda_n"]))
	for t in range(0, tri.size(), 3):
		var a := V[tri[t]]
		var f := (V[tri[t + 1]] - a).cross(V[tri[t + 2]] - a)
		NS[solda[tri[t]]] += f
		NS[solda[tri[t + 1]]] += f
		NS[solda[tri[t + 2]]] += f
	var b0 := o.verts.size()
	var some := PackedByteArray()
	some.resize(n)
	for i in n:
		var c := Color(0, 0, 0, 0)
		var uv := Vector2.ZERO
		var nb := Vector3.ZERO
		var acc := {}
		var lt := Color(0, 0, 0, 0)
		var lb := Color(0, 0, 0, 0)
		var esc := 1
		for k in 4:
			var w := pw[i * 4 + k]
			if w <= 0.0:
				continue
			var q := base + pais[i * 4 + k]
			c += o.cols[q] * w
			uv += o.uv2s[q] * w
			nb += o.norms[q] * w
			lt += Color(o.lay_top[q * 4], o.lay_top[q * 4 + 1], o.lay_top[q * 4 + 2], o.lay_top[q * 4 + 3]) * w
			lb += Color(o.lay_bot[q * 4], o.lay_bot[q * 4 + 1], o.lay_bot[q * 4 + 2], o.lay_bot[q * 4 + 3]) * w
			esc &= hidden[pais[i * 4 + k]]
			for z in 4:
				var bw := o.weights[q * 4 + z] * w
				if bw > 0.0:
					acc[o.bones[q * 4 + z]] = float(acc.get(o.bones[q * 4 + z], 0.0)) + bw
		some[i] = esc
		var lst: Array = []
		for bb: int in acc:
			lst.append([bb, acc[bb]])
		if lst.size() > 4:
			lst.sort_custom(func(x, y): return x[1] > y[1])
			lst.resize(4)
		var nn := NS[solda[i]].normalized()
		if ini[i + 1] - ini[i] == 1:
			nn = nb.normalized()            # beira da emenda com o pescoço
		var sv := o.add(V[i], nn, c, M_SKIN, uv, lst)
		o.uvs[sv] = o.uvs[base + pais[i * 4]]
		if lb.b > 0.0:
			lb.b = _brow_weight(V[i], r["brows"], r["brow_g"])
		o.set_custom(sv, lt, lb)
	var tt := PackedInt32Array()
	for t in range(0, tri.size(), 3):
		if some[tri[t]] and some[tri[t + 1]] and some[tri[t + 2]]:
			continue
		tt.append(b0 + tri[t])
		tt.append(b0 + tri[t + 2])
		tt.append(b0 + tri[t + 1])
	o.add_tris(tt, tt, tt)


static func _brow_lines(P: PackedVector3Array) -> Array:
	var out := []
	if not _cards.has("sobrancelha"):
		return out
	var q := _proxy_pontos(P, _cards["sobrancelha"])
	for lado: float in [1.0, -1.0]:
		var lo := INF
		var hi := -INF
		for p in q:
			if p.x * lado > 0.0:
				lo = minf(lo, absf(p.x))
				hi = maxf(hi, absf(p.x))
		if hi <= lo:
			continue
		var y := PackedFloat32Array()
		var z := PackedFloat32Array()
		var n := PackedInt32Array()
		y.resize(9); z.resize(9); n.resize(9)
		for p in q:
			if p.x * lado > 0.0:
				var b := clampi(int(round((absf(p.x) - lo) / (hi - lo) * 8.0)), 0, 8)
				y[b] += p.y; z[b] += p.z; n[b] += 1
		var pts := []
		for b in 9:
			if n[b] > 0:
				pts.append(Vector3(lado * lerpf(lo, hi, b / 8.0), y[b] / n[b], z[b] / n[b]))
		if pts.size() >= 2:
			out.append(pts)
	return out


## Sobrancelha pintada na pele: faixa ao longo do cartão, mais cheia por dentro e fina na ponta.
static func _brow_weight(p: Vector3, lines: Array, grossura := 1.0) -> float:
	var best := 0.0
	for pts: Array in lines:
		var a: Vector3 = pts[0]
		var b: Vector3 = pts[pts.size() - 1]
		if p.x * a.x <= 0.0 or absf(p.z - a.z) > 0.05:
			continue
		var t := (absf(p.x) - absf(a.x)) / maxf(absf(b.x) - absf(a.x), 1e-4)
		if t < -0.12 or t > 1.1:
			continue
		var f := clampf(t, 0.0, 0.999) * (pts.size() - 1)
		var y := lerpf((pts[int(f)] as Vector3).y, (pts[int(f) + 1] as Vector3).y, f - int(f))
		var g := lerpf(0.0062, 0.0034, smoothstep(0.35, 1.0, t)) * grossura
		var w := (1.0 - smoothstep(g * 0.45, g * 1.25, absf(p.y - y))) * smoothstep(-0.12, 0.06, t) * (1.0 - smoothstep(0.92, 1.1, t))
		best = maxf(best, w)
	return best


## Referências do rosto para a barba: boca, olhos e largura.
static func _beard_frame(P: PackedVector3Array) -> Array:
	var cl: int = _vref.get("risorius03.L.tail", -1)
	var cr: int = _vref.get("risorius03.R.tail", -1)
	var ol: int = _vref.get("oculi01.L.head", -1)
	if cl < 0 or cr < 0 or ol < 0:
		return []
	return [(P[cl] + P[cr]) * 0.5, minf(absf(P[cl].x - P[cr].x) * 0.5, 0.027), P[ol].y]


## Quanto de barba tem neste ponto da pele (0..1). A linha sobe da boca até a costeleta.
static func _beard_weight(p: Vector3, f: Array, kind: String) -> float:
	if f.is_empty():
		return 0.0
	var m: Vector3 = f[0]
	var mw: float = f[1]
	var ey: float = f[2] - 0.022
	var x := absf(p.x)
	var y := p.y - m.y
	if p.z < m.z - 0.105 or y > ey - m.y or y < -0.085:
		return 0.0
	# bigode: entre o nariz e o lábio
	var yb := y + 0.011 * smoothstep(mw * 0.45, mw * 1.25, x)      # as pontas descem para o canto da boca
	var big := smoothstep(0.004, 0.009, yb) * (1.0 - smoothstep(0.014, 0.020, yb)) * (1.0 - smoothstep(mw * 1.0, mw * 1.35, x)) * smoothstep(m.z - 0.03, m.z - 0.015, p.z)
	# contorno de cima da barba no lado do rosto
	var t := clampf((x - mw) / 0.036, 0.0, 1.0)
	var topo := lerpf(0.004, ey - m.y, pow(t, 2.6))
	var corpo := (1.0 - smoothstep(topo - 0.012, topo + 0.003, y)) * smoothstep(-0.080, -0.055, y)
	corpo *= smoothstep(m.z - 0.105, m.z - 0.088, p.z)
	match kind:
		"bigode":
			return big
		"cavanhaque":
			return maxf(big, corpo * (1.0 - smoothstep(mw * 1.05, mw * 1.5, x)))
		"sombra":
			return maxf(big, corpo) * 0.26
		"curta":
			return maxf(big * 0.62, corpo * lerpf(0.34, 0.62, 1.0 - smoothstep(-0.030, 0.012, y - topo * 0.4)))
		_:
			return maxf(big, corpo)


static func _eyes(o: MO, P: PackedVector3Array, J: Dictionary, lk: Dictionary) -> void:
	var iris: Color = lk["eye_col"]
	for s: int in [1, -1]:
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
			# UV2 = direção no olho; a íris (5,9 mm) fica no raio 0,47
			var e2 := Vector2(d.x, d.y) * (0.47 / 0.0059) if d.z > 0.0 else Vector2(3, 3)
			o.add(p, nrm, iris, M_EYE, e2, [[bone, 1.0]])
		for t in range(0, tri.size(), 3):
			var tt := PackedInt32Array([base + tri[t], base + tri[t + 2], base + tri[t + 1]])
			o.add_tris(tt, tt, PackedInt32Array())


static func _mouth_parts(o: MO, P: PackedVector3Array) -> void:
	for spec: Array in [["dentes", Color(0.9, 0.88, 0.82), M_NAIL], ["lingua", Color(0.62, 0.3, 0.32), M_SKIN]]:
		var pd: Dictionary = _parts[spec[0]]
		var v: PackedInt32Array = pd["v"]
		var tri: PackedInt32Array = pd["tri"]
		var base := o.verts.size()
		var meio := _centroid(P, v).y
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
			var pt := P[i]
			var cd: Color = spec[1]
			if spec[0] == "dentes":
				# os do fundo ficam na sombra da bochecha
				cd = cd.darkened(0.88 * smoothstep(0.012, 0.020, absf(pt.x)))
				# boca fechada não mostra dente: as arcadas recuam 2 mm e abrem para cima e para baixo
				pt += Vector3(-pt.x * 0.07, 0.0030 if pt.y > meio else -0.0030, -0.0045)
			o.add(pt, N[r], cd, spec[2], Vector2.ZERO, bwv)
		for t in range(0, tri.size(), 3):
			var tt := PackedInt32Array([base + tri[t], base + tri[t + 2], base + tri[t + 1]])
			o.add_tris(tt, PackedInt32Array(), PackedInt32Array())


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
	var code := float(CUT + pattern)
	if extra.has("lay"):
		code = float(extra["lay"])
	for r in v.size():
		if need[r] == 0:
			continue
		var i := v[r]
		var p := P[i] + NT[i] * off
		var bwv := []
		for k in 4:
			if _weights[i * 4 + k] > 0.0:
				bwv.append([_bones[i * 4 + k], _weights[i * 4 + k]])
		var vi := o.add(p, NT[i], col, mat, uv[r] * 1.9, bwv)
		o.uvs[vi] = Vector2(mat, code)
		if mat == M_SHOE:
			o.uv2s[vi] = Vector2(uv[r].x * 1.9, -p.y)
			o.set_custom(vi, Color(float(extra.get("upper", 3)), 0, 0, dist[i]), Color(col2.r, col2.g, col2.b, float(extra.get("sole", 0.01))))
		else:
			o.set_custom(vi, Color(col2.r, col2.g, col2.b, dist[i]), Color(scale, 0, p.x, NT[i].z))
		map[r] = vi
	if mat != M_SHOE and not _justa.is_empty():
		_casca_fina(o, map)
		return
	for t in range(0, tri.size(), 3):
		if keep[tri[t]] + keep[tri[t + 1]] + keep[tri[t + 2]] == 0:
			continue
		var tt := PackedInt32Array([map[tri[t]], map[tri[t + 2]], map[tri[t + 1]]])
		o.add_tris(tt, tt, tt)


## A mesma peça com uma subdivisão a mais: ombro, peito e gola redondos. Usa os vértices que _shell já
## escreveu (map: vértice da peça -> índice em `o`); a posição sai da receita sobre a casca afastada.
static func _casca_fina(o: MO, map: PackedInt32Array) -> void:
	var n: int = _justa["n"]
	var ini: PackedInt32Array = _justa["ini"]
	var idx: PackedInt32Array = _justa["idx"]
	var pes: PackedFloat32Array = _justa["pes"]
	var pais: PackedInt32Array = _justa["pais"]
	var pw: PackedFloat32Array = _justa["pesos"]
	var tri: PackedInt32Array = _justa["tri"]
	var solda: PackedInt32Array = _justa["solda"]
	var v: PackedInt32Array = _parts["justa"]["v"]
	var de := {}                            # vértice da malha base -> índice em o
	for r in v.size():
		if map[r] >= 0:
			de[v[r]] = map[r]
	var novo := PackedInt32Array()
	novo.resize(n)
	novo.fill(-1)
	var V := PackedVector3Array()
	V.resize(n)
	var NS := PackedVector3Array()
	NS.resize(int(_justa["solda_n"]))
	var b0 := o.verts.size()
	for i in n:
		var ok := true
		for k in 4:
			if pw[i * 4 + k] > 0.0 and map[pais[i * 4 + k]] < 0:
				ok = false
		if not ok:
			continue
		var p := Vector3.ZERO
		var tot := 0.0
		for k in range(ini[i], ini[i + 1]):
			if de.has(idx[k]):
				p += o.verts[int(de[idx[k]])] * pes[k]
				tot += pes[k]
		p /= maxf(tot, 0.01)
		var uv := Vector2.ZERO
		var lt := Color(0, 0, 0, 0)
		var lb := Color(0, 0, 0, 0)
		var acc := {}
		var q := 0
		if tot < 0.99:
			p = Vector3.ZERO                 # beira da parte usada: ponto médio simples
		for k in 4:
			var w := pw[i * 4 + k]
			if w <= 0.0:
				continue
			q = map[pais[i * 4 + k]]
			if tot < 0.99:
				p += o.verts[q] * w
			uv += o.uv2s[q] * w
			lt += Color(o.lay_top[q * 4], o.lay_top[q * 4 + 1], o.lay_top[q * 4 + 2], o.lay_top[q * 4 + 3]) * w
			lb += Color(o.lay_bot[q * 4], o.lay_bot[q * 4 + 1], o.lay_bot[q * 4 + 2], o.lay_bot[q * 4 + 3]) * w
			for z in 4:
				var bw := o.weights[q * 4 + z] * w
				if bw > 0.0:
					acc[o.bones[q * 4 + z]] = float(acc.get(o.bones[q * 4 + z], 0.0)) + bw
		var lst: Array = []
		for bb: int in acc:
			lst.append([bb, acc[bb]])
		if lst.size() > 4:
			lst.sort_custom(func(x, y): return x[1] > y[1])
			lst.resize(4)
		V[i] = p
		novo[i] = o.add(p, o.norms[q], o.cols[q], 0, uv, lst)
		o.uvs[novo[i]] = o.uvs[q]
		o.set_custom(novo[i], lt, lb)
	var tt := PackedInt32Array()
	for t in range(0, tri.size(), 3):
		var a := tri[t]
		var b := tri[t + 1]
		var c := tri[t + 2]
		if novo[a] < 0 or novo[b] < 0 or novo[c] < 0:
			continue
		var f := (V[b] - V[a]).cross(V[c] - V[a])
		NS[solda[a]] += f
		NS[solda[b]] += f
		NS[solda[c]] += f
		tt.append(novo[a])
		tt.append(novo[c])
		tt.append(novo[b])
	for i in n:
		if novo[i] >= 0 and NS[solda[i]].length_squared() > 1e-16:
			o.norms[novo[i]] = NS[solda[i]].normalized()
	o.add_tris(tt, tt, tt)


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


## Gola de lycra: abraça o pescoço em vez de abrir. Perto da borda a casca vai para o contorno da
## pele do pescoço naquela altura e naquele ângulo, mais 1,5 mm.
static func _gola_justa(Q: PackedVector3Array, P: PackedVector3Array, NT: PackedVector3Array, dist: PackedFloat32Array, J: Dictionary, off: float) -> PackedVector3Array:
	var nk: Vector3 = J["neck"]
	var tab := {}
	for i in _parts["pele"]["v"] as PackedInt32Array:
		var p := P[i]
		if absf(p.y - nk.y) > 0.08 or absf(p.x) > 0.11:
			continue
		var ch := Vector2i(int(floor(atan2(p.x, p.z - nk.z) / TAU * 24.0)), int(floor((p.y - nk.y) / 0.012)))
		tab[ch] = maxf(float(tab.get(ch, 0.0)), Vector2(p.x, p.z - nk.z).length())
	var out := Q.duplicate()
	for i in _parts["justa"]["v"] as PackedInt32Array:
		if dist[i] > 0.045 or dist[i] < -0.05:
			continue
		var p := Q[i]
		var d := Vector2(p.x, p.z - nk.z)
		var r := d.length()
		if r > 0.12 or r < 0.01 or absf(NT[i].y) > 0.62:
			continue
		var f := fposmod(atan2(p.x, p.z - nk.z) / TAU * 24.0 - 0.5, 24.0)
		var a0 := int(f)
		var hy := int(floor((p.y - nk.y) / 0.012))
		var rr := 0.0
		var ww := 0.0
		for k in 2:
			var kk := (a0 + k) % 24
			if kk >= 12:
				kk -= 24
			var v := float(tab.get(Vector2i(kk, hy), 0.0))
			if v > 0.0:
				var w := (1.0 - (f - a0)) if k == 0 else (f - a0)
				rr += v * w
				ww += w
		if ww <= 0.0:
			continue
		rr = rr / ww + 0.0015
		var alvo := Vector3(d.x / r * rr, p.y, nk.z + d.y / r * rr) - NT[i] * off
		if rr > r:
			continue
		out[i] = p.lerp(alvo, (1.0 - smoothstep(0.004, 0.030, dist[i])) * (1.0 - smoothstep(0.40, 0.62, absf(NT[i].y))))
	return out


static func _garments(o: MO, P: PackedVector3Array, NT: PackedVector3Array, J: Dictionary, j: Dictionary, lk: Dictionary, fit: Dictionary, cover: Dictionary) -> void:
	var H := float(j["H"])
	var bot: PackedFloat32Array = cover["bottom"]
	var top: PackedFloat32Array = cover["top"]
	var shoe: PackedFloat32Array = cover["shoe"]
	if bot.size() > 0 and not (fit["bottom"] as Dictionary).get("solto", false):
		var st: Dictionary = lk["bottom_style"]
		if (fit["top"] as Dictionary).has("saia"):
			st = lk["top_style"]
		var reto := float((fit["bottom"] as Dictionary).get("reto", 0.3)) if not bool(cover.get("lining", false)) else 0.0
		_shell(o, _loosen(P, J, j, 2, reto), NT, bot, 0.0035 + float((fit["bottom"] as Dictionary).get("folga", 0.004)) * 0.6, st["col"], st["col2"], st["mat"], int(st.get("pattern", 0)), float(st.get("scale", 1.0)), H)
	if top.size() > 0:
		var st: Dictionary = lk["top_style"]
		var tucked: bool = (fit["top"] as Dictionary).get("para_dentro", false)
		# a peça de cima passa por cima da de baixo (por dentro dela, se está para dentro)
		var off := 0.004 + float((fit["top"] as Dictionary).get("folga", 0.007)) * 0.6
		if bot.size() > 0 and tucked:
			off -= 0.0015
		var cai := float((fit["top"] as Dictionary).get("caimento", 0.4))
		_shell(o, _gola_justa(_loosen(P, J, j, 1, cai), P, NT, top, J, off) if str((fit["top"] as Dictionary).get("gola", "")) == "alta" else _loosen(P, J, j, 1, cai), NT, top, off, st["col"], st["col2"], st["mat"], int(st.get("pattern", 0)), float(st.get("scale", 1.0)), H)
	if shoe.size() > 0:
		var sh: Dictionary = fit["shoe"]
		var upper := 3 if str(sh.get("tecido", "couro")) == "couro" else (11 if str(sh.get("tecido", "")) == "borracha" else 7)
		var sole_col := Color(0.92, 0.91, 0.88) if str(sh.get("forma", "")) == "tenis" else Color(0.08, 0.07, 0.06)
		_shell(o, P, NT, shoe, 0.006, lk["shoe_col"], sole_col, M_SHOE, 0, 1.0, H, {"upper": upper, "sole": float(sh.get("sola", 0.01)) + 0.004, "lay": CUT})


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
		var q := p + radial + N[r].normalized() * 0.004
		# a saia segue o quadril e, mais embaixo, a média das duas coxas: o meio da frente e de trás
		# fica dividido igual entre as pernas e o tecido não rasga ao andar
		var acc := {}
		for k in 4:
			var bw := _weights[i * 4 + k]
			if bw > 0.0:
				var bb := _bones[i * 4 + k]
				acc[bb] = float(acc.get(bb, 0.0)) + bw
		# perto do meio, a parte de baixo divide o peso entre as duas coxas
		var mid := (1.0 - smoothstep(0.03, 0.09, absf(p.x))) * smoothstep(0.15, 0.6, down)
		if mid > 0.0:
			var legs := float(acc.get(Bn.COXA_E, 0.0)) + float(acc.get(Bn.COXA_D, 0.0)) + float(acc.get(Bn.CANELA_E, 0.0)) + float(acc.get(Bn.CANELA_D, 0.0))
			for bb: int in [Bn.COXA_E, Bn.COXA_D, Bn.CANELA_E, Bn.CANELA_D]:
				acc.erase(bb)
			acc[Bn.COXA_E] = legs * 0.5 * mid + legs * (1.0 - mid) * (1.0 if p.x > 0.0 else 0.0)
			acc[Bn.COXA_D] = legs * 0.5 * mid + legs * (1.0 - mid) * (0.0 if p.x > 0.0 else 1.0)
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


## Cabelo: o molde do MakeHuman (vai do couro cabeludo até o meio das costas) cortado na altura do
## penteado, com volume pelo tipo de fio. Careca não tem.
static func _hair(o: MO, P: PackedVector3Array, NS: PackedVector3Array, J: Dictionary, j: Dictionary, lk: Dictionary) -> void:
	var style := str(lk.get("hair_style", "curto"))
	if style in ["careca", "nenhum", ""]:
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
		"curto", "social", "topete", "militar", "rente":
			cut = eye_y - 0.005
			vol = 0.006
		"chanel", "medio", "repicado":
			cut = mouth_y - 0.015
			vol = 0.009
		"longo", "solto", "liso_longo", "comprido":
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
		"trancas":
			cut = neck_y - 0.04
			vol = 0.008
			mat = M_CURLS
		_:
			cut = eye_y
	# Linha do cabelo em volta da cabeça: testa na frente, acima da orelha dos lados, nuca atrás.
	# Penteado curto para na nuca; comprido segue até "cut".
	var hairline := eye_y + (0.03 if fringe else 0.066)
	var side_y := eye_y + 0.014
	var nape := mouth_y - 0.005
	if style == "raspado":
		side_y = eye_y + 0.02
		nape = mouth_y + 0.01
	var long := cut < nape
	if long:
		side_y = minf(side_y, cut)
		nape = cut
	var col: Color = lk["hair"]
	var cz := head.z + 0.01
	var line_at := func(p: Vector3) -> float:
		var az := absf(atan2(p.x - head.x, p.z - cz))
		var l := lerpf(hairline, side_y, smoothstep(0.55, 1.25, az))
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
	for r in sv.size():
		if dist[r] < -0.03:
			continue
		var i := sv[r]
		var p := P[i]
		var n := NS[i]
		var off := 0.0022 + vol * smoothstep(-0.01, 0.07, p.y - eye_y)
		var around := atan2(p.x - head.x, p.z - head.z) * 0.09
		var vi := o.add(p + n * off, n, col, mat, Vector2(around, -p.y), [[Bn.CABECA, 1.0]])
		o.uvs[vi] = Vector2(mat, float(CUT + HAIR_EDGE))
		o.set_custom(vi, Color(col.r, col.g, col.b, dist[r]), Color(0.01, 0, 0, 0))
		map[r] = vi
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
	# 2) comprido: o molde de cabelo do MakeHuman dá o que cai abaixo da cabeça (atrás e dos lados)
	var carded := not _cards.is_empty() and HAIR_CARDS.has(style)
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
		o.uvs[vi] = Vector2(mat, float(CUT + HAIR_EDGE))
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


## Óculos simples sobre os olhos do MakeHuman: dois aros, ponte e hastes até a orelha.
static func _glasses(o: MO, J: Dictionary, j: Dictionary, lk: Dictionary) -> void:
	var kind := str(lk.get("glasses", ""))
	if kind == "" or kind == "nenhum":
		return
	var col := Color(0.05, 0.05, 0.06) if kind != "sol" else Color(0.08, 0.06, 0.05)
	var el: Vector3 = J["l-eye"]
	var er: Vector3 = J["r-eye"]
	var front := maxf(el.z, er.z) + 0.016
	for e: Vector3 in [el, er]:
		var c := Vector3(e.x, e.y - 0.002, front)
		var prev := -1
		var first := -1
		for k in 21:
			var a := TAU * k / 20.0
			var p := c + Vector3(cos(a) * 0.024, sin(a) * 0.016, 0)
			var vi := o.add(p, Vector3(cos(a), sin(a), 0), col, M_METAL, Vector2.ZERO, [[Bn.CABECA, 1.0]])
			var vi2 := o.add(p + Vector3(0, 0, -0.003), Vector3(cos(a), sin(a), 0), col, M_METAL, Vector2.ZERO, [[Bn.CABECA, 1.0]])
			if prev >= 0:
				o.tri(prev, vi, prev + 1)
				o.tri(prev + 1, vi, vi2)
			prev = vi
	# ponte e hastes como cilindros finos
	_bar(o, Vector3(el.x - 0.024, el.y, front), Vector3(er.x + 0.024, er.y, front), 0.0018, col)
	for s: int in [1, -1]:
		var e: Vector3 = el if s == 1 else er
		_bar(o, Vector3(e.x + s * 0.024, e.y, front), Vector3(e.x + s * 0.034, e.y + 0.004, e.z - 0.085), 0.0016, col)


static func _bar(o: MO, a: Vector3, b: Vector3, r: float, col: Color) -> void:
	var ax := (b - a).normalized()
	var u := ax.cross(Vector3.UP).normalized()
	if u.length() < 0.1:
		u = ax.cross(Vector3.RIGHT).normalized()
	var w := ax.cross(u)
	var base := o.verts.size()
	for k in 7:
		var ang := TAU * k / 6.0
		var n := u * cos(ang) + w * sin(ang)
		o.add(a + n * r, n, col, M_METAL, Vector2.ZERO, [[Bn.CABECA, 1.0]])
		o.add(b + n * r, n, col, M_METAL, Vector2.ZERO, [[Bn.CABECA, 1.0]])
	for k in 6:
		var i0 := base + k * 2
		o.tri(i0, i0 + 1, i0 + 2)
		o.tri(i0 + 1, i0 + 3, i0 + 2)
