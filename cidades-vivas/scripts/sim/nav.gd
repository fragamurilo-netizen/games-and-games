class_name Nav
extends RefCounted
## Caminhos a pé. Uma grade de 1 m cobre a cidade inteira no nível do chão: calçada, praça e praia
## custam pouco, rua custa caro (gente atravessa na faixa de pedestre), água funda e paredes são
## sólidas. O térreo de todos os prédios entra na mesma grade (portas e portões abertos, paredes
## fechadas, móveis ocupando lugar). Andares de cima têm grade própria por prédio, ligada ao
## térreo pelas escadas da planta. Caminhos saem "puxados" (sem zigue-zague de grade).

const GroundClearance = preload("res://scripts/sim/nav_clearance.gd")
var clearance := GroundClearance.new()

const ROAD_COST := 12.0
const SLOPE_COST := 2.5

var res: CityBuilder.Result
var origin := Vector2.ZERO
var size := Vector2i.ZERO
var grid := AStarGrid2D.new()
var bid_map := PackedInt32Array()      # prédio de cada célula do térreo (-1 = rua)
var floors: Dictionary = {}            # "bid:andar" -> AStarGrid2D (andares de cima, células da planta)
var stairs: Dictionary = {}            # bid -> Array[{fi, bottom: Vector2i, top: Vector2i}] (células da planta)


func build(r: CityBuilder.Result) -> void:
	var t0 := Time.get_ticks_msec()
	res = r
	clearance.setup(self)
	var lim: Rect2 = r.terrain.limits
	origin = lim.position
	size = Vector2i(int(ceil(lim.size.x)), int(ceil(lim.size.y)))
	grid.region = Rect2i(0, 0, size.x, size.y)
	grid.cell_size = Vector2.ONE
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	bid_map.resize(size.x * size.y)
	bid_map.fill(-1)
	# relevo: água funda é sólida; morro custa mais
	var tr := r.terrain
	for z in size.y:
		var wz := origin.y + z + 0.5
		for x in size.x:
			var wx := origin.x + x + 0.5
			var h := tr.height(wx, wz)
			if h < tr.sea_level - 1.0:
				grid.set_point_solid(Vector2i(x, z), true)
			elif h > 2.5:
				grid.set_point_weight_scale(Vector2i(x, z), SLOPE_COST)
	# ruas caras, cruzamentos também; faixas de pedestre e quarteirões baratos
	for rd: RoadNet.Road in r.net.roads.values():
		_fill_rect(r.net.road_rect(rd), ROAD_COST)
	for it: RoadNet.Inter in r.net.inters:
		_fill_rect(it.rect(), ROAD_COST)
	for q in r.quadras:
		_fill_rect(q["rect"], 1.0)
	for cw: Rect2 in r.crosswalks:
		_fill_rect(cw, 1.0)
	# prédios: térreo na grade da cidade, andares de cima em grades próprias
	for b: Building in r.buildings:
		_add_building(b)
	# muros e edículas dos quintais
	for rc: Rect2 in r.nav_blocks:
		var a := cell_of(Vector3(rc.position.x, 0, rc.position.y))
		var b := cell_of(Vector3(rc.end.x, 0, rc.end.y))
		for z in range(maxi(a.y, 0), mini(b.y + 1, size.y)):
			for x in range(maxi(a.x, 0), mini(b.x + 1, size.x)):
				grid.set_point_solid(Vector2i(x, z), true)
	# móveis e objetos grandes ocupam lugar
	for o: Dictionary in r.index.objects:
		_block_object(o)
	print("navegação: %dx%d células em %d ms" % [size.x, size.y, Time.get_ticks_msec() - t0])


func _fill_rect(rc: Rect2, w: float) -> void:
	var a := cell_of(Vector3(rc.position.x, 0, rc.position.y))
	var b := cell_of(Vector3(rc.end.x, 0, rc.end.y))
	for z in range(maxi(a.y, 0), mini(b.y + 1, size.y)):
		for x in range(maxi(a.x, 0), mini(b.x + 1, size.x)):
			var c := Vector2i(x, z)
			grid.set_point_solid(c, false)
			grid.set_point_weight_scale(c, w)


func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(int(floor(p.x - origin.x)), int(floor(p.z - origin.y)))


func cell_pos(c: Vector2i) -> Vector3:
	return Vector3(origin.x + c.x + 0.5, 0.0, origin.y + c.y + 0.5)


func in_grid(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < size.x and c.y < size.y


static func walkable_kind(k: int) -> bool:
	return k == Plan.ROOM or k == Plan.DOOR or k == Plan.GATE


func _add_building(b: Building) -> void:
	var p := b.plan
	var xf := b.world_xf()
	var inv := xf.affine_inverse()
	var half := Vector2(p.w, p.d) * 0.5 + Vector2(1, 1)
	var corners := [xf * Vector3(-half.x, 0, -half.y), xf * Vector3(half.x, 0, -half.y), xf * Vector3(-half.x, 0, half.y), xf * Vector3(half.x, 0, half.y)]
	var lo := Vector2i(100000, 100000)
	var hi := Vector2i(-100000, -100000)
	for q: Vector3 in corners:
		var c := cell_of(q)
		lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
		hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
	var st_cells := {}
	var list: Array = []
	for st in b.def.get("escadas", []):
		var fi := int(st.get("andar", 0))
		var dv: Vector2i = BuildingBuilder.DIRS.get(st.get("dir", "N"), Vector2i(0, -1))
		var de: Array = st.get("de", [0, 0])
		var c0 := Vector2i(int(de[0]), int(de[1]))
		var comp := int(st.get("comp", 5))
		for k in comp:
			st_cells["%d:%d:%d" % [fi, c0.x + dv.x * k, c0.y + dv.y * k]] = true
		list.append({"fi": fi, "bottom": c0 - dv, "top": c0 + dv * comp})
	stairs[b.bid] = list
	for z in range(maxi(lo.y, 0), mini(hi.y + 1, size.y)):
		for x in range(maxi(lo.x, 0), mini(hi.x + 1, size.x)):
			var c := Vector2i(x, z)
			var lp := inv * cell_pos(c)
			var pc := p.local_to_cell(lp)
			var k := p.kind(0, pc.x, pc.y)
			if k == Plan.VOID:
				continue
			bid_map[z * size.x + x] = b.bid
			var ok := walkable_kind(k) and not st_cells.has("0:%d:%d" % [pc.x, pc.y])
			grid.set_point_solid(c, not ok)
			grid.set_point_weight_scale(c, 1.0)
	for fi in range(1, p.floors.size()):
		var g := AStarGrid2D.new()
		g.region = Rect2i(0, 0, p.w, p.d)
		g.cell_size = Vector2.ONE
		g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		g.update()
		for z in p.d:
			for x in p.w:
				var ok := walkable_kind(p.kind(fi, x, z)) and not st_cells.has("%d:%d:%d" % [fi, x, z])
				g.set_point_solid(Vector2i(x, z), not ok)
		floors["%d:%d" % [b.bid, fi]] = g


func _block_object(o: Dictionary) -> void:
	var def: Dictionary = DB.objects.get(o["def"], {})
	var tam: Array = def.get("tam", [])
	if tam.size() < 2 or "piso" in o["tags"] or not def.get("bloqueia", true):
		return
	var sx := float(tam[0]) * 0.5 - 0.2
	var sz := float(tam[1]) * 0.5 - 0.2
	if sx <= 0.05 or sz <= 0.05:
		return
	var xf: Transform3D = o["xf"]
	var inv := xf.affine_inverse()
	var fi := int(o["floor"])
	var bid := int(o["building"])
	var r := maxf(sx, sz) + 0.5
	if fi <= 0:
		var a := cell_of(xf.origin - Vector3(r, 0, r))
		var b := cell_of(xf.origin + Vector3(r, 0, r))
		for z in range(maxi(a.y, 0), mini(b.y + 1, size.y)):
			for x in range(maxi(a.x, 0), mini(b.x + 1, size.x)):
				var lp := inv * cell_pos(Vector2i(x, z))
				if absf(lp.x) < sx and absf(lp.z) < sz:
					grid.set_point_solid(Vector2i(x, z), true)
	else:
		var g: AStarGrid2D = floors.get("%d:%d" % [bid, fi])
		var bb: Building = res.index.building(bid)
		if g == null or bb == null:
			return
		var bxf := bb.world_xf()
		for z in bb.plan.d:
			for x in bb.plan.w:
				var wp := bxf * bb.plan.cell_center(x, z)
				if wp.distance_to(Vector3(xf.origin.x, wp.y, xf.origin.z)) > r:
					continue
				var lp := inv * Vector3(wp.x, xf.origin.y, wp.z)
				if absf(lp.x) < sx and absf(lp.z) < sz:
					g.set_point_solid(Vector2i(x, z), true)


# ------------------------------------------------------------------ consultas

func ground_height(p: Vector3) -> float:
	## Altura do chão no nível da rua (ou do térreo do prédio, se dentro de um).
	var c := cell_of(p)
	if in_grid(c):
		var bid := bid_map[c.y * size.x + c.x]
		if bid >= 0:
			var b: Building = res.index.building(bid)
			return b.world_xf().origin.y + b.plan.floor_y(0)
	return CityBuilder.ground_y(res, Vector2(p.x, p.z))


func floor_height(bid: int, fi: int) -> float:
	var b: Building = res.index.building(bid)
	if b == null:
		return 0.0
	return b.world_xf().origin.y + b.plan.floor_y(fi)


func path(a: Vector3, a_bid: int, a_fi: int, b: Vector3, b_bid: int, b_fi: int) -> PackedVector3Array:
	## Caminho a pé de a até b (cada ponta pode estar num andar de cima de um prédio).
	var out := PackedVector3Array()
	var start := a
	if a_fi > 0 and a_bid >= 0:
		var down := _descend(a_bid, a_fi, a)
		out.append_array(down)
		if not down.is_empty():
			start = down[down.size() - 1]
	var tail := PackedVector3Array()
	var end := b
	if b_fi > 0 and b_bid >= 0:
		var up := _descend(b_bid, b_fi, b)
		up.reverse()
		tail = up
		if not up.is_empty():
			end = up[0]
	var ground := _ground_path(start, end)
	if ground.is_empty(): return PackedVector3Array()
	out.append_array(ground)
	out.append_array(tail)
	if out.is_empty():
		out.append(b)
	return out


func _ground_path(a: Vector3, b: Vector3) -> PackedVector3Array:
	var ca := _free_near(grid, cell_of(a), Rect2i(Vector2i.ZERO, size))
	var cb := _free_near(grid, cell_of(b), Rect2i(Vector2i.ZERO, size))
	var out := PackedVector3Array()
	if ca == Vector2i(-1, -1) or cb == Vector2i(-1, -1):
		out.append(b)
		return out
	var ids := grid.get_id_path(ca, cb, true)
	var cells: Array[Vector2i] = []
	for c in ids:
		cells.append(c)
	cells = _pull(cells)
	for i in cells.size():
		if i == 0 and cells.size() > 1:
			continue
		var p := cell_pos(cells[i])
		p.y = ground_height(p)
		out.append(p)
	var fin := b
	fin.y = ground_height(b) if b.y < 0.5 + ground_height(b) else b.y
	out.append(fin)
	return clearance.repair(a, out)


func _pull(cells: Array[Vector2i]) -> Array[Vector2i]:
	## Puxa o caminho: tira pontos intermediários quando a linha reta está livre e no mesmo custo.
	if cells.size() <= 2:
		return cells
	var out: Array[Vector2i] = [cells[0]]
	var i := 0
	while i < cells.size() - 1:
		var j := cells.size() - 1
		while j > i + 1 and not _clear(cells[i], cells[j]):
			j -= 1
		out.append(cells[j])
		i = j
	return out


func _clear(a: Vector2i, b: Vector2i) -> bool:
	var d := Vector2(b - a)
	var n := int(ceil(d.length() * 2.0))
	var wa := grid.get_point_weight_scale(a)
	for k in range(1, n):
		var q := Vector2(a) + d * (float(k) / n)
		var c := Vector2i(int(round(q.x)), int(round(q.y)))
		if grid.is_point_solid(c) or absf(grid.get_point_weight_scale(c) - wa) > 0.5:
			return false
	return true


func _free_near(g: AStarGrid2D, c: Vector2i, region: Rect2i) -> Vector2i:
	if region.has_point(c) and not g.is_point_solid(c):
		return c
	for r in range(1, 5):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if absi(dx) != r and absi(dz) != r:
					continue
				var q := c + Vector2i(dx, dz)
				if region.has_point(q) and not g.is_point_solid(q):
					return q
	return Vector2i(-1, -1)


func _descend(bid: int, fi: int, from: Vector3) -> PackedVector3Array:
	## Do ponto num andar de cima até o pé da escada do térreo (pontos em ordem de descida).
	var out := PackedVector3Array()
	var b: Building = res.index.building(bid)
	if b == null:
		return out
	var p := b.plan
	var xf := b.world_xf()
	var inv := xf.affine_inverse()
	var cur := inv * from
	for level in range(fi, 0, -1):
		var g: AStarGrid2D = floors.get("%d:%d" % [bid, level])
		var st: Dictionary = {}
		for s: Dictionary in stairs.get(bid, []):
			if int(s["fi"]) == level - 1:
				st = s
		if g == null or st.is_empty():
			break
		var region := Rect2i(0, 0, p.w, p.d)
		var ca := _free_near(g, p.local_to_cell(cur), region)
		var top: Vector2i = st["top"]
		if ca != Vector2i(-1, -1):
			var ids := g.get_id_path(ca, top, true)
			for c in ids:
				out.append(xf * (p.cell_center(c.x, c.y) + Vector3(0, p.floor_y(level), 0)))
		var bottom: Vector2i = st["bottom"]
		var bl := p.cell_center(bottom.x, bottom.y) + Vector3(0, p.floor_y(level - 1), 0)
		out.append(xf * bl)
		cur = bl
	return out
