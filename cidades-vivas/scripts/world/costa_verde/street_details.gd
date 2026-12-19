extends RefCounted
## Acabamento de Costa Verde. Acumulado junto com as fachadas, herda a distância de
## descarregamento, a ocultação dos interiores e o recorte da câmera. Sem nós por peça.
## As peças ocupam estruturas existentes e clareiras do parque, fora da circulação.

const IVORY := Color("#f7edda")
const STEEL := Color("#525d66")
const T := Vector2(WorldCell.S_PLAIN, 30.0)
static var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/detalhes.json"))


static func build(c: WorldCell, blds: Array, audit := Callable()) -> void:
	var g := c.facades
	for a: Dictionary in c.data.areas_in_cell(c.cx, c.cz):
		if _owns(c, a):
			_area(c, a)
	_countryside(c)
	_park(c)
	# A amostra independe da ordem em que as células chegam e não avança o RNG da vegetação.
	var kinds: Array = c.data.meta["tipos_predio"]
	var rates: Dictionary = config["percentual"]
	var limit := g.idx.size() + 3 * int(config["limite_triangulos_predios"])
	for b: Dictionary in blds:
		# Reserva para o conjunto mais caro (jardineira completa).
		if g.idx.size() + 3 * 184 > limit:
			break
		if not _owns(c, b):
			continue
		var key := hash(Vector2i(b["id"], b["pal"])) & 0x7fffffff
		if key % 100 >= int(rates.get(kinds[b["kind"]], 0)) or WorldCell.civic.has(b["id"]):
			continue
		_building(c, b, key)
		if audit.is_valid():
			audit.call(b)


static func _owns(c: WorldCell, b: Dictionary) -> bool:
	var x: float = b["x"]
	var z: float = b["z"]
	return x >= c.ox and z >= c.oz and x < c.ox + WorldCell.CELL and z < c.oz + WorldCell.CELL


static func _accent(c: WorldCell, dist: int, key: int) -> Color:
	var scheme := "interior"
	if dist > 0 and dist <= c.data.districts.size():
		var style: String = c.data.districts[dist - 1]["estilo"]
		scheme = config["por_estilo"].get(style, "bairro")
	var colors: Array = config["paletas"][scheme]
	return Color(colors[(key / 100 + dist) % colors.size()])


static func _frame(c: WorldCell, b: Dictionary) -> Transform3D:
	# Mesmo referencial da base nivelada de WorldCell._building, inclusive nas palafitas.
	var f := Transform3D(Basis(Vector3.UP, b["rot"]), Vector3(b["x"], 0, b["z"]))
	var dx := f.basis.x * float(b["w"]) * 0.5
	var dz := f.basis.z * float(b["d"]) * 0.5
	var y := c._ground(f.origin.x, f.origin.z)
	for p: Vector3 in [f.origin + dx + dz, f.origin + dx - dz, f.origin - dx + dz, f.origin - dx - dz]:
		y = maxf(y, c._ground(p.x, p.z))
	f.origin.y = y + 0.12
	if (int(b.get("flags", 0)) & WorldCell.FL_STILTS) and float(b["base"]) > -9000.0:
		f.origin.y = maxf(b["base"], y + 0.3)
	return f


static func _building(c: WorldCell, b: Dictionary, key: int) -> void:
	var g := c.facades
	var f := _frame(c, b)
	var w: float = b["w"]
	var d: float = b["d"]
	var floors := maxi(1, b["floors"])
	var kind: int = b["kind"]
	var col := _accent(c, b["dist"], key)
	var front := f.translated_local(Vector3(0, 0, d * 0.5))
	match kind:
		WorldCell.K_COMERCIO:
			_valance(g, front, w, col)
		WorldCell.K_BARRACO, WorldCell.K_PALAFITA:
			# Bandeira cerâmica sobre a porta. O andar de cima pode ter um balanço.
			if (key / 100) % 3 != 0:
				_frieze(g, front, minf(2.2, w * 0.75), 2.62, col)
			else:
				_box(g, front, Vector3(0, 2.58, 0.085), Vector3(0.38, 0.16, 0.19), Color("#fbd69c"), WorldCell.S_GLOW)
				_box(g, front, Vector3(0, 2.69, 0.12), Vector3(0.52, 0.065, 0.26), col)
		WorldCell.K_SOBRADO:
			_frieze(g, front.translated_local(Vector3(0, 0, 0.025)), w * 0.93, floors * 3.4 + 0.64, col)
		WorldCell.K_CASA, WorldCell.K_SITIO:
			if kind == WorldCell.K_CASA and int(b["pal"]) % 5 < 2 and minf(w, d) > 6.0:
				_solar(g, f.translated_local(Vector3(w * 0.2, floors * WorldCell.FH, 0)))
			else:
				_frieze(g, front, w * 0.92, 2.74, col)
		WorldCell.K_PREDIO:
			if floors >= 4 and w >= 6.0 and not (int(b["flags"]) & WorldCell.FL_GLASS):
				var y := 4.1 + WorldCell.FH * ((key / 1000) % mini(4, floors - 1))
				var x := w * (0.22 if key & 1 else -0.22)
				_flowers(g, front.translated_local(Vector3(x, y, 1.0)), key)
			else:
				_sunscreen(g, front, w, 3.0, col)
		WorldCell.K_BLOCO, WorldCell.K_CAMPUS, WorldCell.K_LAMINA:
			_sunscreen(g, front, w, 6.25 if kind == WorldCell.K_LAMINA else 2.75, col)
		WorldCell.K_TORRE, WorldCell.K_MINISTERIO:
			var y := 7.66 if floors >= 6 and minf(w, d) >= 14.0 else 4.6
			_sunscreen(g, front, w, y, col)
		WorldCell.K_MANSAO:
			_solar(g, f.translated_local(Vector3(w * 0.13, floors * 3.3, 0)))
		WorldCell.K_CHALE, WorldCell.K_ENXAIMEL:
			_chimney(g, f.translated_local(Vector3(w * 0.27, floors * 3.0 + d * 0.55, 0)))
		WorldCell.K_CELEIRO:
			_vent(g, f.translated_local(Vector3(0, 6.0 + d * 0.35, 0)), w * 0.35, col)
		WorldCell.K_GALPAO, WorldCell.K_HANGAR, WorldCell.K_USINA:
			var h := 7.5 if kind == WorldCell.K_GALPAO else (12.0 if kind == WorldCell.K_HANGAR else 14.0)
			_vent(g, f.translated_local(Vector3(0, h + minf(w, d) * 0.08, 0)).rotated_local(Vector3.UP, PI * 0.5), d * 0.62, col)
		WorldCell.K_IGREJA:
			var tw := minf(w * 0.32, 4.5)
			_rosette(g, front.translated_local(Vector3(0, 15.7, tw - 0.2)), tw * 0.35, col)


static func _box(g: GeoBuf, f: Transform3D, offset: Vector3, size: Vector3, col: Color, material := WorldCell.S_PLAIN) -> void:
	g.box(f.translated_local(offset), size, col, material, material, 30.0, 0.0, false)


static func _face(g: GeoBuf, f: Transform3D, x: float, y: float, z: float, w: float, h: float, col: Color) -> void:
	var a := f * Vector3(x - w * 0.5, y - h * 0.5, z)
	var b := a + f.basis.x * w
	var up := f.basis.y * h
	g.quad(a, b, b + up, a + up, f.basis.z, col, Vector2.ZERO, Vector2(w, 0), Vector2(w, h), Vector2(0, h), T)


static func _frieze(g: GeoBuf, f: Transform3D, w: float, y: float, col: Color) -> void:
	# Friso de azulejos em losangos com filete contrastante.
	_face(g, f, 0, y, 0.016, w, 0.32, col)
	_face(g, f, 0, y, 0.028, w, 0.055, IVORY)
	var count := clampi(int(w / 0.64), 3, 11)
	for i in count:
		var x := w * ((i + 0.5) / count - 0.5)
		var tile := f.translated_local(Vector3(x, y, 0.04)).rotated_local(Vector3.BACK, PI * 0.25)
		_face(g, tile, 0, 0, 0, 0.186, 0.186, IVORY)


static func _valance(g: GeoBuf, front: Transform3D, w: float, col: Color) -> void:
	# A lona listrada acompanha a inclinação exata do toldo de WorldCell._building.
	var canvas := front.translated_local(Vector3(0, 3.4, 0.8)).rotated_local(Vector3.RIGHT, -0.25)
	var end := canvas.translated_local(Vector3(0, 0, 0.8)).rotated_local(Vector3.RIGHT, 0.25)
	var top := canvas.rotated_local(Vector3.RIGHT, -PI * 0.5)
	var width := w * 0.9
	var n := clampi(int(width / 1.3), 3, 10) * 2 + 1
	_box(g, end, Vector3(0, -0.14, 0), Vector3(width, 0.34, 0.06), col)
	for i in range(1, n, 2):
		var x := width * ((i + 0.5) / n - 0.5)
		_face(g, top, x, 0, 0.054, width / n, 1.6, IVORY)
		_face(g, end, x, -0.14, 0.044, width / n, 0.34, IVORY)


static func _solar(g: GeoBuf, f: Transform3D) -> void:
	var frame := f.translated_local(Vector3(0, 0.58, 0)).rotated_local(Vector3.RIGHT, 0.39)
	_box(g, frame, Vector3.ZERO, Vector3(2.92, 0.1, 2.12), STEEL)
	for z: float in [-0.85, 0.85]:
		var h := 0.58 - z * tan(0.39)
		_box(g, f, Vector3(0, h * 0.5, z), Vector3(2.34, h, 0.09), STEEL)
	var top := frame.rotated_local(Vector3.RIGHT, -PI * 0.5)
	for i in 3:
		for j in 4:
			_face(g, top, (i - 1) * 0.95, (j - 1.5) * 0.51, 0.064, 0.91, 0.48, Color("#244467").lightened(0.025 * j))


static func _sunscreen(g: GeoBuf, front: Transform3D, w: float, y: float, col: Color) -> void:
	var span := minf(8.0, w * 0.72)
	for i in 3:
		_box(g, front, Vector3(0, y - 0.13 * i, 0.12), Vector3(span, 0.055, 0.27), col.lightened(0.08 * i))


static func _chimney(g: GeoBuf, f: Transform3D) -> void:
	_box(g, f, Vector3(0, 0.26, 0), Vector3(0.75, 1.58, 0.78), Color("#995a41"), WorldCell.S_BRICK)
	_box(g, f, Vector3(0, 1.1, 0), Vector3(0.95, 0.12, 0.98), IVORY)
	g.cyl(f * Vector3(0, 1.16, 0), 0.24, 0.23, 10, STEEL, T)


static func _vent(g: GeoBuf, f: Transform3D, w: float, col: Color) -> void:
	# Lanternim de chapa com venezianas corridas, preso à cumeeira.
	_box(g, f, Vector3(0, 0.12, 0), Vector3(w, 1.02, 1.12), STEEL, WorldCell.S_METAL)
	for i in 3:
		_box(g, f, Vector3(0, 0.14 + 0.17 * i, 0), Vector3(w, 0.045, 1.26), IVORY)
	g.gable(f.translated_local(Vector3(0, 0.62, 0)), w, 1.12, 0.26, 0.23, col, WorldCell.S_ZINCO, 30.0)


static func _flowers(g: GeoBuf, f: Transform3D, key: int) -> void:
	# Jardineira por dentro da guarda de vidro, com folhagem e botões acima do corrimão.
	_box(g, f, Vector3(0, 0.46, 0), Vector3(1.6, 0.92, 0.4), Color("#aa6349"))
	_box(g, f, Vector3(0, 0.95, 0), Vector3(1.68, 0.09, 0.46), Color("#de9975"))
	var flowers: Array = config["flores"]
	var col := Color(flowers[(key / 100) % flowers.size()])
	for i in 4:
		var p := f * Vector3((i - 1.5) * 0.38, 0.96, sin(key + i) * 0.04)
		var h := 0.2 + 0.055 * ((key >> i) % 4)
		_bloom(g, p, h, col, i * 0.67)


static func _bloom(g: GeoBuf, p: Vector3, h: float, col: Color, angle: float) -> void:
	# Cinco pétalas, cálice e miolo. Anéis com raios alternados e normais interpoladas.
	var green := Color("#477b45")
	var root := g.vert(p, Vector3.DOWN, green.darkened(0.25), Vector2.ZERO, T)
	var top := g.vert(p + Vector3.UP * h, Vector3.UP, Color("#f9c968"), Vector2.ZERO, T)
	for i in 10:
		var a := angle + TAU * i / 10.0
		var n := Vector3(cos(a), 0, sin(a))
		var leaf := p + Vector3.UP * h * 0.55 + n * (0.21 if i % 2 else 0.14)
		var petal := p + Vector3.UP * h * (0.87 if i % 2 else 1.1) + n * (0.075 if i % 2 else 0.13)
		g.vert(leaf, n, green, Vector2(n.x, n.z), T)
		g.vert(petal, (n + Vector3.UP).normalized(), col, Vector2(n.x, n.z), T)
	for i in 10:
		var a := top + 1 + 2 * i
		var b := top + 1 + 2 * ((i + 1) % 10)
		g.tri(root, b, a)
		g.tri(a, b, a + 1)
		g.tri(a + 1, b, b + 1)
		g.tri(top, a + 1, b + 1)


static func _park(c: WorldCell) -> void:
	# Canteiros baixos nas clareiras. Evita vias, margens, lotes e o entorno dos caminhos.
	var center := c.data.district_info(c.ox + 125.0, c.oz + 125.0)
	if center.get("estilo") != "parque":
		return
	var flowers: Array = config["flores"]
	for i in 6:
		var k := hash(Vector3i(c.cx, c.cz, i)) & 0x7fffffff
		var x := c.ox + 10.0 + float(k % 230)
		var z := c.oz + 10.0 + float((k / 230) % 230)
		if c.data.biome_at(x, z) != WorldData.PARQUE or c.data.flags_at(x, z) & (WorldData.F_VIA | WorldData.F_AGUA):
			continue
		if c._road_hw_at(Vector2(x, z), -1, 6.0) >= 0 or not c._occ_free(x, z):
			continue
		var col := Color(flowers[k % flowers.size()])
		for j in 4:
			var u := x + cos(j * 2.4) * j * 0.19
			var v := z + sin(j * 2.4) * j * 0.19
			_bloom(c.facades, Vector3(u, c._ground(u, v) - 0.06, v), 0.36 + j * 0.035, col, i + j * 0.8)


static func _rosette(g: GeoBuf, f: Transform3D, r: float, col: Color) -> void:
	# Rosácea de pedra e vitral com estrela de oito pontas.
	for i in 16:
		var a := TAU * i / 16
		var b := TAU * (i + 1) / 16
		var u := Vector3(cos(a), sin(a), 0) * r
		var v := Vector3(cos(b), sin(b), 0) * r
		var rim := Vector3.BACK * 0.025
		var p := f * (u * (0.92 if i % 2 else 0.46) + rim)
		var q := f * (v * (0.46 if i % 2 else 0.92) + rim)
		g.quad(f * (u + rim), f * (v + rim), q, p, f.basis.z, col, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN, T)
		var center := g.vert(f * (rim * 2.0), f.basis.z, IVORY, Vector2.ZERO, T)
		var j := g.vert(p, f.basis.z, IVORY, Vector2.RIGHT, T)
		var k := g.vert(q, f.basis.z, IVORY, Vector2.DOWN, T)
		g.tri(center, k, j)


static func _area(c: WorldCell, a: Dictionary) -> void:
	var g := c.facades
	var f := Transform3D(Basis(Vector3.UP, a["rot"]), Vector3(a["x"], c._ground(a["x"], a["z"]), a["z"]))
	var w: float = a["w"]
	var d: float = a["d"]
	var id: int = a["id"]
	var col := _accent(c, a["dist"], id * 307)
	match a["tipo"]:
		"praca":
			if w < 34.0:
				for side in 4:
					var plinth := f.rotated_local(Vector3.UP, side * PI * 0.5)
					_frieze(g, plinth.translated_local(Vector3(0, 0, 0.8)), 1.58, 0.33, col)
			elif id % 3 == 0:
				# O octógono do coreto em WorldCell._area está alinhado aos eixos do mundo.
				for i in 8:
					var edge := Transform3D(Basis(Vector3.UP, (i + 0.5) * PI / 4.0), f.origin)
					_box(g, edge, Vector3(0, 3.43, 2.96), Vector3(2.45, 0.33, 0.12), col)
					_frieze(g, edge.translated_local(Vector3(0, 0, 3.02)), 2.35, 3.43, col)
			elif id % 3 == 1:
				_fountain(g, f)
			else:
				for side in 4:
					var wall := f.rotated_local(Vector3.UP, side * PI * 0.5)
					_box(g, wall, Vector3(0, 0.84, 1.33), Vector3(1.08, 0.78, 0.08), Color("#765835"))
					_rosette(g, wall.translated_local(Vector3(0, 0.84, 1.37)), 0.33, col)
		"escola":
			var pole := f.translated_local(Vector3(-w * 0.3, 0, d * 0.5 - 5.0))
			pole.origin.y = c._ground(pole.origin.x, pole.origin.z) + 6.94
			_banner(g, pole, col)
		"campo_terra", "campo_grama":
			# A cal assenta no mesmo platô nivelado das traves.
			var top := f.origin.y
			for x: float in [-w * 0.5, w * 0.5]:
				for z: float in [-d * 0.5, d * 0.5]:
					var p := f * Vector3(x, 0, z)
					top = maxf(top, c._ground(p.x, p.z))
			f.origin.y = top + 0.119
			var field := f.rotated_local(Vector3.RIGHT, -PI * 0.5)
			var chalk := IVORY if a["tipo"] == "campo_grama" else Color("#d7c5a7")
			for s: float in [-1.0, 1.0]:
				var goal := s * (w * 0.5 - 1.6)
				_face(g, field, goal - 11.0 * s, 0, 0, 0.25, 0.25, chalk)
				for depth: float in [5.5, 16.5]:
					var span := 7.32 + 2.0 * depth
					_face(g, field, goal - depth * s, 0, 0, 0.14, span, chalk)
					for end: float in [-1.0, 1.0]:
						_face(g, field, goal - depth * 0.5 * s, end * span * 0.5, 0, depth, 0.14, chalk)
		"cemiterio":
			for s: float in [-1.0, 1.0]:
				var pillar := f.translated_local(Vector3(s * 3.0, 0, d * 0.5))
				pillar.origin.y = c._ground(pillar.origin.x, pillar.origin.z) + 3.5
				_lantern(g, pillar, col)
		"rodoviaria":
			var roof := f.translated_local(Vector3(0, 0, -22.0))
			roof.origin.y = c._ground(roof.origin.x, roof.origin.z) + 4.6
			for i in 6:
				var x := (i - 2.5) * 0.11 * w
				_box(g, roof, Vector3(x, -0.26, 4.33), Vector3(0.108 * w, 0.7, 0.18), col.lightened((i % 3) * 0.13))
				_box(g, roof, Vector3(x, -0.18, 2.0), Vector3(2.3, 0.12, 0.23), IVORY, WorldCell.S_GLOW)


static func _lantern(g: GeoBuf, f: Transform3D, col: Color) -> void:
	_box(g, f, Vector3(0, 0.06, 0), Vector3(0.48, 0.12, 0.48), col)
	_box(g, f, Vector3(0, 0.32, 0), Vector3(0.32, 0.42, 0.32), Color("#ffcf8e"), WorldCell.S_GLOW)
	g.gable(f.translated_local(Vector3(0, 0.52, 0)), 0.42, 0.38, 0.23, 0.04, col, WorldCell.S_ZINCO, 30.0, true)


static func _banner(g: GeoBuf, f: Transform3D, col: Color) -> void:
	# Duas faces, pregas e uma faixa clara no pano preso ao mastro.
	for i in 6:
		var a := f * Vector3(i * 0.31, -i * 0.02, sin(i * 1.3) * 0.12)
		var b := f * Vector3((i + 1) * 0.31, -(i + 1) * 0.02, sin((i + 1) * 1.3) * 0.12)
		var n := (b - a).cross(Vector3.UP).normalized()
		for side: float in [-1.0, 1.0]:
			for j in 3:
				var top := Vector3.DOWN * (0.39 * j)
				var bottom := top + Vector3.DOWN * 0.39
				g.quad(a + top, b + top, b + bottom, a + bottom, n * side, IVORY if j == 1 else col,
					Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN, T)


static func _fountain(g: GeoBuf, f: Transform3D) -> void:
	# A lâmina no topo e os oito jatos usam o mesmo material animado da bacia.
	var water := Vector2(WorldCell.S_POOL, 30.0)
	g.cyl(f.origin + Vector3.UP * 2.48, 1.06, 0.045, 14, Color.WHITE, water)
	for i in 8:
		var jet := f.rotated_local(Vector3.UP, i * PI / 4.0)
		var a := jet * Vector3(0, 2.51, 0.94)
		var span := jet.basis.x * 0.047
		for j in range(1, 8):
			var u := float(j) / 7.0
			var b := jet * Vector3(0, 2.51 + 1.35 * u - 3.31 * u * u, 0.94 + 1.78 * u)
			var normal := (b - a).cross(span).normalized()
			for side: float in [-1.0, 1.0]:
				g.quad(a - span, a + span, b + span, b - span, normal * side, Color.WHITE,
					Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN, water)
			a = b


static func _countryside(c: WorldCell) -> void:
	if not c.data.wilds:
		return
	for s: Dictionary in c.data.wilds.sites_in_cell(c.cx, c.cz):
		if not _owns(c, s):
			continue
		match s["tipo"]:
			"cabana":
				if not s.get("abandonada", false):
					# Luminária no esteio direito, por baixo da cobertura da varanda.
					var f := Transform3D(Basis(Vector3.UP, s["rot"]), Vector3(s["x"], c._ground(s["x"], s["z"]), s["z"]))
					_lantern(c.facades, f.translated_local(Vector3(s["w"] * 0.5 - 0.2, 2.38, s["d"] * 0.5 + 2.11)), STEEL)
			"casa_campo":
				# Sarilho do poço, preso aos dois esteios já montados pelo WildBuilder.
				var well := _frame(c, s).translated_local(Vector3(-s["w"] * 0.5 - 3.0, 0, s["d"] * 0.5 + 3.0))
				well.origin.y = c._ground(well.origin.x, well.origin.z)
				_box(c.facades, well, Vector3(0, 1.47, 0), Vector3(1.84, 0.16, 0.16), Color("#825434"), WorldCell.S_WOOD)
				c.facades.cyl(well.origin + Vector3.UP * 0.86, 0.025, 0.59, 5, IVORY, T, false)
				c.facades.cyl(well.origin + Vector3.UP * 0.84, 0.18, 0.24, 8, STEEL, Vector2(WorldCell.S_METAL, 30))
			"povoado":
				for h: Dictionary in s["casas"]:
					if h["kind"] in ["venda", "bar", "escola"]:
						var front := _frame(c, h).translated_local(Vector3(0, 0, h["d"] * 0.5))
						var col := _accent(c, 0, int(h["pal"]) * 193)
						if h["kind"] == "escola":
							_frieze(c.facades, front, h["w"] * 0.92, 2.74, col)
						else:
							_valance(c.facades, front, h["w"], col)
