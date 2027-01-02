extends RefCounted
## Só o observador escreve aqui, depois do último lance. Arquivo opcional
## dentro de Bout.result, sem mudar a interpretação de 'hl' dos saves antigos.
## A fita comum continua disponível mesmo se faltar um bloco de análise.
const VERSION := 1
const MAX_BYTES := 12 * 1024 * 1024
const FIELDS := ["id", "first", "last", "nickname", "family_first", "sex", "nation",
	"eth", "face_seed", "look", "look0", "height_cm", "reach_cm", "natural_kg",
	"southpaw", "division", "base", "base2", "attrs", "team_id", "traits", "record"]


static func _pack(value: Array) -> Array:
	var bytes := var_to_bytes(value)
	if bytes.size() > MAX_BYTES:
		return []
	return [VERSION, bytes.size(), Marshalls.raw_to_base64(bytes.compress(FileAccess.COMPRESSION_ZSTD))]


static func unpack(block: Variant) -> Array:
	if not block is Array or block.size() != 3 or int(block[0]) != VERSION or not block[2] is String:
		return []
	var length := int(block[1])
	if length < 1 or length > MAX_BYTES or block[2].length() > 2 * MAX_BYTES:
		return []
	var bytes := Marshalls.base64_to_raw(block[2]).decompress(length, FileAccess.COMPRESSION_ZSTD)
	if bytes.size() != length:
		return []
	# bytes_to_var nunca instancia objetos a partir do arquivo.
	var value: Variant = bytes_to_var(bytes)
	return value if value is Array else []


static func capture(w: GameWorld, bout: Bout, e: FightEngine) -> void:
	if e == null or bout.reel.is_empty():
		return
	var pair := []
	for f: Fighter in e.f:
		var row := {"age": w.age_of(f), "generator": VisualIdentity.VERSION,
			"model": RealPhotos.model_look(f, w), "kit": Wardrobe.fight_kit(w, f)}
		for k: String in FIELDS:
			row[k] = f.get(k)
		# A guarda, os golpes e a entrada da Oficina valem na reprise como valeram na noite.
		var own := Workshop.card_of(f)
		if not own.is_empty():
			row["oficina"] = own
		pair.append(row)
	bout.result["cast"] = _pack(pair)
	if e.narrate and not e.beats.is_empty():
		# Só lutas assistidas pagam pelo diagnóstico completo. Cada lance tem
		# a posição e os sinais da dupla. A busca não roda o motor de novo.
		var block := _pack(e.beats)
		if not block.is_empty():
			bout.result["watched"] = true
			bout.result["tape"] = block


static func fighters(w: GameWorld, bout: Bout) -> Array[Fighter]:
	var pair: Array[Fighter] = [w.fighter(bout.a), w.fighter(bout.b)]
	var rows := unpack(bout.result.get("cast"))
	if rows.size() != 2:
		return pair
	for side in 2:
		var row: Dictionary = rows[side]
		if int(row.get("id", -1)) != pair[side].id:
			continue
		var f := Fighter.new()
		for k: String in FIELDS:
			if row.has(k):
				f.set(k, row[k])
		f.birth_year = w.year() - int(row.age)
		f.birth_month = w.month()
		if row.get("oficina") is Dictionary:
			Workshop.set_card(f, Workshop.clean_parts(row.oficina))
		f.replay_look = row.model
		f.replay_kit = row.kit
		pair[side] = f
	return pair


## Últimos movimentos do mesmo round para entrar no trecho com base, distância
## e posição de chão. Um recorte é sempre uma cópia e não inclui o lance seguinte.
static func clip(beats: Array, end: int) -> Array:
	if end < 0 or end >= beats.size():
		return []
	var start := end
	while start > 0 and start > end - 5 and beats[start-1].r == beats[end].r and beats[start-1].type != "round":
		if float(beats[end].t) - float(beats[start-1].t) > 12.0:
			break
		start -= 1
	return beats.slice(start, end + 1, 1, true)
