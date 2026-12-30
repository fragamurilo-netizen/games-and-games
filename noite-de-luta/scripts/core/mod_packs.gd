class_name ModPacks
extends RefCounted
## Pacotes de nomes e imagens para o mundo fictício. O pacote é um .cagemod (zip) com um
## manifesto.json e imagens soltas: só dados, nunca código. As chaves são sempre os nomes
## fictícios do jogo, então desligar o pacote devolve cada nome ao que era.
##
## Um toque em "Baixar tudo" lê o catálogo oficial e instala o que ele lista. O mesmo caminho
## serve para o link colado pelo jogador, que pode ser um pacote ou outro catálogo.

const FORMAT := "CagePulse/pacote/1"
const CATALOG_FORMAT := "CagePulse/mods/1"
const OFFICIAL := "https://raw.githubusercontent.com/fragamurilo-netizen/games-and-games/main/noite-de-luta/mods/catalogo.json"
const ROOT := "user://mods/pacotes/"
const STATE := ROOT + "estado.json"
const MANIFEST := "manifesto.json"
const MAX_FILE := 96 * 1024 * 1024
const MAX_OPEN := 256 * 1024 * 1024
const MAX_IMAGE := 6 * 1024 * 1024
const MAX_MANIFEST := 8 * 1024 * 1024
const MAX_ENTRIES := 6000
const MAX_PACKS := 24
const CHUNK := 1024 * 1024
const Collections := preload("res://scripts/systems/athlete_collections.gd")

static var _packs: Array = []
static var _loaded := false
static var _book := {}
static var _bases := {}
static var _gym_bases := {}
static var _signs := {}
static var _sign_re: RegEx
static var _logos := {}

## Andamento do download, que continua mesmo se o jogador sair da tela.
static var busy := false
static var label := ""
static var got := 0
static var size := 0
static var error := ""
static var _stop := false


# --- Biblioteca --------------------------------------------------------------------------------

static func _state() -> Dictionary:
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(STATE)) if FileAccess.file_exists(STATE) else null
	var state := {"ordem": [], "inativos": []}
	if raw is Dictionary:
		for key: String in state:
			if raw.get(key) is Array:
				state[key] = (raw[key] as Array).filter(func(id: Variant) -> bool: return Collections._id_ok(id))
	return state


static func _save_state(state: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(ROOT)
	var f := FileAccess.open(STATE + ".part", FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(state))
	f.close()
	return DirAccess.rename_absolute(STATE + ".part", STATE) == OK


## Pacotes instalados, na ordem de instalação: [{id, nome, autor, licenca, revisao, resumo, ativo, dados}].
static func library() -> Array:
	if not _loaded:
		_loaded = true
		_packs = []
		var state := _state()
		for id: String in state.ordem:
			var m := _manifest(FileAccess.get_file_as_bytes(ROOT + id + "/" + MANIFEST))
			if m.get("id", "") == id:
				m["ativo"] = id not in state.inativos
				_packs.append(m)
	return _packs


static func active() -> bool:
	return library().any(func(p: Dictionary) -> bool: return p.ativo)


## Muda quando muda o que os pacotes ativos fazem com os nomes.
static func signature() -> String:
	var parts := PackedStringArray()
	for p: Dictionary in library():
		if p.ativo:
			parts.append("%s:%d" % [p.id, int(p.revisao)])
	return ",".join(parts)


static func enable(id: String, on: bool) -> void:
	var state := _state()
	state.inativos.erase(id)
	if not on:
		state.inativos.append(id)
	_save_state(state)
	refresh()


static func remove(id: String) -> void:
	if not Collections._id_ok(id):
		return
	var state := _state()
	state.ordem.erase(id)
	state.inativos.erase(id)
	_save_state(state)
	_clear(ROOT + id)
	refresh()


static func _clear(folder: String) -> void:
	if not DirAccess.dir_exists_absolute(folder):
		return
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder + "/" + file)
	DirAccess.remove_absolute(folder)


## Esquece o que foi montado com os nomes de antes.
static func refresh() -> void:
	_loaded = false
	_book = {}
	_bases = {}
	_gym_bases = {}
	_signs = {}
	_sign_re = null
	_logos = {}
	MirrorWorld.reset()
	I18n._signage.clear()
	MirrorMarks._cache.clear()
	preload("res://scripts/generation/scout_catalog.gd")._rows.clear()
	RealPhotos.forget_files()


# --- O que os pacotes ativos trocam -------------------------------------------------------------

## {atletas, apelidos, fotos, academias, ligas, logos}. O último pacote instalado vence.
static func book() -> Dictionary:
	if _book.is_empty():
		var out := {"atletas": {}, "apelidos": {}, "fotos": {}, "academias": {}, "ligas": {}, "logos": {}}
		for p: Dictionary in library():
			if not p.ativo:
				continue
			var folder := ROOT + String(p.id) + "/"
			for name: String in p.atletas:
				var row: Dictionary = p.atletas[name]
				if row.has("nome"):
					out.atletas[name] = row.nome
				if row.has("apelido"):
					out.apelidos[name] = row.apelido
				if row.has("foto"):
					out.fotos[name] = folder + _photo_file(row.foto)
			out.academias.merge(p.academias, true)
			for code: String in p.ligas:
				var row: Dictionary = p.ligas[code]
				var id := _league(code)
				if id == "":
					continue
				out.ligas[id] = (out.ligas.get(id, {}) as Dictionary).merged(row, true)
				if row.has("logo"):
					out.logos[id] = folder + _logo_file(row.logo)
		_book = out
		for name: String in out.atletas:
			_bases[out.atletas[name]] = name
		for name: String in out.academias:
			_gym_bases[out.academias[name]] = name
	return _book


static func person(name: String) -> String:
	return String(book().atletas.get(name, name))


## O nome fictício do jogo por trás do nome que o pacote mostra.
static func base_of(name: String) -> String:
	book()
	return String(_bases.get(name, name))


static func gym(name: String) -> String:
	return String(book().academias.get(name, name))


static func gym_base(name: String) -> String:
	book()
	return String(_gym_bases.get(name, name))


static func photo(f: Fighter) -> String:
	if f == null or not f.vida.has("espelho") or not active():
		return ""
	return String(book().fotos.get(f.vida.get("base", f.display_name().strip_edges()), ""))


static func _league(code: String) -> String:
	for id: String in MirrorBrands.BRANDS:
		if String(MirrorBrands.BRANDS[id][2]).to_upper() == code.to_upper():
			return id
	return ""


static func league(id: String) -> Dictionary:
	return book().ligas.get(id, {})


static func logo(id: String) -> Texture2D:
	var path := String(book().logos.get(id, ""))
	if path == "":
		return null
	if not _logos.has(path):
		var img := RealPhotos.image_from_buffer(FileAccess.get_file_as_bytes(path))
		_logos[path] = ImageTexture.create_from_image(img) if img != null else null
	return _logos[path]


## O nome das ligas troca só na tela. O save e as regras continuam com o nome do jogo.
static func sign(text: String) -> String:
	if _sign_re == null:
		_signs = {}
		for id: String in book().ligas:
			var row: Dictionary = book().ligas[id]
			var from: Array = MirrorBrands.BRANDS[id]
			if row.has("nome"):
				_signs[MirrorBrands._BROADCAST.get(id, [from[1]])[0]] = row.nome
				if from[1] != from[2]:
					_signs[from[1]] = row.nome
			if row.has("sigla"):
				_signs[from[2]] = row.sigla
		if _signs.is_empty():
			_sign_re = RegEx.new()
		else:
			_sign_re = MirrorBrands._pattern(_signs)
	return text if _signs.is_empty() else MirrorBrands._apply(text, _sign_re, _signs)


# --- Carreira já começada -----------------------------------------------------------------------

## Troca os nomes de um save aberto com outros pacotes. Trabalha no dicionário do save, antes de o
## mundo ser montado, e deixa em paz quem o jogador rebatizou.
static func fit(d: Dictionary) -> void:
	if int((d.get("ev_count", {}) as Dictionary).get("_mirror", 0)) != 1:
		return
	var lore: Dictionary = d.get_or_add("lore", {})
	var before: Dictionary = lore.get("mods", {})
	if String(before.get("sig", "")) == signature():
		return
	var table := {}
	var used := {}
	for row: Dictionary in d.get("fighters", []):
		used[_full(row)] = true
	var jobs := []
	for row: Dictionary in d.get("fighters", []):
		var vida: Dictionary = row.get("vida", {})
		if not vida.has("espelho"):
			continue
		var now := _full(row)
		var base := now
		if vida.has("mod"):
			if String(vida.mod) != now:
				vida.erase("mod")
				vida.erase("base")
				continue
			base = String(vida.get("base", now))
		var next := person(base)
		if next != now and used.has(next):
			next = base if not used.has(base) or base == now else now
		used[next] = true
		if next != now:
			table[now] = next
		jobs.append([row, base, next])
	var teams: Dictionary = before.get("equipes", {})
	var kept := {}
	for row: Dictionary in d.get("teams", []):
		var now := String(row.get("name", ""))
		var pair: Array = teams.get(str(int(row.get("id", -1))), [now, now])
		var base := String(pair[0]) if String(pair[1]) == now else now
		var next := gym(base)
		if next != now:
			table[now] = next
			row["short"] = WorldGenerator.short_of(next)
		if next != base:
			kept[str(int(row.get("id", -1)))] = [base, next]
	if not table.is_empty():
		_retext(d, table)
	for job: Array in jobs:
		wear(job[0], job[1], job[2])
	lore["mods"] = {"sig": signature(), "equipes": kept}


static func _full(row: Dictionary) -> String:
	return (String(row.get("first", "")) + " " + String(row.get("last", ""))).strip_edges()


## Nome e apelido do pacote na ficha do save, com o que havia antes guardado ao lado.
static func wear(row: Dictionary, base: String, next: String) -> void:
	var vida: Dictionary = row.vida
	row["first"] = next.get_slice(" ", 0)
	row["last"] = next.substr(String(row.first).length() + 1)
	if next != base:
		vida["base"] = base
		vida["mod"] = next
	else:
		vida.erase("base")
		vida.erase("mod")
	var nick := String(vida.get("apelido0", row.get("nick", "")))
	if book().apelidos.has(base):
		vida["apelido0"] = nick
		row["nick"] = String(book().apelidos[base])
	elif vida.has("apelido0"):
		row["nick"] = nick
		vida.erase("apelido0")


## Anota na carreira nova quem nasceu com nome de pacote.
static func mark(f: Fighter, name: String) -> void:
	var base := base_of(name)
	if base != name:
		f.vida["base"] = base
		f.vida["mod"] = name
	if book().apelidos.has(base):
		f.vida["apelido0"] = f.nickname
		f.nickname = String(book().apelidos[base])


static func seal(w: GameWorld, teams: Dictionary) -> void:
	if active():
		w.lore["mods"] = {"sig": signature(), "equipes": teams}


## Troca nomes completos em qualquer texto do save (notícias, súmulas, recordes, lutas marcadas).
static func _retext(d: Dictionary, table: Dictionary) -> void:
	var heads := {}
	for name: String in table:
		var list: Array = heads.get_or_add(name.get_slice(" ", 0), [])
		list.append(name)
	for list: Array in heads.values():
		list.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())
	_walk(d, table, heads, RegEx.create_from_string("[\\p{L}\\p{N}]+(?:['’.-][\\p{L}\\p{N}]+)*"), {})


static func _walk(v: Variant, table: Dictionary, heads: Dictionary, words: RegEx, seen: Dictionary) -> void:
	for key: Variant in (v if v is Dictionary else range((v as Array).size())):
		var item: Variant = v[key]
		if item is Dictionary or item is Array:
			_walk(item, table, heads, words, seen)
		elif item is String and (item as String).length() > 3:
			if not seen.has(item):
				seen[item] = table[item] if table.has(item) else _swap(item, table, heads, words)
			if not is_same(seen[item], item):
				v[key] = seen[item]


static func _swap(text: String, table: Dictionary, heads: Dictionary, words: RegEx) -> String:
	var out := ""
	var at := 0
	for hit: RegExMatch in words.search_all(text):
		if hit.get_start() < at or not heads.has(hit.get_string()):
			continue
		for name: String in heads[hit.get_string()]:
			var end := hit.get_start() + name.length()
			if text.substr(hit.get_start(), name.length()) == name and (end >= text.length() or not _letter(text[end])):
				out += text.substr(at, hit.get_start() - at) + String(table[name])
				at = end
				break
	return text if at == 0 else out + text.substr(at)


static func _letter(c: String) -> bool:
	return c.to_upper() != c.to_lower() or c.is_valid_int()


# --- Pacote ------------------------------------------------------------------------------------

static func _photo_file(path: String) -> String:
	return "_local_" + path.md5_text() + ".png"


static func _logo_file(path: String) -> String:
	return "logo_" + path.md5_text() + ".png"


static func _text(v: Variant, limit := 84) -> String:
	if not v is String:
		return ""
	var s: String = (v as String).strip_edges()
	return s if s.length() <= limit and Collections.Preset.Edit._text_ok(s) else ""


static func _inside(v: Variant) -> bool:
	return v is String and v != "" and v.length() < 160 and not (".." in v or ":" in v or "\\" in v or v.begins_with("/"))


## Lê o manifesto e joga fora tudo o que não conhece. Vazio quando não dá para usar.
static func _manifest(bytes: PackedByteArray) -> Dictionary:
	if bytes.is_empty() or bytes.size() > MAX_MANIFEST:
		return {}
	var raw: Variant = JSON.parse_string(bytes.get_string_from_utf8())
	if not raw is Dictionary or raw.get("formato") != FORMAT or not Collections._id_ok(raw.get("id")) or not Collections._revision(raw.get("revisao")):
		return {}
	var out := {"formato": FORMAT, "id": raw.id, "revisao": int(raw.revisao), "nome": _text(raw.get("nome")), "autor": _text(raw.get("autor")),
		"licenca": _text(raw.get("licenca")), "resumo": _text(raw.get("resumo", ""), 200), "atletas": {}, "academias": {}, "ligas": {}}
	if out.nome == "" or out.autor == "":
		return {}
	for part: String in ["atletas", "academias", "ligas"]:
		if not raw.get(part, {}) is Dictionary:
			return {}
	for name: Variant in raw.get("atletas", {}):
		var v: Variant = raw.atletas[name]
		var row := {}
		for key: String in ["nome", "apelido"]:
			var s := _text(v if v is String and key == "nome" else (v.get(key) if v is Dictionary else null), 48)
			if s != "":
				row[key] = s
		if v is Dictionary and _inside(v.get("foto")):
			row["foto"] = v.foto
		if _text(name) != "" and not row.is_empty():
			out.atletas[name] = row
	for name: Variant in raw.get("academias", {}):
		var s := _text(raw.academias[name], 60)
		if _text(name) != "" and s != "":
			out.academias[name] = s
	for code: Variant in raw.get("ligas", {}):
		var v: Variant = raw.ligas[code]
		var row := {}
		if v is Dictionary:
			for key: String in ["nome", "sigla"]:
				var s := _text(v.get(key), 60 if key == "nome" else 12)
				if s != "":
					row[key] = s
			if _inside(v.get("logo")):
				row["logo"] = v.logo
		if _text(code) != "" and not row.is_empty():
			out.ligas[code] = row
	return out


## Tamanhos declarados no índice do zip, para não abrir um arquivo que cresce sem limite.
static func _zip_ok(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 22 or f.get_length() > MAX_FILE:
		return false
	var tail := mini(int(f.get_length()), 65557)
	f.seek(f.get_length() - tail)
	var b := f.get_buffer(tail)
	var at := tail - 22
	while at >= 0 and b.decode_u32(at) != 0x06054b50:
		at -= 1
	if at < 0:
		return false
	var count := b.decode_u16(at + 10)
	var length := b.decode_u32(at + 12)
	if count == 0 or count > MAX_ENTRIES or length > 4 * 1024 * 1024 or b.decode_u32(at + 16) + length > f.get_length():
		return false
	f.seek(b.decode_u32(at + 16))
	b = f.get_buffer(length)
	at = 0
	var total := 0
	for i in count:
		if at + 46 > b.size() or b.decode_u32(at) != 0x02014b50:
			return false
		var open := b.decode_u32(at + 24)
		total += open
		if open > MAX_MANIFEST or total > MAX_OPEN:
			return false
		at += 46 + b.decode_u16(at + 28) + b.decode_u16(at + 30) + b.decode_u16(at + 32)
	return true


static func _image(bytes: PackedByteArray, side: int) -> Image:
	if bytes.is_empty() or bytes.size() > MAX_IMAGE:
		return null
	var img := RealPhotos.image_from_buffer(bytes)
	if img == null or img.get_width() > 4096 or img.get_height() > 4096:
		return null
	var big := maxi(img.get_width(), img.get_height())
	if big > side:
		img.resize(maxi(1, img.get_width() * side / big), maxi(1, img.get_height() * side / big), Image.INTERPOLATE_LANCZOS)
	return img


## Instala um arquivo .cagemod. Devolve o motivo quando não dá, ou "" quando deu certo. O pacote
## antigo só sai depois que o novo está inteiro na pasta.
static func install(path: String) -> String:
	if not _zip_ok(path):
		return "O arquivo não é um pacote do CagePulse ou veio incompleto."
	var zip := ZIPReader.new()
	if zip.open(path) != OK:
		return "O arquivo não é um pacote do CagePulse ou veio incompleto."
	var m := _manifest(zip.read_file(MANIFEST)) if zip.file_exists(MANIFEST) else {}
	if m.is_empty():
		zip.close()
		return "O pacote não traz um manifesto válido."
	var state := _state()
	if m.id not in state.ordem and state.ordem.size() >= MAX_PACKS:
		zip.close()
		return "Remova um pacote antes de instalar outro."
	var fresh := ROOT + String(m.id) + ".novo"
	_clear(fresh)
	var ok := DirAccess.make_dir_recursive_absolute(fresh) == OK
	for row: Dictionary in m.atletas.values() + m.ligas.values():
		for key: String in ["foto", "logo"]:
			if not ok or not row.has(key):
				continue
			var img := _image(zip.read_file(row[key]), 640) if zip.file_exists(row[key]) else null
			if img == null:
				row.erase(key)
			else:
				ok = img.save_png(fresh + "/" + (_photo_file(row[key]) if key == "foto" else _logo_file(row[key]))) == OK
	zip.close()
	if ok:
		var f := FileAccess.open(fresh + "/" + MANIFEST, FileAccess.WRITE)
		ok = f != null and f.store_string(JSON.stringify(m))
		if f != null:
			f.close()
	if ok:
		_clear(ROOT + String(m.id))
		ok = DirAccess.rename_absolute(fresh, ROOT + String(m.id)) == OK
	if not ok:
		_clear(fresh)
		return "Não foi possível gravar. Confira o espaço livre."
	state.ordem.erase(m.id)
	state.ordem.append(m.id)
	state.inativos.erase(m.id)
	_save_state(state)
	refresh()
	return ""


# --- Download ----------------------------------------------------------------------------------

## Aceita também o link da página de compartilhamento do GitHub, do Google Drive e do Dropbox.
static func direct(link: String) -> String:
	var url := link.strip_edges()
	if url != "" and not "://" in url:
		url = "https://" + url
	if url.begins_with("https://github.com/") and "/blob/" in url:
		return url.replace("https://github.com/", "https://raw.githubusercontent.com/").replace("/blob/", "/")
	if url.begins_with("https://drive.google.com/file/d/"):
		return "https://drive.google.com/uc?export=download&id=" + url.get_slice("/file/d/", 1).get_slice("/", 0).get_slice("?", 0)
	if url.begins_with("https://www.dropbox.com/"):
		return url.replace("dl=0", "dl=1") if "dl=0" in url else url + ("&dl=1" if "?" in url else "?dl=1")
	return url


static func _allowed(url: String) -> bool:
	return url.length() < 600 and (url.begins_with("https://") or url.begins_with("http://127.0.0.1:"))


static func cancel() -> void:
	_stop = true


## Baixa e instala tudo o que o endereço oferece. Devolve "" ou o motivo da falha.
static func download(tree: SceneTree, link := OFFICIAL) -> String:
	if busy:
		return "Já existe um download em andamento."
	busy = true
	_stop = false
	got = 0
	size = 0
	label = ""
	error = await _download(tree, direct(link))
	busy = false
	return error


static func _download(tree: SceneTree, url: String) -> String:
	if not _allowed(url):
		return "Use um link que comece com https://."
	var first := await _fetch(tree, url, MAX_FILE)
	if first[1] != "":
		return first[1]
	var path: String = first[0]
	var head := FileAccess.open(path, FileAccess.READ).get_buffer(1)
	if head.is_empty() or head[0] != 0x7B:
		var fail := install(path)
		DirAccess.remove_absolute(path)
		return fail if fail == "" or head.is_empty() or head[0] != 0x3C else "O link abre uma página, não um pacote. Peça o link direto do arquivo."
	var rows := _catalog(FileAccess.get_file_as_bytes(path), url)
	DirAccess.remove_absolute(path)
	if rows.is_empty():
		return "O link não traz nenhum pacote do CagePulse."
	size = 0
	got = 0
	for row: Dictionary in rows:
		size += int(row.tamanho)
	var before := 0
	for row: Dictionary in rows:
		label = row.nome
		if not library().any(func(p: Dictionary) -> bool: return p.id == row.id and int(p.revisao) == int(row.revisao)):
			var file := await _fetch(tree, row.arquivo, int(row.tamanho), row.sha256, before)
			if file[1] != "":
				return file[1]
			var fail := install(file[0])
			DirAccess.remove_absolute(file[0])
			if fail != "":
				return fail
		elif not library().any(func(p: Dictionary) -> bool: return p.id == row.id and p.ativo):
			enable(row.id, true)
		before += int(row.tamanho)
		got = before
	return ""


static func _catalog(bytes: PackedByteArray, url: String) -> Array:
	var raw: Variant = JSON.parse_string(bytes.get_string_from_utf8())
	var out := []
	if not raw is Dictionary or raw.get("formato") != CATALOG_FORMAT or not raw.get("pacotes") is Array:
		return out
	for row: Variant in raw.pacotes:
		if not row is Dictionary or not Collections._id_ok(row.get("id")) or not Collections._revision(row.get("revisao")) or out.size() >= MAX_PACKS:
			continue
		var file := String(row.get("arquivo", ""))
		if not "://" in file and _inside(file):
			file = url.get_slice("?", 0).get_base_dir() + "/" + file
		var sha := String(row.get("sha256", "")).to_lower()
		var bytes_in := int(row.get("tamanho", 0))
		if _allowed(file) and sha.length() == 64 and sha.is_valid_hex_number() and bytes_in > 0 and bytes_in <= MAX_FILE:
			out.append({"id": row.id, "nome": _text(row.get("nome")), "revisao": int(row.revisao), "arquivo": file, "sha256": sha, "tamanho": bytes_in})
	return out


## Baixa em partes de 1 MB e guarda o que já veio: se a conexão cair, a próxima tentativa continua dali.
static func _fetch(tree: SceneTree, url: String, limit: int, sha := "", before := 0) -> Array:
	DirAccess.make_dir_recursive_absolute(ROOT)
	var path := ROOT + "baixando_" + (url + sha).md5_text() + ".part"
	var http := HTTPRequest.new()
	http.timeout = 30.0
	http.max_redirects = 6
	http.use_threads = true
	http.body_size_limit = limit + 4096
	var proxy := OS.get_environment("HTTPS_PROXY").trim_prefix("http://").trim_suffix("/")
	if url.begins_with("https://") and proxy.count(":") == 1 and proxy.get_slice(":", 1).is_valid_int() and not "@" in proxy:
		http.set_https_proxy(proxy.get_slice(":", 0), int(proxy.get_slice(":", 1)))
	tree.root.add_child(http)
	var fail := ""
	var tries := 0
	while fail == "":
		if _stop:
			fail = "Download interrompido. O que já veio fica guardado."
			break
		var have := 0
		if FileAccess.file_exists(path):
			have = FileAccess.open(path, FileAccess.READ).get_length()
		got = before + have
		if sha != "" and have >= limit:
			break
		var reply: Array = []
		if http.request(url, ["Range: bytes=%d-%d" % [have, have + CHUNK - 1], "User-Agent: CagePulse", "Accept-Encoding: identity"]) == OK:
			reply = await http.request_completed
		var code := int(reply[1]) if not reply.is_empty() and int(reply[0]) == HTTPRequest.RESULT_SUCCESS else 0
		if code == 416 and have > 0:
			break
		if code == 404 or code == 403 or code == 410:
			fail = "O pacote não está neste endereço."
			break
		if code != 200 and code != 206:
			tries += 1
			if tries > 2:
				fail = "A conexão caiu. Toque de novo para continuar de onde parou."
			else:
				await tree.create_timer(0.6 * tries).timeout
			continue
		tries = 0
		var body: PackedByteArray = reply[3]
		var f := FileAccess.open(path, FileAccess.READ_WRITE if code == 206 and have > 0 else FileAccess.WRITE)
		if f == null or have + body.size() > limit + 4096:
			fail = "Não foi possível gravar. Confira o espaço livre." if f == null else "O pacote é grande demais."
			break
		if code == 206:
			f.seek_end()
		var stored := f.store_buffer(body)
		f.close()
		if not stored:
			fail = "Não foi possível gravar. Confira o espaço livre."
			break
		got = before + (have if code == 206 else 0) + body.size()
		var total := -1
		for line: String in reply[2]:
			if line.to_lower().begins_with("content-range:") and "/" in line:
				total = int(line.get_slice("/", 1))
		if sha == "" and total > 0:
			size = total
		if code == 200 or body.is_empty() or (total > 0 and have + body.size() >= total) or (total < 0 and body.size() < CHUNK):
			break
	http.queue_free()
	if fail == "" and not FileAccess.file_exists(path):
		fail = "A conexão caiu. Toque de novo para continuar de onde parou."
	if fail == "" and sha != "" and FileAccess.get_sha256(path) != sha:
		DirAccess.remove_absolute(path)
		fail = "O pacote chegou com defeito. Toque de novo para baixar outra vez."
	return [path, fail]
