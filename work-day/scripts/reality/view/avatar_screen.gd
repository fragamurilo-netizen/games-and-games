extends Node3D


const RADIUS := 0.56
const HEIGHT := 2.22
static var _folds: ArrayMesh
var _model: MeshInstance3D


static func fits(layout: OfficeLayout, at: Vector3, others: PackedVector3Array) -> bool:
	if layout == null or not at.is_finite() or absf(at.y) > 0.055: return false
	for peer: Vector3 in others:
		if peer.distance_squared_to(at) < 1.22 * 1.22: return false
	var room := layout.room_at(at)
	if not layout.rooms.has(room): return false
	for i in 17:
		var point := at + Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 16.0) * (0.62 if i < 16 else 0.0)
		var cell := layout.to_cell(point)
		if not layout.nav.is_in_boundsv(cell) or layout.nav.is_point_solid(cell) or layout.room_at(point) != room: return false
	return true


static func fabric() -> ArrayMesh:
	if _folds: return _folds
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cloth := ShaderMaterial.new()
	cloth.shader = preload("res://assets/shaders/reality_biombo.gdshader")
	st.set_material(cloth)
	var bands := [0.0, 0.018, 0.065, 0.073, 0.85, 0.86, 0.91, 1.0]
	for i in range(-36, 36):
		var a := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 72.0) * (RADIUS - 0.035 * posmod(i, 2))
		var b := Vector3.FORWARD.rotated(Vector3.UP, (i + 1) * TAU / 72.0) * (RADIUS - 0.035 * posmod(i + 1, 2))
		for j in bands.size() - 1:
			var lo: Vector3 = Vector3.UP * bands[j] * HEIGHT
			var hi: Vector3 = Vector3.UP * bands[j + 1] * HEIGHT
			st.set_color(Color("dbb685") if j in [2, 4] else Color("15505b") if j in [1, 5] else Color("103844"))
			var ring := [a + lo, b + lo, b + hi, b + hi, a + hi, a + lo]
			for k in 6:
				var angle := (i + (1 if k in [1, 2, 3] else 0)) * TAU / 72.0
				st.set_uv(Vector2(angle, 0))
				st.add_vertex(ring[k])
		st.set_color(Color("104655"))
		for k in 3:
			st.set_uv(Vector2((i + mini(k, 1)) * TAU / 72.0, 1))
			st.add_vertex([a, b, Vector3.ZERO][k] + Vector3.UP * HEIGHT)
	st.generate_normals()
	_folds = st.commit()
	return _folds


func _ready() -> void:
	_model = MeshInstance3D.new()
	_model.mesh = fabric()
	add_child(_model)


func open(amount: float) -> void:
	visible = amount > 0.005
	_model.set_instance_shader_parameter("closure", clampf(amount, 0.005, 1.0))
