class_name PropsQuadra
extends RefCounted
## Entorno das quadras de basquete (5x5 e 3x3) e de vôlei (quadra e praia): mesa de súmula, bancos com reservas,
## toalhas e garrafas, técnicos, fotógrafos, placar físico, juízes de linha com bandeira, área de aquecimento,
## carrinho de bolas, cerca e bandeiras de vento da praia. Giros em graus; a frente das peças olha para +Z.

const WHITE := Color("#f2f2ee")


## Toalha dobrada sobre o assento (ou pendurada no encosto). t = lugar de quem senta.
static func towel(b: Build, t: Transform3D, col := WHITE, hang := false) -> void:
	var old := b.xf
	b.at(t)
	b.color(col, 0.95).mat("tecido")
	if hang:
		b.rbox(Vector3(0, 0.62, -0.22), Vector3(0.34, 0.02, 0.10), 0.008)
		b.rbox(Vector3(0, 0.50, -0.27), Vector3(0.34, 0.26, 0.016), 0.006)
	else:
		b.rbox(Vector3(0.02, 0.47, 0.02), Vector3(0.30, 0.03, 0.22), 0.01)
	b.at(old)


## Banco de reservas: cadeiras, toalhas, garrafas, caixa térmica e reservas sentados; técnico de pé na frente.
## n = cadeiras. Devolve os lugares livres (para mais gente).
static func team_bench(parent: Node3D, t: Transform3D, w: float, col: Color, sd: int, coach := true) -> void:
	var b := Build.new()
	var seats := Props.bench(b, t, w, col)
	var sit: Array = []
	for i in seats.size():
		var st: Transform3D = seats[i]
		if i % 3 == 2:
			towel(b, st, WHITE if i % 2 == 0 else col.lightened(0.5))
		else:
			sit.append(st)
			if i % 2 == 0:
				towel(b, st, WHITE, true)
		Props.bottle(b, (st * Transform3D(Basis.IDENTITY, Vector3(0.16, 0, 0.42))).origin, Props.TEAL if i % 2 == 0 else col)
	Props.cooler(b, t * Transform3D(Basis.IDENTITY, Vector3(w * 0.5 + 0.6, 0, 0.1)), col)
	Props.bucket(b, t * Transform3D(Basis.IDENTITY, Vector3(-w * 0.5 - 0.5, 0, 0.2)))
	parent.add_child(b.node())
	Props.people(parent, sit, true, sd)
	if coach:
		Props.people(parent, [t * Transform3D(Basis.IDENTITY, Vector3(w * 0.15, 0, 1.3))], false, sd + 7)


## Carrinho de bolas (gaiola com rodinhas) com bolas dentro.
static func ball_cart(b: Build, t: Transform3D, ball_col: Color, ball_col2: Color) -> void:
	var old := b.xf
	b.at(t)
	b.color(Props.STEEL, 0.4).mat("metal_pintado")
	for q: Vector2 in [Vector2(-0.35, -0.25), Vector2(0.35, -0.25), Vector2(-0.35, 0.25), Vector2(0.35, 0.25)]:
		b.cyl(Vector3(q.x, 0.08, q.y), Vector3(q.x, 0.95, q.y), 0.012, 6)
		b.color(Color("#1a1c22"), 0.6).mat("borracha")
		b.cyl(Vector3(q.x - 0.02, 0.045, q.y), Vector3(q.x + 0.02, 0.045, q.y), 0.04, 10)
		b.color(Props.STEEL, 0.4).mat("metal_pintado")
	for y: float in [0.15, 0.55, 0.95]:
		b.tube([Vector3(-0.35, y, -0.25), Vector3(0.35, y, -0.25), Vector3(0.35, y, 0.25), Vector3(-0.35, y, 0.25), Vector3(-0.35, y, -0.25)], 0.008, 5)
	for i in 10:
		var p := Vector3(-0.24 + (i % 3) * 0.24, 0.27 + (i / 3) * 0.2, -0.12 + ((i / 3) % 2) * 0.22)
		b.color(ball_col if i % 2 == 0 else ball_col2, 0.5).mat("couro")
		b.ball(p, 0.105, 10)
	b.at(old)


## Juiz de linha de pé com a bandeira (figurante). Devolve o nó da bandeira.
static func line_judge(parent: Node3D, b: Build, t: Transform3D, sd: int) -> void:
	Props.people(parent, [t], false, sd)
	var f := PropsCampo.flag(Color("#e02a2a") if sd % 2 == 0 else Color("#ffd23d"))
	parent.add_child(f)
	f.transform = Transform3D(t.basis * Basis(Vector3.FORWARD, 0.25), t.origin + t.basis * Vector3(-0.34, 0.95, 0.12))


## Quadrado de aquecimento pintado no piso (3 x 3 m) num canto da zona livre.
static func warm_square(parent: Node3D, c: Vector3, col: Color) -> void:
	Stage.lines(parent, [["r", c.x - 1.5, c.z - 1.5, c.x + 1.5, c.z + 1.5]], 0.05, col, 0.012)


## Bandeira num mastro que tremula na direção do vento (pano em quadros que seguem `dir`). Devolve o nó do pano.
static func wind_flag(parent: Node3D, p: Vector3, col: Color, h := 4.5) -> Node3D:
	var b := Build.new()
	b.color(Color("#d8dbe2"), 0.35).mat("metal_escovado")
	b.cyl(p, p + Vector3.UP * h, 0.035, 8)
	b.ball(p + Vector3.UP * (h + 0.04), 0.05, 8)
	b.color(Color("#3a4058"), 0.6).mat("concreto")
	b.cyl(p + Vector3(0, -0.02, 0), p + Vector3(0, 0.12, 0), 0.22, 12)
	parent.add_child(b.node())
	var c := Build.new()
	# pano em seis tiras com ondas: o nó gira em Y para o vento
	for i in 6:
		var x0 := i * 0.22
		c.color(col if i % 2 == 0 else col.lightened(0.25), 0.9).mat("tecido")
		c.box(Vector3(x0 + 0.11, -0.45, sin(i * 1.3) * 0.05), Vector3(0.22, 0.9, 0.01), Basis(Vector3.UP, cos(i * 1.3) * 0.35))
	var n := c.node()
	n.position = p + Vector3.UP * (h - 0.05)
	parent.add_child(n)
	return n


## Cerca baixa de lona esticada em postes (arena de praia), de a até c.
static func fence(b: Build, a: Vector3, c: Vector3, col: Color, h := 1.0) -> void:
	var L := a.distance_to(c)
	var n := maxi(1, int(L / 2.5))
	var d := (c - a) / n
	for i in n + 1:
		var p := a + d * i
		b.color(Props.STEEL, 0.4).mat("galvanizado")
		b.cyl(p, p + Vector3.UP * (h + 0.05), 0.025, 6)
	var yaw := atan2(d.x, d.z)
	b.color(col, 0.85).mat("lona")
	b.box((a + c) * 0.5 + Vector3.UP * (h * 0.55), Vector3(0.012, h * 0.8, L), Basis(Vector3.UP, yaw))
	b.color(Color.WHITE, 0.7).mat("lona")
	b.box((a + c) * 0.5 + Vector3.UP * (h * 0.94), Vector3(0.014, 0.06, L), Basis(Vector3.UP, yaw))
