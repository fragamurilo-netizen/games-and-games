class_name VisualIdentity
extends RefCounted
## Genoma visual versionado, independente de nacionalidade e do RNG da simulação.
## Eixos locais variam em torno de proporções correlacionadas. Overrides an_* são absolutos.
const VERSION := 1

## Os mesmos modelos alimentam o editor e as variações dos atletas do mundo.
## Os eixos são proporções visuais. A massa e a envergadura vêm da ficha.
const BUILDS := {
	"Cintura fina": {"waist": -0.94, "abdomen": -0.79, "hips": 0.46, "upper": 0.16, "ribs": -0.22, "torso": 0.34, "lats": 0.36, "quads": 0.43, "calves": 0.4, "neck": 0.32, "cuts": 0.54},
	"Base larga": {"shoulders": -0.36, "hips": 0.97, "lower": 0.76, "hamstrings": 0.87, "quads": 0.61, "waist": 0.26, "torso": -0.36, "upper": -0.28, "slope": 0.33, "calves": 0.65},
	"Peito alto": {"ribs": 0.76, "pecs": 0.98, "shoulders": 0.49, "delts": 0.43, "lats": 0.23, "torso": 0.09, "upper": 0.27, "slope": -0.84, "neck": 0.38, "lower": -0.29},
	"Tronco longo": {"torso": 0.98, "shoulders": 0.14, "arms": 0.74, "legs": -0.58, "hips": -0.53, "abdomen": -0.19, "lats": 0.41, "calf_height": 0.75, "neck": -0.27, "waist": -0.3},
	"Pernas longas": {"torso": -0.98, "shoulders": 0.13, "neck": -0.33, "calf_height": 0.74, "calves": -0.31, "legs": -0.92, "lower": 0.19, "quads": 0.58, "arms": -0.56, "hips": -0.25},
	"Encorpado": {"neck": -0.69, "neck_width": 0.87, "waist": 0.72, "abdomen": 0.76, "pecs": 0.46, "ribs": 0.87, "shoulders": 0.41, "hips": 0.42, "lower": 0.28, "upper": 0.49, "forearms": 0.77, "cuts": -0.9, "veins": -0.8},
	"Dorsais": {"shoulders": 0.85, "lats": 1, "pecs": -0.49, "ribs": 0.54, "upper": 0.05, "neck_width": 0.41, "abdomen": -0.24, "slope": 0.47, "lower": 0.14, "forearms": 0.58, "waist": -0.33},
	"Fibroso": {"upper": -0.26, "lower": -0.18, "torso": 0.2, "neck": 0.37, "veins": 0.95, "cuts": 0.95, "biceps": 0.46, "triceps": 0.67, "hamstrings": 0.31, "ribs": -0.51, "hips": -0.67, "waist": -0.6, "calf_height": -0.75},
	"Explosivo": {"shoulders": 0.69, "upper": 0.44, "triceps": 0.68, "delts": 0.81, "hips": 0.51, "lower": 0.46, "torso": -0.45, "neck_width": 0.58, "calves": 0.69, "hamstrings": 0.92, "quads": 0.97, "abdomen": -0.2, "cuts": 0.65},
	"Pescoço forte": {"neck": -0.74, "neck_width": 1.0, "slope": 0.93, "shoulders": 0.68, "delts": 0.77, "ribs": 0.66, "forearms": 0.45, "torso": -0.48, "waist": 0.16, "upper": 0.48},
	"Tronco seco": {"pecs": -0.68, "ribs": 0.15, "waist": -0.82, "abdomen": -0.82, "cuts": 0.86, "veins": 0.46, "neck": 0.48, "torso": 0.64, "lats": -0.45, "hips": -0.25, "shoulders": -0.26, "upper": -0.52, "lower": 0.04},
	"Quadril forte": {"hips": 0.96, "waist": -0.44, "quads": 0.81, "hamstrings": 0.98, "calf_height": 0.56, "legs": 0.23, "shoulders": 0.04, "torso": 0.24, "lower": 0.72, "cuts": 0.46},
	"Antebraços": {"arms": -0.52, "forearms": 1.0, "biceps": 0.42, "triceps": 0.18, "veins": 0.95, "neck_width": 0.25, "pecs": -0.47, "hips": -0.21, "shoulders": 0.21, "lower": -0.13, "cuts": 0.35},
	"Ombros altos": {"shoulders": 0.92, "slope": -0.94, "delts": 0.88, "upper": 0.38, "arms": 0.2, "waist": -0.55, "torso": -0.32, "calf_height": -0.63, "lower": 0.2, "lats": 0.48, "pecs": 0.42},
	"Compacto em V": {"torso": -0.87, "shoulders": 0.91, "waist": -0.89, "ribs": 0.47, "lats": 0.97, "pecs": 0.76, "upper": 0.7, "lower": 0.18, "neck": -0.72, "hips": -0.5, "delts": 0.47, "cuts": 0.66},
	"Base leve": {"legs": 0.8, "lower": -0.69, "calves": -0.67, "calf_height": 0.78, "quads": -0.46, "hips": -0.63, "torso": 0.13, "waist": -0.19, "shoulders": 0.04, "upper": 0.16, "forearms": 0.37},
	"Panturrilhas": {"legs": -0.47, "calves": 1.0, "calf_height": -0.97, "lower": 0.59, "quads": 0.19, "hamstrings": 0.38, "torso": 0.34, "hips": 0.47, "waist": 0.32, "upper": -0.08, "veins": 0.56},
	"Tórax fundo": {"ribs": 0.99, "pecs": 0.82, "waist": 0.59, "abdomen": 0.32, "shoulders": 0.32, "neck_width": 0.63, "torso": 0.82, "upper": 0.53, "lats": 0.46, "calves": -0.16, "cuts": -0.52},
	"Atlético leve": {"upper": -0.29, "lower": -0.24, "shoulders": 0.43, "neck": 0.3, "waist": -0.72, "hips": 0.23, "legs": 0.52, "torso": -0.52, "delts": 0.43, "calf_height": 0.34, "cuts": 0.79, "veins": 0.29},
	"Potência": {"torso": -0.68, "neck": -0.78, "neck_width": 0.91, "shoulders": 0.8, "ribs": 0.84, "upper": 0.92, "lower": 0.95, "hips": 0.71, "hamstrings": 0.7, "forearms": 0.66, "calves": 0.59, "waist": 0.62, "abdomen": 0.24, "cuts": -0.13},
	"Braços finos": {"arms": 0.97, "shoulders": 0.23, "torso": 0.51, "neck": 0.32, "waist": -0.69, "ribs": -0.22, "forearms": -0.85, "lower": -0.27, "cuts": 0.48, "hips": -0.43, "biceps": -0.73, "triceps": -0.51, "upper": -0.53},
	"Punhos largos": {"wrists":0.97,"forearms":0.81,"delts":0.14,"arms":-0.55,"ankles":0.53,"upper":0.42,"shoulders":0.41,"waist":0.12,"neck_width":0.36,"veins":0.48,"calves":0.39,"hips":0.17},
	"Punhos finos": {"wrists":-0.98,"forearms":-0.13,"bicep_peak":0.27,"triceps":0.28,"veins":0.5,"delts":0.3,"arms":0.46,"ankles":-0.33,"shoulders":-0.15,"torso":-0.17,"neck":0.35},
	"Bíceps alto": {"bicep_peak":0.95,"biceps":0.89,"triceps":0.37,"delts":0.71,"upper":0.41,"wrists":-0.28,"neck_width":0.38,"legs":0.36,"pecs":0.56,"forearms":0.13,"cuts":0.82},
	"Bíceps longo": {"bicep_peak":-0.87,"biceps":0.78,"triceps":0.78,"forearms":0.35,"arms":0.61,"wrists":0.5,"ribs":0.28,"waist":-0.31,"ankles":-0.4,"shoulders":0.38,"torso":0.35},
	"Centro alto": {"waist_height":0.98,"waist":-0.43,"ribs":0.13,"hips":0.52,"abdomen":-0.29,"lower":0.38,"ankles":-0.55,"calf_height":0.64,"delts":0.27,"torso":-0.3,"cuts":0.42},
	"Centro baixo": {"waist_height":-0.96,"torso":0.63,"shoulders":0.24,"pecs":0.51,"neck":-0.61,"upper":0.31,"hips":0.68,"abdomen":0.62,"waist":0.41,"quads":0.5,"calves":0.42,"ankles":0.28},
	"Canela fina": {"ankles":-0.97,"legs":-0.78,"calf_height":0.86,"calves":-0.49,"lower":-0.39,"quads":0.55,"hamstrings":0.43,"hips":-0.3,"torso":-0.56,"wrists":-0.38,"cuts":0.81},
	"Base maciça": {"ankles":0.93,"legs":0.51,"calf_height":-0.91,"calves":0.65,"lower":0.89,"hips":0.43,"quads":0.52,"hamstrings":0.78,"wrists":0.49,"torso":-0.49,"upper":0.03,"abdomen":0.47,"shoulders":0.17},
	"Tronco reto": {"ribs":-0.3,"pecs":-0.49,"lats":-0.51,"waist":0.61,"hips":-0.47,"abdomen":0.13,"waist_height":-0.41,"shoulders":-0.52,"slope":-0.76,"arms":-0.47,"wrists":0.19,"ankles":0.14,"cuts":-0.41},
	"Ossatura fina": {"wrists":-0.85,"ankles":-0.88,"neck_width":-0.84,"shoulders":-0.62,"ribs":-0.51,"hips":-0.56,"upper":-0.64,"lower":-0.54,"calves":-0.4,"waist":-0.72,"forearms":-0.43,"cuts":0.67,"legs":-0.37},
	"Ossatura larga": {"wrists":0.84,"ankles":0.87,"neck_width":0.52,"shoulders":0.76,"ribs":0.75,"hips":0.86,"waist":0.71,"upper":0.34,"lower":0.28,"abdomen":0.21,"calves":0.14,"cuts":-0.24,"legs":0.26},
	"Costas largas": {"wrists":0.32,"bicep_peak":-0.47,"shoulders":0.9,"lats":0.98,"ribs":0.79,"pecs":-0.37,"slope":0.66,"waist_height":0.35,"waist":-0.3,"upper":0.3,"neck_width":0.76,"quads":0.31,"lower":-0.21},
	"Perfil esguio": {"ankles":-0.53,"wrists":-0.44,"shoulders":0.42,"waist":-0.82,"waist_height":0.34,"abdomen":-0.78,"upper":-0.6,"lower":-0.41,"torso":-0.72,"neck":0.84,"neck_width":-0.65,"ribs":-0.62,"calves":-0.46,"calf_height":0.92},
	"Trapézio alto": {"neck":-0.97,"neck_width":0.87,"slope":-0.88,"shoulders":0.39,"wrists":0.35,"bicep_peak":0.47,"upper":0.6,"triceps":0.51,"forearms":0.56,"ribs":0.28,"waist_height":-0.37,"delts":0.28,"lats":0.55,"torso":0.57},
	"Posteriores": {"hamstrings":0.98,"quads":0.17,"lower":0.72,"ankles":0.29,"calves":0.57,"calf_height":0.76,"legs":0.84,"hips":0.76,"waist":-0.23,"waist_height":0.39,"ribs":-0.34,"shoulders":-0.11,"torso":-0.24,"upper":-0.18,"cuts":0.66},
}
const NEW_BUILDS := ["Punhos largos","Punhos finos","Bíceps alto","Bíceps longo","Centro alto","Centro baixo","Canela fina","Base maciça","Tronco reto","Ossatura fina","Ossatura larga","Costas largas","Perfil esguio","Trapézio alto","Posteriores"]
const PREVIOUS_BUILDS := ["Pescoço forte", "Tronco seco", "Quadril forte", "Antebraços", "Ombros altos", "Compacto em V", "Base leve", "Panturrilhas", "Tórax fundo", "Atlético leve", "Potência", "Braços finos"]
const BUILD_NAMES := ["Cintura fina", "Base larga", "Peito alto", "Tronco longo", "Pernas longas", "Encorpado", "Dorsais", "Fibroso", "Explosivo"] + PREVIOUS_BUILDS + NEW_BUILDS
const AXES := ["width", "length", "jaw", "chin", "cheek", "eyes", "spacing", "lid", "nose", "bridge", "tip", "mouth", "lips", "asym", "shoulders", "torso", "arms", "legs", "hips", "neck", "hands", "feet", "upper", "lower", "abdomen", "density", "volume", "growth"]
# Estes eixos não entram no sorteio do genoma v1. A mesma semente também funciona em saves antigos.
const JOINT_AXES := ["wrists", "ankles", "bicep_peak", "waist_height"]
const DETAILS := ["brow", "brow_gap", "slant", "orbit", "ears", "neck_width", "delts", "forearms", "calves", "ribs",
	"pecs", "lats", "biceps", "triceps", "quads", "hamstrings", "calf_height", "waist", "cuts", "veins", "slope"] + JOINT_AXES


## Semente do corpo de quem ganhou outro rosto (`MirrorWorld.disguise`).
const BORN := "porte_de"


static func genome(seed_value: int, salt: int = 0) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed_value, "identity-v1", salt])
	var g := {"v": VERSION}
	for key: String in AXES:
		g[key] = snappedf(clampf(r.randfn(0.0, 0.56), -1.0, 1.0), 0.001)
	return g

static func resolve(seed_value: int, look: Dictionary) -> Dictionary:
	seed_value = int(look.get("semente", seed_value))
	var g: Dictionary = (look.get("dna", {}) as Dictionary).duplicate()
	if g.is_empty():
		g = genome(seed_value)
	for key: String in AXES:
		g[key] = clampf(float(look.get("an_" + key, g.get(key, 0.0))), -1.0, 1.0)
	# Um modelo aplicado antes dos novos controles já tinha todos os
	# eixos de massa e proporção gravados. Preservar o neutro nesses casos.
	var custom := look.has("an_torso") and look.has("an_forearms") and look.has("an_calf_height") and look.has("an_waist")
	for axis: String in DETAILS:
		var value := (float(hash([seed_value, axis]) % 2001) / 1000.0 - 1.0) * 0.48
		if custom and axis in JOINT_AXES:
			value = 0.0
		g[axis] = clampf(float(look.get("an_" + axis, value)), -1.0, 1.0)
	if look.has("body_kg"):
		# A mistura mantém variação individual, sem depender da ordem de criação do elenco.
		var h := hash([seed_value, "porte"])
		# As novas proporções alcançam um quinto das sementes. Os grupos
		# anteriores mantêm os mesmos índices e aceitam correções manuais.
		var old_count := BUILD_NAMES.size() - PREVIOUS_BUILDS.size() - NEW_BUILDS.size()
		var name: String = BUILD_NAMES[h % old_count]
		if hash([seed_value, "porte-196"]) % 4 == 0:
			name = PREVIOUS_BUILDS[hash([seed_value, "modelo-196"]) % PREVIOUS_BUILDS.size()]
		if hash([seed_value, "porte-210"]) % 5 == 0:
			name = NEW_BUILDS[hash([seed_value, "modelo-210"]) % NEW_BUILDS.size()]
		var model: Dictionary = BUILDS[name]
		var amount := lerpf(0.32, 0.72, float((h >> 9) % 257) / 256.0)
		for axis: String in model:
			if not look.has("an_" + axis) and not (custom and axis in JOINT_AXES):
				g[axis] = lerpf(float(g[axis]), float(model[axis]), amount)
	# Só os novos atletas gerados trazem os índices. A edição de um modelo
	# inteiro e os controles individuais continuam tendo a última palavra.
	if not custom and look.has("treino"):
		_training(g, look)
	if look.has(BORN):
		# Personagem do mundo fictício: o rosto é da semente nova e o corpo, da semente do atleta que o inspirou.
		var before := look.duplicate()
		before.erase(BORN)
		before.erase("semente")
		var body := resolve(int(look[BORN]), before)
		for axis: String in AXES + DETAILS:
			if axis not in RealPhotos.HEAD_AXES:
				g[axis] = body[axis]
	return g


static func _training(g: Dictionary, look: Dictionary) -> void:
	var t: Variant = look.treino
	if not t is Array or t.size() < 4:
		return
	var grip := float(t[0]) * 0.01
	var hands := float(t[1]) * 0.01
	var kicks := float(t[2]) * 0.01
	var frame := float(t[3]) * 0.01
	var muscle := clampf((float(look.get("ms", 0.55)) - 0.55) / 0.3, -1.0, 1.0)
	var fat := clampf((float(look.get("bf", 0.16)) - 0.16) / 0.14, -1.0, 1.0)
	var traps := clampf((float(look.get("tr", 0.35)) - 0.35) / 0.38, -1.0, 1.0)
	# Variar o volume sem esticar os ossos. Cada região preserva boa parte
	# da variação de nascença, inclusive em dois atletas da mesma escola.
	var shape := {
		"upper": 0.32 * muscle + 0.14 * frame + 0.07 * grip,
		"lower": 0.26 * muscle + 0.15 * frame + 0.14 * kicks,
		"abdomen": 0.48 * fat + 0.1 * frame, "waist": 0.36 * fat + 0.13 * frame,
		"neck_width": 0.33 * traps + 0.10 * grip, "slope": -0.21 * traps,
		"forearms": 0.28 * grip + 0.13 * muscle, "lats": 0.23 * grip + 0.15 * muscle,
		"biceps": 0.15 * grip + 0.2 * muscle, "delts": 0.20 * hands + 0.17 * muscle,
		"triceps": 0.25 * hands + 0.15 * muscle, "calves": 0.17 * kicks + 0.14 * frame,
		"quads": 0.25 * kicks + 0.18 * muscle, "hamstrings": 0.16 * kicks + 0.17 * muscle,
		"cuts": 0.2 * muscle - 0.37 * fat, "veins": 0.14 * muscle - 0.29 * fat,
	}
	# Ombros e punhos partilham a ossatura. Ganhos no tronco e nas
	# pernas se compensam, sem somar massa a todas as regiões de uma vez.
	if t.size() >= 10:
		var breadth := float(t[4])*0.01
		var leverage := float(t[5])*0.01
		var trunk := float(t[6])*0.01
		var upper := float(t[7])*0.01
		var taper := float(t[8])*0.01
		var insertion := float(t[9])*0.01
		shape.merge({
			"shoulders": 0.39*breadth+0.22*leverage+0.31*taper,
			"hips": 0.32*breadth-0.22*taper-0.13*upper,
			"ribs": 0.33*breadth+0.14*taper, "wrists":0.54*breadth-0.11*leverage,
			"ankles": 0.47*breadth-0.15*upper, "torso":0.52*trunk,
			"arms": -0.38*leverage, "legs":0.27*trunk+0.15*insertion,
			"waist_height": -0.36*trunk, "bicep_peak":0.49*insertion,
			"calf_height":0.45*insertion-0.08*trunk,
			"pecs":0.24*upper+0.12*breadth+0.11*hands,
		})
		shape.upper += 0.29*upper
		shape.lower -= 0.29*upper
		shape.waist += 0.16*breadth-0.26*taper
		shape.lats += 0.24*taper
		shape.forearms += 0.19*breadth
		shape.delts += 0.22*upper
		shape.quads -= 0.18*upper
		shape.calves -= 0.14*upper+0.16*insertion
	for axis: String in shape:
		if not look.has("an_" + axis):
			g[axis] = clampf(float(g[axis]) * 0.84 + float(shape[axis]), -1.0, 1.0)


## Os detalhes locais vêm depois dos limites de proporção do gerador. Edição manual tem prioridade.
static func details(f: Dictionary, look: Dictionary) -> void:
	var g: Dictionary = f.dna
	# A pose da fotografia tem sua própria semente e não altera o genoma nem o rosto no octógono.
	var camera := RandomNumberGenerator.new()
	camera.seed = int(f.texture_seed) ^ 0xd21a
	# Postura de ficha: olha para o fotógrafo, com variações de até seis
	# graus. Os controles manuais conservam toda a amplitude da câmera.
	var turn := 0.372 * pow(camera.randf(), 1.28) * (-1.0 if camera.randf() < 0.5 else 1.0)
	f.portrait_turn = clampf(float(look.get("portrait_turn", turn)), -1.0, 1.0)
	f.portrait_roll = clampf(float(look.get("portrait_roll", camera.randf_range(-0.216, 0.216))), -1.0, 1.0)
	f.portrait_pitch = clampf(float(look.get("portrait_pitch", camera.randf_range(-0.235, 0.317))), -1.0, 1.0)
	f.brow_t = clampf(float(f.brow_t) * (1.0 + 0.46 * g.brow), 0.027, 0.12)
	f.brow_gap = clampf(float(f.brow_gap) + 0.055 * g.brow_gap, 0.115, 0.265)
	f.eye_tilt = clampf(float(f.eye_tilt) + 0.058 * g.slant, -0.078, 0.096)
	f.deep = clampf(float(f.deep) + 0.46 * g.orbit, 0.16, 1.42)
	f.ear = clampf(float(f.ear) * (1.0 + 0.21 * g.ears), 0.7, 1.32)
	f.neck_w = clampf(float(f.neck_w) * (1.0 + 0.17 * g.neck_width), 0.44, 1.0)
	if look.has("cauliflower"):
		f.cauli = clampf(float(look.cauliflower), 0.0, 1.0)
	if look.has("deviation"):
		f.nose_dx = clampf(float(look.deviation), -1.0, 1.0) * 0.096
		f.nose_dx_t = 0.0
	if look.has("marks"):
		f.scar = false
		f.erase("scar_brow")
		if int(look.marks) in [1, 2]:
			f.scar = true
			f.scar_brow = -1.0 if int(look.marks) == 1 else 1.0
		elif int(look.marks) == 3:
			f.scar = true
			f.scar_pos = Vector2(0.54, 0.27)
	if look.has("freckle"):
		f.freckles = int(look.freckle) == 1
	if look.has("stubble_tone"):
		var tint := FaceGen.HAIR_COLORS[clampi(int(look.stubble_tone), 0, FaceGen.HAIR_COLORS.size() - 1)]
		f.beard_col = tint.lerp(f.skin, 0.07)


static func apply(f: Dictionary, seed_value: int, age: int, look: Dictionary) -> void:
	var g := resolve(seed_value, look)
	f["dna"] = g
	if look.has(BORN):
		f[BORN] = true
	# O neurocrânio, maxila e mandíbula conservam relações, sem prender a mesma silhueta.
	var width := float(g.width)
	var length := float(g.length)
	var jaw := float(g.jaw)
	f.fh *= 1.0 + length * 0.09
	f.fw *= 1.0 + width * 0.15 - length * 0.035
	f.fw = clampf(f.fw, f.fh * 0.69, f.fh * 0.91)
	f.jaw = clampf(f.jaw + jaw * 0.13 + width * 0.025, 0.64, 0.94)
	f.chin_width = clampf(float(f.get("chin_width", 1.0)) + g.chin * 0.23 + jaw * 0.08, 0.78, 1.23)
	f.chin_len = clampf(float(f.get("chin_len", 0.0)) + g.chin * 0.065 + length * 0.03, -0.1, 0.14)
	f.chin_sq = clampf(f.chin_sq, 1.15, 2.5)
	f.jaw_v = clampf(f.jaw_v, 0.46, 0.65)
	f.cheek_w = clampf(f.cheek_w + g.cheek * 0.085 + width * 0.025, 0.85, 1.16)
	f.cheekbone = clampf(f.cheekbone + g.cheek * 0.22, 0.0, 1.0)
	f.eye_dx = clampf(f.eye_dx + g.spacing * 0.065, 0.32, 0.56)
	f.eye_w = clampf(f.eye_w * (1.0 + g.eyes * 0.19), 0.18, minf(0.32, f.eye_dx * 0.65))
	f.eye_h = clampf(f.eye_h * (1.0 + g.lid * 0.26), 0.065, 0.17)
	f.deep = clampf(f.deep + g.lid * 0.17, 0.0, 1.0)
	f.nose_w = clampf(f.nose_w * (1.0 + g.nose * 0.28), 0.105, 0.35)
	f.bridge = clampf(f.bridge + g.bridge * 0.22, 0.2, 1.4)
	f.bridge_w = clampf(f.bridge_w * (1.0 + g.nose * 0.15), 0.04, 0.17)
	f.nose_len = clampf(f.nose_len + g.bridge * 0.055 + length * 0.02, 0.21, 0.44)
	f.nose_up = clampf(float(f.get("nose_up", 0.0)) + g.tip * 0.2, -0.16, 0.55)
	f.nose_tip = clampf(f.nose_tip * (1.0 + g.tip * 0.23), 0.15, 1.3)
	f.mouth_w = clampf(f.mouth_w * (1.0 + g.mouth * 0.22), maxf(0.24, f.nose_w * 1.1), 0.47)
	f.mouth_y = clampf(f.mouth_y + length * 0.018, f.nose_len + 0.16, 0.68)
	f.lip_u = clampf(f.lip_u * (1.0 + g.lips * 0.36), 0.015, 0.08)
	f.lip_l = clampf(f.lip_l * (1.0 + g.lips * 0.32), 0.024, 0.11)
	f.asym = float(f.get("asym", 0.0)) + g.asym * 0.65
	f.neck_w *= 1.0 + g.neck * 0.11
	var fat := float(f.get("body_fat", 0.15))
	var height := maxf(1.4, float(look.get("body_h", 178)) / 100.0)
	f["stature_cm"] = float(look.get("body_h", 178.0))
	f["weight_kg"] = float(look.get("body_kg",77.0))
	var bmi := float(f.weight_kg) / (height * height)
	if look.has("body_kg"):
		f.build = clampf(f.build * 0.6 + (bmi - 18.0) / 18.0 * 0.4, 0.05, 1.0)
		fat = clampf(fat + maxf(0.0, bmi - 30.0) * 0.008, 0.04, 0.65)
		f.body_fat = fat
	f.fat = clampf(f.fat + (fat - 0.16) * 0.45, 0.0, 0.85)
	f["hair_density"] = clampf(0.82 + g.density * 0.22 - maxf(0.0, age - 37.0) * 0.003, 0.35, 1.0)
	f["hair_volume"] = 1.0 + g.volume * 0.34
	f["beard_density"] = clampf(0.76 + g.growth * 0.27 + minf(0.12, (age - 23.0) * 0.008), 0.25, 1.0)
	f.beard_patch = clampf(float(f.get("beard_patch", 0.0)) + maxf(0.0, -g.growth) * 0.48, 0.0, 0.85)
	# A proporção de pernas compensa o tronco. Altura total e envergadura continuam físicas.
	var torso: float = 1.0 + g.torso * 0.12
	f["anatomy"] = {
		"shoulders": 1.0 + g.shoulders * 0.16, "chest": 1.0 + g.upper * 0.14,
		"torso": torso, "leg_length": 1.0 - (torso - 1.0) * 2.55 / 3.7,
		# Nos ajustes manuais e medidos, usar toda a faixa de segurança do esqueleto.
		"arm_split": g.arms * (0.30 if look.has("an_arms") else 0.12),
		"leg_split": g.legs * (0.25 if look.has("an_legs") else 0.13),
		"hips": 1.0 + g.hips * 0.15, "neck": 1.0 + g.neck * 0.23,
		"hands": 1.0 + g.hands * 0.18, "feet": 1.0 + g.feet * 0.18,
		"neck_width": 1.0 + g.neck_width * 0.17, "ribs": 1.0 + g.ribs * 0.105,
		"delts": 1.0 + g.delts * 0.17, "forearms": 1.0 + g.forearms * 0.22,
		"calves": 1.0 + g.calves * 0.2,
		"wrists": 1.0 + g.wrists * 0.165, "ankles": 1.0 + g.ankles * 0.147,
		"bicep_peak": g.bicep_peak * 0.107, "waist_height": g.waist_height * 0.135,
		"pecs": 1.0 + g.pecs * 0.24, "lats": 1.0 + g.lats * 0.18,
		"biceps": 1.0 + g.biceps * 0.22, "triceps": 1.0 + g.triceps * 0.19,
		"quads": 1.0 + g.quads * 0.18, "hamstrings": 1.0 + g.hamstrings * 0.17,
		"calf_height": g.calf_height * 0.093, "waist": 1.0 + g.waist * 0.14,
		"slope":g.slope * 0.07, "cuts":g.cuts, "veins":g.veins,
		"upper": 1.0 + g.upper * 0.18, "lower": 1.0 + g.lower * 0.2,
		"abdomen": 1.0 + g.abdomen * (0.12 + fat * 0.3),
	}
	if look.get("mc") is Array and (look.mc as Array).size() == AthleteAnatomy.MEASURED.size():
		# 3.82: corpo medido na foto de corpo inteiro. O antebraço é lido em relação ao braço.
		f.anatomy["medida"] = look.mc
		f.anatomy["forearms"] = clampf(1.0 + AthleteAnatomy.measured(f, "forearm") - AthleteAnatomy.measured(f, "arm"), 0.8, 1.22)
	if look.has(AthleteAnatomy.LENT):
		var lent := AthleteAnatomy.frame_ok(look[AthleteAnatomy.LENT])
		if not lent.is_empty():
			f.anatomy = lent

static func signature(f: Dictionary) -> PackedFloat32Array:
	return PackedFloat32Array([float(f.fw) / float(f.fh), f.jaw, f.chin_width * 0.7,
		f.eye_dx * 2.0, f.eye_h * 5.0, f.nose_w * 2.0, f.nose_len * 2.0,
		f.mouth_w * 2.0, f.lip_l * 7.0, f.cheek_w, float(f.skin_i) / 10.0])

static func _bucket(s: PackedFloat32Array) -> Vector2i:
	return Vector2i(floori(s[0] * 10), floori(s[10] * 10))

static func _add(index: Dictionary, s: PackedFloat32Array) -> void:
	var key := _bucket(s)
	if not index.has(key):
		index[key] = {"all":[], "a":PackedVector4Array(), "b":PackedVector4Array(), "c":PackedVector4Array()}
	var group: Dictionary = index[key]
	group.all.append(s)
	group.a.append(Vector4(s[4], s[5], s[6], s[8]))
	group.b.append(Vector4(s[1], s[2], s[3], s[7]))
	group.c.append(Vector4(s[0], s[9], s[10], 0.0))

## Índice pertence ao mundo, nunca global. Saves antigos o reconstroem uma vez.
static func assign(w: GameWorld, f: Fighter) -> void:
	sync(f)
	if not w.has_meta(&"visual_index"):
		w.set_meta(&"visual_index", _build_index(w))
	var index: Dictionary = w.get_meta(&"visual_index")
	var best := -1.0
	var best_sq := -1.0
	var chosen := {}
	var chosen_sig := PackedFloat32Array()
	var age := w.age_of(f)
	# O rosto antes do genoma não muda entre as tentativas: monta uma vez e refaz só o final.
	var base := FaceGen.features_base(f.face_seed, f.eth, age, f.look)
	for attempt in 8:
		f.look["dna"] = genome(f.face_seed, attempt)
		var feat := base.duplicate()
		FaceGen.features_finish(feat, f.face_seed, age, f.look)
		var s := signature(feat)
		# Acima de 0,075 a primeira tentativa já serve. Uma distância que
		# não supera a melhor descartaria a tentativa mesmo na busca completa.
		var sq := _nearest_sq(index, s, best_sq, 0.075 * 0.075 * s.size() + 1e-12)
		var nearest := sqrt(sq / s.size())
		if nearest > best:
			best = nearest
			best_sq = sq
			chosen = f.look.dna
			chosen_sig = s
		if nearest >= 0.075:
			break
	f.look.dna = chosen
	_add(index, chosen_sig)


## Save aberto remonta o índice uma vez, no primeiro lutador novo: um rosto inteiro para cada
## lutador do mundo (mais de mil, quase um segundo de engasgo no meio da semana). Com quatro núcleos
## ou mais os rostos saem em paralelo, cada um na sua caixinha; a entrada no índice segue a ordem
## de sempre, então o índice é o mesmo (1.64).
static func _build_index(w: GameWorld) -> Dictionary:
	var list: Array = w.fighters.values()
	var ages := PackedInt32Array()
	var out: Array = []
	for o: Fighter in list:
		ages.append(w.age_of(o))
		out.append({})
	var job := func(i: int) -> void:
		var o: Fighter = list[i]
		(out[i] as Dictionary)["s"] = signature(FaceGen.features(o.face_seed, o.eth, ages[i], o.look))
	if list.size() >= 64 and Career.parallel_fights:
		# Os primeiros, homens e mulheres, na thread principal: enchem os caches preguiçosos do FaceGen e fixam os
		# tipos de cada conta antes das outras (ver Career._warm_fights).
		var left := {false: 12, true: 12}
		for i in list.size():
			var fem: bool = (list[i] as Fighter).is_female()
			if int(left[fem]) > 0:
				left[fem] = int(left[fem]) - 1
				job.call(i)
			elif left[false] + left[true] == 0:
				break
		var gid := WorkerThreadPool.add_group_task(job, list.size(), -1, true, "índice visual")
		WorkerThreadPool.wait_for_group_task_completion(gid)
	else:
		for i in list.size():
			job.call(i)
	var index := {}
	for box: Dictionary in out:
		_add(index, box["s"])
	return index


## Os vetores servem só para descartar quem já está longe. A folga cobre
## o arredondamento de float32. Para todo rosto que pode decidir a escolha,
## preserva a soma em precisão dupla, na ordem dos 11 traços originais.
static func _nearest_sq(index: Dictionary, s: PackedFloat32Array, reject_sq := -1.0, limit := INF) -> float:
	var bucket := _bucket(s)
	var low := limit
	var bound := low * 1.00001 + 1e-12
	var a := Vector4(s[4], s[5], s[6], s[8])
	var b := Vector4(s[1], s[2], s[3], s[7])
	var c := Vector4(s[0], s[9], s[10], 0.0)
	for dx in [0, -1, 1]:
		for dy in [0, -1, 1]:
			var group: Variant = index.get(bucket + Vector2i(dx, dy))
			if group == null:
				continue
			var va: PackedVector4Array = group.a
			var vb: PackedVector4Array = group.b
			var vc: PackedVector4Array = group.c
			for i in va.size():
				var partial := a.distance_squared_to(va[i])
				if partial > bound:
					continue
				partial += b.distance_squared_to(vb[i])
				if partial > bound or partial + c.distance_squared_to(vc[i]) > bound:
					continue
				var old: PackedFloat32Array = group.all[i]
				var d := 0.0
				for j in s.size():
					var e := s[j] - old[j]
					d += e * e
				if d <= reject_sq:
					return d
				if d < low:
					low = d
					bound = low * 1.00001 + 1e-12
	return low


static func sync(f: Fighter) -> void:
	f.look["body_h"] = f.height_cm
	f.look["body_kg"] = snappedf(f.natural_kg, 0.01)
