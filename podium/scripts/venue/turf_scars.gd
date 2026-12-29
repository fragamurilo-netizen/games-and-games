extends MultiMeshInstance3D
## Um lote por campo. Só atualiza durante o carrinho, seguindo o quadril.
## A próxima partida reaproveita o lote vazio.
const LIMIT := 48
var starts := PackedVector3Array()
var cursor := 0


func _init() -> void:
	var patch := PlaneMesh.new()
	patch.size = Vector2.ONE
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://assets/shaders/turf_scars.gdshader")
	patch.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = patch
	multimesh.instance_count = LIMIT
	starts.resize(LIMIT)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	reset()


func reset() -> void:
	cursor = 0
	multimesh.visible_instance_count = 0


func begin(at: Vector3, speed: float, rain: float) -> int:
	var index := cursor % LIMIT
	cursor += 1
	starts[index] = Vector3(at.x, 0.012, at.z)
	var strength := clampf(0.22 + speed * 0.07 + 0.19 * rain, 0.0, 0.92)
	multimesh.set_instance_custom_data(index, Color(strength, fposmod(float(cursor) * 0.618, 1.0), 0, 1))
	extend_mark(index, at)
	multimesh.visible_instance_count = mini(cursor, LIMIT)
	return index


func extend_mark(index: int, at: Vector3) -> void:
	var a := starts[index]
	var delta := Vector3(at.x - a.x, 0.0, at.z - a.z).limit_length(3.2)
	var basis := Basis(Vector3.UP, atan2(delta.x, delta.z) if delta.length_squared() > 0.0001 else 0.0)
	basis.x *= 0.41
	basis.z *= delta.length() + 0.26
	multimesh.set_instance_transform(index, Transform3D(basis, a + delta * 0.5))
