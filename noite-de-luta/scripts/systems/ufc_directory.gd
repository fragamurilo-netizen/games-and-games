extends RefCounted
## Apenas leitura. A edição publicada é independente da carreira aberta, de importações
## do jogador e do estado do gerador. As tabelas são relacionadas pela ficha oficial.
const Opening := preload("res://scripts/systems/opening_ranks.gd")
const REAL := RealWorld.BUNDLED
const PROFILES := RealWorld.UFC_PROFILES
const TABLES := RealWorld.UFC_RANKINGS

var rows: Dictionary = {}
var divisions: Array = []
var dates: Dictionary = {}
var career := false
var president := false
var contracts := false
var upcoming: Dictionary = {}


static func fold(value: String) -> String:
	return RealPhotos.slug(value, "").replace("-", "")


static func stamp(iso: String) -> String:
	var fields := iso.split("-")
	if fields.size() != 3:
		return iso
	var month := int(fields[1])
	if month < 1 or month > 12:
		return iso
	return "%d %s %s" % [int(fields[2]), ["jan", "fev", "mar", "abr", "mai", "jun", "jul", "ago", "set", "out", "nov", "dez"][month - 1], fields[0]]


func _insert(key: String, title: String, div: String, nation: String, nickname: String, record: String, bio: Dictionary, entry: Dictionary) -> void:
	var label := DataDB.nation_name(nation) if nation != "" else ""
	var aliases := " ".join([title, nickname, label, nation, Matchmaker.division_short(div), entry.get("academia", ""),
		String(entry.get("nome", "")) + " " + String(entry.get("sobrenome", "")), bio.get("ufc", "")])
	rows[key] = {"key":key, "title":title, "div":div, "nation":nation, "country":label, "nickname":nickname,
		"record":record, "wins":record.get_slice("-", 0).to_int(), "bio":bio, "entry":entry,
		"media":{}, "meta":{}, "p4p":{}, "search":RealPhotos.slug(aliases,"").replace("-", " "), "alpha":fold(title), "rank":999,
		"schedule":String(bio.get("proxima", {}).get("data","")), "active":bio.get("status") == "ativo"}


func published() -> void:
	rows.clear()
	career = false
	president = false
	contracts = false
	upcoming.clear()
	var index := DataDB._load(PROFILES)
	var tables := DataDB._load(TABLES)
	var local: Dictionary = DataDB._load(REAL).categorias
	var by_url := {}
	divisions = tables.categorias.keys()
	dates = {"year":int(String(index.consulta).left(4)), "profiles":stamp(index.consulta), "media":stamp(tables.publicacao), "meta":stamp(tables.meta.publicacao)}
	for group: Array in local.values():
		for e: Dictionary in group:
			# Uma contratação da PFL não apaga a passagem anterior pelo
			# UFC. O estado da ficha publicada distingue arquivo e ativos.
			var key := RealPhotos.slug(e.nome, e.sobrenome)
			if not index.atletas.has(key):
				continue
			var bio: Dictionary = index.atletas[key]
			var record := "" if bio.get("cartel_divergente", false) else String(bio.get("cartel", ""))
			_insert(key, bio.get("nome", String(e.nome) + " " + String(e.sobrenome)), bio.get("div", ""), e.pais,
				e.get("apelido",""), record, bio, e)
			by_url[bio.get("ufc", key)] = key
	for key: String in index.get("convidados", {}):
		var bio: Dictionary = index.convidados[key]
		if rows.has(key) or by_url.has(bio.ufc):
			continue
		_insert(key, bio.nome, bio.div, bio.get("pais",""), bio.get("apelido",""), bio.get("cartel",""), bio, {})
		by_url[bio.ufc] = key
	for r: Dictionary in rows.values():
		if r.schedule == "":
			continue
		var fight: Dictionary = r.bio.proxima
		var id := String(fight.evento) + "/" + str(int(fight.ordem))
		if not upcoming.has(id):
			upcoming[id] = []
		if int(fight.canto) == 0:
			upcoming[id].push_front(r.key)
		else:
			upcoming[id].append(r.key)
		r.fight = id
	for table: String in ["media", "meta", "p4p"]:
		var groups: Dictionary = tables.p4p if table == "p4p" else (tables.meta.categorias if table == "meta" else tables.categorias)
		for div: String in groups:
			var ordinal := 0
			for item: Dictionary in groups[div]:
				item.index = ordinal
				ordinal += 1
				if not by_url.has(item.ufc):
					continue
				var r: Dictionary = rows[by_url[item.ufc]]
				r[table][div] = item
				if table == "media":
					r.rank = mini(int(r.rank), int(item.rank))


func from_world(w: GameWorld) -> void:
	rows.clear()
	divisions.clear()
	career = true
	president = w.is_president()
	contracts = Promotions.ready(w)
	for d: Dictionary in Promotions.divisions(w):
		var div := String(d.id)
		var pool := Org.roster(w, div) if president else Promotions.roster(w, div)
		for f: Fighter in pool:
			if f.retired or f.division != div or Rival.signed(f) or Leagues.signed(f):
				continue
			if div not in divisions:
				divisions.append(div)
			var key := str(f.id)
			_insert(key, f.display_name(), div, f.nation, f.nickname, f.record_text(), {}, {})
			var r: Dictionary = rows[key]
			r.active = true
			r.rank = w.rank_of(f)
			if r.rank < 0:
				r.rank = 999
			var movement := Rankings.move(w,f)
			r.media[div] = {"rank":r.rank, "novo":movement == Rankings.MOVE_NEW, "delta":0 if movement == Rankings.MOVE_NEW else movement}
			var p4p := Rankings.p4p_rank(w,f)
			if p4p > 0:
				r.p4p[div.left(1)] = {"rank":p4p}
			r.free = Matchmaker.bookable(w, f)
			r.followed = w.is_followed(f) or w.is_user_fighter(f)
			var gym := w.team(f.team_id)
			if gym != null:
				r.search += " " + RealPhotos.slug(gym.name, "").replace("-", " ")
			r.interim = w.is_interim(f)
			r.medical = f.suspension > 0 or int(f.injury.get("weeks", 0)) > 0
			if f.bout_id >= 0:
				var bout := w.bout(f.bout_id)
				if bout != null:
					r.schedule = "%06d" % bout.week
	if Opening.active(w):
		for div: String in divisions:
			var order := Opening.ids(w, div)
			for i in order.size():
				var r: Dictionary = rows.get(str(order[i]), {})
				if not r.is_empty():
					r.media[div] = {"rank": i + 1, "novo": false, "delta": 0}
					if r.div == div:
						r.rank = i + 1


## Seleciona a linha de classificação, sem mudar a categoria da biografia.
## Um atleta pode figurar em mais de uma categoria na mesma publicação.
func select(view: String, div: String, table: String, query: String, order: String = "rank", event_date: String = "") -> Array:
	var result := []
	var terms := []
	for part: String in query.split(" ", false):
		var term := fold(part)
		if not term.is_empty():
			terms.append(term)
	for r: Dictionary in rows.values():
		if (view == "archive" and r.active) or (view != "archive" and not r.active):
			continue
		var ok := true
		for term: String in terms:
			if not String(r.search).contains(term) and not String(r.alpha).contains(term):
				ok = false
				break
		if not ok:
			continue
		if view == "p4p":
			if r.p4p.has(div):
				result.append(_line(r, r.div, r.p4p[div]))
			continue
		if view in ["top", "champs"]:
			var ranks: Dictionary = r[table] if view == "top" else r.media
			for weight: String in ranks:
				var pos := int(ranks[weight].rank)
				if (div == "" or weight == div) and (pos == 0 or (view == "top" and pos <= 15)):
					result.append(_line(r, weight, ranks[weight]))
			continue
		if div != "" and div != r.div:
			continue
		if view == "next" and (r.schedule == "" or (not career and event_date != "" and event_date != r.schedule)):
			continue
		if view in ["free", "medical", "followed"] and not r.get(view, false):
			continue
		result.append(_line(r, r.div, r.media.get(r.div, {})))
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if view == "next":
			if a.schedule != b.schedule:
				return a.schedule < b.schedule
			if not career and a.bio.proxima.ordem != b.bio.proxima.ordem:
				return a.bio.proxima.ordem < b.bio.proxima.ordem
		if view == "top" and a.position == b.position and not career:
			return int(a[table][a.weight].index) < int(b[table][b.weight].index)
		if view == "champs" and a.weight != b.weight:
			return divisions.find(a.weight) < divisions.find(b.weight)
		if view in ["top", "p4p"] or order == "rank":
			if a.position != b.position:
				return a.position < b.position
		elif order == "wins" and a.wins != b.wins:
			return a.wins > b.wins
		return a.alpha < b.alpha)
	return result


func _line(r: Dictionary, weight: String, placing: Dictionary) -> Dictionary:
	var hit := r.duplicate()
	hit.weight = weight
	hit.position = int(placing.get("rank", 999))
	hit.movement = "NOVO" if placing.get("novo", false) else ""
	var delta := int(placing.get("delta", 0))
	if delta != 0:
		hit.movement = "%+d" % delta
	return hit


## Mesmo que a busca encontre só um lado, a luta leva as duas fichas.
func bouts(athletes: Array) -> Array:
	var seen := {}
	var output := []
	for r: Dictionary in athletes:
		if not r.has("fight") or seen.has(r.fight):
			continue
		seen[r.fight] = true
		var pair := []
		for key: String in upcoming.get(r.fight, []):
			var other: Dictionary = rows[key]
			pair.append(_line(other, other.div, other.media.get(other.div, {})))
		if not pair.is_empty():
			output.append(pair)
	return output
