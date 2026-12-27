extends Node
## --tool=hr_flow_test [--out=/tmp/rh]. Percorre a interface e a movimentação nas três empresas.

var checks := 0
var errors := 0
var out := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.substr(6)
			DirAccess.make_dir_recursive_absolute(out)
	for cid: String in ["agencia", "advocacia", "atendimento"]:
		await _cycle(cid)
	print("RH  %d verificações  /  %d falhas" % [checks, errors])
	get_tree().quit(0 if errors == 0 else 1)


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(message)


func _press(panel: StructurePanel, caption: String) -> void:
	for b: Button in panel._hr_box.find_children("*", "Button", true, false):
		if b.text.begins_with(caption) and b.is_visible_in_tree() and not b.disabled:
			b.pressed.emit()
			_check(true, caption)
			return
	_check(false, "Botão indisponível — " + caption)


func _cycle(cid: String) -> void:
	Campanha.reset()
	var sim := OfficeSim.new()
	sim.setup(cid, "m", 177)
	sim._next_check = INF
	var bridge := StructureBridge.new()
	bridge.setup(sim)
	var hr := bridge.hr
	var panel := StructurePanel.new()
	add_child(panel)
	panel.bind(bridge, null)
	var e := sim.staff[0]
	var other := sim.staff[1]
	var count := sim.active_staff().size()
	var leaving := []
	sim.staff_left.connect(func(id: String) -> void: leaving.append(id))
	other.rel(e.id).amizade = 60
	var mood := other.v("humor")
	var start := sim.money
	_check(hr.dismiss(e.id, true).has("why") and sim.money == start, "Sem justa causa inventada")
	panel.open_dismissal(e.id)
	_press(panel, "Cancelar")
	_check(not e.gone() and sim.money == start, "Cancelar preserva o contrato")
	var quote := hr.rescission_estimate(e, false)
	panel.open_dismissal(e.id)
	await _shot(cid, "rescisao", panel, e.nome)
	var previous := e.pos
	_press(panel, "Confirmar demissão")
	_check(leaving == [e.id] and e.gone() and e.moving, "Saída única e caminhada")
	_check(start - sim.money == quote.total and other.v("humor") < mood, "Custo previsto e efeito nos amigos")
	_check(hr.dismiss(e.id).has("why") and start - sim.money == quote.total, "Sem débito em dobro")
	sim.tick(0.5)
	_check(e.pos != previous, "Demitido caminha até a saída")
	for i in 140:
		sim.tick(0.5)
	_check(not e.moving and e.pos.distance_to(sim.layout.entrance) < 0.01, "Caminhada concluída")
	var free := hr.free_desks().size()
	var balance := sim.money
	sim.money = 0
	_check(hr.open_vacancy(hr.cargos()[0].id).has("why") and hr.vacancies.is_empty(), "Anúncio sem fundos")
	sim.money = balance
	_press(panel, "Anunciar")
	_check(hr.free_desks().size() == free - 1 and hr.waiting().size() > 0, "Anúncio libera entrevista e reserva mesa")
	var c: Dictionary = hr.waiting()[0]
	_check(not hr.offer(c.id, -1).aceitou and c.status == "aguardando", "Oferta inválida não consome candidatura")
	_press(panel, "Entrevistar")
	var answer := panel._hr_box.find_children("*", "CheckBox", true, false)
	for i in 4:
		answer[i].button_pressed = true
	_check(not answer[3].button_pressed, "Limite de perguntas por rodada")
	_press(panel, "Perguntar")
	await _shot(cid, "entrevista", panel, c.dados.nome)
	_check(c.falas.size() == 6 and c.revelado.has("pretensao"), "Entrevista com respostas e pretensão")
	_check(hr.interview(c.id, ["experiencia"]).has("why"), "Não infla impressão repetindo perguntas")
	_press(panel, "Fazer proposta")
	var spin: SpinBox = panel._hr_box.find_children("*", "SpinBox", true, false)[0]
	spin.value = float(c.pretensao) * 1.45
	await _shot(cid, "proposta", panel, c.dados.nome)
	var salary := spin.value
	_press(panel, "Enviar proposta")
	_check(c.status == "contratado" and hr.waiting().is_empty(), "Proposta aceita encerra as outras entrevistas")
	_check(hr.payroll().pessoas == count - 1 and hr.free_desks().size() == free - 1, "Assinatura mantém reserva sem antecipar a folha")
	_check(not hr.offer(c.id, 7000).aceitou, "Não contrata duas vezes")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(Campanha.snapshot()))
	sim.next_day()
	var added := bridge.on_next_day()
	_check(added.size() == 1 and bridge.on_next_day().is_empty(), "Admissão única")
	var recruit: Employee = added[0]
	_check(recruit.mesa == c.dados.mesa and recruit.salario == salary, "Mesa e remuneração certas %s %s / %s %s" % [recruit.mesa, c.dados.mesa, recruit.salario, salary])
	_check(recruit.id != e.id and sim.by_id.size() == sim.staff.size(), "Identidade única")
	sim._next_check = INF
	for i in 165:
		sim.tick(0.5)
	_check(recruit.present() and recruit.mente.has("agenda"), "Primeiro expediente com IA ativa")
	var employed: Dictionary = JSON.parse_string(JSON.stringify(Campanha.snapshot()))
	var fresh := OfficeSim.new()
	fresh.setup(cid, "m", 177)
	var b := StructureBridge.new()
	b.setup(fresh)
	Campanha.restore(saved)
	_check(fresh.by_id[e.id].gone() and fresh.hr.candidates[c.id].status == "contratado", "Recupera reserva e saída")
	Campanha.restore(employed)
	_check(fresh.hr.payroll().pessoas == count and fresh.by_id.has(recruit.id) and fresh.hr.admissions[recruit.id] == 2, "Recupera a admissão")
	_check(fresh.money == sim.money and fresh.hr.new_day().is_empty(), "Não repete custos ao restaurar")
	var away: Employee = fresh.by_id[recruit.id]
	away.segredos_resolvidos.append("confessado")
	var just := fresh.hr.rescission_estimate(away, true)
	var result := fresh.hr.dismiss(away.id, true)
	_check(result.custo == just.total and not away.moving and not just.has("aviso_previo"), "Fora do andar, sem reaparecer na demissão")
	panel.queue_free()
	await get_tree().process_frame


func _shot(cid: String, page: String, panel: StructurePanel, person: String) -> void:
	if out == "" or cid != "agencia":
		return
	var portrait: TextureRect = panel._photos._target
	for i in 150:
		await get_tree().process_frame
		if portrait.texture != null:
			break
	_check(portrait.texture != null and portrait.accessibility_name.ends_with(person), "Retrato de " + person)
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	_check(image.save_png(out.path_join(page + ".png")) == OK, "Captura do RH")
	await get_tree().process_frame
