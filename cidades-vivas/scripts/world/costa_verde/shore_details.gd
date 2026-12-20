extends RefCounted
## Detritos naturais deixados pela maré e plantas no fundo da praia, sem colisão.
## A faixa já omite o trecho feito à mão de Porto Aurora. A mesma praia mantém o
## predomínio de conchas ou seixos, mas cada amostra tem sua direção e suas cores.

const T := Vector2(WorldCell.S_PLAIN, 30.0)


static func build(c: WorldCell) -> void:
	if c.data.dune_tiles.has(Vector2i(c.cx, c.cz)):
		_backdune(c)
	var points := c.data.beach_points_in_cell(c.cx, c.cz)
	if points.is_empty():
		return
	var cfg: Dictionary = c.data.wilds.cfg["litoral"]
	var rng := RandomNumberGenerator.new()
	for bp: Dictionary in points:
		var id: int = bp["praia"]
		rng.seed = hash(Vector2i(id + 1, bp["i"]))
		var origin := Vector3(bp["x"], 0, bp["z"])
		var inland := Vector3(bp["nx"], 0, bp["nz"])
		var along := Vector3(-inland.z, 0, inland.x)
		var w: float = bp["w"]
		var tide := origin + inland * clampf(w * rng.randf_range(0.1, 0.24), 2.0, 9.0)
		var center := tide + along * rng.randf_range(-7, 7)
		var shells := rng.randf() < (0.77 if id % 3 != 0 else 0.26)
		var colors: Array = cfg["conchas"] if shells else cfg["seixos"]
		for i in rng.randi_range(2, 5):
			var p := center + along * rng.randf_range(-1.6, 1.6) + inland * rng.randf_range(-0.42, 0.42)
			if not _dry(c, p):
				continue
			p.y = c.grid_h(p.x, p.z)
			var col := Color(colors[rng.randi() % colors.size()])
			_fan(c.facades, p, rng.randf_range(0.065, 0.162), rng.randf() * TAU, col, shells)
		if rng.randf() < float(cfg["probabilidade_pegadas"]):
			_tracks(c, tide - along * 3.5, along, Color(cfg["marcas"]))
		# A restinga começa atrás do trecho de banho. A faixa urbana recebe menos touceiras.
		var rate := float(cfg["probabilidade_urbana"] if bp["urb"] else cfg["probabilidade_natural"])
		if w > 18.0 and rng.randf() < rate:
			var plants: Array = cfg["plantas"]
			var slot := (id + int(bp["i"]) / 9) % plants.size()
			var back := origin + inland * (w - rng.randf_range(2.0, 4.7)) + along * rng.randf_range(-9, 9)
			for i in rng.randi_range(3, 7):
				var p := back + along * rng.randf_range(-1.7, 1.7) + inland * rng.randf_range(-0.55, 0.55)
				if not _dry(c, p):
					continue
				p.y = c.grid_h(p.x, p.z) - 0.04
				var scale_v := rng.randf_range(0.55, 1.09)
				c._plant_xf(plants[slot], Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * scale_v), p))


static func _backdune(c: WorldCell) -> void:
	# Fileiras descontínuas de gramíneas nas laterais das dunas. As cristas
	# móveis e a faixa de banho ficam livres. Um gerador próprio mantém as
	# conchas no mesmo lugar ao mudar a densidade de vegetação.
	var plants: Array = c.data.wilds.cfg.litoral.plantas
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(c.cx, c.cz, 2849))
	for j in range(1, c.n - 1, 2):
		for i in range(1, c.n - 1, 2):
			var x := c.ox + i * c.step
			var z := c.oz + j * c.step
			var depth := c.data.sand_height(x, z)
			if depth < 0.34 or depth > 3.7 or rng.randf() > 0.27:
				continue
			var kind: String = plants[rng.randi_range(0, plants.size() - 1)]
			for shoot in rng.randi_range(3, 8):
				var p := Vector3(x + rng.randfn(0.0, 1.6), 0, z + rng.randfn(0.0, 0.74))
				if not _dry(c, p):
					continue
				p.y = c.grid_h(p.x, p.z) - 0.035
				var size := rng.randf_range(0.55, 0.95)
				c._plant_xf(kind, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size), p))


static func _dry(c: WorldCell, p: Vector3) -> bool:
	if p.x < c.ox + 1 or p.z < c.oz + 1 or p.x > c.ox + WorldCell.CELL - 1 or p.z > c.oz + WorldCell.CELL - 1:
		return false
	var pos := Vector2(p.x, p.z)
	if c.data.pa_rect.grow(4.0).has_point(pos) or not c._occ_free(p.x, p.z):
		return false
	if c.data.biome_at(p.x, p.z) != WorldData.AREIA or c.data.is_water(p.x, p.z):
		return false
	if c.grid_h(p.x, p.z) < c.data.sea_level + 0.32 or c._road_hw_at(pos, -1, 5.0) >= 0.0:
		return false
	if c._blocked(p, 1.5):
		return false
	for pool: Dictionary in c.waters:
		if Geometry2D.is_point_in_polygon(pos, pool["poly"]):
			return false
	return true


static func _fan(g: GeoBuf, p: Vector3, size: float, angle: float, col: Color, shell: bool) -> void:
	# Concha estriada em leque ou seixo arredondado parcialmente enterrado.
	var up := Vector3.UP
	var segments := 10 if shell else 7
	var hub := g.vert(p + up * size * 0.48, up, col.lightened(0.1), Vector2.ZERO, T)
	for i in segments + 1:
		var t := float(i) / segments
		var a := angle + (2.35 if shell else TAU) * t
		var r := Vector3(cos(a), 0, sin(a))
		var length := size * (0.62 + 0.6 * sin(PI * t) if shell else 0.86 + 0.23 * cos(2 * (a - angle)))
		var lip := 0.055 if shell and i % 2 == 0 else -0.08
		var edge := p + r * length + up * size * lip
		var color := col.darkened(0.25 if shell and i % 2 == 0 else 0.08)
		var k := g.vert(edge, (r + up * 0.6).normalized(), color, Vector2(t, size), T)
		if i > 0:
			g.tri(hub, k - 1, k)


static func _tracks(c: WorldCell, start: Vector3, dir: Vector3, col: Color) -> void:
	# Passos alternados de uma ave costeira. Os três dedos acompanham a curva da marcha.
	var across := dir.cross(Vector3.UP)
	for i in 12:
		var p := start + dir * (i * 0.27) + across * (sin(i * 0.35) * 0.38 + (0.06 if i % 2 else -0.06))
		if not _dry(c, p):
			continue
		p.y = c.grid_h(p.x, p.z) + 0.019
		for j in 3:
			var toe := dir.rotated(Vector3.UP, (j - 1) * 0.64 - cos(i * 0.35) * 0.43)
			var q := p + toe * (0.127 if j == 1 else 0.095)
			q.y = c.grid_h(q.x, q.z) + 0.019
			var side := toe.cross(Vector3.UP) * 0.012
			var a := c.facades.vert(p - side, Vector3.UP, col, Vector2.ZERO, T)
			var b := c.facades.vert(p + side, Vector3.UP, col, Vector2.RIGHT, T)
			var d := c.facades.vert(q, Vector3.UP, col, Vector2.DOWN, T)
			c.facades._tri_face(a, b, d, Vector3.UP)
