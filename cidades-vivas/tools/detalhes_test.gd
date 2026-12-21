extends Node
## godot --headless --path . -- --tool=detalhes_test [--mapa]
## Amostra com células completas. --mapa varre ainda todos os índices do mundo, isolando
## o acabamento sobre o relevo original (sem recalcular a terraplenagem de cada rua).

const Details := preload("res://scripts/world/costa_verde/street_details.gd")
var data := WorldData.new()
var seen := {}
var districts := {}
var cities := {}
var failures := 0


class TerrainSample extends WorldCell:
	func _ground(x: float, z: float) -> float:
		return data.height(x, z)


func _ready() -> void:
	_run.call_deferred()


func _test(ok: bool, msg: String) -> void:
	if not ok:
		if failures < 8:
			printerr(msg)
		failures += 1


func _visit(b: Dictionary) -> void:
	var id: int = b["id"]
	_test(not seen.has(id) and not WorldCell.civic.has(id), "prédio duplicado ou com fachada de serviço")
	seen[id] = true
	var dist: int = b["dist"]
	if dist > 0:
		districts[dist] = true
		cities[data.districts[dist - 1]["cidade"]] = true


func _verify(c: WorldCell) -> void:
	var g := c.facades
	_test(g.size() == g.n.size() and g.size() == g.c.size() and g.size() == g.uv.size() and g.size() == g.uv2.size(), "atributos divergentes")
	for p in g.v:
		if not p.is_finite():
			_test(false, "posição inválida")
	for i in range(0, g.idx.size(), 3):
		var a := g.idx[i]
		var b := g.idx[i + 1]
		var d := g.idx[i + 2]
		if (g.v[b] - g.v[a]).cross(g.v[d] - g.v[a]).dot(g.n[a]) >= 0:
			_test(false, "triângulo degenerado ou invertido na célula %s" % Vector2i(c.cx, c.cz))


func _run() -> void:
	if not data.load_all():
		get_tree().quit(1)
		return
	WorldCell.prepare_services(data)
	var veg := Vegetation.new()
	veg.load_defs()
	var points := [Vector2i(2, -4), Vector2i(-6, -11), Vector2i(22, -46), Vector2i(23, -37), Vector2i(-29, -34), Vector2i(5, -90), Vector2i(-19, -130)]
	var samples := {}
	for a: Dictionary in data.meta["areas"]:
		samples[a["tipo"]] = Vector2i(floori(a["c"][0] / WorldCell.CELL), floori(a["c"][1] / WorldCell.CELL))
	for s: Dictionary in data.wilds.sites:
		if s["tipo"] in ["cabana", "casa_campo", "povoado"]:
			samples[s["tipo"]] = data.wilds.home_cell(s)
	points.append_array(samples.values())
	var total := 0
	var time := 0
	var tris := 0
	var all_tris := 0
	for key: Vector2i in points:
		var c := WorldCell.build(data, veg, key.x, key.y)
		var blds := data.buildings_in_cell(key.x, key.y)
		all_tris += (c.facades.idx.size() + c.structs.idx.size()) / 3
		var boxes := c.boxes.size()
		var rng_state := c.rng.state
		c.facades = GeoBuf.new()
		Details.build(c, blds)
		_verify(c)
		var reference := c.facades
		tris += reference.idx.size() / 3
		for i in 8:
			c.facades = GeoBuf.new()
			var start := Time.get_ticks_usec()
			Details.build(c, blds)
			time += Time.get_ticks_usec() - start
			total += 1
		_test(c.facades.v == reference.v and c.facades.c == reference.c and c.facades.idx == reference.idx, "resultado não determinístico")
		_test(c.boxes.size() == boxes and c.rng.state == rng_state, "alteração na física ou no gerador aleatório")
	print("%d células, %d repetições, %.3f ms/chamada, %d de %d triângulos das fachadas e estruturas" % [points.size(), total, time / (1000.0 * total), tris, all_tris])
	if "--mapa" in OS.get_cmdline_user_args():
		_scan()
	data.wilds.data = null
	print("Falhas no acabamento: ", failures)
	get_tree().quit(1 if failures else 0)


func _scan() -> void:
	var cells := 0
	var total := 0
	var peak := 0
	var areas := {}
	var blds := 0
	var park_cells := 0
	var building_districts := {}
	for cz in range(floori(data.z0 / WorldCell.CELL), ceili((data.z0 + data.h * data.res) / WorldCell.CELL)):
		for cx in range(floori(data.x0 / WorldCell.CELL), ceili((data.x0 + data.w * data.res) / WorldCell.CELL)):
			var c := TerrainSample.new()
			c.cx = cx
			c.cz = cz
			c.ox = cx * WorldCell.CELL
			c.oz = cz * WorldCell.CELL
			c.data = data
			c.occ.resize(WorldCell.OCC_N * WorldCell.OCC_N)
			var list := data.buildings_in_cell(cx, cz)
			var park: bool = data.district_info(c.ox + 125.0, c.oz + 125.0).get("estilo") == "parque"
			for b: Dictionary in list:
				if Details._owns(c, b):
					blds += 1
					if b["dist"] > 0:
						building_districts[b["dist"]] = true
				if park:
					c._occ_rect(b["x"], b["z"], b["w"] + 2.0, b["d"] + 2.0, b["rot"])
			if park:
				c._build_road_grid(data.roads_in_cell(cx, cz))
				Details._park(c)
				if not c.facades.is_empty():
					park_cells += 1
				for v in c.facades.v:
					_test(c._road_hw_at(Vector2(v.x, v.z), -1, 4.0) < 0, "flor na via ou na calçada")
				c.facades = GeoBuf.new()
			for a: Dictionary in data.areas_in_cell(cx, cz):
				if Details._owns(c, a):
					_test(not areas.has(a["id"]), "área duplicada")
					areas[a["id"]] = true
					Details._area(c, a)
					_test(not c.facades.is_empty(), "área sem detalhe")
					c.facades = GeoBuf.new()
			Details.build(c, list, _visit)
			if c.facades.is_empty():
				continue
			_verify(c)
			var n := c.facades.idx.size() / 3
			peak = maxi(n, peak)
			total += n
			cells += 1
	print("Células no parque com acabamento: ", park_cells)
	_test(park_cells > 0, "parque sem detalhes")
	_test(districts.size() == building_districts.size(), "bairro edificado sem detalhe")
	_test(areas.size() == data.meta["areas"].size(), "área fora da varredura")
	_test(cities.size() == data.meta["cidades"].size(), "cidade sem detalhamento")
	print("%d prédios de %d ativos, %d bairros com edificações, %d cidades e vilas, %d áreas públicas, %d células com %d triângulos, pico %d" % [seen.size(), blds, districts.size(), cities.size(), areas.size(), cells, total, peak])
