class_name ClimbWall
extends RefCounted
## Muro de escalada: perfil por trechos [comprimento, inclinação em graus] (positivo = negativo de escalada,
## a parede avança sobre o escalador), painéis com furos, agarras e corda.

var pts: Array[Vector2] = []       # (altura, avanço) em cada quebra
var ss: Array[float] = []          # comprimento acumulado
var base := Vector3.ZERO
var top := 0.0
var vols: Array = []               # volumes: [x, s, meia largura, meia altura, saliência, fração do topo plano]


func _init(prof: Array, p_base := Vector3.ZERO) -> void:
	base = p_base
	var p := Vector2.ZERO
	var s := 0.0
	pts.append(p)
	ss.append(0.0)
	for q: Array in prof:
		var a := deg_to_rad(float(q[1]))
		p += Vector2(cos(a), sin(a)) * float(q[0])
		s += float(q[0])
		pts.append(p)
		ss.append(s)
	top = s


## Ponto da parede: x para a direita de quem escala, y sobe pela parede, z sai dela. Os volumes empurram o ponto
## para fora (agarras e escaladores seguem a superfície deles).
func at(x: float, s: float) -> Transform3D:
	var t := plane(x, s)
	var out := 0.0
	for v: Array in vols:
		var u := maxf(absf(x - float(v[0])) / float(v[2]), absf(s - float(v[1])) / float(v[3]))
		if u < 1.0:
			out = maxf(out, float(v[4]) * minf(1.0, (1.0 - u) / (1.0 - float(v[5]))))
	if out > 0.0:
		t.origin += t.basis.z * out
	return t


## Volume (tronco de pirâmide de compensado) preso à parede. Registra a saliência para at().
func volume(b: Build, x: float, s: float, hw: float, hh: float, d: float, c: Color, flat := 0.3) -> void:
	var k := [[-1.0, -1.0], [-1.0, 1.0], [1.0, 1.0], [1.0, -1.0]]
	var lo: Array = []
	var hi: Array = []
	for q: Array in k:
		var t := plane(x + float(q[0]) * hw, s + float(q[1]) * hh)
		lo.append(t.origin + t.basis.z * 0.003)
		var t2 := plane(x + float(q[0]) * hw * flat, s + float(q[1]) * hh * flat)
		hi.append(t2.origin + t2.basis.z * d)
	var n := plane(x, s).basis.z
	b.color(c, 0.9)
	b.quad(hi[0], hi[1], hi[2], hi[3])
	for i in 4:
		var j := (i + 1) % 4
		b.color(c.darkened(0.05 + 0.05 * i), 0.9)
		var want: Vector3 = ((lo[i] as Vector3) + (lo[j] as Vector3)) * 0.5 - plane(x, s).origin + n * 0.5
		var pts := [lo[i], lo[j], hi[j], hi[i]]
		if ((pts[2] as Vector3) - (pts[0] as Vector3)).cross((pts[1] as Vector3) - (pts[0] as Vector3)).dot(want) < 0.0:
			pts.reverse()
		b.quad(pts[0], pts[1], pts[2], pts[3])
	# parafusos nos cantos
	b.color(Color("#c8ccd4"), 0.3)
	for q: Array in k:
		var t := at(x + float(q[0]) * hw * 0.86, s + float(q[1]) * hh * 0.86)
		b.cyl(t.origin, t.origin + t.basis.z * 0.012, 0.014, 6)
	vols.append([x, s, hw, hh, d, flat])


## Ponto da parede lisa, sem os volumes.
func plane(x: float, s: float) -> Transform3D:
	var i := 0
	while i < ss.size() - 2 and s > ss[i + 1]:
		i += 1
	var a := pts[i]
	var b := pts[i + 1]
	var u := (s - ss[i]) / (ss[i + 1] - ss[i])
	var q := a.lerp(b, u)
	var up := Vector3(0, b.x - a.x, b.y - a.y).normalized()
	# quina suave entre dois trechos
	if i > 0 and s - ss[i] < 0.5:
		var c := pts[i - 1]
		up = Vector3(0, a.x - c.x, a.y - c.y).normalized().lerp(up, 0.5 + (s - ss[i])).normalized()
	elif i < ss.size() - 2 and ss[i + 1] - s < 0.5:
		var c := pts[i + 2]
		up = Vector3(0, c.x - b.x, c.y - b.y).normalized().lerp(up, 0.5 + (ss[i + 1] - s)).normalized()
	var n := Vector3.RIGHT.cross(up).normalized()
	return Transform3D(Basis(up.cross(n), up, n), base + Vector3(x, q.x, q.y))


func build(w: Node3D, x0: float, x1: float, c1: Color, c2: Color, thick := 1.2, accent := Color("#ff5a4e")) -> void:
	var b := Build.new()
	var n := Build.new()
	n.color(Color("#1c1f26"), 0.8)
	var cols := int((x1 - x0) / 1.5)
	for i in pts.size() - 1:
		var L := ss[i + 1] - ss[i]
		var rows := maxi(1, int(roundf(L / 1.5)))
		for r in rows:
			var s0 := ss[i] + L * r / rows + 0.001
			var s1 := ss[i] + L * (r + 1) / rows - 0.001
			for c in cols:
				var xa := lerpf(x0, x1, c / float(cols))
				var xb := lerpf(x0, x1, (c + 1) / float(cols))
				var g := 0.008
				b.color(c1 if (r + c + i) % 5 != 0 else c2, 0.86)
				var P := func(x: float, s: float) -> Vector3:
					var u := (s - ss[i]) / L
					var q := pts[i].lerp(pts[i + 1], u)
					return base + Vector3(x, q.x, q.y)
				b.quad(P.call(xa + g, s0 + g), P.call(xa + g, s1 - g), P.call(xb - g, s1 - g), P.call(xb - g, s0 + g))
				var up := (P.call(xa, s1) - P.call(xa, s0) as Vector3).normalized()
				var nn := Vector3.RIGHT.cross(up).normalized()
				for iy in 5:
					for ix in 5:
						var o: Vector3 = P.call(lerpf(xa, xb, (ix + 0.5) / 5.0), lerpf(s0, s1, (iy + 0.5) / 5.0)) + nn * 0.002
						var e := 0.011
						n.quad(o + Vector3(-e, 0, 0) - up * e, o + Vector3(-e, 0, 0) + up * e, o + Vector3(e, 0, 0) + up * e, o + Vector3(e, 0, 0) - up * e)
		# fundo e laterais
		var a := pts[i]
		var d := pts[i + 1]
		b.color(Color("#2a2f3a"), 0.8)
		for x: float in [x0, x1]:
			b.quad(base + Vector3(x, a.x, a.y), base + Vector3(x, d.x, d.y), base + Vector3(x, d.x, -thick), base + Vector3(x, a.x, -thick))
		b.quad(base + Vector3(x0, a.x, a.y - 0.03), base + Vector3(x1, a.x, a.y - 0.03), base + Vector3(x1, d.x, d.y - 0.03), base + Vector3(x0, d.x, d.y - 0.03))
	var t := pts[-1]
	b.color(accent, 0.6)
	b.box(base + Vector3((x0 + x1) * 0.5, t.x + 0.35, (t.y - thick) * 0.5), Vector3(x1 - x0 + 0.3, 0.7, t.y + thick + 0.3))
	w.add_child(b.node())
	w.add_child(n.node(null, false))


## Agarra: 0 agarrão, 1 abaulada, 2 reglete, 3 pinça.
func hold(b: Build, x: float, s: float, kind: int, c: Color, rot := 0.0, k := 1.0) -> void:
	var t := at(x, s)
	b.at(Transform3D(t.basis * Basis(Vector3.BACK, rot), t.origin))
	b.color(c, 0.8)
	match kind:
		0:
			b.ball(Vector3(0, -0.02, 0.03) * k, 0.10 * k, 12, Vector3(1.25, 0.75, 0.75))
			b.ball(Vector3(0, 0.015, 0.075) * k, 0.055 * k, 10, Vector3(1.7, 0.6, 0.6))
		1:
			b.ball(Vector3(0, -0.02, -0.02) * k, 0.17 * k, 16, Vector3(1.15, 0.9, 0.75))
		2:
			b.box(Vector3(0, -0.012, 0.02) * k, Vector3(0.17, 0.035, 0.045) * k)
			b.box(Vector3(0, 0.004, 0.036) * k, Vector3(0.15, 0.02, 0.02) * k)
		3:
			b.ball(Vector3(0, 0, 0.035) * k, 0.075 * k, 10, Vector3(0.62, 1.7, 0.9))
		4:
			# agarra padrão da via de velocidade: corpo largo em gota com a pega funda num dos lados
			b.ball(Vector3(0, 0, 0.02) * k, 0.15 * k, 14, Vector3(1.25, 0.85, 0.42))
			b.ball(Vector3(0.10, 0.07, 0.035) * k, 0.085 * k, 10, Vector3(1.2, 0.7, 0.6))
			b.ball(Vector3(-0.11, 0.05, 0.03) * k, 0.07 * k, 10, Vector3(1.0, 0.8, 0.6))
			b.ball(Vector3(0, -0.07, 0.03) * k, 0.07 * k, 10, Vector3(1.6, 0.6, 0.55))
		5:
			# apoio de pé padrão: botão pequeno
			b.ball(Vector3(0, 0, 0.012) * k, 0.045 * k, 10, Vector3(1.2, 0.9, 0.7))
	b.color(Color("#c8ccd4"), 0.3)
	b.cyl(Vector3(0, -0.02, 0.05) * k, Vector3(0, -0.02, 0.098) * k, 0.011, 7)
	b.at(Transform3D.IDENTITY)


## Corda reta entre dois pontos (um cilindro esticado).
static func rope(w: Node3D, c := Color("#ffc83d")) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 0.011
	cy.bottom_radius = 0.011
	cy.height = 1.0
	cy.radial_segments = 6
	cy.rings = 0
	m.mesh = cy
	var mt := StandardMaterial3D.new()
	mt.albedo_color = c
	mt.roughness = 0.8
	m.material_override = mt
	w.add_child(m)
	return m


static func span(m: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	var L := d.length()
	if L < 0.01:
		return
	var y := d / L
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	m.global_transform = Transform3D(Basis(x, y * L, x.cross(y)), (a + b) * 0.5)
