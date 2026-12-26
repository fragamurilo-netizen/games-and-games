extends RefCounted
## Acessórios de tecido medidos pela copa de cada atleta. O molde fica
## no espaço do osso da cabeça e acompanha o olhar sem deformar a aba.

const Bn = preload("res://scripts/athlete/bones.gd")


## Um forro e duas voltas de tecido. A barra recua nas orelhas e desce
## na nuca. A segunda volta cruza a primeira ou fecha no nó lateral.
static func turban(a: Athlete, style: int, c: Color, accent: Color) -> Node3D:
	var b := Build.new()
	var hd: Vector3 = a.gp[Bn.CABECA]
	var top := a.height() - hd.y
	var crown: Vector3 = a.body.L.get("copa", Vector3(top * 0.51, top * 0.53, 0.0))
	var r := crown.x * 0.973
	var o := Vector3(0.0, crown.y, crown.z)
	b.at(Transform3D(Basis.IDENTITY, o))
	var trim := c.lerp(accent, 0.23) if style != 2 else accent
	_fold(b, r, style, 0, c.darkened(0.12), trim)
	_fold(b, r, style, 1, c, trim)
	_fold(b, r, style, 2, c, trim)
	if style == 3 or style == 4:
		# Cabelo recolhido no alto ou dobra torcida junto à têmpora.
		var high := style == 3
		var pos := Vector3(0, 1.16, -0.20) if high else Vector3(-0.68, 0.39, 1.064)
		var frame := Basis(Vector3.RIGHT, -0.24) if high else Basis(Vector3.UP, -0.67) * Basis(Vector3.BACK, -0.65)
		b.at(Transform3D(frame, o + pos * r))
		var k := r * (0.37 if high else 0.155)
		b.color(c.darkened(0.06), 0.9).mat("tecido")
		b.ball(Vector3.ZERO, k, 20, Vector3(1.0, 0.94, 1.0) if high else Vector3(1.11, 1.45, 0.78))
		for i in 3:
			var y := (i - 1) * k * 0.41
			var ring := Vector3(0.20, 1.0, -0.25 * i).normalized()
			b.color(c.lightened(0.026 * (i + 1)), 0.87).mat("tecido")
			b.ring(ring * y, k * (0.94 - 0.065 * absf(i - 1)), k * 0.11, ring, 20, 5)
	return a.attach(Bn.CABECA, b.node())


static func _fold(b: Build, r: float, style: int, layer: int, c: Color, trim: Color) -> void:
	var steps := 44 if Gfx.at(Gfx.ALTA) else 30
	var rows := 19 if layer == 0 else 14
	var pos := PackedVector3Array()
	var norm := PackedVector3Array()
	for i in rows + 1:
		var v := float(i) / rows
		for j in steps:
			var a := TAU * j / steps
			var front := cos(a)
			var side := sin(a)
			var base := 0.052 - 0.19 * (1.0 - front) - 0.49 * smoothstep(0.0, 1.0, -front)
			var latitude := lerpf(base, PI * 0.5, v)
			var height := 1.16 if style != 3 else 1.24
			var bulge := 0.012 * sin(12.0 * a + 4.1 * latitude) * v
			if layer > 0:
				var cross := side if style != 4 else sin(a + 0.63)
				var incline := 0.31 if style != 2 else 0.046
				var left := 1.0 if layer == 1 else -1.0
				var slope := incline * cross * left
				var band := 0.65 if style != 2 else 0.41
				var width := band + 0.11 * front + (0.28 if style == 3 else 0.0)
				if style == 4:
					width *= 0.46 + 0.54 * smoothstep(0.0, 0.80, absf(cross))
				var start := base + 0.076 + slope + 0.047 * left
				if style == 2:
					start = base + (0.25 if layer == 1 else -0.035) + slope
				else:
					start = maxf(base - 0.054, start)
				latitude = start + width * v
				# A borda volta para dentro do forro. A luz percorre as
				# dobras de alturas diferentes em vez de faixas pintadas.
				var pleat := (3.22 if style == 3 else 2.66) * v + 0.093 * sin(3.0 * a + left + v * 6.1)
				bulge = 0.029 + 0.038 * (layer - 1) + 0.030 * sin(PI * v)
				bulge += 0.024 * sin(pleat * TAU) + 0.009 * sin(pleat * TAU * 2.0)
				bulge -= 0.076 * (1.0 - smoothstep(0.0, 0.086, minf(v, 1.0 - v)))
			var h := cos(latitude)
			var fit := 0.91 + 0.09 * smoothstep(0.0, 0.74, latitude)
			# Barra interna rente à pele, inclusive na nuca e em
			# têmporas estreitas. As faixas externas cobrem a união.
			if i == 0 and layer == 0:
				fit = 0.76
			var q := Vector3(1.084 * side * h * fit, height * sin(latitude), 1.365 * front * h * fit)
			if latitude < 0.0:
				q.z += 0.24 * latitude
			pos.append(q * (r * (1.0 + bulge)))
	# As normais são a média das tangentes da dobra em ambos os eixos.
	for i in rows + 1:
		for j in steps:
			var u := pos[i * steps + (j + 1) % steps] - pos[i * steps + posmod(j - 1, steps)]
			var v := pos[mini(rows, i + 1) * steps + j] - pos[maxi(0, i - 1) * steps + j]
			norm.append(Vector3.UP if u.length_squared() < 0.00000001 else u.cross(v).normalized())
	for i in rows:
		var shade := 0.11 * (1.0 - sin(PI * (i + 0.5) / rows))
		var col := trim if layer == 2 and i == 2 and style in [2, 3] else c.darkened(shade)
		b.color(col, 0.89).mat("tecido")
		for j in steps:
			var u := i * steps + j
			var v := i * steps + (j + 1) % steps
			b._trin(pos[u], norm[u], pos[v], norm[v], pos[u + steps], norm[u + steps])
			if layer != 0 or i < rows - 1:
				b._trin(pos[v], norm[v], pos[v + steps], norm[v + steps], pos[u + steps], norm[u + steps])


## Seis gomos arredondados sobre um cós duplo. A curvatura da pala
## começa dentro do cós e termina no debrum da aba.
static func cap(b: Build, crown: Vector3, c: Color) -> void:
	var r := crown.x
	var o := Vector3(0, crown.y, crown.z)
	var profile := [[1.06,-0.085], [1.155,-0.106], [1.164,-0.089], [1.170,0.015],
		[1.163,0.036], [1.167,0.195], [1.135,0.380], [1.085,0.535], [0.973,0.708],
		[0.80,0.869], [0.606,0.985], [0.392,1.069], [0.194,1.109], [0.0,1.123]]
	for p: Array in profile:
		p[0] *= r
		p[1] *= r
	b.at(Transform3D(Basis(Vector3.RIGHT, -0.04), o))
	var scale := Vector3(0.94, 0.99, 1.2)
	b.color(c, 0.91).mat("tecido")
	b.lathe(Vector3.ZERO, profile, 48, scale)
	var thread := c.lightened(0.18)
	var edge := []
	for j in 48:
		var a := TAU * j / 48.0
		edge.append(Vector3(sin(a) * 1.166, 0.017, cos(a) * 1.166) * scale * r)
	b.color(c.darkened(0.22), 0.89).mat("tecido")
	b.tube(edge, 0.012 * r, 4, true, -1.0)
	for j in 6:
		var arc := TAU * j / 6.0
		var seam := []
		var radial := Vector3(sin(arc), 0.0, cos(arc)) * scale
		for i in range(3, profile.size()):
			var v := radial * float(profile[i][0]) + Vector3.UP * float(profile[i][1]) * scale.y
			seam.append(v)
			if i > 3 and i < profile.size() - 1 and Gfx.at(Gfx.ALTA):
				var a: Vector3 = seam[-2]
				var side := Vector3(cos(arc),0,-sin(arc))
				var n := side.cross(v - a).normalized()
				b.color(thread, 0.85).mat("tecido")
				for sign_ in [-1.0, 1.0]:
					var d := n * 0.0038 * r + side * (float(sign_) * 0.029 * r)
					b.seam([a+d, v+d], n, 0.0036, 0.00075)
		b.color(c.darkened(0.23), 0.95).mat("tecido")
		b.tube(seam, r * 0.012, 5, false, -1.0)
		var angle := arc + TAU / 12.0
		var axis := Vector3(sin(angle), 0.0, cos(angle))
		var outlet := (axis * 0.80 + Vector3.UP * 0.869) * scale * r
		var normal := ((axis * 0.61 + Vector3.UP * 0.79) / scale).normalized()
		b.color(c.darkened(0.8), 0.96).mat("tecido")
		b.ball(outlet - normal * 0.008 * r, r * 0.030, 8)
		b.color(thread, 0.89).mat("tecido")
		b.ring(outlet + normal * 0.013 * r, r * 0.033, r * 0.010, normal, 10, 4)
	b.color(c.darkened(0.18), 0.9).mat("tecido")
	b.ball(Vector3(0, r * 1.116, 0), r * 0.081, 12, Vector3(1, 0.54, 1))
	b.at(Transform3D.IDENTITY)
	_bill(b, o, r, c, thread)


static func _bill(b: Build, o: Vector3, r: float, c: Color, thread: Color) -> void:
	const STEPS := 24
	var inner := []
	var outer := []
	for j in STEPS + 1:
		var x := 2.0 * j / STEPS - 1.0
		var sq := x * x
		var z := 1.344 * sqrt(1.0 - 0.60 * sq)
		inner.append(o + Vector3(x * 0.84, -0.03 - 0.078 * sq, z) * r)
		outer.append(o + Vector3(x * 0.91, -0.14 - 0.209 * sq, 1.274 + 0.906 * sqrt(1.0 - 0.97 * sq)) * r)
	var thickness := Vector3.UP * r * 0.026
	for i in STEPS:
		var a: Vector3 = inner[i]
		var d: Vector3 = outer[i]
		var e: Vector3 = outer[i+1]
		var f: Vector3 = inner[i+1]
		b.color(c.darkened(0.085), 0.89).mat("tecido")
		b.quad(a+thickness, f+thickness, e+thickness, d+thickness)
		b.color(c.darkened(0.48), 0.94).mat("tecido")
		b.quad(d-thickness, e-thickness, f-thickness, a-thickness)
		b.color(c.darkened(0.21), 0.9).mat("tecido")
		b.quad(d+thickness, e+thickness, e-thickness, d-thickness)
		if i == 0 or i == STEPS-1:
			var pt: Vector3 = a if i == 0 else f
			var end: Vector3 = d if i == 0 else e
			b.quad(pt+thickness, end+thickness, end-thickness, pt-thickness)
	b.color(c.darkened(0.03), 0.83).mat("tecido")
	b.piping(outer, 0.019 * r)
	b.color(thread, 0.86).mat("tecido")
	for row in (4 if Gfx.at(Gfx.ALTA) else 2):
		var line := []
		for j in STEPS + 1:
			line.append((outer[j] as Vector3).lerp(inner[j], 0.057 + row * 0.067) + thickness * 1.32)
		b.seam(line, Vector3.UP, 0.0039, 0.00093)
