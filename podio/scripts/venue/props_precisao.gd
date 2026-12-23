class_name PropsPrecisao
extends RefCounted
## Peças das provas de precisão e força: estande de tiro de 10 m (posto com bancada, divisória, monitor e placa,
## alvo eletrônico, luneta), campo de arco (alvo em cavalete, bandeirola de vento, relógio com semáforo), skeet
## (casas alta e baixa, estação, cabide de armas), levantamento de peso (mesa de árbitro com luzes, suporte de
## anilhas, caixa de magnésio) e golfe (carrinho, placa do tee, marcador de distância).
## Tudo em Build, como em Props: giros em graus, a frente da peça olha para +Z.

const WHITE := Color("#f2f4f8")
const STEEL := Color("#8b93ad")
const DARK := Color("#15192c")
const WOOD := Color("#9a7448")
const NAVY := Color("#0B1437")
const CORAL := Color("#FF5A4E")
const GOLD := Color("#FFC83D")
const TEAL := Color("#17C3B2")


## Disco de n lados no plano XY da peça (normal +Z), em z.
static func disc(b: Build, r: float, z: float, n := 40, c := Vector2.ZERO) -> void:
	for i in n:
		var t0 := TAU * i / n
		var t1 := TAU * (i + 1) / n
		b.tri(Vector3(c.x, c.y, z), Vector3(c.x + cos(t1) * r, c.y + sin(t1) * r, z), Vector3(c.x + cos(t0) * r, c.y + sin(t0) * r, z))


## Cor do anel de pontuação `ring` (1 a 10) em cada alvo. kind: pistola, carabina, arco.
static func ring_color(kind: String, ring: int) -> Color:
	if kind == "arco":
		return Color(["#f4f4f0", "#f4f4f0", "#1a1c22", "#1a1c22", "#3a9ad8", "#3a9ad8", "#e0303a", "#e0303a", "#ffd23d", "#ffd23d"][ring - 1])
	if kind == "pistola":
		return Color("#16181e") if ring >= 7 else Color("#f1efe6")
	return Color("#16181e") if ring >= 4 and ring <= 9 else Color("#f1efe6")


## Face de alvo: anéis de 1 (fora, raio R) a 10 (centro), com as linhas divisórias. Normal em +Z.
static func target_face(b: Build, R: float, kind: String, z := 0.0) -> void:
	var zz := z
	for ring in range(1, 11):
		var rr := R * (11 - ring) / 10.0
		if kind == "carabina" and ring == 10:
			rr = R * 0.03
		zz += R * 0.0016 + 0.0002
		# linha fina entre anéis da mesma cor
		var c := ring_color(kind, ring)
		b.color(Color("#2a2c34") if c.get_luminance() > 0.5 else Color("#e6e6e0"), 0.8)
		disc(b, rr, zz, 44)
		zz += R * 0.0008 + 0.0001
		b.color(c, 0.85)
		disc(b, rr - maxf(R * 0.006, 0.0006), zz, 44)
	if kind == "arco":
		# anel X no meio do 10
		b.color(Color("#2a2c34"), 0.8)
		disc(b, R * 0.052, zz + 0.0004, 24)
		b.color(ring_color(kind, 10), 0.85)
		disc(b, R * 0.045, zz + 0.0008, 24)


## Alvo eletrônico de 10 m: caixa com moldura, faixa de LED, cartão com os anéis e número em cima.
## O centro do alvo fica na origem da peça; a face olha para +Z.
static func e_target(parent: Node3D, b: Build, t: Transform3D, kind: String, R: float, num: String) -> void:
	var old := b.xf
	b.at(t)
	var s := 0.30
	b.color(DARK, 0.5)
	b.box(Vector3(0, 0, -0.07), Vector3(s, s, 0.13))
	b.color(Color("#2b3150"), 0.5)
	for sx: float in [-1.0, 1.0]:
		b.box(Vector3(sx * (s * 0.5 - 0.012), 0, 0.0), Vector3(0.024, s, 0.03))
		b.box(Vector3(0, sx * (s * 0.5 - 0.012), 0.0), Vector3(s, 0.024, 0.03))
	b.color(Color("#f1efe6"), 0.9)
	var card := maxf(R * 1.12, 0.045)
	b.box(Vector3(0, 0, -0.004), Vector3(card * 2, card * 2, 0.004))
	target_face(b, R, kind, 0.0)
	# luz do alvo e pé
	b.color(Color(1.0, 0.97, 0.9), 0.3)
	b.glow = 2.2
	b.box(Vector3(0, s * 0.5 + 0.035, 0.05), Vector3(s * 0.9, 0.02, 0.05))
	b.glow = 0.0
	b.color(DARK, 0.5)
	b.box(Vector3(0, s * 0.5 + 0.05, 0.03), Vector3(s, 0.02, 0.12))
	b.color(STEEL, 0.4)
	b.cyl(Vector3(0, -s * 0.5, -0.07), Vector3(0, -1.4, -0.07), 0.025, 8)
	b.box(Vector3(0, -1.39, -0.07), Vector3(0.36, 0.03, 0.30))
	# placa do número
	b.color(NAVY, 0.6)
	b.box(Vector3(0, s * 0.5 + 0.20, -0.06), Vector3(0.22, 0.18, 0.02))
	b.at(old)
	var l := Stage.label(parent, num, t * Vector3(0, s * 0.5 + 0.20, -0.045), 0.15, Color.WHITE)
	l.basis = t.basis
	l.double_sided = false


## Posto de tiro: bancada com prateleira, caixa de chumbinhos, pano, divisórias baixas dos dois lados, monitor
## virado para o atirador e placa do posto pendurada à frente, virada para o público (atrás, -Z).
## O atirador fica na origem, olhando para +Z. Devolve {"mon": Transform3D do monitor, "placa": Transform3D da placa}.
static func firing_point(b: Build, t: Transform3D, w := 1.5) -> Dictionary:
	var old := b.xf
	b.at(t)
	# bancada
	b.color(Color("#d9dbe2"), 0.5)
	b.box(Vector3(0, 0.80, 0.62), Vector3(w - 0.22, 0.04, 0.46))
	b.color(NAVY, 0.8)
	b.box(Vector3(0, 0.40, 0.84), Vector3(w - 0.22, 0.78, 0.03))
	for sx: float in [-1.0, 1.0]:
		b.box(Vector3(sx * (w * 0.5 - 0.125), 0.40, 0.62), Vector3(0.03, 0.78, 0.46))
	b.color(CORAL, 0.6)
	b.box(Vector3(0, 0.70, 0.857), Vector3(w - 0.22, 0.08, 0.008))
	# pano, lata de chumbinhos e garrafa
	b.color(Color("#2f6f5a"), 0.95)
	b.box(Vector3(0.05, 0.823, 0.60), Vector3(0.50, 0.006, 0.32))
	b.color(Color("#c9a03a"), 0.35)
	b.cyl(Vector3(0.38, 0.82, 0.52), Vector3(0.38, 0.845, 0.52), 0.045, 14)
	b.color(Color(0.75, 0.9, 1.0), 0.2)
	b.cyl(Vector3(-0.42, 0.82, 0.74), Vector3(-0.42, 1.0, 0.74), 0.03, 8)
	# divisórias baixas: quadro de metal e painel
	for sx: float in [-1.0, 1.0]:
		var x := sx * w * 0.5
		b.color(STEEL, 0.4)
		b.box(Vector3(x, 0.70, -0.10), Vector3(0.03, 1.40, 0.03))
		b.box(Vector3(x, 0.70, 0.95), Vector3(0.03, 1.40, 0.03))
		b.box(Vector3(x, 1.39, 0.425), Vector3(0.03, 0.03, 1.05))
		b.color(Color("#2b3150"), 0.8)
		b.box(Vector3(x, 0.72, 0.425), Vector3(0.012, 1.28, 1.02))
		b.color(TEAL, 0.6)
		b.box(Vector3(x, 1.30, 0.425), Vector3(0.016, 0.06, 1.02))
	# monitor do atirador num braço, à esquerda da bancada
	b.color(DARK, 0.4)
	b.cyl(Vector3(-0.48, 0.82, 0.56), Vector3(-0.48, 1.10, 0.56), 0.012, 6)
	var mb := Basis(Vector3.UP, PI - 0.35) * Basis(Vector3.RIGHT, -0.18)
	b.box(Vector3(-0.48, 1.22, 0.56), Vector3(0.36, 0.25, 0.03), mb)
	b.color(Color(0.10, 0.16, 0.32), 0.25)
	b.glow = 1.1
	b.box(Vector3(-0.48, 1.22, 0.56) + mb * Vector3(0, 0, 0.017), Vector3(0.33, 0.22, 0.004), mb)
	b.glow = 0.0
	# placa do posto pendurada no trilho, virada para o público
	b.color(STEEL, 0.4)
	for sx: float in [-0.3, 0.3]:
		b.cyl(Vector3(sx, 2.78, 1.2), Vector3(sx, 2.62, 1.2), 0.008, 5)
	b.color(Color(0.04, 0.06, 0.14), 0.3)
	b.glow = 0.5
	b.box(Vector3(0, 2.46, 1.2), Vector3(0.92, 0.34, 0.03))
	b.glow = 0.0
	b.at(old)
	return {"mon": t * Transform3D(mb, Vector3(-0.48, 1.22, 0.56) + mb * Vector3(0, 0, 0.021)),
		"placa": t * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 2.46, 1.182))}


## Luneta de observação num tripé baixo, olhando para +Z.
static func scope(b: Build, t: Transform3D, h := 1.2) -> void:
	var old := b.xf
	b.at(t)
	b.color(DARK, 0.5)
	for a: float in [0.0, TAU / 3.0, 2.0 * TAU / 3.0]:
		b.cyl(Vector3(sin(a) * 0.32, 0, cos(a) * 0.32), Vector3(0, h - 0.06, 0), 0.012, 5)
	b.color(Color("#3a4a3a"), 0.5)
	b.cyl(Vector3(0, h, -0.16), Vector3(0, h + 0.02, 0.20), 0.032, 10)
	b.cyl(Vector3(0, h + 0.02, 0.20), Vector3(0, h + 0.022, 0.26), 0.042, 10)
	b.color(DARK, 0.4)
	b.cyl(Vector3(0, h, -0.16), Vector3(0, h + 0.07, -0.24), 0.018, 8)
	b.at(old)


# ------------------------------------------------------------------ tiro com arco

## Alvo de arco: fardo de espuma em cavalete de madeira de três pés, face de 122 cm, número embaixo e estacas de
## amarração. O centro da face fica na origem da peça (a 1,30 m do chão), virada para +Z.
static func butt(parent: Node3D, b: Build, t: Transform3D, R := 0.61, num := "1") -> void:
	var old := b.xf
	b.at(t)
	var s := R * 2.18
	# fardo em camadas
	for k in 6:
		b.color(Color("#d9c99a") if k % 2 == 0 else Color("#cdbb88"), 0.95)
		b.box(Vector3(0, -s * 0.5 + (k + 0.5) * s / 6.0, -0.13), Vector3(s, s / 6.0 - 0.006, 0.24))
	b.color(Color("#5a4630"), 0.8)
	for sx: float in [-0.36, 0.36]:
		b.box(Vector3(sx * s, 0, -0.005), Vector3(0.035, s + 0.02, 0.012))
	b.color(Color("#f1efe6"), 0.9)
	b.box(Vector3(0, 0, -0.006), Vector3(R * 2.06, R * 2.06, 0.006))
	target_face(b, R, "arco", 0.0)
	# cavalete
	b.color(WOOD, 0.85)
	b.cyl(Vector3(-0.62, -1.3, 0.10), Vector3(-0.42, 0.86, -0.27), 0.04, 6)
	b.cyl(Vector3(0.62, -1.3, 0.10), Vector3(0.42, 0.86, -0.27), 0.04, 6)
	b.cyl(Vector3(0, -1.3, -1.25), Vector3(0, 0.86, -0.30), 0.04, 6)
	b.box(Vector3(0, -0.70, -0.06), Vector3(1.3, 0.07, 0.05))
	b.box(Vector3(0, -0.66, -0.13), Vector3(1.25, 0.04, 0.26))
	# estacas e cabos
	b.color(STEEL, 0.5)
	for sx: float in [-1.0, 1.0]:
		b.cyl(Vector3(sx * 0.45, 0.8, -0.28), Vector3(sx * 1.6, -1.3, -1.5), 0.006, 4)
	# placa do número
	b.color(NAVY, 0.6)
	b.box(Vector3(0, -0.98, 0.07), Vector3(0.42, 0.34, 0.02))
	b.at(old)
	var l := Stage.label(parent, num, t * Vector3(0, -0.98, 0.085), 0.30, Color.WHITE)
	l.basis = t.basis
	l.double_sided = false


## Bandeirola de vento numa haste (em cima do alvo ou na linha). Devolve o nó do pano: gire em Y para onde o vento vai
## e incline em Z conforme a força (0 caída, 1 esticada) com wind_flag_set.
static func wind_flag(parent: Node3D, p: Vector3, h := 0.9, col := Color("#ff5a4e")) -> Node3D:
	var b := Build.new()
	b.color(Color("#d8dbe2"), 0.4)
	b.cyl(p, p + Vector3.UP * h, 0.008, 5)
	parent.add_child(b.node())
	var c := Build.new()
	c.color(col, 0.85)
	c.quad(Vector3(0, 0, 0), Vector3(0.42, -0.02, 0), Vector3(0.42, -0.24, 0), Vector3(0, -0.22, 0))
	c.quad(Vector3(0, 0, 0), Vector3(0, -0.22, 0), Vector3(0.42, -0.24, 0), Vector3(0.42, -0.02, 0))
	var n := c.node(null, false)
	n.position = p + Vector3.UP * h
	parent.add_child(n)
	return n


## Aponta a bandeirola: w = vento no mundo (x, z) em m/s.
static func wind_flag_set(n: Node3D, w: Vector2, t: float) -> void:
	var f := clampf(w.length() / 5.0, 0.0, 1.0)
	n.rotation = Vector3(0, -atan2(w.y, w.x) + sin(t * 7.0 + n.position.x) * 0.12 * (0.4 + f), -(1.0 - f) * 1.25 + sin(t * 5.0) * 0.06)


## Relógio de contagem com semáforo (verde, amarelo, vermelho) num pedestal. Devolve {"txt": Label3D, "luz": [nós]}.
static func shot_clock(parent: Node3D, t: Transform3D) -> Dictionary:
	var b := Build.new()
	b.at(t)
	b.color(STEEL, 0.4)
	b.cyl(Vector3(0, 0, 0), Vector3(0, 1.1, 0), 0.03, 6)
	b.box(Vector3(0, 0.02, 0), Vector3(0.5, 0.04, 0.4))
	b.color(DARK, 0.4)
	b.box(Vector3(0, 1.45, 0), Vector3(1.0, 0.7, 0.14))
	b.color(Color(0.04, 0.06, 0.14), 0.3)
	b.glow = 0.5
	b.box(Vector3(0.16, 1.45, 0.072), Vector3(0.60, 0.56, 0.004))
	b.glow = 0.0
	parent.add_child(b.node())
	var luz: Array = []
	var cols := [Color("#3ddc5a"), Color("#ffd23d"), Color("#ff3a30")]
	for k in 3:
		var lb := Build.new()
		lb.at(t)
		lb.color(cols[k], 0.3)
		lb.glow = 2.4
		disc(lb, 0.085, 0.075, 16, Vector2(-0.34, 1.66 - k * 0.21))
		var ln := lb.node(null, false)
		parent.add_child(ln)
		luz.append(ln)
	var l := Stage.label(parent, "20", t * Vector3(0.16, 1.45, 0.08), 0.42, Color("#ffd23d"), Vector3.ZERO, "numero")
	l.basis = t.basis
	l.double_sided = false
	return {"txt": l, "luz": luz}


## Suporte de arco no chão com um arco apoiado (figurino da área de espera).
static func bow_stand(b: Build, t: Transform3D, col := Color("#ff5a4e")) -> void:
	var old := b.xf
	b.at(t)
	b.color(DARK, 0.5)
	for sx: float in [-1.0, 1.0]:
		b.cyl(Vector3(sx * 0.22, 0, 0.16), Vector3(0, 0.45, 0), 0.008, 4)
	b.cyl(Vector3(0, 0, -0.26), Vector3(0, 0.45, 0), 0.008, 4)
	bow(b, Transform3D(Basis(Vector3.RIGHT, -0.25), Vector3(0, 0.86, 0.06)), col)
	b.at(old)


## Arco recurvo olímpico desenhado no Build: punho, lâminas, mira, estabilizador longo e dois laterais.
## Origem no punho; as lâminas seguem Y, o alvo fica em +Z e a corda em -Z (a corda é do esporte, que a estica).
static func bow(b: Build, t: Transform3D, col := Color("#ff5a4e")) -> void:
	var old := b.xf
	b.at(old * t)
	# punho usinado, com janela
	b.color(col, 0.3)
	b.tube([Vector3(0, -0.32, 0.03), Vector3(0, -0.16, -0.035), Vector3(0, -0.04, -0.045), Vector3(0, 0.06, -0.02), Vector3(0, 0.20, -0.03), Vector3(0, 0.32, 0.03)], [0.016, 0.020, 0.024, 0.015, 0.018, 0.016], 8)
	b.color(DARK, 0.6)
	b.tube([Vector3(0, -0.09, -0.05), Vector3(0, -0.02, -0.062), Vector3(0, 0.03, -0.045)], [0.02, 0.023, 0.018], 8)
	# lâminas recurvas
	b.color(Color("#f4f4f4"), 0.35)
	for s: float in [-1.0, 1.0]:
		b.tube([Vector3(0, 0.30 * s, 0.03), Vector3(0, 0.48 * s, 0.02), Vector3(0, 0.66 * s, -0.04), Vector3(0, 0.78 * s, -0.11), Vector3(0, 0.84 * s, -0.10)], [0.017, 0.015, 0.012, 0.009, 0.007], 6, false)
		b.color(DARK, 0.5)
		b.box(Vector3(0, 0.31 * s, 0.03), Vector3(0.036, 0.05, 0.03))
		b.color(Color("#f4f4f4"), 0.35)
	# mira: haste, trilho e pino
	b.color(DARK, 0.4)
	b.cyl(Vector3(0.022, 0.10, -0.02), Vector3(0.022, 0.10, 0.20), 0.005, 5)
	b.box(Vector3(0.022, 0.13, 0.20), Vector3(0.008, 0.12, 0.012))
	b.ring(Vector3(0.022, 0.14, 0.205), 0.011, 0.002, Vector3(0, 0, 1), 10, 4)
	# estabilizadores
	b.cyl(Vector3(0, -0.06, 0.0), Vector3(0, -0.10, 0.78), 0.008, 6)
	b.color(col, 0.4)
	b.cyl(Vector3(0, -0.10, 0.74), Vector3(0, -0.103, 0.80), 0.016, 8)
	b.color(DARK, 0.4)
	for s: float in [-1.0, 1.0]:
		b.cyl(Vector3(0, -0.07, 0.03), Vector3(0.13 * s, -0.12, -0.26), 0.006, 5)
		b.cyl(Vector3(0.13 * s, -0.12, -0.24), Vector3(0.137 * s, -0.123, -0.29), 0.013, 6)
	# apoio da flecha e botão de pressão
	b.color(STEEL, 0.4)
	b.cyl(Vector3(-0.02, 0.05, -0.01), Vector3(0.02, 0.05, -0.01), 0.004, 4)
	b.at(old)


# ------------------------------------------------------------------ skeet

## Casa de lançamento do skeet. A janela olha para +Z da peça, com o centro na origem em XZ e na altura `win`
## (3,05 m na casa alta, 1,07 m na baixa). col = faixa de cor.
static func skeet_house(b: Build, t: Transform3D, high: bool, col := CORAL) -> void:
	var old := b.xf
	b.at(t)
	var w := 2.5
	var d := 2.6
	var h := 3.9 if high else 2.1
	var win := 3.05 if high else 1.07
	var z0 := -d - 0.05
	# paredes de tábua com rodapé de concreto
	b.color(Color("#bfc4cc"), 0.9)
	b.box(Vector3(0, 0.15, z0 * 0.5), Vector3(w + 0.1, 0.3, d + 0.1))
	b.color(Color("#e9e4d6"), 0.85)
	b.box(Vector3(0, h * 0.5 + 0.15, z0 * 0.5), Vector3(w, h - 0.3, d))
	b.color(Color("#d9d3c2"), 0.85)
	for k in int((h - 0.3) / 0.24):
		b.box(Vector3(0, 0.36 + k * 0.24, -0.045), Vector3(w + 0.02, 0.02, 0.012))
		b.box(Vector3(w * 0.5 + 0.005, 0.36 + k * 0.24, z0 * 0.5), Vector3(0.012, 0.02, d))
		b.box(Vector3(-w * 0.5 - 0.005, 0.36 + k * 0.24, z0 * 0.5), Vector3(0.012, 0.02, d))
	# faixa de cor, telhado de uma água e beiral
	b.color(col, 0.7)
	b.box(Vector3(0, h - 0.12, z0 * 0.5), Vector3(w + 0.04, 0.32, d + 0.04))
	b.color(Color("#3a4058"), 0.7)
	b.box(Vector3(0, h + 0.16, z0 * 0.5), Vector3(w + 0.5, 0.1, d + 0.6), Basis(Vector3.RIGHT, -0.10))
	# janela de lançamento com calha
	b.color(Color("#12141c"), 0.9)
	b.box(Vector3(0, win, -0.03), Vector3(0.62, 0.34, 0.06))
	b.color(STEEL, 0.4)
	b.box(Vector3(0, win - 0.2, 0.10), Vector3(0.7, 0.03, 0.3))
	b.box(Vector3(0, win + 0.2, 0.04), Vector3(0.74, 0.04, 0.14))
	# porta lateral e escada da casa alta
	b.color(Color("#5a6078"), 0.7)
	b.box(Vector3(w * 0.5 + 0.012, 1.15, z0 * 0.5 - 0.3), Vector3(0.02, 1.9, 0.8))
	if high:
		b.color(STEEL, 0.4)
		for sx: float in [-0.25, 0.25]:
			b.cyl(Vector3(-w * 0.5 - 0.1, 0, z0 * 0.5 + sx), Vector3(-w * 0.5 - 0.1, h - 0.4, z0 * 0.5 + sx), 0.02, 5)
		for k in 10:
			b.cyl(Vector3(-w * 0.5 - 0.1, 0.3 + k * 0.33, z0 * 0.5 - 0.25), Vector3(-w * 0.5 - 0.1, 0.3 + k * 0.33, z0 * 0.5 + 0.25), 0.014, 4)
	b.at(old)


## Estação do skeet: laje de concreto de 91 cm com moldura. O número fica por conta de quem chama.
static func skeet_pad(b: Build, p: Vector3, yaw: float, on := false) -> void:
	var old := b.xf
	b.at(Transform3D(Basis(Vector3.UP, yaw), p))
	b.color(Color("#c9c9c3"), 0.9)
	b.box(Vector3(0, 0.03, 0), Vector3(0.91, 0.06, 0.91))
	b.color(GOLD if on else Color("#8e8e88"), 0.8)
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(s * 0.465, 0.035, 0), Vector3(0.03, 0.07, 0.96))
		b.box(Vector3(0, 0.035, s * 0.465), Vector3(0.96, 0.07, 0.03))
	b.at(old)


## Cabide de espingardas: cavalete de madeira com n armas em pé.
static func gun_rack(parent: Node3D, t: Transform3D, n := 5) -> void:
	var b := Build.new()
	b.at(t)
	var w := 0.24 * n + 0.3
	b.color(WOOD, 0.8)
	for sx: float in [-1.0, 1.0]:
		b.box(Vector3(sx * w * 0.5, 0.55, 0), Vector3(0.06, 1.1, 0.5))
	b.box(Vector3(0, 0.08, 0.05), Vector3(w, 0.06, 0.32))
	b.box(Vector3(0, 0.98, -0.12), Vector3(w, 0.08, 0.08))
	parent.add_child(b.node())
	for k in n:
		var g := Gear.gun("skeet")
		g.transform = t * Transform3D(Basis(Vector3.RIGHT, -PI / 2 + 0.16), Vector3((k - (n - 1) * 0.5) * 0.24, 0.50, 0.0))
		parent.add_child(g)


## Cacos de prato espalhados no chão (laranja), num retângulo.
static func shards(parent: Node3D, r: Rect2, n := 260, sd := 4) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var b := Build.new()
	for k in n:
		var p := Vector3(rng.randf_range(r.position.x, r.end.x), 0.02, rng.randf_range(r.position.y, r.end.y))
		var a := rng.randf() * TAU
		var s := rng.randf_range(0.02, 0.06)
		b.color(Color("#ff7a2a") if k % 5 != 0 else Color("#1c1c20"), 0.6)
		b.tri(p, p + Vector3(cos(a) * s, 0.01, sin(a) * s), p + Vector3(cos(a + 1.9) * s, 0.0, sin(a + 1.9) * s))
		b.tri(p, p + Vector3(cos(a + 1.9) * s, 0.0, sin(a + 1.9) * s), p + Vector3(cos(a) * s, 0.01, sin(a) * s))
	parent.add_child(b.node(null, false))
