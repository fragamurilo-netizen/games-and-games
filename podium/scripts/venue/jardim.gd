class_name Jardim
extends RefCounted
## Jardinagem dos cenários: sebe podada, topiaria em cone e em bola, canteiro com flores. As folhas são cartões do mesmo material das
## árvores (Arvores.folha) presos ao próprio Build (`Build.verde`), então a planta acompanha a peça onde foi posta.

const VERDE := Color("#4c7a35")


## Um cartão de folhas na superfície da planta. p e n no espaço da peça.
static func _carta(b: Build, p: Vector3, n: Vector3, tam: float, cor: Color, luz: float, rg: RandomNumberGenerator) -> void:
	if b.verde == null:
		b.verde = SurfaceTool.new()
		b.verde.begin(Mesh.PRIMITIVE_TRIANGLES)
	var f := (n + Vector3(rg.randfn(), rg.randfn(), rg.randfn()) * 0.42).normalized()
	var x := f.cross(Vector3.UP if absf(f.y) < 0.9 else Vector3.RIGHT).normalized().rotated(f, rg.randf() * TAU)
	var y := f.cross(x)
	var t := tam * rg.randf_range(0.75, 1.25)
	Arvores._cartao(b.verde, b.xf * p, b.xf.basis * x * t, b.xf.basis * y * t, (b.xf.basis * (n + Vector3.UP * 0.35)).normalized(), cor.lerp(Color("#8a9a50"), rg.randf() * 0.35), luz, 0.05)


static func _sorte(p: Vector3) -> RandomNumberGenerator:
	var rg := RandomNumberGenerator.new()
	rg.seed = int(absf(p.x * 131.0 + p.y * 37.0 + p.z * 71.0) * 10.0) + 5
	return rg


## Sebe podada: caixa de folhas de centro c e tamanho s.
static func sebe(b: Build, c: Vector3, s: Vector3, cor := VERDE, tam := 0.075) -> void:
	var rg := _sorte(c + s)
	b.color(Color("#22381c"), 0.95).mat("tecido")
	b.box(c, s - Vector3.ONE * minf(0.05, minf(s.x, minf(s.y, s.z)) * 0.3))
	for q: Array in [[Vector3.UP, s.x, s.z], [Vector3.RIGHT, s.z, s.y], [Vector3.LEFT, s.z, s.y], [Vector3.BACK, s.x, s.y], [Vector3.FORWARD, s.x, s.y]]:
		var n: Vector3 = q[0]
		var u := Vector3.RIGHT if absf(n.x) < 0.5 else Vector3.BACK
		var v := Vector3.UP if absf(n.y) < 0.5 else Vector3.BACK
		var area := float(q[1]) * float(q[2])
		var k := int(ceilf(area / (tam * tam * (1.5 if Stage.quality >= 2 else 2.6))))
		for i in k:
			var a := rg.randf_range(-0.5, 0.5)
			var e := rg.randf_range(-0.5, 0.5)
			var p := c + n * (absf(n.dot(s)) * 0.5 - tam * 0.25) + u * a * float(q[1]) + v * e * float(q[2])
			var alto := clampf((p.y - c.y) / s.y + 0.5, 0.0, 1.0)
			_carta(b, p, n, tam, cor, 0.45 + 0.55 * alto, rg)


## Topiaria em cone: base em p, altura h e raio r.
static func cone(b: Build, p: Vector3, h: float, r: float, cor := Color("#3f6b38")) -> void:
	var rg := _sorte(p)
	b.color(Color("#1f3319"), 0.95).mat("tecido")
	b.lathe(p, [[0.0, 0.02], [r * 0.80, 0.06], [r * 0.52, h * 0.40], [r * 0.18, h * 0.82], [0.0, h * 0.94]], 14)
	var tam := 0.055
	var k := int(PI * r * h / (tam * tam * (1.7 if Stage.quality >= 2 else 3.0)))
	for i in k:
		# mais cartões embaixo, onde o cone é largo
		var u := 1.0 - sqrt(rg.randf())
		var a := rg.randf() * TAU
		var rr := r * (1.0 - u) * (0.94 + 0.06 * sin(a * 3.0 + p.x)) + 0.008
		var n := Vector3(cos(a), r / h, sin(a)).normalized()
		_carta(b, p + Vector3(cos(a) * rr, 0.03 + u * (h - 0.03), sin(a) * rr), n, tam * lerpf(1.0, 0.6, u), cor, 0.50 + 0.50 * u, rg)


## Arbusto podado em bola, com escala por eixo.
static func bola(b: Build, p: Vector3, r: float, esc := Vector3.ONE, cor := VERDE, tam := 0.075) -> void:
	var rg := _sorte(p)
	b.color(Color("#22381c"), 0.95).mat("tecido")
	b.ball(p, r * 0.86, 12, esc)
	var k := int(TAU * 1.7 * r * r * maxf(esc.x, esc.z) / (tam * tam * (1.7 if Stage.quality >= 2 else 3.0)))
	for i in k:
		var d := Vector3(rg.randfn(), rg.randfn() + 0.35, rg.randfn()).normalized()
		_carta(b, p + d * r * esc, (d / esc).normalized(), tam, cor, clampf(0.55 + d.y * 0.45, 0.3, 1.0), rg)


## Flor de cinco pétalas em taça, voltada para n.
static func flor(b: Build, p: Vector3, r: float, cor: Color, n: Vector3, giro := 0.0) -> void:
	var x := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized().rotated(n, giro)
	var y := n.cross(x)
	b.color(cor, 0.75).mat("tecido")
	for i in 5:
		var a := TAU * i / 5.0
		var d := x * cos(a) + y * sin(a)
		var l := n.cross(d) * r * 0.42
		var base := p + d * r * 0.12
		var meio := p + d * r * 0.62 + n * r * 0.26
		var ponta := p + d * r + n * r * 0.18
		b.quad(base, meio - l, ponta, meio + l)
		b.quad(base, meio + l, ponta, meio - l)
	b.color(Color("#e8b429"), 0.85).mat("tecido")
	b.ball(p + n * r * 0.10, r * 0.22, 6)


## Canteiro: folhagem baixa numa caixa de centro c e tamanho s, com flores em cima, misturando as cores.
static func canteiro(b: Build, c: Vector3, s: Vector3, cores: Array, densidade := 55.0, r := 0.040) -> void:
	sebe(b, c, s, Color("#4f7f38"), 0.055)
	var rg := _sorte(c * 1.7)
	var k := int(s.x * s.z * densidade * (1.0 if Stage.quality >= 2 else 0.6))
	for i in k:
		var p := c + Vector3(rg.randf_range(-0.5, 0.5) * s.x, s.y * 0.5 + rg.randf_range(0.015, 0.070), rg.randf_range(-0.5, 0.5) * s.z)
		# moitas da mesma cor, não um sorteio por flor
		var grupo := int(floorf((p.x + s.x) / 0.42)) + (1 if p.z > c.z else 0)
		var n := Vector3(rg.randfn() * 0.35, 1.0, rg.randfn() * 0.35 + 0.25).normalized()
		flor(b, p, r * rg.randf_range(0.8, 1.2), (cores[grupo % cores.size()] as Color).lerp(Color.WHITE, rg.randf() * 0.18), n, rg.randf() * TAU)


## Vaso de barro com um cone podado de altura total h.
static func vaso(b: Build, p: Vector3, h: float) -> void:
	b.color(Color("#9a6242"), 0.85).mat("concreto")
	b.lathe(p, [[0.0, 0.0], [0.135, 0.0], [0.185, 0.29], [0.205, 0.29], [0.205, 0.345], [0.175, 0.345], [0.168, 0.31], [0.0, 0.31]], 20)
	cone(b, p + Vector3(0, 0.33, 0), h - 0.33, 0.27 + 0.03 * h)
