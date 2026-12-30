extends RefCounted
## Pacote de dados da edição. A lista de arquivos, tamanhos e assinaturas de
## integridade vem do jogo. Nenhum nome de arquivo é fornecido pelo download.
const CATALOG := "res://data/mods/mundo_real.json"
const ROOT := "user://mods/"
const ORIGIN := "res://data/world/"
const ACTIVE := ROOT + "ativo.txt"
const REMOTE := "https://raw.githubusercontent.com/fragamurilo-netizen/games-and-games/"
static var _catalog := {}
static var _active := false
static var _started := false
static var busy := false


static func catalog() -> Dictionary:
	if _catalog.is_empty():
		_catalog = JSON.parse_string(FileAccess.get_file_as_string(CATALOG))
	return _catalog


static func folder() -> String:
	return ROOT + String(catalog().revision) + "/"


static func _valid(filename: String) -> bool:
	var path := folder() + filename
	return FileAccess.file_exists(path) and FileAccess.get_sha256(path) == catalog().files[filename].sha256


static func ready() -> bool:
	for filename: String in catalog().files:
		if not _valid(filename):
			return false
	return not catalog().files.is_empty()


static func selected() -> bool:
	return FileAccess.file_exists(ACTIVE) and FileAccess.get_file_as_string(ACTIVE) == catalog().revision


static func start() -> void:
	if not _started:
		_active = not Edition.store and selected() and ready()
		_started = true


static func path_for(path: String) -> String:
	if not path.begins_with(ORIGIN):
		return path
	start()
	if _active and catalog().files.has(path.trim_prefix(ORIGIN)):
		return folder() + path.get_file()
	return path


static func _write(path: String, data: PackedByteArray) -> Error:
	var f := FileAccess.open(path + ".part", FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_buffer(data)
	var ok := f.get_error() == OK and f.get_position() == data.size()
	f.close()
	if not ok:
		return ERR_FILE_CANT_WRITE
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(path + ".part"), ProjectSettings.globalize_path(path))


static func select(enable: bool) -> Error:
	# Não misturar um perfil já carregado com um histórico de outra edição.
	start()
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ROOT)) != OK:
		return ERR_CANT_CREATE
	if enable and not ready():
		return ERR_FILE_CORRUPT
	return _write(ACTIVE, (String(catalog().revision) if enable else "").to_utf8_buffer())


static func store(filename: String, data: PackedByteArray) -> Error:
	var row: Dictionary = catalog().files.get(filename, {})
	if row.is_empty() or data.size() != int(row.size):
		return ERR_INVALID_DATA
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(data)
	if h.finish().hex_encode() != row.sha256:
		return ERR_FILE_CORRUPT
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder())) != OK:
		return ERR_CANT_CREATE
	return _write(folder() + filename, data)


static func install(file: String) -> Error:
	if busy:
		return ERR_BUSY
	var source := FileAccess.open(file, FileAccess.READ)
	if source == null or source.get_length() > 16777216:
		return ERR_FILE_CANT_READ
	var bytes := source.get_buffer(source.get_length())
	source.close()
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(bytes)
	if h.finish().hex_encode() != catalog().package:
		return ERR_INVALID_DATA
	# Content URIs do Android podem não permitir acesso aleatório ao ZIP.
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ROOT)) != OK:
		return ERR_CANT_CREATE
	var tmp := ROOT + "pacote.tmp"
	if _write(tmp, bytes) != OK:
		return ERR_FILE_CANT_WRITE
	var reader := ZIPReader.new()
	var err := reader.open(tmp)
	if err == OK:
		for filename: String in catalog().files:
			err = store(filename, reader.read_file(filename))
			if err != OK:
				break
		reader.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
	return select(true) if err == OK else err


## O pedido pertence à árvore, não à tela, e a próxima tentativa retoma
## os itens completos. O acesso à rede sempre parte de um botão.
static func download(tree: SceneTree, progress: Callable) -> Error:
	if busy:
		return ERR_BUSY
	busy = true
	var http := HTTPRequest.new()
	http.timeout = 40.0
	http.max_redirects = 2
	http.use_threads = true
	var proxy := OS.get_environment("HTTPS_PROXY").trim_prefix("http://").trim_suffix("/")
	if proxy.count(":") == 1 and proxy.get_slice(":", 1).is_valid_int() and "@" not in proxy:
		http.set_https_proxy(proxy.get_slice(":", 0), int(proxy.get_slice(":", 1)))
	tree.root.add_child(http)
	var entries: Dictionary = catalog().files
	var base := REMOTE + String(catalog().revision) + "/noite-de-luta/data/world/"
	var done := 0
	var err := OK
	for filename: String in entries:
		if progress.is_valid():
			progress.call(done, entries.size())
		if not _valid(filename):
			http.body_size_limit = int(entries[filename].size) + 4096
			err = http.request(base + filename)
			if err != OK:
				break
			var response: Array = await http.request_completed
			if int(response[0]) != HTTPRequest.RESULT_SUCCESS or int(response[1]) != 200:
				err = ERR_CANT_CONNECT
				break
			err = store(filename, response[3])
			if err != OK:
				break
		done += 1
	http.queue_free()
	busy = false
	if err == OK:
		err = select(true)
	if progress.is_valid():
		progress.call(done, entries.size())
	return err
