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
	return not sim.day_over and history.size() < book.chapters.size() and sim.day >= next_day()


func actors() -> Dictionary:
	var pair := {}
	var candidates := sim.active_staff()
	for role: String in ["a", "b"]:
		var preferred := str(book.cast[role]) if history.is_empty() else str(history.back().cast[role].id)
		var e: Employee = sim.by_id.get(preferred)
		if e in candidates and e.status != "saindo":
			pair[role] = e
			candidates.erase(e)
	for role: String in ["a", "b"]:
		if pair.has(role):
			continue
		for e: Employee in candidates:
			if e.status != "saindo":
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


func script_for(index: int, cast: Dictionary) -> Array:
	var chapter: Dictionary = book.chapters[index]
	var lines := []
	if index > 0:
		for role: String in ["a", "b"]:
			if history[index-1].cast[role].id != cast[role].id:
				lines.append([role, "atento", "pair", book.handoff])
		lines.append(chapter.echo[_path(index)].line)
	lines.append_array(chapter.lines)
	if index < history.size():
		lines.append_array(resolution(index, int(history[index].pick)))
	return lines


func resolution(index: int, pick: int) -> Array:
	var choice: Dictionary = book.chapters[index].choices[pick]
	var lines := [["boss", "explica", "boss", choice.line], choice.reply]
	if index == book.chapters.size() - 1:
		lines.append(book.endings[_path(index) + str(pick)])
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
	if pair.is_empty() or pair.a.id != cast.a.id or pair.b.id != cast.b.id:
		return false
	var chapter: Dictionary = book.chapters[index]
	var choice: Dictionary = chapter.choices[pick]
	var effects: Array = choice.effects.duplicate(true)
	if index > 0:
		effects.append_array(chapter.echo[_path(index)].effects)
	var memory := "%s · %s" % [book.title, choice.memory]
	for role: String in ["a", "b"]:
		effects.append({"alvo": role, "lembrar": memory})
	history.append({"day": sim.day, "pick": pick, "cast": cast.duplicate(true)})
	sim._apply_event_effects(effects, pair, {})
	_publish()
	sim._feed(memory, "historia", pair.a.id)
	return true


func to_save() -> Dictionary:
	return {"company": sim.company.id, "history": history.duplicate(true)}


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
		checked.append({"day": prev, "pick": int(entry.pick), "cast": entry.cast.duplicate(true)})
	history = checked
	_publish()


func _publish() -> void:
	if history.is_empty():
		sim.remove_meta(&"story_last")
		return
	var index := history.size() - 1
	var last := history.back() as Dictionary
	var choice: Dictionary = book.chapters[index].choices[last.pick]
	sim.set_meta(&"story_last", {"id": sim.company.id, "title": book.title, "chapter": index,
		"pick": last.pick, "day": last.day, "memory": choice.memory, "actors": [last.cast.a.id, last.cast.b.id]})
