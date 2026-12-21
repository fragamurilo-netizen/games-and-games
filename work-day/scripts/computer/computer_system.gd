class_name ComputerSystem
extends RefCounted
## Fachada offline dos aplicativos. O simulador verifica identidade/empresa/estado.
## Guardamos WeakRef da portaria da mesa para não criar ciclo e revalidamos a cada comando.
const BOSS := "_chefe"

var store := ComputerStore.new()
var work := preload("res://scripts/computer/workstation.gd").new()
var sim: OfficeSim
var _gate: WeakRef
var _offset := 0
var _checked_minute := -1


func setup(s: OfficeSim, access_gate: Object, persist: bool) -> void:
	sim = s
	_checked_minute = -1
	_gate = weakref(access_gate)
	store.open_company(str(s.company["id"]), persist)
	# Numa campanha retomada o dia do computador já foi contado; numa nova, segue do último.
	_offset = maxi(0, int(store.data["day"]) - sim.day) if sim.restored else int(store.data["day"])
	work.setup(s, store)


func day_index() -> int:
	return _offset + sim.day


func may_use(actor: String, desk: String) -> bool:
	if sim.day_over or not sim.pending_event.is_empty():
		return false
	var gate: Object = _gate.get_ref()
	if gate == null:
		return false
	if actor == BOSS:
		return not bool(sim.boss.get("offsite", false)) and bool(gate.call("access", desk))
	var e: Employee = sim.by_id.get(actor)
	return desk != "" and e != null and e.status == "presente" and e.mesa == desk


func read(actor: String, desk: String, app: String, project := "") -> Array:
	if not may_use(actor, desk):
		return []
	match app:
		"projects":
			return ProjectsModule.rows(sim)
		"tasks":
			return ProjectsModule.list_tasks(store, actor, project)
		"messages":
			return MessagesModule.thread(store, actor, project)
		"agenda":
			return AgendaModule.rows(store, actor)
		"tickets":
			return TicketsModule.rows(store, actor)
		"files":
			return work.files(actor, project)
	return []


func add_task(actor: String, desk: String, project: String, title: String, state := "todo") -> Dictionary:
	if not may_use(actor, desk):
		return {}
	var before := store.data.duplicate(true)
	var task := ProjectsModule.add_task(sim, store, actor, project, title, state)
	return task if not task.is_empty() and store.commit(before, day_index()) else {}


func update_task(actor: String, desk: String, project: String, task: String, state: String) -> bool:
	if not may_use(actor, desk):
		return false
	var before := store.data.duplicate(true)
	return ProjectsModule.move_task(sim, store, actor, project, task, state) and store.commit(before, day_index())


func save_file(actor: String, desk: String, id: String, title: String, body: String, project := "") -> Dictionary:
	return work.edit(actor, id, title, body, project) if may_use(actor, desk) else {}


func delete_file(actor: String, desk: String, id: String) -> bool:
	return may_use(actor, desk) and work.erase(actor, id)


func assign_delivery(actor: String, desk: String, project: String, target: String, instruction := "") -> Dictionary:
	if actor != BOSS or not may_use(actor, desk):
		return {}
	return work.assign(project, target, instruction)


func review_delivery(actor: String, desk: String, id: String, action: String, instruction := "") -> bool:
	return actor == BOSS and may_use(actor, desk) and work.review(id, action, instruction)


func send_message(actor: String, desk: String, target: String, value: String, file_id := "") -> bool:
	if not may_use(actor, desk) or (target != BOSS and not sim.by_id.has(target)):
		return false
	var e: Employee = sim.by_id.get(target)
	if e != null and e.gone():
		return false
	return work.send(actor, target, value, file_id)


func mark_read(actor: String, desk: String, message: String) -> bool:
	if not may_use(actor, desk):
		return false
	var before := store.data.duplicate(true)
	return MessagesModule.mark_read(store, actor, message) and store.commit(before, day_index())


func request_project_update(actor: String, desk: String, target: String, project: String) -> String:
	if actor != BOSS or not may_use(actor, desk):
		return "Você não tem acesso a esta estação."
	return _resolve_project_update(target, project)


func talkable(target: String) -> bool:
	var e: Employee = sim.by_id.get(target)
	if e == null or e.status != "presente" or sim.day_over or not sim.pending_event.is_empty() or bool(sim.boss.get("offsite", false)):
		return false
	var p: Vector3 = sim.boss["pos"]
	var room := sim.layout.room_at(p)
	return room != "" and sim.layout.room_at(e.pos) == room and p.distance_squared_to(e.pos) <= 2.75 * 2.75 and not OfficePerception._private_room(sim.layout, room)


## Uma conversa presencial só expõe as entregas compartilhadas pelo interlocutor.
## Revalida o vínculo e a versão no envio, sem conceder acesso à estação dele.
func chat_deliveries(target: String) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if talkable(target):
		for row: Dictionary in work.files(BOSS):
			if row.active and row.kind == "delivery" and row.owner == target and row.get("peer") == BOSS:
				rows.append(row)
	return rows


func chat_delivery_available(target: String, project: String) -> bool:
	return talkable(target) and not sim.project_by_id(project).is_empty() and work._may_assign(project, target)


func chat_assign_delivery(target: String, project: String, instruction: String) -> Dictionary:
	if not talkable(target):
		return {}
	var e: Employee = sim.by_id[target]
	if sim.hour < e.chegada_h or (sim.hour >= e.saida_h and not e.hora_extra):
		return {}
	return work.assign(project, target, instruction)


func chat_review_delivery(target: String, snapshot: Dictionary, action: String, instruction: String) -> bool:
	for row: Dictionary in chat_deliveries(target):
		if row.id == snapshot.get("id") and row.project == snapshot.get("project") and row.status == snapshot.get("status") and row.revision == snapshot.get("revision"):
			return work.review(row.id, action, instruction)
	return false


## Etapas do contrato (agência e central): a pessoa aceita ou explica por que não assume.
func chat_delegate(target: String, project: String) -> Dictionary:
	if not talkable(target):
		return {"ok": false, "reply": "Chegue mais perto para combinar isso."}
	var declined := sim.offer_stage_delegation(sim.by_id[target], project)
	if declined != "":
		return {"ok": false, "reply": declined}
	var p := sim.project_by_id(project)
	return {"ok": true, "reply": "Pode deixar, assumo a etapa: %s. O prazo continua no dia %d." % [sim.agency_flow.phase(p).label, int(p.prazo_dia)]}


func chat_delegation_status(target: String, project: String) -> String:
	if not talkable(target):
		return "Chegue mais perto para conversar."
	var p := sim.project_by_id(project)
	if p.is_empty():
		return "Escolha primeiro um projeto da lista."
	var row := sim.agency_flow.delegation(p)
	if row.is_empty():
		return "Ninguém assumiu esta etapa ainda."
	if row.actor == target:
		return "Fui eu que assumi esta etapa."
	var owner: Employee = sim.by_id.get(row.actor)
	if owner != null and target in row.briefed:
		return owner.apelido + " me contou que assumiu esta etapa."
	return "Não me avisaram quem assumiu esta etapa."


func chat_project_update(target: String, project: String) -> String:
	if not talkable(target):
		return "A pessoa não está disponível para conversar agora."
	return _resolve_project_update(target, project, target)


func _resolve_project_update(target: String, project: String, viewer := "") -> String:
	var p := sim.project_by_id(project)
	if p.is_empty():
		return "Este projeto não está mais ativo."
	var e: Employee = sim.by_id.get(target)
	if e == null or e.status != "presente" or sim.hour < e.chegada_h or (sim.hour >= e.saida_h and not e.hora_extra):
		return "A pessoa está fora do expediente; nenhum pedido foi enviado."
	var key := "atualizar_projeto_" + project
	if e.vezes(key, sim.abs_min, 60.0) > 0:
		return "Você já pediu uma atualização recente deste projeto."
	var status := "confirmed"
	var reply := "%s — devolutiva do painel da equipe (dia %d, %s):\n%s" % [e.apelido, sim.day, sim.clock_text(), project_brief(project, viewer)]
	if e.v("simpatia") < 0.25:
		status = "refused"
		reply = "%s recusou preparar a devolutiva de %s." % [e.apelido, p["nome"]]
	elif e.ocupado_chefe or e.talking or e.v("estresse") >= 0.62:
		status = "deferred"
		reply = "%s pediu para você voltar mais tarde sobre %s." % [e.apelido, p["nome"]]
	# Reserva capacidade para o pedido e a resposta. Sem alterar estado se o armazenamento está cheio.
	if (store.data["messages"] as Array).size() + 2 > ComputerStore.LIMIT:
		return "A caixa de mensagens de trabalho está cheia."
	var before := store.data.duplicate(true)
	MessagesModule.append(store, BOSS, e.id, "Pedido de atualização: %s." % p["nome"], day_index(), sim.clock_text(), project, "requested")
	MessagesModule.append(store, e.id, BOSS, reply, day_index(), sim.clock_text(), project, status)
	if not store.commit(before, day_index()):
		return "A estação não conseguiu salvar o pedido."
	e.registrar(key, sim.abs_min)
	if status == "confirmed":
		e.add("estresse", 1.0)
	sim._feed(reply, "info", e.id)
	return reply



## Situação do contrato agora. Mensagens guardadas continuam com a data em que foram escritas.
func project_brief(project: String, viewer := "") -> String:
	for row: Dictionary in ProjectsModule.rows(sim):
		if row.id != project:
			continue
		var text := "%s · %s · %d%% entregue." % [row.title, row.due, roundi(float(row.progress) * 100.0)]
		var flow: Dictionary = row.get("workflow", {})
		if flow.is_empty():
			return text
		var given := sim.agency_flow.delegation(sim.project_by_id(project))
		if viewer != "" and not given.is_empty() and viewer != given.actor and viewer not in given.briefed:
			return text + "\nEtapa %d/%d: %s. Não me avisaram quem assumiu." % [flow.stage, flow.total, flow.label]
		text += "\nEtapa %d/%d: %s. %s." % [flow.stage, flow.total, flow.label, flow.note]
		if str(flow.assignee) != "":
			text += " Com %s." % flow.assignee
		return text
	return "Esse projeto não está mais ativo."


func minute_index() -> int:
	return clampi(floori(sim.hour * 60.0), 0, 1439)


func agenda_put(actor: String, desk: String, id: String, title: String, due_day: int, minute: int) -> Dictionary:
	if not may_use(actor, desk):
		return {}
	return _save_agenda(actor,id,title,due_day,minute)


func chat_agenda_put(target: String, title: String, minute: int, tomorrow := false) -> Dictionary:
	if not talkable(target):
		return {}
	return _save_agenda(BOSS,"",title,day_index() + int(tomorrow),minute)


func _save_agenda(actor: String,id: String,title: String,due_day: int,minute: int) -> Dictionary:
	if due_day < day_index() or due_day > day_index() + 90 or (due_day == day_index() and minute <= minute_index()):
		return {}
	var before := store.data.duplicate(true)
	var row := AgendaModule.put_entry(store, actor, id, title, due_day, minute)
	return row if not row.is_empty() and store.commit(before, day_index()) else {}


func agenda_delete(actor: String, desk: String, id: String) -> bool:
	if not may_use(actor, desk):
		return false
	var before := store.data.duplicate(true)
	return AgendaModule.delete_entry(store, actor, id) and store.commit(before, day_index())


func tick() -> void:
	var now := day_index() * 1440 + minute_index()
	if now == _checked_minute:
		return
	_checked_minute = now
	work.tick()
	var rows := AgendaModule.due(store, day_index(), minute_index())
	if rows.is_empty():
		return
	for row: Dictionary in rows:
		var actor := str(row.get("actor", ""))
		# Compromisso de colega não invade a agenda/avisos privados do jogador.
		if actor == BOSS:
			sim._feed("Agenda: " + str(row.get("title", "")))
	store.save(day_index())


func ticket_create(actor: String, desk: String, title: String) -> Dictionary:
	if not may_use(actor, desk):
		return {}
	var before := store.data.duplicate(true)
	var row := TicketsModule.create(store, actor, title, day_index(), sim.clock_text())
	return row if not row.is_empty() and store.commit(before, day_index()) else {}


func ticket_assign(actor: String, desk: String, id: String, target: String) -> bool:
	if not may_use(actor, desk):
		return false
	var e: Employee = sim.by_id.get(target)
	if target != BOSS and (e == null or e.gone()):
		return false
	var before := store.data.duplicate(true)
	return TicketsModule.assign(store, actor, id, target, day_index(), sim.clock_text()) and store.commit(before, day_index())


func ticket_status(actor: String, desk: String, id: String, state: String) -> bool:
	if not may_use(actor, desk):
		return false
	var before := store.data.duplicate(true)
	return TicketsModule.status(store, actor, id, state, day_index(), sim.clock_text()) and store.commit(before, day_index())


func screen_snapshot(desk: String, auxiliary := false) -> Dictionary:
	## O monitor público é uma projeção da atividade. A autorização para
	## operar aplicativos continua em may_use e nunca é concedida aqui.
	var gate: Object = _gate.get_ref()
	if gate == null:
		return {}
	if desk == DeskInteractions.OWN_DESK:
		return {"actor": BOSS, "state": 3 if may_use(BOSS, desk) else 2, "label": "Sua estação"}
	var e: Employee = gate.call("owner", desk)
	if e == null or e.status != "presente":
		return {"actor": "" if e == null else e.id, "state": 1, "label": "Estação desocupada"}
	var at_desk: bool = e.phase == "fazendo" and not e.moving and e.slot.get("owner", "") == desk
	if not at_desk:
		return {"actor": e.id, "state": 1, "label": e.apelido + " · Fora da mesa"}
	var frame := work.screen_frame(e, auxiliary)
	if not frame.has("app"):
		return {"actor": e.id, "state": 1, "label": e.apelido + " · Fora da mesa"}
	return {"actor": e.id, "state": 3, "app": frame.app, "activity": str(e.act.get("id", "")), "frame":frame,
		"label": e.apelido + " · " + str(frame.app)}
