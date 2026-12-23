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
