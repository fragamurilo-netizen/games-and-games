extends RefCounted
## Identidade, recorte publicado e vínculo na simulação são camadas distintas.
const Archive := preload("res://scripts/systems/real_catalog.gd")
const Directory := preload("res://scripts/systems/ufc_directory.gd")
const NHL := "res://data/world/"
const MIRROR_FILE := "user://editor_ficticio_v1.json"
const MIRROR_ID := "espelho/"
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
const CareerEdit := preload("res://scripts/systems/career_edit.gd")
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
			row["league_key"] = String(p.get("chave_ligas",""))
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


## O vínculo se resolve uma vez, antes de trocar os nomes. O mapa fica na
## instância do mundo e não entra no arquivo da carreira nem consome sorteios.
static func bind_world(w: GameWorld) -> void:
	if w.has_meta(&"editor_by_id"):
		return
	var by_id := {}
	var by_fighter := {}
	var rows := all()
	for row: Dictionary in rows.values():
		var f := _lookup(w,row)
		if f == null:
			continue
		var code := String(row.id)
		by_id[code] = f.id
		if by_fighter.has(f.id):
			var previous: Dictionary = rows[by_fighter[f.id]]
			if not previous.orgs.is_empty() or row.orgs.is_empty():
				continue
		by_fighter[f.id] = code
	var legends := {}
	for key: String in w.lore.get("ids",{}):
		legends[int(w.lore.ids[key])] = key
	for f: Fighter in w.fighters.values():
		if by_fighter.has(f.id):
			continue
		var stable := ""
		for key: String in ["ufcstats","chave_ligas","ligas"]:
			if not String(f.vida.get(key,"")).is_empty():
				stable = key + ":" + String(f.vida[key])
				break
		if stable.is_empty() and legends.has(f.id):
			stable = "lore:" + String(legends[f.id])
		if stable.is_empty():
			# Um prospecto gerado não é o atleta de mesmo número de outra semente.
			stable = "slot:%d:%d" % [w.seed,f.id]
		var code := "athlete:" + stable
		if by_id.has(code):
			code += ":%s:%d" % [f.division,f.birth_year]
		if by_id.has(code):
			continue
		by_fighter[f.id] = code
		by_id[code] = f.id
	w.set_meta(&"editor_by_id",by_id)
	w.set_meta(&"editor_by_fighter",by_fighter)


static func overlay_for(id: String) -> String:
	return MIRROR_FILE if id.begins_with(MIRROR_ID) else OVERLAY


static func code_for(id: String) -> String:
	return id.trim_prefix(MIRROR_ID)


static func title_for(org: String, mirror: bool) -> String:
	if org == "free":
		return "Sem contrato"
	if org == "archive":
		return "Aposentados"
	if not mirror:
		return title(org)
	if MirrorBrands.BRANDS.has(org):
		return String(MirrorBrands.BRANDS[org][1])
	return "Circuito independente"


## O menu abre antes da simulação. Somente nomes com vínculo de elenco
## entram nesta lista rápida. As equipes e o histórico usam o mundo completo.
static func opening(mirror: bool, personal: Dictionary) -> Dictionary:
	var entries := {}
	var roster := {}
	for row: Dictionary in all().values():
		for org: String in row.orgs:
			if row.id.begins_with("jogo:"):
				roster[org + "/" + Directory.fold(row.name)] = true
	for row: Dictionary in all().values():
		if row.orgs.is_empty():
			continue
		var orgs := {}
		for org: String in row.orgs:
			if mirror and not MirrorBrands.BRANDS.has(org):
				continue
			if String(row.id).contains(":fonte:") and roster.has(org + "/" + Directory.fold(row.name)):
				continue
			orgs[org] = {"state":"elenco"}
		if orgs.is_empty():
			continue
		var id := MIRROR_ID + String(row.id) if mirror else String(row.id)
		var display := MirrorWorld.athlete(row.name) if mirror else String(row.name)
		if mirror and row.get("league_key","") != "":
			display = String(MirrorWorld._book.homonimos.get(row.league_key,display))
		if mirror and not Edition.store and display == String(row.name):
			continue
		var changed: Dictionary = personal.get(id,{}).get("edit",{})
		if changed.has("first") or changed.has("last"):
			var first := display.get_slice(" ",0)
			display = String(changed.get("first",first)) + " " + String(changed.get("last",display.substr(first.length()+1)))
		var team := MirrorWorld.gym(row.team) if mirror else String(row.team)
		var aliases: Array = [] if mirror else row.aliases
		entries[id] = {"id":id,"name":display,"orgs":orgs,"aliases":aliases,"team":"" if mirror and not Edition.store and team == row.team else team,
			"division":row.division,"state":"elenco"}
	return entries


## Os dados visíveis vêm só do atleta pronto. No espelho não entram apelidos,
## links, fotos, observações nem o histórico de nomes do outro universo.
static func catalog(w: GameWorld) -> Dictionary:
	if w == null:
		return all() if AppSettings.world_real else {}
	if int(w.get_meta(&"editor_revision",-1)) == user_revision:
		return w.get_meta(&"editor_catalog")
	var mirror := MirrorWorld.is_mirror(w)
	var rows := all()
	var out := {}
	var bindings: Dictionary = w.get_meta(&"editor_by_fighter",{})
	for fid: int in bindings:
		var f := w.fighter(fid)
		if f == null:
			continue
		var code := String(bindings[fid])
		var id := MIRROR_ID + code if mirror else code
		var source: Dictionary = rows.get(code,{})
		var club := w.team(f.team_id)
		var orgs := {}
		for org: String in source.get("orgs",{}):
			if not mirror or MirrorBrands.BRANDS.has(org):
				orgs[org] = {"state":"elenco"}
		if orgs.is_empty():
			var org := RealOrgs.roster_code(w,f)
			if org.is_empty() or (mirror and not MirrorBrands.BRANDS.has(org)):
				org = "archive" if f.retired else "free"
			orgs[org] = {"state":"elenco"}
		var aliases: Array = [] if mirror else (source.get("aliases",[]) as Array).duplicate()
		if not f.nickname.is_empty():
			aliases.append(f.nickname)
		out[id] = {"id":id,"name":f.display_name(),"orgs":orgs,"aliases":aliases,
			"team":club.name if club != null else "", "division":f.division,"birth":f.birth_year,
			"archive":"" if mirror else source.get("archive",""),"stats":"","state":"elenco","sources":[]}
	w.set_meta(&"editor_revision",user_revision)
	w.set_meta(&"editor_catalog",out)
	return out


static var _world_key := ""
static var _world_names: Dictionary = {}


## O atleta desta ficha na carreira aberta (null se não entrou). Pela ficha do UFCStats, pela
## lenda do arquivo e, para PFL, ONE e regionais, pelo nome com a organização e a categoria (3.48:
## antes só UFC e arquivo eram achados e o editor dizia que o resto não estava no jogo).
static func career_fighter(w: GameWorld, row: Dictionary) -> Fighter:
	if w == null or row.is_empty():
		return null
	var id := String(row.id)
	if id.begins_with(MIRROR_ID) != MirrorWorld.is_mirror(w):
		return null
	if w.has_meta(&"editor_by_id"):
		return w.fighter(int(w.get_meta(&"editor_by_id").get(code_for(id),-1)))
	return null if MirrorWorld.is_mirror(w) else _lookup(w,row)


static func _lookup(w: GameWorld, row: Dictionary) -> Fighter:
	if w == null or not RealWorld.is_real(w):
		return null
	if row.archive != "":
		var candidate: Dictionary = Archive.athlete(row.archive)
		for history_key: String in candidate.get("match_ids", {}).get("history", []):
			var f := w.fighter(int(w.lore.get("ids", {}).get(history_key, -1)))
			if f != null and Archive.key_of(w, f) == row.archive:
				return f
	var key := "%d|%d" % [w.get_instance_id(), w.fighters.size()]
	if key != _world_key:
		_world_names.clear()
		for f: Fighter in w.fighters.values():
			if not RealWorld.is_real_fighter(f):
				continue
			var n := Directory.fold(f.first + " " + f.last)
			if not _world_names.has(n):
				_world_names[n] = []
			(_world_names[n] as Array).append(f.id)
		_world_key = key
	var found: Array = _world_names.get(Directory.fold(String(row.name)), [])
	if found.is_empty():
		return null
	var best: Fighter = null
	var best_score := -1
	for fid: int in found:
		var f := w.fighter(fid)
		if f == null:
			continue
		var score := 0
		if row.get("league_key","") != "" and f.vida.get("chave_ligas","") == row.league_key:
			score += 16
		if row.stats != "":
			if f.vida.get("ufcstats", "") != row.stats:
				continue
			score += 8
		for org: String in row.orgs:
			if String(f.vida.get("liga_real", "")) == org or RealOrgs.roster_code(w, f) == org:
				score += 4
		if row.division != "" and f.division == String(row.division):
			score += 2
		if score > best_score:
			best_score = score
			best = f
	return best


## Campos que o editor grava para as carreiras novas (3.48). Contrato, bolsa e dinheiro ficam de
## fora: são da carreira, não do atleta.
const EDIT_KEYS := ["first", "last", "nickname", "city", "nation", "age", "height_cm", "reach_cm", "natural_kg",
	"base", "base2", "stance", "trait_a", "trait_b", "potential", "popularity"]


static func editable(key: String) -> bool:
	return key in EDIT_KEYS or key in Fighter.ATTRS


static func _scalar(v: Variant) -> bool:
	return v is String or v is int or v is float or v is bool


## A ficha do índice de um atleta do mundo ("" se não há). Pelo nome e conferindo com
## `career_fighter`, para não trocar homônimos.
static func row_for(w: GameWorld, f: Fighter) -> String:
	if w == null or f == null:
		return ""
	if w.has_meta(&"editor_by_fighter"):
		var code := String(w.get_meta(&"editor_by_fighter").get(f.id,""))
		return MIRROR_ID + code if not code.is_empty() and MirrorWorld.is_mirror(w) else code
	var n := Directory.fold(f.first + " " + f.last)
	for row: Dictionary in all().values():
		if Directory.fold(String(row.name)) != n:
			continue
		if career_fighter(w, row) == f:
			return String(row.id)
	return ""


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
		# 3.48: as edições do atleta (campo → valor) e o visual. Campo estranho invalida a linha
		# inteira, não o arquivo: a cópia segue legível nas versões antigas (alias e nota).
		if e.has("edit"):
			if not e.edit is Dictionary:
				return {"ok":false, "rows":{}}
			for key: Variant in e.edit:
				if not key is String or not editable(key) or not _scalar(e.edit[key]):
					return {"ok":false, "rows":{}}
		if e.has("look") and not e.look is Dictionary or e.has("oficina") and not e.oficina is Dictionary:
			return {"ok":false, "rows":{}}
	return {"ok":true, "rows":d.rows}


static func write_personal(id: String, alias: String, note: String, path: String = OVERLAY) -> Error:
	if alias.length() > 60 or note.length() > 280:
		return ERR_INVALID_PARAMETER
	if path == OVERLAY:
		path = overlay_for(id)
	var doc := read_personal(path)
	if not doc.ok:
		return ERR_FILE_CORRUPT
	var entry: Dictionary = (doc.rows as Dictionary).get(id, {}).duplicate(true)
	entry["alias"] = alias.strip_edges()
	entry["note"] = note.strip_edges()
	return write_entry(id, entry, path)


## Grava as edições de um atleta para as carreiras novas: junta `changes` às que já havia e guarda
## o visual (`look` e `look0`) e as criações da Oficina (`oficina`) quando vierem. `reset` apaga as
## edições (o apelido de busca e a nota ficam).
static func write_edits(id: String, changes: Dictionary, look: Dictionary = {}, reset: bool = false, path: String = OVERLAY) -> Error:
	if path == OVERLAY:
		path = overlay_for(id)
	var doc := read_personal(path)
	if not doc.ok:
		return ERR_FILE_CORRUPT
	var entry: Dictionary = (doc.rows as Dictionary).get(id, {"alias": "", "note": ""}).duplicate(true)
	if reset:
		for k: String in MARKS:
			entry.erase(k)
	else:
		var edit: Dictionary = entry.get("edit", {})
		for k: String in changes:
			if editable(k) and _scalar(changes[k]):
				edit[k] = changes[k]
		if not edit.is_empty():
			entry["edit"] = edit
		if look.has("look"):
			entry["look"] = {"look": look.look, "look0": look.get("look0", {})}
		if look.get("oficina") is Dictionary:
			entry["oficina"] = look.oficina
			if (look.oficina as Dictionary).is_empty():
				entry.erase("oficina")
	return write_entry(id, entry, path)


## O que marca a linha como editada, além do apelido de busca e da nota.
const MARKS := ["edit", "look", "oficina"]


static func edited(e: Dictionary) -> bool:
	return MARKS.any(func(k: String) -> bool: return e.has(k))


static func edits_of(id: String) -> Dictionary:
	var doc := read_personal(overlay_for(id))
	return ((doc.rows as Dictionary).get(id, {}) as Dictionary).get("edit", {}) if doc.ok else {}


static func edited_count(path: String = OVERLAY) -> int:
	var doc := read_personal(path)
	var n := 0
	if doc.ok:
		for e: Dictionary in (doc.rows as Dictionary).values():
			if edited(e):
				n += 1
	return n


static func write_entry(id: String, entry: Dictionary, path: String = OVERLAY) -> Error:
	if path in [OVERLAY,MIRROR_FILE] and path != overlay_for(id):
		return ERR_INVALID_PARAMETER
	if not all().has(code_for(id)) and not code_for(id).begins_with("athlete:"):
		return ERR_INVALID_PARAMETER
	var doc := read_personal(path)
	if not doc.ok:
		return ERR_FILE_CORRUPT
	var rows: Dictionary = doc.rows
	var empty := String(entry.get("alias", "")) == "" and String(entry.get("note", "")) == "" and not edited(entry)
	if empty:
		rows.erase(id)
	else:
		entry["alias"] = String(entry.get("alias", ""))
		entry["note"] = String(entry.get("note", ""))
		rows[id] = entry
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
	if err == OK and path in [OVERLAY,MIRROR_FILE]:
		user_revision += 1
	return err


## Carreira nova do Mundo real (e o mundo do editor): as edições salvas no editor entram em cada
## atleta achado. Chamado por `WorldGenerator.generate` depois da história. Devolve quantos.
static func apply_edits(w: GameWorld, path: String = OVERLAY) -> int:
	var mirror := MirrorWorld.is_mirror(w)
	if mirror and path == OVERLAY:
		path = MIRROR_FILE
	var doc := read_personal(path)
	if not doc.ok or doc.rows.is_empty():
		return 0
	if not w.has_meta(&"editor_by_id"):
		if mirror:
			return 0
		bind_world(w)
	var n := 0
	for id: String in doc.rows:
		if id.begins_with(MIRROR_ID) != mirror:
			continue
		var e: Dictionary = doc.rows[id]
		if not edited(e):
			continue
		var f := career_fighter(w, {"id":id})
		if f == null:
			continue
		apply_to(w, f, _past_pack(f, e) if mirror else e)
		n += 1
	return n


## O pacote do jogador é onde a edição do atleta mora agora. O que ele diz vale mais que a edição antiga do Editor.
static func _past_pack(f: Fighter, e: Dictionary) -> Dictionary:
	var base := String(f.vida.get("base", f.display_name().strip_edges()))
	var out := e.duplicate()
	for p: Dictionary in ModBuilder.mine():
		var row: Dictionary = p.atletas.get(base, {}) if p.ativo else {}
		if row.is_empty():
			continue
		var edit: Dictionary = (out.get("edit", {}) as Dictionary).duplicate()
		for k: String in (row.get("ficha", {}) as Dictionary).keys() + (["first", "last"] if row.has("nome") else []) + (["nickname"] if row.has("apelido") or row.has("sem_apelido") else []):
			edit.erase(k)
		out["edit"] = edit
		if row.has("modelo"):
			out.erase("look")
			out.erase("oficina")
	return out


## Uma linha do arquivo pessoal num atleta: os campos válidos (com as mesmas regras do editor de
## carreira) e o visual.
static func apply_to(w: GameWorld, f: Fighter, e: Dictionary) -> void:
	var changes := {}
	for k: String in e.get("edit", {}):
		if not editable(k):
			continue
		var v: Variant = e.edit[k]
		if k in Fighter.ATTRS or k in ["potential", "popularity"]:
			v = clampf(float(v), 1.0 if k != "popularity" else 0.0, 100.0)
		elif k in ["age", "height_cm", "reach_cm"]:
			v = int(v)
		elif k == "natural_kg":
			v = float(v)
		elif k in ["base", "base2"] and v != "" and not Styles.bases().has(String(v)):
			continue
		elif k in ["trait_a", "trait_b"] and f.traits.size() < 2:
			continue
		elif k == "nation" and DataDB.nation(String(v)).is_empty():
			continue
		changes[k] = v
	CareerEdit._apply_athlete(w, f, changes)
	if e.get("look") is Dictionary and (e.look as Dictionary).has("look"):
		f.look = (e.look.look as Dictionary).duplicate(true)
		if (e.look as Dictionary).has("look0"):
			f.look0 = (e.look.look0 as Dictionary).duplicate(true)
		VisualIdentity.sync(f)
	if e.get("oficina") is Dictionary:
		Workshop.wear_all(f, Workshop.clean_parts(e.oficina))
	f.vida["editado"] = 1
