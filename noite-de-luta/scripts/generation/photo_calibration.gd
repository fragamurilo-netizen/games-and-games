extends RefCounted
## Ajuste local das guias à anatomia da ficha. Nenhuma imagem ou ponto
## vira parte da ficha, só controles que o desenho e a malha já leem.
const FRONT := [
	[["altura", "temporas"], ["fw", "temple_width"]],
	[["mandibula", "mandibula_baixa", "queixo_largura"], ["jaw", "jaw_v", "chin_width"]],
	[["altura", "queixo", "testa_altura"], ["fh", "forehead"]],
	[["olhos_dist", "olhos_canto"], ["eye_dx"]],
	[["nariz", "narinas", "nariz_altura"], ["nose_len", "nose_w"]],
	[["boca", "boca_altura"], ["mouth_w", "mouth_y"]],
	[["temporas", "testa"], ["cheek_w"]],
	[["olho", "olhos_canto", "inclinacao"], ["eye_w"]],
	[["olho", "olhos_canto", "inclinacao"], ["eye_w"]],
	[["abertura"], ["eye_h"]],
	[["labio_sup", "labio_inf"], ["lip_u", "lip_l"]],
	[["testa_altura"], ["forehead"]],
]
# Guia, controle de VisualIdentity, dimensão do mesmo AthleteAnatomy usado na luta.
# A largura da coxa afeta também a panturrilha, então resolve primeiro a coxa.
const BODY := [[0,"shoulders","shoulder"], [1,"waist","waist"], [2,"hips","hips"],
	[4,"neck_width","neck"], [5,"ribs","chest"], [7,"lower","thigh"], [8,"calves","calf"]]
const SIDE := [[2,"tip","nose_tip_projection"], [3,"chin","chin_pad"]]


static func fit(models: Array, changes: Dictionary, f: Fighter, w: GameWorld, power: float, consensus: Callable) -> Dictionary:
	if models.is_empty() or power <= 0.0 or RealPhotos.real_identity(f, w):
		return {}
	var look := RealPhotos.model_look(f, w)
	var seed_value := int(look.get("semente", f.face_seed))
	var eth := int(look.get("base_visual", f.eth))
	var age := w.age_of(f) if w != null else 28
	if models[0].body:
		return _body(models, changes, f, seed_value, eth, age, look, power, consensus)
	var samples := []
	var locked := {}
	var skip := {}
	for model in models:
		if model.profile:
			continue
		if not model.auto.is_empty():
			samples.append(model.auto)
		# A revisão do jogador tem precedência sobre o detector.
		for i in FRONT.size():
			if model.confirmed.has(i) or model.excluded.has(i):
				for key: String in FRONT[i][0]:
					skip[key] = true
				for key: String in FRONT[i][1]:
					locked[key] = true
	var prior: Dictionary = look.get("fxf", {})
	var fine := prior.duplicate()
	var report := {"front":0, "profile":0}
	if not samples.is_empty():
		var goal := PhotoModel.targets(PhotoModel.combine(samples))
		for key: String in skip:
			goal.erase(key)
		if not goal.is_empty():
			var trial := look.merged(changes, true)
			var solution := PhotoModel.solve_fine(seed_value, eth, age, trial, goal)
			if solution.has("fxf"):
				for key: String in PhotoModel._fx_keys:
					if locked.has(key):
						continue
					var value := snappedf(lerpf(float(prior.get(key, 1.0)), float(solution.fxf.get(key, 1.0)), power), 0.001)
					if is_equal_approx(value, 1.0):
						fine.erase(key)
					else:
						fine[key] = value
				var before := _error(PhotoModel.predict(seed_value, eth, age, trial), goal)
				trial.fxf = fine
				var after := _error(PhotoModel.predict(seed_value, eth, age, trial), goal)
				if after < before:
					report.front = goal.size()
					report.before = before
					report.after = after
				else:
					fine = prior.duplicate()
	# A vista de lado informa profundidade, não a altura frontal do queixo.
	for item: Array in SIDE:
		var values := []
		var weights := []
		for model in models:
			if model.profile and model.confirmed.has(item[0]):
				values.append(model.targets()[item[1]])
				weights.append(model.assess().score)
		if not values.is_empty():
			var target := 1.0 + 0.16 * float(consensus.call(values, weights))
			fine[item[2]] = snappedf(lerpf(float(prior.get(item[2], 1.0)), target, power), 0.001)
			report.profile += 1
	if fine != prior:
		changes.fxf = fine
	return report


static func _error(prediction: Dictionary, goal: Dictionary) -> float:
	var score := 0.0
	for key: String in goal:
		var target: Vector2 = goal[key]
		score += pow((float(prediction[key]) - target.x) / maxf(0.0005, target.y), 2)
	return sqrt(score / goal.size())


static func _ratio(face: Dictionary, f: Fighter, part: String) -> float:
	var dims := AthleteAnatomy.measure(face, f.height_cm, f.reach_cm)
	var width := float(dims.shoulder_span) if part == "shoulder" else 2.0 * float(dims.volumes[part])
	return width / float(dims.heads)


static func _body(models: Array, changes: Dictionary, f: Fighter, seed_value: int, eth: int, age: int, look: Dictionary, power: float, consensus: Callable) -> Dictionary:
	var trial := look.merged(changes, true)
	var base := FaceGen.features(seed_value, eth, age, look)
	var face := FaceGen.features(seed_value, eth, age, trial)
	if face.anatomy.has("medida"):
		return {}
	var low := trial.duplicate()
	var high := trial.duplicate()
	for item: Array in BODY:
		low["an_" + item[1]] = -1.0
		high["an_" + item[1]] = 1.0
	var min_shape: Dictionary = FaceGen.features(seed_value, eth, age, low).anatomy
	var max_shape: Dictionary = FaceGen.features(seed_value, eth, age, high).anatomy
	var before := 0.0
	var after := 0.0
	var count := 0
	for item: Array in BODY:
		var index: int = item[0]
		var key: String = item[1]
		var part: String = item[2]
		var values := []
		var weights := []
		for model in models:
			if model.tracked(index):
				values.append(model.size_of(index) / model.size_of(3))
				weights.append(model._weight("quads" if key == "lower" else key, model.assess().score))
		if values.is_empty():
			continue
		var target := float(consensus.call(values, weights))
		var initial := _ratio(base, f, part)
		var aim := lerpf(initial, target, power)
		var lo := -1.0
		var hi := 1.0
		# Busca monotônica também respeita os limites ósseos de largura dos ombros.
		for step in 8:
			var mid := (lo + hi) * 0.5
			face.anatomy[key] = lerpf(min_shape[key], max_shape[key], (mid + 1.0) * 0.5)
			if _ratio(face, f, part) < aim:
				lo = mid
			else:
				hi = mid
		var axis := snappedf((lo + hi) * 0.5, 0.01)
		face.anatomy[key] = lerpf(min_shape[key], max_shape[key], (axis + 1.0) * 0.5)
		changes["an_" + key] = axis
		before += absf(initial - target) / target
		after += absf(_ratio(face, f, part) - target) / target
		count += 1
	return {"body":count, "before":before / maxi(1, count), "after":after / maxi(1, count)}
