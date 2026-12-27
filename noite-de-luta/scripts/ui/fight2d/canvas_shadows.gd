extends MultiMeshInstance3D
## Projeção das fontes largas da treliça e da luz difusa do teto.
## Recebe a pose final em coordenadas do atleta, inclusive na reprise.
## Uma chamada por atleta. Não há novas luzes nem um mapa de sombras por fonte.
const J := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const MAT := preload("res://scripts/ui/fight2d/canvas_shadows.gdshader")
# Extremidades, largura anatômica, contribuição. As mãos cobrem a luva.
const BONES := [
	[J.HIP, J.NECK, .67, .99], [J.NECK, J.HEAD, .47, .84],
	[J.SH, J.SH+1, .39, .63],
	[J.SH, J.EL, .29, .65], [J.SH+1, J.EL+1, .29, .65],
	[J.EL, J.WR, .23, .74], [J.EL+1, J.WR+1, .23, .74],
	[J.WR, J.WR, .30, .66], [J.WR+1, J.WR+1, .30, .66],
	[J.HP, J.KN, .39, .86], [J.HP+1, J.KN+1, .39, .86],
	[J.KN, J.AN, .26, .80], [J.KN+1, J.AN+1, .26, .80],
	[J.AN, J.TO, .19, .94], [J.AN+1, J.TO+1, .19, .94]]
const LIGHTS := [Vector3.ZERO, Vector3(.47,0,.22), Vector3(-.35,0,.34)]
var _banks := 1
var _used := 0


func setup(full: bool) -> void:
	_banks = LIGHTS.size() if full else 1
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0,2.0)
	var mat := ShaderMaterial.new()
	mat.shader = MAT
	mat.render_priority = 1
	quad.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = _banks * BONES.size()
	multimesh.visible_instance_count = 0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func project_pose(points: PackedVector3Array, unit: float, actor_basis: Basis) -> void:
	_used = 0
	if points.size() == J.COUNT and unit > 0.0:
		var local := actor_basis.transposed()
		for bank in _banks:
			var light: Vector3 = local * LIGHTS[bank]
			for bone: Array in BONES:
				var a := points[bone[0]]
				var b := points[bone[1]]
				var radius: float = bone[2] * unit
				var height := maxf(0.0, (a.y + b.y) * .5 - radius)
				# Uma extremidade distante bloqueia pouco da luz difusa.
				# No solo a mesma região escurece e define o contato.
				if bank == 0 and height > radius * 11.0:
					continue
				var blur := height * (.40 if bank == 0 else .20)
				var width := radius * (1.94 if bank == 0 else 1.60) + blur
				var alpha: float = bone[3] * (.29 if bank == 0 else .075)
				alpha *= radius / (radius + blur * (.95 if bank == 0 else .5))
				if bank > 0:
					alpha *= smoothstep(.18,1.0,height/unit)
				if alpha < .009:
					continue
				_capsule(a + light * maxf(0.0,a.y), b + light * maxf(0.0,b.y), width, alpha)
	multimesh.visible_instance_count = _used


func _capsule(a: Vector3, b: Vector3, radius: float, alpha: float) -> void:
	var center := (a+b) * .5
	center.y = .036
	var axis := Vector3(b.x-a.x, 0, b.z-a.z)
	var length := .5 * axis.length()
	axis = axis.normalized() if length > .0001 else Vector3.RIGHT
	var size := length + radius
	var frame := Basis(axis * size, axis.cross(Vector3.UP) * radius, Vector3.DOWN)
	multimesh.set_instance_transform(_used, Transform3D(frame,center))
	multimesh.set_instance_custom_data(_used,Color(length / size,alpha,0,1))
	_used += 1
