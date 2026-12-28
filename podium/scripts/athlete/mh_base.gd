class_name MhBase
extends RefCounted
## Corpo base MakeHuman (malha, alvos de forma, pesos e cartões de cabelo, tudo CC0): carrega os
## dados de assets/humanos/makehuman, mistura os alvos e leva para a pose de descanso do jogo.
## Quem monta a malha final do atleta, com uniforme, é AthleteBody.

const Bn = preload("res://scripts/athlete/bones.gd")
const DIR := "res://assets/humanos/makehuman/"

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


static func available() -> bool:
	if _ok == -1:
		_ok = 1 if _load() else 0
	return _ok == 1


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
	_cards.merge(_read_json(DIR + "penteados.json"))
	# as fitas de fios (HairCards) aposentaram quase todos os cartões: só ficam na memória os que ainda se usam (25 MB a menos)
	var uso := ["sobrancelha", "sobrancelha_fina", "cilios"]
	for k: String in AthleteBody.HAIRS:
		if not AthleteBody.FIOS.has(k):
			uso.append(AthleteBody.HAIRS[k])
	for k: String in _cards.keys():
		if not k in uso:
			_cards.erase(k)
	_clothes = _read_json(DIR + "roupas.json")
	_tindex = _read_json(DIR + "alvos.json")
	_tbuf = FileAccess.get_file_as_bytes(DIR + "alvos.bin")
	return not _tindex.is_empty() and _tbuf.size() > 0


## Pesos dos alvos de forma. q: fem (0 ou 1), musculo e gordura (0 a 1), idade, altura (m),
## etnia {african, asian, caucasian} e genes {nome: -1 a 1} de data/makehuman.json.
static func target_weights(q: Dictionary) -> Dictionary:
	var out := {}
	var gk := "female" if float(q["fem"]) > 0.5 else "male"
	var t_old := clampf((float(q["idade"]) - 25.0) / 65.0, 0.0, 1.0)
	var ages := {"young": 1.0 - t_old, "old": t_old}
	var m := _tri(float(q["musculo"]), "muscle")
	var w := _tri(float(q["gordura"]), "weight")
	var mean := 1.75 if gk == "male" else 1.62
	var hv := clampf((float(q["altura"]) - mean) / 0.36, -1.0, 1.0)
	for ak: String in ages:
		var ga := float(ages[ak])
		if ga <= 0.0:
			continue
		for mk: String in m:
			for wk: String in w:
				var ww := ga * float(m[mk]) * float(w[wk])
				if ww > 0.0001:
					out["macrodetails/universal-%s-%s-%s-%s" % [gk, ak, mk, wk]] = ww
		for e: String in ["african", "asian", "caucasian"]:
			# o corpo esculpido foi medido num rosto com um terço de cada origem: puxa um pouco para ele, senão o traço exagera
			var ew := ga * lerpf(float((q["etnia"] as Dictionary).get(e, 0.0)), 1.0 / 3.0, 0.34)
			if ew > 0.0001:
				out["macrodetails/%s-%s-%s" % [e, gk, ak]] = ew
		if absf(hv) > 0.01:
			out["macrodetails/height/%s-%s-averagemuscle-averageweight-%s" % [gk, ak, "maxheight" if hv > 0.0 else "minheight"]] = ga * absf(hv)
		if gk == "female":
			var bust := clampf(float(q.get("busto", -0.35)), -1.0, 1.0) * 0.8
			out["breast/female-%s-averagemuscle-averageweight-%s-averagefirmness" % [ak, "maxcup" if bust > 0.0 else "mincup"]] = ga * absf(bust)
	out["realista/" + gk] = 1.0          # corpo e rosto esculpidos (tools/content/gerar_anatomia.py)
	var cut := definition(float(q["musculo"]), float(q["gordura"]), gk == "female", float(q.get("definicao", 0.0)))
	if cut > 0.01:
		out["musculos/" + gk] = cut * 0.50   # em repouso o volume é discreto; a contração vem do shader; ventres de braços e pernas (tools/content/gerar_musculos.py)
	var genes: Dictionary = q["genes"]
	for gene: String in genes:
		var v := float(genes[gene])
		if absf(v) < 0.02 or not (_cfg["genes"] as Dictionary).has(gene):
			continue
		var spec: Dictionary = _cfg["genes"][gene]
		var ts: Array = spec["alvos"]
		var k := float(spec.get("forca", 0.7)) * absf(v)
		for pair in range(0, ts.size(), 2):
			var tn: String = ts[pair + (1 if v > 0.0 else 0)]
			out[tn] = float(out.get(tn, 0.0)) + k
	return out


## Definição muscular de braços e pernas: sobe com o músculo e some debaixo da gordura. O alvo da malha e o relevo da pele
## usam o mesmo peso.
## `ajuste` (−1 a 1) é o controle do editor: seca ou esconde a divisão dos músculos sem mudar o volume.
static func definition(muscle: float, fat: float, female: bool, ajuste := 0.0) -> float:
	var d := clampf(0.22 + 1.05 * muscle - 0.95 * maxf(fat - 0.12, 0.0), 0.0, 1.2)
	return clampf(d * (0.94 if female else 1.0) * (1.0 + 0.62 * clampf(ajuste, -1.0, 1.0)), 0.0, 1.65)


static func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}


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


static func _tri(v: float, word: String) -> Dictionary:
	if v < 0.5:
		return {"min" + word: 1.0 - v / 0.5, "average" + word: v / 0.5}
	return {"average" + word: 1.0 - (v - 0.5) / 0.5, "max" + word: (v - 0.5) / 0.5}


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


## Ajusta os segmentos depois de montar a pose de descanso. A mesma função
## desloca pele, molde da roupa e centros das articulações. Não roda por quadro.
static func fit_limbs(P: PackedVector3Array, J: Dictionary, arm_weight: PackedFloat32Array, shape: Dictionary, height: float) -> void:
	if shape.is_empty():
		return
	var reach := height * float(shape["envergadura"])
	var chest := float(shape["torax"])
	var waist := float(shape["abdome"])
	var shoulder_width := (J["l-shoulder"] as Vector3).distance_to(J["r-shoulder"])
	var arm_shift := shoulder_width * chest * 0.5
	var shoulders := shoulder_width * (1.0 + chest)
	var hip_offset := height * float(shape["pernas"])
	var knee_offset := 0.48 * hip_offset + height * float(shape["tibia"])
	var shoulder := (J["l-shoulder"] as Vector3).y
	var arm := (J["l-hand"] as Vector3).y
	var hand := (J["l-hand"] as Vector3).distance_to(J["l-finger-3-4"])
	# Mão de adulto: do punho à ponta do dedo médio, uns 11% da estatura. O modelo masculino saía até 12% maior.
	var hand_k := clampf(0.1095 * height / maxf(hand, 0.01), 0.87, 1.0)
	hand *= hand_k
	# A mão acompanha o pulso sem esticar os dedos. O limite preserva o alcance
	# da cinemática de equipamentos mesmo nos extremos de altura e envergadura.
	var extension := clampf(((reach - shoulders) * 0.5 - hand) / (shoulder - arm) - 1.0, -0.07, 0.11)
	var hip: Vector3 = J["l-upper-leg"]
	var knee: Vector3 = J["l-knee"]
	var ankle: Vector3 = J["l-ankle"]
	var elbow: Vector3 = J["l-elbow"]
	var wrist: Vector3 = J["l-hand"]
	var thigh := float(shape["coxa"])
	var calf := float(shape["panturrilha"])
	var posterior := float(shape.get("extensores", 0.0))
	var quad := float(shape.get("quadriceps", 0.0))
	var forearm := float(shape["antebraco"])
	# A ausência do grupo mantém exatamente a silhueta das fichas antigas.
	var sections: Dictionary = shape.get("contornos", {})
	var upper := float(sections.get("braco", 0.0))
	var deltoid := float(sections.get("deltoide", 0.0))
	var lats := float(sections.get("dorso", 0.0))
	var hamstrings := float(sections.get("posterior_coxa", 0.0))
	var soleus := float(sections.get("soleo", 0.0))
	var calf_peak := float(sections.get("pico_panturrilha", 0.32))
	var peak_shift := clampf(float(shape.get("pico_braco", 0.0)), -0.11, 0.11)
	var forearm_peak := clampf(float(shape.get("pico_antebraco", 0.30)), 0.21, 0.41)
	var shoulder_joint: Vector3 = J["l-shoulder"]
	var trunk := (J["spine-1"] as Vector3).y
	var neck := (J["neck"] as Vector3).y
	var mid := (J["spine-3"] as Vector3).y
	var levels := Vector4(ankle.y, knee.y, hip.y, trunk)
	for i in P.size():
		var v := P[i]
		if v.y >= neck or v.y <= ankle.y:
			continue
		var w := arm_weight[i]
		var dy := 0.0
		if w > 0.0:
			dy = -clampf(shoulder - v.y, 0.0, shoulder - arm) * extension * w
			if v.y < shoulder and v.y > elbow.y and (upper != 0.0 or deltoid != 0.0):
				# A cabeça lateral do deltoide arredonda só a face externa.
				# O bíceps e o tríceps atingem o pico em pontos distintos.
				var t := inverse_lerp(shoulder, elbow.y, v.y)
				var axis := shoulder_joint.lerp(elbow, t)
				var radial := Vector3(v.x - signf(v.x) * axis.x, 0, v.z - axis.z)
				var cap := smoothstep(0.0, 0.16, t) * (1.0 - smoothstep(0.18, 0.49, t))
				var outer := smoothstep(-0.009, 0.020, radial.x * signf(v.x) / height)
				var peak := (0.57 if radial.z > 0.0 else 0.43) + peak_shift
				var belly := smoothstep(0.11, peak, t) * (1.0 - smoothstep(peak, 0.91, t))
				var clear := 0.38 + 0.62 * outer
				v += radial * w * (cap * deltoid * outer + belly * upper * clear)
			if v.y < elbow.y and v.y > wrist.y:
				v += _muscle(v, elbow, wrist, forearm_peak) * forearm * w
			if w > 0.5 and v.y < wrist.y + 0.03:
				# encolhe em volta do punho, com a passagem para o antebraço diluída em 4 cm
				var wr := Vector3(absf(wrist.x) * signf(v.x), wrist.y, wrist.z)
				v = wr + (v - wr) * lerpf(1.0, hand_k, smoothstep(wrist.y + 0.03, wrist.y - 0.01, v.y))
			v.x += signf(v.x) * arm_shift * w
		if w < 1.0 and v.y > hip.y:
			# A largura do tórax se desfaz até a base do pescoço.
			# Mãos e antebraços apenas acompanham o novo centro do ombro.
			var width := _torso(v.y, hip.y, mid, trunk, shoulder, neck, waist, chest) * (1.0 - w)
			v.x *= 1.0 + width
			v.z *= 1.0 + 0.58 * width
			if lats != 0.0 and v.y > mid and v.y < shoulder:
				# Expansão abaixo das escápulas. A dobra da axila e a
				# frente do peito ficam livres para a rotação do braço.
				var t := inverse_lerp(mid, shoulder, v.y)
				var wing := smoothstep(0.08, 0.65, t) * (1.0 - smoothstep(0.66, 0.98, t))
				var back := 1.0 - smoothstep(-0.030, 0.038, (v.z - shoulder_joint.z) / height)
				var edge := smoothstep(0.018, 0.086, absf(v.x) / height)
				var spread := wing * back * edge * (1.0 - w) * lats
				v.x *= 1.0 + spread
				v.z += minf(0.0, v.z - shoulder_joint.z) * 0.53 * spread
		if w < 1.0 and v.y < trunk:
			dy += _body_shift(v.y, levels, hip_offset, knee_offset) * (1.0 - w)
			# O volume do quadril continua até o início da coxa. A transição
			# preserva a linha central, o cós, a virilha e a frente do abdome.
			if posterior != 0.0 and v.z < hip.z and absf(v.y - hip.y) < height * 0.102:
				var band := 1.0 - smoothstep(0.009, 0.102, absf(v.y - hip.y) / height)
				var side := smoothstep(0.004, 0.036, absf(v.x) / height)
				var rear := smoothstep(0.0, 0.048, (hip.z - v.z) / height)
				var shape_k := posterior * band * side * rear * (1.0 - w)
				v.z += (v.z - hip.z) * shape_k
				v.x *= 1.0 + 0.17 * shape_k
			if v.y < hip.y:
				if v.y > knee.y:
					v += _thigh(v, hip, knee, thigh, quad, posterior, hamstrings) * (1.0 - w)
				else:
					var bulge := _muscle(v, knee, ankle, calf_peak)
					# Mais relevo atrás da perna. A crista da tíbia muda pouco.
					bulge.z *= 1.24 if bulge.z < 0.0 else 0.36
					if soleus != 0.0:
						# O sóleo reaparece sob os gêmeos e afina até o Aquiles.
						var t := inverse_lerp(knee.y, ankle.y, v.y)
						var low := smoothstep(0.22, 0.59, t) * (1.0 - smoothstep(0.59, 0.83, t))
						v += bulge * (calf + soleus * low) * (1.0 - w)
					else:
						v += bulge * calf * (1.0 - w)
		v.y += dy
		P[i] = v
	for key: String in J:
		var v: Vector3 = J[key]
		var bone := _joint_bone(key)
		if bone >= Bn.BRACO_E and bone <= Bn.MAO_D:
			if v.y < wrist.y - 0.01:
				var wr := Vector3(absf(wrist.x) * signf(v.x), wrist.y, wrist.z)
				v = wr + (v - wr) * hand_k
			v.x += signf(v.x) * arm_shift
			v.y -= clampf(shoulder - v.y, 0.0, shoulder - arm) * extension
		elif key.ends_with("-shoulder"):
			v.x += signf(v.x) * arm_shift
		elif key.ends_with("-clavicle") or key.ends_with("-scapula"):
			v.x *= 1.0 + _torso(v.y, hip.y, mid, trunk, shoulder, neck, waist, chest)
		elif key in ["pelvis", "spine-2", "spine-3", "spine-4", "l-upper-leg", "r-upper-leg", "l-knee", "r-knee"]:
			v.y += _body_shift(v.y, levels, hip_offset, knee_offset)
		else:
			continue
		J[key] = v
	var outline: Dictionary = shape.get("silhueta", {})
	if not outline.is_empty():
		_silhouette(P, J, arm_weight, outline, height, shape.get("relevo", {}))


## Leva os perímetros aos da prova (scripts/core/silhouette.gd). Cada região encolhe ou cresce em volta do
## próprio eixo, com passagem suave nas dobras. Joelho, cotovelo, punho e tornozelo mudam pouco: osso não engrossa.
static func _silhouette(P: PackedVector3Array, J: Dictionary, arm_weight: PackedFloat32Array, k: Dictionary, h: float, relief: Dictionary = {}) -> void:
	var chest := float(k["peito"])
	var waist := float(k["cintura"])
	var hips := float(k["quadril"])
	var glute := float(k["gluteo"]) * h
	var thigh := float(k["coxa"])
	var calf := float(k["perna"])
	var arm := float(k["braco"])
	var shoulder := float(relief.get("ombro", 0.0))
	var pectoral := float(relief.get("peito", 0.0))
	var back := float(relief.get("costas", 0.0))
	var quad := float(relief.get("coxa", 0.0))
	var twins := float(relief.get("panturrilha", 0.0))
	var core := float(relief.get("abdome", 0.0))
	var unit := h / 1.75
	var sculpt := not relief.is_empty()
	var S: Vector3 = J["l-shoulder"]
	var E: Vector3 = J["l-elbow"]
	var W: Vector3 = J["l-hand"]
	var hip: Vector3 = J["l-upper-leg"]
	var knee: Vector3 = J["l-knee"]
	var ankle: Vector3 = J["l-ankle"]
	var neck := (J["neck"] as Vector3).y
	# O ombro acompanha metade da mudança do peito, para a axila continuar encostada no tronco.
	var shift := S.x * (chest - 1.0) * 0.5
	var y_chest := S.y - 0.065 * h
	var y_waist := hip.y + 0.105 * h
	var y_hip := hip.y - 0.004 * h
	for i in P.size():
		var v := P[i]
		if v.y >= neck or v.y <= ankle.y:
			continue
		var w := arm_weight[i]
		var d := Vector3.ZERO
		if w > 0.0:
			var r := 1.0
			var c := S
			if v.y > E.y:
				var t := inverse_lerp(S.y, E.y, v.y)
				c = S.lerp(E, clampf(t, 0.0, 1.0))
				r = lerpf(1.0, arm, smoothstep(-0.12, 0.30, t) * (1.0 - 0.55 * smoothstep(0.62, 1.0, t)))
				if sculpt:
					# O deltoide envolve o ombro. O sulco junto ao tríceps
					# e o volume posterior se desencontram ao longo do braço.
					var outer := smoothstep(-0.008, 0.031, (absf(v.x) - c.x) / unit)
					var cap := smoothstep(-0.10, 0.10, t) * (1.0 - smoothstep(0.16, 0.415, t))
					var long_head := smoothstep(0.21, 0.45, t) * (1.0 - smoothstep(0.51, 0.88, t))
					var rear := 1.0 - smoothstep(-0.025, 0.009, (v.z - c.z) / unit)
					var groove := 1.0 - smoothstep(0.0, 0.14, absf(t - 0.36 + 0.09 * rear))
					r += shoulder * outer * (0.093 * cap + 0.058 * long_head * rear - 0.036 * groove)
					d.z += (v.z - c.z) * w * shoulder * 0.044 * long_head * (1.0 - outer) * smoothstep(0.29, 0.46, t)
			else:
				var t := clampf(inverse_lerp(E.y, W.y, v.y), 0.0, 1.0)
				c = E.lerp(W, t)
				r = lerpf(1.0, arm, lerpf(0.45, 0.62, smoothstep(0.0, 0.25, t)) * (1.0 - 0.78 * smoothstep(0.35, 1.0, t)))
				if v.y < W.y:
					r = 1.0
			d.x += w * ((v.x - signf(v.x) * c.x) * (r - 1.0) + signf(v.x) * shift)
			d.z += w * (v.z - c.z) * (r - 1.0)
		if w < 1.0:
			var body := Vector3.ZERO
			var leg := Vector3.ZERO
			var low := smoothstep(hip.y + 0.012 * h, hip.y - 0.085 * h, v.y)
			if low < 1.0:
				var r := hips
				if v.y > y_chest:
					r = lerpf(chest, 1.0, smoothstep(y_chest, neck, v.y))
				elif v.y > y_waist:
					r = lerpf(waist, chest, smoothstep(y_waist, y_chest, v.y))
				elif v.y > y_hip:
					r = lerpf(hips, waist, smoothstep(y_hip, y_waist, v.y))
				var axis := lerpf(hip.z, S.z, clampf(inverse_lerp(hip.y, S.y, v.y), 0.0, 1.0))
				body = Vector3(v.x * (r - 1.0), 0.0, (v.z - axis) * (r - 1.0))
				if sculpt and v.y > hip.y:
					# Em vez de alargar o tórax inteiro, modela a axila,
					# a parte superior do peitoral e os lados das costas.
					var x := absf(v.x) / h
					var level := inverse_lerp(hip.y, S.y, v.y)
					var front := smoothstep(-0.032, 0.037, (v.z - axis) / h)
					# A dobra da axila fica livre quando os braços se fecham.
					var wing := smoothstep(0.27, 0.61, level) * (1.0 - smoothstep(0.64, 0.85, level))
					var side := smoothstep(0.026, 0.087, x)
					body.x += signf(v.x) * side * back * wing * (1.0 - 0.83 * front) * 0.0064 * unit
					body.z -= (1.0 - front) * wing * smoothstep(0.004,0.042,x) * back * 0.0048 * unit
					var chest_y := level + 0.85 * x
					var upper := smoothstep(0.71, 0.86, chest_y) * (1.0 - smoothstep(0.90, 1.03, chest_y))
					var ridge := smoothstep(0.001, 0.025, x) * (1.0 - smoothstep(0.067, 0.112, x))
					body.z += front * upper * ridge * pectoral * 0.0049 * unit
					var waist_band := smoothstep(0.045, 0.26, level) * (1.0 - smoothstep(0.46, 0.72, level))
					var column := smoothstep(0.001, 0.014, x) * (1.0 - smoothstep(0.022, 0.042, x))
					var oblique := 1.0 - smoothstep(0.005, 0.032, absf(x - 0.048 - 0.020 * level))
					body.z += front * core * waist_band * (0.0033 * column + 0.0022 * oblique - 0.0011) * unit
			if low > 0.0:
				var r := 1.0
				var c := hip
				if v.y > knee.y:
					var t := clampf(inverse_lerp(hip.y, knee.y, v.y), 0.0, 1.0)
					c = hip.lerp(knee, t)
					r = lerpf(1.0, thigh, 1.0 - 0.62 * smoothstep(0.42, 1.0, t))
					if sculpt:
						# Vasto lateral mais alto. O medial forma uma gota
						# acima do joelho. O tendão da patela fica livre.
						var lateral := smoothstep(-0.024, 0.037, (absf(v.x) - c.x) / unit)
						var peak := lerpf(0.696, 0.396, lateral)
						var head := smoothstep(peak - 0.31, peak, t) * (1.0 - smoothstep(peak, 0.937, t))
						var front := smoothstep(-0.016, 0.038, (v.z - c.z) / unit)
						r += quad * head * lateral * (0.021 + 0.029 * front)
						var line := absf((absf(v.x) - c.x) / unit - 0.025 + 0.042 * t)
						var split := 1.0 - smoothstep(0.002,0.021,line)
						leg.z += unit * quad * front * head * (0.0038 - 0.0022 * split)
				else:
					var t := clampf(inverse_lerp(knee.y, ankle.y, v.y), 0.0, 1.0)
					c = knee.lerp(ankle, t)
					var joint := lerpf(1.0, thigh, 0.38)
					r = lerpf(joint, calf, smoothstep(0.02, 0.26, t))
					r = lerpf(r, lerpf(1.0, calf, 0.18), smoothstep(0.42, 0.95, t))
					if sculpt:
						# O gêmeo medial termina mais perto do tornozelo.
						var outside := smoothstep(-0.026,0.026,(absf(v.x)-c.x) / unit)
						var peak := lerpf(0.37,0.265,outside)
						var bulge := smoothstep(0.05,peak,t) * (1.0 - smoothstep(peak,peak+0.32,t))
						var rear := 1.0 - smoothstep(-0.025,0.024,(v.z-c.z) / unit)
						r += twins * rear * bulge * 0.063
						leg.z -= unit * rear * twins * bulge * 0.0028 * smoothstep(0.002,0.023,absf(absf(v.x)-c.x))
				# a face de dentro da coxa não cruza a linha do meio
				var inner := smoothstep(0.0, 0.030, absf(v.x)) if absf(v.x) < c.x else 1.0
				leg += Vector3((v.x - signf(v.x) * c.x) * (r - 1.0) * inner, 0.0, (v.z - c.z) * (r - 1.0))
			d += body.lerp(leg, low) * (1.0 - w)
			if glute != 0.0 and v.z < hip.z:
				# Glúteo máximo: uma massa de cada lado, mais cheia no meio, com a dobra firme embaixo e
				# passagem longa para a lombar. O sulco do meio fica onde está.
				var up := (v.y - (hip.y + 0.006 * h)) / h
				var side := (absf(v.x) - 0.047 * h) / h
				var tall := exp(-pow(up / (0.046 if up > 0.0 else 0.033), 2.0))
				var wide := exp(-pow(side / (0.036 if side > 0.0 else 0.030), 2.0))
				var rear := smoothstep(0.0, 0.040, (hip.z - v.z) / h)
				d.z -= glute * tall * wide * rear * (1.0 - w)
				d.x += signf(v.x) * glute * 0.16 * tall * smoothstep(0.03, 0.07, absf(v.x) / h) * rear * (1.0 - w)
		P[i] = v + d
	for key: String in J:
		var bone := _joint_bone(key)
		if (bone >= Bn.BRACO_E and bone <= Bn.MAO_D) or key.ends_with("-shoulder"):
			var v: Vector3 = J[key]
			v.x += signf(v.x) * shift
			J[key] = v


static func _torso(y: float, hip: float, mid: float, trunk: float, shoulder: float, neck: float, waist: float, chest: float) -> float:
	if y < mid:
		return waist * smoothstep(hip, mid, y)
	if y < trunk:
		return lerpf(waist, chest, smoothstep(mid, trunk, y))
	return chest * (1.0 - smoothstep(shoulder, neck, y))


## O tornozelo e o alto do peito ficam no mesmo nível. A perna que ganha
## comprimento cede a mesma medida do tronco, preservando a estatura da ficha.
static func _body_shift(y: float, levels: Vector4, hip: float, knee: float) -> float:
	if y < levels.y:
		return knee * inverse_lerp(levels.x, levels.y, y)
	if y < levels.z:
		return lerpf(knee, hip, inverse_lerp(levels.y, levels.z, y))
	return hip * inverse_lerp(levels.w, levels.z, y)


## A barriga muscular ganha volume em torno do eixo do osso, com transição
## suave nos tendões. Joelho, cotovelo, tornozelo e punho conservam o diâmetro.
static func _muscle(p: Vector3, start: Vector3, end: Vector3, peak: float) -> Vector3:
	var t := inverse_lerp(start.y, end.y, p.y)
	var c := start.lerp(end, t)
	var bell := smoothstep(0.025, peak, t) * (1.0 - smoothstep(peak, 0.94, t))
	return Vector3(p.x - signf(p.x) * c.x, 0, p.z - c.z) * bell


## Perfis distintos do vasto lateral, do medial perto da patela e dos
## posteriores. A face interna da coxa não atravessa a linha entre as pernas.
static func _thigh(p: Vector3, hip: Vector3, knee: Vector3, mass: float, front: float, back: float, hamstrings := 0.0) -> Vector3:
	var t := inverse_lerp(hip.y, knee.y, p.y)
	var center := hip.lerp(knee, t)
	var side := signf(p.x)
	var lateral := absf(p.x) - center.x
	var z := p.z - center.z
	var envelope := smoothstep(0.03, 0.39, t) * (1.0 - smoothstep(0.41, 0.94, t))
	var vastus := smoothstep(0.14, 0.54, t) * (1.0 - smoothstep(0.54, 0.95, t))
	var medial := smoothstep(0.53, 0.77, t) * (1.0 - smoothstep(0.77, 0.92, t))
	var width := mass * envelope + front * (vastus * 0.46 if lateral > 0.0 else medial * 0.65)
	var dx := lateral * width
	if dx < 0.0:
		dx *= smoothstep(0.0, 0.042, absf(p.x))
	var depth := mass * envelope + (front * vastus if z > 0.0 else back * envelope * 0.67)
	if z < 0.0 and hamstrings != 0.0:
		# Bíceps femoral lateral e semitendíneo medial. Evita somar
		# o volume da coxa ao do quadril na dobra superior.
		var peak := 0.47 if lateral > 0.0 else 0.56
		var belly := smoothstep(0.09, peak, t) * (1.0 - smoothstep(peak, 0.89, t))
		depth += hamstrings * belly * smoothstep(0.0, 0.043, -z)
	return Vector3(side * dx, 0.0, z * depth)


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
