class_name EntranceMusic
extends RefCounted
## Música de entrada de verdade. Quem tem a música registrada na cobertura dos eventos entra com
## ela (data/world/musicas_entrada.json); os outros recebem uma do gênero deles. O áudio nunca vem
## no jogo: na hora da luta o Deezer manda o trecho oficial de 30 segundos, que toca da memória e
## some ao fechar. Quem quiser a faixa inteira escolhe um MP3 do próprio aparelho, que fica em
## user://musicas. Sem internet toca a faixa do jogo com o clima do gênero.

const DATA := "res://data/world/musicas_entrada.json"
const HOME := "user://musicas"
const CHOICES := "user://musicas/escolhas.json"
const API := "https://api.deezer.com/"
const KEEP := 6

static var _doc := {}
static var _mine := {}
static var _mine_read := false
## Trechos prontos nesta sessão, por número da faixa ou nome do arquivo.
static var _clips := {}
static var _asked := {}


static func _data() -> Dictionary:
	if _doc.is_empty():
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
		_doc = v if v is Dictionary else {"atletas": {}, "generos": {}}
	return _doc


static func key_of(name: String) -> String:
	return RealPhotos.slug(name, "").replace("-", "")


## {song, artist, id, bpm, file, known}: a da Oficina, a escolha do jogador, a registrada ou uma do gênero.
static func pick(f: Fighter, genre: String) -> Dictionary:
	var drawn := NightDesign.song(f)
	if not drawn.is_empty():
		return drawn
	var key := key_of("%s %s" % [f.first, f.last])
	var mine: Array = _choices().get(key, [])
	if mine.size() >= 4:
		return {"song": String(mine[0]), "artist": String(mine[1]), "id": int(mine[2]), "bpm": int(mine[3]),
			"file": String(mine[4]) if mine.size() > 4 else "", "known": true}
	var it: Array = (_data()["atletas"] as Dictionary).get(key, [])
	var known := not it.is_empty()
	if not known:
		var all: Dictionary = _data()["generos"]
		var pool: Array = all.get(genre, all.get("hip-hop", []))
		if pool.is_empty():
			return {}
		it = pool[posmod(hash([f.id, f.face_seed, f.root_name()[0], f.root_name()[1], "entrada"]), pool.size())]
	return {"song": String(it[0]), "artist": String(it[1]), "id": int(it[2]), "bpm": int(it[3]), "file": "", "known": known}


# --- Escolha do jogador --------------------------------------------------------------------------

static func _choices() -> Dictionary:
	if not _mine_read:
		_mine_read = true
		if FileAccess.file_exists(CHOICES):
			var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(CHOICES))
			if v is Dictionary:
				_mine = v
	return _mine


static func chosen(f: Fighter) -> bool:
	return _choices().has(key_of("%s %s" % [f.first, f.last]))


## Guarda a música do atleta para todas as carreiras. Vazio devolve a original.
static func choose(f: Fighter, item: Array) -> void:
	var key := key_of("%s %s" % [f.first, f.last])
	var old: Array = _choices().get(key, [])
	if old.size() > 4 and String(old[4]) != "" and (item.size() < 5 or String(item[4]) != String(old[4])):
		DirAccess.remove_absolute(HOME.path_join(String(old[4])))
		_clips.erase(String(old[4]))
	if item.is_empty():
		_mine.erase(key)
	else:
		_mine[key] = item
	DirAccess.make_dir_recursive_absolute(HOME)
	var out := FileAccess.open(CHOICES, FileAccess.WRITE)
	if out != null:
		out.store_string(JSON.stringify(_mine))


## Copia um MP3 do aparelho para o jogo. Devolve o erro, ou "" quando deu certo.
static func import_file(f: Fighter, path: String) -> String:
	var raw := FileAccess.get_file_as_bytes(path)
	if raw.size() < 4096 or raw.size() > 24_000_000:
		return "Escolha um arquivo MP3 de até 24 MB."
	var stream := _decode(raw)
	if stream == null or stream.get_length() < 3.0:
		return "Não deu para abrir este arquivo. Use um MP3."
	DirAccess.make_dir_recursive_absolute(HOME)
	var name := "%x.mp3" % hash([f.id, f.first, f.last, Time.get_ticks_usec()])
	var out := FileAccess.open(HOME.path_join(name), FileAccess.WRITE)
	if out == null:
		return "Sem espaço para guardar a música."
	out.store_buffer(raw)
	out.close()
	choose(f, [path.get_file().get_basename().uri_decode().left(60), "", 0, 0, name])
	return ""


# --- Som -----------------------------------------------------------------------------------------

static func _slot(song: Dictionary) -> String:
	if String(song.get("file", "")) != "":
		return String(song["file"])
	return str(int(song.get("id", 0)))


## O trecho, se já chegou.
static func clip(song: Dictionary) -> AudioStreamMP3:
	return _clips.get(_slot(song), null)


static func _decode(raw: PackedByteArray) -> AudioStreamMP3:
	if raw.size() < 4 or not ((raw[0] == 0x49 and raw[1] == 0x44) or (raw[0] == 0xFF and raw[1] & 0xE0 == 0xE0)):
		return null
	var s := AudioStreamMP3.load_from_buffer(raw)
	return s if s != null and s.get_length() > 0.5 else null


static func _keep(slot: String, s: AudioStreamMP3) -> void:
	if s == null:
		return
	s.loop = true
	_clips[slot] = s
	while _clips.size() > KEEP:
		_clips.erase(_clips.keys()[0])


## Pede o trecho com antecedência. Não trava nada: quem anda sem ele segue com a faixa do jogo.
static func prepare(song: Dictionary) -> void:
	if song.is_empty() or not AppSettings.music or clip(song) != null:
		return
	var file := String(song.get("file", ""))
	if file != "":
		_keep(file, _decode(FileAccess.get_file_as_bytes(HOME.path_join(file))))
		return
	var id := int(song.get("id", 0))
	if id <= 0 or not AppSettings.real_music or DisplayServer.get_name() == "headless":
		return
	if Time.get_ticks_msec() - int(_asked.get(id, -60000)) < 45000:
		return
	_asked[id] = Time.get_ticks_msec()
	_fetch(API + "track/%d" % id, func(raw: PackedByteArray):
		var v: Variant = JSON.parse_string(raw.get_string_from_utf8())
		var url := String((v as Dictionary).get("preview", "")) if v is Dictionary else ""
		if not url.begins_with("https://"):
			return
		_fetch(url, func(audio: PackedByteArray): _keep(str(id), _decode(audio))))


## Busca por nome: [[música, artista, faixa, 0], …] com trecho disponível.
static func search(text: String, done: Callable) -> void:
	_fetch(API + "search?limit=12&q=" + text.uri_encode(), func(raw: PackedByteArray):
		var out := []
		var v: Variant = JSON.parse_string(raw.get_string_from_utf8())
		if v is Dictionary:
			for it: Variant in (v as Dictionary).get("data", []):
				if it is Dictionary and String(it.get("preview", "")) != "":
					out.append([String(it.get("title", "")).left(80), String((it.get("artist", {}) as Dictionary).get("name", "")).left(60), int(it.get("id", 0)), 0])
		done.call(out), func(): done.call([]))


static func _fetch(url: String, done: Callable, fail := Callable()) -> void:
	if Edition.store:
		if fail.is_valid():
			fail.call()
		return
	# O pedido mora na raiz: trocar de tela no meio não derruba a resposta.
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var web := HTTPRequest.new()
	web.timeout = 12.0
	web.use_threads = OS.get_name() != "Web"
	web.body_size_limit = 4_000_000
	tree.root.add_child(web)
	web.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, body: PackedByteArray):
		web.queue_free()
		if result == HTTPRequest.RESULT_SUCCESS and code == 200:
			done.call(body)
		elif fail.is_valid():
			fail.call())
	if web.request(url) != OK:
		web.queue_free()
		if fail.is_valid():
			fail.call()
