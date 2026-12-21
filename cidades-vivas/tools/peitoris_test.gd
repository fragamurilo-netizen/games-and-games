extends Node
## godot --headless --path . -- --tool=peitoris_test
## Verifica folgas na malha em eixos locais e o vínculo com a planta.
const Details := preload("res://scripts/world/costa_verde/cities/sill_details.gd")
const LOT := {"pos": [26, 4, 47], "rot": 63}

var mat: Material
var failures := 0
var _checks := 0
var _max_triangles := 0


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		failures += 1
		if failures <= 8:
			printerr(label)


func _ready() -> void:
	mat = Mats.surface("aluminio_branco", 1)
	var designs := {}
	for i in 120:
		var store := (i % 4 == 0)
		var home := i % 2 == 1
		var frame := Transform3D(Basis(Vector3.UP, float(i % 4) * PI * 0.5), Vector3(4, 3, -2))
		var usage := "casa" if home else ("escola" if i % 8 < 4 else "padaria")
		var def := {"gerado": {"semente": i, "uso": usage}}
		var room := {"tipo": ["cozinha", "lavanderia", "escritorio", "sala", "quarto"][i % 5]}
		var family := {"hobbies": ["jardinagem"] if i % 3 == 0 else []}
		var mesh := MeshBatch.new()
		var details := Details.new()
		details.configure(def, {}, mat)
		details.add(mesh, frame, 0, store, home, room, family, i % 7 == 0)
		_check(mesh._surfs.size() == 1 and mesh._surfs.has(mat), "Material extra")
		if mesh.is_empty():
			continue
		var surface: Dictionary = mesh._surfs[mat]
		var inv := frame.inverse()
		var vertices: PackedVector3Array = surface.v
		var indices: PackedInt32Array = surface.i
		_max_triangles = maxi(_max_triangles, indices.size() / 3)
		designs[hash([surface.c, vertices])] = true
		_check(indices.size() / 3 <= (12 if store else 32), "Triângulos por detalhe")
		for v in vertices:
			var p := inv * v
			_check(p.is_finite() and absf(p.x) <= 0.501 and p.z >= -0.055 and p.z < 0.399, "Peça fora da célula")
			_check(p.y > 0 and p.y < (0.35 if store else 2.15), "Vidro de vitrine ou verga ocupados")
		for j in range(0, indices.size(), 3):
			var a := vertices[indices[j]]
			var cross_product := (vertices[indices[j + 1]] - a).cross(vertices[indices[j + 2]] - a)
			_check(cross_product.dot(surface.n[indices[j]]) < -0.00001, "Triângulo invertido ou vazio")
		for repeat in 10:
			details.add(mesh, frame, 0, store, home, room, family, false)
		_check(details.panels == (8 if store else 0) and details.count == (0 if store else 1), "Limite de peças por face")
	_check(designs.size() >= 35, "Variação de cor e desenho")
	_build()
	_examples()
	print("Peitoris · %d combinações de geometria e cor em 120 casos, até %d triângulos por detalhe, %d verificações, %d falhas" % [designs.size(), _max_triangles, _checks, failures])
	get_tree().quit(1 if failures else 0)


func _build() -> void:
	var def := {"id": "teste", "tipo": "residencia", "comodos": {"a": {"tipo": "sala", "unidade": "casa"}},
		"gerado": {"semente": 277}, "fachada": {}, "familias": {"casa": {"hobbies": ["jardinagem"]}},
		"andares": [["##W###W##", "#aaaaaaa#", "WaaaaaaaW", "#aaaaaaa#", "WaaaaaaaW", "#aaaaaaa#", "##W#P#W##"]]}
	var raw: Dictionary = JSON.parse_string(JSON.stringify(def))
	var original := BuildingBuilder.build_begin(def, LOT, 1, WorldIndex.new())
	var loaded := BuildingBuilder.build_begin(raw, LOT, 1, WorldIndex.new())
	var works := raw.duplicate(true)
	works.familias.casa.reformas = ["em_obra"]
	var renovating := BuildingBuilder.build_begin(works, LOT, 1, WorldIndex.new())
	for context in [original, loaded, renovating]:
		while context.stage == 0:
			BuildingBuilder.build_step(context)
	_check(original.sills.count == 4 and renovating.sills.count == 0, "Peças na obra")
	_check(original.trims._surfs[mat].v == loaded.trims._surfs[mat].v and original.trims._surfs[mat].c == loaded.trims._surfs[mat].c, "Acabamento alterado ao carregar")
	_check(original.coll == renovating.coll and original.b.entrance_world == renovating.b.entrance_world, "Mudança na entrada ou na colisão")
	_check(original.trims._surfs.size() == renovating.trims._surfs.size(), "Superfície extra")
	_check(original.b.find_children("*", "", true, false).size() == renovating.b.find_children("*", "", true, false).size(), "Nó extra")
	original.b.free()
	loaded.b.free()
	renovating.b.free()


func _examples() -> void:
	var plans: Array = DB.buildings.values()
	var uses := ["casa", "sobrado", "mansao", "palafita", "barraco", "apartamentos", "loja", "escritorio", "escola", "hospital", "hotel", "academia", "supermercado", "galpao"]
	for i in uses.size():
		var small := i < 5
		plans.append(InteriorGen.generate({"semente": 711 + i, "uso": uses[i], "w": 11 if small else 24,
			"d": 16 if small else 18, "andares": 1 if small else 2, "quintal": false}))
	var featured := 0
	var display := 0
	for def: Dictionary in plans:
		var ctx := BuildingBuilder.build_begin(def, LOT, 1, WorldIndex.new())
		while ctx.stage < mini(3, ctx.plan.floors.size()):
			BuildingBuilder.build_step(ctx)
		_check(ctx.sills.count <= 5 and ctx.sills.panels <= 8 and ctx.sills.sides <= 2, "Orçamento global do imóvel")
		if ctx.sills.count or ctx.sills.panels or ctx.sills.sides:
			featured += 1
		else:
			print("Sem montagem · ", def.id)
		display += ctx.sills.panels
		ctx.b.free()
	_check(featured == plans.size() and display > 0, "Faltaram detalhes nas plantas de exemplo")
	print("Plantas reais · %d de %d com detalhes na fachada, %d trechos de vitrine" % [featured, plans.size(), display])
