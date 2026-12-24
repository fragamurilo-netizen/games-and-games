class_name MeshBatch
extends RefCounted
## Junta geometria procedural numa ArrayMesh com uma superfície por material. Todos os prédios,
## móveis, postes e carros são montados aqui a partir das "receitas" dos JSON: caixa, caixa com
## cantos arredondados, cilindro, esfera, tubo e perfil extrudado com chanfro. Quinas arredondadas
## e normais suaves evitam a cara de "polígono cru".
##
## A ordem dos vértices é resolvida pela normal desejada (Godot usa sentido horário na face da
## frente), então quem chama só diz para onde a face aponta.

const KEPT := "vetores"        ## vetores guardados com a malha (ver commit)

var _surfs: Dictionary = {}   # Material -> {v, n, c, uv, i}


func is_empty() -> bool:
	return _surfs.is_empty()


func _s(mat: Material) -> Dictionary:
	if not _surfs.has(mat):
		_surfs[mat] = {
			"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(),
			"uv": PackedVector2Array(), "i": PackedInt32Array(),
		}
	return _surfs[mat]


func _vert(s: Dictionary, p: Vector3, n: Vector3, c: Color, uv := Vector2.ZERO) -> int:
	var idx: int = s["v"].size()
	s["v"].append(p)
	s["n"].append(n)
	s["c"].append(c)
	s["uv"].append(uv)
	return idx


func _tri_idx(s: Dictionary, a: int, b: int, c: int, facing: Vector3) -> void:
	var va: Vector3 = s["v"][a]
	var vb: Vector3 = s["v"][b]
	var vc: Vector3 = s["v"][c]
	if (vb - va).cross(vc - va).dot(facing) > 0.0:
		s["i"].append_array([a, c, b])
	else:
		s["i"].append_array([a, b, c])


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, mat: Material, col := Color.WHITE, uvs := PackedVector2Array()) -> void:
	## a-b-c-d em volta (qualquer sentido); n é para onde a face olha.
	var s := _s(mat)
	var has_uv := uvs.size() == 4
	var i0 := _vert(s, a, n, col, uvs[0] if has_uv else Vector2.ZERO)
	var i1 := _vert(s, b, n, col, uvs[1] if has_uv else Vector2.ZERO)
	var i2 := _vert(s, c, n, col, uvs[2] if has_uv else Vector2.ZERO)
	var i3 := _vert(s, d, n, col, uvs[3] if has_uv else Vector2.ZERO)
	_tri_idx(s, i0, i1, i2, n)
	_tri_idx(s, i0, i2, i3, n)


func quad_cols(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, mat: Material, cols: PackedColorArray, uvs: PackedVector2Array) -> void:
	## Como quad, mas com cor e UV por vértice (capim: pé escuro e parado, ponta clara que balança).
	var s := _s(mat)
	var i0 := _vert(s, a, n, cols[0], uvs[0])
	var i1 := _vert(s, b, n, cols[1], uvs[1])
	var i2 := _vert(s, c, n, cols[2], uvs[2])
	var i3 := _vert(s, d, n, cols[3], uvs[3])
	_tri_idx(s, i0, i1, i2, n)
	_tri_idx(s, i0, i2, i3, n)


func tri(a: Vector3, b: Vector3, c: Vector3, n: Vector3, mat: Material, col := Color.WHITE) -> void:
	## Triângulo solto (abas de rampa, recortes); n é para onde a face olha.
	var s := _s(mat)
	var i0 := _vert(s, a, n, col)
	var i1 := _vert(s, b, n, col)
	var i2 := _vert(s, c, n, col)
	_tri_idx(s, i0, i1, i2, n)


func box(xf: Transform3D, size: Vector3, mat: Material, col := Color.WHITE, skip_bottom := false) -> void:
	var h := size * 0.5
	var basis := xf.basis
	var o := xf.origin
	var axes := [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	for ai in 3:
		for sgn: float in [-1.0, 1.0]:
			if skip_bottom and ai == 1 and sgn < 0.0:
				continue
			var nl: Vector3 = axes[ai] * sgn
			var u: Vector3 = axes[(ai + 1) % 3]
			var v: Vector3 = axes[(ai + 2) % 3]
			var c := nl * h[ai]
			var hu: float = h[(ai + 1) % 3]
			var hv: float = h[(ai + 2) % 3]
			var p := [c - u * hu - v * hv, c + u * hu - v * hv, c + u * hu + v * hv, c - u * hu + v * hv]
			var nw := (basis * nl).normalized()
			quad(o + basis * p[0], o + basis * p[1], o + basis * p[2], o + basis * p[3], nw, mat, col)


func box_at(center: Vector3, size: Vector3, mat: Material, col := Color.WHITE, yaw := 0.0) -> void:
	box(Transform3D(Basis(Vector3.UP, yaw), center), size, mat, col)


static func _axis(h: float, r: float, seg: int) -> PackedFloat32Array:
	var a := PackedFloat32Array()
	for k in range(seg, 0, -1):
		a.append(-(h - r) - r * tan(float(k) / seg * PI * 0.25))
	a.append(-(h - r))
	if h - r > 0.0005:
		a.append(h - r)
	for k in range(1, seg + 1):
		a.append((h - r) + r * tan(float(k) / seg * PI * 0.25))
	return a


func rbox(xf: Transform3D, size: Vector3, r: float, mat: Material, col := Color.WHITE, seg := 2, skip_bottom := false) -> void:
	## Caixa com quinas arredondadas (raio r) e normais suaves.
	var h := size * 0.5
	r = clampf(r, 0.0, min(h.x, min(h.y, h.z)) * 0.98)
	if r < 0.002:
		box(xf, size, mat, col, skip_bottom)
		return
	var s := _s(mat)
	var inner_h := h - Vector3(r, r, r)
	var axes := [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	for ai in 3:
		for sgn: float in [-1.0, 1.0]:
			if skip_bottom and ai == 1 and sgn < 0.0:
				continue
			var nl: Vector3 = axes[ai] * sgn
			var ui := (ai + 1) % 3
			var vi := (ai + 2) % 3
			var au := _axis(h[ui], r, seg)
			var av := _axis(h[vi], r, seg)
			var base := s["v"].size() as int
			for vv in av:
				for uu in au:
					var p := Vector3.ZERO
					p[ai] = h[ai] * sgn
					p[ui] = uu
					p[vi] = vv
					var inner := Vector3(clampf(p.x, -inner_h.x, inner_h.x), clampf(p.y, -inner_h.y, inner_h.y), clampf(p.z, -inner_h.z, inner_h.z))
					var dir := p - inner
					var n := dir.normalized() if dir.length() > 1e-6 else nl
					var pos := inner + n * r
					_vert(s, xf * pos, (xf.basis * n).normalized(), col)
			var nu := au.size()
			var face_n := (xf.basis * nl).normalized()
			for j in av.size() - 1:
				for i in nu - 1:
					var a := base + j * nu + i
					_tri_idx(s, a, a + 1, a + nu + 1, face_n)
					_tri_idx(s, a, a + nu + 1, a + nu, face_n)


func cyl(xf: Transform3D, r0: float, r1: float, h: float, mat: Material, col := Color.WHITE, segs := 14, caps := true) -> void:
	## Cilindro (ou tronco de cone) em pé, de y=0 a y=h no espaço de xf.
	var s := _s(mat)
	var base := s["v"].size() as int
	var slope := (r0 - r1) / maxf(h, 0.0001)
	for i in segs + 1:
		var a := TAU * i / segs
		var dir := Vector3(cos(a), 0.0, sin(a))
		var n := (xf.basis * (dir + Vector3.UP * slope).normalized()).normalized()
		_vert(s, xf * (dir * r0), n, col)
		_vert(s, xf * (dir * r1 + Vector3.UP * h), n, col)
	for i in segs:
		var a := base + i * 2
		var mid := xf.basis * Vector3(cos(TAU * (i + 0.5) / segs), 0, sin(TAU * (i + 0.5) / segs))
		_tri_idx(s, a, a + 2, a + 3, mid)
		_tri_idx(s, a, a + 3, a + 1, mid)
	if caps:
		for top: bool in [false, true]:
			var y := h if top else 0.0
			var rr := r1 if top else r0
			if rr <= 0.0001:
				continue
			var n := (xf.basis * (Vector3.UP if top else Vector3.DOWN)).normalized()
			var c := _vert(s, xf * Vector3(0, y, 0), n, col)
			var first := s["v"].size() as int
			for i in segs + 1:
				var a := TAU * i / segs
				_vert(s, xf * Vector3(cos(a) * rr, y, sin(a) * rr), n, col)
			for i in segs:
				_tri_idx(s, c, first + i, first + i + 1, n)


func sphere(xf: Transform3D, radii: Vector3, mat: Material, col := Color.WHITE, rings := 8, segs := 14, y_from := -1.0, y_to := 1.0, inward := false) -> void:
	## Elipsoide; y_from/y_to (-1..1) cortam calotas (cabelo, cúpulas); inward vira a face para dentro.
	var s := _s(mat)
	var turn := -1.0 if inward else 1.0
	var base := s["v"].size() as int
	for j in rings + 1:
		var t := lerpf(y_from, y_to, float(j) / rings)
		var phi := asin(clampf(t, -1.0, 1.0))
		var y := sin(phi)
		var rr := cos(phi)
		for i in segs + 1:
			var a := TAU * i / segs
			var unit := Vector3(cos(a) * rr, y, sin(a) * rr)
			var p := unit * radii
			var n := Vector3(unit.x / maxf(radii.x, 1e-4), unit.y / maxf(radii.y, 1e-4), unit.z / maxf(radii.z, 1e-4)).normalized() * turn
			_vert(s, xf * p, (xf.basis * n).normalized(), col)
	for j in rings:
		for i in segs:
			var a := base + j * (segs + 1) + i
			var b := a + segs + 1
			var facing: Vector3 = s["n"][a] + s["n"][b + 1]
			_tri_idx(s, a, a + 1, b + 1, facing)
			_tri_idx(s, a, b + 1, b, facing)


func tube(points: PackedVector3Array, radii: PackedFloat32Array, mat: Material, col := Color.WHITE, segs := 10, cols := PackedColorArray()) -> void:
	## Tubo suave por uma linha de pontos (tronco de palmeira, cano, corrimão).
	var s := _s(mat)
	var base := s["v"].size() as int
	var n := points.size()
	var prev_side := Vector3.RIGHT
	# UV: voltas em torno do tubo (cerca de 1 m cada) e comprimento em ladrilhos de 1,5 m
	var turns := maxf(1.0, roundf(TAU * radii[0]))
	var along := 0.0
	for k in n:
		var t: Vector3
		if k == 0:
			t = points[1] - points[0]
		elif k == n - 1:
			t = points[k] - points[k - 1]
		else:
			t = points[k + 1] - points[k - 1]
		t = t.normalized()
		var side := prev_side - t * prev_side.dot(t)
		if side.length() < 0.01:
			side = t.cross(Vector3.FORWARD)
		side = side.normalized()
		prev_side = side
		var up := t.cross(side).normalized()
		if k > 0:
			along += points[k].distance_to(points[k - 1])
		var c: Color = cols[k] if cols.size() == n else col
		for i in segs + 1:
			var a := TAU * i / segs
			var d := side * cos(a) + up * sin(a)
			_vert(s, points[k] + d * radii[k], d, c, Vector2(turns * i / segs, along / 1.5))
	for k in n - 1:
		for i in segs:
			var a := base + k * (segs + 1) + i
			var b := a + segs + 1
			var facing: Vector3 = s["n"][a] + s["n"][b + 1]
			_tri_idx(s, a, a + 1, b + 1, facing)
			_tri_idx(s, a, b + 1, b, facing)


func extrude(xf: Transform3D, poly: PackedVector2Array, depth: float, mat: Material, col := Color.WHITE, bevel := 0.0, side_mat: Material = null) -> void:
	## Extruda um perfil (x, y) ao longo de z (de -depth/2 a +depth/2), com chanfro arredondado.
	## Serve para carroceria, banco de ônibus, balcão com perfil, moldura.
	var sm := side_mat if side_mat else mat
	var n := poly.size()
	if n < 3:
		return
	var ccw := _area(poly) > 0.0
	var en: Array[Vector2] = []
	for i in n:
		var e := poly[(i + 1) % n] - poly[i]
		var nn := Vector2(e.y, -e.x).normalized()
		if not ccw:
			nn = -nn
		en.append(nn)
	var vn: Array[Vector2] = []
	var inner := PackedVector2Array()
	for i in n:
		var a := en[(i - 1 + n) % n]
		var b := en[i]
		var m := (a + b).normalized()
		vn.append(m)
		var miter := bevel / maxf(m.dot(b), 0.35)
		inner.append(poly[i] - m * miter)
	var hz := depth * 0.5
	var zb := hz - bevel
	var ss := _s(sm)
	var base := ss["v"].size() as int
	for i in n:
		var p := poly[i]
		var nm := Vector3(vn[i].x, vn[i].y, 0.0)
		_vert(ss, xf * Vector3(p.x, p.y, -zb), (xf.basis * nm).normalized(), col)
		_vert(ss, xf * Vector3(p.x, p.y, zb), (xf.basis * nm).normalized(), col)
	for i in n:
		var j := (i + 1) % n
		var a := base + i * 2
		var b := base + j * 2
		var fn := xf.basis * Vector3(en[i].x, en[i].y, 0.0)
		_tri_idx(ss, a, b, b + 1, fn)
		_tri_idx(ss, a, b + 1, a + 1, fn)
	var cap := Geometry2D.triangulate_polygon(inner if bevel > 0.0 else poly)
	for side: float in [-1.0, 1.0]:
		var s := _s(mat)
		var cn := (xf.basis * Vector3(0, 0, side)).normalized()
		var cb := s["v"].size() as int
		var src := inner if bevel > 0.0 else poly
		for i in n:
			_vert(s, xf * Vector3(src[i].x, src[i].y, hz * side), cn, col)
		for t in range(0, cap.size(), 3):
			_tri_idx(s, cb + cap[t], cb + cap[t + 1], cb + cap[t + 2], cn)
		if bevel > 0.0:
			var rb := ss["v"].size() as int
			for i in n:
				var nm := (Vector3(vn[i].x, vn[i].y, 0.0) + Vector3(0, 0, side)).normalized()
				_vert(ss, xf * Vector3(poly[i].x, poly[i].y, zb * side), (xf.basis * nm).normalized(), col)
				_vert(ss, xf * Vector3(inner[i].x, inner[i].y, hz * side), (xf.basis * nm).normalized(), col)
			for i in n:
				var j := (i + 1) % n
				var a := rb + i * 2
				var b := rb + j * 2
				var fn := xf.basis * (Vector3(en[i].x, en[i].y, 0.0) + Vector3(0, 0, side)).normalized()
				_tri_idx(ss, a, b, b + 1, fn)
				_tri_idx(ss, a, b + 1, a + 1, fn)


func loft(rings: Array, mat: Material, closed := true, cap_ends := false, col := Color.WHITE, cols: Array = [], out_hint := Vector3.ZERO) -> void:
	## Superfície lisa a partir de seções (anéis com o mesmo número de pontos), como casco de
	## carro, ônibus ou barco. Normais suaves por diferenças entre vizinhos, viradas para fora do
	## centro de cada seção. cap_ends fecha a primeira e a última seção (frente/traseira).
	var nr := rings.size()
	if nr < 2:
		return
	var np: int = (rings[0] as PackedVector3Array).size()
	var s := _s(mat)
	var base := s["v"].size() as int
	var cents: Array[Vector3] = []
	for r: PackedVector3Array in rings:
		var c := Vector3.ZERO
		for q in r:
			c += q
		cents.append(c / float(np))
	for k in nr:
		var r: PackedVector3Array = rings[k]
		var ra: PackedVector3Array = rings[maxi(k - 1, 0)]
		var rb: PackedVector3Array = rings[mini(k + 1, nr - 1)]
		for i in np:
			var i0 := (i - 1 + np) % np if closed else maxi(i - 1, 0)
			var i1 := (i + 1) % np if closed else mini(i + 1, np - 1)
			var tu := r[i1] - r[i0]
			var tv := rb[i] - ra[i]
			var n := tu.cross(tv)
			if n.length_squared() < 1e-10:
				n = r[i] - cents[k]
			n = n.normalized()
			var out := out_hint if out_hint != Vector3.ZERO else r[i] - cents[k]
			if n.dot(out) < 0.0:
				n = -n
			_vert(s, r[i], n, (cols[k] as PackedColorArray)[i] if cols.size() == nr else col)
	var segs := np if closed else np - 1
	for k in nr - 1:
		for i in segs:
			var j := (i + 1) % np
			var a := base + k * np + i
			var b := base + k * np + j
			var c := base + (k + 1) * np + j
			var d := base + (k + 1) * np + i
			var facing: Vector3 = s["n"][a] + s["n"][c]
			_tri_idx(s, a, b, c, facing)
			_tri_idx(s, a, c, d, facing)
	if cap_ends and closed:
		for e: int in [0, nr - 1]:
			var r: PackedVector3Array = rings[e]
			var other: Vector3 = cents[1] if e == 0 else cents[nr - 2]
			# seções repetidas no começo ou no fim não dizem para que lado a tampa olha
			for q in range(1, nr):
				other = cents[q] if e == 0 else cents[nr - 1 - q]
				if other.distance_squared_to(cents[e]) > 1e-8:
					break
			var fn := (cents[e] - other).normalized()
			var ci := _vert(s, cents[e], fn, col)
			var rb := s["v"].size() as int
			for i in np:
				_vert(s, r[i], fn, col)
			for i in np:
				_tri_idx(s, ci, rb + i, rb + (i + 1) % np, fn)


func taper(xf: Transform3D, poly: PackedVector2Array, top: Vector2, h: float, mat: Material, col := Color.WHITE) -> void:
	## Peça em pé que afina para cima (poste, mourão, pilar): perfil (x, z) em y=0 e o mesmo perfil
	## multiplicado por top em y=h. Cada face é plana.
	var s := _s(mat)
	var n := poly.size()
	var turn := 1.0 if _area(poly) > 0.0 else -1.0
	for i in n:
		var a := poly[i]
		var b := poly[(i + 1) % n]
		var e := b - a
		var nm := (xf.basis * Vector3(e.y, 0.0, -e.x) * turn).normalized()
		var at := a * top
		var bt := b * top
		var i0 := _vert(s, xf * Vector3(a.x, 0.0, a.y), nm, col)
		var i1 := _vert(s, xf * Vector3(b.x, 0.0, b.y), nm, col)
		var i2 := _vert(s, xf * Vector3(bt.x, h, bt.y), nm, col)
		var i3 := _vert(s, xf * Vector3(at.x, h, at.y), nm, col)
		_tri_idx(s, i0, i1, i2, nm)
		_tri_idx(s, i0, i2, i3, nm)
	var cap := Geometry2D.triangulate_polygon(poly)
	var up := xf.basis.y.normalized()
	var base := s["v"].size() as int
	for p in poly:
		_vert(s, xf * Vector3(p.x * top.x, h, p.y * top.y), up, col)
	for t in range(0, cap.size(), 3):
		_tri_idx(s, base + cap[t], base + cap[t + 1], base + cap[t + 2], up)


static func _area(p: PackedVector2Array) -> float:
	var a := 0.0
	for i in p.size():
		var q := p[(i + 1) % p.size()]
		a += p[i].x * q.y - q.x * p[i].y
	return a * 0.5


func append_mesh(xf: Transform3D, mesh: ArrayMesh) -> void:
	## Copia uma malha pronta (de outra MeshBatch) com transformação.
	for si in mesh.get_surface_count():
		var arr := arrays_of(mesh, si)
		var mat := mesh.surface_get_material(si)
		var s := _s(mat)
		var base := s["v"].size() as int
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var cs: PackedColorArray = arr[Mesh.ARRAY_COLOR] if arr[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		for i in vs.size():
			_vert(s, xf * vs[i], (xf.basis * ns[i]).normalized(), cs[i] if i < cs.size() else Color.WHITE, uvs[i] if i < uvs.size() else Vector2.ZERO)
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		for i in idx:
			s["i"].append(base + i)


## Com keep, os vetores ficam presos à malha enquanto ela existir. Quem ainda vai mexer na malha
## (VehicleFold, CarSculpt) lê daqui, sem pedir de volta à placa de vídeo, o que travaria o quadro
## e não anda fora da thread principal.
func commit(into: ArrayMesh = null, keep := false) -> ArrayMesh:
	var mesh := into if into else ArrayMesh.new()
	for mat in _surfs:
		var s: Dictionary = _surfs[mat]
		if s["i"].is_empty():
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = s["v"]
		arr[Mesh.ARRAY_NORMAL] = s["n"]
		arr[Mesh.ARRAY_COLOR] = s["c"]
		arr[Mesh.ARRAY_TEX_UV] = s["uv"]
		arr[Mesh.ARRAY_INDEX] = s["i"]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
		if keep:
			keep_arrays(mesh, arr)
	return mesh


static func keep_arrays(mesh: ArrayMesh, arrays: Array) -> void:
	var all: Array = mesh.get_meta(KEPT, [])
	all.append(arrays)
	mesh.set_meta(KEPT, all)


static func arrays_of(mesh: ArrayMesh, surface: int) -> Array:
	if mesh.has_meta(KEPT):
		return (mesh.get_meta(KEPT) as Array)[surface].duplicate()
	return mesh.surface_get_arrays(surface)
