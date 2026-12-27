class_name PropsPista
extends RefCounted
## Peças das provas de pista do atletismo: bloco de partida com trilho dentado, pedais e sensor de queima,
## barreira com base em L e contrapeso, quadro de tempo da chegada, câmera de foto-finish em mastro, pedestal do
## juiz de partida com a pistola, cubos de número de raia, trilho e carrinho de câmera e fita de marca do revezamento.
## Tudo em Build; quem chama decide onde pôr. Peças olham para +Z (o sentido da corrida).

const WHITE := Color("#f4f4f2")
const DARK := Color("#1c1f2a")
const ALU := Color("#c4c9d2")
const RED := Color("#e23a2e")
const LANE_COLS := ["#f4f4f2", "#e23a2e", "#2a62d8", "#f2c230", "#2fae5c", "#8f6bff", "#ff8a2a", "#1c1f2a"]


## Bloco de partida. t na linha de largada, olhando para a frente; o bloco fica atrás da linha.
## gap: distância do pedal da frente à linha (0,45 agrupado .. 0,62 alongado); spread: entre os pedais.
static func start_block(b: Build, t: Transform3D, gap := 0.52, spread := 0.30, col := Color("#e23a2e")) -> void:
	var old := b.xf
	b.at(t)
	var z0 := -0.16
	var z1 := -1.18
	# trilho de alumínio com dentes dos dois lados
	b.color(ALU, 0.32).mat("metal_escovado")
	b.beam(Vector3(0, 0.022, z0), Vector3(0, 0.022, z1), 0.075, 0.04)
	b.color(Color("#9aa0ab"), 0.35).mat("metal_escovado")
	var z := z0 - 0.04
	while z > z1 + 0.04:
		for s: float in [-1.0, 1.0]:
			b.box(Vector3(s * 0.041, 0.034, z), Vector3(0.008, 0.016, 0.016), Basis.IDENTITY, 0.0)
		z -= 0.035
	# placa da frente com pregos que seguram no tartan, e a de trás
	b.color(Color("#3a3f4c"), 0.45).mat("metal_pintado")
	b.box(Vector3(0, 0.008, z0 + 0.02), Vector3(0.2, 0.016, 0.09))
	b.box(Vector3(0, 0.008, z1 - 0.02), Vector3(0.16, 0.016, 0.08))
	b.color(Color("#d8dce6"), 0.25).mat("cromado")
	for s: float in [-1.0, 1.0]:
		b.cyl(Vector3(s * 0.07, 0.016, z0 + 0.02), Vector3(s * 0.07, -0.01, z0 + 0.02), 0.006, 6)
	# dois pedais inclinados, cada um com almofada de borracha e suporte em cunha
	for k in 2:
		var side := 1.0 if k == 0 else -1.0
		var pz := -gap - k * spread
		var px := side * 0.105
		var tilt := Basis(Vector3.RIGHT, deg_to_rad(-48.0 + k * 8.0))
		b.color(col, 0.5).mat("metal_pintado")
		b.rbox(Vector3(px, 0.1, pz), Vector3(0.12, 0.2, 0.022), 0.008, tilt)
		b.color(Color("#1a1b20"), 0.92).mat("borracha")
		b.box(Vector3(px, 0.1, pz) + tilt * Vector3(0, 0, 0.013), Vector3(0.105, 0.18, 0.006), tilt, 0.0)
		b.color(Color("#2b2f3a"), 0.4).mat("metal_pintado")
		for sx: float in [-0.05, 0.05]:
			var foot := Vector3(px + sx, 0.04, pz - 0.11)
			b.beam(foot, Vector3(px + sx, 0.17, pz - 0.05), 0.012, 0.03, Vector3.RIGHT)
		b.box(Vector3(px, 0.045, pz - 0.06), Vector3(0.11, 0.03, 0.16))
		b.color(Color("#d8dce6"), 0.25).mat("cromado")
		b.cyl(Vector3(px - 0.07, 0.06, pz - 0.06), Vector3(px + 0.07, 0.06, pz - 0.06), 0.008, 6)
	# sensor de queima de largada e alto-falante atrás, com o cabo saindo pelo lado
	b.color(Color("#24272f"), 0.5).mat("plastico")
	b.rbox(Vector3(0, 0.05, z1 + 0.08), Vector3(0.13, 0.08, 0.1), 0.012)
	b.color(Color("#ff3b30"), 0.3).mat("led")
	b.glow = 1.5
	b.box(Vector3(0.04, 0.092, z1 + 0.08), Vector3(0.018, 0.006, 0.018))
	b.glow = 0.0
	b.color(Color("#0c0d10"), 0.7).mat("plastico")
	for i in 4:
		b.box(Vector3(-0.03 + i * 0.012, 0.092, z1 + 0.06), Vector3(0.004, 0.003, 0.05), Basis.IDENTITY, 0.0)
	b.color(Color("#101114"), 0.85).mat("borracha")
	b.tube([Vector3(0.065, 0.04, z1 + 0.08), Vector3(0.3, 0.008, z1 + 0.02), Vector3(0.58, 0.008, z1 - 0.1)], 0.007, 5, false, 0.1)
	b.at(old)


## Barreira de competição: base em L (pés para trás, de onde vem o corredor), contrapesos que deslizam no pé,
## montantes de aço, travessa de madeira listrada. Devolve o nó: a origem fica na base dos montantes, e girar
## rotation.x para cima deita a barreira para a frente, como quando é batida.
static func hurdle(hh: float, w := 1.18) -> Node3D:
	var b := Build.new()
	var hw := w * 0.5 - 0.03
	for s: float in [-1.0, 1.0]:
		var x := s * hw
		# pé em L
		b.color(Color("#2d313c"), 0.45).mat("metal_pintado")
		b.beam(Vector3(x, 0.018, 0.03), Vector3(x, 0.018, -0.7), 0.04, 0.036, Vector3.UP)
		b.color(Color("#1a1b20"), 0.9).mat("borracha")
		for zz: float in [0.0, -0.66]:
			b.box(Vector3(x, 0.003, zz), Vector3(0.05, 0.006, 0.06), Basis.IDENTITY, 0.0)
		# contrapeso deslizante com trava (a altura da barreira muda a posição)
		b.color(Color("#c7cbd3"), 0.35).mat("ferro")
		var cz := -0.32 - (1.067 - hh) * 0.5
		b.rbox(Vector3(x, 0.058, cz), Vector3(0.07, 0.07, 0.15), 0.012)
		b.color(DARK, 0.5).mat("plastico")
		b.cyl(Vector3(x + s * 0.035, 0.058, cz), Vector3(x + s * 0.06, 0.058, cz), 0.014, 8)
		# montante: tubo de baixo e tubo de cima com pino de altura
		b.color(Color("#d9dce2"), 0.3).mat("metal_escovado")
		b.cyl(Vector3(x, 0.03, 0.0), Vector3(x, hh * 0.55, 0.0), 0.017, 8)
		b.color(Color("#b9bec8"), 0.3).mat("cromado")
		b.cyl(Vector3(x, hh * 0.5, 0.0), Vector3(x, hh - 0.06, 0.0), 0.013, 8)
		b.color(RED, 0.5).mat("plastico")
		b.cyl(Vector3(x - 0.025, hh * 0.53, 0.0), Vector3(x + 0.025, hh * 0.53, 0.0), 0.005, 6)
		b.color(Color("#2d313c"), 0.45).mat("metal_pintado")
		b.box(Vector3(x, 0.05, -0.02), Vector3(0.05, 0.05, 0.06))
		b.box(Vector3(x, hh - 0.04, 0.0), Vector3(0.05, 0.08, 0.04))
	# travessa: madeira pintada em faixas branca e preta, com chanfro
	var n := 5
	for q in n:
		b.color(WHITE if q % 2 == 0 else Color("#15161a"), 0.55).mat("madeira")
		var x0 := -w * 0.5 + w * q / n
		b.box(Vector3(x0 + w / n * 0.5, hh - 0.035, 0.012), Vector3(w / n, 0.07, 0.02), Basis.IDENTITY, 0.004)
	b.color(Color("#2d313c"), 0.45).mat("metal_pintado")
	b.box(Vector3(0, hh - 0.075, -0.008), Vector3(w - 0.04, 0.012, 0.016))
	return b.node()


## Quadro de tempo da chegada: relógio de LED em pé ao lado da pista. Devolve o placar para Props.board_text.
static func finish_clock(parent: Node3D, t: Transform3D) -> Array[PainelLed]:
	var w := 1.86
	var h := 0.58
	var y := 0.86
	var b := Build.new()
	b.at(t)
	# tripé duplo, estojo amarelo com pontas de borracha e alça
	b.color(Color("#a7adb4"), 0.34).mat("metal_escovado")
	for x: float in [-0.56, 0.56]:
		b.beam(Vector3(x, 0.03, 0.0), Vector3(x, y, 0.0), 0.045, 0.045, Vector3.RIGHT)
		for z: float in [-1.0, 1.0]:
			b.beam(Vector3(x, 0.02, z * 0.34), Vector3(x, 0.44, z * 0.03), 0.026, 0.026, Vector3.RIGHT)
			b.rbox(Vector3(x, 0.012, z * 0.35), Vector3(0.11, 0.024, 0.09), 0.008)
	b.beam(Vector3(-0.56, 0.30, 0), Vector3(0.56, 0.30, 0), 0.024, 0.024)
	b.color(Color("#f0b41f"), 0.42).mat("metal_pintado")
	b.rbox(Vector3(0, y + h * 0.5, 0), Vector3(w + 0.16, h + 0.16, 0.22), 0.035)
	b.color(Color("#101216"), 0.8).mat("borracha")
	for x: float in [-1.0, 1.0]:
		b.rbox(Vector3(x * (w * 0.5 + 0.075), y + h * 0.5, 0), Vector3(0.05, h + 0.19, 0.25), 0.02)
		b.rbox(Vector3(0, y + h * 0.5, x * 0.108), Vector3(w + 0.045, h + 0.045, 0.012), 0.004)
	b.color(Color("#c9ced4"), 0.3).mat("metal_escovado")
	b.tube([Vector3(-0.24, y + h + 0.075, 0), Vector3(-0.21, y + h + 0.15, 0), Vector3(0.21, y + h + 0.15, 0), Vector3(0.24, y + h + 0.075, 0)], 0.013, 8)
	parent.add_child(b.node())
	var out: Array[PainelLed] = []
	for g: float in [0.0, PI]:
		out.append(PainelLed.novo(parent, t * Transform3D(Basis(Vector3.UP, g), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(0, y, 0.1155)), w, h, PainelLed.relogio))
	return out


## Faixa de LED com raia, bandeira e nome atrás dos blocos. t no chão, no meio da pista, com +Z para a chegada.
static func start_screen(parent: Node3D, t: Transform3D, w: float, h := 0.62) -> PainelLed:
	var b := Build.new()
	var alto := 0.52                       # acima dos cubos de raia, que ficam na frente
	var pe := t * Transform3D(Basis.IDENTITY, Vector3(0, alto, 0))
	PainelLed.caixa(b, pe, w, h, 0.11)
	b.at(t)
	var n := int(roundf(w / 1.22))
	for i in n + 1:
		var x := -w * 0.5 + w * i / n
		b.color(Color("#8f969e"), 0.4).mat("metal_pintado")
		b.beam(Vector3(x, alto + h * 0.80, -0.13), Vector3(x, 0.02, -0.62), 0.030, 0.030, Vector3.RIGHT)
		b.box(Vector3(x, 0.010, -0.30), Vector3(0.080, 0.020, 0.72))
		b.box(Vector3(x, (alto + 0.02) * 0.5, -0.055), Vector3(0.05, alto + 0.02, 0.06))
	b.color(Color("#0c0d10"), 0.9).mat("borracha")
	b.tube([Vector3(-w * 0.5 + 0.1, 0.014, -0.52), Vector3(0, 0.014, -0.56), Vector3(w * 0.5 + 0.9, 0.014, -0.50)], 0.012, 6, false, 0.2)
	parent.add_child(b.node())
	return PainelLed.novo(parent, pe * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.001)), w, h, PainelLed.largada, 260.0)


## Câmera de foto-finish em mastro, alinhada com a linha de chegada. t na base, olhando para a pista (+Z).
static func photo_cam(b: Build, t: Transform3D, h := 3.4) -> void:
	var old := b.xf
	b.at(t)
	b.color(Color("#3a3f4c"), 0.45).mat("metal_pintado")
	b.box(Vector3(0, 0.03, 0), Vector3(0.6, 0.06, 0.6))
	for sx: float in [-0.22, 0.22]:
		for sz: float in [-0.22, 0.22]:
			b.bolt(Vector3(sx, 0.06, sz), Vector3.UP, 0.014)
	b.color(Color("#d9dce2"), 0.35).mat("galvanizado")
	b.cyl(Vector3(0, 0.06, 0), Vector3(0, h, 0), 0.05, 12)
	b.cyl(Vector3(0, h * 0.45, 0), Vector3(0.0, h * 0.45, 0.4), 0.02, 6)
	# cabeça com duas câmeras de linha e para-sol
	b.color(Color("#2d313c"), 0.45).mat("metal_pintado")
	b.box(Vector3(0, h + 0.05, 0), Vector3(0.3, 0.1, 0.3))
	for k in 2:
		var y := h + 0.2 + k * 0.22
		b.color(Color("#e8eaee"), 0.4).mat("plastico")
		b.rbox(Vector3(0, y, -0.02), Vector3(0.18, 0.16, 0.34), 0.02)
		b.color(Color("#101114"), 0.3).mat("plastico")
		b.cyl(Vector3(0, y, 0.15), Vector3(0, y, 0.26), 0.05, 12)
		b.color(Color("#3a6fd8"), 0.08).mat("vidro")
		b.cyl(Vector3(0, y, 0.258), Vector3(0, y, 0.262), 0.04, 12)
	b.color(Color("#e8eaee"), 0.5).mat("metal_pintado")
	b.box(Vector3(0, h + 0.55, 0.04), Vector3(0.26, 0.012, 0.46), Basis(Vector3.RIGHT, -0.12))
	b.color(Color("#101114"), 0.85).mat("borracha")
	b.tube([Vector3(0.05, h, -0.05), Vector3(0.06, h * 0.5, -0.07), Vector3(0.1, 0.02, -0.3), Vector3(0.6, 0.01, -0.6)], 0.01, 5, false, 0.2)
	b.at(old)


## Pedestal do juiz de partida: plataforma de 1 m com degraus, guarda-corpo e caixa da pistola eletrônica.
## Devolve o ponto onde o juiz fica em pé.
static func starter_stand(b: Build, t: Transform3D, h := 1.0) -> Vector3:
	var old := b.xf
	b.at(t)
	b.color(Color("#2d3a63"), 0.6).mat("metal_pintado")
	b.rbox(Vector3(0, h * 0.5, 0), Vector3(1.1, h, 1.1), 0.03)
	b.color(Color("#1a1b20"), 0.9).mat("borracha")
	b.box(Vector3(0, h + 0.004, 0), Vector3(1.06, 0.008, 1.06), Basis.IDENTITY, 0.0)
	b.color(WHITE, 0.5).mat("pintura")
	b.box(Vector3(0, h * 0.62, 0.552), Vector3(0.9, 0.2, 0.004), Basis.IDENTITY, 0.0)
	b.at(old)
	Props.steps(b, t * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -0.55)), 0.8, h, 4, Color("#2d3a63"))
	b.at(t)
	b.color(Color("#d9dce2"), 0.3).mat("cromado")
	for s: float in [-1.0, 1.0]:
		b.tube([Vector3(s * 0.52, h, -0.5), Vector3(s * 0.52, h + 0.95, -0.5), Vector3(s * 0.52, h + 0.95, 0.5), Vector3(s * 0.52, h, 0.5)], 0.02, 6, false, 0.06)
	b.tube([Vector3(-0.52, h + 0.95, 0.5), Vector3(0.52, h + 0.95, 0.5)], 0.02, 6)
	b.tube([Vector3(-0.52, h + 0.5, 0.5), Vector3(0.52, h + 0.5, 0.5)], 0.015, 6)
	# central eletrônica da largada com fone
	b.color(Color("#24272f"), 0.5).mat("plastico")
	b.rbox(Vector3(0.36, h + 0.95 + 0.06, 0.38), Vector3(0.22, 0.12, 0.16), 0.015)
	b.color(Color("#58e08a"), 0.3).mat("led")
	b.glow = 1.2
	b.box(Vector3(0.36, h + 1.025, 0.38), Vector3(0.12, 0.006, 0.06))
	b.glow = 0.0
	b.at(old)
	return t * Vector3(0, h, -0.05)


## Cubo de número de raia (de espuma, em pé ao lado de cada raia). Escreve o número nas duas faces.
static func lane_cube(parent: Node3D, b: Build, t: Transform3D, n: int) -> void:
	var col := Color(LANE_COLS[(n - 1) % 8])
	var old := b.xf
	b.at(t)
	b.color(col, 0.85).mat("espuma")
	b.rbox(Vector3(0, 0.22, 0), Vector3(0.36, 0.44, 0.36), 0.03)
	b.at(old)
	var tc := Color("#15161a") if col.get_luminance() > 0.55 else WHITE
	for s: float in [-1.0, 1.0]:
		var l := Stage.label(parent, str(n), t * Vector3(0, 0.22, s * 0.183), 0.3, tc, Vector3.ZERO, "numero")
		l.basis = t.basis * Basis(Vector3.UP, 0.0 if s > 0 else PI)
		l.double_sided = false
		l.shaded = true


## Trilho de câmera ao longo da reta: dois tubos sobre dormentes, de a até c.
static func cam_rail(b: Build, a: Vector3, c: Vector3) -> void:
	var d := (c - a).normalized()
	var s := Vector3(-d.z, 0, d.x)
	var L := a.distance_to(c)
	b.color(Color("#3a3f4c"), 0.5).mat("metal_pintado")
	var k := 0.0
	while k <= L:
		var p := a + d * k
		b.box(p + Vector3(0, 0.03, 0), Vector3(0.9, 0.06, 0.14), Basis(Vector3.UP, atan2(d.x, d.z)))
		k += 1.5
	b.color(Color("#d9dce2"), 0.28).mat("cromado")
	for e: float in [-0.32, 0.32]:
		b.cyl(a + s * e + Vector3(0, 0.08, 0), c + s * e + Vector3(0, 0.08, 0), 0.025, 8)


## Carrinho de câmera que corre no trilho, com operador sentado. Nó próprio, para mover junto com a corrida.
static func cam_dolly(parent: Node3D) -> Node3D:
	var b := Build.new()
	b.color(Color("#2d313c"), 0.45).mat("metal_pintado")
	b.rbox(Vector3(0, 0.2, 0), Vector3(1.0, 0.12, 1.2), 0.03)
	b.color(Color("#101114"), 0.8).mat("borracha")
	for sx: float in [-0.32, 0.32]:
		for sz: float in [-0.45, 0.45]:
			b.cyl(Vector3(sx - 0.05, 0.1, sz), Vector3(sx + 0.05, 0.1, sz), 0.07, 12)
	var seat := Props.chair(b, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-0.25, 0.26, 0.0)), Color("#15192c"))
	Props.tv_cam(b, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.15, 0.26, 0.0)), 1.15)
	var n := b.node()
	parent.add_child(n)
	Props.people(n, [seat], true, 71)
	return n


## Fita de marca de saída do revezamento (quadrado de fita no tartan, onde a receptora olha).
static func check_mark(b: Build, t: Transform3D, col := Color("#ffd23d")) -> void:
	var old := b.xf
	b.at(t)
	b.color(col, 0.75).mat("lona")
	b.box(Vector3(0, 0.004, 0), Vector3(0.3, 0.004, 0.05), Basis.IDENTITY, 0.0)
	b.box(Vector3(0, 0.004, 0.06), Vector3(0.3, 0.004, 0.05), Basis.IDENTITY, 0.0)
	b.at(old)


## Pistola de largada (para pôr na mão do juiz). Cano para +Y.
static func pistol() -> Node3D:
	var b := Build.new()
	b.color(Color("#1a1b20"), 0.35).mat("metal_pintado")
	b.box(Vector3(0, 0.07, 0.0), Vector3(0.028, 0.14, 0.03))
	b.cyl(Vector3(0, 0.12, 0.0), Vector3(0, 0.2, 0.0), 0.011, 10)
	b.color(Color("#3b2a20"), 0.7).mat("madeira")
	b.rbox(Vector3(0, 0.03, -0.045), Vector3(0.026, 0.05, 0.09), 0.01, Basis(Vector3.RIGHT, 0.3))
	b.color(Color("#e8eaee"), 0.4).mat("plastico")
	b.box(Vector3(0, 0.04, 0.04), Vector3(0.024, 0.06, 0.04))
	return b.node()
