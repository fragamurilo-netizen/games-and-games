class_name Relevo
extends Node3D
## Terra de verdade em volta do pico, em escala 1:1, a partir do modelo de elevação aberto.

const N := 512
var perto := PackedFloat32Array()
var longe := PackedFloat32Array()
var mar: Mar
var pico := {}
var mat: ShaderMaterial
var tem := false


func carregar(p: Dictionary, m: Mar) -> void:
	pico = p
	mar = m
	var f := "res://assets/relevo/%s.bin" % p.get("relevo", p["id"])
	if not FileAccess.file_exists(f):
		return
	var b := FileAccess.get_file_as_bytes(f).decompress_dynamic(N * N * 4 + 1024, FileAccess.COMPRESSION_DEFLATE)
	perto.resize(N * N); longe.resize(N * N)
	for i in N * N:
		perto[i] = b.decode_s16(i * 2) * 0.1
		longe[i] = b.decode_s16((N * N + i) * 2) * 0.1
	tem = true


static func _bi(a: PackedFloat32Array, u: float, v: float) -> float:
	u = clampf(u, 0.0, N - 1.001); v = clampf(v, 0.0, N - 1.001)
	var i := int(u); var j := int(v)
	var fu := u - i; var fv := v - j
	var k := j * N + i
	return lerpf(lerpf(a[k], a[k + 1], fu), lerpf(a[k + N], a[k + N + 1], fu), fv)


func bruto(x: float, z: float) -> float:
	if absf(x) < 2030.0 and z > -1000.0 and z < 3050.0:
		return _bi(perto, x / 8.0 + 256.0, (z + 1024.0) / 8.0)
	return _bi(longe, x / 80.0 + 256.0, (z + 20480.0) / 80.0)


## Altura da terra já casada com a praia do jogo.
func altura(x: float, z: float) -> float:
	var r := z - mar.praia_z(x)
	var decl := float(pico.get("areia_declive", 0.085))
	var topo := float(pico.get("areia_topo", 3.2))
	var pr := topo * (1.0 - exp(-maxf(r, 0.0) * decl / topo)) if r >= 0.0 else maxf(r * 0.12, -6.0)
	var h := bruto(x, z)
	if mar.aberto:
		return h if h > 1.0 and Vector2(x, z).length() > 900.0 else -8.0
	if h < 0.8:
		h = lerpf(-6.0, h, smoothstep(-2.0, 0.8, h))
	var dentro := float(pico.get("praia_funda", 60.0))
	var w := smoothstep(dentro, dentro + float(pico.get("praia_sobe", 90.0)), r)
	w = maxf(w, smoothstep(230.0, 380.0, absf(x)))
	# perto da areia a terra nunca afunda abaixo da berma
	var alvo := maxf(h, topo * 0.9) if r > 0.0 and absf(x) < 230.0 else h
	return lerpf(pr, alvo, w)


func montar() -> void:
	if not tem:
		return
	mat = ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/terra.gdshader")
	mat.set_shader_parameter("areia", Texturas.de("res://assets/texturas/sand_03_diff_2k.jpg"))
	mat.set_shader_parameter("rocha", Texturas.de("res://assets/texturas/dirty_concrete_diff_2k.jpg"))
	mat.set_shader_parameter("rocha_n", Texturas.de("res://assets/texturas/dirty_concrete_nor_gl_2k.jpg", true))
	mat.set_shader_parameter("chao_t", Texturas.de("res://assets/texturas/gravel_road_diff_1k.jpg"))
	mat.set_shader_parameter("ruido", Texturas.mar("ruido"))
	mat.set_shader_parameter("areia_tinta", Mar._v3(pico.get("areia_tinta", [1.4, 1.3, 1.15])))
	mat.set_shader_parameter("praia_alt", float(pico.get("areia_topo", 3.2)) + 0.6)
	var t: Dictionary = pico.get("terra", {})
	for k: String in ["mata", "capim", "pedra"]:
		if t.has(k):
			mat.set_shader_parameter(k, Mar._v3(t[k]))
	mat.set_shader_parameter("rocha_em", float(t.get("rocha", 0.20)))
	mat.set_shader_parameter("verde", float(t.get("verde", 0.8)))
	_grade(-420.0, 420.0, -30.0, 610.0, 5.0, [])
	_grade(-2040.0, 2040.0, -1016.0, 3040.0, 24.0, [-400.0, 400.0, -10.0, 590.0])
	_grade(-20400.0, 20400.0, -20400.0, 20400.0, 170.0, [-1900.0, 1900.0, -900.0, 2900.0])


func _grade(xa: float, xb: float, za: float, zb: float, p: float, furo: Array) -> void:
	var nx := int((xb - xa) / p) + 1
	var nz := int((zb - za) / p) + 1
	var v := PackedVector3Array(); v.resize(nx * nz)
	var no := PackedVector3Array(); no.resize(nx * nz)
	var idx := PackedInt32Array()
	for j in nz:
		var z := za + j * p
		for i in nx:
			var x := xa + i * p
			var y := altura(x, z)
			if p < 6.0 and y < 0.5 and z < 12.0:
				y -= 1.5           # a praia fina de verdade é outra malha
			if furo.is_empty() and z - mar.praia_z(x) < 58.0 and absf(x) < 300.0:
				y -= lerpf(1.2, 0.0, smoothstep(40.0, 58.0, z - mar.praia_z(x)))
			v[j * nx + i] = Vector3(x, y, z)
	for j in nz:
		for i in nx:
			var a := v[j * nx + maxi(i - 1, 0)]; var b := v[j * nx + mini(i + 1, nx - 1)]
			var c := v[maxi(j - 1, 0) * nx + i]; var e := v[mini(j + 1, nz - 1) * nx + i]
			no[j * nx + i] = (e - c).cross(b - a).normalized()
	for j in nz - 1:
		for i in nx - 1:
			var q := j * nx + i
			if v[q].y < -3.0 and v[q + 1].y < -3.0 and v[q + nx].y < -3.0 and v[q + nx + 1].y < -3.0:
				continue
			if not furo.is_empty():
				var x := v[q].x; var z := v[q].z
				if x > furo[0] and x + p < furo[1] and z > furo[2] and z + p < furo[3]:
					continue
			idx.append_array([q, q + 1, q + nx, q + 1, q + nx + 1, q + nx])
	# a grade grossa fica um pouco abaixo da fina na emenda
	if not furo.is_empty():
		for k in v.size():
			var x := v[k].x; var z := v[k].z
			if x > furo[0] - p * 2.0 and x < furo[1] + p * 2.0 and z > furo[2] - p * 2.0 and z < furo[3] + p * 2.0:
				v[k].y -= p * 0.10
	if idx.is_empty():
		return
	var ar := []; ar.resize(Mesh.ARRAY_MAX)
	ar[Mesh.ARRAY_VERTEX] = v; ar[Mesh.ARRAY_NORMAL] = no; ar[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
	var mi := MeshInstance3D.new(); mi.mesh = m; mi.material_override = mat
	if p > 50.0:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
