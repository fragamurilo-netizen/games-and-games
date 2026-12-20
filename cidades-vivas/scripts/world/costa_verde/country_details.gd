extends RefCounted
## Guias de percurso na mata e no campo. A última passada da célula só lê o
## relevo, as reservas e a vegetação. As peças usam o lote de fachadas e o
## mesmo limite de distância dos letreiros. Nenhum corpo novo na simulação.

const UP := Vector3.UP
const PLAIN := WorldCell.S_PLAIN
const T := Vector2(PLAIN, 30.0)
const WHITE := Color("#f4ecd1")
const POST := Color("#5d422e")
const HIGHWAYS := [WorldData.RODOVIA, WorldData.RODOVIA_DUPLA]
const LANES := [WorldData.ESTRADA_TERRA, WorldData.VICINAL]

var cell: WorldCell
var cfg: Dictionary
var notes := 0
var guides := 0
var blazes := 0
var patches := 0


static func build(c: WorldCell) -> void:
	if not c.data.wilds:
		return
	var paths := c.data.wilds.trails_in_cell(c.cx, c.cz)
	var roads: Array = []
	for road: Dictionary in c._cell_roads:
		if road.cls in HIGHWAYS or road.cls in LANES:
			roads.append(road)
	if paths.is_empty() and roads.is_empty():
		return
	var details := new()
	details.fill(c, paths, roads)


func fill(c: WorldCell, paths: Array, roads: Array) -> void:
	cell = c
	cfg = c.data.wilds.cfg.caminhos
	for trail: Dictionary in paths:
		_path(trail)
	for road: Dictionary in roads:
		_road(road)
		if guides >= int(cfg.maximo_balizadores):
			break


func _open(p: Vector3, margin: float) -> bool:
	if not cell._in_cell(p, margin) or not cell._occ_free(p.x, p.z):
		return false
	var pt := Vector2(p.x, p.z)
	if cell.data.pa_rect.grow(20.0).has_point(pt):
		return false
	if cell.data.flags_at(p.x, p.z) & (WorldData.F_AGUA | WorldData.F_URB):
		return false
	if cell.grid_h(p.x, p.z) <= cell.data.sea_level + 0.32 or cell._road_hw_at(pt, -1, margin) >= 0.0:
		return false
	for pool: Dictionary in cell.waters:
		if Geometry2D.is_point_in_polygon(pt, pool.poly):
			return false
	return true


func _path(path: Dictionary) -> void:
	var pts: PackedVector2Array = path.pts
	if pts.size() < 4:
		return
	var colors: Array = cfg.marcas_trilha
	var key := hash(Vector2i(path.a, path.b)) & 0x7fffffff
	var paint := Color(colors[key % colors.size()])
	# Placas junto às saídas, apontando para o outro extremo do percurso.
	for end in 2:
		if notes >= int(cfg.maximo_placas):
			break
		var target: Dictionary = cell.data.wilds.sites[path.b if end == 0 else path.a]
		if String(target.get("nome", "")).is_empty():
			continue
		for j in range(1, mini(5, pts.size() / 2)):
			var k := j if end == 0 else pts.size() - 1 - j
			var pt := pts[k]
			var p := Vector3(pt.x, 0, pt.y)
			if not cell._in_cell(p, 3.0):
				continue
			var dir := pts[k + 1] - pts[k - 1]
			if end != 0:
				dir = -dir
			if dir.length_squared() > 1.0 and _board(p, Vector3(dir.x, 0, dir.y).normalized(), paint, target.nome):
				break
	# A mesma marca acompanha a trilha em ambas as direções, mesmo após recarregar a célula.
	for i in range(3 + key % 3, pts.size() - 2, 5):
		var center := pts[i]
		var p := Vector3(center.x, 0, center.y)
		if not cell._in_cell(p, 3.1):
			continue
		var dir := (pts[i + 1] - pts[i - 1]).normalized()
		var side := Vector3(dir.y, 0, -dir.x) * (1.0 if i % 2 == 0 else -1.0)
		var q := p + side * 2.15
		if not _open(q, 3.0):
			continue
		q.y = cell.grid_h(q.x, q.z)
		if (i / 5) % 2 == 0 and blazes < 8 and not cell._blocked(q, 0.6):
			cell.facades.cyl(q - UP * 0.1, 0.085, 0.97, 6, POST, T, false)
			cell.facades.cyl(q + UP * 0.87, 0.085, 0.21, 6, WHITE, T)
			cell.facades.cyl(q + UP * 0.91, 0.09, 0.13, 6, paint, T, false)
			blazes += 1
		_flowers(q + side * 0.64, key + i)


func _board(p: Vector3, dir: Vector3, color: Color, label: String) -> bool:
	for side: float in [1.0, -1.0]:
		var b := Basis(dir * side, UP, dir.cross(UP) * side)
		var q := p - b.z * 2.65
		if not _open(q, 4.0) or cell._blocked(q, 1.55):
			continue
		q.y = cell.grid_h(q.x, q.z)
		if absf(q.y - cell.grid_h(p.x, p.z)) > 0.76:
			continue
		cell.facades.cyl(q - UP * 0.2, 0.095, 2.12, 7, POST, T)
		var f := Transform3D(b, q + UP * 1.57 + b.z * 0.17)
		var width := cell._sign_plate(f, 2.4, 0.61, Color("#41342b"), WHITE, label, 0.12, 1)
		# Entalhe triangular aponta ao longo da trilha. A cor coincide com a baliza.
		_box(f, Vector3(0, -0.26, 0.086), Vector3(width, 0.077, 0.019), color)
		var root := f.origin + b.x * (side * width * 0.5)
		for face: float in [-1.0, 1.0]:
			var pt := root + b.z * (face * 0.08)
			var n := b.z * face
			var tip := pt + dir * 0.32
			var g := cell.facades
			var j := g.vert(pt - UP * 0.3, n, color, Vector2.ZERO, T)
			g.vert(pt + UP * 0.3, n, color, Vector2.UP, T)
			g.vert(tip, n, color, Vector2.RIGHT, T)
			g._tri_face(j, j + 1, j + 2, n)
		notes += 1
		return true
	return false


func _road(rd: Dictionary) -> void:
	var pts: PackedVector3Array = rd.pts
	var flags: PackedByteArray = rd.flags
	var highway: bool = rd.cls in HIGHWAYS
	var spacing := float(cfg.passo_balizador if highway else cfg.passo_vicinal)
	var arc: float = rd.arc
	# Usa a distância ao longo da rodovia. A cadência continua de uma emenda à seguinte.
	for i in pts.size() - 1:
		var step := pts[i + 1] - pts[i]
		step.y = 0.0
		var length := step.length()
		var first := fposmod(spacing * 0.5 - arc, spacing)
		arc += length
		if first >= length or ((flags[i] | flags[i + 1]) & 7) != 0:
			continue
		var dir := step / length
		var side := dir.cross(UP)
		var turn := 0.0
		if i > 0 and i + 2 < pts.size():
			var before := pts[i] - pts[i - 1]
			var after := pts[i + 2] - pts[i + 1]
			turn = (after.normalized() - before.normalized()).dot(side)
		while first < length and guides < int(cfg.maximo_balizadores):
			var p := pts[i].lerp(pts[i + 1], first / length)
			var key := roundi((arc - length + first) / spacing) + int(rd.id)
			first += spacing
			for sign_v: float in [-1.0, 1.0]:
				if guides >= int(cfg.maximo_balizadores):
					return
				if not highway and (key % 2 == 0) == (sign_v > 0):
					continue
				var q := p + side * sign_v * (float(rd.hw) + 3.25)
				if not _open(q, 2.25):
					continue
				q.y = cell.grid_h(q.x, q.z)
				if absf(p.y - q.y) > 0.88 or cell._blocked(q, 0.65):
					continue
				var b := Basis(side, UP, -dir)
				if highway:
					_reflector(Transform3D(b, q), turn if sign_v * turn < -0.12 else 0.0)
					guides += 1
				if not highway or key % 3 == 1:
					_flowers(q + side * (0.56 * sign_v), key)


func _reflector(f: Transform3D, turn: float) -> void:
	var dark := Color("#262522")
	var amber := Color("#ffbe31")
	_box(f, Vector3(0, 0.32, 0), Vector3(0.145, 0.99, 0.13), WHITE)
	_box(f, Vector3(0, 0.96, 0), Vector3(0.146, 0.3, 0.131), dark)
	for sign_v: float in [-1.0, 1.0]:
		_box(f, Vector3(0, 0.97, 0.07 * sign_v), Vector3(0.107, 0.18, 0.02), amber)
	if is_zero_approx(turn):
		return
	# Canto externo da curva, dupla face. A seta aponta para o centro da curva.
	_box(f, Vector3(0, 1.44, 0), Vector3(0.57, 0.72, 0.095), dark)
	for i: float in [-1.0, 1.0]:
		var stroke := f * Transform3D(Basis(Vector3.BACK, i * signf(turn) * 0.77), Vector3(0, 1.44 - i * 0.12, 0))
		_box(stroke, Vector3.ZERO, Vector3(0.41, 0.125, 0.105), amber)


func _box(f: Transform3D, at: Vector3, size: Vector3, color: Color) -> void:
	cell.facades.box(f.translated_local(at), size, color, PLAIN, PLAIN, 0.0)


func _flowers(center: Vector3, key: int) -> void:
	if patches >= int(cfg.maximo_floradas) or not _open(center, 2.62):
		return
	var biome := cell.data.biome_at(center.x, center.z)
	var zone := "campo"
	if biome in [WorldData.RESTINGA, WorldData.AREIA]:
		zone = "costa"
	elif biome == WorldData.CAMPO_ALTO or center.y > 700.0:
		zone = "altitude"
	elif biome in [WorldData.MATA, WorldData.AMAZONIA, WorldData.EUCALIPTO]:
		zone = "mata"
	var colors: Array = cfg.flores[zone]
	var col := Color(colors[posmod(key, colors.size())])
	var count := 5 + posmod(key, 4)
	var grass := Color("#627531")
	var g := cell.facades
	for i in count:
		var angle := i * 2.4 + key % 63
		var p := center + Vector3(cos(angle), 0, sin(angle)) * (0.072 * i)
		p.y = cell.grid_h(p.x, p.z) - 0.04
		var head := p + UP * (0.49 + 0.18 * cos(angle * 23.0))
		# O caule e as folhas formam um V, a corola tem centro escuro.
		for k in 2:
			var a := angle + k * PI
			var out := Vector3(cos(a), 0, sin(a))
			var tip := p.lerp(head, 0.76) + out * 0.15
			var n := (UP * 0.5 + out.cross(UP)).normalized()
			var base := g.vert(p, n, grass.darkened(0.4), Vector2.ZERO, T)
			g.vert(head, n, grass, Vector2.UP, T)
			g.vert(tip, n, grass.lightened(0.17), Vector2.RIGHT, T)
			g._tri_face(base, base + 1, base + 2, n)
		var hub := g.vert(head, UP, col.darkened(0.5), Vector2.ZERO, T)
		for petal in 8:
			var theta := angle + petal * TAU / 8.0
			var out := Vector3(cos(theta), 0, sin(theta))
			var lip := (0.137 if petal % 2 else 0.086)
			g.vert(head + out * lip + UP * 0.065, (UP - out * 0.47).normalized(), col, Vector2.ONE, T)
			g.tri(hub, hub + 1 + petal, hub + 1 + (petal + 1) % 8)
	patches += 1
