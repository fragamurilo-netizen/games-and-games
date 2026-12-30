extends Control
## Desenho por cima da prévia do laboratório: esqueleto dos dois atletas e as cápsulas de contato que a
## vista usa para sombra entre os corpos.

var bench: FightBench
var bones := false
var capsules := false


func _process(_delta: float) -> void:
	if visible and (bones or capsules):
		queue_redraw()


func _draw() -> void:
	if bench == null or bench.view == null or not (bones or capsules):
		return
	var cam := bench.view._cam
	var k := size / Vector2(bench.view._vp.size)
	for i in bench.view._figs.size():
		var fig: Dictionary = bench.view._figs[i]
		var tint := Color("#FF5A4D") if i == 0 else Color("#4DA3FF")
		if bones:
			var skel: Skeleton3D = fig.body.skel
			# Os ossos do corpo são soltos: cada um recebe a posição pronta. Os membros têm as duas pontas em
			# `_limb`; o tronco liga os três primeiros ossos, da bacia à cabeça.
			for limb: Array in (fig.body._limb as Dictionary).values():
				_link(cam, k, skel.global_transform * (limb[0] as Vector3), skel.global_transform * (limb[1] as Vector3), tint)
			for n in 2:
				_link(cam, k, skel.global_transform * skel.get_bone_global_pose(n).origin, skel.global_transform * skel.get_bone_global_pose(n + 1).origin, tint)
		if capsules:
			for s: Vector4 in fig.get("occluders", PackedVector4Array()):
				var c := Vector3(s.x, s.y, s.z)
				if cam.is_position_behind(c):
					continue
				var at := cam.unproject_position(c) * k
				var edge := cam.unproject_position(c + cam.global_basis.x * s.w) * k
				draw_arc(at, at.distance_to(edge), 0.0, TAU, 28, Color("#FFD24A"), 1.6, true)


func _link(cam: Camera3D, k: Vector2, p: Vector3, q: Vector3, tint: Color) -> void:
	if cam.is_position_behind(p) or cam.is_position_behind(q):
		return
	var a := cam.unproject_position(p) * k
	var b := cam.unproject_position(q) * k
	draw_line(a, b, Color.BLACK, 5.0, true)
	draw_line(a, b, tint, 2.6, true)
	draw_circle(a, 3.0, Color.WHITE)
	draw_circle(b, 3.0, Color.WHITE)
