extends SceneTree
## Verifica os parâmetros do retrato ao trocar corte e expressão e a malha de
## raízes em duas escalas. Executar com --headless --script res://tools/portrait_detail_probe.gd.

var failures := 0


func _check(ok: bool, item: int, cause: String) -> void:
	if not ok:
		failures += 1
		if failures <= 8:
			push_error("%d • %s" % [item, cause])


func _initialize() -> void:
	_run.call_deferred()


func _recovery() -> void:
	var cache := root.get_node("Portraits")
	var w := GameWorld.new()
	w.week = 9
	var f := Fighter.new()
	f.face_seed = 34671
	f.eth = 3
	f.birth_year = w.year() - 29
	f.look = {"marks": 1, "deviation": 0.46, "cauliflower": 0.73}
	var original := f.look.duplicate(true)
	var normal: Dictionary = cache.spec_of(w, f)
	var key: int = cache.key_of(normal, 220)
	_check(not normal.has("recovery"), 0, "marca sem lesão")
	var states := {}
	for kind in ["corte", "nariz", "orbita"]:
		f.injury = {"part": "rosto", "key": kind, "weeks": 4, "w0": 9}
		var snapshot := f.injury.duplicate()
		var previous_side := 0
		for i in 5:
			w.week = 9 + i
			var spec: Dictionary = cache.spec_of(w, f)
			var code: Vector3i = spec.get("recovery", Vector3i.ZERO)
			var id: int = cache.key_of(spec, 220)
			if i == 4:
				_check(not spec.has("recovery"), i, "marca tardia em " + kind)
				continue
			_check(code.y == mini(i + 1, 3) and absi(code.z) == 1, i, "fase de " + kind)
			_check(previous_side == 0 or code.z == previous_side, i, "mudou o lado da lesão")
			previous_side = code.z
			_check(spec.get("temp", false) and key != id, i, "cache de imagem temporária")
			_check(id == cache.key_of(cache.spec_of(w, f), 220), i, "cache instável")
			var view: PortraitView = cache._view(spec, 220)
			_check(view.recovery == code and view.look == original, i, "lesão ou edição perdida na ficha")
			view.free()
			states[code] = true
		_check(f.look == original and f.injury == snapshot, 0, "dados do atleta alterados")
	_check(states.size() == 9, 0, "três fases para cada lesão facial")
	w.week = 9
	for other in [{}, {"name": "Nariz quebrado", "weeks": 4}, {"part": "rosto", "key": "corte", "w0": 6, "weeks": 0},
			{"part": "mao", "key": "mao", "w0": 9, "weeks": 4}, {"part": "rosto", "key": "nariz", "w0": 10, "weeks": 3}]:
		f.injury = other
		_check(cache.key_of(cache.spec_of(w, f), 220) == key, 0, "cache saudável alterado")
	f.injury = {"part": "rosto", "key": "orbita", "w0": 9, "weeks": 8}
	f.vida["real"] = true
	f.look["drawn_portrait"] = 1
	_check(not cache.spec_of(w, f).has("recovery"), 0, "marca temporária em atleta real")


func _run() -> void:
	_recovery()
	var view := PortraitView.new()
	var total := FaceGen.HAIR_STYLES.size()
	var beard_total := FaceGen.BEARDS.size()
	var dna := PackedInt64Array()
	var structures := {}
	for i in total:
		var key := 757 + 1103 * i
		var eth := i % FaceGen.ETH_COUNT
		var age := 21 + i % 24
		var fem := i >= beard_total
		var beard := 0 if fem else i
		var look := {"fem": fem, "hs": i, "bd": beard, "ex": i % 6}
		var f := FaceGen.features(key, eth, age, look)
		view._f = f
		view._setup(Vector2.ZERO, 112.0 if i % 2 == 0 else 220.0)
		_check(f.style == i and f.beard == beard, i, "alteração da escolha salva")
		_check(view._hw(view._M) > view._MW, i, "boca fora da mandíbula")
		var next := FaceGen.features(key, eth, age, {"fem": fem, "hs": (i+3) % total, "bd": 0, "ex": (i+2) % 6})
		for trait_name in ["whorl_angle", "fiber_scale", "beard_grain", "orbital_axis", "jaw_plane", "arch_relief"]:
			_check(is_finite(f[trait_name]) and is_equal_approx(f[trait_name], next[trait_name]), i, "mudança de " + trait_name)
		structures[Vector3i(roundi(f.arch_relief * 4), roundi(f.jaw_plane * 2), roundi(f.orbital_axis * 2))] = true
		if i == FaceGen.H_BALD:
			continue
		view._build_cap()
		# A curva do cabelo é aberta. Se a suavização ligar as duas
		# costeletas, a última mecha cruza a têmpora e cobre o olho.
		var left := view._uv(view._cap_pt(0.096, 0.91))
		var right := view._uv(view._cap_pt(0.904, 0.91))
		var top := view._uv(view._cap_pt(0.5, 1.0))
		_check(left.x < -0.58 and right.x > 0.58, i, "mecha atravessa a face")
		_check(top.y < -0.95 and absf(top.x) < 0.17, i, "coroa deslocada")
		var visible := 0
		for j in 9:
			for k in [0.1, 0.47, 0.86]:
				var u := (j + 0.5) / 9.0
				var pos := view._cap_pt(u, k)
				var color := view._hair_col(pos, k, u, 0.14)
				var alpha := view._cap_alpha(pos, k)
				_check(pos.is_finite() and Vector3(color.r, color.g, color.b).is_finite(), i, "mecha inválida")
				_check(is_finite(alpha) and alpha >= 0.0 and alpha <= 1.001, i, "cobertura fora da escala")
				visible += int(alpha > 0.12)
		_check(visible > 0, i, "corte invisível")
	_check(structures.size() > 25, total, "pouca variação de relevo")
	for i in 528:
		var f := FaceGen.features(1000 + i * 7919, i % FaceGen.ETH_COUNT, 21 + i % 18, {"fem": i % 3 == 0})
		dna.append(hash(VisualIdentity.signature(f)))
	view.free()
	print("Retratos | %d cortes, %d barbas, %d combinações de relevo | DNA de %d atletas = %d | falhas %d" %
		[total, beard_total, structures.size(), dna.size(), hash(dna), failures])
	quit(1 if failures > 0 else 0)
