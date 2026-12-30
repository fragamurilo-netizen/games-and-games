extends RefCounted
## Reúne os históricos por id em um único bloco JSON. Nomes, cards, métodos
## e estatísticas se repetem entre fichas e entre os dois lados da luta.
## Só os dicionários da fotografia do save são alterados, nunca o elenco.
const LIMIT := 32 * 1024 * 1024
const KEY := "history_v1"


static func pack(snapshot: Dictionary) -> void:
	var rows := {}
	for fd: Dictionary in snapshot.fighters:
		if fd.hist.size() >= 4:
			rows[str(int(fd.id))] = fd.hist
	if rows.is_empty():
		return
	var raw := JSON.stringify(rows, "", false).to_utf8_buffer()
	if raw.size() > LIMIT:
		return
	var compressed := raw.compress(FileAccess.COMPRESSION_ZSTD)
	if compressed.is_empty():
		return
	var text := Marshalls.raw_to_base64(compressed)
	if text.length() + 96 >= raw.size():
		return
	snapshot[KEY] = [raw.size(), text, text.sha256_text()]
	for fd: Dictionary in snapshot.fighters:
		if rows.has(str(int(fd.id))):
			fd.erase("hist")


## Valida tudo antes de restituir as listas. Uma importação interrompida
## ou um id trocado não pode substituir o slot por fichas sem histórico.
static func expand(snapshot: Dictionary) -> Dictionary:
	if not snapshot.has(KEY):
		return snapshot
	var block: Variant = snapshot[KEY]
	if not block is Array or block.size() != 3 or not block[1] is String:
		return {}
	if not (block[0] is int or block[0] is float) or not snapshot.get("fighters") is Array:
		return {}
	var size := int(block[0])
	var text: String = block[1]
	if size <= 0 or size > LIMIT or text.length() >= size or text.sha256_text() != block[2]:
		return {}
	var raw := Marshalls.base64_to_raw(text).decompress(size, FileAccess.COMPRESSION_ZSTD)
	if raw.size() != size:
		return {}
	var rows: Variant = JSON.parse_string(raw.get_string_from_utf8())
	if not rows is Dictionary or rows.is_empty():
		return {}
	var fighters: Array = []
	for entry in snapshot.fighters:
		if not entry is Dictionary or not (entry.get("id") is int or entry.get("id") is float):
			return {}
		var fd: Dictionary = entry
		if not fd.has("hist"):
			var key := str(int(fd.id))
			if not rows.get(key) is Array or rows[key].size() < 4:
				return {}
			fd = fd.duplicate()
			fd.hist = rows[key]
			rows.erase(key)
		if not fd.hist is Array:
			return {}
		for event in fd.hist:
			if not (event is Array or event is Dictionary):
				return {}
		fighters.append(fd)
	if not rows.is_empty():
		return {}
	var expanded := snapshot.duplicate()
	expanded.erase(KEY)
	expanded.fighters = fighters
	return expanded
