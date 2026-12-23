class_name Build
extends RefCounted
## Montador de malhas simples com cor no vértice (equipamentos, barreiras, traves, barcos...).
## Uso: var b := Build.new(); b.box(...); b.tube(...); var no := b.node()

var st := SurfaceTool.new()
var col := Color(1, 1, 1, 0.7)     # a = aspereza
var glow := 0.0
var xf := Transform3D.IDENTITY
var _n := 0

static var _mat: ShaderMaterial
static var _tex: Dictionary = {}


func _init() -> void:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)


## Textura de relevo com níveis para longe (assets/texturas, feitas por tools/content/gerar_texturas.py).
static func relief(n: String) -> Texture2D:
	if not _tex.has(n):
		var img := (load("res://assets/texturas/%s.png" % n) as Texture2D).get_image()
		if img.is_compressed():
			img.decompress()
		img.generate_mipmaps()
		_tex[n] = ImageTexture.create_from_image(img)
	return _tex[n]


static func material(tint := Color.WHITE) -> ShaderMaterial:
	if tint == Color.WHITE and _mat != null:
		return _mat
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/prop.gdshader")
	m.set_shader_parameter("tint", tint)
	if tint == Color.WHITE:
		_mat = m
	return m


func color(c: Variant, rough := 0.7) -> Build:
	var k: Color = c if c is Color else Color.html(str(c))
	col = Color(k.r, k.g, k.b, rough)
	return self


func at(t: Transform3D) -> Build:
	xf = t
	return self


func _v(p: Vector3, n: Vector3) -> void:
	st.set_color(col)
	st.set_uv(Vector2(glow, 0))
	st.set_normal((xf.basis * n).normalized())
	st.add_vertex(xf * p)
	_n += 1


func tri(a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (c - a).cross(b - a).normalized()
	_v(a, n)
	_v(b, n)
	_v(c, n)


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	tri(a, b, c)
	tri(a, c, d)


## Caixa com centro c e tamanho s; giro opcional.
func box(c: Vector3, s: Vector3, r := Basis.IDENTITY) -> Build:
	var h := s * 0.5
	for ax in 3:
		for sg: float in [1.0, -1.0]:
			var n := Vector3.ZERO
			n[ax] = sg
			var u := Vector3.ZERO
			u[(ax + 1) % 3] = 1.0
			var w := n.cross(u)
			var o := n * h[ax]
			var hu := u * h[(ax + 1) % 3]
			var hw := w * h[(ax + 2) % 3]
			var p := [o - hu - hw, o + hu - hw, o + hu + hw, o - hu + hw]
			var idx := [0, 2, 1, 0, 3, 2]
			for i: int in idx:
				_v(c + r * p[i], r * n)
	return self


## Tubo por uma lista de pontos (raio r ou lista de raios), com tampas.
func tube(pts: Array, r: Variant, segs := 8, closed := false) -> Build:
	var n := pts.size()
	var rings: Array = []
	var up := Vector3.UP
	for i in n:
		var a: Vector3 = pts[maxi(i - 1, 0)] if not closed else pts[(i - 1 + n) % n]
		var b: Vector3 = pts[mini(i + 1, n - 1)] if not closed else pts[(i + 1) % n]
		var d := (b - a).normalized()
		if absf(d.dot(up)) > 0.95:
			up = Vector3.RIGHT if absf(d.x) < 0.9 else Vector3.FORWARD
		var x := up.cross(d).normalized()
		var y := d.cross(x)
		up = y
		var rad: float = r[i] if r is Array else float(r)
		var ring: Array = []
		for k in segs:
			var t := TAU * k / segs
			var nn := x * cos(t) + y * sin(t)
			ring.append([(pts[i] as Vector3) + nn * rad, nn])
		rings.append(ring)
	var last := n if closed else n - 1
	for i in last:
		var A: Array = rings[i]
		var B: Array = rings[(i + 1) % n]
		for k in segs:
			var k2 := (k + 1) % segs
			for q: Array in [A[k], A[k2], B[k2], A[k], B[k2], B[k]]:
				_v(q[0], q[1])
	if not closed:
		for e: Array in [[0, -1.0], [n - 1, 1.0]]:
			var ring2: Array = rings[e[0]]
			var c: Vector3 = pts[e[0]]
			for k in segs:
				var p: Vector3 = ring2[k][0]
				var p2: Vector3 = ring2[(k + 1) % segs][0]
				if e[1] > 0.0:
					tri(c, p2, p)
				else:
					tri(c, p, p2)
	return self


func cyl(a: Vector3, b: Vector3, r: float, segs := 14) -> Build:
	return tube([a, b], r, segs)


## Sólido de revolução em volta de Y: perfil [[raio, y], ...] de baixo para cima.
func lathe(c: Vector3, prof: Array, segs := 20, scl := Vector3.ONE) -> Build:
	# normal de cada trecho do perfil; nos pontos em que o perfil dobra pouco, a normal é a média dos dois
	# trechos (superfície lisa, sem faixas); nas quinas de verdade, cada trecho fica com a sua
	var m := prof.size()
	var sn: Array = []
	for i in m - 1:
		sn.append(Vector2(float(prof[i + 1][1]) - float(prof[i][1]), float(prof[i][0]) - float(prof[i + 1][0])).normalized())
	for i in m - 1:
		var r0 := float(prof[i][0])
		var y0 := float(prof[i][1])
		var r1 := float(prof[i + 1][0])
		var y1 := float(prof[i + 1][1])
		var na: Vector2 = sn[i]
		var nb: Vector2 = sn[i]
		if i > 0 and (sn[i - 1] as Vector2).dot(sn[i]) > 0.6:
			na = ((sn[i - 1] as Vector2) + (sn[i] as Vector2)).normalized()
		if i < m - 2 and (sn[i + 1] as Vector2).dot(sn[i]) > 0.6:
			nb = ((sn[i + 1] as Vector2) + (sn[i] as Vector2)).normalized()
		for k in segs:
			var t0 := TAU * k / segs
			var t1 := TAU * (k + 1) / segs
			var d0 := Vector3(cos(t0), 0, sin(t0))
			var d1 := Vector3(cos(t1), 0, sin(t1))
			var p := [d0 * r0 + Vector3.UP * y0, d1 * r0 + Vector3.UP * y0, d1 * r1 + Vector3.UP * y1, d0 * r1 + Vector3.UP * y1]
			var nr := [d0 * na.x + Vector3.UP * na.y, d1 * na.x + Vector3.UP * na.y, d1 * nb.x + Vector3.UP * nb.y, d0 * nb.x + Vector3.UP * nb.y]
			for q: int in [0, 1, 2, 0, 2, 3]:
				_v(c + (p[q] as Vector3) * scl, (nr[q] as Vector3) / scl)
	return self


func ball(c: Vector3, r: float, segs := 14, scl := Vector3.ONE) -> Build:
	var prof: Array = []
	var m := maxi(6, segs / 2)
	for i in m + 1:
		var t := -PI / 2 + PI * i / m
		prof.append([cos(t) * r, sin(t) * r])
	return lathe(c, prof, segs, scl)


## Anel deitado (raio R, espessura r) no plano com normal n.
func ring(c: Vector3, R: float, r: float, n := Vector3.UP, segs := 24, sides := 8) -> Build:
	var x := n.cross(Vector3.RIGHT if absf(n.x) < 0.9 else Vector3.UP).normalized()
	var y := n.cross(x)
	var pts: Array = []
	for i in segs:
		var t := TAU * i / segs
		pts.append(c + (x * cos(t) + y * sin(t)) * R)
	return tube(pts, r, sides, true)


## Prisma: contorno (Vector2 no plano XY do xf) com espessura em Z.
func prism(poly: PackedVector2Array, z0: float, z1: float) -> Build:
	var idx := Geometry2D.triangulate_polygon(poly)
	var area := 0.0
	for i in poly.size():
		area += poly[i].cross(poly[(i + 1) % poly.size()])
	var P := poly
	if area < 0.0:
		P = poly.duplicate()
		P.reverse()
		idx = Geometry2D.triangulate_polygon(P)
	for t in range(0, idx.size(), 3):
		var a := P[idx[t]]
		var b := P[idx[t + 1]]
		var c := P[idx[t + 2]]
		if (b - a).cross(c - a) < 0.0:
			var q := b
			b = c
			c = q
		tri(Vector3(a.x, a.y, z1), Vector3(c.x, c.y, z1), Vector3(b.x, b.y, z1))
		tri(Vector3(a.x, a.y, z0), Vector3(b.x, b.y, z0), Vector3(c.x, c.y, z0))
	for i in P.size():
		var a := P[i]
		var b := P[(i + 1) % P.size()]
		quad(Vector3(a.x, a.y, z0), Vector3(a.x, a.y, z1), Vector3(b.x, b.y, z1), Vector3(b.x, b.y, z0))
	return self


func mesh() -> ArrayMesh:
	return st.commit()


func node(mat: Material = null, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh()
	mi.material_override = mat if mat != null else material()
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
