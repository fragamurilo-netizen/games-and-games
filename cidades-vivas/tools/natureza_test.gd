extends Node
## godot --headless --path . -- --tool=natureza_test
## Confere os lotes individuais e mede o custo somado das instâncias em biomas diferentes.

var data := WorldData.new()
var plants := Vegetation.new()
var failures := 0
var triangles := {}
var vertices := {}


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if not ok:
		if failures < 12:
			printerr(msg)
		failures += 1


func _meshes() -> void:
	var total_v := 0
	var total_t := 0
	var surfaces := 0
	for id: String in plants.meshes:
		var m: ArrayMesh = plants.meshes[id]
		var v := 0
		var t := 0
		for i in m.get_surface_count():
			var a := m.surface_get_arrays(i)
			v += a[Mesh.ARRAY_VERTEX].size()
			t += a[Mesh.ARRAY_INDEX].size() / 3
			if id not in ["rocha", "tronco_caido"]:
				var positions: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var indices: PackedInt32Array = a[Mesh.ARRAY_INDEX]
				for j in range(0, indices.size(), 3):
					var u := positions[indices[j]]
					var w := positions[indices[j + 1]]
					var z := positions[indices[j + 2]]
					_check((w - u).cross(z - u).length_squared() > 1e-16, "triângulo degenerado em " + id)
			for p: Vector3 in a[Mesh.ARRAY_VERTEX]:
				_check(p.is_finite(), "posição inválida na espécie " + id)
			for n: Vector3 in a[Mesh.ARRAY_NORMAL]:
				_check(n.is_finite() and is_equal_approx(n.length(), 1.0), "normal inválida na espécie " + id)
		if plants.species[id]["forma"] == "capim":
			_grass_mesh(id, m)
		_check(t > 0 and v > 0, "malha vazia de " + id)
		vertices[id] = v
		triangles[id] = t
		total_v += v
		total_t += t
		surfaces += m.get_surface_count()
	print("Malhas únicas: %d espécies, %d superfícies, %d vértices e %d triângulos." % [plants.meshes.size(), surfaces, total_v, total_t])


func _grass_mesh(id: String, mesh: ArrayMesh) -> void:
	_check(mesh.get_surface_count() == 1 and id in CostaVerde.NO_SHADOW, "capim fora do lote sem sombra " + id)
	var a := mesh.surface_get_arrays(0)
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var colors: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var positions: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var tips := 0
	var shoots := 0
	var roots := 0
	for i in uv.size():
		if uv[i].y == 0.0:
			_check(is_zero_approx(positions[i].y) and is_zero_approx(colors[i].a), "raiz solta " + id)
			roots += 1
		elif uv[i].y == 1.0:
			_check(positions[i].y > 0.0 and colors[i].a == 1.0, "ponta sem vento " + id)
			tips += 1
			if colors[i].b > 0.25 and colors[i].b < 0.75:
				shoots += 1
	var spec: Dictionary = plants.species[id]
	_check(roots == 2 * tips and tips - shoots == int(spec.folhas + spec.espigas), "folha incompleta " + id)


func _near() -> void:
	## Malhas de perto: mesmas exigências das de longe, e a troca não pode mudar o tamanho da planta.
	for id: String in plants.near:
		var m: ArrayMesh = plants.near[id]
		for i in m.get_surface_count():
			var a := m.surface_get_arrays(i)
			for p: Vector3 in a[Mesh.ARRAY_VERTEX]:
				_check(p.is_finite(), "posição inválida de perto em " + id)
			for n: Vector3 in a[Mesh.ARRAY_NORMAL]:
				_check(n.is_finite() and is_equal_approx(n.length(), 1.0), "normal inválida de perto em " + id)
		var tall := m.get_aabb().end.y
		var other := (plants.meshes[id] as ArrayMesh).get_aabb().end.y
		_check(absf(tall - other) < maxf(0.35, other * 0.12), "altura muda na troca de %s: %.2f e %.2f" % [id, tall, other])


func _turf() -> void:
	## Capim em volta da câmera: pé no chão, fora de prédio, rua e água, e com custo limitado.
	var costa := CostaVerde.new()
	costa.data = data
	costa.veg = plants
	var field := GrassField.new()
	field.costa = costa
	field._load_defs()
	for level: ArrayMesh in field._meshes:
		_check(level.surface_get_array_index_len(0) / 3 <= 130, "touceira pesada demais")
	var total := 0
	var spent := 0
	var tiles := 0
	for at: Vector2 in [Vector2(-2960, -3960), Vector2(-3880, -3570), Vector2(-4280, -6300), Vector2(-3800, -1940)]:
		var key := Vector2i((at / WorldCell.CELL).floor())
		var wc := WorldCell.build(data, plants, key.x, key.y)
		var cell := CostaVerde.Cell.new()
		cell.key = key
		cell.heights = wc.terrain.heights
		cell.side = wc.n
		cell.step = wc.step
		cell.occupied = wc.occ
		costa.cells[key] = cell
		var middle := Vector2i((at / field._side).floor())
		for z in 4:
			for x in 4:
				var spot := middle + Vector2i(x, z)
				var src := field._source(spot)
				if src.is_empty() or src.has("city"):
					continue
				var t0 := Time.get_ticks_usec()
				var buffer := field._map_tile(spot, src)
				spent += Time.get_ticks_usec() - t0
				tiles += 1
				total += buffer.size() / GrassField.FLOATS
				for i in range(0, buffer.size(), GrassField.FLOATS * 5):
					var p := Vector3(buffer[i + 3], buffer[i + 7], buffer[i + 11])
					_check(absf(p.y - wc.grid_h(p.x, p.z)) < 0.03, "capim denso fora do chão")
					_check(wc._occ_free(p.x, p.z) and not wc._inside_building(p, 0.0), "capim denso em construção")
					_check(p.y > data.sea_level, "capim denso na água")
	_check(total > 5000, "capim denso não nasceu no pasto")
	print("Capim denso: %d touceiras em %d ladrilhos, %.1f ms por ladrilho (fora da thread principal)." % [total, tiles, spent / 1000.0 / maxi(tiles, 1)])
	costa.cells.clear()
	field.free()
	costa.data = WorldData.new()
	costa.free()


func _sample() -> void:
	var points := {}
	var c := WorldCell.new()
	for z in range(-158, 30):
		for x in range(-71, 85):
			var u := x * WorldCell.CELL + 125.0
			var v := z * WorldCell.CELL + 125.0
			var key := c._biome_key(data.biome_at(u, v), data.height(u, v))
			if not key.is_empty() and not points.has(key):
				points[key] = Vector2i(x, z)
	# O mapa recortado (Porto Aurora e serra, 100 km²) não tem todos os biomas do estado
	# (amazônia, cerrado, campo de altitude...). Os que faltam são avisados; o teste exige os
	# biomas que esta paisagem precisa ter.
	var missing := []
	for b in plants.biomes:
		if not points.has(b):
			missing.append(b)
	if not missing.is_empty():
		print("Biomas sem amostra neste recorte: ", missing)
	for b in ["mata", "pasto", "mangue", "areia"]:
		if plants.biomes.has(b):
			_check(points.has(b), "bioma %s sem amostra" % b)
	print("Biomas amostrados: ", points.size())
	var v_count := 0
	var t_count := 0
	var n := 0
	for key: String in points:
		var p: Vector2i = points[key]
		var cell := WorldCell.build(data, plants, p.x, p.y)
		for id: String in cell.plants:
			_check(vertices.has(id), "espécie sem malha " + id)
			if plants.species[id]["forma"] == "capim":
				for xf: Transform3D in cell.plants[id]:
					var root := xf.origin
					_check(not data.is_water(root.x, root.z), "capim na água")
					_check(not cell._inside_building(root, 0.4), "capim dentro de construção")
					_check(cell._road_hw_at(Vector2(root.x, root.z), -1, 3.5, root.y) < 0.0, "capim no passeio")
			var count: int = cell.plants[id].size()
			v_count += count * int(vertices.get(id, 0))
			t_count += count * int(triangles.get(id, 0))
			n += count
	print("Amostra: %d plantas, %d vértices e %d triângulos antes do descarte pela câmera." % [n, v_count, t_count])


func _run() -> void:
	plants.load_defs()
	plants.build_meshes()
	_meshes()
	if not data.load_all():
		get_tree().quit(1)
		return
	_near()
	_turf()
	_woods()
	_props()
	_sample()
	_coast()
	data.wilds.data = null
	print("Falhas na natureza: ", failures)
	get_tree().quit(1 if failures else 0)


func _coast() -> void:
	var beaches := {}
	var segments := 0
	var active := 0
	var count := 0
	var tris := 0
	for key: Vector2i in data._beach_idx:
		var c := WorldCell.new()
		c.data = data
		c.veg = plants
		c.cx = key.x
		c.cz = key.y
		c.ox = key.x * WorldCell.CELL
		c.oz = key.y * WorldCell.CELL
		c.occ.resize(WorldCell.OCC_N * WorldCell.OCC_N)
		for point: Dictionary in data.beach_points_in_cell(key.x, key.y):
			segments += 1
			beaches[point["praia"]] = true
		var roads := data.roads_in_cell(key.x, key.y)
		c._terrain(roads)
		c._build_road_grid(roads)
		for b: Dictionary in data.buildings_in_cell(key.x, key.y):
			c._occ_rect(b["x"], b["z"], b["w"] + 2.0, b["d"] + 2.0, b["rot"])
			var front := Basis(Vector3.UP, b["rot"]).z * float(b["d"]) * 0.5
			c._doors.append(Vector2(b["x"] + front.x, b["z"] + front.z))
		var state := c.rng.state
		preload("res://scripts/world/costa_verde/shore_details.gd").build(c)
		_check(c.rng.state == state, "praia alterou o sorteio da vegetação")
		if not c.facades.is_empty():
			active += 1
		tris += c.facades.idx.size() / 3
		for p in c.facades.v:
			_check(p.y > data.sea_level and p.is_finite(), "vestígios da maré submersos")
			_check(c._road_hw_at(Vector2(p.x, p.z), -1, 3.5) < 0.0, "vestígios da maré na via")
		for id: String in c.plants:
			for xf: Transform3D in c.plants[id]:
				count += 1
				var p := xf.origin
				_check(not data.is_water(p.x, p.z) and p.y > data.sea_level, "planta costeira submersa")
				_check(c._road_hw_at(Vector2(p.x, p.z), -1, 3.5) < 0.0, "planta costeira na via")
				for door in c._doors:
					_check(door.distance_to(Vector2(p.x, p.z)) >= 3.0, "planta costeira em porta")
	_check(count > 0 and tris > 0, "linha de maré vazia")
	print("Litoral: %d praias, %d trechos gerados, %d de %d células com vestígios, %d touceiras e %d triângulos de areia." % [beaches.size(), segments, active, data._beach_idx.size(), count, tris])


func _woods() -> void:
	## Mata distante: apoiada no relevo grosso, fora d'água e no quadro certo para o bioma.
	var costa := CostaVerde.new()
	costa.data = data
	var field := FarForest.new()
	field.costa = costa
	var total := 0
	var spent := 0
	var spots := [Vector2(-4280, -6300), Vector2(-2960, -3960), Vector2(2800, -1300), Vector2(-700, -200)]
	for at: Vector2 in spots:
		var t0 := Time.get_ticks_usec()
		var buffer := field.grow(Vector2i((at / FarForest.SIDE).floor()))
		spent += Time.get_ticks_usec() - t0
		total += buffer.size() / FarForest.FLOATS
		for i in range(0, buffer.size(), FarForest.FLOATS * 7):
			var x := buffer[i + 3]
			var z := buffer[i + 11]
			_check(data.flags_at(x, z) & WorldData.F_AGUA == 0 and buffer[i + 7] > data.sea_level - 1.5, "árvore distante na água")
			_check(FarForest.GROWS.has(data.biome_at(x, z)), "árvore distante em bioma sem árvore")
			_check(buffer[i + 12] >= 0.0 and buffer[i + 12] < FarForest.FRAMES.size(), "quadro inexistente na mata distante")
	_check(total > 900, "mata distante não nasceu")
	print("Mata distante: %d moitas em %d ladrilhos, %.1f ms por ladrilho (fora da thread principal)." % [total, spots.size(), spent / 1000.0 / spots.size()])
	field.free()
	costa.data = WorldData.new()
	costa.free()


func _props() -> void:
	## Todo objeto da rua tem malha de longe, mais leve que a de perto e do mesmo tamanho.
	var near_t := 0
	var far_t := 0
	for id: String in DB.objects:
		var near := ObjectBuilder.mesh_for(id)
		var far := ObjectBuilder.mesh_for(id, 0, true)
		var n := _count(near)
		var f := _count(far)
		_check(n > 0 and f > 0, "objeto sem malha de longe: " + id)
		_check(f <= n, "malha de longe mais pesada que a de perto: " + id)
		var a := near.get_aabb()
		var b := far.get_aabb()
		_check(absf(a.size.y - b.size.y) < 0.35 + a.size.y * 0.12, "malha de longe com outra altura: " + id)
		near_t += n
		far_t += f
	print("Objetos: %d, %d triângulos de perto e %d de longe." % [DB.objects.size(), near_t, far_t])


func _count(mesh: ArrayMesh) -> int:
	var n := 0
	for i in mesh.get_surface_count():
		n += mesh.surface_get_array_index_len(i) / 3
	return n
