class_name CityBuilder
extends RefCounted
## Monta uma cidade inteira a partir de data/cities/<id>.json: relevo e mar, ruas com faixas,
## sinalização e semáforos, quarteirões elevados com calçada e meio-fio, praças e quadras,
## prédios por lote, arborização, postes, pontos de ônibus e vagas de estacionamento.
## Devolve um CityBuilder.Result com tudo que o resto do jogo precisa consultar.

const CURB_H := 0.15
const MEDIAN_H := 0.2                  ## altura do canteiro central
const MEDIAN_CURB := 0.18              ## largura da guia em volta dele
const PAINT_Y := 0.006
const CROSS_W := 3.2      # largura da faixa de pedestres
const STOP_BACK := 4.4    # linha de retenção, antes do cruzamento

class Result:
	var def: Dictionary = {}
	var root: Node3D
	var net: RoadNet
	var terrain: Terrain
	var ocean: Ocean
	var index: WorldIndex
	var buildings: Array = []
	var quadras: Array = []          # [{id, rect: Rect2, def}]
	var lamps: Array = []            # posições das lâmpadas (Vector3)
	var parking: Array = []          # [{pos: Vector3, yaw: float, road: String}]
	var bus_stops: Array = []        # [{pos, yaw, name, line, uid, curb: Vector3}]
	var bus_lines: Array = []        # [{id, nome, cor, intervalo, path: Array[int], stops: Array}]
	var signal_heads: Array = []     # [{inter, axis, lens: MeshInstance3D}]
	var spawn := Vector3.ZERO
	var walk_rects: Array = []       # Rect2 por onde se anda (calçadas, quarteirões, praia)
	var crosswalks: Array = []       # Rect2 das faixas de pedestre
	var medians: Array[Rect2] = []       ## grama dos canteiros centrais, a MEDIAN_H do chão
	var hydrant_spots: Array = []    # Transform3D dos hidrantes da calçada (viram Breakable)
	var breakables: Array = []       # Breakable (vitrines, cercas, hidrantes)
	var ramp_points: Array = []      # Vector2 no meio-fio, na ponta de cada faixa de pedestre
	var curb_sides: Array = []       # StreetDressing.CurbSide: lados das quadras com rampas e trechos
	var street_items: Dictionary = {} # objeto -> [Transform3D] (postes, árvores, palmeiras da rua)
	var pole_lines: Array = []       # [[Transform3D]] postes de um lado de uma rua, em ordem (fiação)
	var occupied: Array = []         # Vector2 de coisas no chão da calçada (bocas de lobo, mobiliário)
	var humps: Array = []            # lombadas pintadas: {road, t}
	var nav_blocks: Array = []       # Rect2 sólidos para quem anda a pé (muros e edículas dos quintais)


static func build(def: Dictionary, parent: Node3D) -> Result:
	var t0 := Time.get_ticks_msec()
	var r := _begin(def, parent)
	var t1 := Time.get_ticks_msec()
	_build_surface(r, _prepare_surface(r))
	_build_coast(r)
	_build_forest(r)
	var t2 := Time.get_ticks_msec()
	_build_roads(r)
	_build_quadras(r)
	var t3 := Time.get_ticks_msec()
	_build_buildings(r)
	var t4 := Time.get_ticks_msec()
	for step in _finish_steps():
		step.call(r)
	_report(r, [t0, t1, t2, t3, t4])
	return r


## O mesmo que `build`, em partes: chama `pause` (uma corrotina, ex.: esperar um quadro) entre
## as etapas e entre um prédio e outro, para a tela de carregamento continuar desenhando.
static func build_staged(def: Dictionary, parent: Node3D, pause: Callable) -> Result:
	var t0 := Time.get_ticks_msec()
	var r := _begin(def, parent)
	var t1 := Time.get_ticks_msec()
	# Ler duas texturas por vez permite atualizar a tela de carregamento
	# sem disputar a fila de trabalho com a preparação do mapa estadual.
	var flats := _prepare_surface(r)
	await pause.call()
	var maps := Terrain.sand_maps()
	var loaded := {}
	for key: String in maps:
		loaded[key] = load(maps[key])
		if loaded.size() % 2 == 0:
			await pause.call()
	_build_surface(r, flats, loaded)
	await pause.call()
	_build_coast(r)
	await pause.call()
	_build_forest(r)
	await pause.call()
	var t2 := Time.get_ticks_msec()
	_build_roads(r)
	_build_quadras(r)
	await pause.call()
	var t3 := Time.get_ticks_msec()
	var holder := _buildings_holder(r)
	var generated := _generate_interiors(r)
	var li := -1
	for lot in r.def.get("lotes", []):
		li += 1
		_build_lot(r, holder, generated, li, lot)
		await pause.call()
	var t4 := Time.get_ticks_msec()
	for step in _finish_steps():
		step.call(r)
		await pause.call()
	_report(r, [t0, t1, t2, t3, t4])
	return r


## O que vem depois dos prédios (mobiliário, quintais, ônibus, vagas, sinais, faixas), na ordem.
static func _finish_steps() -> Array[Callable]:
	return [
		_build_street_furniture, _build_props, BackyardFill.build, StreetDressing.build, _build_bus,
		_build_parking, _build_signals, RoadMarking.build, StreetProps.build,
	]


static func _begin(def: Dictionary, parent: Node3D) -> Result:
	var r := Result.new()
	r.def = def
	r.root = Node3D.new()
	r.root.name = "cidade_" + str(def.get("id", "?"))
	parent.add_child(r.root)
	r.index = WorldIndex.new()
	r.net = RoadNet.new()
	r.net.build(def)
	for q in def.get("quadras", []):
		var rr: Array = q["ret"]
		r.quadras.append({"id": q["id"], "rect": Rect2(rr[0], rr[1], rr[2] - rr[0], rr[3] - rr[1]), "def": q})
	var sp: Array = def.get("spawn_jogador", [0, 0])
	r.spawn = Vector3(sp[0], CURB_H, sp[1])
	return r


static func _report(r: Result, t: Array) -> void:
	print("cidade %s: rede %d ms, relevo %d ms, ruas %d ms, prédios %d ms, resto %d ms — %d prédios, %d objetos, %d arestas" % [
		r.def.get("id", "?"), t[1] - t[0], t[2] - t[1], t[3] - t[2], t[4] - t[3], Time.get_ticks_msec() - t[4],
		r.buildings.size(), r.index.objects.size(), r.net.edges.size()])


# ------------------------------------------------------------------ relevo e mar

static func _prepare_surface(r: Result) -> Array:
	var flats: Array = []
	for rd: RoadNet.Road in r.net.roads.values():
		flats.append(r.net.road_rect(rd))
	for q in r.quadras:
		flats.append(q["rect"])
	r.terrain = Terrain.new()
	r.terrain.setup(r.def.get("relevo", {}), flats)
	return flats


static func _build_surface(r: Result, flats: Array, sand: Dictionary = {}) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "relevo"
	mi.mesh = r.terrain.build_mesh(flats, sand)
	r.root.add_child(mi)
	var body := StaticBody3D.new()
	body.name = "relevo_colisao"
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_child(r.terrain.build_collision())
	r.root.add_child(body)


static func _build_coast(r: Result) -> void:
	# mar com física (ondas, quebra, maré, correntes, empuxo): scripts/world/ocean.gd
	r.ocean = Ocean.build(r.terrain, r.root, r.def)


static func _build_forest(r: Result) -> void:
	# mata nos morros (MultiMesh)
	var pts := r.terrain.forest_points(int(DB.cfg("semente", 2026)), 0.012)
	var kinds := ["arvore_copa", "arvore_ipe", "arvore_copa", "palmeira"]
	var groups := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for p: Vector3 in pts:
		var k: String = kinds[rng.randi() % kinds.size()]
		if not groups.has(k):
			groups[k] = []
		groups[k].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.85, 1.35)), p - Vector3(0, 0.1, 0)))
	for k in groups:
		_blocks(r.root, "mata_" + k, k, 0, groups[k], 60.0, 85.0)


## Árvores e mobiliário em blocos: perto da câmera a malha inteira; de longe e na sombra, a
## simples. As duas ocupam as mesmas posições.
static func _blocks(parent: Node3D, nm: String, id: String, vi: int, xfs: Array, block: float, near: float) -> void:
	var blocks := {}
	for xf: Transform3D in xfs:
		var key := Vector2i((Vector2(xf.origin.x, xf.origin.z) / block).floor())
		if not blocks.has(key):
			blocks[key] = []
		blocks[key].append(xf)
	for key: Vector2i in blocks:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = ObjectBuilder.mesh_for(id, vi, true)
		mm.instance_count = (blocks[key] as Array).size()
		var places := CostaVerde._pack(blocks[key])
		mm.buffer = places
		var far := MultiMeshInstance3D.new()
		far.name = "%s_%d_%d" % [nm, key.x, key.y]
		far.multimesh = mm
		parent.add_child(far)
		CostaVerde._plants_near(parent, far, ObjectBuilder.mesh_for(id, vi), near, places)


static func _multimesh(parent: Node3D, nm: String, mesh: Mesh, xfs: Array, shadows := true) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = nm
	mmi.multimesh = mm
	if not shadows:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	return mmi


# ------------------------------------------------------------------ ruas

static func _segments(net: RoadNet, rd: RoadNet.Road) -> Array:
	## Trechos [t0, t1] da rua fora dos cruzamentos, com os cruzamentos das pontas.
	var out: Array = []
	var length := rd.a.distance_to(rd.b)
	var t := 0.0
	var prev := -1
	for ii in rd.inters:
		var it: RoadNet.Inter = net.inters[ii]
		var tc := rd.t_of(it.pos)
		var hh := it.half.x if rd.axis == 0 else it.half.y
		if tc - hh - t > 0.05:
			out.append({"t0": t, "t1": tc - hh, "i0": prev, "i1": ii})
		t = tc + hh
		prev = ii
	if length - t > 0.05:
		out.append({"t0": t, "t1": length, "i0": prev, "i1": -1})
	return out


static func _rect_quad(b: MeshBatch, rect: Rect2, y: float, mat: Material, col := Color.WHITE) -> void:
	var a := Vector3(rect.position.x, y, rect.position.y)
	var c := Vector3(rect.end.x, y, rect.end.y)
	b.quad(a, Vector3(c.x, y, a.z), c, Vector3(a.x, y, c.z), Vector3.UP, mat, col)


static func _build_roads(r: Result) -> void:
	var net := r.net
	var asph := MeshBatch.new()
	var paint := MeshBatch.new()
	var road_surf := RoadSurface.new()
	var c_white := Color(0.93, 0.93, 0.89)
	var c_yellow := Color(0.96, 0.74, 0.13)
	var m_curb := Mats.surface("meio_fio")
	var m_grass := Mats.surface("grama_aparada")
	var body := StaticBody3D.new()
	body.name = "ruas_colisao"
	body.collision_layer = 1
	body.collision_mask = 0
	r.root.add_child(body)
	for rd: RoadNet.Road in net.roads.values():
		var d := rd.dir()
		var right := Vector2(-d.y, d.x)
		var segs := _segments(net, rd)
		# tinta gasta conforme a idade do asfalto (avenida recapeada tem faixa mais viva)
		var wear := 0.12 + 0.42 * RoadSurface.road_age(rd)
		var m_white := RoadSurface.paint_mat(c_white, wear)
		var m_yellow := RoadSurface.paint_mat(c_yellow, wear * 0.8)
		var m_zebra := RoadSurface.paint_mat(c_white, minf(wear + 0.1, 0.62))
		for sg in segs:
			var t0: float = sg["t0"]
			var t1: float = sg["t1"]
			var p0 := rd.a + d * t0
			var p1 := rd.a + d * t1
			var rect := Rect2(p0 - right * rd.half, Vector2.ZERO).expand(p0 + right * rd.half).expand(p1 - right * rd.half).expand(p1 + right * rd.half)
			road_surf.segment(rd, t0, t1)
			_box_collider(body, rect, -0.3, 0.0)
			# linhas de faixa
			var len_s := t1 - t0
			var near0: float = CROSS_W + 1.4 if int(sg["i0"]) >= 0 else 0.0
			var near1: float = CROSS_W + 1.4 if int(sg["i1"]) >= 0 else 0.0
			var la := t0 + near0
			var lb := t1 - near1
			if lb - la > 1.0:
				# centro
				if rd.fwd > 0 and rd.back > 0 and rd.median <= 0.0:
					for s: float in [-0.09, 0.09]:
						_line_strip(paint, rd, la, lb, s, 0.1, m_yellow, 0.0, 0.0)
				# entre faixas do mesmo sentido (tracejado)
				for direction: int in [1, -1]:
					var n := rd.fwd if direction > 0 else rd.back
					for li in range(1, n):
						var off := (rd.lane_offset(direction, li) - rd.lw * 0.5) * direction
						_line_strip(paint, rd, la, lb, off, 0.11, m_white, 3.0, 6.0)
					if n > 0:
						# bordo da pista (separa do estacionamento)
						var outer := (rd.lane_offset(direction, n - 1) + rd.lw * 0.5) * direction
						if rd.park > 0.0:
							_line_strip(paint, rd, la, lb, outer, 0.1, m_white, 1.0, 1.5)
						# bordo interno junto do canteiro
						if rd.median > 0.0:
							var inner := (rd.lane_offset(direction, 0) - rd.lw * 0.5) * direction
							_line_strip(paint, rd, la, lb, inner - 0.25 * direction, 0.1, m_yellow, 0.0, 0.0)
			# canteiro central
			if rd.median > 0.0 and len_s > 2.0:
				var ma := t0 + (CROSS_W + 1.6 if int(sg["i0"]) >= 0 else 0.0)
				var mb := t1 - (CROSS_W + 1.6 if int(sg["i1"]) >= 0 else 0.0)
				if mb - ma > 2.0:
					var c0 := rd.a + d * ma
					var c1 := rd.a + d * mb
					var hw := rd.median * 0.5
					var mrect := Rect2(c0 - right * hw, Vector2.ZERO).expand(c1 + right * hw).expand(c0 + right * hw).expand(c1 - right * hw)
					_raised(asph, mrect, MEDIAN_H, m_curb, m_grass, MEDIAN_CURB)
					_box_collider(body, mrect, 0.0, MEDIAN_H)
					r.medians.append(mrect.grow(-MEDIAN_CURB))
			# faixas de pedestres e linhas de retenção nas pontas com cruzamento
			for end_i in 2:
				var ii: int = sg["i0"] if end_i == 0 else sg["i1"]
				if ii < 0:
					continue
				var t_edge := t0 if end_i == 0 else t1
				var sgn := 1.0 if end_i == 0 else -1.0
				_zebra(paint, rd, t_edge + sgn * 0.6, t_edge + sgn * (0.6 + CROSS_W), m_zebra)
				var za := _road_pt(rd, t_edge + sgn * 0.6, -rd.half - 0.5)
				var zb := _road_pt(rd, t_edge + sgn * (0.6 + CROSS_W), rd.half + 0.5)
				r.crosswalks.append(Rect2(za, Vector2.ZERO).expand(zb))
				# rampas rebaixadas nas duas pontas da faixa (montadas pelo StreetDressing)
				var tcw := t_edge + sgn * (0.6 + CROSS_W * 0.5)
				for ramp_side: float in [-1.0, 1.0]:
					r.ramp_points.append(_road_pt(rd, tcw, rd.half * ramp_side))
				# retenção: só nas faixas que chegam ao cruzamento
				var direction := -1 if end_i == 0 else 1
				var n := rd.fwd if direction > 0 else rd.back
				if n > 0:
					var o0 := rd.lane_offset(direction, 0) - rd.lw * 0.5
					var o1 := rd.lane_offset(direction, n - 1) + rd.lw * 0.5
					var ts := t_edge + sgn * (0.6 + CROSS_W + 0.6)
					_paint_rect(paint, rd, ts - 0.2, ts + 0.2, o0 * direction, o1 * direction, m_white)
	# cruzamentos
	for it: RoadNet.Inter in net.inters:
		var age := 0.0
		for rid in it.roads:
			age = maxf(age, RoadSurface.road_age(net.roads[rid]))
		road_surf.junction(it.rect(), age)
		_box_collider(body, it.rect(), -0.3, 0.0)
	var rs := MeshInstance3D.new()
	rs.name = "asfalto"
	rs.mesh = road_surf.commit()
	r.root.add_child(rs)
	var mi := MeshInstance3D.new()
	mi.name = "canteiros"
	mi.mesh = asph.commit()
	r.root.add_child(mi)
	var pm := MeshInstance3D.new()
	pm.name = "sinalizacao_horizontal"
	pm.mesh = paint.commit()
	pm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.root.add_child(pm)


static func _road_pt(rd: RoadNet.Road, t: float, lateral: float) -> Vector2:
	var d := rd.dir()
	return rd.a + d * t + Vector2(-d.y, d.x) * lateral


static func _paint_rect(b: MeshBatch, rd: RoadNet.Road, ta: float, tb: float, la: float, lb: float, mat: Material) -> void:
	var p := [_road_pt(rd, ta, la), _road_pt(rd, tb, la), _road_pt(rd, tb, lb), _road_pt(rd, ta, lb)]
	var rect := Rect2(p[0], Vector2.ZERO)
	for q: Vector2 in p:
		rect = rect.expand(q)
	_rect_quad(b, rect, PAINT_Y, mat)


static func _line_strip(b: MeshBatch, rd: RoadNet.Road, ta: float, tb: float, lateral: float, width: float, mat: Material, dash: float, gap: float) -> void:
	if dash <= 0.0:
		_paint_rect(b, rd, ta, tb, lateral - width * 0.5, lateral + width * 0.5, mat)
		return
	var t := ta
	while t < tb:
		var e := minf(t + dash, tb)
		_paint_rect(b, rd, t, e, lateral - width * 0.5, lateral + width * 0.5, mat)
		t += dash + gap


static func _zebra(b: MeshBatch, rd: RoadNet.Road, ta: float, tb: float, mat: Material) -> void:
	var lo := -rd.half + 0.3
	var hi := rd.half - 0.3
	var w := 0.5
	var x := lo
	while x + w <= hi:
		_paint_rect(b, rd, minf(ta, tb), maxf(ta, tb), x, x + w, mat)
		x += 1.0


static func _box_collider(body: StaticBody3D, rect: Rect2, y0: float, y1: float) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(rect.size.x, y1 - y0, rect.size.y)
	cs.shape = bs
	cs.position = Vector3(rect.get_center().x, (y0 + y1) * 0.5, rect.get_center().y)
	body.add_child(cs)


static func _raised(b: MeshBatch, rect: Rect2, h: float, m_side: Material, m_top: Material, curb_w := 0.15) -> void:
	## Bloco elevado com meio-fio arredondado na borda e topo de outro material.
	var x0 := rect.position.x
	var z0 := rect.position.y
	var x1 := rect.end.x
	var z1 := rect.end.y
	# laterais
	b.quad(Vector3(x0, 0, z1), Vector3(x1, 0, z1), Vector3(x1, h, z1), Vector3(x0, h, z1), Vector3.BACK, m_side)
	b.quad(Vector3(x1, 0, z0), Vector3(x0, 0, z0), Vector3(x0, h, z0), Vector3(x1, h, z0), Vector3.FORWARD, m_side)
	b.quad(Vector3(x1, 0, z1), Vector3(x1, 0, z0), Vector3(x1, h, z0), Vector3(x1, h, z1), Vector3.RIGHT, m_side)
	b.quad(Vector3(x0, 0, z0), Vector3(x0, 0, z1), Vector3(x0, h, z1), Vector3(x0, h, z0), Vector3.LEFT, m_side)
	# moldura do meio-fio no topo
	var cw := curb_w
	_rect_quad(b, Rect2(x0, z0, x1 - x0, cw), h, m_side)
	_rect_quad(b, Rect2(x0, z1 - cw, x1 - x0, cw), h, m_side)
	_rect_quad(b, Rect2(x0, z0 + cw, cw, z1 - z0 - 2 * cw), h, m_side)
	_rect_quad(b, Rect2(x1 - cw, z0 + cw, cw, z1 - z0 - 2 * cw), h, m_side)
	_rect_quad(b, Rect2(x0 + cw, z0 + cw, x1 - x0 - 2 * cw, z1 - z0 - 2 * cw), h - 0.005, m_top)


# ------------------------------------------------------------------ quarteirões

static func _build_quadras(r: Result) -> void:
	## Miolo, praças e quadras de esporte. Meio-fio, calçadas por lote e rampas ficam com o
	## StreetDressing (depois dos prédios); aqui só se prepara onde vão as rampas, para a
	## colisão do bloco já sair com o vão delas.
	StreetDressing.prepare(r)
	var b := MeshBatch.new()
	var m_curb := Mats.surface("meio_fio")
	var body := StaticBody3D.new()
	body.name = "quadras_colisao"
	body.collision_layer = 1
	body.collision_mask = 0
	r.root.add_child(body)
	for qi in r.quadras.size():
		var q: Dictionary = r.quadras[qi]
		var rect: Rect2 = q["rect"]
		var qd: Dictionary = q["def"]
		var c: Dictionary = qd.get("calcada", {})
		var cn := float(c.get("N", 0))
		var cs := float(c.get("S", 0))
		var ce := float(c.get("E", 0))
		var cw := float(c.get("W", 0))
		var x0 := rect.position.x
		var z0 := rect.position.y
		var x1 := rect.end.x
		var z1 := rect.end.y
		var h := CURB_H
		var k := 0.15
		var ix0 := x0 + maxf(cw, k)
		var iz0 := z0 + maxf(cn, k)
		var ix1 := x1 - maxf(ce, k)
		var iz1 := z1 - maxf(cs, k)
		# miolo
		var miolo: String = qd.get("miolo", "")
		if miolo != "" and ix1 > ix0 and iz1 > iz0:
			_rect_quad(b, Rect2(ix0, iz0, ix1 - ix0, iz1 - iz0), h - 0.004, Mats.surface(miolo))
			# faixa de transição (guia de jardim) entre calçada e miolo
			for e in [[ix0, iz0, ix1 - ix0, 0.08], [ix0, iz1 - 0.08, ix1 - ix0, 0.08], [ix0, iz0, 0.08, iz1 - iz0], [ix1 - 0.08, iz0, 0.08, iz1 - iz0]]:
				b.box_at(Vector3(e[0] + e[2] * 0.5, h + 0.02, e[1] + e[3] * 0.5), Vector3(e[2], 0.05, e[3]), m_curb)
		# caminhos de praça e quadras de esporte
		var m_path := Mats.surface(qd.get("piso_caminho", "pedra_portuguesa"))
		for pth in qd.get("caminhos", []):
			_rect_quad(b, Rect2(pth[0], pth[1], pth[2] - pth[0], pth[3] - pth[1]), h + 0.002, m_path)
		for qe in qd.get("quadras_esporte", []):
			var rr: Array = qe["ret"]
			var court := Rect2(rr[0], rr[1], rr[2] - rr[0], rr[3] - rr[1])
			_rect_quad(b, court.grow(1.0), h + 0.003, Mats.surface("cimento_liso"))
			_rect_quad(b, court, h + 0.004, Mats.surface(qe.get("piso", "quadra_cimento")))
			_court_lines(b, court, h + 0.006)
		StreetDressing.quadra_collision(r, body, qi)
		r.walk_rects.append(rect)
	var mi := MeshInstance3D.new()
	mi.name = "quarteiroes"
	mi.mesh = b.commit()
	r.root.add_child(mi)


static func _court_lines(b: MeshBatch, c: Rect2, y: float) -> void:
	var m := Mats.surface("tinta_faixa_branca")
	var w := 0.08
	var lines := [
		Rect2(c.position.x, c.position.y, c.size.x, w), Rect2(c.position.x, c.end.y - w, c.size.x, w),
		Rect2(c.position.x, c.position.y, w, c.size.y), Rect2(c.end.x - w, c.position.y, w, c.size.y),
	]
	if c.size.y > c.size.x:
		lines.append(Rect2(c.position.x, c.get_center().y - w * 0.5, c.size.x, w))
	else:
		lines.append(Rect2(c.get_center().x - w * 0.5, c.position.y, w, c.size.y))
	for l: Rect2 in lines:
		_rect_quad(b, l, y, m)
	# círculo central
	var cc := c.get_center()
	var rad := minf(c.size.x, c.size.y) * 0.15
	for i in 32:
		var a0 := TAU * i / 32.0
		var a1 := TAU * (i + 1) / 32.0
		var p0 := cc + Vector2(cos(a0), sin(a0)) * rad
		var p1 := cc + Vector2(cos(a1), sin(a1)) * rad
		var mid := (p0 + p1) * 0.5
		b.box_at(Vector3(mid.x, y, mid.y), Vector3(p0.distance_to(p1) + 0.02, 0.002, w), m, Color.WHITE, -atan2(p1.y - p0.y, p1.x - p0.x))


# ------------------------------------------------------------------ prédios

static func _build_buildings(r: Result) -> void:
	var holder := _buildings_holder(r)
	var generated := _generate_interiors(r)
	var li := -1
	for lot in r.def.get("lotes", []):
		li += 1
		_build_lot(r, holder, generated, li, lot)


static func _buildings_holder(r: Result) -> Node3D:
	var holder := Node3D.new()
	holder.name = "predios"
	r.root.add_child(holder)
	return holder


static func _build_lot(r: Result, holder: Node3D, generated: Dictionary, li: int, lot: Dictionary) -> void:
	var bdef: Dictionary = generated.get(li, DB.buildings.get(lot["predio"], {}))
	if bdef.is_empty():
		push_warning("lote com prédio desconhecido: " + str(lot["predio"]))
		return
	var bid := r.index.buildings.size()
	var ground := func(x: float, z: float) -> float:
		for block: Dictionary in r.quadras:
			if (block.rect as Rect2).has_point(Vector2(x, z)):
				return CURB_H
		return r.terrain.height(x, z)
	var b := BuildingBuilder.build(bdef, lot, bid, r.index, ground)
	holder.add_child(b)
	r.index.buildings.append(b)
	r.buildings.append(b)


static func _generate_interiors(r: Result) -> Dictionary:
	## Lotes cujo prédio-modelo tem "gerar" ganham planta e interior únicos (cap. 45): mesmo
	## tamanho, andares e fachada do modelo, semente própria (cidade + lote). As plantas saem em
	## paralelo, uma por núcleo, porque mobiliar uma casa inteira leva ~0,1 s.
	var specs: Array = []
	var lis: Array = []
	var spawn: Array = r.def.get("spawn_jogador", [0, 0])
	var best_apt := -1
	var best_d := INF
	var li := -1
	for lot in r.def.get("lotes", []):
		li += 1
		var base: Dictionary = DB.buildings.get(lot["predio"], {})
		var gen: Dictionary = base.get("gerar", {})
		if gen.is_empty() or lot.get("planta_fixa", false):
			continue
		var floors: Array = base.get("andares", [[]])
		var rows: Array = floors[0]
		var seed := absi(hash("%s:%d:%s" % [r.def.get("id", "?"), li, lot["predio"]])) % 2147483000 + 1
		var classes: Array = gen.get("classes", ["C"])
		var spec := {"semente": seed, "w": String(rows[0]).length(), "d": rows.size(), "andares": floors.size(),
			"uso": gen.get("uso", "casa"), "classe": lot.get("classe", classes[seed % classes.size()]),
			"clima": r.def.get("clima", "quente"), "regiao": r.def.get("regiao", "litoral"),
			"fachada": base.get("fachada", {}), "id": "%s_%d" % [lot["predio"], li], "nome": lot.get("nome", base.get("nome", ""))}
		# A fatia usa os mesmos acabamentos do bairro do mapa aberto.
		if r.def.has("perfil"):
			spec["perfil"] = r.def["perfil"]
			spec["cidade"] = r.def["nome"]
			spec["bairro"] = lot.get("bairro", r.def.get("bairro", ""))
			spec["estilo"] = lot.get("estilo", r.def.get("estilo", ""))
		if spec["uso"] == "apartamentos":
			var pos: Array = lot.get("pos", [0, 0])
			var dd := Vector2(float(pos[0]), float(pos[1])).distance_to(Vector2(float(spawn[0]), float(spawn[1])))
			if dd < best_d:
				best_d = dd
				best_apt = specs.size()
		specs.append(spec)
		lis.append(li)
	if specs.is_empty():
		return {}
	# o jogador mora sozinho no 101 do prédio mais perto de onde começa (SimWorld escolhe o mesmo)
	if best_apt >= 0:
		specs[best_apt]["unidade_jogador"] = "101"
	var t0 := Time.get_ticks_msec()
	Furnisher.prepare()
	var results: Array = []
	var fresh := 0
	for i in specs.size():
		var d: Dictionary = InteriorGen.cached(specs[i])
		if d.is_empty():
			d = InteriorGen.generate(specs[i])
			InteriorGen.store(specs[i], d)
			fresh += 1
		results.append(d)
	var out := {}
	for i in specs.size():
		if results[i] is Dictionary and not (results[i] as Dictionary).is_empty():
			out[lis[i]] = results[i]
	print("interiores: %d prédios com planta própria, %d gerados agora (%d ms)" % [out.size(), fresh, Time.get_ticks_msec() - t0])
	return out


# ------------------------------------------------------------------ arborização, postes e mobiliário

static func _sidewalk_line(r: Result, rd: RoadNet.Road, side: float) -> float:
	## Distância lateral (do eixo da rua) da linha onde ficam árvores e postes (perto do meio-fio).
	return (rd.half + 0.75) * side


static func _blocked_point(r: Result, p: Vector2, radius: float) -> bool:
	for it: RoadNet.Inter in r.net.inters:
		if it.rect().grow(CROSS_W + 2.0).has_point(p):
			return true
	for b: Building in r.buildings:
		var ent := b.entrance_world
		if Vector2(ent.x, ent.z).distance_to(p) < radius + 1.2:
			return true
	return false


static func _inside_any_quadra(r: Result, p: Vector2) -> bool:
	for q in r.quadras:
		if (q["rect"] as Rect2).has_point(p):
			return true
	return false


static func _build_street_furniture(r: Result) -> void:
	var arb: Dictionary = r.def.get("arborizacao", {})
	var tree_every := float(arb.get("arvore_cada", 18.0))
	var lamp_every := float(arb.get("poste_cada", 26.0))
	var palm_every := float(arb.get("palmeira_canteiro_cada", 14.0))
	var coco_every := float(arb.get("coqueiro_calcadao_cada", 16.0))
	var mob: Dictionary = DB.street.get("mobiliario", {})
	var pole_id := str(mob.get("poste", "poste_luz"))
	var trafo_every := int(mob.get("poste_trafo_cada", 0))
	var bin_every := int(mob.get("poste_lixeira_cada", 0))
	var poles: Array = []
	var pole_i := 0
	var groups := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var body := StaticBody3D.new()
	body.name = "postes_arvores_colisao"
	body.collision_layer = 1
	body.collision_mask = 0
	r.root.add_child(body)
	var add := func(obj: String, p: Vector3, yaw: float, radius: float) -> void:
		if not groups.has(obj):
			groups[obj] = []
		groups[obj].append(Transform3D(Basis(Vector3.UP, yaw), p))
		if radius > 0.0:
			var cs := CollisionShape3D.new()
			var cy := CylinderShape3D.new()
			cy.radius = radius
			cy.height = 3.0
			cs.shape = cy
			cs.position = p + Vector3(0, 1.5, 0)
			body.add_child(cs)
	for rd: RoadNet.Road in r.net.roads.values():
		var d := rd.dir()
		var length := rd.a.distance_to(rd.b)
		for side: float in [-1.0, 1.0]:
			var lat := _sidewalk_line(r, rd, side)
			# postes: braço apontando para a rua
			var t := 6.0 + (lamp_every * 0.5 if side > 0 else 0.0)
			var line: Array = []
			while t < length - 4.0:
				var p := _road_pt(rd, t, lat)
				if _inside_any_quadra(r, p) and not _blocked_point(r, p, 1.0):
					var to_road := -Vector2(-d.y, d.x) * side
					var yaw := atan2(to_road.x, to_road.y)
					# poste de concreto: um a cada tantos leva transformador, outro a lixeira laranja
					var obj := pole_id
					if trafo_every > 0 and pole_i % trafo_every == 2:
						obj = pole_id + "_trafo"
					elif bin_every > 0 and pole_i % bin_every == 1:
						obj = pole_id + "_lixeira"
					if not DB.objects.has(obj):
						obj = pole_id
					pole_i += 1
					var pxf := Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, CURB_H, p.y))
					add.call(obj, pxf.origin, yaw, 0.18)
					poles.append(pxf)
					line.append(pxf)
					var lr: Array = DB.objects.get(obj, {}).get("luz_rua", {}).get("t", [0, 6.8, 1.5])
					r.lamps.append(pxf * DB.v3(lr))
				t += lamp_every
			if line.size() > 1:
				r.pole_lines.append(line)
			# árvores (não na calçada da praia, onde vão coqueiros)
			var piso_sul: String = rd.def.get("piso_calcada_sul", "")
			var is_beach_side := piso_sul != "" and side > 0.0 and rd.axis == 0
			if is_beach_side:
				t = 5.0
				while t < length - 4.0:
					var p := _road_pt(rd, t, rd.half + 2.2)
					add.call("coqueiro", Vector3(p.x, CURB_H, p.y), rng.randf() * TAU, 0.25)
					t += coco_every
				continue
			if rd.sidewalk < 2.9:
				continue
			# hidrantes perto do meio-fio, longe dos postes e das entradas
			t = 22.0 + (20.0 if side > 0 else 0.0)
			while t < length - 6.0:
				var p := _road_pt(rd, t, lat + side * 0.35)
				if _inside_any_quadra(r, p) and not _blocked_point(r, p, 2.0) and _far_from(poles, p, 3.0):
					r.hydrant_spots.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(p.x, CURB_H, p.y)))
				t += 70.0
			t = 10.0 + rng.randf() * 4.0
			while t < length - 4.0:
				var p := _road_pt(rd, t, lat)
				if _inside_any_quadra(r, p) and not _blocked_point(r, p, 2.5) and _far_from(poles, p, 4.0) and _far_from(r.hydrant_spots, p, 2.0):
					var kind := "arvore_ipe" if rng.randf() < 0.25 else "arvore_copa"
					add.call(kind, Vector3(p.x, CURB_H, p.y), rng.randf() * TAU, 0.3)
				t += tree_every * rng.randf_range(0.85, 1.2)
		# palmeiras no canteiro central
		if rd.median > 0.0:
			for sg in _segments(r.net, rd):
				var t := float(sg["t0"]) + CROSS_W + 4.0
				while t < float(sg["t1"]) - CROSS_W - 3.0:
					var p := _road_pt(rd, t, 0.0)
					add.call("palmeira", Vector3(p.x, 0.2, p.y), rng.randf() * TAU, 0.25)
					# touceiras entre uma palmeira e outra
					var plant := str(mob.get("canteiro_planta", ""))
					if plant != "" and DB.objects.has(plant):
						for k in 3:
							var tk := t + palm_every * (0.3 + 0.2 * k)
							if tk < float(sg["t1"]) - CROSS_W - 3.0:
								var pk := _road_pt(rd, tk, (rd.median * 0.5 - 0.55) * (1.0 if k % 2 == 0 else -1.0))
								add.call(plant, Vector3(pk.x, 0.2, pk.y), rng.randf() * TAU, 0.0)
					t += palm_every
	r.street_items = groups
	for obj in groups:
		var tree: bool = DB.objects[obj]["partes"].any(func(p: Dictionary) -> bool: return p.get("f", "") in ["copa", "palma"])
		_blocks(r.root, "rua_" + obj, obj, 0, groups[obj], 60.0 if tree else 120.0, 85.0 if tree else 125.0)
	# lâmpadas acesas à noite (o brilho; a luz de verdade vem do StreetLights)
	var bulbs: Array = []
	for p: Vector3 in r.lamps:
		bulbs.append(Transform3D(Basis.IDENTITY, p))
	if bulbs.size() > 0:
		var sm := SphereMesh.new()
		sm.radius = 0.22
		sm.height = 0.3
		sm.radial_segments = 10
		sm.rings = 5
		sm.material = Mats.emissive(Color(1.0, 0.86, 0.62), 0.0)
		var mmi := _multimesh(r.root, "lampadas", sm, bulbs, false)
		mmi.set_meta("night_emissive", true)


static func _far_from(xfs: Array, p: Vector2, dist: float) -> bool:
	for xf: Transform3D in xfs:
		if Vector2(xf.origin.x, xf.origin.z).distance_to(p) < dist:
			return false
	return true


static func _build_props(r: Result) -> void:
	var holder := Node3D.new()
	holder.name = "objetos"
	r.root.add_child(holder)
	var body := StaticBody3D.new()
	body.name = "objetos_colisao"
	body.collision_layer = 1
	body.collision_mask = 0
	holder.add_child(body)
	for p in r.def.get("objetos", []):
		var obj: String = p["obj"]
		var def: Dictionary = DB.objects.get(obj, {})
		if def.is_empty():
			push_warning("objeto desconhecido na cidade: " + obj)
			continue
		var at: Array = p["at"]
		var y := ground_y(r, Vector2(at[0], at[1]))
		var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(float(p.get("rot", 0)))), Vector3(at[0], y, at[1]))
		var vi: int = int(p.get("cor", abs(hash("%s%s" % [obj, at])) % 97))
		var node := ObjectBuilder.instantiate(obj, vi)
		node.transform = xf
		if Breakable.is_breakable(def):
			var bk := Breakable.make(def, obj, node, xf)
			holder.add_child(bk)
			r.breakables.append(bk)
			continue
		var loose := PhysProp.is_loose(def)
		var prop: PhysProp = null
		if loose:
			prop = PhysProp.make(def, obj, node, xf)
			holder.add_child(prop)
		else:
			holder.add_child(node)
		if def.get("bloqueia", true) and not loose:
			var tam: Array = def.get("tam", [0.5, 0.5, 0.5])
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			var hgt := float(tam[2]) if tam.size() > 2 else 1.0
			if obj in ["farol"]:
				bs.size = Vector3(float(tam[0]) * 0.6, hgt, float(tam[1]) * 0.6)
			elif "arvore" in def.get("tags", []):
				bs.size = Vector3(0.5, 3.0, 0.5)
				hgt = 3.0
			else:
				bs.size = Vector3(float(tam[0]) * 0.9, minf(hgt, 2.0), float(tam[1]) * 0.9)
				hgt = minf(hgt, 2.0)
			cs.shape = bs
			cs.transform = xf * Transform3D(Basis.IDENTITY, Vector3(0, hgt * 0.5, 0))
			body.add_child(cs)
		if def.get("slots", []).size() > 0 or def.get("atividades", []).size() > 0:
			var uid := r.index.add_object(obj, xf, null, "publico", "", 0, vi, node)
			if prop:
				prop.index = r.index
				prop.index_uid = uid
		if def.has("luz_rua"):
			var lr: Dictionary = def["luz_rua"]
			r.lamps.append(xf * DB.v3(lr["t"]) + Vector3(0, float(lr["t"][1]), 0))


	# hidrantes da calçada (quebráveis: batida forte solta a tampa e sobe o esguicho)
	var hdef: Dictionary = DB.objects.get("hidrante", {})
	if not hdef.is_empty():
		for xf: Transform3D in r.hydrant_spots:
			var bk := Breakable.make(hdef, "hidrante", ObjectBuilder.instantiate("hidrante", 0), xf)
			holder.add_child(bk)
			r.breakables.append(bk)


static func ground_y(r: Result, p: Vector2) -> float:
	## Altura do chão num ponto: quarteirão/calçada (15 cm), rua (0) ou relevo.
	for q in r.quadras:
		if (q["rect"] as Rect2).has_point(p):
			return CURB_H
	if r.net.on_road(Vector3(p.x, 0, p.y)):
		return 0.0
	return maxf(r.terrain.height(p.x, p.y), r.terrain.sea_level - 3.0)


# ------------------------------------------------------------------ ônibus

static func _build_bus(r: Result) -> void:
	for ln in r.def.get("onibus", []):
		var path := r.net.route_through(ln.get("rota", []))
		var line := {"id": ln["id"], "nome": ln.get("nome", ln["id"]), "cor": ln.get("cor", "#e67e22"),
				"intervalo": float(ln.get("intervalo", 150)), "path": path, "stops": []}
		for st in ln.get("pontos", []):
			var at: Array = st["at"]
			var yaw := deg_to_rad(float(st.get("rot", 0)))
			var pos := Vector3(at[0], CURB_H, at[1])
			var xf := Transform3D(Basis(Vector3.UP, yaw), pos)
			var node := ObjectBuilder.instantiate("ponto_onibus", 0)
			node.transform = xf
			r.root.add_child(node)
			var uid := r.index.add_object("ponto_onibus", xf, null, "publico", "", 0, 0, node)
			# placa com o nome
			var lbl := Label3D.new()
			lbl.text = "%s\n%s" % [st.get("nome", "Ponto"), ln["id"]]
			lbl.font = load("res://assets/fonts/BarlowCondensed-SemiBold.ttf")
			lbl.font_size = 40
			lbl.pixel_size = 0.004
			lbl.outline_size = 0
			lbl.modulate = Color(1, 1, 1)
			lbl.position = Vector3(1.75, 2.35, -0.05)
			lbl.rotation.y = PI * 0.5
			node.add_child(lbl)
			# onde o ônibus para: faixa mais próxima no sentido certo
			var curb := xf * Vector3(0, 0, -1.6)
			var lane := _stop_lane(r, curb, path)
			var stop := {"pos": pos, "yaw": yaw, "name": st.get("nome", "Ponto"), "line": ln["id"], "uid": uid, "curb": curb, "edge": lane[0], "s": lane[1]}
			line["stops"].append(stop)
			r.bus_stops.append(stop)
			r.index.bus_stops.append({"uid": uid, "pos": pos, "name": st.get("nome", "Ponto"), "line": ln["id"]})
		r.bus_lines.append(line)


static func _stop_lane(r: Result, p: Vector3, path: Array) -> Array:
	var best := -1
	var best_s := 0.0
	var best_d := 1e9
	for eid in path:
		var e: RoadNet.Edge = r.net.edges[eid]
		if e.kind != 0:
			continue
		var a := e.pts[0]
		var b := e.pts[e.pts.size() - 1]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
		var d := (a + ab * t).distance_to(Vector3(p.x, 0, p.z))
		if d < best_d:
			best_d = d
			best = eid
			best_s = t * e.length
	return [best, best_s]


# ------------------------------------------------------------------ estacionamento

static func _build_parking(r: Result) -> void:
	var cfg: Dictionary = r.def.get("estacionamento", {})
	var spacing := float(cfg.get("vaga", 6.0))
	for rd: RoadNet.Road in r.net.roads.values():
		if rd.park <= 0.0:
			continue
		var d := rd.dir()
		for sg in _segments(r.net, rd):
			for side: float in [-1.0, 1.0]:
				var lat := (rd.half - rd.park * 0.5) * side
				var t := float(sg["t0"]) + (CROSS_W + 6.0 if int(sg["i0"]) >= 0 else 8.0)
				var t_end := float(sg["t1"]) - (CROSS_W + 6.0 if int(sg["i1"]) >= 0 else 8.0)
				while t < t_end:
					var p := _road_pt(rd, t, lat)
					var ok := true
					for st in r.bus_stops:
						if Vector2(st["pos"].x, st["pos"].z).distance_to(p) < 14.0:
							ok = false
					if ok:
						# carro estacionado olha no sentido do trânsito daquele lado
						var fwd_dir := d * (1.0 if side > 0 else -1.0)
						if rd.back == 0:
							fwd_dir = d
						r.parking.append({"pos": Vector3(p.x, 0.0, p.y), "yaw": atan2(fwd_dir.x, fwd_dir.y), "road": rd.id})
					t += spacing


# ------------------------------------------------------------------ semáforos

static func _build_signals(r: Result) -> void:
	var holder := Node3D.new()
	holder.name = "semaforos"
	r.root.add_child(holder)
	var placa := load("res://assets/fonts/BarlowCondensed-SemiBold.ttf")
	for it: RoadNet.Inter in r.net.inters:
		# placas com os nomes das ruas numa esquina
		var hr: RoadNet.Road = r.net.roads[it.roads[0]]
		var vr: RoadNet.Road = r.net.roads[it.roads[1]]
		var corner := it.pos + Vector2(-it.half.x - 1.0, -it.half.y - 1.0)
		if _inside_any_quadra(r, corner):
			_street_sign(holder, Vector3(corner.x, CURB_H, corner.y), hr.name, vr.name, placa)
		# cabeças de semáforo: uma por faixa que chega, na calçada à direita, antes do cruzamento
		var approaches: Array = []
		for eid in it.conns:
			var c: RoadNet.Edge = r.net.edges[eid]
			var inc: RoadNet.Edge = r.net.edges[c.prev[0]]
			var key := "%s:%d" % [inc.road, inc.direction]
			if not approaches.has(key):
				approaches.append(key)
				var rd: RoadNet.Road = r.net.roads[inc.road]
				var tan := inc.tangent_at(inc.length)
				var right := Vector3(-tan.z, 0, tan.x)
				var center_end := inc.pts[inc.pts.size() - 1] - right * rd.lane_offset(inc.direction, inc.lane)
				if not it.lights:
					if inc.axis in it.stop_axes:
						var pos := center_end - tan * (CROSS_W + 1.8) + right * (rd.half + 0.6)
						if _inside_any_quadra(r, Vector2(pos.x, pos.z)):
							_stop_sign(holder, Vector3(pos.x, CURB_H, pos.z), atan2(-tan.x, -tan.z), placa)
					continue
				var pos2 := center_end - tan * 0.5 + right * (rd.half + 0.9)
				var lens := SignalPoles.make_head(holder, Vector3(pos2.x, CURB_H, pos2.z), atan2(-tan.x, -tan.z))
				SignalPoles.set_light(lens, r.net.signal_state(it, inc.axis, 0.0))
				r.signal_heads.append({"inter": it.id, "axis": inc.axis, "lens": lens})


static func _stop_sign(parent: Node3D, base: Vector3, yaw: float, font: Font) -> void:
	var node := Node3D.new()
	node.position = base
	node.rotation.y = yaw
	parent.add_child(node)
	var b := MeshBatch.new()
	b.cyl(Transform3D(Basis.IDENTITY, Vector3.ZERO), 0.035, 0.035, 2.3, Mats.surface("aluminio"), Color.WHITE, 8)
	var oct := PackedVector2Array()
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		oct.append(Vector2(cos(a), sin(a)) * 0.36)
	b.extrude(Transform3D(Basis.IDENTITY, Vector3(0, 2.3, 0.05)), oct, 0.02, Mats.painted(Color(0.75, 0.08, 0.08), 0.5))
	var mi := MeshInstance3D.new()
	mi.mesh = b.commit()
	node.add_child(mi)
	var lbl := Label3D.new()
	lbl.text = "PARE"
	lbl.font = font
	lbl.font_size = 64
	lbl.pixel_size = 0.0045
	lbl.position = Vector3(0, 2.3, 0.075)
	lbl.outline_size = 0
	node.add_child(lbl)


static func _street_sign(parent: Node3D, base: Vector3, a: String, b_name: String, font: Font) -> void:
	var node := Node3D.new()
	node.position = base
	parent.add_child(node)
	var b := MeshBatch.new()
	b.cyl(Transform3D(Basis.IDENTITY, Vector3.ZERO), 0.035, 0.035, 2.9, Mats.surface("metal_escuro"), Color.WHITE, 8)
	var blue := Mats.painted(Color(0.08, 0.22, 0.5), 0.5)
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(0.75, 2.75, 0)), Vector3(1.5, 0.26, 0.03), 0.02, blue)
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 2.45, 0.75)), Vector3(0.03, 0.26, 1.5), 0.02, blue)
	var mi := MeshInstance3D.new()
	mi.mesh = b.commit()
	node.add_child(mi)
	for k in 2:
		for s: float in [-1.0, 1.0]:
			var lbl := Label3D.new()
			lbl.text = a if k == 0 else b_name
			lbl.font = font
			lbl.font_size = 40
			lbl.pixel_size = 0.0035
			lbl.outline_size = 0
			if k == 0:
				lbl.position = Vector3(0.75, 2.75, 0.02 * s)
				lbl.rotation.y = 0.0 if s > 0 else PI
			else:
				lbl.position = Vector3(0.02 * s, 2.45, 0.75)
				lbl.rotation.y = PI * 0.5 * s
			node.add_child(lbl)
