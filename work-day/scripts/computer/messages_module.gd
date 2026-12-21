class_name MessagesModule
extends RefCounted
## Só o remetente ou destinatário autenticado lê a mensagem; entrar em outra estação não muda autor.

static func thread(store: ComputerStore, actor: String, other := "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for m: Dictionary in store.data["messages"]:
		var from := str(m.get("from", ""))
		var to := str(m.get("to", ""))
		if from != actor and to != actor:
			continue
		if other != "" and other != from and other != to:
			continue
		out.append(m.duplicate(true))
	return out


static func append(store: ComputerStore, from: String, to: String, text: String, day: int, clock: String, project := "", state := "") -> bool:
	text = text.strip_edges().substr(0, 900 if state == "confirmed" and not project.is_empty() else 300)
	if from == "" or to == "" or from == to or text == "":
		return false
	return store.put("messages", {"id": store.new_id("msg"), "from": from, "to": to, "body": text,
		"day": day, "clock": clock, "project": project, "state": state, "read": false})


static func mark_read(store: ComputerStore, actor: String, id: String) -> bool:
	for m: Dictionary in store.data["messages"]:
		if m.get("to") == actor and m.get("id") == id:
			m["read"] = true
			return true
	return false
