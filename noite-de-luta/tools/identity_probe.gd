extends SceneTree
## Persistência, distinção, medidas reais e limites anatômicos em mil identidades.
var failures := 0
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var w := GameWorld.new()
	w.rng.seed = 734315
	var divisions := ["M57", "M61", "M66", "M70", "M77", "M84", "M93", "M120", "F52", "F57", "F61", "F66"]
	var signatures := {}
	var faces: Array = []
	var start := Time.get_ticks_msec()
	var widths := Vector2(INF, -INF)
	var saved: Fighter
	for i in 1000:
		var f := FighterGenerator.make(w, divisions[i % divisions.size()], 65, 18 + i % 49)
		w.fighters[f.id] = f
		var age := w.age_of(f)
		var features := FaceGen.features(f.face_seed, f.eth, age, f.look)
		var signature := VisualIdentity.signature(features)
		signatures[hash(signature)] = true
		faces.append(signature)
		widths.x = minf(widths.x, features.fw / features.fh)
		widths.y = maxf(widths.y, features.fw / features.fh)
		check(features.mouth_y > features.nose_len + 0.15, "nariz invade a boca")
		check(features.eye_w < features.eye_dx, "olhos se cruzam")
		# 1.27: faixa mais larga (rostos estreitos do Nilo aos largos da Ásia Central), ver FaceGen._morphology
		check(features.fw / features.fh >= 0.659 and features.fw / features.fh <= 0.981, "crânio fora de limites")
		var copy := Fighter.from_dict(JSON.parse_string(JSON.stringify(f.to_dict())))
		var restored := FaceGen.features(copy.face_seed, copy.eth, age, copy.look)
		for key: String in ["portrait_turn", "portrait_roll", "portrait_pitch"]:
			check(is_equal_approx(features[key], restored[key]), "pose mudou ao carregar " + key)
		check(VisualIdentity.signature(restored) == signature, "identidade muda no JSON %d" % i)
		for axis: String in VisualIdentity.AXES:
			check(is_equal_approx(float(copy.look.dna[axis]), float(f.look.dna[axis])), "genoma muda no save")
		if i < 60:
			var r := Rig2D.from_fighter(w, copy, 1.0)
			r._prep_head_shapes()
			for key: String in ["_hp", "_beard_p", "_hair_main", "_hair_side", "_hair_hang", "_hair_skin"]:
				var outline: PackedVector2Array = r.get(key)
				check(outline.size() < 3 or not Geometry2D.triangulate_polygon(outline).is_empty(), "polígono inválido %d %s" % [i, key])
			var j := r.joints(0, 0, 1)
			var measures := AthleteAnatomy.measure(features,copy.height_cm,copy.reach_cm)
			check(is_equal_approx(r.upper_arm + r.forearm, float(measures.upper_arm)+float(measures.forearm)), "envergadura alterada pela proporção")
			check(absf(r.torso_length + r.neck_length + r.thigh_length + r.shin_length + 1.2 - float(measures.heads)) < 0.001, "altura total não conserva unidades de cabeça")
			check(is_equal_approx((j.na_el as Vector2).distance_to(j.na_wr), r.forearm * r.reach_k * r.height_k), "antebraço não segue o rig")
		if i == 0:
			saved = f
	check(signatures.size() == 1000, "rostos duplicados")
	var closest := INF
	for i in faces.size():
		for j in range(i + 1, faces.size()):
			var distance := 0.0
			for k in faces[i].size():
				distance += pow(faces[i][k] - faces[j][k], 2)
			closest = minf(closest, sqrt(distance / faces[i].size()))
	var old_look := saved.look.duplicate(true)
	old_look.erase("dna")
	var old_a := FaceGen.features(saved.face_seed, saved.eth, 28, old_look)
	var old_b := FaceGen.features(saved.face_seed, saved.eth, 28, JSON.parse_string(JSON.stringify(old_look)))
	check(VisualIdentity.signature(old_a) == VisualIdentity.signature(old_b), "fallback de save antigo instável")
	var original_state := w.rng.state
	var twin := Fighter.from_dict(saved.to_dict())
	VisualIdentity.assign(w, twin)
	check(twin.look.dna != saved.look.dna, "duplicata de semente não foi evitada")
	check(w.rng.state == original_state, "aparência gastou RNG do mundo")
	for axis: String in VisualIdentity.AXES + VisualIdentity.DETAILS:
		var edited := saved.look.duplicate(true)
		edited["an_" + axis] = 1.0
		check(is_equal_approx(VisualIdentity.resolve(saved.face_seed, edited)[axis], 1.0), "override ignorado")
	for sign_k: float in [-1.0, 1.0]:
		var custom := saved.look.duplicate(true)
		for axis: String in VisualIdentity.DETAILS + ["torso", "arms", "legs"]:
			custom["an_" + axis] = sign_k
		var feat := FaceGen.features(saved.face_seed, saved.eth, 28, custom)
		var dims := AthleteAnatomy.measure(feat, saved.height_cm, saved.reach_cm)
		check((float(dims.crotch) - 0.5 * float(dims.heads)) * sign_k > 0.15, "proporção do tronco ignorada")
		check(is_equal_approx(dims.neck + dims.torso + dims.thigh + dims.shin + 1.2, dims.heads), "a edição alterou a altura")
	var model := Fighter.from_dict(saved.to_dict())
	model.look = saved.look.duplicate(true)
	model.look.merge({"portrait_turn": -1.0, "portrait_roll": 0.36, "portrait_pitch": 1.0}, true)
	var row := {}
	RosterLook.write(row, model)
	var imported := Fighter.from_dict(saved.to_dict())
	RosterLook.apply(JSON.parse_string(JSON.stringify(row)), imported)
	var portrait := FaceGen.features(imported.face_seed, imported.eth, 28, imported.look)
	for key: String in ["portrait_turn", "portrait_roll", "portrait_pitch"]:
		check(is_equal_approx(portrait[key], model.look[key]), "pose perdida na troca de elenco " + key)
	var young := FaceGen.features(saved.face_seed, saved.eth, 20, saved.look)
	var older := FaceGen.features(saved.face_seed, saved.eth, 65, saved.look)
	check(older.wrinkles > young.wrinkles, "envelhecimento ausente")
	print("IDENTIDADES 1000 únicas=", signatures.size(), " min_dist=", closest, " largura=", widths, " tempo_ms=", Time.get_ticks_msec() - start, " falhas=", failures)
	quit(1 if failures else 0)
