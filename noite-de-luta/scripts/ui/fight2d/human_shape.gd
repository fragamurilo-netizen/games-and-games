class_name HumanShape
extends RefCounted
const Build := preload("res://scripts/ui/fight2d/athlete_build.gd")
## Traduz a ficha visual do atleta (Rig2D e `r.face`) em pesos das formas da malha humana.
## `r.face["m3d"] = {"nome-da-forma": -1..1}` soma um ajuste por atleta por cima do resultado; os
## nomes estão em `HumanData.info.morphs` (lista em docs/LUTA_3D.md).

## Peso de cada forma somada aos vértices: macros com prefixo "m:", o resto com sinal.
static func macros(r: Rig2D) -> Dictionary:
	var face := r.face
	var sx := "female" if r.fem else "male"
	var muscle := clampf(float(face.get("muscle", 0.55)), 0.0, 1.0)
	var fat := AthleteAnatomy.fight_fat(face)
	var kg := float(face.get("weight_kg", 60.0 if r.fem else 77.0))
	var cm := float(face.get("stature_cm", 178.0))
	var bmi := kg / pow(maxf(1.4, cm * 0.01), 2.0)
	var mid := 22.3 if r.fem else 25.0
	# A escultura é de um atleta seco no meio da régua: quem é assim fica nela, e daí para cima entra gordura.
	var w := clampf((0.45 if r.fem else 0.46) + (fat - (0.18 if r.fem else 0.12)) * 2.2 + (bmi - mid) * 0.02, 0.30, 1.0)
	var lean_bmi := bmi * (1.0 - fat)
	var muscular := smoothstep(16.0 if r.fem else 18.0, 23.0 if r.fem else 26.0, lean_bmi)
	var m := (0.19 if r.fem else 0.285) + 0.34 * muscle + 0.195 * muscular
	m *= 1.0 - 0.44 * smoothstep(0.14, 0.35, fat)
	if not (r.outfit in ["", "walk", "ring"]):
		# Gente de roupa: o porte vem do peso para a altura, com a barriga da função por cima.
		var stout := bmi - (22.0 if r.fem else 24.0)
		m = clampf(0.33 + 0.030 * stout, 0.20, 0.62)
		w = clampf(0.5 + 0.30 * r.belly + 0.042 * stout, 0.0, 1.0)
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
	if r.outfit in ["", "walk", "ring"]:
		# A anatomia vem de uma escultura (docs/CORPO_ESTUDIO.md) e soma ao porte da ficha: `studio` é a
		# forma do atleta em repouso e `cut` separa ou funde os músculos conforme a definição e a gordura.
		var build := Build.profile(r)
		out["m:%s-studio" % sx] = 1.0 - 0.30 * float(build.pad)
		out["m:%s-cut" % sx] = clampf(1.25 * float(build.cut) - 0.22 - 0.75 * float(build.pad), -0.7, 0.95)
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
	var fighter := r.outfit in ["", "walk", "ring"]
	var o := {
		"torso-muscle-pectoral": h.call("pecs", 3.5), "torso-muscle-dorsi": h.call("lats", 3.5),
		"upperarm-shoulder-muscle": h.call("delts", 3.5), "upperarm-muscle": h.call("biceps", 2.2) + h.call("triceps", 2.2) + h.call("upper", 1.6),
		"lowerarm-muscle": h.call("forearms", 3.5), "upperleg-muscle": h.call("quads", 3.0) + h.call("lower", 1.6),
		"lowerleg-muscle": h.call("calves", 3.5), "buttocks-volume": h.call("hamstrings", 2.4),
		"stomach-tone": clampf(AthleteAnatomy.definition(f) * 1.3 - 0.4, -0.5, 0.9),
		"hand-scale": h.call("hands", 3.0), "foot-scale": h.call("feet", 3.0),
	}
	# Gordura alta vira barriga e papada, e não só um corpo maior.
	var fat := AthleteAnatomy.fight_fat(f) if fighter else float(f.get("body_fat", 0.16))
	var soft := padding(r) if fighter else smoothstep(0.24, 0.62, fat)
	if soft > 0.0:
		o["stomach-pregnant"] = 0.044 * soft
		o["stomach-tone"] = lerpf(float(o["stomach-tone"]), -0.8, soft)
		o["neck-double"] = 0.55 * smoothstep(0.24, 0.62, fat)
	# Largura, comprimento e grossura do atleta vêm do `HumanFrame`. Quem está de roupa usa as formas prontas.
	if not fighter:
		o["torso-vshape"] = h.call("shoulders", 3.0) - h.call("waist", 3.0) - 0.5 * soft
		o["shoulder-dist"] = h.call("shoulders", 3.0)
		o["hip-scale-horiz"] = h.call("hips", 3.0)
		o["wrist-circ"] = h.call("wrists", 3.0)
		o["ankle-circ"] = h.call("ankles", 3.0)
		o["neck-circ"] = h.call("neck_width", 3.0) + 0.3 * clampf(float(f.get("trap", 0.3)), 0.0, 1.0)
		o["torso-scale-horiz"] = 0.4 * soft
		o["torso-scale-depth"] = 0.35 * soft
		o["hip-waist"] = 0.5 * soft
		o["upperarm-fat"] = 0.30 * soft
		o["upperleg-fat"] = 0.22 * soft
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
	var own := Sculpt.shapes(f)
	for k: String in own:
		o[k] = clampf(float(o.get(k, 0.0)) + float(own[k]), -2.0, 2.0)
	return o


# A malha está em decímetros. As inserções dos músculos ficam ancoradas no molde
# (e não nas coordenadas já alargadas pelo peso). A camada do tecido segue o mesmo
# campo que a pele. Só calculamos as curvas uma vez para todas as montagens.
static var _fields := {}
static var _shape_mutex := Mutex.new()
static var _smooth_ids := PackedInt32Array()
static var _adjacent := PackedInt32Array()
static var _factors := PackedFloat32Array()
static var _padding := PackedFloat32Array()
static var _blade := PackedFloat32Array()
static var _rib := PackedFloat32Array()
# Deslocamento assinado (dm) ao contrair. Usa o índice físico do molde,
# inclusive para vértices que aparecem duas vezes nas costuras da textura.
static var _flexion := PackedFloat32Array()


static func flexion() -> PackedFloat32Array:
	return _flexion


## Mesmo amortecimento para os volumes da malha e o relevo da pele.
static func padding(r: Rig2D) -> float:
	return Build.profile(r).pad


static func _ready_fields(d: HumanData) -> void:
	_shape_mutex.lock()
	if _fields.is_empty():
		_fields = _build_fields(d)
		_build_rings(d)
	_shape_mutex.unlock()


## O que a ficha muda no lugar de cada volume, por cima da anatomia esculpida: altura do bíceps, da
## panturrilha e da cintura, queda do ombro, peitoral mole de quem tem gordura e o relevo de mãos e pés,
## que a escultura não cobre. Largura, comprimento e grossura ficam com o `HumanFrame`.
static func sculpt(r: Rig2D, d: HumanData, p: PackedVector3Array) -> void:
	_ready_fields(d)
	var a: Dictionary = r.face.get("anatomy", {})
	var porte := Build.profile(r)
	var pad := float(porte.pad)
	# A régua de HumanFrame acerta as medidas depois da escultura. Aqui
	# distribuímos o volume em volta do osso, sem mover as articulações.
	var bulk := float(porte.compacto) - float(porte.longilineo)
	var back := clampf(2.4 * (float(porte.back) - .94) + .63 * bulk + .32 * float(porte.forte), -.8, 1.)
	var legs := clampf(2.8 * (float(porte.legs) - .91) + .63 * bulk + .32 * float(porte.lean_mass), -.8, 1.)
	# A separação dos planos acompanha a cobertura da pele. Massa e
	# definição são distintas, inclusive em quem tem os braços pesados.
	var tone := (0.34 + 0.74 * float(porte.cut)) * (1.0 - 0.60 * pad)
	var trap := clampf(float(r.face.get("trap", 0.35)), 0.0, 1.0)
	var natural := a.has("form")
	var definition := float(porte.core) * (1. - pad)
	var effect := {
		"pelvis": 1.0 if r.fem else 0.0,
		"oblique": definition * clampf(.84 + 1.6*(float(a.get("waist",1.))-1.),.55,1.) if natural else .0,
		"posterior": tone * clampf(.48 + 2.9*(float(a.get("hamstrings",1.))-1.),.0,1.) if natural else .0,
		"dorsal": back * (1.0 - .45 * pad),
		"quadriceps": legs * (1.0 - .50 * pad),
		"tips": 0.72,
		"slope": clampf(float(a.get("slope", 0.0)) / 0.12, -1.0, 1.0),
		"waist": clampf(float(a.get("waist_height", 0.0)) / 0.12, -1.0, 1.0),
		"upper": clampf(float(a.get("bicep_peak", 0.0)) / 0.105, -1.0, 1.0),
		"lower": clampf(float(a.get("calf_height", 0.0)) / 0.09, -1.0, 1.0),
		"soft_chest": pad * (0.45 if r.fem else 0.9),
		# Peitoral de lutador é chapa, não bola: largo, baixo e de borda quase reta. A mistura de porte
		# arredondava o polo de baixo. Quem é gordo conserva o volume.
		"plate": 0.0 if r.fem else 1.0 - 0.75 * pad,
		"girdle": tone * (0.66 + 0.53 * trap + 0.19 * float(porte.lean_mass)),
		"spine": tone * float(porte.back),
		"arm": tone * float(porte.arms),
		# Nelas a panturrilha é mais baixa em relevo: com o desenho inteiro a barriga da perna abria para fora.
		"shin": tone * float(porte.legs) * (0.42 if r.fem else 1.0),
		"shank": 1.0 if r.fem else 0.68,
	}
	for field: String in _fields:
		var k := float(effect[field]) + Sculpt.relief(r.face, field)
		if is_zero_approx(k):
			continue
		var ids: PackedInt32Array = _fields[field][0]
		var delta: PackedVector3Array = _fields[field][1]
		for i in ids.size():
			p[ids[i]] += delta[i] * k
	_ease_ribs(p, effect.plate)


## No dorso a escápula desliza sob a pele ao levantar o braço. Na frente,
## a base do peitoral masculino deixa uma quina em V no encontro com as
## costelas. Ali a passagem é mais leve para conservar a inserção.
static func _ease_ribs(p: PackedVector3Array, plate: float) -> void:
	for lap in 6:
		var before := p.duplicate()
		var start := 0
		for i in _smooth_ids.size():
			var n := _adjacent[start]
			var back := _blade[i]
			var front := _rib[i] * plate
			if maxf(front, back) > 0.03:
				var mean := Vector3.ZERO
				for j in n:
					mean += before[_adjacent[start + 1 + j]]
				var id := _smooth_ids[i]
				var shift := mean / n - before[id]
				p[id] += shift * (0.8 * back + 0.33 * front)
			start += n + 1


## A soma de formas extremas pode criar uma quina na inserção do músculo.
## Reunir os vizinhos físicos uma vez, unindo também as costuras do UV.
## Cada vértice só acompanha a própria superfície (pele ou tecido).
static func _build_rings(d: HumanData) -> void:
	var rings := {}
	for name: String in ["body", "cloth"]:
		var faces: PackedInt32Array = d.tris[name]
		for i in range(0, faces.size(), 3):
			for k in 3:
				var id := d.rpos[faces[i + k]]
				var q := d.pos[id]
				if q.y <= -6.84 or q.y >= 6.31 or absf(q.z) > 3.86:
					continue
				if not rings.has(id):
					rings[id] = {}
				rings[id][d.rpos[faces[i + (k + 1) % 3]]] = true
				rings[id][d.rpos[faces[i + (k + 2) % 3]]] = true
	for id: int in rings:
		var q := d.pos[id]
		var z := absf(q.z)
		var front := smoothstep(0.57, 1.10, q.x)
		var chest := _bell(z - 0.867, 0.729) * _bell(q.y - 3.85, 0.604) * front
		var upper := _bell(z - 1.941, 1.04) * _bell(q.y - 4.77, 1.02)
		var neck := _bell(z - 0.531, 0.38) * _bell(q.y - 5.92, 0.30)
		var knee := _bell(z - 1.68, 0.85) * _bell(q.y + 3.69, 1.04)
		# A patela é osso sob a pele: alisar a frente do joelho apagava o relevo dela.
		knee *= 1.0 - 0.94 * _bell(z - 1.68, 0.42) * _bell(q.y + 3.69, 0.42) * smoothstep(0.05, 0.40, q.x)
		# Sob o peitoral, a passagem para as costelas é contínua. Evitar
		# a pequena depressão pontual na borda dos dois feixes inferiores.
		var pectoral := _bell(z - 0.82, 0.86) * _bell(q.y - 3.58, 0.59) * front
		var stomach := _bell(z, 1.20) * _bell(q.y - 2.68, 1.16) * front
		var armpit := _bell(z - 1.54, 0.39) * _bell(q.y - 4.56, 0.68)
		var elbow := _bell(z - 3.09, 0.69) * _bell(q.y - 3.51, 0.59)
		var shank := _bell(z - 1.689, 0.911) * _bell(q.y + 5.027, 1.11)
		# A escápula e as costelas deslizam sob o grande dorsal.
		# A suavização acompanha a lâmina e não invade o canal da coluna.
		var blade := _bell(z - .99, .76) * _bell(q.y - 4.46, 1.12) * smoothstep(.1,-.63,q.x)
		var side := _bell(z - 1.34, .54) * _bell(q.y - 3.25, 1.08)
		var k := minf(0.76, 0.60 * chest + 0.58 * pectoral + 0.39 * upper + 0.28 * neck
			+ 0.38 * knee + 0.39 * armpit + 0.47 * elbow + 0.211 * shank + .68*blade + .57*side)
		if maxf(k, stomach) < 0.065 or rings[id].size() < 4:
			continue
		_smooth_ids.append(id)
		_factors.append(k)
		_padding.append(stomach)
		_blade.append(blade + 0.32 * armpit)
		_rib.append(pectoral)
		_adjacent.append(rings[id].size())
		for near: int in rings[id]:
			_adjacent.append(near)


static func _bell(x: float, width: float) -> float:
	var t := x / width
	return exp(-t * t)


## A solução de medidas pode marcar de novo uma fileira de triângulos
## no peitoral. Espalhar a normal pela pele vizinha depois do ajuste
## conserva a silhueta, a massa e a área de contato. A vizinhança não
## cruza o vão da axila, nem a costura de duas peças de roupa.
static func skin_normals(ns: PackedVector3Array, pad := 1.0) -> void:
	var gain := lerpf(0.10, 1.0, smoothstep(0.10, 0.75, pad))
	var before := ns.duplicate()
	var start := 0
	for i in _smooth_ids.size():
		var n := _adjacent[start]
		var id := _smooth_ids[i]
		var center := before[id]
		var mean := Vector3.ZERO
		start += 1
		for j in n:
			var adjacent := before[_adjacent[start + j]]
			# Proteger as dobras agudas da axila e da patela.
			mean += adjacent * smoothstep(.23,.74,center.dot(adjacent))
		start += n
		if mean.length_squared() > .01:
			var weight := minf(.81, _factors[i] + .39*_padding[i]) * gain
			ns[id] = center.lerp(mean.normalized(),weight).normalized()


static func _add(g: Dictionary, name: String, i: int, offset: Vector3) -> void:
	if offset.length_squared() > 0.000001:
		g[name][0].append(i)
		g[name][1].append(offset)


static func _build_fields(d: HumanData) -> Dictionary:
	var fields := {}
	_flexion.resize(d.pos.size())
	var skin := PackedByteArray()
	skin.resize(d.pos.size())
	for draw_id: int in d.tris.body:
		skin[d.rpos[draw_id]] = 1
	for name: String in ["tips", "slope", "waist", "upper", "lower", "soft_chest", "plate",
			"dorsal", "quadriceps", "girdle", "spine", "arm", "shin", "shank", "oblique", "posterior", "pelvis"]:
		fields[name] = [PackedInt32Array(), PackedVector3Array()]
	var sh := d.joints[d.joint_id["l-shoulder"]]
	var el := d.joints[d.joint_id["l-elbow"]]
	var wr := d.joints[d.joint_id["l-hand"]]
	var upper := el - sh
	var hip := d.joints[d.joint_id["l-upper-leg"]]
	var knee := d.joints[d.joint_id["l-knee"]]
	var ankle := d.joints[d.joint_id["l-ankle"]]
	# Base ortonormal da palma, comum às duas mãos espelhadas no molde.
	var hand_axis := wr.direction_to(d.joints[d.joint_id["l-finger-3-1"]])
	var span := d.joints[d.joint_id["l-finger-2-1"]] - d.joints[d.joint_id["l-finger-5-1"]]
	var dorsum := hand_axis.cross(span).normalized()
	var palm := Basis(hand_axis, dorsum.cross(hand_axis), dorsum)
	for i in d.pos.size():
		var q := d.pos[i]
		var side := signf(q.z)
		q.z = absf(q.z)
		if skin[i] == 1:
			if q.y < -6.80 and q.y > -8.04 and q.x < 1.53:
				_foot_relief(fields, i, q - ankle, side)
			elif q.z > 3.62 and q.x > 1.00 and q.x < 2.78:
				_hand_relief(fields, i, q - wr, side, palm)
		if q.y > 6.40 or q.y < -7.10:
			continue
		var x := q.x
		var y := q.y
		var z := q.z
		if y > 1.06 and y < 6.28 and z < 2.40:
			_torso_planes(fields, i, q, side)
		if y > -3.30 and y < 1.50 and z < 2.95:
			# Na mulher a virilha e a dobra do glúteo ficam uns 6 cm abaixo da junta do quadril (ANSUR II); no molde
			# eram 10, e a bacia comprida pesava o short. Sobe a bacia e estica a coxa até o joelho.
			var rise := 1.0 - smoothstep(-0.62, 1.50, y) if y > -0.62 else smoothstep(-3.30, -0.62, y)
			_add(fields, "pelvis", i, Vector3(0.0, 0.42 * rise, 0.0))
		# A asa do dorsal afina na cintura e se alarga na axila. Mais
		# volume junto à escápula num tronco compacto e menos na lombar.
		# O mesmo deslocamento vale para o tecido do top e da camiseta.
		if y > 1.2 and y < 6.3 and z < 2.42 and x < .67:
			var lat := _bell(z - 1.384 - .22 * (y - 3.8), .46) * _bell(y - 3.77, 1.02)
			var cap := _bell(z - 1.895, .31) * _bell(y - 5.11, .48)
			var trap := _bell(z - .92, .44) * _bell(y - 5.61 + .35 * (z - .92), .33)
			var lumbar := _bell(z - .64, .42) * _bell(y - 2.82, .82)
			var contour := Vector3(.038 * lumbar - .054 * lat - .046 * cap, .078 * trap + .048 * cap,
					side * (.092 * lat + .049 * cap + .026 * trap))
			_add(fields, "dorsal", i, contour * (1.0 - smoothstep(-.24, .58, x)))
		elif y < -.12 and y > -3.68:
			# Vasto lateral e gota interna acima da patela. A face posterior
			# cede uma parte do ganho. A malha do calção segue a da coxa.
			var off := q - hip.lerp(knee, clampf((hip.y - y) / (hip.y - knee.y), 0., 1.))
			var vastus := _bell(y + 1.93, .88) * _bell(off.z - .56, .36)
			var medialis := _bell(y + 2.96, .46) * _bell(off.z + .283, .28)
			var front := smoothstep(-.36, .34, off.x)
			var quad := Vector3((.056 * medialis + .031 * vastus) * front,
					0., side * (.083 * vastus - .049 * medialis * front))
			quad.x += .026 * (1.0 - front) * _bell(y + 1.74, .89)
			_add(fields, "quadriceps", i, quad)
			# Os dois ventres posteriores se separam em direção ao joelho.
			# O espaço central vira uma depressão rasa atrás da patela.
			var back := 1. - smoothstep(-.53,-.08,off.x)
			var width := .21 + .06 * (-y - 1.86)
			var pair := _bell(off.z-width,.245) + .81*_bell(off.z+width,.26)
			var valley := _bell(off.z,.184) * _bell(y+2.62,.73)
			var flexor := .062*pair*_bell(y+1.88,1.01) - .029*valley
			_add(fields,"posterior",i,Vector3(-flexor*back,0.,side*.028*off.z*pair*back*_bell(y+2.,.87)))
		if skin[i] == 1:
			if y > 2.0 and z > 1.25:
				_arm_flex(i, q, sh, upper, el, wr - el)
			if y < -0.06:
				_leg_flex(i, q, hip, knee, ankle)
			elif y > 2.25 and y < 5.65 and z < 1.74:
				_torso_flex(i, q)
		if y > 0.0 and y < 5.0 and z < 1.85:
			# O oblíquo externo desce da costela para dentro do quadril.
			# A crista encontra a bainha do reto sem vincar o umbigo.
			var ridge := z - .90 - .20*(y-1.9)
			var relief := _bell(y-2.04,1.) * (.071*_bell(ridge,.26) - .042*_bell(ridge+.32,.16))
			var flank := smoothstep(.22,.72,x)*smoothstep(.29,.59,z)
			_add(fields,"oblique",i,Vector3(.77,0.,side*.64)*relief*flank)
			# A prega da cintura pode subir ou descer sem trocar a altura do atleta.
			var center := _bell(y - 1.76, 0.512) - _bell(y - 2.76, 0.534)
			_add(fields, "waist", i, Vector3(0.046 * center * smoothstep(0.68, 1.22, x), 0.0, side * center * 0.107 * smoothstep(0.63, 1.19, z)))
		if y > 2.0 and z < 2.1:
			var soft := smoothstep(0.48, 0.98, x) * _bell(z - 0.66, 0.92) * _bell(y - 4.11, 0.87)
			_add(fields, "soft_chest", i, Vector3(0.081 * soft, -0.098 * soft, side * 0.044 * z * soft))
			_add(fields, "slope", i, Vector3(0, -0.134 * _bell(z - 1.44, 0.66) * _bell(y - 5.46, 0.58), 0))
		if y > 2.0 and z > 1.25:
			var t := (q - sh).dot(upper) / upper.length_squared()
			var v := q - sh - upper * t
			var outward := Vector3(v.x, v.y, side * v.z).normalized()
			var cuff := smoothstep(0.78, 0.55, v.length()) * smoothstep(1.7, 2.24, z)
			var biceps := _bell(t - 0.43, 0.19) - _bell(t - 0.707, 0.181)
			_add(fields, "upper", i, outward * biceps * 0.072 * cuff * smoothstep(-0.24, 0.27, v.x))
			_arm_planes(fields, i, t, v, outward, z)
		elif y < 0.10:
			var u := (knee.y - y) / (knee.y - ankle.y)
			var v := q - knee.lerp(ankle, u)
			var shift := _bell(u - 0.233, 0.206) - _bell(u - 0.537, 0.179)
			var axis := Vector3(v.x + 0.15, 0, side * (v.z - 0.09)).normalized()
			_add(fields, "lower", i, axis * 0.101 * shift * smoothstep(0.286, -0.144, v.x))
			if y < -2.36 and y > -6.91:
				_shin_planes(fields, i, u, v, side)
	return fields


## Os feixes convergem no úmero por baixo do deltoide. Redistribuir
## a borda do peitoral para a inserção e para o plano do esterno.
## No molde, X avança, Y sobe e Z é a distância ao centro em dm.
static func _torso_planes(fields: Dictionary, i: int, p: Vector3, side: float) -> void:
	var z := p.z
	var y := p.y
	var front := smoothstep(0.33, 0.89, p.x)
	if front > 0.0 and y > 2.6:
		var pole := _bell(z - 0.67, 0.62) * _bell(y - 3.97, 0.61)
		var tail := _bell(z - 1.22, 0.31) * _bell(y - 4.31, 0.42)
		var lower := _bell(z - 0.56, 0.60) * _bell(y - 3.78, 0.28)
		var sternum := _bell(z, 0.23) * _bell(y - 3.95, 0.73)
		var depth := 0.068 * tail + 0.042 * sternum - 0.127 * pole + 0.052 * lower
		_add(fields, "plate", i, Vector3(depth, 0.066 * lower, side * 0.024 * tail) * front)
	if y > 4.0:
		# A clavícula forma um S raso até o acrômio. O trapézio une a
		# nuca à sua extremidade, ligeiramente atrás do plano do peito.
		var line := y - 5.27 - 0.17 * z + 0.23 * maxf(0.0, z - 1.04)
		var clavicle := _bell(z - 1.03, 0.63) * (_bell(line, 0.13) - 0.61 * _bell(line + 0.23, 0.16))
		var groove := _bell(z - 1.30 + 0.39 * (y - 5.09), 0.16) * _bell(y - 5.04, 0.37)
		var trap := _bell(z - 0.85, 0.48) * _bell(y - 5.65 + 0.53 * (z - 0.87), 0.30)
		trap *= 1.0 - smoothstep(0.08, 0.61, p.x)
		var depth := 0.048 * clavicle - 0.053 * groove
		_add(fields, "girdle", i, Vector3(depth * front - 0.056 * trap, 0.095 * trap, side * 0.032 * trap))
	if p.x < 0.22:
		# As duas colunas lombares se abrem até a borda interna da
		# escápula. O dorsal se sobrepõe a elas e afina no flanco.
		var back := 1.0 - smoothstep(-0.25, 0.22, p.x)
		var column := _bell(z - 0.26 - 0.054 * (y - 2.40), 0.20) * _bell(y - 2.70, 1.15)
		var wing := _bell(z - 0.91 - 0.31 * (y - 3.80), 0.48) * _bell(y - 3.77, 0.86)
		var blade := _bell(z - 0.90 - 0.24 * (y - 4.63), 0.38) * _bell(y - 4.71, 0.44)
		var furrow := _bell(z - 0.50, 0.24) * _bell(y - 4.63, 0.71)
		var depth := 0.059 * column + 0.083 * wing + 0.072 * blade - 0.038 * furrow
		_add(fields, "spine", i, back * Vector3(-depth, 0.0, side * 0.029 * wing))


## O deltoide afina sobre a face lateral do úmero. Atrás, a cabeça
## longa do tríceps desce até o tendão junto ao cotovelo. Os relevos
## alternam com rebaixos, sem aumentar toda a circunferência.
static func _arm_planes(fields: Dictionary, i: int, t: float, v: Vector3, outward: Vector3, z: float) -> void:
	if t < -0.26 or t > 1.13:
		return
	var outside := v.y * 0.638 + v.z * 0.770
	var flank := smoothstep(0.01, 0.30, outside)
	var cap := _bell(t - 0.13 - 0.10 * v.x, 0.16)
	var tip := _bell(t - 0.35 + 0.18 * absf(v.x), 0.11)
	var triceps := _bell(t - 0.52 + 0.12 * outside, 0.215) * smoothstep(0.08, -0.32, v.x)
	var side_head := _bell(t - 0.61, 0.16) * _bell(v.x - 0.081, 0.17)
	var tendon := _bell(t - 0.80, 0.15) * smoothstep(0.0, -0.26, v.x)
	var offset := flank * (0.077 * cap - 0.042 * tip + 0.039 * side_head) + 0.075 * triceps - 0.038 * tendon
	var mask := smoothstep(1.63, 2.10, z) * smoothstep(0.87, 0.58, v.length())
	_add(fields, "arm", i, outward * (offset * mask))


## Mesmo de perna estendida a patela forma um plano sobre a tíbia.
## A cabeça medial da panturrilha chega mais baixo que a lateral.
## Afinar das duas bordas para o Aquiles sem mexer no apoio do pé.
static func _shin_planes(fields: Dictionary, i: int, u: float, v: Vector3, side: float) -> void:
	var front := smoothstep(0.0, 0.35, v.x)
	var patella := _bell(u + 0.010, 0.077) * _bell(v.z + 0.05, 0.25)
	var ligament := _bell(u - 0.095, 0.062) * _bell(v.z + 0.05, 0.17)
	var crest := _bell(u - 0.36, 0.22) * _bell(v.z + 0.031, 0.132)
	var back := smoothstep(0.12, -0.49, v.x)
	var inside := smoothstep(0.03, -0.29, v.z)
	var outside := smoothstep(0.06, 0.39, v.z)
	var medial := _bell(u - 0.42, 0.16) * inside
	var lateral := _bell(u - 0.26, 0.15) * outside
	var taper := _bell(u - 0.64, 0.145)
	var depth := front * (0.060 * patella - 0.026 * ligament + 0.031 * crest)
	depth -= back * (0.067 * medial + 0.053 * lateral - 0.043 * taper)
	var width := 0.042 * lateral - 0.049 * medial + 0.038 * taper * (inside - outside)
	_add(fields, "shin", i, Vector3(depth, 0.0, side * width))
	# A linha do joelho ao tornozelo passa pelo meio da perna, e no molde a barriga da perna ficava 1 cm para fora dela:
	# de frente a canela abria como um parêntese. Na perna de verdade o lado de dentro é o que mais aparece.
	_add(fields, "shank", i, Vector3(0.0, 0.0, -side * 0.108 * smoothstep(0.01, 0.23, u) * (1.0 - smoothstep(0.45, 0.94, u))))


## Quanto cada ponto da pele sobe ao contrair, relativo ao eixo do osso no molde. A barriga do bíceps sobe
## durante a flexão e o tendão distal fica estreito; o braquiorradial corre em diagonal pelo lado do polegar.
static func _arm_flex(i: int, q: Vector3, sh: Vector3, upper: Vector3, el: Vector3, fore: Vector3) -> void:
	var t := (q - sh).dot(upper) / upper.length_squared()
	var v := q - sh - t * upper
	var lateral := v.y * 0.638 + v.z * 0.770
	var front := smoothstep(0.0, 0.366, v.x)
	var back := smoothstep(0.0, -0.32, v.x)
	var outside := smoothstep(-0.015, 0.30, lateral)
	var shell := smoothstep(0.885, 0.52, v.length()) * smoothstep(1.35, 1.74, q.z)
	var cap := _bell(t - 0.176 - v.x * 0.12, 0.162) * shell
	var belly := _bell(t - 0.536, 0.179) * shell
	var distal := _bell(t - 0.765, 0.141) * shell
	_flexion[i] = (.092 * belly - .039 * distal) * front - .038 * belly * back
	_flexion[i] += cap * (.054 * front + .048 * outside)
	var u := (q - el).dot(fore) / fore.length_squared()
	if u < -0.15 or u > 0.932:
		return
	var w := q - el - u * fore
	var across := w.dot(Vector3(-0.589, 0.0, 0.809))
	var ext := w.dot(Vector3(0.372, 0.888, 0.27))
	var mask := smoothstep(0.604, 0.38, w.length()) * smoothstep(-0.15, 0.06, u) * smoothstep(0.932, 0.70, u)
	var ridge := _bell(u - 0.275, 0.220) * _bell(ext - 0.142 + u * 0.25, 0.168) * smoothstep(-0.12, 0.22, across)
	var flexor := _bell(u - 0.226, 0.174) * smoothstep(0.05, -0.226, across)
	_flexion[i] += mask * (0.038 * ridge + 0.034 * flexor - 0.013 * _bell(u - 0.649, 0.175))


## Coordenadas locais em dm a partir do punho. X avança pelos metacarpos,
## Y aponta para o polegar e Z para o dorso. A faixa acaba nas juntas.
static func _hand_relief(fields: Dictionary, i: int, delta: Vector3, side: float, palm: Basis) -> void:
	var local := delta * palm
	var u := local.x
	var v := local.y
	var edge := 0.966 + 0.18 * v - 0.76 * v * v
	if u < -0.56 or u > edge + 0.10 or v > 0.45:
		return
	var mask := smoothstep(-0.56, -0.20, u) * smoothstep(edge + 0.10, edge - 0.025, u)
	mask *= smoothstep(0.45, 0.28, v)
	var top := smoothstep(-0.095, 0.06, local.z)
	var bottom := smoothstep(-0.015, -0.16, local.z)
	# Estiloides do rádio e da ulna, em alturas diferentes.
	var radius := _bell(u - 0.014, 0.169) * smoothstep(0.087, 0.236, v)
	var ulna := _bell(u + 0.107, 0.166) * smoothstep(-0.086, -0.218, v)
	var rim := 0.026 * radius - 0.031 * ulna
	var arch := 0.023 * _bell(u - 0.33, 0.41) * _bell(v, 0.25)
	# Leque dos quatro extensores e saliências nas cabeças dos metacarpos.
	var fan := 0.48 + 0.52 * u
	var ridges := _bell(v - 0.239 * fan, 0.079) + _bell(v, 0.078)
	ridges += _bell(v + 0.194 * fan, 0.073) + _bell(v + 0.364 * fan, 0.078)
	arch += ridges * (0.033 * _bell(u - 0.574, 0.352) + 0.038 * _bell(u - edge + 0.048, 0.107))
	# Eminências tenar e hipotenar cercam a concavidade da palma.
	var inner := _bell(u - 0.392, 0.302) * _bell(v - 0.157 + 0.237 * u, 0.133)
	var outer := _bell(u - 0.456, 0.279) * _bell(v + 0.263, 0.131)
	var hollow := _bell(u - 0.572, 0.206) * _bell(v + 0.084, 0.158)
	var height := arch * top - bottom * (0.044 * inner + 0.034 * outer - 0.027 * hollow)
	var offset := (palm.y * rim + palm.z * height) * mask
	offset.z *= side
	_add(fields, "tips", i, offset)


## Origem no tornozelo. Deixar livres o plano de apoio e a ponta dos dedos.
static func _foot_relief(fields: Dictionary, i: int, p: Vector3, side: float) -> void:
	var x := p.x
	var y := p.y
	var z := p.z - 0.055
	var mask := smoothstep(-0.59, -0.41, y) * smoothstep(0.64, 0.33, y) * smoothstep(1.51, 1.23, x)
	# Maléolo da fíbula mais baixo e posterior que o da tíbia. Os tendões
	# contornam os ossos antes do alargamento sobre o calcâneo.
	var outer := smoothstep(0.093, 0.288, z)
	var inner := smoothstep(-0.085, -0.28, z)
	var fibula := _bell(y + 0.101, 0.158) * _bell(x + 0.064, 0.176)
	var tibia := _bell(y - 0.028, 0.159) * _bell(x - 0.112, 0.175)
	var hollow := _bell(y + 0.121, 0.242) * _bell(x + 0.244, 0.154)
	var width := outer * (0.079 * fibula - 0.050 * hollow) - inner * (0.061 * tibia - 0.040 * hollow)
	var achilles := _bell(z, 0.138) * _bell(y - 0.096, 0.36) * smoothstep(-0.206, -0.345, x)
	var heel := _bell(y + 0.391, 0.188) * smoothstep(-0.235, -0.46, x)
	# A curva interna sobe para o peito do pé. Os extensores se abrem
	# sobre os metatarsos e terminam antes da primeira falange.
	var arch := _bell(x - 0.562, 0.364) * _bell(y + 0.446, 0.183) * inner
	var top := smoothstep(-0.14, 0.068, y + 0.395 * x) * _bell(x - 0.845, 0.527)
	var tendons := _bell(z + 0.045 + 0.207 * x, 0.103) + 0.77 * _bell(z + 0.03, 0.086)
	tendons += 0.69 * _bell(z - 0.166 * x, 0.084)
	var back := 0.036 * achilles + 0.048 * heel
	var toe_joint := _bell(x - 1.258 + 0.26 * z, 0.134) * _bell(z + 0.19, 0.32)
	var rise := 0.071 * arch + top * (0.067 * tendons - 0.032 * outer + 0.034 * toe_joint)
	_add(fields, "tips", i, mask * Vector3(-back, rise, side * (width + 0.040 * arch)))


static func _leg_flex(i: int, q: Vector3, hip: Vector3, knee: Vector3, ankle: Vector3) -> void:
	var t := (hip.y - q.y) / (hip.y - knee.y)
	var v := q - hip.lerp(knee, t)
	var front := smoothstep(-0.06, 0.36, v.x)
	var sweep := _bell(t - 0.648, 0.221) * smoothstep(0.06, 0.51, v.z)
	var med := _bell(t - 0.808, 0.124) * _bell(v.z + 0.403 - 0.45 * (t - 0.815), 0.209) * front
	var cords := _bell(t - 0.858, 0.143) * _bell(absf(v.z) - 0.356, 0.175) * smoothstep(-0.06, -0.48, v.x)
	# A patela acompanha o eixo oblíquo do sulco do fêmur até a crista da tíbia.
	var level := t - 0.999
	var center := v.z + 0.046 - 0.86 * level
	var disc := _bell(level + 0.008, 0.064) * _bell(center, 0.193 + 0.107 * smoothstep(0.057, -0.036, level))
	var tendon := _bell(level - 0.095, 0.084) * _bell(center, 0.138)
	_flexion[i] = 0.044 * cords + front * (0.065 * disc - 0.034 * tendon) + smoothstep(0.635, 0.767, t) * (0.035 * sweep - 0.026 * med)
	var u := (knee.y - q.y) / (knee.y - ankle.y)
	if u <= 0.00 or u >= 0.937:
		return
	var s := q - knee.lerp(ankle, u)
	var mask := smoothstep(0.0, 0.18, u) * smoothstep(0.937, 0.767, u)
	# Gastrocnêmio medial mais baixo que o lateral, com o sóleo de cada lado.
	var medial := _bell(u - 0.389, 0.172) * _bell(s.z + 0.184, 0.257)
	var lateral := _bell(u - 0.282, 0.169) * _bell(s.z - 0.336, 0.223)
	var soleus := _bell(u - 0.526, 0.195) * _bell(s.x + 0.232, 0.281)
	_flexion[i] += mask * (0.042 * smoothstep(-0.19, -0.65, s.x) * (medial + lateral) - 0.010 * soleus)


static func _torso_flex(i: int, q: Vector3) -> void:
	var front := smoothstep(0.62, 1.13, q.x)
	var back := smoothstep(0.1, -0.6, q.x)
	var chest := _bell(q.y - 4.25 - q.z * 0.206, 0.604) * _bell(q.z - 0.872, 0.626)
	var insertion := _bell(q.z - 1.257, 0.318) * _bell(q.y - 4.941, 0.411)
	var scapula := _bell(q.z - 0.86 - 0.184 * (q.y - 4.6), 0.378) * _bell(q.y - 4.74, 0.661)
	# Na protração, a escápula desliza para fora e o serrátil sustenta
	# a borda lateral. Largar o contorno junto à coluna, sem degrau no braço.
	var fan := _bell(q.z - 1.108 - .22*(q.y-4.2),.42) * _bell(q.y-4.24,.814)
	var taper := 1. - smoothstep(1.02,1.25,q.z)
	_flexion[i] += taper * (front * (.069*chest - .042*insertion) + back * (.112*fan - .063*scapula))
