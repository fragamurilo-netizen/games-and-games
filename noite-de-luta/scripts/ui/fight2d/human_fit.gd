class_name HumanFit
extends RefCounted
## Medidas reais na malha humana. A ficha diz quanto o atleta mede e pesa e a malha é fechada, então
## o volume dela dá os quilos. As larguras vêm de `AthleteAnatomy.measure`, a mesma régua do boneco
## 2D e do corpo da ficha: os três partem de um corpo só.

## Centímetros por unidade da luta. O esqueleto em pé soma 7,05 (a sola fica na junta do tornozelo).
const CM := 178.0 / 7.05
## A ficha mede o pescoço na base do trapézio; a malha, no meio.
const NECK := 0.74
const KEYS := ["socket", "chest", "waist", "hips", "arm", "thigh", "calf", "neck"]

## Formas que o ajuste pode mexer, com o limite de cada uma.
const KNOBS := {
	"shoulder-dist": 1.3, "torso-scale-horiz": 1.2, "torso-scale-depth": 1.2, "hip-waist": 0.8, "waist-circ": 1.2,
	"hip-scale-horiz": 1.2, "hip-scale-depth": 1.0, "upperarm-scale-horiz": 1.3, "upperarm-scale-depth": 1.3,
	"lowerarm-scale-depth": 1.0, "lowerarm-scale-horiz": 1.0, "upperleg-scale-horiz": 1.3, "upperleg-scale-depth": 1.3,
	"lowerleg-scale-horiz": 1.2, "lowerleg-scale-depth": 1.2, "neck-circ": 1.0,
}
## Peso de cada medida no ajuste. O quilo da balança manda mais.
const PULL := [1.0, 1.0, 1.0, 0.7, 1.0, 1.0, 0.9, 0.5, 3.0]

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
		for row: Array in [["arm", "l-shoulder", "l-elbow", 0.52], ["thigh", "l-upper-leg", "l-knee", 0.40], ["calf", "l-knee", "l-ankle", 0.30], ["neck", "neck", "head", 0.45]]:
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
	for row: Array in [["arm", "l-shoulder", "l-elbow"], ["thigh", "l-upper-leg", "l-knee"], ["calf", "l-knee", "l-ankle"], ["neck", "neck", "head"]]:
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
	return PackedFloat32Array([float(m.socket_span) * 0.5, v.chest, v.waist, v.hips, v.arm, v.thigh, v.calf, float(v.neck) * NECK])
