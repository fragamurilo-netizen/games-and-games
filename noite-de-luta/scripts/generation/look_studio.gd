extends RefCounted
## O estúdio propõe apenas as chaves que o editor já sabe gravar. As três
## colunas usam sorteios próprios por grupo. Ao proteger o nariz, por exemplo,
## as sugestões de olhos permanecem no lugar. Nenhuma consulta usa o RNG da luta.
const AREAS := {"face":"Forma", "eyes":"Olhos", "nose":"Nariz", "mouth":"Boca", "hair":"Cabelo", "beard":"Barba", "makeup":"Maquiagem", "body":"Corpo"}
const PARTS := {
	"face": ["fs", "cn", "an_width", "an_length", "an_jaw", "an_chin", "an_cheek"],
	"eyes": ["es", "bw", "an_eyes", "an_spacing", "an_lid", "an_brow", "an_brow_gap", "an_slant", "an_orbit"],
	"nose": ["ns", "an_nose", "an_bridge", "an_tip"],
	"mouth": ["mt", "an_mouth", "an_lips"],
	"hair": ["hs", "an_density", "an_volume"],
	"beard": ["bd", "an_growth"],
	"makeup": ["mk", "sd", "lp"]
}
# Cada linha relaciona silhuetas vizinhas a um conjunto de alvos contínuos.
# Os alvos são moderados porque o tipo base já afeta a região.
const SHAPES := {
	"face": [
		["Oval", [0,16,18,23], [0,7,10], [-0.21,0.37,-0.20,-0.15,0.07]],
		["Angular", [2,7,13,21], [5,6,8], [0.27,0.15,0.49,0.34,-0.18]],
		["Compacto", [1,14,15,29], [1,7,0], [0.31,-0.51,0.01,-0.11,0.27]],
		["Maçãs altas", [4,12,20,27], [0,3,4], [-0.08,0.19,-0.22,-0.23,0.56]],
		["Alongado", [5,8,25,28], [0,1,3], [-0.32,0.52,0.13,0.07,-0.06]],
		["Queixo forte", [6,10,19,24], [3,5,11], [0.14,-0.08,0.51,0.42,-0.13]]
	],
	"eyes": [
		["Amendoados", [0,21,30,31,46], [1,8,12,19], [0.15,0.14,0.09,0.08,0.11,0.41,-0.15]],
		["Abertos", [1,14,15,47], [2,10,12], [0.44,0.09,-0.37,-0.27,0.29,-0.02,-0.31]],
		["Profundos", [5,24,28,45,49], [3,6,17], [-0.09,-0.05,0.24,0.31,-0.26,0.07,0.47]],
		["Horizontais", [2,32,34,48], [1,14,16], [-0.31,0.22,0.17,0.04,0.08,-0.13,0.10]],
		["Arco alto", [22,36,39,55], [2,13,19], [0.21,-0.19,0.33,-0.06,0.31,0.23,0.06]],
		["Prega suave", [16,33,37,44], [0,12,15], [0.14,0.05,-0.17,0.21,0.17,-0.33,-0.03]]
	],
	"nose": [
		["Reto", [0,7,32,60], [], [-0.09,0.31,-0.27]],
		["Ponte alta", [3,18,43,46,56], [], [-0.18,0.51,0.17]],
		["Arredondado", [2,21,38,45], [], [0.18,-0.14,0.39]],
		["Base larga", [4,14,16,36,55], [], [0.49,0.09,0.08]],
		["Ponta fina", [5,26,34,48], [], [-0.41,0.17,-0.42]],
		["Ponte baixa", [6,17,28,47], [], [0.31,-0.47,-0.11]]
	],
	"mouth": [
		["Arco marcado", [7,12,26,41], [], [0.08,0.22]],
		["Lábios cheios", [2,10,11,34,42], [], [-0.07,0.47]],
		["Linha fina", [1,8,37,54], [], [0.17,-0.42]],
		["Estreita", [4,13,33,46], [], [-0.53,0.11]],
		["Larga", [3,22,32,48], [], [0.51,-0.13]],
		["Arco suave", [17,27,28,36], [], [-0.22,-0.15]]
	]
}


static func areas(female: bool) -> Array:
	var result := AREAS.keys()
	result.erase("beard" if female else "makeup")
	return result


static func area_of(key: String) -> String:
	for group: String in PARTS:
		if key in PARTS[group]:
			return group
	return "body" if key.begins_with("an_") and key not in ["an_asym", "an_ears"] else ""


static func _mix(values: Dictionary, dna: Dictionary, axis: String, target: float, power: float) -> void:
	values["an_" + axis] = snappedf(lerpf(float(dna[axis]), clampf(target, -0.92, 0.92), power), 0.001)


static func _draw(rng: RandomNumberGenerator, items: Array, skip: int = -1) -> int:
	var options := items.duplicate()
	options.erase(skip)
	return int(options[rng.randi_range(0, options.size() - 1)])


static func _grooming(group: String, rng: RandomNumberGenerator, feat: Dictionary, fem: bool, power: int) -> Array:
	var hair := group == "hair"
	var current := int(feat.style if hair else feat.beard)
	var tex := clampi(int(feat.texture), 0, FaceGen.FEM_STYLE_W.size() - 1)
	var weights := []
	if hair and not fem:
		weights = FaceGen._style_weights(feat.eth, tex, feat.age)
	var ranked := []
	for i in (FaceGen.HAIR_STYLES.size() if hair else FaceGen.BEARDS.size()):
		if i == current:
			continue
		var odds := 1.0
		if hair:
			odds = float(FaceGen.FEM_STYLE_W[tex].get(i, 0.0)) if fem else float(weights[i])
			if power < 50:
				var cut := HairShape.of(i)
				var now := HairShape.of(current)
				if (int(cut.bun) == 0) != (int(now.bun) == 0) or (int(cut.rows) == 0) != (int(now.rows) == 0):
					odds *= 0.08
		else:
			var distance := absi(HairShape.beard(i) - HairShape.beard(current))
			if power < 50 and distance > 1:
				continue
			if i in FaceGen.BEARD_GROWN or i in FaceGen.BEARD_PLAIN:
				odds *= 3.0
		if odds > 0.0:
			ranked.append([i, pow(maxf(rng.randf(), 0.00001), 1.0 / sqrt(odds))])
	ranked.sort_custom(func(a, b): return a[1] > b[1])
	return ranked.slice(0, 3)


static func proposals(actor: Fighter, feat: Dictionary, frames: Dictionary, active: Array, power: int, ticket: int) -> Array:
	var result := [{}, {}, {}]
	var fem := actor.is_female()
	var amount := clampf(power * 0.01, 0.0, 1.0)
	for area: String in areas(fem):
		if not area in active or amount <= 0.0:
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([actor.face_seed, ticket, area])
		var options := []
		if area in SHAPES:
			options = SHAPES[area].duplicate()
		elif area == "body":
			options = frames.keys()
		elif area in ["hair", "beard"]:
			options = _grooming(area, rng, feat, fem, power)
		elif area == "makeup":
			options = [0, 1, 2, 3]
			options.erase(int(feat.get("makeup", 0)))
		for row: Dictionary in result:
			if options.is_empty():
				break
			var value: Variant = options.pop_front() if area in ["hair","beard"] else options.pop_at(rng.randi_range(0, options.size()-1))
			var changes := {}
			var label := ""
			if area in SHAPES:
				var keys: Array = PARTS[area]
				var start := 1 if value[2].is_empty() else 2
				label = value[0]
				var kind := _draw(rng, value[1], int(feat[{"face":"face_shape", "eyes":"eye_shape", "nose":"nose_type", "mouth":"mouth_type"}[area]]))
				var second := _draw(rng, value[2]) if start == 2 else 0
				if power >= 50:
					changes[keys[0]] = kind
				if power >= 80 and start == 2:
					changes[keys[1]] = second
				for i in value[3].size():
					_mix(changes, feat.dna, keys[start + i].trim_prefix("an_"), float(value[3][i]) + rng.randf_range(-0.13, 0.13), amount)
			elif area == "body":
				label = value
				for axis: String in frames[value]:
					_mix(changes, feat.dna, axis, float(frames[value][axis]), amount)
			elif area == "makeup":
				changes.mk = int(value)
				label = FaceGen.MAKEUP_NAMES[value]
				if value != 0 and power >= 50:
					changes.lp = rng.randi_range(0, FaceGen.LIP_COLORS.size()-1)
					if power >= 80:
						changes.sd = rng.randi_range(0, FaceGen.SHADOW_COLORS.size()-1)
			else:
				var hair := area == "hair"
				label = FaceGen.HAIR_STYLES[value[0]] if hair else FaceGen.BEARDS[value[0]]
				changes["hs" if hair else "bd"] = value[0]
				for axis: String in (["density", "volume"] if hair else ["growth"]):
					_mix(changes, feat.dna, axis, rng.randf_range(-0.5, 0.72), amount)
			row[area] = {"label":label, "values":changes}
	return result


static func values(row: Dictionary) -> Dictionary:
	var out := {}
	for part: Dictionary in row.values():
		out.merge(part.values)
	return out
