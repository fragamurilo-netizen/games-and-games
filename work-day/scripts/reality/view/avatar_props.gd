extends Node3D
## Objetos que aparecem nas mãos conforme a pose (anim.items): copo, garfo, espátula, frigideira,
## prato, esponja, escova, halter, vassoura, roupa, cartas, fone, caixa da prova. Malhas feitas por
## código e divididas por todos. Fica dentro do esqueleto, então usa as coordenadas dele.

static var _meshes: Dictionary = {}
var _nodes: Dictionary = {}


func sync(a: Object) -> void:
	var used := {}
	for it: Array in a.items:
		var id: String = it[0]
		var key := id
		var xf: Transform3D
		if it[1] is Transform3D:
			xf = it[1]
		else:
			key = "%s%d" % [id, it[1]]
			xf = a.palm_at(a._cur_rot, a._cur_root, int(it[1]))
		if not xf.is_finite():
			continue
		used[key] = true
		if not _nodes.has(key):
			var n := MeshInstance3D.new()
			n.mesh = mesh(id)
			n.layers = HumanBuilder.BODY_LAYER
			add_child(n)
			_nodes[key] = n
		(_nodes[key] as MeshInstance3D).transform = xf
		(_nodes[key] as MeshInstance3D).visible = true
	for k: String in _nodes:
		if not used.has(k):
			(_nodes[k] as MeshInstance3D).visible = false


func clear() -> void:
	for k: String in _nodes:
		(_nodes[k] as MeshInstance3D).visible = false


static func _mat(hex: String, rough := 0.6, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.html(hex)
	m.roughness = rough
	m.metallic = metal
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## Junta primitivas numa malha só: [[mesh, transform, material], ...].
static func _join(parts: Array) -> ArrayMesh:
	var out := ArrayMesh.new()
	for q: Array in parts:
		var st := SurfaceTool.new()
		st.append_from(q[0], 0, q[1])
		st.set_material(q[2])
		st.commit(out)
	return out


static func _cyl(r0: float, r1: float, h: float, sides := 20) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r1
	c.bottom_radius = r0
	c.height = h
	c.radial_segments = sides
	c.rings = 1
	return c


static func _box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b


static func _ball(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 16
	s.rings = 8
	return s


static func mesh(id: String) -> Mesh:
	if _meshes.has(id):
		return _meshes[id]
	var P: Array = []
	var I := Transform3D.IDENTITY
	var along := Basis(Vector3.RIGHT, PI * 0.5)        # cilindro deitado no eixo Z
	match id:
		"copo":
			var glass := _mat("#cfe6ee", 0.08)
			glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			glass.albedo_color.a = 0.34
			P = [[_cyl(0.026, 0.034, 0.1), I, glass], [_cyl(0.024, 0.029, 0.062), Transform3D(Basis(), Vector3(0, -0.014, 0)), _mat("#d9660f", 0.25)]]
		"garfo":
			var st := _mat("#cdd3d8", 0.25, 0.85)
			P = [[_box(Vector3(0.009, 0.004, 0.085)), Transform3D(Basis(), Vector3(0, 0, 0.025)), st], [_box(Vector3(0.022, 0.003, 0.02)), Transform3D(Basis(), Vector3(0, 0, 0.076)), st]]
			for k in 4:
				P.append([_box(Vector3(0.0028, 0.002, 0.034)), Transform3D(Basis(), Vector3((k - 1.5) * 0.0062, 0, 0.102)), st])
		"comida":
			P = [[_ball(0.011), Transform3D(Basis().scaled(Vector3(1.2, 0.8, 1.1)), Vector3.ZERO), _mat("#c98a3e", 0.8)]]
		"espatula":
			P = [[_cyl(0.008, 0.008, 0.2, 10), Transform3D(along, Vector3(0, 0, 0.07)), _mat("#7a4a28", 0.7)], [_box(Vector3(0.05, 0.006, 0.075)), Transform3D(Basis(), Vector3(0, 0, 0.205)), _mat("#8f5a32", 0.7)]]
		"frigideira":
			var iron := _mat("#23252a", 0.45, 0.4)
			P = [[_cyl(0.105, 0.125, 0.045, 28), Transform3D(Basis(), Vector3(0, 0.0, 0)), iron], [_cyl(0.108, 0.108, 0.004, 28), Transform3D(Basis(), Vector3(0, 0.022, 0)), _mat("#d99a3f", 0.7)],
				[_box(Vector3(0.024, 0.014, 0.17)), Transform3D(Basis(), Vector3(0, 0.012, -0.20)), _mat("#17181a", 0.6)]]
			for k in 9:
				var g := k * 2.4
				P.append([_ball(0.014), Transform3D(Basis(), Vector3(cos(g) * 0.012 * sqrt(k) * 2.2, 0.027, sin(g) * 0.012 * sqrt(k) * 2.2)), _mat(["#c0392b", "#6f9e3f", "#f1d9a0"][k % 3], 0.7)])
		"prato":
			var china := _mat("#f3efe6", 0.2)
			P = [[_cyl(0.075, 0.115, 0.014, 32), I, china], [_cyl(0.078, 0.078, 0.004, 32), Transform3D(Basis(), Vector3(0, 0.0075, 0)), _mat("#e2ddd0", 0.25)]]
		"esponja":
			P = [[_box(Vector3(0.095, 0.022, 0.06)), Transform3D(Basis(), Vector3(0, 0.014, 0)), _mat("#f2c531", 0.95)], [_box(Vector3(0.095, 0.008, 0.06)), Transform3D(Basis(), Vector3(0, -0.001, 0)), _mat("#3f8f4f", 0.95)]]
		"escova":
			P = [[_box(Vector3(0.010, 0.006, 0.15)), Transform3D(Basis(), Vector3(0, 0, 0.06)), _mat("#2f9bd8", 0.35)], [_box(Vector3(0.009, 0.011, 0.022)), Transform3D(Basis(), Vector3(0, 0.008, 0.123)), _mat("#f5f7f8", 0.8)]]
		"halter":
			var iron := _mat("#2a2c31", 0.4, 0.5)
			P = [[_cyl(0.014, 0.014, 0.15, 12), Transform3D(along, Vector3.ZERO), _mat("#b9bec4", 0.3, 0.8)]]
			for s in [-1, 1]:
				P.append([_cyl(0.042, 0.042, 0.045, 8), Transform3D(along, Vector3(0, 0, 0.085 * s)), iron])
		"vassoura":
			P = [[_cyl(0.011, 0.011, 1.2, 10), Transform3D(along, Vector3(0, 0, 0.6)), _mat("#2f7fb5", 0.45)]]
			P.append([_box(Vector3(0.30, 0.05, 0.05)), Transform3D(Basis(), Vector3(0, 0, 1.2)), _mat("#1d4f73", 0.6)])
			P.append([_box(Vector3(0.31, 0.055, 0.05)), Transform3D(Basis(), Vector3(0, 0, 1.24)), _mat("#e7ecef", 0.98)])
		"roupa":
			for k in 6:
				P.append([_ball(0.075), Transform3D(Basis.from_euler(Vector3(k, k * 2.1, k * 0.7)).scaled(Vector3(1.0, 0.62, 0.85)), Vector3(cos(k * 1.05) * 0.05, 0.012 * (k % 3), sin(k * 1.05) * 0.04)), _mat(["#e8e2d6", "#4aa8df", "#ff7f5c"][k % 3], 0.95)])
		"cartas":
			for k in 5:
				var fan := Basis(Vector3.BACK, deg_to_rad((2 - k) * 13.0))
				P.append([_box(Vector3(0.056, 0.086, 0.0008)), Transform3D(fan, fan * Vector3(0, 0.043, 0) + Vector3(0, -0.03, k * 0.0012)), _mat("#c0263b" if k % 2 else "#b01f34", 0.5)])
				P.append([_box(Vector3(0.050, 0.080, 0.0009)), Transform3D(fan, fan * Vector3(0, 0.043, 0) + Vector3(0, -0.03, k * 0.0012 - 0.0002)), _mat("#fbfaf5", 0.5)])
		"fone":
			var dark := _mat("#16171b", 0.4)
			var arc := TorusMesh.new()
			arc.inner_radius = 0.088
			arc.outer_radius = 0.102
			arc.rings = 24
			arc.ring_segments = 8
			P = [[arc, Transform3D(Basis(Vector3.RIGHT, PI * 0.5).scaled(Vector3(1, 1.25, 1)), Vector3(0, 0.055, 0.0)), dark]]
			for s in [-1, 1]:
				P.append([_cyl(0.036, 0.034, 0.028, 18), Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.088 * s, 0.03, 0.004)), dark])
				P.append([_cyl(0.022, 0.022, 0.03, 18), Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.091 * s, 0.03, 0.004)), _mat("#ff6a13", 0.4)])
		"caixa":
			P = [[_box(Vector3(0.30, 0.20, 0.22)), I, _mat("#ff6a13", 0.55)], [_box(Vector3(0.304, 0.05, 0.224)), I, _mat("#f7f3ea", 0.55)]]
		_:
			P = [[_ball(0.02), I, _mat("#ffffff")]]
	_meshes[id] = _join(P)
	return _meshes[id]
