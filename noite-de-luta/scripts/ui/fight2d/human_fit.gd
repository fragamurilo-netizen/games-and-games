class_name HumanFit
extends RefCounted
## Medidas reais na malha humana. A ficha diz quanto o atleta mede e pesa e a malha é fechada, então
## o volume dela dá os quilos. As larguras vêm de `AthleteAnatomy.measure`, a mesma régua do boneco
## 2D e do corpo da ficha: os três partem de um corpo só.

## Centímetros por unidade da luta. O esqueleto em pé soma 7,05 (a sola fica na junta do tornozelo).
const CM := 178.0 / 7.05
## A ficha mede o pescoço na base do trapézio; a malha, no meio.
const NECK := 0.86
const KEYS := ["socket", "chest", "waist", "hips", "arm", "thigh", "calf", "neck", "forearm"]

## Formas que o ajuste pode mexer, com o limite de cada uma.
const KNOBS := {
	"shoulder-dist": 1.3, "torso-scale-horiz": 1.2, "torso-scale-depth": 1.2, "hip-waist": 0.8, "waist-circ": 1.2,
	"hip-scale-horiz": 1.2, "hip-scale-depth": 1.0, "upperarm-scale-horiz": 1.3, "upperarm-scale-depth": 1.3,
	"lowerarm-scale-depth": 1.0, "lowerarm-scale-horiz": 1.0, "upperleg-scale-horiz": 1.3, "upperleg-scale-depth": 1.3,
	"lowerleg-scale-horiz": 1.2, "lowerleg-scale-depth": 1.2, "neck-circ": 1.0,
}
## Peso de cada medida no ajuste. O quilo da balança manda mais.
const PULL := [1.0, 1.0, 1.0, 0.7, 1.0, 1.0, 0.9, 0.5, 1.0, 4.5]

static var _bands := {}
static var _slopes := {}
static var _solved := {}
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


static func kilos(d: HumanData, p: PackedVector3Array, fat: float) -> float:
	return volume(d, p) * pow(CM, 3) / 1000.0 * density(fat)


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
	return out


## Escala do molde (dm) para unidades da ficha, a mesma conta de `Human3D._place`.
static func _scale(r: Rig2D, d: HumanData, p: PackedVector3Array, j: PackedVector3Array) -> float:
	return (r.thigh_length + r.shin_length + r.torso_length) / (j[d.joint_id.neck].y - _floor(d, p))


static func _floor(d: HumanData, p: PackedVector3Array) -> float:
	var low := INF
	for i in range(0, d.tris["body"].size(), 7):
		low = minf(low, p[d.rpos[d.tris["body"][i]]].y)
	return low


## Todas as medidas de um corpo no molde, com o quilo no fim (relativo ao da ficha).
static func _read(r: Rig2D, d: HumanData, p: PackedVector3Array, j: PackedVector3Array) -> PackedFloat32Array:
	var k := _scale(r, d, p, j)
	var out := widths(d, p, j, 1.0 / k)
	var kg := volume(d, p) * pow(k * r.height_k * CM, 3) / 1000.0 * density(float(r.face.get("body_fat", 0.16)))
	out.append(kg / maxf(30.0, float(r.face.get("weight_kg", 77.0))))
	return out


## Quanto cada forma muda cada medida, tirado uma vez da malha neutra (relativo à própria medida).
static func _slope(d: HumanData) -> Dictionary:
	_lock.lock()
	var ready := not _slopes.is_empty()
	_lock.unlock()
	if ready:
		return _slopes
	var made := {}
	var base := widths(d, d.pos, d.joints, 1.0)
	base.append(volume(d, d.pos))
	for name: String in KNOBS:
		var p := d.pos.duplicate()
		var j := d.joints.duplicate()
		d.morph(p, j, name, 1.0)
		var got := widths(d, p, j, 1.0)
		got.append(volume(d, p))
		for i in got.size():
			got[i] = got[i] / base[i] - 1.0
		made[name] = got
	_lock.lock()
	_slopes = made
	_lock.unlock()
	return made


## Leva `p` e `j` às medidas do atleta. A solução fica guardada: remontar o corpo só a aplica.
static func body(r: Rig2D, d: HumanData, p: PackedVector3Array, j: PackedVector3Array) -> void:
	var f := r.face
	if f.is_empty() or not f.has("anatomy") or not f.has("weight_kg"):
		return
	var key := hash([f.anatomy, f.get("weight_kg"), f.get("stature_cm"), f.get("body_fat"), f.get("muscle"), f.get("build"), f.get("trap"), f.get("m3d"), r.fem, f.get("skin"), int(f.get("age", 28))])
	var saved: Dictionary = {}
	_lock.lock()
	saved = _solved.get(key, {})
	_lock.unlock()
	if saved.is_empty():
		saved = _solve(r, d, p, j)
		_lock.lock()
		if _solved.size() > 96:
			_solved.clear()
		_solved[key] = saved
		_lock.unlock()
	for name: String in saved:
		d.morph(p, j, name, saved[name])


static func _solve(r: Rig2D, d: HumanData, p0: PackedVector3Array, j0: PackedVector3Array) -> Dictionary:
	var slope := _slope(d)
	var goal := targets(r)
	goal.append(1.0)
	var names := KNOBS.keys()
	var x := PackedFloat64Array()
	x.resize(names.size())
	for turn in 3:
		var p := p0.duplicate()
		var j := j0.duplicate()
		for i in names.size():
			d.morph(p, j, names[i], x[i])
		var now := _read(r, d, p, j)
		var miss := PackedFloat64Array()
		for i in now.size():
			miss.append(goal[i] / maxf(0.01, now[i]) - 1.0)
		x = _step(slope, names, x, miss)
	var out := {}
	for i in names.size():
		out[names[i]] = x[i]
	return out


## Mínimos quadrados com freio: fecha as medidas mexendo o menos possível em cada forma.
static func _step(slope: Dictionary, names: Array, x: PackedFloat64Array, miss: PackedFloat64Array) -> PackedFloat64Array:
	var y := x.duplicate()
	# Descida por coordenadas: poucas formas, limites diretos e sem inverter matriz.
	var left := miss.duplicate()
	for sweep in 40:
		for i in names.size():
			var s: PackedFloat32Array = slope[names[i]]
			var up := 0.0
			var down := 0.0025
			for k in left.size():
				up += PULL[k] * s[k] * left[k]
				down += PULL[k] * s[k] * s[k]
			var top: float = KNOBS[names[i]]
			var to := clampf(y[i] + (up - 0.0025 * y[i]) / down, -top, top)
			var move := to - y[i]
			y[i] = to
			for k in left.size():
				left[k] -= s[k] * move
	return y


static func targets(r: Rig2D) -> PackedFloat32Array:
	var f := r.face
	var cm := float(f.get("stature_cm", 178.0))
	var m := AthleteAnatomy.measure(f, cm, cm)
	var v: Dictionary = m.volumes
	# Sem a medida do antebraço o ajuste de volume acumulava ali a diferença
	# de peso até ultrapassar o braço. A maior espessura fica abaixo da dobra.
	var anatomy: Dictionary = f.get("anatomy", {})
	var fore := clampf(0.82 + 0.32 * (float(anatomy.get("forearms", 1.0)) - 1.0), 0.75, 0.90)
	return PackedFloat32Array([float(m.socket_span) * 0.5, v.chest, v.waist, v.hips,
		v.arm, v.thigh, v.calf, float(v.neck) * NECK, float(v.arm) * fore])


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
