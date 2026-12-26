class_name Pose
extends RefCounted
## Pose do corpo: giro local dos 30 primeiros ossos e posição do quadril (em alturas de quadril).

const MIRROR := [0, 1, 2, 3, 4, 9, 10, 11, 12, 5, 6, 7, 8, 16, 17, 18, 13, 14, 15, 19, 21, 20, 23, 22, 25, 24, 27, 26, 29, 28]
const N := 30

var q: Array[Quaternion] = []
var hip := Vector3(0, 1, 0)


func _init() -> void:
	q.resize(N)
	q.fill(Quaternion.IDENTITY)


func copy_from(o: Pose) -> void:
	for i in N:
		q[i] = o.q[i]
	hip = o.hip


func blend_to(o: Pose, w: float) -> void:
	if w <= 0.0:
		return
	if w >= 1.0:
		copy_from(o)
		return
	for i in N:
		q[i] = q[i].slerp(o.q[i], w)
	hip = hip.lerp(o.hip, w)


## Mistura só alguns ossos (ex.: tronco e braços por cima da corrida).
func blend_bones(o: Pose, w: float, list: Array) -> void:
	for i: int in list:
		q[i] = q[i].slerp(o.q[i], w)
