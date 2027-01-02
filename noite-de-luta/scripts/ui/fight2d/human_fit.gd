class_name HumanFit
extends RefCounted
## Réguas da malha humana: a malha é fechada, então o volume dela dá os quilos, e as faixas medem as
## larguras. O porte do corpo é do `HumanFrame`; daqui para baixo fica o ajuste do rosto pelas fotos.

## Centímetros por unidade da luta. O esqueleto em pé soma 7,05 (a sola fica na junta do tornozelo).
const CM := 178.0 / 7.05
const KEYS := ["socket", "chest", "waist", "hips", "arm", "thigh", "calf", "neck", "forearm", "depth"]

static var _bands := {}
static var _slopes := {}
static var _lock := Mutex.new()


## Volume fechado (cabeça e corpo) na unidade em que `p` estiver.
static func volume(d: HumanData, p: PackedVector3Array) -> float:
	var sum := 0.0
	var rp := d.rpos
	for part: String in ["body", "head"]:
		var t: PackedInt32Array = d.tris[part]
		for i in range(0, t.size(), 3):
			sum += p[rp[t[i]]].dot(p[rp[t[i + 1]]].cross(p[rp[t[i + 2]]]))
	return absf(sum) / 6.0


## Densidade do corpo (kg por litro) pela gordura, equação de Siri.
static func density(fat: float) -> float:
	return 4.95 / (clampf(fat, 0.03, 0.55) + 4.5)


## `stature` em centímetros dá a escala pelo corpo inteiro, em qualquer unidade de `p`.
static func kilos(d: HumanData, p: PackedVector3Array, fat: float, stature: float) -> float:
	return volume(d, p) * pow(stature / _tall(d, p), 3) / 1000.0 * density(fat)


## Vértices de cada faixa medida, achados uma vez na malha neutra.
static func bands(d: HumanData) -> Dictionary:
	_lock.lock()
	if _bands.is_empty():
		var used := {}
		for q in d.tris["body"]:
			used[d.rpos[q]] = true
		for q in d.tris["head"]:
			used[d.rpos[q]] = true
		var at := func(k: String) -> Vector3: return d.joints[d.joint_id[k]]
		var hip: Vector3 = at.call("l-upper-leg")
		var neck: Vector3 = at.call("neck")
		var span := neck.y - hip.y
		var b := {}
		# Tronco: fração da altura entre o quadril e a base do pescoço.
		for row: Array in [["chest", 0.60, 0.03], ["waist", 0.31, 0.03], ["hips", -0.06, 0.04]]:
			var ids := PackedInt32Array()
			for v: int in used:
				var q := d.pos[v]
				if absf((q.y - hip.y) / span - float(row[1])) < float(row[2]) and absf(q.z) < 2.3 and _torso(d, v):
					ids.append(v)
			b[row[0]] = ids
		for row: Array in [["arm", "l-shoulder", "l-elbow", 0.52], ["thigh", "l-upper-leg", "l-knee", 0.40], ["calf", "l-knee", "l-ankle", 0.30], ["neck", "neck", "head", 0.45], ["forearm", "l-elbow", "l-hand", 0.31]]:
			var a: Vector3 = at.call(row[1])
			var c: Vector3 = at.call(row[2])
			var ids := PackedInt32Array()
			for v: int in used:
				var q := d.pos[v]
				var t := (q - a).dot(c - a) / (c - a).length_squared()
				if absf(t - float(row[3])) < 0.045 and (q - a - (c - a) * t).length() < 1.45:
					ids.append(v)
			b[row[0]] = ids
		_bands = b
	_lock.unlock()
	return _bands


static func _torso(d: HumanData, v: int) -> bool:
	# Fora os braços: o tronco não passa da linha que vai da axila ao punho.
	var w := 0.0
	for k in 4:
		if d.bones[v * 4 + k] in Human3D.ARM_BONES or d.bones[v * 4 + k] >= Human3D.B_FING:
			w += d.weights[v * 4 + k]
	return w < 0.12


## Larguras da malha em unidades da ficha (meia largura no tronco e raio médio nos membros).
static func widths(d: HumanData, p: PackedVector3Array, j: PackedVector3Array, h: float) -> PackedFloat32Array:
	var b := bands(d)
	var out := PackedFloat32Array()
	out.append(absf(j[d.joint_id["l-shoulder"]].z) / h)
	for k: String in ["chest", "waist", "hips"]:
		var m := 0.0
		for v: int in b[k]:
			m = maxf(m, absf(p[v].z))
		out.append(m / h)
	for row: Array in [["arm", "l-shoulder", "l-elbow"], ["thigh", "l-upper-leg", "l-knee"], ["calf", "l-knee", "l-ankle"], ["neck", "neck", "head"], ["forearm", "l-elbow", "l-hand"]]:
		var a := j[d.joint_id[row[1]]]
		var axis := (j[d.joint_id[row[2]]] - a).normalized()
		var mid := Vector3.ZERO
		for v: int in b[row[0]]:
			mid += p[v]
		mid /= b[row[0]].size()
		var sum := 0.0
		for v: int in b[row[0]]:
			var q := p[v] - mid
			sum += (q - axis * q.dot(axis)).length()
		out.append(sum / b[row[0]].size() / h)
	# Meia profundidade da cintura. Sem ela o ajuste fechava o peso achatando a barriga: 33 cm de frente
	# por 11 de perfil.
	var front := -INF
	var back := INF
	for v: int in b["waist"]:
		front = maxf(front, p[v].x)
		back = minf(back, p[v].x)
	out.append((front - back) * 0.5 / h)
	return out


static func _floor(d: HumanData, p: PackedVector3Array) -> float:
	var low := INF
	for i in range(0, d.tris["body"].size(), 7):
		low = minf(low, p[d.rpos[d.tris["body"][i]]].y)
	return low


## Da sola ao alto da cabeça, em decímetros do molde.
static func _tall(d: HumanData, p: PackedVector3Array) -> float:
	var top := -INF
	for i in range(0, d.tris["head"].size(), 5):
		top = maxf(top, p[d.rpos[d.tris["head"][i]]].y)
	return top - _floor(d, p)


## Quanto a forma de pescoço do molde muda cada medida, relativo à própria medida. O retrato usa para levar o
## pescoço à largura da foto.
static func _slope(d: HumanData) -> Dictionary:
	_lock.lock()
	var ready := not _slopes.is_empty()
	_lock.unlock()
	if ready:
		return _slopes
	var p := d.pos.duplicate()
	var j := d.joints.duplicate()
	d.morph(p, j, "neck-circ", 1.0)
	var base := widths(d, d.pos, d.joints, 1.0)
	var got := widths(d, p, j, 1.0)
	for i in got.size():
		got[i] = got[i] / base[i] - 1.0
	_lock.lock()
	_slopes = {"neck-circ": got}
	_lock.unlock()
	return _slopes


## Medidas do adulto da pesquisa antropométrica ANSUR II pela altura e pelo peso: largura de ombro a
## ombro e circunferências, em centímetros. [média, por cm de altura, por quilo]; o ponto de partida é
## a altura e o peso médios de cada sexo. Regressão feita nos dados públicos da pesquisa (4.082 homens e
## 1.986 mulheres): com o mesmo peso, quem é mais alto tem braço, coxa e ombro mais finos, não mais largos.
const ADULT := {
	"m": {"cm": 175.6, "kg": 85.5, "shoulder": [51.0, -0.061, 0.215], "arm": [35.8, -0.122, 0.225], "forearm": [31.0, -0.032, 0.132], "thigh": [62.5, -0.184, 0.413], "calf": [39.2, -0.068, 0.189]},
	"f": {"cm": 162.8, "kg": 67.8, "shoulder": [45.0, -0.063, 0.244], "arm": [30.6, -0.140, 0.283], "forearm": [26.4, -0.032, 0.148], "thigh": [61.6, -0.194, 0.514], "calf": [37.3, -0.051, 0.223]},
}


static func adult(fem: bool, key: String, cm: float, kg: float) -> float:
	var t: Dictionary = ADULT["f" if fem else "m"]
	var c: Array = t[key]
	return float(c[0]) + float(c[1]) * (cm - float(t.cm)) + float(c[2]) * (kg - float(t.kg))


# --- Rosto -------------------------------------------------------------------------------------

## Onde cada marco do `FacePoints` cai no molde, lido por ele mesmo em fotos do próprio modelo
## (`tools/rosto3d_marcos.gd`). Assim o 3D é medido com a régua usada nas fotos dos atletas.
const MARKS := {
	0: Vector3(1.541, 6.661, 0.0), 2: Vector3(1.602, 6.798, 0.0), 4: Vector3(1.642, 6.958, 0.0), 6: Vector3(1.519, 7.245, 0.0),
	10: Vector3(1.498, 7.761, 0.0), 13: Vector3(1.562, 6.581, 0.0), 14: Vector3(1.529, 6.573, 0.0), 17: Vector3(1.467, 6.488, 0.0),
	33: Vector3(1.347, 7.287, 0.445), 37: Vector3(1.558, 6.681, 0.072), 54: Vector3(0.982, 7.649, 0.659), 61: Vector3(1.408, 6.569, 0.246),
	63: Vector3(1.301, 7.483, 0.502), 64: Vector3(1.515, 6.864, 0.17), 66: Vector3(1.435, 7.531, 0.311), 67: Vector3(1.372, 7.768, 0.356),
	70: Vector3(1.239, 7.426, 0.551), 84: Vector3(1.449, 6.489, 0.056), 98: Vector3(1.48, 6.806, 0.145), 105: Vector3(1.369, 7.526, 0.424),
	107: Vector3(1.501, 7.52, 0.153), 132: Vector3(0.742, 6.8, 0.613), 133: Vector3(1.39, 7.267, 0.168), 144: Vector3(1.393, 7.235, 0.359),
	150: Vector3(1.139, 6.366, 0.364), 152: Vector3(1.36, 6.195, 0.0), 153: Vector3(1.391, 7.238, 0.268), 158: Vector3(1.409, 7.353, 0.283),
	160: Vector3(1.369, 7.345, 0.386), 162: Vector3(0.74, 7.423, 0.704), 168: Vector3(1.507, 7.347, 0.0), 172: Vector3(0.916, 6.521, 0.518),
	176: Vector3(1.275, 6.245, 0.21), 234: Vector3(0.69, 7.098, 0.711), 263: Vector3(1.347, 7.287, -0.445), 267: Vector3(1.558, 6.681, -0.072),
	284: Vector3(0.982, 7.649, -0.659), 291: Vector3(1.408, 6.569, -0.246), 293: Vector3(1.301, 7.483, -0.502), 294: Vector3(1.515, 6.864, -0.17),
	296: Vector3(1.435, 7.531, -0.311), 297: Vector3(1.372, 7.768, -0.356), 300: Vector3(1.239, 7.426, -0.551), 314: Vector3(1.449, 6.489, -0.056),
	327: Vector3(1.48, 6.806, -0.145), 334: Vector3(1.369, 7.526, -0.424), 336: Vector3(1.501, 7.52, -0.153), 361: Vector3(0.742, 6.8, -0.613),
	362: Vector3(1.39, 7.267, -0.168), 373: Vector3(1.393, 7.235, -0.359), 379: Vector3(1.139, 6.366, -0.364), 380: Vector3(1.391, 7.238, -0.268),
	385: Vector3(1.409, 7.353, -0.283), 387: Vector3(1.369, 7.345, -0.386), 389: Vector3(0.74, 7.423, -0.704), 397: Vector3(0.916, 6.521, -0.518),
	400: Vector3(1.275, 6.245, -0.21), 454: Vector3(0.69, 7.098, -0.711), 468: Vector3(1.337, 7.314, 0.32), 473: Vector3(1.337, 7.314, -0.32),
}
## Formas do rosto que o ajuste comanda, com o limite de cada uma.
const FACE := {
	"head-scale-horiz": 0.7, "head-scale-vert": 0.8, "head-fat": 0.7, "head-square": 0.8, "head-triangular": 0.5,
	"head-invertedtriangular": 0.5, "chin-height": 1.0, "chin-width": 1.0, "chin-bones": 1.0, "chin-jaw-drop": 0.6,
	"cheek-bones": 0.7, "cheek-volume": 0.7, "forehead-temple": 0.9, "forehead-scale-vert": 0.8,
	"eye-scale": 0.9, "eye-height1": 0.7, "eye-height2": 0.8, "eye-height3": 0.7, "eye-corner1": 0.7, "eye-corner2": 0.9,
	"eye-push1": 0.7, "eye-push2": 0.7, "eye-trans": 1.0,
	"nose-width1": 0.8, "nose-width2": 1.0, "nose-width3": 1.0, "nose-nostrils-width": 0.8, "nose-flaring": 0.8,
	"nose-scale-vert": 1.0, "nose-trans": 0.8, "nose-base": 0.6,
	"mouth-scale-horiz": 1.0, "mouth-trans": 1.0, "mouth-upperlip-height": 0.9, "mouth-lowerlip-height": 0.9,
	"mouth-upperlip-middle": 0.7, "mouth-lowerlip-middle": 0.7, "mouth-upperlip-volume": 0.7, "mouth-lowerlip-volume": 0.7,
}
## Fica de fora o que não é forma do osso ou da pele: a sobrancelha é pintada (`brow_height`).
const PAINTED := ["sobrancelha", "sobrancelha_vao", "testa_altura"]

static var _marks := PackedInt32Array()
static var _face_slopes := {}
static var _faces := {}


## Proporções do rosto real deste atleta: a distância da média que a ficha guarda, em desvios,
## aplicada à média e ao desvio medidos nas fotos de atletas de verdade.
static func face_goal(f: Dictionary) -> Dictionary:
	if not PhotoModel.ready():
		return {}
	var cal: Dictionary = PhotoModel._cal
	var got := PhotoModel._predict(f)
	var out := {}
	for i in got.size():
		var z := (got[i] - float(cal.jogo.mean[i])) / maxf(0.0001, float(cal.jogo.spread[i]))
		out[cal.ratios[i]] = float(cal.real.mean[i]) + clampf(z, -2.6, 2.6) * float(cal.real.std[i])
	# Os pontos 160/158 e 144/153 ficam por fora do bordo das pálpebras.
	# Na malha a parte visível do globo é menor que a medida entre eles.
	# O volume dos lábios também encobre parte do vermelhão.
	var open := clampf(float(f.get("eye_h", 0.108)) - 0.108, -0.045, 0.055)
	out.abertura = clampf(0.31 + 0.62 * (float(out.abertura) - 0.25) + 0.94 * open, 0.21, 0.402)
	out.labio_sup = clampf(float(out.labio_sup) + 0.011, 0.029, 0.058)
	var jaw := clampf(float(f.get("jaw", 0.79)) - 0.79, -0.15, 0.15)
	var chin := clampf(float(f.get("chin_width", 1.0)) - 1.0, -0.32, 0.32)
	# O ajuste por foto usa uma população única. Reintroduz o contorno do
	# queixo e da mandíbula do editor sem mexer na largura dos olhos.
	var fem := float(bool(f.get("fem", false)))
	out.mandibula += 0.14 * jaw - 0.031 * fem
	out.mandibula_baixa += 0.16 * jaw - 0.046 * fem
	out.queixo_largura += 0.09 * chin - 0.029 * fem
	out.boca = clampf(float(out.boca) + 0.014, 0.282, 0.482)
	return out


static func _mark_ids(d: HumanData) -> PackedInt32Array:
	_lock.lock()
	if _marks.is_empty():
		var ids := PackedInt32Array()
		ids.resize(FacePoints.COUNT)
		var used := {}
		for q in d.tris["head"]:
			used[d.rpos[q]] = true
		for k: int in MARKS:
			var near := INF
			for v: int in used:
				var dist := d.pos[v].distance_squared_to(MARKS[k])
				if dist < near:
					near = dist
					ids[FacePoints.I[k]] = v
		_marks = ids
	_lock.unlock()
	return _marks


## As proporções do `FacePoints` lidas na malha, de frente.
static func face_ratios(d: HumanData, p: PackedVector3Array) -> Dictionary:
	var pts := PackedVector2Array()
	for v in _mark_ids(d):
		pts.append(Vector2(-p[v].z, -p[v].y))
	# A pupila cai no globo, que fica fora da pele: vale o meio da abertura do olho.
	for eye: Array in [[468, 33, 133, 160, 144, 158, 153], [473, 263, 362, 387, 373, 385, 380]]:
		var c := Vector2.ZERO
		for k in range(1, 7):
			c += pts[FacePoints.I[eye[k]]] / 6.0
		pts[FacePoints.I[eye[0]]] = c
	return FacePoints.ratios(pts)


static func _face_slope(d: HumanData) -> Dictionary:
	_lock.lock()
	var ready := not _face_slopes.is_empty()
	_lock.unlock()
	if ready:
		return _face_slopes
	var base := face_ratios(d, d.pos)
	var made := {}
	for name: String in FACE:
		# Alargar e estreitar são formas diferentes no molde: cada sentido tem a sua medida.
		for tag: String in ["+" + name, "-" + name]:
			if not d.has(tag):
				continue
			var p := d.pos.duplicate()
			var j := d.joints.duplicate()
			d.apply(p, j, tag, 1.0)
			var got := face_ratios(d, p)
			var row := {}
			for k: String in got:
				row[k] = float(got[k]) - float(base[k])
			made[tag] = row
	_lock.lock()
	_face_slopes = made
	_lock.unlock()
	return made


## Pesos das formas do rosto (com o sinal no nome, como no `HumanData.apply`) que levam a malha às proporções do atleta.
static func face(r: Rig2D, d: HumanData, p0: PackedVector3Array, j0: PackedVector3Array) -> Dictionary:
	var goal := face_goal(r.face)
	if goal.is_empty():
		return {}
	var key := hash([goal, r.fem, r.face.get("skin")])
	_lock.lock()
	var saved: Dictionary = _faces.get(key, {})
	_lock.unlock()
	if not saved.is_empty():
		return saved
	var slope := _face_slope(d)
	var std: Array = PhotoModel._cal.real.std
	var names: Array = PhotoModel._cal.ratios
	var x := {}
	for n: String in slope:
		x[n] = 0.0
	for turn in 3:
		var p := p0.duplicate()
		var j := j0.duplicate()
		for n: String in slope:
			d.apply(p, j, n, x[n])
		var now := face_ratios(d, p)
		var left := PackedFloat64Array()
		var used := []
		for i in names.size():
			if names[i] in PAINTED:
				continue
			used.append([names[i], maxf(0.0001, float(std[i]))])
			left.append((float(goal[names[i]]) - float(now[names[i]])) / float(std[i]))
		for sweep in 40:
			for n: String in slope:
				var row: Dictionary = slope[n]
				var up := -0.25 * float(x[n])
				var down := 0.25
				for i in used.size():
					var s: float = float(row[used[i][0]]) / used[i][1]
					up += s * left[i]
					down += s * s
				var lim: float = FACE[n.substr(1)]
				var to := clampf(float(x[n]) + up / down, 0.0, lim)
				var move := to - float(x[n])
				x[n] = to
				for i in used.size():
					left[i] -= float(row[used[i][0]]) / used[i][1] * move
	_lock.lock()
	if _faces.size() > 96:
		_faces.clear()
	_faces[key] = x
	_lock.unlock()
	return x


## Quanto a sobrancelha pintada sai da posição do molde para ficar na altura medida no atleta.
## O marco 105/334 do rosto é a borda de cima dela. Em unidades do desenho da pele (meio dm).
static func brow_drop(r: Rig2D, d: HumanData, p: PackedVector3Array) -> float:
	var goal := face_goal(r.face)
	if goal.is_empty():
		return 0.0
	var line := 0.238 + (float(goal.sobrancelha) - float(face_ratios(d, p).sobrancelha)) * 1.42
	var style := HumanDress.brow_style(r)
	return clampf(line * 0.5 - style.w * 0.6 - style.y - 0.108, -0.055, 0.03) * 0.55


## Variações que a vista frontal não mede. As formas vêm do mesmo conjunto
## da pele, antes das expressões e do encaixe da arcada. Unidade em dm.
static func face_details(r: Rig2D, d: HumanData, p: PackedVector3Array, j: PackedVector3Array) -> void:
	var f := r.face
	var age := smoothstep(25.0, 50.0, float(f.get("age", 28)))
	var swelling := clampf(float(f.get("cauli", 0.0)), 0.0, 1.0)
	var angular := clampf((float(f.get("chin_sq", 1.8)) - 1.8) * 0.36, -0.28, 0.43)
	d.morph(p, j, "head-oval", (0.38 if r.fem else 0.07) - angular)
	# A projeção lateral lida pelo perfil 2D independe da altura frontal.
	d.morph(p, j, "chin-prominent", clampf((float(f.get("chin_pad", 0.9)) - 0.9) * 0.83, -0.29, 0.32))
	d.morph(p, j, "chin-triangle", (0.23 if r.fem else 0.0) - angular * 0.5)
	d.morph(p, j, "ear-lobe", clampf((float(f.get("lobe", 1.0)) - 1.0) * 0.55 + age * 0.10, -0.5, 0.4))
	d.morph(p, j, "ear-rot", clampf(2.4 * float(f.get("ear_rotate", 0.0)), -0.36, 0.36))
	d.morph(p, j, "ear-scale-depth", clampf((float(f.get("ear_width", 1.0)) - 1.0) * 1.8 + 0.22 * swelling, -0.42, 0.51))
	d.morph(p, j, "ear-scale-vert", clampf((float(f.get("ear_height", 1.0)) - 1.0) * 1.7, -0.4, 0.4))
	d.morph(p, j, "ear-shape-round", 0.34 * swelling)
	d.morph(p, j, "mouth-cupidsbow", clampf(0.51 * (float(f.get("bow", 0.7)) - 0.7), -0.38, 0.48))
	d.morph(p, j, "mouth-angles", clampf(0.22 - 0.65 * float(f.get("corner", 0.0)), -0.32, 0.62))
	d.morph(p, j, "mouth-philtrum-volume", clampf(float(f.get("philtrum", 0.3)) - 0.3, -0.3, 0.6))
	d.morph(p, j, "mouth-laugh-lines", 0.26 * age + 0.13 * float(f.get("corner_lines", 0.0)))
	d.morph(p, j, "nose-nostrils-angle", clampf(float(f.get("nostril_angle", 0.0)), -0.32, 0.32))
	d.morph(p, j, "nose-septumangle", clampf(-0.34 * float(f.get("nose_septum", 0.0)), -0.4, 0.3))
	d.morph(p, j, "nose-curve", clampf(0.33 * float(f.get("nose_hook", 0.0)) - 0.38 * float(f.get("bridge_low", 0.0)), -0.38, 0.38))
	d.morph(p, j, "eye-bag-height", 0.18 * age)
	var skew := clampf(float(f.get("asym", 0.0)), -1.0, 1.0)
	var bend := clampf(float(f.get("nose_dx", 0.0)) + float(f.get("nose_dx_t", 0.0)), -0.096, 0.096)
	var corner := clampf(float(f.get("lip_asym", 0.0)), -1.0, 1.0)
	var k := Vector3(-0.71 * bend - skew * 0.008, corner * 0.021 + skew * 0.013, swelling * 0.059)
	for index: Vector4 in _face_fields(d):
		var i := int(index.w)
		p[i].z += index.x * k.x + index.z * k.z
		p[i].y += index.y * k.y
	# Medidas do retrato em repouso, convertidas para decímetros. As
	# máscaras se sobrepõem na bochecha e se anulam antes da pálpebra.
	var reach := clampf(float(f.get("chin_advance", 0.0)), -0.068, 0.078)
	var shift := clampf(float(f.get("jaw_shift", 0.0)), -0.013, 0.013)
	var jaw := 0.119 * clampf(float(f.get("masseter", 0.84)) - 0.84, -0.42, 0.58)
	var bone := 0.42 * clampf(float(f.get("malar_width", 1.0)) - 1.0, -0.16, 0.18)
	var lift := 0.9 * clampf(0.174 - float(f.get("malar_height", 0.174)), -0.04, 0.05)
	var tilt := clampf(float(f.get("malar_tilt", 0.0)), -0.008, 0.008)
	var fat := 0.086 * clampf(float(f.get("cheek_pad", 0.68)) - 0.68, -0.33, 0.84)
	var drop := clampf(float(f.get("cheek_drop", 0.0)), -0.016, 0.053)
	var arch := 0.081 * clampf(float(f.get("arch_relief", 0.43)) - 0.43, -0.43, 0.57)
	var root := clampf(float(f.get("nose_root", 0.0)), -0.038, 0.038)
	for field: Vector4 in _cheek_fields:
		var i := int(field.w)
		var side := signf(d.pos[i].z)
		var cheek := bone * field.x + fat * field.y
		p[i].x += 0.62 * cheek
		p[i].y += (lift + side * tilt) * field.x - drop * field.y
		p[i].z += side * (cheek + jaw * field.z)
	for field: Vector4 in _profile_fields:
		var i := int(field.w)
		p[i].x += reach * field.x + arch * field.y + root * field.z
		p[i].z += shift * field.x


static var _detail_fields := PackedVector4Array()
static var _cheek_fields := PackedVector4Array()
static var _profile_fields := PackedVector4Array()


## Cada vértice aparece uma única vez, mesmo nas costuras UV. Referenciar o
## molde, e não a posição deformada, mantém o detalhe no mesmo lugar.
static func _face_fields(d: HumanData) -> PackedVector4Array:
	_lock.lock()
	if _detail_fields.is_empty():
		var seen := {}
		for id in d.tris["head"]:
			var i := d.rpos[id]
			if seen.has(i):
				continue
			seen[i] = true
			var t := d.pos[i]
			var z := absf(t.z)
			var nose := smoothstep(1.40, 1.61, t.x) * (1.0 - smoothstep(0.065, 0.25, z))
			nose *= smoothstep(6.75, 6.94, t.y) * (1.0 - smoothstep(6.99, 7.35, t.y))
			var lip := smoothstep(1.22, 1.4, t.x) * smoothstep(0.0, 0.255, z) * (1.0 - smoothstep(0.29, 0.43, z))
			lip *= 1.0 - smoothstep(0.05, 0.21, absf(t.y - 6.59))
			var ring := Vector2((t.x - 0.46 + (t.y - 7.12) * 0.14) / 0.19, (t.y - 7.12) / 0.23).length()
			var ear := (1.0 - smoothstep(0.60, 1.12, ring)) * smoothstep(0.65, 0.74, z)
			ear *= 1.0 - 0.40 * smoothstep(0.75, 0.84, z)
			if nose + lip + ear > 0.0:
				_detail_fields.append(Vector4(nose, signf(t.z) * lip, signf(t.z) * ear, i))
			# O zigomático acompanha a borda inferior da órbita. O
			# masseter fica mais atrás, junto ao ângulo da mandíbula.
			var malar := exp(-Vector2((z - 0.51) / 0.209, (t.y - 7.04) / 0.154).length_squared())
			malar *= smoothstep(0.83, 1.22, t.x) * (1.0 - smoothstep(7.09, 7.19, t.y))
			var cheek := exp(-Vector2((z - 0.49) / 0.169, (t.y - 6.78) / 0.202).length_squared())
			cheek *= smoothstep(0.79, 1.18, t.x) * smoothstep(0.25, 0.41, z)
			var jaw := exp(-Vector2((t.x - 0.845) / 0.253, (t.y - 6.63) / 0.27).length_squared())
			jaw *= smoothstep(0.36, 0.59, z) * smoothstep(0.54, 0.74, t.x)
			if malar + cheek + jaw > 0.001:
				_cheek_fields.append(Vector4(malar, cheek, jaw, i))
			var chin := exp(-Vector2(z / 0.32, (t.y - 6.26) / 0.182).length_squared())
			chin *= smoothstep(0.89, 1.29, t.x) * (1.0 - smoothstep(6.36, 6.49, t.y))
			var brow := exp(-Vector2((z - 0.31) / 0.268, (t.y - 7.49) / 0.127).length_squared())
			brow *= smoothstep(7.37, 7.47, t.y) * smoothstep(1.05, 1.30, t.x)
			var root := exp(-Vector2(z / 0.113, (t.y - 7.29) / 0.198).length_squared())
			root *= smoothstep(1.21, 1.37, t.x) * (1.0 - smoothstep(0.105, 0.163, z))
			if chin + brow + root > 0.001:
				_profile_fields.append(Vector4(chin, brow, root, i))
	_lock.unlock()
	return _detail_fields


static var _lash_roots: Array = []
static var _lash_lock := Mutex.new()
## Pontos da beira das pálpebras: 1 na de cima, -1 na de baixo.
static var _lid_rim := {}


static func _rim(d: HumanData) -> Dictionary:
	_lash_lock.lock()
	if _lid_rim.is_empty():
		var close := {}
		for tag: String in ["e:blink", "e:slit"]:
			var e := d.delta(tag)
			var ids: PackedInt32Array = e[0]
			var off: PackedVector3Array = e[1]
			for i in ids.size():
				if (tag == "e:blink" and off[i].y < -0.05) or (tag == "e:slit" and off[i].y > 0.018):
					close[ids[i]] = 1.0 if tag == "e:blink" else -1.0
		for q in d.tris["head"]:
			var v: int = d.rpos[q]
			if close.has(v) and d.pos[v].x > 1.30:
				_lid_rim[v] = close[v]
	_lash_lock.unlock()
	return _lid_rim


## O globo no meio da abertura da própria pessoa. O ajuste do rosto pelo retrato empurrava um dos globos até cinco
## milímetros para o nariz, e a pessoa parada de frente parecia olhar para o lado. A pupila humana fica perto do meio da
## abertura, um milímetro para dentro e um pouco acima.
static func seat_eyes(d: HumanData, p: PackedVector3Array, j: PackedVector3Array) -> void:
	var rim := _rim(d)
	for side: float in [1.0, -1.0]:
		var lo := INF
		var hi := -INF
		var level := 0.0
		var n := 0
		for v: int in rim:
			if signf(d.pos[v].z) != side:
				continue
			lo = minf(lo, p[v].z)
			hi = maxf(hi, p[v].z)
			level += p[v].y
			n += 1
		if n == 0:
			continue
		level /= n
		var wide := hi - lo
		var id: int = d.joint_id["l-eye" if side > 0.0 else "r-eye"]
		var from := j[id]
		var to := Vector3(from.x, level + clampf(from.y - level, 0.006 * wide, 0.075 * wide), (lo + hi) * 0.5 - side * 0.055 * wide)
		HumanScan._shift(d, p, "eyes", to - from, side)
		j[id] = to
		HumanScan._clear_globe(p, _orbit(d, id), to)


static var _orbits := {}


## Distância de cada ponto da pálpebra ao centro do globo no molde.
static func _orbit(d: HumanData, id: int) -> Dictionary:
	_lash_lock.lock()
	if not _orbits.has(id):
		_orbits[id] = HumanScan._lids(d, d.pos, d.joints[id])
	var out: Dictionary = _orbits[id]
	_lash_lock.unlock()
	return out


## O cílio nasce na beira da pálpebra. O ajuste do rosto mexe na pele ponto a ponto e a faixa de fios ficava até quatro
## milímetros fora do lugar, em cima da pálpebra ou na frente do olho. Cada fio anda o que a beira junto dele andou.
static func seat_lashes(d: HumanData, p: PackedVector3Array) -> void:
	var rim := _rim(d)
	_lash_lock.lock()
	if _lash_roots.is_empty():
		var done := {}
		for q in d.tris["lash"]:
			var v: int = d.rpos[q]
			if done.has(v):
				continue
			done[v] = true
			var a := d.pos[v]
			var top: bool = d.uv[q].y > 0.041
			var who := PackedInt32Array()
			var how := PackedFloat32Array()
			var sum := 0.0
			for r: int in rim:
				var b := d.pos[r]
				if signf(b.z) != signf(a.z) or (rim[r] > 0.0) != top:
					continue
				var w := exp(-pow((b.z - a.z) / 0.016, 2.0) - pow((b.y - a.y) / 0.05, 2.0))
				if w > 0.002:
					who.append(r)
					how.append(w)
					sum += w
			_lash_roots.append([v, who, how, sum])
	_lash_lock.unlock()
	for row: Array in _lash_roots:
		var who: PackedInt32Array = row[1]
		if who.is_empty():
			continue
		var how: PackedFloat32Array = row[2]
		var move := Vector3.ZERO
		for i in who.size():
			move += (p[who[i]] - d.pos[who[i]]) * how[i]
		p[row[0]] = d.pos[row[0]] + move / float(row[3])
