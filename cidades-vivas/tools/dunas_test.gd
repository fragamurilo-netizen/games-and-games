extends Node
## godot --headless --path . -- --tool=dunas_test
## Confere as duas faces das divisas (inclusive quando o vizinho não tem
## relevo de areia), as amostras do arquivo e a colisão na duna mais alta.

const SIDE := WorldData.DUNE_SIDE
const LAST := SIDE - 1
var data := WorldData.new()
var failures := 0
var peak := 0
var summit := Vector2i.ZERO
var joins := 0
var urban := 0


func _ready() -> void:
	_run.call_deferred()


func _check(value: bool, reason: String) -> void:
	if not value:
		if failures < 8:
			printerr(reason)
		failures += 1


func _edge(tile: Vector2i, offset: int, normal: Vector2i) -> void:
	var other: int = data.dune_tiles.get(tile + normal, -1)
	var step := SIDE if normal.x else 1
	var row := 1 if normal.x else SIDE
	var a := offset + (2 * row * LAST if normal.x + normal.y > 0 else 0)
	var b := other + (2 * row * LAST if normal.x + normal.y < 0 else 0)
	var raised := false
	for i in SIDE:
		var first := data._sand.decode_u16(a + i * step * 2)
		var second := data._sand.decode_u16(b + i * step * 2) if other >= 0 else 0
		_check(first == second, "Descontinuidade em " + str(tile))
		raised = raised or first > 0
	if raised and normal.x + normal.y > 0:
		joins += 1


func _tile(key: Vector2i) -> void:
	var begin: int = data.dune_tiles[key]
	var buf := data._sand
	for normal: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		_edge(key, begin, normal)
	for j in SIDE:
		for i in SIDE:
			var at := begin + (j * SIDE + i) * 2
			var h := buf.decode_u16(at)
			if h > peak:
				peak = h
				summit = key * 250 + Vector2i(i, j) * 5
			if (i and absi(h - buf.decode_u16(at - 2)) > 160) or (j and absi(h - buf.decode_u16(at - 2 * SIDE)) > 160):
				_check(false, "Salto na duna " + str(key))
			if i == LAST or j == LAST or (i * 3 + j) % 31 != 0:
				continue
			var x := key.x * 250 + i * 5
			var z := key.y * 250 + j * 5
			var across := buf.decode_u16(at + 2) + buf.decode_u16(at + 2 * SIDE)
			var opposite := buf.decode_u16(at + 2 * (SIDE + 1))
			_check(absf(data.sand_height(x + 1, z + 1) - (h * 3 + across) * 0.002) < 0.0001, "Primeiro triângulo")
			_check(absf(data.sand_height(x + 4, z + 4) - (opposite * 3 + across) * 0.002) < 0.0001, "Segundo triângulo")


func _run() -> void:
	if not data.load_all() or data.dune_tiles.is_empty():
		printerr("Faltam as dunas do mapa")
		get_tree().quit(1)
		return
	for key: Vector2i in data.dune_tiles:
		_tile(key)
	_check(joins > 0 and peak > 100, "Costa sem cristas de areia")
	for beach: Dictionary in data.meta.praias:
		for pt: Array in beach.pts:
			if pt[5]:
				urban += 1
				for t in [0.0, 0.5, 1.0]:
					_check(data.sand_height(pt[0] + pt[2] * pt[4] * t, pt[1] + pt[3] * pt[4] * t) == 0.0, "Duna na orla urbana")
	_check(urban > 0, "Faltaram amostras da praia urbana")
	WorldCell.prepare_services(data)
	var plants := Vegetation.new()
	plants.load_defs()
	var cell := WorldCell.build(data, plants, floori(summit.x / 250.0), floori(summit.y / 250.0))
	var physical := cell.grid_h(summit.x, summit.y)
	var top := Vector3(summit.x, physical, summit.y)
	_check(absf(data.height(summit.x, summit.y) - physical) < 0.001, "Altura diferente da malha")
	_check(cell.terrain.faces.has(top), "Duna sem colisão")
	_check(physical - data.raster_height(summit.x, summit.y) > peak * 0.008, "Crista ausente")
	print("Dunas em %d células, %d emendas, %d pontos urbanos, pico de %.2f m em %s. Falhas %d" % [data.dune_tiles.size(), joins, urban, peak * 0.01, summit, failures])
	data.wilds.data = null
	get_tree().quit(1 if failures else 0)
