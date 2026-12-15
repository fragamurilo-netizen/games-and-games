extends SceneTree
## Estrutura do terço médio, variação e continuidade da luz do retrato.
## godot --headless --path . --script res://tools/skin_light_probe.gd

var failures := 0


func _check(test: bool, msg: String) -> void:
	if not test:
		failures += 1
		if failures < 6:
			push_error(msg)


func _surface(view: PortraitView, key: int, px: int) -> void:
	view._setup(Vector2.ONE * px * 0.5, float(px))
	view._build_projection()
	view._eyes()
	var rng := RandomNumberGenerator.new()
	rng.seed = key
	view._brows(rng)
	view._mouth()
	var skin := FaceShade.paint(view)
	var peak := 0.0
	var total := 0
	var hot := 0
	var valid := true
	for i in skin._specular.size():
		if skin._in[i] == 0:
			continue
		var energy := skin._specular[i]
		peak = maxf(peak, energy)
		valid = valid and is_finite(energy) and is_finite(skin._val[i]) and energy >= 0.0
		total += 1
		if energy > 0.38:
			hot += 1
	_check(valid and total > 200, "Malha incompleta em %d a %d px" % [key, px])
	_check(peak > 0.06 and hot < total * 0.045, "Brilho perdido ou excessivo em %d a %d px" % [key, px])


func _initialize() -> void:
	var view := PortraitView.new()
	view._silent = true
	view._ml = true
	view._fm = true
	var low := Vector3.ONE * INF
	var high := -low
	for i in 256:
		var key := 7927 * i + 6192
		var eth := i % FaceGen.ETH_COUNT
		var f := FaceGen.features(key, eth, 22, {"fem": i % 2, "ex": 0})
		var later := FaceGen.features(key, eth, 53, {"fem": i % 2, "ex": 3, "hs": 4})
		for field in ["maxilla_span", "maxilla_depth", "chin_span", "malar_angle"]:
			_check(is_equal_approx(f[field], later[field]), "Mudança de estrutura em %d, %s" % [key, field])
		var dims := Vector3(f.maxilla_span, f.maxilla_depth, f.chin_span)
		low = low.min(dims)
		high = high.max(dims)
		if i in [0, 7, 16, 29]:
			view._f = later if i > 10 else f
			for size_px in [64, 220]:
				_surface(view, key, size_px)
		if i % 8 == 0:
			var fx := {"maxilla_span": 3.0, "chin_span": 0.15, "maxilla_depth": 1.8, "malar_angle": 2.0}
			var edited := FaceGen.features(key, eth, 22, {"fx": fx, "fem": i % 2})
			_check(edited.maxilla_span <= 1.223 and edited.chin_span >= 0.716, "Elenco fora dos limites")
			_check(edited.maxilla_depth <= 0.102 and edited.malar_angle <= 0.42, "Relevo excessivo")
	_check(high.x - low.x > 0.25 and high.y - low.y > 0.049 and high.z - low.z > 0.39, "Pouca variação entre os atletas")
	view.free()
	print("Pele e relevo • 256 atletas, 8 malhas, %d falhas" % failures)
	quit(1 if failures > 0 else 0)
