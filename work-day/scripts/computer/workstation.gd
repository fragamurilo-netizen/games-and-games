extends RefCounted
## A jornada gera documentos e respostas somente enquanto a pessoa está no próprio posto.
## Uma cópia compartilhada é independente do original. Nunca há caminhos de disco nos registros.
const BOSS := "_chefe"
const FINAL := ["approved", "canceled"]
const WORK := "res://data/computer/workdesk.json"
const STATUS := {"queued": "Na fila", "working": "Em produção", "review": "Para revisar",
	"revise": "Correções pedidas", "approved": "Aprovada", "canceled": "Cancelada"}
var _sim: OfficeSim
var _store: ComputerStore
var _offset := 0
var _responses := {}
var portal := {}
var _screen: Dictionary = DB._read("computer/live_screen.json", {})
var _sent := {}


func setup(sim: OfficeSim, store: ComputerStore) -> void:
	_sim = sim
	_store = store
	_offset = int(store.data.day)
	var content: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(WORK))
	portal = content[sim.company.id]
	_responses = content.responses
	_sent.clear()


func _day() -> int:
	return _offset + _sim.day


func _lookup(id: String) -> Dictionary:
	for file: Dictionary in _store.data.files:
		if file.get("id") == id:
			return file
	return {}


func _room(section: String, amount := 1) -> bool:
	return (_store.data[section] as Array).size() + amount <= ComputerStore.LIMIT


func files(actor: String, project := "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for file: Dictionary in _store.data.files:
		if actor != file.get("owner") and (file.get("kind") == "draft" or actor != file.get("peer")):
			continue
		if not project.is_empty() and file.get("project") != project:
			continue
		var copy := file.duplicate(true)
		copy["active"] = not _sim.project_by_id(str(file.get("project", ""))).is_empty()
		out.push_front(copy)
	return out


func edit(actor: String, id: String, title: String, body: String, project: String) -> Dictionary:
	title = title.strip_edges()
	if title.is_empty() or title.length() > 72 or body.length() > 1600:
		return {}
	var file := _lookup(id)
	if id != "" and (file.get("owner") != actor or file.get("kind") != "draft"):
		return {}
	if not project.is_empty() and _sim.project_by_id(project).is_empty() and project != file.get("project"):
		return {}
	if id == "" and not _room("files"):
		return {}
	var before := _store.data.duplicate(true)
	if id == "":
		file = {"id": _store.new_id("doc"), "owner": actor, "kind": "draft", "revision": 0}
		_store.put("files", file)
	file.merge({"title": title, "body": body, "day": _day(), "clock": _sim.clock_text(),
		"revision": int(file.revision) + 1, "project": project}, true)
	return file.duplicate(true) if _store.commit(before, _day()) else {}


func erase(actor: String, id: String) -> bool:
	var file := _lookup(id)
	if file.get("owner") != actor or file.get("kind") != "draft":
		return false
	var before := _store.data.duplicate(true)
	_store.data.files.erase(file)
	return _store.commit(before, _day())


func _mail(sender: String, target: String, text: String, state: String, file := {}) -> void:
	MessagesModule.append(_store, sender, target, text, _day(), _sim.clock_text(), str(file.get("project", "")), state)
	if not file.is_empty():
		_store.data.messages.back()["file_id"] = file.id


func send(sender: String, target: String, body: String, id: String) -> bool:
	body = body.strip_edges()
	if not _room("messages") or sender == target or body.length() > 300 or (body.is_empty() and id == ""):
		return false
	var attachment := _lookup(id)
	if id != "" and (not _room("files") or attachment.get("owner") != sender or attachment.get("kind") != "draft"):
		return false
	var before := _store.data.duplicate(true)
	if id != "":
		attachment = attachment.duplicate(true)
		attachment.merge({"id": _store.new_id("copy"), "kind": "copy", "peer": target,
			"day": _day(), "clock": _sim.clock_text()}, true)
		_store.put("files", attachment)
		if body.is_empty():
			body = "Segue uma cópia de %s." % attachment.title
	_mail(sender, target, body, "queued" if sender == BOSS else "", attachment)
	return _store.commit(before, _day())


func _may_assign(project: String, target: String) -> bool:
	for row: Dictionary in _store.data.files:
		if row.get("kind") != "delivery" or row.get("status") == "canceled":
			continue
		if row.project == project and (row.status != "approved" or int(row.day) == _day()):
			return false
		if row.owner == target and not row.status in FINAL and not _sim.project_by_id(row.project).is_empty():
			return false
	return true


func assign(project: String, target: String, instruction: String, automatic := false) -> Dictionary:
	var p := _sim.project_by_id(project)
	var e: Employee = _sim.by_id.get(target)
	if p.is_empty() or e == null or e.gone() or e.mesa == "" or not _may_assign(project, target):
		return {}
	if not _room("files") or not _room("messages", 2):
		return {}
	var before := _store.data.duplicate(true)
	var text := instruction.strip_edges().left(180)
	var row := {"id": _store.new_id("work"), "kind": "delivery", "owner": target, "peer": BOSS,
		"title": "%s · %s" % [portal.document, p.cliente], "project": project, "project_name": p.nome,
		"day": _day(), "clock": _sim.clock_text(), "status": "queued", "revision": 0,
		"automatic": automatic, "instruction": text, "body": ""}
	_store.put("files", row)
	if not automatic:
		_mail(BOSS, target, str(_responses.requested).format({"project": p.nome, "instruction": text}), "assigned", row)
	return row.duplicate(true) if _store.commit(before, _day()) else {}


func review(id: String, decision: String, instruction: String) -> bool:
	var row := _lookup(id)
	if row.get("kind") != "delivery" or row.get("peer") != BOSS or row.status in FINAL:
		return false
	var before := _store.data.duplicate(true)
	if decision == "cancel":
		row.status = "canceled"
		return _store.commit(before, _day())
	var e: Employee = _sim.by_id.get(row.owner)
	if row.status != "review" or e == null or e.gone() or _sim.project_by_id(row.project).is_empty() or not _room("messages"):
		return false
	if not decision in ["approve", "revise"]:
		return false
	var approve := decision == "approve"
	if not approve and instruction.strip_edges().is_empty():
		return false
	row.status = "approved" if approve else "revise"
	row.day = _day()
	row.clock = _sim.clock_text()
	if not approve:
		row.instruction = instruction.strip_edges().left(180)
	var note := str(_responses.approved if approve else _responses.revision).format({
		"version": int(row.revision), "project": row.project_name, "instruction": row.instruction})
	_mail(BOSS, e.id, note, row.status, row)
	if not _store.commit(before, _day()):
		return false
	# O bônus só produz pontos no próximo trabalho real, pelo cálculo normal do OfficeSim.
	if approve:
		e.add("motivacao", 3.0)
		e.add("estresse", -2.0)
		e.acelera_ate = maxf(e.acelera_ate, _sim.abs_min + 30.0)
		_sim.report.fatos.append("Você aprovou a entrega de %s para %s." % [e.apelido, row.project_name])
	else:
		e.add("estresse", 1.0)
	_sim.ai.world.notice("pc_done" if approve else "pc_issue", e, {"project": row.project_name, "project_id": row.project, "target": BOSS if approve else e.id})
	return true


func _working(e: Employee) -> bool:
	return e != null and e.status == "presente" and not e.moving and e.phase == "fazendo" and e.doing("trabalhar") and not e.talking and not e.ocupado_chefe and e.mesa != "" and e.slot.get("owner") == e.mesa


func _read_related(e: Employee, id: String) -> void:
	for mail: Dictionary in _store.data.messages:
		if mail.to == e.id and mail.get("file_id") == id:
			mail.read = true


func _produce(e: Employee, row: Dictionary) -> bool:
	var before := _store.data.duplicate(true)
	if row.status != "working" or int(row.get("work_day", 0)) != _day():
		_read_related(e, row.id)
		row.status = "working"
		row.work_day = _day()
		row.finish = e.trabalho_min_hoje + (8.0 if int(row.revision) > 0 else 12.0)
		return _store.commit(before, _day())
	if e.trabalho_min_hoje < float(row.finish) or not _room("messages"):
		return false
	row.revision = int(row.revision) + 1
	row.status = "review"
	row.day = _day()
	row.clock = _sim.clock_text()
	var paragraph := str(portal.revision if int(row.revision) > 1 else portal.sample)
	var p := _sim.project_by_id(row.project)
	var percent := roundi(100.0 * float(p.feito) / maxf(1.0, float(p.pontos)))
	row.body = "%s\n%s    /    Prazo dia %02d    /    %d%% concluído na entrega\n\n%s\n\n%s\n\n%s    /    %s" % [row.project_name, p.cliente,
		int(p.prazo_dia), percent, paragraph, "\n".join(PackedStringArray(portal.checks)), e.nome, e.cargo]
	var text := str(_responses.submitted).format({"version": int(row.revision), "project": row.project_name})
	_mail(e.id, BOSS, text, "review", row)
	if not _store.commit(before, _day()):
		return false
	_sim._feed("%s enviou uma entrega para revisão no computador." % e.apelido, "info", e.id)
	_sim.ai.world.notice("pc_sent", e, {"project": row.project_name, "project_id": row.project, "target": BOSS})
	return true


func _reply_kind(e: Employee) -> String:
	return "busy" if e.v("estresse") >= 0.65 else ("focused" if e.t("disciplina") > 0.55 else "regular")


func _answer(e: Employee, row: Dictionary) -> bool:
	if not _room("messages"):
		return false
	var key := _reply_kind(e)
	var file := _lookup(str(row.get("file_id", "")))
	var text := str(_responses[key])
	if file.get("peer") == e.id and file.get("kind") == "copy":
		text = str(_responses.file).format({"file": file.title})
	var before := _store.data.duplicate(true)
	row.read = true
	row.state = "received"
	_mail(e.id, BOSS, text, "receipt")
	if not _store.commit(before, _day()):
		return false
	# Apenas o tipo de recibo e sua hora. O nome do anexo pode conter dados pessoais.
	_sent[e.id] = {"day": _day(), "start": e.trabalho_min_hoje, "time": _sim.clock_text(),
		"reply": key, "attachment": file.get("kind") == "copy"}
	return true


func _service(e: Employee, row: Dictionary) -> bool:
	var opening: bool = row.status == "open" or row.get("working_id") != e.id or int(row.get("work_day", 0)) != _day()
	if not opening and e.trabalho_min_hoje < float(row.finish):
		return false
	var before := _store.data.duplicate(true)
	if opening:
		row.working_id = e.id
		row.work_day = _day()
		row.finish = e.trabalho_min_hoje + 10.0
		if row.status == "open":
			TicketsModule.status(_store, e.id, row.id, "doing", _day(), _sim.clock_text())
	else:
		TicketsModule.status(_store, e.id, row.id, "resolved", _day(), _sim.clock_text())
	if not _store.commit(before, _day()):
		return false
	if not opening:
		_sim._feed("%s resolveu um chamado de suporte." % e.apelido, "bom", e.id)
	return true


func tick() -> void:
	if _sim.day_over or not _sim.pending_event.is_empty():
		return
	# Só uma transição por pessoa e por minuto de jogo.
	var occupied := {}
	for mail: Dictionary in _store.data.messages.duplicate():
		if mail.get("from") != BOSS or occupied.has(mail.to):
			continue
		var e: Employee = _sim.by_id.get(mail.to)
		if not _working(e):
			continue
		if mail.get("state") == "queued" and _answer(e, mail):
			occupied[e.id] = true
		elif not mail.read and mail.get("state") in ["approved", "requested"]:
			var before := _store.data.duplicate(true)
			mail.read = true
			if not _store.commit(before, _day()):
				return
	for ticket: Dictionary in _store.data.tickets:
		if ticket.get("assigned", "") == "" or ticket.get("status") == "resolved" or occupied.has(ticket.assigned):
			continue
		var e: Employee = _sim.by_id.get(ticket.assigned)
		if _working(e):
			_service(e, ticket)
			occupied[e.id] = true
	var may_start := _room("messages", 14) and _room("files", 7)
	for row: Dictionary in _store.data.files:
		if row.get("kind") != "delivery":
			continue
		if row.get("automatic", false) and int(row.day) == _day():
			may_start = false
		if not row.status in ["queued", "working", "revise"] or _sim.project_by_id(row.project).is_empty():
			continue
		var e: Employee = _sim.by_id.get(row.owner)
		if _working(e) and not occupied.has(e.id):
			if row.status != "working" or int(row.work_day) != _day() or e.trabalho_min_hoje >= float(row.finish):
				_produce(e, row)
			occupied[e.id] = true
	if may_start and not _sim.projects.is_empty():
		var project := str(_sim.projects[0].id)
		for e: Employee in _sim.staff:
			if not occupied.has(e.id) and _working(e) and e.trabalho_min_hoje >= 20.0 and _may_assign(project, e.id):
				assign(project, e.id, "", true)
				break


func active_app(e: Employee) -> String:
	return str(screen_frame(e).get("app", portal.app))


## Projeção de leitura independente da permissão de operação. A tela nunca
## recebe o registro original, títulos privados, anexos, instruções ou anotações.
enum View { OFF, PROJECT, MAIL, SUPPORT, EDIT, REVIEW, BREAK, WEB }


func _app(frame: Dictionary, mode: View, layout: String) -> Dictionary:
	frame.mode = mode
	frame.layout = layout
	frame.app = _screen.apps[layout]
	return frame


func _workspace(e: Employee) -> String:
	var job := e.cargo.to_lower()
	for key: String in _screen.jobs:
		for match_text: String in _screen.jobs[key]:
			if job.contains(match_text):
				if key == "brief" and _sim.company.id == "advocacia":
					return "legal"
				return key
	return _screen.default[_sim.company.id]


func _project(p: Dictionary) -> Dictionary:
	return {"project": str(p.nome), "client": str(p.cliente), "due": int(p.prazo_dia),
		"done": float(p.feito), "goal": float(p.pontos), "serial": str(p.id).get_slice("_", 2),
		"progress": clampf(float(p.feito) / maxf(1.0, float(p.pontos)), 0.0, 1.0)}


func _project_list(e: Employee, frame: Dictionary, layout: String) -> Dictionary:
	var rows := []
	for project: Dictionary in _sim.projects:
		rows.append(_project(project))
	var tasks := [0, 0, 0]
	for task: Dictionary in _store.data.tasks:
		if task.get("actor") == e.id and not _sim.project_by_id(str(task.get("project", ""))).is_empty():
			var i := ProjectsModule.STATES.find(task.get("state"))
			if i >= 0:
				tasks[i] += 1
	frame.rows = rows
	frame.tasks = tasks
	frame.points = e.produzido_hoje
	if not rows.is_empty():
		frame.merge(rows[0], true)
	return _app(frame, View.PROJECT, layout)


func _mail_frame(e: Employee, frame: Dictionary, pending: Dictionary) -> Dictionary:
	var sent := pending.is_empty()
	var receipt: Dictionary = _sent.get(e.id, {})
	var key := str(receipt.reply) if sent else _reply_kind(e)
	frame.sent = sent
	frame.time = receipt.time if sent else str(pending.get("clock", ""))
	frame.attachment = receipt.attachment if sent else pending.has("file_id")
	frame.reply = str(_screen.attached if frame.attachment else _responses[key])
	frame.progress = 1.0 if sent else fposmod(frame.clock, 1.0)
	return _app(frame, View.MAIL, "mail")


func _support(e: Employee, frame: Dictionary) -> bool:
	var waiting := 0
	var resolved := 0
	var current := {}
	for ticket: Dictionary in _store.data.tickets:
		if ticket.get("assigned", "") != e.id:
			continue
		if ticket.get("status") == "resolved":
			resolved += 1
			continue
		if current.is_empty():
			current = ticket
		else:
			waiting += 1
	if current.is_empty():
		return false
	frame.waiting = waiting
	frame.resolved = resolved
	frame.number = str(int(str(current.id).get_slice("_", 1))).pad_zeros(3)
	var history: Array = current.get("history", [])
	frame.time = str(history[0].get("clock", "")) if not history.is_empty() else ""
	frame.state = str(TicketsModule.LABELS.get(current.get("status"), ""))
	if current.get("working_id") == e.id and int(current.get("work_day", 0)) == _day():
		frame.progress = clampf(1.0 - (float(current.finish) - frame.clock) / 10.0, 0.0, 1.0)
	_app(frame, View.SUPPORT, "ticket")
	return true


func screen_frame(e: Employee, auxiliary := false) -> Dictionary:
	if e == null or e.status != "presente" or e.moving or e.phase != "fazendo" or e.mesa.is_empty() or e.slot.get("owner") != e.mesa:
		return {"mode": View.OFF}
	# O que a pessoa abriu no lugar do trabalho. O segundo monitor segue com a planilha.
	var other := {} if auxiliary else _sim.pcs.frame(e)
	if not other.is_empty():
		other.mode = View.WEB if other.has("layout") else View.OFF
		return other
	var clock := float(e.trabalho_min_hoje)
	var frame := {"clock": clock, "progress": 0.0, "user": e.apelido, "job": e.cargo, "day": _sim.day,
		"auxiliary": auxiliary, "variant": absi(hash(e.id)) % 12}
	if not _working(e) or _sim.day_over or not _sim.pending_event.is_empty():
		frame.label = _screen.talk if e.talking or e.ocupado_chefe else _screen.away
		return _app(frame, View.BREAK, "break")
	if auxiliary:
		return _project_list(e, frame, "sheet")
	for mail: Dictionary in _store.data.messages:
		if mail.get("to") == e.id and mail.get("from") == BOSS and mail.get("state") == "queued":
			return _mail_frame(e, frame, mail)
	if _support(e, frame):
		return frame
	for row: Dictionary in _store.data.files:
		if row.get("owner") != e.id or row.get("kind") != "delivery" or row.status in FINAL:
			continue
		var p := _sim.project_by_id(row.project)
		if p.is_empty():
			continue
		frame.merge(_project(p), true)
		frame.version = int(row.revision)
		frame.project_progress = frame.progress
		frame.number = str(int(str(row.id).get_slice("_", 1))).pad_zeros(3)
		if row.status == "review":
			frame.progress = 1.0
			frame.time = str(row.clock)
			return _app(frame, View.REVIEW, "review")
		frame.progress = 0.0
		frame.version += 1
		frame.started = row.status == "working" and int(row.get("work_day", 0)) == _day()
		if frame.started:
			var minutes := 12.0 if frame.version == 1 else 8.0
			frame.progress = clampf(1.0 - (float(row.finish) - clock) / minutes, 0.0, 1.0)
		return _app(frame, View.EDIT, "edit")
	var last: Dictionary = _sent.get(e.id, {})
	if last.get("day") == _day() and clock - float(last.start) < 2.0:
		return _mail_frame(e, frame, {})
	if _sim.projects.is_empty():
		return _app(frame, View.PROJECT, "empty")
	var layout := _workspace(e)
	if layout == "board":
		return _project_list(e, frame, layout)
	frame.merge(_project(_sim.projects[0]), true)
	return _app(frame, View.PROJECT, layout)
