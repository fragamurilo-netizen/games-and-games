class_name AthleteAnatomy
extends RefCounted
## Marcos de um adulto em unidades de cabeça, compartilhados pela pesagem e pelo rig.
## Altura escala o esqueleto inteiro; envergadura resolve só o alcance entre os ombros.
const REFERENCE_HEADS := 7.25
## Alcance da perna dividido pela altura: média dos 633 atletas com a medida oficial (perfis_ufc.json).
const LEG_MEAN := 0.5765
## Da junta do pescoço ao alto do crânio no corpo pronto da luta 3D, em cabeças, homem e mulher (201 atletas reais
## medidos). A cabeça do desenho é maior: com ela a régua do corpo errava 3,4% no homem e 1,5% na mulher.
const CROWN := [0.95, 1.07]
## Centímetros de gente por unidade da luta 3D: o inverso de `ArenaBowl.METER`.
const CM := 25.974
## Do punho à ponta dos dedos, em cabeças, já com o que o ombro entra para dentro quando o braço abre na cruz. Com
## isto o braço médio tem 31,6% da altura do ombro ao punho (de Leva, 1996); tinha 34,2%, uns 5 cm a mais por braço.
const HAND := 0.635

## Índices gravados em look.physique. As proporções são relativas às de um
## atleta do mesmo sexo, massa, altura e envergadura. A base original fornece
## os traços pessoais e continua visível entre dois atletas do mesmo tipo.
const PHYSIQUES := ["Automático", "Longilíneo", "Compacto", "Ombros largos", "Pernas fortes", "Tronco espesso", "Definido"]
const PHYSIQUE_TRAITS := [
	{},
	{"torso":.88,"neck":1.23,"shoulders":.87,"neck_width":.83,"ribs":.905,"chest":1.08,
	 "upper":.90,"forearms":.88,"calf_height":.083,"calves":.88,"waist":.915,"hips":.98,
	 "slope":.075,"lats":.89,"bicep_peak":-.08,"cuts":.28,"waist_height":.094},
	{"torso":1.09,"neck":.78,"shoulders":1.07,"neck_width":1.17,"ribs":.93,"chest":1.09,
	 "upper":1.16,"forearms":1.17,"waist":1.07,"abdomen":.97,"lower":1.04,"hips":.94,
	 "delts":1.13,"slope":-.089,"bicep_peak":.078,"calves":1.14,"waist_height":-.084},
	{"torso":1.04,"neck_width":1.09,"shoulders":1.16,"ribs":1.125,"chest":1.08,
	 "waist":.875,"abdomen":.91,"hips":.94,"upper":1.13,"forearms":1.05,"lower":.94,
	 "lats":1.18,"pecs":1.15,"delts":1.17,"biceps":1.15,"slope":-.08,"cuts":.39},
	{"torso":.945,"neck":1.04,"shoulders":.94,"ribs":.89,"chest":.92,"hips":1.15,
	 "upper":.93,"forearms":.96,"lower":1.20,"calves":1.18,"quads":1.18,"hamstrings":1.17,
	 "calf_height":-.087,"waist_height":.083,"waist":.98,"abdomen":.9,"delts":.88},
	{"torso":1.11,"neck":.89,"shoulders":.98,"neck_width":1.125,"ribs":1.09,"chest":1.085,
	 "waist":1.145,"abdomen":1.18,"hips":1.06,"upper":.98,"forearms":1.01,"lower":.94,
	 "pecs":.94,"cuts":-.86,"veins":-.68,"waist_height":-.116,"calves":.96,"slope":.047},
	{"torso":.98,"neck":1.14,"shoulders":1.035,"neck_width":.97,"ribs":1.02,"chest":.93,
	 "waist":.865,"abdomen":.84,"hips":.975,"upper":1.065,"forearms":1.095,"lower":1.075,
	 "cuts":.91,"veins":.79,"delts":1.11,"lats":1.07,"quads":1.15,"bicep_peak":.072,"biceps":1.18}
]


static func custom_build(look: Dictionary) -> bool:
	var measures: Variant = look.get("mc")
	return look.has(LENT) or (measures is Array and measures.size() == MEASURED.size()) \
		or (look.has("an_torso") and look.has("an_forearms") and look.has("an_calf_height") and look.has("an_waist"))


## O corpo de outro atleta, levado inteiro: as proporções dele já contadas (a semente, o treino, o tipo físico e as
## medidas da foto), para quem recebe ficar com o mesmo porte no peso e na altura que já tem.
const LENT := "corpo_pronto"
## O que cabe ali, com a menor e a maior proporção que o esqueleto aceita.
const FRAME := {"shoulders": [0.7, 1.35], "chest": [0.7, 1.35], "torso": [0.8, 1.2], "leg_length": [0.8, 1.2], "arm_split": [-0.32, 0.32], "leg_split": [-0.27, 0.27],
	"hips": [0.7, 1.4], "neck": [0.65, 1.4], "hands": [0.75, 1.3], "feet": [0.75, 1.3], "neck_width": [0.7, 1.4], "ribs": [0.75, 1.3], "delts": [0.7, 1.4],
	"forearms": [0.65, 1.4], "calves": [0.65, 1.4], "wrists": [0.75, 1.3], "ankles": [0.75, 1.3], "bicep_peak": [-0.14, 0.14], "waist_height": [-0.2, 0.2],
	"pecs": [0.6, 1.45], "lats": [0.65, 1.4], "biceps": [0.65, 1.4], "triceps": [0.65, 1.4], "quads": [0.65, 1.4], "hamstrings": [0.65, 1.4],
	"calf_height": [-0.13, 0.13], "waist": [0.7, 1.35], "slope": [-0.12, 0.12], "cuts": [-1.0, 1.0], "veins": [-1.0, 1.0], "upper": [0.65, 1.4],
	"lower": [0.65, 1.4], "abdomen": [0.6, 1.5], "perna": [0.52, 0.635]}


## Só as proporções conhecidas, dentro da faixa; {} quando falta alguma das que todo corpo tem.
static func frame_ok(raw: Variant) -> Dictionary:
	var out := {}
	if not raw is Dictionary:
		return out
	for k: String in FRAME:
		var v: Variant = raw.get(k)
		if (v is float or v is int) and is_finite(float(v)):
			out[k] = snappedf(clampf(float(v), FRAME[k][0], FRAME[k][1]), 0.0001)
		elif k != "perna":
			return {}
	if raw.get("form") is bool:
		out["form"] = raw.form
	var tape: Variant = raw.get("medida")
	if tape is Array and (tape as Array).size() == MEASURED.size() and (tape as Array).all(func(n: Variant) -> bool: return (n is float or n is int) and is_finite(float(n))):
		out["medida"] = (tape as Array).map(func(n: Variant) -> int: return clampi(int(n), -300, 300))
	return out


## Executado só na cópia montada para a cena. As edições individuais têm
## precedência sobre o conjunto e o corpo medido não recebe um segundo molde.
static func apply_physique(face: Dictionary, look: Dictionary) -> void:
	var a: Dictionary = face.get("anatomy", {})
	if a.is_empty() or a.has("medida") or face.has("real_key") or face.has(VisualIdentity.BORN):
		return
	if custom_build(look):
		return
	var index := int(look.get("physique", 0))
	var explicit := index > 0 and index < PHYSIQUES.size()
	var seed_id := int(face.get("texture_seed", face.get("ink_seed", 0)))
	var grain := hash([seed_id, "proporções"])
	var blend := .84
	if not explicit:
		index = 1 + posmod(grain, PHYSIQUES.size() - 1)
		blend = .405 + .32 * float((grain >> 12) & 255) / 255.
	var traits: Dictionary = PHYSIQUE_TRAITS[index]
	for key: String in traits:
		if look.has("an_" + key) or (key == "chest" and look.has("an_upper")):
			continue
		var from := float(a[key])
		var target := float(traits[key])
		# Variações locais não deslocam as inserções das extremidades,
		# a ponta da mão nem a posição dos pés no chão.
		var weight := blend * (.89 + .22 * float(hash([seed_id, key, "porte"]) & 255) / 255.)
		# No automático, reter parte da largura que vem da escola e da
		# ossatura. Assim dois torsos do mesmo tipo não convergem ao centro.
		if not explicit and key in ["ribs","shoulders","upper","lower","forearms","hips"]:
			target += .35 * (from - 1.)
		a[key] = lerpf(from, target, weight)
	a.leg_length = 1. - (float(a.torso) - 1.) * 2.55 / 3.7
	# Identifica os membros que admitem curvas individuais até o tendão.
	a["form"] = true
	if explicit:
		if index == 5 and not look.has("an_abdomen"):
			face.body_fat = lerpf(float(face.get("body_fat",.16)), .285 if face.get("fem",false) else .265, .65)
		elif index == 6 and not look.has("an_cuts"):
			face.body_fat = lerpf(float(face.get("body_fat",.16)), .14 if face.get("fem",false) else .08, .73)


# Larguras e volumes independentes, antes da escala de massa. Cada indivíduo mistura bases.
# 1.75: medidas de atleta do UFC (fotos oficiais de corpo inteiro por categoria e as médias de
# altura, peso e envergadura de cada uma). Peito de frente (com o dorsal) de 0,70 cabeça de meia
# largura no peso-mosca a 0,82 no pesado e braço de 0,22 a 0,27: as bases antigas davam peito 20%
# mais largo e braço de fisiculturista (0,26 no mosca, 0,34 no pesado), o mesmo "V" em todas as
# categorias.
const BASES := [
	{"chest":0.68,"waist":0.54,"hips":0.66,"arm":0.185,"thigh":0.34,"calf":0.22,"neck":0.25},
	{"chest":0.76,"waist":0.60,"hips":0.71,"arm":0.23,"thigh":0.39,"calf":0.245,"neck":0.285},
	{"chest":0.83,"waist":0.71,"hips":0.78,"arm":0.27,"thigh":0.43,"calf":0.27,"neck":0.32},
	{"chest":0.84,"waist":0.87,"hips":0.87,"arm":0.285,"thigh":0.45,"calf":0.275,"neck":0.33},
]

const FEMALE_BASES := [
	{"chest":0.66,"waist":0.52,"hips":0.70,"arm":0.17,"thigh":0.35,"calf":0.21,"neck":0.22},
	{"chest":0.73,"waist":0.60,"hips":0.76,"arm":0.215,"thigh":0.41,"calf":0.245,"neck":0.245},
	{"chest":0.80,"waist":0.71,"hips":0.84,"arm":0.25,"thigh":0.45,"calf":0.265,"neck":0.27},
	{"chest":0.85,"waist":0.84,"hips":0.92,"arm":0.27,"thigh":0.48,"calf":0.275,"neck":0.29},
]

## Largura de cada parte pela altura, pelo peso e pelo sexo: [log em 178 cm e 77 kg, inclinação da
## altura, inclinação do peso], em cabeças. NEW vem das fotos oficiais de corpo inteiro de 768
## atletas do UFC (3.82, tools/modelagem/corpo_medidas.py). OLD é a média do que o jogo desenhava:
## o ombro do homem saía 15% mais largo e a cintura 8% mais fina que na foto, e a mulher tinha
## braço, coxa e panturrilha de 17 a 30% mais finos.
const NEW := {
	"m": {
		"shoulder": [0.6223, -1.042, 0.326], "chest": [-0.2798, -1.191, 0.405], "waist": [-0.4982, -1.340, 0.484], "hips": [-0.3466, -1.392, 0.497],
		"arm": [-1.4565, -1.552, 0.564], "thigh": [-0.9157, -1.445, 0.511], "calf": [-1.4103, -1.436, 0.483], "neck": [-1.1181, -1.895, 0.530]},
	"f": {
		"shoulder": [0.5943, -1.042, 0.326], "chest": [-0.3298, -1.191, 0.405], "waist": [-0.5190, -1.340, 0.484], "hips": [-0.2766, -1.392, 0.497],
		"arm": [-1.5065, -1.552, 0.564], "thigh": [-0.8688, -1.445, 0.511], "calf": [-1.3717, -1.436, 0.483], "neck": [-1.2081, -1.895, 0.530]},
}
const OLD := {
	"m": {
		"shoulder": [0.7556, -0.395, 0.247], "chest": [-0.2798, -1.394, 0.690], "waist": [-0.5565, -1.543, 0.854], "hips": [-0.3466, -1.221, 0.665],
		"arm": [-1.4958, -1.427, 0.779], "thigh": [-0.9597, -1.057, 0.618], "calf": [-1.4103, -1.031, 0.607], "neck": [-1.2837, -1.414, 0.759]},
	"f": {
		"shoulder": [0.6291, -0.318, 0.183], "chest": [-0.3516, -1.328, 0.651], "waist": [-0.6138, -1.458, 0.622], "hips": [-0.2798, -1.336, 0.700],
		"arm": [-1.6227, -1.303, 0.705], "thigh": [-0.9242, -0.700, 0.471], "calf": [-1.4190, -0.666, 0.524], "neck": [-1.4479, -1.020, 0.539]},
}

## A foto de corpo inteiro mede de frente e por cima do calção, da luva e da fita. Quanto disso é corpo:
## comparado com as circunferências de adultos do mesmo peso e altura (ANSUR II, 4.16.0).
const BARE := {
	"m": {"arm": 0.90, "thigh": 0.87, "calf": 0.94, "waist": 0.93, "hips": 0.89, "chest": 0.97},
	"f": {"arm": 0.91, "thigh": 0.90, "calf": 0.94, "waist": 0.97, "hips": 0.96, "chest": 0.99},
}

## Ordem das medidas da foto em `mc` (milésimos de logaritmo sobre NEW).
const MEASURED := ["shoulder", "chest", "waist", "hips", "arm", "thigh", "calf", "neck", "forearm", "leg"]


static func _curve(table: Dictionary, face: Dictionary, key: String, height_cm: float) -> float:
	var c: Array = table["f" if bool(face.get("fem", false)) else "m"][key]
	var kg := clampf(float(face.get("weight_kg", 77.0)), 40.0, 170.0)
	return float(c[0]) + float(c[1]) * log(clampf(height_cm, 140.0, 225.0) / 178.0) + float(c[2]) * log(kg / 77.0)


## A medida da foto do atleta, ou a variação sorteada (`drawn`) em volta da mesma curva real.
static func _real_width(face: Dictionary, key: String, height_cm: float, drawn: float) -> float:
	var row: Array = face.get("anatomy", {}).get("medida", [])
	var real := _curve(NEW, face, key, height_cm)
	if row.size() == MEASURED.size():
		return exp(real + float(row[MEASURED.find(key)]) * 0.001) * float(BARE["f" if bool(face.get("fem", false)) else "m"].get(key, 1.0))
	return drawn * exp(real - _curve(OLD, face, key, height_cm))


## Desvio da foto em uma medida que não é largura (`forearm`, `leg`). Zero sem foto.
static func measured(face: Dictionary, key: String) -> float:
	var row: Array = face.get("anatomy", {}).get("medida", [])
	return float(row[MEASURED.find(key)]) * 0.001 if row.size() == MEASURED.size() else 0.0


## Correção de superfície, compartilhada pela foto e a luta. A escala geral de massa
## já vem de composition. Aqui separam-se os tecidos moles dos pontos ósseos e o
## ventre muscular de cada inserção, sem deslocar as articulações nem o alcance.
class Contour:
	var bulk: float
	var soft: float
	var tone: float
	var taper: float
	var limb: float
	var joint: float
	# Profundidade da pelve, largura do ilíaco e volume abdominal
	# variam separadamente. Nenhuma dessas medidas muda o alcance.
	var pelvis: float
	var seat: float
	var crest: float
	var abdomen: float
	var thigh_root: float
	var sole_span: float
	var instep: float
	var toe_arc: float

	func _init(face: Dictionary, stature: float) -> void:
		var height := clampf(stature, 140.0, 225.0) * 0.01
		var female := bool(face.get("fem", false))
		var mass := clampf(float(face.get("weight_kg", 77.0)), 38.0, 190.0)
		var fat := clampf(float(face.get("body_fat", 0.16)), 0.04, 0.65)
		var bmi := mass / (height * height)
		bulk = clampf((bmi - (22.7 if female else 25.5)) / 7.2, -1.0, 1.0)
		soft = smoothstep(0.13 if female else 0.105, 0.48, fat)
		tone = AthleteAnatomy.definition(face)
		# Atletas longilíneos: ventre mais alongado, articulações proporcionalmente
		# menores. No robusto, a gordura suaviza a transição para o tendão.
		taper = clampf((height - (1.66 if female else 1.785)) * 3.1 - bulk * 0.55, -1.0, 1.0)
		limb = 1.0 + 0.062 * bulk + 0.052 * tone - 0.085 * soft - 0.024 * taper
		joint = 1.0 + 0.053 * bulk - 0.045 * taper
		var form: Dictionary = face.get("anatomy", {})
		var hip := float(form.get("hips", 1.0)) - 1.0
		var lower := float(form.get("lower", 1.0)) - 1.0
		var posterior := float(form.get("hamstrings", 1.0)) - 1.0
		var core := float(form.get("abdomen", 1.0)) - 1.0
		var breadth := float(face.get("hips", 0.5)) - 0.5 if female else 0.0
		# O perfil não ganha toda a largura vista de frente. A distribuição
		# de tecido entre abdômen e coxa é individual mesmo no mesmo peso.
		pelvis = clampf(1.0 + 0.54 * hip + 0.24 * lower + 0.091 * bulk + 0.083 * breadth, 0.81, 1.24)
		seat = clampf(0.481 + (0.019 if female else 0.0) + 0.276 * (pelvis - 1.0)
				+ 0.13 * posterior + 0.022 * tone + 0.021 * soft + 0.041 * breadth, 0.413, 0.614)
		crest = clampf(0.32 + 0.31 * float(form.get("waist_height", 0.0)) - 0.13 * posterior
				+ 0.021 * taper - 0.034 * soft, 0.218, 0.43)
		abdomen = clampf(1.0 + 0.37 * core + 0.046 * bulk + 0.057 * soft - 0.018 * tone, 0.87, 1.19)
		thigh_root = clampf(1.0 + 0.22 * lower + 0.13 * posterior + 0.058 * breadth
				+ 0.035 * (bulk - taper) + 0.026 * soft, 0.88, 1.14)
		# O pé largo não precisa ser o mais comprido. Usar somente traços
		# persistentes mantém o mesmo desenho no espelho e na reprise.
		var ankle := float(form.get("ankles", 1.0)) - 1.0
		var foot := float(form.get("feet", 1.0)) - 1.0
		sole_span = clampf(1.0 + ankle * 0.49 - 0.26 * foot + 0.029 * bulk, 0.875, 1.135)
		instep = clampf(1.0 - ankle * 0.66 - 0.101 * soft + 0.051 * taper, 0.784, 1.156)
		toe_arc = smoothstep(-0.16, 0.145, foot - ankle * 0.43)

	## Secção sagital da bacia em cabeças. Do sacro ao ísquio a curva
	## descreve um arco, fechando por baixo mesmo na flexão das duas pernas.
	func hip_profile(y: float, front: float, rear: float) -> Vector2:
		var weight := 1.0 - smoothstep(0.04, crest + 0.38, y)
		var h := clampf((0.01 - y) / 0.456, 0.0, 1.0)
		var arc := 0.072 + 0.928 * sqrt(maxf(0.0, 1.0 - h * h))
		var forward := (0.443 + 0.167 * (pelvis - 1.0) + 0.09 * (abdomen - 1.0)) * (1.0 - 0.113 * h)
		var flank := 1.0 - smoothstep(0.51, 1.48, y)
		var sacrum := rear * (1.0 + flank * (0.28 * (pelvis - 1.0) + 0.18 * (abdomen - 1.0)))
		var belly := front * lerpf(1.0, abdomen, flank)
		return Vector2(lerpf(belly, forward * arc, weight), lerpf(sacrum, seat * arc, weight))


## Variação vascular discreta sem tingir de rosa as peles escuras nem
## apagar a pigmentação do atleta. O alfa acompanha o tecido original.
static func perfusion(c: Color, level: float) -> Color:
	return Color(c.r * (1.0 + 0.068 * level), c.g * (1.0 - 0.091 * level), c.b * (1.0 - 0.084 * level), c.a)


## A escala do rosto em relação à altura é constante entre as duas
## vistas. Preservar o porte sorteado em FaceGen mesmo ao converter a
## cabeça do retrato para as medidas do corpo. A colisão usa o esqueleto.
static func cranial_scale(face: Dictionary) -> float:
	var size := float(face.get("head_k", 1.0))
	# A cabeça cresce menos que o resto do corpo: o baixo a tem maior em relação à altura, o alto, menor.
	var tall := (clampf(float(face.get("stature_cm", 178.0)), 150.0, 205.0) - 178.0) / 178.0
	return clampf(1.125 + 0.5 * (size - 1.0) - 0.28 * tall, 1.085, 1.165) * Sculpt.bone(face, "cabeca", 1.0)


## Gordura no dia da luta. O controle da ficha vai do seco ao obeso, mas quem bate o peso até 93 quilos
## entra na jaula seco: abaixo do pesado a variação encolhe pela metade.
static func fight_fat(face: Dictionary) -> float:
	var fat := clampf(float(face.get("body_fat", 0.16)), 0.04, 0.65)
	var fem := bool(face.get("fem", false))
	var base := 0.165 if fem else 0.10
	var heavy := smoothstep(94.0, 112.0, float(face.get("weight_kg", 77.0)))
	return maxf(0.13 if fem else 0.07, base + (fat - base) * lerpf(0.5, 1.0, heavy))


## A definição é visual. O controle não altera o peso nem a preparação física.
static func definition(face: Dictionary) -> float:
	var muscle := float(face.get("muscle", 0.5))
	var fat := float(face.get("body_fat", 0.16))
	var cuts := float(face.get("anatomy", {}).get("cuts", 0.0))
	return clampf(0.48 + (muscle - 0.5) * 0.98 - (fat - 0.16) * 2.9 + 0.42 * cuts, 0, 1)


static func chest_hair(face: Dictionary) -> float:
	if face.get("fem", false):
		return 0.0
	if face.has("chest_hair"):
		return clampf(float(face.chest_hair), 0.0, 1.0)
	var r := RandomNumberGenerator.new()
	r.seed = hash([int(face.ink_seed), "peito"])
	return clampf((float(face.get("beard_cap", 0.0)) * r.randf_range(0.0, 1.3) - 0.55) * 2.2, 0.0, 1.0)


static func vascularity(face: Dictionary) -> float:
	var v := float(face.get("anatomy", {}).get("veins", 0.0))
	var tone := definition(face)
	return clampf((tone - 0.44) * 1.65 + v * 0.85, 0.0, 1.0) * (0.76 if face.get("fem", false) else 1.0)


static func composition(face: Dictionary, height_cm: float) -> Dictionary:
	var a: Dictionary = face.anatomy
	var mus := clampf(float(face.get("muscle",0.5)),0,1)
	var fat := clampf(float(face.get("body_fat",0.16)),0.04,0.65)
	var frame := clampf(float(face.get("build",0.5)),0,1)
	var soft := smoothstep(0.15,0.55,fat)
	var weights := PackedFloat32Array([(1-mus)*(1-soft),mus*(1-soft),frame*mus*0.7,soft])
	var sum := 0.0
	for w in weights:
		sum += w
	var mass := float(face.get("weight_kg",77.0))
	var bmi := mass/pow(maxf(1.4,height_cm/100.0),2)
	var scale := clampf(sqrt(bmi/(22.0+mus*3.0+fat*4.0)),0.80,1.25)
	var out := {}
	var bases: Array = FEMALE_BASES if bool(face.get("fem",false)) else BASES
	for key: String in bases[0]:
		var value := 0.0
		for i in bases.size():
			value += float(bases[i][key])*weights[i]/maxf(0.001,sum)
		out[key] = value*scale
	out.neck *= a.neck_width * (0.96 + 0.12 * float(face.get("trap", 0.0)))
	out.chest *= a.chest * a.ribs * lerpf(1.0, a.pecs, 0.32)
	out.waist *= a.abdomen * a.waist
	out.hips *= a.hips
	out.arm *= a.upper
	out.thigh *= a.lower
	out.calf *= a.calves * lerpf(1.0,float(a.lower),0.6)
	for key: String in bases[0]:
		out[key] = _real_width(face, key, height_cm, float(out[key])) * Sculpt.girth(face, key)
	out["weights"] = weights
	return out

static func measure(face: Dictionary, height_cm: float, reach_cm: float) -> Dictionary:
	var a: Dictionary = face.anatomy
	var fem := bool(face.get("fem",false))
	var heads := clampf(REFERENCE_HEADS + (a.torso-1.0)*0.65,7.0,7.5)
	var neck := clampf(0.18+(a.neck-1.0)*0.16-float(face.get("trap",0))*0.035,0.12,0.23) + Sculpt.bone(face, "pescoco")
	var shoulder_y := 1.0+neck+0.12
	# De um deltoide ao outro, em cabeças. 1.75: cresce com a estrutura (`build`, que vem do peso
	# para a altura): perto de 2,04 no peso-mosca e 2,24 no pesado, 1,8 nas mais leves delas (era
	# 2,3 e 2,15 para todos: o mosca tinha o ombro do pesado).
	var frame := clampf(float(face.get("build", 0.5)), 0.0, 1.0)
	var shoulder_span := clampf(((1.76 + 0.26 * frame) if fem else (1.98 + 0.3 * frame))*a.shoulders,1.7 if fem else 1.88,2.12 if fem else 2.42)
	shoulder_span = clampf(_real_width(face, "shoulder", height_cm, shoulder_span), 1.55, 2.4) * Sculpt.girth(face, "shoulder")
	var volumes := composition(face,height_cm)
	var arm_radius: float = volumes.arm
	var socket_span: float = shoulder_span-arm_radius*2.05
	# Deslocar o quadril alonga o tronco e encurta as pernas na mesma medida.
	var crotch := heads * 0.5 + (float(a.torso) - 1.0) * 1.65
	if a.has("medida"):
		# A foto mostra onde fica o quadril: perna comprida sobe a virilha.
		crotch = heads * 0.5 - measured(face, "leg") * 3.7
	if a.has("perna"):
		# O UFC mede a perna de cada atleta. O desvio dela em relação à média do elenco sobe ou desce o
		# quadril, e o tronco fica com o resto da estatura. A foto e a ficha ainda opinam: pose e calção
		# enganam a foto, e a fita arredonda para meia polegada.
		var tape := (clampf(float(a.perna), 0.52, 0.635) - LEG_MEAN) * heads
		crotch = lerpf(crotch, heads * 0.5 - tape, 0.62)
	crotch += Sculpt.bone(face, "tronco")
	# O centro do fêmur fica pouco acima do períneo. Exagerar a
	# distância subia o quadril e roubava altura do abdome.
	var hip := crotch - (0.16 if a.has("medida") else 0.069)
	var ankle := heads-0.20
	# A perna da luta termina na sola. Tirar dela a altura do tornozelo deixava o joelho 7 cm baixo e a
	# canela curta: do quadril à sola o fêmur ocupa 47%. O corpo inteiro cede um pouco para a soma não mudar.
	var fit := 1.0 - 0.20 / (heads - 1.0 - neck)
	var leg := (heads - hip) * fit
	var thigh := leg*(clampf(0.470+a.leg_split*0.08,0.452,0.490) + Sculpt.bone(face, "perna"))
	# Limitar a razão entre envergadura e estatura protege contra cadastros
	# inválidos. Limitar cada braço em separado encurtava o alcance de
	# atletas longilíneos, especialmente com ombros estreitos.
	var ratio := reach_cm / height_cm if reach_cm > 0 and height_cm > 0 else 1.0
	# A envergadura é parte da altura do corpo pronto, da sola ao crânio, e não da soma do desenho.
	var stand := (heads - 1.0 - neck) * fit + float(CROWN[1 if fem else 0])
	var reach := stand * clampf(ratio, 0.85, 1.20)
	var hand := HAND * clampf(float(a.get("hands",1.0)),0.93,1.12) * Sculpt.bone(face, "mao", 1.0)
	var arm := (reach - socket_span) * 0.5 - hand
	var upper_arm := arm*(clampf(0.530+a.arm_split*0.07,0.512,0.549) + Sculpt.bone(face, "braco"))
	return {"heads":heads,"neck":neck,"shoulder_y":shoulder_y,"shoulder_span":shoulder_span,
		"socket_span":socket_span,"arm_radius":arm_radius,"crotch":crotch,"hip":hip,
		"waist":hip-0.78-float(a.get("waist_height", 0.0)),"chest":shoulder_y+0.56,"ankle":ankle,"knee":hip+thigh,
		"torso":(hip-1.0-neck)*fit,"thigh":thigh,"shin":leg-thigh,
		"upper_arm":upper_arm,"forearm":arm-upper_arm,"hand":hand,"foot":1.0,
		"stand":stand,"unit_cm":height_cm/stand,"volumes":volumes}
