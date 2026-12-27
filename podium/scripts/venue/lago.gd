class_name Lago
extends MeshInstance3D
## Lago, espelho d'água ou fosso parado: a mesma água do mar aberto (reflexo, absorção por cor, marola de vento),
## num retângulo fixo e com ondinha de poucos centímetros. A margem é o terreno que atravessa o plano.
## Uso: `Lago.make(pai, tamanho, posição, {"alt": 0.015, "vento": Vector2(1, 1), "fundo": cor, "raso": cor})`.

var mat: ShaderMaterial
var _t := 40.0


static func make(parent: Node3D, size: Vector2, pos: Vector3, o: Dictionary = {}) -> Lago:
	var l := Lago.new()
	l.mesh = _malha(size, float(o.get("div", 1.4)))
	l.position = pos
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(l)
	if not Sport.draw_anim:
		return l
	var rg := RandomNumberGenerator.new()
	rg.seed = int(o.get("seed", 3))
	var alt := float(o.get("alt", 0.012))
	var comp := float(o.get("comp", 3.2))
	var v: Vector2 = o.get("vento", Vector2(1.6, 0.9))
	var dir := atan2(v.x, v.y)
	var ondas: Array[Vector4] = []
	for i in 7:
		var c := comp * pow(0.70, i)
		var a := dir + rg.randf_range(-0.9, 0.9)
		var k := TAU / c
		ondas.append(Vector4(sin(a) * k, cos(a) * k, alt * 0.30 * pow(0.72, i), sqrt(9.81 * k)))
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/mar_aberto.gdshader")
	m.set_shader_parameter("ondas", ondas)
	m.set_shader_parameter("ruido", AguaTexturas.mar("ruido"))
	m.set_shader_parameter("bolhas", AguaTexturas.mar("espuma"))
	m.set_shader_parameter("marola", AguaTexturas.mar("marola"))
	m.set_shader_parameter("rolo_t", AguaTexturas.mar("rolo"))
	m.set_shader_parameter("carneiros", 0.0)
	m.set_shader_parameter("mexida", float(o.get("mexida", 0.30)))
	m.set_shader_parameter("vento", v)
	m.set_shader_parameter("corrente", o.get("corrente", Vector2.ZERO))
	m.set_shader_parameter("fundo", o.get("fundo", Color("#16423f")))
	m.set_shader_parameter("raso", o.get("raso", Color("#4d8a78")))
	m.set_shader_parameter("absorve", o.get("absorve", Vector3(1.05, 0.52, 0.72)))
	m.set_shader_parameter("turva", float(o.get("turva", 0.16)))
	l.material_override = m
	l.mat = m
	l._process(0.0)
	return l


func _process(dt: float) -> void:
	if mat == null or not is_visible_in_tree():
		return
	_t += dt
	mat.set_shader_parameter("hora", _t)


static func _malha(size: Vector2, div: float) -> ArrayMesh:
	var nx := clampi(int(size.x / div), 1, 160)
	var nz := clampi(int(size.y / div), 1, 160)
	var P := PackedVector3Array()
	var N := PackedVector3Array()
	var U := PackedVector2Array()
	var I := PackedInt32Array()
	var cel := maxf(size.x / nx, size.y / nz)
	for j in nz + 1:
		for i in nx + 1:
			P.append(Vector3((i / float(nx) - 0.5) * size.x, 0, (j / float(nz) - 0.5) * size.y))
			N.append(Vector3.UP)
			U.append(Vector2(cel, 0))
	for j in nz:
		for i in nx:
			var q := j * (nx + 1) + i
			I.append_array(PackedInt32Array([q, q + 1, q + nx + 1, q + 1, q + nx + 2, q + nx + 1]))
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = P
	arr[Mesh.ARRAY_NORMAL] = N
	arr[Mesh.ARRAY_TEX_UV] = U
	arr[Mesh.ARRAY_INDEX] = I
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m
