extends RefCounted
## Camada curta de lã da bola de tênis. A mesma geometria serve a todos
## os saques. Os tufos somem a distância e nunca alteram o raio de colisão.

static var fibers: ArrayMesh

static func attach(ball: MeshInstance3D, radius: float) -> void:
	if Stage.quality < 2 or DisplayServer.get_name() == "headless":
		return
	if fibers == null:
		fibers = _weave()
	var fuzz := MeshInstance3D.new()
	fuzz.mesh = fibers
	fuzz.name = "Feltro"
	fuzz.scale = Vector3.ONE * radius
	fuzz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fuzz.visibility_range_end = radius * 72.0
	ball.add_child(fuzz)


static func _weave() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 97213
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	const COUNT := 14400
	for i in COUNT:
		var y := 2.0 * (float(i)+0.5)/COUNT-1.0
		var r := sqrt(1.0-y*y)
		var theta := float(i)*2.39996323 + rng.randf_range(-0.011,0.011)
		var n := Vector3(cos(theta)*r,y,sin(theta)*r)
		var band := absf(n.y + 0.8*(n.x*n.x - n.z*n.z))
		if band < 0.069:
			continue
		var tangent := Vector3(-sin(theta),0,cos(theta))
		var side := tangent.rotated(n,rng.randf()*TAU)
		var a := side*rng.randf_range(0.0015,0.0039)
		var lean := side.cross(n) * rng.randf_range(-0.014,0.014) + tangent*0.005
		var tip := n * rng.randf_range(1.007,1.028) + lean
		vertices.append(n*0.997-a)
		vertices.append(n*0.997+a)
		vertices.append(tip)
		var shade := Color("#deed35").lerp(Color("#f3ff9f"),rng.randf()*0.8)
		for j in 3:
			colors.append(shade.darkened(0.1) if j != 2 else shade)
			normals.append((n+lean*13.0).normalized())
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var mat := StandardMaterial3D.new()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 1.0
	mesh.surface_set_material(0,mat)
	return mesh
