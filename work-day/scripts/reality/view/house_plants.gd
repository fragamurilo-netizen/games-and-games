extends RefCounted
## Plantas da casa: folhas em lâmina curva, palmeiras com folíolos, árvores de cartões de folhas,
## arbustos, flores e tufos de grama. Tudo com o shader reality_folha (vento e contraluz).

static var _mats := {}


static func leaf(card := false, wind := 1.0) -> ShaderMaterial:
	var key := "%s%.1f" % [card, wind]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = preload("res://assets/shaders/reality_folha.gdshader")
		m.set_shader_parameter("cartao", card)
		m.set_shader_parameter("vento", wind)
		_mats[key] = m
	return _mats[key]


static func cloth() -> ShaderMaterial:
	return leaf(false, 0.6)


static func blade(mb: MeshBatch, base: Transform3D, length: float, width: float, bend: float, col: Color, segs := 6, sway := 0.5, fold := 0.25, pontas := false) -> void:
	## Folha única saindo da origem de `base`, subindo por +y e caindo para +z, dobrada na nervura.
	var mat := leaf()
	var prev: Array = []
	var ang := 0.0
	var p := Vector3.ZERO
	for s in segs + 1:
		var t := float(s) / segs
		var w := width * pow(sin(PI * clampf(t * 0.93 + 0.07, 0.0, 1.0)), 0.75) * 0.5
		var up := Vector3(0, cos(ang), sin(ang))
		var nor := Vector3(0, sin(ang), -cos(ang))
		var lift := nor * (-w * fold)
		var row := [base * (p + Vector3(-w, 0, 0) - lift), base * p, base * (p + Vector3(w, 0, 0) - lift)]
		if s > 0 and not (pontas and s < segs):      # `pontas`: só do pé à ponta, para ver de longe
			var c0 := Color(col.darkened(0.18 * (1.0 - t)), sway * t)
			var n0 := (base.basis * (nor + Vector3(-fold, 0, 0))).normalized()
			var n1 := (base.basis * (nor + Vector3(fold, 0, 0))).normalized()
			if n0.y < 0:
				n0 = -n0
				n1 = -n1
			mb.quad(prev[0], prev[1], row[1], row[0], n0, mat, c0)
			mb.quad(prev[1], prev[2], row[2], row[1], n1, mat, c0)
		if s == 0 or not pontas:
			prev = row
		p += up * (length / segs)
		ang += bend / segs


static func tuft(mb: MeshBatch, xf: Transform3D, rng: RandomNumberGenerator, n: int, h: float, col: Color) -> void:
	for k in n:
		var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(0.05, 0.6))
		var c := col.lightened(rng.randf_range(0.0, 0.22)).darkened(rng.randf_range(0.0, 0.2))
		blade(mb, xf * Transform3D(b, Vector3(rng.randf_range(-0.03, 0.03), 0, rng.randf_range(-0.03, 0.03))), h * rng.randf_range(0.6, 1.1), h * 0.24, rng.randf_range(0.5, 1.4), c, 4, 0.25)


static func flowers(mb: MeshBatch, xf: Transform3D, rng: RandomNumberGenerator, n: int, h: float) -> void:
	tuft(mb, xf, rng, n, h * 0.8, Color("#4a8a3a"))
	var pal := [Color("#f25c3a"), Color("#ffb02e"), Color("#ff6fa0"), Color("#fff2dc"), Color("#c03a8a")]
	for k in n:
		var a := rng.randf() * TAU
		var r := h * rng.randf_range(0.05, 0.42)
		var o := Vector3(cos(a) * r, h * rng.randf_range(0.75, 1.15), sin(a) * r)
		var col: Color = pal[rng.randi() % pal.size()]
		for i in 5:
			var b := Basis(Vector3.UP, i * TAU / 5.0 + a) * Basis(Vector3.RIGHT, 1.05)
			blade(mb, xf * Transform3D(b, o), h * 0.13, h * 0.1, 0.5, col, 2, 0.2, 0.1)
		mb.sphere(xf * Transform3D(Basis.IDENTITY, o + Vector3.UP * 0.004), Vector3.ONE * h * 0.028, Mats.surface("#f2c230"), Color.WHITE, 3, 6)


static func pot(mb: MeshBatch, xf: Transform3D, rng: RandomNumberGenerator, vaso: Material) -> void:
	var tons := [Color(2.6, 1.3, 0.85), Color(3.4, 3.2, 2.9), Color(1.0, 2.0, 1.9), Color(1.1, 1.1, 1.1)]
	var tom: Color = tons[rng.randi() % 4]
	mb.cyl(xf, 0.15, 0.225, 0.4, vaso, tom, 28)
	mb.cyl(xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.4, 0)), 0.235, 0.235, 0.03, vaso, tom, 28)
	mb.cyl(xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.425, 0)), 0.2, 0.2, 0.007, Mats.surface("terra_vaso_escura"), Color.WHITE, 24)
	var top := xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.42, 0))
	match rng.randi() % 3:
		0:   # bananeira-de-jardim: folhas largas em talo
			for k in 11:
				var b := Basis(Vector3.UP, k * 2.4 + rng.randf() * 0.4) * Basis(Vector3.RIGHT, rng.randf_range(0.10, 0.42))
				var l := rng.randf_range(0.35, 0.85)
				var tip := b * Vector3(0, l, 0)
				mb.tube(PackedVector3Array([top.origin, top * tip]), PackedFloat32Array([0.011, 0.007]), leaf(), Color(0.32, 0.5, 0.2, 0.0), 5)
				blade(mb, top * Transform3D(b, tip), rng.randf_range(0.42, 0.62), 0.24, rng.randf_range(1.0, 1.8), Color("#3d7a35").lightened(rng.randf() * 0.18), 7, 0.4)
		1:   # espada-de-são-jorge
			for k in 17:
				var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(0.02, 0.20))
				blade(mb, top * Transform3D(b, Vector3(rng.randf_range(-0.11, 0.11), 0, rng.randf_range(-0.11, 0.11))), rng.randf_range(0.6, 1.05), 0.085, 0.12, Color("#5f8a4a").lightened(rng.randf() * 0.25), 6, 0.05, 0.5)
		_:   # costela-de-adão simplificada: folhas em leque
			for k in 13:
				var b := Basis(Vector3.UP, k * 2.4) * Basis(Vector3.RIGHT, rng.randf_range(0.2, 0.95))
				var tip := b * Vector3(0, rng.randf_range(0.4, 0.85), 0)
				mb.tube(PackedVector3Array([top.origin, top * tip]), PackedFloat32Array([0.009, 0.006]), leaf(), Color(0.3, 0.48, 0.2, 0.0), 5)
				var col := Color("#2f6f38").lightened(rng.randf() * 0.2)
				for i in 7:
					blade(mb, top * Transform3D(b * Basis(Vector3.RIGHT, 0.7) * Basis(Vector3.BACK, (i - 3) * 0.42), tip), 0.27 - absf(i - 3) * 0.022, 0.085, 0.7, col, 4, 0.35, 0.15)


static func palm(leafs: MeshBatch, mb: MeshBatch, xf: Transform3D, rng: RandomNumberGenerator, tronco: Material) -> void:
	var h := rng.randf_range(4.4, 6.0)
	var lean := Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))
	var pts := PackedVector3Array()
	var rad := PackedFloat32Array()
	for k in 15:
		var t := k / 14.0
		pts.append(xf * (lean * t * t + Vector3(0, h * t, 0)))
		rad.append(lerpf(0.17, 0.095, t) * (1.0 + 0.07 * (k % 2)) + 0.09 * exp(-t * 16.0))
	mb.tube(pts, rad, tronco, Color.WHITE, 12)
	var top := pts[14]
	for k in 5:
		mb.sphere(Transform3D(Basis.IDENTITY, top + Vector3(cos(k * 1.3) * 0.15, -0.10, sin(k * 1.3) * 0.15)), Vector3(0.085, 0.10, 0.085), Mats.surface("#8a9a3c"), Color.WHITE, 6, 10)
	var n := 17
	for k in n:
		var ang := k * 2.399 + rng.randf() * 0.2
		var el := lerpf(1.15, -0.35, float(k) / n)
		_frond(leafs, top, ang, el, rng.randf_range(1.9, 2.5), Color("#4f8f35").lerp(Color("#86ad45"), rng.randf() * 0.6), rng)


static func _frond(mb: MeshBatch, o: Vector3, ang: float, el: float, length: float, col: Color, rng: RandomNumberGenerator) -> void:
	var fwd := Vector3(cos(ang), 0, sin(ang))
	var side := Vector3(-sin(ang), 0, cos(ang))
	var mat := leaf()
	var segs := 15
	var p := o
	var e := el
	var spine := PackedVector3Array([p])
	var dirs := [fwd * cos(e) + Vector3.UP * sin(e)]
	for s in segs:
		var d := fwd * cos(e) + Vector3.UP * sin(e)
		p += d * (length / segs)
		e -= 1.55 / segs
		spine.append(p)
		dirs.append(d)
	var rr := PackedFloat32Array()
	for s in segs + 1:
		rr.append(lerpf(0.022, 0.004, float(s) / segs))
	mb.tube(spine, rr, mat, Color(0.45, 0.55, 0.24, 0.25), 4)
	for s in range(1, segs + 1):
		var t := float(s) / segs
		var l := length * 0.30 * sin(PI * clampf(t * 0.86 + 0.12, 0, 1)) + 0.06
		var d: Vector3 = dirs[s]
		var up := side.cross(d).normalized()
		if up.y < 0:
			up = -up
		for sg: float in [-1, 1]:
			for half: float in [0.0, 0.5]:
				var b0 := spine[s] - d * (length / segs * half)
				var tip := b0 + side * sg * l * 0.82 + d * l * 0.55 - up * l * 0.38 + Vector3(0, rng.randf_range(-0.03, 0.03), 0)
				var mid := b0.lerp(tip, 0.45) + up * l * 0.07
				var w := d * 0.024
				var c0 := Color(col.darkened(rng.randf() * 0.18), 0.5 + 0.5 * t)
				mb.quad(b0 - w * 0.4, b0 + w * 0.4, mid + w, mid - w, up, mat, c0)
				mb.tri(mid - w, mid + w, tip, up, mat, c0)


static func card(mb: MeshBatch, p: Vector3, out: Vector3, s: float, col: Color, rng: RandomNumberGenerator, sway := 0.7) -> void:
	var n := (out + Vector3(rng.randf_range(-0.7, 0.7), rng.randf_range(-0.3, 0.8), rng.randf_range(-0.7, 0.7))).normalized()
	var a := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized().rotated(n, rng.randf() * TAU)
	var b := n.cross(a) * s
	a *= s
	mb.quad(p - a - b, p + a - b, p + a + b, p - a + b, out.normalized(), leaf(true), Color(col, sway), PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]))


static func clump(mb: MeshBatch, o: Vector3, r: Vector3, n: int, s: float, col: Color, rng: RandomNumberGenerator) -> void:
	for k in n:
		var t := 1.0 - 2.0 * (k + 0.5) / n
		var a := k * 2.39996
		var q := sqrt(maxf(0.0, 1.0 - t * t))
		var d := Vector3(cos(a) * q, t, sin(a) * q)
		var f := rng.randf_range(0.62, 1.0)
		var shade := lerpf(0.55, 1.12, clampf(t * 0.5 + 0.5, 0, 1)) * lerpf(0.7, 1.0, f)
		card(mb, o + d * r * f, d + Vector3.UP * 0.35, s * rng.randf_range(0.8, 1.2), Color(col.r * shade, col.g * shade, col.b * shade), rng)


static func tree(leafs: MeshBatch, mb: MeshBatch, xf: Transform3D, rng: RandomNumberGenerator, tronco: Material, big := 1.0) -> void:
	var h := rng.randf_range(2.1, 2.7) * big
	var top := xf * Vector3(rng.randf_range(-0.25, 0.25), h, rng.randf_range(-0.25, 0.25))
	mb.tube(PackedVector3Array([xf.origin, xf.origin.lerp(top, 0.5) + Vector3(0.08, 0, 0.05), top]), PackedFloat32Array([0.2 * big, 0.14 * big, 0.10 * big]), tronco, Color.WHITE, 10)
	var flor := rng.randf() < 0.35
	var base := (Color("#d2a43c") if rng.seed % 3 else Color("#c98f9c")) if flor else Color("#4e8c38").lerp(Color("#7fa53e"), rng.randf() * 0.6)
	for k in 6:
		var a := k * TAU / 6.0 + rng.randf() * 0.5
		var e := top + Vector3(cos(a) * 1.05, rng.randf_range(0.35, 1.1), sin(a) * 1.05) * big * (0.35 if k == 5 else 1.0) + (Vector3(0, 0.9 * big, 0) if k == 5 else Vector3.ZERO)
		mb.tube(PackedVector3Array([top - Vector3(0, 0.15, 0), top.lerp(e, 0.6) + Vector3(0, 0.1, 0), e]), PackedFloat32Array([0.07 * big, 0.045 * big, 0.02 * big]), tronco, Color.WHITE, 6)
		clump(leafs, e, Vector3(0.95, 0.70, 0.95) * big * rng.randf_range(0.85, 1.1), 85, 0.36 * big, base.lightened(rng.randf() * 0.1), rng)


static func shrub(leafs: MeshBatch, xf: Transform3D, rng: RandomNumberGenerator, r: Vector3) -> void:
	var col := Color("#3f7f38").lerp(Color("#7a9f3a"), rng.randf() * 0.7)
	clump(leafs, xf * Vector3(0, r.y * 0.7, 0), r, 90, 0.2, col, rng)
	if rng.randf() < 0.5:
		var fl: Color = [Color("#f2487a"), Color("#ffb02e"), Color("#fff0e0")][rng.randi() % 3]
		clump(leafs, xf * Vector3(0, r.y * 0.75, 0), r * 1.03, 16, 0.10, fl, rng)


static func hedge(leafs: MeshBatch, a: Vector3, b: Vector3, h: float, depth: float, rng: RandomNumberGenerator) -> void:
	var len_ := a.distance_to(b)
	var d := (b - a) / len_
	var side := d.cross(Vector3.UP)
	var n := int(len_ * h * 30.0)
	for k in n:
		var y := h * sqrt(rng.randf())
		var o := side * rng.randf_range(-1, 1) * depth * 0.5
		var col := Color("#35702f").lerp(Color("#6f9a3a"), rng.randf()).darkened(0.35 * (1.0 - y / h))
		card(leafs, a + d * rng.randf() * len_ + o + Vector3.UP * y, o.normalized() + Vector3.UP * 0.5, 0.19, col, rng, 0.35)


static func ivy(leafs: MeshBatch, a: Vector3, b: Vector3, inward: Vector3, top: float, rng: RandomNumberGenerator) -> void:
	## Trepadeira que desce do alto do muro, com comprimento irregular.
	var len_ := a.distance_to(b)
	var d := (b - a) / len_
	for k in int(len_ * 34.0):
		var u := rng.randf() * len_
		var drop := (0.5 + 0.5 * sin(u * 1.3 + a.x) * sin(u * 0.53 + 2.0)) * 2.4 + 0.25
		var y := top - drop * pow(rng.randf(), 1.5)
		card(leafs, a + d * u + Vector3.UP * y + inward * rng.randf_range(0.03, 0.13), inward + Vector3.UP * 0.4, 0.15, Color("#3a7a34").lerp(Color("#7fa846"), rng.randf()), rng, 0.25)


static func grass(area: Array[Rect2], density: float, lado := 4.5) -> Array[MultiMeshInstance3D]:
	## Tufos de grama rente, só perto da câmera, em canteiros de `lado` metros. Cada canteiro vem duas vezes:
	## folhas dobradas para perto e folhas de um lance só (metade dos triângulos) para longe (meta "longe").
	var mb := MeshBatch.new()
	var longe := MeshBatch.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	for k in 7:
		var b := Basis(Vector3.UP, k * 0.9 + rng.randf()) * Basis(Vector3.RIGHT, rng.randf_range(0.1, 0.55))
		var pe := Transform3D(b, Vector3(rng.randf_range(-0.05, 0.05), 0, rng.randf_range(-0.05, 0.05)))
		var alto := rng.randf_range(0.05, 0.085)
		var cai := rng.randf_range(0.4, 1.1)
		blade(mb, pe, alto, 0.009, cai, Color(1, 1, 1), 2, 0.12, 0.1)
		blade(longe, pe, alto, 0.014, cai, Color(1, 1, 1), 2, 0.12, 0.1, true)
	var pts: Array = []
	for r: Rect2 in area:
		for k in int(r.get_area() * density):
			pts.append(Vector3(rng.randf_range(r.position.x, r.end.x), 0.0, rng.randf_range(r.position.y, r.end.y)))
	var malhas := [mb.commit(), longe.commit()]
	var por_canto := {}
	for p: Vector3 in pts:
		var t := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.25)), p)
		var c := Color(Color("#54822f").lerp(Color("#8fae48"), rng.randf()), 1.0)
		var canto := Vector2i(floori(p.x / lado), floori(p.z / lado))
		if not por_canto.has(canto):
			por_canto[canto] = []
		por_canto[canto].append([t, c, hash(p)])
	var out: Array[MultiMeshInstance3D] = []
	for canto: Vector2i in por_canto:
		var l: Array = por_canto[canto]
		l.sort_custom(func(a: Array, b: Array) -> bool: return a[2] < b[2])      # embaralha: com menos tufos, ralo por igual
		for k in 2:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = malhas[k]
			mm.instance_count = l.size()
			for i in l.size():
				mm.set_instance_transform(i, l[i][0])
				mm.set_instance_color(i, l[i][1])
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.set_meta("longe", k == 1)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			out.append(mi)
	return out


## Jiboia: ramos que caem da prateleira com folhas em coração alternadas.
static func trail(mb: MeshBatch, xf: Transform3D, rng: RandomNumberGenerator) -> void:
	for k in 6:
		var a := rng.randf_range(-1.2, 1.2)
		var l := rng.randf_range(0.30, 0.75)
		var pts := PackedVector3Array()
		var rr := PackedFloat32Array()
		for i in 9:
			var t := i / 8.0
			pts.append(xf * Vector3(sin(a) * (0.06 + 0.07 * minf(t * 3.0, 1.0)) + 0.02 * sin(t * 7.0 + k), 0.05 * sin(minf(t * 3.0, 1.0) * PI) - l * t * t, cos(a) * 0.09 * minf(t * 3.0, 1.0)))
			rr.append(0.0025)
		mb.tube(pts, rr, leaf(), Color(0.36, 0.48, 0.20, 0.0), 4)
		for i in range(1, 9):
			var b := Basis(Vector3.UP, a + (1.1 if i % 2 else -1.1) + rng.randf_range(-0.4, 0.4)) * Basis(Vector3.RIGHT, rng.randf_range(1.5, 2.2))
			blade(mb, Transform3D(xf.basis * b, pts[i]), rng.randf_range(0.055, 0.085), 0.062, 0.6, Color("#3f7f3a").lerp(Color("#9db85a"), rng.randf() * 0.7), 4, 0.1, 0.2)
	tuft(mb, xf, rng, 8, 0.13, Color("#4d8a3c"))
