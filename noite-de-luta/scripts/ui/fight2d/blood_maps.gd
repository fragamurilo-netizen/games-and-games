extends RefCounted
## Mapas do sangue e do dano no rosto e no tronco, assados por `tools/corpo3d/sangue/assar.py`.
## Um conjunto só, com as reduções prontas, serve para todos os atletas.

const PATH := "res://data/corpo3d/sangue.bin"
const FORMATS := {2: Image.FORMAT_RG8, 4: Image.FORMAT_RGBA8}
## Mapas do rosto, na ordem das camadas de `blood_maps` no shader da pele. Juntos gastam uma leitura só: a pele inteira
## precisa caber em 12 texturas, porque a placa de celular tem 16 e o motor usa o resto (tools/unidades_gl).
const FACE := ["correr", "deitado", "ferida", "roxo", "raspado"]

static var _maps := {}
static var _lock := Mutex.new()


## `skip` descarta a redução maior: no celular modesto cada mapa ocupa um quarto.
static func get_all(skip := 0) -> Dictionary:
	_lock.lock()
	if not _maps.has(skip):
		_maps[skip] = _load(skip)
	var all: Dictionary = _maps[skip]
	_lock.unlock()
	return all


static func _load(skip: int) -> Dictionary:
	var out := {}
	var packed := FileAccess.get_file_as_bytes(PATH)
	var raw := packed.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP) if not packed.is_empty() else PackedByteArray()
	if raw.size() < 8 or raw.slice(0, 4).get_string_from_ascii() != "NLS1":
		push_error("Mapas de sangue ausentes: " + PATH)
		return out
	var head := raw.decode_u32(4)
	var toc: Dictionary = JSON.parse_string(raw.slice(8, 8 + head).get_string_from_utf8())
	var face := {}
	var size_px := Vector2i.ZERO
	for key: String in toc:
		var at: Array = toc[key]
		var w := int(at[0])
		var h := int(at[1])
		var parts := int(at[2])
		var from := 8 + head + int(at[3])
		var size := int(at[4])
		for i in skip:
			from += w * h * parts
			size -= w * h * parts
			w >>= 1
			h >>= 1
		var img := Image.create_from_data(w, h, true, FORMATS[parts], raw.slice(from, from + size))
		if key == "tronco":
			out["body_blood"] = ImageTexture.create_from_image(img)
			continue
		img.convert(Image.FORMAT_RGBA8)
		face[key] = img
		size_px = size_px.max(img.get_size())
	var layers: Array[Image] = []
	for key: String in FACE:
		var img: Image = face[key]
		if img.get_size() != size_px:
			# O roxo é assado pela metade: as reduções dele continuam as mesmas, só ganha o degrau de cima.
			var top := Image.create_from_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8, img.get_data().slice(0, img.get_width() * img.get_height() * 4))
			top.resize(size_px.x, size_px.y, Image.INTERPOLATE_BILINEAR)
			img = Image.create_from_data(size_px.x, size_px.y, true, Image.FORMAT_RGBA8, top.get_data() + img.get_data())
		layers.append(img)
	var pile := Texture2DArray.new()
	pile.create_from_images(layers)
	out["blood_maps"] = pile
	return out
