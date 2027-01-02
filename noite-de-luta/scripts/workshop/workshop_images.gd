class_name WorkshopImages
extends RefCounted
## As imagens que o jogador põe nas criações. Cada uma fica em user://oficina/imagens/ com o resumo do conteúdo
## no nome, e a criação guarda só esse resumo: a imagem não entra no save nem no código de compartilhar. Num
## pacote ou num arquivo de criação ela vai junto.

const FOLDER := "user://oficina/imagens/"
const SIDE := 512
const MAX_BYTES := 400 * 1024

static var _seen := {}
## Imagens que vieram dentro dos pacotes ligados: resumo → caminho.
static var _packed := {}


static func known(id: String) -> bool:
	return id.length() == 20 and id.is_valid_hex_number() and path_of(id) != ""


static func path_of(id: String) -> String:
	if id.length() != 20 or not id.is_valid_hex_number():
		return ""
	var own := FOLDER + id + ".webp"
	if FileAccess.file_exists(own):
		return own
	return _packed.get(id, "")


## Traz uma imagem para a Oficina. Devolve o resumo, ou "" quando o arquivo não serve.
static func bring(path: String) -> String:
	return keep(ModPacks._image(FileAccess.get_file_as_bytes(path), SIDE))


static func keep(img: Image) -> String:
	if img == null:
		return ""
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	var bytes := img.save_webp_to_buffer(true, 0.9)
	return put(bytes) if bytes.size() <= MAX_BYTES else ""


static func _sum(bytes: PackedByteArray) -> String:
	var sum := HashingContext.new()
	sum.start(HashingContext.HASH_SHA256)
	sum.update(bytes)
	return sum.finish().hex_encode().left(20)


static func put(bytes: PackedByteArray) -> String:
	if bytes.is_empty() or bytes.size() > MAX_BYTES:
		return ""
	var id := _sum(bytes)
	var path := FOLDER + id + ".webp"
	if not FileAccess.file_exists(path):
		DirAccess.make_dir_recursive_absolute(FOLDER)
		if not store(path, bytes):
			return ""
	return id


static func store(path: String, bytes: PackedByteArray) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	return f != null and f.store_buffer(bytes)


## A imagem de um pacote passa a ser também do jogador: o calção dele não some junto com o pacote.
static func adopt(ids: Array) -> void:
	for id: String in ids:
		var path := String(_packed.get(id, ""))
		if path != "" and not FileAccess.file_exists(FOLDER + id + ".webp"):
			DirAccess.make_dir_recursive_absolute(FOLDER)
			store(FOLDER + id + ".webp", FileAccess.get_file_as_bytes(path))


## Imagens que vieram escritas dentro de um arquivo de criação: {resumo: base64}.
static func unpack(raw: Variant) -> void:
	if not raw is Dictionary:
		return
	for id: Variant in raw:
		if not id is String or not raw[id] is String or (raw[id] as String).length() > MAX_BYTES * 2 or not (id as String).is_valid_hex_number():
			continue
		var bytes := Marshalls.base64_to_raw(raw[id])
		# O nome é o resumo do conteúdo: o que não bate não entra.
		if ModPacks._image(bytes, SIDE) != null and _sum(bytes) == id:
			put(bytes)


static func bytes_of(id: String) -> PackedByteArray:
	var path := path_of(id)
	return FileAccess.get_file_as_bytes(path) if path != "" else PackedByteArray()


static func picture(id: String) -> Image:
	return ModPacks._image(bytes_of(id), SIDE)


## Para dentro do desenho: {uri, razao (largura sobre altura)}. `ground` tira o fundo liso da imagem.
static func embed(id: String, ground: String) -> Dictionary:
	var key := id + ground
	if _seen.has(key):
		return _seen[key]
	var img := picture(id)
	if img == null:
		return {}
	if ground == "tirar":
		clear_ground(img)
	if _seen.size() > 16:
		_seen.clear()
	_seen[key] = {"uri": "data:image/png;base64," + Marshalls.raw_to_base64(img.save_png_to_buffer()), "razao": float(img.get_width()) / img.get_height()}
	return _seen[key]


## Apaga a cor lisa que encosta na borda: o fundo branco de um escudo some e o branco de dentro dele fica.
static func clear_ground(img: Image) -> void:
	img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	var data := img.get_data()
	var ground := Color(img.get_pixel(1, 1))
	var gr := ground.r8
	var gg := ground.g8
	var gb := ground.b8
	var seen := PackedByteArray()
	seen.resize(w * h)
	var line := PackedInt32Array()
	for x in w:
		line.append(x)
		line.append((h - 1) * w + x)
	for y in h:
		line.append(y * w)
		line.append(y * w + w - 1)
	while not line.is_empty():
		var at := line[line.size() - 1]
		line.resize(line.size() - 1)
		if seen[at] == 1:
			continue
		seen[at] = 1
		var k := at * 4
		var gap := maxi(absi(data[k] - gr), maxi(absi(data[k + 1] - gg), absi(data[k + 2] - gb)))
		if data[k + 3] > 8 and gap > 46:
			continue
		# Na beira a cor já é mistura com o fundo: some aos poucos.
		data[k + 3] = mini(data[k + 3], maxi(0, (gap - 22) * 10))
		var x := at % w
		if x > 0:
			line.append(at - 1)
		if x < w - 1:
			line.append(at + 1)
		if at >= w:
			line.append(at - w)
		if at < w * (h - 1):
			line.append(at + w)
	img.set_data(w, h, false, Image.FORMAT_RGBA8, data)


static func forget() -> void:
	_seen.clear()
