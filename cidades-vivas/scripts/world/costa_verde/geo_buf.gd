class_name GeoBuf
extends RefCounted
## Acumulador rápido de geometria (arrays puros, sem nó nem recurso): pode ser preenchido numa
## thread e virar ArrayMesh na thread principal. UV em metros (para os padrões dos shaders) e
## UV2 com dados extras (estilo de fachada, semente).

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()
var idx := PackedInt32Array()


func size() -> int:
	return v.size()


func vert(p: Vector3, nn: Vector3, col: Color, t: Vector2, t2: Vector2) -> int:
	var i := v.size()
	v.append(p)
	n.append(nn)
	c.append(col)
	uv.append(t)
	uv2.append(t2)
	return i


func tri(a: int, b: int, cc: int) -> void:
	idx.append(a)
	idx.append(b)
	idx.append(cc)


func quad(a: Vector3, b: Vector3, cc: Vector3, d: Vector3, nn: Vector3, col: Color, ta: Vector2, tb: Vector2, tc: Vector2, td: Vector2, t2: Vector2) -> void:
	## a-b-c-d em volta, qualquer sentido; a face fica para o lado de nn.
	var i := v.size()
	v.append(a); v.append(b); v.append(cc); v.append(d)
	n.append(nn); n.append(nn); n.append(nn); n.append(nn)
	c.append(col); c.append(col); c.append(col); c.append(col)
	uv.append(ta); uv.append(tb); uv.append(tc); uv.append(td)
	uv2.append(t2); uv2.append(t2); uv2.append(t2); uv2.append(t2)
	if (b - a).cross(cc - a).dot(nn) > 0.0:
		idx.append_array([i, i + 2, i + 1, i, i + 3, i + 2])
	else:
		idx.append_array([i, i + 1, i + 2, i, i + 2, i + 3])


func wall(a: Vector3, b: Vector3, y0: float, y1: float, nn: Vector3, col: Color, u0: float, t2: Vector2) -> void:
	## Parede vertical de a até b (no chão em y0, topo y1). UV: (metros ao longo, altura).
	var L := Vector2(b.x - a.x, b.z - a.z).length()
	quad(Vector3(a.x, y0, a.z), Vector3(b.x, y0, b.z), Vector3(b.x, y1, b.z), Vector3(a.x, y1, a.z), nn, col,
		Vector2(u0, y0), Vector2(u0 + L, y0), Vector2(u0 + L, y1), Vector2(u0, y1), t2)


func box(xf: Transform3D, size3: Vector3, col: Color, style_side: float, style_top: float, seed_v: float, ground := 0.0, skip_bottom := true, front_style := -1.0) -> void:
	## Caixa: paredes com UV em metros (u ao longo, v = altura real acima de "ground"), topo à parte.
	var hx := size3.x * 0.5
	var hy := size3.y * 0.5
	var hz := size3.z * 0.5
	var b := xf.basis
	var o := xf.origin
	var p := [Vector3(-hx, -hy, -hz), Vector3(hx, -hy, -hz), Vector3(hx, -hy, hz), Vector3(-hx, -hy, hz)]
	var top := [Vector3(-hx, hy, -hz), Vector3(hx, hy, -hz), Vector3(hx, hy, hz), Vector3(-hx, hy, hz)]
	var faces := [[0, 1, Vector3(0, 0, -1)], [1, 2, Vector3(1, 0, 0)], [2, 3, Vector3(0, 0, 1)], [3, 0, Vector3(-1, 0, 0)]]
	for f in faces:
		var a: Vector3 = o + b * (p[f[0]] as Vector3)
		var bb: Vector3 = o + b * (p[f[1]] as Vector3)
		var ta: Vector3 = o + b * (top[f[0]] as Vector3)
		var tb: Vector3 = o + b * (top[f[1]] as Vector3)
		var nn: Vector3 = (b * (f[2] as Vector3)).normalized()
		var L := Vector2(bb.x - a.x, bb.z - a.z).length()
		var st := style_side
		if front_style >= 0.0 and (f[2] as Vector3).z > 0.5:
			st = front_style
		var cc := col
		cc.a = clampf(L / 100.0, 0.0, 1.0)
		quad(a, bb, tb, ta, nn, cc, Vector2(0, a.y - ground), Vector2(L, bb.y - ground), Vector2(L, tb.y - ground), Vector2(0, ta.y - ground), Vector2(st, seed_v))
	var tn := (b * Vector3.UP).normalized()
	quad(o + b * (top[0] as Vector3), o + b * (top[1] as Vector3), o + b * (top[2] as Vector3), o + b * (top[3] as Vector3), tn, col,
		Vector2(-hx, -hz), Vector2(hx, -hz), Vector2(hx, hz), Vector2(-hx, hz), Vector2(style_top, seed_v))
	if not skip_bottom:
		var bn := (b * Vector3.DOWN).normalized()
		quad(o + b * (p[0] as Vector3), o + b * (p[1] as Vector3), o + b * (p[2] as Vector3), o + b * (p[3] as Vector3), bn, col,
			Vector2(-hx, -hz), Vector2(hx, -hz), Vector2(hx, hz), Vector2(-hx, hz), Vector2(style_top, seed_v))


func gable(xf: Transform3D, wx: float, dz: float, rise: float, overhang: float, col: Color, style: float, seed_v: float, hip := false) -> void:
	## Telhado de duas águas (cumeeira ao longo de X) ou de quatro águas (hip).
	var b := xf.basis
	var o := xf.origin
	var hx := wx * 0.5 + overhang
	var hz := dz * 0.5 + overhang
	var r := rise
	var ridge_x := hx - (hz if hip else 0.0)
	ridge_x = maxf(ridge_x, 0.0)
	var A := o + b * Vector3(-hx, 0, -hz)
	var B := o + b * Vector3(hx, 0, -hz)
	var C := o + b * Vector3(hx, 0, hz)
	var D := o + b * Vector3(-hx, 0, hz)
	var R1 := o + b * Vector3(-ridge_x, r, 0)
	var R2 := o + b * Vector3(ridge_x, r, 0)
	var slope_len := sqrt(hz * hz + r * r)
	# águas da frente e de trás
	var nf := (b * Vector3(0, hz, r)).normalized()
	var nb := (b * Vector3(0, hz, -r)).normalized()
	quad(D, C, R2, R1, nf, col, Vector2(-hx, 0), Vector2(hx, 0), Vector2(ridge_x, slope_len), Vector2(-ridge_x, slope_len), Vector2(style, seed_v))
	quad(B, A, R1, R2, nb, col, Vector2(hx, 0), Vector2(-hx, 0), Vector2(-ridge_x, slope_len), Vector2(ridge_x, slope_len), Vector2(style, seed_v))
	if hip:
		var ns := (b * Vector3(r, hx - ridge_x, 0)).normalized()
		var nw := (b * Vector3(-r, hx - ridge_x, 0)).normalized()
		var i := vert(C, ns, col, Vector2(-hz, 0), Vector2(style, seed_v))
		var j := vert(B, ns, col, Vector2(hz, 0), Vector2(style, seed_v))
		var k := vert(R2, ns, col, Vector2(0, slope_len), Vector2(style, seed_v))
		_tri_face(i, j, k, ns)
		i = vert(A, nw, col, Vector2(-hz, 0), Vector2(style, seed_v))
		j = vert(D, nw, col, Vector2(hz, 0), Vector2(style, seed_v))
		k = vert(R1, nw, col, Vector2(0, slope_len), Vector2(style, seed_v))
		_tri_face(i, j, k, nw)
	else:
		# oitões (paredes triangulares) usam o estilo de parede liso
		var gcol := col
		var ns := (b * Vector3.RIGHT).normalized()
		var Cw := o + b * Vector3(wx * 0.5, 0, dz * 0.5)
		var Bw := o + b * Vector3(wx * 0.5, 0, -dz * 0.5)
		var Rw := o + b * Vector3(wx * 0.5, r * (dz * 0.5) / hz, 0)
		_tri_face(vert(Cw, ns, gcol, Vector2(0, 0), Vector2(13, seed_v)), vert(Bw, ns, gcol, Vector2(dz, 0), Vector2(13, seed_v)), vert(Rw, ns, gcol, Vector2(dz * 0.5, 1), Vector2(13, seed_v)), ns)
		var nw := -ns
		var Aw := o + b * Vector3(-wx * 0.5, 0, -dz * 0.5)
		var Dw := o + b * Vector3(-wx * 0.5, 0, dz * 0.5)
		var Lw := o + b * Vector3(-wx * 0.5, r * (dz * 0.5) / hz, 0)
		_tri_face(vert(Aw, nw, gcol, Vector2(0, 0), Vector2(13, seed_v)), vert(Dw, nw, gcol, Vector2(dz, 0), Vector2(13, seed_v)), vert(Lw, nw, gcol, Vector2(dz * 0.5, 1), Vector2(13, seed_v)), nw)


func _tri_face(a: int, b: int, cc: int, nn: Vector3) -> void:
	if (v[b] - v[a]).cross(v[cc] - v[a]).dot(nn) > 0.0:
		idx.append_array([a, cc, b])
	else:
		idx.append_array([a, b, cc])


func cyl(base: Vector3, r: float, height: float, segs: int, col: Color, t2: Vector2, cap := true) -> void:
	var top := base + Vector3(0, height, 0)
	var circ := TAU * r
	for i in segs:
		var a0 := TAU * i / segs
		var a1 := TAU * (i + 1) / segs
		var p0 := Vector3(cos(a0) * r, 0, sin(a0) * r)
		var p1 := Vector3(cos(a1) * r, 0, sin(a1) * r)
		var n0 := p0.normalized()
		var n1 := p1.normalized()
		var k := v.size()
		vert(base + p0, n0, col, Vector2(circ * i / segs, 0), t2)
		vert(base + p1, n1, col, Vector2(circ * (i + 1) / segs, 0), t2)
		vert(top + p1, n1, col, Vector2(circ * (i + 1) / segs, height), t2)
		vert(top + p0, n0, col, Vector2(circ * i / segs, height), t2)
		_tri_face(k, k + 1, k + 2, (n0 + n1) * 0.5)
		_tri_face(k, k + 2, k + 3, (n0 + n1) * 0.5)
		if cap:
			var ci := vert(top, Vector3.UP, col, Vector2.ZERO, t2)
			var c0 := vert(top + p0, Vector3.UP, col, Vector2(p0.x, p0.z), t2)
			var c1 := vert(top + p1, Vector3.UP, col, Vector2(p1.x, p1.z), t2)
			_tri_face(ci, c0, c1, Vector3.UP)


func is_empty() -> bool:
	return idx.is_empty()


func arrays() -> Array:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = idx
	return arr


func to_mesh(mat: Material, into: ArrayMesh = null) -> ArrayMesh:
	var m := into if into else ArrayMesh.new()
	if idx.is_empty():
		return m
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays())
	m.surface_set_material(m.get_surface_count() - 1, mat)
	return m
