class_name Muscle
extends RefCounted
## Músculo que incha com o movimento: a cada pose, lê quanto cotovelos, joelhos, ombros e tornozelos dobraram e passa
## para o shader (musculo() em athlete.gdshaderinc), que move bíceps, tríceps, antebraço, coxa, panturrilha e deltoide.

const Bn = preload("res://scripts/athlete/bones.gd")
const FAR := 22.0                  # mais longe que isso o inchaço tem menos de um pixel
const A := [Bn.ANTEBRACO_E, Bn.ANTEBRACO_D, Bn.CANELA_E, Bn.CANELA_D]
const B := [Bn.BRACO_E, Bn.BRACO_D, Bn.PE_E, Bn.PE_D]


## Liga a leitura ao esqueleto. forca: massa muscular da pessoa (0 a 1).
static func attach(sk: Skeleton3D, mi: MeshInstance3D, forca: float) -> void:
	mi.set_instance_shader_parameter("musc_k", 0.45 + 0.85 * clampf(forca, 0.0, 1.0))
	if DisplayServer.get_name() == "headless":
		return
	sk.skeleton_updated.connect(func() -> void: _read(sk, mi))


static func _read(sk: Skeleton3D, mi: MeshInstance3D) -> void:
	var vp := sk.get_viewport()
	var cam := vp.get_camera_3d() if vp != null else null
	if cam == null or cam.global_position.distance_squared_to(sk.global_position) * pow(cam.fov / 50.0, 2.0) > FAR * FAR:
		return
	mi.set_instance_shader_parameter("musc_a", _bend(sk, A, 2.2))
	mi.set_instance_shader_parameter("musc_b", _bend(sk, B, 1.7))


static func _bend(sk: Skeleton3D, bones: Array, full: float) -> Vector4:
	var v := Vector4.ZERO
	for i in 4:
		v[i] = clampf(2.0 * acos(clampf(absf(sk.get_bone_pose_rotation(bones[i]).w), 0.0, 1.0)) / full, 0.0, 1.0)
	return v
