class_name HumanShape
extends RefCounted
## Traduz a ficha visual do atleta (Rig2D e `r.face`) em pesos das formas da malha humana.
## `r.face["m3d"] = {"nome-da-forma": -1..1}` soma um ajuste por atleta por cima do resultado; os
## nomes estão em `HumanData.info.morphs` (lista em docs/LUTA_3D.md).

## Peso de cada forma somada aos vértices: macros com prefixo "m:", o resto com sinal.
static func macros(r: Rig2D) -> Dictionary:
	var face := r.face
	var sx := "female" if r.fem else "male"
	var muscle := clampf(float(face.get("muscle", 0.55)), 0.0, 1.0)
	var fat := clampf(float(face.get("body_fat", 0.16)), 0.04, 0.7)
	var kg := float(face.get("weight_kg", 60.0 if r.fem else 77.0))
	var cm := float(face.get("stature_cm", 178.0))
	var bmi := kg / pow(maxf(1.4, cm * 0.01), 2.0)
	var mid := 22.3 if r.fem else 25.0
	var m := clampf((0.44 if r.fem else 0.66) + 0.45 * muscle + (bmi - mid) * 0.02 - maxf(0.0, fat - 0.2) * 1.1, 0.12, 1.0)
	var w := clampf(0.38 + (fat - (0.17 if r.fem else 0.12)) * 2.4 + (bmi - mid) * 0.035, 0.06, 1.0)
	if not (r.outfit in ["", "walk"]):
		m = 0.35
		w = clampf(0.5 + 0.35 * r.belly, 0.0, 1.0)
	var out := {}
	for a: Array in [["average", 1.0 - m], ["max", m]]:
		var lo := maxf(0.0, 1.0 - w * 2.0)
		var hi := maxf(0.0, w * 2.0 - 1.0)
		for b: Array in [["min", lo], ["average", 1.0 - lo - hi], ["max", hi]]:
			out["m:%s-%s-%s" % [sx, a[0], b[0]]] = float(a[1]) * float(b[1])
	var mix := ancestry(face)
	for k: String in mix:
		out["m:%s-%s" % [sx, k]] = mix[k]
	out["m:%s-old" % sx] = 0.6 * smoothstep(30.0, 62.0, float(face.get("age", 28)))
	return out


## Mistura das três faces de base. A ficha dá os traços e a pele, não uma etnia fechada.
static func ancestry(face: Dictionary) -> Dictionary:
	var c: Color = face.get("skin", Color("#C99E7C"))
	var dark := smoothstep(0.62, 0.30, c.get_luminance())
	var wide := smoothstep(0.19, 0.27, float(face.get("nose_w", 0.194)))
	var lips := smoothstep(0.9, 1.35, float(face.get("lip_l", 1.0)))
	var fold := clampf(float(face.get("epicanthic", 0.0)), 0.0, 1.0)
	var african := clampf(dark * (0.45 + 0.35 * wide + 0.3 * lips), 0.0, 1.0) * (1.0 - fold)
	var asian := fold * 0.9
	return {"african": african, "asian": asian, "caucasian": maxf(0.0, 1.0 - african - asian)}


static func morphs(r: Rig2D) -> Dictionary:
	var f := r.face
	var a: Dictionary = f.get("anatomy", {})
	var g := func(key: String, base: float, k: float, lim := 1.0) -> float:
		return clampf((float(f.get(key, base)) - base) * k, -lim, lim)
	var h := func(key: String, k: float, lim := 0.9) -> float:
		return clampf((float(a.get(key, 1.0)) - 1.0) * k, -lim, lim)
	var o := {
		"torso-muscle-pectoral": h.call("pecs", 3.5), "torso-muscle-dorsi": h.call("lats", 3.5),
		"torso-vshape": h.call("shoulders", 3.0) - h.call("waist", 3.0), "shoulder-dist": h.call("shoulders", 3.0),
		"upperarm-shoulder-muscle": h.call("delts", 3.5), "upperarm-muscle": h.call("biceps", 2.2) + h.call("triceps", 2.2) + h.call("upper", 1.6),
		"lowerarm-muscle": h.call("forearms", 3.5), "wrist-circ": h.call("wrists", 3.0),
		"upperleg-muscle": h.call("quads", 3.0) + h.call("lower", 1.6), "lowerleg-muscle": h.call("calves", 3.5),
		"ankle-circ": h.call("ankles", 3.0), "buttocks-volume": h.call("hamstrings", 2.4),
		"hip-scale-horiz": h.call("hips", 3.0), "stomach-tone": clampf(AthleteAnatomy.definition(f) * 1.3 - 0.4, -0.5, 0.9),
		"neck-circ": h.call("neck_width", 3.0) + 0.3 * clampf(float(f.get("trap", 0.3)), 0.0, 1.0),
		"hand-scale": h.call("hands", 3.0), "foot-scale": h.call("feet", 3.0),
	}
	# Gordura alta vira barriga, cintura cheia e pescoço grosso, e não só um corpo maior.
	var soft := smoothstep(0.24, 0.62, float(f.get("body_fat", 0.16)))
	if soft > 0.0:
		o["stomach-pregnant"] = 0.95 * soft
		o["torso-scale-horiz"] = 0.4 * soft
		o["hip-waist"] = 0.5 * soft
		o["stomach-tone"] = lerpf(float(o["stomach-tone"]), -0.8, soft)
		o["torso-scale-depth"] = 0.35 * soft
		o["torso-vshape"] = float(o["torso-vshape"]) - 0.5 * soft
		o["upperarm-fat"] = 0.5 * soft
		o["upperleg-fat"] = 0.35 * soft
		o["neck-double"] = 0.55 * soft
	if not (r.outfit in ["", "walk"]):
		for k: String in o:
			o[k] = clampf(float(o[k]) * 0.4, -0.4, 0.4)
	# Rosto: as medidas do FaceGen são frações da largura e da altura da face.
	var ratio := float(f.get("fw", 0.22)) / maxf(0.1, float(f.get("fh", 0.29)))
	o["head-scale-horiz"] = clampf((ratio / 0.77 - 1.0) * 2.4, -0.7, 0.7)
	o["head-fat"] = clampf((float(f.get("fat", 0.2)) - 0.22) * 1.5, -0.5, 1.0)
	o["chin-height"] = g.call("chin_len", 0.0, 6.0, 0.8)
	o["chin-width"] = g.call("chin_width", 1.0, 2.6, 0.9)
	o["chin-prominent"] = clampf(float(f.get("chin_len", 0.0)) * 3.0, -0.5, 0.5)
	o["chin-bones"] = g.call("jaw", 0.79, 2.4, 0.9) + (0.0 if r.fem else 0.12)
	o["chin-cleft"] = clampf(float(f.get("cleft", 0.0)), 0.0, 1.0) * 0.7
	o["head-square"] = maxf(0.0, g.call("chin_sq", 1.7, 0.35, 0.5))
	o["cheek-bones"] = g.call("cheekbone", 0.72, 1.4, 0.8)
	o["cheek-volume"] = g.call("cheek_w", 1.0, 2.0, 0.7)
	o["cheek-inner"] = clampf((float(f.get("fat", 0.2)) - 0.25) * 1.6, -0.6, 0.6)
	o["nose-width2"] = g.call("nose_w", 0.194, 9.0, 0.9)
	o["nose-width3"] = g.call("nose_w", 0.194, 9.0, 0.9)
	o["nose-width1"] = g.call("bridge_w", 0.072, 14.0, 0.8)
	o["nose-flaring"] = g.call("nose_flare", 0.0, 1.0, 0.7)
	o["nose-hump"] = clampf(float(f.get("nose_bump", 0.0)) + (0.45 if f.get("aquiline", false) else 0.0), -0.5, 1.0)
	o["nose-scale-vert"] = g.call("nose_len", 0.305, 7.0, 0.8)
	o["nose-scale-depth"] = g.call("nose_tip_projection", 1.0, 2.0, 0.8) + g.call("bridge", 1.0, 0.7, 0.4)
	o["nose-point"] = clampf(float(f.get("nose_up", 0.0)) - float(f.get("nose_hook", 0.0)), -0.8, 0.8)
	o["nose-point-width"] = g.call("nose_tip_width", 1.0, 1.6, 0.8)
	o["mouth-scale-horiz"] = g.call("mouth_w", 0.36, 4.0, 0.8)
	o["mouth-upperlip-volume"] = g.call("lip_u", 1.0, 1.3, 0.9)
	o["mouth-lowerlip-volume"] = g.call("lip_l", 1.0, 1.3, 0.9)
	o["mouth-trans"] = clampf(-(float(f.get("mouth_y", 0.575)) - 0.585) * 7.0, -0.5, 0.5)
	o["eye-trans"] = 0.0
	o["eye-scale"] = g.call("eye_w", 1.0, 1.0, 0.5)
	o["eye-height2"] = g.call("eye_h", 1.0, 1.0, 0.6)
	o["eye-corner2"] = clampf(float(f.get("eye_tilt", 0.0)) * 5.0, -0.8, 0.8)
	o["eye-epicanthus"] = -clampf(float(f.get("epicanthic", 0.0)), 0.0, 1.0) * 0.8
	o["eye-eyefold"] = -clampf(float(f.get("hooded", 0.0)), 0.0, 1.0) * 0.7
	o["eye-bag"] = clampf(0.2 * float(f.get("deep", 0.7)) + 0.5 * float(f.get("wrinkles", 0.0)), 0.0, 0.7)
	o["eyebrows-trans"] = 0.0 if r.fem else -0.25
	o["forehead-nubian"] = 0.0
	o["forehead-temple"] = g.call("temple_width", 1.0, 2.2, 0.7)
	o["forehead-trans"] = g.call("forehead", 0.94, 1.2, 0.5)
	o["ear-scale"] = g.call("ear", 1.0, 1.6, 0.8)
	o["ear-wing"] = clampf((float(f.get("ear_out", 0.22)) - 0.22) * 1.3, -0.4, 0.9)
	if r.fem:
		# A malha feminina de base ainda puxa para o queixo largo e o pescoço grosso do molde neutro.
		for bias: Array in [["chin-bones", -0.30], ["chin-width", -0.28], ["head-square", -0.15], ["neck-circ", -0.30], ["eye-scale", 0.28],
				["eye-height2", 0.18], ["nose-width2", -0.18], ["nose-width3", -0.18], ["nose-scale-depth", -0.12], ["mouth-upperlip-volume", 0.28],
				["mouth-lowerlip-volume", 0.25], ["cheek-bones", 0.15], ["forehead-trans", -0.1]]:
			o[bias[0]] = float(o.get(bias[0], 0.0)) + float(bias[1])
	var extra: Dictionary = f.get("m3d", {})
	for k: String in extra:
		o[k] = clampf(float(o.get(k, 0.0)) + float(extra[k]), -1.5, 1.5)
	return o


# A malha está em decímetros. As inserções dos músculos ficam ancoradas no molde
# (e não nas coordenadas já alargadas pelo peso). A camada do tecido segue o mesmo
# campo que a pele. Só calculamos as curvas uma vez para todas as montagens.
static var _fields := {}
static var _shape_mutex := Mutex.new()


static func sculpt(r: Rig2D, d: HumanData, p: PackedVector3Array) -> void:
	_shape_mutex.lock()
	if _fields.is_empty():
		_fields = _build_fields(d)
	_shape_mutex.unlock()
	var f := r.face
	var a: Dictionary = f.get("anatomy", {})
	var tone := AthleteAnatomy.definition(f)
	var mus := clampf(float(f.get("muscle", 0.5)), 0.0, 1.0)
	var lean := 1.0 - smoothstep(0.15, 0.44, float(f.get("body_fat", 0.16)))
	var strength := (0.23 + 0.35 * mus + 0.52 * tone) * lean
	var effect := {
		"pecs": 0.0 if r.fem else strength,
		"back": strength,
		"neck": strength * (0.55 + float(f.get("trap", 0.3))),
		"shoulder": (0.32 + strength * 0.81) * float(a.get("delts", 1.0)),
		"arm": 0.32 + strength,
		"thigh": 0.30 + strength * float(a.get("quads", 1.0)),
		"calf": 0.18 + strength * float(a.get("calves", 1.0)),
	}
	for field: String in _fields:
		var k := clampf(float(effect[field]), 0.0, 1.45)
		var ids: PackedInt32Array = _fields[field][0]
		var delta: PackedVector3Array = _fields[field][1]
		for i in ids.size():
			p[ids[i]] += delta[i] * k


static func _bell(x: float, width: float) -> float:
	var t := x / width
	return exp(-t * t)


static func _add(g: Dictionary, name: String, i: int, offset: Vector3) -> void:
	if offset.length_squared() > 0.000001:
		g[name][0].append(i)
		g[name][1].append(offset)


static func _build_fields(d: HumanData) -> Dictionary:
	var fields := {}
	for name: String in ["pecs", "back", "neck", "shoulder", "arm", "thigh", "calf"]:
		fields[name] = [PackedInt32Array(), PackedVector3Array()]
	var sh := d.joints[d.joint_id["l-shoulder"]]
	var el := d.joints[d.joint_id["l-elbow"]]
	var wr := d.joints[d.joint_id["l-hand"]]
	var upper := el - sh
	var fore := wr - el
	var hip := d.joints[d.joint_id["l-upper-leg"]]
	var knee := d.joints[d.joint_id["l-knee"]]
	var ankle := d.joints[d.joint_id["l-ankle"]]
	for i in d.pos.size():
		var q := d.pos[i]
		var side := signf(q.z)
		q.z = absf(q.z)
		if q.y > 6.40 or q.y < -7.10:
			continue
		var x := q.x
		var y := q.y
		var z := q.z
		if y > 1.4 and z < 2.1:
			# Pectoral até a inserção no úmero, clavícula e faixa oblíqua das costas.
			var front := smoothstep(0.48, 0.96, x)
			var chest := _bell(z - 0.78, 0.69) * (1.0 - _bell(z, 0.16))
			var sternum := 4.49 + 0.19 * z
			var pec := 0.11 * _bell(y - sternum, 0.49) - 0.034 * _bell(y - sternum + 0.60, 0.16)
			_add(fields, "pecs", i, Vector3(front * chest * pec, 0, 0))
			var ridge := 0.054 * _bell(y - 5.28 - z * 0.16, 0.16) * _bell(z - 0.85, 0.61)
			var trap := _bell(z - 0.83, 0.73) * _bell(y - 5.77 + 0.26 * z, 0.35) * smoothstep(0.58, -0.22, x)
			var tendon := _bell(z - 0.28 - 0.29 * (y - 5.62), 0.14) * _bell(y - 5.80, 0.37)
			var nape := _bell(y - 5.85, 0.37) * _bell(z - 0.47, 0.26) * _bell(x, 0.55)
			_add(fields, "neck", i, Vector3(front * (ridge + 0.049 * tendon) - 0.04 * trap, 0.12 * trap, 0.066 * side * nape))
			var scap := _bell(z - 0.9, 0.49) * _bell(y - 4.35 - 0.37 * z, 0.62)
			var lat := _bell(z - 1.24, 0.56) * _bell(y - 2.34 - 1.04 * z, 0.84)
			_add(fields, "back", i, Vector3(-0.081 * scap - 0.067 * lat, 0, 0.081 * lat * side) * smoothstep(0.20, -0.45, x))
		if y > 2.0 and z > 1.25:
			var t := (q - sh).dot(upper) / upper.length_squared()
			var v := q - sh - upper * t
			# Três porções do deltoide convergem no terço lateral do úmero.
			var lateral := v.y * 0.64 + v.z * 0.77
			var cap := (0.105 * _bell(t - 0.09, 0.25) - 0.013 * _bell(t - 0.39, 0.12))
			cap *= smoothstep(-0.29, 0.15, lateral) * smoothstep(1.26, 1.83, z)
			var outward := Vector3(v.x, v.y, side * v.z).normalized()
			_add(fields, "shoulder", i, outward * cap)
			# A curva do bíceps termina antes da dobra, com o tríceps mais alto atrás.
			var arm := (0.083 * _bell(t - 0.55, 0.23) * smoothstep(-0.02, 0.32, v.x)
				+ 0.062 * _bell(t - 0.48, 0.29) * smoothstep(0.02, -0.3, v.x)
				+ 0.062 * _bell(t - 0.52, 0.29) * _bell(v.x, 0.29))
			var u := (q - el).dot(fore) / fore.length_squared()
			var w := q - el - fore * u
			var flexor := Vector3(w.x, w.y, w.z * side).normalized() * 0.024 * _bell(u - 0.31, 0.28)
			_add(fields, "arm", i, outward * arm * smoothstep(0.78, 0.55, v.length()) + flexor * smoothstep(0.66, 0.41, w.length()))
		elif y < 0.10:
			var t := (hip.y - y) / (hip.y - knee.y)
			var off := q - hip.lerp(knee, t)
			var face := smoothstep(-0.07, 0.54, off.x)
			# Vasto medial mais baixo que o lateral, com o tendão convergindo na patela.
			var med := _bell(t - 0.793, 0.119) * smoothstep(0.16, -0.36, off.z)
			var lat := _bell(t - 0.585, 0.238) * smoothstep(-0.2, 0.49, off.z)
			var rect := _bell(t - 0.58, 0.207) * _bell(off.z + 0.035, 0.24)
			var quad := face * (0.09 * med + 0.061 * lat + 0.074 * rect)
			var patella := face * _bell(t - 0.98, 0.066) * _bell(off.z + 0.06, 0.24)
			var ham := smoothstep(-0.15, -0.54, off.x) * _bell(t - 0.59, 0.222)
			_add(fields, "thigh", i, Vector3(quad + 0.067 * patella - 0.061 * ham, 0, side * (0.063 * lat - 0.047 * med)))
			var u := (knee.y - y) / (knee.y - ankle.y)
			var v := q - knee.lerp(ankle, u)
			var inner := _bell(u - 0.37, 0.206) * _bell(v.z + 0.18, 0.26)
			var outer := _bell(u - 0.285, 0.18) * _bell(v.z - 0.34, 0.26)
			var shin := _bell(u - 0.45, 0.27) * _bell(v.z - 0.20, 0.21) * smoothstep(0.0, 0.24, v.x)
			var calf := (0.089 * inner + 0.063 * outer) * smoothstep(0.02, -0.57, v.x)
			_add(fields, "calf", i, Vector3(0.034 * shin - calf, 0, side * (outer - inner) * 0.069))
	return fields
