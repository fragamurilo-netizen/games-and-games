extends Node
## Blocos compridos, em particular a lâmina de 78 m nas superquadras. O centro pode estar
## na célula vizinha, mas a entrada precisa aparecer no raio de montagem do jogador.

var failures := 0


func _ready() -> void:
	var world := CostaVerde.new()
	add_child(world)
	if not world.data.load_all():
		push_error("blocos_test: não carregou Costa Verde")
		get_tree().quit(1)
		return
	WorldCell.prepare_services(world.data)
	var indoors := InteriorStreamer.new()
	add_child(indoors)
	indoors.setup(world, WorldIndex.new())
	var examples := {}
	var rows := 0
	var enabled := 0
	var kinds := [WorldCell.K_LAMINA, WorldCell.K_MINISTERIO, WorldCell.K_CELEIRO, WorldCell.K_HANGAR,
			WorldCell.K_CAMPUS, WorldCell.K_GALPAO, WorldCell.K_COMERCIO]
	for id in world.data._pred_n:
		var b := world.data.building(id)
		if b.kind not in kinds:
			continue
		if b.kind == WorldCell.K_LAMINA:
			rows += 1
			if indoors.supported(b):
				enabled += 1
		if b.kind != WorldCell.K_CELEIRO and maxf(b.w, b.d) <= InteriorStreamer.MAX_SIDE:
			continue
		if not examples.has(b.kind) and indoors.supported(b):
			examples[b.kind] = b
	if rows == 0 or rows != enabled:
		_fail("só %d de %d blocos compridos elegíveis" % [enabled, rows])
	for kind in kinds:
		if not examples.has(kind):
			_fail("tipo %d sem nenhum interior grande" % kind)
			continue
		var b: Dictionary = examples[kind]
		var axes := Basis(Vector3.UP, b.rot)
		var center := Vector3(b.x, 0, b.z)
		var corner := axes * Vector3(b.w * 0.5, 0, b.d * 0.5)
		indoors.focus = center + corner + corner.normalized() * 30.0
		indoors._candidates()
		indoors.focus = center + corner + corner.normalized() * 15.0
		var found := 0
		for candidate: Array in indoors._candidates():
			if candidate[1].id == b.id:
				found += 1
		if found != 1:
			_fail("prédio %d apareceu %d vezes perto do canto" % [b.id, found])
		var spec := indoors.spec_for(b)
		var plan := InteriorGen.generate(spec)
		if plan.comodos.is_empty() or plan.andares.is_empty() or not "P" in "".join(plan.andares[0]):
			_fail("planta sem entrada ou sem cômodos em %d" % b.id)
		print("  %s, id %d, %d andares, %d cômodos" % [spec.uso, b.id, plan.andares.size(), plan.comodos.size()])
		if kind == WorldCell.K_LAMINA:
			var building := indoors.build_now(b)
			if building.doors.is_empty() or building.plan.floors.size() != int(b.floors):
				_fail("torre sem portas ou com andares faltando")
			print("  %d portas e %d objetos montados em 3D" % [building.doors.size(), indoors.index.objects.size()])
			indoors._drop(b.id)
	print("blocos_test: %d/%d blocos compridos elegíveis, %d falhas" % [enabled, rows, failures])
	get_tree().quit(1 if failures else 0)


func _fail(message: String) -> void:
	failures += 1
	push_error(message)
