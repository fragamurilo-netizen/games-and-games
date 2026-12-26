class_name RealPhotoFetcher
extends Node
## Fila de retratos estáticos. Continua mesmo com a troca de tela.
## Usa o mesmo transporte e as mesmas verificações da galeria individual.
## Só um por vez: `RealPhotoFetcher.current`.
##
## 3.45: a fila roda em threads próprias (THREADS ao mesmo tempo), com a consulta em modo
## síncrono (HTTPClient) e o tratamento da foto (rosto, padrão, fundo, gravação) também fora da
## thread principal. Antes eram 4 por vez, cada passo esperando um quadro, e o tratamento rodava na
## tela: o jogo engasgava e, com o app em segundo plano (outra janela), o laço do Godot parava e a
## fila também. Agora as threads seguem baixando; o aviso de andamento chega quando a tela volta.
## A fila tenta primeiro os endereços diretos já conhecidos (sem abrir página) de todas as fontes
## e só depois as buscas, das oficiais para a web.

signal progress(done: int, total: int, ok: int)
signal finished(ok: int, total: int, missing: Array)

const THREADS := 6
const Catalog := preload("res://scripts/generation/real_photo_gallery.gd")
const Job := preload("res://scripts/generation/real_photo_request.gd")
static var current: RealPhotoFetcher = null

var queue: Array = []
var total := 0
var done := 0
var ok := 0
var missing: Array = []
var _stop := false
var _started_at := 0
var _individual := false
var _lock := Mutex.new()
var _threads: Array[Thread] = []
var _clients: Array = []
var _running := 0
var _ended := false


## Começa a baixar (as que faltam, ou todas com `again`). Devolve o que está rodando.
## `only`: só estes ([nome, sobrenome, slug do UFC]), baixando de novo.
static func start(tree: SceneTree, again := false, only: Array = []) -> RealPhotoFetcher:
	if current != null and is_instance_valid(current):
		return current
	var f := RealPhotoFetcher.new()
	f.name = "RealPhotoFetcher"
	f.process_mode = Node.PROCESS_MODE_ALWAYS
	f._started_at = RealPhotos.rev
	f._individual = only.size() == 1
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
	_lock.lock()
	_stop = true
	queue.clear()
	var clients := _clients.duplicate()
	_lock.unlock()
	for c: Job in clients:
		c.cancel()


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(RealPhotos.DIR)
	if total == 0:
		_end.call_deferred()
		return
	# Tudo o que a thread vai ler de tabela preguiçosa nasce aqui, na thread principal.
	RealPhotos.warm_for_threads()
	PortraitStandard.cut_scenes = AppSettings.photo_cutout
	var plans: Array = []
	for row: Array in queue:
		plans.append(_plan(row))
	queue = plans
	var n := mini(THREADS, queue.size())
	_running = n
	for i in n:
		var t := Thread.new()
		t.start(_work)
		_threads.append(t)


func _exit_tree() -> void:
	cancel()
	for t: Thread in _threads:
		if t.is_started():
			t.wait_to_finish()
	_threads.clear()
	if current == self:
		current = null


## O que a thread precisa de cada atleta, calculado aqui (as consultas às tabelas não são feitas
## na thread).
func _plan(row: Array) -> Dictionary:
	var first: String = row[0]
	var last: String = row[1]
	var hint := String(row[2]) if row.size() > 2 else ""
	var key := RealPhotos.slug(first, last)
	var slugs := Catalog.slugs(key, hint)
	var preferred := RealPhotos.official_source(key)
	var sources := ["ufc", "pfl", "one", "espn", "sherdog", "fighthub", "wiki", "banco", "web"]
	if preferred != "":
		sources.erase(preferred)
		sources.push_front(preferred)
	elif RealPhotos.from_other_league(key):
		# 3.27: KSW, Oktagon, ACA, RIZIN e afins: a ficha da ESPN tem o retrato de estúdio.
		sources = ["espn", "sherdog", "fighthub", "one", "wiki", "banco", "web"]
	# As ligas com ficha própria têm prioridade sobre busca por texto.
	var home := RealPhotos.sports_league(key)
	if home == "ksw" or RealPhotos.aca_page(key) != "":
		sources.push_front("ksw" if home == "ksw" else "aca")
	if not RealPhotos.HOMONYMS.has(key):
		sources.insert(sources.find("wiki"), "glory")
	var direct := []
	if not slugs.is_empty():
		for source: String in sources:
			direct.append_array(Catalog.official(key, source, slugs[0]))
	return {"first": first, "last": last, "hint": hint, "key": key, "ok": not slugs.is_empty() and key != "", "sources": sources, "direct": direct}


func _work() -> void:
	var client := Job.new()
	client.sync = true
	_lock.lock()
	_clients.append(client)
	_lock.unlock()
	while true:
		_lock.lock()
		if _stop or queue.is_empty():
			_lock.unlock()
			break
		var plan: Dictionary = queue.pop_front()
		_lock.unlock()
		client.stopped = false
		client.offline = false
		var got: bool = await _find(client, plan)
		_lock.lock()
		var stopped := _stop
		if not stopped:
			done += 1
			if got:
				ok += 1
			else:
				missing.append(("%s %s" % [plan.first, plan.last]).strip_edges())
		var d := done
		var o := ok
		_lock.unlock()
		if not stopped:
			_report.call_deferred(d, total, o)
	_lock.lock()
	_clients.erase(client)
	_running -= 1
	var last := _running == 0
	_lock.unlock()
	client.free()
	if last:
		_end.call_deferred()


func _report(d: int, t: int, o: int) -> void:
	progress.emit(d, t, o)


func _changed(plan: Dictionary) -> bool:
	return RealPhotos.changed_since(plan.first, plan.last, _started_at)


## Uma foto boa salva para o atleta? Roda na thread da fila.
func _find(client: Job, plan: Dictionary) -> bool:
	if not plan.ok or _stop:
		return false
	var first: String = plan.first
	var last: String = plan.last
	var seen := {}
	# 1) Endereços diretos já conhecidos de cada fonte (nenhuma página aberta).
	for item: Dictionary in plan.direct:
		var r: int = await _try(client, plan, item, [], seen)
		if r != 0:
			return r > 0
	# 2) Buscas, uma fonte de cada vez.
	for source: String in plan.sources:
		if _stop or _changed(plan):
			break
		client.offline = false
		var candidates: Array = await client.search(source, first, last, plan.hint)
		for item: Dictionary in candidates:
			var r: int = await _try(client, plan, item, candidates, seen)
			if r != 0:
				return r > 0
		if _stop:
			return false
	# A presença da foto antiga não confirma uma atualização.
	return false


## 1: salvou; -1: parar (cancelado ou a foto mudou por fora); 0: tentar a próxima.
func _try(client: Job, plan: Dictionary, item: Dictionary, gallery: Array, seen: Dictionary) -> int:
	if _stop or _changed(plan):
		return 1 if FileAccess.file_exists(RealPhotos.path_for(plan.first, plan.last)) else -1
	var source := String(item.source)
	# A fila nunca escolhe fotos de matérias, duplas ou oponentes.
	if seen.has(item.url) or item.kind == "event" or (source == "espn" and item.kind == "body"):
		return 0
	if source == "wiki" and not RealPhotos.slug(String(item.url).uri_decode().get_file().replace("_", " "), "").contains(plan.key):
		return 0
	seen[item.url] = true
	client.web = source == "web"
	var img: Image = await client.photo(item.url)
	if _stop or _changed(plan):
		return 1 if FileAccess.file_exists(RealPhotos.path_for(plan.first, plan.last)) else -1
	if img == null or not useful(img):
		return 0
	# Busca da web: só vale com um rosto de frente achado na foto.
	if source == "web" and PortraitStandard.measure(img).get("how", "") != "rosto":
		return 0
	var torso: Image
	if _individual and item.kind == "portrait" and source in ["ufc", "pfl"]:
		# O lote baixa só a imagem principal. A ficha individual
		# pode guardar também a pose oficial da mesma página.
		var pages: Array = gallery if not gallery.is_empty() else await client.search(source, plan.first, plan.last, plan.hint)
		for other: Dictionary in pages:
			if other.kind == "body" and other.url != item.url and other.source == source and other.page == item.page:
				torso = await client.photo(other.url)
				break
		if _stop or _changed(plan):
			return 1 if FileAccess.file_exists(RealPhotos.path_for(plan.first, plan.last)) else -1
	return 1 if RealPhotos.save_for(plan.first, plan.last, img, Rect2i(), item, torso) == "" else 0


func _end() -> void:
	if _ended:
		return
	_ended = true
	for t: Thread in _threads:
		if t.is_started():
			t.wait_to_finish()
	_threads.clear()
	if current == self:
		current = null
	finished.emit(ok, total, missing)
	queue_free()


## Baixa resolução, faixas estreitas e telas vazias não substituem
## uma foto já guardada. O recorte manual continua livre na galeria.
static func useful(img: Image) -> bool:
	if img == null or img.is_empty():
		return false
	var short_side := mini(img.get_width(),img.get_height())
	var long_side := maxi(img.get_width(),img.get_height())
	if short_side < 128 or long_side > short_side * 4:
		return false
	var count := 0
	var low := 1.0
	var high := 0.0
	for y in 12:
		for x in 12:
			var color := img.get_pixel((2*x+1)*img.get_width()/24,(2*y+1)*img.get_height()/24)
			if color.a < 0.16:
				continue
			count += 1
			var luma := color.get_luminance()
			low = minf(low,luma)
			high = maxf(high,luma)
	return count >= 14 and high-low > 0.08
