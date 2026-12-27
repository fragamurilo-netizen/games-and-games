extends MeshInstance3D

const B = preload("res://scripts/actors/human_builder.gd")
static var plane: PlaneMesh
var mat := ShaderMaterial.new()


func _init() -> void:
	if not plane:
		plane = PlaneMesh.new()
		plane.size = Vector2(1.92, 1.92)
	mesh = plane
	mat.shader = preload("res://assets/shaders/reality_contact.gdshader")
	mat.render_priority = -12
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	position.y = 0.019
	visibility_range_end = 22.0
	visibility_range_end_margin = 2.5


func follow(a: Object, pose: String) -> void:
	visible = a.lod < 3 and not a.portrait and not pose in a.LYING and not pose in a.WATER and pose not in ["esteira", "bicicleta", "sentado_borda"]
	if not visible or a._lod_n > 0: return
	var w := Vector2.ZERO
	for i in 2:
		var foot := B.PE_E if i == 0 else B.PE_D
		var toes: int = B.Bn.DEDOS_PE_E if i == 0 else B.Bn.DEDOS_PE_D
		var ankle: Transform3D = a.fk(a._cur_rot, a._cur_root, foot)
		var heel := ankle.origin
		var toe: Vector3 = ankle * a.sk.get_bone_rest(toes).origin
		var off := minf(heel.y - 0.084, toe.y - 0.042)
		w[i] = 1.0 - smoothstep(0.01, 0.18, off)
		mat.set_shader_parameter("left_foot" if i == 0 else "right_foot", Vector4(heel.x, heel.z, toe.x, toe.z))
	mat.set_shader_parameter("weight", w)
