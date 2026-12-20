extends RefCounted
## Dados esportivos, separados do cartel da carreira e do desenho.
const Scout := preload("res://scripts/generation/style_scout.gd")
const FILE := "res://data/world/scout.json"
static var _db := {}
static var _rows: Array = []
static var _doc := {}
static var _linked := {}
static var _mirror := false


static func _key(s: String) -> String:
	return RealPhotos.slug(s, "").replace("-", "")


static func library_data() -> Dictionary:
	if _db.is_empty():
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DataDB.WorldMod.path_for(FILE)))
		if data is Dictionary and data.get("athletes") is Dictionary:
			_db = data
	return _db.get("athletes", {})


static func load_index() -> void:
	var roster := RealWorld.doc()
	var library := library_data()
	if not _rows.is_empty() and is_same(_doc, roster) and _mirror == MirrorWorld.ready():
		return
	_rows.clear()
	_linked.clear()
	_doc = roster
	_mirror = MirrorWorld.ready()
	for div: String in roster.get("categorias", {}):
		for entry: Dictionary in roster.categorias[div]:
			var key := String(entry.get("ufcstats", ""))
			var row: Dictionary = library.get(key, {}).duplicate()
			if row.has("name") and String(row.name).strip_edges().is_empty():
				row = {}
			var name := ("%s %s" % [entry.get("nome", ""), entry.get("sobrenome", "")]).strip_edges()
			var tags := name + " " + String(entry.get("apelido", "")) + " " + String(row.get("name", "")) + " " + String(row.get("nickname", ""))
			row.merge({"name":name, "id":key, "entry":entry, "div":div, "_index":_key(tags)}, true)
			if entry.get("apelido", "") != "":
				row.nickname = entry.apelido
			if _mirror:
				row._index = _key(MirrorWorld.athlete(name))
			_rows.append(row)
			if not key.is_empty():
				_linked[key] = row
	for key: String in library:
		if _linked.has(key):
			continue
		var row: Dictionary = library[key].duplicate()
		row.id = key
		row._index = _key(MirrorWorld.athlete(row.name)) if _mirror else _key(row.name + " " + String(row.get("nickname", "")))
		_rows.append(row)


static func size() -> int:
	load_index()
	return _rows.size()


static func find(text: String, limit: int = 24) -> Array:
	load_index()
	var tokens := RealPhotos.slug(text, "").split("-", false)
	if tokens.is_empty() and not text.strip_edges().is_empty():
		return []
	var keys := text.strip_edges().to_lower().trim_suffix("/").get_file()
	var found := []
	if keys.length() == 16 and not _mirror:
		for candidate: Dictionary in _rows:
			if candidate.id == keys:
				return [candidate]
	for r: Dictionary in _rows:
		var match_name := true
		for token: String in tokens:
			if not String(r._index).contains(token):
				match_name = false
				break
		if not match_name:
			continue
		found.append(_view(r))
		if found.size() >= limit:
			break
	return found


static func for_fighter(f: Fighter) -> Dictionary:
	load_index()
	var uid := String(f.vida.get("ufcstats", ""))
	var pinned: Dictionary = _db.get("athletes", {}).get(uid, {})
	var entry := RealWorld.entry_of(f)
	if uid.is_empty() and not entry.is_empty():
		for r: Dictionary in _rows:
			if is_same(r.get("entry"), entry):
				return _view(r.duplicate(), f)
	var r: Dictionary = _linked.get(uid, pinned).duplicate()
	if r.is_empty():
		r = UfcSample.of(f).duplicate()
		r.id = uid
		r.name = (f.first + " " + f.last).strip_edges()
		r.entry = entry
	if r.get("ambiguous", false):
		# Apenas o recorte conferido por categoria do elenco original.
		r.merge(UfcSample.of(f))
	return _view(r, f)


## Converte só as linhas devolvidas à tela. O arquivo de estatísticas
## compartilhado com o histórico continua intacto entre as duas carreiras.
static func _view(row: Dictionary, f: Fighter = null) -> Dictionary:
	if not _mirror:
		return row
	var copy := row.duplicate(true)
	copy.name = f.display_name() if f != null else MirrorWorld.athlete(String(row.get("name", "")))
	copy.nickname = f.nickname if f != null else MirrorWorld.nickname_of(copy.name)
	if copy.has("entry"):
		var e: Dictionary = copy.entry
		e.nome = copy.name.get_slice(" ", 0)
		e.sobrenome = copy.name.substr(e.nome.length() + 1)
		e.apelido = copy.nickname
		if e.has("academia"):
			e.academia = MirrorWorld.gym(e.academia)
		for field: String in ["bio", "ufc", "rosto", "visual"]:
			e.erase(field)
	for fight: Array in copy.get("recent", []):
		if fight.size() > 2:
			fight[2] = MirrorWorld.athlete(String(fight[2]))
		if fight.size() > 6:
			fight[6] = RealBouts.shown_event(String(fight[6]))
	return copy


static func combine(local: Dictionary, web: Dictionary) -> Dictionary:
	if web.is_empty() or String(web.get("id", "")).is_empty() or web.id != local.get("id"):
		return local
	var combined := web.duplicate()
	for key: String in ["entry", "div", "height_cm", "reach_cm", "dob", "nickname", "weight_kg", "stance", "name"]:
		if not combined.has(key) and local.has(key):
			combined[key] = local[key]
	if local.has("recent") and (String(web.get("last", "")) < String(local.get("last", "")) or not web.has("recent")):
		combined.recent = local.recent
		combined.last = local.last
		combined.local_history = true
	return combined


static func analyze(row: Dictionary, f: Fighter = null) -> Dictionary:
	var entry: Dictionary = row.get("entry", {}).duplicate()
	if f != null:
		entry.merge({"attrs": f.attrs, "level":f.level(), "base":f.base, "base2":f.base2}, true)
	return Scout.analyze(row, entry)


static func draft_changes(r: Dictionary, row: Dictionary, f: Fighter, skills: bool, stance: bool) -> Dictionary:
	if f == null or not r.get("can_apply", false):
		return {}
	var change := {}
	var next := Scout.preview(f, r)
	change.base = next.base
	change.base2 = next.base2
	if skills:
		for k: String in r.attrs:
			if k in Fighter.ATTRS:
				change[k] = next.a(k)
	if stance:
		var guard := guard_for(row)
		if not guard.is_empty():
			change.stance = guard
	return change


static func guard_for(row: Dictionary) -> String:
	var stance := String(row.get("stance", "")).to_lower()
	if stance in ["switch", "southpaw", "orthodox"]:
		return stance
	var e: Dictionary = row.get("entry", {})
	if e.get("alterna", false):
		return "switch"
	if e.has("canhoto"):
		return "southpaw" if e.canhoto else "orthodox"
	return ""


## O rascunho tem mundo, gerador e próximo ID independentes. Só na confirmação
## insere uma pessoa nova no mercado. Nenhuma vaga é substituída.
static func prepare(w: GameWorld, div: String, level: int, age: int, beginner: bool, seed_v: int, country: String = "", base: String = "") -> GameWorld:
	if w == null or DataDB.division(div).is_empty():
		return null
	if country != "" and DataDB.nation(country).is_empty():
		return null
	var box := GameWorld.new()
	box.role = w.role
	box.week = w.week
	box.next_id = w.next_id
	box.seed = seed_v
	box.rng.seed = seed_v
	box.set_meta(&"origin", [w.get_instance_id(), w.week, w.next_id])
	level = clampi(level, 35, 94)
	age = clampi(age, 18, 46)
	# Copiar só as chaves impede sugerir homônimos e não altera a carreira ao cancelar.
	var used := {}
	var surnames := {}
	var nicknames := {}
	for other: Fighter in w.fighters.values():
		used[NameGenerator._key(other.display_name())] = true
		used[NameGenerator._key(other.first + " " + other.last)] = true
		if other.division == div:
			surnames[other.last] = true
		if other.nickname != "":
			nicknames[other.nickname] = true
	box.set_meta(&"used_names", used)
	box.set_meta(&"div_last", {div: surnames})
	box.set_meta(&"nick_used", nicknames)
	preload("res://scripts/generation/portrait_cast.gd").preview(w,box)
	var f := FighterGenerator.make(box, div, level, age, beginner, country, base)
	f.team_id = -1
	f.contract.clear()
	box.fighters[f.id] = f
	return box


static func insert(w: GameWorld, box: GameWorld, id: int) -> String:
	if w == null or box == null or not box.has_meta(&"origin") or box.get_meta(&"origin") != [w.get_instance_id(), w.week, w.next_id]:
		return "A carreira mudou. Crie outro rascunho."
	var f := box.fighter(id)
	if f == null or id != w.next_id + 1 or w.fighter(id) != null or f.team_id != -1 or f.bout_id >= 0 or f.retired:
		return "Rascunho inválido."
	var key := _key(f.first + " " + f.last)
	if key.is_empty() and (f.first + f.last).strip_edges().is_empty():
		return "Escolha um nome para o atleta."
	for other: Fighter in w.fighters.values():
		if (key != "" and _key(other.first + " " + other.last) == key) or (other.first == f.first and other.last == f.last):
			return "Já há um atleta com esse nome. Ajuste a ficha."
	w.new_id()
	w.fighters[f.id] = f
	for k: String in ["used_names", "div_last", "nick_used", "visual_index", "portrait_cast"]:
		if w.has_meta(k):
			w.remove_meta(k)
	box.remove_meta(&"origin")
	return ""
