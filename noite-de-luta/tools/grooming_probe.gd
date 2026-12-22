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
	_check(count >= 448 and beards >= 276, "Opções removidas")
	for i in count:
		var r := _actor(i, i % beards)
		_check(r.face.style == i and r.face.beard == i % beards, "Escolha salva mudou em %d" % i)
		r._prep_head()
		if i != FaceGen.H_BALD:
			_check(not r.bald and not (r._main_tri.is_empty() and r._stub_tri.is_empty()), "Penteado sem malha %d" % i)
		else:
			_check(r.bald and r._woven.is_empty(), "Fios indevidos no careca")
		_check(r._woven.size() == r._woven_col.size() and r._woven.size() % 2 == 0, "Fita de cabelo %d" % i)
		if i in [335, 336, 337, 360, 361, 362, 400, 401, 402, 408, 409, 436, 437, 438, 441]:
			_check(r._pony_drop > 0.0 and r._hang_flow.size() >= 8, "Rabo de cavalo sem fios %d" % i)
			_check(not r._hang_tri.is_empty() and r._hang_uv.size() == r._hang_tri.size(), "Cauda sem textura %d" % i)
			_check(is_zero_approx(r._hanging_weight(r._pony_point(0.0, 0.5) * r._skull_scale)), "Amarração solta")
			_check(r._hanging_weight(r._pony_point(1.0, 0.5) * r._skull_scale) > 0.98, "Ponta presa")
		_check(r._fuzz.size() == r._fuzz_col.size() and r._fuzz.size() % 2 == 0, "Fita de barba %d" % i)
		var ff := FaceGen.features(9602 + i, 7, 26, {"hs": i, "fem": 1})
		_check(ff.style == i and ff.beard == 0, "Penteado da lutadora %d" % i)
		if i > 0 and i < beards:
			_check(r.beard_kind > HairShape.BD_NONE, "Barba invisível %d" % i)
			_check(r.has_stache() == (int(FaceGen.BEARD_PARTS[i].mu) != 0), "Bigode diferente da foto %d" % i)
			if r.beard_kind != HairShape.BD_MUSTACHE:
				_check(not r._beard_tri.is_empty() and r._beard_uv.size() == r._beard_tri.size(), "Malha de barba %d" % i)
	for table: Dictionary in FaceGen.FEM_STYLE_W:
		for id: int in table:
			_check(id >= 0 and id < count and table[id] > 0.0, "Sugestão da lutadora %d" % id)
	for i in [344, 347, 348, 350, 353, 354, 357, 359, 360, 361, 373, 377, 384, 391, 392, 398, 401, 403, 408, 415, 420, 425, 427, 431, 434, 438, 440, 444, 447]:
		var actor := _actor(i, 230)
		actor._prep_head()
		var fibers := actor._woven.duplicate()
		var tint := actor._hair_colors.duplicate()
		var beard := actor._beard_uv.duplicate()
		var jaw := actor._fuzz.duplicate()
		_check(not fibers.is_empty(), "Fios de perfil %d" % i)
		for pt: Vector2 in fibers:
			_check(pt.is_finite(), "Coordenada de cabelo %d" % i)
		actor._prep_head()
		_check(fibers == actor._woven, "Fios mudaram ao preparar o replay %d" % i)
		_check(tint == actor._hair_colors, "Reflexos mudaram ao preparar o replay %d" % i)
		_check(beard == actor._beard_uv and jaw == actor._fuzz, "Barba mudou ao preparar o replay %d" % i)
	for i in [1, 3, 9, 24, 25, 26, 27]:
		var actor := _actor(47, i)
		actor._prep_head()
		var beard := actor._beard_uv
		_check(not beard.is_empty() and beard.size() == actor._beard_colors.size(), "Mapa de barba %d" % i)
		var valid := true
		for j in beard.size():
			var uv := beard[j]
			valid = valid and uv.is_finite() and uv.x > 0.0 and uv.x < 1.0 and uv.y > 0.0 and uv.y < 1.0
			valid = valid and actor._beard_colors[j].a >= 0.0 and actor._beard_colors[j].a <= 1.0
		_check(valid, "Barba fora do atlas ou opacidade inválida %d" % i)
	for i in [431,432,433,434,435,436,437,438,439]:
		var cut := HairShape.of(i)
		_check(int(cut.rows) > 0 and cut.loop != 0.0, "Fileiras em arco %d" % i)
		for t in [0.0,0.25,0.5,0.75,1.0]:
			var left := HairShape.lane_shift(cut, t, -0.36)
			var right := HairShape.lane_shift(cut, t, 0.36)
			_check(-0.36 + left < 0.36 + right, "Tranças sobrepostas %d" % i)
			if t == 0.0 or t == 1.0:
				_check(absf(left) + absf(right) < 0.0001, "Raiz ou ponta solta %d" % i)
	var curved := HairShape.of(354)
	_check(HairShape.lane_shift(curved, 0.5, 0.42) > 0.0 and HairShape.lane_shift(curved, 0.5, -0.42) < 0.0, "Tranças arqueadas")
	_check(Rig2D.tie_of(38, true, curved) == 1 and Rig2D.tie_of(38, true, HairShape.of(355)) == 2, "Tranças presas em luta")
	_check(HairShape.of(356).bun == HairShape.BUN_LOW and HairShape.of(357).bun == HairShape.BUN_PUFFS, "Coques da lutadora")
	_check(HairShape.of(13).rows == 8 and HairShape.of(73).weave, "Nagô e zigue-zague do primeiro catálogo")
	_check(HairShape.beard(65) != HairShape.BD_NONE and HairShape.beard(12) == HairShape.BD_GOATEE, "Costeletas e mosca")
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


func _hair_support(rate: int) -> float:
	var dt := 1.0 / rate
	var curls := _actor(137, 184)
	var braid := _actor(273, 0)
	var shaved := _actor(11, 0)
	var peak := 0.0
	var split := 0.0
	for i in rate:
		var foot := maxf(0.0, sin(TAU * (i * dt) * 2.0)) * 0.19
		for actor: Rig2D in [curls, braid, shaved]:
			actor.feet_up.nl = foot
			actor.secondary(dt)
		peak = maxf(absf(curls.pose.crown_lift), peak)
		split = maxf(split, absf(braid.pose.tail_split))
		_check(is_zero_approx(shaved.pose.crown_lift), "Careca não tem volume de cabelo")
	_check(peak > 0.015 and split > 0.009, "Transferência de apoio a %d Hz" % rate)
	var other := _actor(1, 0)
	curls.pose = curls.stance()
	other.pose = curls.pose.duplicate()
	other.px = 5.5
	_check(is_zero_approx(curls.hair_pressure(other)), "Oponente distante")
	other.px = 0.37
	var pressure := curls.hair_pressure(other)
	_check(pressure > 0.42, "Contato no clinch a %d Hz" % rate)
	curls.scalp_contact = pressure
	for i in rate:
		curls.secondary(dt)
	var hold := curls.pose.duplicate()
	_check(hold.crown_lift < -0.03, "Compressão dos cachos")
	curls.scalp_contact = 0.0
	for i in rate:
		curls.secondary(dt)
	_check(absf(curls.pose.crown_lift) < 0.0001, "Soltura do clinch")
	var copy := Rig2D.blend(hold, curls.pose, 0.5)
	_check(absf(copy.crown_lift - hold.crown_lift * 0.5) < 0.0001, "Replay da coroa")
	print("Cachos a %d Hz, pico em passo %.4f, compressão %.4f, separação %.4f" % [rate, peak, hold.crown_lift, split])
	return peak


func _garment(rate: int) -> void:
	var dt := 1.0 / rate
	var loose := _actor(273, 0)
	var tights := _actor(273, 0)
	tights.kit_cut = "sunga"
	var athlete := _actor(273, 0)
	athlete.fem = true
	var crest := Vector2.ZERO
	var time_peak := Vector2i.ZERO
	var tight_roll := 0.0
	var tension := 0.0
	var actors: Array[Rig2D] = [loose, tights, athlete]
	for i in rate:
		var t := i * dt
		var swing := smoothstep(0.0, 0.17, t) * (1.0 - smoothstep(0.19, 0.39, t))
		for rig in actors:
			rig.pose = {"nl_h": 99.0 * swing, "na_s": 81.0 * swing, "torso": 9.0 * swing}
			rig.secondary(dt)
		var value := Vector2(absf(loose.pose.vent_nl), absf(loose.pose.curl_nl))
		for k in 2:
			if value[k] > crest[k]:
				time_peak[k] = i
				crest[k] = value[k]
		tight_roll = maxf(tight_roll, absf(tights.pose.curl_nl))
		tension = maxf(tension, absf(athlete.pose.strap))
		_check(is_zero_approx(loose.pose.curl_fl) and is_zero_approx(loose.pose.strap), "Movimento na outra perna")
		if i == int(rate / 6):
			var mirror := Rig2D.swap_sides(loose.pose)
			_check(mirror.curl_fl == loose.pose.curl_nl and mirror.vent_fl == loose.pose.vent_nl, "Bainha na guarda espelhada")
	_check(crest.y > 0.025 and time_peak.y > time_peak.x, "A bainha precisa acompanhar a fenda com atraso a %d Hz" % rate)
	_check(tight_roll < crest.y * 0.2 and tension > 0.008, "Compressão e alça do top a %d Hz" % rate)
	var snapshot := athlete.pose.duplicate()
	for i in rate:
		athlete.pose = {"rot": -126.0, "sit": 1.0}
		athlete.secondary(dt)
		_check(absf(athlete.pose.tail_end - athlete.pose.tail_tip) < 0.835, "Ponta da trança dobrada demais")
		_check(absf(athlete.pose.tail_tip - athlete.pose.tail_root) < 0.835, "Raiz da trança dobrada demais")
	_check(athlete.pose.hem_nl > 0.031, "Roupa invertida na queda")
	var blended := Rig2D.blend(snapshot, athlete.pose, 0.5)
	for key in ["strap", "curl_nl", "curl_fl"]:
		_check(is_equal_approx(blended[key], (snapshot[key] + athlete.pose[key]) * 0.5), "Replay de " + key)


func _grooming_controls() -> void:
	var editor := load("res://scripts/ui/screens/look_screen.gd") as GDScript
	_check(editor._find_cuts(FaceGen.HAIR_STYLES, "NAGO losango").has(396), "Busca sem acentos")
	_check(editor._find_cuts(FaceGen.HAIR_STYLES, "cobre trancas").has(398), "Busca fora da ordem")
	_check(editor._find_cuts(FaceGen.BEARDS, "259") == [259], "Busca pelo código")
	_check(FaceGen.HAIR_COLORS.size() == FaceGen.HAIR_COLOR_NAMES.size() and FaceGen.HAIR_COLORS.size() >= 22, "Tons de cabelo")
	var controls := RosterLook._controls({"hs": 377, "bd": 247, "hc": 22, "hair_taper": 9, "hair_tint": 6, "beard_edge": 2, "beard_silver": 1})
	_check(controls.hair_taper == 5 and controls.hc == 21, "Limites do editor")
	var ash := FaceGen.features(1503752721, 0, 24, {"hc": 9})
	_check(ash.hair.s >= 0.218 and is_zero_approx(ash.gray), "Loiro acinzentado jovem perdeu pigmentação")
	var base_shape := HairShape.of(377).duplicate()
	var base_hair: Dictionary = PortraitView.STYLE_P[377].duplicate()
	var base_beard: Dictionary = FaceGen.BEARD_PARTS[247].duplicate()
	var r := _actor(377, 247)
	r.face = FaceGen.features(555, 1, 29, controls)
	r._read_face()
	r._prep_head()
	_check(r.hair_shape.fd == 5 and r._hair_style.fd == 5 and Color(r._hair_style.tone) == FaceGen.HAIR_COLORS[21], "Degradê e luzes")
	_check(r.beard_recipe.bend > 0.9 and r.beard_recipe.wing > 0.9 and not r._beard_tri.is_empty(), "Barba na luta")
	_check(HairShape.of(377) == base_shape and PortraitView.STYLE_P[377] == base_hair and FaceGen.BEARD_PARTS[247] == base_beard, "Edição vazou para outro lutador")
	_check(HairShape.cut_for({"style":398, "hair_tint":1}).twine == 0, "Remover tinta nas tranças")
	_check(HairShape.cut_for({"style":398, "hair_tint":3}).twine == 2, "Tingir tranças")
	_check(HairShape.cut_for({"style":FaceGen.H_BALD, "hair_tint":3}) == PortraitView.STYLE_P[FaceGen.H_BALD], "Luzes indevidas")
	for i in range(FaceGen.NEW_HAIR, FaceGen.HAIR_STYLES.size()):
		var p: Dictionary = PortraitView.STYLE_P[i]
		_check(not p.has("razor") or p.razor in HairShape.RAZOR, "Traço da têmpora %d" % i)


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
	_grooming_controls()
	_builds()
	_particles()
	var step_peak := _hair_support(120)
	for rate in [30, 60, 120]:
		if rate < 120:
			_check(absf(_hair_support(rate) - step_peak) < 0.007, "Passos independem do FPS")
		_secondary(rate)
		_garment(rate)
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
