extends RefCounted
## Malhas locais ao punho. Um material por acabamento, lotes estáticos e
## apenas a parte consumível separada. Não criamos malhas no ciclo de animação.
static var _cache := {}
const CREAM := Color("fff5df")
const TEAL := Color("137575")
const GOLD := Color("edb452")


static func get_mesh(id: String) -> ArrayMesh:
	if _cache.has(id):
		return _cache[id]
	var m := MeshBatch.new()
	var paint := Mats.vertex_colored(0.33)
	var paper := Mats.vertex_colored(0.78)
	match id:
		"beer": _can(m)
		"coffee": _cup(m, paint)
		"water": _bottle(m, paint)
		"coffee_level":
			m.cyl(Transform3D.IDENTITY, 0.035, 0.035, 0.001, paint, Color("582915"), 32)
			_band(m, 0.034, 0.001, 0.0016, paint, Color("c08954"))
		"water_level":
			m.cyl(Transform3D.IDENTITY, 0.029, 0.029, 1, paint, Color("80cee1"), 24)
		"snack":
			m.rbox(_at(0, -0.035, 0), Vector3(0.076, 0.055, 0.057), 0.012, paper, Color("ecddba"))
			for y in [-0.018, -0.023]:
				m.box_at(Vector3(0, y, 0.029), Vector3(0.061, 0.002, 0.001), paper, TEAL)
		"snack_level": _sandwich(m, paper)
		"smoke":
			m.cyl(_along(0), 0.0047, 0.0047, 0.024, paper, Color("c8884e"))
			for z in [0.003, 0.019, 0.021]:
				m.cyl(_along(z), 0.0048, 0.0048, 0.001, paper, CREAM)
		"smoke_level":
			m.cyl(_along(0), 0.0047, 0.0047, 1.0, paper, CREAM)
		"ember":
			m.cyl(_along(0), 0.0049, 0.0045, 0.005, paper, Color("ff9243"))
			m.cyl(_along(0.005), 0.0047, 0.0036, 0.005, paper, Color("776e68"))
	_cache[id] = m.commit()
	return _cache[id]


static func _at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))


static func _along(z: float) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, z))


static func _band(m: MeshBatch, radius: float, y: float, size: float, mat: Material, col: Color) -> void:
	var path := PackedVector3Array()
	var widths := PackedFloat32Array()
	for i in 33:
		path.append(Vector3(radius * sin(i * TAU / 32), y, radius * cos(i * TAU / 32)))
		widths.append(size)
	m.tube(path, widths, mat, col, 6)


static func _can(m: MeshBatch) -> void:
	var metal := Mats.painted(Color("dce5ea"), 0.26, 0.79, 0.13)
	var ink := Mats.vertex_colored(0.33).duplicate() as StandardMaterial3D
	ink.metallic = 0.41
	ink.clearcoat_enabled = true
	ink.clearcoat = 0.55
	m.cyl(_at(0, -0.060, 0), 0.027, 0.033, 0.006, metal, Color.WHITE, 32)
	m.cyl(_at(0, -0.054, 0), 0.033, 0.033, 0.105, ink, Color("b64324"), 32)
	m.cyl(_at(0, 0.051, 0), 0.033, 0.028, 0.009, metal, Color.WHITE, 32)
	for y in [-0.059, 0.060]:
		_band(m, 0.0275, y, 0.0015, metal, Color.WHITE)
	for y in [-0.044, 0.035]:
		m.cyl(_at(0, y, 0), 0.0332, 0.0332, 0.008, ink, GOLD, 32, false)
		_band(m, 0.0332, y + 0.010, 0.00065, ink, CREAM)
	# Selo em relevo e espigas em ambos os lados da lata.
	for side in [1, -1]:
		m.sphere(_at(0, 0, side * 0.030), Vector3(0.022, 0.029, 0.005), ink, CREAM, 10, 18)
		m.sphere(_at(0, 0, side * 0.031), Vector3(0.018, 0.026, 0.005), ink, TEAL, 9, 18)
		for i in 6:
			var dir := 1 if i % 2 else -1
			var xf := _at(0.004 * dir, -0.014 + i * 0.005, side * 0.035)
			xf.basis = Basis(Vector3.BACK, -0.8 * dir)
			m.sphere(xf, Vector3(0.0032, 0.007, 0.002), ink, GOLD, 5, 8)
	m.sphere(_at(0, 0.0604, -0.014), Vector3(0.009, 0.001, 0.010), ink, Color("22272d"), 4, 14)
	m.rbox(_at(0, 0.062, 0.005), Vector3(0.012, 0.003, 0.020), 0.001, metal)
	m.sphere(_at(0, 0.063, 0.009), Vector3(0.004, 0.001, 0.004), ink, Color("475261"), 3, 10)


static func _cup(m: MeshBatch, mat: Material) -> void:
	m.cyl(_at(0, -0.046, 0), 0.033, 0.037, 0.006, mat, TEAL, 32)
	m.cyl(_at(0, -0.040, 0), 0.037, 0.040, 0.085, mat, TEAL, 32, false)
	for i in 32:
		var left := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 32)
		var right := Vector3.RIGHT.rotated(Vector3.UP, (i + 1) * TAU / 32)
		m.quad(left * 0.036 + Vector3.UP * 0.045, right * 0.036 + Vector3.UP * 0.045,
			right * 0.033 - Vector3.UP * 0.040, left * 0.033 - Vector3.UP * 0.040, -(left+right).normalized(), mat, CREAM)
	_band(m, 0.038, 0.045, 0.0022, mat, CREAM)
	_band(m, 0.0395, 0.030, 0.0013, mat, GOLD)
	var loop := PackedVector3Array()
	var widths := PackedFloat32Array()
	for i in 17:
		loop.append(Vector3(-0.036 - 0.031 * sin(i * PI / 16), 0.029 * cos(i * PI / 16), 0))
		widths.append(0.006)
	m.tube(loop, widths, mat, TEAL)


static func _bottle(m: MeshBatch, paint: Material) -> void:
	var shell := StandardMaterial3D.new()
	shell.albedo_color = Color(0.54, 0.85, 0.99, 0.29)
	shell.roughness = 0.13
	shell.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cyl(_at(0,-0.091,0), 0.032, 0.032, 0.139, shell, Color.WHITE, 28)
	m.cyl(_at(0,0.048,0), 0.032, 0.013, 0.031, shell, Color.WHITE, 28, false)
	m.cyl(_at(0,0.079,0), 0.013, 0.013, 0.019, shell, Color.WHITE, 24, false)
	for y in [-0.085, -0.075, -0.065, -0.055, -0.045, 0.031, 0.042]:
		_band(m, 0.032, y, 0.0013, shell, Color.WHITE)
	for y in [0.080, 0.089, 0.093, 0.098]:
		_band(m, 0.013, y, 0.0015, paint, Color("5ecace"))
	m.cyl(_at(0,-0.038,0), 0.0324, 0.0324, 0.059, paint, Color("145fa0"), 32, false)
	for y in [-0.036, 0.017]:
		_band(m, 0.0324, y, 0.001, paint, CREAM)
	m.sphere(_at(0,-0.014,0.031), Vector3(0.012, 0.011, 0.003), paint, CREAM, 7, 12)
	m.tri(Vector3(0,0.008,0.033), Vector3(0.011,-0.012,0.033), Vector3(-0.011,-0.012,0.033), Vector3.BACK, paint, CREAM)


static func _sandwich(m: MeshBatch, mat: Material) -> void:
	for z in [-0.017, 0.017]:
		m.rbox(_at(0, 0, z), Vector3(0.070, 0.085, 0.016), 0.007, mat, Color("c57c3c"))
		m.rbox(_at(0, 0, z), Vector3(0.063, 0.079, 0.017), 0.007, mat, Color("ffd796"))
		for i in 13:
			m.sphere(_at(sin(i*2.4)*0.021, cos(i*0.84)*0.031, z * 1.51), Vector3(0.001, 0.0023, 0.0009), mat, CREAM, 4, 6)
	m.rbox(_at(0,0,-0.004), Vector3(0.074, 0.085, 0.009), 0.004, mat, Color("bb4228"))
	m.box_at(Vector3(0,0,0.003), Vector3(0.080, 0.085, 0.005), mat, GOLD)
	for i in 8:
		m.sphere(_at(0, i * 0.010 - 0.035, 0.008), Vector3(0.042 + sin(i) * 0.002, 0.009, 0.004), mat, Color("6ca22a"), 4, 10)
