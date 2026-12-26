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


## Quadrilátero virado para o lado de `want` (inverte a ordem se preciso).
static func _fq(b: Build, p: Array, want: Vector3) -> void:
	if ((p[2] as Vector3) - (p[0] as Vector3)).cross((p[1] as Vector3) - (p[0] as Vector3)).dot(want) < 0.0:
		b.quad(p[3], p[2], p[1], p[0])
	else:
		b.quad(p[0], p[1], p[2], p[3])


## Furo de porca-garra: hexágono escuro deitado na superfície (normal nn).
static func _hole(b: Build, o: Vector3, right: Vector3, up: Vector3, r := 0.012) -> void:
	for k in 6:
		var a0 := TAU * k / 6.0
		var a1 := TAU * (k - 1) / 6.0
		b.tri(o, o + (right * cos(a0) + up * sin(a0)) * r, o + (right * cos(a1) + up * sin(a1)) * r)


## Volume (tronco de pirâmide de compensado revestido) preso à parede: faces com o mesmo granulado dos painéis,
## quinas arredondadas, furos de agarra e parafusos na aba. Registra a saliência para at().
func volume(b: Build, x: float, s: float, hw: float, hh: float, d: float, c: Color, flat := 0.3) -> void:
	var k := [[-1.0, -1.0], [-1.0, 1.0], [1.0, 1.0], [1.0, -1.0]]
	var lo: Array = []
	var hi: Array = []
	var fl: Array = []
	for q: Array in k:
		var t := plane(x + float(q[0]) * hw, s + float(q[1]) * hh)
		lo.append(t.origin + t.basis.z * 0.016)
		fl.append(plane(x + float(q[0]) * (hw + 0.035), s + float(q[1]) * (hh + 0.035)).origin + t.basis.z * 0.004)
		var t2 := plane(x + float(q[0]) * hw * flat, s + float(q[1]) * hh * flat)
		hi.append(t2.origin + t2.basis.z * d)
	var pc := plane(x, s)
	var n := pc.basis.z
	b.color(c, 0.92).mat("concreto")
	b.quad(hi[0], hi[1], hi[2], hi[3])
	for i in 4:
		var j := (i + 1) % 4
		b.color(c.darkened(0.04 + 0.05 * i), 0.92).mat("concreto")
		var want: Vector3 = ((lo[i] as Vector3) + (lo[j] as Vector3)) * 0.5 - pc.origin + n * 0.5
		_fq(b, [lo[i], lo[j], hi[j], hi[i]], want)
		# aba de fixação encostada na parede
		b.color(c.darkened(0.22), 0.8).mat("pintura")
		_fq(b, [fl[i], fl[j], lo[j], lo[i]], n)
		# furos de agarra espalhados na face
		b.color(Color("#15171c"), 0.9).mat("ferro")
		var fa: Vector3 = (lo[i] as Vector3).lerp(hi[i], 0.5)
		var fb: Vector3 = (lo[j] as Vector3).lerp(hi[j], 0.5)
		var fn := ((hi[i] as Vector3) - (lo[i] as Vector3)).cross((lo[j] as Vector3) - (lo[i] as Vector3)).normalized()
		if fn.dot(want) < 0.0:
			fn = -fn
		var fr := (fb - fa).normalized()
		for u: float in [0.3, 0.7]:
			for v: float in [0.3, 0.7]:
				var o: Vector3 = (lo[i] as Vector3).lerp(lo[j], u).lerp((hi[i] as Vector3).lerp(hi[j], u), v) + fn * 0.002
				_hole(b, o, fr, fn.cross(fr), 0.011)
	# quinas arredondadas (friso de resina) e parafusos na aba
	b.color(c.darkened(0.12), 0.85).mat("plastico")
	for i in 4:
		b.piping([lo[i], hi[i]], 0.009)
		b.piping([hi[i], hi[(i + 1) % 4]], 0.008)
	for i in 4:
		var j := (i + 1) % 4
		for u: float in [0.08, 0.5, 0.92]:
			b.bolt(((fl[i] as Vector3).lerp(fl[j], u) + (lo[i] as Vector3).lerp(lo[j], u)) * 0.5 + n * 0.004, n, 0.009)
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
	n.color(Color("#15171c"), 0.9).mat("ferro")
	var cols := int((x1 - x0) / 1.5)
	for i in pts.size() - 1:
		var L := ss[i + 1] - ss[i]
		var rows := maxi(1, int(roundf(L / 1.5)))
		var P := func(x: float, s: float) -> Vector3:
			var u := (s - ss[i]) / L
			var q := pts[i].lerp(pts[i + 1], u)
			return base + Vector3(x, q.x, q.y)
		var up := (P.call(x0, ss[i + 1]) - P.call(x0, ss[i]) as Vector3).normalized()
		var nn := Vector3.RIGHT.cross(up).normalized()
		for r in rows:
			var s0 := ss[i] + L * r / rows + 0.001
			var s1 := ss[i] + L * (r + 1) / rows - 0.001
			for c in cols:
				var xa := lerpf(x0, x1, c / float(cols))
				var xb := lerpf(x0, x1, (c + 1) / float(cols))
				var g := 0.009          # meia junta entre painéis
				var bv := 0.012         # bisel da borda do painel
				var pc: Color = c1 if (r + c + i) % 5 != 0 else c2
				pc = pc.darkened(0.035 * ((r * 3 + c * 5 + i) % 3))
				# face granulada (revestimento de resina com areia) e bisel até a junta
				b.color(pc, 0.94).mat("concreto")
				var f := [P.call(xa + g + bv, s0 + g + bv), P.call(xa + g + bv, s1 - g - bv), P.call(xb - g - bv, s1 - g - bv), P.call(xb - g - bv, s0 + g + bv)]
				var o := [P.call(xa + g, s0 + g) - nn * 0.012, P.call(xa + g, s1 - g) - nn * 0.012, P.call(xb - g, s1 - g) - nn * 0.012, P.call(xb - g, s0 + g) - nn * 0.012]
				b.quad(f[0], f[1], f[2], f[3])
				b.color(pc.darkened(0.3), 0.8).mat("madeira")
				for e in 4:
					var e2 := (e + 1) % 4
					_fq(b, [o[e], o[e2], f[e2], f[e]], nn)
				# parafusos de fixação nos cantos e no meio dos lados
				for q: Array in [[0.07, 0.07], [0.07, 0.93], [0.93, 0.93], [0.93, 0.07], [0.5, 0.05], [0.5, 0.95]]:
					b.bolt(P.call(lerpf(xa, xb, float(q[0])), lerpf(s0, s1, float(q[1]))) + nn * 0.001, nn, 0.008)
				# malha de furos com porca-garra
				for iy in 5:
					for ix in 5:
						_hole(n, P.call(lerpf(xa, xb, (ix + 0.5) / 5.0), lerpf(s0, s1, (iy + 0.5) / 5.0)) + nn * 0.002, Vector3.RIGHT, up, 0.012)
		# fundo das juntas, laterais em chapa e montantes de borda
		var a := pts[i]
		var d := pts[i + 1]
		b.color(Color("#1d2028"), 0.85).mat("madeira")
		b.quad(base + Vector3(x0, a.x, a.y - 0.03), base + Vector3(x1, a.x, a.y - 0.03), base + Vector3(x1, d.x, d.y - 0.03), base + Vector3(x0, d.x, d.y - 0.03))
		for x: float in [x0, x1]:
			b.color(Color("#2a2f3a"), 0.6).mat("metal_pintado")
			_fq(b, [base + Vector3(x, a.x, a.y), base + Vector3(x, d.x, d.y), base + Vector3(x, d.x, -thick), base + Vector3(x, a.x, -thick)], Vector3(signf(x - (x0 + x1) * 0.5), 0, 0))
			_fq(b, [base + Vector3(x, a.x, a.y), base + Vector3(x, d.x, d.y), base + Vector3(x, d.x, -thick), base + Vector3(x, a.x, -thick)], Vector3(-signf(x - (x0 + x1) * 0.5), 0, 0))
			# cantoneira de acabamento na quina da frente, com rebites
			b.color(Color("#8b93a6"), 0.4).mat("galvanizado")
			var e0 := base + Vector3(x, a.x, a.y) + nn * 0.004
			var e1 := base + Vector3(x, d.x, d.y) + nn * 0.004
			b.beam(e0, e1, 0.05, 0.012, nn)
			var m := maxi(2, int(L / 0.6))
			for k in m:
				b.rivet(e0.lerp(e1, (k + 0.5) / m) + nn * 0.007, nn, 0.006)
	var t := pts[-1]
	# testeira do topo: chapa pintada com friso e parafusos
	b.color(accent, 0.6).mat("metal_pintado")
	var tc := base + Vector3((x0 + x1) * 0.5, t.x + 0.35, (t.y - thick) * 0.5)
	var tz := t.y + thick + 0.3
	b.box(tc, Vector3(x1 - x0 + 0.3, 0.7, tz))
	b.color(accent.darkened(0.35), 0.5).mat("metal_pintado")
	b.box(tc + Vector3(0, -0.37, 0), Vector3(x1 - x0 + 0.36, 0.05, tz + 0.06))
	b.box(tc + Vector3(0, 0.37, 0), Vector3(x1 - x0 + 0.36, 0.05, tz + 0.06))
	var nb := maxi(4, int((x1 - x0) / 0.75))
	for k in nb + 1:
		for y: float in [-0.26, 0.26]:
			b.bolt(tc + Vector3(lerpf(x0 + 0.1, x1 - 0.1, k / float(nb)) - (x0 + x1) * 0.5, y, tz * 0.5 + 0.001), Vector3.BACK, 0.011)
	w.add_child(b.node())
	w.add_child(n.node(null, false))


## Agarra de resina: 0 agarrão, 1 abaulada, 2 reglete, 3 pinça, 4 padrão da velocidade, 5 apoio de pé.
## Cada uma tem corpo, relevo da pega, saia que encosta na parede e parafuso allen num rebaixo.
func hold(b: Build, x: float, s: float, kind: int, c: Color, rot := 0.0, k := 1.0) -> void:
	var t := at(x, s)
	b.at(Transform3D(t.basis * Basis(Vector3.BACK, rot), t.origin))
	var dk := c.darkened(0.42)
	var bz := 0.05
	b.color(c, 0.88).mat("plastico")
	match kind:
		0:
			# agarrão: corpo cheio, lábio saliente em cima, bolso fundo atrás do lábio e duas orelhas
			b.ball(Vector3(0, -0.035, 0.02) * k, 0.115 * k, 16, Vector3(1.3, 0.82, 0.62))
			b.ball(Vector3(0, 0.03, 0.082) * k, 0.052 * k, 12, Vector3(2.0, 0.5, 0.62))
			b.ball(Vector3(-0.115, 0.0, 0.05) * k, 0.045 * k, 10, Vector3(0.75, 1.15, 0.85))
			b.ball(Vector3(0.115, 0.0, 0.05) * k, 0.045 * k, 10, Vector3(0.75, 1.15, 0.85))
			b.color(dk, 0.95).mat("plastico")
			b.ball(Vector3(0, 0.062, 0.05) * k, 0.05 * k, 10, Vector3(1.7, 0.32, 0.6))
			bz = 0.088
		1:
			# abaulada: três domos fundidos, sem borda para fechar a mão
			b.ball(Vector3(0, -0.02, -0.03) * k, 0.17 * k, 18, Vector3(1.15, 0.9, 0.72))
			b.ball(Vector3(0.075, 0.035, -0.01) * k, 0.11 * k, 14, Vector3(1.1, 0.8, 0.72))
			b.ball(Vector3(-0.095, -0.05, -0.015) * k, 0.09 * k, 12, Vector3(1.2, 0.8, 0.7))
			b.color(c.lightened(0.16), 0.98).mat("plastico")
			b.ball(Vector3(0.02, 0.07, 0.005) * k, 0.085 * k, 12, Vector3(1.4, 0.5, 0.62))
			bz = 0.09
		2:
			# reglete: lente baixa com uma aresta fina em cima
			b.ball(Vector3(0, -0.018, 0.0) * k, 0.1 * k, 14, Vector3(1.05, 0.5, 0.4))
			b.rbox(Vector3(0, 0.016, 0.03) * k, Vector3(0.17, 0.024, 0.034) * k, 0.009 * k)
			b.rbox(Vector3(0, -0.006, 0.018) * k, Vector3(0.19, 0.03, 0.03) * k, 0.012 * k)
			b.color(dk, 0.95).mat("plastico")
			b.rbox(Vector3(0, 0.03, 0.012) * k, Vector3(0.15, 0.008, 0.02) * k, 0.003 * k)
			bz = 0.04
		3:
			# pinça: nervura em pé com cintura e duas cabeças
			b.ball(Vector3(0, 0, 0.012) * k, 0.09 * k, 12, Vector3(0.9, 1.8, 0.35))
			b.ball(Vector3(0, 0, 0.045) * k, 0.07 * k, 12, Vector3(0.55, 1.85, 0.95))
			b.ball(Vector3(0, 0.095, 0.05) * k, 0.05 * k, 10, Vector3(0.9, 0.9, 0.95))
			b.ball(Vector3(0, -0.095, 0.05) * k, 0.05 * k, 10, Vector3(0.9, 0.9, 0.95))
			bz = 0.108
		4:
			# agarra padrão da via de velocidade: corpo largo em gota com a pega funda num dos lados
			b.ball(Vector3(0, 0, 0.02) * k, 0.15 * k, 16, Vector3(1.25, 0.85, 0.42))
			b.ball(Vector3(0.10, 0.07, 0.035) * k, 0.085 * k, 12, Vector3(1.2, 0.7, 0.6))
			b.ball(Vector3(-0.11, 0.05, 0.03) * k, 0.07 * k, 12, Vector3(1.0, 0.8, 0.6))
			b.ball(Vector3(0, -0.07, 0.03) * k, 0.07 * k, 12, Vector3(1.6, 0.6, 0.55))
			b.color(dk, 0.95).mat("plastico")
			b.ball(Vector3(0.0, 0.095, 0.03) * k, 0.05 * k, 10, Vector3(1.6, 0.3, 0.5))
			bz = 0.08
		5:
			# apoio de pé padrão: botão pequeno
			b.ball(Vector3(0, 0, 0.012) * k, 0.045 * k, 10, Vector3(1.2, 0.9, 0.7))
			bz = 0.04
	# rebaixo e parafuso allen
	b.color(dk.darkened(0.3), 0.9).mat("plastico")
	b.cyl(Vector3(0, -0.02, bz - 0.012) * k, Vector3(0, -0.02, bz + 0.001) * k, 0.02 * k, 10)
	b.bolt(Vector3(0, -0.02, bz + 0.001) * k, Vector3.BACK, 0.009 * k)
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
