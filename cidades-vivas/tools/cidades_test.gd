extends Node
## Checa a atribuição de bairro nos edifícios ativos, as fachadas e as plantas por região.
## godot --headless --path . -- --tool=cidades_test

const DESIGN := preload("res://scripts/world/costa_verde/cities/architecture.gd")
var failures := 0
var facades := {}
var plans := {}
var checked := 0
var rural := 0


func _fail(message: String) -> void:
	failures += 1
	if failures <= 12:
		print("FALHA: ", message)


func _ready() -> void:
	var world := CostaVerde.new()
	var interiors := InteriorStreamer.new()
	interiors.costa = world
	if not world.data.load_all():
		_fail("mundo não carregou")
	else:
		_validate(world.data, interiors)
	interiors.free()
	world.free()
	print("cidades_test: %d prédios, %d bairros com acabamentos externos, %d plantas, %d falhas" % [
		checked, facades.size(), plans.size(), failures])
	get_tree().quit(1 if failures else 0)


func _validate(data: WorldData, interiors: InteriorStreamer) -> void:
	Furnisher.prepare()
	var counts := {}
	var places := {}
	var total := {}
	var tries := {}
	for district: Dictionary in data.districts:
		if not DESIGN.STYLES.has(district.perfil):
			_fail("sem perfil para %s" % district.nome)
		elif district.perfil == "vilas" and DESIGN.VILLAGES.region(district.cidade).is_empty():
			_fail("sem região para %s" % district.nome)
	var hidden := {}
	var links: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(WorldData.DIR + "ligacoes.json"))
	for skipped in links.get("sem_predio", []):
		hidden[int(skipped)] = true
	for id in data._pred_n:
		if hidden.has(id):
			continue
		var b := data.building(id)
		var d := int(b.dist)
		if d == 0:
			rural += 1
			continue  # sítios, celeiros e outras construções fora dos bairros
		if d > data.districts.size():
			_fail("distrito inexistente no prédio %d" % id)
			continue
		checked += 1
		var district := data.building_district(b)
		var town: String = district.cidade
		total[town] = int(total.get(town, 0)) + 1
		counts[d] = int(counts.get(d, 0)) + 1
		if int(tries.get(d, 0)) < 80:
			tries[d] = int(tries.get(d, 0)) + 1
			_validate_facade(b, district, places)
		if not plans.has(d) and int(b.floors) <= 5 and interiors.supported(b):
			var spec := interiors.spec_for(b)
			if spec.cidade != district.cidade or spec.bairro != district.nome:
				_fail("bairro incorreto no interior %d" % id)
			_validate_plan(spec)
			plans[d] = true
	for town in total:
		print("  %s: %d prédios, %d fachadas na amostra com detalhes locais" % [town, total[town], places.get(town, 0)])
		if not places.has(town):
			_fail("nenhum detalhe de fachada na amostra de %s" % town)
	print("  %d bairros com prédios ativos, %d imóveis fora dos bairros" % [counts.size(), rural])


func _validate_facade(b: Dictionary, district: Dictionary, places: Dictionary) -> void:
	var g := GeoBuf.new()
	var xf := Transform3D(Basis(Vector3.UP, b.rot), Vector3(b.x, 0, b.z))
	var triangles := DESIGN.exterior(g, b, xf, WorldCell.FH * maxi(1, int(b.floors)), district)
	if triangles == 0:
		return
	facades[b.dist] = true
	places[district.cidade] = int(places.get(district.cidade, 0)) + 1
	if g.v.size() != g.n.size() or g.v.size() != g.uv.size() or g.v.size() != g.uv2.size() or g.v.size() != g.c.size():
		_fail("atributos incompletos na fachada %d" % b.id)
	for p: Vector3 in g.v:
		if not p.is_finite():
			_fail("vértice inválido em %d" % b.id)
			return
	for i in g.idx:
		if i < 0 or i >= g.v.size():
			_fail("índice inválido em %d" % b.id)
			return


func _validate_plan(spec: Dictionary) -> void:
	var plan := InteriorGen.generate(spec)
	if plan.andares.is_empty() or plan.comodos.is_empty():
		_fail("planta vazia em %s" % spec.id)
	for ch in plan.comodos:
		var room: Dictionary = plan.comodos[ch]
		for surface in [room.get("parede", ""), room.get("piso", ""), room.get("barrado", {}).get("sup", "")]:
			if surface is String and surface != "" and not DB.surfaces.has(surface):
				_fail("acabamento %s desconhecido em %s" % [surface, spec.id])
