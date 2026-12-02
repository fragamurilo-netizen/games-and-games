@tool
class_name TeamBadge
extends Control
## Selo da equipe: escudo nas duas cores com a sigla. Equipes de lutadores não têm escudo de
## clube; o selo é o "logo da camiseta da academia".
##
## O formato (`Team.crest_shape`) e o desenho na segunda cor (`Team.crest_pattern`) se escolhem
## (ou se sorteiam) na criação da carreira; as equipes do mundo ganham os seus na criação dele.

## Formatos do escudo, na ordem dos botões da criação.
const SHAPES := ["clássico", "pontudo", "redondo", "octógono", "hexágono", "flâmula"]
## Desenhos na segunda cor.
const PATTERNS := ["faixa", "metades", "divisa", "chefe", "aro", "palas", "quartos", "liso"]

var team: Team = null:
	set(v):
		team = v
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## O escudo clássico (o de sempre).
static func shield(r: Rect2) -> PackedVector2Array:
	return outline(r, 0)


## O contorno de um formato dentro do quadrado `r`.
static func outline(r: Rect2, shape: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var w := r.size.x
	var h := r.size.y
	var at := func(x: float, y: float) -> Vector2: return r.position + Vector2(w * x, h * y)
	match shape:
		1:
			# Pontudo: topo reto e as laterais descendo em curva até a ponta.
			pts.append(at.call(0.1, 0.05))
			pts.append(at.call(0.9, 0.05))
			pts.append(at.call(0.9, 0.42))
			for i in range(1, 10):
				var t := float(i) / 10.0
				pts.append(at.call(lerpf(0.9, 0.5, t), lerpf(0.42, 0.97, t * t * 0.35 + t * 0.65)))
			pts.append(at.call(0.5, 0.97))
			for i in range(9, 0, -1):
				var t := float(i) / 10.0
				pts.append(at.call(lerpf(0.1, 0.5, t), lerpf(0.42, 0.97, t * t * 0.35 + t * 0.65)))
			pts.append(at.call(0.1, 0.42))
		2:
			for i in 40:
				var a := TAU * float(i) / 40.0
				pts.append(at.call(0.5 + cos(a) * 0.46, 0.5 + sin(a) * 0.46))
		3:
			# Octógono de cantos cortados (a cara de cartaz do jogo).
			var k := 0.15
			for p: Array in [[0.04 + k, 0.04], [0.96 - k, 0.04], [0.96, 0.04 + k], [0.96, 0.96 - k], [0.96 - k, 0.96], [0.04 + k, 0.96], [0.04, 0.96 - k], [0.04, 0.04 + k]]:
				pts.append(at.call(float(p[0]), float(p[1])))
		4:
			for p: Array in [[0.5, 0.03], [0.92, 0.26], [0.92, 0.74], [0.5, 0.97], [0.08, 0.74], [0.08, 0.26]]:
				pts.append(at.call(float(p[0]), float(p[1])))
		5:
			# Flâmula: retângulo com a ponta de baixo recortada.
			for p: Array in [[0.12, 0.04], [0.88, 0.04], [0.88, 0.97], [0.5, 0.8], [0.12, 0.97]]:
				pts.append(at.call(float(p[0]), float(p[1])))
		_:
			pts.append(at.call(0.08, 0.04))
			pts.append(at.call(0.92, 0.04))
			pts.append(at.call(0.92, 0.52))
			for i in range(1, 12):
				var a := lerpf(0.0, PI, float(i) / 12.0)
				pts.append(r.position + Vector2(w * 0.5 + cos(a) * w * 0.42, h * 0.52 + sin(a) * h * 0.44))
			pts.append(at.call(0.08, 0.52))
	return pts


## As peças do desenho na segunda cor, antes do recorte pelo escudo.
static func _pieces(r: Rect2, pattern: int) -> Array:
	var s := r.size.x
	var at := func(x: float, y: float) -> Vector2: return r.position + Vector2(s * x, s * y)
	var quad := func(x0: float, y0: float, x1: float, y1: float) -> PackedVector2Array:
		return PackedVector2Array([at.call(x0, y0), at.call(x1, y0), at.call(x1, y1), at.call(x0, y1)])
	match pattern:
		1:
			return [quad.call(0.5, -0.1, 1.1, 1.1)]
		2:
			return [PackedVector2Array([at.call(-0.1, 0.56), at.call(0.5, 0.84), at.call(1.1, 0.56), at.call(1.1, 0.72), at.call(0.5, 1.0), at.call(-0.1, 0.72)])]
		3:
			return [quad.call(-0.1, -0.1, 1.1, 0.27)]
		5:
			return [quad.call(0.2, -0.1, 0.3, 1.1), quad.call(0.7, -0.1, 0.8, 1.1)]
		6:
			return [quad.call(-0.1, -0.1, 0.5, 0.5), quad.call(0.5, 0.5, 1.1, 1.1)]
		4, 7:
			return []
		_:
			return [PackedVector2Array([at.call(0.58, 0), at.call(0.78, 0), at.call(0.42, 1), at.call(0.22, 1)])]


func _draw() -> void:
	var s := minf(size.x, size.y)
	var r := Rect2((size.x - s) * 0.5, (size.y - s) * 0.5, s, s)
	var c1 := team.color1 if team != null else UIColors.SURFACE_3
	var c2 := team.color2 if team != null else UIColors.LINE
	var shape := team.crest_shape if team != null else 0
	var pattern := team.crest_pattern if team != null else 0
	var poly := outline(r, shape)
	draw_colored_polygon(poly, c1)
	for band: PackedVector2Array in _pieces(r, pattern):
		for piece in Geometry2D.intersect_polygons(poly, band):
			draw_colored_polygon(piece, c2)
	if pattern == 4:
		# Aro: o mesmo formato por dentro, num fio da segunda cor.
		var inner := outline(r.grow(-s * 0.09), shape)
		inner.append(inner[0])
		draw_polyline(inner, c2, maxf(1.5, s * 0.05), true)
	var edge := poly.duplicate()
	edge.append(poly[0])
	if pattern == 7:
		draw_polyline(edge, c2, maxf(1.5, s * 0.06), true)
	draw_polyline(edge, Color(0, 0, 0, 0.35), maxf(1.0, s * 0.03), true)
	if team == null or team.short == "":
		return
	var font := get_theme_font(&"font", &"Title")
	var fs := int(s * (0.3 if shape in [2, 4] else 0.34))
	var txt := team.short
	var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var ink := UIColors.on_color(c1)
	var cy := 0.5 if shape in [2, 3, 4] else (0.46 if shape == 5 else 0.5)
	var pos := Vector2(r.get_center().x - tw.x * 0.5, r.position.y + s * cy + fs * 0.32)
	draw_string(font, pos + Vector2(0, maxf(1.0, s * 0.02)), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.35))
	draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
