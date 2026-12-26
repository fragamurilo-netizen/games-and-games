extends Node
## Matriz de empresas, apresentações e opções, com deslocamento e reação reais.
var checks := 0
var failures := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _office(cid: String) -> OfficeSim:
	var sim := OfficeSim.new()
	sim.setup(cid, "f", 777)
	sim._next_check = INF
	for i in 16:
		sim.tick(0.25)
	sim.hour = 11.0
	return sim


func _ready() -> void:
	for cid: String in ["agencia", "advocacia", "atendimento"]:
		var s := _office(cid)
		_check(s.improv.actions.size() == 13, cid + " catálogo")
		for action: Dictionary in s.improv.actions:
			for choice in 2:
				_run(cid, action.id, choice)
		_invalid(cid)
		_edges(cid)
		print("Improvisos %s · %d verificações · %d falhas" % [cid, checks, failures])
		await get_tree().process_frame
	get_tree().quit(1 if failures else 0)


func _run(cid: String, id: String, choice: int) -> void:
	var sim := _office(cid)
	var g := sim.improv
	var with_target := bool(g._index[id].target)
	var target := g.targets()[0].id if with_target else ""
	if with_target:
		var actor: Employee = sim.by_id[target]
		actor.tracos.orgulho = 1.0
		actor.tracos.sociabilidade = 0.1
		actor.estado.estresse = 62
	var key := "%s %s %d " % [cid, id, choice]
	var plan := g.preview(id, target, choice)
	_check(plan.reason == "" and not plan.people.is_empty(), key + str(plan.reason))
	var cash := sim.money
	var line := "  É hoje!\r\n\t[teste]  " + "x".repeat(100)
	var why := g.start(id, target, choice, line)
	_check(why == "" and sim.money == cash, key + why)
	if why != "":
		return
	for i in 190:
		sim.tick(0.25)
		if not g.active.is_empty() or sim.boss.task.is_empty():
			break
	_check(not g.active.is_empty(), key + "não começou " + str(sim.log.front() if not sim.log.is_empty() else ""))
	if g.active.is_empty():
		return
	_check(g.active.end == sim.abs_min + plan.duration, key + "tempo")
	_check(sim.money == cash - plan.cost and sim.report.custos == plan.cost, key + "custo único")
	var participants: Array = g.active.people
	var witness: Employee = sim.by_id[participants[0]]
	var work := witness.produzido_hoje
	_check(g.visual("boss").role == "boss" and g.visual(witness.id).kind == id and g.visual("ausente").is_empty(), key + "animações")
	if with_target:
		_check(g.visual(target).role == "target" and sim.boss.pos.distance_to(sim.by_id[target].pos) <= 1.85, key + "posição do alvo")
	if id == "printer":
		_check(sim.boss.pos.distance_to(plan.fixture.pos) < 0.24 and sim.reserved.get(plan.fixture.i) == g.PRINTER_USER, key + "reserva no equipamento")
		_check(sim.boss.task.slot.tag == "imprimir" and sim.boss.task.service_stage == "using", key + "bandeja ativa")
	if id == "birthday" or id == "radio":
		_check(sim.boss.fala.contains(sim.by_id[target].apelido) and not sim.boss.fala.contains("{"), key + "personalização")
	if id == "announcement":
		_check(sim.boss.fala.length() == 88 and sim.boss.fala.begins_with("É hoje! teste x") and sim.log.front().texto.contains(sim.boss.fala), key + "anúncio limpo")
	if id == "sport":
		_check(g.visual("boss").hits.size() == 1 + 2 * choice and sim.boss.pos.distance_to(g.active.position) >= 1.49, key + "cesto")
	if id == "bonus":
		_check(plan.cost == sim.active_staff().size() * (25 if choice == 0 else 200), key + "folha")
	sim.boss_go_desk()
	sim.boss_walk_to(Vector3.ZERO)
	_check(sim.boss.task.get("acao") == "improv" and not sim.boss.moving and g.start(id, target, choice) != "", key + "evita sobreposição")
	for i in int(plan.duration) * 4 - 1:
		sim.tick(0.25)
	_check(witness.produzido_hoje == work and witness.ocupado_chefe, key + "pausa real")
	sim.tick(0.25)
	_check(g.active.is_empty() and sim.boss.task.is_empty() and not sim.boss.talking and not witness.ocupado_chefe, key + "encerra")
	_check(g.last.get("id") == id and g.last.cost == sim.report.custos and g.last.enjoyed + g.last.annoyed <= participants.size(), key + "resultado")
	_check(witness.ultima("improv_" + id) >= 0, key + "lembrança")
	_check(g.preview(id, target, choice).reason != "", key + "intervalo")
	if id == "printer":
		_check(not sim.reserved.has(plan.fixture.i), key + "libera máquina")
	if id in ["trophy", "mimic"] and choice == 1:
		_check(sim.report.queixas == 1 and sim.by_id[target].queixas == 1, key + "reclamação")
	if id == "release" and choice == 1:
		for i in 300:
			sim.tick(0.5)
			if sim.day_over:
				break
		_check(sim.day_over and sim.hour < 17.0, key + "fecha hoje")
		sim.next_day()
		_check(not g.released and g.last.is_empty() and not witness.mente.has("improv_today"), key + "novo dia")


func _invalid(cid: String) -> void:
	var sim := _office(cid)
	var g := sim.improv
	var target := g.targets()[0].id
	_check(g.start("no_such_action") != "" and g.start("trophy", target, 2) != "" and g.start("party") != "", cid + " argumentos")
	var printer: Dictionary = g.preview("printer").fixture
	sim.reserved[printer.i] = "outro"
	_check(g.start("printer") != "" and sim.reserved.get(printer.i) == "outro", cid + "impressora já reservada")
	sim.reserved.erase(printer.i)
	sim.money = 0
	_check(g.start("bonus") != "" and g.start("party", target) != "", cid + " caixa")
	sim.set_boss_offsite(true)
	_check(g.start("meeting") != "", cid + " fora do escritório")
	sim.set_boss_offsite(false)
	sim.money = 500
	_check(g.start("trophy", target) == "", cid + " caminhada")
	sim.boss_walk_to(sim.layout.entrance)
	sim.tick(0.25)
	_check(sim.money == 500 and g.active.is_empty() and sim.boss.task.is_empty(), cid + " cancela antes de chegar")


func _edges(cid: String) -> void:
	var sim := OfficeSim.new()
	sim.setup(cid, "m", 178)
	sim._next_check = INF
	var g := sim.improv
	var reason := g.start("announcement")
	_check(reason == "", cid + " primeiro instante · " + reason)
	for step in 150:
		sim.tick(0.25)
		if not g.last.is_empty():
			break
	_check(g.last.get("id") == "announcement", cid + " participantes na abertura")
	if g.last.is_empty():
		return
	var witness: Employee = sim.by_id[g.last.people.front()]
	var memories: Array = witness.mente.get("world_seen", [])
	_check(memories.any(func(m: Dictionary) -> bool: return m.kind == "boss_joke" and m.subject == "Boletim do dia"), cid + " memória da IA")
	sim = _office(cid)
	g = sim.improv
	var target: Employee = g.targets().front()
	var cash := sim.money
	_check(g.start("party", target.id) == "", cid + " alvo planejado")
	sim._go_home(target)
	for step in 150:
		sim.tick(0.25)
		if sim.boss.task.is_empty():
			break
	_check(sim.money == cash and g.last.is_empty() and not target.ocupado_chefe, cid + " alvo saiu sem custo")
	sim = _office(cid)
	g = sim.improv
	sim.hour = 12.2
	var absent: Employee = g.targets().back()
	sim._release(absent)
	absent.status = "fora"
	absent.act_left = 120.0
	_check(g.start("release", "", 1) == "", cid + " almoço")
	for step in 180:
		sim.tick(0.25)
		if sim.day_over:
			break
	_check(sim.day_over and sim.hour < 13 and absent.status == "casa", cid + " sem retorno obrigatório do almoço")
	sim = _office(cid)
	g = sim.improv
	var employee: Employee = g.targets().front()
	employee.hora_extra = true
	var old := employee.saida_h
	_check(g.start("release") == "", cid + " redução da jornada")
	for step in 150:
		sim.tick(0.25)
		if not g.last.is_empty():
			break
	_check(employee.saida_h == old - 1.0 and not employee.hora_extra and not employee.sai_cedo, cid + " anula hora extra")
	sim.hour = employee.saida_h
	sim.tick(0.25)
	_check(employee.status == "saindo" and employee.sai_cedo, cid + " uma hora antes")
