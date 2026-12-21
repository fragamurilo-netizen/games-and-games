class_name ProjectsModule
extends RefCounted
## Cada tarefa aponta para um projeto identificado, nunca para um índice da lista de prazos.

const STATES := ["todo", "doing", "done"]
const LABELS := {"todo": "A fazer", "doing": "Fazendo", "done": "Concluída"}

static func rows(sim: OfficeSim) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p: Dictionary in sim.projects:
		var due := int(p.get("prazo_dia", sim.day)) - sim.day
		var ratio := clampf(float(p.get("feito", 0)) / maxf(1.0, float(p.get("pontos", 1))), 0.0, 1.0)
		var row:={"id":p["id"],"title":"%s · %s" % [p["nome"],p["cliente"]],
			"due":"Atrasado há %d dia(s)" % -due if due<0 else ("Vence hoje" if due==0 else "Prazo em %d dia(s)" % due),"progress":ratio}
		var flow:=sim.agency_flow.pc_row(p,sim.by_id)
		if not flow.is_empty():row["workflow"]=flow
		out.append(row)
	return out


static func list_tasks(store: ComputerStore, actor: String, project: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for t: Dictionary in store.data["tasks"]:
		if t.get("actor","") == actor and t.get("project","") == project:
			out.append(t.duplicate(true))
	return out


static func add_task(sim: OfficeSim, store: ComputerStore, actor: String, project: String, title: String, state := "todo") -> Dictionary:
	var p := sim.project_by_id(project)
	title = title.strip_edges().substr(0, 120)
	if p.is_empty() or title.is_empty() or not state in STATES:
		return {}
	var task := {"id": store.new_id("task"), "actor": actor, "project": project,
		"project_title": p["nome"], "title": title, "state": state}
	return task.duplicate(true) if store.put("tasks", task) else {}


static func move_task(sim: OfficeSim, store: ComputerStore, actor: String, project: String, task: String, state: String) -> bool:
	if not state in STATES or sim.project_by_id(project).is_empty():
		return false
	for t: Dictionary in store.data["tasks"]:
		if t.get("id") == task and t.get("actor") == actor and t.get("project") == project:
			t["state"] = state
			return true
	return false
