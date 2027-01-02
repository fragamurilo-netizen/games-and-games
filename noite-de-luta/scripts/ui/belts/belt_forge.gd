class_name BeltForge
extends RefCounted
## Lê os cinturões assados por `tools/cinturoes/assar.py`: a malha (couro, placas, pedras e rebites num
## desenho só), o atlas do relevo e o que é comum a todos (ambiente de reflexo, grão do couro e riscos do
## metal). Guarda em memória os últimos usados.
##
## O celular lê `data/modelagem/cinturoes`; o computador prefere `pc/cinturoes` (atlas de 3072 e malha seis
## vezes mais densa) quando a pasta veio. `small` pede o atlas pela metade, para quem aparece de longe.
##
## Arquivo: "CINT", tamanho do cabeçalho (u32), cabeçalho JSON e os blocos (`em`, `tam`, `cru`, `z`).

const DIR := "res://data/modelagem/cinturoes/"
const PC := "cinturoes/"
## Quantos desenhos ficam prontos na memória: a luta usa um e a tela de cinturões troca de um para outro.
const KEEP := 4

static var _designs := {}
static var _order: Array[String] = []
static var _common := {}


static func has(id: String) -> bool:
	return not id.is_empty() and FileAccess.file_exists(DIR + id + ".bin")


static func _open(id: String, rich: bool) -> Array:
	var raw := PcAssets.bytes(PC + id + ".bin") if rich else PackedByteArray()
	if raw.is_empty():
		raw = FileAccess.get_file_as_bytes(DIR + id + ".bin")
	if raw.size() < 8 or raw.slice(0, 4).get_string_from_ascii() != "CINT":
		return []
	var n := raw.decode_u32(4)
	var head: Variant = JSON.parse_string(raw.slice(8, 8 + n).get_string_from_utf8())
	return [head, raw, 8 + n] if head is Dictionary else []


static func _block(file: Array, id: String) -> PackedByteArray:
	for b: Dictionary in file[0].blocos:
		if b.n == id:
			var at := int(file[2]) + int(b.em)
			var d: PackedByteArray = (file[1] as PackedByteArray).slice(at, at + int(b.tam))
			return d.decompress(int(b.cru), FileAccess.COMPRESSION_DEFLATE) if b.z else d
	return PackedByteArray()


static func key_of(id: String, small := false) -> String:
	return id + ("|p" if small else "")


static func ready(id: String, small := false) -> bool:
	return _designs.has(key_of(id, small))


## O desenho pronto para usar: {meta, mesh, atlas}. Lê na hora; quem pode esperar usa `read` numa linha de
## trabalho e entrega o resultado a `keep`.
static func design(id: String, small := false) -> Dictionary:
	var key := key_of(id, small)
	if _designs.has(key):
		_order.erase(key)
		_order.append(key)
		return _designs[key]
	return keep(read(id, small))


## Só processador, sem tocar na placa de vídeo nem no que está guardado: pode rodar fora da linha principal.
static func read(id: String, small := false) -> Dictionary:
	var file := _open(id, not small)
	if file.is_empty():
		return {}
	var d := []
	d.resize(Mesh.ARRAY_MAX)
	d[Mesh.ARRAY_VERTEX] = _block(file, "v").to_vector3_array()
	d[Mesh.ARRAY_NORMAL] = _block(file, "n").to_vector3_array()
	d[Mesh.ARRAY_TEX_UV] = _block(file, "uv").to_vector2_array()
	d[Mesh.ARRAY_TEX_UV2] = _block(file, "u2").to_vector2_array()
	d[Mesh.ARRAY_INDEX] = _block(file, "i").to_int32_array()
	var layers: Array[Image] = []
	for i in (file[0].camadas as Array).size():
		var l := Image.new()
		if l.load_webp_from_buffer(_block(file, "c%d" % i)) != OK:
			return {}
		l.convert(Image.FORMAT_L8)
		if small:
			l.shrink_x2()
		l.generate_mipmaps()
		layers.append(l)
	return {"key": key_of(id, small), "id": id, "meta": file[0], "arrays": d, "layers": layers}


static func keep(raw: Dictionary) -> Dictionary:
	if raw.is_empty():
		return {}
	var key := String(raw.key)
	if not _designs.has(key):
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, raw.arrays)
		var t := Texture2DArray.new()
		t.create_from_images(raw.layers)
		_designs[key] = {"id": raw.id, "meta": raw.meta, "mesh": m, "atlas": t}
	_order.erase(key)
	_order.append(key)
	while _order.size() > KEEP:
		_designs.erase(_order.pop_front())
	return _designs[key]


## Solta os desenhos guardados. Um cinturão em cena segura o seu.
static func rest() -> void:
	_designs.clear()
	_order.clear()


## Ambientes de reflexo ("estudio" e "arena"), couro e riscos.
static func common(id: String) -> Texture2D:
	if _common.is_empty():
		var file := _open("comum", false)
		if file.is_empty():
			return null
		var size: Array = file[0].amb
		for e: String in ["estudio", "arena"]:
			var env := Image.create_from_data(int(size[0]), int(size[1]), true, Image.FORMAT_RGBE9995, _block(file, e))
			_common[e] = ImageTexture.create_from_image(env)
		for e: String in ["couro", "riscos"]:
			var img := Image.new()
			if img.load_webp_from_buffer(_block(file, e)) == OK:
				img.generate_mipmaps()
				_common[e] = ImageTexture.create_from_image(img)
	return _common.get(id)
