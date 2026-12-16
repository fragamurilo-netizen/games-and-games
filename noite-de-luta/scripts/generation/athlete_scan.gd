class_name AthleteScan
extends Node
## Escanear todos os atletas (3.30, pedido do Murilo: o jogo seguia com o rosto de antes porque
## cada um precisava do botão). Mesmo caminho do botão **Escanear atleta pelas fotos** da tela
## Fotos online, sem a prévia: o resultado já fica aplicado. Rosto, cabelo, formato, corpo e
## tatuagens que faltam; penteado escolhido no editor continua valendo.
## A fila começa pela equipe do jogador, depois campeões e ranqueados, depois o resto do Mundo
## real. Continua ao trocar de tela; só um por vez (`AthleteScan.current`). Quem já tem o rosto
## escaneado fica de fora, então fechar o jogo no meio só perde o atleta da vez.
## Fotos e peles ficam no aparelho (`user://escaneados/`), nunca no save nem no APK.

signal progress(done: int, total: int, ok: int, name: String)
signal finished(ok: int, total: int)

const Catalog := preload("res://scripts/generation/real_photo_gallery.gd")
const Job := preload("res://scripts/generation/real_photo_request.gd")
const Study := preload("res://scripts/generation/photo_reference.gd")
## Fotos medidas por atleta no lote (o botão mede até 20; no lote, menos para andar mais rápido).
const MAX_PHOTOS := 12
static var current: AthleteScan = null
## Quem não deu rosto nesta sessão (sem foto de frente): o próximo lote não tenta de novo.
static var _failed := {}

var world: GameWorld
var queue: Array[Fighter] = []
var total := 0
var done := 0
var ok := 0
## Quem está sendo escaneado agora.
var now := ""
var _stop := false
var _client: Job
var _hints := {}


## Começa (ou devolve o que já está rodando). Fica de fora quem já tem o rosto escaneado.
static func start(tree: SceneTree, w: GameWorld) -> AthleteScan:
	if running():
		return current
	var s := AthleteScan.new()
	s.name = "AthleteScan"
	s.world = w
	s.queue = order(w)
	s.total = s.queue.size()
	for row: Array in RealPhotos.wanted(false):
		if row.size() > 2:
			s._hints[RealPhotos.slug(row[0], row[1])] = String(row[2])
	current = s
	tree.root.add_child(s)
	return s


static func running() -> bool:
	return current != null and is_instance_valid(current)


## Quem ainda falta, na ordem do lote: a equipe do jogador, campeões e ranqueados (do 1º ao
## 15º), depois os outros pelo nível.
static func order(w: GameWorld) -> Array[Fighter]:
	var out: Array[Fighter] = []
	if w == null or not PhotoModel.ready():
		return out
	var seen := {}
	for f: Fighter in w.fighters.values():
		if f == null or not RealPhotos.eligible(f, w):
			continue
		var key := RealPhotos.slug(f.first, f.last)
		if key == "" or seen.has(key) or scanned(key) or _failed.has(key):
			continue
		seen[key] = true
		out.append(f)
	out.sort_custom(func(a: Fighter, b: Fighter) -> bool:
		var ka := _weight(w, a)
		var kb := _weight(w, b)
		return ka > kb if ka != kb else a.level() > b.level())
	return out


static func _weight(w: GameWorld, f: Fighter) -> int:
	if f.team_id >= 0 and f.team_id == w.user_team_id:
		return 100
	var r := w.rank_of(f)
	if r >= 0:
		return 80 - r
	return 0 if f.retired else 10


## Já tem o rosto escaneado (pelo botão ou por um lote anterior).
static func scanned(key: String) -> bool:
	return PhotoModel.stored(key).has("scan")


## Para depois do atleta da vez (ele termina e fica aplicado).
func cancel() -> void:
	_stop = true
	queue.clear()


func _ready() -> void:
	if total == 0:
		_end.call_deferred()
		return
	_loop()


func _loop() -> void:
	while not _stop and not queue.is_empty():
		var f: Fighter = queue.pop_front()
		now = f.display_name()
		progress.emit(done, total, ok, now)
		_client = Job.new()
		add_child(_client)
		var got := await scan_one(self, world, f, _client, _hints.get(RealPhotos.slug(f.first, f.last), ""))
		if is_instance_valid(_client):
			_client.queue_free()
		done += 1
		ok += int(got)
		if not got:
			_failed[RealPhotos.slug(f.first, f.last)] = true
		progress.emit(done, total, ok, "")
		# Um quadro de folga entre um atleta e outro.
		await get_tree().process_frame
	_end()


func _end() -> void:
	if current == self:
		current = null
	now = ""
	finished.emit(ok, total)
	queue_free()


## Escaneia um atleta e grava o resultado. Falso se não houve foto com o rosto de frente.
static func scan_one(host: Node, w: GameWorld, f: Fighter, client: Job, hint := "") -> bool:
	var key := RealPhotos.slug(f.first, f.last)
	var age := w.age_of(f)
	var bag := {"measures": [], "bodies": [], "inks": [], "scans": [], "face": null, "best": {}}
	var local := RealPhotos.path_of(f)
	if FileAccess.file_exists(local):
		await _measure(host, Image.load_from_file(local), {"source": "local", "kind": "portrait"}, f, age, bag)
	var items := []
	for source: String in Catalog.ALL_SOURCES:
		if not is_instance_valid(client) or not is_instance_valid(host):
			return false
		client.offline = false
		var rows: Array = await client.search(source, f.first, f.last, hint if source == "ufc" else "")
		for row: Dictionary in rows:
			if row.kind in ["portrait", "body", "archive"] and items.size() < MAX_PHOTOS:
				items.append(row)
	for item: Dictionary in items:
		if not is_instance_valid(client) or not is_instance_valid(host):
			return false
		client.offline = false
		var img: Image = await client.photo(item.url)
		if img != null:
			await _measure(host, img, item, f, age, bag)
	if not is_instance_valid(host):
		return false
	var result := PhotoModel.model_for(f, bag.measures, w, bag.best)
	if result.is_empty():
		return false
	var model: Dictionary = result.model
	if not (bag.bodies as Array).is_empty():
		var physique: Dictionary = Study.combine(bag.bodies, f, 0.75, w).changes
		for k: String in physique:
			if k.begins_with("an_"):
				model[k] = physique[k]
	model = PhotoModel.for_fighter(f, model)
	# Tatuagens da foto de corpo inteiro (a que achou mais peças), só onde ainda não há.
	if not (bag.inks as Array).is_empty():
		var most: Dictionary = bag.inks[0]
		for ink: Dictionary in bag.inks:
			if ink.size() > most.size():
				most = ink
		var had := InkStudio.clean(PhotoModel.base_look(f, w).get("ink", {}))
		var merged := InkScan.merged(had, most)
		if merged.size() > had.size():
			model["ink"] = merged
	var kept := PhotoModel.stored(key)
	if kept.has("ink") and not model.has("ink"):
		model["ink"] = kept.ink
	# Corpo: a foto que mostrou mais peças.
	var body: Dictionary = {}
	for b: Dictionary in bag.scans:
		if body.is_empty() or BodyScan.count_parts(int(b.bits)) > BodyScan.count_parts(int(body.bits)):
			body = b
	if not body.is_empty():
		model["scanb"] = "%s:%d" % [FaceScan.store(key + "~corpo", body.atlas), int(body.bits)]
	# Rosto e cabelo da melhor foto de frente.
	var face: Image = bag.face
	if face != null:
		var shaped := PhotoModel.look_with(f, w, model)
		var beard := 0.0
		if result.combined.has("camadas") and (result.combined.camadas as Dictionary).has("barba") and not f.is_female():
			beard = clampf(PhotoLayers._beard_amount(result.combined.camadas.barba).x * 1.6, 0.0, 1.0)
		var got: Dictionary = await FaceScan.scan(host, f.face_seed, f.eth, age, shaped, face, (bag.best as Dictionary).points, beard)
		if not is_instance_valid(host):
			return false
		if not got.is_empty():
			model["scan"] = FaceScan.store(key, got.pele)
			if not (got.geo as Dictionary).is_empty():
				model["geo"] = got.geo
			if got.has("cabelo"):
				model["scanh"] = FaceScan.store(key + "~cabelo", got.cabelo)
	if not model.has("scan"):
		# Sem rosto escaneado não grava: o lote tentaria de novo na próxima vez e o visual de
		# agora (talvez escaneado à mão antes) não perde nada.
		FaceScan.erase(key + "~corpo")
		return false
	PhotoModel.store(key, model)
	return true


## Mede uma foto fora da linha da tela (como `PhotoGalleryScreen._measure_photo`) e guarda em `bag`.
static func _measure(host: Node, img: Image, item: Dictionary, f: Fighter, age: int, bag: Dictionary) -> void:
	if img == null or img.is_empty():
		return
	var m := {}
	var out := {}
	var full := String(item.get("kind", "")) == "body"
	var seed_value := f.face_seed
	var female := f.is_female()
	var task := WorkerThreadPool.add_task(func():
		m.merge(PhotoModel.measure(img))
		if not m.is_empty() and not full:
			m["degraus"] = FaceScan.blockiness(img, m.rect)
		if full:
			var study := Study.new(img, true)
			if study.assess().valid:
				out["study"] = study
			var ink := InkScan.ink_from(img, seed_value, age, female)
			if not ink.is_empty():
				out["ink"] = ink
			var body := BodyScan.build(img)
			if body.get("atlas") != null:
				out["body"] = body)
	while not WorkerThreadPool.is_task_completed(task):
		if not is_instance_valid(host):
			break
		await host.get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	if out.has("study"):
		(bag.bodies as Array).append(out.study)
	if out.has("ink"):
		(bag.inks as Array).append(out.ink)
	if out.has("body"):
		(bag.scans as Array).append(out.body)
	if m.is_empty():
		return
	m["item"] = item
	(bag.measures as Array).append(m)
	var best: Dictionary = bag.best
	if not full and FaceScan.photo_score(m) > 0.0 and (bag.face == null or FaceScan.photo_score(m) > FaceScan.photo_score(best)):
		bag["face"] = img
		bag["best"] = m
