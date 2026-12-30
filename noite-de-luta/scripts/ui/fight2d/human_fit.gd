class_name HumanFit
extends RefCounted
## Medidas reais na malha humana. A ficha diz quanto o atleta mede e pesa e a malha é fechada, então
## o volume dela dá os quilos. As larguras vêm de `AthleteAnatomy.measure`, a mesma régua do boneco
## 2D e do corpo da ficha: os três partem de um corpo só.

## Centímetros por unidade da luta. O esqueleto em pé soma 7,05 (a sola fica na junta do tornozelo).
const CM := 178.0 / 7.05
## A ficha mede o pescoço na base do trapézio; a malha, no meio.
const NECK := 0.86
const KEYS := ["socket", "chest", "waist", "hips", "arm", "thigh", "calf", "neck", "forearm", "depth"]

## Formas que o ajuste pode mexer, com o limite de cada uma.
const KNOBS := {
	"shoulder-dist": 3.0, "torso-scale-horiz": 1.2, "torso-scale-depth": 1.2, "hip-waist": 0.8, "waist-circ": 1.2,
	"hip-scale-horiz": 1.2, "hip-scale-depth": 1.0, "upperarm-scale-horiz": 1.3, "upperarm-scale-depth": 1.3,
	"lowerarm-scale-depth": 1.8, "lowerarm-scale-horiz": 1.8, "upperleg-scale-horiz": 1.3, "upperleg-scale-depth": 1.3,
	"lowerleg-scale-horiz": 1.2, "lowerleg-scale-depth": 1.2, "neck-circ": 1.33,
}
## Peso de cada medida no ajuste. O quilo da balança manda mais.
const PULL := [6.0, 0.8, 1.6, 1.8, 2.2, 2.2, 1.8, 0.5, 3.6, 1.3, 4.5]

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


## Escala do molde (dm) para unidades da ficha, a mesma conta de `Human3D._place`.
static func _scale(r: Rig2D, d: HumanData, p: PackedVector3Array, j: PackedVector3Array) -> float:
	return (r.thigh_length + r.shin_length + r.torso_length) / (j[d.joint_id.neck].y - _floor(d, p))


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


## Todas as medidas de um corpo no molde, com o quilo no fim (relativo ao da ficha).
static func _read(r: Rig2D, d: HumanData, p: PackedVector3Array, j: PackedVector3Array) -> PackedFloat32Array:
	var k := _scale(r, d, p, j)
	var out := widths(d, p, j, 1.0 / k)
	# A câmera normaliza a altura na pesagem. Usá-la aqui mudava o
	# volume físico e contaminava a solução em cache para a luta.
	# O centímetro sai do corpo inteiro, da sola ao alto da cabeça. Com a constante antiga o boneco
	# ficava 3% mais baixo que a ficha e o ajuste punha 10% de volume a mais para fechar o peso.
	var stature := (r.stature_scale if r.stature_scale > 0.0 else r.height_k) * 178.0
	if r.face.has("stature_cm"):
		stature = float(r.face.stature_cm)
	var kg := volume(d, p) * pow(stature / _tall(d, p), 3) / 1000.0 * density(float(r.face.get("body_fat", 0.16)))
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
	var key := hash([f.anatomy, f.get("weight_kg"), f.get("stature_cm"), f.get("body_fat"), f.get("muscle"), f.get("build"), f.get("trap"), f.get("m3d"), r.fem, f.get("skin"), int(f.get("age", 28)),
		r.division_id, r.body_edits, f.get("texture_seed",f.get("ink_seed",0)), r.stature_scale if r.stature_scale > 0.0 else r.height_k])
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
	_nape(r, d, p, j)


## A forma do pescoço quase não engrossa a malha, e o atleta de luta tem pescoço da largura do rosto. Abre
## em volta da coluna, do trapézio ao maxilar, sem levar queixo, orelha ou clavícula.
static func _nape(r: Rig2D, d: HumanData, p: PackedVector3Array, j: PackedVector3Array) -> void:
	var a: Dictionary = r.face.anatomy
	var trap := clampf(float(r.face.get("trap", 0.35)), 0.0, 1.0)
	var grow := ((0.05 if r.fem else 0.11) + 0.05 * trap + 0.6 * (float(a.get("neck_width", 1.0)) - 1.0))
	grow = clampf(grow, 0.0, 0.20)
	var spine := j[d.joint_id["neck"]].lerp(j[d.joint_id["head"]], 0.5).x
	for i in d.pos.size():
		var q := d.pos[i]
		if q.y < 5.0 or q.y > 6.6 or absf(q.z) > 1.3:
			continue
		var w := smoothstep(5.0, 5.55, q.y) * (1.0 - smoothstep(6.10, 6.55, q.y)) * (1.0 - smoothstep(0.75, 1.25, absf(q.z)))
		w *= 1.0 - smoothstep(5.9, 6.25, q.y) * smoothstep(0.35, 0.75, q.x)
		p[i].z *= 1.0 + grow * w
		p[i].x = spine + (p[i].x - spine) * (1.0 + 0.7 * grow * w)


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
	var values := PackedFloat32Array([float(m.socket_span) * 0.5, v.chest, v.waist, v.hips,
		v.arm, v.thigh, v.calf, float(v.neck) * NECK, float(v.arm) * fore])
	HumanShape.Build.targets(r, values)
	_real(r, values)
	# A cintura é uma elipse: três quartos da largura de perfil em quem é seco, quase redonda com barriga.
	var fat := clampf(float(f.get("body_fat", 0.16)), 0.04, 0.5)
	values.append(values[2] * lerpf(0.71 if not r.fem else 0.73, 0.90, smoothstep(0.14, 0.42, fat)))
	return values


## Medidas do adulto da pesquisa antropométrica ANSUR II pela altura e pelo peso: largura de ombro a
## ombro e circunferências, em centímetros. [média, por cm de altura, por quilo]; o ponto de partida é
## a altura e o peso médios de cada sexo. Regressão feita nos dados públicos da pesquisa (4.082 homens e
## 1.986 mulheres): com o mesmo peso, quem é mais alto tem braço, coxa e ombro mais finos, não mais largos.
const ADULT := {
	"m": {"cm": 175.6, "kg": 85.5, "shoulder": [51.0, -0.061, 0.215], "arm": [35.8, -0.122, 0.225], "forearm": [31.0, -0.032, 0.132], "thigh": [62.5, -0.184, 0.413], "calf": [39.2, -0.068, 0.189]},
	"f": {"cm": 162.8, "kg": 67.8, "shoulder": [45.0, -0.063, 0.244], "arm": [30.6, -0.140, 0.283], "forearm": [26.4, -0.032, 0.148], "thigh": [61.6, -0.194, 0.514], "calf": [37.3, -0.051, 0.223]},
}
## Quanto um atleta pode fugir do adulto do mesmo porte, para menos e para mais. Dentro da faixa a foto, a
## ficha e o editor mandam; fora dela o excesso some aos poucos.
const SPARE := {"waist": Vector2(0.95, 1.06), "hips": Vector2(0.95, 1.04), "shoulder": Vector2(0.96, 1.03), "arm": Vector2(0.95, 1.10), "forearm": Vector2(0.98, 1.09), "thigh": Vector2(0.92, 1.05), "calf": Vector2(0.92, 1.05)}
## Da circunferência ao raio médio da faixa medida na malha.
const ROUND := {"arm": 1.086, "forearm": 1.02, "thigh": 1.08, "calf": 1.12}


static func adult(fem: bool, key: String, cm: float, kg: float) -> float:
	var t: Dictionary = ADULT["f" if fem else "m"]
	var c: Array = t[key]
	return float(c[0]) + float(c[1]) * (cm - float(t.cm)) + float(c[2]) * (kg - float(t.kg))


## A ficha, a foto e o porte da categoria podiam somar no mesmo sentido: braço, coxa e panturrilha de um
## homem 40 quilos mais pesado. Aqui cada medida volta para o que existe em gente daquele tamanho.
static func _real(r: Rig2D, values: PackedFloat32Array) -> void:
	if r.outfit not in ["", "walk"]:
		return
	var f := r.face
	var cm := clampf(float(f.get("stature_cm", 178.0)), 140.0, 225.0)
	var kg := clampf(float(f.get("weight_kg", 77.0)), 40.0, 150.0)
	var unit := cm / AthleteAnatomy.REFERENCE_HEADS
	for row: Array in [[4, "arm", "upper"], [5, "thigh", "lower"], [6, "calf", "calves"], [8, "forearm", "forearms"]]:
		var ref: float = adult(r.fem, row[1], cm, kg) / (TAU * unit * float(ROUND[row[1]]))
		values[row[0]] = _within(values[row[0]], ref, SPARE[row[1]], r.body_edits.has(row[2]))
	# Bacia e cintura do adulto do mesmo porte, em centímetros de frente. A cintura ainda perde ou ganha com
	# a gordura da ficha: com o mesmo peso, quem é seco tem o tronco mais estreito embaixo.
	var fat := clampf(float(f.get("body_fat", 0.16)), 0.04, 0.5)
	var pelvis := (34.6 + 0.20 * (kg - 67.8) - 0.03 * (cm - 162.8)) if r.fem else (34.2 + 0.15 * (kg - 85.5) + 0.02 * (cm - 175.6))
	var middle := (28.6 + 0.24 * (kg - 67.8) + 24.0 * (fat - 0.24)) if r.fem else (32.0 + 0.21 * (kg - 85.5) - 0.05 * (cm - 175.6) + 22.0 * (fat - 0.20))
	values[2] = _within(values[2], middle * 0.5 / unit, SPARE.waist, r.body_edits.has("waist"))
	values[3] = _within(values[3], pelvis * 0.5 / unit, SPARE.hips, r.body_edits.has("hips"))
	# De ombro a ombro entra o deltoide: a junta fica meio braço para dentro.
	var cap := values[4] * 1.30
	var broad: float = adult(r.fem, "shoulder", cm, kg) / unit * 0.5 * 0.955
	values[0] = _within(values[0] + cap, broad, SPARE.shoulder, r.body_edits.has("shoulders")) - cap


## Traz `v` para a faixa em volta de `ref`, deixando passar um quinto do que sobra. O que o jogador
## mexeu no editor passa pela metade.
static func _within(v: float, ref: float, spare: Vector2, edited: bool) -> float:
	var k := v / maxf(0.01, ref)
	var kept := clampf(k, spare.x, spare.y)
	return ref * (kept + (k - kept) * (0.5 if edited else 0.2))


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
