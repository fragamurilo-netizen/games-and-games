extends Node
## Regressão sem renderização. Desenha cada objeto em uma mesa e uma baia,
## faz perguntas pelos alvos reais e verifica as permissões entre empresas.

var _failed := 0


func _check(ok: bool, reason: String) -> void:
	if not ok:
		_failed += 1
		push_error(reason)


func _draw_one(item: String, small: bool) -> void:
	var mesh := MeshBatch.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 177
	var targets := []
	var xf := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(2, 0, 5))
	var context := {"mb": mesh, "rng": rng, "xf": xf, "ctx": {"desk_targets": targets},
		"f": {"id": "test", "def": DB.furniture["baia" if small else "estacao"]}}
	DeskProps.draw(context, {"itens": [item, item]}, small)
	_check(targets.size() == 1, "Alvo ausente ou em duplicidade para " + item)
	if targets.size() != 1:
		return
	var local: Vector3 = xf.affine_inverse() * targets[0].position
	_check(targets[0].item == item and local.is_finite(), "Alvo inválido para " + item)
	_check(absf(local.x) <= (0.58 if small else 0.7) and local.z >= -0.41 and local.z <= 0.335, "Fora da mesa " + item)
	# Cada alvo precisa de um vértice da malha próximo ao ponto indicado.
	var nearest := INF
	for surface: Dictionary in mesh._surfs.values():
		for vertex: Vector3 in surface.v:
			nearest = minf(nearest, vertex.distance_to(targets[0].position))
	_check(nearest < 0.13, "Sem geometria próxima de " + item)


func _ready() -> void:
	var sim := OfficeSim.new()
	sim.setup("agencia", "m", 177)
	var state := DeskInteractions.new()
	var person: Employee = sim.staff[0]
	var desk := person.mesa
	person.status = "presente"
	person.ocupado_chefe = false
	person.talking = false
	person.partner = null
	person.estado.estresse = 10
	person.estado.simpatia = 85
	person.estado.respeito = 85
	person.vida.gostos = DB.details.gostos.map(func(row: Dictionary) -> String: return row.id)
	person.vida.manias = ["cafe_toda_hora", "hidratado", "beliscador"]
	person.vida.filhos = 1
	person.vida.estado_civil = "casado"
	person.vida.pet = {"tipo": "cachorro", "nome": "Tobias"}
	var p: Vector3 = sim.workstation_slot(desk).pos
	sim.boss.pos = p
	person.pos = p
	var anchors := [{"desk": desk, "position": p - Vector3.RIGHT * 0.3}, {"desk": desk, "position": p + Vector3.RIGHT * 0.3}]
	for kind: String in person.desk_items():
		_check(DeskInteractions.ITEM_LABELS.has(kind), "Faltou rótulo para " + kind)
	for item: String in DeskInteractions.ITEM_LABELS:
		_draw_one(item, false)
		_draw_one(item, true)
		anchors.append({"desk": desk, "item": item})
	state.setup(sim, anchors)
	_check(p.is_equal_approx(state._positions[desk]), "Centro dos dois monitores")
	for item: String in DeskInteractions.ITEM_LABELS:
		var reply := state.ask_item(desk, item)
		_check(reply.begins_with(person.apelido + " · "), "Sem assunto para " + item + " / " + reply)
		_check(state.ask_item(desk, item).contains("recentemente"), "Repetição de " + item)
	_check("gosto_leitura" in person.conhecidos and "pet" in person.conhecidos and "mania_beliscador" in person.conhecidos, "Descobertas na ficha")
	_check(state.request(desk).begins_with("Autorizado"), "Acesso inicial")
	_check(state.save_note(desk, "texto anterior"), "Nota inicial")
	state.pc.store.load_warning = "Falha de escrita simulada"
	_check(not state.save_note(desk, "não salvar") and state.note(desk) == "texto anterior", "Rollback da nota")
	_check(state.schedule(desk).begins_with("Lembrete"), "Lembrete inicial")
	sim.boss.offsite = true
	_check(not state.access(desk) and state.approach(desk) != "", "Uso fora do escritório")
	sim.boss.offsite = false
	var slot := sim.layout.slots_by_tag("pia")[0] as Dictionary
	sim.reserved[slot.i] = "_chefe_servico"
	sim.boss.task = {"service": slot.room, "slot": slot, "service_stage": "using", "manual": true}
	_check(state.approach(desk) != "" and sim.boss.task.service_stage == "using" and sim.reserved.has(slot.i), "Reserva alterada ao tentar abrir a mesa")
	sim._boss_release_service()
	state.setup(sim, anchors.slice(0, 2))
	_check(not state.access(desk) and state.ask_item(desk, "livros").contains("não corresponde"), "Permissão ou alvo da sessão anterior")
	var other := OfficeSim.new()
	other.setup("advocacia", "m", 177)
	state.setup(other, [])
	_check(not state.has_desk(desk) and state._reminders.is_empty() and state.pc.store.load_warning == "", "Estado vazou entre empresas")
	print("DESK_OBJECTS tipos=", DeskInteractions.ITEM_LABELS.size(), " falhas=", _failed)
	get_tree().quit(1 if _failed else 0)
