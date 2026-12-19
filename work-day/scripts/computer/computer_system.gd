class_name ComputerSystem
extends RefCounted
## Fachada offline dos aplicativos. O simulador verifica identidade/empresa/estado.
## Guardamos WeakRef da portaria da mesa para não criar ciclo e revalidamos a cada comando.
const BOSS := "_chefe"

var store := ComputerStore.new()
var sim: OfficeSim
var _gate: WeakRef
var _offset := 0
var _checked_minute := -1


func setup(s: OfficeSim, access_gate: Object, persist: bool) -> void:
	sim = s
	_checked_minute = -1
	_gate = weakref(access_gate)
	store.open_company(str(s.company["id"]), persist)
	_offset = int(store.data["day"])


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
	return e != null and e.status == "presente" and e.mesa == desk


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
	return []


func add_task(actor: String, desk: String, project: String, title: String) -> Dictionary:
	if not may_use(actor, desk):
		return {}
	var task := ProjectsModule.add_task(sim, store, actor, project, title)
	if not task.is_empty():
		store.save(day_index())
	return task


func update_task(actor: String, desk: String, project: String, task: String, state: String) -> bool:
	if not may_use(actor, desk) or not ProjectsModule.move_task(sim, store, actor, project, task, state):
		return false
	store.save(day_index())
	return true


func send_message(actor: String, desk: String, target: String, value: String) -> bool:
	if not may_use(actor, desk) or (target != BOSS and not sim.by_id.has(target)):
		return false
	var e: Employee = sim.by_id.get(target)
	if e != null and e.gone():
		return false
	if not MessagesModule.append(store, actor, target, value, day_index(), sim.clock_text()):
		return false
	store.save(day_index())
	return true


func mark_read(actor: String, desk: String, message: String) -> bool:
	if not may_use(actor, desk) or not MessagesModule.mark_read(store, actor, message):
		return false
	store.save(day_index())
	return true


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


func chat_project_update(target: String, project: String) -> String:
	if not talkable(target):
		return "A pessoa não está disponível para conversar agora."
	return _resolve_project_update(target, project)


func _resolve_project_update(target: String, project: String) -> String:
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
	var reply := "%s confirmou o andamento de %s." % [e.apelido, p["nome"]]
	if e.v("simpatia") < 0.25:
		status = "refused"
		reply = "%s recusou preparar a devolutiva de %s." % [e.apelido, p["nome"]]
	elif e.ocupado_chefe or e.talking or e.v("estresse") >= 0.62:
		status = "deferred"
		reply = "%s pediu para você voltar mais tarde sobre %s." % [e.apelido, p["nome"]]
	# Reserva capacidade para o pedido e a resposta. Sem alterar estado se o armazenamento está cheio.
	if (store.data["messages"] as Array).size() + 2 > ComputerStore.LIMIT:
		return "A caixa de mensagens de trabalho está cheia."
	MessagesModule.append(store, BOSS, e.id, "Pedido de atualização: %s." % p["nome"], day_index(), sim.clock_text(), project, "requested")
	MessagesModule.append(store, e.id, BOSS, reply, day_index(), sim.clock_text(), project, status)
	e.registrar(key, sim.abs_min)
	if status == "confirmed":
		e.add("estresse", 1.0)
	sim._feed(reply, "info", e.id)
	store.save(day_index())
	return reply



func minute_index() -> int:
	return clampi(floori(sim.hour * 60.0), 0, 1439)


func agenda_put(actor: String, desk: String, id: String, title: String, due_day: int, minute: int) -> Dictionary:
	if not may_use(actor, desk):
		return {}
	return _save_agenda(actor,id,title,due_day,minute)


func chat_agenda_put(target: String, title: String, minute: int) -> Dictionary:
	if not talkable(target):
		return {}
	return _save_agenda(BOSS,"",title,day_index(),minute)


func _save_agenda(actor: String,id: String,title: String,due_day: int,minute: int) -> Dictionary:
	if due_day < day_index() or due_day > day_index() + 90 or (due_day == day_index() and minute <= minute_index()):
		return {}
	var row := AgendaModule.put_entry(store, actor, id, title, due_day, minute)
	if not row.is_empty():
		store.save(day_index())
	return row


func agenda_delete(actor: String, desk: String, id: String) -> bool:
	if not may_use(actor, desk) or not AgendaModule.delete_entry(store, actor, id):
		return false
	store.save(day_index())
	return true


func tick() -> void:
	var now := day_index() * 1440 + minute_index()
	if now == _checked_minute:
		return
	_checked_minute = now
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
	var row := TicketsModule.create(store, actor, title, day_index(), sim.clock_text())
	if not row.is_empty():
		store.save(day_index())
	return row


func ticket_assign(actor: String, desk: String, id: String, target: String) -> bool:
	if not may_use(actor, desk):
		return false
	var e: Employee = sim.by_id.get(target)
	if target != BOSS and (e == null or e.gone()):
		return false
	if not TicketsModule.assign(store, actor, id, target, day_index(), sim.clock_text()):
		return false
	store.save(day_index())
	return true


func ticket_status(actor: String, desk: String, id: String, state: String) -> bool:
	if not may_use(actor, desk) or not TicketsModule.status(store, actor, id, state, day_index(), sim.clock_text()):
		return false
	store.save(day_index())
	return true


func screen_snapshot(desk: String) -> Dictionary:
	## A projeção aponta para o mesmo id do dono, sem consultar mensagem, nota, tarefa ou conteúdo.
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
	var permitted := may_use(BOSS, desk)
	if not permitted:
		return {"actor": e.id, "state": 2, "label": e.apelido + " · Tela bloqueada"}
	if not e.doing("trabalhar"):
		return {"actor": e.id, "state": 1, "label": e.apelido + " · Em outra atividade"}
	return {"actor": e.id, "state": 3, "app": "Projetos", "activity": "trabalhar", "label": e.apelido + " · Projetos"}
