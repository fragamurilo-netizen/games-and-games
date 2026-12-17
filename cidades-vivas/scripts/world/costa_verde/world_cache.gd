class_name WorldCache
extends RefCounted
## Cache descartável de arrays, nunca de scripts, recursos, nós ou estado de partida.
## Um caminho estável por célula: uma revisão nova substitui a antiga quando voltar a usá-la.
## A assinatura inclui os geradores e os dados. Suba VERSION ao mudar o formato ou se mudar
## o gerador numa exportação sem fontes. Falta de espaço, versão antiga ou gravação
## interrompida são só faltas de cache; a fonte da verdade continua sendo WorldData.

const DIR := "user://cache/costa_verde"
const VERSION := 1
const MAX_BYTES := 64 * 1024 * 1024  # limite de leitura de uma entrada, não de tamanho do mundo
const DIGEST_BYTES := 32
const GENERATORS := ["world_cache", "wilds", "world_data", "world_cell", "wild_builder",
	"vegetation", "geo_buf", "costa_verde"]

var directory := ""
var signature := PackedByteArray()


func setup(path: String) -> void:
	if path.is_empty() or DirAccess.make_dir_recursive_absolute(path) != OK:
		return
	var parts := PackedStringArray([str(VERSION), Engine.get_version_info()["string"],
		ProjectSettings.get_setting("application/config/version", "")])
	for file in ["mundo.json", "campo.json", "vias.dat", "relevo.dat", "predios.dat", "vegetacao.json"]:
		var file_path: String = "res://data/world/" + file
		parts.append(FileAccess.get_sha256(file_path) if FileAccess.file_exists(file_path) else "-")
	for script in GENERATORS:
		var src := "res://scripts/world/costa_verde/%s.gd" % script
		if FileAccess.file_exists(src):
			parts.append(FileAccess.get_sha256(src))
		elif FileAccess.file_exists(src + "c"):
			parts.append(FileAccess.get_sha256(src + "c"))
	directory = path
	signature = ":".join(parts).sha256_buffer()


func cell_signature(pa: Terrain) -> PackedByteArray:
	if directory.is_empty():
		return PackedByteArray()
	# A fatia urbana é opcional nas ferramentas. A mesma coordenada pode ter outra emenda.
	var seam := [pa.limits, pa._heights] if pa else []
	return _digest(signature, var_to_bytes([seam, DB.street, DB.objects]))


static func _digest(tag: PackedByteArray, payload: PackedByteArray) -> PackedByteArray:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(tag)
	ctx.update(payload)
	return ctx.finish()


func read_entry(key: String, tag: PackedByteArray) -> Dictionary:
	if directory.is_empty():
		return {}
	var f := FileAccess.open(directory.path_join(key + ".bin"), FileAccess.READ)
	if not f or f.get_length() <= 4 + DIGEST_BYTES or f.get_length() > MAX_BYTES:
		return {}
	var n := f.get_32()
	if n <= 0 or n > MAX_BYTES:
		return {}
	var check := f.get_buffer(DIGEST_BYTES)
	var packed := f.get_buffer(f.get_length() - f.get_position())
	if packed.is_empty() or check != _digest(tag + var_to_bytes([key, n]), packed):
		return {}
	var raw := packed.decompress(n, FileAccess.COMPRESSION_FASTLZ)
	if raw.size() != n or not raw.has_encoded_var(0, false):
		return {}
	var entry: Variant = bytes_to_var(raw)
	return entry if entry is Dictionary else {}


func write_entry(key: String, tag: PackedByteArray, entry: Dictionary) -> void:
	if directory.is_empty():
		return
	var raw := var_to_bytes(entry)
	if raw.size() > MAX_BYTES:
		return
	var packed := raw.compress(FileAccess.COMPRESSION_FASTLZ)
	if packed.is_empty() or packed.size() + DIGEST_BYTES + 4 > MAX_BYTES:
		return
	var dest := directory.path_join(key + ".bin")
	var tmp := "%s.%d.%d.tmp" % [dest, OS.get_process_id(), OS.get_thread_caller_id()]
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if not f:
		return
	f.store_32(raw.size())
	f.store_buffer(_digest(tag + var_to_bytes([key, raw.size()]), packed))
	f.store_buffer(packed)
	f.flush()
	var ok := f.get_error() == OK and f.get_length() == 4 + DIGEST_BYTES + packed.size()
	f.close()
	if not ok or DirAccess.rename_absolute(tmp, dest) != OK:
		DirAccess.remove_absolute(tmp)
