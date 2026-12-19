class_name ComputerSystem
extends RefCounted
## Fachada offline dos aplicativos. O simulador verifica identidade/empresa/estado.
## Guardamos WeakRef da portaria da mesa para não criar ciclo e revalidamos a cada comando.
const BOSS := "_chefe"
const STATION_STAGE_LABELS := {
	"entrada": "Briefing", "criacao": "Criação", "revisao": "Revisão", "entrega": "Entrega",
	"protocolo": "Protocolo", "analise": "Parecer", "revisao_juridica": "Revisão jurídica",
	"triagem": "Triagem", "escalacao": "Supervisão", "resolucao": "Retorno",
}

var store := ComputerStore.new()
var sim: OfficeSim
var _gate: WeakRef
var _offset := 0
var _checked_minute := -1
var last_error := ""


func setup(s: OfficeSim, access_gate: Object, persist: bool) -> void:
	sim = s
	_gate = weakref(access_gate)
	store.open_company(str(s.company["id"]), persist)
	# O relógio salvo é uma âncora, não mais um total para somar a cada abertura.
	var anchor := int(store.data.get("sim_day", 0))
	_offset = maxi(0, int(store.data["day"]) - (mini(anchor, sim.day) if anchor > 0 else sim.day))


func day_index() -> int:
	return _offset + sim.day


func may_use(actor: String, desk: String) -> bool:
	last_error = ""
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


func _mutate(action: Callable) -> Variant:
	## Nenhum app confirma uma alteração que não conseguiu persistir.
	last_error = ""
	var before := store.data.duplicate(true)
	var result: Variant = action.call()
	var accepted: bool = not result.is_empty() if result is Dictionary else result == true
	if not accepted:
		store.data = before
		return result
	if store.save(day_index(), sim.day):
		return result
	store.data = before
	last_error = "Não foi possível salvar. Nada foi alterado; tente novamente."
	return {} if result is Dictionary else false


func add_task(actor: String, desk: String, project: String, title: String) -> Dictionary:
	if not may_use(actor, desk): return {}
	return _mutate(func() -> Dictionary: return ProjectsModule.add_task(sim, store, actor, project, title))


func update_task(actor: String, desk: String, project: String, task: String, state: String) -> bool:
	if not may_use(actor, desk): return false
	return _mutate(func() -> bool: return ProjectsModule.move_task(sim, store, actor, project, task, state))


func send_message(actor: String, desk: String, target: String, value: String) -> bool:
	if not may_use(actor, desk) or (target != BOSS and not sim.by_id.has(target)): return false
	var e: Employee = sim.by_id.get(target)
	if e != null and e.gone(): return false
	return _mutate(func() -> bool: return MessagesModule.append(store, actor, target, value, day_index(), sim.clock_text()))


func mark_read(actor: String, desk: String, message: String) -> bool:
	if not may_use(actor, desk): return false
	return _mutate(func() -> bool: return MessagesModule.mark_read(store, actor, message))


func save_note(actor: String, desk: String, key: String, value: String) -> bool:
	if not may_use(actor, desk): return false
	return _mutate(func() -> bool:
		store.data["notes"][key] = value.strip_edges().substr(0, 600)
		return true)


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


func chat_delegate(target:String,project:String)->Dictionary:
	if not talkable(target):return {"ok":false,"reply":"Aproxime-se para propor uma delegação."}
	var person:Employee=sim.by_id[target]
	var declined:=sim.offer_stage_delegation(person,project)
	if declined!="":return {"ok":false,"reply":declined}
	if sim.company.id=="atendimento":
		var p:=sim.project_by_id(project)
		var spec:=sim.agency_flow.phase(p)
		var desk:="na minha baia" if bool(spec.get("desk",false)) else "na sala de treinamento, com a supervisão"
		return {"ok":true,"reply":"Aceito assumir a etapa: %s. Faço a conferência %s. O prazo continua no dia %d." % [spec["label"],desk,int(p["prazo_dia"])]}
	return {"ok":true,"reply":"Aceito assumir a etapa. Ainda preciso validá-la no posto. O prazo do cliente não muda e a decisão é salva no fim do expediente."}

func chat_delegation_status(target:String,project:String)->String:
	if not talkable(target):return "Aproxime-se para conversar."
	var p:=sim.project_by_id(project)
	if p.is_empty():return "Selecione um projeto ativo primeiro."
	var row:=sim.agency_flow.delegation(p)
	if row.is_empty():return "Não há delegação ativa nesta etapa."
	if row["actor"]==target:return "Eu assumi esta etapa."
	if target in row["briefed"]:
		var owner:Employee=sim.by_id.get(row["actor"])
		if owner!=null:return owner.apelido+" me contou que assumiu esta etapa."
	return "Não recebi a confirmação de quem assumiu esta etapa."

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
	var reply := "%s — devolutiva do painel da equipe (dia %d, %s):\n%s" % [e.apelido, sim.day, sim.clock_text(), project_brief(project,viewer)]
	if e.v("simpatia") < 0.25:
		status = "refused"
		reply = "%s recusou preparar a devolutiva de %s." % [e.apelido, p["nome"]]
	elif e.ocupado_chefe or e.talking or e.v("estresse") >= 0.62:
		status = "deferred"
		reply = "%s pediu para você voltar mais tarde sobre %s." % [e.apelido, p["nome"]]
	# Reserva capacidade para o pedido e a resposta. Sem alterar estado se o armazenamento está cheio.
	if (store.data["messages"] as Array).size() + 2 > ComputerStore.LIMIT:
		return "A caixa de mensagens de trabalho está cheia."
	var committed: bool = _mutate(func() -> bool:
		return MessagesModule.append(store, BOSS, e.id, "Pedido de atualização: %s." % p["nome"], day_index(), sim.clock_text(), project, "requested") and MessagesModule.append(store, e.id, BOSS, reply, day_index(), sim.clock_text(), project, status))
	if not committed:
		return last_error
	e.registrar(key, sim.abs_min)
	if status == "confirmed":
		e.add("estresse", 1.0)
	sim._feed(reply, "info", e.id)
	return reply



func project_brief(project: String, viewer := "") -> String:
	# Consulta o estado atual; mensagens salvas continuam snapshots datados.
	for row: Dictionary in ProjectsModule.rows(sim):
		if row.id != project:
			continue
		var text := "%s · %s · %d%% entregue." % [row.title, row.due, roundi(float(row.progress) * 100.0)]
		var flow: Dictionary = row.get("workflow", {})
		if not flow.is_empty():
			var change:=sim.agency_flow.delegation(sim.project_by_id(project))
			if viewer!="" and not change.is_empty() and viewer!=change["actor"] and viewer not in change["briefed"]:
				return text + "\nEtapa %d/%d: %s. Não recebi a confirmação da delegação." % [flow.stage,flow.total,flow.label]
			text += "\nEtapa %d/%d: %s. %s." % [flow.stage, flow.total, flow.label, flow.note]
			var assignee := str(flow.get("assignee", ""))
			text += " Etapa delegada a " + str(flow["delegated_to"]) + "." if not str(flow.get("delegated_to","")).is_empty() else (" Responsável pela validação: " + assignee + "." if not assignee.is_empty() else " Sem responsável reservado para a validação agora.")
		return text
	return "O projeto que selecionamos não está mais ativo."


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
	return _mutate(func() -> Dictionary: return AgendaModule.put_entry(store, actor, id, title, due_day, minute))


func agenda_delete(actor: String, desk: String, id: String) -> bool:
	if not may_use(actor, desk): return false
	return _mutate(func() -> bool: return AgendaModule.delete_entry(store, actor, id))


func tick() -> void:
	var now := day_index() * 1440 + minute_index()
	if now == _checked_minute: return
	_checked_minute = now
	var before := store.data.duplicate(true)
	var rows := AgendaModule.due(store, day_index(), minute_index())
	if rows.is_empty() and int(store.data.get("sim_day", 0)) == sim.day: return
	if not store.save(day_index(), sim.day):
		store.data = before
		last_error = "Não foi possível salvar os lembretes. A agenda tentará novamente."
		return
	for row: Dictionary in rows:
		if str(row.get("actor", "")) == BOSS:
			sim._feed("Agenda: " + str(row.get("title", "")))


func ticket_create(actor: String, desk: String, title: String) -> Dictionary:
	if not may_use(actor, desk): return {}
	return _mutate(func() -> Dictionary: return TicketsModule.create(store, actor, title, day_index(), sim.clock_text()))


func ticket_assign(actor: String, desk: String, id: String, target: String) -> bool:
	if not may_use(actor, desk): return false
	var e: Employee = sim.by_id.get(target)
	if target != BOSS and (e == null or e.gone()): return false
	return _mutate(func() -> bool: return TicketsModule.assign(store, actor, id, target, day_index(), sim.clock_text()))


func ticket_status(actor: String, desk: String, id: String, state: String) -> bool:
	if not may_use(actor, desk): return false
	return _mutate(func() -> bool: return TicketsModule.status(store, actor, id, state, day_index(), sim.clock_text()))


func screen_snapshot(desk: String) -> Dictionary:
	## Resumo de trabalho ao vivo; não consulta mensagens, notas ou tarefas privadas.
	var gate: Object = _gate.get_ref()
	if gate == null:
		return {}
	if desk == DeskInteractions.OWN_DESK:
		return {"actor": BOSS, "state": 3 if may_use(BOSS, desk) else 2, "label": "Sua estação"}
	var e: Employee = gate.call("owner", desk)
	if e == null or e.status != "presente":
		return {"actor": "" if e == null else e.id, "state": 1, "label": "Estação desocupada"}
	var at_desk: bool = e.phase == "fazendo" and not e.moving and e.slot.get("owner", "") == desk and e.pos.distance_squared_to(e.slot.get("pos", Vector3.INF)) <= 0.20 * 0.20
	if not at_desk:
		return {"actor": e.id, "state": 1, "label": e.apelido + " · Fora da mesa"}
	var permitted := may_use(BOSS, desk)
	if not permitted:
		return {"actor": e.id, "state": 2, "label": e.apelido + " · Tela bloqueada"}
	if e.ocupado_chefe or e.talking or e.partner != null:
		return {"actor": e.id, "state": 1, "label": e.apelido + " · Em conversa"}
	if e.doing("agency_phase"):
		var p := sim.project_by_id(str(e.act.get("agency_project", "")))
		if p.is_empty() or not sim._agency_valid(e):
			return {"actor": e.id, "state": 1, "label": e.apelido + " · Aguardando tarefa válida"}
		var flow := sim.agency_flow.pc_row(p, sim.by_id)
		return {"actor": e.id, "state": 3, "app": "Projetos", "activity": "agency_phase",
			"project_id": str(p["id"]), "project_title": str(p["nome"]),
			"stage": str(flow.get("label", e.act.get("nome", "Trabalho"))),
			"progress": clampf(float(p.get("feito", 0)) / maxf(1.0, float(p.get("pontos", 1))), 0, 1),
			"label": e.apelido + " · " + str(STATION_STAGE_LABELS.get(sim.agency_flow.phase(p).get("id", ""), "Projetos"))}
	if not e.doing("trabalhar"):
		return {"actor": e.id, "state": 1, "label": e.apelido + " · Em outra atividade"}
	return {"actor": e.id, "state": 3, "app": "Projetos", "activity": "trabalhar", "stage": "Produção da equipe", "label": e.apelido + " · Projetos"}
