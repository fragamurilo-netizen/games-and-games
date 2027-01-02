extends "res://scripts/ui/gym3d/place_gym.gd"
## A jaula depois da última luta: a lona, a grade em volta, o público em pé atrás dela e a luz fechando no meio.
const Crowd := preload("res://scripts/ui/fightweek/week_crowd.gd")
const R := 4.55
## Onde as luvas ficam.
const HEART := Vector2(0.55, 0.0)

var crowd: Crowd
var spots := {}


func build(place: Place, d: Dictionary) -> void:
	s = place
	info = d
	tier = 2
	c1 = d.get("c1", c1)
	c2 = d.get("c2", c2)
	rng.seed = 4711
	s.size = Vector3(30.0, 12.0, 30.0)
	s.tone = Color(1.0, 0.98, 0.94)
	s.ambience = Color(0.11, 0.115, 0.13)
	for at: Vector3 in [Vector3(0, 5.2, 0.4), Vector3(-2.4, 5.0, -1.6), Vector3(2.4, 5.0, -1.6)]:
		s.lamp(at, Color(1.0, 0.97, 0.91), 1.2, 7.5)
	s.plane(Vector3(-15, -0.02, -15), Vector3(30, 0, 0), Vector3(0, 0, 30), Color("#0C0D10"), Place.CONCRETE, Color("#08090B"), 0.5)
	for turn in 4:
		var way := Vector2.from_angle(TAU * turn / 4.0)
		var over := way.orthogonal() * 15.0
		s.plane(Vector3(way.x * 15.0 - over.x, -0.02, way.y * 15.0 - over.y), Vector3(over.x * 2.0, 0, over.y * 2.0), Vector3(0, 12, 0), Color("#050608"), Place.CLOTH)
	_cage(Vector2.ZERO, R, 0.0, 3)
	crowd = Crowd.new()
	crowd.rng.seed = 91
	place.add_child(crowd)
	# Quem está colado na grade fica mais claro; lá em cima só a silhueta.
	for row in (7 if bool(d.get("rich", false)) else 4):
		var far := R + 1.5 + row * 0.95
		var n := floori(TAU * far / 0.74)
		for i in n:
			var a := TAU * i / n + crowd.rng.randf_range(-0.02, 0.02)
			# Os dois corredores: por onde ele entrou e por onde vai sair.
			if absf(angle_difference(a, PI)) < 0.9 / far or crowd.rng.randf() < 0.05:
				continue
			crowd.put(Vector3(cos(a) * far, 0.10 + row * 0.42, sin(a) * far), a + PI, 0, lerpf(0.95, 0.28, float(row) / 6.0))
	crowd.light(Color(0.72, 0.70, 0.68), (d.get("c1", Color.WHITE) as Color).lerp(Color.WHITE, 0.6))
	# Refletores na treliça.
	for i in 6:
		var a := TAU * i / 6.0 + 0.3
		var at := Vector3(cos(a) * 3.4, 6.1, sin(a) * 3.4)
		s.tube(at, at - Vector3(0, 0.3, 0), 0.10, Color("#0A0A0B"))
		s.halo(at - Vector3(0, 0.34, 0), Vector2(0.8, 0.8), Color(1.0, 0.95, 0.85, 0.8))
		if i % 2 == 0:
			s.shaft(at, Vector3(at.x * 0.3, 0.1, at.z * 0.3), Color("#FFF0D2"), 0.14, 1.3, 0.07)
	place.flush()
	crowd.flush()
	spots = {"eu": Vector2(0.0, 0.0), "tecnico": Vector2(-1.9, -0.9), "host": Vector2(1.25, -0.55), "porta": Vector2(-R - 1.6, 0.0)}


func step(delta: float) -> void:
	if crowd != null:
		crowd.step(delta)


## As luvas que estavam nas mãos dele ficam na lona, no formato em que saíram. Chamar antes de esconder as das mãos.
func lay_gloves(who: RefCounted) -> void:
	for piece in who.body.skel.get_children():
		if not piece is MeshInstance3D or (piece as MeshInstance3D).material_override != who.body.glove_mat or not (piece as MeshInstance3D).visible:
			continue
		var worn := piece as MeshInstance3D
		var baked := worn.bake_mesh_from_current_skeleton_pose()
		if baked == null:
			continue
		var left := MeshInstance3D.new()
		left.mesh = baked
		left.material_override = worn.material_override
		s.add_child(left)
		left.global_transform = worn.global_transform
		var low := INF
		var mid := Vector3.ZERO
		var spots_ := (baked.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		for v: Vector3 in spots_:
			var at := left.global_transform * v
			low = minf(low, at.y)
			mid += at
		mid /= maxf(1.0, spots_.size())
		left.global_position += Vector3(HEART.x * Place.M - mid.x, 0.035 * Place.M - low, HEART.y * Place.M - mid.z)
