class_name HumanPhoto
extends RefCounted
## A pele da cabeça 3D na nitidez da foto do atleta, quando ela já está no aparelho
## (`RealPhotos`, user://fotos_reais). A cor larga, sem a luz do estúdio, continua vindo do modelo
## medido (`HumanScan.skin`); da foto entram só o poro, a ruga, o fio e a marca. Tudo acontece no
## aparelho e o resultado fica em user://escaneados: não vai para o jogo salvo nem para o APK.

const DIR := "user://escaneados"
const VERSION := 1
const W := 320
const H := 448
## Grade da luz larga: acima dela manda o modelo, abaixo a foto.
const LW := 40
const LH := 56
## Alcance do rosto no mapa aberto em volta da cabeça (o resto a foto de frente não vê).
const X0 := 64
const X1 := 256
## Pontos da orelha e da raiz do cabelo erram mais: puxam menos.
const LOOSE := 0.25
## Giro da cabeça na foto: como só o detalhe fino entra, aceita um pouco mais que a pele 2D.
const MAX_TURN := 0.32

static var _lock := Mutex.new()
static var _busy := {}


static func photo_of(slug: String) -> String:
	return RealPhotos.DIR.path_join(slug + ".png")


static func path_of(slug: String) -> String:
	return DIR.path_join("%s~3d%d.webp" % [slug, VERSION])


## Mapa pronto no aparelho, ou null. Uma foto trocada depois invalida o mapa.
static func ready(slug: String) -> Image:
	var file := path_of(slug)
	if slug == "" or not FileAccess.file_exists(file) or not FileAccess.file_exists(photo_of(slug)):
		return null
	if FileAccess.get_modified_time(photo_of(slug)) > FileAccess.get_modified_time(file):
		return null
	return Image.load_from_file(file)


## Pode ser feito agora? Só com a foto no aparelho, a pele medida e o mapa ainda por fazer.
static func possible(slug: String) -> bool:
	return slug != "" and FileAccess.file_exists(photo_of(slug)) and not HumanScan.skin(slug).is_empty()


## Números das tarefas no WorkerThreadPool. Toda tarefa precisa ser recolhida: as que ficavam soltas
## faziam o jogo abortar ao fechar.
static var _tasks: Array[int] = []


static func _task(work: Callable, label: String) -> void:
	for tid: int in _tasks.duplicate():
		if WorkerThreadPool.is_task_completed(tid):
			WorkerThreadPool.wait_for_task_completion(tid)
			_tasks.erase(tid)
	_tasks.append(WorkerThreadPool.add_task(work, false, label))


## Espera o que ainda está sendo montado em outra thread. Chamado ao fechar o jogo (`Portraits._exit_tree`).
static func drain() -> void:
	for tid: int in _tasks:
		preload("res://scripts/core/back_tasks.gd").settle(tid)
	_tasks.clear()


## Faz o mapa fora da linha principal e chama `then` com a textura quando ficar pronto.
static func request(slug: String, then: Callable) -> void:
	_lock.lock()
	var waiting: Array = _busy.get(slug, [])
	var first := waiting.is_empty()
	waiting.append(then)
	_busy[slug] = waiting
	_lock.unlock()
	if first:
		_task(_work.bind(slug), "pele 3D")


static func _work(slug: String) -> void:
	var img := make(slug)
	_lock.lock()
	var waiting: Array = _busy.get(slug, [])
	_busy.erase(slug)
	_lock.unlock()
	if img == null:
		return
	_deliver.call_deferred(img, waiting)


static func _deliver(img: Image, waiting: Array) -> void:
	var tex := ImageTexture.create_from_image(img)
	for then: Callable in waiting:
		if then.is_valid():
			then.call(tex)


static func make(slug: String) -> Image:
	var skin := HumanScan.skin(slug)
	if skin.is_empty():
		return null
	var photo := RealPhotos.image_from_buffer(FileAccess.get_file_as_bytes(photo_of(slug)))
	if photo == null or photo.is_empty():
		return null
	var img := build(photo, skin)
	if img != null:
		DirAccess.make_dir_recursive_absolute(DIR)
		img.save_webp(path_of(slug), true, 0.92)
		img.generate_mipmaps()
	return img


## Abre a foto em volta da cabeça e leva o detalhe dela para o mapa do modelo.
static func build(photo: Image, skin: Dictionary) -> Image:
	var src := photo.duplicate() as Image
	if src.is_compressed():
		src.decompress()
	src.convert(Image.FORMAT_RGBA8)
	var faces := FaceFinder.find(src, 0.2)
	if faces.is_empty():
		return null
	var pts := FacePoints.fit(src, faces[0].rect)
	if pts.size() != FacePoints.COUNT or not FaceScan.sharp_enough(pts) or absf(FacePoints.turn(pts)) > MAX_TURN:
		return null
	var at: PackedVector3Array = HumanScan._load_mesh().at
	var from := PackedVector2Array()
	var to := PackedVector2Array()
	var weights := PackedFloat32Array()
	for id: int in FacePoints.I:
		if id >= 468:
			continue
		var p := at[id]
		var k: int = FacePoints.I[id]
		from.append(Vector2(atan2(-p.z, p.x - 0.45) / 1.75, (8.45 - p.y) / 2.5 * 2.0 - 1.0))
		to.append(pts[k])
		weights.append(LOOSE if k < 18 and id != 152 else 1.0)
	var u0 := (X0 + 0.5) / W * 2.0 - 1.0
	var u1 := (X1 - 0.5) / W * 2.0 - 1.0
	var gw := 25
	var gh := 45
	var grid := FaceScan.warp_grid(from, to, weights, [u0, u1, -1.0, 1.0, gw, gh])
	if grid.is_empty():
		return null
	var open := _open(src, grid, gw, gh)
	# Luz larga da foto e do modelo, na mesma grade.
	var wide := Image.create_from_data(W, H, false, Image.FORMAT_RGBF, open)
	var low := _blurred(wide)
	var tint := (skin.mapa as Texture2D).get_image()
	tint.clear_mipmaps()
	tint.convert(Image.FORMAT_RGBA8)
	tint.resize(W, H, Image.INTERPOLATE_BILINEAR)
	var model := tint.get_data()
	var mf := PackedFloat32Array()
	mf.resize(W * H * 3)
	for i in W * H:
		mf[i * 3] = model[i * 4] / 255.0
		mf[i * 3 + 1] = model[i * 4 + 1] / 255.0
		mf[i * 3 + 2] = model[i * 4 + 2] / 255.0
	var base := _blurred(Image.create_from_data(W, H, false, Image.FORMAT_RGBF, mf.to_byte_array()))
	var hi := open.to_float32_array()
	var out := model
	for y in H:
		for x in range(X0, X1):
			var i := y * W + x
			var a := i * 3
			var lp := maxf(low[a] * 0.3 + low[a + 1] * 0.6 + low[a + 2] * 0.1, 0.02)
			var kk := (hi[a] * 0.3 + hi[a + 1] * 0.6 + hi[a + 2] * 0.1) / lp
			kk = clampf(kk, 0.12, 1.45)
			for c in 3:
				# A cor do detalhe (lábio, veia, sarda) entra pela metade; o brilho dele, inteiro.
				var own := clampf(hi[a + c] / maxf(low[a + c], 0.02), 0.12, 1.45)
				out[i * 4 + c] = clampi(int(base[a + c] * lerpf(kk, own, 0.6) * 255.0), 0, 255)
	return Image.create_from_data(W, H, false, Image.FORMAT_RGBA8, out)


static func _open(src: Image, grid: PackedVector2Array, gw: int, gh: int) -> PackedByteArray:
	var data := src.get_data()
	var w := src.get_width()
	var h := src.get_height()
	var out := PackedFloat32Array()
	out.resize(W * H * 3)
	for y in H:
		var gy := clampf(((y + 0.5) / H * 2.0 - 1.0 + 1.0) * 0.5 * (gh - 1), 0.0, gh - 1.001)
		var j := int(gy)
		var fy := gy - j
		for x in W:
			var gx := clampf(float(clampi(x, X0, X1 - 1) - X0) / (X1 - 1 - X0) * (gw - 1), 0.0, gw - 1.001)
			var i := int(gx)
			var fx := gx - i
			var at := j * gw + i
			var p := grid[at].lerp(grid[at + 1], fx).lerp(grid[at + gw].lerp(grid[at + gw + 1], fx), fy)
			var px := clampf(p.x - 0.5, 0.0, w - 1.001)
			var py := clampf(p.y - 0.5, 0.0, h - 1.001)
			var ix := int(px)
			var iy := int(py)
			px -= ix
			py -= iy
			var o := (iy * w + ix) * 4
			var a00 := (1.0 - px) * (1.0 - py) / 255.0
			var a10 := px * (1.0 - py) / 255.0
			var a01 := (1.0 - px) * py / 255.0
			var a11 := px * py / 255.0
			var q := (y * W + x) * 3
			var o2 := o + w * 4
			out[q] = data[o] * a00 + data[o + 4] * a10 + data[o2] * a01 + data[o2 + 4] * a11
			out[q + 1] = data[o + 1] * a00 + data[o + 5] * a10 + data[o2 + 1] * a01 + data[o2 + 5] * a11
			out[q + 2] = data[o + 2] * a00 + data[o + 6] * a10 + data[o2 + 2] * a01 + data[o2 + 6] * a11
	return out.to_byte_array()


static func _blurred(img: Image) -> PackedFloat32Array:
	img.resize(LW, LH, Image.INTERPOLATE_TRILINEAR)
	img.resize(W, H, Image.INTERPOLATE_CUBIC)
	return img.get_data().to_float32_array()
