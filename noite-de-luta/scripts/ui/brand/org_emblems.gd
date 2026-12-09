class_name OrgEmblems
extends RefCounted
## Emblemas desenhados dos circuitos (1.25): cada organização tem o seu símbolo, a sua letra e
## as suas cores, como as marcas de verdade, em vez de uma forma genérica com a sigla.
##
## - Imperium FC (Europa): escudo azul com louros e a coluna romana em dourado.
## - Condor FC (América do Sul): losango verde e o condor de asas abertas, gola branca.
## - Frontier FC (América do Norte): distintivo de xerife, estrela sobre as montanhas.
## - Savanna FC (África): hexágono com o sol se pondo e a acácia.
## - Lotus FC (Ásia): círculo carmim com a flor de lótus dourada.
## - Southern Cross FC (Oceania): as cinco estrelas do Cruzeiro do Sul sobre o mar.
## - Contender Series: estrela dourada entre louros, no preto.
##
## Tudo em coordenadas de raio 1 (y para baixo). `mono` pinta tudo numa cor só (a lona e a marca
## d'água da transmissão).

const KEYS := ["UEFA", "CONMEBOL", "CONCACAF", "CAF", "AFC", "OFC", "dwcs"]
## Letra de cada casa (peso, largura, espaçamento, inclinação) sobre a Saira.
const TYPE := {
	"UEFA": [720.0, 125.0, 3, 0.0],
	"CONMEBOL": [900.0, 82.0, 0, 0.2],
	"CONCACAF": [860.0, 112.0, 1, 0.0],
	"CAF": [760.0, 100.0, 2, 0.0],
	"AFC": [520.0, 100.0, 5, 0.0],
	"OFC": [800.0, 92.0, 1, 0.1],
	"dwcs": [900.0, 118.0, 1, 0.12],
}
## A palavra da marca, sem o "FC".
const WORD := {"UEFA": "IMPERIUM", "CONMEBOL": "CONDOR", "CONCACAF": "FRONTIER", "CAF": "SAVANNA", "AFC": "LOTUS",
	"OFC": "SOUTHERN CROSS", "dwcs": "CONTENDER"}

static var _fonts := {}


static func has(key: String) -> bool:
	return KEYS.has(key)


static func word(key: String) -> String:
	return String(WORD.get(key, ""))


## A letra da casa (a Saira com o peso e a largura de cada marca).
static func font(key: String) -> Font:
	if not TYPE.has(key):
		return null
	if not _fonts.has(key):
		var t: Array = TYPE[key]
		var f := BrandLogo.font(float(t[0]), float(t[1]), int(t[2]))
		if float(t[3]) != 0.0:
			f.variation_transform = Transform2D(Vector2(1, 0), Vector2(float(t[3]), 1), Vector2.ZERO)
		_fonts[key] = f
	return _fonts[key]


## Desenha o emblema de `key` com centro `c` e raio `r`.
static func draw(ci: CanvasItem, key: String, c: Vector2, r: float, c1: Color, c2: Color, mono: Color = Color(0, 0, 0, 0)) -> void:
	var m := mono.a > 0.0
	var e := _E.new(ci, c, r, mono)
	match key:
		"UEFA":
			_imperium(e, c1, c2, m)
		"CONMEBOL":
			_condor(e, c1, c2, m)
		"CONCACAF":
			_frontier(e, c1, c2, m)
		"CAF":
			_savanna(e, c1, c2, m)
		"AFC":
			_lotus(e, c1, c2, m)
		"OFC":
			_cross(e, c1, c2, m)
		"dwcs":
			_contender(e, c1, c2, m)


## Pincel em coordenadas do emblema.
class _E:
	var ci: CanvasItem
	var c: Vector2
	var r: float
	var mono: Color

	func _init(p_ci: CanvasItem, p_c: Vector2, p_r: float, p_mono: Color) -> void:
		ci = p_ci
		c = p_c
		r = p_r
		mono = p_mono

	func col(k: Color) -> Color:
		return Color(mono, mono.a * k.a) if mono.a > 0.0 else k

	func at(p: Vector2) -> Vector2:
		return c + p * r

	func poly(pts: PackedVector2Array, k: Color) -> void:
		var out := PackedVector2Array()
		for p in pts:
			out.append(at(p))
		ci.draw_colored_polygon(out, col(k))

	func circle(p: Vector2, rad: float, k: Color) -> void:
		ci.draw_circle(at(p), rad * r, col(k))

	func ring(p: Vector2, rad: float, wd: float, k: Color) -> void:
		ci.draw_arc(at(p), rad * r, 0.0, TAU, 48, col(k), maxf(1.0, wd * r), true)

	func line(a: Vector2, b: Vector2, wd: float, k: Color) -> void:
		ci.draw_line(at(a), at(b), col(k), maxf(1.0, wd * r), true)

	func rect(p: Vector2, s: Vector2, k: Color) -> void:
		poly(PackedVector2Array([p, p + Vector2(s.x, 0), p + s, p + Vector2(0, s.y)]), k)


static func _star(cx: Vector2, ro: float, ri: float, n: int = 5, rot: float = -PI * 0.5) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n * 2:
		var a := rot + PI * float(i) / float(n)
		pts.append(cx + Vector2(cos(a), sin(a)) * (ro if i % 2 == 0 else ri))
	return pts


static func _ngon(cx: Vector2, rad: float, n: int, rot: float = 0.0, sx: float = 1.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := rot + TAU * float(i) / float(n)
		pts.append(cx + Vector2(cos(a) * sx, sin(a)) * rad)
	return pts


## Folha (elipse pontuda) de comprimento `ln` e largura `wd`, na direção `ang`.
static func _leaf(base: Vector2, ang: float, ln: float, wd: float) -> PackedVector2Array:
	var d := Vector2(cos(ang), sin(ang))
	var n := Vector2(-d.y, d.x)
	var pts := PackedVector2Array()
	for i in 9:
		var t := float(i) / 8.0
		pts.append(base + d * ln * t + n * wd * sin(PI * t))
	for i in range(7, 0, -1):
		var t := float(i) / 8.0
		pts.append(base + d * ln * t - n * wd * sin(PI * t))
	return pts


## Ramo de louro: folhas alternadas ao longo de um arco, do pé até em cima.
static func _laurel(e: _E, side: float, rad: float, k: Color, a0: float = 0.62, a1: float = 1.55, leaves: int = 7) -> void:
	for i in leaves:
		var t := float(i) / float(leaves - 1)
		var a := lerpf(a0, a1, t) * PI * 0.5
		var p := Vector2(side * sin(a) * rad, cos(a) * rad)
		var tang := Vector2(side * cos(a), -sin(a)).angle()
		# Um par de folhas por nó, abertas para fora e para dentro do arco, apontando para cima.
		for out: float in [0.7, -0.35]:
			e.poly(_leaf(p, tang - side * out, 0.34 * rad, 0.11 * rad), k)
	var stem := PackedVector2Array()
	for i in 9:
		var a := lerpf(a0, a1, float(i) / 8.0) * PI * 0.5
		stem.append(e.at(Vector2(side * sin(a) * rad, cos(a) * rad)))
	e.ci.draw_polyline(stem, e.col(k), maxf(1.0, 0.05 * rad * e.r), true)


static func _shield(sz: float) -> PackedVector2Array:
	var pts := PackedVector2Array([Vector2(-0.86, -0.9) * sz, Vector2(0.86, -0.9) * sz, Vector2(0.86, 0.05) * sz])
	for i in range(1, 8):
		var t := float(i) / 8.0
		pts.append(Vector2(0.86 * cos(t * PI * 0.5), 0.05 + 0.95 * sin(t * PI * 0.5)) * sz)
	pts.append(Vector2(0, 1.0) * sz)
	for i in range(7, 0, -1):
		var t := float(i) / 8.0
		pts.append(Vector2(-0.86 * cos(t * PI * 0.5), 0.05 + 0.95 * sin(t * PI * 0.5)) * sz)
	pts.append(Vector2(-0.86, 0.05) * sz)
	return pts


static func _imperium(e: _E, c1: Color, c2: Color, m: bool) -> void:
	if not m:
		e.poly(_shield(1.0), c2)
		e.poly(_shield(0.88), c1)
	var gold := c2 if not m else Color.WHITE
	for s: float in [-1.0, 1.0]:
		_laurel(e, s, 0.62, gold, 0.55, 1.6, 7)
	# A coluna: capitel, fuste com caneluras e base.
	e.rect(Vector2(-0.26, -0.5), Vector2(0.52, 0.1), gold)
	e.rect(Vector2(-0.2, -0.4), Vector2(0.4, 0.05), gold)
	for i in 3:
		e.rect(Vector2(-0.15 + 0.11 * float(i), -0.33), Vector2(0.075, 0.62), gold)
	e.rect(Vector2(-0.2, 0.3), Vector2(0.4, 0.06), gold)
	e.rect(Vector2(-0.27, 0.36), Vector2(0.54, 0.1), gold)
	# Coroa de três pontas no alto.
	e.poly(PackedVector2Array([Vector2(-0.2, -0.56), Vector2(-0.2, -0.72), Vector2(-0.1, -0.62), Vector2(0, -0.78), Vector2(0.1, -0.62), Vector2(0.2, -0.72), Vector2(0.2, -0.56)]), gold)


static func _condor(e: _E, c1: Color, c2: Color, m: bool) -> void:
	if not m:
		e.poly(PackedVector2Array([Vector2(0, -1), Vector2(1.18, 0), Vector2(0, 1), Vector2(-1.18, 0)]), c2)
		e.poly(PackedVector2Array([Vector2(0, -0.86), Vector2(1.0, 0), Vector2(0, 0.86), Vector2(-1.0, 0)]), c1)
	var bird := Color("#101214") if not m else Color.WHITE
	for s: float in [-1.0, 1.0]:
		# Asa aberta, com as penas da ponta separadas como dedos.
		var wing := PackedVector2Array([Vector2(0.06, -0.1), Vector2(0.3, -0.24), Vector2(0.6, -0.3), Vector2(0.92, -0.26),
			Vector2(0.98, -0.16), Vector2(0.84, -0.15), Vector2(0.92, -0.06), Vector2(0.76, -0.06), Vector2(0.82, 0.04),
			Vector2(0.64, 0.02), Vector2(0.66, 0.11), Vector2(0.46, 0.08), Vector2(0.24, 0.12), Vector2(0.06, 0.12)])
		for i in wing.size():
			wing[i] = Vector2(wing[i].x * s, wing[i].y)
		e.poly(wing, bird)
		if not m:
			# Faixa branca das asas do condor.
			e.line(Vector2(0.3 * s, -0.08), Vector2(0.62 * s, -0.12), 0.05, Color("#F1F0EC"))
	e.poly(PackedVector2Array([Vector2(-0.09, -0.08), Vector2(0.09, -0.08), Vector2(0.11, 0.26), Vector2(0.0, 0.4), Vector2(-0.11, 0.26)]), bird)
	e.poly(PackedVector2Array([Vector2(-0.1, 0.32), Vector2(0.1, 0.32), Vector2(0.16, 0.52), Vector2(-0.16, 0.52)]), bird)
	# Gola branca e a cabeça.
	e.circle(Vector2(0, -0.15), 0.12, Color("#F1F0EC") if not m else Color.WHITE)
	e.circle(Vector2(0, -0.22), 0.09, bird if not m else Color(1, 1, 1, 1))
	e.poly(PackedVector2Array([Vector2(0.06, -0.26), Vector2(0.17, -0.22), Vector2(0.07, -0.18)]), c2 if not m else Color.WHITE)


static func _frontier(e: _E, c1: Color, c2: Color, m: bool) -> void:
	if not m:
		e.poly(_star(Vector2.ZERO, 1.0, 0.8, 7, -PI * 0.5), c2)
		e.circle(Vector2.ZERO, 0.78, c1)
		e.ring(Vector2.ZERO, 0.72, 0.03, Color("#F1F0EC"))
	var ink := Color("#F1F0EC") if not m else Color.WHITE
	# Montanhas e o horizonte listrado.
	e.poly(PackedVector2Array([Vector2(-0.66, 0.2), Vector2(-0.34, -0.12), Vector2(-0.18, 0.02), Vector2(0.06, -0.26), Vector2(0.38, 0.06),
		Vector2(0.5, -0.04), Vector2(0.66, 0.2)]), ink)
	for i in 3:
		var y := 0.28 + 0.12 * float(i)
		var hw := sqrt(maxf(0.0, 0.7 * 0.7 - y * y)) * 0.96
		e.rect(Vector2(-hw, y), Vector2(hw * 2.0, 0.06), c2 if not m else Color.WHITE)
	e.poly(_star(Vector2(0, -0.42), 0.24, 0.1), c2 if not m else Color.WHITE)


static func _savanna(e: _E, c1: Color, c2: Color, m: bool) -> void:
	if not m:
		e.poly(_ngon(Vector2.ZERO, 1.0, 6, 0.0, 1.1), c2)
		e.poly(_ngon(Vector2.ZERO, 0.86, 6, 0.0, 1.1), c1)
	var sun := Color("#F6B33E") if not m else Color.WHITE
	e.circle(Vector2(0, -0.08), 0.46, sun if not m else Color(1, 1, 1, 0.55))
	# Chão da savana (a parte de baixo do hexágono) e a acácia.
	var dark := c2 if not m else Color.WHITE
	e.poly(PackedVector2Array([Vector2(-0.82, 0.26), Vector2(0.82, 0.26), Vector2(0.47, 0.86), Vector2(-0.47, 0.86)]), dark)
	e.poly(PackedVector2Array([Vector2(0.2, 0.28), Vector2(0.26, -0.06), Vector2(0.3, -0.06), Vector2(0.27, 0.28)]), dark)
	e.line(Vector2(0.27, 0.02), Vector2(0.44, -0.12), 0.04, dark)
	e.line(Vector2(0.27, 0.0), Vector2(0.1, -0.13), 0.04, dark)
	var canopy := PackedVector2Array()
	for i in 16:
		var a := PI + PI * float(i) / 15.0
		canopy.append(Vector2(0.27 + cos(a) * 0.46, -0.14 + sin(a) * 0.12))
	e.poly(canopy, dark)
	e.rect(Vector2(-0.19, -0.155), Vector2(0.92, 0.04), dark)


static func _lotus(e: _E, c1: Color, c2: Color, m: bool) -> void:
	if not m:
		e.circle(Vector2.ZERO, 1.0, c2)
		e.circle(Vector2.ZERO, 0.88, c1)
	var gold := c2 if not m else Color.WHITE
	var base := Vector2(0, 0.38)
	# Das pétalas de fora para a do meio; cada uma com um contorno na cor de fundo, para as
	# pétalas não virarem uma mancha só.
	for k: Array in [[-1.25, 0.56], [1.25, 0.56], [-0.66, 0.72], [0.66, 0.72], [0.0, 0.86]]:
		var ang := -PI * 0.5 + float(k[0]) * 0.62
		if not m:
			e.poly(_leaf(base + Vector2(0, 0.02), ang, float(k[1]) + 0.06, 0.19), c1)
		e.poly(_leaf(base, ang, float(k[1]), 0.15), gold)
		if not m:
			e.line(base + Vector2(cos(ang), sin(ang)) * 0.14, base + Vector2(cos(ang), sin(ang)) * float(k[1]) * 0.72, 0.025, c1.lightened(0.1))
	# A água.
	for i in 2:
		var y := 0.5 + 0.14 * float(i)
		e.line(Vector2(-0.5 + 0.12 * float(i), y), Vector2(0.5 - 0.12 * float(i), y), 0.05, gold)


static func _cross(e: _E, c1: Color, c2: Color, m: bool) -> void:
	if not m:
		e.circle(Vector2.ZERO, 1.0, c2)
		e.circle(Vector2.ZERO, 0.88, c1)
	var ink := c2 if not m else Color.WHITE
	for s: Array in [[Vector2(0, -0.56), 0.2], [Vector2(0, 0.36), 0.22], [Vector2(-0.42, -0.12), 0.17], [Vector2(0.4, -0.22), 0.15], [Vector2(0.2, 0.06), 0.09]]:
		e.poly(_star(s[0], float(s[1]), float(s[1]) * 0.42, 7), ink)
	# Onda no pé do emblema.
	var wave := PackedVector2Array()
	for i in 13:
		var x := lerpf(-0.62, 0.62, float(i) / 12.0)
		wave.append(Vector2(x, 0.68 + 0.04 * sin(x * 12.0)))
	for i in range(12, -1, -1):
		var x := lerpf(-0.62, 0.62, float(i) / 12.0)
		wave.append(Vector2(x, 0.74 + 0.04 * sin(x * 12.0)))
	e.poly(wave, ink)


static func _contender(e: _E, c1: Color, c2: Color, m: bool) -> void:
	if not m:
		e.circle(Vector2.ZERO, 1.0, c1)
		e.circle(Vector2.ZERO, 0.88, c2)
	var gold := c1 if not m else Color.WHITE
	for s: float in [-1.0, 1.0]:
		_laurel(e, s, 0.66, gold, 0.6, 1.5, 6)
	e.poly(_star(Vector2(0, -0.04), 0.44, 0.18), gold)
	e.rect(Vector2(-0.3, 0.46), Vector2(0.6, 0.07), gold)
