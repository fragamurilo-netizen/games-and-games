class_name Terrain
extends RefCounted
## Relevo a partir de uma função altura(x, z): malha com normal suave, contato e transições de pista.


static func mesh(parent: Node3D, f: Callable, r: Rect2, res: float, mat: Material, shadow := true) -> MeshInstance3D:
	var nx := int(ceilf(r.size.x / res))
	var nz := int(ceilf(r.size.y / res))
	var P := PackedVector3Array()
	var N := PackedVector3Array()
	var I := PackedInt32Array()
	var w := nx + 1
	P.resize(w * (nz + 1))
	N.resize(P.size())
	for j in nz + 1:
		for i in w:
			var x := r.position.x + r.size.x * i / nx
			var z := r.position.y + r.size.y * j / nz
			P[j * w + i] = Vector3(x, float(f.call(x, z)), z)
	for j in nz + 1:
		for i in w:
			var a := P[j * w + mini(i + 1, nx)] - P[j * w + maxi(i - 1, 0)]
			var b := P[mini(j + 1, nz) * w + i] - P[maxi(j - 1, 0) * w + i]
			N[j * w + i] = b.cross(a).normalized()
	for j in nz:
		for i in nx:
			var q := j * w + i
			I.append_array(PackedInt32Array([q, q + 1, q + w, q + 1, q + w + 1, q + w]))
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = P
	arr[Mesh.ARRAY_NORMAL] = N
	arr[Mesh.ARRAY_INDEX] = I
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func normal(f: Callable, x: float, z: float, e := 0.05) -> Vector3:
	return Vector3(float(f.call(x - e, z)) - float(f.call(x + e, z)), 2.0 * e, float(f.call(x, z - e)) - float(f.call(x, z + e))).normalized()


## Transição de rampa (quarter): d = distância para dentro a partir da borda, R = raio, h = altura.
static func quarter(d: float, R: float, h: float) -> float:
	if d <= 0.0:
		return h
	var x := sqrt(R * R - (R - h) * (R - h)) - d
	return 0.0 if x <= 0.0 else R - sqrt(maxf(R * R - x * x, 0.0))


## Rampa reta com cantos suaves entre a (altura 0) e b (altura 1).
static func ramp(v: float, a: float, b: float) -> float:
	return clampf((v - a) / (b - a), 0.0, 1.0)


## Distância até um retângulo de cantos redondos (negativa por dentro).
static func rbox(p: Vector2, half: Vector2, r: float) -> float:
	var q := p.abs() - half + Vector2(r, r)
	return Vector2(maxf(q.x, 0), maxf(q.y, 0)).length() + minf(maxf(q.x, q.y), 0.0) - r
