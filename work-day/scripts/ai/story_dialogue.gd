extends RefCounted
## O julgamento de uma escolha é de quem estava na sala. A história
## fornece a decisão tomada e o elenco, inclusive depois de uma demissão.
static var _lines: Dictionary = {}


static func respond(s: OfficeSim, e: Employee, norm: String) -> String:
	if s == null or not s.has_meta(&"story_last"):
		return ""
	var last: Dictionary = s.get_meta(&"story_last")
	if last.is_empty() or last.id != s.company.id:
		return ""
	if _lines.is_empty():
		_lines = DB._read("ia/reuniao.json", {})
	var book: Dictionary = _lines.get(last.id, {})
	var key := "%d%d" % [last.chapter, last.pick]
	if not book.has(key):
		return ""
	var reply: Dictionary = e.mente.get("story_chat", {})
	var turn := int(e.mente.get("conversa", {}).get("turnos", 0))
	var same: bool = reply.get("key", "") == key and reply.get("day") == s.day
	var following: bool = same and norm in _lines.more and reply.turn == turn and s.abs_min - float(reply.time) < 20.0
	if not following:
		e.mente.erase("story_chat")
		var topic := IntentParser.score_terms(norm, _lines.topics) + IntentParser.score_terms(norm, book.topics)
		if topic == 0 or (IntentParser.score_terms(norm, _lines.ask) == 0 and norm not in _lines.short):
			return ""
	var role: int = last.actors.find(e.id)
	if role < 0:
		for id: String in last.actors:
			var witness: Employee = s.by_id.get(id)
			if witness != null and not witness.gone() and witness.status != "saindo":
				return _lines.ask_witness % witness.apelido
		return _lines.no_witness
	if following and reply.part == 1:
		e.mente.erase("story_chat")
		var other: Employee = s.by_id.get(last.actors[1 - role])
		if other == null or other.gone() or other.status == "saindo":
			return _lines.end
		return _lines.second_opinion % other.apelido
	var part := 1 if same and reply.part == 0 else 0
	var lines: Array = book[key][role]
	e.mente.story_chat = {"key": key, "day": s.day, "time": s.abs_min, "turn": turn + 1, "part": part}
	return lines[part]
