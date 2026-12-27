extends "res://scripts/reality/view/house_props.gd"


static func dress(c: Dictionary) -> void:
	match c.f.forma:
		"r_cenario_conf": _studio(c)
		"r_cama":
			if c.room == "L": _suite(c)
		"r_guarda_roupa": _closet(c)
		"r_pias": _spa(c)
		"r_penteadeira": _dressing(c)
		"r_tanque": _linen_room(c)
		"r_fogueira": _terrace(c)
		"r_telao": _atrium(c)
		"r_bancada_fogao": _kitchen(c)
		"r_espelho_parede":
			if c.room == "M": _gym(c)
		"sinuca": _pendants(c)


static func _overhead(c: Dictionary) -> Dictionary:
	var d := c.duplicate()
	d.mb = c.over
	return d


static func _halo(c: Dictionary, offset: Vector3, radius: float, thickness: float, mat: Material, tilt := 0.0) -> void:
	var p := []
	var b := Basis(Vector3.BACK, tilt)
	for i in 65:
		var a := TAU * i / 64.0
		p.append(offset + b * Vector3(cos(a), 0, sin(a)) * radius)
	_tube(c, p, thickness, mat)


static func _pendants(c: Dictionary) -> void:
	var v := _overhead(c)
	var frame := _s("metal_preto")
	var gold := _s("latao_escovado")
	var green := _s("#11665e")
	var light := _glow("#ffe6af", 1.14)
	_hcyl(v, 0, 2.53, 0, 0.023, 1.76, gold)
	for i in 3:
		var x := (i - 1) * 0.74
		_cyl(v, x, 2.44, 0, 0.019, 0.019, 0.47, frame)
		_cyl(v, x, 2.24, 0, 0.245, 0.056, 0.17, green, Color.WHITE, 32)
		_cyl(v, x, 2.22, 0, 0.241, 0.247, 0.023, gold, Color.WHITE, 32)
		_cyl(v, x, 2.208, 0, 0.216, 0.22, 0.012, light, Color.WHITE, 32)
		_cyl(v, x, 2.405, 0, 0.075, 0.034, 0.075, gold)
		_cyl(v, x, 2.888, 0, 0.068, 0.068, 0.081, frame)


static func _studio(c: Dictionary) -> void:
	var wall := _w(c)
	var gold := Mats.surface("latao_escovado", 1)
	var wine := Mats.surface({"p": "tecido", "a": "#581131", "b": "#350a1f", "s": 0.21}, 1)
	var light := _glow("#ff9f50", 1.24, 1)
	for j in 3:
		var radius := 1.27 + j * 0.227
		var z := 0.145 + j * 0.064
		var points: Array[Vector3] = [Vector3(radius, 0.01, z)]
		for i in 57:
			var a := PI * i / 56
			points.append(Vector3(cos(a) * radius, 1.64 + sin(a) * (1.071 + j * 0.091), z))
		points.append(Vector3(-radius, 0.01, z))
		_tube(wall, points, 0.054, gold, Color.WHITE, 12)
		for i in points.size(): points[i].z += 0.052
		_tube(wall, points, 0.013, light)
	for side: int in [-1, 1]:
		for k in 8:
			var x := side * (1.31 + k * 0.088)
			var z := 0.111 + k * 0.022
			_rbox(wall, x, 1.496, z, Vector3(0.102, 2.966, 0.082), 0.039, wine)
		for k in 10:
			var y := 0.26 + 0.218 * k
			(wall.mb as MeshBatch).sphere(_t(c, side * 1.87, y, 0.352), Vector3.ONE * 0.041, light, Color.WHITE, 7, 12)
	for i in 3:
		_halo(c, Vector3(0, 0.026, 1.78), 1.005 + 0.084 * i, 0.009, _s("latao_escovado"))


static func _suite(c: Dictionary) -> void:
	var wall := _w(c)
	var top := _overhead(c)
	var gold := Mats.surface("latao_escovado", 1)
	var light := _glow("#ffeab3", 1.7, 1)
	var velvet := _wm(c, "cabeceira")
	for side: int in [-1, 1]:
		for j in 12:
			var x := side * (1.08 + j * 0.125)
			var h := 2.66 - 0.54 * sin(j * PI / 11.0)
			_rbox(wall, x, h * 0.5, -1.014, Vector3(0.122, h, 0.131), 0.055, velvet)
			_cyl(wall, x, h, -1.013, 0.058, 0.055, 0.044, gold)
			_box(wall, x + side * 0.063, h * 0.5, -0.972, Vector3(0.012, h, 0.012), gold)
		for j in 3:
			var x := side * (1.105 + j * 0.204)
			var h := 1.395 + 0.315 * j
			_cyl(wall, x, h, -0.675, 0.009, 0.009, 2.98 - h, gold)
			_cyl(wall, x, h, -0.675, 0.068, 0.037, 0.144, gold)
			(wall.mb as MeshBatch).sphere(_t(wall, x, h - 0.071, -0.675), Vector3.ONE * 0.106, light, Color.WHITE, 8, 16)
		for j in 2:
			var y := 2.8 + j * 0.043
			_box(wall, 1.73 * side, y, -1.055, Vector3(3.31, 0.019, 0.055), gold if j == 0 else light)
	_chandelier(top, Vector3(0, 2.62, 1.68), 0.86)
	for i in 11:
		_box(top, (i - 5) * 0.205, 2.917, 1.135, Vector3(0.074, 0.075, 4.3), _s("nogueira_movel"))


static func _chandelier(top: Dictionary, center: Vector3, r: float) -> void:
	var gold := _s("latao_escovado")
	var glow := _glow("#fff1cd", 1.63)
	for j in 3:
		var p := center + Vector3.UP * (j - 1) * 0.118
		var radius := r * (0.568 + 0.22 * j)
		var tilt := (j - 1) * 0.133
		_halo(top, p, radius, 0.038, gold, tilt)
		_halo(top, p - Vector3.UP * 0.03, radius, 0.019, glow, tilt)
		for i in 3:
			var a := TAU * i / 3.0 + j * 0.88
			var anchor := p + Basis(Vector3.BACK, tilt) * Vector3(cos(a), 0, sin(a)) * radius
			_tube(top, [anchor, Vector3(anchor.x, 2.97, anchor.z)], 0.005, gold, Color.WHITE, 5)


static func _closet(c: Dictionary) -> void:
	var wall := _w(c)
	var gold := Mats.surface("latao_escovado", 1)
	var light := _glow("#ffdcac", 1.06, 1)
	var trim := Mats.surface("ripado_madeira", 1)
	for side: int in [-1, 1]:
		for i in 5:
			_box(wall, side * (1.08 + i * 0.092), 1.46, -0.222, Vector3(0.061, 2.87, 0.125), trim)
		_box(wall, side * 1.023, 1.46, -0.171, Vector3(0.02, 2.87, 0.024), light)
		_box(wall, side * 1.47, 1.46, -0.168, Vector3(0.024, 2.87, 0.031), gold)
	_box(wall, 0, 2.65, 0, Vector3(2.08, 0.041, 0.68), trim)
	_box(wall, 0, 2.618, 0.291, Vector3(1.91, 0.022, 0.023), light)
	for i in 3:
		_rbox(c, 0.465, 2.301 + i * 0.109, -0.015, Vector3(0.55, 0.109, 0.409), 0.042, _s("loucas"), _cl(ROUPAS[(i * 4 + 3) % 10]))
	var top := _overhead(c)
	for j in 5:
		_box(top, 0, 2.914, 4.65 + j * 0.175, Vector3(6.6, 0.096, 0.077), _s("mesa_carvalho"))
	for i in 5:
		var a := TAU * i / 5.0
		var x := cos(a) * 0.94
		var z := 5.0 + sin(a) * 0.52
		var y := 2.36 + 0.084 * (i % 3)
		_cyl(top, x, y, z, 0.011, 0.011, 2.93 - y, _s("metal_preto"))
		_cyl(top, x, y, z, 0.184, 0.058, 0.147, _s("palha"))
		_halo(top, Vector3(x, y, z), 0.182, 0.01, _s("latao_escovado"))
		(top.mb as MeshBatch).sphere(_t(top, x, y, z), Vector3.ONE * 0.069, _glow("#ffedc7", 2.1), Color.WHITE, 6, 12)


static func _dressing(c: Dictionary) -> void:
	var wall := _w(c)
	var gold := Mats.surface("latao_escovado", 1)
	var lit := _glow("#ffe5b7", 1.27, 1)
	var dark := Mats.surface("nogueira_movel", 1)
	for side: int in [-1, 1]:
		for j in 4:
			_box(wall, (0.71 + 0.072 * j) * side, 1.459, -0.251, Vector3(0.051, 2.879, 0.052), dark)
		_box(wall, side * 0.978, 1.459, -0.25, Vector3(0.012, 2.879, 0.061), gold)
		for j in 2:
			var x := (1.186 + j * 0.352) * side
			var y := 1.763 - j * 0.327
			_cyl(wall, x, y, -0.211, 0.013, 0.013, 2.943 - y, gold)
			_cyl(wall, x, y, -0.209, 0.043, 0.039, 0.126, gold)
			(wall.mb as MeshBatch).sphere(_t(c, x, y - 0.128, -0.134), Vector3(0.092, 0.211, 0.092), lit, Color.WHITE, 10, 14)
	for i in 3:
		var r := 0.547 + i * 0.044
		var ring := [Vector3(r, 0.783, -0.239)]
		for j in 27:
			var a := PI * j / 26
			ring.append(Vector3(cos(a) * r, 1.846 + sin(a) * r, -0.239))
		ring.append(Vector3(-r, 0.783, -0.239))
		_tube(wall, ring, 0.014, lit if i == 1 else gold)


static func _spa(c: Dictionary) -> void:
	var wall := _w(c)
	var glow := _glow("#ffefcd", 1.1, 1)
	var gold := Mats.surface("latao_escovado", 1)
	var dark := Mats.surface("nogueira_movel", 1)
	for i in 39:
		var x := (i - 19) * 0.092
		_box(wall, x, 1.51, -0.302, Vector3(0.066, 2.946, 0.042), dark)
	for side in [-1, 1]:
		for i in 6:
			var p := _t(c, side * 1.683, 1.17 + 0.186 * i, -0.239)
			(wall.mb as MeshBatch).sphere(p, Vector3.ONE * 0.044, glow, Color.WHITE, 6, 10)
		_box(wall, side * 1.688, 1.64, -0.264, Vector3(0.05, 1.152, 0.021), gold)
	_box(wall, 0, 2.341, -0.156, Vector3(3.58, 0.055, 0.319), dark)
	for i in 7:
		var x := (i - 3) * 0.454
		if i % 2 == 0:
			_cyl(wall, x, 2.369, -0.136, 0.101, 0.14, 0.14, Mats.surface("vaso_ceramica", 1))
			Plants.tuft(c.wall, _t(c, x, 2.49, -0.136), c.rng, 13, 0.339, Color("#236549"))
		else:
			for j in 3:
				_rbox(wall, x, 2.421 + j * 0.102, -0.129, Vector3(0.311, 0.097, 0.245), 0.046, Mats.surface("loucas", 1), _cl(["#fbebcc", "#71b7a8", "#f9f5e9"][j]))
	_box(c, 0, 0.391, -0.018, Vector3(3.1, 0.017, 0.051), _glow("#ffdeb4"))
	for i in 6:
		_box(c, -1.375 + i * 0.55, 0.68, 0.273, Vector3(0.141, 0.012, 0.018), _s("latao_escovado"))
	for i in 25:
		_rbox(c, (i - 12) * 0.124, 0.008, 0.656, Vector3(0.114, 0.015, 0.72), 0.005, _s("mesa_carvalho"))
	var top := _overhead(c)
	for i in 13:
		_box(top, (i - 6) * 0.289, 2.899, 0.31, Vector3(0.066, 0.147, 1.21), _s("nogueira_movel"))
	_box(top, 0, 2.923, 0.973, Vector3(3.59, 0.057, 0.061), _glow("#fff0d9"))


static func _linen_room(c: Dictionary) -> void:
	var wall := _w(c)
	var wood := Mats.surface("mesa_carvalho", 1)
	var light := _glow("#ffd39b", 1.1, 1)
	var trim := Mats.surface("latao_escovado", 1)
	for x in [-3.16, -2.12, -1.05, 0.39]:
		_box(wall, x, 2.06, -0.231, Vector3(0.034, 1.298, 0.068), trim)
		for y in [1.446, 2.018]:
			_box(wall, x, y, -0.075, Vector3(0.019, 0.024, 0.33), trim)
	for y in [1.48, 2.05]:
		_box(wall, -1.378, y, -0.077, Vector3(3.681, 0.04, 0.35), wood)
		_box(wall, -1.378, y - 0.036, 0.05, Vector3(3.5, 0.018, 0.019), light)
	for i in 6:
		var x := -2.874 + 0.591 * i
		_rbox(wall, x, 2.214, -0.09, Vector3(0.503, 0.286, 0.279), 0.034, Mats.surface("palha", 1))
		_box(wall, x, 2.234, 0.053, Vector3(0.153, 0.042, 0.007), Mats.surface("metal_preto", 1))
		_box(wall, x, 2.243, 0.056, Vector3(0.092, 0.011, 0.004), trim)
		if i in [0, 2, 3]:
			for j in 4:
				_rbox(wall, x + 0.012 * sin(j * 2.4), 1.545 + j * 0.088, -0.07, Vector3(0.422, 0.091, 0.283), 0.041, Mats.surface("loucas", 1), _cl(ROUPAS[(i + j * 3) % 10]))
		else:
			for j in 4: _bottle(wall, x - 0.157 + j * 0.102, 1.5, -0.077, _cl(ROUPAS[(i + j) % 10]), 0.25 + 0.072 * (j % 2))
	for i in 3:
		_rbox(c, -2.836 + i * 0.749, 0.012, 0.606, Vector3(0.731, 0.017, 0.57), 0.007, _s("palha"))


static func _terrace(c: Dictionary) -> void:
	var mat := _s("mesa_carvalho")
	var black := _s("metal_preto")
	var glow: Material = c.casa.night_glow("#ffae56", 1.28)
	for i in 56:
		var a := TAU * i / 56
		var u := Vector3(sin(a), 0, cos(a))
		var v := Vector3(cos(a), 0, -sin(a))
		var p := u * 0.44 + Vector3.UP * 0.009
		var q := u * 1.81 + Vector3.UP * 0.009
		(c.mb as MeshBatch).quad(c.xf * (p - v * 0.022), c.xf * (p + v * 0.022), c.xf * (q + v * 0.098), c.xf * (q - v * 0.098), Vector3.UP, mat, Color.WHITE * (0.79 + 0.055 * (i % 4)))
	_halo(c, Vector3.UP * 0.009, 1.811, 0.016, black)
	for sx: int in [-1, 1]:
		for sz: int in [-1, 1]:
			var x := 1.294 * sx
			var z := 1.117 * sz
			_cyl(c, x, 0, z, 0.083, 0.078, 0.786, black)
			_cyl(c, x, 0.786, z, 0.074, 0.074, 0.224, glow)
			_cyl(c, x, 1.01, z, 0.11, 0.021, 0.069, black)
			for j in 4:
				var a := j * PI / 2.0
				_cyl(c, x + 0.074 * cos(a), 0.784, z + 0.074 * sin(a), 0.007, 0.007, 0.235, black)


static func _atrium(c: Dictionary) -> void:
	var top := _overhead(c)
	var walnut := _s("nogueira_movel")
	var gold := _s("latao_escovado")
	var honey := _glow("#ffe9b9", 1.37)
	for j in 2:
		var w := 7.54 + j * 0.42
		var d := 4.99 + j * 0.42
		for s in [-1, 1]:
			_box(top, 0, 2.909, 4.215 + s * d * 0.5, Vector3(w, 0.084, 0.11), walnut)
			_box(top, s * w * 0.5, 2.909, 4.215, Vector3(0.11, 0.084, d + 0.11), walnut)
			_box(top, 0, 2.859, 4.215 + s * d * 0.5, Vector3(w, 0.018, 0.024), honey if j == 0 else gold)
			_box(top, s * w * 0.5, 2.859, 4.215, Vector3(0.024, 0.018, d + 0.11), honey if j == 0 else gold)
	_chandelier(top, Vector3(0, 2.622, 4.256), 1.093)
	for s: int in [-1, 1]:
		for i in 7:
			var x := (3.096 + i * 0.073) * s
			_box(_w(c), x, 1.5, 0.022, Vector3(0.044, 2.97, 0.092), Mats.surface("nogueira_movel", 1))
		_box(_w(c), s * 3.058, 1.49, 0.06, Vector3(0.017, 2.855, 0.041), _glow("#ffcb88", 1.4, 1))


static func _kitchen(c: Dictionary) -> void:
	var wall := _w(c)
	var wood := Mats.surface("nogueira_movel", 1)
	_box(wall, 0, 2.349, -0.099, Vector3(3.916, 0.055, 0.43), wood)
	for side: int in [-1, 1]:
		for j in 8:
			var x := side * (0.36 + j * 0.19)
			var mat := Mats.surface("loucas", 1)
			_cyl(wall, x, 2.377, -0.057, 0.068, 0.081, 0.164 + 0.083 * (j % 2), mat, _cl(["#f6d8aa", "#8e4424", "#f6b53f", "#188981"][j % 4]), 12)
			_cyl(wall, x, 2.541 + 0.083 * (j % 2), -0.057, 0.084, 0.081, 0.027, wood)
			_box(wall, x, 2.477, 0.021, Vector3(0.084, 0.044, 0.007), mat)
		for x in [0.887, 1.277, 1.751]:
			_box(wall, side * x, 1.697, 0.048, Vector3(0.118, 0.013, 0.024), Mats.surface("latao_escovado", 1))


static func _gym(c: Dictionary) -> void:
	var wall := _w(c)
	var top := _overhead(c)
	var frame := Mats.surface("metal_preto", 1)
	var orange := _glow("#ff7138", 1.4, 1)
	var white := _glow("#fff7da", 1.05, 1)
	var w := float(c.f.larg) if float(c.f.larg) > 0 else float(c.f.def.larg)
	var h := float(c.f.def.alt)
	for j in 2:
		var y := 0.102 + (h + 0.021) * j
		_box(wall, 0, y, 0.056, Vector3(w + 0.06, 0.022, 0.022), orange)
	for j in 7:
		_box(wall, (j / 6.0 - 0.5) * w, 0.122 + h * 0.5, 0.047, Vector3(0.028, h, 0.025), frame)
		if j % 3 == 0: _box(wall, (j / 6.0 - 0.5) * w, 0.122 + h * 0.5, 0.062, Vector3(0.013, h, 0.014), white)
	_box(wall, 0, 2.661, 0.032, Vector3(5.844, 0.454, 0.057), frame)
	for side: int in [-1, 1]:
		for j in 9:
			var x := side * (0.986 + j * 0.212)
			wall.mb.box(_t(c, x, 2.661, 0.066, 0, 0, -side * 0.34), Vector3(0.091, 0.332, 0.02), orange if j % 3 == 0 else white)
	c.casa.neon(_t(c, 0, 2.66, 0.078), "ENERGIA", "#ffc269", 0.265)
	for j in 2:
		for i in 3:
			var x := (i - 1) * 1.89
			var z := 1.446 + 3.097 * j
			var ring := []
			for k in 7:
				var a := PI * k / 3.0 + PI / 6
				ring.append(Vector3(x + cos(a) * 0.996, 2.799, z + sin(a) * 0.996))
			_tube(top, ring, 0.048, _s("metal_preto"))
			for k in 7: ring[k].y -= 0.043
			_tube(top, ring, 0.016, _glow("#ff8742" if i == 1 else "#fff5db", 1.41))
			for k in [1, 4]: _cyl(top, ring[k].x, 2.795, ring[k].z, 0.013, 0.013, 0.179, _s("metal_preto"))
