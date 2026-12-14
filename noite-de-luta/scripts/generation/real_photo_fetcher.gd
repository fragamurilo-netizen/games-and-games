class_name RealPhotoFetcher
extends Node
## Baixa no aparelho as fotos dos lutadores do Mundo real (1.80): a página do atleta no site do
## UFC (www.ufc.com.br/athlete/<nome>), e a Wikipédia quando o UFC não tem (lutadores da PFL, do ONE,
## lendas antigas). Roda pendurado na raiz da árvore, então continua se o jogador trocar de tela.
## Só um por vez: `RealPhotoFetcher.current`.

signal progress(done: int, total: int, ok: int)
signal finished(ok: int, total: int, missing: Array)

const PARALLEL := 4
const UA_SITE := "Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Mobile Safari/537.36"
static var current: RealPhotoFetcher = null

var queue: Array = []
var total := 0
var done := 0
var ok := 0
var missing: Array = []
var _busy := 0
var _stop := false
var _started_at := 0


## Começa a baixar (as que faltam, ou todas com `again`). Devolve o que está rodando.
## `only`: só estes ([nome, sobrenome, slug do UFC]), baixando de novo.
static func start(tree: SceneTree, again := false, only: Array = []) -> RealPhotoFetcher:
	if current != null and is_instance_valid(current):
		return current
	var f := RealPhotoFetcher.new()
	f.name = "RealPhotoFetcher"
	f._started_at = RealPhotos.rev
	if not only.is_empty():
		again = true
	for row: Array in (only if not only.is_empty() else RealPhotos.wanted()):
		if again or not FileAccess.file_exists(RealPhotos.path_for(row[0], row[1])):
			f.queue.append(row)
	f.total = f.queue.size()
	current = f
	tree.root.add_child(f)
	return f


static func running() -> bool:
	return current != null and is_instance_valid(current)


func cancel() -> void:
	_stop = true
	queue.clear()


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(RealPhotos.DIR)
	if total == 0:
		_end.call_deferred()
		return
	for i in mini(PARALLEL, queue.size()):
		_next()


func _next() -> void:
	if _stop or queue.is_empty():
		if _busy == 0:
			_end()
		return
	var row: Array = queue.pop_front()
	_busy += 1
	_one(row)


func _one(row: Array) -> void:
	var first: String = row[0]
	var last: String = row[1]
	var got := false
	# O endereço da foto de rosto é independente das miniaturas de adversários.
	# Sem conexão o jogador continua vendo o retrato individual desenhado.
	var key := RealPhotos.slug(first, last)
	var direct := RealPhotos.official_url(key)
	if RealPhotos.changed_since(first, last, _started_at):
		got = FileAccess.file_exists(RealPhotos.path_for(first, last))
	elif direct != "" and not _stop:
		got = await _save_from(direct, first, last, UA_SITE)
	# Se a foto mudou de endereço, verificar a página oficial antes de usar.
	var slugs: Array = [String(RealPhotos.PAGES.get(key, row[2]))]
	for alt: String in [String(row[2]).trim_suffix("-jr"), RealPhotos.slug(first, last)]:
		if not RealPhotos.HOMONYMS.has(key) and not slugs.has(alt):
			slugs.append(alt)
	for sl: String in slugs:
		if direct.begins_with(RealPhotos.PFL_HEADSHOTS):
			break
		if got or _stop or RealPhotos.changed_since(first, last, _started_at):
			break
		if sl.is_empty() or RealPhotos.slug(sl, "") != sl:
			continue
		var page := await _fetch("https://www.ufc.com.br/athlete/" + sl, UA_SITE)
		if page.size() > 0:
			var html := page.get_string_from_utf8()
			if not RealPhotos.page_matches(html, key):
				continue
			var url := RealPhotos.parse_ufc(html, direct)
			if url != direct and RealPhotos.is_site_photo(url):
				got = await _save_from(url, first, last, UA_SITE)
	# 2) Wikipédia (só fotos de licença livre).
	if not got and not _stop and not RealPhotos.HOMONYMS.has(key) and not RealPhotos.changed_since(first, last, _started_at):
		var app := String(ProjectSettings.get_setting("application/config/name")).replace(" ", "")
		var agent := "%s/%s (jogo pessoal, Godot)" % [app, ProjectSettings.get_setting("application/config/version")]
		var js := await _fetch(RealPhotos.wiki_url(first, last), agent)
		if js.size() > 0:
			var url2 := RealPhotos.parse_wiki(js.get_string_from_utf8(), key)
			if url2 != "":
				got = await _save_from(url2, first, last, agent)
	done += 1
	if got:
		ok += 1
	else:
		missing.append("%s %s" % [first, last])
	progress.emit(done, total, ok)
	_busy -= 1
	_next()


func _save_from(url: String, first: String, last: String, ua: String) -> bool:
	var buf := await _fetch(url, ua)
	if RealPhotos.changed_since(first, last, _started_at):
		return FileAccess.file_exists(RealPhotos.path_for(first, last))
	var img := RealPhotos.image_from_buffer(buf)
	if _stop or img == null or img.get_width() < 64 or img.get_height() < 64:
		return false
	return RealPhotos.save_for(first, last, img) == ""


## O corpo da resposta (vazio se falhou).
func _fetch(url: String, ua: String) -> PackedByteArray:
	if _stop:
		return PackedByteArray()
	var rq := HTTPRequest.new()
	rq.use_threads = true
	rq.timeout = 25.0
	rq.max_redirects = 6
	rq.body_size_limit = 12 * 1024 * 1024
	add_child(rq)
	var err := rq.request(url, PackedStringArray(["User-Agent: " + ua, "Accept-Language: en-US,en;q=0.8"]))
	if err != OK:
		rq.queue_free()
		return PackedByteArray()
	var res: Array = await rq.request_completed
	rq.queue_free()
	if int(res[0]) != HTTPRequest.RESULT_SUCCESS or int(res[1]) != 200:
		return PackedByteArray()
	return res[3]


func _end() -> void:
	if current == self:
		current = null
	finished.emit(ok, total, missing)
	queue_free()
