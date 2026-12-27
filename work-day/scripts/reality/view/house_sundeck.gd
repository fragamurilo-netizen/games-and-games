extends "res://scripts/reality/view/house_props.gd"


static func lounge(c: Dictionary) -> void:
	var wood := _m(c, "corpo")
	var pad := _m(c, "estofado")
	var cloth := _m(c, "toalha")
	var brass := _s("latao_escovado")
	var cream := _s({"p": "tecido", "a": "#f3e8d3", "b": "#e5cb98", "s": 0.12, "bump": 0.42})
	for k in 14:
		_rbox(c, 0, 0.31, -0.18 + k * 0.084, Vector3(0.627, 0.023, 0.071), 0.006, wood)
	for sx in [-1, 1]:
		_rbox(c, sx * 0.319, 0.269, 0, Vector3(0.052, 0.081, 1.976), 0.011, wood)
		_tube(c, [Vector3(0.287 * sx, 0.262, -0.206), Vector3(0.287 * sx, 0.434, -0.953)], 0.018, wood)
		_tube(c, [Vector3(0.284 * sx, 0.265, -0.567), Vector3(0.284 * sx, 0.406, -0.805)], 0.013, brass)
		for z in [-0.766, 0.804]:
			_rbox(c, 0.317 * sx, 0.143, z, Vector3(0.062, 0.259, 0.078), 0.008, wood)
			_rbox(c, 0.317 * sx, 0.017, z, Vector3(0.063, 0.033, 0.081), 0.005, brass)
			_hcyl(c, 0.349 * sx, 0.27, z, 0.012, 0.009, brass)
		_hcyl(c, 0.348 * sx, 0.268, -0.19, 0.027, 0.012, brass)
	_rbox(c, 0, 0.354, 0.371, Vector3(0.627, 0.076, 1.192), 0.034, pad)
	_rbox(c, 0, 0.441, -0.587, Vector3(0.627, 0.088, 0.777), 0.039, pad, Color.WHITE, 0.0, 0.224)
	for sx in [-1, 1]:
		_tube(c, [Vector3(sx * 0.313, 0.379, 0.923), Vector3(sx * 0.313, 0.379, -0.204), Vector3(sx * 0.313, 0.551, -0.931)], 0.0047, cloth)
	_hcyl(c, 0, 0.599, -0.826, 0.061, 0.451, cloth)
	for sx in [-1, 1]:
		_hcyl(c, 0.226 * sx, 0.599, -0.826, 0.054, 0.006, cream)
		_hcyl(c, 0.229 * sx, 0.599, -0.826, 0.038, 0.006, cloth)
		_hcyl(c, 0.185 * sx, 0.599, -0.826, 0.062, 0.013, cream)
	var bias: float = c.rng.randf_range(-0.013, 0.013)
	var prior := Vector3.ZERO
	for k in 33:
		var u := (k - 16) / 16.0
		var slope := clampf((absf(u) - 0.69) / 0.31, 0.0, 1.0)
		var x := 0.312 * clampf(u / 0.69, -1.0, 1.0) + signf(u) * 0.043 * sin(1.42 * slope)
		var y := 0.399 + 0.002 * cos(7.0 * u) - (0.147 + bias * signf(u)) * pow(slope, 1.8)
		var p := Vector3(x, y, 0.544 + x * bias)
		if k > 0:
			var norm := Vector3.BACK.cross(p - prior).normalized()
			for band in [[-0.31, -0.264], [-0.264, -0.244], [-0.244, -0.221], [-0.221, -0.214], [-0.214, 0.214], [0.214, 0.221], [0.221, 0.244], [0.244, 0.264], [0.264, 0.31]]:
				var a := Vector3.BACK * float(band[0])
				var b := Vector3.BACK * float(band[1])
				var accent := absf(band[1] - band[0]) < 0.021
				c.mb.quad(c.xf * (prior + a), c.xf * (p + a), c.xf * (p + b), c.xf * (prior + b), c.xf.basis * norm, cream if accent else cloth)
		if k in [0, 32]:
			for j in 23:
				var fringe := p + Vector3.BACK * (0.027 * j - 0.3)
				_tube(c, [fringe, fringe + Vector3(0.005 * sin(j), -0.038 + 0.009 * cos(j), 0)], 0.003, cream, Color.WHITE, 5)
		prior = p


static func umbrella(c: Dictionary) -> void:
	var pole := _m(c, "pe")
	var metal := _s("latao_escovado")
	var shell := _s("marmore_travertino")
	_cyl(c, 0, 0, 0, 0.201, 0.168, 0.083, shell, Color.WHITE, 28)
	_cyl(c, 0, 0.063, 0, 0.052, 0.037, 0.143, metal)
	_cyl(c, 0, 0.17, 0, 0.033, 0.032, 2.431, pole, Color.WHITE, 20)
	_cyl(c, 0, 1.776, 0, 0.049, 0.054, 0.161, metal)
	_cyl(c, 0, 2.583, 0, 0.061, 0.039, 0.069, metal)
	_cyl(c, 0, 0.434, 0, 0.176, 0.199, 0.033, shell, Color.WHITE, 28)
	_cyl(c, 0, 0.462, 0, 0.201, 0.202, 0.009, metal, Color.WHITE, 28)
	_bottle(c, -0.091, 0.471, 0.041, _cl("#5ea693"), 0.217)
	for sign_z in [-1, 1]:
		_cyl(c, 0.067, 0.471, 0.104 * sign_z, 0.033, 0.041, 0.113, _s("loucas"), _cl("#fff4d8"), 16)
		_cyl(c, 0.067, 0.582, 0.104 * sign_z, 0.037, 0.037, 0.003, _s("#e89835"), Color.WHITE, 16)
		_tube(c, [Vector3(0.068, 0.581, 0.1 * sign_z), Vector3(0.075, 0.635, 0.122 * sign_z)], 0.003, metal)
	var top := Vector3(-0.848, 2.61, 0.0)
	_tube(c, [Vector3(0, 2.269, 0), top - Vector3.UP * 0.049], 0.024, pole)
	var mb: MeshBatch = c.leaf_solid
	var fabric := Plants.cloth()
	var edge := Color(0.985, 0.905, 0.714, 0.08)
	var start: Vector3
	var last: Vector3
	var peak := func(angle: float, r: float, wave: float) -> Vector3:
		var radial := Vector3(cos(angle), 0, sin(angle))
		return top + 1.187 * r * radial - Vector3.UP * (0.413 * pow(r, 1.52) + wave * 0.028 * r)
	for i in 12:
		var a := TAU * i / 12
		var side := Color(0.85, 0.35, 0.2, 0.09) if i % 2 == 0 else Color(1.0, 0.941, 0.803, 0.08)
		var rib := []
		for j in 5: rib.append(peak.call(a, j / 4.0, 0) - Vector3.UP * 0.015)
		_tube(c, rib, 0.011, pole, Color.WHITE, 6)
		_tube(c, [Vector3(0, 1.913, 0), rib[2]], 0.009, metal, Color.WHITE, 6)
		for k in 6:
			var t0 := k / 6.0
			var t1 := (k + 1) / 6.0
			var angle0 := a + t0 * TAU / 12
			var angle1 := a + t1 * TAU / 12
			for j in 4:
				var p0: Vector3 = peak.call(angle0, j / 4.0, sin(PI * t0))
				var p1: Vector3 = peak.call(angle1, j / 4.0, sin(PI * t1))
				var p2: Vector3 = peak.call(angle1, (j + 1) / 4.0, sin(PI * t1))
				var p3: Vector3 = peak.call(angle0, (j + 1) / 4.0, sin(PI * t0))
				var normal := (p2 - p0).cross(p3 - p0).normalized()
				if normal.y < 0: normal = -normal
				if j == 0: mb.tri(c.xf * p0, c.xf * p2, c.xf * p3, c.xf.basis * normal, fabric, side)
				else: mb.quad(c.xf * p0, c.xf * p1, c.xf * p2, c.xf * p3, c.xf.basis * normal, fabric, side)
				if j == 3:
					start = p3 - Vector3.UP * (0.102 + 0.057 * sin(t0 * PI))
					last = p2 - Vector3.UP * (0.102 + 0.057 * sin(t1 * PI))
					var outward: Vector3 = c.xf.basis * Vector3(cos(angle0), 0, sin(angle0))
					mb.quad(c.xf * p3, c.xf * p2, c.xf * last, c.xf * start, outward, fabric, side)
					mb.quad(c.xf * start, c.xf * last, c.xf * (last - Vector3.UP * 0.017), c.xf * (start - Vector3.UP * 0.017), outward, fabric, edge)
	_backdrop(c)


static func _backdrop(c: Dictionary) -> void:
	var k := _w(c)
	k.xf = _t(c, 0.312, 0, 0, -PI * 0.5)
	var wood := Mats.surface("nogueira_movel", 1)
	var gold := Mats.surface("latao_escovado", 1)
	var tile := Mats.surface({"p": "ceramica", "s": 0.092, "a": "#1a6967", "b": "#287977", "r": 0.27, "bump": 0.24}, 1)
	var lit: Material = c.casa.night_glow("#ffd49a", 1.9)
	_box(k, 0, 1.759, -0.033, Vector3(2.847, 3.5, 0.046), wood)
	for i in 25:
		var x := (i - 12) * 0.112
		_box(k, x, 1.734, 0, Vector3(0.071, 3.455, 0.044), wood, Color.WHITE * (0.74 + 0.072 * (i % 5)))
	_box(k, 0, 0.986, 0.034, Vector3(1.978, 1.97, 0.025), tile)
	for i in 32:
		var a := PI * i / 32
		var b := PI * (i + 1) / 32
		var o := Vector3(0, 1.969, 0.046)
		k.mb.tri(k.xf * o, k.xf * (o + Vector3(cos(a), sin(a), 0) * 0.989), k.xf * (o + Vector3(cos(b), sin(b), 0) * 0.989), k.xf.basis.z, tile)
	for j in 2:
		var r := 0.991 + j * 0.069
		var pts := [Vector3(r, 0.015, 0.054)]
		for i in 33:
			var a := PI * i / 32
			pts.append(Vector3(r * cos(a), 1.97 + r * sin(a), 0.054))
		pts.append(Vector3(-r, 0.015, 0.054))
		_tube(k, pts, 0.023 if j == 0 else 0.011, gold if j == 0 else lit)
	_box(k, 0, 3.452, 0.015, Vector3(2.85, 0.068, 0.126), gold)
	_box(k, 0, 3.407, 0.028, Vector3(2.847, 0.019, 0.072), lit)
	for side in [-1, 1]:
		_cyl(k, 1.251 * side, 1.138, 0.052, 0.049, 0.049, 0.415, lit)
		for y in [1.071, 1.551]: _cyl(k, 1.251 * side, y, 0.052, 0.056, 0.058, 0.069, gold)
	c.casa.lamp(_t(k, 0, 1.928, 0.48).origin, Color("#ffaf6d"), 1.81, 3.54, "jardim")


static func poolside(h: Node3D, center: Vector3, half: Vector2) -> void:
	var bb: MeshBatch = h._furn_mb["P"]
	var gap := _s({"p": "liso", "a": "#483428", "r": 0.69})
	var pins := _s("latao_escovado")
	for s: int in [-1, 1]:
		for i in 2:
			var across := Vector3.RIGHT if i == 0 else Vector3.BACK
			var side := Vector3.BACK if i == 0 else Vector3.RIGHT
			var width := half.x if i == 0 else half.y
			var depth := half.y if i == 0 else half.x
			for k in 4:
				var dist := depth + 0.429 + k * 0.136
				var at := center + side * dist * s + Vector3.UP * 0.0016
				var span := width + 0.429 + k * 0.136
				bb.box_at(at, across * (span * 2.0) + side * 0.007 + Vector3.UP * 0.002, gap)
				var count := ceili(span / 1.18)
				for j in 2 * count + 1:
					var joint_ := at + across * ((j - count) * span / count)
					bb.box_at(joint_ - side * s * 0.066, across * 0.006 + side * 0.133 + Vector3.UP * 0.002, gap)
					if k != 0:
						for offset in [-1, 1]:
							bb.cyl(Transform3D(Basis.IDENTITY, joint_ - side * s * 0.064 + across * offset * 0.029), 0.005, 0.005, 0.002, pins, Color.WHITE, 6)
	var inox := _s("inox")
	for s: int in [-1, 1]:
		var pos := center + Vector3(half.x + 0.42, 0.004, s * 0.24)
		bb.cyl(Transform3D(Basis.IDENTITY, pos), 0.073, 0.051, 0.04, inox, Color.WHITE, 20)
		bb.cyl(Transform3D(Basis.IDENTITY, pos + Vector3.UP * 0.04), 0.031, 0.027, 0.057, inox, Color.WHITE, 20)
	for k in 3:
		for i in 4:
			bb.box_at(center + Vector3(half.x - 0.078 + 0.019 * i, -0.335 - k * 0.28, 0), Vector3(0.008, 0.004, 0.432), _s("metal_preto"))
