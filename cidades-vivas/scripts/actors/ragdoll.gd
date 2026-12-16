class_name Ragdoll
extends RefCounted
## Ragdoll de verdade (Jolt) para o corpo gerado pelo HumanBuilder: um PhysicalBone3D por osso
## grande (quadril, coluna, peito, cabeça, braços, antebraços, coxas e canelas), cápsulas do
## tamanho do membro e juntas com limite (cotovelo e joelho dobram só para um lado).
## Montado só quando precisa (atropelamento, golpe forte, nocaute, morte) e desmontado quando
## a pessoa levanta, para não pesar com centenas de corpos na tela.

const B = preload("res://scripts/actors/human_builder.gd")
const LAYER_RAGDOLL := 128          # camada 8: só bate no mundo, nos objetos e em outros ragdolls

## osso -> [osso filho que dá o comprimento, raio relativo à altura, massa relativa, tipo de junta]
const PARTS := {
	B.RAIZ: [B.COLUNA, 0.085, 0.16, "cone"],
	B.COLUNA: [B.PEITO, 0.08, 0.14, "cone"],
	B.PEITO: [B.PESCOCO, 0.09, 0.18, "cone"],
	B.CABECA: [-1, 0.06, 0.08, "cone"],
	B.BRACO_E: [B.ANTEBRACO_E, 0.03, 0.03, "cone"],
	B.ANTEBRACO_E: [B.MAO_E, 0.025, 0.025, "hinge"],
	B.BRACO_D: [B.ANTEBRACO_D, 0.03, 0.03, "cone"],
	B.ANTEBRACO_D: [B.MAO_D, 0.025, 0.025, "hinge"],
	B.COXA_E: [B.CANELA_E, 0.045, 0.1, "cone"],
	B.CANELA_E: [B.PE_E, 0.035, 0.05, "hinge"],
	B.COXA_D: [B.CANELA_D, 0.045, 0.1, "cone"],
	B.CANELA_D: [B.PE_D, 0.035, 0.05, "hinge"],
}

var sim: PhysicalBoneSimulator3D
var sk: Skeleton3D
var bones: Dictionary = {}          # índice do osso -> PhysicalBone3D
var active := false
var t := 0.0


static func build(skeleton: Skeleton3D, kg := 70.0) -> Ragdoll:
	var r := Ragdoll.new()
	r.sk = skeleton
	var s := PhysicalBoneSimulator3D.new()
	s.name = "ragdoll"
	skeleton.add_child(s)
	r.sim = s
	var H := 0.0
	for i in B.BONE_NAMES.size():
		H = maxf(H, skeleton.get_bone_global_rest(i).origin.y)
	H = maxf(H * 1.12, 0.5)
	for bi: int in PARTS:
		var spec: Array = PARTS[bi]
		var pb := PhysicalBone3D.new()
		pb.name = "f_" + B.BONE_NAMES[bi]
		pb.bone_name = B.BONE_NAMES[bi]
		pb.collision_layer = LAYER_RAGDOLL
		pb.collision_mask = 1 | 64 | LAYER_RAGDOLL
		pb.mass = maxf(kg * float(spec[2]), 0.5)
		pb.friction = 0.9
		pb.bounce = 0.05
		pb.linear_damp = 0.1
		pb.angular_damp = 0.9
		var child: int = spec[0]
		var d := Vector3(0, 0.22 * H, 0) if child < 0 else skeleton.get_bone_rest(child).origin
		if child < 0:
			d = Vector3(0, 0.12 * H, 0)
		var radius := float(spec[1]) * H
		var len := maxf(d.length(), radius * 2.2)
		var cs := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = radius
		cap.height = len + radius
		cs.shape = cap
		var y := d.normalized() if d.length() > 0.001 else Vector3.UP
		var x := y.cross(Vector3.BACK)
		if x.length() < 0.01:
			x = y.cross(Vector3.RIGHT)
		x = x.normalized()
		var z := x.cross(y).normalized()
		cs.transform = Transform3D(Basis(x, y, z), d * 0.5)
		pb.add_child(cs)
		match String(spec[3]):
			"hinge":
				pb.joint_type = PhysicalBone3D.JOINT_TYPE_HINGE
				pb.set("joint_constraints/angular_limit_enabled", true)
				pb.set("joint_constraints/angular_limit_upper", 0.0)
				pb.set("joint_constraints/angular_limit_lower", -140.0)
			_:
				if bi != B.RAIZ:
					pb.joint_type = PhysicalBone3D.JOINT_TYPE_CONE
					pb.set("joint_constraints/swing_span", 50.0 if bi in [B.COLUNA, B.PEITO, B.CABECA] else 80.0)
					pb.set("joint_constraints/twist_span", 30.0)
		s.add_child(pb)
		r.bones[bi] = pb
	s.active = false
	return r


## Liga a física; o impulso (N·s) vai para o quadril e um pouco para o peito.
func start(impulse := Vector3.ZERO, at_bone := B.RAIZ) -> void:
	if not active:
		sim.active = true
		sim.physical_bones_start_simulation()
		active = true
		t = 0.0
	if impulse != Vector3.ZERO:
		var main: PhysicalBone3D = bones.get(at_bone, bones[B.RAIZ])
		main.apply_central_impulse(impulse * 0.6)
		(bones[B.PEITO] as PhysicalBone3D).apply_central_impulse(impulse * 0.4)


func stop() -> void:
	if active:
		sim.physical_bones_stop_simulation()
		sim.active = false
		active = false


## Onde o corpo foi parar (quadril), em coordenadas do mundo.
func pelvis_position() -> Vector3:
	return (bones[B.RAIZ] as PhysicalBone3D).global_position


func speed() -> float:
	var v := 0.0
	for pb: PhysicalBone3D in bones.values():
		v = maxf(v, pb.linear_velocity.length())
	return v


## Barriga para cima ou para baixo (para levantar do jeito certo).
func face_up() -> bool:
	return (bones[B.PEITO] as PhysicalBone3D).global_transform.basis.z.y > 0.0


## Direção (no chão) do quadril para o peito: para onde a cabeça ficou.
func head_direction() -> Vector3:
	var d := (bones[B.PEITO] as PhysicalBone3D).global_position - pelvis_position()
	d.y = 0.0
	return d.normalized() if d.length() > 0.01 else Vector3.ZERO


## Transformação de cada osso no mundo, lida dos corpos físicos (antes de desligar o ragdoll).
func bone_world_transforms() -> Dictionary:
	var out := {}
	for bi: int in bones:
		var pb: PhysicalBone3D = bones[bi]
		out[bi] = pb.global_transform * pb.body_offset.affine_inverse()
	return out


## Converte a pose do ragdoll (no mundo) em rotações locais por osso e deslocamento do quadril,
## no referencial atual do esqueleto. Ossos sem corpo físico (pescoço, ombros, mãos, pés)
## mantêm a rotação que já tinham.
func local_pose(world: Dictionary, cur_rots: Array) -> Array:
	var inv := sk.global_transform.affine_inverse()
	var n := B.BONE_NAMES.size()
	var glob: Array = []
	glob.resize(n)
	var rots: Array = []
	rots.resize(n)
	var root := Vector3.ZERO
	for i in n:
		var par: int = B.BONE_PARENT[i]
		var rest := sk.get_bone_rest(i)
		var parent_g: Transform3D = glob[par] if par >= 0 else Transform3D.IDENTITY
		var g: Transform3D
		if world.has(i):
			g = inv * (world[i] as Transform3D)
			g.basis = g.basis.orthonormalized()
			var local_b := parent_g.basis.inverse() * g.basis
			rots[i] = local_b.get_rotation_quaternion()
			if i == B.RAIZ:
				root = g.origin - rest.origin
		else:
			var q: Quaternion = cur_rots[i] if i < cur_rots.size() and cur_rots[i] is Quaternion else Quaternion.IDENTITY
			rots[i] = q
			g = parent_g * Transform3D(Basis(q), rest.origin)
		glob[i] = g
	return [rots, root]
