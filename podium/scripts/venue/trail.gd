class_name Trail
extends MeshInstance3D
## Rastro fino atrás de bolas e implementos, sempre virado para a câmera.

var pts: Array[Vector3] = []
var maxn := 26
var width := 0.05
var color := Color(1, 1, 1, 0.55)


func _init(w := 0.05, c := Color(1, 1, 1, 0.55), n := 26) -> void:
	width = w
	color = c
	maxn = n
	mesh = ImmediateMesh.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top_level = true


func clear() -> void:
	pts.clear()
	(mesh as ImmediateMesh).clear_surfaces()


func push(p: Vector3, cam_pos: Vector3) -> void:
	pts.append(p)
	if pts.size() > maxn:
		pts.pop_front()
	var im := mesh as ImmediateMesh
	im.clear_surfaces()
	if pts.size() < 3 or not Sport.draw_anim:
		return
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in pts.size():
		var a := pts[maxi(i - 1, 0)]
		var b := pts[mini(i + 1, pts.size() - 1)]
		var d := (b - a)
		var s := d.cross(cam_pos - pts[i])
		s = s.normalized() if s.length_squared() > 1e-10 else Vector3.UP
		var u := float(i) / (pts.size() - 1)
		for k: float in [-1.0, 1.0]:
			im.surface_set_color(Color(color, color.a * u * u))
			im.surface_add_vertex(pts[i] + s * k * width * (0.3 + 0.7 * u))
	im.surface_end()
