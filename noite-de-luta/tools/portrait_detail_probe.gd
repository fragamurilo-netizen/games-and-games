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
