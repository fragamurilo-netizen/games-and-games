extends SceneTree
## Compatibilidade do catálogo, geometria de perfil, impulso, replay e repouso.

var failures := 0


func _check(ok: bool, note: String) -> void:
	if not ok:
		failures += 1
		push_error(note)


func _actor(hs: int, bd: int) -> Rig2D:
	var r := Rig2D.new()
	r.face = FaceGen.features(9602 + hs, 1, 28, {"hs": hs, "bd": bd})
	r._read_face()
	r.pose = {}
	r.kit_cut = "curto"
	return r


func _catalog() -> void:
	var count := FaceGen.HAIR_STYLES.size()
	var beards := FaceGen.BEARDS.size()
	_check(count == PortraitView.STYLE_P.size() and count == FaceGen.STYLE_TEX_W.size(), "Tabelas de cabelo")
	_check(beards == FaceGen.BEARD_PARTS.size() and beards == FaceGen.BEARD_MIN_CAP.size() and beards == FaceGen.BEARD_POP.size(), "Tabelas de barba")
	_check(count >= 312 and beards >= 205, "Opções removidas")
	for i in count:
		var r := _actor(i, i % beards)
		_check(r.face.style == i and r.face.beard == i % beards, "Escolha salva mudou em %d" % i)
		if i < FaceGen.SHAPED_HAIR and (i < FaceGen.SHAPED_BEARD or i >= beards):
			continue
		r._prep_head()
		if i >= FaceGen.SHAPED_HAIR:
			_check(not r.bald and not (r._main_tri.is_empty() and r._stub_tri.is_empty()), "Penteado sem malha %d" % i)
			var ff := FaceGen.features(9602 + i, 7, 26, {"hs": i, "fem": 1})
			_check(ff.style == i and ff.beard == 0, "Penteado da lutadora %d" % i)
		else:
			_check(r.beard_kind > HairShape.BD_NONE, "Barba invisível %d" % i)
			if r.has_beard and r.beard_length > 0.1:
				_check(not r._beard_tri.is_empty() and r._beard_uv.size() == r._beard_tri.size(), "Malha de barba %d" % i)
	_check(not _actor(271, 182).has_stache() and _actor(271, 184).has_stache(), "Bigode em perfil")
	_check(HairShape.of(271).rows == 6 and HairShape.of(270).rows == 3, "Fileiras de tranças")
	_check(Rig2D.tie_of(21, true, HairShape.of(273)) == 1, "Duas tranças")
	print("Catálogo conferido com %d cabelos e %d barbas." % [count, beards])


func _peak(hs: int, bd: int, rate: int, fabric: int) -> Vector3:
	var dt := 1.0 / rate
	var r := _actor(hs, bd)
	r.kit_fabric = fabric
	r.secondary(dt)
	var first := r.pose.duplicate()
	r.secondary_impact(1.0, "head")
	var peak := Vector3.ZERO
	for step in rate * 3:
		r.secondary(dt)
		peak = peak.max(Vector3(r.pose.beard_swing, r.pose.crown_lag, r.pose.cloth_lift).abs())
		if step == 1:
			var copy := Rig2D.blend(first, r.pose, 0.5)
			for key in Rig2D.SOFT:
				_check(is_equal_approx(copy[key], 0.5 * r.pose[key]), "Replay de " + key)
		for i in Rig2D.SOFT.size():
			var val := float(r.pose[Rig2D.SOFT[i]])
			_check(is_finite(val) and absf(val) <= float(Rig2D.FLEX_LIMIT[i]) + 0.0001, "Limite de " + Rig2D.SOFT[i])
	for key in Rig2D.SOFT:
		_check(absf(r.pose[key]) < 0.001, "Repouso de " + key)
	r.pose.y = 0.05
	r.secondary(dt)
	_check(r.pose.cloth_lift < 0.0, "Roupa não acompanhou o salto")
	r.px += 6.0
	r.secondary(dt)
	_check(is_zero_approx(r.pose.cloth_lift), "Inércia após corte")
	return peak


func _secondary(rate: int) -> void:
	var dt := 1.0 / rate
	var loose := _actor(273, 0)
	var tight := _actor(273, 0)
	tight.kit_cut = "sunga"
	var peak := Vector2.ZERO
	var cloth := Vector2.ZERO
	var first := Vector2(-1, -1)
	var split := 0.0
	for i in rate:
		var t := float(i) / rate
		for actor: Rig2D in [loose, tight]:
			var pulse := smoothstep(0.0, 0.15, t) * (1.0 - smoothstep(0.16, 0.33, t))
			actor.pose = {"torso": 18.0 * pulse, "tw": 42.0 * pulse, "nl_h": 81.0 * pulse}
			actor.secondary(dt)
		var v := Vector2(absf(loose.pose.tail_root), absf(loose.pose.tail_end))
		for k in 2:
			if v[k] > peak[k]:
				first[k] = t
				peak[k] = v[k]
		split = maxf(split, absf(loose.pose.tail_split))
		cloth = cloth.max(Vector2(absf(loose.pose.vent_nl), absf(tight.pose.vent_nl)))
	_check(peak.y > 0.01 and first.y > first.x, "Atraso da ponta a %d Hz" % rate)
	_check(split > 0.01, "Separação das tranças")
	_check(cloth.x > 0.04 and cloth.y < cloth.x * 0.35, "Barra solta e justa")


func _builds() -> void:
	var editor := load("res://scripts/ui/screens/look_screen.gd") as GDScript
	_check(editor.FRAMES.size() >= 33, "Catálogo de porte")
	for name: String in VisualIdentity.NEW_BUILDS:
		var model: Dictionary = editor.frame_values(name)
		var soft: Dictionary = editor.frame_values(name, 50)
		for axis: String in model:
			_check(axis in VisualIdentity.AXES or axis in VisualIdentity.DETAILS, "Eixo incompatível " + axis)
			_check(absf(model[axis]) <= 1.0 and is_equal_approx(soft[axis], model[axis] * 0.5), "Intensidade de " + name)
		var overrides := {"body_kg":78.0}
		for axis: String in model:
			overrides["an_" + axis] = soft[axis]
		var dna := VisualIdentity.resolve(7032, overrides)
		for axis: String in model:
			_check(is_equal_approx(float(dna[axis]), soft[axis]), "Modelo automático alterou " + name)


func _particles() -> void:
	var v := Vector2(3.7, -4.2)
	var land := FightStage2D._landing_x(v, 6.4, 0.0, 1.2, 1.1)
	_check(is_finite(land) and land > 0.0, "A gota não caiu")
	for rate: int in [30, 60, 120]:
		var hits := 0
		var dt := 1.0 / rate
		for i in rate * 2:
			var pos := FightStage2D._landing_x(v, 6.4, i * dt, (i + 1) * dt, 1.1)
			if is_finite(pos):
				hits += 1
				_check(absf(pos - land) < 0.002, "Mancha fora do ponto de contato")
			var guard := FightStage2D._mouthguard(6.4, i * dt, 1.0)
			_check(guard.y <= 6.271, "Protetor atravessou a lona")
		_check(hits == 1, "Uma gota precisa deixar uma mancha")
	_check(FightStage2D._mouthguard(6.4, 1.52, 1.0).is_equal_approx(FightStage2D._mouthguard(6.4, 1.7, 1.0)), "Protetor não parou")


func _initialize() -> void:
	_catalog()
	_builds()
	_particles()
	for rate in [30, 60, 120]:
		_secondary(rate)
	var base := _peak(261, 184, 120, 1)
	var short := _peak(258, 175, 120, 2)
	_check(base.x > short.x * 2.0 and base.y > short.y and base.z > short.z, "Material e comprimento")
	for rate in [30, 60]:
		var p := _peak(261, 184, rate, 1)
		_check(base.x > 0.0 and base.y > 0.0 and base.z > 0.0 and (p / base - Vector3.ONE).length() < 0.25, "Pico a %d Hz" % rate)
	var r := _actor(275, 183)
	var both := r.support_factor()
	r.free.nl = true
	_check(r.support_factor() < both and r.support_factor() > 0.0, "Apoio em um pé")
	r.free.fl = true
	_check(r.support_factor() == 0.0, "Sem apoio")
	_check(FightStage2D._slide(2.3, 1.0, 1.0, 0.49) > FightStage2D._slide(2.3, 1.0, 1.0, 0.61), "Atrito da lona")
	print("Movimento a 30, 60 e 120 Hz, falhas=%d" % failures)
	quit(1 if failures else 0)
