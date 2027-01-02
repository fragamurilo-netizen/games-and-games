class_name FacePhotos
extends RefCounted
## As fotos dos dois bancos de rostos em tamanho de miniatura: a pessoa inteira, ou só os olhos, o nariz ou a boca
## dela. A leitura é em segundo plano, e cada foto avisa quem pediu quando fica pronta.

const People := preload("res://scripts/generation/person_bank.gd")
const Heads := preload("res://scripts/generation/face_bank.gd")
const SIDE := 184
const KEEP := 150

static var _ready := {}
static var _order: Array[String] = []
static var _asked := {}
static var _tasks := {}


## A foto, se já foi lida. Senão null, e `then` recebe a textura quando ela chegar (null se não deu para ler).
static func of(bank: String, id: int, part: String, then: Callable) -> Texture2D:
	var key := "%s/%d/%s" % [bank, id, part]
	if _ready.has(key):
		_order.erase(key)
		_order.append(key)
		return _ready[key]
	if _asked.has(key):
		(_asked[key] as Array).append(then)
		return null
	_asked[key] = [then]
	_tasks[key] = WorkerThreadPool.add_task(_read.bind(key, bank, id, part), false, "foto do banco")
	return null


static func _read(key: String, bank: String, id: int, part: String) -> void:
	var img: Image = null
	if bank == "gente" and People.ready() and id >= 0 and id < People.people.size():
		img = People.image(People.people[id].foto)
		if img != null:
			img = _cut(img, Rect2(0.15, 0.0, 0.70, 0.70))
	elif bank == "rostos" and Heads.ready() and id >= 0 and id < Heads.people.size():
		img = Heads.image(Heads.people[id].pele)
		var layer: String = {"corte_de": "cabelo", "barba_de": "barba"}.get(part, "")
		if img != null and layer != "" and (Heads.people[id] as Dictionary).has(layer):
			_dress(img, Heads.image(Heads.people[id][layer]), Heads.rect_of(Heads.people[id][layer]))
		if img != null:
			img = _cut(img, _frame(id, part))
	_deliver.call_deferred(key, img)


## O pedaço da cabeça que a linha troca, nos pontos da malha dela.
static func _frame(id: int, part: String) -> Rect2:
	var at := Heads.shape(Vector4i(id, id, id, id), 1.0, {})
	var mid := Vector2(513.0, 410.0)
	var side := 720.0
	match part:
		"olhos":
			mid = (at[33] + at[263]) * 0.5
			side = at[33].distance_to(at[263]) * 1.34
		"nariz":
			mid = at[4].lerp(at[168], 0.28)
			side = at[98].distance_to(at[327]) * 2.5
		"boca":
			mid = (at[61] + at[291]) * 0.5
			side = at[61].distance_to(at[291]) * 1.75
		"corte_de":
			mid = Vector2(513.0, 380.0)
			side = 750.0
		"barba_de":
			mid = at[152].lerp(at[13], 0.55)
			side = at[58].distance_to(at[288]) * 1.16
	return Rect2((mid - Vector2.ONE * side * 0.5) / Heads.LADO, Vector2.ONE * side / Heads.LADO)


## O cabelo ou a barba recortados por cima da cabeça raspada da mesma pessoa.
static func _dress(img: Image, layer: Image, box: Vector4) -> void:
	if layer == null:
		return
	img.clear_mipmaps()
	layer.clear_mipmaps()
	var side := float(img.get_width())
	layer.resize(maxi(1, roundi(box.z * side)), maxi(1, roundi(box.w * side)), Image.INTERPOLATE_BILINEAR)
	img.blend_rect(layer, Rect2i(Vector2i.ZERO, layer.get_size()), Vector2i(roundi(box.x * side), roundi(box.y * side)))


static func _cut(img: Image, part: Rect2) -> Image:
	img.clear_mipmaps()
	var full := Vector2(img.get_size())
	var box := Rect2i(Rect2(part.position * full, part.size * full)).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	var out := img.get_region(box)
	out.resize(SIDE, maxi(1, roundi(SIDE * float(box.size.y) / maxf(1.0, box.size.x))), Image.INTERPOLATE_LANCZOS)
	out.generate_mipmaps()
	return out


static func _deliver(key: String, img: Image) -> void:
	WorkerThreadPool.wait_for_task_completion(_tasks[key])
	_tasks.erase(key)
	var tex: Texture2D = ImageTexture.create_from_image(img) if img != null else null
	if tex != null:
		_ready[key] = tex
		_order.append(key)
		while _order.size() > KEEP:
			_ready.erase(_order.pop_front())
	var waiting: Array = _asked[key]
	_asked.erase(key)
	for then: Callable in waiting:
		if then.is_valid():
			then.call(tex)
