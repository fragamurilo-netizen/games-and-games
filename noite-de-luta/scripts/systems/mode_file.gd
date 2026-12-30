extends RefCounted
## Gravação dos modos fora da carreira (competição e arcade). Tamanho e soma detectam arquivo
## incompleto, e a troca só acontece depois de fechar o novo.
const MAGIC := 0x43504d31
const LIMIT := 33554432


static func write(path: String, data: Dictionary) -> bool:
	var bytes := var_to_bytes(data)
	var tmp := path + ".tmp"
	var fp := FileAccess.open(tmp, FileAccess.WRITE)
	if fp == null:
		return false
	fp.store_32(MAGIC)
	fp.store_32(hash(bytes))
	fp.store_buffer(bytes)
	fp.flush()
	var ok := fp.get_error() == OK and fp.get_position() == bytes.size() + 8
	fp.close()
	return ok and DirAccess.rename_absolute(tmp, path) == OK


## Vazio quando não há arquivo ou ele não confere.
static func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var fp := FileAccess.open(path, FileAccess.READ)
	if fp == null or fp.get_length() <= 8 or fp.get_length() > LIMIT or fp.get_32() != MAGIC:
		return {}
	var checksum := fp.get_32()
	var bytes := fp.get_buffer(fp.get_length() - 8)
	if hash(bytes) != checksum:
		return {}
	var data: Variant = bytes_to_var(bytes)
	return data if data is Dictionary else {}


static func erase(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
