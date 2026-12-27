class_name PropsRaias
extends RefCounted
## Peças das provas de raia: raia de remo e canoagem (torre de chegada, pontão de largada, torre do alinhador com
## semáforo, placas de distância, lancha do árbitro, garagem de barcos) e piscina de natação (blocos de partida,
## placas de toque, bandeirolas de costas, corda de saída falsa, cadeiras dos juízes, cestos).
## Tudo em Build, como em Props. Giros em graus; a frente das peças olha para +Z.

const WHITE := Color("#f2f4f8")
const STEEL := Color("#8b93ad")
const DARK := Color("#15192c")
const WOOD := Color("#8a6a48")


# ------------------------------------------------------------------ raia de remo e canoagem

## Torre de chegada de três andares, com vidro para a raia (+Z), escada externa, antena e câmera de foto-chegada.
static func finish_tower(parent: Node3D, p: Vector3) -> void:
	var b := Build.new()
	b.at(Transform3D(Basis.IDENTITY, p))
	b.color(Color("#e9ecf2"), 0.7).mat("pintura")
	b.box(Vector3(0, 5.6, 0), Vector3(6.0, 11.2, 5.0))
	b.color(Stage.NAVY, 0.6).mat("metal_pintado")
	for y: float in [3.6, 7.2, 10.9]:
		b.box(Vector3(0, y, 0), Vector3(6.5, 0.28, 5.5))
	b.color(Color("#9ad4e8"), 0.12).mat("polido")
	for y: float in [2.2, 5.6, 9.2]:
		b.box(Vector3(0, y, 2.52), Vector3(5.2, 1.7, 0.06))
		b.box(Vector3(3.02, y, 0.4), Vector3(0.06, 1.7, 3.4))
	b.color(Stage.CORAL, 0.6).mat("metal_pintado")
	b.box(Vector3(0, 11.5, 0), Vector3(7.0, 0.5, 6.0))
	b.color(STEEL, 0.4).mat("galvanizado")
	b.cyl(Vector3(1.5, 11.7, -1.2), Vector3(1.5, 15.5, -1.2), 0.05, 6)
	b.cyl(Vector3(0.9, 14.6, -1.2), Vector3(2.1, 14.6, -1.2), 0.02, 5)
	b.ball(Vector3(-1.6, 12.2, 0.4), 0.55, 10, Vector3(1, 0.5, 1))
	# escada externa do lado da largada
	for k in 3:
		var y0 := k * 3.6
		b.color(STEEL, 0.5).mat("galvanizado")
		b.box(Vector3(-3.7, y0 + 1.8, 0.0), Vector3(1.0, 0.08, 4.4), Basis(Vector3.RIGHT, (0.68 if k % 2 == 0 else -0.68)))
		b.box(Vector3(-3.7, y0 + 3.6, 2.0 if k % 2 == 0 else -2.0), Vector3(1.2, 0.08, 1.2))
		b.cyl(Vector3(-4.25, y0, -2.2), Vector3(-4.25, y0 + 4.7, -2.2), 0.04, 5)
		b.cyl(Vector3(-4.25, y0, 2.2), Vector3(-4.25, y0 + 4.7, 2.2), 0.04, 5)
	# varanda da foto-chegada, alinhada com a linha
	b.color(DARK, 0.5).mat("metal_pintado")
	b.box(Vector3(0, 7.3, 3.2), Vector3(2.2, 0.1, 1.4))
	b.color(STEEL, 0.4).mat("galvanizado")
	for x: float in [-1.1, 1.1]:
		b.cyl(Vector3(x, 7.3, 3.9), Vector3(x, 8.3, 3.9), 0.025, 5)
	b.cyl(Vector3(-1.1, 8.3, 3.9), Vector3(1.1, 8.3, 3.9), 0.025, 5)
	Props.tv_cam(b, Props.xf(Vector3(0, 7.35, 3.3), 0.0), 1.2, 0.25)
	parent.add_child(b.node())
	Stage.label(parent, "CHEGADA", p + Vector3(0, 11.5, 3.02), 0.42, Color.WHITE)
	Stage.label(parent, "JOGOS MUNDIAIS 2028", p + Vector3(0, 3.6, 2.77), 0.2, Stage.GOLD)


## Postes da linha de chegada (um de cada lado da raia) e boias grandes na linha.
static func finish_line(b: Build, half: float, lane: float) -> void:
	for sg: float in [-1.0, 1.0]:
		var p := Vector3(0, 0, sg * (half + 1.6))
		b.color(WHITE, 0.5).mat("metal_pintado")
		b.cyl(p, p + Vector3.UP * 5.0, 0.09, 8)
		for k in 5:
			b.color(Stage.CORAL if k % 2 == 0 else WHITE, 0.5).mat("metal_pintado")
			b.cyl(p + Vector3.UP * k, p + Vector3.UP * (k + 1.0), 0.1, 8)
		b.color(Stage.CORAL, 0.6).mat("metal_pintado")
		b.box(p + Vector3(0, 5.3, 0), Vector3(0.9, 0.6, 0.04))
		b.color(Color("#3a4058"), 0.8).mat("concreto")
		b.box(p + Vector3(0, -0.1, 0), Vector3(1.6, 0.5, 1.6))
	for k in 9:
		b.color(Stage.CORAL, 0.45).mat("plastico")
		b.ball(Vector3(0, 0.12, (k - 4) * lane), 0.3, 10)


## Pontão de largada: passarela atravessada atrás das popas, um braço por raia e a rampa até a margem.
## x = popa dos barcos. Devolve os lugares de quem segura cada barco (sentado na ponta do braço).
static func start_pontoon(b: Build, x: float, lane: float, bank_z: float) -> Array:
	var half := 4.0 * lane
	var seats: Array = []
	b.color(Color("#c9c3b4"), 0.85).mat("madeira")
	b.box(Vector3(x - 3.6, 0.2, 0), Vector3(2.4, 0.4, half * 2.0 + 3.0))
	b.color(Color("#3a6ea8"), 0.6).mat("plastico")
	b.box(Vector3(x - 3.6, 0.05, 0), Vector3(2.5, 0.2, half * 2.0 + 3.1))
	for k in 8:
		var z := (k - 3.5) * lane
		b.color(Color("#c9c3b4"), 0.85).mat("madeira")
		b.box(Vector3(x - 1.3, 0.2, z), Vector3(2.3, 0.36, 0.9))
		b.color(Stage.NAVY, 0.6).mat("plastico")
		b.box(Vector3(x - 2.7, 0.75, z + 0.75), Vector3(0.08, 0.7, 0.9))
		seats.append(Props.xf(Vector3(x - 0.5, 0.06, z), 90.0))
	# guarda-corpo da passarela e rampa
	b.color(STEEL, 0.4).mat("galvanizado")
	var zz := -half - 1.5
	while zz < half + 1.5:
		b.cyl(Vector3(x - 4.75, 0.4, zz), Vector3(x - 4.75, 1.4, zz), 0.025, 5)
		zz += 3.0
	b.cyl(Vector3(x - 4.75, 1.4, -half - 1.5), Vector3(x - 4.75, 1.4, half + 1.5), 0.025, 5)
	b.color(Color("#c9c3b4"), 0.85).mat("madeira")
	b.box(Vector3(x - 3.6, 0.28, (bank_z - half - 1.5) * 0.5), Vector3(1.6, 0.16, absf(bank_z + half + 1.5)))
	return seats


## Torre do alinhador na largada, sobre estacas, com o semáforo virado para a raia. Devolve {red, green}.
static func starter_hut(parent: Node3D, p: Vector3) -> Dictionary:
	var b := Build.new()
	b.at(Transform3D(Basis.IDENTITY, p))
	b.color(STEEL, 0.5).mat("galvanizado")
	for x: float in [-1.2, 1.2]:
		for z: float in [-1.2, 1.2]:
			b.cyl(Vector3(x, -1.0, z), Vector3(x, 3.2, z), 0.08, 6)
	b.cyl(Vector3(-1.2, 0.3, -1.2), Vector3(1.2, 3.0, -1.2), 0.03, 5)
	b.cyl(Vector3(-1.2, 0.3, 1.2), Vector3(1.2, 3.0, 1.2), 0.03, 5)
	b.color(Color("#e9ecf2"), 0.7).mat("pintura")
	b.box(Vector3(0, 3.3, 0), Vector3(3.2, 0.2, 3.2))
	b.box(Vector3(0, 4.5, -0.5), Vector3(2.6, 2.2, 1.8))
	b.color(Color("#9ad4e8"), 0.12).mat("polido")
	b.box(Vector3(0, 4.7, 0.42), Vector3(2.2, 1.1, 0.05))
	b.color(Stage.CORAL, 0.6).mat("metal_pintado")
	b.box(Vector3(0, 5.75, -0.3), Vector3(3.2, 0.2, 2.6))
	b.color(STEEL, 0.4).mat("galvanizado")
	for x: float in [-1.55, 1.55]:
		b.cyl(Vector3(x, 3.4, 1.55), Vector3(x, 4.4, 1.55), 0.025, 5)
	b.cyl(Vector3(-1.55, 4.4, 1.55), Vector3(1.55, 4.4, 1.55), 0.025, 5)
	# semáforo
	b.color(DARK, 0.5).mat("metal_pintado")
	b.cyl(Vector3(2.2, -1.0, 1.4), Vector3(2.2, 5.2, 1.4), 0.07, 6)
	b.box(Vector3(2.2, 5.9, 1.4), Vector3(0.9, 1.8, 0.5))
	b.color(Color(0.12, 0.12, 0.14), 0.4).mat("tela")
	b.ball(Vector3(2.2, 6.3, 1.66), 0.3, 10, Vector3(1, 1, 0.3))
	b.ball(Vector3(2.2, 5.5, 1.66), 0.3, 10, Vector3(1, 1, 0.3))
	parent.add_child(b.node())
	var out := {}
	for e: Array in [["red", Color("#ff2a1e"), 6.3], ["green", Color("#35f06a"), 5.5]]:
		var g := Build.new()
		g.at(Transform3D(Basis.IDENTITY, p))
		g.color(e[1], 0.3).mat("polido")
		g.glow = 3.0
		g.ball(Vector3(2.2, float(e[2]), 1.7), 0.31, 10, Vector3(1, 1, 0.3))
		var n := g.node(null, false)
		n.visible = false
		parent.add_child(n)
		out[e[0]] = n
	Props.people(parent, [Props.xf(p + Vector3(-0.5, 3.4, 0.9), 0.0)], false, 31)
	return out


## Placa de distância sobre dois postes na água, com o número dos dois lados.
static func dist_sign(parent: Node3D, b: Build, p: Vector3, text: String) -> void:
	b.color(STEEL, 0.5).mat("galvanizado")
	for x: float in [-2.4, 2.4]:
		b.cyl(p + Vector3(x, -1.0, 0), p + Vector3(x, 5.6, 0), 0.1, 6)
	b.color(Stage.NAVY, 0.6).mat("metal_pintado")
	b.box(p + Vector3(0, 4.4, 0), Vector3(5.8, 2.4, 0.16))
	b.color(Stage.CORAL, 0.6).mat("metal_pintado")
	b.box(p + Vector3(0, 3.1, 0), Vector3(5.8, 0.18, 0.18))
	Stage.label(parent, text, p + Vector3(0, 4.45, 0.09), 1.7, Color.WHITE, Vector3.ZERO, "numero")
	Stage.label(parent, text, p + Vector3(0, 4.45, -0.09), 1.7, Color.WHITE, Vector3(0, 180, 0), "numero")


## Lancha do árbitro (catamarã baixo com cabine aberta e bandeiras). Proa em +X. Devolve o nó, para andar atrás do pelotão.
static func launch_boat(parent: Node3D) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	var b := Build.new()
	b.at(Transform3D(Basis(Vector3.UP, PI / 2), Vector3.ZERO))
	b.color(WHITE, 0.4).mat("polido")
	for s: float in [-1.0, 1.0]:
		b.at(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0, -0.15, s * 1.1)))
		Gear.hull(b, 7.0, 0.8, 0.7, true, 1.3)
	b.at(Transform3D.IDENTITY)
	b.color(Color("#dfe3ea"), 0.6).mat("polido")
	b.box(Vector3(-0.2, 0.62, 0), Vector3(5.0, 0.12, 2.9))
	b.color(Stage.NAVY, 0.6).mat("borracha")
	b.box(Vector3(-0.2, 0.52, 0), Vector3(5.1, 0.1, 3.0))
	b.color(STEEL, 0.4).mat("metal_escovado")
	for x: float in [-2.2, 0.8]:
		for z: float in [-1.3, 1.3]:
			b.cyl(Vector3(x, 0.68, z), Vector3(x, 2.5, z), 0.035, 6)
	b.color(Stage.CORAL, 0.7).mat("lona")
	b.box(Vector3(-0.7, 2.55, 0), Vector3(3.4, 0.08, 3.0))
	b.color(DARK, 0.5).mat("plastico")
	b.box(Vector3(0.9, 1.15, 0), Vector3(0.5, 0.9, 1.2))
	b.box(Vector3(-2.75, 0.9, 0), Vector3(0.5, 0.7, 0.6))
	b.color(STEEL, 0.4).mat("metal_escovado")
	b.cyl(Vector3(2.2, 0.68, 0), Vector3(2.2, 1.6, 0), 0.03, 5)
	b.cyl(Vector3(2.2, 1.6, -1.3), Vector3(2.2, 1.6, 1.3), 0.03, 5)
	# bandeira branca erguida do árbitro e bandeira vermelha recolhida
	b.cyl(Vector3(1.6, 0.68, 1.2), Vector3(1.6, 3.4, 1.2), 0.02, 5)
	b.color(WHITE, 0.7).mat("tecido")
	b.box(Vector3(1.6, 3.1, 0.85), Vector3(0.02, 0.5, 0.7))
	n.add_child(b.node())
	Stage.label(n, "ÁRBITRO", Vector3(-0.7, 2.3, 1.52), 0.3, Color.WHITE)
	Props.people(n, [Props.xf(Vector3(1.5, 0.68, 0.3), 90.0), Props.xf(Vector3(0.3, 0.68, -0.5), 90.0)], false, 41)
	return n


## Garagem de barcos: galpão com quatro portões abertos para +Z, barcos nos cavaletes dentro e na frente.
static func boathouse(parent: Node3D, p: Vector3) -> void:
	var b := Build.new()
	b.at(Transform3D(Basis.IDENTITY, p))
	var W := 40.0
	var Dp := 14.0
	b.color(Color("#d9d2c2"), 0.85).mat("pintura")
	b.box(Vector3(0, 3.0, -Dp), Vector3(W, 6.0, 0.4))
	for x: float in [-W * 0.5, W * 0.5]:
		b.box(Vector3(x, 3.0, -Dp * 0.5), Vector3(0.4, 6.0, Dp))
	for k in 5:
		b.box(Vector3(-W * 0.5 + k * W / 4.0, 3.0, 0), Vector3(0.9, 6.0, 0.5))
	b.box(Vector3(0, 5.4, 0), Vector3(W, 1.2, 0.5))
	b.color(Color("#1d2230"), 0.9).mat("concreto")
	b.box(Vector3(0, 0.03, -Dp * 0.5), Vector3(W, 0.06, Dp))
	b.box(Vector3(0, 2.4, -Dp + 0.3), Vector3(W - 1.0, 4.8, 0.1))
	b.color(Stage.NAVY, 0.6).mat("galvanizado")
	# telhado de duas águas
	b.quad(Vector3(-W * 0.5 - 0.6, 6.0, 0.9), Vector3(W * 0.5 + 0.6, 6.0, 0.9), Vector3(W * 0.5 + 0.6, 8.2, -Dp * 0.5), Vector3(-W * 0.5 - 0.6, 8.2, -Dp * 0.5))
	b.quad(Vector3(-W * 0.5 - 0.6, 8.2, -Dp * 0.5), Vector3(W * 0.5 + 0.6, 8.2, -Dp * 0.5), Vector3(W * 0.5 + 0.6, 6.0, -Dp - 0.9), Vector3(-W * 0.5 - 0.6, 6.0, -Dp - 0.9))
	b.color(Stage.CORAL, 0.6).mat("metal_pintado")
	b.box(Vector3(0, 6.05, 0.3), Vector3(W + 1.2, 0.25, 0.3))
	# cavaletes com barcos: dentro de cada portão e no pátio
	var cols := [Color("#f0c030"), Color("#e8332e"), Color("#2457c8"), Color("#f2f4f8"), Color("#17c3b2"), Color("#1b1f33")]
	var ci := 0
	for k in 4:
		var cx := -W * 0.5 + (k + 0.5) * W / 4.0
		b.at(Transform3D(Basis.IDENTITY, p))
		b.color(STEEL, 0.5).mat("galvanizado")
		for z: float in [-3.0, -9.0]:
			for x: float in [-2.6, 2.6]:
				b.cyl(Vector3(cx + x, 0, z), Vector3(cx + x, 4.4, z), 0.05, 5)
				for y: float in [1.0, 2.2, 3.4]:
					b.cyl(Vector3(cx + x, y, z), Vector3(cx + x + (1.6 if x < 0 else -1.6), y, z), 0.035, 5)
		for side: float in [-1.0, 1.0]:
			for y: float in [1.0, 2.2, 3.4]:
				var no_rack := Barcos.seco("skiff", cols[ci % cols.size()], Color("#f2f3f5"))
				no_rack.position = p + Vector3(cx + side * 1.8, y + 0.05, -6.0)
				parent.add_child(no_rack)
				ci += 1
	# pátio: cavaletes baixos com barcos virados e um pontão de embarque
	for k in 5:
		b.at(Transform3D(Basis(Vector3.UP, 0.12 * (k - 2)), p + Vector3(-14.0 + k * 7.0, 0.0, 5.5)))
		b.color(WOOD, 0.8).mat("madeira")
		for z: float in [-2.0, 2.0]:
			b.box(Vector3(0, 0.45, z), Vector3(1.1, 0.06, 0.08))
			b.cyl(Vector3(-0.45, 0, z), Vector3(-0.3, 0.45, z), 0.03, 5)
			b.cyl(Vector3(0.45, 0, z), Vector3(0.3, 0.45, z), 0.03, 5)
		var virado := Barcos.seco("skiff" if k % 2 == 0 else "k1", cols[(k + 2) % cols.size()], Color("#f2f3f5"))
		virado.transform = Transform3D(Basis(Vector3.UP, 0.12 * (k - 2)) * Basis(Vector3.FORWARD, PI), p + Vector3(-14.0 + k * 7.0, 0.74 if k % 2 == 0 else 0.80, 5.5))
		parent.add_child(virado)
	parent.add_child(b.node())
	Stage.label(parent, "GARAGEM DE BARCOS", p + Vector3(0, 5.4, 0.27), 0.8, Color("#1b1f33"))
	Props.people(parent, [Props.xf(p + Vector3(-9, 0, 3.4), 20.0), Props.xf(p + Vector3(-8.2, 0, 3.8), -150.0), Props.xf(p + Vector3(6.0, 0, 8.0), 180.0), Props.xf(p + Vector3(13.5, 0, 3.0), 60.0)], false, 17)


## Pontão de embarque na água, na frente da garagem.
static func boarding_dock(b: Build, p: Vector3, w := 26.0) -> void:
	b.color(Color("#c9c3b4"), 0.85).mat("madeira")
	b.box(p + Vector3(0, 0.12, 0), Vector3(w, 0.3, 3.0))
	b.color(Color("#3a6ea8"), 0.6).mat("plastico")
	b.box(p + Vector3(0, 0.0, 0), Vector3(w + 0.1, 0.2, 3.1))
	b.color(Color("#c9c3b4"), 0.85).mat("madeira")
	for x: float in [-w * 0.3, w * 0.3]:
		b.box(p + Vector3(x, 0.3, -3.5), Vector3(1.8, 0.14, 4.6), Basis(Vector3.RIGHT, -0.08))


## Telão flutuante numa balsa. Devolve o placar (para Props.board_text).
static func floating_board(parent: Node3D, p: Vector3, title: String) -> Dictionary:
	var b := Build.new()
	b.color(Color("#3a4058"), 0.8).mat("plastico")
	b.box(p + Vector3(0, 0.1, -0.2), Vector3(13.5, 0.6, 4.0))
	b.color(STEEL, 0.5).mat("galvanizado")
	for x: float in [-5.5, 0.0, 5.5]:
		b.cyl(p + Vector3(x, 0.4, -1.6), p + Vector3(x, 5.5, -0.3), 0.07, 6)
	parent.add_child(b.node())
	return Props.scoreboard(parent, Props.xf(p + Vector3(0, 0.4, 0)), 12.0, 5.2, 1.2, title)


# ------------------------------------------------------------------ piscina de natação

## Bloco de partida: pedestal, plataforma inclinada com apoio traseiro regulável, barra de costas e alto-falante.
## A água fica em +Z da peça; o pé do bloco fica na borda (z = 0).
static func start_block(b: Build, t: Transform3D, top := Stage.CORAL) -> void:
	var old := b.xf
	b.at(t)
	b.color(Color("#c9ced8"), 0.35).mat("metal_escovado")
	b.rbox(Vector3(0, 0.25, -0.42), Vector3(0.34, 0.5, 0.4), 0.05)
	b.box(Vector3(0, 0.03, -0.42), Vector3(0.6, 0.06, 0.74))
	var tilt := Basis(Vector3.RIGHT, 0.17)
	b.color(WHITE, 0.5).mat("plastico")
	b.rbox(Vector3(0, 0.62, -0.38), Vector3(0.56, 0.12, 0.8), 0.03, tilt)
	b.color(top, 0.9).mat("borracha")
	b.box(Vector3(0, 0.69, -0.38), Vector3(0.52, 0.02, 0.76), tilt)
	# apoio traseiro (cunha regulável)
	b.color(DARK, 0.6).mat("plastico")
	b.box(Vector3(0, 0.80, -0.62), Vector3(0.5, 0.05, 0.2), Basis(Vector3.RIGHT, -0.55))
	b.color(STEEL, 0.4).mat("metal_escovado")
	for x: float in [-0.27, 0.27]:
		b.cyl(Vector3(x, 0.70, -0.7), Vector3(x, 0.70, -0.1), 0.012, 5)
	# barras de costas e alças
	b.color(Color("#d8dce6"), 0.3).mat("cromado")
	b.tube([Vector3(-0.2, 0.55, 0.0), Vector3(-0.2, 0.42, 0.16), Vector3(0.2, 0.42, 0.16), Vector3(0.2, 0.55, 0.0)], 0.016, 6)
	b.tube([Vector3(-0.26, 0.5, -0.05), Vector3(-0.26, 0.3, 0.1)], 0.014, 5)
	b.tube([Vector3(0.26, 0.5, -0.05), Vector3(0.26, 0.3, 0.1)], 0.014, 5)
	# alto-falante de partida e luz de reação
	b.color(DARK, 0.5).mat("plastico")
	b.box(Vector3(0, 0.3, -0.63), Vector3(0.2, 0.14, 0.04))
	b.at(old)


## Placa de toque (painel amarelo na parede) na cabeceira. A face olha para +Z da peça.
static func touch_pad(b: Build, t: Transform3D, w := 2.38) -> void:
	var old := b.xf
	b.at(t)
	b.color(Color("#ffd23d"), 0.5).mat("plastico")
	b.box(Vector3(0, -0.33, 0.012), Vector3(w, 0.9, 0.024))
	b.color(DARK, 0.5).mat("plastico")
	b.box(Vector3(0, -0.33, 0.026), Vector3(0.04, 0.5, 0.004))
	b.box(Vector3(0, -0.33, 0.026), Vector3(0.5, 0.04, 0.004))
	b.at(old)


## Varal sobre a piscina entre dois postes (bandeirolas de costas ou corda de saída falsa).
## flags = true pendura bandeirolas triangulares alternadas.
static func span_line(b: Build, a: Vector3, c: Vector3, h := 1.8, flags := true) -> void:
	b.color(STEEL, 0.4).mat("metal_escovado")
	for p: Vector3 in [a, c]:
		b.cyl(p, p + Vector3.UP * h, 0.035, 6)
		b.box(p + Vector3(0, 0.02, 0), Vector3(0.35, 0.04, 0.35))
	var n := maxi(2, int(a.distance_to(c) / 0.45))
	var pts: Array = []
	for i in n + 1:
		var u := i / float(n)
		pts.append(a.lerp(c, u) + Vector3.UP * (h - 0.25 * sin(PI * u)))
	b.color(WHITE if flags else Stage.CORAL, 0.6).mat("tecido")
	b.tube(pts, 0.012 if flags else 0.02, 4)
	if not flags:
		return
	var dir := (c - a).normalized()
	for i in n:
		var p: Vector3 = (pts[i] as Vector3).lerp(pts[i + 1], 0.5)
		b.color([Stage.CORAL, WHITE, Color("#2457c8"), Stage.GOLD][i % 4], 0.7).mat("tecido")
		b.tri(p - dir * 0.16, p + dir * 0.16, p + Vector3.DOWN * 0.34)
		b.tri(p + dir * 0.16, p - dir * 0.16, p + Vector3.DOWN * 0.34)


## Cadeira alta de salva-vidas ou de árbitro geral. Devolve o lugar de quem senta.
static func high_chair(b: Build, t: Transform3D, h := 1.7) -> Transform3D:
	var old := b.xf
	b.at(t)
	b.color(WHITE, 0.4).mat("metal_pintado")
	for x: float in [-0.4, 0.4]:
		b.cyl(Vector3(x, 0, 0.45), Vector3(x * 0.7, h, 0.25), 0.03, 6)
		b.cyl(Vector3(x, 0, -0.45), Vector3(x * 0.7, h + 0.7, -0.25), 0.03, 6)
	for y: float in [0.45, 0.9, 1.35]:
		b.cyl(Vector3(-0.38, y, 0.42 - y * 0.1), Vector3(0.38, y, 0.42 - y * 0.1), 0.02, 5)
	b.color(Stage.CORAL, 0.7).mat("plastico")
	b.rbox(Vector3(0, h, 0), Vector3(0.6, 0.06, 0.55), 0.025)
	b.rbox(Vector3(0, h + 0.4, -0.26), Vector3(0.6, 0.5, 0.05), 0.022)
	for x: float in [-0.4, 0.4]:
		b.foot(Vector3(x, 0, 0.45), 0.03)
		b.foot(Vector3(x, 0, -0.45), 0.03)
	b.at(old)
	return t * Transform3D(Basis.IDENTITY, Vector3(0, h - 0.33, 0.0))


## Cesto de roupa do nadador (caixa plástica vazada).
static func basket(b: Build, t: Transform3D, col := Color("#2457c8")) -> void:
	var old := b.xf
	b.at(t)
	b.color(col, 0.6).mat("plastico")
	b.box(Vector3(0, 0.03, 0), Vector3(0.5, 0.04, 0.36))
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(0.25 * s, 0.17, 0), Vector3(0.025, 0.3, 0.36))
		b.box(Vector3(0, 0.17, 0.18 * s), Vector3(0.5, 0.3, 0.025))
	b.color(WHITE, 0.8).mat("tecido")
	b.rbox(Vector3(0.03, 0.24, 0.0), Vector3(0.4, 0.14, 0.28), 0.05, Basis(Vector3.UP, 0.2))
	b.at(old)
