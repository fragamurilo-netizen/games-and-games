extends RefCounted
## Os elencos fora da carreira: quem luta em cada organização e peso na Luta rápida, no Modo
## Competição, no Modo Noite e no Arcade. O mundo sai do mesmo gerador da carreira nova, então vale
## para o Mundo real, para as ligas fictícias e para o que o editor ou um pacote mudar.
##
## Montar leva alguns segundos. O resultado fica guardado no aparelho e só é refeito quando muda a
## versão do jogo, o mundo escolhido ou uma edição do elenco.

const Base := preload("res://scripts/systems/world_editor_base.gd")
const Index := preload("res://scripts/systems/world_editor_index.gd")
const Mod := preload("res://scripts/core/world_mod.gd")
const FILE := "user://elencos_%s.bin"
const MAGIC := 0x43504c31
## Marcas do mundo que mudam nomes, regras e identidade. O resto da carreira não vai junto.
const FLAGS := ["_real", "_mirror", "_ufc_full", "_pfl8", "_top", "_roster", "_circuitos_reais"]
## Atletas sem organização.
const FREE := "livres"
## As maiores casas abrem a lista. As outras seguem pelo tamanho do elenco.
const FIRST := ["ufc", "pfl", "one"]

static var _w: GameWorld
static var _stamp := ""
static var _by_org := {}


static func stamp() -> String:
	var parts := [ProjectSettings.get_setting("application/config/version"), AppSettings.world_real]
	for path: String in [Index.OVERLAY, Index.MIRROR_FILE, RealWorld.USER, Mod.ACTIVE]:
		parts.append(FileAccess.get_modified_time(path) if FileAccess.file_exists(path) else 0)
	return str(hash(parts))


static func ready() -> bool:
	return _w != null and _stamp == stamp()


static func world() -> GameWorld:
	return _w if ready() else null


## Deixa os elencos prontos. Na primeira vez mostra o aviso e monta em segundo plano.
static func ensure(tree: SceneTree) -> GameWorld:
	if ready():
		RealWorld.sync(_w)
		return _w
	var now := stamp()
	var w := _open(now)
	if w == null:
		# Pela árvore: as ferramentas sem interface compilam este arquivo antes de o UIManager existir.
		var ui := tree.root.get_node(^"UIManager")
		await ui.busy(I18n.t("Montando os elencos…"), I18n.t("Só na primeira vez"), "elencos")
		var loaded := Base.ready()
		var source: GameWorld = await Base.build(tree)
		if source != null:
			w = _slim(source)
			_save(w, now)
		if not loaded:
			Base.release()
		ui.busy_done()
	_adopt(w, now)
	return _w


static func build_now() -> GameWorld:
	var now := stamp()
	var w := _open(now)
	if w == null:
		w = _slim(Base.build_now())
		_save(w, now)
	_adopt(w, now)
	return _w


static func _adopt(w: GameWorld, now: String) -> void:
	_w = w
	_stamp = now
	_by_org.clear()
	if w != null:
		RealWorld.sync(w)


## Solta a memória ao abrir uma carreira.
static func release() -> void:
	_w = null
	_by_org.clear()


static func _slim(source: GameWorld) -> GameWorld:
	var w := GameWorld.new()
	w.seed = source.seed
	w.next_id = source.next_id
	w.champions = source.champions.duplicate(true)
	w.rankings = source.rankings.duplicate(true)
	w.cont_belts = source.cont_belts.duplicate(true)
	for o: String in source.leagues:
		w.leagues[o] = {"champ": (source.leagues[o] as Dictionary).get("champ", {})}
	for key: String in FLAGS:
		if source.event_counters.has(key):
			w.event_counters[key] = source.event_counters[key]
	for f: Fighter in source.fighters.values():
		if not f.retired and f.is_pro():
			w.fighters[f.id] = f
	return w


static func _save(w: GameWorld, now: String) -> void:
	var rows := []
	for f: Fighter in w.fighters.values():
		var d := f.to_dict()
		# O histórico inteiro não entra na escolha nem na luta.
		d.hist = (d.hist as Array).slice(maxi(0, d.hist.size() - 5))
		rows.append(d)
	var bytes := var_to_bytes({"seed": w.seed, "next": w.next_id, "champs": w.champions, "ranks": w.rankings,
		"belts": w.cont_belts, "leagues": w.leagues, "flags": w.event_counters, "f": rows})
	var path := FILE % ("real" if AppSettings.world_real else "ficticio")
	var fp := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if fp == null:
		return
	var packed := bytes.compress(FileAccess.COMPRESSION_ZSTD)
	fp.store_32(MAGIC)
	fp.store_pascal_string(now)
	fp.store_32(bytes.size())
	fp.store_32(hash(packed))
	fp.store_buffer(packed)
	var ok := fp.get_error() == OK
	fp.close()
	if ok:
		DirAccess.rename_absolute(path + ".tmp", path)


static func _open(now: String) -> GameWorld:
	var path := FILE % ("real" if AppSettings.world_real else "ficticio")
	if not FileAccess.file_exists(path):
		return null
	var fp := FileAccess.open(path, FileAccess.READ)
	if fp == null or fp.get_length() < 32 or fp.get_32() != MAGIC or fp.get_pascal_string() != now:
		return null
	var full := fp.get_32()
	var check := fp.get_32()
	var packed := fp.get_buffer(fp.get_length() - fp.get_position())
	if hash(packed) != check or full > 67108864:
		return null
	var data: Variant = bytes_to_var(packed.decompress(full, FileAccess.COMPRESSION_ZSTD))
	if not data is Dictionary or not data.get("f") is Array:
		return null
	var w := GameWorld.new()
	w.seed = data.seed
	w.next_id = data.next
	w.champions = data.champs
	w.rankings = data.ranks
	w.cont_belts = data.belts
	w.leagues = data.leagues
	w.event_counters = data.flags
	for row: Dictionary in data.f:
		var f := Fighter.from_dict(row)
		w.fighters[f.id] = f
	return w


# --- Escolha ---------------------------------------------------------------------------------

static func _index() -> void:
	if not _by_org.is_empty() or _w == null:
		return
	for f: Fighter in _w.fighters.values():
		var code := RealOrgs.roster_code(_w, f)
		if code == "" or RealOrgs.name_of_roster(code) == "":
			code = FREE
		if not _by_org.has(code):
			_by_org[code] = {}
		var divs: Dictionary = _by_org[code]
		if not divs.has(f.division):
			divs[f.division] = []
		divs[f.division].append(f)
	for code: String in _by_org:
		for div: String in _by_org[code]:
			_order(code, div, _by_org[code][div])


static func _order(code: String, div: String, list: Array) -> void:
	var champ := champion(code, div)
	var rank := {}
	if code == "ufc":
		var ranked: Array = _w.rankings.get(div, [])
		for i in ranked.size():
			rank[int(ranked[i])] = i
	list.sort_custom(func(a: Fighter, b: Fighter) -> bool:
		if champ != null and (a == champ or b == champ):
			return a == champ
		var x: int = rank.get(a.id, 999)
		var y: int = rank.get(b.id, 999)
		if x != y and mini(x, y) < 15:
			return x < y
		if a.level() != b.level():
			return a.level() > b.level()
		return a.id < b.id)


## Organizações com elenco no peso, na ordem da lista. Vazio traz todas.
static func orgs(div := "") -> Array:
	_index()
	var out := []
	for code: String in _by_org:
		if div == "" or (_by_org[code] as Dictionary).has(div):
			out.append(code)
	out.sort_custom(func(a: String, b: String) -> bool:
		if a == FREE or b == FREE:
			return b == FREE and a != FREE
		var x := FIRST.find(a)
		var y := FIRST.find(b)
		if x >= 0 or y >= 0:
			return x >= 0 and (y < 0 or x < y)
		var m := size(a)
		var n := size(b)
		return m > n if m != n else a < b)
	return out


static func size(code: String) -> int:
	_index()
	var n := 0
	for list: Array in (_by_org.get(code, {}) as Dictionary).values():
		n += list.size()
	return n


static func org_name(code: String) -> String:
	if code == FREE:
		return I18n.t("Sem organização")
	if code == "ufc":
		return Promotions.top_name()
	return RealOrgs.name_of_roster(code)


static func fighters(code: String, div: String) -> Array:
	_index()
	return (_by_org.get(code, {}) as Dictionary).get(div, [])


static func divisions(code: String) -> Array:
	_index()
	var have: Dictionary = _by_org.get(code, {})
	var out := []
	for d: Dictionary in DataDB.divisions():
		if have.has(d.id):
			out.append(String(d.id))
	return out


static func champion(code: String, div: String) -> Fighter:
	match code:
		"ufc": return _w.fighter(int(_w.champions.get(div, -1)))
		"pfl": return Leagues.champion(_w, "vfl", div)
		"one": return Leagues.champion(_w, "zen", div)
		FREE: return null
	return RealOrgs.champion(_w, code, div)


static func org_of(f: Fighter) -> String:
	var code := RealOrgs.roster_code(_w, f)
	return code if code != "" and RealOrgs.name_of_roster(code) != "" else FREE


## "C" para quem tem o cinturão, "#4" para quem está no ranking, "" para os outros.
static func tag(f: Fighter) -> String:
	if _w == null or not _w.fighters.has(f.id):
		return ""
	var code := org_of(f)
	if champion(code, f.division) == f:
		return "C"
	var pos := _w.rank_of(f) if code == "ufc" else -1
	return "#%d" % pos if pos in range(1, 16) else ""


## Procura por nome ou apelido em todos os elencos do sexo pedido.
static func search(text: String, limit := 40) -> Array:
	_index()
	var key := _plain(text)
	var out := []
	if key.length() < 2 or _w == null:
		return out
	for f: Fighter in _w.fighters.values():
		if _plain(f.display_name() + " " + f.nickname).contains(key):
			out.append(f)
	out.sort_custom(func(a: Fighter, b: Fighter) -> bool:
		return a.level() > b.level() if a.level() != b.level() else a.id < b.id)
	return out.slice(0, limit)


const ACCENTS := {"á": "a", "à": "a", "â": "a", "ã": "a", "ä": "a", "é": "e", "ê": "e", "è": "e", "ë": "e", "í": "i", "î": "i", "ï": "i",
	"ó": "o", "ô": "o", "õ": "o", "ö": "o", "ø": "o", "ú": "u", "ü": "u", "ç": "c", "ñ": "n", "ł": "l", "ś": "s", "š": "s", "ž": "z", "ż": "z", "ń": "n"}


static func _plain(text: String) -> String:
	var out := text.to_lower()
	for c: String in ACCENTS:
		out = out.replace(c, ACCENTS[c])
	return out
