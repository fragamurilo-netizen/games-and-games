extends Node
## godot --headless --path . -- --tool=caminhos_test
## Mede apenas a nova decoração dos caminhos sobre a célula completa e
## verifica que o gerador não muda o sorteio das plantas nem as colisões.

const DETAILS := preload("res://scripts/world/costa_verde/country_details.gd")
var data := WorldData.new()
var veg := Vegetation.new()
var fails := 0
var counts := {"placas": 0, "marcas": 0, "flores": 0, "balizas": 0}
var names := {}
var samples := {}
var max_tris := 0
var micros := 0


func _check(ok: bool, message: String) -> void:
	if ok:
		return
	if fails < 8:
		printerr(message)
	fails += 1


func _ready() -> void:
	if not data.load_all():
		get_tree().quit(1)
		return
	veg.load_defs()
	for s: Dictionary in data.wilds.sites:
		if s.has("nome"):
			names[s.nome] = true
		if s.tipo in ["mirante", "cabana", "acampamento", "casa_campo", "caverna"] and counts.get(s.tipo, 0) < 3:
			samples[data.wilds.home_cell(s)] = true
			counts[s.tipo] = counts.get(s.tipo, 0) + 1
	var seen := {}
	for i in data._vias_offs.size():
		var cls := data._vias.decode_u8(data._vias_body + data._vias_offs[i])
		if cls not in DETAILS.HIGHWAYS or data._no_road.has(i):
			continue
		var rd := data.road(i)
		if seen.get(rd.name, 0) >= 2:
			continue
		seen[rd.name] = seen.get(rd.name, 0) + 1
		var p: Vector3 = rd.pts[rd.pts.size() / 2]
		samples[Vector2i(floori(p.x / 250.0), floori(p.z / 250.0))] = true
		if samples.size() >= 32:
			break
	for key: Vector2i in samples:
		_inspect(WorldCell.build(data, veg, key.x, key.y))
	for k: String in ["placas", "marcas", "flores", "balizas"]:
		_check(counts[k] > 0, "Sem amostra de " + k)
	data.wilds.data = null
	print("Caminhos · ", samples.size(), " células · ", counts, " · pico de ", max_tris, " triângulos adicionais · montagem em ", micros, " µs · ", fails, " falhas")
	get_tree().quit(1 if fails else 0)


func _inspect(cell: WorldCell) -> void:
	var state := cell.rng.state
	var count := cell.trunks.size() + cell.boxes.size()
	var paths := data.wilds.trails_in_cell(cell.cx, cell.cz)
	var roads: Array = []
	for rd: Dictionary in cell._cell_roads:
		if rd.cls in DETAILS.HIGHWAYS or rd.cls in DETAILS.LANES:
			roads.append(rd)
	var original := cell.facades
	var before := cell.signs.size()
	cell.facades = GeoBuf.new()
	var d := DETAILS.new()
	var start := Time.get_ticks_usec()
	d.fill(cell, paths, roads)
	micros += Time.get_ticks_usec() - start
	counts.placas += d.notes
	counts.marcas += d.blazes
	counts.flores += d.patches
	counts.balizas += d.guides
	var g := cell.facades
	var ntri := g.idx.size() / 3
	max_tris = maxi(max_tris, ntri)
	_check(ntri < 4000, "Excesso de geometria por célula")
	_check(cell.rng.state == state and count == cell.trunks.size() + cell.boxes.size(), "Mudança nas colisões ou vegetação")
	_check(g.v == original.v.slice(original.v.size() - g.v.size()), "Geometria da segunda passagem diferente")
	_check(cell.signs.size() - before == d.notes, "Letreiros em excesso")
	for i in range(before, cell.signs.size()):
		_check(names.has(cell.signs[i][1]), "Destino de trilha inválido")
	for p in g.v:
		_check(p.is_finite() and cell._in_cell(p, 0), "Peça fora da célula")
		_check(cell._road_hw_at(Vector2(p.x, p.z), -1, 1.65) < 0.0, "Peça no leito ou perto demais do acostamento")
	for k in range(0, g.idx.size(), 3):
		var a := g.v[g.idx[k]]
		var b := g.v[g.idx[k + 1]]
		var c := g.v[g.idx[k + 2]]
		_check((b - a).cross(c - a).length_squared() > 1e-14, "Triângulo degenerado")
