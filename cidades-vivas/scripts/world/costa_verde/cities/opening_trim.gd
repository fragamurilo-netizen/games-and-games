extends RefCounted
## A mesma verga nas duas escalas. Sobre a malha de quarteirão, o eixo é o da
## porta desenhada pelo shader. Perto do jogador, segue o vão efetivo da planta.
## A cor do caixilho entra na malha de acabamento que já recebe o corte do andar.

const TAG := Vector2(WorldCell.S_PLAIN, 30.0)

var facade: GeoBuf
var trim: MeshBatch
var material: Material
var xf: Transform3D
var motif: String
var paint: Color
var edge: Color
var variant: int
var windows := 0
var counts := Vector3i.ZERO


func configure(profile: Dictionary, seed_id: int) -> void:
	motif = profile.modelo
	paint = Color(profile.cor)
	edge = Color(profile.filete)
	variant = seed_id % 3


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, color: Color) -> void:
	var normal := xf.basis * n
	if facade != null:
		facade.quad(xf * a, xf * b, xf * c, xf * d, normal, color, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN, TAG)
	else:
		trim.quad(xf * a, xf * b, xf * c, xf * d, normal, material, color.srgb_to_linear())


func _stripe(left: float, y: float, z: float, width: float, height: float, col: Color) -> void:
	var a := Vector3(left, y, z)
	var b := a + Vector3.RIGHT * width
	var up := Vector3.UP * height
	_quad(a, b, b + up, a + up, Vector3.BACK, col)


func _diamond(x: float, y: float, z: float, rx: float, ry: float, col: Color) -> void:
	var center := Vector3(x, y, z)
	var dx := Vector3.RIGHT * rx
	var dy := Vector3.UP * ry
	_quad(center - dx, center - dy, center + dx, center + dy, Vector3.BACK, col)


## Pingadeira em balanço. A aba nasce na parede, com caimento até a testeira.
## O lado embutido no reboco é omitido.
func _hood(half: float, y: float, reach: float, drop: float, thickness: float, col: Color, lip: Color) -> void:
	var a := Vector3(-half, y, 0)
	var b := Vector3(half, y, 0)
	var eave := Vector3(0, -drop, reach)
	var down := Vector3.DOWN * thickness
	var n := Vector3(0, reach, drop).normalized()
	_quad(a, b, b + eave, a + eave, n, col)
	_quad(a + down, b + down, b + eave + down, a + eave + down, -n, col.darkened(0.24))
	_quad(a, a + down, a + down + eave, a + eave, Vector3.LEFT, lip)
	_quad(b, b + down, b + down + eave, b + eave, Vector3.RIGHT, lip)
	_quad(a + eave, b + eave, b + eave + down, a + eave + down, Vector3.BACK, lip)


func entrance(frame: Transform3D) -> void:
	xf = frame
	# O ponto mais baixo está acima da travessa superior do batente (2,22 m).
	# A aba é presa à parede, sem coluna no trajeto dos moradores.
	match motif:
		"ladrilho":
			# Azulejos bicolores. Cada fileira acompanha a moldura de pedra
			# do bairro. A sequência de meias peças alterna com o lote.
			_hood(0.81, 2.59, 0.30, 0.034, 0.066, edge, paint)
			_stripe(-0.684, 2.255, 0.031, 1.368, 0.241, edge)
			for i in 6:
				var x := -0.57 + 0.228 * i
				_diamond(x, 2.375, 0.052, 0.112, 0.112, paint)
				if trim != null and (i + variant) % 2 == 0:
					_diamond(x, 2.375, 0.060, 0.048, 0.048, edge)
		"deco":
			# Bandeira de serralheria com frisos escalonados em metal.
			_hood(0.76, 2.40, 0.36, 0.015, 0.12, paint, paint)
			_stripe(-0.75, 2.284, 0.378, 1.5, 0.04, edge)
			for j in range(-2, 3):
				var h := 0.143 - 0.046 * absi(j)
				_stripe(j * 0.12 - 0.038, 2.395, 0.032, 0.076, h, edge)
				if trim != null:
					_stripe(j * 0.12 - 0.038, 2.325, 0.378, 0.076, 0.059, edge)
		"alpino":
			# Pequena água de telhas com mãos-francesas e testeira pintada.
			_hood(0.82, 2.628, 0.56, 0.168, 0.104, edge, paint)
			_stripe(-0.815, 2.377, 0.575, 1.63, 0.034, edge.lightened(0.40))
			for sign_x: float in [-1.0, 1.0]:
				var p := Vector3(sign_x * 0.611, 2.258, 0.0)
				var q := p + Vector3(0, 0.128, 0.482)
				_quad(p, q, q + Vector3.UP * 0.067, p + Vector3.UP * 0.067, Vector3.RIGHT * sign_x, paint)
				if trim != null:
					_quad(p, q, q + Vector3.UP * 0.067, p + Vector3.UP * 0.067, Vector3.LEFT * sign_x, paint)
		"brise":
			# Duas lâminas de concreto com borda cerâmica. A de baixo é
			# mais curta e deixa a parede receber a luz refletida da rua.
			_hood(0.92, 2.56, 0.59, 0.017, 0.095, edge, paint)
			_hood(0.75, 2.345, 0.32, 0.015, 0.058, edge, edge)
			if trim != null:
				for i in 5:
					_fin((i - 2) * 0.31, 2.345, 0.121, 0.22, paint)
		"lambrequim":
			# Recortes de madeira sob a aba de chuva das casas ribeirinhas.
			_hood(0.84, 2.635, 0.55, 0.133, 0.088, paint, edge)
			for i in 7:
				var x := -0.72 + i * 0.24
				var h := 0.078 if (i + variant) % 2 == 0 else 0.052
				_diamond(x, 2.371, 0.528, 0.117, h, edge)
				if trim != null:
					_diamond(x, 2.372, 0.538, 0.039, h * 0.61, paint)


func _fin(x: float, y: float, height: float, depth: float, col: Color) -> void:
	var a := Vector3(x, y, 0)
	var b := a + Vector3(0.05, 0.0, depth)
	var up := Vector3.UP * height
	var n := Vector3(depth, 0.0, -0.05).normalized()
	_quad(a, b, b + up, a + up, n, col)
	_quad(a, b, b + up, a + up, -n, col)


## No máximo seis janelas por edifício, alinhadas à borda da planta.
## Cada detalhe fica dentro de um vão de 1 m. Não atravessa o vidro.
func window(frame: Transform3D) -> void:
	# A planta é percorrida a partir do fundo. Reserve dois vãos
	# para o lado da rua e outros dois para as laterais.
	var side := 1 + roundi(frame.basis.z.z)
	if counts[side] >= 2:
		return
	counts[side] += 1
	xf = frame
	windows += 1
	match motif:
		"ladrilho":
			_stripe(-0.494, 0.644, 0.014, 0.988, 0.236, paint)
			for i in 4:
				_diamond(0.245 * (i - 1.5), 0.762, 0.021, 0.109, 0.1, edge)
			_hood(0.496, 2.37, 0.25, 0.092, 0.054, edge, paint)
		"deco":
			_hood(0.496, 2.28, 0.18, 0.012, 0.056, paint, edge)
			for i in range(-2, 3):
				_stripe(i * 0.147 - 0.05, 2.28, 0.024, 0.10, 0.255 - absi(i) * 0.082, paint)
		"alpino":
			# Tábua entalhada sob o peitoril de granito e ferragens.
			_hood(0.492, 0.898, 0.125, 0.005, 0.207, paint, edge)
			for i in range(-1, 2):
				_diamond(i * 0.29, 0.787, 0.132, 0.10, 0.079, paint)
				_diamond(i * 0.29, 0.787, 0.137, 0.037, 0.038, edge.lightened(0.66))
		"brise":
			_hood(0.49, 2.29, 0.29, 0.016, 0.066, edge, paint)
			for i in range(-1, 2):
				_fin(0.185 * (i - 1.3 if variant == 1 else i + 1.1), 0.946, 1.268, 0.215, paint)
		"lambrequim":
			# Venezianas em escama sobre o caixilho, de caimento para fora.
			for i in 3:
				_hood(0.483, 2.301 + 0.132 * i, 0.23, 0.092, 0.031, paint, edge)
