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
	if kind == "rapido":
		return Color("#16181e")
	if kind == "carabina50":
		return Color("#16181e") if ring >= 4 else Color("#f1efe6")
	if kind == "precisao25":
		return Color("#16181e") if ring >= 7 else Color("#f1efe6")
	return Color("#16181e") if ring >= 4 and ring <= 9 else Color("#f1efe6")


## Face de alvo: anéis de 1 (fora, raio R) a 10 (centro), com as linhas divisórias. Normal em +Z.
static func target_face(b: Build, R: float, kind: String, z := 0.0) -> void:
	var zz := z
	for ring in range(5 if kind == "rapido" else 1, 11):
		var rr := R * (11 - ring) / (6.0 if kind == "rapido" else 10.0)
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


## Alvo eletrônico dos estandes abertos (25 e 50 m): caixa do tamanho da face, borracha, moldura, pé e número em cima.
## O centro do alvo fica na origem da peça; a face olha para +Z.
static func range_target(parent: Node3D, b: Build, t: Transform3D, kind: String, R: float, num: String) -> void:
	var old := b.xf
	b.at(t)
	var s := R * 2.0 + (0.12 if kind != "carabina50" else 0.22)
	b.color(DARK, 0.6).mat("metal_pintado")
	b.rbox(Vector3(0, 0, -0.08), Vector3(s, s, 0.14), 0.01)
	b.color(Color("#f1efe6"), 0.9)
	b.box(Vector3(0, 0, -0.006), Vector3(s - 0.03, s - 0.03, 0.006))
	target_face(b, R, kind, 0.0)
	b.color(STEEL, 0.4).mat("galvanizado")
	b.cyl(Vector3(0, -s * 0.5, -0.08), Vector3(0, -t.origin.y, -0.08), 0.03, 8)
	b.box(Vector3(0, -t.origin.y + 0.015, -0.08), Vector3(0.4, 0.03, 0.34))
	b.color(NAVY, 0.6).mat("metal_pintado")
	b.box(Vector3(0, s * 0.5 + 0.30, -0.06), Vector3(0.34, 0.26, 0.02))
	b.at(old)
	var l := Stage.label(parent, num, t * Vector3(0, s * 0.5 + 0.30, -0.045), 0.22, Color.WHITE)
	l.basis = t.basis
	l.double_sided = false


## Par de luzes do alvo de 25 m (vermelha: não atire; verde: valendo). Devolve [vermelha, verde].
static func target_lamp(parent: Node3D, p: Vector3) -> Array:
	var out: Array = []
	for k in 2:
		var b := Build.new()
		b.color([Color(1.0, 0.16, 0.10), Color(0.2, 1.0, 0.35)][k], 0.3)
		b.glow = 3.2
		b.ball(Vector3.ZERO, 0.045, 12)
		var n := b.node(null, false)
		n.position = p + Vector3(0, 0, -0.07 + 0.14 * k)
		parent.add_child(n)
		n.visible = k == 0
		out.append(n)
	return out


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
## (3,05 m na casa alta, 1,07 m na baixa). col = faixa de cor. Sapata de concreto, paredes de tábuas sobrepostas
## com cantoneiras, telhado de chapa ondulada com calha, janela com moldura, portinhola e calha de saída, anteparo
## de proteção, porta com dobradiças, eletroduto com caixa e luminária; a casa alta tem escada com guarda-corpo.
static func skeet_house(b: Build, t: Transform3D, high: bool, col := CORAL) -> void:
	var old := b.xf
	b.at(t)
	var w := 2.5
	var d := 2.6
	var h := 3.9 if high else 2.1
	var win := 3.05 if high else 1.07
	var zc := -d * 0.5 - 0.05
	# sapata e calçada em volta
	b.color(Color("#b9b9b2"), 0.9).mat("concreto")
	b.box(Vector3(0, 0.03, zc), Vector3(w + 1.1, 0.06, d + 1.1), Basis.IDENTITY, 0.01)
	b.box(Vector3(0, 0.19, zc), Vector3(w + 0.12, 0.30, d + 0.12), Basis.IDENTITY, 0.015)
	# miolo da parede e tábuas sobrepostas (cada uma inclinada, com sombra na de baixo)
	b.color(Color("#d6cfbc"), 0.85).mat("madeira")
	b.box(Vector3(0, 0.34 + (h - 0.34) * 0.5, zc), Vector3(w - 0.04, h - 0.34, d - 0.04), Basis.IDENTITY, 0.0)
	var nb := int((h - 0.36) / 0.17)
	for k in nb:
		var y := 0.36 + (k + 0.5) * 0.17
		b.color(Color("#ece6d6") if k % 2 == 0 else Color("#e4ddcb"), 0.82).mat("madeira")
		for s: float in [-1.0, 1.0]:
			b.box(Vector3(0, y, zc + s * (d * 0.5 + 0.004)), Vector3(w, 0.175, 0.022), Basis(Vector3.RIGHT, s * 0.10), 0.004)
			b.box(Vector3(s * (w * 0.5 + 0.004), y, zc), Vector3(0.022, 0.175, d), Basis(Vector3.BACK, -s * 0.10), 0.004)
	# cantoneiras e rodateto
	b.color(Color("#f6f3ea"), 0.7).mat("pintura")
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			b.box(Vector3(sx * (w * 0.5 + 0.012), 0.34 + (h - 0.34) * 0.5, zc + sz * (d * 0.5 + 0.012)), Vector3(0.09, h - 0.34, 0.09), Basis.IDENTITY, 0.008)
	b.color(col, 0.7).mat("pintura")
	b.box(Vector3(0, h - 0.13, zc), Vector3(w + 0.07, 0.26, d + 0.07), Basis.IDENTITY, 0.01)
	# telhado de uma água em chapa ondulada, com terças, testeira e calha com condutor
	var rb := Basis(Vector3.RIGHT, -0.12)
	b.color(Color("#5b4a38"), 0.8).mat("madeira")
	for k in 4:
		var zz := zc - d * 0.5 - 0.2 + k * (d + 0.4) / 3.0
		b.beam(Vector3(-w * 0.5 - 0.25, h + 0.05 + (zz - zc) * 0.12, zz), Vector3(w * 0.5 + 0.25, h + 0.05 + (zz - zc) * 0.12, zz), 0.06, 0.09)
	b.color(Color("#7d8794"), 0.45).mat("galvanizado")
	var pf := PackedVector2Array()
	var nw := 26
	for i in nw + 1:
		pf.append(Vector2(-w * 0.5 - 0.32 + (w + 0.64) * i / nw, 0.018 if i % 2 == 0 else -0.018))
	b.at(t * Transform3D(rb, Vector3(0, h + 0.13, zc)))
	b.sheet(pf, -d * 0.5 - 0.42, d * 0.5 + 0.42, 0.004)
	b.at(t)
	b.color(Color("#f6f3ea"), 0.7).mat("pintura")
	b.box(Vector3(0, h + 0.03 + (d * 0.5 + 0.4) * 0.12, zc + d * 0.5 + 0.42), Vector3(w + 0.66, 0.14, 0.025), Basis.IDENTITY, 0.004)
	b.color(Color("#8b93a0"), 0.4).mat("galvanizado")
	var gy := h + 0.0 - (d * 0.5 + 0.4) * 0.12
	b.beam(Vector3(-w * 0.5 - 0.32, gy, zc - d * 0.5 - 0.46), Vector3(w * 0.5 + 0.32, gy, zc - d * 0.5 - 0.46), 0.11, 0.08)
	b.tube([Vector3(w * 0.5 + 0.2, gy - 0.03, zc - d * 0.5 - 0.46), Vector3(w * 0.5 + 0.2, gy - 0.25, zc - d * 0.5 - 0.2), Vector3(w * 0.5 + 0.2, gy - 0.45, zc - d * 0.5 - 0.06), Vector3(w * 0.5 + 0.2, 0.2, zc - d * 0.5 - 0.06)], 0.035, 8)
	# janela de lançamento: vão escuro, moldura, calha de chapa, portinhola aberta e braço da máquina lá dentro
	b.color(Color("#0e1016"), 0.95).mat("pintura")
	b.box(Vector3(0, win, -0.02), Vector3(0.70, 0.42, 0.10), Basis.IDENTITY, 0.0)
	b.color(Color("#f6f3ea"), 0.7).mat("pintura")
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(s * 0.39, win, 0.035), Vector3(0.08, 0.58, 0.03), Basis.IDENTITY, 0.005)
		b.box(Vector3(0, win + s * 0.25, 0.035), Vector3(0.86, 0.08, 0.03), Basis.IDENTITY, 0.005)
	b.color(Color("#8b93a0"), 0.4).mat("galvanizado")
	b.box(Vector3(0, win - 0.20, 0.17), Vector3(0.66, 0.012, 0.34), Basis(Vector3.RIGHT, 0.10), 0.0)
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(s * 0.33, win - 0.165, 0.17), Vector3(0.012, 0.07, 0.34), Basis(Vector3.RIGHT, 0.10), 0.0)
	b.color(Color("#3a4058"), 0.6).mat("metal_pintado")
	b.box(Vector3(0, win + 0.36, 0.17), Vector3(0.74, 0.018, 0.36), Basis(Vector3.RIGHT, -0.5), 0.003)
	for s: float in [-1.0, 1.0]:
		b.cyl(Vector3(s * 0.34, win + 0.22, 0.05), Vector3(s * 0.34, win + 0.30, 0.30), 0.006, 5)
	b.color(Color("#c8303a"), 0.5).mat("metal_pintado")
	b.box(Vector3(0.05, win - 0.08, -0.04), Vector3(0.30, 0.05, 0.05), Basis(Vector3.UP, 0.5), 0.005)
	b.color(Color("#ff7a2a"), 0.6).mat("plastico")
	b.cyl(Vector3(0.14, win - 0.05, 0.0), Vector3(0.14, win - 0.035, 0.0), 0.055, 14)
	# anteparo de proteção ao lado da janela (protege quem atira na estação colada à casa)
	b.color(Color("#ff7a2e"), 0.6).mat("metal_pintado")
	b.box(Vector3(0.62, win - 0.05, 0.35), Vector3(0.02, 0.9, 0.7), Basis.IDENTITY, 0.004)
	b.color(STEEL, 0.4).mat("galvanizado")
	for zz: float in [0.06, 0.64]:
		b.cyl(Vector3(0.62, 0.06 if not high else win - 0.5, zz), Vector3(0.62, win - 0.5, zz), 0.02, 6)
	if high:
		for zz: float in [0.06, 0.64]:
			b.cyl(Vector3(0.62, win - 0.52, zz), Vector3(0.62, win - 0.9, 0.0), 0.016, 6)
	# porta do lado, com marco, almofadas, dobradiças, maçaneta e degrau
	var dz := zc - 0.25
	var dx := w * 0.5 + 0.02
	b.color(Color("#f6f3ea"), 0.7).mat("pintura")
	b.box(Vector3(dx, 1.33, dz), Vector3(0.03, 2.02, 0.98), Basis.IDENTITY, 0.005) if high else b.box(Vector3(dx, 1.13, dz), Vector3(0.03, 1.62, 0.98), Basis.IDENTITY, 0.005)
	var dh := 1.9 if high else 1.5
	b.color(Color("#4f5670"), 0.6).mat("metal_pintado")
	b.box(Vector3(dx + 0.012, 0.36 + dh * 0.5, dz), Vector3(0.03, dh, 0.84), Basis.IDENTITY, 0.006)
	b.color(Color("#454c66"), 0.6).mat("metal_pintado")
	for k in 2:
		b.box(Vector3(dx + 0.03, 0.36 + dh * (0.27 + k * 0.46), dz), Vector3(0.012, dh * 0.36, 0.62), Basis.IDENTITY, 0.004)
	b.color(STEEL, 0.3).mat("cromado")
	b.ball(Vector3(dx + 0.07, 0.36 + dh * 0.5, dz + 0.32), 0.032, 10)
	b.cyl(Vector3(dx + 0.02, 0.36 + dh * 0.5, dz + 0.32), Vector3(dx + 0.06, 0.36 + dh * 0.5, dz + 0.32), 0.012, 8)
	for k in 3:
		b.cyl(Vector3(dx + 0.03, 0.36 + dh * (0.15 + k * 0.35), dz - 0.42), Vector3(dx + 0.03, 0.36 + dh * (0.15 + k * 0.35) + 0.1, dz - 0.42), 0.012, 6)
	b.color(Color("#b9b9b2"), 0.9).mat("concreto")
	b.box(Vector3(dx + 0.35, 0.12, dz), Vector3(0.6, 0.12, 1.1), Basis.IDENTITY, 0.012)
	# eletroduto, caixa de comando e luminária
	b.color(Color("#9aa1ad"), 0.4).mat("galvanizado")
	b.tube([Vector3(-w * 0.5 - 0.035, 0.1, zc + 0.9), Vector3(-w * 0.5 - 0.035, h - 0.5, zc + 0.9), Vector3(-w * 0.5 - 0.035, h - 0.42, zc + 1.0), Vector3(-w * 0.5 - 0.035, h - 0.42, -0.06)], 0.014, 6)
	b.color(Color("#d9dbe2"), 0.5).mat("plastico")
	b.box(Vector3(-w * 0.5 - 0.06, 1.35, zc + 0.9), Vector3(0.10, 0.30, 0.22), Basis.IDENTITY, 0.01)
	b.color(DARK, 0.5).mat("metal_pintado")
	b.tube([Vector3(-0.8, h - 0.42, -0.04), Vector3(-0.8, h - 0.40, 0.18), Vector3(-0.8, h - 0.48, 0.26)], 0.012, 6)
	b.lathe(Vector3(-0.8, h - 0.62, 0.26), [[0.0, 0.14], [0.05, 0.13], [0.11, 0.03], [0.12, 0.0]], 12)
	b.color(Color(1.0, 0.96, 0.82), 0.3)
	b.glow = 1.4
	b.ball(Vector3(-0.8, h - 0.6, 0.26), 0.045, 8)
	b.glow = 0.0
	# placa de aviso e número do campo
	b.color(Color("#ffd23d"), 0.6).mat("metal_pintado")
	b.box(Vector3(-0.75, 1.55 if high else 1.65, 0.02), Vector3(0.42, 0.30, 0.012), Basis.IDENTITY, 0.004)
	b.color(Color("#16181e"), 0.6).mat("pintura")
	b.prism(PackedVector2Array([Vector2(-0.75, 1.66 if high else 1.76), Vector2(-0.66, 1.48 if high else 1.58), Vector2(-0.84, 1.48 if high else 1.58)]), 0.027, 0.03)
	if high:
		# escada de marinheiro com gaiola de proteção
		var lx := -w * 0.5 - 0.16
		b.color(STEEL, 0.4).mat("galvanizado")
		for sz: float in [-0.24, 0.24]:
			b.tube([Vector3(lx, 0.0, zc - 0.6 + sz), Vector3(lx, h + 0.5, zc - 0.6 + sz), Vector3(lx + 0.2, h + 0.62, zc - 0.6 + sz)], 0.02, 6)
		for k in int(h / 0.3):
			b.cyl(Vector3(lx, 0.3 + k * 0.3, zc - 0.84), Vector3(lx, 0.3 + k * 0.3, zc - 0.36), 0.012, 5)
		for k in 4:
			var yy := 2.2 + k * 0.55
			b.tube([Vector3(lx, yy, zc - 0.84), Vector3(lx - 0.5, yy, zc - 0.84), Vector3(lx - 0.62, yy, zc - 0.6), Vector3(lx - 0.5, yy, zc - 0.36), Vector3(lx, yy, zc - 0.36)], 0.01, 5)
		for a: float in [-0.84, -0.6, -0.36]:
			b.cyl(Vector3(lx - (0.5 if a != -0.6 else 0.62), 2.2, zc + a), Vector3(lx - (0.5 if a != -0.6 else 0.62), 3.85, zc + a), 0.008, 4)
	b.at(old)


## Estação do skeet: laje de concreto de 91 cm com cantoneira de aço, juntas e (nas marcadas) pedestal do microfone
## que solta o prato pela voz. O número fica por conta de quem chama.
static func skeet_pad(b: Build, p: Vector3, yaw: float, mic := true) -> void:
	var old := b.xf
	b.at(Transform3D(Basis(Vector3.UP, yaw), p))
	b.color(Color("#c9c9c3"), 0.9).mat("concreto")
	b.box(Vector3(0, 0.03, 0), Vector3(0.91, 0.06, 0.91), Basis.IDENTITY, 0.008)
	b.color(Color("#a9a9a3"), 0.95).mat("concreto")
	b.box(Vector3(0, 0.0605, 0), Vector3(0.012, 0.002, 0.91), Basis.IDENTITY, 0.0)
	b.box(Vector3(0, 0.0605, 0), Vector3(0.91, 0.002, 0.012), Basis.IDENTITY, 0.0)
	b.color(Color("#7d8794"), 0.5).mat("galvanizado")
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(s * 0.465, 0.034, 0), Vector3(0.022, 0.068, 0.952), Basis.IDENTITY, 0.004)
		b.box(Vector3(0, 0.034, s * 0.465), Vector3(0.952, 0.068, 0.022), Basis.IDENTITY, 0.004)
	if mic:
		# microfone de chamada num pedestal baixo, à frente e à esquerda da laje
		var m := Vector3(-0.62, 0, 0.55)
		b.color(DARK, 0.5).mat("metal_pintado")
		b.lathe(m, [[0.13, 0.0], [0.13, 0.02], [0.03, 0.04]], 12)
		b.cyl(m + Vector3(0, 0.03, 0), m + Vector3(0, 1.05, 0), 0.011, 6)
		b.tube([m + Vector3(0, 1.05, 0), m + Vector3(0.08, 1.2, -0.06), m + Vector3(0.2, 1.26, -0.16)], 0.007, 5)
		b.color(Color("#2a2e3c"), 0.9).mat("espuma")
		b.ball(m + Vector3(0.22, 1.27, -0.18), 0.04, 8, Vector3(1, 1, 1.4))
		b.color(Color("#16181e"), 0.7).mat("borracha")
		b.tube([m + Vector3(0.0, 0.5, 0.012), m + Vector3(0.02, 0.2, 0.05), m + Vector3(0.1, 0.012, 0.16), m + Vector3(0.5, 0.012, 0.3)], 0.006, 5)
	b.at(old)


## Cabide de espingardas: cavalete de madeira com n armas em pé.
static func gun_rack(parent: Node3D, t: Transform3D, n := 5) -> void:
	var b := Build.new()
	b.at(t)
	var w := 0.24 * n + 0.3
	b.color(WOOD, 0.8).mat("madeira")
	for sx: float in [-1.0, 1.0]:
		b.box(Vector3(sx * w * 0.5, 0.55, 0), Vector3(0.06, 1.1, 0.5), Basis.IDENTITY, 0.01)
		b.box(Vector3(sx * w * 0.5, 0.03, 0), Vector3(0.1, 0.06, 0.7), Basis.IDENTITY, 0.01)
	b.box(Vector3(0, 0.08, 0.05), Vector3(w, 0.06, 0.32), Basis.IDENTITY, 0.008)
	b.box(Vector3(0, 0.98, -0.12), Vector3(w, 0.08, 0.08), Basis.IDENTITY, 0.008)
	b.color(Color("#2f6f5a"), 0.95).mat("carpete")
	b.box(Vector3(0, 0.113, 0.05), Vector3(w - 0.08, 0.008, 0.28), Basis.IDENTITY, 0.0)
	for k in n:
		b.color(Color("#2f6f5a"), 0.95).mat("carpete")
		for s: float in [-1.0, 1.0]:
			b.box(Vector3((k - (n - 1) * 0.5) * 0.24 + s * 0.045, 1.03, -0.12), Vector3(0.02, 0.05, 0.085), Basis.IDENTITY, 0.004)
	parent.add_child(b.node())
	for k in n:
		var g := Gear.gun("skeet")
		g.transform = t * Transform3D(Basis(Vector3.RIGHT, -PI / 2 + 0.16), Vector3((k - (n - 1) * 0.5) * 0.24, 0.50, 0.0))
		parent.add_child(g)


## Cacos de prato espalhados no chão (laranja), num retângulo, e (hulls > 0) cartuchos vazios perto de `at`.
static func shards(parent: Node3D, r: Rect2, n := 260, sd := 4, hulls: Array = []) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var b := Build.new()
	for k in n:
		var p := Vector3(rng.randf_range(r.position.x, r.end.x), 0.02, rng.randf_range(r.position.y, r.end.y))
		var a := rng.randf() * TAU
		var s := rng.randf_range(0.02, 0.06)
		b.color(Color("#ff7a2a") if k % 5 != 0 else Color("#1c1c20"), 0.6).mat("plastico")
		b.tri(p, p + Vector3(cos(a) * s, 0.012, sin(a) * s), p + Vector3(cos(a + 1.9) * s, 0.0, sin(a + 1.9) * s))
		b.tri(p + Vector3(0, 0.008, 0), p + Vector3(cos(a + 1.9) * s, 0.0, sin(a + 1.9) * s), p + Vector3(cos(a + 3.6) * s * 0.7, 0.006, sin(a + 3.6) * s * 0.7))
	for h: Vector3 in hulls:
		for k in 7:
			var q := h + Vector3(rng.randf_range(0.5, 1.3), 0.045, rng.randf_range(-0.8, 0.8))
			var a2 := rng.randf() * TAU
			var dir := Vector3(cos(a2), 0, sin(a2))
			b.color(Color(["#c8303a", "#2a5ad0", "#16181e"][k % 3]), 0.5).mat("plastico")
			b.cyl(q, q + dir * 0.055, 0.0105, 6)
			b.color(Color("#d9b24a"), 0.3).mat("cromado")
			b.cyl(q - dir * 0.012, q, 0.011, 6)
	parent.add_child(b.node(null, false))


## Tenda de 3 x 3 m: pés telescópicos com sapata, treliça em tesoura, lona em pirâmide com saia e bandô.
static func tent(b: Build, t: Transform3D, col := WHITE, s := 3.0) -> void:
	var old := b.xf
	b.at(t)
	var hs := s * 0.5
	b.color(Color("#d8dbe2"), 0.4).mat("metal_escovado")
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var p := Vector3(sx * hs, 0, sz * hs)
			b.beam(p, p + Vector3(0, 2.2, 0), 0.04, 0.04, Vector3.RIGHT)
			b.box(p + Vector3(0, 0.006, 0), Vector3(0.12, 0.012, 0.12), Basis.IDENTITY, 0.002)
	for k in 4:
		var bq := Basis(Vector3.UP, k * PI * 0.5)
		for j in 3:
			var x0 := lerpf(-hs, hs, j / 3.0)
			var x1 := lerpf(-hs, hs, (j + 1) / 3.0)
			b.cyl(bq * Vector3(x0, 2.15, hs), bq * Vector3(x1, 1.85, hs), 0.008, 4)
			b.cyl(bq * Vector3(x0, 1.85, hs), bq * Vector3(x1, 2.15, hs), 0.008, 4)
	b.cyl(Vector3(0, 2.2, 0), Vector3(0, 3.05, 0), 0.015, 6)
	# lona: quatro águas com barriga leve e bandô
	var top := Vector3(0, 3.1, 0)
	for k in 4:
		var ang := k * PI * 0.5
		var bx := Basis(Vector3.UP, ang)
		b.color(col if k % 2 == 0 else col.darkened(0.04), 0.8).mat("lona")
		var n := 4
		for i in n:
			for j in n:
				var q: Array = []
				for e: Array in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
					var u: float = float(e[0]) / n
					var v: float = float(e[1]) / n
					var edge := Vector3(lerpf(-hs - 0.04, hs + 0.04, u), 2.22, hs + 0.04)
					var pt := top.lerp(edge, v)
					pt.y -= 0.07 * sin(v * PI) * sin(u * PI)
					q.append(bx * pt)
				if j == 0:
					b.tri(q[0], q[3], q[2])
				else:
					b.quad(q[0], q[3], q[2], q[1])
		b.color(col.darkened(0.12), 0.8).mat("lona")
		var pv := PackedVector2Array()
		for i in 13:
			pv.append(Vector2(lerpf(-hs - 0.04, hs + 0.04, i / 12.0), hs + 0.045 + (0.012 if i % 2 == 0 else 0.0)))
		b.at(t * Transform3D(bx * Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO))
		b.sheet(pv, -2.23, -1.98, 0.004)
		b.at(t)
	b.at(old)


## Sede do clube de tiro: casa térrea comprida com varanda coberta. A frente (varanda) olha para +Z. L = comprimento.
static func clubhouse(parent: Node3D, t: Transform3D, L := 18.0, title := "CLUBE DE TIRO") -> void:
	var b := Build.new()
	b.at(t)
	var D := 7.0
	var H := 3.1
	# base, paredes rebocadas com faixa, cunhais
	b.color(Color("#b9b9b2"), 0.9).mat("concreto")
	b.box(Vector3(0, 0.15, -1.0), Vector3(L + 0.6, 0.3, D + 5.4), Basis.IDENTITY, 0.02)
	b.color(Color("#efe9da"), 0.85).mat("pintura")
	b.box(Vector3(0, 0.3 + H * 0.5, -D * 0.5), Vector3(L, H, D), Basis.IDENTITY, 0.01)
	b.color(Color("#6a4a34"), 0.8).mat("madeira")
	b.box(Vector3(0, 0.75, -D * 0.5), Vector3(L + 0.03, 0.9, D + 0.03), Basis.IDENTITY, 0.01)
	# telhado de duas águas com telha de chapa, cumeeira, beirais e empenas
	var rise := 1.9
	for s: float in [-1.0, 1.0]:
		var ang := atan2(rise, D * 0.5 + 0.6)
		var len := sqrt(rise * rise + (D * 0.5 + 0.6) * (D * 0.5 + 0.6))
		b.color(Color("#8a3b30"), 0.55).mat("metal_pintado")
		var pf := PackedVector2Array()
		var nw := int(L / 0.18)
		for i in nw + 1:
			pf.append(Vector2(-L * 0.5 - 0.5 + (L + 1.0) * i / nw, 0.02 if i % 2 == 0 else -0.02))
		b.at(t * Transform3D(Basis(Vector3.RIGHT, s * ang), Vector3(0, 0.3 + H + rise * 0.5 + 0.03, -D * 0.5 + s * (D * 0.25 + 0.3))))
		b.sheet(pf, -len * 0.5, len * 0.5, 0.005)
		b.at(t)
		b.color(Color("#f6f3ea"), 0.7).mat("pintura")
		b.box(Vector3(0, 0.3 + H - 0.02, -D * 0.5 + s * (D * 0.5 + 0.6)), Vector3(L + 1.0, 0.16, 0.03), Basis.IDENTITY, 0.005)
	b.color(Color("#6f2f27"), 0.5).mat("metal_pintado")
	b.beam(Vector3(-L * 0.5 - 0.5, 0.3 + H + rise + 0.05, -D * 0.5), Vector3(L * 0.5 + 0.5, 0.3 + H + rise + 0.05, -D * 0.5), 0.24, 0.08)
	b.color(Color("#efe9da"), 0.85).mat("pintura")
	for sx: float in [-1.0, 1.0]:
		b.at(t * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(sx * L * 0.5, 0, -D * 0.5)))
		b.prism(PackedVector2Array([Vector2(-D * 0.5, 0.3 + H), Vector2(D * 0.5, 0.3 + H), Vector2(0, 0.3 + H + rise * 0.86)]), -0.1, 0.1)
		b.at(t)
	# varanda: deque de tábuas, pilares, viga, cobertura e guarda-corpo
	b.color(Color("#9a7448"), 0.8).mat("madeira")
	for k in int(3.4 / 0.14):
		b.box(Vector3(0, 0.32, 0.08 + k * 0.14), Vector3(L, 0.035, 0.13), Basis.IDENTITY, 0.004)
	var np := int(L / 3.0) + 1
	for i in np:
		var x := -L * 0.5 + 0.15 + (L - 0.3) * i / (np - 1)
		b.color(Color("#f6f3ea"), 0.7).mat("pintura")
		b.beam(Vector3(x, 0.33, 3.3), Vector3(x, 2.95, 3.3), 0.14, 0.14, Vector3.RIGHT)
		b.box(Vector3(x, 0.42, 3.3), Vector3(0.2, 0.16, 0.2), Basis.IDENTITY, 0.01)
		b.box(Vector3(x, 2.88, 3.3), Vector3(0.2, 0.12, 0.2), Basis.IDENTITY, 0.01)
		if i < np - 1 and i != np / 2 - 1:
			var x1 := -L * 0.5 + 0.15 + (L - 0.3) * (i + 1) / (np - 1)
			b.beam(Vector3(x, 1.25, 3.3), Vector3(x1, 1.25, 3.3), 0.07, 0.05)
			b.beam(Vector3(x, 0.5, 3.3), Vector3(x1, 0.5, 3.3), 0.05, 0.05)
			var nbal := int((x1 - x) / 0.13)
			for j in range(1, nbal):
				b.beam(Vector3(lerpf(x, x1, float(j) / nbal), 0.5, 3.3), Vector3(lerpf(x, x1, float(j) / nbal), 1.23, 3.3), 0.025, 0.025, Vector3.RIGHT, 0.0)
	b.color(Color("#f6f3ea"), 0.7).mat("pintura")
	b.beam(Vector3(-L * 0.5, 3.05, 3.3), Vector3(L * 0.5, 3.05, 3.3), 0.16, 0.2)
	b.color(Color("#8a3b30"), 0.55).mat("metal_pintado")
	var pv := PackedVector2Array()
	var nv := int(L / 0.18)
	for i in nv + 1:
		pv.append(Vector2(-L * 0.5 - 0.3 + (L + 0.6) * i / nv, 0.02 if i % 2 == 0 else -0.02))
	b.at(t * Transform3D(Basis(Vector3.RIGHT, 0.09), Vector3(0, 3.33, 1.75)))
	b.sheet(pv, -1.95, 1.95, 0.005)
	b.at(t)
	# janelas com caixilho, vidro, peitoril e venezianas; portas duplas no meio
	var nwn := int(L / 3.0)
	for i in nwn:
		var x := -L * 0.5 + (i + 0.5) * L / nwn
		if i == nwn / 2:
			b.color(Color("#5a3d2a"), 0.6).mat("madeira")
			b.box(Vector3(x, 1.42, 0.02), Vector3(1.9, 2.24, 0.06), Basis.IDENTITY, 0.01)
			for s: float in [-1.0, 1.0]:
				b.color(Color("#7a5538"), 0.6).mat("madeira")
				b.box(Vector3(x + s * 0.44, 1.38, 0.05), Vector3(0.82, 2.08, 0.04), Basis.IDENTITY, 0.008)
				b.color(Color(0.55, 0.72, 0.8), 0.1).mat("vidro")
				b.box(Vector3(x + s * 0.44, 1.75, 0.062), Vector3(0.6, 1.0, 0.012), Basis.IDENTITY, 0.0)
				b.color(STEEL, 0.3).mat("cromado")
				b.cyl(Vector3(x + s * 0.08, 1.2, 0.08), Vector3(x + s * 0.08, 1.5, 0.08), 0.012, 6)
			continue
		b.color(Color("#f6f3ea"), 0.7).mat("pintura")
		b.box(Vector3(x, 1.75, 0.02), Vector3(1.5, 1.3, 0.06), Basis.IDENTITY, 0.008)
		b.box(Vector3(x, 1.08, 0.06), Vector3(1.62, 0.05, 0.14), Basis.IDENTITY, 0.01)
		b.color(Color(0.5, 0.68, 0.78), 0.1).mat("vidro")
		b.box(Vector3(x, 1.75, 0.045), Vector3(1.34, 1.14, 0.012), Basis.IDENTITY, 0.0)
		b.color(Color("#f6f3ea"), 0.7).mat("pintura")
		b.box(Vector3(x, 1.75, 0.055), Vector3(0.04, 1.14, 0.02), Basis.IDENTITY, 0.0)
		b.box(Vector3(x, 1.75, 0.055), Vector3(1.34, 0.04, 0.02), Basis.IDENTITY, 0.0)
		b.color(Color("#2f6f5a"), 0.7).mat("madeira")
		for s: float in [-1.0, 1.0]:
			b.box(Vector3(x + s * 1.02, 1.75, 0.03), Vector3(0.5, 1.26, 0.035), Basis.IDENTITY, 0.006)
			for k in 9:
				b.box(Vector3(x + s * 1.02, 1.22 + k * 0.132, 0.052), Vector3(0.42, 0.03, 0.012), Basis(Vector3.RIGHT, 0.4), 0.0)
	# degraus da varanda, bancos, vasos e letreiro
	b.color(Color("#b9b9b2"), 0.9).mat("concreto")
	for k in 2:
		b.box(Vector3(0, 0.08 + k * 0.12, 3.75 + (1 - k) * 0.3), Vector3(3.2, 0.14, 0.34), Basis.IDENTITY, 0.012)
	for sx: float in [-1.0, 1.0]:
		var bx := sx * (L * 0.5 - 2.6)
		b.color(Color("#7a5538"), 0.7).mat("madeira")
		for k in 3:
			b.box(Vector3(bx, 0.78, 0.45 + k * 0.13), Vector3(1.8, 0.035, 0.11), Basis.IDENTITY, 0.006)
		for k in 2:
			b.box(Vector3(bx, 1.02 + k * 0.14, 0.34), Vector3(1.8, 0.11, 0.03), Basis.IDENTITY, 0.006)
		b.color(DARK, 0.5).mat("ferro")
		for s2: float in [-0.8, 0.8]:
			b.tube([Vector3(bx + s2, 0.34, 0.76), Vector3(bx + s2, 0.76, 0.72), Vector3(bx + s2, 0.76, 0.36), Vector3(bx + s2, 1.22, 0.32)], 0.018, 6)
			b.cyl(Vector3(bx + s2, 0.34, 0.38), Vector3(bx + s2, 0.76, 0.4), 0.018, 6)
		b.color(Color("#a8553a"), 0.85).mat("concreto")
		b.lathe(Vector3(sx * 2.3, 0.34, 2.9), [[0.0, 0.0], [0.2, 0.0], [0.28, 0.45], [0.31, 0.47], [0.31, 0.5], [0.25, 0.5]], 14)
		Jardim.bola(b, Vector3(sx * 2.3, 1.02, 2.9), 0.30, Vector3(1.0, 0.9, 1.0))
	b.color(NAVY, 0.6).mat("metal_pintado")
	b.box(Vector3(0, 3.55, 3.42), Vector3(5.6, 0.62, 0.06), Basis.IDENTITY, 0.01)
	b.color(GOLD, 0.5).mat("metal_pintado")
	b.box(Vector3(0, 3.22, 3.455), Vector3(5.6, 0.04, 0.012), Basis.IDENTITY, 0.0)
	# chaminé e antena
	b.color(Color("#a8553a"), 0.9).mat("concreto")
	b.box(Vector3(L * 0.3, 0.3 + H + rise * 0.7, -D * 0.5 - 1.0), Vector3(0.7, 1.6, 0.7), Basis.IDENTITY, 0.015)
	b.box(Vector3(L * 0.3, 0.3 + H + rise * 0.7 + 0.84, -D * 0.5 - 1.0), Vector3(0.86, 0.1, 0.86), Basis.IDENTITY, 0.015)
	parent.add_child(b.node())
	var l := Stage.label(parent, title, t * Vector3(0, 3.58, 3.46), 0.36, Color.WHITE)
	l.basis = t.basis
	l.double_sided = false


## Poste com alto-falantes de corneta e refletor. h = altura.
static func speaker_pole(b: Build, p: Vector3, yaw := 0.0, h := 6.0) -> void:
	var old := b.xf
	b.at(old * Transform3D(Basis(Vector3.UP, yaw), p))
	b.color(Color("#9aa1ad"), 0.45).mat("galvanizado")
	b.tube([Vector3.ZERO, Vector3(0, h * 0.5, 0), Vector3(0, h, 0)], [0.07, 0.06, 0.045], 8)
	b.lathe(Vector3.ZERO, [[0.16, 0.0], [0.16, 0.03], [0.08, 0.2]], 10)
	b.beam(Vector3(-0.5, h - 0.3, 0), Vector3(0.5, h - 0.3, 0), 0.05, 0.05)
	for s: float in [-1.0, 1.0]:
		b.color(Color("#d9dbe2"), 0.5).mat("plastico")
		b.at(old * Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.UP, s * 0.5) * Basis(Vector3.RIGHT, PI * 0.5 + 0.2), p + Basis(Vector3.UP, yaw) * Vector3(s * 0.42, h - 0.45, 0.05)))
		b.lathe(Vector3.ZERO, [[0.03, 0.0], [0.04, 0.12], [0.09, 0.26], [0.17, 0.36], [0.18, 0.36], [0.0, 0.1]], 14)
		b.at(old * Transform3D(Basis(Vector3.UP, yaw), p))
	b.color(DARK, 0.5).mat("metal_pintado")
	b.box(Vector3(0, h + 0.1, 0.1), Vector3(0.5, 0.3, 0.16), Basis(Vector3.RIGHT, 0.5), 0.01)
	b.color(Color(1.0, 0.97, 0.9), 0.2)
	b.glow = 0.8
	b.box(Vector3(0, h + 0.06, 0.17), Vector3(0.44, 0.24, 0.01), Basis(Vector3.RIGHT, 0.5), 0.0)
	b.glow = 0.0
	b.at(old)


## Cerca baixa de mourões e duas réguas de madeira, de a até c.
static func rail_fence(b: Build, a: Vector3, c: Vector3, h := 1.1) -> void:
	var L := a.distance_to(c)
	var n := maxi(1, int(L / 2.4))
	for i in n + 1:
		var p := a.lerp(c, float(i) / n)
		b.color(Color("#f2efe6"), 0.75).mat("madeira")
		b.beam(p, p + Vector3(0, h + 0.08, 0), 0.11, 0.11, (c - a).normalized())
		b.color(Color("#d9d5c8"), 0.75).mat("madeira")
		b.box(p + Vector3(0, h + 0.1, 0), Vector3(0.14, 0.03, 0.14), Basis.IDENTITY, 0.008)
		if i < n:
			var q := a.lerp(c, float(i + 1) / n)
			b.color(Color("#f2efe6"), 0.75).mat("madeira")
			for y: float in [h * 0.45, h * 0.88]:
				b.beam(p + Vector3(0, y, 0), q + Vector3(0, y, 0), 0.035, 0.12)


## Lixeira de tela com saco.
static func bin(b: Build, p: Vector3) -> void:
	b.color(Color("#3a4058"), 0.6).mat("metal_pintado")
	b.lathe(p, [[0.0, 0.0], [0.2, 0.0], [0.2, 0.02], [0.24, 0.7], [0.26, 0.72], [0.24, 0.72], [0.19, 0.04]], 14)
	b.color(Color("#16181e"), 0.5).mat("plastico")
	b.lathe(p + Vector3(0, 0.6, 0), [[0.235, 0.0], [0.255, 0.13], [0.27, 0.10], [0.26, 0.0]], 14)


# ------------------------------------------------------------------ levantamento de peso

## Anilhas oficiais: [kg, cor, raio, largura]. As de 10 kg para cima são de borracha, com 45 cm de diâmetro.
const PLATES := [[25.0, "#c8262f", 0.225, 0.064], [20.0, "#2450c4", 0.225, 0.054], [15.0, "#eebb18", 0.225, 0.042], [10.0, "#23904a", 0.225, 0.034],
	[5.0, "#f2f2f2", 0.115, 0.027], [2.5, "#c8262f", 0.095, 0.02], [2.0, "#2450c4", 0.086, 0.018], [1.5, "#eebb18", 0.078, 0.016], [1.0, "#23904a", 0.07, 0.014], [0.5, "#f2f2f2", 0.062, 0.012]]


## Uma anilha em x (a face de dentro), crescendo para o lado s (+1 ou -1) do eixo X da peça.
static func plate(b: Build, x: float, s: float, spec: Array) -> void:
	var R: float = spec[2]
	var th: float = spec[3]
	var old := b.xf
	b.at(old * Transform3D(Basis(Vector3.BACK, -PI * 0.5 * s), Vector3(x * s, 0, 0)))
	var c := Color(str(spec[1]))
	if R > 0.2:
		# borracha com aro rebaixado, friso claro e cubo de aço
		b.color(c, 0.62).mat("borracha")
		b.lathe(Vector3.ZERO, [[0.074, 0.0], [0.078, th * 0.14], [R * 0.84, th * 0.14], [R * 0.9, 0.0], [R - 0.004, 0.0], [R, 0.005], [R, th - 0.005], [R - 0.004, th], [R * 0.9, th], [R * 0.84, th * 0.86], [0.078, th * 0.86], [0.074, th]], 40)
		b.color(c.lightened(0.55), 0.6).mat("pintura")
		for y: float in [th * 0.14 - 0.0006, th * 0.86 + 0.0006]:
			b.lathe(Vector3.ZERO, [[R * 0.56, y], [R * 0.62, y]], 40)
		b.color(Color("#cfd3db"), 0.3).mat("metal_escovado")
		b.lathe(Vector3.ZERO, [[0.0255, -0.001], [0.07, -0.001], [0.075, 0.004], [0.075, th - 0.004], [0.07, th + 0.001], [0.0255, th + 0.001]], 24)
	else:
		b.color(c, 0.5).mat("metal_pintado")
		b.lathe(Vector3.ZERO, [[0.0255, 0.0], [R - 0.004, 0.0], [R, 0.004], [R, th - 0.004], [R - 0.004, th], [0.0255, th]], 28)
		b.color(c.darkened(0.25), 0.5).mat("metal_pintado")
		for y: float in [-0.0005, th + 0.0005]:
			b.lathe(Vector3.ZERO, [[R * 0.55, y], [R * 0.7, y]], 28)
	b.at(old)


## Presilha de 2,5 kg: corpo, anel de aperto e borboleta.
static func collar(b: Build, x: float, s: float) -> void:
	var old := b.xf
	b.at(old * Transform3D(Basis(Vector3.BACK, -PI * 0.5 * s), Vector3(x * s, 0, 0)))
	b.color(Color("#d9dce3"), 0.25).mat("cromado")
	b.lathe(Vector3.ZERO, [[0.0255, 0.0], [0.05, 0.0], [0.053, 0.004], [0.053, 0.02], [0.04, 0.024], [0.04, 0.05], [0.036, 0.054], [0.0255, 0.054]], 20)
	b.color(Color("#2a2e3c"), 0.5).mat("metal_pintado")
	b.cyl(Vector3(0.04, 0.037, 0), Vector3(0.085, 0.037, 0), 0.007, 6)
	b.cyl(Vector3(0.085, 0.022, 0), Vector3(0.085, 0.052, 0), 0.009, 6)
	b.at(old)


## Barra olímpica carregada com w kg (20 kg a masculina, 15 kg a feminina; duas presilhas de 2,5 kg).
## Devolve um nó com o eixo no meio e as duas pontas carregadas em nós próprios ("L" e "R"), para a barra vergar.
static func barbell(w: float, female := false, loaded := true) -> Node3D:
	var root := Node3D.new()
	var half := 0.655
	var sl := 0.32 if female else 0.415
	var rs := 0.0125 if female else 0.014
	var b := Build.new()
	b.color(Color("#c8ccd6"), 0.28).mat("metal_escovado")
	b.cyl(Vector3(-half, 0, 0), Vector3(half, 0, 0), rs, 14)
	# recartilhado em faixas (a feminina não tem a faixa do meio)
	b.color(Color("#9ea3ae"), 0.6).mat("metal_escovado")
	for k: Array in [[0.10, 0.48], [0.50, 0.62]] + ([] if female else [[0.0, 0.06]]):
		for s: float in [-1.0, 1.0]:
			b.cyl(Vector3(s * float(k[0]), 0, 0), Vector3(s * float(k[1]), 0, 0), rs + 0.0005, 14)
	root.add_child(b.node())
	var left := (w - (15.0 if female else 20.0) - 5.0) * 0.5
	for s: float in [-1.0, 1.0]:
		var e := Build.new()
		# ombro da luva, luva e tampa
		e.color(Color("#b8bcc8"), 0.25).mat("cromado")
		e.at(Transform3D(Basis(Vector3.BACK, -PI * 0.5 * s), Vector3.ZERO))
		e.lathe(Vector3.ZERO, [[rs, -0.01], [0.04, -0.01], [0.042, 0.0], [0.042, 0.022], [0.025, 0.03], [0.025, sl], [0.022, sl + 0.004], [0.0, sl + 0.004]], 18)
		e.at(Transform3D.IDENTITY)
		var x := 0.031
		var r := left if loaded else 0.0
		for p: Array in PLATES:
			if float(p[0]) < 5.0:
				continue
			while r >= float(p[0]) - 0.01 and x < sl - 0.08:
				r -= float(p[0])
				plate(e, x, s, p)
				x += float(p[3]) + 0.0015
		if loaded:
			collar(e, x, s)
			x += 0.056
		# as anilhas pequenas vão por fora da presilha
		for p: Array in PLATES:
			if float(p[0]) >= 5.0:
				continue
			while r >= float(p[0]) - 0.01 and x < sl - 0.01:
				r -= float(p[0])
				plate(e, x, s, p)
				x += float(p[3]) + 0.001
		var n := e.node()
		n.name = "R" if s > 0 else "L"
		n.position = Vector3(half * s, 0, 0)
		root.add_child(n)
	return root


## Plataforma de competição de 4 x 4 m: tábuas com emendas, moldura pintada, faixa central e cantoneiras.
## A origem fica no centro, no nível do estrado; o tampo fica a h.
static func lift_platform(b: Build, h := 0.1, col := TEAL) -> void:
	# base de borracha e tábuas (corridas em X, como a barra)
	b.color(Color("#1a1c24"), 0.9).mat("borracha")
	b.box(Vector3(0, 0.012, 0), Vector3(4.06, 0.024, 4.06), Basis.IDENTITY, 0.004)
	var nb := 20
	for k in nb:
		var z := -2.0 + (k + 0.5) * 4.0 / nb
		for j in 2:
			var x0 := -2.0 + j * 2.0 + (0.5 if k % 2 == 0 else -0.5) * j
			var x1 := 2.0 if j == 1 else x0 + 2.0 + (0.5 if k % 2 == 0 else -0.5)
			b.color(Color("#d9b27a").lerp(Color("#c79c62"), fposmod(k * 0.37 + j * 0.61, 1.0)), 0.5).mat("madeira")
			b.box(Vector3((x0 + x1) * 0.5, 0.024 + (h - 0.024) * 0.5, z), Vector3(x1 - x0 - 0.002, h - 0.024, 4.0 / nb - 0.002), Basis.IDENTITY, 0.0025)
	# moldura pintada de 5 cm por dentro da borda e marca do centro
	b.color(col, 0.55).mat("pintura")
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(s * 1.955, h + 0.0006, 0), Vector3(0.05, 0.0012, 3.96), Basis.IDENTITY, 0.0)
		b.box(Vector3(0, h + 0.0006, s * 1.955), Vector3(3.96, 0.0012, 0.05), Basis.IDENTITY, 0.0)
	b.color(Color("#f4f4f0"), 0.55).mat("pintura")
	b.box(Vector3(0, h + 0.0006, 0), Vector3(0.6, 0.0012, 0.03), Basis.IDENTITY, 0.0)
	b.box(Vector3(0, h + 0.0006, 0), Vector3(0.03, 0.0012, 0.3), Basis.IDENTITY, 0.0)
	# cantoneira de alumínio na borda e parafusos
	b.color(Color("#b9bdc8"), 0.35).mat("metal_escovado")
	for k in 4:
		var bq := Basis(Vector3.UP, k * PI * 0.5)
		b.angle(bq * Vector3(-2.02, h + 0.003, 2.02), bq * Vector3(2.02, h + 0.003, 2.02), 0.035, 0.004, Vector3.DOWN)
		for j in 9:
			b.rivet(bq * Vector3(-1.8 + j * 0.45, h + 0.004, 2.005), Vector3.UP, 0.005)


## Árvore de anilhas: cavalete com pinos e as anilhas guardadas por cor, e barras de reserva deitadas em cima.
static func plate_rack(b: Build, t: Transform3D, female := false) -> void:
	var old := b.xf
	b.at(t)
	b.color(Color("#2a2e3c"), 0.5).mat("metal_pintado")
	for sx: float in [-0.75, 0.75]:
		b.beam(Vector3(sx, 0, -0.3), Vector3(sx, 0, 0.3), 0.06, 0.05)
		b.beam(Vector3(sx, 0.02, 0), Vector3(sx, 0.62, 0), 0.06, 0.06, Vector3.RIGHT)
		b.foot(Vector3(sx, 0, -0.28), 0.02, 0.01)
		b.foot(Vector3(sx, 0, 0.28), 0.02, 0.01)
	b.beam(Vector3(-0.75, 0.3, 0), Vector3(0.75, 0.3, 0), 0.06, 0.06)
	b.beam(Vector3(-0.75, 0.62, 0), Vector3(0.75, 0.62, 0), 0.06, 0.06)
	var xs := [-0.6, -0.36, -0.12, 0.12, 0.36, 0.6]
	for k in xs.size():
		for sz: float in [-1.0, 1.0]:
			var x: float = xs[k]
			b.color(Color("#b8bcc8"), 0.3).mat("cromado")
			b.cyl(Vector3(x, 0.3, sz * 0.03), Vector3(x, 0.33, sz * 0.26), 0.024, 10)
			var spec: Array = PLATES[(k + (0 if sz > 0 else 2)) % 5]
			var z := 0.05
			for j in (3 if float(spec[2]) > 0.2 else 4):
				b.at(t * Transform3D(Basis(Vector3.UP, -PI * 0.5 * sz) * Basis(Vector3.BACK, 0.11), Vector3(x, 0.3 + z * 0.115, 0)))
				plate(b, z, 1.0, spec)
				z += float(spec[3]) + 0.003
				b.at(t)
	b.at(old)


## Mesa de árbitro: cadeira, mesinha com saia, caixa de comando com botão branco e vermelho e bandeirinha.
## Devolve o lugar de quem senta.
static func ref_desk(b: Build, t: Transform3D, col := NAVY) -> Transform3D:
	var old := b.xf
	b.at(t)
	b.color(Color("#d9dbe2"), 0.45).mat("plastico")
	b.box(Vector3(0, 0.72, 0.55), Vector3(0.8, 0.03, 0.5), Basis.IDENTITY, 0.006)
	b.color(STEEL, 0.4).mat("metal_pintado")
	for sx: float in [-0.34, 0.34]:
		b.tube([Vector3(sx, 0.7, 0.36), Vector3(sx, 0.02, 0.36), Vector3(sx, 0.02, 0.74), Vector3(sx, 0.7, 0.74)], 0.012, 6)
	b.color(col, 0.9).mat("tecido")
	b.box(Vector3(0, 0.37, 0.81), Vector3(0.82, 0.68, 0.006), Basis.IDENTITY, 0.0)
	b.color(GOLD, 0.6).mat("lona")
	b.box(Vector3(0, 0.6, 0.815), Vector3(0.82, 0.03, 0.004), Basis.IDENTITY, 0.0)
	b.color(DARK, 0.5).mat("plastico")
	b.rbox(Vector3(0, 0.765, 0.52), Vector3(0.26, 0.06, 0.16), 0.012)
	b.color(Color("#f4f4f4"), 0.4).mat("plastico")
	b.lathe(Vector3(-0.06, 0.795, 0.52), [[0.03, 0.0], [0.03, 0.012], [0.024, 0.018], [0.0, 0.018]], 12)
	b.color(Color("#e8202c"), 0.4).mat("plastico")
	b.lathe(Vector3(0.06, 0.795, 0.52), [[0.03, 0.0], [0.03, 0.012], [0.024, 0.018], [0.0, 0.018]], 12)
	b.color(Color("#16181e"), 0.7).mat("borracha")
	b.tube([Vector3(0.13, 0.76, 0.52), Vector3(0.3, 0.74, 0.6), Vector3(0.38, 0.4, 0.78), Vector3(0.4, 0.01, 0.9), Vector3(0.9, 0.01, 1.3)], 0.006, 5)
	Props.bottle(b, Vector3(-0.3, 0.735, 0.62), TEAL)
	b.at(old)
	return Props.chair(b, t, col)


## Luzes dos árbitros para o público e o atleta: barra com três lanternas duplas num poste.
## Devolve [[branca, vermelha], ...] (nós para acender com lights_set).
static func ref_lights(parent: Node3D, t: Transform3D, h := 2.4) -> Array:
	var b := Build.new()
	b.at(t)
	b.color(STEEL, 0.4).mat("metal_pintado")
	b.tube([Vector3(0, 0, 0), Vector3(0, h * 0.5, 0), Vector3(0, h - 0.2, 0)], [0.04, 0.035, 0.03], 8)
	b.lathe(Vector3.ZERO, [[0.26, 0.0], [0.26, 0.025], [0.05, 0.06]], 14)
	b.color(DARK, 0.5).mat("metal_pintado")
	b.rbox(Vector3(0, h, 0), Vector3(1.26, 0.44, 0.16), 0.03)
	for k in 3:
		b.color(Color("#0a0b10"), 0.4).mat("plastico")
		b.at(t * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3((k - 1) * 0.4, h, 0.08)))
		b.lathe(Vector3.ZERO, [[0.15, 0.0], [0.165, 0.06], [0.155, 0.06], [0.14, 0.004], [0.0, 0.004]], 20)
		b.at(t)
	parent.add_child(b.node())
	var out: Array = []
	for k in 3:
		var pair: Array = []
		for c: Color in [Color(1.0, 0.98, 0.92), Color("#ff2a22")]:
			var lb := Build.new()
			lb.at(t)
			lb.color(c, 0.3).mat("led")
			lb.glow = 2.6
			disc(lb, 0.138, 0.088, 24, Vector2((k - 1) * 0.4, h))
			var ln := lb.node(null, false)
			ln.visible = false
			parent.add_child(ln)
			pair.append(ln)
		out.append(pair)
	return out


## Acende as luzes: v = [] apaga tudo; senão três valores (true branca, false vermelha).
static func lights_set(lamps: Array, v: Array) -> void:
	for k in lamps.size():
		(lamps[k][0] as Node3D).visible = k < v.size() and bool(v[k])
		(lamps[k][1] as Node3D).visible = k < v.size() and not bool(v[k])


## Plataforma de aquecimento: tablado de madeira entre duas faixas de borracha, com suporte de agachamento ao fundo.
static func warmup_platform(b: Build, t: Transform3D) -> void:
	var old := b.xf
	b.at(t)
	b.color(Color("#1a1c24"), 0.9).mat("borracha")
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(s * 1.0, 0.025, 0), Vector3(0.9, 0.05, 2.5), Basis.IDENTITY, 0.006)
	for k in 5:
		b.color(Color("#d2a970") if k % 2 == 0 else Color("#c49a60"), 0.5).mat("madeira")
		b.box(Vector3(-0.44 + k * 0.22, 0.025, 0), Vector3(0.218, 0.05, 2.5), Basis.IDENTITY, 0.003)
	b.color(Color("#b9bdc8"), 0.35).mat("metal_escovado")
	for k in 4:
		var bq := Basis(Vector3.UP, k * PI * 0.5)
		var hw := 1.46 if k % 2 == 0 else 1.26
		var hl := 1.26 if k % 2 == 0 else 1.46
		b.angle(bq * Vector3(-hw, 0.052, hl), bq * Vector3(hw, 0.052, hl), 0.03, 0.004, Vector3.DOWN)
	# suporte de agachamento
	b.color(Color("#c8262f"), 0.5).mat("metal_pintado")
	for s: float in [-1.0, 1.0]:
		b.beam(Vector3(s * 0.6, 0, -1.7), Vector3(s * 0.6, 1.75, -1.7), 0.07, 0.07, Vector3.RIGHT)
		b.beam(Vector3(s * 0.6, 0.03, -2.1), Vector3(s * 0.6, 0.03, -1.3), 0.07, 0.06)
		b.beam(Vector3(s * 0.6, 0.06, -2.05), Vector3(s * 0.6, 0.9, -1.72), 0.05, 0.05, Vector3.RIGHT)
		b.color(Color("#b8bcc8"), 0.3).mat("cromado")
		b.box(Vector3(s * 0.6, 1.42, -1.6), Vector3(0.06, 0.02, 0.14), Basis.IDENTITY, 0.004)
		b.box(Vector3(s * 0.6, 1.46, -1.535), Vector3(0.06, 0.1, 0.012), Basis.IDENTITY, 0.004)
		b.color(Color("#c8262f"), 0.5).mat("metal_pintado")
	b.beam(Vector3(-0.6, 0.2, -2.05), Vector3(0.6, 0.2, -2.05), 0.05, 0.05)
	b.at(old)



# ------------------------------------------------------------------ golfe

## Carrinho de golfe: chassi, capota em quatro colunas, para-brisa, banco, volante, rodas e duas bolsas atrás.
## A frente olha para +Z.
static func golf_cart(b: Build, t: Transform3D, col := Color("#f4f4f0")) -> void:
	var old := b.xf
	b.at(t)
	# chassi e carenagem
	b.color(Color("#2a2e3c"), 0.6).mat("metal_pintado")
	b.box(Vector3(0, 0.30, 0), Vector3(1.05, 0.10, 2.2), Basis.IDENTITY, 0.02)
	b.color(col, 0.35).mat("plastico")
	b.rbox(Vector3(0, 0.52, 0.82), Vector3(1.16, 0.38, 0.72), 0.12)
	b.rbox(Vector3(0, 0.50, -0.62), Vector3(1.16, 0.34, 0.9), 0.1)
	b.box(Vector3(0, 0.37, 0.1), Vector3(1.16, 0.06, 0.8), Basis.IDENTITY, 0.02)
	# faróis e para-choque
	b.color(Color(1.0, 0.98, 0.9), 0.2).mat("vidro")
	for sx: float in [-0.38, 0.38]:
		b.ball(Vector3(sx, 0.56, 1.17), 0.07, 8, Vector3(1, 1, 0.4))
	b.color(Color("#16181e"), 0.7).mat("borracha")
	b.rbox(Vector3(0, 0.34, 1.2), Vector3(1.1, 0.09, 0.07), 0.03)
	# banco e encosto
	b.color(Color("#d9cdb4"), 0.8).mat("couro")
	b.rbox(Vector3(0, 0.76, -0.38), Vector3(1.04, 0.14, 0.5), 0.05)
	b.rbox(Vector3(0, 1.08, -0.66), Vector3(1.04, 0.44, 0.12), 0.05, Basis(Vector3.RIGHT, -0.15))
	# painel, coluna e volante
	b.color(Color("#16181e"), 0.6).mat("plastico")
	b.box(Vector3(0, 0.78, 0.5), Vector3(1.0, 0.14, 0.1), Basis(Vector3.RIGHT, -0.5), 0.02)
	b.cyl(Vector3(-0.26, 0.74, 0.46), Vector3(-0.26, 1.02, 0.14), 0.016, 6)
	b.ring(Vector3(-0.26, 1.03, 0.13), 0.17, 0.014, Vector3(0, 0.66, -0.75), 18, 6)
	# capota: quatro colunas, teto com borda e para-brisa
	b.color(Color("#2a2e3c"), 0.5).mat("metal_pintado")
	for sx: float in [-0.5, 0.5]:
		b.tube([Vector3(sx, 0.68, 0.98), Vector3(sx, 1.2, 0.8), Vector3(sx, 1.86, 0.6)], 0.018, 6)
		b.tube([Vector3(sx, 0.64, -1.0), Vector3(sx, 1.3, -0.96), Vector3(sx, 1.86, -0.86)], 0.018, 6)
	b.color(col, 0.35).mat("plastico")
	b.rbox(Vector3(0, 1.9, -0.12), Vector3(1.22, 0.07, 1.74), 0.03)
	b.color(Color(0.7, 0.85, 0.92), 0.1).mat("acrilico")
	b.box(Vector3(0, 1.3, 0.78), Vector3(0.98, 1.1, 0.006), Basis(Vector3.RIGHT, -0.3), 0.0)
	# rodas com calota
	for sx: float in [-0.56, 0.56]:
		for sz: float in [0.78, -0.72]:
			b.color(Color("#141418"), 0.9).mat("borracha")
			b.at(t * Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(sx, 0.2, sz)))
			b.lathe(Vector3.ZERO, [[0.1, -0.09], [0.19, -0.09], [0.2, -0.07], [0.2, 0.07], [0.19, 0.09], [0.1, 0.09]], 18)
			b.color(Color("#d9dce3"), 0.3).mat("cromado")
			b.lathe(Vector3.ZERO, [[0.0, -0.095], [0.1, -0.095], [0.1, 0.095], [0.0, 0.095]], 12)
			b.at(t)
	# bolsas de tacos na traseira
	for sx: float in [-0.26, 0.26]:
		golf_bag(b, t * Transform3D(Basis(Vector3.RIGHT, -0.22), Vector3(sx, 0.68, -1.08)), CORAL if sx < 0 else NAVY, false)
	b.at(old)


## Bolsa de tacos em pé (com tripé quando legs), com as cabeças dos tacos aparecendo.
static func golf_bag(b: Build, t: Transform3D, col := NAVY, legs := true) -> void:
	var old := b.xf
	b.at(t)
	b.color(col, 0.8).mat("tecido")
	b.lathe(Vector3.ZERO, [[0.0, 0.0], [0.11, 0.0], [0.12, 0.03], [0.125, 0.5], [0.135, 0.84], [0.14, 0.86]], 14)
	b.color(col.darkened(0.3), 0.7).mat("couro")
	b.lathe(Vector3.ZERO, [[0.127, 0.3], [0.133, 0.32], [0.133, 0.4], [0.127, 0.42]], 14)
	b.rbox(Vector3(0, 0.45, 0.13), Vector3(0.14, 0.34, 0.06), 0.025)
	b.color(Color("#16181e"), 0.6).mat("plastico")
	b.lathe(Vector3(0, 0.86, 0), [[0.14, 0.0], [0.145, 0.02], [0.13, 0.03]], 14)
	b.color(Color("#16181e"), 0.8).mat("tecido")
	b.tube([Vector3(0, 0.8, -0.12), Vector3(0, 0.6, -0.2), Vector3(0, 0.3, -0.13)], 0.018, 6)
	for k in 6:
		var a := k * 1.05
		var p := Vector3(cos(a) * 0.07, 0.86, sin(a) * 0.07)
		b.color(Color("#cfd4dc"), 0.2).mat("cromado")
		b.cyl(p, p + Vector3(cos(a) * 0.03, 0.22 + (k % 3) * 0.05, sin(a) * 0.03), 0.005, 5)
		b.color(Color("#16181e") if k < 2 else Color("#c4c9d2"), 0.3).mat("metal_pintado" if k < 2 else "cromado")
		b.ball(p + Vector3(cos(a) * 0.035, 0.25 + (k % 3) * 0.05, sin(a) * 0.035), 0.036 if k < 2 else 0.022, 8, Vector3(1, 0.8, 1.3))
	if legs:
		b.color(Color("#cfd4dc"), 0.3).mat("metal_escovado")
		for sx: float in [-1.0, 1.0]:
			b.cyl(Vector3(sx * 0.06, 0.7, 0.1), Vector3(sx * 0.24, 0.0, 0.46), 0.007, 5)
	b.at(old)


## Placa do tee: pedestal de pedra, quadro de madeira e painel (o texto fica por conta de quem chama).
## Devolve o centro do painel.
static func tee_sign(b: Build, t: Transform3D) -> Transform3D:
	var old := b.xf
	b.at(t)
	b.color(Color("#9a968c"), 0.9).mat("concreto")
	b.rbox(Vector3(0, 0.2, 0), Vector3(1.3, 0.4, 0.42), 0.05)
	b.color(Color("#6a4a34"), 0.7).mat("madeira")
	for sx: float in [-0.52, 0.52]:
		b.beam(Vector3(sx, 0.4, 0), Vector3(sx, 1.55, 0), 0.09, 0.09, Vector3.RIGHT)
	b.box(Vector3(0, 1.58, 0), Vector3(1.3, 0.08, 0.16), Basis.IDENTITY, 0.01)
	b.color(Color("#1c4a2e"), 0.6).mat("metal_pintado")
	b.box(Vector3(0, 1.02, 0), Vector3(0.95, 0.9, 0.03), Basis.IDENTITY, 0.006)
	b.color(Color("#e8d9a8"), 0.5).mat("pintura")
	b.box(Vector3(0, 0.74, 0.017), Vector3(0.8, 0.012, 0.004), Basis.IDENTITY, 0.0)
	b.at(old)
	return t * Transform3D(Basis.IDENTITY, Vector3(0, 1.02, 0.02))


## Lavador de bolas num poste, com lixeira.
static func ball_washer(b: Build, p: Vector3) -> void:
	b.color(Color("#1c4a2e"), 0.5).mat("metal_pintado")
	b.cyl(p, p + Vector3(0, 0.9, 0), 0.025, 8)
	b.lathe(p, [[0.12, 0.0], [0.12, 0.02], [0.03, 0.05]], 10)
	b.color(Color("#c8262f"), 0.4).mat("plastico")
	b.rbox(p + Vector3(0, 1.0, 0), Vector3(0.14, 0.26, 0.14), 0.03)
	b.color(Color("#16181e"), 0.5).mat("plastico")
	b.cyl(p + Vector3(0, 1.13, 0), p + Vector3(0, 1.22, 0), 0.012, 6)
	b.ball(p + Vector3(0, 1.24, 0), 0.03, 8)
	b.color(Color("#f4f4f0"), 0.8).mat("tecido")
	b.box(p + Vector3(0.1, 0.72, 0), Vector3(0.01, 0.3, 0.16), Basis.IDENTITY, 0.0)


## Estaca de distância (100, 150, 200 m): poste baixo com faixa de cor.
static func yard_post(b: Build, p: Vector3, col: Color) -> void:
	b.color(Color("#f4f4f0"), 0.7).mat("madeira")
	b.cyl(p, p + Vector3(0, 0.75, 0), 0.045, 10)
	b.color(col, 0.6).mat("pintura")
	b.cyl(p + Vector3(0, 0.5, 0), p + Vector3(0, 0.68, 0), 0.047, 10)
	b.color(Color("#f4f4f0"), 0.7).mat("madeira")
	b.ball(p + Vector3(0, 0.76, 0), 0.045, 8, Vector3(1, 0.5, 1))


## Mastro da bandeira com copo, bandeirola de pano com dobras e pomo. p = centro do buraco, no nível do green.
static func pin(b: Build, p: Vector3, col := CORAL, wind := Vector3(1, 0, 0)) -> void:
	b.color(Color("#0c0d10"), 1.0).mat("plastico")
	b.cyl(p + Vector3(0, -0.11, 0), p + Vector3(0, 0.004, 0), 0.056, 20)
	b.color(Color("#f4f4f0"), 0.6).mat("plastico")
	b.ring(p + Vector3(0, 0.003, 0), 0.058, 0.004, Vector3.UP, 20, 4)
	b.color(Color("#f2e23a"), 0.5).mat("plastico")
	b.tube([p + Vector3(0, -0.1, 0), p + Vector3(0, 1.1, 0), p + Vector3(0, 2.2, 0)], [0.012, 0.008, 0.006], 8)
	b.color(Color("#16181e"), 0.5).mat("plastico")
	for y: float in [0.5, 1.0, 1.5]:
		b.cyl(p + Vector3(0, y, 0), p + Vector3(0, y + 0.08, 0), 0.0095, 8)
	b.ball(p + Vector3(0, 2.22, 0), 0.016, 8)
	var d := Vector3(wind.x, 0, wind.z).normalized() if Vector3(wind.x, 0, wind.z).length() > 0.01 else Vector3(1, 0, 0)
	var s := d.cross(Vector3.UP)
	b.color(col, 0.8).mat("tecido")
	var n := 7
	for i in n:
		var u0 := float(i) / n
		var u1 := float(i + 1) / n
		var a0 := p + Vector3(0, 2.18, 0) + d * (0.5 * u0) + s * (sin(u0 * 7.0) * 0.035 * u0)
		var a1 := p + Vector3(0, 2.18, 0) + d * (0.5 * u1) + s * (sin(u1 * 7.0) * 0.035 * u1)
		b.quad(a0, a1, a1 + Vector3(0, -0.34 + 0.05 * u1, 0), a0 + Vector3(0, -0.34 + 0.05 * u0, 0))
