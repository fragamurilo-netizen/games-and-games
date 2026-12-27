class_name Veleiros
extends RefCounted
## Raia de vela: monotipo de um tripulante, prancha com fólio, bote inflável de apoio, lancha da comissão e boia de percurso.
## Os cascos saem dos perfis de Barcos; aqui entram ferragens, lemes, bolinas, fólios e gente a bordo.

const LADOS := [1.0, -1.0]


## Asa ou lâmina de perfil aerodinâmico: envergadura em X a partir de `c` (só o lado sg), corda em Z com o bordo de ataque para +Z.
## flecha = quanto a ponta recua; queda = quanto ela desce.
static func _asa(b: Build, c: Vector3, env: float, raiz: float, ponta: float, flecha: float, queda := 0.0, esp := 0.11, sg := 1.0) -> void:
	var ns := 14
	var perfil := [[1.0, 0.0], [0.72, 0.55], [0.40, 0.95], [0.18, 0.92], [0.05, 0.55], [0.0, 0.0], [0.05, -0.45], [0.18, -0.70], [0.40, -0.65], [0.72, -0.35]]
	var ant: Array = []
	for i in ns + 1:
		var u := i / float(ns)
		var co := lerpf(raiz, ponta, pow(u, 1.5)) * sqrt(maxf(0.02, 1.0 - pow(u, 10.0)))
		var m: Array = []
		for q: Array in perfil:
			m.append(c + Vector3(sg * env * u, -queda * u * u + float(q[1]) * esp * 0.5 * co, -flecha * u * u - float(q[0]) * co))
		if i > 0:
			for j in m.size():
				var k := (j + 1) % m.size()
				if sg > 0.0:
					b.quad(ant[j], ant[k], m[k], m[j])
				else:
					b.quad(ant[k], ant[j], m[j], m[k])
		ant = m
	for j in range(1, ant.size() - 1):
		b.tri(ant[0], ant[j], ant[j + 1])


## Monotipo: casco, cabine com cinta de escora, bolina, leme com cana e a escota na popa. O mastro entra em z = 0,95.
static func dinghy(c1: Color, c2: Color, cod := "") -> Node3D:
	var n := Barcos.seco("dinghy", c1, c2)
	var par := Barcos._cores(c1, c2)
	var b := Build.new()
	Barcos._aba(b, "dinghy")
	# cinta de escora, travada na frente e atrás da cabine
	b.color(Color("#1b1d23"), 0.85).mat("tecido")
	b.beam(Vector3(0, 0.205, -1.46), Vector3(0, 0.235, 0.24), 0.055, 0.006)
	# caixa da bolina, bolina e leme em lâmina
	b.color(Color("#eceff3"), 0.35).mat("polido")
	b.rbox(Vector3(0, 0.245, 0.22), Vector3(0.075, 0.24, 0.42), 0.025)
	b.color(Color("#f3f4f6"), 0.3).mat("polido")
	var pe := Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3.ZERO)      # envergadura para baixo
	b.at(pe)
	_asa(b, Vector3(-0.40, 0, 0.40), 1.20, 0.36, 0.30, 0.06)
	_asa(b, Vector3(-0.12, 0, -2.06), 0.88, 0.24, 0.19, 0.04)
	b.at(Transform3D.IDENTITY)
	b.color(Color("#2a2e38"), 0.5).mat("plastico")
	b.rbox(Vector3(0, 0.27, -2.14), Vector3(0.045, 0.34, 0.12), 0.012)
	b.color(Color("#c9ced8"), 0.3).mat("metal_escovado")
	for y: float in [0.17, 0.33]:
		b.box(Vector3(0, y, -2.095), Vector3(0.07, 0.018, 0.05))
	b.color(Color("#17191f"), 0.3).mat("polido")
	b.tube([Vector3(0, 0.44, -2.17), Vector3(0, 0.455, -1.5), Vector3(0, 0.475, -0.98)], 0.0135, 10)
	# burro da escota de um bordo ao outro, roldanas e mordedores
	b.color(Color("#e6e9ee"), 0.8).mat("tecido")
	b.tube([Vector3(-0.47, 0.375, -2.0), Vector3(-0.12, 0.475, -2.0), Vector3(0.12, 0.475, -2.0), Vector3(0.47, 0.375, -2.0)], 0.0045, 6)
	b.color(Color("#1b1d23"), 0.5).mat("plastico")
	b.cyl(Vector3(-0.012, 0.485, -2.0), Vector3(0.012, 0.485, -2.0), 0.026, 14)
	b.cyl(Vector3(-0.014, 0.40, 0.03), Vector3(0.014, 0.40, 0.03), 0.030, 14)
	for s: float in LADOS:
		b.box(Vector3(0.09 * s, 0.455, 0.60), Vector3(0.035, 0.028, 0.06))
		b.color(Color("#c9ced8"), 0.3).mat("metal_escovado")
		b.bolt(Barcos.ponto("dinghy", -1.9, 1.35, s), Vector3.UP, 0.009)
		b.bolt(Barcos.ponto("dinghy", 1.9, 1.75, s), Vector3.UP, 0.009)
		b.color(Color("#1b1d23"), 0.5).mat("plastico")
	# anel do mastro e olhal de reboque na proa
	b.color(Color("#2a2e38"), 0.5).mat("plastico")
	b.ring(Vector3(0, Barcos.ponto("dinghy", 0.95, 2.0).y + 0.004, 0.95), 0.040, 0.009, Vector3.UP, 20, 8)
	b.color(Color("#c9ced8"), 0.3).mat("metal_escovado")
	b.ring(Vector3(0, 0.447, 2.02), 0.014, 0.004, Vector3.RIGHT, 14, 6)
	n.add_child(b.node())
	if cod != "":
		Barcos.pais(n, "dinghy", cod, -1.15, 0.76, 0.16, Color("#1b2033") if (par[0] as Color).get_luminance() > 0.6 else par[0])
	return n


## Cabo ou haste de um metro ao longo de +Y, para esticar entre dois pontos a cada quadro.
static func cabo(cor: Color, r: float) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = 1.0
	c.radial_segments = 8
	c.rings = 1
	var m := StandardMaterial3D.new()
	m.albedo_color = cor
	m.roughness = 0.8
	var mi := MeshInstance3D.new()
	mi.mesh = c
	mi.material_override = m
	return mi


static func estica(mi: MeshInstance3D, p: Vector3, q: Vector3) -> void:
	var d := q - p
	var L := maxf(d.length(), 0.001)
	var y := d / L
	var x := y.cross(Vector3.BACK if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	mi.transform = Transform3D(Basis(x, y * L, x.cross(y)), (p + q) * 0.5)


## Prancha de windsurf com fólio: alças, mastro de carbono, fuselagem, asa da frente e estabilizador.
static func prancha(c1: Color, c2: Color) -> Node3D:
	var n := Barcos.seco("prancha", c1, c2)
	var par := Barcos._cores(c1, c2)
	var b := Build.new()
	b.color(Color("#15171c"), 0.25).mat("polido")
	b.at(Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3.ZERO))
	_asa(b, Vector3(-0.02, 0, -0.62), 0.92, 0.150, 0.115, 0.0, 0.0, 0.13)
	b.at(Transform3D.IDENTITY)
	b.tube([Vector3(0, -0.905, 0.05), Vector3(0, -0.92, -0.10), Vector3(0, -0.92, -0.95), Vector3(0, -0.915, -1.12)], [0.008, 0.021, 0.019, 0.010], 12)
	for s: float in LADOS:
		_asa(b, Vector3(0, -0.915, 0.05), 0.45, 0.150, 0.060, 0.085, 0.030, 0.12, s)
		_asa(b, Vector3(0, -0.905, -1.00), 0.235, 0.080, 0.040, 0.030, -0.015, 0.10, s)
	# alças acolchoadas: um par na frente, um atrás, abertas para a borda
	for q: Array in [[0.31, -0.42, 0.42], [0.24, -0.90, 0.30]]:
		for s: float in LADOS:
			var c := Vector3(float(q[0]) * s, 0.0, float(q[1]))
			var ax := Vector3(cos(float(q[2])) * 0.095, 0, sin(float(q[2])) * 0.095 * s)
			var pts: Array = []
			for i in 9:
				var t := i / 8.0
				var p := c + ax * (t * 2.0 - 1.0)
				p.y = 0.172 + 0.085 * sin(PI * t)
				pts.append(p)
			b.color(Color("#22252d"), 0.85).mat("tecido")
			for i in 8:
				b.beam(pts[i], pts[i + 1], 0.050, 0.010, Vector3.UP)
			b.color(par[1], 0.7).mat("tecido")
			for i in range(3, 5):
				b.beam((pts[i] as Vector3) + Vector3(0, 0.006, 0), (pts[i + 1] as Vector3) + Vector3(0, 0.006, 0), 0.030, 0.004, Vector3.UP)
	# trilho e pé do mastro
	b.color(Color("#c9ced8"), 0.3).mat("metal_escovado")
	b.box(Vector3(0, 0.180, 0.18), Vector3(0.022, 0.010, 0.24))
	b.color(Color("#1b1d23"), 0.8).mat("borracha")
	b.lathe(Vector3(0, 0.180, 0.18), [[0.0, 0.0], [0.042, 0.0], [0.038, 0.018], [0.020, 0.030], [0.017, 0.075], [0.024, 0.090], [0.0, 0.090]], 18)
	n.add_child(b.node())
	return n


static func _borda_inflada(L: float, x: float, y: float) -> Array:
	var pts: Array = []
	for i in 15:
		var t := i / 14.0
		var z := lerpf(-L * 0.54, L * 0.5, t)
		var f := smoothstep(0.52, 1.0, t)
		pts.append(Vector3(x * sqrt(maxf(0.0, 1.0 - f * f * f)), y + 0.26 * f * f, z))
	return pts


## Bote inflável do técnico: flutuadores, casco em V, console com para-brisa, banco, arco de luz e motor de popa.
static func inflavel(cor: Color, gente := 0) -> Node3D:
	var n := Barcos.seco("bote", cor, Color("#1b1f33"))
	var ch := "inflavel" + cor.to_html()
	if not Barcos._malhas.has(ch):
		var b := Build.new()
		for s: float in LADOS:
			var pts := _borda_inflada(5.2, 0.92 * s, 0.50)
			b.color(Color("#d6dae1"), 0.75).mat("vinil")
			b.tube(pts, 0.235, 20, false, -1.0)
			b.color(cor, 0.75).mat("vinil")
			# cintas, remendo colorido e a corda de segurança
			for i: int in [2, 5, 8]:
				var p: Vector3 = pts[i]
				var q: Vector3 = pts[i + 1]
				b.tube([p, p.lerp(q, 0.45)], 0.238, 20)
			b.color(Color("#1b1d23"), 0.8).mat("borracha")
			var fora: Array = []
			for p: Vector3 in pts.slice(0, 12):
				fora.append(p + Vector3(0.225 * s, 0.0, 0))
			b.tube(fora, 0.024, 8, false, -1.0)
			b.color(Color("#f2f3f5"), 0.9).mat("tecido")
			for i in 8:
				var p: Vector3 = pts[i + 1]
				var q: Vector3 = pts[i + 2]
				var up := Vector3(0.13 * s, 0.205, 0)
				b.tube([p + up, p.lerp(q, 0.5) + up + Vector3(0.05 * s, -0.045, 0), q + up], 0.008, 6)
		b.color(Color("#eef0f3"), 0.4).mat("polido")
		b.rbox(Vector3(0, 0.80, 0.15), Vector3(0.62, 0.78, 0.46), 0.06)
		b.rbox(Vector3(0, 0.64, -0.78), Vector3(0.52, 0.40, 0.78), 0.05)
		b.color(Color("#22252d"), 0.7).mat("vinil")
		b.rbox(Vector3(0, 0.88, -0.78), Vector3(0.50, 0.11, 0.76), 0.045)
		b.rbox(Vector3(0, 1.10, -1.12), Vector3(0.44, 0.34, 0.09), 0.04)
		b.color(Color("#0f1116"), 0.4).mat("plastico")
		b.box(Vector3(0, 1.185, 0.02), Vector3(0.46, 0.015, 0.20), Basis(Vector3.RIGHT, 0.5))
		b.ring(Vector3(0, 1.08, -0.15), 0.165, 0.014, Vector3(0, 0.45, -1).normalized(), 24, 8)
		b.beam(Vector3(-0.155, 1.08, -0.15), Vector3(0.155, 1.08, -0.15), 0.02, 0.02)
		b.color(Color("#c6d6e0"), 0.05).mat("acrilico")
		b.box(Vector3(0, 1.36, 0.23), Vector3(0.56, 0.32, 0.006), Basis(Vector3.RIGHT, -0.42))
		b.color(Color("#c9ced8"), 0.3).mat("metal_escovado")
		b.tube([Vector3(-0.60, 0.62, -1.75), Vector3(-0.56, 1.95, -1.98), Vector3(-0.38, 2.10, -2.0), Vector3(0.38, 2.10, -2.0), Vector3(0.56, 1.95, -1.98), Vector3(0.60, 0.62, -1.75)], 0.024, 10)
		b.tube([Vector3(-0.30, 1.16, 0.06), Vector3(-0.30, 1.42, 0.10), Vector3(0.30, 1.42, 0.10), Vector3(0.30, 1.16, 0.06)], 0.013, 8)
		b.color(Color("#f4f4f0"), 0.3).mat("plastico")
		b.lathe(Vector3(0, 2.12, -2.0), [[0.0, 0.0], [0.045, 0.0], [0.045, 0.06], [0.03, 0.09], [0.0, 0.095]], 14)
		# motor de popa
		b.color(Color("#17191f"), 0.3).mat("polido")
		b.rbox(Vector3(0, 1.02, -2.86), Vector3(0.36, 0.44, 0.56), 0.10)
		b.rbox(Vector3(0, 0.62, -2.80), Vector3(0.20, 0.46, 0.30), 0.05)
		b.rbox(Vector3(0, 0.14, -2.80), Vector3(0.10, 0.66, 0.24), 0.04)
		b.color(cor, 0.3).mat("polido")
		b.rbox(Vector3(0, 1.10, -2.865), Vector3(0.368, 0.055, 0.568), 0.02)
		b.color(Color("#c9ced8"), 0.3).mat("metal_escovado")
		b.box(Vector3(0, 0.62, -2.62), Vector3(0.26, 0.36, 0.06))
		Barcos._malhas[ch] = b.mesh()
	var mi := MeshInstance3D.new()
	mi.mesh = Barcos._malhas[ch]
	n.add_child(mi)
	if gente > 0:
		var l := [Props.xf(Vector3(0, 0.44, -0.42), 0.0), Props.xf(Vector3(0.52, 0.44, 0.62), -70.0)]
		Props.people(n, l.slice(0, gente), false, 11 + gente * 7 + int(cor.h * 90.0))
	return n


## Lancha da comissão de regata: cabine envidraçada, comando alto, guarda-mancebo, defensas, antenas e o mastro de sinais.
static func comissao(cor := Color("#1c3a78")) -> Node3D:
	var n := Barcos.seco("lancha", cor, Color("#ff7a1f"))
	var b := Build.new()
	var lado := Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)), Vector3.ZERO)      # perfil em ZY, espessura em X
	b.color(Color("#eef0f3"), 0.35).mat("polido")
	b.at(lado)
	b.prism(PackedVector2Array([Vector2(-1.9, 1.15), Vector2(2.3, 1.30), Vector2(1.75, 1.95), Vector2(-1.9, 1.95)]), -1.22, 1.22)
	b.prism(PackedVector2Array([Vector2(-2.3, 2.62), Vector2(1.12, 2.62), Vector2(1.28, 2.70), Vector2(1.10, 2.78), Vector2(-2.3, 2.78)]), -1.34, 1.34)
	b.color(Color("#141c28"), 0.08).mat("acrilico")
	b.prism(PackedVector2Array([Vector2(-1.8, 1.95), Vector2(1.72, 1.95), Vector2(1.05, 2.62), Vector2(-1.8, 2.62)]), -1.17, 1.17)
	b.at(Transform3D.IDENTITY)
	b.color(Color("#eef0f3"), 0.35).mat("polido")
	for s: float in LADOS:
		for z: float in [-1.85, -0.7, 0.45]:
			b.beam(Vector3(1.19 * s, 1.93, z), Vector3(1.19 * s, 2.64, z), 0.05, 0.09, Vector3.FORWARD)
		b.beam(Vector3(1.17 * s, 1.93, 1.74), Vector3(1.17 * s, 2.64, 1.06), 0.06, 0.07, Vector3.UP)
	b.beam(Vector3(0, 1.93, 1.75), Vector3(0, 2.64, 1.07), 0.05, 0.05)
	# comando alto
	b.rbox(Vector3(0, 3.10, 0.35), Vector3(1.5, 0.66, 0.42), 0.08)
	b.color(Color("#22304a"), 0.7).mat("vinil")
	b.rbox(Vector3(0, 3.02, -1.0), Vector3(1.6, 0.42, 0.5), 0.08)
	b.color(Color("#c6d6e0"), 0.05).mat("acrilico")
	b.box(Vector3(0, 3.62, 0.55), Vector3(1.45, 0.38, 0.01), Basis(Vector3.RIGHT, -0.45))
	b.color(Color("#d3d7df"), 0.25).mat("cromado")
	for s: float in LADOS:
		# guarda-mancebo do convés, com balaústres
		var pts: Array = []
		for i in 12:
			var z := lerpf(-1.6, 5.25, i / 11.0)
			var p := Barcos.ponto("lancha", z, 1.12, s)
			pts.append(p + Vector3(0, 0.62, 0))
			b.cyl(p, p + Vector3(0, 0.62, 0), 0.012, 7)
		b.tube(pts, 0.016, 8, false, -1.0)
		b.tube([Vector3(1.3 * s, 2.78, -2.2), Vector3(1.3 * s, 3.35, -2.2), Vector3(1.3 * s, 3.35, 0.5), Vector3(1.2 * s, 2.78, 0.95)], 0.016, 8)
	b.tube([Vector3(-1.3, 3.35, -2.2), Vector3(1.3, 3.35, -2.2)], 0.016, 8)
	b.color(Color("#eef0f3"), 0.3).mat("polido")
	b.tube([Vector3(-1.2, 2.78, -1.7), Vector3(-1.0, 4.15, -2.0), Vector3(1.0, 4.15, -2.0), Vector3(1.2, 2.78, -1.7)], 0.055, 12)
	b.lathe(Vector3(0, 4.20, -2.0), [[0.0, 0.0], [0.27, 0.0], [0.28, 0.08], [0.22, 0.17], [0.0, 0.18]], 22)
	b.color(Color("#d8dce6"), 0.4).mat("metal_pintado")
	b.cyl(Vector3(0.7, 4.15, -2.0), Vector3(0.7, 6.3, -2.2), 0.009, 6)
	b.cyl(Vector3(0, 2.7, -2.45), Vector3(0, 7.0, -2.45), 0.040, 10)
	b.beam(Vector3(-0.9, 5.6, -2.45), Vector3(0.9, 5.6, -2.45), 0.03, 0.03)
	b.color(Color("#ff7a1f"), 0.7).mat("tecido")
	b.box(Vector3(0.0, 6.55, -3.02), Vector3(0.012, 0.8, 1.05))
	b.color(Color("#1c4fb0"), 0.7).mat("tecido")
	b.box(Vector3(0.8, 5.28, -2.72), Vector3(0.012, 0.42, 0.5))
	b.color(Color("#f5f6f8"), 0.7).mat("tecido")
	b.box(Vector3(-0.8, 5.28, -2.72), Vector3(0.012, 0.42, 0.5))
	# defensas penduradas
	for s: float in LADOS:
		for z: float in [-3.6, -1.2, 1.2]:
			var p := Barcos.ponto("lancha", z, 0.98, s) + Vector3(0.12 * s, -0.42, 0)
			b.color(Color("#f2f3f5"), 0.55).mat("vinil")
			b.ball(p, 0.115, 14, Vector3(1, 2.5, 1))
			b.color(Color("#1b1d23"), 0.8).mat("tecido")
			b.cyl(p + Vector3(0, 0.26, 0), p + Vector3(-0.08 * s, 0.62, 0), 0.007, 5)
	n.add_child(b.node())
	Props.people(n, [Props.xf(Vector3(0.75, 1.13, -3.2), 90.0), Props.xf(Vector3(-0.6, 1.13, -3.9), 150.0), Props.xf(Vector3(0.35, 2.78, -0.35), 60.0), Props.xf(Vector3(0.5, 1.13, -4.6), 110.0)], false, 37)
	Stage.label(n, "COMISSÃO DE REGATA", Vector3(1.232, 1.60, -0.35), 0.30, Color("#1c2a48"), Vector3(0, 90, 0))
	Stage.label(n, "COMISSÃO DE REGATA", Vector3(-1.232, 1.60, -0.35), 0.30, Color("#1c2a48"), Vector3(0, -90, 0))
	return n


## Boia inflável de percurso: cilindro de gomos com faixa branca, válvulas, alças e o lastro que some na água. Base em y = 0.
static func boia(cor: Color, R := 1.0, H := 2.3) -> MeshInstance3D:
	var ch := "boia%s%.2f%.2f" % [cor.to_html(), R, H]
	var mi := MeshInstance3D.new()
	mi.material_override = Build.material()
	if Barcos._malhas.has(ch):
		mi.mesh = Barcos._malhas[ch]
		return mi
	var b := Build.new()
	var gomos := 14
	var n := 28
	var L := gomos * 8
	var g: Array = []
	for i in n + 1:
		var u := i / float(n)
		# fundo e topo arredondados, corpo quase cilíndrico, um vinco entre cada gomo
		var r := R * (1.0 - 0.10 * u)
		if u < 0.12:
			r *= sqrt(maxf(0.0, 1.0 - pow((0.12 - u) / 0.12, 2.2)))
		elif u > 0.84:
			r *= sqrt(maxf(0.0, 1.0 - pow((u - 0.84) / 0.16, 2.2)))
		var l := PackedVector3Array()
		for j in L:
			var an := TAU * j / float(L)
			var gg := 1.0 - 0.050 * pow(absf(cos(an * gomos * 0.5)), 5.0)
			l.append(Vector3(cos(an) * r * gg, u * H, sin(an) * r * gg))
		g.append(l)
	var nor := func(i: int, j: int) -> Vector3:
		var a: Vector3 = g[mini(i + 1, n)][j] - g[maxi(i - 1, 0)][j]
		var c: Vector3 = g[i][(j + 1) % L] - g[i][(j - 1 + L) % L]
		var q := a.cross(c)
		return q.normalized() if q.length_squared() > 1e-12 else (Vector3.UP if i > n / 2 else Vector3.DOWN)
	for i in n:
		b.color(cor if i < 12 or i >= 17 else Color("#f4f5f7"), 0.5).mat("vinil")
		for j in L:
			var k := (j + 1) % L
			b._trin(g[i][j], nor.call(i, j), g[i + 1][j], nor.call(i + 1, j), g[i + 1][k], nor.call(i + 1, k))
			b._trin(g[i][j], nor.call(i, j), g[i + 1][k], nor.call(i + 1, k), g[i][k], nor.call(i, k))
	b.color(Color("#1b1d23"), 0.8).mat("tecido")
	for j in 4:
		var an := TAU * (j * 3 + 0.5) / float(gomos)
		var d := Vector3(cos(an), 0, sin(an))
		var t := Vector3(-d.z, 0, d.x)
		var y := Vector3(0, H * 0.36, 0)
		b.tube([d * R * 0.93 + t * 0.13 + y, d * R * 1.04 + t * 0.09 + y, d * R * 1.04 - t * 0.09 + y, d * R * 0.93 - t * 0.13 + y], 0.013, 7)
	b.color(Color("#e8eaee"), 0.5).mat("plastico")
	b.cyl(Vector3(R * 0.90, H * 0.72, 0), Vector3(R * 0.955, H * 0.72, 0), 0.05, 12)
	mi.mesh = b.mesh()
	Barcos._malhas[ch] = mi.mesh
	return mi
