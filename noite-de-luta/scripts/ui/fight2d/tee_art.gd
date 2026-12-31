extends RefCounted
## Estampa da camiseta do atleta: nome em arco, gravura no meio e a linha de baixo, numa cor só, como a
## camiseta de patrocinador que ele veste para o anúncio e para a entrada. As gravuras são as mesmas chapas
## livres da tatuagem. A máscara é montada fora do quadro, porque letra e gravura custam mais que um quadro.

const KitBrands := preload("res://scripts/ui/fight2d/kit_brands.gd")
const SIZE := 384
const MOTIFS := ["lion", "wolf", "eagle", "tiger", "skull", "snake", "raven", "crown", "anchor", "dragon"]

static var _made := {}
static var _jobs := {}
static var _lock := Mutex.new()


## Deixa a estampa em produção. Chamar de novo não refaz nada.
static func order(name: String, foot: String, seed_v: int) -> void:
	var key := "%s|%s|%d" % [name, foot, seed_v]
	_lock.lock()
	var known := _made.has(key) or _jobs.has(key)
	if not known:
		_jobs[key] = WorkerThreadPool.add_task(_work.bind(key, name, foot, seed_v))
	_lock.unlock()


static func texture(name: String, foot: String, seed_v: int) -> Texture2D:
	order(name, foot, seed_v)
	var key := "%s|%s|%d" % [name, foot, seed_v]
	if _jobs.has(key):
		WorkerThreadPool.wait_for_task_completion(_jobs[key])
		_jobs.erase(key)
	var kept: Variant = _made.get(key)
	if kept is Image:
		kept = ImageTexture.create_from_image(kept)
		if _made.size() > 12:
			_made.clear()
		_made[key] = kept
	return kept


static func _work(key: String, name: String, foot: String, seed_v: int) -> void:
	var img := draw(name, foot, seed_v)
	_lock.lock()
	_made[key] = img
	_lock.unlock()


static func draw(name: String, foot: String, seed_v: int) -> Image:
	var data := PackedByteArray()
	data.resize(SIZE * SIZE)
	var face: String = KitBrands.FACES[posmod(seed_v, 2)]
	# Nome em arco no alto: cada coluna da palavra vira um raio do círculo.
	var word := KitBrands.letters(name, face, 88)
	var tall := 84.0
	var span := minf(tall * word.get_width() / word.get_height(), 430.0)
	var radius := 300.0
	var hub := Vector2(SIZE * 0.5, 16.0 + radius)
	for y in 160:
		for x in SIZE:
			var d := Vector2(x + 0.5, y + 0.5) - hub
			var far := radius - d.length()
			if far < 0.0 or far >= tall:
				continue
			var along := atan2(d.x, -d.y) * (radius - tall * 0.5) / span + 0.5
			if along >= 0.0 and along < 1.0:
				var k := word.get_pixel(int(along * word.get_width()), int(far / tall * word.get_height())).r
				data[y * SIZE + x] = int(k * 255.0)
	# Gravura no meio.
	var pick := posmod(seed_v / 7, MOTIFS.size())
	var plate: Image = null
	for i in MOTIFS.size():
		var motif: String = MOTIFS[(pick + i) % MOTIFS.size()]
		if InkPlate.plate_of({"m": motif, "z": "pec"}) != "":
			plate = InkPlate.image(motif, seed_v)
			if plate != null:
				break
	if plate != null:
		plate = plate.duplicate()
		var fit := minf(220.0 / plate.get_width(), 206.0 / plate.get_height())
		plate.resize(maxi(8, int(plate.get_width() * fit)), maxi(8, int(plate.get_height() * fit)), Image.INTERPOLATE_LANCZOS)
		var left := int((SIZE - plate.get_width()) * 0.5)
		var top := 88 + int((206 - plate.get_height()) * 0.5)
		for y in plate.get_height():
			for x in plate.get_width():
				var o := (top + y) * SIZE + left + x
				data[o] = maxi(data[o], int(clampf(plate.get_pixel(x, y).a * 1.25, 0.0, 1.0) * 255.0))
	# Linha de baixo, reta, entre dois filetes.
	if foot != "":
		var line := KitBrands.letters(foot, KitBrands.FACES[2], 64)
		var high := 30
		var wide := mini(int(high * line.get_width() / float(line.get_height())), 250)
		line.resize(wide, high, Image.INTERPOLATE_LANCZOS)
		var from := int((SIZE - wide) * 0.5)
		for y in high:
			for x in wide:
				data[(314 + y) * SIZE + from + x] = int(line.get_pixel(x, y).r * 255.0)
		for x in range(int(SIZE * 0.5) - 90, int(SIZE * 0.5) + 90):
			for y: int in [302, 303, 354, 355]:
				data[y * SIZE + x] = 210
	var img := Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_L8, data)
	img.generate_mipmaps()
	return img
