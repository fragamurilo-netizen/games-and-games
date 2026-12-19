extends RefCounted
## Índice de consulta. Só IDs documentados ligam uma pessoa ao Fighter da carreira.
## A luta de um adversário sem cadastro continua consultável como recorte daquela noite.

const Scout := preload("res://scripts/generation/scout_catalog.gd")
const Catalog := preload("res://scripts/systems/real_catalog.gd")
const PATH := "res://data/world/arquivo_mma.json"
const FAVORITES := "user://arquivo_mma_favoritos.json"
static var revision := 0
static var _db := {}
static var _history := {}
static var _stats := {}
static var _external := {}
static var _outside := {}
static var _aliases := {}
static var _combined := {}
static var _names := {}
static var _library := {}
static var _session := ""
static var _ids := {}


static func records() -> Dictionary:
	if _db.is_empty():
		_db = DataDB._load(PATH)
		for other: String in _db.get("links", {}):
			_aliases[other] = "u:" + String(_db.links[other])
		for key: String in _db.athletes:
			var item: Dictionary = _db.athletes[key]
			_history[item.history] = key
			if item.has("uid"):
				_stats[item.uid] = key
			# Um mesmo adversário do Sherdog pode aparecer nas fichas de
			# vários veteranos. Reunir os confrontos sem somar homônimos.
			for bout: Array in item.fights:
				var other := String(bout[9])
				if other == "" or _db.athletes.has(other):
					continue
				other = _aliases.get(other, other)
				if not _external.has(other):
					_external[other] = []
					if other.begins_with("s:"):
						_outside[other] = String(bout[2])
				var mirror := bout.duplicate()
				mirror[1] = {"D":"V","V":"D"}.get(bout[1], bout[1])
				mirror[2] = item.name
				mirror[9] = key
				_external[other].append(mirror)
		for fights_of: Array in _external.values():
			fights_of.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return _db.athletes


static func key_for_history(key: String) -> String:
	records()
	return _history.get(key, "")


static func key_for_stats(uid: String) -> String:
	records()
	return _stats.get(uid, "u:" + uid)


static func scout_bout(r: Array) -> Array:
	var method := String(r[3])
	var event := String(r[6]) if r.size() > 6 else ""
	return [r[0], "SR" if r[1] == "N" else r[1], r[2], method, method, r[4], r[5], event, 0, ""]


static func _source() -> Dictionary:
	if _library.is_empty():
		records()
		_library = Scout.library_data()
		for uid: String in _library:
			_register(_stats.get(uid, "u:" + uid), _library[uid].name)
		for item: String in _outside:
			_register(item, _outside[item])
		for league: String in RealBouts.league_keys():
			_register("l:" + league, league.replace("|", " ").strip_edges())
		for item: String in records():
			_register(item, records()[item].name)
	return _library


static func _register(key: String, display: String) -> void:
	var folded := Catalog.UFCFold(display)
	if not _names.has(folded):
		_names[folded] = []
	if not _names[folded].has(key):
		_names[folded].append(key)


static func key_of(w: GameWorld, f: Fighter) -> String:
	if f == null:
		return ""
	if RealWorld.is_real(w):
		records()
		var key := History.key_of(w, f)
		if _history.has(key):
			return _history[key]
		var uid := String(f.vida.get("ufcstats", ""))
		if uid != "":
			return _stats.get(uid, "u:" + uid)
		var league := String(f.vida.get("ligas", ""))
		if league != "":
			return "l:" + league
	return "w:%d" % f.id


static func fighter(w: GameWorld, key: String) -> Fighter:
	if w == null:
		return null
	if key.begins_with("w:"):
		return w.fighter(int(key.substr(2)))
	var session := "%d/%d/%d" % [w.get_instance_id(), w.fighters.size(), w.week]
	if session != _session:
		_ids.clear()
		for f: Fighter in w.fighters.values():
			var keys := [key_of(w, f)]
			if RealWorld.is_real(w):
				if f.vida.has("ufcstats"):
					keys.append("u:" + String(f.vida.ufcstats))
				if f.vida.has("ligas"):
					keys.append("l:" + String(f.vida.ligas))
			for k: String in keys:
				_ids[k] = -1 if _ids.has(k) and _ids[k] != f.id else f.id
		_session = session
	return w.fighter(int(_ids.get(_aliases.get(key, key), -1)))


static func documented(w: GameWorld, f: Fighter) -> Array:
	# Um atleta que retornou ao elenco usa a base da temporada.
	if f == null or not RealWorld.is_real(w) or RealWorld.is_real_fighter(f):
		return []
	var id := History.key_of(w, f)
	if id == "":
		return []
	var archive := records()
	return archive.get(_history.get(id, ""), {}).get("fights", [])


static func mirrored(w: GameWorld) -> bool:
	return MirrorWorld.ready() and MirrorWorld.is_mirror(w)


static func sample(key: String) -> Dictionary:
	if key.begins_with("l:"):
		var league := RealBouts.league_item(key.substr(2))
		var data := {"name":key.substr(2).replace("|", " ").strip_edges(), "nickname":league.get("apelido", ""),
			"dob":league.get("nasc", "")}
		if league.has("altura"):
			data["height_cm"] = league.altura
		if league.has("envergadura"):
			data["reach_cm"] = league.envergadura
		return data
	var rec: Dictionary = records().get(key, {})
	var uid := String(rec.get("uid", key.substr(2) if key.begins_with("u:") else ""))
	return _source().get(uid, {}) if uid != "" else {}


static func fights(key: String, w: GameWorld = null) -> Array:
	var source := _fights(key)
	return source.map(RealBouts.shown_bout) if mirrored(w) else source


static func _fights(key: String) -> Array:
	records()
	key = _aliases.get(key, key)
	if key.begins_with("s:"):
		return records().get(key, {}).get("fights", _external.get(key, []))
	if key.begins_with("l:"):
		return RealBouts.league_item(key.substr(2)).get("lutas", [])
	if _combined.has(key):
		return _combined[key]
	var out := []
	for r: Array in sample(key).get("recent", []):
		out.append(scout_bout(r))
	# O UFCStats já cobre as lutas de UFC. Só acrescentar ao recorte as
	# outras organizações documentadas pelo adversário no Sherdog.
	for extra: Array in _external.get(key, []):
		if RealBouts.tier_of(extra[7]) != 2:
			out.append(extra)
	if _external.has(key):
		out.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	_combined[key] = out
	return out


static func _reciprocal(name: String, owner: String, date: String, result: String) -> String:
	# O nome só seleciona candidatos. Exigir data, resultado inverso e rival
	# no histórico do outro lado. Sem confirmação, manter uma ficha daquela noite.
	_source()
	var other := ""
	var inverse := String({"V":"D", "D":"V", "E":"E", "SR":"N"}.get(result, "?"))
	for candidate: String in _names.get(Catalog.UFCFold(name), []):
		var uid := String(records().get(candidate, {}).get("uid", candidate.substr(2) if candidate.begins_with("u:") else ""))
		if uid == "":
			continue
		for fight: Array in _library[uid].get("recent", []):
			if fight[0] == date and fight[1] == inverse and Catalog.UFCFold(fight[2]) == Catalog.UFCFold(owner):
				if other != "" and other != uid:
					return ""
				other = uid
	return _stats.get(other, "u:" + other) if other != "" else ""


static func opponent(owner_key: String, owner: String, fight: Array, w: GameWorld = null) -> Dictionary:
	var code := String(fight[9]) if fight.size() > 9 else ""
	var key := ""
	var name := RealBouts.opponent_name(String(fight[2]))
	var event := String(fight[7])
	records()
	if records().has(code):
		key = code
	elif _aliases.has(code):
		key = _aliases[code]
	elif code != "" and code.contains("|") and not RealBouts.league_item(code).is_empty():
		key = "l:" + code
	elif code != "" and not code.contains(":") and _source().has(code):
		key = _stats.get(code, "u:" + code)
	elif RealBouts.tier_of(event) == 2 or (mirrored(w) and RealBouts.tier_of(MirrorBrands.unmask(event)) == 2):
		var candidate := MirrorWorld.original(name) if mirrored(w) else name
		var source_name := String(sample(owner_key).get("name", MirrorWorld.original(owner) if mirrored(w) else owner))
		key = _reciprocal(candidate, source_name, String(fight[0]), String(fight[1]))
	if key == "":
		key = code if code.begins_with("s:") else _snapshot_id(owner_key, name, fight)
	return {"key":key, "name":name, "owner":owner, "parent":owner_key, "bout":fight}


static func _snapshot_id(owner: String, name: String, fight: Array) -> String:
	return "b:" + JSON.stringify([owner, name, fight[0], fight[7]]).sha256_text().left(24)


static func from_history(w: GameWorld, f: Fighter, h: Dictionary) -> Dictionary:
	var name := String(h.get("opp_name", ""))
	var owner := key_of(w, f)
	var date := String(h.get("event_date", GameWorld.fight_date_text(int(h.week), true)))
	var fight := [date, h.get("res", ""), name, h.get("method", ""), h.get("detail", ""), int(h.get("round", 0)),
		h.get("event_clock", "%d:%02d" % [int(h.get("time", 0))/60, int(h.get("time", 0)) % 60]), h.get("event", ""), 0, h.get("opp_uid", "")]
	if h.get("real", false):
		return opponent(owner, f.display_name(), fight, w)
	# Um rival reconstruído nunca vira uma pessoa real por coincidência de nome.
	return {"key":_snapshot_id(owner, name, fight), "name":name, "owner":f.display_name(), "parent":owner,
		"bout":fight, "nation":h.get("opp_nation", ""), "record":h.get("opp_rec", ""), "simulated":true}


static func by_name(name: String, context: String, simulated: bool = false, w: GameWorld = null) -> Dictionary:
	var snapshot := {"key":_snapshot_id(context, name, ["", "", "", "", "", 0, "", context]),
		"name":name, "context":context, "simulated":simulated}
	if simulated:
		return snapshot
	# Não alterar IDs no mundo nem unir nomes ambíguos.
	records()
	_source()
	var original := MirrorWorld.original(name) if mirrored(w) else name
	var options: Array = _names.get(Catalog.UFCFold(original), [])
	if options.size() == 1:
		return {"key":options[0], "name":name, "context":context}
	if w != null:
		var in_game := options.filter(func(key: String) -> bool: return fighter(w, key) != null)
		if in_game.size() == 1:
			return {"key":in_game[0], "name":name, "context":context}
	return snapshot


static func saved(w: GameWorld) -> Dictionary:
	if w != null:
		return w.lore.get("archive_follow", {})
	if not FileAccess.file_exists(FAVORITES):
		return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(FAVORITES))
	return data if data is Dictionary else {}


static func is_followed(w: GameWorld, row: Dictionary) -> bool:
	var f := fighter(w, row.key)
	return w.is_followed(f) if f != null else saved(w).has(row.key)


static func toggle(w: GameWorld, row: Dictionary) -> bool:
	revision += 1
	var f := fighter(w, row.key)
	if f != null:
		w.toggle_follow(f)
		return true
	var pins := saved(w).duplicate()
	if pins.has(row.key):
		pins.erase(row.key)
	else:
		pins[row.key] = row.duplicate(true)
	if w != null:
		if pins.is_empty():
			w.lore.erase("archive_follow")
		else:
			w.lore["archive_follow"] = pins
		return true
	var file := FileAccess.open(FAVORITES, FileAccess.WRITE)
	if file == null:
		return false
	return file.store_string(JSON.stringify(pins))


static func index(w: GameWorld) -> Array:
	var rows := []
	var used := {}
	var mirror := mirrored(w)
	records()
	if w != null:
		for f: Fighter in w.fighters.values():
			if not w.is_followed(f) and not (RealWorld.is_real(w) and (History.is_legend(w, f) or RealWorld.is_real_fighter(f))):
				continue
			var key := key_of(w, f)
			used[key] = true
			if f.vida.has("ufcstats"):
				used["u:" + String(f.vida.ufcstats)] = true
			if f.vida.has("ligas"):
				used["l:" + String(f.vida.ligas)] = true
			var free := not f.retired and not Promotions.on_roster(w, f) and not Rival.signed(f) and not Leagues.signed(f)
			var label := I18n.t("Aposentado") if f.retired else I18n.t("Sem contrato exclusivo") if free else I18n.t("Na ativa")
			rows.append({"key":key, "name":f.display_name(), "detail":label + " · " + f.record_text(),
				"alias":f.nickname, "retired":f.retired, "free":free, "following":w.is_followed(f)})
	if w == null or RealWorld.is_real(w):
		for key: String in records():
			if not used.has(key):
				var r: Dictionary = records()[key]
				rows.append({"key":key, "name":MirrorWorld.athlete(r.name) if mirror else r.name, "detail":Fmt.plural(r.fights.size(),"luta registrada","lutas registradas")})
				used[key] = true
		if w == null:
			for league: String in RealBouts.league_keys():
				var team_key := "l:" + league
				var item := RealBouts.league_item(league)
				rows.append({"key":team_key, "name":league.replace("|", " ").strip_edges(),
					"alias":item.get("apelido", ""), "detail":I18n.t("Outras ligas") + " · " +
						Fmt.plural(item.get("lutas", []).size(), "luta registrada", "lutas registradas")})
				used[team_key] = true
		for key: String in _outside:
			if used.has(key):
				continue
			var name := String(_outside[key])
			rows.append({"key":key, "name":MirrorWorld.athlete(name) if mirror else name,
				"detail":Fmt.plural(_external[key].size(), "confronto registrado", "confrontos registrados")})
			used[key] = true
		for uid: String in _source():
			if _stats.has(uid) or used.has("u:" + uid):
				continue
			var r: Dictionary = _library[uid]
			if String(r.name).is_empty():
				continue
			var source := I18n.t("MMA")
			rows.append({"key":"u:" + uid, "name":MirrorWorld.athlete(r.name) if mirror else r.name,
				"alias":"" if mirror else r.get("nickname", ""), "detail":source + " · " + String(r.get("last", r.get("dob", "")))})
			used["u:" + uid] = true
	# Fichas sem contrato ou sem uma luta no acervo precisam aparecer na
	# mesma pesquisa. Um vínculo documentado anexa os aliases à linha existente.
	if not mirror and (w == null or RealWorld.is_real(w)):
		var by_key := {}
		for item: Dictionary in rows:
			by_key[item.key] = item
		for token: String in Catalog.doc().athletes:
			var bio := Catalog.athlete(token)
			var ref := catalog_ref(w, token)
			if by_key.has(ref):
				var item: Dictionary = by_key[ref]
				item.bio = token
				item.alias = String(item.get("alias", "")) + " " + " ".join(bio.get("aliases", []))
			elif ref.begins_with("c:") and bio.get("verified",false):
				var retired: bool = bio.get("status") == "aposentado_mma"
				var label := I18n.t("Aposentado") if retired else I18n.t("MMA")
				var item := {"key":ref,"name":bio.name,"detail":label,"retired":retired,"alias":" ".join(bio.get("aliases",[]))}
				rows.append(item)
				used[ref] = true
				by_key[ref] = item
	var pins := saved(w)
	for key: String in pins:
		if not used.has(key):
			rows.append(pins[key].duplicate())
	for row: Dictionary in rows:
		row["following"] = bool(row.get("following", false)) or pins.has(row.key)
		row["search"] = Catalog.UFCFold(String(row.name) + " " + String(row.get("alias", "")))
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return String(a.search) < String(b.search) if a.search != b.search else a.key < b.key)
	return rows

## A referência mais próxima da carreira prevalece sobre chaves externas.
static func catalog_ref(w: GameWorld, token: String) -> String:
	var bio := Catalog.athlete(token)
	var ids: Dictionary = bio.get("match_ids", {})
	for legacy: String in ids.get("history", []):
		if RealWorld.is_real(w):
			var f := History.fighter_of(w, legacy)
			if f != null and Catalog.key_of(w, f) == token:
				return key_of(w, f)
		var key := key_for_history(legacy)
		if key != "":
			return key
	for uid: String in ids.get("ufcstats", []):
		return key_for_stats(uid)
	for ref: String in bio.get("archive_refs", []):
		if ref.begins_with("scout:"):
			return key_for_stats(ref.trim_prefix("scout:"))
	# Pessoas de consulta com nome e data de nascimento coincidentes no
	# histórico podem reutilizar a linha. Não unir homônimos apenas por grafia.
	_source()
	var unique := ""
	for ref: String in _names.get(Catalog.UFCFold(bio.get("name", "")), []):
		var year := int(String(sample(ref).get("dob", "")).left(4))
		if year > 0 and year == int(bio.get("born", 0)):
			if unique != "":
				return "c:" + token
			unique = ref
	return unique if unique != "" else "c:" + token
