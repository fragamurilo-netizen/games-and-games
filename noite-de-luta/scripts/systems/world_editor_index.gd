extends RefCounted
## Identidade, recorte publicado e vínculo na simulação são camadas distintas.
const Archive := preload("res://scripts/systems/real_catalog.gd")
const Directory := preload("res://scripts/systems/ufc_directory.gd")
const NHL := "res://data/world/"
const OVERLAY := "user://editor_mundo_real_v1.json"
const STATES := {
	"ativo": "Ativo no recorte", "desligado": "Desligado", "inativo": "Inativo na organização",
	"arquivo": "Histórico", "aposentado": "Aposentadoria documentada",
	"memoria": "Memória", "elenco": "Elenco do jogo", "pendente": "Não confirmado"}
const ORGS := {"ufc": "UFC", "pfl": "PFL", "one": "ONE Championship", "mvp": "MVP MMA",
	"rizin": "RIZIN", "ksw": "KSW", "oktagon": "OKTAGON MMA", "cw": "Cage Warriors", "aca": "ACA",
	"lfa":"LFA", "brave":"BRAVE CF", "uaew":"UAE Warriors", "jungle":"Jungle Fight", "deep":"DEEP",
	"shooto":"Shooto Brasil", "efc":"EFC", "sft":"SFT", "ares":"ARES FC", "tuffnuff":"Tuff-N-Uff",
	"cagetitans":"Cage Titans", "cffc":"CFFC", "fury":"Fury FC", "fen":"FEN", "rcc":"RCC",
	"lux":"Lux Fight League", "uwc":"UWC Mexico", "roadfc":"ROAD FC", "cagedsteel":"Caged Steel",
	"fightnights":"Fight Nights", "levels":"Levels Fight League", "unified":"Unified MMA",
	"superior":"Superior Challenge", "thunder":"Thunder Fight", "alash":"Alash Pride",
	"clanwars":"Clan Wars", "eternal":"Eternal MMA", "fightstar":"FightStar", "future":"Future FC",
	"hex":"Hex Fight Series", "welovemma":"We Love MMA", "wwfc":"WWFC"}
const NGANNOU := "legacy-history:ngannou"
static var _rows: Dictionary = {}
static var user_revision := 0


static func title(org: String) -> String:
	return ORGS.get(org, org.to_upper())


static func state_label(state: String) -> String:
	return STATES.get(state, STATES.pendente)


static func _row(id: String, name: String) -> Dictionary:
	if not _rows.has(id):
		_rows[id] = {"id":id, "name":name, "orgs":{}, "aliases":[], "team":"", "division":"",
			"birth":0, "archive":"", "stats":"", "state":"pendente", "sources":[]}
	return _rows[id]


static func _origin(row: Dictionary, organization: String, membership: String, observation: String, source: String = "") -> void:
	row.orgs[organization] = {"state":membership, "observation":observation, "source":source}


static func _from_history(catalog: Dictionary) -> void:
	var histories: Dictionary = DataDB._load(NHL + "historia_real.json").get("lendas", {})
	for key: String in catalog.get("athletes", {}):
		var entry: Dictionary = catalog.athletes[key]
		var id := String(entry.get("canonical_id", ""))
		if id.is_empty():
			continue
		var row := _row(id, String(entry.name))
		row.archive = key
		row.birth = int(entry.get("born", 0))
		row.aliases = (entry.get("aliases", []) as Array).duplicate()
		var status := String(entry.get("status", ""))
		row.state = ("aposentado" if status == "aposentado_mma" else ("memoria" if status == "falecido" else "arquivo"))
		if not bool(entry.get("verified", false)):
			row.state = "arquivo"
		var history_key := String(entry.get("history_key", ""))
		var h: Dictionary = histories.get(history_key, {})
		if not h.is_empty():
			row.division = h.get("div", "")
			var nickname := String(h.get("a", ""))
			if not nickname.is_empty() and nickname not in row.aliases:
				row.aliases.append(nickname)
		# Não inferir UFC para todo o arquivo: ele também contém gente de outras promoções.
	if not _rows.has(NGANNOU):
		return
	var francis: Dictionary = _rows[NGANNOU]
	francis.state = "pendente"
	_origin(francis, "ufc", "desligado", "Saída em janeiro de 2023; deixou vago o título dos pesados.",
		"https://www.ufc.com/news/ufc-reigning-heavyweight-champions-modern-era-lesnar-velasquez-miocic-ngannou-jones")
	_origin(francis, "pfl", "desligado", "Campeão Super Fights em outubro de 2024; separação anunciada em março de 2026.",
		"https://x.com/PFLMMA/status/2029909560585027777")
	_origin(francis, "mvp", "arquivo", "Vitória em 16/05/2026. Participar de um card não comprova contrato vigente.",
		"https://www.mostvaluablepromotions.com/francis-ngannou-remains-heavyweight-lineal-champion-with-first-round-finish-of-phillipe-lins/")
	francis.sources = ["https://pflmma.com/event/2024-superfights-2", "https://www.ufc.com/athlete/francis-ngannou"]
	francis.status_note = "O arquivo da simulação o coloca entre aposentados. Não há confirmação factual de aposentadoria ou contrato vigente neste recorte."


static func all() -> Dictionary:
	if not _rows.is_empty():
		return _rows
	var catalog := Archive.doc()
	_from_history(catalog)
	var raw := DataDB._load(NHL + "ufc_ativos.json")
	var profiles: Dictionary = DataDB._load(NHL + "perfis_ufc.json").get("atletas", {})
	var refs: Dictionary = catalog.get("identity_refs", {})
	for key: String in raw.get("atletas", {}):
		var p: Dictionary = raw.atletas[key]
		var info: Dictionary = profiles.get(key, {})
		var stats := String(info.get("ufcstats", ""))
		var fact: Dictionary = catalog.get("athletes", {}).get(refs.get("ufcstats:" + stats, ""), {})
		var canonical := String(fact.get("canonical_id", ""))
		if canonical != "" and Directory.fold(String(fact.name)) != Directory.fold(String(p.nome)):
			canonical = ""
		var row := _row("ufc:" + key if canonical.is_empty() else canonical, String(p.nome))
		var current := String(p.get("status", ""))
		var member := "ativo" if current == "ativo" else ("inativo" if current in ["inativo","aposentado"] else "pendente")
		_origin(row, "ufc", member, "Lista publicada em " + String(raw.consulta) + ".",
			"https://www.ufc.com.br/athlete/" + String(p.get("ufc",key)))
		row.stats = stats
		row.team = info.get("equipe", "")
		row.division = p.get("div", row.division)
	var leagues := DataDB._load(NHL + "perfis_ligas.json")
	for key: String in leagues.get("atletas", {}):
		var p: Dictionary = leagues.atletas[key]
		var org := String(p.get("liga", "")).to_lower()
		if org not in ["pfl", "one"]:
			continue
		var row := _row(org + ":fonte:" + key, String(p.nome))
		row.team = p.get("equipe", "")
		row.division = p.get("categoria", "")
		_origin(row, org, "pendente", "Ficha de referência de " + String(leagues.consulta) + "; não comprova contrato.", String(p.get("fonte", "")))
	var regional := DataDB._load(NHL + "elenco_regional.json")
	for div: String in regional.get("categorias", {}):
		for p: Dictionary in regional.categorias[div]:
			var org := String(p.get("org", ""))
			if org.is_empty():
				continue
			var name := (String(p.nome) + " " + String(p.sobrenome)).strip_edges()
			var id := "jogo:" + org + ":" + RealPhotos.slug(String(p.nome), String(p.sobrenome))
			if _rows.has(id):
				# Sem fonte/ID universal, uma colisão não autoriza fundir identidades.
				id += ":" + str(int(p.get("nascimento",0))) + ":" + div
				while _rows.has(id):
					id += ":s"
			var row := _row(id, name)
			row.division = div
			row.team = p.get("academia", "")
			if p.get("apelido", "") != "":
				row.aliases.append(p.apelido)
			_origin(row, org, "elenco", "Cadastro regional do jogo. Identidade externa e contrato não confirmados.")
	return _rows


static func state_of(row: Dictionary, org: String) -> String:
	if String(row.state) in ["aposentado", "memoria"]:
		return row.state
	return row.orgs.get(org, {}).get("state", row.state)


static func matches(row: Dictionary, query: String, org: String, state: String, personal: Dictionary) -> bool:
	if org != "" and not row.orgs.has(org):
		return false
	if state != "":
		var accepted := state_of(row, org) == state
		if org == "" and not accepted:
			for org_key: String in row.orgs:
				if state_of(row, org_key) == state:
					accepted = true
					break
		if not accepted:
			return false
	var tokens := RealPhotos.slug(query, "").split("-", false)
	if tokens.is_empty():
		return true
	var organizations: PackedStringArray = []
	for org_key: String in row.orgs:
		organizations.append(title(org_key))
	var s := Directory.fold(String(row.name) + " " + " ".join(row.aliases) + " " + row.team
		+ " " + " ".join(organizations) + " " + String(personal.get("alias", "")))
	for token: String in tokens:
		if not s.contains(token):
			return false
	return true


static func career_fighter(w: GameWorld, row: Dictionary) -> Fighter:
	if w == null or not RealWorld.is_real(w):
		return null
	if row.archive != "":
		var candidate: Dictionary = Archive.athlete(row.archive)
		for history_key: String in candidate.get("match_ids", {}).get("history", []):
			var f := w.fighter(int(w.lore.get("ids", {}).get(history_key, -1)))
			if f != null and Archive.key_of(w, f) == row.archive:
				return f
	if row.stats == "":
		return null
	var matched: Fighter = null
	for f: Fighter in w.fighters.values():
		if f.vida.get("ufcstats", "") == row.stats and Directory.fold(f.first + " " + f.last) == Directory.fold(row.name):
			if matched != null:
				return null
			matched = f
	return matched


static func read_personal(path: String = OVERLAY) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok":true, "rows":{}}
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path)) != OK:
		return {"ok":false, "rows":{}}
	var d: Variant = parser.data
	if not d is Dictionary or d.get("version") != 1 or not d.get("rows") is Dictionary:
		return {"ok":false, "rows":{}}
	for k: String in d.rows:
		var e: Variant = d.rows[k]
		if not e is Dictionary or not e.get("alias") is String or not e.get("note") is String:
			return {"ok":false, "rows":{}}
	return {"ok":true, "rows":d.rows}


static func write_personal(id: String, alias: String, note: String, path: String = OVERLAY) -> Error:
	if not all().has(id) or alias.length() > 60 or note.length() > 280:
		return ERR_INVALID_PARAMETER
	var doc := read_personal(path)
	if not doc.ok:
		return ERR_FILE_CORRUPT
	var rows: Dictionary = doc.rows
	if alias.strip_edges() == "" and note.strip_edges() == "":
		rows.erase(id)
	else:
		rows[id] = {"alias":alias.strip_edges(), "note":note.strip_edges()}
	var tmp := path + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var payload := JSON.stringify({"version":1, "rows":rows})
	file.store_string(payload)
	file.flush()
	var err := file.get_error()
	file.close()
	if err != OK:
		return err
	if FileAccess.get_file_as_string(tmp) != payload:
		return ERR_FILE_CANT_WRITE
	# Só substitui o documento anterior depois de gravar o temporário por inteiro.
	err = DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path))
	if err == OK and path == OVERLAY:
		user_revision += 1
	return err
