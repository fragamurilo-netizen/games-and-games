class_name HumanFrame
extends RefCounted
## Porte do atleta sobre a anatomia esculpida: comprimento dos ossos, larguras do tronco e grossura dos
## membros. O ajuste antigo somava formas prontas do MakeHuman até fechar as medidas e, por cima da
## escultura, abria um anel no pescoço, apertava a bacia e deixava o braço com dois terços do comprimento;
## a pose esticava o resto. Aqui cada osso estica e engrossa por uma curva suave e o tronco segue uma régua
## contínua do quadril ao pescoço, então o desenho dos músculos continua sendo o da escultura.
##
## Alvos em centímetros de gente, pela altura e pelo peso, com a variação da ficha ou da foto por cima.

const GROUPS := 14
const TRUNK := 0
const HEAD := 1
## Por lado: braço, antebraço, mão; depois coxa, canela, pé.
const ARM := 2
const LEG := 8
const SAMPLES := 96

static var _lock := Mutex.new()
static var _ids: Array[PackedInt32Array] = []
static var _w: Array[PackedFloat32Array] = []
static var _bands := {}
static var _share := {}


# --- Alvos -------------------------------------------------------------------------------------

## Medidas do atleta em centímetros: larguras e profundidades do tronco, circunferência dos membros.
static func goal(r: Rig2D) -> Dictionary:
	var f := r.face
	var a: Dictionary = f.get("anatomy", {})
	var cm := clampf(float(f.get("stature_cm", 178.0)), 145.0, 215.0)
	var kg := clampf(float(f.get("weight_kg", 77.0)), 42.0, 150.0)
	var fat := AthleteAnatomy.fight_fat(f)
	var mus := clampf(float(f.get("muscle", 0.5)), 0.0, 1.0)
	var fem := r.fem
	# Quanto o atleta é mais seco que um adulto do mesmo peso: o que falta de gordura vira músculo.
	var lean := clampf(((0.25 if fem else 0.19) - fat) / 0.10, -1.0, 1.0)
	var extra := 0.5 + 0.5 * lean + 0.7 * (mus - 0.5)
	var o := {}
	if fem:
		o.shoulder = 41.6 - 0.04 * (cm - 165.0) + 0.215 * (kg - 60.0) + 1.1 * extra
		# Medidas de 353 mulheres magras e fortes (ANSUR II, tools/corpo_mulher_probe.gd): bacia, alto da coxa, punho e
		# tornozelo saem dali. O molde tinha a bacia 16% mais larga e o alto da coxa 10% mais grosso.
		o.chest = 25.7 + 0.13 * (kg - 60.0) + 0.7 * extra
		o.chest_depth = 21.4 + 0.16 * (kg - 60.0) - 0.04 * (cm - 165.0)
		o.waist = 25.2 + 0.19 * (kg - 60.0) - 0.02 * (cm - 165.0) + 24.0 * (fat - 0.18)
		o.waist_depth = 17.8 + 0.17 * (kg - 60.0) - 0.03 * (cm - 165.0) + 22.0 * (fat - 0.18)
		o.hips = 32.2 + 0.20 * (kg - 60.0) - 0.01 * (cm - 165.0) + 8.0 * (fat - 0.18)
		o.hips_depth = 21.6 + 0.22 * (kg - 60.0) - 0.09 * (cm - 165.0) + 6.0 * (fat - 0.18)
		o.top = 54.6 + 0.56 * (kg - 60.0) - 0.24 * (cm - 165.0)
		o.wrist = 15.9 + 0.054 * (kg - 60.0) + 0.023 * (cm - 165.0)
		o.ankle = 21.0 + 0.124 * (kg - 60.0) - 0.024 * (cm - 165.0)
		o.arm = 26.6 - 0.110 * (cm - 165.0) + 0.250 * (kg - 60.0) + 1.0 * extra
		o.forearm = 23.9 - 0.030 * (cm - 165.0) + 0.140 * (kg - 60.0) + 0.6 * extra
		o.thigh = 54.6 - 0.180 * (cm - 165.0) + 0.460 * (kg - 60.0) + 0.6 * extra
		o.calf = 33.0 - 0.070 * (cm - 165.0) + 0.230 * (kg - 60.0)
		# A coluna do pescoço delas tem uns três quartos da largura do rosto (`NAPE` acerta o resto, da mandíbula ao trapézio).
		o.neck = 9.6 + 0.042 * (kg - 60.0) + 0.25 * extra
	else:
		o.shoulder = 49.3 - 0.050 * (cm - 178.0) + 0.200 * (kg - 78.0) + 1.5 * extra
		o.chest = 36.0 - 0.03 * (cm - 178.0) + 0.15 * (kg - 78.0) + 1.1 * extra
		o.chest_depth = 24.0 - 0.03 * (cm - 178.0) + 0.14 * (kg - 78.0) + 0.5 * extra
		o.waist = 30.0 - 0.05 * (cm - 178.0) + 0.17 * (kg - 78.0) + 26.0 * (fat - 0.12)
		o.waist_depth = 20.3 - 0.04 * (cm - 178.0) + 0.16 * (kg - 78.0) + 28.0 * (fat - 0.12)
		o.hips = 35.6 + 0.02 * (cm - 178.0) + 0.135 * (kg - 78.0)
		o.arm = 32.4 - 0.115 * (cm - 178.0) + 0.200 * (kg - 78.0) + 2.3 * extra
		o.forearm = 28.6 - 0.032 * (cm - 178.0) + 0.122 * (kg - 78.0) + 1.0 * extra
		o.thigh = 56.4 - 0.180 * (cm - 178.0) + 0.360 * (kg - 78.0) + 1.0 * extra
		o.calf = 37.2 - 0.066 * (cm - 178.0) + 0.170 * (kg - 78.0)
		o.neck = 12.9 + 0.045 * (kg - 78.0) + 0.5 * extra + 0.7 * (clampf(float(f.get("trap", 0.35)), 0.0, 1.0) - 0.35)
	# A ficha, o editor e a foto mudam a medida em volta do porte.
	for row: Array in TRAITS:
		if o.has(row[0]):
			o[row[0]] = float(o[row[0]]) * _trait(r, a, row)
	# Um braço comprido já afina na conta pelo peso e pela altura. Quando
	# a ficha também afina os dois segmentos, a mão passa a parecer maior
	# que o antebraço. Usar a massa magra como segunda medida em atletas
	# gerados depois do ajuste de volume. Respeitar fotos e edições.
	if not a.has("medida") and not f.has("real_key") and not f.has(VisualIdentity.BORN):
		var lean_mass := kg * (1.0 - fat)
		var scale := sqrt(lean_mass / (48.0 if fem else 69.0) * (165.0 if fem else 178.0) / cm)
		var biceps := (26.8 if fem else 34.3) * scale
		var forearm := (23.6 if fem else 28.5) * scale
		# A referência de massa também acompanha o braço do atleta. Uma
		# referência fixa anulava a variação na metade mais leve do elenco.
		if a.has("form"):
			var upper := clampf(float(a.upper)-1.,-.14,.14)
			biceps *= 1. + .45 * upper
			forearm *= 1. + .20 * upper + .17 * (float(a.forearms)-1.)
		if not r.body_edits.has("upper"):
			o.arm += clampf((biceps - float(o.arm)) * .82, 0., 2.5)
		if not r.body_edits.has("forearms"):
			o.forearm += clampf((forearm - float(o.forearm)) * .76, 0., 1.65)
	# O volume sai das seções (`bulk`). A diferença para os quilos da ficha engrossa ou afina o corpo por igual: no peso leve
	# a reta das medidas deixava o atleta até 9% mais pesado que a balança.
	var want := 1000.0 * kg / HumanFit.density(fat)
	var solid := float((BULK_W if fem else BULK_M)[0]) * pow(cm, 3)
	var trim := 1.0
	var thin := {}
	for turn in 5:
		for key: String in o:
			thin[key] = float(o[key]) * lerpf(1.0, trim, float(TRIM.get(key, 1.0)))
		trim = clampf(trim * pow(clampf((want - solid) / (bulk(thin, cm, fem) - solid), 0.5, 2.0), 0.6), 0.90, 1.07)
	for key: String in o:
		o[key] = float(o[key]) * lerpf(1.0, trim, float(TRIM.get(key, 1.0)))
	# As réguas do criador vêm depois do peso: engrossar o braço não emagrece a coxa.
	if f.has("regua"):
		for key: String in o:
			o[key] = float(o[key]) * Sculpt.girth(f, key)
	return o


## Quanto cada medida acompanha o peso; osso não emagrece.
const TRIM := {"shoulder": 0.35, "chest": 0.6, "neck": 0.5, "wrist": 0.2, "ankle": 0.3}
## Peso de cada seção no volume, tirado de 214 corpos montados (desvio de 1,5%; conta em docs/IMAGEM_PC.md): o que não muda
## com a medida, peito, cintura, quadril, braço, coxa, panturrilha e antebraço.
const BULK_M := [0.00165, 0.10134, 0.11699, 0.04180, 0.03628, 0.01104, 0.04339, 0.02883]
const BULK_W := [0.00135, 0.08995, 0.15444, 0.04500, 0.01672, 0.01796, 0.04388, 0.03588]


## Volume do corpo em cm³ pelas medidas dele.
static func bulk(o: Dictionary, cm: float, fem: bool) -> float:
	var k: Array = BULK_W if fem else BULK_M
	return k[0] * pow(cm, 3) + cm * (k[1] * o.chest * o.chest_depth + k[2] * o.waist * o.waist_depth
			+ k[3] * o.hips * (o.hips_depth if fem else o.hips) + k[4] * o.arm * o.arm
			+ k[5] * (o.top * o.top if fem else o.thigh * o.thigh) + k[6] * o.calf * o.calf + k[7] * o.forearm * o.forearm)


## Medida, eixo da ficha, coluna da foto, quanto a ficha pesa, menor e maior desvio.
const TRAITS := [
	["shoulder", "shoulders", "shoulder", 0.75, 0.94, 1.07], ["chest", "ribs", "chest", 0.65, 0.93, 1.08],
	["waist", "waist", "waist", 0.75, 0.90, 1.10], ["hips", "hips", "hips", 0.65, 0.93, 1.07],
	["arm", "upper", "arm", 0.70, 0.90, 1.12], ["forearm", "forearms", "forearm", 0.65, 0.92, 1.10],
	["thigh", "lower", "thigh", 0.65, 0.91, 1.09], ["calf", "calves", "calf", 0.65, 0.90, 1.10],
	["neck", "neck_width", "neck", 0.70, 0.92, 1.10], ["waist_depth", "abdomen", "waist", 0.60, 0.90, 1.12],
	["chest_depth", "chest", "chest", 0.60, 0.94, 1.08], ["hips_depth", "hamstrings", "hips", 0.40, 0.93, 1.09],
	["top", "lower", "thigh", 0.60, 0.91, 1.09], ["wrist", "wrists", "forearm", 0.30, 0.94, 1.07], ["ankle", "ankles", "calf", 0.30, 0.94, 1.07],
]


static func _trait(r: Rig2D, a: Dictionary, row: Array) -> float:
	var k := 1.0 + float(row[3]) * (float(a.get(row[1], 1.0)) - 1.0)
	if a.has("medida"):
		k *= exp(0.7 * AthleteAnatomy.measured(r.face, row[2]))
	var free := 1.8 if r.body_edits.has(row[1]) else 1.0
	return clampf(k, 1.0 - (1.0 - float(row[4])) * free, 1.0 + (float(row[5]) - 1.0) * free)


## Centímetros de gente por unidade do esqueleto da luta: a altura da ficha pelo corpo pronto, da sola ao crânio. A
## cabeça do desenho é maior que a da malha; contando com ela o corpo saía 3,4% mais largo e 10% mais pesado.
static func centimeters(r: Rig2D) -> float:
	return clampf(float(r.face.get("stature_cm", 178.0)), 145.0, 215.0) / (r.thigh_length + r.shin_length + r.torso_length + float(AthleteAnatomy.CROWN[1 if r.fem else 0]))


## Centímetros por unidade da malha ainda solta. Não depende de `height_k`: o estúdio monta o corpo com ela em 1 e a cabeça
## saía de outro tamanho na ficha e na luta.
static func _per_unit(r: Rig2D, d: HumanData, p: PackedVector3Array, j: PackedVector3Array) -> float:
	return centimeters(r) * Human3D.scale_of(r, d, p, j) / r.height_k


## Quilos do corpo montado (`p` na escala da luta com altura `h`), pelo volume da malha e pela gordura.
static func kilos(r: Rig2D, d: HumanData, p: PackedVector3Array, h: float) -> float:
	return HumanFit.volume(d, p) * pow(centimeters(r) / h, 3) / 1000.0 * HumanFit.density(AthleteAnatomy.fight_fat(r.face))


## Do queixo ao alto do crânio, em centímetros: média e quanto cada um pode fugir dela (adultos do ANSUR II).
const HEAD_CM := [[23.2, 1.5], [21.8, 1.4]]


## Quem não tem rosto medido em foto sai com a cabeça de gente. O rosto desenhado só guarda proporções, e um rosto
## comprido virava uma cabeça de 26 cm num corpo de 1,68 m. Estica ou encurta do queixo para cima; o pescoço não muda.
static func fit_head(r: Rig2D, d: HumanData, p: PackedVector3Array, j: PackedVector3Array) -> void:
	var span := HumanPortrait.spans(d, p)
	var tall := span.y + span.z
	var cm := tall * _per_unit(r, d, p, j)
	var norm: Array = HEAD_CM[1 if r.fem else 0]
	# Gente alta tem a cabeça só um pouco maior.
	var mid := float(norm[0]) + 0.035 * (float(r.face.get("stature_cm", 178.0)) - (165.0 if r.fem else 177.0))
	var goal := mid + clampf((cm - mid) * 0.55, -float(norm[1]), float(norm[1]))
	var k := clampf(goal / maxf(1.0, cm), 0.82, 1.15)
	var chin := span.x - span.y
	for list: PackedVector3Array in [p, j]:
		for i in list.size():
			if list[i].y > chin:
				list[i].y = chin + (list[i].y - chin) * k


static var _skull := PackedFloat32Array()
static var _dome := PackedFloat32Array()
static var _ear := PackedByteArray()
static var _neck_part := PackedFloat32Array()
static var _nape := PackedInt32Array()
static var _skull_lock := Mutex.new()


## Quanto cada ponto do molde acompanha a cabeça (1 acima da mandíbula, 0 no meio do pescoço) e quanto é caixa do crânio.
static func _ready_skull(d: HumanData) -> void:
	_skull_lock.lock()
	if _skull.is_empty():
		var full := PackedFloat32Array()
		var dome := PackedFloat32Array()
		var ear := PackedByteArray()
		var nape := PackedFloat32Array()
		nape.resize(d.pos.size())
		full.resize(d.pos.size())
		dome.resize(d.pos.size())
		ear.resize(d.pos.size())
		for i in d.pos.size():
			var q := d.pos[i]
			if q.y > 4.7 and q.y < 7.3 and absf(q.z) < 1.75:
				# Da borda da mandíbula para dentro, e atrás do ramo dela até embaixo da orelha.
				var edge := 6.20 + 0.58 * (1.25 - clampf(q.x, 0.36, 1.25)) + 0.16 * clampf(0.36 - q.x, 0.0, 1.0)
				nape[i] = (1.0 - smoothstep(edge - 0.16, edge + 0.04, q.y)) * (1.0 - smoothstep(1.12, 1.70, absf(q.z)))
			if q.y < 5.6 or absf(q.z) > 1.4:
				continue
			full[i] = head_part(q)
			dome[i] = smoothstep(7.22, 7.86, q.y) * smoothstep(1.24, 0.60, q.x)
			if absf(q.z) > 0.5 and Vector2((q.x - 0.47 + 0.10 * (q.y - 7.1)) / 0.25, (q.y - 7.10) / 0.37).length() < 1.25:
				ear[i] = 1
		var edges := {}
		for key: String in ["head", "body"]:
			var t: PackedInt32Array = d.tris[key]
			for i in range(0, t.size(), 3):
				for n in 3:
					var x: int = d.rpos[t[i + n]]
					var y: int = d.rpos[t[i + (n + 1) % 3]]
					if x < y and nape[x] > 0.35 and nape[y] > 0.35 and ear[x] == 0 and d.pos[x].z > 0.2:
						edges[Vector2i(x, y)] = true
		for e: Vector2i in edges:
			_nape.append_array([e.x, e.y])
		_neck_part = nape
		_ear = ear
		_dome = dome
		_skull = full
	_skull_lock.unlock()


## Largura do pescoço de frente, em partes da medida da ficha (`goal().neck`), a cada altura em centímetros abaixo do queixo.
## Medida nos retratos: a coluna desce reta uns 2 cm e só então abre no trapézio.
const NAPE := [[4.5, 0.975], [2.0, 0.955], [0.0, 0.955], [-1.6, 1.0], [-3.0, 1.19], [-4.4, 1.64], [-6.6, 9.0]]


## O trapézio do molde subia até a mandíbula, e a lutadora ficava com o pescoço da largura do rosto.
static func _slim_neck(r: Rig2D, d: HumanData, p: PackedVector3Array, chin: float, per: float) -> void:
	var half := 0.5 * float(goal(r).neck) / per
	var wide := PackedFloat32Array()
	wide.resize(NAPE.size())
	for e in range(0, _nape.size(), 2):
		var v := p[_nape[e]]
		var q := p[_nape[e + 1]]
		for i in NAPE.size() - 1:
			var y := chin + float(NAPE[i][0]) / per
			if (v.y < y) != (q.y < y):
				wide[i] = maxf(wide[i], absf(lerpf(v.z, q.z, (y - v.y) / (q.y - v.y))))
	var fix := []
	for i in NAPE.size():
		fix.append([chin + float(NAPE[i][0]) / per, clampf(half * float(NAPE[i][1]) / maxf(0.01, wide[i]), 0.60, 1.0) if wide[i] > 0.01 else 1.0])
	for i in p.size():
		var w := _neck_part[i]
		if w <= 0.0:
			continue
		var y := p[i].y
		if y <= float(fix[-1][0]):
			continue
		var k := float(fix[0][1])
		for n in range(1, fix.size()):
			if y > float(fix[n][0]):
				k = lerpf(float(fix[n][1]), float(fix[n - 1][1]), smoothstep(float(fix[n][0]), float(fix[n - 1][0]), y)) if y < float(fix[n - 1][0]) else k
				break
		p[i].z *= lerpf(1.0, k, w)


static func head_part(q: Vector3) -> float:
	# A linha vai do queixo ao lóbulo e segue até a base do crânio atrás.
	var line := 6.20 + 0.58 * (1.25 - clampf(q.x, -0.05, 1.25))
	return smoothstep(line - 0.52, line + 0.02, q.y)


## Com o retrato, a cabeça da lutadora saía com 20 cm do queixo ao alto e 12 de maçã a maçã, e o crânio mais estreito que o
## rosto: um corpo de fisiculturista com cabeça de menina. As mulheres medidas no ANSUR II têm 21,7, 13,4 e 14,8 cm. Cresce
## por igual, sem mudar o rosto do retrato, e o crânio abre até a proporção de gente.
static func full_head(r: Rig2D, d: HumanData, p: PackedVector3Array, j: PackedVector3Array) -> void:
	if not r.fem:
		return
	_ready_skull(d)
	var span := HumanPortrait.spans(d, p)
	var per := _per_unit(r, d, p, j)
	var cm := (span.y + span.z) * per
	var tall := clampf(float(r.face.get("stature_cm", 165.0)), 145.0, 200.0) - 165.0
	var goal := 21.5 + 0.035 * tall + clampf((cm - 20.4 - 0.030 * tall) * 0.7, -1.1, 1.1)
	var k := clampf(goal / maxf(1.0, cm), 0.97, 1.13) - 1.0
	var at: Vector3 = j[d.joint_id["head"]]
	var cheek := 0.0
	var skull := 0.0
	for i in p.size():
		var w := _skull[i]
		if w <= 0.0:
			continue
		if _ear[i] == 0:
			var high := p[i].y - span.x
			if high > -0.40 and high < -0.10:
				cheek = maxf(cheek, absf(p[i].z))
			elif high > 0.20 and high < 0.75:
				skull = maxf(skull, absf(p[i].z))
		p[i] += (p[i] - at) * k * w
	for i in j.size():
		j[i] += (j[i] - at) * k * head_part(d.joints[i])
	span = HumanPortrait.spans(d, p)
	_slim_neck(r, d, p, span.x - span.y, per)
	var widen := clampf(cheek * 1.085 / maxf(0.1, skull), 1.0, 1.24) - 1.0
	if widen > 0.002:
		for i in p.size():
			if _dome[i] > 0.0:
				p[i].z *= 1.0 + widen * _dome[i]


## Cabeça maior ou menor, da nuca para cima, com o pescoço acompanhando na emenda.
static func resize_head(d: HumanData, p: PackedVector3Array, j: PackedVector3Array, k: float) -> void:
	if is_equal_approx(k, 1.0):
		return
	_prepare(d)
	var at: Vector3 = j[d.joint_id["head"]]
	var ids := _ids[HEAD]
	var w := _w[HEAD]
	for n in ids.size():
		p[ids[n]] += (p[ids[n]] - at) * ((k - 1.0) * w[n])
	for name: String in d.joint_id:
		if name.trim_prefix("l-").trim_prefix("r-") in ["head-2", "jaw", "mouth", "eye"]:
			j[d.joint_id[name]] += (j[d.joint_id[name]] - at) * (k - 1.0)


# --- Malha -------------------------------------------------------------------------------------

static func _group_of(b: int) -> int:
	if b in [Human3D.B_HEAD, Human3D.B_EYE, Human3D.B_EYE + 1]:
		return HEAD
	for s in 2:
		if b in [Human3D.side_bone(s, 0), Human3D.B_UTW + s]:
			return ARM + s * 3
		if b in [Human3D.side_bone(s, 1), Human3D.B_FTW + s]:
			return ARM + s * 3 + 1
		if b == Human3D.B_HAND + s or (b >= Human3D.B_FING + s * 15 and b < Human3D.B_FING + s * 15 + 15):
			return ARM + s * 3 + 2
		if b == Human3D.side_bone(s, 2):
			return LEG + s * 3
		if b == Human3D.side_bone(s, 3):
			return LEG + s * 3 + 1
		if b in [Human3D.side_bone(s, 4), Human3D.B_BALL + s]:
			return LEG + s * 3 + 2
	return TRUNK


## Peso de cada grupo de ossos em cada vértice, uma vez só.
static func _prepare(d: HumanData) -> void:
	_lock.lock()
	if _ids.is_empty():
		var ids: Array[PackedInt32Array] = []
		var w: Array[PackedFloat32Array] = []
		var of := PackedInt32Array()
		for b in d.info.bones.size():
			of.append(_group_of(b))
		var sums: Array[PackedFloat32Array] = []
		for g in GROUPS:
			var row := PackedFloat32Array()
			row.resize(d.pos.size())
			sums.append(row)
		var total := PackedFloat32Array()
		total.resize(d.pos.size())
		for i in d.pos.size():
			for k in 4:
				var x := d.weights[i * 4 + k]
				if x > 0.0:
					sums[of[d.bones[i * 4 + k]]][i] += x
					total[i] += x
		for g in GROUPS:
			var list := PackedInt32Array()
			var part := PackedFloat32Array()
			for i in d.pos.size():
				if sums[g][i] > 0.0:
					list.append(i)
					part.append(sums[g][i] / total[i])
			ids.append(list)
			w.append(part)
		_w = w
		_find_bands(d, sums, total)
		_find_paws(d, sums, total)
		_ids = ids
	_lock.unlock()


## Vértices de cada faixa medida e, nos membros, o peso de cada um pela volta que ele cobre.
static func _find_bands(d: HumanData, sums: Array[PackedFloat32Array], total: PackedFloat32Array) -> void:
	var used := {}
	for part: String in ["body", "head"]:
		for q in d.tris[part]:
			used[d.rpos[q]] = true
	var hip: Vector3 = d.joints[d.joint_id["l-upper-leg"]]
	var neck: Vector3 = d.joints[d.joint_id["neck"]]
	var head: Vector3 = d.joints[d.joint_id["head"]]
	var span := neck.y - hip.y
	var trunk := {}
	for v: int in used:
		var limb := 0.0
		for g in range(ARM, ARM + 6):
			limb += sums[g][v]
		if limb < 0.12 * total[v]:
			trunk[v] = true
	for row: Array in [["chest", 0.57, 0.045], ["rib", 0.45, 0.03], ["waist", 0.31, 0.03], ["groin", 0.16, 0.03], ["hips", -0.06, 0.04]]:
		var ids := PackedInt32Array()
		for v: int in trunk:
			if absf((d.pos[v].y - hip.y) / span - float(row[1])) < float(row[2]):
				ids.append(v)
		_bands[row[0]] = ids
	var high := neck.y + 0.10 * (head.y - neck.y) + 0.08
	var nape := PackedInt32Array()
	for v: int in trunk:
		if absf(d.pos[v].y - high) < 0.09 and absf(d.pos[v].z) < 0.95 and sums[HEAD][v] < 0.5 * total[v]:
			nape.append(v)
	_bands["neck"] = nape
	for row: Array in [["arm", "l-shoulder", "l-elbow", 0.52, ARM], ["forearm", "l-elbow", "l-hand", 0.31, ARM + 1], ["thigh", "l-upper-leg", "l-knee", 0.40, LEG], ["calf", "l-knee", "l-ankle", 0.30, LEG + 1], ["cap", "l-shoulder", "l-elbow", 0.20, ARM],
			["top", "l-upper-leg", "l-knee", 0.27, LEG], ["wrist", "l-elbow", "l-hand", 0.94, ARM + 1], ["ankle", "l-knee", "l-ankle", 0.86, LEG + 1]]:
		var a: Vector3 = d.joints[d.joint_id[row[1]]]
		var c: Vector3 = d.joints[d.joint_id[row[2]]]
		var axis := (c - a).normalized()
		var ids := PackedInt32Array()
		var mid := Vector3.ZERO
		for v: int in used:
			if sums[row[4]][v] < 0.45 * total[v]:
				continue
			var t := (d.pos[v] - a).dot(axis) / a.distance_to(c)
			if absf(t - float(row[3])) < (0.25 if row[0] == "cap" else 0.05):
				ids.append(v)
				mid += d.pos[v]
		_bands[row[0]] = ids
		mid /= maxf(1.0, ids.size())
		var u := axis.cross(Vector3.RIGHT).normalized()
		var bins := PackedInt32Array()
		var count := {}
		for v in ids:
			var off := d.pos[v] - mid
			var n := int(floorf((atan2(off.dot(u.cross(axis)), off.dot(u)) / TAU + 0.5) * 15.99))
			bins.append(n)
			count[n] = int(count.get(n, 0)) + 1
		var share := PackedFloat32Array()
		for n in bins:
			share.append(1.0 / (float(count[n]) * count.size()))
		_share[row[0]] = share


## Pele da palma, na altura dos nós e sem o polegar, e pele do pé, dos dois lados.
static func _find_paws(d: HumanData, sums: Array[PackedFloat32Array], total: PackedFloat32Array) -> void:
	var wrist: Vector3 = d.joints[d.joint_id["l-hand"]]
	var knot: Vector3 = d.joints[d.joint_id["l-finger-3-1"]]
	var along := wrist.direction_to(knot)
	var seen := {}
	for q in d.tris["body"]:
		var v := d.rpos[q]
		if seen.has(v):
			continue
		seen[v] = true
		var s := 0 if d.pos[v].z > 0.0 else 1
		if sums[LEG + s * 3 + 2][v] > 0.5 * total[v]:
			_sole.append(v)
		elif sums[ARM + s * 3 + 2][v] > 0.5 * total[v]:
			var at := Vector3(d.pos[v].x, d.pos[v].y, absf(d.pos[v].z)) - wrist
			if absf(at.dot(along) - wrist.distance_to(knot)) > 0.13:
				continue
			var thumb := 0.0
			for k in 4:
				var bone := d.bones[v * 4 + k] - Human3D.B_FING - s * 15
				if bone >= 0 and bone < 3:
					thumb += d.weights[v * 4 + k]
			if thumb < 0.1:
				_palm.append(v)


## Curva suave por marcos [posição, valor] em ordem crescente, sem passar dos valores dados (Hermite com a
## inclinação limitada). Fora dos marcos fica no valor da ponta.
static func _table(rows: Array, lo: float, hi: float) -> PackedFloat32Array:
	var n := rows.size()
	var slope := PackedFloat32Array()
	slope.resize(n)
	for i in range(1, n - 1):
		var a := (float(rows[i][1]) - float(rows[i - 1][1])) / (float(rows[i][0]) - float(rows[i - 1][0]))
		var b := (float(rows[i + 1][1]) - float(rows[i][1])) / (float(rows[i + 1][0]) - float(rows[i][0]))
		slope[i] = 2.0 * a * b / (a + b) if a * b > 0.0 else 0.0
	var out := PackedFloat32Array()
	var at := 0
	for s in SAMPLES + 1:
		var x := lerpf(lo, hi, float(s) / SAMPLES)
		while at < n - 2 and x > float(rows[at + 1][0]):
			at += 1
		var x0 := float(rows[at][0])
		var h := float(rows[at + 1][0]) - x0
		var t := clampf((x - x0) / h, 0.0, 1.0)
		var u := 1.0 - t
		out.append(float(rows[at][1]) * (1.0 + 2.0 * t) * u * u + float(rows[at + 1][1]) * t * t * (3.0 - 2.0 * t)
				+ h * t * u * (slope[at] * u - slope[at + 1] * t))
	return out


static func _at(table: PackedFloat32Array, t: float) -> float:
	var x := clampf(t, 0.0, 0.99999) * SAMPLES
	var i := int(x)
	return lerpf(table[i], table[i + 1], x - i)


## Uma montagem: curvas do tronco e dos membros para um conjunto de escalas `k`.
class Build:
	var j: PackedVector3Array
	var id: Dictionary
	var k: Dictionary
	var lo := 0.0
	var hi := 0.0
	var hip := Vector3.ZERO
	var neck := Vector3.ZERO
	var tall := 1.0
	var wide: PackedFloat32Array
	var deep: PackedFloat32Array
	var mid: PackedFloat32Array
	var shift := Vector3.ZERO
	# Quanto o pescoço cresce, em dm, entre a base dele e a do crânio.
	var rise := 0.0
	# A barriga da régua cresce para a frente: o meio do tronco anda esta parte do caminho até as costas.
	var belly := 0.0
	var nape := 0.0
	# Mão e pé: o que leva o do molde ao tamanho de gente, no comprimento e na largura de cada um.
	var paw: Array[Basis] = [Basis(), Basis(), Basis(), Basis()]
	# Por lado: [ombro, cotovelo, punho, quadril, joelho, tornozelo] antes e depois.
	var old := []
	var now := []
	var girth := []

	func trunk(q: Vector3) -> Vector3:
		var t := (q.y - lo) / (hi - lo)
		var c := HumanFrame._at(mid, t)
		var up := clampf(q.y, hip.y, neck.y)
		var high := q.y + (up - hip.y) * (tall - 1.0)
		if rise != 0.0:
			high += rise * smoothstep(neck.y - 0.12, nape, q.y)
		return Vector3(c + (q.x - c) * HumanFrame._at(deep, t), high, q.z * HumanFrame._at(wide, t))


## Leva `p` e `j` (em dm) ao porte do atleta.
static func fit(r: Rig2D, d: HumanData, p: PackedVector3Array, j: PackedVector3Array) -> void:
	_prepare(d)
	var want := goal(r)
	var low := _floor(d, p)
	var neck := j[d.joint_id.neck]
	# Decímetros do molde por unidade do esqueleto da luta e por centímetro do atleta.
	var per := (neck.y - low) / (r.thigh_length + r.shin_length + r.torso_length)
	var dm := per / centimeters(r)
	var k := {"shoulder": 1.0, "chest": 1.0, "chest_depth": 1.0, "waist": 1.0, "waist_depth": 1.0, "hips": 1.0, "hips_depth": 1.0, "rib": 1.0, "rib_depth": 1.0, "groin": 1.0, "groin_depth": 1.0, "arm": 1.0, "cap": 1.0, "forearm": 1.0, "thigh": 1.0, "calf": 1.0, "neck": 1.0}
	if r.fem:
		k.merge({"top": 1.0, "wrist": 1.0, "ankle": 1.0})
	var b := _build(r, d, p, j, k, per, low)
	# No corpo seco a cintura é um ponto entre a bacia e a costela e o resto acompanha a escultura. Com
	# barriga, a largura entre o quadril e o peito é que manda, senão a costela e o quadril marcavam dois pneus.
	var round_ := smoothstep(0.17, 0.32, AthleteAnatomy.fight_fat(r.face))
	var least := 0.5 if r.face.has("regua") else 0.72
	var most := 2.0 if r.face.has("regua") else 1.45
	var bare := {}
	for turn in 4:
		var got := _measure(d, p, b)
		if turn == 0:
			bare = got
		for key: String in k:
			if got.has(key) and want.has(key):
				var ratio := float(want[key]) * dm / maxf(0.01, float(got[key]))
				k[key] = clampf(float(k[key]) * pow(ratio, 0.9), least, most)
		k.cap = lerpf(float(k.shoulder), float(k.arm), 0.65)
		if not r.fem:
			k.hips_depth = lerpf(float(k.hips), float(k.waist_depth), 0.35) * Sculpt.girth(r.face, "hips_depth")
		for row: Array in [["groin", "hips", "waist", 0.62, 0.72], ["rib", "waist", "chest", 0.36, 0.42]]:
			for side: String in ["", "_depth"]:
				var low_k := float(k[row[1] + side])
				var top_k := float(k[row[2] + side])
				var filled := lerpf(low_k * float(bare[row[1] + side]), top_k * float(bare[row[2] + side]), row[4]) / maxf(0.01, float(bare[row[0] + side]))
				k[row[0] + side] = lerpf(lerpf(low_k, top_k, row[3]), filled, round_)
		b = _build(r, d, p, j, k, per, low)
	_move(d, p, b)
	_joints(d, j, b)
	if round_ > 0.0:
		_belly(d, p, j, round_)


const ROWS := 34
const COLS := 36

## A barriga grande do molde fecha em bico no umbigo e dobra no flanco. Aqui o tronco vira um mapa de raio
## por altura e ângulo e o contorno passa a seguir a média larga desse mapa: fica o volume, sem o bico.
static func _belly(d: HumanData, p: PackedVector3Array, j: PackedVector3Array, amount: float) -> void:
	var hip := (j[d.joint_id["l-upper-leg"]] + j[d.joint_id["r-upper-leg"]]) * 0.5
	var span := j[d.joint_id["neck"]].y - hip.y
	var lo := hip.y - 0.16 * span
	var high := 0.90 * span
	var skin := {}
	for part: String in ["body", "head"]:
		for q in d.tris[part]:
			skin[d.rpos[q]] = true
	var ids := _ids[TRUNK]
	var w := _w[TRUNK]
	# Meio do tronco de perfil em cada altura.
	var front := PackedFloat32Array()
	var back := PackedFloat32Array()
	front.resize(ROWS)
	back.resize(ROWS)
	front.fill(-INF)
	back.fill(INF)
	for n in ids.size():
		var q := p[ids[n]]
		if w[n] > 0.75 and skin.has(ids[n]) and absf(q.z) < 0.6:
			var row := int((q.y - lo) / high * ROWS)
			for near in range(maxi(0, row - 2), mini(ROWS - 1, row + 2) + 1):
				front[near] = maxf(front[near], q.x)
				back[near] = minf(back[near], q.x)
	var mid := PackedFloat32Array()
	for row in ROWS:
		mid.append((front[row] + back[row]) * 0.5 if front[row] > back[row] else (mid[row - 1] if row > 0 else hip.x))
	mid = _soften(mid, 1, ROWS, 8, false)
	var spot := func(q: Vector3) -> Array:
		var y := clampf((q.y - lo) / high * ROWS - 0.5, 0.0, ROWS - 1.001)
		var off := Vector2(q.x - lerpf(mid[int(y)], mid[int(y) + 1], fposmod(y, 1.0)), q.z)
		return [y, fposmod(off.angle() / TAU * COLS, COLS), off]
	var sum := PackedFloat32Array()
	var count := PackedFloat32Array()
	sum.resize(ROWS * COLS)
	count.resize(ROWS * COLS)
	var at := []
	for n in ids.size():
		var q := p[ids[n]]
		var here: Array = spot.call(q)
		at.append(here)
		if w[n] >= 0.6 and skin.has(ids[n]) and q.y > lo and q.y < lo + high:
			_drop(sum, here, (here[2] as Vector2).length())
			_drop(count, here, 1.0)
	sum = _soften(_soften(sum, COLS, ROWS, 26, false), COLS, ROWS, 14, true)
	var many := _soften(_soften(count, COLS, ROWS, 26, false), COLS, ROWS, 14, true)
	var soft := PackedFloat32Array()
	for i in sum.size():
		soft.append(sum[i] / maxf(0.0001, many[i]))
	# A roupa acompanha o tanto que a pele andou no mesmo ponto.
	var gone := PackedFloat32Array()
	gone.resize(ROWS * COLS)
	for turn in 2:
		if turn == 1:
			gone = _soften(_soften(gone, COLS, ROWS, 3, false), COLS, ROWS, 3, true)
			count = _soften(_soften(count, COLS, ROWS, 3, false), COLS, ROWS, 3, true)
			for i in gone.size():
				gone[i] /= maxf(0.0001, count[i])
		for n in ids.size():
			var bare := skin.has(ids[n])
			if bare != (turn == 0):
				continue
			var here: Array = at[n]
			var off: Vector2 = here[2]
			var gap := _pick(soft, here) - off.length() if bare else _pick(gone, here)
			if bare and w[n] >= 0.6 and p[ids[n]].y > lo and p[ids[n]].y < lo + high:
				_drop(gone, here, gap)
			var t := (p[ids[n]].y - hip.y) / span
			# Atrás, embaixo, é o glúteo: esse volume fica como está.
			var seat := smoothstep(0.1, 0.7, -off.normalized().x) * (1.0 - smoothstep(0.16, 0.34, t))
			gap *= 0.9 * amount * w[n] * smoothstep(-0.10, 0.08, t) * (1.0 - smoothstep(0.44, 0.66, t)) * (1.0 - seat)
			var way := off.normalized() * gap
			p[ids[n]] += Vector3(way.x, 0.0, way.y)


static func _drop(map: PackedFloat32Array, here: Array, value: float) -> void:
	var y := int(here[0])
	var x := int(here[1])
	var v := fposmod(here[0], 1.0)
	var u := fposmod(here[1], 1.0)
	map[y * COLS + x % COLS] += value * (1.0 - v) * (1.0 - u)
	map[y * COLS + (x + 1) % COLS] += value * (1.0 - v) * u
	map[(y + 1) * COLS + x % COLS] += value * v * (1.0 - u)
	map[(y + 1) * COLS + (x + 1) % COLS] += value * v * u


static func _pick(map: PackedFloat32Array, here: Array) -> float:
	var y := int(here[0])
	var x := int(here[1])
	var v := fposmod(here[0], 1.0)
	var u := fposmod(here[1], 1.0)
	return lerpf(lerpf(map[y * COLS + x % COLS], map[y * COLS + (x + 1) % COLS], u),
			lerpf(map[(y + 1) * COLS + x % COLS], map[(y + 1) * COLS + (x + 1) % COLS], u), v)


## Média [1 2 1] repetida, em volta (`ring`) ou na altura.
static func _soften(map: PackedFloat32Array, cols: int, rows: int, times: int, ring: bool) -> PackedFloat32Array:
	var out := map.duplicate()
	for pass_id in times:
		var before := out.duplicate()
		for row in rows:
			for col in cols:
				var a := row * cols + posmod(col - 1, cols) if ring else maxi(0, row - 1) * cols + col
				var c := row * cols + (col + 1) % cols if ring else mini(rows - 1, row + 1) * cols + col
				out[row * cols + col] = (before[a] + before[row * cols + col] * 2.0 + before[c]) * 0.25
	return out


static func _floor(d: HumanData, p: PackedVector3Array) -> float:
	var low := INF
	var t: PackedInt32Array = d.tris["body"]
	for i in range(0, t.size(), 7):
		low = minf(low, p[d.rpos[t[i]]].y)
	return low


## Seções intermediárias da musculatura. Variam o ventre, a inserção e a
## transição para o tendão ao longo do mesmo osso. O ajuste em quatro passos
## mede o contorno já com estas curvas e preserva as medidas de cada faixa.
static func _contour(a: Dictionary, k: Dictionary, elbow: float, knee: float) -> Array:
	var cap := float(k.cap) * (1. + .29 * (float(a.delts)-1.))
	var brachial := .55 - .65 * float(a.bicep_peak)
	var upper := float(k.arm) * (1. + .17 * (float(a.biceps)-1.))
	var fore := float(k.forearm)
	var wrist := .27 * (float(a.wrists)-1.)
	var ankle := .27 * (float(a.ankles)-1.)
	var posterior := .14 * (float(a.hamstrings)-1.)
	var quad := .22 * (float(a.quads)-1.)
	var soleus := .34 - .82 * float(a.calf_height)
	var thigh := float(k.thigh)
	var calf := float(k.calf)
	if k.has("top"):
		# Mulher: o alto da coxa, o punho e o tornozelo têm medida própria.
		var top := float(k.top)
		var cuff := float(k.wrist)
		var shank := float(k.ankle)
		return [
			_table([[-.10,k.cap],[.15,cap],[.34,lerpf(cap,upper,.53)],[brachial,upper],
				[.76,lerpf(elbow,upper,.67)*(1.+.13*(float(a.triceps)-1.))],[1.,elbow]],-.25,1.15),
			_table([[.0,elbow],[.26,fore],[.49,lerpf(cuff,fore,.84)],[.76,lerpf(cuff,fore,.38)],[.94,cuff]],-.25,1.15),
			_table([[-.05,lerpf(k.hips,top,.70)],[.17,top*(1.+posterior)],[.32,thigh],
				[.63,lerpf(knee,thigh,.72)*(1.+quad)],[.84,lerpf(knee,thigh,.30)],[.98,knee]],-.25,1.15),
			_table([[.0,knee],[.16,lerpf(knee,calf,.72)],[soleus,calf],
				[.62,lerpf(shank,calf,.50+.76*float(a.calf_height))],[.86,shank],[1.,shank]],-.25,1.15),
		]
	return [
		_table([[-.10,k.cap],[.15,cap],[.34,lerpf(cap,upper,.53)],[brachial,upper],
			[.76,lerpf(elbow,upper,.67)*(1.+.13*(float(a.triceps)-1.))],[1.,elbow]],-.25,1.15),
		_table([[.0,elbow],[.26,fore],[.49,lerpf(1.,fore,.87)],
			[.76,lerpf(1.,fore,.48)+wrist],[.95,lerpf(1.,fore,.30)+.48*wrist]],-.25,1.15),
		_table([[-.05,lerpf(k.hips,thigh,.60)],[.20,thigh*(1.+posterior)],[.38,thigh],
			[.63,lerpf(knee,thigh,.79)*(1.+quad)],[.84,lerpf(knee,thigh,.32)],[.98,knee]],-.25,1.15),
		_table([[.0,knee],[.16,lerpf(knee,calf,.72)],[soleus,calf],
			[.64,lerpf(1.,calf,.67+.76*float(a.calf_height))],
			[.82,lerpf(1.,calf,.37)+ankle],[.95,lerpf(1.,calf,.25)+.41*ankle]],-.25,1.15),
	]


static func _build(r: Rig2D, d: HumanData, p: PackedVector3Array, j: PackedVector3Array, k: Dictionary, per: float, low: float) -> Build:
	var b := Build.new()
	b.j = j
	b.id = d.joint_id
	b.k = k
	b.hip = (j[d.joint_id["l-upper-leg"]] + j[d.joint_id["r-upper-leg"]]) * 0.5
	b.neck = j[d.joint_id["neck"]]
	var head: Vector3 = j[d.joint_id["head"]]
	var sh: Vector3 = j[d.joint_id["l-shoulder"]]
	var span := b.neck.y - b.hip.y
	b.tall = r.torso_length * per / span
	b.lo = b.hip.y - 1.4
	b.hi = head.y + 0.9
	var y := func(t: float) -> float: return b.hip.y + span * t
	b.wide = _table([[y.call(-0.10), k.hips], [y.call(0.02), k.hips],
		[y.call(0.16), k.groin], [y.call(0.31), k.waist], [y.call(0.45), k.rib], [y.call(0.62), k.chest], [sh.y - 0.05, k.shoulder],
		[b.neck.y - 0.12, lerpf(k.shoulder, k.neck, 0.55)], [lerpf(b.neck.y, head.y, 0.35), k.neck], [lerpf(b.neck.y, head.y, 0.70), lerpf(k.neck, 1.0, 0.4)], [head.y + 0.25, 1.0]], b.lo, b.hi)
	b.deep = _table([[y.call(-0.10), k.hips_depth], [y.call(0.02), k.hips_depth],
		[y.call(0.16), k.groin_depth], [y.call(0.31), k.waist_depth], [y.call(0.45), k.rib_depth], [y.call(0.62), k.chest_depth], [sh.y, k.chest_depth],
		[b.neck.y - 0.05, lerpf(k.chest_depth, k.neck, 0.5)], [lerpf(b.neck.y, head.y, 0.35), k.neck], [lerpf(b.neck.y, head.y, 0.70), lerpf(k.neck, 1.0, 0.4)], [head.y + 0.25, 1.0]], b.lo, b.hi)
	b.belly = clampf(absf(Sculpt.girth(r.face, "waist_depth") - 1.0) * 5.0, 0.0, 0.85)
	b.mid = _spine(d, p, b)
	b.nape = head.y
	b.rise = Sculpt.bone(r.face, "pescoco") * per
	b.shift = b.trunk(b.neck) - b.neck + Vector3(0.0, b.rise, 0.0)
	_paws(r, d, p, j, b, per / centimeters(r), low)
	for s in 2:
		var c := "l-" if s == 0 else "r-"
		var old: Array[Vector3] = []
		for name: String in ["shoulder", "elbow", "hand", "upper-leg", "knee", "ankle"]:
			old.append(j[d.joint_id[c + name]])
		var now: Array[Vector3] = [b.trunk(old[0])]
		now.append(now[0] + (old[1] - old[0]).normalized() * r.upper_arm * per)
		now.append(now[1] + (old[2] - old[1]).normalized() * r.forearm * per)
		var socket := b.trunk(old[3])
		if r.fem:
			# As cabeças do fêmur de uma mulher de 165 cm ficam a 8,7 cm do meio do corpo. No molde eram quase 10, e as
			# coxas saíam para fora da bacia.
			var cm := clampf(float(r.face.get("stature_cm", 165.0)), 145.0, 215.0)
			var kg := clampf(float(r.face.get("weight_kg", 60.0)), 42.0, 150.0)
			socket.z *= clampf((8.7 + 0.02 * (cm - 165.0) + 0.045 * (kg - 60.0)) * per / centimeters(r) / absf(socket.z), 0.80, 1.06)
		now.append(socket)
		now.append(now[3] + (old[4] - old[3]).normalized() * r.thigh_length * per)
		# No esqueleto da luta a canela termina na sola; na malha, no tornozelo.
		var ankle := old[5].y - low
		now.append(now[4] + (old[5] - old[4]).normalized() * maxf(1.0, r.shin_length * per - ankle))
		b.old.append(old)
		b.now.append(now)
	var elbow := 1.0 + (float(k.arm) - 1.0) * 0.32
	var knee := 1.0 + (float(k.thigh) - 1.0) * 0.34
	var anatomy: Dictionary = r.face.get("anatomy", {})
	if anatomy.has("form"):
		b.girth = _contour(anatomy,k,elbow,knee)
		return b
	if k.has("top"):
		b.girth = [
			_table([[-0.10, k.cap], [0.20, k.cap], [0.52, k.arm], [0.86, lerpf(elbow, k.arm, 0.25)], [1.0, elbow]], -0.25, 1.15),
			_table([[0.0, elbow], [0.27, k.forearm], [0.62, lerpf(k.wrist, k.forearm, 0.60)], [0.94, k.wrist]], -0.25, 1.15),
			_table([[-0.05, lerpf(k.hips, k.top, 0.7)], [0.17, k.top], [0.32, k.thigh], [0.66, lerpf(knee, k.thigh, 0.6)], [0.95, knee]], -0.25, 1.15),
			_table([[0.0, knee], [0.30, k.calf], [0.62, lerpf(k.ankle, k.calf, 0.55)], [0.86, k.ankle], [1.0, k.ankle]], -0.25, 1.15),
		]
		return b
	b.girth = [
		_table([[-0.10, k.cap], [0.20, k.cap], [0.52, k.arm], [0.86, lerpf(elbow, k.arm, 0.25)], [1.0, elbow]], -0.25, 1.15),
		_table([[0.0, elbow], [0.27, k.forearm], [0.60, lerpf(1.0, k.forearm, 0.72)], [0.95, lerpf(1.0, k.forearm, 0.30)]], -0.25, 1.15),
		_table([[-0.05, lerpf(k.hips, k.thigh, 0.6)], [0.38, k.thigh], [0.70, lerpf(knee, k.thigh, 0.6)], [0.95, knee]], -0.25, 1.15),
		_table([[0.0, knee], [0.30, k.calf], [0.62, lerpf(1.0, k.calf, 0.72)], [0.93, lerpf(1.0, k.calf, 0.25)]], -0.25, 1.15),
	]
	return b


## Mão (punho à ponta do dedo médio), palma do indicador ao mínimo, pé e largura do pé, em centímetros, pela altura e
## pelo peso [medida, por cm, por quilo]: ANSUR II, gente magra e forte. Mulher de 165 cm e 60 kg, homem de 178 e 78.
const PAWS := {
	"f": [[18.3, 0.083, 0.028], [7.8, 0.012, 0.020], [24.8, 0.103, 0.049], [9.3, 0.012, 0.026]],
	"m": [[19.6, 0.082, 0.018], [8.9, 0.011, 0.021], [27.5, 0.105, 0.034], [10.2, 0.010, 0.027]],
}
static var _palm := PackedInt32Array()
static var _sole := PackedInt32Array()


## A mão do molde é curta e larga e o pé, curto. Cada um estica no comprimento e na largura até a medida de gente; a
## ficha ainda muda um pouco para mais ou para menos.
static func _paws(r: Rig2D, d: HumanData, p: PackedVector3Array, j: PackedVector3Array, b: Build, dm: float, low: float) -> void:
	var a: Dictionary = r.face.get("anatomy", {})
	var cm := clampf(float(r.face.get("stature_cm", 178.0)), 145.0, 215.0) - (165.0 if r.fem else 178.0)
	var kg := clampf(float(r.face.get("weight_kg", 77.0)), 42.0, 150.0) - (60.0 if r.fem else 78.0)
	var want := PackedFloat32Array()
	for row: Array in PAWS["f" if r.fem else "m"]:
		want.append((float(row[0]) + float(row[1]) * cm + float(row[2]) * kg) * dm)
	var hand := 1.0 + 0.45 * (float(a.get("hands", 1.0)) - 1.0)
	var foot := 1.0 + 0.45 * (float(a.get("feet", 1.0)) - 1.0)
	# As réguas do criador vêm por cima do tamanho de gente: mão e pé inteiros, só os dedos, só a largura.
	var big := Sculpt.bone(r.face, "mao", 1.0)
	var step := Sculpt.bone(r.face, "pe", 1.0)
	for s in 2:
		var c := "l-" if s == 0 else "r-"
		var side := 1.0 if s == 0 else -1.0
		var wrist: Vector3 = j[d.joint_id[c + "hand"]]
		var knot: Vector3 = j[d.joint_id[c + "finger-3-1"]]
		var long := wrist.distance_to(knot)
		for n in 3:
			long += j[d.joint_id["%sfinger-3-%d" % [c, n + 1]]].distance_to(j[d.joint_id["%sfinger-3-%d" % [c, n + 2]]])
		var along := wrist.direction_to(knot)
		var across := (j[d.joint_id[c + "finger-2-1"]] - j[d.joint_id[c + "finger-5-1"]]).slide(along).normalized()
		var span := _reach(p, _palm, across, side)
		b.paw[s] = _stretch(along, across, clampf(want[0] * hand / long, 0.80, 1.25) * big * Sculpt.bone(r.face, "dedo", 1.0), clampf(want[1] * hand / span.y, 0.80, 1.20) * big * Sculpt.bone(r.face, "palma", 1.0))
		var ankle: Vector3 = j[d.joint_id[c + "ankle"]]
		var toe: Vector3 = j[d.joint_id[c + "foot-1"]]
		var ahead := Vector3(toe.x - ankle.x, 0.0, toe.z - ankle.z).normalized()
		var wide := Vector3.UP.cross(ahead)
		var m := _stretch(ahead, wide, clampf(want[2] * foot / _reach(p, _sole, ahead, side).y, 0.82, 1.22) * step, clampf(want[3] * foot / _reach(p, _sole, wide, side).y, 0.85, 1.15) * step * Sculpt.bone(r.face, "planta", 1.0))
		# A altura do tornozelo não muda: a sola continua no chão.
		b.paw[2 + s] = Basis(m.x, Vector3.UP, m.z) if absf(ahead.y) < 0.001 else m


## De onde a onde um conjunto de vértices vai num eixo: [início, tamanho].
static func _reach(p: PackedVector3Array, ids: PackedInt32Array, axis: Vector3, side: float) -> Vector2:
	var lo := INF
	var hi := -INF
	for v in ids:
		if p[v].z * side > 0.0:
			var x := p[v].dot(axis)
			lo = minf(lo, x)
			hi = maxf(hi, x)
	return Vector2(lo, maxf(0.05, hi - lo))


## Estica `l` no comprimento e `w` nos outros dois eixos.
static func _stretch(along: Vector3, across: Vector3, l: float, w: float) -> Basis:
	var r := Basis(along, across, along.cross(across))
	return r * Basis.from_scale(Vector3(l, w, w)) * r.transposed()


## Meio do tronco de perfil, para engrossar sem empurrar a barriga ou as costas.
static func _spine(d: HumanData, p: PackedVector3Array, b: Build) -> PackedFloat32Array:
	var front := PackedFloat32Array()
	var back := PackedFloat32Array()
	front.resize(SAMPLES + 1)
	back.resize(SAMPLES + 1)
	front.fill(-INF)
	back.fill(INF)
	var ids := _ids[TRUNK]
	for n in ids.size():
		var i := ids[n]
		var q := p[i]
		if absf(q.z) > 0.45:
			continue
		var s := int(clampf((q.y - b.lo) / (b.hi - b.lo), 0.0, 0.999) * SAMPLES)
		for near in range(maxi(0, s - 2), mini(SAMPLES, s + 2) + 1):
			front[near] = maxf(front[near], q.x)
			back[near] = minf(back[near], q.x)
	var out := PackedFloat32Array()
	var last := 0.0
	for s in SAMPLES + 1:
		if front[s] > back[s]:
			last = (front[s] + back[s]) * 0.5
		out.append(last)
	for pass_id in 6:
		var before := out.duplicate()
		for s in range(1, SAMPLES):
			out[s] = (before[s - 1] + before[s] * 2.0 + before[s + 1]) * 0.25
	if b.belly > 0.0:
		var span := b.neck.y - b.hip.y
		for s in SAMPLES + 1:
			var t := (lerpf(b.lo, b.hi, float(s) / SAMPLES) - b.hip.y) / span
			if front[s] > back[s]:
				out[s] -= (front[s] - back[s]) * 0.5 * b.belly * smoothstep(-0.12, 0.14, t) * (1.0 - smoothstep(0.42, 0.62, t))
	return out


static func _limb(q: Vector3, a: Vector3, c: Vector3, a1: Vector3, c1: Vector3, girth: PackedFloat32Array) -> Vector3:
	var line := c - a
	var t := (q - a).dot(line) / line.length_squared()
	var side := q - a - line * t
	return a1 + (c1 - a1) * t + side * _at(girth, (t + 0.25) / 1.4)


## Posição nova de um ponto do grupo `g`.
static func _carry(b: Build, g: int, q: Vector3) -> Vector3:
	if g == TRUNK:
		return b.trunk(q)
	if g == HEAD:
		return q + b.shift
	var leg := g >= LEG
	var n := g - (LEG if leg else ARM)
	var s := n / 3
	var part := n % 3
	var o: Array[Vector3] = b.old[s]
	var w: Array[Vector3] = b.now[s]
	var at := 3 if leg else 0
	if part == 2:
		return b.paw[s + (2 if leg else 0)] * (q - o[at + 2]) + w[at + 2]
	return _limb(q, o[at + part], o[at + part + 1], w[at + part], w[at + part + 1], b.girth[(2 if leg else 0) + part])


static func _move(d: HumanData, p: PackedVector3Array, b: Build) -> void:
	var out := PackedVector3Array()
	out.resize(p.size())
	for g in GROUPS:
		var ids := _ids[g]
		var w := _w[g]
		for n in ids.size():
			var i := ids[n]
			out[i] += _carry(b, g, p[i]) * w[n]
	for i in p.size():
		p[i] = out[i]


static func _joints(d: HumanData, j: PackedVector3Array, b: Build) -> void:
	for name: String in d.joint_id:
		var i: int = d.joint_id[name]
		var g := TRUNK
		var s := 0 if name.begins_with("l-") else 1
		var key := name.substr(2) if name.begins_with("l-") or name.begins_with("r-") else name
		if key in ["head", "head-2", "jaw", "mouth", "eye"]:
			g = HEAD
		elif key in ["elbow", "hand"] or key.begins_with("finger") or key.begins_with("hand"):
			g = ARM + s * 3 + (0 if key == "elbow" else 2)
		elif key in ["knee", "ankle"] or key.begins_with("foot"):
			g = LEG + s * 3 + (0 if key == "knee" else 2)
		j[i] = b.now[s][3] if key == "upper-leg" else _carry(b, g, j[i])


## Medidas de um corpo em montagem, em dm, só nos vértices das faixas.
static func _measure(d: HumanData, p: PackedVector3Array, b: Build) -> Dictionary:
	var at := {}
	for key: String in _bands:
		var pts := PackedVector3Array()
		for v: int in _bands[key]:
			var q := Vector3.ZERO
			for k in 4:
				var x := d.weights[v * 4 + k]
				if x > 0.0:
					q += _carry(b, _group_of(d.bones[v * 4 + k]), p[v]) * x
			pts.append(q)
		at[key] = pts
	return _gauge(at, b.now[0])


## Medidas do corpo pronto em centímetros, com as mesmas chaves de `goal`. `h` é a altura na câmera.
static func read(r: Rig2D, d: HumanData, p: PackedVector3Array, j: PackedVector3Array, h: float) -> Dictionary:
	_prepare(d)
	var at := {}
	for key: String in _bands:
		var pts := PackedVector3Array()
		for v: int in _bands[key]:
			pts.append(p[v])
		at[key] = pts
	var bones: Array[Vector3] = []
	for name: String in ["shoulder", "elbow", "hand", "upper-leg", "knee", "ankle"]:
		bones.append(j[d.joint_id["l-" + name]])
	var out := _gauge(at, bones)
	var cm := centimeters(r) / h
	for key: String in out:
		out[key] = float(out[key]) * cm
	return out


static func _gauge(at: Dictionary, bones: Array[Vector3]) -> Dictionary:
	var out := {}
	for row: Array in [["chest", "chest_depth"], ["rib", "rib_depth"], ["waist", "waist_depth"], ["groin", "groin_depth"], ["hips", "hips_depth"], ["neck", "nape"]]:
		var lo := Vector3.INF
		var hi := -Vector3.INF
		for q: Vector3 in at[row[0]]:
			lo = lo.min(q)
			hi = hi.max(q)
		out[row[0]] = hi.z - lo.z
		out[row[1]] = hi.x - lo.x
	for row: Array in [["arm", 0], ["forearm", 1], ["thigh", 3], ["calf", 4], ["top", 3], ["wrist", 1], ["ankle", 4]]:
		var axis := (bones[row[1] + 1] - bones[row[1]]).normalized()
		var pts: PackedVector3Array = at[row[0]]
		var share: PackedFloat32Array = _share[row[0]]
		var mid := Vector3.ZERO
		for i in pts.size():
			mid += pts[i] * share[i]
		var sum := 0.0
		for i in pts.size():
			sum += (pts[i] - mid).slide(axis).length() * share[i]
		out[row[0]] = sum * TAU * 1.01
	# De ombro a ombro com o braço solto: a junta mais a espessura do deltoide para fora.
	var arm := (bones[1] - bones[0]).normalized()
	var outward := Vector3.BACK.slide(arm).normalized()
	var far := 0.0
	for q: Vector3 in at["cap"]:
		far = maxf(far, (q - bones[0]).dot(outward))
	out["shoulder"] = 2.0 * (bones[0].z + far)
	return out
