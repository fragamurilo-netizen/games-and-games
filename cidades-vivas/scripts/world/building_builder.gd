class_name BuildingBuilder
extends RefCounted
## Transforma a planta em texto (Plan) num prédio 3D: paredes finas com rodapé, barrado de azulejo,
## soco de pedra na fachada, janelas com caixilho e peitoril, vitrines, portas com batente, pisos
## por cômodo, escadas, laje ou telhado de telha, toldo e letreiro. Registra móveis, portas e
## unidades no WorldIndex para a simulação.

const PlaceDetails := preload("res://scripts/world/interior/place_details.gd")
const EntrySteps := preload("res://scripts/world/interior/entry_steps.gd")
const OpeningTrim := preload("res://scripts/world/costa_verde/cities/opening_trim.gd")
const SillDetails := preload("res://scripts/world/costa_verde/cities/sill_details.gd")
const T := 0.16
const MURO_H := 1.3
const SILL := 0.95
const HEAD := 2.15
const VIT_SILL := 0.35
const VIT_HEAD := 2.55
const BASC_SILL := 1.6
const DOOR_W := 0.86
const BASE_H := 0.45

const DIRS := {"N": Vector2i(0, -1), "S": Vector2i(0, 1), "E": Vector2i(1, 0), "W": Vector2i(-1, 0)}


class Ctx:
	var b: Building
	var ground: Callable
	var depth := 0.18
	var exits: Array = []
	var index: WorldIndex
	var stage := 0                 # montagem em fatias (build_begin / build_step)
	var sub := 0                   # dentro do andar: 0 começa, 1 paredes por faixas, 2 fecha
	var wz := 0                    # próxima fileira de paredes
	var fnode: Node3D
	var placements: Array = []
	var pi := 0
	var plan: Plan
	var def: Dictionary
	var fac: Dictionary
	var room_defs: Dictionary
	var walls: MeshBatch
	var trims: MeshBatch
	var opening_trim: OpeningTrim
	var sills := SillDetails.new()
	var floors: MeshBatch
	var glass: MeshBatch
	var coll: PackedVector3Array
	var body: StaticBody3D
	var fi := 0
	var yb := 0.0
	var m_fac: Material
	var m_base: Material
	var m_top: Material
	var m_rodape: Material
	var m_frame: Material
	var m_sill: Material
	var m_leaf: Material
	var m_metal: Material
	var glass_mat: Material
	var panes: Array = []          # vitrines quebráveis deste andar: [Transform3D, Vector3]


static func build(def: Dictionary, lot: Dictionary, bid: int, index: WorldIndex, ground := Callable()) -> Building:
	var c := build_begin(def, lot, bid, index)
	c.ground = ground
	while build_step(c):
		pass
	return c.b


static func build_begin(def: Dictionary, lot: Dictionary, bid: int, index: WorldIndex) -> Ctx:
	## Montagem em fatias: build_begin prepara, cada build_step faz um pedaço (um andar, a
	## escada e o telhado, ou um lote de móveis) e devolve false quando acabou. Serve para montar
	## prédios no meio do jogo sem travar a tela (InteriorStreamer).
	var c := Ctx.new()
	c.index = index
	var b := Building.new()
	c.b = b
	c.def = def
	b.bid = bid
	b.def = def
	b.lot = lot
	b.plan = Plan.from_def(def)
	c.plan = b.plan
	for e in b.plan.errors:
		push_warning("%s: %s" % [def.get("id", "?"), e])
	b.display_name = lot.get("nome", def.get("nome", def.get("id", "Prédio")))
	b.kind = def.get("tipo", "residencia")
	b.hours = lot.get("horario", def.get("horario", []))
	b.days = lot.get("dias", def.get("dias", []))
	b.tags = def.get("tags", [])
	b.name = "%s_%d" % [def.get("id", "predio"), bid]
	b.transform = b.world_xf()
	c.fac = (def.get("fachada", {}) as Dictionary).duplicate()
	for k in lot.get("fachada", {}):
		c.fac[k] = lot["fachada"][k]
	c.room_defs = _merged_rooms(def, lot)
	c.m_fac = Mats.surface(c.fac.get("parede", "reboco_creme"), 1, true)
	c.m_base = Mats.surface(c.fac.get("base", "soco_pedra"), 1, true)
	c.m_top = Mats.surface(c.fac.get("topo", "cimento_liso"), 1)
	c.m_rodape = Mats.surface(c.fac.get("rodape", "rodape_branco"), 1)
	c.m_frame = Mats.surface(c.fac.get("caixilho", "aluminio_branco"), 1)
	c.sills.configure(def, c.fac, c.m_frame)
	if c.fac.has("vaos") and not c.fac.has("toldo") and lot.get("letreiro", c.fac.get("letreiro", "")) == "":
		c.opening_trim = OpeningTrim.new()
		c.opening_trim.configure(c.fac.vaos, int(def.get("gerado", {}).get("semente", 0)))
		c.opening_trim.material = c.m_frame
	c.m_sill = Mats.surface(c.fac.get("peitoril", "granito_cinza"), 1)
	c.m_leaf = Mats.surface(c.fac.get("porta", "madeira_porta"), 0)
	c.m_metal = Mats.surface("metal_escuro", 0)
	c.glass_mat = Mats.glass(DB.col(c.fac.get("vidro", "#7fa3b3")), float(c.fac.get("opacidade_vidro", 0.34)))
	c.body = StaticBody3D.new()
	c.body.name = "colisao"
	c.body.collision_layer = 1
	c.body.collision_mask = 0
	b.add_child(c.body)
	return c


static func build_step(c: Ctx, furniture_chunk := 1 << 30) -> bool:
	var n_fl := c.b.plan.floors.size()
	if c.stage < n_fl:
		# cada andar em três tempos; as paredes, em faixas de fileiras (andar de prédio grande
		# passava de 0,1 s num passo só)
		if c.sub == 0:
			_begin_floor(c, c.stage)
			c.sub = 1
			c.wz = 0
		elif c.sub == 1:
			var z1 := mini(c.wz + WALL_ROWS, c.plan.d)
			_build_walls(c, c.wz, z1)
			c.wz = z1
			if c.wz >= c.plan.d:
				c.sub = 2
		else:
			_finish_floor(c, c.fnode)
			c.sub = 0
			c.stage += 1
		return true
	# depois dos andares, cada parte é um passo (prédio alto: nenhum passo segura o quadro)
	if c.stage == n_fl:
		if c.b.entrance_world == Vector3.ZERO:
			_open_front_entrance(c)
		_build_stairs(c)
		c.stage += 1
		return true
	if c.stage == n_fl + 1:
		_build_roof(c)
		c.stage += 1
		return true
	if c.stage == n_fl + 2:
		_build_extras(c)
		if c.ground.is_valid():
			for exit: Array in c.exits:
				var main: bool = exit[0] == c.b.get_meta("main_door_local", Vector3.INF)
				EntrySteps.new().build(c.b, c.body, exit[0], exit[1], c.ground, main)
		c.stage += 1
		return true
	if c.stage == n_fl + 3:
		_register_rooms_units(c, c.index)
		c.placements = _furniture_placements(c)
		var details := PlaceDetails.new()
		details.name = "detalhes_de_uso"
		c.b.add_child(details)
		details.setup(c.b, c.placements)
		c.pi = 0
		c.stage += 1
		return true
	var to := mini(c.pi + furniture_chunk, c.placements.size())
	_place_furniture(c, c.index, c.pi, to)
	c.pi = to
	return c.pi < c.placements.size()


const WALL_ROWS := 6


static func _begin_floor(c: Ctx, fi: int) -> void:
	c.fi = fi
	c.yb = c.b.plan.floor_y(fi)
	c.walls = MeshBatch.new()
	c.trims = MeshBatch.new()
	if c.opening_trim:
		c.opening_trim.trim = c.trims
	c.floors = MeshBatch.new()
	c.glass = MeshBatch.new()
	c.panes = []
	c.coll = PackedVector3Array()
	var fnode := Node3D.new()
	fnode.name = "andar_%d" % fi
	c.b.add_child(fnode)
	c.b.floor_nodes.append(fnode)
	c.fnode = fnode
	_build_floor_tiles(c)
	if fi > 0:
		_slab_edges(c)


## O piso do cômodo ocupa toda a célula da parede. No exterior sobram
## 42 cm entre o reboco e a borda. Fechamos a espessura da laje com
## pingadeira, inclusive nos recuos, agrupando cada trecho reto.
static func _slab_edges(c: Ctx) -> void:
	var p := c.plan
	var mat := Mats.surface(c.fac.get("topo", "cimento_liso"), 0)
	for dir: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		var side := Vector2i(absi(dir.y), absi(dir.x))
		var n := Vector3(dir.x, 0.0, dir.y)
		var along := Vector3(side.x, 0.0, side.y)
		var count := p.w if dir.y else p.d
		var rows := p.d if dir.y else p.w
		for j in rows:
			var first := -1
			for i in count + 1:
				var x := i if dir.y else j
				var z := j if dir.y else i
				if i < count and p.is_wallish(c.fi, x, z) and p.kind(c.fi, x + dir.x, z + dir.y) == Plan.VOID:
					if first < 0:
						first = i
					continue
				if first < 0:
					continue
				var a := Vector2i(first, j) if dir.y else Vector2i(j, first)
				var b := Vector2i(x, z) - side
				var v0 := p.cell_center(a.x, a.y) - along * 0.5 + n * 0.5
				var v1 := p.cell_center(b.x, b.y) + along * 0.5 + n * 0.5
				var depth := 0.5 - T * 0.5 + 0.005
				var w0 := v0 - n * depth
				var w1 := v1 - n * depth
				# As peças perpendiculares se encontram em meia-esquadria.
				if p.kind(c.fi, a.x - side.x, a.y - side.y) == Plan.VOID:
					w0 += along * depth
				if p.kind(c.fi, b.x + side.x, b.y + side.y) == Plan.VOID:
					w1 -= along * depth
				var top := Vector3.UP * (c.yb + 0.016)
				var low := Vector3.UP * (c.yb - 0.15)
				c.floors.quad(v0 + top, v1 + top, w1 + top, w0 + top, Vector3.UP, mat)
				c.floors.quad(v0 + top, v1 + top, v1 + low, v0 + low, n, mat, Color(0.83, 0.82, 0.8))
				c.floors.quad(v0 + low, v1 + low, w1 + low, w0 + low, Vector3.DOWN, mat)
				first = -1


static func _finish_floor(c: Ctx, fnode: Node3D) -> void:
	if c.fi == 0 and c.b.kind == "comercio" and not (c.sills.panels or c.sills.count):
		c.sills.side_panels(c.walls, c.m_fac, c.plan, T * 0.5)
	_build_floor_collision(c)
	_emit_mesh(fnode, c.walls, "paredes", c.b.bid, c.yb, true)
	_emit_mesh(fnode, c.trims, "acabamentos", c.b.bid, c.yb, true)
	_emit_mesh(fnode, c.floors, "pisos", c.b.bid, c.yb, false)
	if not c.glass.is_empty():
		var g := _emit_mesh(fnode, c.glass, "vidros", c.b.bid, c.yb, true)
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if c.b.kind in ["residencia", "apartamentos"]:
			g.set_instance_shader_parameter("blinds", 1.0)
		c.b.glass_meshes.append(g)
	for pn: Array in c.panes:
		# vitrine: vidro de verdade, sólido até quebrar (Breakable)
		var bk := Breakable.pane(pn[0], pn[1], c.glass_mat)
		fnode.add_child(bk)
		c.b.breakables.append(bk)
	if c.coll.size() > 0:
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(c.coll)
		shape.backface_collision = true
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.name = "paredes_%d" % c.fi
		c.body.add_child(cs)
	_build_doors(c, fnode)
	_build_room_lights(c, fnode)


static func _merged_rooms(def: Dictionary, lot: Dictionary) -> Dictionary:
	var out := {}
	var defaults: Dictionary = DB.surfaces.get("comodos", {})
	for ch in def.get("comodos", {}):
		var rd: Dictionary = def["comodos"][ch]
		var base: Dictionary = (defaults.get(rd.get("tipo", "sala"), {}) as Dictionary).duplicate()
		for k in rd:
			base[k] = rd[k]
		for k in lot.get("comodos", {}).get(ch, {}):
			base[k] = lot["comodos"][ch][k]
		out[ch] = base
	return out


static func _emit_mesh(parent: Node3D, batch: MeshBatch, nm: String, bid: int, base_y: float, cut: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = batch.commit()
	parent.add_child(mi)
	mi.set_instance_shader_parameter("building_id", float(bid))
	mi.set_instance_shader_parameter("base_y", base_y)
	return mi


# ---------------------------------------------------------------- pisos

static func _cell_room_def(c: Ctx, x: int, z: int) -> Dictionary:
	var ch := c.plan.room(c.fi, x, z)
	if ch == "":
		return {}
	return c.room_defs.get(ch, {})


static func _floor_mat_for(c: Ctx, x: int, z: int) -> Variant:
	var k := c.plan.kind(c.fi, x, z)
	if k == Plan.ROOM:
		var rd := _cell_room_def(c, x, z)
		return rd.get("piso", "cimento_liso")
	if k in Plan.WALLISH:
		for dv in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(1, 0)]:
			if c.plan.kind(c.fi, x + dv.x, z + dv.y) == Plan.ROOM:
				var rd := _cell_room_def(c, x + dv.x, z + dv.y)
				if not rd.get("externo", false):
					return rd.get("piso", "cimento_liso")
		for dv in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(1, 0)]:
			if c.plan.kind(c.fi, x + dv.x, z + dv.y) == Plan.ROOM:
				return _cell_room_def(c, x + dv.x, z + dv.y).get("piso", "cimento_liso")
		return "cimento_liso"
	return null


static func _build_floor_tiles(c: Ctx) -> void:
	var p := c.plan
	for z in p.d:
		var run_start := -1
		var run_mat: Variant = null
		for x in p.w + 1:
			var m: Variant = _floor_mat_for(c, x, z) if x < p.w else null
			if m != null and c.fi == 0 and p.kind(0, x, z) == Plan.MURO:
				m = null
			if run_start >= 0 and (m == null or JSON.stringify(m) != JSON.stringify(run_mat)):
				var a := p.cell_center(run_start, z) - Vector3(0.5, 0, 0.5)
				var bb := p.cell_center(x - 1, z) + Vector3(0.5, 0, 0.5)
				var y := c.yb + 0.003
				c.floors.quad(Vector3(a.x, y, a.z), Vector3(bb.x, y, a.z), Vector3(bb.x, y, bb.z), Vector3(a.x, y, bb.z), Vector3.UP, Mats.surface(run_mat, 0))
				run_start = -1
			if m != null and run_start < 0:
				run_start = x
				run_mat = m


## A laje acompanha a planta e não o relevo por baixo da casa. Junta trechos
## iguais de fileiras seguidas numa caixa, sem paredes de colisão entre cômodos.
static func _foundation(c: Ctx) -> void:
	var spans := {}
	var p := c.plan
	for z in p.d + 1:
		var row := {}
		var start := -1
		if z < p.d:
			for x in p.w + 1:
				var solid := x < p.w and p.kind(0, x, z) not in [Plan.VOID, Plan.MURO, Plan.HOLE]
				if solid and start < 0:
					start = x
				if not solid and start >= 0:
					var span := Vector2i(start, x)
					row[span] = spans.get(span, z)
					start = -1
		for span: Vector2i in spans:
			if row.has(span):
				continue
			var first: int = spans[span]
			var h := c.depth
			var mid := Vector3((span.x + span.y - p.w) * 0.5, c.yb - h * 0.5, (first + z - p.d) * 0.5)
			var size := Vector3(span.y - span.x, h, z - first)
			_coll_box(c, mid, size)
			c.floors.box_at(mid, size, c.m_sill)
		spans = row


static func _build_floor_collision(c: Ctx) -> void:
	if c.fi == 0:
		_foundation(c)
		return
	var p := c.plan
	for z in p.d:
		var run_start := -1
		for x in p.w + 1:
			var solid := x < p.w and p.kind(c.fi, x, z) != Plan.VOID and p.kind(c.fi, x, z) != Plan.HOLE
			if run_start >= 0 and not solid:
				var a := p.cell_center(run_start, z) - Vector3(0.5, 0, 0.5)
				var bb := p.cell_center(x - 1, z) + Vector3(0.5, 0, 0.5)
				_coll_box(c, Vector3((a.x + bb.x) * 0.5, c.yb - 0.075, (a.z + bb.z) * 0.5), Vector3(bb.x - a.x, 0.15, 1.0))
				run_start = -1
			if solid and run_start < 0:
				run_start = x


static func _coll_box(c: Ctx, center: Vector3, size: Vector3) -> void:
	var h := size * 0.5
	var v := [
		center + Vector3(-h.x, -h.y, -h.z), center + Vector3(h.x, -h.y, -h.z), center + Vector3(h.x, h.y, -h.z), center + Vector3(-h.x, h.y, -h.z),
		center + Vector3(-h.x, -h.y, h.z), center + Vector3(h.x, -h.y, h.z), center + Vector3(h.x, h.y, h.z), center + Vector3(-h.x, h.y, h.z),
	]
	var faces := [[0, 1, 2, 3], [5, 4, 7, 6], [4, 0, 3, 7], [1, 5, 6, 2], [3, 2, 6, 7], [4, 5, 1, 0]]
	for f in faces:
		c.coll.append_array([v[f[0]], v[f[1]], v[f[2]], v[f[0]], v[f[2]], v[f[3]]])


# ---------------------------------------------------------------- paredes

## Material e regras do lado de uma parede: {ext: bool, def: Dictionary}
static func _side(c: Ctx, cells: Array) -> Dictionary:
	for cv in cells:
		var k := c.plan.kind(c.fi, cv.x, cv.y)
		if k == Plan.VOID or k == Plan.HOLE:
			return {"ext": true, "def": {}}
		if k == Plan.ROOM:
			var rd := _cell_room_def(c, cv.x, cv.y)
			if rd.get("externo", false):
				return {"ext": true, "def": rd}
			return {"ext": false, "def": rd}
	return {"ext": true, "def": {}}


static func _face(c: Ctx, p0: Vector3, p1: Vector3, n: Vector3, ya: float, yb: float, side: Dictionary) -> void:
	## Face vertical de p0 a p1 (no chão local), de ya a yb, com faixas (soco/barrado) conforme o lado.
	if yb - ya < 0.001:
		return
	var bands: Array = []
	var base := c.yb
	if side["ext"]:
		var bh := base + BASE_H if c.fi == 0 else -INF
		if ya < bh:
			bands.append([ya, min(yb, bh), c.m_base])
			if yb > bh:
				bands.append([bh, yb, c.m_fac])
		else:
			bands.append([ya, yb, c.m_fac])
	else:
		var rd: Dictionary = side["def"]
		var wall_m := Mats.surface(rd.get("parede", "tinta_branca"), 1)
		var bar: Dictionary = rd.get("barrado", {})
		if not bar.is_empty():
			var bh: float = base + float(bar.get("altura", 1.5))
			var bm := Mats.surface(bar.get("sup", "azulejo_branco"), 1)
			if ya < bh:
				bands.append([ya, min(yb, bh), bm])
				if yb > bh:
					bands.append([bh, yb, wall_m])
			else:
				bands.append([ya, yb, wall_m])
		else:
			bands.append([ya, yb, wall_m])
	for bd in bands:
		c.walls.quad(Vector3(p0.x, bd[0], p0.z), Vector3(p1.x, bd[0], p1.z), Vector3(p1.x, bd[1], p1.z), Vector3(p0.x, bd[1], p0.z), n, bd[2])
	# rodapé no pé da parede de dentro
	if not side["ext"] and ya <= base + 0.01 and not side["def"].get("sem_rodape", false):
		var mid := (p0 + p1) * 0.5
		var length := p0.distance_to(p1)
		if length > 0.05:
			var along := (p1 - p0).normalized()
			var yaw := atan2(-along.z, along.x)
			c.trims.box(Transform3D(Basis(Vector3.UP, yaw), Vector3(mid.x, base + 0.045, mid.z) + n * 0.008), Vector3(length, 0.09, 0.016), c.m_rodape)


static func _piece(c: Ctx, x: int, z: int, axis: int, a: float, bnd: float, ranges: Array, end_a: bool, end_b: bool, collide := true, dir_hint := 0) -> void:
	## Pedaço de parede dentro da célula (x, z): ao longo do eixo (0 = x, 1 = z), de a a b
	## (coordenada local relativa ao centro da célula), com faixas verticais sólidas "ranges".
	var cc := c.plan.cell_center(x, z)
	var ht := T * 0.5
	var neg_cells: Array = []
	var pos_cells: Array = []
	var axis_v: Vector3
	var perp: Vector3
	if axis == 0:
		axis_v = Vector3.RIGHT
		perp = Vector3.BACK
		neg_cells = [Vector2i(x, z - 1), Vector2i(x + dir_hint, z - 1)]
		pos_cells = [Vector2i(x, z + 1), Vector2i(x + dir_hint, z + 1)]
	else:
		axis_v = Vector3.BACK
		perp = Vector3.RIGHT
		neg_cells = [Vector2i(x - 1, z), Vector2i(x - 1, z + dir_hint)]
		pos_cells = [Vector2i(x + 1, z), Vector2i(x + 1, z + dir_hint)]
	var s_neg := _side(c, neg_cells)
	var s_pos := _side(c, pos_cells)
	var pa := cc + axis_v * a
	var pb := cc + axis_v * bnd
	for r in ranges:
		var ya: float = r[0]
		var yt: float = r[1]
		_face(c, pa - perp * ht, pb - perp * ht, -perp, ya, yt, s_neg)
		_face(c, pa + perp * ht, pb + perp * ht, perp, ya, yt, s_pos)
		# topo
		var tm := c.m_top
		c.walls.quad(Vector3(pa.x, yt, pa.z) - perp * ht, Vector3(pb.x, yt, pb.z) - perp * ht, Vector3(pb.x, yt, pb.z) + perp * ht, Vector3(pa.x, yt, pa.z) + perp * ht, Vector3.UP, tm)
		if ya > c.yb + 0.01:
			c.walls.quad(Vector3(pa.x, ya, pa.z) - perp * ht, Vector3(pb.x, ya, pb.z) - perp * ht, Vector3(pb.x, ya, pb.z) + perp * ht, Vector3(pa.x, ya, pa.z) + perp * ht, Vector3.DOWN, tm)
		if end_a:
			var s := s_neg if s_neg["ext"] else s_pos
			_face(c, pa - perp * ht, pa + perp * ht, -axis_v, ya, yt, s)
		if end_b:
			var s := s_neg if s_neg["ext"] else s_pos
			_face(c, pb + perp * ht, pb - perp * ht, axis_v, ya, yt, s)
		if collide:
			var center := (pa + pb) * 0.5
			var size := axis_v * absf(bnd - a) + perp * T
			_coll_box(c, Vector3(center.x, (ya + yt) * 0.5, center.z), Vector3(absf(size.x) + (0.0 if axis == 0 else 0.0), yt - ya, absf(size.z)))


static func _build_walls(c: Ctx, z_from := 0, z_to := -1) -> void:
	var p := c.plan
	var fi := c.fi
	var y0 := c.yb - (0.15 if fi > 0 else 0.0)
	var top := c.yb + Plan.WALL_H
	var ht := T * 0.5
	for z in range(z_from, p.d if z_to < 0 else z_to):
		for x in p.w:
			var k := p.kind(fi, x, z)
			if not (k in Plan.WALLISH):
				continue
			var e := p.is_wallish(fi, x + 1, z)
			var w := p.is_wallish(fi, x - 1, z)
			var n := p.is_wallish(fi, x, z - 1)
			var s := p.is_wallish(fi, x, z + 1)
			var opening := k == Plan.DOOR or k == Plan.WINDOW or k == Plan.VITRINE or k == Plan.GATE or k == Plan.BASC
			if opening:
				var axis := 0 if (e or w) else 1
				_opening(c, x, z, k, axis, y0, top)
				continue
			if k == Plan.GRADE:
				_grade(c, x, z, (e or w), y0, top)
				continue
			var h_top := c.yb + MURO_H if k == Plan.MURO else top
			var ranges := [[y0, h_top]]
			var segs := int(e) + int(w) + int(n) + int(s)
			if segs == 0:
				_piece(c, x, z, 0, -ht, ht, ranges, true, true)
				continue
			# eixo x
			if e or w:
				var a := -0.5 if w else -ht
				var bb := 0.5 if e else ht
				var end_a := (not w and segs == 1) or (w and _is_open_kind(p.kind(fi, x - 1, z)))
				var end_b := (not e and segs == 1) or (e and _is_open_kind(p.kind(fi, x + 1, z)))
				var hint := 1 if (e and not w) else (-1 if (w and not e) else 0)
				_piece(c, x, z, 0, a, bb, ranges, end_a, end_b, true, hint)
			if n or s:
				var a := -0.5 if n else (ht if (e or w) else -ht)
				var bb := 0.5 if s else (-ht if (e or w) else ht)
				if not n and (e or w):
					a = ht
				if not s and (e or w):
					bb = -ht
				if n and s:
					a = -0.5
					bb = 0.5
				var end_a := (not n and segs == 1) or (n and _is_open_kind(p.kind(fi, x, z - 1)))
				var end_b := (not s and segs == 1) or (s and _is_open_kind(p.kind(fi, x, z + 1)))
				var hint := 1 if (s and not n) else (-1 if (n and not s) else 0)
				if bb > a:
					_piece(c, x, z, 1, a, bb, ranges, end_a, end_b, true, hint)
			if k == Plan.MURO:
				# capa do muro
				var cc := p.cell_center(x, z)
				if e or w:
					c.trims.box_at(Vector3(cc.x + (0.25 if e and not w else (-0.25 if w and not e else 0.0)), h_top + 0.03, cc.z), Vector3(1.0 if (e and w) else 0.5 + ht, 0.06, T + 0.08), c.m_sill)
				if n or s:
					c.trims.box_at(Vector3(cc.x, h_top + 0.03, cc.z + (0.25 if s and not n else (-0.25 if n and not s else 0.0))), Vector3(T + 0.08, 0.06, 1.0 if (n and s) else 0.5 + ht), c.m_sill)


static func _grade(c: Ctx, x: int, z: int, along_x: bool, y0: float, top: float) -> void:
	## Grade de cela: barras verticais do chão ao teto, com travessas.
	var cc := c.plan.cell_center(x, z)
	var axis_v := Vector3.RIGHT if along_x else Vector3.BACK
	var m := Mats.surface("metal_escuro", 1)
	for i in 8:
		var t := -0.5 + (i + 0.5) / 8.0
		var p := cc + axis_v * t
		c.trims.cyl(Transform3D(Basis.IDENTITY, Vector3(p.x, y0, p.z)), 0.016, 0.016, top - y0, m, Color.WHITE, 6, false)
	for yy in [y0 + 0.04, c.yb + 1.1, top - 0.05]:
		var size := Vector3(1.0, 0.05, 0.05) if along_x else Vector3(0.05, 0.05, 1.0)
		c.trims.box_at(Vector3(cc.x, yy, cc.z), size, m)
	var size2 := Vector3(1.0, top - y0, 0.08) if along_x else Vector3(0.08, top - y0, 1.0)
	_coll_box(c, Vector3(cc.x, (y0 + top) * 0.5, cc.z), size2)


static func _is_open_kind(k: int) -> bool:
	return k == Plan.DOOR or k == Plan.WINDOW or k == Plan.VITRINE or k == Plan.GATE or k == Plan.BASC


static func _opening(c: Ctx, x: int, z: int, k: int, axis: int, y0: float, top: float) -> void:
	var yb := c.yb
	var cc := c.plan.cell_center(x, z)
	var axis_v := Vector3.RIGHT if axis == 0 else Vector3.BACK
	var perp := Vector3.BACK if axis == 0 else Vector3.RIGHT
	var yaw := 0.0 if axis == 0 else -PI * 0.5
	var trim_window := k == Plan.WINDOW and c.fi < 3 and (c.sills.count < 5 or (c.opening_trim and c.opening_trim.windows < 6))
	if (k == Plan.DOOR and c.fi == 0 and c.opening_trim) or trim_window or (k == Plan.VITRINE and c.fi == 0 and c.sills.panels < 8):
		_outer_trim(c, x, z, k, axis, cc)
	match k:
		Plan.DOOR:
			_piece(c, x, z, axis, -0.5, 0.5, [[yb + HEAD, top]], false, false, false)
			# batente
			for sg: float in [-1.0, 1.0]:
				var pc := cc + axis_v * sg * (DOOR_W * 0.5 + 0.035)
				c.trims.box(Transform3D(Basis(Vector3.UP, yaw), Vector3(pc.x, yb + HEAD * 0.5, pc.z)), Vector3(0.07, HEAD, T + 0.03), c.m_frame if c.fac.get("batente_aluminio", false) else Mats.surface(c.fac.get("batente", "madeira_batente"), 1))
			c.trims.box(Transform3D(Basis(Vector3.UP, yaw), Vector3(cc.x, yb + HEAD + 0.035, cc.z)), Vector3(DOOR_W + 0.14, 0.07, T + 0.03), Mats.surface(c.fac.get("batente", "madeira_batente"), 1))
			c.trims.box(Transform3D(Basis(Vector3.UP, yaw), Vector3(cc.x, yb + 0.008, cc.z)), Vector3(DOOR_W, 0.016, T + 0.04), c.m_sill)
			# fecha a parede ao lado do batente (células de 1 m com porta de 0,86 m)
			for sg: float in [-1.0, 1.0]:
				var a := sg * (DOOR_W * 0.5 + 0.07)
				var bnd := sg * 0.5
				_piece(c, x, z, axis, min(a, bnd), max(a, bnd), [[y0, yb + HEAD]], sg > 0.0, sg < 0.0, true)
		Plan.GATE:
			for sg: float in [-1.0, 1.0]:
				var pc := cc + axis_v * sg * 0.47
				c.trims.box(Transform3D(Basis(Vector3.UP, yaw), Vector3(pc.x, yb + (MURO_H + 0.2) * 0.5, pc.z)), Vector3(0.08, MURO_H + 0.2, T + 0.06), c.m_fac)
		Plan.WINDOW, Plan.VITRINE, Plan.BASC:
			var s0 := SILL if k == Plan.WINDOW else (VIT_SILL if k == Plan.VITRINE else BASC_SILL)
			var s1 := HEAD if k != Plan.VITRINE else VIT_HEAD
			if k == Plan.BASC:
				k = Plan.WINDOW
			_piece(c, x, z, axis, -0.5, 0.5, [[y0, yb + s0], [yb + s1, top]], false, false, true)
			var mid := Vector3(cc.x, yb + (s0 + s1) * 0.5, cc.z)
			var gh := s1 - s0
			if k == Plan.VITRINE:
				c.panes.append([Transform3D(Basis(Vector3.UP, yaw), mid), Vector3(1.0, gh, 0.012)])
			else:
				c.glass.box(Transform3D(Basis(Vector3.UP, yaw), mid), Vector3(1.0, gh, 0.012), c.glass_mat)
				# o vidro da janela também é sólido (ninguém nem nada atravessa a vidraça)
				_coll_box(c, mid, Vector3(1.0, gh, 0.06) if axis == 0 else Vector3(0.06, gh, 1.0))
			# caixilho: moldura + travessa
			var fm := c.m_frame
			var fd := 0.05
			c.trims.box(Transform3D(Basis(Vector3.UP, yaw), Vector3(cc.x, yb + s0 + 0.025, cc.z)), Vector3(1.0, 0.05, fd), fm)
			c.trims.box(Transform3D(Basis(Vector3.UP, yaw), Vector3(cc.x, yb + s1 - 0.025, cc.z)), Vector3(1.0, 0.05, fd), fm)
			if k == Plan.WINDOW:
				c.trims.box(Transform3D(Basis(Vector3.UP, yaw), mid), Vector3(0.04, gh, fd), fm)
				c.trims.box(Transform3D(Basis(Vector3.UP, yaw), Vector3(cc.x, yb + s0 + gh * 0.62, cc.z)), Vector3(1.0, 0.03, fd), fm)
			else:
				var left := c.plan.is_wallish(c.fi, x - 1, z) if axis == 0 else c.plan.is_wallish(c.fi, x, z - 1)
				if not (c.plan.kind(c.fi, x - 1, z) == Plan.VITRINE if axis == 0 else c.plan.kind(c.fi, x, z - 1) == Plan.VITRINE):
					var pc := cc - axis_v * 0.48
					c.trims.box(Transform3D(Basis(Vector3.UP, yaw), Vector3(pc.x, mid.y, pc.z)), Vector3(0.05, gh, fd + 0.02), fm)
			# peitoril dos dois lados
			if k == Plan.WINDOW:
				c.trims.box(Transform3D(Basis(Vector3.UP, yaw), Vector3(cc.x, yb + s0 - 0.02, cc.z)), Vector3(1.04, 0.04, T + 0.12), c.m_sill)
			c.coll.size()


static func _outer_trim(c: Ctx, x: int, z: int, k: int, axis: int, cc: Vector3) -> void:
	# Só nas paredes do perímetro, para que um beiral não alcance o
	# cômodo vizinho, uma passagem interna ou um poço de ventilação.
	var normal := Vector3.ZERO
	if axis == 0 and (z == 0 or z == c.plan.d - 1):
		normal = Vector3.FORWARD if z == 0 else Vector3.BACK
	elif axis == 1 and (x == 0 or x == c.plan.w - 1):
		normal = Vector3.LEFT if x == 0 else Vector3.RIGHT
	else:
		return
	var inner := Vector2i(x - int(normal.x), z - int(normal.z))
	if c.plan.kind(c.fi, inner.x, inner.y) != Plan.ROOM:
		return
	var center := cc + Vector3.UP * c.yb + normal * T * 0.5
	var frame := Transform3D(Basis(Vector3.UP.cross(normal), Vector3.UP, normal), center)
	if k == Plan.DOOR:
		for door in c.plan.main_doors:
			if int(door.floor) == c.fi and int(door.x) == x and int(door.z) == z:
				c.opening_trim.entrance(frame)
				return
	else:
		# A testeira da porta é mais larga. Deixe livre a janela contígua,
		# inclusive nas fachadas com dois módulos de vidro lado a lado.
		var step := Vector2i.RIGHT if axis == 0 else Vector2i.DOWN
		if c.plan.kind(c.fi, x - step.x, z - step.y) == Plan.DOOR or c.plan.kind(c.fi, x + step.x, z + step.y) == Plan.DOOR:
			return
		var fins := false
		if k == Plan.WINDOW and c.opening_trim and c.opening_trim.windows < 6:
			var before := c.opening_trim.windows
			c.opening_trim.window(frame)
			fins = before != c.opening_trim.windows and c.opening_trim.motif == "brise"
		var room: Dictionary = c.room_defs.get(c.plan.room(c.fi, inner.x, inner.y), {})
		var family: Dictionary = c.def.get("familias", {}).get(room.get("unidade", ""), {})
		var home: bool = c.b.kind in ["residencia", "apartamentos"] and room.get("unidade", "") != "comum"
		c.sills.add(c.trims, frame, c.fi, k == Plan.VITRINE, home, room, family, fins)


static func _build_doors(c: Ctx, fnode: Node3D) -> void:
	var p := c.plan
	for z in p.d:
		for x in p.w:
			var k := p.kind(c.fi, x, z)
			if k != Plan.DOOR and k != Plan.GATE:
				continue
			var axis := 0 if (p.is_wallish(c.fi, x + 1, z) or p.is_wallish(c.fi, x - 1, z)) else 1
			var a_cell := Vector2i(x, z - 1) if axis == 0 else Vector2i(x - 1, z)
			var b_cell := Vector2i(x, z + 1) if axis == 0 else Vector2i(x + 1, z)
			var sa := _door_side(c, a_cell)
			var sb := _door_side(c, b_cell)
			var d := Door.new()
			d.name = "porta_%d_%d_%d" % [c.fi, x, z]
			d.building = c.b
			d.position = p.cell_center(x, z) + Vector3(0, c.yb, 0)
			d.rotation.y = 0.0 if axis == 0 else PI * 0.5
			var gate := k == Plan.GATE
			# porta no meio de uma grade (cela) vira porta de barras de ferro
			var bars := gate or p.kind(c.fi, x + 1, z) == Plan.GRADE or p.kind(c.fi, x - 1, z) == Plan.GRADE \
					or p.kind(c.fi, x, z + 1) == Plan.GRADE or p.kind(c.fi, x, z - 1) == Plan.GRADE
			d.setup(DOOR_W if not gate else 0.94, HEAD - 0.02 if not gate else MURO_H, c.m_leaf if not bars else c.m_metal, c.m_metal, bars)
			# abre para o lado de dentro (cômodo não externo)
			d.swing_sign = 1.0 if (not sb["ext"]) else -1.0
			if sa["ext"] != sb["ext"]:
				var inner: Dictionary = sb if not sb["ext"] else sa
				d.unit = inner["unit"]
				d.lockable = true
			elif sa["unit"] != sb["unit"]:
				# O corredor de hotel é público. A tranca pertence ao quarto
				# dos dois lados do corredor, inclusive nas plantas espelhadas.
				var private_b: bool = sa["unit"] in ["comum", "publico"] and sb["unit"] not in ["comum", "publico"]
				d.unit = sb["unit"] if private_b else sa["unit"]
				d.swing_sign = 1.0 if private_b else -1.0
				d.lockable = true
			else:
				d.unit = sa["unit"]
				d.lockable = false
			if gate and (sa["ext"] and sb["ext"]):
				d.unit = sa["unit"] if sa["unit"] != "" else sb["unit"]
				d.lockable = d.unit != "" and d.unit != "publico"
			fnode.add_child(d)
			c.b.doors.append(d)
			var main := false
			for md in p.main_doors:
				if md["floor"] == c.fi and md["x"] == x and md["z"] == z:
					main = true
			if c.fi == 0 and sa["void"] != sb["void"]:
				var normal := Vector3.BACK if axis == 0 else Vector3.RIGHT
				c.exits.append([d.position, -normal if sa["void"] else normal])
			if main or (c.b.entrance_world == Vector3.ZERO and c.fi == 0 and (sa["void"] or sb["void"])):
				var out_dir := 0.0
				if sa["void"] or (sa["ext"] and not sb["ext"]):
					out_dir = -1.0
				else:
					out_dir = 1.0
				var perp := Vector3.BACK if axis == 0 else Vector3.RIGHT
				var xf := c.b.world_xf()
				var center := p.cell_center(x, z) + Vector3(0, c.yb, 0)
				c.b.entrance_world = xf * (center + perp * out_dir * 1.3)
				c.b.entrance_inside = xf * (center - perp * out_dir * 1.0)
				c.b.set_meta("main_door_local", center)
				c.b.set_meta("main_door_out", perp * out_dir)
				c.b.set_meta("main_door_axis", axis)


static func _open_front_entrance(c: Ctx) -> void:
	## Prédio sem porta (quiosque, varanda aberta): entrada pela célula aberta mais central da frente.
	var p := c.plan
	var best := Vector2i(-1, -1)
	var best_d := 1e9
	for z in p.d:
		for x in p.w:
			if p.kind(0, x, z) != Plan.ROOM or p.kind(0, x, z + 1) != Plan.VOID:
				continue
			var near_anchor := false
			for a in p.anchors:
				if a["floor"] == 0 and absi(a["x"] - x) < 2 and a["z"] == z:
					near_anchor = true
			var d := absf(x + 0.5 - p.w * 0.5) - z * 10.0 + (50.0 if near_anchor else 0.0)
			if d < best_d:
				best_d = d
				best = Vector2i(x, z)
	if best.x < 0:
		return
	var xf := c.b.world_xf()
	var center := p.cell_center(best.x, best.y) + Vector3(0, p.floor_y(0), 0)
	c.b.entrance_world = xf * (center + Vector3(0, 0, 1.3))
	c.b.entrance_inside = xf * (center - Vector3(0, 0, 0.3))
	c.b.set_meta("main_door_local", center)
	c.b.set_meta("main_door_out", Vector3.BACK)
	c.exits.append([center, Vector3.BACK])
	c.b.set_meta("main_door_axis", 0)


static func _door_side(c: Ctx, cell: Vector2i) -> Dictionary:
	var k := c.plan.kind(c.fi, cell.x, cell.y)
	var default_unit := "casa" if c.b.kind == "residencia" else "publico"
	if k == Plan.VOID:
		return {"ext": true, "void": true, "unit": ""}
	if k == Plan.ROOM:
		var rd := _cell_room_def(c, cell.x, cell.y)
		return {"ext": rd.get("externo", false), "void": false, "unit": Building.unit_name(rd, c.fi, c.b.kind)}
	return {"ext": true, "void": false, "unit": ""}


static func _build_room_lights(c: Ctx, fnode: Node3D) -> void:
	var p := c.plan
	var groups := {}
	for z in p.d:
		for x in p.w:
			if p.kind(c.fi, x, z) != Plan.ROOM:
				continue
			var ch := p.room(c.fi, x, z)
			var rd: Dictionary = c.room_defs.get(ch, {})
			if rd.get("externo", false) or ch == "":
				continue
			if not groups.has(ch):
				groups[ch] = []
			groups[ch].append(Vector2i(x, z))
	for ch in groups:
		var cells: Array = groups[ch]
		if cells.size() < 3:
			continue
		# divide cômodos grandes em blocos de ~5 m
		var buckets := {}
		for cv in cells:
			var key := Vector2i(cv.x / 5, cv.y / 5)
			if not buckets.has(key):
				buckets[key] = []
			buckets[key].append(cv)
		for key in buckets:
			var bc: Array = buckets[key]
			if bc.size() < 3:
				continue
			var sum := Vector3.ZERO
			for cv in bc:
				sum += p.cell_center(cv.x, cv.y)
			var center: Vector3 = sum / bc.size()
			var l := OmniLight3D.new()
			l.position = center + Vector3(0, c.yb + 2.55, 0)
			var rd: Dictionary = c.room_defs.get(ch, {})
			l.light_color = DB.col(rd.get("luz", "#ffd7a8"))
			l.light_energy = float(rd.get("luz_energia", 1.1))
			l.omni_range = clampf(sqrt(float(bc.size())) * 1.6 + 1.5, 3.0, 7.5)
			l.omni_attenuation = 1.4
			l.shadow_enabled = false
			l.light_specular = 0.2
			l.visible = false
			fnode.add_child(l)
			c.b.room_lights.append({"light": l, "floor": c.fi, "unit": Building.unit_name(rd, c.fi, c.b.kind)})


# ---------------------------------------------------------------- escadas e telhado

static func _build_stairs(c: Ctx) -> void:
	var p := c.plan
	for st in c.def.get("escadas", []):
		var fi: int = st.get("andar", 0)
		if fi >= c.b.floor_nodes.size():
			continue
		var fnode: Node3D = c.b.floor_nodes[fi]
		var dv: Vector2i = DIRS.get(st.get("dir", "N"), Vector2i(0, -1))
		var dir := Vector3(dv.x, 0, dv.y)
		var start_cell: Array = st.get("de", [0, 0])
		var comp: float = st.get("comp", 5)
		var larg: float = st.get("larg", 1.0)
		var start := p.cell_center(start_cell[0], start_cell[1]) - dir * 0.5 + Vector3(0, p.floor_y(fi), 0)
		var rise := Plan.FLOOR_H
		var steps := 17
		var batch := MeshBatch.new()
		var m_step := Mats.surface(st.get("material", "granito_cinza"), 0)
		var m_side := Mats.surface(st.get("lateral", "tinta_branca"), 0)
		var yaw := atan2(dir.x, dir.z)
		var run := comp / steps
		for i in steps:
			var h := rise * (i + 1) / steps
			var cpos := start + dir * (run * (i + 0.5))
			batch.box(Transform3D(Basis(Vector3.UP, yaw), Vector3(cpos.x, start.y + h * 0.5 - 0.02, cpos.z)), Vector3(larg, h, run), m_side, Color.WHITE, true)
			batch.box(Transform3D(Basis(Vector3.UP, yaw), Vector3(cpos.x, start.y + h - 0.015, cpos.z + 0.0) + dir * 0.01), Vector3(larg + 0.02, 0.03, run + 0.03), m_step)
		# corrimão
		var side := dir.cross(Vector3.UP).normalized()
		for sg: float in [-1.0, 1.0]:
			var pts := PackedVector3Array([start + side * sg * (larg * 0.5 - 0.04) + Vector3(0, 0.95, 0), start + dir * comp + side * sg * (larg * 0.5 - 0.04) + Vector3(0, rise + 0.95, 0)])
			batch.tube(pts, PackedFloat32Array([0.025, 0.025]), Mats.surface("metal_escuro", 0), Color.WHITE, 6)
			for t in [0.05, 0.5, 0.95]:
				var bp: Vector3 = start + dir * comp * t + side * sg * (larg * 0.5 - 0.04)
				batch.cyl(Transform3D(Basis.IDENTITY, bp + Vector3(0, rise * t, 0)), 0.015, 0.015, 0.95, Mats.surface("metal_escuro", 0), Color.WHITE, 6, false)
		var mi := MeshInstance3D.new()
		mi.name = "escada"
		mi.mesh = batch.commit()
		fnode.add_child(mi)
		# rampa de colisão (anda liso por cima dos degraus)
		var length := sqrt(comp * comp + rise * rise)
		var slope := atan2(rise, comp)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(larg, 0.1, length)
		cs.shape = bs
		var mid := start + dir * comp * 0.5 + Vector3(0, rise * 0.5 - 0.05, 0)
		var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -slope)
		cs.transform = Transform3D(basis, mid)
		cs.name = "rampa_%d" % fi
		c.body.add_child(cs)


static func _roof_cells(c: Ctx, fi: int) -> Array:
	var p := c.plan
	var out: Array = []
	for z in p.d:
		for x in p.w:
			var k := p.kind(fi, x, z)
			if not p.is_inside(fi, x, z) or k == Plan.MURO or k == Plan.GATE:
				continue
			if k == Plan.ROOM:
				var ch := p.room(fi, x, z)
				if c.room_defs.get(ch, {}).get("externo", false):
					continue
			if k in Plan.WALLISH:
				# parede só entra se encosta num cômodo coberto
				var ok := false
				for dv in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]:
					if p.kind(fi, x + dv.x, z + dv.y) == Plan.ROOM and not c.room_defs.get(p.room(fi, x + dv.x, z + dv.y), {}).get("externo", false):
						ok = true
						break
				if not ok:
					continue
			if fi + 1 < p.floors.size() and p.is_inside(fi + 1, x, z):
				continue
			out.append(Vector2i(x, z))
	return out


static func _build_roof(c: Ctx) -> void:
	var p := c.plan
	var roof := Node3D.new()
	roof.name = "telhado"
	c.b.add_child(roof)
	c.b.roof = roof
	var kind_r: String = c.fac.get("tipo_telhado", "laje")
	var batch := MeshBatch.new()
	var m_laje := Mats.surface(c.fac.get("laje", "laje_manta"), 2)
	var m_tile := Mats.surface(c.fac.get("telhado", "telha_ceramica"), 2)
	var m_under := Mats.surface(c.fac.get("forro", "madeira_forro"), 2)
	var m_fac2 := Mats.surface(c.fac.get("parede", "reboco_creme"), 2)
	var m_top2 := Mats.surface(c.fac.get("topo", "cimento_liso"), 2)
	var ht := T * 0.5
	for fi in p.floors.size():
		var cells := _roof_cells(c, fi)
		if cells.is_empty():
			continue
		var y := p.floor_y(fi) + Plan.WALL_H
		var set := {}
		var mn := Vector2i(9999, 9999)
		var mx := Vector2i(-1, -1)
		for cv in cells:
			set[cv] = true
			mn = Vector2i(min(mn.x, cv.x), min(mn.y, cv.y))
			mx = Vector2i(max(mx.x, cv.x), max(mx.y, cv.y))
		var rect_full: bool = cells.size() == (mx.x - mn.x + 1) * (mx.y - mn.y + 1)
		var this_kind := kind_r if (fi == p.floors.size() - 1 and rect_full) else "laje"
		if this_kind == "laje" and rect_full:
			# laje retangular inteira: uma placa e quatro platibandas compridas (prédio alto tem
			# centenas de células por andar: caixa por célula travava a montagem)
			var a0 := p.cell_center(mn.x, mn.y) - Vector3(0.5, 0, 0.5)
			var a1 := p.cell_center(mx.x, mx.y) + Vector3(0.5, 0, 0.5)
			var mid := (a0 + a1) * 0.5
			var sz := a1 - a0
			batch.box_at(Vector3(mid.x, y + 0.08, mid.z), Vector3(sz.x, 0.16, sz.z), m_laje)
			for e in [[Vector3(0, 0, -1), sz.x], [Vector3(0, 0, 1), sz.x], [Vector3(-1, 0, 0), sz.z], [Vector3(1, 0, 0), sz.z]]:
				var dv: Vector3 = e[0]
				var ln: float = e[1]
				var cpos := Vector3(mid.x + dv.x * (sz.x * 0.5 - 0.06), 0, mid.z + dv.z * (sz.z * 0.5 - 0.06))
				var size := Vector3(ln if dv.x == 0 else 0.12, 0.55, ln if dv.z == 0 else 0.12)
				batch.box_at(cpos + Vector3(0, y + 0.16 + 0.275, 0), size, m_fac2)
				batch.box_at(cpos + Vector3(0, y + 0.16 + 0.57, 0), Vector3(0.16 if dv.x != 0 else size.x, 0.04, 0.16 if dv.z != 0 else size.z), m_top2)
		elif this_kind == "laje":
			# laje: placa sobre as células, platibanda na borda
			for cv in cells:
				var cc := p.cell_center(cv.x, cv.y)
				var inset := Vector4(0, 0, 0, 0)
				batch.box_at(cc + Vector3(0, y + 0.08, 0), Vector3(1.0, 0.16, 1.0), m_laje)
			for cv in cells:
				for dk in DIRS:
					var dv: Vector2i = DIRS[dk]
					if set.has(cv + dv):
						continue
					var cc := p.cell_center(cv.x, cv.y)
					var off := Vector3(dv.x, 0, dv.y) * (0.5 - 0.06)
					var size := Vector3(1.0 if dv.x == 0 else 0.12, 0.55, 1.0 if dv.y == 0 else 0.12)
					batch.box_at(cc + off + Vector3(0, y + 0.16 + 0.275, 0), size, m_fac2)
					batch.box_at(cc + off + Vector3(0, y + 0.16 + 0.57, 0), Vector3(0.16 if dv.x != 0 else size.x, 0.04, 0.16 if dv.y != 0 else size.z), m_top2)
		else:
			var a := p.cell_center(mn.x, mn.y) - Vector3(0.5, 0, 0.5)
			var bnd := p.cell_center(mx.x, mx.y) + Vector3(0.5, 0, 0.5)
			var eave: float = c.fac.get("beiral", 0.45)
			# as paredes passam pelo meio da célula da borda: telhado começa ali + beiral
			a += Vector3(0.5 - eave, 0, 0.5 - eave)
			bnd -= Vector3(0.5 - eave, 0, 0.5 - eave)
			var sx := bnd.x - a.x
			var sz := bnd.z - a.z
			var along_x := sx >= sz
			var span := (sz if along_x else sx) * 0.5
			var pitch: float = c.fac.get("inclinacao", 0.42)
			var rh := span * pitch
			var y0 := y - 0.05
			if this_kind == "duas_aguas":
				_gable_roof(batch, a, bnd, y0, rh, along_x, m_tile, m_under, m_fac2, eave)
			else:
				_hip_roof(batch, a, bnd, y0, rh, along_x, m_tile, m_under)
		# Em sobrados com recuo a laje da extensão térrea continua no lugar
		# durante o recorte do andar de cima. O vão da escada nunca recebe laje.
		if fi < p.floors.size() - 1:
			c.b.lower_roofs[fi] = _emit_mesh(c.b.floor_nodes[fi], batch, "laje_parcial", c.b.bid, p.floor_y(fi), false)
			batch = MeshBatch.new()
	if kind_r == "laje" or not c.def.get("andares", []).is_empty():
		_roof_clutter(c, batch)
	var mi := MeshInstance3D.new()
	mi.name = "cobertura"
	mi.mesh = batch.commit()
	roof.add_child(mi)
	mi.set_instance_shader_parameter("building_id", float(c.b.bid))


static func _roof_clutter(c: Ctx, batch: MeshBatch) -> void:
	## Laje de cima com caixa d'água, casa de máquinas, condensadoras de ar e antena — o que se vê
	## de verdade nos telhados brasileiros vistos do alto.
	var p := c.plan
	var top := p.floors.size() - 1
	var kind_r: String = c.fac.get("tipo_telhado", "laje")
	if kind_r != "laje":
		return
	var cells := _roof_cells(c, top)
	if cells.size() < 6:
		return
	var set := {}
	for cv in cells:
		set[cv] = true
	var inner: Array = []
	for cv in cells:
		var ok := true
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				if not set.has(cv + Vector2i(dx, dz)):
					ok = false
		if ok:
			inner.append(cv)
	if inner.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	# O índice de cena muda quando a célula volta. Os equipamentos
	# precisam reaparecer no mesmo lugar quando o jogador retorna.
	rng.seed = hash(c.def.get("id", "")) ^ hash(c.b.world_xf().origin)
	var y := p.floor_y(top) + Plan.WALL_H + 0.16
	var m_tank := Mats.painted(Color(0.18, 0.42, 0.72), 0.45)
	var m_white := Mats.surface("plastico_branco") if DB.surfaces.has("plastico_branco") else Mats.painted(Color(0.92, 0.92, 0.9), 0.5)
	var m_grill := Mats.surface("metal_escuro")
	var m_fac := Mats.surface(c.fac.get("parede", "reboco_creme"), 0)
	# Usa a área do equipamento e reserva a faixa de manutenção. Não
	# sorteia duas peças na mesma célula nem põe a casinha sobre o beiral.
	var taken: Array[Rect2] = []
	var pick := func(half: Vector2) -> Vector3:
		var start := rng.randi_range(0, inner.size() - 1)
		for i in inner.size():
			var cv: Vector2i = inner[(start + i) % inner.size()]
			var footprint := Rect2(Vector2(cv) - half, half * 2)
			var valid := true
			for box: Rect2 in taken:
				if box.intersects(footprint):
					valid = false
					break
			if not valid:
				continue
			if half.x >= 1.5:
				for side in [-2, 2]:
					for dz in range(-1, 2):
						if not set.has(cv + Vector2i(side, dz)):
							valid = false
				if not valid:
					continue
			taken.append(footprint)
			return p.cell_center(cv.x, cv.y) + Vector3(0, y, 0)
		return Vector3.INF
	if p.floors.size() >= 2:
		var pos: Vector3 = pick.call(Vector2(1.86, 1.48))
		if pos.is_finite():
			batch.box_at(pos + Vector3(0, 1.1, 0), Vector3(3.2, 2.2, 2.4), m_fac)
			batch.box_at(pos + Vector3(0, 2.25, 0), Vector3(3.4, 0.1, 2.6), Mats.surface("cimento_liso", 0))
			batch.box_at(pos + Vector3(0.9, 0.95, 1.21), Vector3(0.8, 1.9, 0.04), m_grill)
			for k in 5:
				batch.box_at(pos + Vector3(-0.85, 1.45 + k * 0.085, 1.21), Vector3(0.88, 0.045, 0.08), m_grill)
		var ap: Vector3 = pick.call(Vector2(0.5, 0.25))
		if ap.is_finite():
			batch.cyl(Transform3D(Basis.IDENTITY, ap), 0.025, 0.02, 2.6, m_grill, Color.WHITE, 6)
			for k in 4:
				batch.box_at(ap + Vector3(0, 1.6 + k * 0.25, 0), Vector3(0.9 - k * 0.15, 0.02, 0.02), m_grill)
	# Caixa de fibra com anéis de reforço, tampa e cano de abastecimento.
	var tanks := 1 if p.floors.size() >= 2 else rng.randi_range(1, 2)
	for k in tanks:
		var pos: Vector3 = pick.call(Vector2(1.03, 1.03))
		if not pos.is_finite():
			break
		batch.cyl(Transform3D(Basis.IDENTITY, pos), 0.62, 0.72, 0.95, m_tank, Color.WHITE, 20)
		batch.cyl(Transform3D(Basis.IDENTITY, pos + Vector3(0, 0.95, 0)), 0.76, 0.3, 0.18, m_tank, Color.WHITE, 20)
		for h: float in [0.18, 0.55, 0.92]:
			var r := 0.65 + h * 0.105
			batch.cyl(Transform3D(Basis.IDENTITY, pos + Vector3.UP * h), r, r, 0.04, m_tank, Color.WHITE, 20)
		var pipe := PackedVector3Array([pos + Vector3(0.85, 0.0, 0), pos + Vector3(0.85, 0.80, 0),
			pos + Vector3(0.81, 0.84, 0), pos + Vector3(0.66, 0.84, 0)])
		batch.tube(pipe, PackedFloat32Array([0.025, 0.025, 0.025, 0.025]), m_white, Color.WHITE, 6)
	# Condensadoras sobre sapatas com grade e cubo do ventilador.
	var acs := rng.randi_range(0, 3) if c.b.kind != "residencia" else rng.randi_range(0, 1)
	for k in acs:
		var pos: Vector3 = pick.call(Vector2(0.6, 0.6))
		if not pos.is_finite():
			break
		var yaw := rng.randi_range(0, 3) * PI * 0.5
		var bs := Basis(Vector3.UP, yaw)
		batch.rbox(Transform3D(bs, pos + Vector3(0, 0.38, 0)), Vector3(0.85, 0.62, 0.32), 0.028, m_white, Color.WHITE, 1)
		for side in [-1, 1]:
			batch.box_at(pos + bs * Vector3(side * 0.30, 0.035, 0), Vector3(0.075, 0.07, 0.38), m_grill, Color.WHITE, yaw)
		var fan := pos + bs * Vector3(-0.12, 0.38, 0.157)
		var axis := bs * Basis(Vector3.RIGHT, PI * 0.5)
		batch.cyl(Transform3D(axis, fan), 0.22, 0.22, 0.015, m_grill, Color.WHITE, 16)
		batch.cyl(Transform3D(axis, fan), 0.048, 0.048, 0.023, m_white, Color.WHITE, 10)
		for j in range(-3, 4):
			var dy := j * 0.059
			var length := 2.0 * sqrt(0.22 * 0.22 - dy * dy)
			batch.box_at(fan + bs * Vector3(0, dy, 0.021), Vector3(length, 0.012, 0.01), m_white, Color.WHITE, yaw)


static func _slab(batch: MeshBatch, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, top: Material, under: Material, th := 0.06) -> void:
	var n := (p1 - p0).cross(p3 - p0).normalized()
	if n.y < 0:
		n = -n
	batch.quad(p0 + n * th, p1 + n * th, p2 + n * th, p3 + n * th, n, top)
	batch.quad(p0, p1, p2, p3, -n, under)
	# bordas
	var pts := [p0, p1, p2, p3]
	for i in 4:
		var q0: Vector3 = pts[i]
		var q1: Vector3 = pts[(i + 1) % 4]
		var en := (q1 - q0).cross(n).normalized()
		var center := (p0 + p1 + p2 + p3) * 0.25
		if en.dot((q0 + q1) * 0.5 - center) < 0:
			en = -en
		batch.quad(q0, q1, q1 + n * th, q0 + n * th, en, under)


static func _gable_roof(batch: MeshBatch, a: Vector3, b: Vector3, y0: float, rh: float, along_x: bool, m_tile: Material, m_under: Material, m_wall: Material, eave: float) -> void:
	var ys := y0
	var yr := y0 + rh
	if along_x:
		var zm := (a.z + b.z) * 0.5
		_slab(batch, Vector3(a.x, ys, a.z), Vector3(b.x, ys, a.z), Vector3(b.x, yr, zm), Vector3(a.x, yr, zm), m_tile, m_under, 0.07)
		_slab(batch, Vector3(a.x, yr, zm), Vector3(b.x, yr, zm), Vector3(b.x, ys, b.z), Vector3(a.x, ys, b.z), m_tile, m_under, 0.07)
		for gx in [a.x + eave, b.x - eave]:
			var gi := Vector3(gx, ys, a.z + eave)
			var gj := Vector3(gx, ys, b.z - eave)
			var gk := Vector3(gx, yr - 0.02, zm)
			batch.quad(gi, gj, gk, gk, Vector3(signf(gx - (a.x + b.x) * 0.5), 0, 0), m_wall)
		# cumeeira
		batch.cyl(Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(a.x, yr + 0.07, zm)), 0.09, 0.09, b.x - a.x, m_tile, Color(0.85, 0.85, 0.85), 8, true)
	else:
		var xm := (a.x + b.x) * 0.5
		_slab(batch, Vector3(a.x, ys, a.z), Vector3(a.x, ys, b.z), Vector3(xm, yr, b.z), Vector3(xm, yr, a.z), m_tile, m_under, 0.07)
		_slab(batch, Vector3(xm, yr, a.z), Vector3(xm, yr, b.z), Vector3(b.x, ys, b.z), Vector3(b.x, ys, a.z), m_tile, m_under, 0.07)
		for zz in [a.z + eave, b.z - eave]:
			var gi := Vector3(a.x + eave, ys, zz)
			var gj := Vector3(b.x - eave, ys, zz)
			var gk := Vector3(xm, yr - 0.02, zz)
			batch.quad(gi, gj, gk, gk, Vector3(0, 0, signf(zz - (a.z + b.z) * 0.5)), m_wall)
		batch.cyl(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(xm, yr + 0.07, a.z)), 0.09, 0.09, b.z - a.z, m_tile, Color(0.85, 0.85, 0.85), 8, true)


static func _hip_roof(batch: MeshBatch, a: Vector3, b: Vector3, y0: float, rh: float, along_x: bool, m_tile: Material, m_under: Material) -> void:
	var yr := y0 + rh
	var c0 := Vector3(a.x, y0, a.z)
	var c1 := Vector3(b.x, y0, a.z)
	var c2 := Vector3(b.x, y0, b.z)
	var c3 := Vector3(a.x, y0, b.z)
	var r0: Vector3
	var r1: Vector3
	if along_x:
		var half := (b.z - a.z) * 0.5
		r0 = Vector3(a.x + half, yr, (a.z + b.z) * 0.5)
		r1 = Vector3(b.x - half, yr, (a.z + b.z) * 0.5)
		_slab(batch, c0, c1, r1, r0, m_tile, m_under)
		_slab(batch, r0, r1, c2, c3, m_tile, m_under)
		_slab(batch, c3, c0, r0, r0, m_tile, m_under)
		_slab(batch, c1, c2, r1, r1, m_tile, m_under)
	else:
		var half := (b.x - a.x) * 0.5
		r0 = Vector3((a.x + b.x) * 0.5, yr, a.z + half)
		r1 = Vector3((a.x + b.x) * 0.5, yr, b.z - half)
		_slab(batch, c3, c0, r0, r1, m_tile, m_under)
		_slab(batch, r0, c1, c2, r1, m_tile, m_under)
		_slab(batch, c0, c1, r0, r0, m_tile, m_under)
		_slab(batch, c2, c3, r1, r1, m_tile, m_under)


# ---------------------------------------------------------------- toldo, letreiro

static func _build_extras(c: Ctx) -> void:
	var p := c.plan
	if not c.b.has_meta("main_door_local"):
		return
	var center: Vector3 = c.b.get_meta("main_door_local")
	var out: Vector3 = c.b.get_meta("main_door_out")
	var axis: int = c.b.get_meta("main_door_axis")
	var along := Vector3.RIGHT if axis == 0 else Vector3.BACK
	var extra := Node3D.new()
	extra.name = "fachada_extra"
	c.b.floor_nodes[0].add_child(extra)
	var toldo: Array = c.fac.get("toldo", [])
	if toldo.size() >= 1:
		var batch := MeshBatch.new()
		var width: float = c.fac.get("toldo_largura", 4.0)
		var depth := 1.1
		var stripes := int(width / 0.45)
		var yaw := atan2(out.x, out.z)
		for i in stripes:
			var t := (i + 0.5) / stripes - 0.5
			var col := DB.col(toldo[i % toldo.size()])
			var pos := center + along * (t * width) + out * (T * 0.5 + depth * 0.5) + Vector3(0, 2.62, 0)
			var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, 0.32)
			batch.box(Transform3D(basis, pos), Vector3(width / stripes + 0.002, 0.03, depth), Mats.surface({"p": "tecido", "a": col.to_html(), "s": 2.0}, 0))
			# franja
			batch.box(Transform3D(Basis(Vector3.UP, yaw), pos + out * (depth * 0.47) + Vector3(0, -0.28, 0)), Vector3(width / stripes + 0.002, 0.18, 0.02), Mats.surface({"p": "tecido", "a": col.to_html(), "s": 2.0}, 0))
		var mi := MeshInstance3D.new()
		mi.mesh = batch.commit()
		extra.add_child(mi)
	var txt: String = c.b.lot.get("letreiro", c.fac.get("letreiro", ""))
	if txt != "":
		var plate := MeshBatch.new()
		var yaw := atan2(out.x, out.z)
		var w := clampf(txt.length() * 0.32 + 0.6, 1.6, 7.0)
		var pos := center + out * (T * 0.5 + 0.06) + Vector3(0, 2.62 + (0.55 if toldo.size() > 0 else 0.15), 0)
		if toldo.size() == 0:
			pos.y = 2.55
		plate.rbox(Transform3D(Basis(Vector3.UP, yaw), pos), Vector3(w, 0.5, 0.08), 0.03, Mats.surface(c.fac.get("letreiro_fundo", "#1d2a3a"), 0))
		var mi := MeshInstance3D.new()
		mi.mesh = plate.commit()
		extra.add_child(mi)
		var lbl := Label3D.new()
		lbl.text = txt
		lbl.font = load("res://assets/fonts/BarlowCondensed-Bold.ttf")
		lbl.font_size = 96
		lbl.pixel_size = 0.0034
		lbl.outline_size = 0
		lbl.modulate = DB.col(c.fac.get("letreiro_cor", "#ffe9c2"))
		lbl.shaded = false
		lbl.double_sided = false
		lbl.position = pos + out * 0.045
		lbl.rotation.y = yaw
		lbl.width = w * 280.0
		lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		extra.add_child(lbl)
		var glow := OmniLight3D.new()
		glow.position = pos + out * 0.5
		glow.light_color = DB.col(c.fac.get("letreiro_cor", "#ffe9c2"))
		glow.light_energy = 0.6
		glow.omni_range = 3.0
		glow.visible = false
		extra.add_child(glow)
		c.b.room_lights.append({"light": glow, "floor": 0, "unit": ""})


# ---------------------------------------------------------------- cômodos, unidades e móveis

static func _register_rooms_units(c: Ctx, index: WorldIndex) -> void:
	var p := c.plan
	var xf := c.b.world_xf()
	var default_unit := "casa" if c.b.kind == "residencia" else "publico"
	for fi in p.floors.size():
		for z in p.d:
			for x in p.w:
				if p.kind(fi, x, z) != Plan.ROOM:
					continue
				var ch := p.room(fi, x, z)
				if ch == "":
					continue
				var key := "%d:%s" % [fi, ch]
				var rd: Dictionary = c.room_defs.get(ch, {})
				if not c.b.rooms.has(key):
					c.b.rooms[key] = {"tipo": rd.get("tipo", "sala"), "unit": Building.unit_name(rd, fi, c.b.kind), "floor": fi, "cells": [], "externo": rd.get("externo", false)}
				c.b.rooms[key]["cells"].append(Vector2i(x, z))
	for key in c.b.rooms:
		var r: Dictionary = c.b.rooms[key]
		var sum := Vector3.ZERO
		for cv in r["cells"]:
			sum += p.cell_center(cv.x, cv.y)
		var center: Vector3 = sum / float(r["cells"].size())
		r["center"] = xf * (center + Vector3(0, p.floor_y(r["floor"]), 0))
		var u: String = r["unit"]
		if not c.b.units.has(u):
			c.b.units[u] = {"rooms": [], "beds": [], "doors": [], "household": -1, "floor": r["floor"]}
		c.b.units[u]["rooms"].append(key)
	for d in c.b.doors:
		if c.b.units.has(d.unit):
			c.b.units[d.unit]["doors"].append(d)


static func _anchor_rot(m: Dictionary) -> float:
	## Sem "rot", um móvel encostado olha para longe da parede.
	if m.has("rot"):
		return float(m["rot"])
	var e: String = m.get("encostar", "")
	if e.begins_with("N"):
		return 0.0
	if e.begins_with("S"):
		return 180.0
	if e.begins_with("W"):
		return 90.0
	if e.begins_with("E"):
		return 270.0
	return 0.0


static func _wall_offset(m: Dictionary, rot: float) -> Vector3:
	## "encostar": "N", "S", "E", "W" ou combinações ("NE"): calcula o deslocamento para o móvel
	## ficar colado na parede daquele lado da célula (paredes finas no meio da célula vizinha).
	var e: String = m.get("encostar", "")
	if e == "":
		return Vector3.ZERO
	var def: Dictionary = DB.objects.get(m.get("obj", ""), {})
	var tam: Array = def.get("tam", [0.5, 0.5, 0.5])
	var r := deg_to_rad(rot)
	var ex := absf(tam[0] * cos(r)) + absf(tam[1] * sin(r))
	var ez := absf(tam[0] * sin(r)) + absf(tam[1] * cos(r))
	var gap := 1.0 - T * 0.5   # do centro da célula até a face da parede vizinha
	var o := Vector3.ZERO
	if "N" in e:
		o.z = -(gap - ez * 0.5)
	if "S" in e:
		o.z = gap - ez * 0.5
	if "W" in e:
		o.x = -(gap - ex * 0.5)
	if "E" in e:
		o.x = gap - ex * 0.5
	return o


static func _furniture_placements(c: Ctx) -> Array:
	var p := c.plan
	var furn: Dictionary = c.def.get("mobilia", {})
	var xf := c.b.world_xf()
	var placements: Array = []
	var ai := 0
	for a in p.anchors:
		var m: Dictionary = furn[a["ch"]]
		var rot := _anchor_rot(m)
		var off := DB.v3(m.get("off", [0, 0])) + _wall_offset(m, rot)
		var local := p.cell_center(a["x"], a["z"]) + off + Vector3(0, p.floor_y(a["floor"]), 0)
		placements.append({"obj": m["obj"], "local": local, "rot": rot, "floor": a["floor"], "room": a["room"], "var": m.get("var", -1), "dono": m.get("dono", ""), "seq": ai})
		ai += 1
	for e in c.def.get("mobilia_extra", []):
		var fi: int = e.get("andar", 0)
		var at: Array = e.get("at", [0, 0])
		var local := Vector3(at[0] - p.w * 0.5, p.floor_y(fi), at[1] - p.d * 0.5)
		var cell := p.local_to_cell(local)
		var room := p.room(fi, cell.x, cell.y)
		if room.is_empty() and p.is_wallish(fi, cell.x, cell.y):
			# Pia ou geladeira encostada na parede pode ter o centro na
			# metade interna da célula. Vale a unidade que enxerga a peça.
			room = c.b.locate(xf * local).room
		local.y += float(e.get("y", 0.0))   # peça em cima de outro móvel (tampo da cômoda, pia...)
		placements.append({"obj": e["obj"], "local": local, "rot": float(e.get("rot", 0)), "floor": fi, "room": room, "var": e.get("var", -1), "dono": e.get("dono", ""), "seq": ai})
		ai += 1
	return placements


static func _place_furniture(c: Ctx, index: WorldIndex, from: int, to: int) -> void:
	var xf := c.b.world_xf()
	for i in range(from, to):
		var pl: Dictionary = c.placements[i]
		var def: Dictionary = DB.objects.get(pl["obj"], {})
		if def.is_empty():
			push_warning("%s: móvel desconhecido %s" % [c.def.get("id", "?"), pl["obj"]])
			continue
		var fi: int = pl["floor"]
		var yaw := deg_to_rad(pl["rot"])
		var vi: int = pl["var"]
		if vi < 0:
			vi = abs(hash("%d-%d-%s" % [c.b.bid, pl["seq"], pl["obj"]])) % 97
		var node := ObjectBuilder.instantiate(pl["obj"], vi)
		node.position = pl["local"]
		node.rotation.y = yaw
		var loose := PhysProp.is_loose(def)
		var prop: PhysProp = null
		if loose:
			# solto: vira corpo rígido (congelado até alguém esbarrar); sem colisão estática
			var lxf := Transform3D(Basis(Vector3.UP, yaw), pl["local"])
			prop = PhysProp.make(def, pl["obj"], node, lxf)
			c.b.floor_nodes[fi].add_child(prop)
		else:
			c.b.floor_nodes[fi].add_child(node)
		var size := DB.v3(def.get("tam", [0.5, 0.5, 0.5]))
		var tam: Array = def.get("tam", [0.5, 0.5, 0.5])
		size = Vector3(tam[0], tam[2] if tam.size() > 2 else 0.8, tam[1])
		if def.get("bloqueia", true) and not loose:
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = Vector3(max(size.x - 0.06, 0.05), max(size.y, 0.05), max(size.z - 0.06, 0.05))
			cs.shape = bs
			cs.transform = Transform3D(Basis(Vector3.UP, yaw), pl["local"] + Vector3(0, size.y * 0.5, 0))
			c.body.add_child(cs)
		if def.has("luz"):
			var ld: Dictionary = def["luz"]
			var l := OmniLight3D.new()
			l.position = DB.v3(ld.get("t", [0, 1.5, 0]))
			l.light_color = DB.col(ld.get("cor", "#ffd9a0"))
			l.light_energy = float(ld.get("energia", 1.0))
			l.omni_range = float(ld.get("alcance", 4.0))
			l.shadow_enabled = false
			l.visible = false
			node.add_child(l)
			c.b.room_lights.append({"light": l, "floor": fi, "unit": ""})
		var rd: Dictionary = c.room_defs.get(pl["room"], {})
		var unit: String = Building.unit_name(rd, fi, c.b.kind)
		var gxf := xf * Transform3D(Basis(Vector3.UP, yaw), pl["local"])
		var uid := index.add_object(pl["obj"], gxf, c.b, unit, pl["room"], fi, vi, node)
		if prop:
			prop.index = index
			prop.index_uid = uid
		c.b.object_uids.append(uid)
		if "cama" in def.get("tags", []) and c.b.units.has(unit):
			c.b.units[unit]["beds"].append(uid)
