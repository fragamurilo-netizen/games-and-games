class_name ModioHub
extends RefCounted
## Mods da comunidade no mod.io, dentro do jogo: lista, busca, capa, download e atualização num toque.
##
## O jogador não entra em conta nenhuma. A chave do jogo só lê (é a que o mod.io entrega para isto) e sai de
## `data/mods/modio.json`; a cópia na branch main do repositório troca a chave ou esconde um mod sem versão nova.
## Sem chave ou sem internet sobra abrir a página, e no PC o jogo acha o arquivo na pasta de downloads.
##
## O que vem de lá foi escrito por outras pessoas: entra como texto simples e com limite, e o arquivo passa pelo
## mesmo crivo de qualquer pacote (`ModPacks.install`). O pacote instalado se chama `modio-<número do mod>` e
## guarda em `edicao` o número do arquivo: é assim que se sabe de onde veio e se há versão nova.

const FORMAT := "CagePulse/modio/1"
const CONFIG := "https://raw.githubusercontent.com/fragamurilo-netizen/games-and-games/main/noite-de-luta/mods/modio.json"
const BUILT_IN := "res://data/mods/modio.json"
const COVERS := "user://cache/modio/"
const PREFIX := "modio-"
const OFFICIAL := "oficial"
const SITE := "https://mod.io/"
const ORDERS := {"populares": "-downloads_total", "novos": "-date_live", "notas": "-ratings_weighted_aggregate"}
const PAGE_ROWS := 40
## Os assuntos da página do jogo, criados em inglês por lá.
const TAGS := {"Fighters": "Atletas", "Photos": "Fotos", "Gyms": "Academias", "Leagues": "Ligas", "Full pack": "Pacote completo"}
## Cena de sexo ou equivalente, no aviso que o próprio autor marca.
const EXPLICIT := 8
const OFFLINE := "Sem resposta do mod.io. Confira a internet."
const PAUSE := "O mod.io pediu uma pausa. Tente daqui a pouco."
const NOT_YET := "O mod.io ainda não liberou este arquivo. Tente mais tarde."

static var config_url := CONFIG
## Os testes respondem no lugar do mod.io e do navegador.
static var host := ""
static var browser := Callable()

static var config := {}
## [{id, nome, autor, resumo, texto, pagina, capa, baixados, votos, etiquetas, arquivo}]
static var rows: Array = []
## Quantos mods existem na busca de agora, para saber se há mais páginas.
static var total := 0
## Assuntos que a página do jogo oferece: [[valor, nome na tela]].
static var kinds: Array = []
static var order := "populares"
static var word := ""
static var kind := ""
static var loading := false
static var loaded := false
static var problem := ""
static var _turn := 0
static var _at := 0
static var _covers := {}
static var _covering := 0
static var _since := 0.0
static var _sizes := {}


# --- Endereços ---------------------------------------------------------------------------------

static func _config(raw: Variant) -> Dictionary:
	if not raw is Dictionary or raw.get("formato") != FORMAT:
		return {}
	var out := {"jogo": _int(raw.get("jogo")), "chave": "", "pagina": "", "oficial": _int(raw.get("oficial")), "ocultar": [], "fora": []}
	if raw.get("chave") is String and RegEx.create_from_string("^[A-Za-z0-9]{16,64}$").search(raw.chave) != null:
		out.chave = raw.chave
	if is_page(raw.get("pagina")):
		out.pagina = raw.pagina
	if raw.get("ocultar") is Array:
		out.ocultar = (raw.ocultar as Array).map(func(v: Variant) -> int: return _int(v))
	if raw.get("fora") is Array:
		out.fora = (raw.fora as Array).filter(func(v: Variant) -> bool: return v is String)
	return out if out.jogo > 0 else {}


static func _int(v: Variant) -> int:
	return maxi(0, int(v)) if typeof(v) in [TYPE_INT, TYPE_FLOAT] else 0


static func _built_in() -> Dictionary:
	var own := _config(JSON.parse_string(FileAccess.get_file_as_string(BUILT_IN)))
	return own if not own.is_empty() else {"jogo": 0, "chave": "", "pagina": SITE, "oficial": 0, "ocultar": [], "fora": []}


## A configuração de fábrica e, quando há internet, a mais nova do repositório. Uma vez por sessão.
static func prepare(tree: SceneTree) -> void:
	if not config.is_empty():
		return
	config = _built_in()
	var got := await _call(tree, config_url, 10.0)
	var fresh := _config(got.json)
	# Cópia sem chave não apaga a que o jogo já traz.
	if not fresh.is_empty():
		if fresh.chave == "":
			fresh.erase("chave")
		if fresh.pagina == "":
			fresh.erase("pagina")
		config.merge(fresh, true)


## Dá para listar e baixar aqui dentro?
static func on() -> bool:
	return String((config if not config.is_empty() else _built_in()).chave) != ""


static func page() -> String:
	return String((config if not config.is_empty() else _built_in()).pagina)


static func is_page(url: Variant) -> bool:
	return url is String and url.begins_with(SITE) and url.length() < 300 and not "\n" in url and not " " in url


# --- Conversa com o mod.io ----------------------------------------------------------------------

static func _platform() -> String:
	match OS.get_name():
		"Android", "iOS", "Windows", "Linux":
			return OS.get_name().to_lower()
		"macOS":
			return "mac"
	return "windows"


## Só leitura. `path` começa dentro do jogo ("/mods", "/mods/7"); vazio pergunta pelo próprio jogo.
static func _ask(tree: SceneTree, path: String, args := {}) -> Dictionary:
	var url := (host if host != "" else "https://g-%d.modapi.io" % int(config.jogo)) + "/v1/games/%d%s?api_key=%s" % [config.jogo, path, config.chave]
	for key: String in args:
		url += "&%s=%s" % [key, str(args[key]).uri_encode()]
	return await _call(tree, url)


## {code, json, headers}. `code` 0 é falta de resposta. Um redirecionamento volta sem ser seguido.
static func _call(tree: SceneTree, url: String, patience := 25.0, extra: Array = []) -> Dictionary:
	var out := {"code": 0, "json": null, "headers": PackedStringArray()}
	if not ModPacks._allowed(url):
		return out
	var http := ModPacks.client(tree, url, ModPacks.MAX_MANIFEST)
	http.timeout = patience
	http.max_redirects = 0
	var lines := PackedStringArray(["User-Agent: CagePulse", "Accept: application/json", "X-Modio-Platform: " + _platform(),
		"Accept-Language: " + TranslationServer.get_locale().get_slice("_", 0)] + extra)
	if http.request(url, lines) == OK:
		var reply: Array = await http.request_completed
		if int(reply[0]) in [HTTPRequest.RESULT_SUCCESS, HTTPRequest.RESULT_REDIRECT_LIMIT_REACHED]:
			out.code = int(reply[1])
			out.headers = reply[2]
			var bytes: PackedByteArray = reply[3]
			if not bytes.is_empty() and bytes[0] == 0x7B:
				out.json = JSON.parse_string(bytes.get_string_from_utf8())
	http.queue_free()
	return out


static func _why(got: Dictionary) -> String:
	match int(got.code):
		0:
			return OFFLINE
		401, 403:
			return "O mod.io não aceitou a entrada do jogo. Abra a página para baixar por lá."
		404, 410:
			return "Este mod saiu do mod.io."
		429:
			return PAUSE
	return "O mod.io respondeu com erro. Tente daqui a pouco."


# --- Lista -------------------------------------------------------------------------------------

## Começa a lista de novo com a ordem, o assunto e a busca de agora. Um pedido novo passa na frente do anterior.
static func load_list(tree: SceneTree) -> void:
	_turn += 1
	rows = []
	_at = 0
	total = 0
	loaded = false
	await _page_of(tree, _turn)


static func more(tree: SceneTree) -> void:
	if not loading and has_more():
		await _page_of(tree, _turn)


static func has_more() -> bool:
	return loaded and _at < total


static func _page_of(tree: SceneTree, turn: int) -> void:
	loading = true
	problem = ""
	await prepare(tree)
	if turn != _turn:
		return
	if not on():
		loading = false
		return
	var args := {"_limit": PAGE_ROWS, "_offset": _at, "_sort": ORDERS.get(order, ORDERS.populares)}
	if word.strip_edges() != "":
		args["_q"] = word.strip_edges().left(60)
	if kind != "":
		args["tags"] = kind
	if not (config.fora as Array).is_empty():
		args["tags-not-in"] = ",".join(PackedStringArray(config.fora))
	var got := await _ask(tree, "/mods", args)
	if turn != _turn:
		return
	if got.code == 200 and got.json is Dictionary and got.json.get("data") is Array:
		for raw: Variant in got.json.data:
			var row := _row(raw)
			if not row.is_empty() and not rows.any(func(r: Dictionary) -> bool: return r.id == row.id):
				rows.append(row)
		_at += maxi(1, (got.json.data as Array).size())
		total = _int(got.json.get("result_total"))
		loaded = true
		if kinds.is_empty() and not rows.is_empty():
			await _learn_kinds(tree)
	else:
		problem = _why(got)
	if turn == _turn:
		loading = false


## Os assuntos que a página do jogo usa, no idioma do jogador quando o mod.io tem a tradução.
static func _learn_kinds(tree: SceneTree) -> void:
	var got := await _ask(tree, "")
	var found := []
	if got.json is Dictionary and got.json.get("tag_options") is Array:
		for group: Variant in got.json.tag_options:
			if not group is Dictionary or group.get("hidden", false) == true or not group.get("tags") is Array:
				continue
			var names: Dictionary = group.tags_localized if group.get("tags_localized") is Dictionary else {}
			for tag: Variant in group.tags:
				if tag is String and tag not in config.fora and found.size() < 24:
					found.append([tag, I18n.t(TAGS[tag]) if TAGS.has(tag) else _line(names.get(tag, tag), 30)])
	kinds = found


## Uma linha só com o que o jogo usa. Mod sem arquivo, pago, marcado como explícito ou com vírus não entra.
static func _row(raw: Variant) -> Dictionary:
	if not raw is Dictionary or not raw.get("modfile") is Dictionary:
		return {}
	var f: Dictionary = raw.modfile
	var id := _int(raw.get("id"))
	var name := _line(raw.get("name"), 90)
	var link: Variant = (f.download as Dictionary).get("binary_url") if f.get("download") is Dictionary else null
	var size := _int(f.get("filesize"))
	if id == 0 or name == "" or id in config.get("ocultar", []) or _int(f.get("id")) == 0 or not link is String or not ModPacks._allowed(link) \
		or size > ModPacks.MAX_FILE or _int(raw.get("price")) > 0 or _int(raw.get("maturity_option")) & EXPLICIT != 0 or _int(f.get("virus_positive")) == 1:
		return {}
	var user: Dictionary = raw.submitted_by if raw.get("submitted_by") is Dictionary else {}
	var logo: Dictionary = raw.logo if raw.get("logo") is Dictionary else {}
	var stats: Dictionary = raw.stats if raw.get("stats") is Dictionary else {}
	var cover: Variant = logo.get("thumb_640x360", logo.get("thumb_320x180"))
	var tags := []
	for tag: Variant in (raw.tags if raw.get("tags") is Array else []):
		if tag is Dictionary:
			var name_ := _line(tag.get("name"), 30)
			name_ = I18n.t(TAGS[name_]) if TAGS.has(name_) else _line(tag.get("name_localized", name_), 30)
			if name_ != "":
				tags.append(name_)
	var stamp: Variant = (f.filehash as Dictionary).get("md5") if f.get("filehash") is Dictionary else null
	return {"id": id, "nome": name, "autor": _line(user.get("username"), 60), "resumo": _line(raw.get("summary"), 250),
		"texto": _lines(raw.get("description_plaintext"), 3000), "pagina": raw.profile_url if is_page(raw.get("profile_url")) else page(),
		"capa": cover if cover is String and ModPacks._allowed(cover) else "", "baixados": _int(stats.get("downloads_total")),
		"votos": _int(stats.get("ratings_total")), "gostaram": _int(stats.get("ratings_percentage_positive")), "etiquetas": tags,
		"arquivo": {"id": _int(f.id), "nome": _line(f.get("filename"), 120), "tamanho": size, "versao": _line(f.get("version"), 20),
			"novidades": _lines(f.get("changelog"), 1200), "md5": String(stamp).to_lower() if stamp is String and stamp.length() == 32 else "",
			"link": link, "vence": _int((f.download as Dictionary).get("date_expires")), "quando": _int(f.get("date_added"))}}


static func _line(v: Variant, limit: int) -> String:
	return _lines(v, limit).replace("\n", " ").strip_edges()


static func _lines(v: Variant, limit: int) -> String:
	if not v is String:
		return ""
	var s := ""
	for c: String in (v as String).replace("\r\n", "\n").strip_edges().left(limit * 2):
		s += c if c == "\n" or c.unicode_at(0) >= 32 else " "
	s = s.strip_edges()
	return s if s.length() <= limit else s.left(limit - 1).strip_edges() + "…"


# --- Instalado aqui ----------------------------------------------------------------------------

static func pack_id(mod: int) -> String:
	return PREFIX + str(mod)


## O número do mod de onde este pacote veio, ou 0.
static func mod_of(p: Dictionary) -> int:
	var id := String(p.get("id", ""))
	return int(id.trim_prefix(PREFIX)) if id.begins_with(PREFIX) and id.trim_prefix(PREFIX).is_valid_int() else 0


static func pack_of(row: Dictionary) -> Dictionary:
	var have := ModPacks.installed(pack_id(row.id))
	return ModPacks.installed(OFFICIAL) if have.is_empty() and is_official(row) else have


## O nosso próprio pacote: ele também mora no repositório do jogo, e é de lá que vem quando o mod.io não entrega.
static func is_official(row: Dictionary) -> bool:
	return int(row.id) == int(config.get("oficial", 0))


## "" quando não está aqui, "instalado" ou "novo" (há outro arquivo lá).
static func state_of(row: Dictionary) -> String:
	var have := pack_of(row)
	if have.is_empty():
		return ""
	return "instalado" if have.id == OFFICIAL or int(have.edicao) == int(row.arquivo.id) else "novo"


## Baixa e instala. O andamento aparece em `ModPacks`, como em qualquer outro pacote.
static func install(tree: SceneTree, row: Dictionary) -> String:
	if ModPacks.busy:
		return "Já existe um download em andamento."
	ModPacks._begin()
	ModPacks.label = row.nome
	ModPacks.size = int(row.arquivo.tamanho)
	ModPacks.error = await _install(tree, row)
	if ModPacks.error == NOT_YET and is_official(row):
		ModPacks.error = await ModPacks._download(tree, ModPacks.OFFICIAL, [OFFICIAL])
	ModPacks.busy = false
	return ModPacks.error


static func _install(tree: SceneTree, row: Dictionary) -> String:
	await prepare(tree)
	# O endereço do arquivo é assinado e vence.
	if int(row.arquivo.vence) > 0 and Time.get_unix_time_from_system() > float(row.arquivo.vence) - 60.0:
		var again := await _ask(tree, "/mods/%d" % int(row.id))
		var fresh := _row(again.json)
		if fresh.is_empty():
			return _why(again) if int(again.code) != 200 else "Este mod saiu do mod.io."
		row.merge(fresh, true)
		ModPacks.size = int(row.arquivo.tamanho)
	var f: Dictionary = row.arquivo
	# O mod.io responde com o endereço do servidor de arquivos. Seguir uma vez só deixa as partes de 1 MB
	# virem direto de lá, sem contar um download para cada uma.
	var link := String(f.link)
	for i in 4:
		var hop := await _call(tree, link, 20.0, ["Range: bytes=0-0"])
		if int(hop.code) in [403, 404, 410]:
			return NOT_YET
		var next := ""
		for line: String in hop.headers:
			if line.to_lower().begins_with("location:"):
				next = line.substr(9).strip_edges()
		if int(hop.code) not in [301, 302, 303, 307, 308] or not ModPacks._allowed(next):
			break
		link = next
	var limit: int = int(f.tamanho) if int(f.tamanho) > 0 else ModPacks.MAX_FILE
	var came: Array = await ModPacks._fetch(tree, link, limit, "", 0, "modio%d" % int(f.id))
	if came[1] != "":
		return came[1]
	var fail := ""
	if f.md5 != "" and FileAccess.get_md5(came[0]) != f.md5:
		fail = "O pacote chegou com defeito. Toque de novo para baixar outra vez."
	else:
		fail = ModPacks.install(came[0], "", row.nome, {"id": pack_id(row.id), "edicao": int(f.id)})
	DirAccess.remove_absolute(came[0])
	return fail


## O link da página de um mod, colado pelo jogador. Quem chama já avisou que há um download em andamento.
static func by_link(tree: SceneTree, url: String) -> String:
	await prepare(tree)
	var name := url.get_slice("?", 0).get_slice("/m/", 1).get_slice("/", 0) if "/m/" in url else ""
	if name == "":
		return "O link não é de um mod. Abra a página do mod e copie o endereço dela."
	if not on():
		return _why({"code": 401})
	var got := await _ask(tree, "/mods", {"name_id": name, "_limit": 1})
	var data: Variant = got.json.get("data") if got.json is Dictionary else null
	if got.code != 200 or not data is Array:
		return _why(got)
	var row := _row(data[0]) if not data.is_empty() else {}
	if row.is_empty():
		return "Este mod não está na página do CagePulse no mod.io."
	ModPacks.label = row.nome
	ModPacks.size = int(row.arquivo.tamanho)
	return await _install(tree, row)


## Os mods do mod.io que estão no aparelho, com o que há lá agora. Uma pergunta só para todos.
static func news(tree: SceneTree) -> Array:
	problem = ""
	var mine := PackedStringArray()
	for p: Dictionary in ModPacks.library():
		if mod_of(p) > 0:
			mine.append(str(mod_of(p)))
	if mine.is_empty():
		return []
	await prepare(tree)
	if not on():
		return []
	var got := await _ask(tree, "/mods", {"id-in": ",".join(mine), "_limit": 100})
	if got.code != 200 or not got.json is Dictionary or not got.json.get("data") is Array:
		problem = _why(got)
		return []
	return (got.json.data as Array).map(_row).filter(func(r: Dictionary) -> bool: return not r.is_empty() and state_of(r) == "novo")


static func update_all(tree: SceneTree) -> String:
	for row: Dictionary in await news(tree):
		var fail := await install(tree, row)
		if fail != "":
			return fail
	return problem


# --- Capas -------------------------------------------------------------------------------------

## A capa do mod, do aparelho ou da internet. Nula quando não há ou ainda não chegou.
static func cover(tree: SceneTree, url: String) -> Texture2D:
	if url == "" or _covers.has(url):
		return _covers.get(url)
	var path := COVERS + url.md5_text() + ".webp"
	if not FileAccess.file_exists(path):
		while _covering >= 4:
			await tree.process_frame
		if _covers.has(url):
			return _covers[url]
		_covering += 1
		var http := ModPacks.client(tree, url, 4 * 1024 * 1024)
		var img: Image = null
		if http.request(url, ["User-Agent: CagePulse"]) == OK:
			var reply: Array = await http.request_completed
			if int(reply[0]) == HTTPRequest.RESULT_SUCCESS and int(reply[1]) == 200:
				img = ModPacks._image(reply[3], 640)
		http.queue_free()
		_covering -= 1
		if img == null:
			_covers[url] = null
			return null
		DirAccess.make_dir_recursive_absolute(COVERS)
		_trim_covers()
		img.save_webp(path, true, 0.86)
	var ready := Image.new()
	_covers[url] = ImageTexture.create_from_image(ready) if ready.load(path) == OK else null
	return _covers[url]


## As capas guardadas não crescem para sempre: passou de 300, saem as mais velhas.
static func _trim_covers() -> void:
	var files := Array(DirAccess.get_files_at(COVERS))
	if files.size() < 300:
		return
	files.sort_custom(func(a: String, b: String) -> bool: return FileAccess.get_modified_time(COVERS + a) < FileAccess.get_modified_time(COVERS + b))
	for file: String in files.slice(0, 100):
		DirAccess.remove_absolute(COVERS + file)


# --- Página e pasta de downloads ----------------------------------------------------------------

static func can_watch() -> bool:
	return not OS.has_feature("mobile") and DirAccess.dir_exists_absolute(downloads())


static func downloads() -> String:
	return OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)


## Abre a página no navegador e, no PC, passa a esperar o arquivo dela na pasta de downloads.
static func open_page(url: String) -> void:
	_since = Time.get_unix_time_from_system() - 1.0
	_sizes = {}
	if browser.is_valid():
		browser.call(url)
	else:
		OS.shell_open(url)


static func report(row: Dictionary) -> void:
	var url := SITE + "report/mods/%d/widget" % int(row.id)
	if browser.is_valid():
		browser.call(url)
	else:
		OS.shell_open(url)


static func watching() -> bool:
	return _since > 0.0 and can_watch()


static func stop_watching() -> void:
	_since = 0.0


## O pacote que acabou de chegar, ou "". O navegador ainda pode estar escrevendo: só vale o arquivo que não
## cresceu desde a última pergunta.
static func landed(folder := "") -> String:
	if _since <= 0.0:
		return ""
	if folder == "":
		folder = downloads()
	for file in DirAccess.get_files_at(folder):
		if not file.get_extension().to_lower() in ["cagemod", "zip"]:
			continue
		var path := folder.path_join(file)
		if FileAccess.get_modified_time(path) < _since:
			continue
		var f := FileAccess.open(path, FileAccess.READ)
		var size := f.get_length() if f != null else 0
		var was := int(_sizes.get(path, -1))
		_sizes[path] = size
		if size > 0 and size == was and ModPacks.is_pack(path):
			_since = Time.get_unix_time_from_system()
			_sizes = {}
			return path
	return ""


# --- Publicar ----------------------------------------------------------------------------------

## O texto pronto para a página do mod no mod.io. `counts` é a linha com o que ele muda.
static func words_for(p: Dictionary, counts := "") -> String:
	var lines := [p.nome, p.resumo, counts, I18n.t("No jogo, abra Mods e procure por ele na lista da comunidade."), p.licenca]
	return "\n\n".join(lines.filter(func(s: String) -> bool: return s != ""))


## Para os testes: começa do zero, com outro endereço.
static func reset(api := "", conf := CONFIG) -> void:
	host = api
	config_url = conf
	config = {}
	rows = []
	kinds = []
	total = 0
	_at = 0
	_turn += 1
	order = "populares"
	word = ""
	kind = ""
	loaded = false
	loading = false
	problem = ""
	_covers = {}
	_since = 0.0
	browser = Callable()
