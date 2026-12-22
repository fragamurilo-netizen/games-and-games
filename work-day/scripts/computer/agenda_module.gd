class_name AgendaModule
extends RefCounted

static func rows(store: ComputerStore, actor: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Dictionary in store.data["agenda"]:
		if e.get("actor") == actor:
			out.append(e.duplicate(true))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("due_day", 0)) * 1440 + int(a.get("minute", 0)) < int(b.get("due_day", 0)) * 1440 + int(b.get("minute", 0)))
	return out


static func put_entry(store: ComputerStore, actor: String, id: String, title: String, due_day: int, minute: int) -> Dictionary:
	title = title.strip_edges().substr(0, 120)
	if title.is_empty() or minute < 0 or minute >= 1440:
		return {}
	if id != "":
		for e: Dictionary in store.data["agenda"]:
			if e.get("actor") == actor and e.get("id") == id:
				e["title"] = title
				e["due_day"] = due_day
				e["minute"] = minute
				e["notified"] = false
				return e.duplicate(true)
		return {}
	var entry := {"id": store.new_id("agenda"), "actor": actor, "title": title,
		"due_day": due_day, "minute": minute, "notified": false}
	return entry.duplicate(true) if store.put("agenda", entry) else {}


static func delete_entry(store: ComputerStore, actor: String, id: String) -> bool:
	var rows_: Array = store.data["agenda"]
	for i in rows_.size():
		if rows_[i].get("actor") == actor and rows_[i].get("id") == id:
			rows_.remove_at(i)
			return true
	return false


static func due(store: ComputerStore, day: int, minute: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Dictionary in store.data["agenda"]:
		if bool(e.get("notified", false)):
			continue
		var d := int(e.get("due_day", 0))
		if d < day or (d == day and int(e.get("minute", 0)) <= minute):
			e["notified"] = true
			out.append(e)
	return out
