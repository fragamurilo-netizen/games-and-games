class_name PropsSaltos
extends RefCounted
## Peças dos saltos ornamentais e da ginástica aérea: torre de saltos completa (plataformas de 10, 7,5, 5, 3 e 1 m,
## escadas e corrimãos), trampolins de 3 e 1 m com fulcro, chuveiros, banheira de aquecimento, bancada de juízes,
## borrifadores da superfície; e, no ginásio, mesa de salto, trampolim de impulso, colar de segurança, pista de
## corrida, colchões de chegada com corredor, paralelas assimétricas, trave, tablado de solo, colchões e bancada
## elevada de juízes. Tudo em Build, como em Props. Giros em graus; a frente das peças olha para +Z.

const CONC := Color("#e6ebf0")
const STEEL := Color("#c8ccd8")
const MATBLUE := Color("#2f6fe0")

# plataformas: [altura, x, largura, ponta (z relativo à borda da piscina), comprimento]
const DECKS := [[10.0, 0.0, 3.0, 1.55, 6.4], [7.5, -3.7, 2.2, 1.3, 6.0], [5.0, 3.7, 2.2, 1.3, 6.0], [3.0, -3.7, 2.0, 1.0, 5.0], [1.0, 3.7, 2.0, 0.8, 4.6]]


## Corrimão de a até c (altura h) com montantes.
static func rail(b: Build, a: Vector3, c: Vector3, h := 0.95, n := 3) -> void:
	b.color(STEEL, 0.3).mat("metal_escovado")
	b.cyl(a + Vector3.UP * h, c + Vector3.UP * h, 0.022, 6)
	b.cyl(a + Vector3.UP * h * 0.5, c + Vector3.UP * h * 0.5, 0.014, 5)
	for i in n:
		var p := a.lerp(c, float(i) / maxf(1.0, n - 1.0))
		b.cyl(p, p + Vector3.UP * h, 0.022, 6)


## Torre de saltos: z = borda da piscina (a água fica em +Z). Plataformas em DECKS, núcleo de concreto,
## escada em ziguezague atrás e passarelas até cada plataforma.
static func tower(parent: Node3D, z: float) -> void:
	var b := Build.new()
	# núcleo e pilares
	b.color(CONC, 0.6).mat("concreto")
	b.box(Vector3(0, 4.85, z - 4.3), Vector3(1.8, 9.7, 1.4))
	for sx: float in [-3.7, 3.7]:
		b.box(Vector3(sx, (7.3 if sx < 0.0 else 4.8) * 0.5, z - 4.3), Vector3(0.9, 7.3 if sx < 0.0 else 4.8, 1.2))
	for d: Array in DECKS:
		var y: float = d[0]
		var x: float = d[1]
		var w: float = d[2]
		var tip: float = z + float(d[3])
		var L: float = d[4]
		var zc := tip - L * 0.5
		b.color(CONC, 0.6).mat("concreto")
		b.box(Vector3(x, y - 0.13, zc), Vector3(w, 0.26, L))
		# nervura por baixo, mais grossa perto do núcleo
		b.box(Vector3(x, y - 0.42, zc - L * 0.2), Vector3(w * 0.5, 0.34, L * 0.6))
		# piso antiderrapante e friso da ponta
		b.color(Stage.NAVY, 0.85).mat("borracha")
		b.box(Vector3(x, y + 0.004, zc), Vector3(w - 0.1, 0.012, L - 0.1))
		b.color(Stage.CORAL, 0.6).mat("pintura")
		b.box(Vector3(x, y - 0.13, tip + 0.012), Vector3(w + 0.02, 0.27, 0.03))
		b.color(Color.WHITE, 0.6).mat("pintura")
		b.box(Vector3(x, y + 0.011, tip - 0.06), Vector3(w - 0.1, 0.004, 0.08))
		# passarela até o núcleo (plataformas dos lados)
		if x != 0.0:
			b.color(CONC, 0.6).mat("concreto")
			b.box(Vector3(x * 0.5, y - 0.13, z - 4.3), Vector3(absf(x) + 0.4, 0.26, 1.4))
		# corrimãos dos dois lados (param antes da ponta) e atrás
		for s: float in [-1.0, 1.0]:
			rail(b, Vector3(x + s * (w * 0.5 - 0.04), y, tip - L + 0.1), Vector3(x + s * (w * 0.5 - 0.04), y, tip - 1.1), 1.0, 4)
		if x == 0.0:
			rail(b, Vector3(-w * 0.5 + 0.04, y, tip - L + 0.1), Vector3(w * 0.5 - 0.9, y, tip - L + 0.1), 1.0, 3)
	# escada em ziguezague atrás do núcleo: um lance a cada 2,5 m, patamares nas pontas
	var zs := z - 5.9
	b.color(CONC, 0.6).mat("concreto")
	for k in 4:
		var y0 := 2.5 * k
		var dir := 1.0 if k % 2 == 0 else -1.0
		var x0 := -2.6 * dir
		for i in 12:
			var u := (i + 0.5) / 12.0
			b.color(CONC if i % 2 == 0 else CONC.darkened(0.06), 0.6).mat("concreto")
			b.box(Vector3(x0 + dir * 5.2 * u, y0 + 2.5 * u - 0.1, zs), Vector3(5.2 / 12.0 + 0.02, 0.2, 1.1))
		b.color(CONC, 0.6).mat("concreto")
		b.box(Vector3(2.6 * dir + 0.75 * dir, y0 + 2.5 - 0.11, zs + 0.5), Vector3(1.5, 0.22, 2.3))
		for s: float in [-0.52, 0.52]:
			b.color(STEEL, 0.3).mat("metal_escovado")
			b.cyl(Vector3(x0, y0 + 0.95, zs + s), Vector3(x0 + dir * 5.2, y0 + 3.45, zs + s), 0.022, 6)
			for i in 4:
				var u := i / 3.0
				b.cyl(Vector3(x0 + dir * 5.2 * u, y0 + 2.5 * u, zs + s), Vector3(x0 + dir * 5.2 * u, y0 + 2.5 * u + 0.95, zs + s), 0.02, 6)
		rail(b, Vector3(2.6 * dir + 1.45 * dir, y0 + 2.5, zs - 0.5), Vector3(2.6 * dir + 1.45 * dir, y0 + 2.5, zs + 1.6), 1.0, 3)
	# colunas da escada e parede de fundo com o número das alturas
	b.color(CONC.darkened(0.08), 0.6).mat("concreto")
	for sx: float in [-3.35, 3.35]:
		b.box(Vector3(sx, 5.0, zs - 0.75), Vector3(0.35, 10.0, 0.35))
	# degraus da plataforma de 1 m
	Props.steps(b, Props.xf(Vector3(3.7, 0, z - 3.9), 180.0), 1.2, 1.0, 5, Color("#aab4c2"))
	parent.add_child(b.node())
	for d: Array in DECKS:
		var l := Label3D.new()
		l.font = load("res://assets/fonts/destaque.ttf")
		l.text = ("%s m" % str(d[0]).replace(".0", "").replace(".", ","))
		l.font_size = 96
		l.pixel_size = 0.0045
		l.modulate = Stage.NAVY
		l.outline_size = 0
		l.position = Vector3(float(d[1]) + float(d[2]) * 0.5 + 0.02, float(d[0]) - 0.13, z + float(d[3]) - 0.9)
		l.rotation.y = PI / 2
		parent.add_child(l)


## Trampolim de salto: base com escada e corrimãos, fulcro regulável e a tábua (nó separado, que gira no fulcro).
## p = ponto do fulcro no chão; h = altura (3 ou 1 m). A tábua aponta para +Z. Devolve o nó da tábua.
static func springboard(parent: Node3D, p: Vector3, h: float) -> Node3D:
	var b := Build.new()
	b.color(Color("#9aa4b4"), 0.5).mat("concreto")
	if h > 2.0:
		b.box(p + Vector3(0, (h - 0.29) * 0.5, -1.5), Vector3(0.9, h - 0.29, 1.2))
		b.box(p + Vector3(0, h - 0.22, -1.4), Vector3(1.3, 0.14, 2.9))
		# escada de marinheiro atrás
		b.color(STEEL, 0.3).mat("metal_escovado")
		for s: float in [-0.25, 0.25]:
			b.cyl(p + Vector3(s, 0, -3.0), p + Vector3(s, h + 0.8, -2.85), 0.025, 6)
		for i in 10:
			b.cyl(p + Vector3(-0.25, 0.28 * (i + 1), -3.0 + 0.012 * i), p + Vector3(0.25, 0.28 * (i + 1), -3.0 + 0.012 * i), 0.018, 5)
	else:
		b.box(p + Vector3(0, (h - 0.15) * 0.5, -1.4), Vector3(1.1, h - 0.15, 2.8))
		Props.steps(b, Props.xf(p + Vector3(0, 0, -2.8), 180.0), 0.8, h - 0.15, 3, Color("#aab4c2"))
	for s: float in [-0.6, 0.6]:
		rail(b, p + Vector3(s, h - 0.15, -2.75), p + Vector3(s, h - 0.15, -0.2), 0.95, 3)
	# fulcro: rolo sobre trilho com a roda de ajuste
	b.color(Color("#3a4254"), 0.5).mat("ferro")
	b.box(p + Vector3(0, h - 0.135, -0.05), Vector3(0.7, 0.03, 0.75))
	b.color(Color("#e8e8ee"), 0.3).mat("cromado")
	b.cyl(p + Vector3(-0.3, h - 0.15 + 0.03, 0.0), p + Vector3(0.3, h - 0.15 + 0.03, 0.0), 0.022, 12)
	b.color(Stage.CORAL, 0.5).mat("plastico")
	b.ring(p + Vector3(0.42, h - 0.1, 0.0), 0.13, 0.022, Vector3.RIGHT, 16, 6)
	parent.add_child(b.node())
	var bb := Build.new()
	bb.color(Color("#d8e2ea"), 0.35).mat("metal_escovado")
	bb.rbox(Vector3(0, -0.02, 1.9), Vector3(0.5, 0.045, 4.9), 0.014)
	bb.color(Stage.TEAL, 0.7).mat("borracha")
	bb.box(Vector3(0, 0.005, 1.9), Vector3(0.46, 0.01, 4.8))
	bb.color(Color.WHITE, 0.7).mat("pintura")
	bb.box(Vector3(0, 0.011, 4.25), Vector3(0.46, 0.004, 0.06))
	var n := bb.node()
	n.position = p + Vector3(0, h - 0.05, 0)
	parent.add_child(n)
	return n


## Fila de chuveiros numa parede baixa de azulejo. Frente para +Z.
static func showers(b: Build, t: Transform3D, n := 4) -> void:
	var old := b.xf
	b.at(t)
	var w := n * 1.1
	b.color(Color("#7fb6cf"), 0.3).mat("polido")
	b.box(Vector3(0, 1.15, -0.1), Vector3(w + 0.3, 2.3, 0.2))
	b.color(Color("#5f97b4"), 0.3).mat("polido")
	b.box(Vector3(0, 0.03, 0.5), Vector3(w + 0.3, 0.06, 1.2))
	for i in n:
		var x := (i - (n - 1) * 0.5) * 1.1
		b.color(STEEL, 0.25).mat("cromado")
		b.cyl(Vector3(x, 1.0, 0.02), Vector3(x, 2.15, 0.02), 0.02, 6)
		b.cyl(Vector3(x, 2.15, 0.02), Vector3(x, 2.1, 0.34), 0.02, 6)
		b.cyl(Vector3(x, 2.1, 0.34), Vector3(x, 2.04, 0.34), 0.07, 10)
		b.ball(Vector3(x - 0.12, 1.1, 0.04), 0.035, 6)
		b.ball(Vector3(x + 0.12, 1.1, 0.04), 0.035, 6)
	b.at(old)


## Banheira de aquecimento redonda, com degraus, água e borda. Devolve o centro da água.
static func hot_tub(b: Build, p: Vector3, r := 1.6) -> void:
	b.color(Color("#dfe6ec"), 0.4).mat("polido")
	b.lathe(p, [[r + 0.25, 0.0], [r + 0.25, 0.62], [r, 0.62], [r, 0.3]], 20)
	b.color(Color("#5cc6e8"), 0.15)
	b.glow = 0.15
	b.lathe(p + Vector3(0, 0.5, 0), [[0.0, 0.0], [r, 0.0]], 20)
	b.glow = 0.0
	Props.steps(b, Props.xf(p + Vector3(0, 0, r + 0.25), 180.0), 1.0, 0.62, 3, Color("#aab4c2"))
	b.color(STEEL, 0.3)
	b.cyl(p + Vector3(0.55, 0, r + 0.3), p + Vector3(0.55, 1.2, r + 0.3), 0.022, 6)
	b.cyl(p + Vector3(0.55, 1.2, r + 0.3), p + Vector3(0.55, 1.2, r - 0.4), 0.022, 6)


## Bancada de juízes ao lado da piscina: estrado em degrau com n cadeiras e uma mureta com o número de cada um.
## Devolve os lugares (para Props.people).
static func judge_stand(b: Build, t: Transform3D, n: int, first := 1) -> Array:
	var old := b.xf
	b.at(t)
	var w := n * 0.95 + 0.4
	b.color(Color("#30364f"), 0.8).mat("carpete")
	b.box(Vector3(0, 0.3, 0), Vector3(w, 0.6, 1.5))
	b.color(Stage.NAVY, 0.6).mat("tecido")
	b.box(Vector3(0, 0.95, 0.72), Vector3(w, 0.7, 0.06))
	b.color(Color("#ffc83d"), 0.6).mat("metal_escovado")
	b.box(Vector3(0, 1.28, 0.72), Vector3(w, 0.04, 0.07))
	Props.steps(b, t * Props.xf(Vector3(w * 0.5 + 0.45, 0, -0.2), -90.0), 0.8, 0.6, 3)
	var seats: Array = []
	for i in n:
		var x := (i - (n - 1) * 0.5) * 0.95
		b.color(Color.WHITE, 0.5).mat("plastico")
		b.box(Vector3(x, 1.02, 0.76), Vector3(0.3, 0.3, 0.01))
		seats.append(Props.chair(b, t * Props.xf(Vector3(x, 0.6, -0.1), 0.0)))
		b.at(t)
		# aparelho de nota de cada juiz
		b.color(Color("#1b1f2c"), 0.4).mat("plastico")
		b.box(Vector3(x, 1.33, 0.6), Vector3(0.3, 0.05, 0.22), Basis(Vector3.RIGHT, 0.3))
	b.at(old)
	return seats


## Números dos juízes na mureta (Label3D): separado porque Build não escreve.
static func judge_numbers(parent: Node3D, t: Transform3D, n: int, first := 1) -> void:
	for i in n:
		var l := Label3D.new()
		l.font = load("res://assets/fonts/destaque.ttf")
		l.text = str(first + i)
		l.font_size = 96
		l.pixel_size = 0.0026
		l.modulate = Stage.NAVY
		l.outline_size = 0
		l.transform = t * Transform3D(Basis.IDENTITY, Vector3((i - (n - 1) * 0.5) * 0.95, 1.02, 0.77))
		parent.add_child(l)


## Borrifador contínuo (agita a superfície para o saltador enxergar a água). dir = para onde joga.
static func spray(parent: Node3D, p: Vector3, dir: Vector3) -> GPUParticles3D:
	var nb := Build.new()
	nb.color(STEEL, 0.3).mat("metal_escovado")
	nb.cyl(p - Vector3(0, 0.12, 0), p, 0.03, 8)
	nb.cyl(p, p + dir.normalized() * 0.12, 0.022, 8)
	parent.add_child(nb.node())
	var g := Fx.burst(parent, "agua", 240)
	g.one_shot = false
	g.explosiveness = 0.0
	g.preprocess = 1.2
	g.lifetime = 1.0
	var m := g.process_material as ParticleProcessMaterial
	m.direction = dir.normalized()
	m.spread = 6.0
	m.initial_velocity_min = 4.2
	m.initial_velocity_max = 5.6
	m.emission_sphere_radius = 0.04
	m.scale_min = 0.3
	m.scale_max = 0.75
	g.position = p
	g.visibility_aabb = AABB(Vector3(-6, -3, -6), Vector3(12, 8, 12))
	g.emitting = Sport.draw_anim
	return g


# ------------------------------------------------------------------ ginásio

## Colchão com capa e faixa lateral. c = centro no chão.
static func mat(b: Build, c: Vector3, s: Vector3, col := MATBLUE, yaw := 0.0) -> void:
	var r := Basis(Vector3.UP, deg_to_rad(yaw))
	b.color(col, 0.85).mat("vinil")
	var rr := minf(0.035, s.y * 0.32)
	b.rbox(c + Vector3(0, s.y * 0.5, 0), s, rr, r)
	b.color(col.darkened(0.25), 0.85).mat("vinil")
	b.rbox(c + Vector3(0, s.y * 0.5, 0), Vector3(s.x + 0.012, s.y * 0.35, s.z + 0.012), minf(rr, s.y * 0.17), r)
	# costura do contorno do tampo
	b.color(col.lightened(0.45), 0.9)
	var ix := s.x * 0.5 - rr - 0.012
	var iz := s.z * 0.5 - rr - 0.012
	var yy := s.y + 0.0006
	b.seam([c + r * Vector3(-ix, yy, -iz), c + r * Vector3(ix, yy, -iz), c + r * Vector3(ix, yy, iz), c + r * Vector3(-ix, yy, iz), c + r * Vector3(-ix, yy, -iz)], Vector3.UP, 0.02, 0.003)


## Mesa de salto: tampo curvo de 1,20 x 0,95 m a h metros, pescoço e base. Centro do tampo em (0, h, z).
static func vault_table(parent: Node3D, z: float, h := 1.25) -> void:
	var b := Build.new()
	# base e coluna
	b.color(Color("#2b3040"), 0.5).mat("metal_pintado")
	b.box(Vector3(0, 0.04, z + 0.15), Vector3(1.1, 0.08, 1.7))
	b.box(Vector3(0, 0.1, z + 0.15), Vector3(0.5, 0.12, 1.2))
	b.color(STEEL, 0.3).mat("cromado")
	b.cyl(Vector3(0, 0.1, z + 0.2), Vector3(0, h - 0.3, z + 0.2), 0.11, 14)
	b.color(Color("#3a4254"), 0.4).mat("metal_pintado")
	b.cyl(Vector3(0, 0.55, z + 0.2), Vector3(0, 0.75, z + 0.2), 0.14, 14)
	# tampo: perfil de lado (língua que desce na frente), extrudado na largura
	b.at(Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(0, h, z)))
	var top := PackedVector2Array()
	# x local = z do mundo (para trás = lado da corrida é negativo)
	for k in 9:
		var u := k / 8.0
		top.append(Vector2(lerpf(0.6, -0.6, u), -0.02 - 0.035 * pow(absf(u * 2.0 - 1.0), 2.0) - (0.16 * smoothstep(0.7, 1.0, u))))
	top.append(Vector2(-0.62, -0.42))
	top.append(Vector2(-0.5, -0.46))
	top.append(Vector2(-0.2, -0.3))
	top.append(Vector2(0.45, -0.26))
	top.append(Vector2(0.6, -0.16))
	b.color(Color("#d8452f"), 0.75).mat("couro")
	b.prism(top, -0.475, 0.475)
	b.at(Transform3D.IDENTITY)
	b.color(Color("#f2efe6"), 0.8).mat("lona")
	b.box(Vector3(0, h - 0.015, z + 0.05), Vector3(0.04, 0.012, 0.9))
	parent.add_child(b.node())


## Trampolim de impulso (tábua curva sobre molas). Devolve o nó, com a origem no chão sob a ponta de trás.
static func vault_board(parent: Node3D, p: Vector3) -> Node3D:
	var b := Build.new()
	b.color(Color("#2a5ad0"), 0.6).mat("metal_pintado")
	b.box(Vector3(0, 0.025, 0), Vector3(0.6, 0.05, 1.2))
	b.color(Color("#8a8f9c"), 0.3).mat("cromado")
	for x: float in [-0.18, 0.0, 0.18]:
		b.cyl(Vector3(x, 0.05, 0.4), Vector3(x, 0.19, 0.4), 0.045, 8)
	for k in 6:
		var u0 := k / 6.0
		var u1 := (k + 1) / 6.0
		var y0 := 0.06 + 0.17 * sin(u0 * PI * 0.5)
		var y1 := 0.06 + 0.17 * sin(u1 * PI * 0.5)
		b.color(Color("#3f6fd8") if k < 5 else Color("#f2efe6"), 0.85).mat("carpete")
		b.box(Vector3(0, (y0 + y1) * 0.5, lerpf(-0.6, 0.6, (u0 + u1) * 0.5)), Vector3(0.6, 0.035, 0.215), Basis(Vector3.RIGHT, -atan2(y1 - y0, 0.2)))
	var n := b.node()
	n.position = p
	parent.add_child(n)
	return n


## Colar de segurança em U em volta do trampolim (obrigatório nos saltos com rondada). Devolve o nó.
static func collar(parent: Node3D, p: Vector3) -> Node3D:
	var b := Build.new()
	mat(b, Vector3(-0.6, 0, 0), Vector3(0.55, 0.2, 1.3), Color("#e8c83a"))
	mat(b, Vector3(0.6, 0, 0), Vector3(0.55, 0.2, 1.3), Color("#e8c83a"))
	mat(b, Vector3(0, 0, 0.92), Vector3(1.75, 0.2, 0.5), Color("#e8c83a"))
	var n := b.node()
	n.position = p
	parent.add_child(n)
	return n


## Pista de corrida de z0 a z1 (1 m de largura), com fita métrica ao lado e marcas de metro em metro.
static func runway(parent: Node3D, z0: float, z1: float) -> void:
	var b := Build.new()
	var L := z1 - z0
	b.color(Color("#2c66c8"), 0.9).mat("carpete")
	b.box(Vector3(0, 0.02, (z0 + z1) * 0.5), Vector3(1.0, 0.04, L))
	b.color(Color("#f2efe6"), 0.8).mat("lona")
	for s: float in [-0.5, 0.5]:
		b.box(Vector3(s, 0.041, (z0 + z1) * 0.5), Vector3(0.04, 0.004, L))
	# fita métrica: amarela com traço a cada metro, mais largo de 5 em 5
	b.color(Color("#f4d64a"), 0.7).mat("lona")
	b.box(Vector3(0.68, 0.006, (z0 + z1) * 0.5), Vector3(0.05, 0.004, L))
	b.color(Color("#20242e"), 0.7).mat("lona")
	for i in int(L) + 1:
		b.box(Vector3(0.68, 0.009, z1 - i), Vector3(0.16 if i % 5 == 0 else 0.07, 0.004, 0.02))
	parent.add_child(b.node())
	for i in range(5, int(L) + 1, 5):
		var l := Label3D.new()
		l.font = load("res://assets/fonts/destaque.ttf")
		l.text = str(i)
		l.font_size = 96
		l.pixel_size = 0.0032
		l.modulate = Color("#f4d64a")
		l.outline_size = 0
		l.position = Vector3(1.0, 0.012, z1 - i)
		l.rotation = Vector3(-PI / 2, PI / 2, 0)
		parent.add_child(l)


## Colchões de chegada: base de 20 cm (6 x 2,5 m) com sobrecolchão, e o corredor em funil pintado (95 cm perto
## da mesa, 150 cm no fim). z0 = começo do colchão. Devolve a altura de cima.
static func landing(parent: Node3D, z0: float, L := 6.0) -> float:
	var b := Build.new()
	mat(b, Vector3(0, 0, z0 + L * 0.5), Vector3(2.5, 0.2, L), Color("#3a8ae0"))
	mat(b, Vector3(0, 0.2, z0 + L * 0.5 - 0.3), Vector3(2.1, 0.1, L - 1.2), Color("#4a9aee"))
	var y := 0.303
	b.color(Color.WHITE, 0.8).mat("lona")
	for s: float in [-1.0, 1.0]:
		var a := Vector3(s * 0.475, y, z0 + 0.35)
		var c := Vector3(s * 0.75, y, z0 + L - 1.0)
		var d := c - a
		b.box((a + c) * 0.5, Vector3(0.05, 0.004, d.length()), Basis(Vector3.UP, atan2(d.x, d.z)))
	b.box(Vector3(0, y, z0 + L - 1.0), Vector3(1.55, 0.004, 0.05))
	# colchões de proteção dos lados da mesa
	mat(b, Vector3(-1.6, 0, z0 - 1.0), Vector3(1.2, 0.12, 2.0), Color("#3a8ae0"))
	mat(b, Vector3(1.6, 0, z0 - 1.0), Vector3(1.2, 0.12, 2.0), Color("#3a8ae0"))
	parent.add_child(b.node())
	return 0.3


## Meia largura do corredor de chegada a d metros do começo do colchão.
static func corridor_half(d: float, L := 6.0) -> float:
	return lerpf(0.475, 0.75, clampf((d - 0.35) / (L - 1.35), 0.0, 1.0))


## Paralelas assimétricas com cabos e colchões. Frente para +Z.
static func uneven_bars(b: Build, t: Transform3D) -> void:
	var old := b.xf
	b.at(t)
	mat(b, Vector3(0, 0, 0), Vector3(2.6, 0.2, 5.0), Color("#3a8ae0"))
	b.at(t)
	for bar: Array in [[2.5, 0.9], [1.7, -0.9]]:
		var y: float = bar[0]
		var z: float = bar[1]
		b.color(STEEL, 0.3).mat("cromado")
		for s: float in [-1.2, 1.2]:
			b.cyl(Vector3(s, 0.2, z), Vector3(s, y, z), 0.035, 8)
			b.cyl(Vector3(s, y * 0.9, z), Vector3(s * 2.3, 0.02, z + signf(z) * 2.6), 0.008, 4)
		b.color(Color("#e8d8b0"), 0.5).mat("madeira")
		b.cyl(Vector3(-1.2, y, z), Vector3(1.2, y, z), 0.022, 8)
	b.at(old)


## Trave de equilíbrio (5 m, 1,25 m de altura) com colchões.
static func beam(b: Build, t: Transform3D) -> void:
	var old := b.xf
	b.at(t)
	mat(b, Vector3(0, 0, 0), Vector3(3.0, 0.2, 7.0), Color("#3a8ae0"))
	b.at(t)
	b.color(Color("#d8c9a2"), 0.8).mat("couro")
	b.rbox(Vector3(0, 1.37, 0), Vector3(0.1, 0.16, 5.0), 0.022)
	b.color(STEEL, 0.3).mat("cromado")
	for z: float in [-2.0, 2.0]:
		b.cyl(Vector3(0, 0.2, z), Vector3(0, 1.3, z), 0.04, 8)
		b.box(Vector3(0, 0.22, z), Vector3(0.9, 0.04, 0.1))
	b.at(old)


## Tablado de solo (12 x 12 m com a borda de 1 m).
static func floor_area(b: Build, c: Vector3, s := 12.0) -> void:
	b.color(Color("#d9dde6"), 0.9).mat("espuma")
	b.box(c + Vector3(0, 0.06, 0), Vector3(s + 2.0, 0.12, s + 2.0))
	b.color(Color("#2c66c8"), 0.9).mat("carpete")
	b.box(c + Vector3(0, 0.125, 0), Vector3(s, 0.006, s))
	b.color(Color.WHITE, 0.8).mat("lona")
	for k: float in [-1.0, 1.0]:
		b.box(c + Vector3(k * s * 0.5, 0.13, 0), Vector3(0.05, 0.004, s))
		b.box(c + Vector3(0, 0.13, k * s * 0.5), Vector3(s, 0.004, 0.05))


## Bancada elevada de juízes: estrado com saia e mesa de oficiais com gente. Devolve os lugares.
static func judge_riser(parent: Node3D, t: Transform3D, w := 4.0, txt := "JUÍZES", h := 0.5) -> Array:
	var b := Build.new()
	b.at(t)
	b.color(Color("#30364f"), 0.8).mat("carpete")
	b.box(Vector3(0, h * 0.5, -0.2), Vector3(w + 1.0, h, 2.4))
	b.color(Stage.CORAL, 0.6).mat("metal_escovado")
	b.box(Vector3(0, h - 0.03, 1.005), Vector3(w + 1.0, 0.06, 0.01))
	Props.steps(b, t * Props.xf(Vector3(w * 0.5 + 0.9, 0, -0.2), -90.0), 0.9, h, 2)
	parent.add_child(b.node())
	return Props.officials(parent, t * Props.xf(Vector3(0, h, 0.2), 0.0), w, {"txt": txt, "mon": 2})


## Colchões de chão em volta de um trampolim de ginástica (quadro de fw x fd metros centrado em c) e os
## colchões grossos nas pontas. Devolve os lugares dos quatro observadores (em pé, nos cantos, olhando a lona).
static func tramp_surround(b: Build, c: Vector3, fw := 3.1, fd := 5.3) -> Array:
	for s: float in [-1.0, 1.0]:
		mat(b, c + Vector3(s * (fw * 0.5 + 1.05), 0, 0), Vector3(2.0, 0.12, fd + 5.0), Color("#3fae6a"))
		mat(b, c + Vector3(0, 0, s * (fd * 0.5 + 3.3)), Vector3(fw + 0.1, 0.12, 1.6), Color("#3fae6a"))
	var seats: Array = []
	# o canto mais perto da câmera de TV (-x, +z) fica livre: esse observador vai para o meio do lado
	for q: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, -0.1)]:
		var p := c + Vector3(q.x * (fw * 0.5 + 0.75), 0.12, q.y * (fd * 0.5 - 0.6))
		seats.append(Props.facing(p, c))
	return seats
