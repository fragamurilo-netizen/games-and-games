class_name RealPhotoFetcher
extends Node
## Fila de retratos estáticos. Continua mesmo com a troca de tela.
## Usa o mesmo transporte e as mesmas verificações da galeria individual.
## Só um por vez: `RealPhotoFetcher.current`.

signal progress(done: int, total: int, ok: int)
signal finished(ok: int, total: int, missing: Array)

const PARALLEL := 4
const Catalog := preload("res://scripts/generation/real_photo_gallery.gd")
const Job := preload("res://scripts/generation/real_photo_request.gd")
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
	for child: Node in get_children():
		if child is Job:
			child.cancel()


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(RealPhotos.DIR)
	if total == 0:
		_end.call_deferred()
		return
	for i in mini(PARALLEL, queue.size()):
		_next()


func _next() -> void:
	if current != self:
		return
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
	var client := Job.new()
	add_child(client)
	var got := await _find(client, first, last, String(row[2]) if row.size() > 2 else "")
	client.queue_free()
	if not _stop:
		done += 1
		if got:
			ok += 1
		else:
			missing.append(("%s %s" % [first, last]).strip_edges())
		progress.emit(done, total, ok)
	_busy -= 1
	_next.call_deferred()


func _find(client: Job, first: String, last: String, hint: String) -> bool:
	var key := RealPhotos.slug(first, last)
	var slugs := Catalog.slugs(key, hint)
	if key.is_empty() or slugs.is_empty() or _stop:
		return false
	var direct := RealPhotos.official_url(key)
	var sources := ["ufc", "pfl", "one", "wiki"]
	if direct.begins_with(RealPhotos.PFL_HEADSHOTS):
		sources = ["pfl", "ufc", "one", "wiki"]
	var seen := {}
	for source: String in sources:
		if _stop or RealPhotos.changed_since(first, last, _started_at):
			break
		var candidates := Catalog.official(key, source, slugs[0])
		for pass_no in 2:
			if pass_no == 1:
				client.offline = false
				candidates = await client.search(source, first, last, hint)
			for item: Dictionary in candidates:
				if _stop or RealPhotos.changed_since(first, last, _started_at):
					return FileAccess.file_exists(RealPhotos.path_for(first, last))
				# A fila nunca escolhe fotos de matérias, duplas ou oponentes.
				if seen.has(item.url) or item.kind == "event":
					continue
				if source == "wiki" and not RealPhotos.slug(item.url.uri_decode().get_file().replace("_", " "), "").contains(key):
					continue
				seen[item.url] = true
				var img := await client.photo(item.url)
				if _stop or RealPhotos.changed_since(first, last, _started_at):
					return FileAccess.file_exists(RealPhotos.path_for(first, last))
				if img != null:
					return RealPhotos.save_for(first, last, img, Rect2i(), item) == ""
			if _stop or (client.offline and client.last_code == 0):
				return false
	return FileAccess.file_exists(RealPhotos.path_for(first, last))


func _end() -> void:
	if current == self:
		current = null
	finished.emit(ok, total, missing)
	queue_free()
