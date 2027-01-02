extends RefCounted
## Fonte factual imutável. A carreira simulada e o recorte publicado têm relógios separados.
const PATH := "res://data/world/catalogo_verificado.json"
const LABELS := {"aposentado_mma":"Aposentadoria do MMA documentada", "falecido":"Memória", "retorno_mma":"Retorno ao MMA documentado", "ativo_documentado":"Atividade documentada", "inativo_na_promocao":"Inativo na promoção; aposentadoria não confirmada", "nao_revisado":"Status factual ainda não revisado"}
const Directory := preload("res://scripts/systems/ufc_directory.gd")
static var _data: Dictionary = {}

static func doc() -> Dictionary:
	if _data.is_empty():
		_data = DataDB._load(PATH)
	return _data

static func athlete(key: String) -> Dictionary:
	return doc().get("athletes", {}).get(key, {})

static func key_of(w: GameWorld, f: Fighter) -> String:
	if f == null or not RealWorld.is_real(w):
		return ""
	var refs: Dictionary = doc().get("identity_refs", {})
	var key := ""
	var stats := String(f.vida.get("ufcstats", ""))
	if stats != "":
		key = String(refs.get("ufcstats:" + stats, ""))
	if key == "":
		var history_ids: Dictionary = w.lore.get("ids", {})
		# JSON salva números como float; find_key(int) é estrito e perderia a ligação após carga.
		for history_key: String in history_ids:
			if int(history_ids[history_key]) == f.id:
				key = String(refs.get("history:" + history_key, ""))
				break
	var a := athlete(key)
	# ID liga a entidade; nome/ano protegem fichas renomeadas pelo editor. Nome nunca faz merge.
	if a.is_empty() or int(a.get("born", 0)) != f.birth_year:
		return ""
	var aliases: Array = a.get("aliases", [a.get("name", "")])
	var accepted := false
	for alias: String in aliases:
		if UFCFold(alias) == UFCFold(" ".join(f.root_name())):
			accepted = true
	return key if accepted else ""

## Consulta sem migração: também protege arquivos antigos sem catalogo_status.
## IDs de lendas mortos são poucos; não percorre todos os lutadores no hot path do matchmaking.
static func memorial_block(w: GameWorld, f: Fighter) -> bool:
	if f == null:
		return false
	if f.vida.get("catalogo_status", "") == "falecido":
		return true
	if not RealWorld.is_real(w):
		return false
	var ids: Dictionary = w.lore.get("ids", {})
	for key: String in doc().get("memorial_keys", []):
		var a := athlete(key)
		for history_id: String in a.match_ids.history:
			if int(ids.get(history_id, -99999)) == f.id and key_of(w,f) == key:
				var d := GameWorld.date_of(w.week)
				return status_at(a,"%04d-%02d-%02d" % [d.year,d.month,d.day]) == "falecido"
	return false

static func status_at(a: Dictionary, date: String) -> String:
	if not bool(a.get("verified", false)):
		return "nao_revisado"
	var state := "nao_revisado"
	for e: Dictionary in a.get("events", []):
		if String(e.date) <= date:
			state = String(e.state)
	if String(a.get("status_at", "9999")) <= date:
		state = String(a.status)
	return state

static func label(a: Dictionary) -> String:
	return String(LABELS.get(a.get("status", "nao_revisado"), LABELS.nao_revisado))

static func team_name(id: String) -> String:
	return String(doc().get("teams", {}).get(id, {}).get("name", id))

static func matches(a: Dictionary, query: String) -> bool:
	var tags := String(a.get("name", "")) + " " + label(a)
	for alias: String in a.get("aliases", []):
		tags += " " + alias
	for link: Dictionary in a.get("affiliations", []):
		tags += " " + team_name(String(link.team))
	return query == "" or UFCFold(tags).contains(UFCFold(query))

static func UFCFold(text: String) -> String:
	return Directory.fold(text)

## Somente geração de carreira oficial nova, após montar a história e antes de marcar lutas.
## Não é migração: abrir/consultar um save antigo nunca troca equipe, cartel ou aposentadoria.
static func opening(w: GameWorld) -> void:
	if not RealWorld.is_real(w) or RealWorld.uses_import():
		return
	var date := GameWorld.date_of(w.week)
	var day := "%04d-%02d-%02d" % [date.year, date.month, date.day]
	for f: Fighter in w.fighters.values():
		var key := key_of(w, f)
		var a := athlete(key)
		if not bool(a.get("verified", false)) or bool(a.get("factual_only", false)):
			continue
		var state := status_at(a, day)
		if state in ["aposentado_mma", "falecido"]:
			f.retired = true
			f.team_id = -1
			f.contract = {}
			f.vida["catalogo_status"] = state
			f.vida["catalogo_consulta"] = doc().checked_at
			# Aposentadoria não é morte: uma volta deliberada da carreira continua possível.
			if state == "falecido":
				f.vida["noback"] = -1
		else:
			if state == "inativo_na_promocao":
				f.vida["catalogo_status"] = state
			elif state == "retorno_mma":
				# Só geração nova: a volta documentada vem depois da aposentadoria anterior.
				f.retired = false
				f.vida.erase("catalogo_status")
			for link: Dictionary in a.get("affiliations", []):
				if link.kind != "equipe" or link.status != "atual_no_recorte":
					continue
				for t: Team in w.teams.values():
					if t.name == team_name(String(link.team)):
						f.team_id = t.id
		w.event_counters["_catalogo_real"] = 1


## Notas sobre como uma referência foi conferida: ficam no insumo e nunca aparecem na história.
static func editorial_note(text: String) -> bool:
	var lower := text.to_lower()
	for term: String in ["fonte", "documentad", "ufcstats", "sherdog", "tapology", "recorte", "perfil oficial", "não confirma", "não comprova", "não informado", "registro histórico"]:
		if lower.contains(term):
			return true
	return false


## As frases publicadas sobre o atleta que valem no mundo do jogo: a despedida de quem ainda luta aqui
## (ou que já voltou) não entra, porque nesta carreira ela não aconteceu.
static func story(w: GameWorld, f: Fighter) -> Array:
	var a := athlete(key_of(w, f)) if not MirrorWorld.is_mirror(w) else {}
	var out: Array = []
	if not bool(a.get("verified", false)):
		return out
	for text: String in a.get("bio", []):
		if not editorial_note(text) and ((f.retired and f.retired_week < 0) or not _farewell(text)):
			out.append(text)
	return out


## Os marcos publicados com data completa, só até o dia em que o jogo começa: [{week, text, end}].
static func milestones(w: GameWorld, f: Fighter) -> Array:
	var a := athlete(key_of(w, f)) if not MirrorWorld.is_mirror(w) else {}
	var out: Array = []
	if not bool(a.get("verified", false)):
		return out
	var rows: Array = []
	for part: String in ["events", "career_milestones", "post_career"]:
		if a.get(part) is Array:
			rows.append_array(a[part])
	for it: Dictionary in rows:
		var d := String(it.get("date", "")).split("-")
		var text := String(it.get("text", ""))
		if d.size() != 3 or not d[0].is_valid_int() or text == "" or editorial_note(text):
			continue
		var week := History._raw_week(int(d[0]), int(d[1]), int(d[2]))
		if week < 0:
			out.append({"week": week, "text": text, "end": _farewell(text)})
	return out


static func _farewell(text: String) -> bool:
	var lower := text.to_lower()
	return lower.contains("aposentadoria") or lower.contains("desped") or lower.contains("encerrou")
