extends Node
## godot --headless --path . -- --tool=vaos_test
## Usa os bairros reais e uma planta com vãos nas quatro faces para comparar
## as geometrias das duas escalas e o custo isolado das peças.

const Design := preload("res://scripts/world/costa_verde/cities/architecture.gd")
const Trim := preload("res://scripts/world/costa_verde/cities/opening_trim.gd")
const LOT := {"pos": [21, 14, -312], "rot": 123}
var failures := 0
var count := 0
var variants := {}
var elapsed := 0
var far_max := 0
var near_max := 0


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		if failures < 10:
			printerr("Falha · ", msg)


func _ready() -> void:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/mundo.json"))
	var cities := {}
	for city: Dictionary in meta.cidades:
		if not city.vila:
			cities[city.nome] = city.id
	for district: Dictionary in meta.bairros:
		if not cities.has(district.cidade):
			continue
		var style: String = cities[district.cidade]
		var row: Dictionary = Design.STYLES[style].trim_palette(district.nome, 7)
		_check(not row.is_empty(), district.nome)
		if row.is_empty():
			continue
		for seed_id in 3:
			_far(row, seed_id)
		if not variants.has(row.modelo):
			_near({"perfil": style, "bairro": district.nome, "semente": 7}, row)
			variants[row.modelo] = true
	_check(variants.size() == cities.size() and count > 0, "Uma linguagem por cidade")
	print("Vãos · %d cidades, %d bairros, %d vergas em %d µs, até %d triângulos de longe e %d extras de perto por casa, %d falhas" % [
		variants.size(), count / 3, count, elapsed, far_max, near_max, failures])
	get_tree().quit(1 if failures else 0)


func _far(row: Dictionary, seed_id: int) -> void:
	var g := GeoBuf.new()
	var frame := Transform3D(Basis(Vector3.UP, 0.72 * seed_id), Vector3(7300, 40, -23000))
	var tick := Time.get_ticks_usec()
	var trim := Trim.new()
	trim.facade = g
	trim.configure(row, seed_id)
	trim.entrance(frame)
	elapsed += Time.get_ticks_usec() - tick
	count += 1
	far_max = maxi(far_max, g.idx.size() / 3)
	_check(not g.is_empty() and g.idx.size() <= 3 * 26, "Orçamento de triângulos")
	for v in g.v:
		var local := frame.inverse() * v
		_check(local.is_finite() and local.y > 2.22 and local.y < 2.67, "Altura do vão")
		_check(local.z >= -0.004 and local.z <= 0.61 and absf(local.x) <= 0.93, "Peça fora da projeção")
	for j in range(0, g.idx.size(), 3):
		var i := g.idx[j]
		var a := g.v[i]
		var normal := (g.v[g.idx[j + 1]] - a).cross(g.v[g.idx[j + 2]] - a)
		_check(normal.dot(g.n[i]) < -0.000001, "Triângulo invertido ou vazio")


func _near(spec: Dictionary, row: Dictionary) -> void:
	var def := {
		"id": "teste_vaos", "tipo": "residencia", "comodos": {"a": {"tipo": "sala", "unidade": "casa"}},
		"gerado": {"semente": 7}, "fachada": {}, "familias": {}, "mobilia_extra": [],
		"andares": [["##W###W##", "#aaaaaaa#", "WaaaaaaaW", "#aaaaaaa#", "WaaaaaaaW", "#aaaaaaa#", "##W#P#W##"]]
	}
	Design.interior(def, spec)
	_check(def.fachada.get("vaos") == row, "Paleta da planta")
	# Simula o carregamento do cache gravado em JSON.
	var loaded: Dictionary = JSON.parse_string(JSON.stringify(def))
	var plain := loaded.duplicate(true)
	plain.fachada.erase("vaos")
	var original := BuildingBuilder.build_begin(plain, LOT, 1, WorldIndex.new())
	var current := BuildingBuilder.build_begin(loaded, LOT, 1, WorldIndex.new())
	for ctx in [original, current]:
		while ctx.stage == 0:
			BuildingBuilder.build_step(ctx)
	_check(original.coll == current.coll, "Colisão alterada")
	_check(original.b.entrance_world == current.b.entrance_world and current.b.entrance_world != Vector3.ZERO, "Entrada alterada")
	_check(original.trims._surfs.size() == current.trims._surfs.size(), "Material a mais no lote")
	_check(current.opening_trim != null and current.opening_trim.windows == 6, "Reserva de vãos por face")
	if current.opening_trim != null:
		var added: int = current.trims._surfs[current.m_frame].i.size() - original.trims._surfs[original.m_frame].i.size()
		near_max = maxi(near_max, added / 3)
		_check(added > 0 and added <= 3 * 224, "Limite da malha de perto")
	original.b.free()
	current.b.free()
