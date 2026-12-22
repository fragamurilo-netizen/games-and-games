extends Node
## godot --headless --path . -- --tool=revestimentos_test
## Confere a leitura do atlas, o mesmo alinhamento em todos os materiais e
## a separação entre as paredes externas e internas com o mesmo revestimento.

var failures := 0
var checks := 0


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("Falha: ", message)


func _ready() -> void:
	var world := CostaVerde.new()
	if not world.data.load_all():
		printerr("Dados de Costa Verde ausentes")
		world.free()
		get_tree().quit(1)
		return
	world._materials()
	var meta := world.data.meta
	var road := RoadSurface.asphalt_mat()
	var grid: Vector4 = road.get_shader_parameter("region_grid") if road.get_shader_parameter("region_grid") else Vector4.ZERO
	var atlas := road.get_shader_parameter("region_atlas") as Texture2D
	_check(atlas != null, "atlas de regiões")
	if atlas != null:
		var size := Vector2(atlas.get_width(), atlas.get_height() * 0.5)
		var origin := Vector2(meta["x0"], meta["z0"])
		var factor := Vector2(grid.z, grid.w) * size
		_check(((origin + Vector2(grid.x, grid.y)) * factor).is_equal_approx(Vector2(0.5, 0.5)), "centro do texel inicial")
		_check((factor * float(meta["res"]) * 2.0).is_equal_approx(Vector2.ONE), "escala do atlas")
	var walk := Mats.surface("calcada") as ShaderMaterial
	for m: ShaderMaterial in [road, world.m_road, world.m_facade, walk, world.m_terrain]:
		var file := m.shader.resource_path.get_file()
		var names := []
		for uniform_spec in m.shader.get_shader_uniform_list():
			names.append(uniform_spec["name"])
		_check("region_atlas" in names and "region_grid" in names, file + " compila com parâmetros de região")
		_check(m.get_shader_parameter("region_atlas") == atlas and m.get_shader_parameter("region_grid") == grid, file + " compartilha as coordenadas")
	for channel in ["paving_base", "paving_normal", "paving_rough"]:
		var tex := walk.get_shader_parameter(channel) as Texture2D
		_check(tex != null and world.m_road.get_shader_parameter(channel) == tex and world.m_terrain.get_shader_parameter(channel) == tex, channel + " compartilhado nos pátios e calçadas")
	var finish := {"p": "reboco", "a": "#aaaaaa"}
	var inside := Mats.surface(finish, 1) as ShaderMaterial
	var outside := Mats.surface(finish, 1, true) as ShaderMaterial
	_check(inside != outside, "cache separa paredes da fachada e dos cômodos")
	_check(not inside.get_shader_parameter("outer_wall") and outside.get_shader_parameter("outer_wall"), "desgaste apenas na fachada")
	_check(outside.get_shader_parameter("region_atlas") == atlas, "fachada do interior montado")
	_streets(world, grid)
	world.data.wilds.data = null
	world.free()
	print("revestimentos_test: %d verificações, %d falhas" % [checks, failures])
	get_tree().quit(1 if failures else 0)


## Uma calçada em cada bairro de referência. Os pontos não são fixos (o mapa recortado é gerado
## de novo a cada etapa): o teste procura, em volta do centro do bairro, um ponto de calçada nas
## ruas e avenidas e confere a geometria e o material que o atlas escolhe ali com o filtro bilinear.
func _streets(world: CostaVerde, grid: Vector4) -> void:
	const Fixtures := preload("res://tools/estradas_test.gd")
	const PLACES := {
		"Centro Velho": "roseta",
		"Orla da Aurora": "ondas",
		"Jardim Marapé": "tijoleira",
		"Distrito Naval": "oficina",
		"Morro do Farol": "reparos",
	}
	var profiles: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/revestimentos.json"))
	var raw := FileAccess.get_file_as_bytes("res://data/world/revestimentos.dat")
	var width := raw.decode_u32(4)
	var height := raw.decode_u32(8)
	var bytes := raw.slice(24).decompress(width * height * 8, FileAccess.COMPRESSION_DEFLATE)
	var size := Vector2(width, height)
	world.veg.load_defs()
	WorldCell.prepare_services(world.data)
	var centers := {}
	for d: Dictionary in world.data.districts:
		centers[String(d["nome"])] = Vector2(float(d["c"][0]), float(d["c"][1]))
	for name: String in PLACES:
		if not centers.has(name):
			_check(false, "bairro %s não está no mapa" % name)
			continue
		var want: String = PLACES[name]
		var home := CostaVerde.cell_of(Vector3(centers[name].x, 0.0, centers[name].y))
		var hit := Vector2.INF
		var sidewalk := false
		for ring in 3:
			for dz in range(-ring, ring + 1):
				for dx in range(-ring, ring + 1):
					if hit != Vector2.INF or maxi(absi(dx), absi(dz)) != ring:
						continue
					var key := Vector2i(home.x + dx, home.y + dz)
					var cell := WorldCell.build(world.data, world.veg, key.x, key.y)
					var rect := Rect2(cell.ox, cell.oz, WorldCell.CELL, WorldCell.CELL)
					for rd: Dictionary in world.data.roads_in_cell(key.x, key.y):
						var cls := int(rd["cls"])
						if hit != Vector2.INF or not (cls == WorldData.RUA or cls == WorldData.AVENIDA):
							continue
						var hw := 5.2 if cls == WorldData.RUA else 8.5
						var pts: PackedVector3Array = rd["pts"]
						for i in range(0, pts.size() - 1, 2):
							var a := Vector2(pts[i].x, pts[i].z)
							var b := Vector2(pts[i + 1].x, pts[i + 1].z)
							if a.distance_to(b) < 1.0:
								continue
							var m := (a + b) * 0.5
							var n := (b - a).normalized().orthogonal()
							for off: float in [hw + 1.0, -(hw + 1.0), hw + 2.0, -(hw + 2.0)]:
								var spot := m + n * off
								if not rect.grow(-2.0).has_point(spot):
									continue
								if not Fixtures._layers_at(cell.roads, spot).has(20):
									continue
								sidewalk = true
								if _pattern_at(bytes, width, height, size, grid, spot, profiles) == want:
									hit = spot
									break
							if hit != Vector2.INF:
								break
		_check(sidewalk, "calçada perto do centro de %s" % name)
		_check(hit != Vector2.INF, "%s no passeio de %s" % [want, name])


func _pattern_at(bytes: PackedByteArray, width: int, height: int, size: Vector2, grid: Vector4, spot: Vector2, profiles: Dictionary) -> String:
	var q := (spot + Vector2(grid.x, grid.y)) * Vector2(grid.z, grid.w) * size - Vector2(0.5, 0.5)
	var found := ""
	for x in [floori(q.x), ceili(q.x)]:
		for y in [floori(q.y), ceili(q.y)]:
			var index: int = 4 * ((y + height) * width + x)
			var weight := maxi(bytes[index], maxi(bytes[index + 1], bytes[index + 2]))
			var pat: String = profiles["padroes"][bytes[index + 3]]
			if weight == 0 or (found != "" and pat != found):
				return ""
			found = pat
	return found
