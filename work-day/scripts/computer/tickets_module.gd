class_name TicketsModule
extends RefCounted

const STATES := ["open", "doing", "resolved"]
const LABELS := {"open": "Aberto", "doing": "Em atendimento", "resolved": "Resolvido"}
const HISTORY_LIMIT := 20


static func rows(store: ComputerStore, actor: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for row: Dictionary in store.data["tickets"]:
		if _may_see(row, actor):
			out.append(row.duplicate(true))
	return out


static func _may_see(row: Dictionary, actor: String) -> bool:
	return actor == "_chefe" or row.get("reporter") == actor or row.get("assigned") == actor


static func create(store: ComputerStore, actor: String, title: String, day: int, clock: String) -> Dictionary:
	title = title.strip_edges().substr(0, 120)
	if title.is_empty():
		return {}
	var record := {"id": store.new_id("ticket"), "reporter": actor, "assigned": "", "title": title, "status": "open",
		"history": [{"actor": actor, "day": day, "clock": clock, "change": "abriu o chamado"}]}
	return record.duplicate(true) if store.put("tickets", record) else {}


static func assign(store: ComputerStore, actor: String, id: String, target: String, day: int, clock: String) -> bool:
	if actor != "_chefe":
		return false
	for row: Dictionary in store.data["tickets"]:
		if row.get("id") == id and row.get("status") != "resolved" and row.get("assigned") != target:
			row["assigned"] = target
			_append(row, actor, day, clock, "atribuiu para " + target)
			return true
	return false


static func status(store: ComputerStore, actor: String, id: String, next: String, day: int, clock: String) -> bool:
	if not next in STATES:
		return false
	for row: Dictionary in store.data["tickets"]:
		if row.get("id") != id or (actor != "_chefe" and row.get("assigned") != actor):
			continue
		var prev := str(row.get("status", ""))
		if prev == next or (prev == "resolved" and actor != "_chefe") or (next == "doing" and row.get("assigned", "") == ""):
			return false
		row["status"] = next
		_append(row, actor, day, clock, str(LABELS[next]))
		return true
	return false


static func _append(row: Dictionary, actor: String, day: int, clock: String, change: String) -> void:
	var log: Array = row["history"]
	log.append({"actor": actor, "day": day, "clock": clock, "change": change})
	while log.size() > HISTORY_LIMIT:
		log.pop_front()
