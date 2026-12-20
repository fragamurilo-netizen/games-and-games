extends Node
## Valida todos os itens das plantas, inclusive rotas, reservas, ciclo das peças e texturas.
var failed := 0

func check(ok: bool, note: String) -> void:
	if not ok:
		failed += 1
		push_error(note)


func _ready() -> void:
	for id: String in ["agencia", "advocacia", "atendimento"]:
		var sim := OfficeSim.new()
		sim.setup(id, "m", 32)
		var builder := OfficeBuilder.new()
		add_child(builder)
		builder.build(sim.layout, {})
		var objects := builder.objects
		check(objects.targets.size() == sim.layout.furniture.size() + objects.air_units.size(), id + " catálogo incompleto")
		check(not objects.air_units.is_empty(), id + " aparelhos de ar-condicionado")
		for i in sim.layout.furniture.size():
			check(objects.targets[i].recipe == sim.layout.furniture[i].recipe, id + " índice de móvel %d" % i)
		var start: Vector3 = sim.boss.pos
		# Primeiro simula a ocupação integral de um móvel. Depois, faz uma vistoria
		# sem os NPCs para que o resultado não dependa do turno sorteado.
		var busy: Dictionary = sim.layout.slots_by_tag("trabalhar")[0]
		sim.reserved[busy.i] = "ocupante"
		check(not objects.use(sim, busy.furn).is_empty(), id + " não pode expulsar o ocupante")
		check(sim.reserved[busy.i] == "ocupante", id + " preserva reserva do funcionário")
		for e: Employee in sim.staff:
			e.slot = {}
			e.pos = Vector3(-10, 0, -10)
		sim.reserved.clear()
		check(objects.passages.size() >= sim.layout.doors.size(), id + " portas da planta")
		for door in objects.passages:
			sim.boss.pos = door.center
			objects.advance(sim, 0.5)
			check(door.phase == 1.0 and door.node.transform.is_finite(), id + " abertura")
			sim.boss.pos = Vector3(-10, 0, -10)
			objects.advance(sim, 1.3)
			check(door.phase == 0.0, id + " fechamento")
		var desks := 0
		var used := 0
		for item in objects.targets:
			var key := "%s %s #%d" % [id, item.recipe, item.index]
			if item.spec.get("tipo") == "desk":
				check(item.desk != "", key + " sem id")
				desks += 1
			sim.boss.pos = start
			var error := objects.use(sim, item.index)
			check(error.is_empty(), key + " " + error)
			if not error.is_empty():
				continue
			var slot: Dictionary = sim.boss.task.slot
			check(sim.reserved.has(slot.i), key + " reserva")
			for step in 160:
				sim._boss_update(0.25)
				if not sim.boss.moving:
					break
			if sim.boss.task.get("manual"):
				check(sim.boss_use_fixture(), key + " entrada")
				sim._boss_update(5.0)
			check(sim.boss.task.get("service_stage") == "using", key + " chegada")
			check((sim.boss.pos as Vector3).distance_to(slot.pos) < 0.01, key + " posição")
			for step in 90:
				objects.advance(sim, 1.0 / 60.0)
			var expected_seat: bool = HumanAnimator.is_seated_pose(slot.pose) or slot.tag == "banheiro"
			check(sim.boss.sentado == expected_seat, key + " postura")
			for part in objects.parts:
				if part.index == item.index:
					var selected: bool = part.slot == -1 or part.slot == slot.i
					if part.motion in ["hatch", "mug"]:
						selected = false
					check((part.amount > 0) == selected and part.node.transform.is_finite(), key + " animação " + part.motion)
					var held: Transform3D = part.node.transform
					objects.advance(sim, 0.0)
					check(held == part.node.transform, key + " pausa")
			if sim.boss.task.get("manual"):
				sim.boss_leave_fixture()
				sim._boss_update(5.0)
			else:
				sim.abs_min += 6.0
				sim._boss_update(0.25)
			check(not sim.reserved.has(slot.i), key + " liberação")
			objects.advance(sim, 3.0)
			for part in objects.parts:
				if part.index == item.index and not part.motion in ["screen", "ink", "lamp"]:
					check(part.amount == 0.0, key + " retorno " + part.motion)
			for zone: Dictionary in item.spec.get("zonas", []):
				var result := objects.use(sim, item.index, zone)
				check(result.is_empty(), key + " " + zone.tag + " " + result)
				if result.is_empty():
					for step in 160:
						sim._boss_update(0.25)
						if not sim.boss.moving:
							break
					objects.advance(sim, 1.2)
					check(sim.boss.pose == zone.pose, key + " " + zone.pose)
					for part in objects.parts:
						if part.index == item.index:
							var expected := "tap" if zone.tag == "pia_copa" else "hatch"
							check((part.amount > 0) == (part.motion == expected), key + " " + zone.tag + " " + part.motion)
					sim._boss_release_service()
					objects.advance(sim, 3.0)
			if item.spec.get("tipo") != "desk":
				used += 1
		print(id, " | itens ", objects.targets.size(), " | ações ", used, " | mesas ", desks, " | peças ", objects.parts.size())
		builder.free()
		await get_tree().process_frame
	for tex: String in DB.pbr.mapas:
		for channel: String in ["diff", "nor_gl", "arm"]:
			check(ResourceLoader.exists("res://assets/pbr/%s_%s_1k.jpg" % [tex, channel]), tex + channel)
	print("Falhas ", failed)
	get_tree().quit(1 if failed else 0)
