extends RefCounted
## Diretório de fontes. Observações de equipe e passagens anteriores ficam
## separadas do contrato que a simulação mantém em Fighter.team_id.
const PATH := "res://data/world/academias_reais.json"
static var _directory := {}
static var _index := {}
static var _legacy := {}


static func directory() -> Dictionary:
	if _directory.is_empty() and FileAccess.file_exists(PATH):
		var data := DataDB._load(PATH)
		_directory = data.get("teams", {})
		for name: String in data.get("legacy", []):
			_legacy[name] = true
		for row: Dictionary in _directory.values():
			for item: Dictionary in row.members:
				for key: String in item.refs:
					if not _index.has(key):
						_index[key] = []
					_index[key].append(item)
	return _directory


static func available(w: GameWorld) -> bool:
	if w == null:
		return not RealWorld.uses_import()
	if not RealWorld.is_real(w) or MirrorWorld.is_mirror(w):
		return false
	if w.event_counters.has("_academias_reais"):
		return int(w.event_counters._academias_reais) == 1
	return not RealWorld.uses_import() and w.event_counters.has("_circuitos_reais")


static func _links(f: Fighter) -> Array:
	if f == null or not RealWorld.is_real_fighter(f):
		return []
	directory()
	var keys := []
	if f.vida.has("ufcstats"):
		keys.append("u:" + String(f.vida.ufcstats))
	if f.vida.has("ligas"):
		keys.append("l:" + String(f.vida.ligas))
	var root := f.root_name()
	keys.append("r:" + String(f.vida.get("chave_ligas", "|".join(root))))
	for key: String in keys:
		var found := []
		for item: Dictionary in _index.get(key, []):
			if item.first != root[0] or item.last != root[1]:
				continue
			if int(item.year) > 0 and int(item.year) != f.birth_year:
				continue
			if item.ufcstats != "" and item.ufcstats != f.vida.get("ufcstats", ""):
				continue
			found.append(item)
		if not found.is_empty():
			return found
	return []


static func links(w: GameWorld, f: Fighter) -> Array:
	if w == null or f == null or not available(w):
		return []
	var out := _links(f)
	var history := History.key_of(w, f)
	if history == "":
		return out
	directory()
	var root := f.root_name()
	for item: Dictionary in _index.get("h:" + history, []):
		if root[0] == item.first and root[1] == item.last and f.birth_year == int(item.year):
			out.append(item)
	return out


static func at_opening(w: GameWorld, f: Fighter) -> String:
	for item: Dictionary in links(w, f):
		if item.kind == "base":
			return String(item.gym)
	return ""


static func team_for(w: GameWorld, gym: String) -> Team:
	if w == null or gym.is_empty():
		return null
	var name := MirrorWorld.gym(gym) if MirrorWorld.is_mirror(w) else gym
	for t: Team in w.teams.values():
		if t.name == name and t.kind == "academia":
			return t
	return null


## Só a carreira recebe coordenadas de jogo, reputação e orçamento.
## Se a sede não consta no perfil, o país do atleta orienta a simulação.
static func _new_team(w: GameWorld, row: Dictionary, f: Fighter) -> Team:
	var t := Team.new()
	t.id = w.new_id()
	t.name = row.name
	t.short = WorldGenerator.short_of(t.name)
	t.nation = row.nation if not DataDB.nation(row.nation).is_empty() else f.nation
	t.city = row.city
	var colors: Array = WorldGenerator.TEAM_COLORS[absi(hash(t.name)) % WorldGenerator.TEAM_COLORS.size()]
	t.color1 = Color(String(colors[0]))
	t.color2 = Color(String(colors[1]))
	var crest := IdentityGen.crest_of(t)
	t.crest_shape = int(crest[0])
	t.crest_pattern = int(crest[1])
	t.logo_style = absi(hash(t.name + "logo")) % GymLogo.STYLES.size()
	t.reputation = clampf(30.0 + 5.0 * sqrt(float(row.members.size())) + f.level() * 0.32, 40.0, 84.0)
	t.balance = t.reputation * 20000.0
	w.teams[t.id] = t
	return t


## Aplica uma vez na montagem, antes das edições do jogador e das lutas.
## Os IDs de lutadores e equipes já existentes são preservados. O espelho
## recebe a mesma escalação e substitui a apresentação em MirrorWorld.finish.
static func opening(w: GameWorld) -> void:
	if not RealWorld.is_real(w) or w.event_counters.has("_academias_reais"):
		return
	if RealWorld.uses_import():
		w.event_counters["_academias_reais"] = 0
		return
	var book := directory()
	var teams := {}
	var fallback := {}
	var registered := {}
	for t: Team in w.teams.values():
		if t.is_user or t.kind != "academia":
			continue
		if book.has(t.name):
			teams[t.name] = t
			registered[t.id] = true
		elif not _legacy.has(t.name):
			if not fallback.has(t.nation):
				fallback[t.nation] = []
			fallback[t.nation].append(t.id)
		else:
			# Equipe legada que hoje é consultada pela grafia canônica.
			registered[t.id] = true
	for f: Fighter in w.fighters.values():
		if f.retired or w.is_user_fighter(f):
			continue
		var gym := ""
		for link: Dictionary in _links(f):
			if link.kind == "base":
				gym = link.gym
				break
		if gym != "":
			if not teams.has(gym):
				teams[gym] = _new_team(w, book[gym], f)
			var t: Team = teams[gym]
			f.team_id = t.id
			if f.contract.is_empty():
				f.contract = {"cut":0.2, "fights":4}
		elif registered.has(f.team_id):
			# Vagas que eram fictícias antes de uma equipe real receber seu
			# nome não comprovam vínculos. Mantenha o atleta numa equipe gerada.
			var pool: Array = fallback.get(f.nation, fallback.get("USA", []))
			if not pool.is_empty():
				f.team_id = pool[f.id % pool.size()]
			else:
				f.team_id = -1
				f.contract = {}
	w.event_counters["_academias_reais"] = 1
