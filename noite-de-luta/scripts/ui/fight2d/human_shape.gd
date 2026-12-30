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
	elif not face.get("anatomy", {}).has("medida"):
		# O molde max já traz os sulcos de uma contração completa.
		# O peso magro forma a base em repouso. Reservar o restante
		# para a escultura individual e a flexão ligada ao esqueleto.
		var lean_bmi := bmi * (1.0 - fat)
		var muscular := smoothstep(16.0 if r.fem else 18.0, 23.0 if r.fem else 26.0, lean_bmi)
		m = (0.19 if r.fem else 0.285) + 0.34 * muscle + 0.195 * muscular
		m *= 1.0 - 0.44 * smoothstep(0.14, 0.35, fat)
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
	if r.outfit in ["", "walk"]:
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
	# O molde de partida já inclui o afastamento do deltoide. Retirar
	# o excesso antes de resolver a distância entre as articulações.
	if r.outfit in ["","walk"] and not a.has("medida") and not r.body_edits.has("shoulders"):
		o["shoulder-dist"] = float(o["shoulder-dist"]) - (.78 if r.fem else .76)
	# Gordura alta vira barriga, cintura cheia e pescoço grosso, e não só um corpo maior.
	var soft := padding(r) if r.outfit in ["","walk"] else smoothstep(0.24, 0.62, float(f.get("body_fat", 0.16)))
	if soft > 0.0:
		# A maior parte do volume passa para o abdome e os flancos da malha.
		o["stomach-pregnant"] = 0.044 * soft
		o["torso-scale-horiz"] = 0.4 * soft
		o["hip-waist"] = 0.5 * soft
		o["stomach-tone"] = lerpf(float(o["stomach-tone"]), -0.8, soft)
		o["torso-scale-depth"] = 0.35 * soft
		o["torso-vshape"] = float(o["torso-vshape"]) - 0.5 * soft
		o["upperarm-fat"] = 0.30 * soft
		o["upperleg-fat"] = 0.22 * soft
		o["neck-double"] = 0.55 * smoothstep(0.24, 0.62, float(f.get("body_fat", 0.16)))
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
static var _smooth_ids := PackedInt32Array()
static var _adjacent := PackedInt32Array()
static var _factors := PackedFloat32Array()
static var _padding := PackedFloat32Array()
# Deslocamento assinado (dm) ao contrair. Usa o índice físico do molde,
# inclusive para vértices que aparecem duas vezes nas costuras da textura.
static var _flexion := PackedFloat32Array()


## Quanto sobra de cada campo procedural por cima da anatomia esculpida.
const KEEP := {
	"pecs": 0.30, "back": 0.28, "neck": 0.50, "shoulder": 0.30, "arm": 0.32, "thigh": 0.28, "calf": 0.28, "ribs": 0.35,
	"oblique": 0.35, "core": 0.0, "triceps": 0.22, "hamstrings": 0.22, "tendon": 0.0, "thorax": 0.42, "collar": 0.45,
	"elbow": 0.30, "patella": 0.15, "shin": 0.30, "axilla": 0.18, "armpit": 0.32, "brachial": 0.28, "pelvis": 0.55,
}


static func flexion() -> PackedFloat32Array:
	return _flexion


## Mesmo amortecimento para os volumes da malha e o relevo da pele.
static func padding(r: Rig2D) -> float:
	return Build.profile(r).pad


static func sculpt(r: Rig2D, d: HumanData, p: PackedVector3Array) -> void:
	_shape_mutex.lock()
	if _fields.is_empty():
		_fields = _build_fields(d)
		_build_rings(d)
	_shape_mutex.unlock()
	var f := r.face
	var a: Dictionary = f.get("anatomy", {})
	var tone := AthleteAnatomy.definition(f)
	var mus := clampf(float(f.get("muscle", 0.5)), 0.0, 1.0)
	var fat := clampf(float(f.get("body_fat", 0.16)), 0.04, 0.70)
	var lean := 1.0 - smoothstep(0.15, 0.44, fat)
	var soft := smoothstep(0.14 if r.fem else 0.11, 0.48, fat)
	# A gordura suaviza primeiro o relevo da barriga. Mesmo com pouco
	# recorte na cintura, o ombro e a caixa torácica mantêm o volume.
	var profile := Build.profile(r)
	var subcutaneous: float = profile.pad
	var cut := tone * lean * (1.0 - subcutaneous * 0.91)
	# Variar a posição do volume sem deslocar juntas nem encurtar o membro.
	# Em cada par de curvas, tirar da extremidade oposta o que se acrescenta.
	var peak := clampf(float(a.get("bicep_peak", 0.0)) / 0.105, -1.0, 1.0)
	var calf_height := clampf(float(a.get("calf_height", 0.0)) / 0.09, -1.0, 1.0)
	var waist_height := clampf(float(a.get("waist_height", 0.0)) / 0.12, -1.0, 1.0)
	var slope := clampf(float(a.get("slope", 0.0)) / 0.12, -1.0, 1.0)
	var strength: float = (.11 + .32*mus + .30*tone + .17*profile.forte + .10*profile.lean_mass) * (1. - .71*subcutaneous)
	var width: float = profile.compacto - profile.longilineo
	var effect := {
		"pecs": 0.0 if r.fem else (.21 + .58*strength) * float(a.get("pecs",1.)) * (1. - .66*subcutaneous),
		"frame": .66 + .10*mus + .054*width,
		"slope": slope + (.24 if r.fem else .18) - .16*float(f.get("trap",.3)),
		"ribs": .36 + .24*strength + .18*float(a.get("ribs",1.)),
		"thorax": (.13 if r.fem else .48) + .42*profile.lean_mass + .22*profile.forte + .23*subcutaneous,
		"compression": .41 if r.fem else 0.,
		"wrist": (.46 if r.fem else .59) + .36*profile.lean_mass + .20*subcutaneous,
		"shin": .49 + .32*profile.lean_mass + .46*subcutaneous,
		"axilla": (.09 if r.fem else .33) + .53*profile.lean_mass + .19*profile.forte,
		"collar": (.12 if r.fem else .39) + .46*profile.lean_mass + .18*strength,
		"elbow": .31 + .69*strength,
		"patella": .76 + .22*strength - .14*subcutaneous,
		"waist": waist_height,
		"core": (.48 if r.fem else .67) * cut * profile.core * float(a.get("abdomen",1.)),
		"flank": subcutaneous * (.59 if r.fem else 1.10) * float(a.get("abdomen",1.)),
		"soft_chest": subcutaneous * (.52 if r.fem else 1.0),
		"pelvis": (.72 if r.fem else .14) + .18*width + .29*subcutaneous,
		"oblique": .46 + .24*width + .34*profile.atletico + .31*profile.forte,
		"upper": peak * (.45 + .74*strength),
		"lower": calf_height * (.55 + .51*lean),
		"triceps": strength * float(a.get("triceps",1.)),
		"hamstrings": strength * float(a.get("hamstrings",1.)),
		"tendon": .26 + cut * .55,
		"back": (.24 + .81*strength) * profile.back,
		"neck": (.23 + .37*strength) * (.56 + .61*float(f.get("trap",.3))),
		"shoulder": (.16 + strength*.53 + .08*profile.forte) * float(a.get("delts",1.)) * (.78 if r.fem else 1.),
		"armpit": (.51 + .39*strength + .19*profile.lean_mass) * (.79 if r.fem else 1.),
		"brachial": (1. - smoothstep(.16,.55,subcutaneous)) * (.59 + .39*strength + .12*profile.lean_mass),
		"arm": (.10 + .78*strength) * profile.arms,
		"thigh": (.12 + .69*strength) * profile.legs,
		"calf": .11 + .81*strength * float(a.get("calves",1.)),
	}
	# O desenho do músculo já está na escultura. Destes campos fica só o que muda de um atleta para o outro.
	for field: String in KEEP:
		effect[field] = float(effect[field]) * lerpf(KEEP[field], 1.0, 0.45 * subcutaneous)
	# Destros e canhotos podem ter predominância diferente no braço e na
	# perna. Deslocamentos pares mudam apenas o contorno, nunca a junta.
	var side: float = profile.side
	var bias := {"pecs":.061*side, "back":-.053*side, "arm":.085*side, "triceps":.074*side, "brachial":.091*side,
		"thigh":-.052*side, "calf":-.060*side, "core":.08*side, "shoulder":.053*side}
	for field: String in _fields:
		var k := clampf(float(effect[field]), -1.45, 1.45)
		if is_zero_approx(k):
			continue
		var ids: PackedInt32Array = _fields[field][0]
		var delta: PackedVector3Array = _fields[field][1]
		var balance := float(bias.get(field,0.0))
		if balance == 0.0:
			for i in ids.size():
				p[ids[i]] += delta[i] * k
		else:
			for i in ids.size():
				var id := ids[i]
				p[id] += delta[i] * (k * (1. + balance * clampf(d.pos[id].z*3.,-1.,1.)))
	_smooth(p, soft, subcutaneous)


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
		_adjacent.append(rings[id].size())
		for near: int in rings[id]:
			_adjacent.append(near)


static func _smooth(p: PackedVector3Array, soft: float, pad: float) -> void:
	# No corpo seco a escultura fica como está; o tecido adiposo é que funde os planos.
	var gain := lerpf(0.12, 1.0, smoothstep(0.10, 0.75, pad))
	for pass_id in 4:
		var before := p.duplicate()
		var start := 0
		for i in _smooth_ids.size():
			var n := _adjacent[start]
			start += 1
			var id := _smooth_ids[i]
			var centroid := Vector3.ZERO
			for j in n:
				centroid += before[_adjacent[start + j]]
			start += n
			var shift := (centroid / float(n) - before[id]).limit_length(0.086)
			p[id] += shift * minf(0.87, _factors[i] * (1.0 + 0.20 * soft) + (.28 + .70*pad) * _padding[i]) * gain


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
	for name: String in ["pecs", "back", "neck", "shoulder", "arm", "thigh", "calf", "pelvis", "oblique", "soft_chest",
			"frame", "slope", "ribs", "waist", "core", "flank", "upper", "lower", "triceps", "hamstrings", "tendon",
			"thorax", "compression", "collar", "elbow", "patella", "wrist", "shin", "axilla", "armpit", "brachial"]:
		fields[name] = [PackedInt32Array(), PackedVector3Array()]
	var sh := d.joints[d.joint_id["l-shoulder"]]
	var el := d.joints[d.joint_id["l-elbow"]]
	var wr := d.joints[d.joint_id["l-hand"]]
	var upper := el - sh
	var fore := wr - el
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
		# O relevo localizado é da pele. Não projetar o traçado do
		# quadríceps na bermuda ou o dos ombros na roupa de entrada.
		if skin[i] == 1:
			if y > 2.0 and z > 1.25:
				_arm_relief(fields, i, q, side, sh, upper, el, fore)
			if y < -0.06:
				_leg_relief(fields, i, q, side, hip, knee, ankle)
			elif y > 2.25 and y < 5.65 and z < 1.74:
				_torso_relief(fields, i, q, side)
		if y > -1.65 and y < 2.45 and z < 2.4:
			# Transição do ilíaco ao trocânter. A mesma curva veste a pele
			# e a superfície do calção, antes do ajuste de volume.
			var iliac := _bell(y - .41, 1.04) * smoothstep(.91,1.59,z)
			var seat := _bell(y - .18,.82) * _bell(z - .75,.65) * smoothstep(.08,-.85,x)
			_add(fields,"pelvis",i,Vector3(-.099*seat,.036*seat,side*.104*iliac))
		if y > 0.0 and y < 5.0 and z < 1.85:
			_midsection(fields, i, x, y, z, side)
		if y > 1.2 and y < 5.8 and z < 2.6:
			# Os dorsais abrem nos arcos costais, abaixo da axila. A forma
			# de largura do molde também desloca o ombro, por isso o ganho
			# local termina antes de atingir a articulação do braço.
			var ribs := smoothstep(.54,1.49,z) * smoothstep(2.58,1.85,z)
			ribs *= _bell(y - 3.74,1.07) * smoothstep(5.07,4.02,y) * _bell(x + .06,1.42)
			var lat := smoothstep(.34,-.51,x) * _bell(y - 3.96,1.13) * _bell(z - 1.04,.73)
			# O dorsal desce da axila aos oblíquos sem um degrau na cintura.
			var sweep := smoothstep(.28,-.49,x) * _bell(y-2.13-.97*z,1.05) * _bell(z-1.05,.63)
			_add(fields,"thorax",i,Vector3(-.096*lat-.063*sweep,0.,side*(.191*ribs+.084*sweep)))
			# O top comprime o busto. Tirar a saliência da pele sob o
			# tecido e preservar a sustentação do peitoral nas laterais.
			if skin[i] == 1:
				var support := smoothstep(.53,1.12,x) * _bell(y - 3.95,.53) * _bell(z - .90,.57)
				_add(fields,"compression",i,Vector3(-.091*support,.018*support,0.))
		if y > 2.0 and z < 2.1:
			# A faixa inferior do peitoral segue as costelas até a axila.
			# Preservar a depressão do esterno e a inserção da clavícula.
			var front := smoothstep(0.48, 0.98, x)
			var soft := front * _bell(z - .66,.92) * _bell(y - 4.11,.87)
			_add(fields,"soft_chest",i,Vector3(.081*soft,-.098*soft,side*.044*z*soft))
			var chest := _bell(z - 0.70, 0.86) * (1.0 - .77 * _bell(z, 0.17))
			var fold := 3.54 + .35 * (z - .62) * (z - .62)
			var pec := .143 * _bell(y - 4.26 - .104 * z, .799)
			pec += .054 * _bell(y - fold - .34, .476) - .025 * _bell(y - fold + .07, .24)
			var lateral_pec := .051 * _bell(z - .948, .561) * _bell(y - fold - .33, .537)
			var edge := _bell(z - 1.29 - 0.14 * (y - 4.6), 0.14) * _bell(y - 4.98, 0.40)
			_add(fields, "pecs", i, Vector3(front * (chest * pec + lateral_pec - 0.055 * edge), 0.045 * chest * front * _bell(y - 3.87, 0.67), 0))
			# Inserção do peitoral no úmero. A parte clavicular é
			# larga, o feixe inferior termina antes da linha da axila.
			var clav := _bell(y - 4.76 - .136*z,.52) * _bell(z - .87,.64)
			var fold_in := _bell(y - 3.62 - .14*z,.43) * _bell(z - 1.15,.32)
			var lower := _bell(y - 3.45,.21) * _bell(z - .63,.57)
			_add(fields,"axilla",i,Vector3(front*(.113*clav + .058*fold_in - .032*lower),0.,0.))
			var ridge := 0.041 * _bell(y - 5.28 - z * 0.16, 0.20) * _bell(z - 0.85, 0.61)
			var trap := _bell(z - 0.90, 0.62) * _bell(y - 5.84 + 0.30 * z, 0.41) * smoothstep(0.68, -0.31, x)
			var tendon := _bell(z - 0.28 - 0.29 * (y - 5.62), 0.14) * _bell(y - 5.80, 0.37)
			var nape := _bell(y - 5.91, 0.43) * _bell(z - 0.48, 0.27) * _bell(x, 0.55) * smoothstep(6.36, 6.0, y)
			_add(fields, "frame", i, Vector3(front * ridge - 0.061 * nape, 0.0, 0.114 * side * nape))
			_add(fields, "neck", i, Vector3(front * 0.063 * tendon - 0.061 * trap, 0.144 * trap, 0.036 * side * nape))
			# Triângulo cervical. Distribuir a espessura da nuca até
			# a clavícula preservando a base da mandíbula e a face.
			var collar := _bell(y - 5.94,.485) * smoothstep(6.34,6.03,y)
			var rear := smoothstep(.44,-.14,x)
			var scm := _bell(z - .406 - .145*(y-5.79),.25) * smoothstep(.06,.41,x)
			_add(fields,"collar",i,collar*Vector3(.051*scm - .158*rear, .044*rear, .064*side*_bell(z-.46,.32)))
			var tilt := _bell(z - 1.44, 0.66) * _bell(y - 5.46, 0.58)
			_add(fields, "slope", i, Vector3(0, -0.134 * tilt, 0))
			var scap := _bell(z - 0.85, 0.47) * _bell(y - 4.47 - 0.27 * z, 0.61)
			var lat := _bell(z - 1.24, 0.56) * _bell(y - 2.34 - 1.04 * z, 0.84)
			var lumbar := _bell(z - 0.32, 0.25) * _bell(y - 2.89, 1.17)
			_add(fields, "back", i, Vector3(-0.119 * scap - 0.117 * lat - 0.062 * lumbar, 0, 0.105 * lat * side) * smoothstep(0.20, -0.45, x))
		if y > 2.0 and z > 1.25:
			var t := (q - sh).dot(upper) / upper.length_squared()
			var v := q - sh - upper * t
			# Três porções do deltoide convergem no terço lateral do úmero.
			var lateral := v.y * 0.64 + v.z * 0.77
			var cap := 0.182 * _bell(t - 0.157, 0.274) - 0.012 * _bell(t - 0.429, 0.143)
			cap *= smoothstep(-0.29, 0.15, lateral) * smoothstep(1.26, 1.83, z)
			var outward := Vector3(v.x, v.y, side * v.z).normalized()
			_add(fields, "shoulder", i, outward * cap)
			# A curva do bíceps termina antes da dobra, com o tríceps mais alto atrás.
			var arm := (0.108 * _bell(t - 0.527, 0.245) * smoothstep(-0.02, 0.32, v.x)
				+ 0.052 * _bell(t - 0.48, 0.31) * smoothstep(0.02, -0.3, v.x)
				+ 0.062 * _bell(t - 0.52, 0.29) * _bell(v.x, 0.29))
			var cuff := smoothstep(0.78, 0.55, v.length()) * smoothstep(1.7, 2.24, z)
			# A axila liga o braço ao tórax em duas pregas. Preencher
			# a face interna sob a cabeça do úmero e estreitar a parte
			# externa de cima. O raio medido a meio do braço é mantido.
			var inside := smoothstep(-.05, -.34, lateral)
			var root := _bell(t - .291, .178) * smoothstep(1.58, 2.0, z) * smoothstep(.96,.55,v.length())
			var bridge := .124*inside + .052*_bell(v.x, .46) - .032*smoothstep(.14,.45,lateral)
			var lower_arm := cuff * _bell(t - .69, .129) * smoothstep(.07,-.17,v.x)
			_add(fields, "armpit", i, outward * (root*bridge + .058*lower_arm))
			# O braquial alarga a seção por baixo do bíceps. Redistribuir
			# profundidade para os lados no plano perpendicular ao úmero,
			# sem arredondar de novo um braço com tecido mais espesso.
			var thickness := _bell(t - .536, .267) * smoothstep(.99,.57,v.length()) * smoothstep(1.62,2.13,z)
			var breadth := Vector3(-v.x, .638*lateral, .770*lateral*side)
			_add(fields, "brachial", i, breadth * (.11 * thickness))
			var biceps := _bell(t - 0.43, 0.19) - _bell(t - 0.707, 0.181)
			_add(fields, "upper", i, outward * biceps * 0.072 * cuff * smoothstep(-0.24, 0.27, v.x))
			var triceps := _bell(t - 0.49 - 0.15 * lateral, 0.22) * smoothstep(0.14, -0.35, v.x)
			var groove := _bell(v.x - 0.13, 0.116) * _bell(t - 0.546, 0.176) * smoothstep(0.05, 0.26, lateral)
			_add(fields, "triceps", i, outward * (0.087 * triceps - 0.053 * groove) * cuff)
			var u := (q - el).dot(fore) / fore.length_squared()
			var w := q - el - fore * u
			# Curva contínua do braquial ao braquiorradial. A parte
			# estreita fica junto ao olécrano, sem cortar o fim do bíceps.
			var radial := Vector3(w.x, w.y, w.z * side).normalized()
			var elbow := smoothstep(.80,.44,w.length()) * _bell(u-.016,.17)
			_add(fields,"elbow",i,radial*.042*elbow)
			# Os extensores atravessam a transição do antebraço para
			# o punho. A seção deixa de encolher antes da base da mão.
			var taper := _bell(u-.732,.245) * smoothstep(1.,.827,u) * smoothstep(.60,.37,w.length())
			_add(fields,"wrist",i,radial*.049*taper)
			var flexor := radial * 0.021 * _bell(u - 0.33, 0.31)
			_add(fields, "arm", i, outward * arm * smoothstep(0.78, 0.55, v.length()) + flexor * smoothstep(0.66, 0.41, w.length()))
		elif y < 0.10:
			var t := (hip.y - y) / (hip.y - knee.y)
			var off := q - hip.lerp(knee, t)
			var face := smoothstep(-0.07, 0.54, off.x)
			# Vasto medial mais baixo que o lateral, com o tendão convergindo na patela.
			var med := _bell(t - 0.793, 0.119) * smoothstep(0.16, -0.36, off.z)
			var lat := _bell(t - 0.585, 0.238) * smoothstep(-0.2, 0.49, off.z)
			var rect := _bell(t - 0.58, 0.207) * _bell(off.z + 0.035, 0.24)
			var quad := face * (0.083 * med + 0.055 * lat + 0.066 * rect)
			var patella := face * _bell(t - 0.98, 0.066) * _bell(off.z + 0.06, 0.24)
			var ham := smoothstep(-0.15, -0.54, off.x) * _bell(t - 0.59, 0.222)
			_add(fields, "thigh", i, Vector3(quad + 0.067 * patella - 0.061 * ham, 0, side * (0.063 * lat - 0.047 * med)))
			# Os tendões laterais enquadram a patela. A superfície da tíbia
			# avança pelo centro e estreita na direção do tornozelo.
			var vastus := _bell(t - 0.682, 0.195) * _bell(off.z - 0.28, 0.315)
			var medial := _bell(t - 0.84, 0.118) * _bell(off.z + 0.29, 0.245)
			var crest := _bell(off.z + 0.033, 0.22) * _bell(t - 1.075, 0.14)
			var hollow := _bell(t - 0.87, 0.125) * _bell(absf(off.z) - 0.48, 0.165)
			var relief := 0.093 * vastus + 0.113 * medial + 0.051 * crest - 0.041 * hollow
			_add(fields, "tendon", i, Vector3(face * relief, 0.0, side * (0.051 * lat - 0.035 * med)))
			var tail := _bell(t - 0.66, 0.187) * _bell(absf(off.z) - 0.29, 0.24)
			_add(fields, "hamstrings", i, Vector3(-0.108 * tail * smoothstep(-0.07, -0.53, off.x), 0.0, 0.0))
			var u := (knee.y - y) / (knee.y - ankle.y)
			var v := q - knee.lerp(ankle, u)
			var inner := _bell(u - 0.37, 0.206) * _bell(v.z + 0.18, 0.26)
			var outer := _bell(u - 0.285, 0.18) * _bell(v.z - 0.34, 0.26)
			var shin := _bell(u - 0.45, 0.27) * _bell(v.z - 0.20, 0.21) * smoothstep(0.0, 0.24, v.x)
			var calf := (0.067 * inner + 0.046 * outer) * smoothstep(0.02, -0.57, v.x)
			var achilles := _bell(v.z - 0.055, 0.142) * _bell(u - 0.683, 0.17) * smoothstep(-0.14, -0.43, v.x)
			_add(fields, "calf", i, Vector3(0.058 * shin - calf - 0.046 * achilles, 0, side * (outer - inner) * 0.056))
			var shift := _bell(u - 0.233, 0.206) - _bell(u - 0.537, 0.179)
			var axis := Vector3(v.x + 0.15, 0, side * (v.z - 0.09)).normalized()
			_add(fields, "lower", i, axis * 0.101 * shift * smoothstep(0.286, -0.144, v.x))
	return fields


## Em torno da caixa torácica, o oblíquo cruza os feixes do serrátil.
## A prega da cintura pode subir ou descer sem trocar a altura do atleta.
static func _midsection(fields: Dictionary, i: int, x: float, y: float, z: float, side: float) -> void:
	var forward := smoothstep(0.68, 1.22, x)
	var lateral := smoothstep(0.63, 1.19, z)
	var edge := _bell(x - 0.13, 0.86) * lateral
	var ribs := _bell(y - 3.61, 0.834) * edge
	var crest := _bell(y - 1.55, 0.414) * lateral
	_add(fields, "ribs", i, Vector3(-0.049 * ribs, 0.0, side * (0.126 * ribs + 0.032 * crest)))
	var outer := _bell(y - 2.16,.91) * edge
	_add(fields,"oblique",i,Vector3(.037*outer,-.014*outer,side*.094*outer))
	var center := _bell(y - 1.76, 0.512) - _bell(y - 2.76, 0.534)
	_add(fields, "waist", i, Vector3(0.046 * center * forward, 0.0, side * center * 0.107 * lateral))
	# O abdome avança acima do cós e retorna sobre a bacia. A curva
	# inferior acompanha pele e roupa até a raiz da coxa. Distribuir
	# parte do volume nos flancos evita uma ponta no perfil do calção.
	var roundness := _bell(y - 2.43, .91) * _bell(z, 1.55) * forward
	var belt := _bell(y - 1.89, .851) * lateral * _bell(x - .12, .998)
	var apron := _bell(y - 1.29, .72) * _bell(z, 1.31) * smoothstep(.38, .99, x)
	var depth := .472 * roundness - .316 * apron * smoothstep(.08,.60,y)
	_add(fields, "flank", i, Vector3(depth, -.093 * roundness, side * .164 * belt))
	# Em baixo teor de gordura a linha abdominal recua sob o tórax,
	# e parte da profundidade do tronco passa para as costas.
	var tuck := _bell(y - 2.47, 1.065) * _bell(z, 1.17)
	var lumbar := _bell(y - 2.83, 1.35) * _bell(z - 0.51, 0.67) * smoothstep(0.11, -0.60, x)
	var line := 0.419 + 0.072 * (y - 2.0)
	var belly := _bell(z - line, 0.335) * _bell(y - 2.676, 0.947)
	var sulcus := _bell(z, 0.137) * _bell(y - 2.788, 0.847)
	var split := _bell(y - 2.829 - 0.067 * z, 0.156) + _bell(y - 2.287 + 0.104 * z, 0.154)
	var arc := _bell(z - line - 0.428, 0.191) * _bell(y - 2.77, 0.743)
	var plane := _bell(z - 1.081, 0.301) * _bell(y - 2.446, 0.751)
	var muscle := 0.081 * belly - 0.073 * sulcus - 0.069 * split * belly - 0.065 * arc + 0.056 * plane - 0.262 * tuck
	var serratus := _bell(x - 0.9, 0.387) * lateral * _bell(y - 3.33, 0.539)
	var seam := 0.035 * serratus * cos(14.23 * (y + 0.65 * x))
	_add(fields, "core", i, Vector3(forward * muscle + seam - 0.105 * lumbar, 0, side * (0.036 * plane + seam)))


## Relevo relativo ao eixo do osso no molde. A origem e o comprimento
## vêm das juntas, não de faixas de altura globais. Lado positivo em Z.
static func _arm_relief(fields: Dictionary, i: int, q: Vector3, side: float, sh: Vector3, upper: Vector3, el: Vector3, fore: Vector3) -> void:
	var t := (q - sh).dot(upper) / upper.length_squared()
	var v := q - sh - t * upper
	var normal := Vector3(v.x, v.y, side * v.z).normalized()
	var lateral := v.y * 0.638 + v.z * 0.770
	var front := smoothstep(0.0, 0.366, v.x)
	var back := smoothstep(0.0, -0.32, v.x)
	var outside := smoothstep(-0.015, 0.30, lateral)
	var shell := smoothstep(0.885, 0.52, v.length()) * smoothstep(1.35, 1.74, q.z)
	# A porção anterior do deltoide passa sobre a origem do bíceps.
	var cap := _bell(t - 0.176 - v.x * 0.12, 0.162) * shell
	var head := cap * (0.086 * front + 0.048 * back + 0.029 * outside)
	var notch := _bell(t - 0.387 + v.x * 0.072, 0.080) * outside * shell
	_add(fields, "shoulder", i, normal * (head - 0.021 * notch))
	# A barriga do bíceps sobe durante a flexão e o tendão distal
	# fica estreito. A cabeça longa do tríceps termina mais acima.
	var belly := _bell(t - 0.536, 0.179) * shell
	var distal := _bell(t - 0.765, 0.141) * shell
	var brachial := shell * _bell(t - 0.632, 0.158) * outside * _bell(v.x - 0.04, 0.213)
	var bridge := shell * _bell(t - 0.727, 0.145) * back
	var cut := shell * _bell(v.x - 0.157, 0.119) * outside * _bell(t - 0.56, 0.211)
	var biceps := 0.043 * belly * front + 0.058 * brachial - 0.033 * cut
	var taper := distal * (0.041 * front + 0.018 * outside) + 0.028 * bridge
	_add(fields, "arm", i, normal * (biceps - taper))
	_flexion[i] = (.092 * belly - .039 * distal) * front - .038 * belly * back
	_flexion[i] += cap * (.054 * front + .048 * outside)
	# O braquiorradial nasce acima do cotovelo e corre em diagonal
	# pelo lado do polegar. O tendão extensor se afina perto do punho.
	var u := (q - el).dot(fore) / fore.length_squared()
	if u < -0.15 or u > 0.932:
		return
	var w := q - el - u * fore
	var radial := Vector3(w.x, w.y, side * w.z).normalized()
	var across := w.dot(Vector3(-0.589, 0.0, 0.809))
	var ext := w.dot(Vector3(0.372, 0.888, 0.27))
	var mask := smoothstep(0.604, 0.38, w.length()) * smoothstep(-0.15, 0.06, u) * smoothstep(0.932, 0.70, u)
	var ridge := _bell(u - 0.275, 0.220) * _bell(ext - 0.142 + u * 0.25, 0.168) * smoothstep(-0.12, 0.22, across)
	var ulna := _bell(u - 0.51, 0.317) * _bell(across + 0.074, 0.156) * smoothstep(-0.09, -0.30, ext)
	var flexor := _bell(u - 0.226, 0.174) * smoothstep(0.05, -0.226, across)
	var shaft := _bell(u - 0.649, 0.175)
	_add(fields, "arm", i, radial * mask * (0.062 * ridge + 0.035 * ulna + 0.042 * flexor - 0.027 * shaft))
	_flexion[i] += mask * (0.038 * ridge + 0.034 * flexor - 0.013 * shaft)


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
	_add(fields, "frame", i, offset)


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
	_add(fields, "frame", i, mask * Vector3(-back, rise, side * (width + 0.040 * arch)))


static func _leg_relief(fields: Dictionary, i: int, q: Vector3, side: float, hip: Vector3, knee: Vector3, ankle: Vector3) -> void:
	var t := (hip.y - q.y) / (hip.y - knee.y)
	var v := q - hip.lerp(knee, t)
	var front := smoothstep(-0.06, 0.36, v.x)
	var back := smoothstep(-0.06, -0.48, v.x)
	var outward := Vector3(v.x, 0, v.z * side).normalized()
	# Separação do tensor da fáscia lata e do quadríceps. A inserção
	# medial se aproxima da patela por baixo da barriga do reto femoral.
	var sweep := _bell(t - 0.648, 0.221) * smoothstep(0.06, 0.51, v.z)
	var med := _bell(t - 0.808, 0.124) * _bell(v.z + 0.403 - 0.45 * (t - 0.815), 0.209) * front
	var rect := _bell(t - 0.615, 0.224) * _bell(v.z + 0.042, 0.228) * front
	var groove := _bell(t - 0.716, 0.181) * _bell(v.z - 0.269 + 0.55 * (t - 0.677), 0.127) * front
	var band := _bell(t - 0.588, 0.205) * _bell(v.x + 0.162, 0.149) * smoothstep(0.26, 0.53, v.z)
	var exposed := smoothstep(0.635, 0.767, t)
	var thigh := exposed * (0.090 * med + 0.045 * rect + 0.046 * sweep - 0.045 * groove - 0.036 * band)
	_add(fields, "thigh", i, outward * thigh)
	var cords := _bell(t - 0.858, 0.143) * _bell(absf(v.z) - 0.356, 0.175) * back
	var hollow := _bell(t - 0.981, 0.122) * _bell(v.z, 0.296) * back
	_add(fields, "hamstrings", i, outward * (0.080 * cords - 0.097 * hollow))
	# A base da patela é mais larga que a ponta inferior. O centro
	# acompanha o eixo oblíquo do sulco do fêmur até a crista da tíbia.
	var level := t - 0.999
	var center := v.z + 0.046 - 0.86 * level
	var width := 0.193 + 0.107 * smoothstep(0.057, -0.036, level)
	var disc := _bell(level + 0.008, 0.064) * _bell(center, width)
	var tendon := _bell(level - 0.095, 0.084) * _bell(center, 0.138)
	var recess := _bell(level - 0.049, 0.050) * _bell(absf(center) - 0.245, 0.119)
	var base := _bell(level + 0.089, 0.034) * _bell(center, 0.255)
	var cap := 0.153 * disc + 0.063 * tendon - 0.042 * recess - 0.026 * base
	# Perfil dos côndilos, linha da articulação e cabeça da fíbula.
	var outside := smoothstep(-0.15, 0.19, v.z)
	var edge := _bell(absf(center) - 0.493, 0.199) * _bell(v.x, 0.422)
	var socket := _bell(level + 0.018 + 0.015 * outside, 0.054)
	var joint := _bell(level - 0.041, 0.035)
	var fibula := _bell(level - 0.091, 0.052) * _bell(v.x + 0.058, 0.225) * outside
	var notch := _bell(level + 0.118, 0.058) * smoothstep(0.27, 0.56, absf(v.z))
	var rim := edge * (0.082 * socket - 0.027 * joint + 0.041 * fibula) - 0.022 * notch
	_add(fields, "patella", i, Vector3(front * cap, 0.0, side * signf(v.z) * rim))
	_flexion[i] = 0.044 * cords + front * (0.065 * disc - 0.034 * tendon) + exposed * (0.035 * sweep - 0.026 * med)
	var u := (knee.y - q.y) / (knee.y - ankle.y)
	if u <= 0.00 or u >= 0.937:
		return
	var s := q - knee.lerp(ankle, u)
	var mask := smoothstep(0.0, 0.18, u) * smoothstep(0.937, 0.767, u)
	var rear := smoothstep(-0.19, -0.65, s.x)
	var radial := Vector3(s.x + 0.155, 0, side * (s.z - 0.073)).normalized()
	# Gastrocnêmio medial mais baixo, sulco central curto, sóleo de
	# cada lado e tendão de Aquiles em relevo entre as duas inserções.
	var medial := _bell(u - 0.389, 0.172) * _bell(s.z + 0.184, 0.257)
	var lateral := _bell(u - 0.282, 0.169) * _bell(s.z - 0.336, 0.223)
	var cleft := _bell(u - 0.349, 0.169) * _bell(s.z - 0.093, 0.124)
	var calf := rear * (0.109 * medial + 0.072 * lateral - 0.054 * cleft)
	var soleus := _bell(u - 0.526, 0.195) * _bell(s.x + 0.232, 0.281)
	var ankle_taper := _bell(u - 0.731, 0.155) * _bell(absf(s.z - 0.066) - 0.183, 0.120)
	var tibia := _bell(u - 0.413, 0.319) * _bell(s.z + 0.033, 0.135) * smoothstep(0.0, 0.246, s.x)
	var fascia := _bell(u - 0.39, 0.228) * _bell(s.x + 0.056, 0.115) * smoothstep(0.21, 0.534, s.z)
	# A cabeça da fíbula faz a transição para a face externa da
	# tíbia. A curva longa do sóleo termina antes dos maléolos.
	var fibular := _bell(u-.155,.139) * smoothstep(.012,.34,s.z) * _bell(s.x-.054,.34)
	var medial_side := smoothstep(-.05,-.35,s.z) * _bell(u-.19,.151)
	var inner_edge := _bell(u-.521,.29) * smoothstep(.046,-.28,s.z)
	var distal_ankle := _bell(u-.788,.174) * _bell(s.x,.35)
	var outline := .056*fibular + .044*medial_side + .032*inner_edge + .036*distal_ankle
	_add(fields,"shin",i,radial*outline*smoothstep(.014,.125,u)*smoothstep(.932,.84,u))
	var line := calf + 0.043 * soleus + 0.048 * tibia - 0.046 * fascia - 0.048 * ankle_taper
	_add(fields, "calf", i, radial * mask * line)
	_flexion[i] += mask * (0.042 * rear * (medial + lateral) - 0.010 * soleus)


static func _torso_relief(fields: Dictionary, i: int, q: Vector3, side: float) -> void:
	var front := smoothstep(0.62, 1.13, q.x)
	var chest := _bell(q.y - 4.25 - q.z * 0.206, 0.604) * _bell(q.z - 0.872, 0.626)
	var insertion := _bell(q.z - 1.257, 0.318) * _bell(q.y - 4.941, 0.411)
	var border := _bell(q.z - 1.38 - 0.324 * (q.y - 4.621), 0.149) * _bell(q.y - 4.71, 0.514)
	# Evitar cortar na borda da axila. Peitoral e deltoide dividem
	# a região de inserção, mas a contração de cada um é independente.
	var tissue := 1.0 - smoothstep(1.32,1.74,q.z)
	_add(fields, "pecs", i, Vector3(front * tissue * (.054*chest + .065*insertion - .031*border), 0.0, 0.0))
	var scapula := _bell(q.z - 0.86 - 0.184 * (q.y - 4.6), 0.378) * _bell(q.y - 4.74, 0.661)
	var back := smoothstep(0.1, -0.6, q.x)
	var spine := _bell(q.z, 0.177) * _bell(q.y - 3.721, 1.04)
	var teres := _bell(q.z - 1.19, .49) * _bell(q.y - 3.31 - .78*q.z, .517)
	_add(fields, "back", i, Vector3(.042*spine - .021*scapula - .104*teres, 0.0, side*(.024*scapula + .053*teres)) * tissue * back)
	# Na protração, a escápula desliza para fora e o serrátil sustenta
	# a borda lateral. Largar o contorno junto à coluna, sem degrau no braço.
	var fan := _bell(q.z - 1.108 - .22*(q.y-4.2),.42) * _bell(q.y-4.24,.814)
	var taper := 1. - smoothstep(1.02,1.25,q.z)
	_flexion[i] += taper * (front * (.069*chest - .042*insertion) + back * (.112*fan - .063*scapula))
