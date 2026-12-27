extends Node
## Integra a saída, o novo contrato e o turno seguinte à cena real das três empresas.
var errors := 0
var checks := 0


func _ready() -> void:
	for cid: String in ["agencia", "advocacia", "atendimento"]:
		Campanha.reset()
		var game: Node = load("res://scripts/game.gd").new()
		add_child(game)
		game._start(cid)
		game.hud.set_speed(0)
		await _cycle(game)
		game.queue_free()
		await get_tree().process_frame
	print("Troca de equipe em 3D | verificações ", checks, " | falhas ", errors)
	get_tree().quit(1 if errors else 0)


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(what)


func _cycle(game: Node) -> void:
	var sim: OfficeSim = game.sim
	var hr: HrSystem = game.structure.hr
	var gate: DeskInteractions = game.desk_state
	var builder: OfficeBuilder = game.builder
	var hud: Hud = game.hud
	var management: StructurePanel = game.structure_panel
	var count := sim.active_staff().size()
	sim._next_check = INF
	var first := str(NpcStore.free_desks(sim.layout, [])[0])
	var e := gate.owner(first)
	_check(e != null and e.present(), "Primeira mesa ocupada")
	if e == null:
		return
	var desk := e.mesa
	var other := sim.staff[0] if sim.staff[0] != e else sim.staff[1]
	var old_furniture := builder._furniture_mesh.mesh
	var old_props := builder._personal_mesh.mesh
	var monitors := _targets(game.desk_targets, desk, true)
	var neighbor := _targets(game.desk_targets, other.mesa, false)
	var state := _targets(game.desk_targets, desk, false)
	_check(not state.is_empty() and not monitors.is_empty(), "Mesa com objetos e tela")
	gate._grants[desk] = {"id": e.id, "day": sim.day}
	gate._reminders[desk] = {"id": e.id, "day": sim.day}
	gate._grants[other.mesa] = {"id": other.id, "day": sim.day}
	game._select(e.id)
	game.rig.follow = game.workers[e.id]
	hud.action_request.emit(e.id, "demitir")
	_check(management.is_open() and management._confirm_fire == e.id and not e.gone(), "Abre revisão da ficha")
	_check(not hud._panel.visible and game.selected == "", "Fecha seleção")
	management.set_open(false)
	game._select(e.id)
	var fired := hr.dismiss(e.id)
	_check(not fired.has("why") and e.gone(), "Saiu da folha")
	_check(not gate.has_desk(desk) and not gate._grants.has(desk) and not gate._reminders.has(desk), "Acesso e lembrete revogados")
	_check(gate._grants.has(other.mesa) and gate.owner(other.mesa) == other, "Mantém dono e acesso da outra mesa")
	_check(not builder.ctx.donos.has(desk) and _targets(game.desk_targets, desk, false).is_empty(), "Objetos retirados")
	_check(builder._furniture_mesh.mesh == old_furniture and builder._personal_mesh.mesh != old_props, "Móveis fixos preservados")
	_check(_targets(game.desk_targets, desk, true) == monitors, "Monitores permanecem")
	_check(game.rig.follow == null and game.selected == "" and game.rig.subject == null, "Câmera desvinculada")
	_check(e.moving and game.workers.has(e.id), "O corpo fica durante a saída")
	for i in 200:
		sim.tick(0.25)
		if not e.moving:
			break
	game._finish_departures()
	_check(not game.workers.has(e.id) and e.pos.distance_to(sim.layout.entrance) < 0.02, "Corpo removido só na saída")
	var opening := hr.open_vacancy(hr.cargos().back().id)
	_check(opening.get("mesa") == desk, "Vaga na mesma estação")
	if hr.waiting().is_empty():
		_check(false, "Faltou candidato")
		return
	var candidate: Dictionary = hr.waiting()[0]
	hr.interview(candidate.id, ["experiencia"])
	var offer := hr.offer(candidate.id, minf(60000, float(candidate.pretensao) * 1.45))
	_check(offer.aceitou and not gate.has_desk(desk), "Oferta reserva a estação sem ocupar")
	sim.next_day()
	var entries: Array = game.structure.on_next_day()
	_check(entries.size() == 1 and game.workers.size() == count, "Uma contratação, um corpo")
	if entries.is_empty():
		return
	var newbie: Employee = entries[0]
	_check(game.workers.has(newbie.id) and game.workers[newbie.id].emp == newbie, "Modelo ligado ao novo id")
	_check(gate.owner(desk) == newbie and gate.pc.screen_snapshot(desk).actor == newbie.id, "PC tem novo dono")
	_check(not gate.access(desk) and not gate._grants.has(desk), "Sem herança de permissões")
	var new_items := _targets(game.desk_targets, desk, false)
	_check(new_items.size() == gate._visible_items[desk].size(), "Fidelidade dos cliques")
	for target: Dictionary in new_items:
		_check(target.item in newbie.desk_items(), "Só itens do novo dono")
	_check(_targets(game.desk_targets, other.mesa, false) == neighbor, "Objetos do vizinho preservados")
	_check(not sim.ai.personality(newbie).title.is_empty(), "Personalidade gerada")
	sim._next_check = INF
	# Cheque a chegada no instante da entrada. Às 9h a pessoa já pode
	# ter saído para uma pausa fora do prédio por decisão própria.
	while sim.hour < newbie.chegada_h + 0.5 and not newbie.present():
		sim.tick(0.5)
		if sim.day_over or not sim.pending_event.is_empty():
			break
	var actor: Worker = game.workers[newbie.id]
	var deadline := Time.get_ticks_msec() + 60000
	while not actor.ready_body() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	_check(newbie.present() and actor.visible and actor.ready_body(), "%s no andar às %s • %s" % [newbie.nome, sim.clock_text(), newbie.status])
	_check(actor.position.distance_to(newbie.pos) < 0.15, "Corpo na posição do novo funcionário")
	sim._quit(newbie, "mudança")
	_check(not gate.has_desk(desk) and not builder.ctx.donos.has(desk), "Pedido de demissão também libera mesa")
	print(sim.company.id, " | ", desk, " | ", e.nome, " → ", newbie.nome, " | objetos ", state.size(), " → ", new_items.size())


func _targets(all: Array, desk: String, screens: bool) -> Array:
	return all.filter(func(t: Dictionary) -> bool: return t.desk == desk and str(t.item).is_empty() == screens)
