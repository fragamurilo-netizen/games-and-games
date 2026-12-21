extends RefCounted
## A decisão é a única transição que aplica efeitos. Adiar, consultar e rever são leituras.

var sim: OfficeSim
var book: Dictionary
var history: Array[Dictionary] = []


func setup(office: OfficeSim) -> void:
	sim = office
	if not FileAccess.file_exists("res://data/story/%s.json" % sim.company.id):
		return
	book = DB._read("story/%s.json" % sim.company.id, {})


func next_day() -> int:
	return 1 if history.is_empty() else int(history.back().day) + 1


func available() -> bool:
	return not book.is_empty() and not sim.day_over and not sim.response.serving() and not sim.boss.get("detained", false) \
		and history.size() < book.chapters.size() and sim.day >= next_day()


static func eligible(e: Employee) -> bool:
	return e != null and not e.gone() and e.status not in ["saindo", "hospital"] and not e.mente.has("casualty")


func _can_join(e: Employee, pair: Dictionary) -> bool:
	if not eligible(e):
		return false
	for other: Employee in pair.values():
		if sim.social.feelings.read(e, other).blocked:
			return false
	return true


func actors() -> Dictionary:
	var pair := {}
	var candidates := sim.active_staff()
	for role: String in ["a", "b"]:
		var preferred := str(book.cast[role]) if history.is_empty() else str(history.back().cast[role].id)
		var e: Employee = sim.by_id.get(preferred)
		if e in candidates and _can_join(e, pair):
			pair[role] = e
			candidates.erase(e)
	for role: String in ["a", "b"]:
		if pair.has(role):
			continue
		for e: Employee in candidates:
			if _can_join(e, pair):
				pair[role] = e
				candidates.erase(e)
				break
	return pair if pair.size() == 2 else {}


func _person(id: String, title: String, job: String, appearance: Dictionary, sex: String, age: int, full_name: String) -> Dictionary:
	var look := appearance.duplicate(true)
	look.merge({"nome": full_name, "idade": age, "sexo": sex}, true)
	return {"id": id, "name": title, "job": job, "look": look}


func scene_cast(index: int) -> Dictionary:
	if index < history.size():
		return history[index].cast
	var pair := actors()
	if pair.is_empty():
		return {}
	var app: Dictionary = sim.boss.aparencia
	var cast := {"boss": _person("_boss", "Você", "Diretoria", app, sim.boss.sexo, int(app.get("idade", 40)), str(app.get("nome", "Chefe")))}
	for role: String in pair:
		var e: Employee = pair[role]
		cast[role] = _person(e.id, e.apelido, e.cargo, e.aparencia, e.sexo, e.idade, e.nome)
	return cast


func _path(index: int) -> String:
	var path := ""
	for i in index:
		path += str(int(history[i].pick))
	return path


func _echo(index: int) -> Dictionary:
	var chapter: Dictionary = book.chapters[index]
	# A segunda etapa depende do destino da primeira e da decisão seguinte.
	var key := _path(index).substr(int(chapter.get("echo_from", 0)))
	return chapter.echo[key]


func _context(index: int, cast: Dictionary) -> Dictionary:
	# Uma reprise lê apenas o retrato da época. O cliente e a relação da
	# dupla podem ter mudado ou desaparecido do escritório desde então.
	var chapter: Dictionary = book.chapters[index]
	if not chapter.has("context"):
		return {}
	if index < history.size():
		return history[index].context
	var key := "steady"
	var client := ""
	if chapter.context.has("deadline"):
		if not sim.projects.is_empty():
			var project: Dictionary = sim.projects[0]
			if int(project.prazo_dia) <= sim.day:
				client = str(project.cliente).left(40)
				key = "deadline"
		if key == "steady" and sim.report.entregues.size() > 0:
			key = "delivered"
	else:
		var a: Employee = sim.by_id[cast.a.id]
		var b: Employee = sim.by_id[cast.b.id]
		var ab: Dictionary = sim.social.feelings.read(a, b)
		var ba: Dictionary = sim.social.feelings.read(b, a)
		var weaker := minf(ab.sympathy, ba.sympathy)
		if weaker < 0 or ab.boundary or a.v("estresse") > 0.75 or b.v("estresse") > 0.75:
			key = "friction"
		elif weaker >= 0.18:
			key = "allies"
	var visit := ""
	for place: String in chapter.get("visits", {}):
		var when := int(sim.get_meta("street_visit_" + place, 0))
		if when >= next_day() and when <= sim.day:
			visit = place
			break
	return {"key": key, "client": client, "visit": visit}


func script_for(index: int, cast: Dictionary) -> Array:
	var chapter: Dictionary = book.chapters[index]
	var lines := []
	if index > 0:
		for role: String in ["a", "b"]:
			if history[index-1].cast[role].id != cast[role].id:
				lines.append([role, "atento", "pair", book.handoff])
		lines.append(_echo(index).line)
	var context := _context(index, cast)
	for dialogue: Array in chapter.lines:
		lines.append(dialogue)
		if dialogue[2] == "map" and context.get("visit", "") != "":
			lines.append(chapter.visits[context.visit].line)
	if not context.is_empty():
		var line: Array = chapter.context[context.key].line.duplicate()
		line[3] = str(line[3]).replace("{client}", context.client)
		lines.append(line)
	if index < history.size():
		lines.append_array(resolution(index, int(history[index].pick)))
	return lines


func resolution(index: int, pick: int) -> Array:
	var choice: Dictionary = book.chapters[index].choices[pick]
	var lines := [["boss", "explica", "boss", choice.line], choice.reply]
	var path := _path(index) + str(pick)
	if book.endings.has(path):
		lines.append(book.endings[path])
	var chapter: Dictionary = book.chapters[index]
	if chapter.has("endings"):
		lines.append(chapter.endings[path.substr(int(chapter.ending_from))])
	return lines


func can_choose(index: int, pick: int) -> bool:
	if index != history.size() or not available() or not sim.pending_event.is_empty():
		return false
	var choices: Array = book.chapters[index].choices
	if pick < 0 or pick >= choices.size():
		return false
	for fx: Dictionary in choices[pick].effects:
		if float(fx.get("dinheiro", 0)) < 0 and sim.money + float(fx.dinheiro) < 0:
			return false
	return true


func choose(index: int, pick: int, cast: Dictionary) -> bool:
	if not can_choose(index, pick):
		return false
	var pair := actors()
	if pair.is_empty() or not cast.has_all(["a", "b", "boss"]) or pair.a.id != cast.a.id or pair.b.id != cast.b.id:
		return false
	var chapter: Dictionary = book.chapters[index]
	var choice: Dictionary = chapter.choices[pick]
	var effects: Array = choice.effects.duplicate(true)
	if index > 0:
		effects.append_array(_echo(index).effects)
	var entry := {"day": sim.day, "pick": pick, "cast": cast.duplicate(true)}
	var context := _context(index, cast)
	if not context.is_empty():
		entry.context = context
		effects.append_array(chapter.context[context.key].effects)
		if context.visit != "":
			effects.append_array(chapter.visits[context.visit].effects)
	var memory := "%s · %s" % [book.title, choice.memory]
	for role: String in ["a", "b"]:
		effects.append({"alvo": role, "lembrar": memory})
	history.append(entry)
	sim._apply_event_effects(effects, pair, {})
	_publish()
	sim._feed(memory, "historia", pair.a.id)
	return true


func to_save() -> Dictionary:
	var visits := {}
	for chapter: Dictionary in book.get("chapters", []):
		for place: String in chapter.get("visits", {}):
			if sim.has_meta("street_visit_" + place):
				visits[place] = int(sim.get_meta("street_visit_" + place))
	return {"company": sim.company.id, "history": history.duplicate(true), "visits": visits}


func from_save(data: Dictionary) -> void:
	if data.get("company") != sim.company.id or not data.get("history") is Array:
		return
	var checked: Array[Dictionary] = []
	var prev := 0
	for entry: Variant in data.history:
		if not entry is Dictionary or checked.size() >= book.chapters.size():
			return
		if int(entry.get("day", 0)) <= prev or int(entry.get("pick", -1)) not in [0, 1] or not entry.get("cast") is Dictionary:
			return
		for role: String in ["a", "b", "boss"]:
			var actor: Variant = entry.cast.get(role)
			if not actor is Dictionary or not actor.has_all(["id", "name", "job", "look"]) or not actor.look is Dictionary:
				return
		prev = int(entry.day)
		var restored := {"day": prev, "pick": int(entry.pick), "cast": entry.cast.duplicate(true)}
		var chapter: Dictionary = book.chapters[checked.size()]
		if chapter.has("context"):
			var note: Variant = entry.get("context")
			if not note is Dictionary or not chapter.context.has(note.get("key")) or not note.get("client", "") is String:
				return
			var visit := str(note.get("visit", ""))
			if visit != "" and not chapter.get("visits", {}).has(visit):
				return
			restored.context = {"key": note.key, "client": str(note.get("client", "")).left(40), "visit": visit}
		checked.append(restored)
	history = checked
	var visits: Variant = data.get("visits", {})
	for chapter: Dictionary in book.get("chapters", []):
		for place: String in chapter.get("visits", {}):
			var key := "street_visit_" + place
			if visits is Dictionary and (visits.get(place) is int or visits.get(place) is float):
				sim.set_meta(key, int(visits[place]))
			else:
				sim.remove_meta(key)
	_publish()


func _publish() -> void:
	if history.is_empty():
		sim.remove_meta(&"story_last")
		return
	var index := history.size() - 1
	var last := history.back() as Dictionary
	var choice: Dictionary = book.chapters[index].choices[last.pick]
	sim.set_meta(&"story_last", {"id": sim.company.id, "title": book.title, "chapter": index,
		"pick": last.pick, "day": last.day, "memory": choice.memory, "actors": [last.cast.a.id, last.cast.b.id],
		"chat": choice.get("chat", []), "topics": book.chapters[index].get("topics", {})})
