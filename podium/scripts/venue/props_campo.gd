class_name PropsCampo
extends RefCounted
## Equipamento das provas de campo do atletismo: círculos, gaiola, setor com arcos e números, estacas de marca,
## bandeiras dos juízes, medidor eletrônico, biruta, suportes de implementos, colchões, postes, caixa de encaixe,
## tábua com plasticina e banco com guarda-sol. Tudo em Build; quem chama decide onde pôr.

const WHITE := Color("#f4f4f2")
const RED := Color("#e23a2e")
const YELLOW := Color("#ffd23d")
const MAT_BLUE := Color("#2457c8")


## Face (3 ou 4 pontos) com a normal para o lado de want, seja qual for a ordem dos pontos.
static func face(b: Build, p: Array, want: Vector3) -> void:
	var q := p.duplicate()
	if ((q[2] as Vector3) - (q[0] as Vector3)).cross((q[1] as Vector3) - (q[0] as Vector3)).dot(want) < 0.0:
		q.reverse()
	if q.size() == 3:
		b.tri(q[0], q[1], q[2])
	else:
		b.quad(q[0], q[1], q[2], q[3])


## Círculo de lançamento de concreto com aro, linhas laterais de 75 cm e, no peso, o anteparo curvo.
static func circle(parent: Node3D, O: Vector3, r: float, stop := false) -> void:
	var b := Build.new()
	b.color(Color("#b8b8b4"), 0.95).mat("concreto")
	b.lathe(O + Vector3(0, 0.012, 0), [[r, 0.0], [0.0, 0.002]], 44)
	b.color(Color("#8e9096"), 0.6).mat("ferro")
	b.lathe(O + Vector3(0, 0.0, 0), [[r + 0.012, 0.0], [r + 0.012, 0.022], [r, 0.022], [r, 0.014]], 44)
	b.color(WHITE, 0.6).mat("metal_pintado")
	b.ring(O + Vector3(0, 0.022, 0), r + 0.006, 0.012, Vector3.UP, 48, 6)
	if stop:
		# anteparo: arco de 1,21 m, 11,2 cm de largura e 10 cm de altura, na frente do círculo
		var n := 12
		var half := 0.605 / r
		for i in n:
			var a0 := -half + 2.0 * half * i / n
			var a1 := -half + 2.0 * half * (i + 1) / n
			var p0 := O + Vector3(cos(a0), 0, sin(a0)) * r
			var p1 := O + Vector3(cos(a1), 0, sin(a1)) * r
			var q0 := O + Vector3(cos(a0), 0, sin(a0)) * (r + 0.112)
			var q1 := O + Vector3(cos(a1), 0, sin(a1)) * (r + 0.112)
			var up := Vector3.UP * 0.1
			b.quad(p0 + up, q0 + up, q1 + up, p1 + up)
			b.quad(p1, p1 + up, q1 + up, q1)
			b.quad(p0, p1, p1 + up, p0 + up)
			b.quad(q1, q1 + up, q0 + up, q0)
	parent.add_child(b.node())
	Stage.lines(parent, [["l", O.x, O.z - r - 0.75, O.x, O.z - r], ["l", O.x, O.z + r, O.x, O.z + r + 0.75]], 0.05, Color.WHITE, 0.03)


## Setor: duas linhas a partir de C, arcos nas distâncias pedidas (medidas da borda r0) e placas com os números.
static func sector(parent: Node3D, C: Vector3, r0: float, half_deg: float, marks: Array, L: float, big := true) -> void:
	var half := deg_to_rad(half_deg)
	var it: Array = []
	for sg: float in [-1.0, 1.0]:
		it.append(["l", C.x + cos(half) * r0, C.z + sg * sin(half) * r0, C.x + cos(half) * (L + r0), C.z + sg * sin(half) * (L + r0)])
	Stage.lines(parent, it, 0.05 if not big else 0.07, Color.WHITE, 0.03)
	var b := Build.new()
	for m: int in marks:
		var R := float(m) + r0
		Stage.lines(parent, [["c", C.x, C.z, R, -half_deg, half_deg]], 0.07 if not big else 0.12, Color(1, 1, 1), 0.03)
		for sg: float in [-1.0, 1.0]:
			# placa de distância em pé, fora da linha do setor
			var p := C + Vector3(cos(half) * R, 0, sg * sin(half) * R) + Vector3(-sin(half), 0, sg * cos(half)) * (1.2 if big else 0.6)
			var s := 1.0 if big else 0.55
			b.color(Color("#15192c"), 0.6).mat("plastico")
			b.box(p + Vector3(0, 0.42 * s, 0), Vector3(0.06, 0.6 * s, 1.0 * s))
			b.color(Color("#8b93ad"), 0.4).mat("galvanizado")
			b.box(p + Vector3(0, 0.06 * s, 0), Vector3(0.5 * s, 0.12 * s, 1.0 * s))
			var l := Stage.label(parent, str(m), p + Vector3(-0.04, 0.42 * s, 0), 0.5 * s, YELLOW, Vector3(0, -90, 0), "numero")
			l.double_sided = false
		# bandeirinha vermelha em cada ponta do arco
		for sg: float in [-1.0, 1.0]:
			var p := C + Vector3(cos(half) * R, 0, sg * sin(half) * R)
			b.color(WHITE, 0.4).mat("plastico")
			b.cyl(p, p + Vector3.UP * 0.5, 0.008, 5)
			b.color(RED, 0.7).mat("tecido")
			b.tri(p + Vector3.UP * 0.5, p + Vector3(0.22, 0.43, 0), p + Vector3.UP * 0.36)
	parent.add_child(b.node())


## Gaiola de disco e martelo: postes altos em C, rede e dois portões móveis na boca. Devolve o meio ângulo livre da boca.
static func cage(parent: Node3D, O: Vector3, hammer: bool) -> float:
	var H := 9.0 if hammer else 6.5
	var R := 4.4
	var b := Build.new()
	var pts: Array = []
	# sete painéis em C, de -125 a +125 graus pelo lado de trás
	for i in 8:
		var a := deg_to_rad(62.0 + 236.0 * i / 7.0)
		pts.append(O + Vector3(cos(a) * R, 0, sin(a) * R * 0.92))
	b.color(Color("#7f8898"), 0.45).mat("galvanizado")
	for p: Vector3 in pts:
		b.cyl(p, p + Vector3.UP * H, 0.06, 8)
		b.box(p + Vector3(0, 0.04, 0), Vector3(0.7, 0.08, 0.7))
		# estai para fora
		var out := (p - O).normalized()
		b.cyl(p + Vector3.UP * H * 0.72, p + out * 2.2, 0.012, 4)
	for i in 7:
		b.cyl((pts[i] as Vector3) + Vector3.UP * H, (pts[i + 1] as Vector3) + Vector3.UP * H, 0.03, 6)
	# portões: painéis de 3,2 m que fecham parte da boca (o esquerdo mais fechado, como para um destro)
	var gates: Array = []
	for sg: float in [-1.0, 1.0]:
		var hinge: Vector3 = pts[0] if sg > 0 else pts[7]
		var ang := deg_to_rad(18.0 if sg > 0 else 40.0)
		var tip := hinge + Vector3(cos(ang) * 3.2, 0, -sg * sin(ang) * 3.2)
		b.color(Color("#7f8898"), 0.45).mat("galvanizado")
		b.cyl(tip, tip + Vector3.UP * H, 0.05, 8)
		b.cyl(hinge + Vector3.UP * H, tip + Vector3.UP * H, 0.03, 6)
		b.color(Color("#30364f"), 0.6).mat("borracha")
		b.lathe(tip, [[0.0, 0.0], [0.16, 0.0], [0.16, 0.1], [0.0, 0.1]], 10)   # rodízio do portão
		gates.append([hinge, tip])
	parent.add_child(b.node())
	var col := Color(0.82, 0.86, 0.92, 0.5)
	for i in 7:
		if i == 3:
			# Acesso dos lançadores sob a rede, no painel de trás.
			Stage.net(parent, pts[i] + Vector3.UP * 2.35, pts[i + 1] + Vector3.UP * 2.35, H - 2.35, 0.2, 0.0, col)
		else:
			Stage.net(parent, pts[i], pts[i + 1], H, 0.2, 0.0, col)
	for g: Array in gates:
		Stage.net(parent, g[0], g[1], H, 0.2, 0.0, col)
	# boca livre: do centro do círculo até as pontas dos portões
	var lim := PI
	for g: Array in gates:
		var d: Vector3 = (g[1] as Vector3) - O
		lim = minf(lim, absf(atan2(d.z, d.x)))
	return lim


## Estaca de marca (onde o implemento caiu). col: cor da cabeça.
static func peg(b: Build, p: Vector3, col: Color, h := 0.32) -> void:
	b.color(WHITE, 0.4).mat("plastico")
	b.cyl(p, p + Vector3.UP * h, 0.012, 5)
	b.color(col, 0.5).mat("plastico")
	b.box(p + Vector3.UP * (h + 0.05), Vector3(0.1, 0.1, 0.02))
	b.box(p + Vector3.UP * (h + 0.05), Vector3(0.02, 0.1, 0.1))


## Faixa de recorde: fita no chão e placa em pé com o texto. p0 e p1 são as pontas.
static func record_tape(parent: Node3D, p0: Vector3, p1: Vector3, text: String, col := YELLOW) -> void:
	Stage.lines(parent, [["l", p0.x, p0.z, p1.x, p1.z]], 0.12, col, 0.034)
	var b := Build.new()
	b.color(Color("#15192c"), 0.6).mat("plastico")
	b.box(p0 + Vector3(0, 0.34, 0), Vector3(0.05, 0.5, 1.5))
	parent.add_child(b.node())
	var l := Stage.label(parent, text, p0 + Vector3(-0.035, 0.36, 0), 0.26, col, Vector3(0, -90, 0), "destaque")
	l.double_sided = false


## Arco de marca no setor (líder ou marca do jogador). Devolve o nó para trocar depois.
static func arc_line(parent: Node3D, C: Vector3, R: float, half_deg: float, col: Color) -> MeshInstance3D:
	return Stage.lines(parent, [["c", C.x, C.z, R, -half_deg, half_deg]], 0.07, col, 0.036)


## Bandeira de juiz (cabo e pano) para prender na mão: o cabo segue o eixo Y.
static func flag(col: Color) -> Node3D:
	var b := Build.new()
	b.color(Color("#d8dbe2"), 0.4).mat("plastico")
	b.cyl(Vector3(0, -0.08, 0), Vector3(0, 0.5, 0), 0.009, 5)
	b.color(col, 0.75).mat("tecido")
	b.box(Vector3(0, 0.37, 0.17), Vector3(0.006, 0.26, 0.34))
	return b.node()


## Juiz sentado com bandeirinhas num banquinho (figurante). Devolve o lugar para Props.people.
static func judge_seat(b: Build, t: Transform3D) -> Transform3D:
	var seat := Props.chair(b, t, Color("#15192c"))
	var old := b.xf
	b.at(t)
	for k in 2:
		var x := 0.34 if k == 0 else -0.34
		b.color(Color("#d8dbe2"), 0.4).mat("plastico")
		b.cyl(Vector3(x, 0.0, 0.1), Vector3(x, 0.62, 0.16), 0.008, 5)
		b.color(WHITE if k == 0 else RED, 0.75).mat("tecido")
		b.box(Vector3(x, 0.5, 0.3), Vector3(0.01, 0.24, 0.3))
	b.at(old)
	return seat


## Medidor eletrônico de distância: estação total em tripé. Olha para +Z.
static func edm(b: Build, t: Transform3D) -> Transform3D:
	var old := b.xf
	b.at(t)
	b.color(Color("#d9a520"), 0.5).mat("metal_pintado")
	for a: float in [0.0, TAU / 3.0, 2.0 * TAU / 3.0]:
		b.cyl(Vector3(sin(a) * 0.5, 0, cos(a) * 0.5), Vector3(0, 1.25, 0), 0.02, 5)
	b.color(Color("#2a2f45"), 0.4).mat("plastico")
	b.cyl(Vector3(0, 1.25, 0), Vector3(0, 1.31, 0), 0.09, 10)
	b.color(Color("#e8e8ea"), 0.4).mat("plastico")
	b.rbox(Vector3(0, 1.45, 0), Vector3(0.2, 0.26, 0.16), 0.03)
	b.color(Color("#15192c"), 0.2).mat("tela")
	b.cyl(Vector3(0, 1.47, 0.02), Vector3(0, 1.47, 0.22), 0.045, 10)
	b.color(YELLOW, 0.5).mat("plastico")
	b.box(Vector3(0, 1.6, 0), Vector3(0.12, 0.05, 0.1))
	b.at(old)
	return t * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.7))


## Prisma do medidor numa haste (fica com o juiz de queda).
static func prism_pole(b: Build, p: Vector3) -> void:
	b.color(WHITE, 0.4).mat("metal_pintado")
	b.cyl(p, p + Vector3.UP * 1.5, 0.012, 5)
	b.color(RED, 0.4).mat("metal_pintado")
	b.cyl(p + Vector3.UP * 0.5, p + Vector3.UP * 0.8, 0.014, 5)
	b.color(Color("#d9a520"), 0.3).mat("polido")
	b.ball(p + Vector3.UP * 1.56, 0.06, 8)


## Biruta listrada num mastro. Devolve o nó do cone: gire em Y para apontar para onde o vento vai.
static func windsock(parent: Node3D, p: Vector3, h := 4.0) -> Node3D:
	var b := Build.new()
	b.color(Color("#d8dbe2"), 0.4).mat("metal_pintado")
	b.cyl(p, p + Vector3.UP * h, 0.03, 6)
	b.lathe(p, [[0.2, 0.0], [0.2, 0.04], [0.03, 0.08]], 10)
	parent.add_child(b.node())
	var c := Build.new()
	for i in 5:
		c.color(RED if i % 2 == 0 else WHITE, 0.8).mat("tecido")
		var r0 := 0.17 - i * 0.022
		var r1 := 0.17 - (i + 1) * 0.022
		c.tube([Vector3(i * 0.22, 0, 0), Vector3((i + 1) * 0.22, -0.03 * (i + 1), 0)], [r0, r1], 10)
	var n := c.node()
	n.position = p + Vector3.UP * (h - 0.1)
	parent.add_child(n)
	return n


## Suporte de implementos. kind: peso, disco, martelo, dardo, vara.
static func rack(b: Build, t: Transform3D, kind: String) -> void:
	var old := b.xf
	b.at(t)
	b.color(Color("#30364f"), 0.5).mat("metal_pintado")
	match kind:
		"dardo", "vara":
			# cavalete: dois pés em A e travessas com encaixes; os implementos deitados
			var L := 2.6 if kind == "dardo" else 5.0
			for x: float in [-L * 0.3, L * 0.3]:
				b.cyl(Vector3(x, 0, -0.35), Vector3(x, 0.95, 0), 0.025, 6)
				b.cyl(Vector3(x, 0, 0.35), Vector3(x, 0.95, 0), 0.025, 6)
				b.cyl(Vector3(x, 0.95, -0.4), Vector3(x, 0.95, 0.4), 0.02, 6)
			var cols := [RED, YELLOW, Color("#17c3b2"), WHITE, Color("#58a6ff"), YELLOW]
			for i in 6:
				b.color(cols[i], 0.4).mat("polido")
				var z := -0.33 + i * 0.13
				if kind == "dardo":
					b.tube([Vector3(-1.3, 0.98, z), Vector3(-0.6, 0.98, z), Vector3(0.6, 0.98, z), Vector3(1.3, 0.98, z)], [0.004, 0.013, 0.014, 0.003], 6)
				else:
					b.cyl(Vector3(-2.5, 0.98, z), Vector3(2.5, 0.98, z), 0.02, 6)
		"martelo":
			b.box(Vector3(0, 0.5, 0), Vector3(1.4, 0.04, 0.5))
			for x: float in [-0.65, 0.65]:
				b.cyl(Vector3(x, 0, -0.2), Vector3(x, 1.2, -0.2), 0.02, 6)
				b.cyl(Vector3(x, 0, 0.2), Vector3(x, 0.5, 0.2), 0.02, 6)
			b.cyl(Vector3(-0.65, 1.2, -0.2), Vector3(0.65, 1.2, -0.2), 0.02, 6)
			for i in 4:
				var x := -0.45 + i * 0.3
				b.color(Color("#dfe3ea"), 0.3).mat("galvanizado")
				b.cyl(Vector3(x, 1.18, -0.2), Vector3(x, 0.6, -0.05), 0.005, 4)
				b.color(Color("#9aa0ac"), 0.25).mat("ferro")
				b.ball(Vector3(x, 0.585, -0.02), 0.065, 10)
		_:
			# calha inclinada com os pesos ou discos em fila
			for x: float in [-0.6, 0.6]:
				b.cyl(Vector3(x, 0, 0), Vector3(x, 0.7 + x * 0.15, 0), 0.02, 6)
			b.cyl(Vector3(-0.7, 0.58, -0.07), Vector3(0.7, 0.8, -0.07), 0.015, 5)
			b.cyl(Vector3(-0.7, 0.58, 0.07), Vector3(0.7, 0.8, 0.07), 0.015, 5)
			for i in 5:
				var x := -0.5 + i * 0.25
				var y := 0.69 + x * 0.157 + 0.06
				if kind == "peso":
					b.color([Color("#c8a23a"), Color("#9aa0ac"), Color("#b0573a")][i % 3], 0.3).mat("ferro")
					b.ball(Vector3(x, y, 0), 0.062, 10)
				else:
					b.color([Color("#d8b050"), Color("#3a6ab0"), Color("#b0573a")][i % 3], 0.4).mat("polido")
					b.lathe(Vector3(x, y + 0.04, 0), [[0.0, -0.02], [0.07, -0.02], [0.1, 0.0], [0.07, 0.02], [0.0, 0.02]], 12, Vector3(1, 1, 1))
	b.at(old)


## Caixa de magnésio num pedestal.
static func chalk(b: Build, t: Transform3D) -> void:
	var old := b.xf
	b.at(t)
	b.color(Color("#30364f"), 0.5).mat("metal_pintado")
	b.cyl(Vector3(0, 0, 0), Vector3(0, 0.8, 0), 0.03, 6)
	b.lathe(Vector3.ZERO, [[0.22, 0.0], [0.22, 0.03], [0.03, 0.06]], 10)
	b.color(Color("#3a6ab0"), 0.6).mat("plastico")
	b.rbox(Vector3(0, 0.86, 0), Vector3(0.4, 0.12, 0.3), 0.03)
	b.color(WHITE, 0.95).mat("tecido")
	b.box(Vector3(0, 0.915, 0), Vector3(0.34, 0.02, 0.24))
	b.at(old)


## Guarda-sol grande.
static func umbrella(b: Build, p: Vector3, col := Color("#17c3b2"), r := 1.7) -> void:
	b.color(Color("#d8dbe2"), 0.4).mat("metal_pintado")
	b.cyl(p, p + Vector3.UP * 2.4, 0.025, 6)
	b.lathe(p, [[0.28, 0.0], [0.28, 0.06], [0.04, 0.1]], 10)
	# copa em oito gomos curvos (a lona cede entre as varetas), aba caída, varetas, ponteira e trava
	var top := p + Vector3.UP * 2.58
	var ns := 4
	var nr := 5
	for i in 8:
		b.color(col if i % 2 == 0 else WHITE, 0.8).mat("lona")
		for j in ns:
			for k in nr:
				var q: Array = []
				for e: Array in [[j, k], [j + 1, k], [j + 1, k + 1], [j, k + 1]]:
					var u: float = float(e[0]) / ns
					var v: float = float(e[1]) / nr
					var a := TAU * (i + u) / 8.0
					var sag := 0.05 * sin(u * PI) * v
					var rr := r * v * (1.0 - 0.035 * sin(u * PI))
					q.append(top + Vector3(cos(a) * rr, -0.43 * pow(v, 1.7) - sag, sin(a) * rr))
				if k == 0:
					face(b, [q[0], q[2], q[3]], Vector3.UP)
				else:
					face(b, [q[0], q[1], q[2], q[3]], Vector3.UP)
		# aba
		for j in ns:
			var q2: Array = []
			for u: float in [float(j) / ns, float(j + 1) / ns]:
				var a := TAU * (i + u) / 8.0
				var rr := r * (1.0 - 0.035 * sin(u * PI))
				var e := top + Vector3(cos(a) * rr, -0.43 - 0.05 * sin(u * PI), sin(a) * rr)
				q2.append(e)
				q2.append(e + Vector3(cos(a) * 0.015, -0.11, sin(a) * 0.015))
			face(b, [q2[0], q2[2], q2[3], q2[1]], Vector3(cos(TAU * (i + 0.5) / 8.0), 0.2, sin(TAU * (i + 0.5) / 8.0)))
	b.color(Color("#d8dbe2"), 0.4).mat("metal_escovado")
	for i in 8:
		var a := TAU * i / 8.0
		var e := top + Vector3(cos(a) * r, -0.435, sin(a) * r)
		b.tube([top + Vector3(0, -0.012, 0), top.lerp(e, 0.5) + Vector3(0, 0.055, 0), e], 0.006, 5, false, -1.0)
		b.cyl(p + Vector3.UP * 1.75, top.lerp(e, 0.45) + Vector3(0, 0.045, 0), 0.005, 4)
	b.color(col.darkened(0.3), 0.5).mat("plastico")
	b.lathe(top, [[0.045, -0.02], [0.04, 0.02], [0.012, 0.05], [0.008, 0.11], [0.0, 0.12]], 10)
	b.lathe(p + Vector3.UP * 1.72, [[0.04, 0.0], [0.04, 0.06], [0.026, 0.07]], 10)


## Banco dos atletas com guarda-sóis, bolsas e caixa térmica. Devolve os lugares do banco.
static func athletes_area(b: Build, t: Transform3D, w := 5.0) -> Array:
	var seats := Props.bench(b, t, w, Props.TEAL)
	var old := b.xf
	b.at(Transform3D.IDENTITY)
	umbrella(b, t * Vector3(-w * 0.28, 0, -0.75), Color("#17c3b2"))
	umbrella(b, t * Vector3(w * 0.28, 0, -0.75), Color("#ff5a4e"))
	Props.cooler(b, t * Transform3D(Basis.IDENTITY, Vector3(w * 0.5 + 0.6, 0, 0)))
	Props.bag(b, t * Transform3D(Basis(Vector3.UP, 0.4), Vector3(-w * 0.5 - 0.6, 0, 0.3)))
	Props.bag(b, t * Transform3D(Basis(Vector3.UP, -0.3), Vector3(0.4, 0, 0.75)), Props.CORAL)
	b.at(old)
	return seats


## Relógio de tentativa (painel pequeno em tripé) com cone no chão.
static func cone(b: Build, p: Vector3, col := Color("#ff7a2e")) -> void:
	b.color(col, 0.6).mat("plastico")
	b.lathe(p, [[0.14, 0.0], [0.14, 0.02], [0.1, 0.02], [0.02, 0.32], [0.0, 0.32]], 10)


# ------------------------------------------------------------------ saltos

## Colchão de queda em módulos, com capa por cima. c = centro no chão; frente em -X. wedge: frente em cunha (vara).
static func mat(b: Build, c: Vector3, sx: float, sz: float, h: float, wedge := false) -> void:
	var nx := 3
	var nz := 4
	for i in nx:
		for k in nz:
			b.color(MAT_BLUE if (i + k) % 2 == 0 else MAT_BLUE.darkened(0.12), 0.85).mat("vinil")
			var p := c + Vector3((i + 0.5) / nx * sx - sx * 0.5, h * 0.46, (k + 0.5) / nz * sz - sz * 0.5)
			b.rbox(p, Vector3(sx / nx - 0.03, h * 0.92, sz / nz - 0.03), 0.06)
	b.color(Color("#1a3f98"), 0.9).mat("lona")
	b.rbox(c + Vector3(0, h * 0.96, 0), Vector3(sx - 0.1, h * 0.09, sz - 0.1), minf(0.03, h * 0.04))
	b.color(YELLOW, 0.8).mat("lona")
	b.box(c + Vector3(-sx * 0.5 + 0.12, h * 1.005, 0), Vector3(0.12, 0.012, sz - 0.3))
	if wedge:
		# duas cunhas na frente, deixando a caixa de encaixe livre no meio
		for sg: float in [-1.0, 1.0]:
			b.color(MAT_BLUE.darkened(0.06), 0.85).mat("vinil")
			var z0 := sg * 0.62
			var z1 := sg * sz * 0.5
			var x0 := c.x - sx * 0.5
			var poly := [Vector3(x0, 0, 0), Vector3(x0, h * 0.92, 0), Vector3(x0 - 1.9, 0.12, 0), Vector3(x0 - 1.9, 0, 0)]
			var a := Vector3(0, c.y, c.z + z0)
			var d := Vector3(0, c.y, c.z + z1)
			face(b, [poly[1] + a, poly[1] + d, poly[2] + d, poly[2] + a], Vector3(-0.3, 1, 0))
			face(b, [poly[2] + a, poly[2] + d, poly[3] + d, poly[3] + a], Vector3.LEFT)
			face(b, [poly[0] + a, poly[1] + a, poly[2] + a, poly[3] + a], Vector3(0, 0, -sg))
			face(b, [poly[0] + d, poly[1] + d, poly[2] + d, poly[3] + d], Vector3(0, 0, sg))


## Par de postes do salto em altura ou com vara: base, coluna com régua e suporte do sarrafo.
static func standards(b: Build, c: Vector3, half_w: float, H: float, vault := false) -> void:
	for sg: float in [-1.0, 1.0]:
		var p := c + Vector3(0, 0, sg * half_w)
		b.color(Color("#30364f"), 0.5).mat("metal_pintado")
		if vault:
			# base em trilho (os postes andam de 0 a 80 cm)
			b.box(p + Vector3(0.3, 0.05, sg * 0.25), Vector3(1.5, 0.1, 0.5))
			b.color(Color("#8b93ad"), 0.4).mat("metal_escovado")
			b.box(p + Vector3(0.3, 0.11, sg * 0.25), Vector3(1.3, 0.02, 0.08))
		else:
			b.box(p + Vector3(0, 0.03, sg * 0.18), Vector3(0.7, 0.06, 0.5))
		b.color(Color("#e8e8ee"), 0.4).mat("metal_escovado")
		b.box(p + Vector3(0, H * 0.5, sg * 0.06), Vector3(0.06, H, 0.06))
		# régua: marcas a cada 10 cm
		b.color(Color("#15192c"), 0.5).mat("pintura")
		var y := 1.0
		while y < H - 0.05:
			b.box(p + Vector3(-0.032, y, sg * 0.06), Vector3(0.004, 0.012 if fmod(y, 0.5) > 0.05 else 0.03, 0.06))
			y += 0.1 if not vault else 0.25
		b.color(RED, 0.5).mat("plastico")
		b.box(p + Vector3(0, H + 0.03, sg * 0.06), Vector3(0.08, 0.06, 0.08))


## Suporte do sarrafo (pino), separado para subir junto com ele.
static func bar_pegs(half_w: float) -> MeshInstance3D:
	var b := Build.new()
	b.color(Color("#d9a520"), 0.4).mat("metal_pintado")
	for sg: float in [-1.0, 1.0]:
		b.box(Vector3(0, -0.03, sg * (half_w - 0.02)), Vector3(0.05, 0.02, 0.1))
		b.box(Vector3(0, -0.06, sg * (half_w + 0.03)), Vector3(0.09, 0.1, 0.03))
	return b.node()


## Caixa de encaixe da vara, afundada: fundo inclinado e batente. O ponto de apoio fica em p.
static func plant_box(parent: Node3D, p: Vector3) -> void:
	Stage.hole(parent, Rect2(p.x - 1.0, p.z - 0.3, 1.05, 0.6))
	var b := Build.new()
	b.color(Color("#c9ccd4"), 0.35).mat("metal_escovado")
	var a := p + Vector3(-1.0, 0.02, 0)
	var e := p + Vector3(0, -0.2, 0)
	face(b, [a + Vector3(0, 0, 0.3), a + Vector3(0, 0, -0.3), e + Vector3(0, 0, -0.08), e + Vector3(0, 0, 0.08)], Vector3.UP)
	for sg: float in [-1.0, 1.0]:
		var top0 := a + Vector3(0, 0, sg * 0.3)
		var top1 := p + Vector3(0, 0.02, sg * 0.2)
		var bot1 := e + Vector3(0, 0, sg * 0.08)
		face(b, [top0, top1, bot1], Vector3(0, 0.5, -sg))
	b.color(Color("#8e9096"), 0.4).mat("metal_escovado")
	face(b, [e + Vector3(0, 0, 0.08), e + Vector3(0, 0, -0.08), p + Vector3(0.05, 0.02, -0.2), p + Vector3(0.05, 0.02, 0.2)], Vector3.LEFT)
	parent.add_child(b.node())
	Stage.lines(parent, [["r", p.x - 1.0, p.z - 0.32, p.x + 0.06, p.z + 0.32]], 0.04, Color.WHITE, 0.026)


## Anemômetro de pista: caixa em poste a 1,22 m, com cata-vento.
static func wind_gauge(b: Build, t: Transform3D) -> void:
	var old := b.xf
	b.at(t)
	b.color(Color("#d8dbe2"), 0.4).mat("metal_pintado")
	b.cyl(Vector3.ZERO, Vector3(0, 1.22, 0), 0.02, 6)
	b.lathe(Vector3.ZERO, [[0.2, 0.0], [0.2, 0.03], [0.03, 0.06]], 10)
	b.color(Color("#2a2f45"), 0.4).mat("plastico")
	b.box(Vector3(0, 1.22, 0), Vector3(0.6, 0.1, 0.1))
	b.color(YELLOW, 0.5).mat("plastico")
	b.box(Vector3(0, 1.05, 0.03), Vector3(0.18, 0.14, 0.08))
	b.at(old)


## Rodo de alisar a areia, deitado.
static func rake(b: Build, t: Transform3D) -> void:
	var old := b.xf
	b.at(t)
	b.color(Color("#c89a5c"), 0.7).mat("madeira")
	b.cyl(Vector3(0, 0.04, -0.9), Vector3(0, 0.3, 0.9), 0.016, 5)
	b.color(Color("#8b93ad"), 0.4).mat("galvanizado")
	b.box(Vector3(0, 0.05, -0.9), Vector3(0.9, 0.08, 0.03))
	b.at(old)


## Régua de medição dos saltos horizontais: trilho ao lado da caixa com o cursor óptico.
static func jump_scale(parent: Node3D, x0: float, x1: float, z: float) -> MeshInstance3D:
	var b := Build.new()
	b.color(Color("#d8dbe2"), 0.35).mat("metal_escovado")
	b.box(Vector3((x0 + x1) * 0.5, 0.2, z), Vector3(x1 - x0, 0.05, 0.08))
	var x := x0
	while x <= x1 + 0.01:
		b.cyl(Vector3(x, 0, z), Vector3(x, 0.2, z), 0.015, 5)
		x += (x1 - x0) / 6.0
	parent.add_child(b.node())
	var c := Build.new()
	c.color(YELLOW, 0.4).mat("plastico")
	c.box(Vector3(0, 0.3, 0), Vector3(0.16, 0.16, 0.14))
	c.color(Color("#15192c"), 0.3).mat("tela")
	c.cyl(Vector3(0, 0.3, 0), Vector3(0, 0.3, 0.14), 0.04, 8)
	var n := c.node()
	n.position = Vector3(x0, 0, z)
	parent.add_child(n)
	return n
