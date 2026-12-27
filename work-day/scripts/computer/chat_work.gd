extends RefCounted
## A conversa guarda uma proposta, nunca a autorização para executá-la.
## A entrega, a versão e o progresso pertencem exclusivamente à estação.
const CONTENT := "res://data/computer/chat_work.json"
const FINISHED := ["approved", "canceled"]
const ACTIONS := {"approve": "approve", "adjust": "revise", "cancel": "cancel"}
const RESULTS := {"assign": ["entrega_delegada", "assigned"], "approve": ["entrega_aprovada", "accepted"],
	"adjust": ["entrega_ajustes", "adjusted"], "cancel": ["entrega_cancelada", "cancelled"]}
static var _data: Dictionary = {}
var _pc: ComputerSystem
var _target := ""
var _draft := {}


func setup(pc: ComputerSystem, id: String) -> void:
	_pc = pc
	_target = id
	cancel()
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(CONTENT))


func pending() -> bool:
	return not _draft.is_empty()


func cancel() -> void:
	_draft = {}


func _say(key: String, fields := {}) -> String:
	return str(_data.lines[key]).format(fields)


func _answer(intent: String, reply: String, project := "", choices := [], effect := "") -> Dictionary:
	return {"intent":intent, "reply":reply, "project":project, "end":false, "choices":choices, "effect":effect}


func _options(keys: Array) -> Array:
	var out := []
	for key: String in keys:
		out.append(_data.choices[key])
	return out


func _choices(row: Dictionary) -> Array:
	match str(row.get("status", "")):
		"review":
			return _options(["show", "approve", "adjust", "cancel"])
		"queued", "working", "revise":
			return _options(["show", "cancel"])
	return _options(["assign"])


func suggestions() -> Array:
	if _pc == null or not _pc.talkable(_target):
		return []
	match str(_draft.get("step", "")):
		"choose":
			var out := []
			for i in _draft.ids.size():
				out.append(str(_data.choices.project).format({"n":i + 1}))
			return out + _options(["stop"])
		"detail":
			return [_pc.work.portal.checks[0], _pc.work.portal.checks[1], _data.choices.stop]
		"confirm":
			return _options(["yes", "stop"])
	return _choices(_current())


## Só retorna a última versão deste interlocutor. Uma entrega aberta tem
## prioridade sobre o histórico quando não há projeto indicado.
func _current(project := "") -> Dictionary:
	var last := {}
	for row: Dictionary in _pc.chat_deliveries(_target):
		if project != "":
			if row.project == project:
				return row
		elif row.status not in FINISHED:
			return row
		elif last.is_empty():
			last = row
	return last


static func _norm(text: String) -> String:
	return IntentParser.normalize(text.replace("nº", "numero ").replace("n°", "numero ")).replace(":", " ").strip_edges()


static func _includes(text: String, words: Array) -> bool:
	var padded := " " + text + " "
	for term: String in words:
		if padded.contains(" " + term + " "):
			return true
	return false


func _has(text: String, key: String) -> bool:
	return _includes(text, _data.terms[key])


func _intent(text: String, named: bool, has_job: bool) -> String:
	var job := _has(text, "job")
	var subject := job or named or _has(text, "subjects")
	var approve := _has(text, "approve") and (subject or has_job)
	var adjust := _has(text, "short_adjust") or (_has(text, "adjust") and (subject or (has_job and _has(text, "clear_adjust"))))
	var stop := _has(text, "cancel") and (job or (has_job and subject))
	var assign := (_has(text, "assign") and subject) or _has(text, "clear_assign")
	if adjust and _includes(text, ["faca ajustes", "fazer ajustes"]):
		assign = false
	if int(approve) + int(adjust) + int(stop) + int(assign) > 1:
		return "mixed"
	if approve:
		return "approve"
	if adjust:
		return "adjust"
	if stop:
		return "cancel"
	if assign:
		return "assign"
	if (job and _has(text, "show")) or (text in _data.terms.bare_show and (job or has_job)):
		return "show"
	return ""


## As opções numeradas ficam vinculadas aos IDs mostrados. Uma mudança na
## ordem de prazos entre as duas falas não redireciona o pedido.
func _projects() -> Array:
	if _draft.get("step") == "choose":
		return _draft.ids
	var ids := []
	for p: Dictionary in _pc.sim.projects:
		ids.append(p.id)
	return ids


func _name(text: String) -> Array:
	var names := []
	var clients := []
	var fragments := []
	for p: Dictionary in _pc.sim.projects:
		var title := _norm(p.nome)
		if _includes(text, [title]):
			names.append(p.id)
		elif _includes(text, [_norm(p.cliente)]):
			clients.append(p.id)
			continue
		else:
			for word: String in title.split(" ", false):
				if (word.length() >= 4 or word == "sac") and _includes(text, [word]):
					fragments.append(p.id)
					break
		if _includes(text, [_norm(p.cliente)]):
			clients.append(p.id)
	if not names.is_empty() and not clients.is_empty():
		var matches := names.filter(func(id: String) -> bool: return id in clients)
		return matches if not matches.is_empty() else names + clients
	return names if not names.is_empty() else (clients if not clients.is_empty() else fragments)


func project_number(text: String) -> int:
	return _number(_norm(text), false)


func _number(text: String, standalone: bool) -> int:
	var words := text.split(" ", false)
	var number := -1
	for i in words.size():
		var explicit := i > 0 and words[i - 1] in ["projeto", "entrega", "opcao", "numero"]
		var n := -1
		if words[i].is_valid_int() and (standalone or explicit or number != -1):
			n = int(words[i])
		else:
			for j in _data.terms.ordinal.size():
				if words[i] in _data.terms.ordinal[j] and (explicit or words.size() == 1 or (words[i] != "um" and standalone)):
					n = j + 1
					break
		if n == -1:
			continue
		if number != -1 and n != number:
			return 0
		number = n
	return number


func _choose(action: String, note: String, invalid: bool) -> Dictionary:
	var ids := []
	var labels := PackedStringArray()
	for row: Dictionary in ProjectsModule.rows(_pc.sim):
		ids.append(row.id)
		labels.append(_say("option", {"n":ids.size(), "title":row.title}))
	if ids.is_empty():
		cancel()
		return _answer("entrega_recusada", _say("empty"))
	_draft = {"step":"choose", "ids":ids, "action":action, "note":note, "day":_pc.day_index()}
	var line := _say("invalid" if invalid else "choose")
	return _answer("escolher_projeto", line + "\n" + "\n".join(labels), "", suggestions())


func _fields(project: String, row: Dictionary, note := "") -> Dictionary:
	var p := _pc.sim.project_by_id(project)
	return {"title":"%s · %s" % [p.nome, p.cliente], "document":_pc.work.portal.document,
		"v":int(row.get("revision", 0)), "note":note}


func _status(project: String, row: Dictionary) -> Dictionary:
	var key := str(row.get("status", "none"))
	var fields := _fields(project, row, str(row.get("instruction", "")))
	if key == "working":
		if int(row.get("work_day", 0)) != _pc.day_index():
			key = "waiting"
		else:
			var e: Employee = _pc.sim.by_id[_target]
			fields.left = maxi(0, ceili(float(row.finish) - e.trabalho_min_hoje))
			fields.v += 1
	elif key == "review":
		key = "ready"
		fields.body = str(row.body).get_slice("\n\n", 1)
	var options := _choices(row)
	options.erase(_data.choices.show)
	return _answer("entrega_status", _say(key, fields), project, options)


func _refusal(project: String) -> String:
	var s := _pc.sim
	var e: Employee = s.by_id[_target]
	if e.mesa.is_empty():
		return _say("noDesk")
	if s.hour < e.chegada_h or (s.hour >= e.saida_h and not e.hora_extra):
		return _say("hours")
	var job := _current()
	if not job.is_empty() and job.status not in FINISHED:
		return _say("busy", {"title":job.project_name})
	if not _pc.chat_delivery_available(_target, project):
		return _say("duplicate")
	if e.v("estresse") >= 0.85:
		return _say("stress")
	if e.v("simpatia") < 0.16 and e.v("medo") < 0.5:
		return _say("trust")
	return ""


func _request(action: String, project: String, note: String) -> Dictionary:
	cancel()
	if _pc.sim.project_by_id(project).is_empty():
		return _answer("entrega_recusada", _say("missing"))
	var row := _current(project)
	if action == "show":
		return _status(project, row)
	if action == "assign":
		var why := _refusal(project)
		if not why.is_empty():
			return _answer("entrega_recusada", why, project, _choices(_current()))
	elif row.is_empty() or row.status in FINISHED or (row.status != "review" and action != "cancel"):
		var result := _status(project, row)
		result.intent = "entrega_recusada"
		return result
	var fields := _fields(project, row, note)
	_draft = {"action":action, "step":"confirm", "day":_pc.day_index(), "project":project,
		"note":note, "row":row}
	if action == "adjust" and note.is_empty():
		_draft.step = "detail"
		return _answer("detalhar_ajuste", _say("detail", fields), project, suggestions())
	var reply := _say(action + "_question", fields)
	if action == "assign" and not note.is_empty():
		reply += " " + _say("assign_detail", fields)
	return _answer("confirmar_entrega", reply, project, suggestions())


func _confirm() -> Dictionary:
	var proposal := _draft
	cancel()
	var id := str(proposal.project)
	if _pc.sim.project_by_id(id).is_empty():
		return _answer("entrega_recusada", _say("missing"))
	var action := str(proposal.action)
	var row: Dictionary = proposal.row
	var current := _current(id)
	if row.get("id") != current.get("id") or row.get("revision") != current.get("revision") or row.get("status") != current.get("status"):
		return _answer("entrega_recusada", _say("stale"), id, _options(["show"]))
	if action == "assign":
		var why := _refusal(id)
		if not why.is_empty():
			return _answer("entrega_recusada", why, id, _choices(_current()))
		var file := _pc.chat_assign_delivery(_target, id, proposal.note)
		if file.is_empty():
			return _answer("entrega_recusada", _say("full"), id)
	elif not _pc.chat_review_delivery(_target, row, ACTIONS[action], proposal.note):
		return _answer("entrega_recusada", _say("full"), id)
	var result: Array = RESULTS[action]
	var line := str(result[1])
	if action == "assign":
		var e: Employee = _pc.sim.by_id[_target]
		if e.v("estresse") >= 0.62:
			line = "strained"
		elif e.t("disciplina") > 0.65:
			line = "careful"
	var reply := _say(line, _fields(id, row))
	var effect := _say(action + "_effect")
	_pc.sim._feed(effect + " · " + str(_pc.sim.by_id[_target].apelido), "info", _target)
	return _answer(result[0], reply, id, _choices(_current(id)), effect)


func _split_note(raw: String) -> Array:
	# O projeto vem antes da instrução. Números na frase de orientação
	# não são índices de projetos, e o arquivo recebe o texto com acentos.
	for separator: String in [":", " — ", " - ", ", "]:
		var i := raw.find(separator)
		if i < 0:
			continue
		var command := _norm(raw.left(i))
		if _has(command, "assign") or _has(command, "adjust"):
			return [command, raw.substr(i + separator.length()).strip_edges().left(180)]
	return [_norm(raw), ""]


func _unknown_title(head: String) -> bool:
	if not (" " + head).contains(" projeto "):
		return false
	var tail := head.get_slice("projeto ", 1)
	return not tail.is_empty() and tail.get_slice(" ", 0) not in _data.terms.restrict


func respond(text: String, project: String) -> Dictionary:
	var raw := text.strip_edges().left(220)
	var phrase := _norm(raw)
	if phrase == "":
		return {}
	var terms: Dictionary = _data.terms
	if phrase in terms.reset or (_has(phrase, "handoff") and not _has(phrase, "subjects")):
		cancel()
		return {}
	if pending() and (not _pc.talkable(_target) or _draft.day != _pc.day_index()):
		cancel()
		return _answer("entrega_recusada", _say("stale"))
	if pending() and _draft.has("project") and _pc.sim.project_by_id(_draft.project).is_empty():
		cancel()
		return _answer("entrega_recusada", _say("missing"))
	if pending() and phrase in terms.stop:
		cancel()
		return _answer("desistir_entrega", _say("stopped"))
	if pending() and phrase in terms.yes:
		if _draft.step == "confirm":
			return _confirm()
		var key := "choose" if _draft.step == "choose" else "detail"
		var fields := {} if key == "choose" else _fields(_draft.project, _draft.row)
		return _answer("escolher_projeto" if key == "choose" else "detalhar_ajuste", _say(key, fields), "", suggestions())
	var parts := _split_note(raw)
	var head := str(parts[0])
	if _has(head, "assign") and parts[1] != "":
		var reference := _norm(parts[1])
		if _number(reference, false) > 0 or not _name(reference).is_empty():
			head = head + " " + reference
			parts[1] = ""
	var names := _name(head)
	var action := _intent(head, not names.is_empty(), not _current().is_empty())
	if action.is_empty() and not pending():
		return {}
	if _has(phrase, "reject"):
		cancel()
		return _answer("negado", _say("stopped"))
	if action == "mixed" or _has(phrase, "other"):
		cancel()
		return {} if action == "" else _answer("ambiguo", _say("unclear"))
	if not _pc.talkable(_target):
		cancel()
		return _answer("entrega_recusada", _say("unavailable"))
	var note := str(parts[1])
	if action == "adjust" and note.is_empty() and _has(head, "change_target"):
		note = raw.left(180)
	if _draft.get("step") == "detail" and action in ["", "adjust"]:
		if _number(head, false) != -1 or head in terms.short_adjust:
			return _answer("detalhar_ajuste", _say("detail", _fields(_draft.project, _draft.row)), _draft.project, suggestions())
		if _pc.sim.project_by_id(_draft.project).is_empty() or _current(_draft.project) != _draft.row:
			cancel()
			return _answer("entrega_recusada", _say("stale"))
		return _request("adjust", _draft.project, raw.left(180))
	var choosing: bool = _draft.get("step") == "choose"
	if choosing and action == "":
		action = _draft.action
		if note == "":
			note = _draft.note
	if action.is_empty():
		cancel()
		return {}
	var n := _number(head, choosing or action == "assign")
	var ids := _projects()
	if n != -1:
		if n <= 0 or n > ids.size() or (not names.is_empty() and ids[n-1] not in names):
			return _choose(action, note, true)
		project = ids[n-1]
	elif names.size() == 1:
		project = names[0]
	elif names.size() > 1 or choosing or _unknown_title(head):
		return _choose(action, note, true)
	elif project.is_empty() and action != "assign":
		project = str(_current().get("project", ""))
	if project.is_empty():
		return _choose(action, note, false)
	return _request(action, project, note)
