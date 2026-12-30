extends SceneTree
## godot --headless -s res://tools/career_archive_probe.gd
## Compara a fotografia inteira e tenta carregar blocos incompletos.
## Não toca em arquivos do jogador.
const GM := preload("res://scripts/autoload/game_manager.gd")
const Archive := GameWorld.Archive
var failures := 0


func _check(ok: bool, description: String) -> void:
	if not ok:
		push_error(description)
		failures += 1


func _initialize() -> void:
	var bytes := FileAccess.get_file_as_bytes("res://tests/saves/4.3.0-empresario-26sem.json.gz")
	var source: Dictionary = JSON.parse_string(bytes.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP).get_string_from_utf8())
	var w := GameWorld.from_dict(source)
	# A amostra curta termina com no máximo três lutas por ficha.
	# Repete os registros para exercitar os dois formatos no mesmo mundo.
	for athlete: Fighter in w.fighters.values():
		if athlete.history.size() > 1:
			var original := athlete.history.duplicate(true)
			for i in 7:
				athlete.history.append_array(original.duplicate(true))
	var state := w.rng.state
	var plain := w.to_dict(false)
	var expected := JSON.stringify(plain)
	var packed := w.to_dict()
	if not packed.has(Archive.KEY):
		push_error("A amostra precisa conter históricos agrupados.")
		quit(1)
		return
	var file := GM.encode({}, packed)
	var old := GM.encode({}, plain)
	var expanded := GM.decode(file)
	_check(JSON.stringify(expanded.get("data")) == JSON.stringify(GM.decode(old).get("data")), "Formato interno difere do intercâmbio")
	_check(JSON.stringify(Archive.expand(JSON.parse_string(JSON.stringify(packed))).fighters) == JSON.stringify(expanded.data.fighters), "Expansão instável")
	_check(packed.has(Archive.KEY), "Expandir alterou a entrada")
	_check(JSON.stringify(w.to_dict(false)) == expected and w.rng.state == state, "Alterou a carreira ativa")
	var round_trip := GameWorld.from_dict(JSON.parse_string(JSON.stringify(packed)))
	var comparison := GameWorld.from_dict(JSON.parse_string(expected))
	var count := 0
	for f: Fighter in comparison.fighters.values():
		count += f.history.size()
		_check(JSON.stringify(f.history) == JSON.stringify(round_trip.fighter(f.id).history), "Histórico %d" % f.id)
	var tampered := packed.duplicate()
	tampered[Archive.KEY] = packed[Archive.KEY].duplicate()
	tampered[Archive.KEY][1] += "x"
	_check(GM.decode(GM.encode({}, tampered)).is_empty(), "Aceitou dados alterados")
	tampered[Archive.KEY][0] = Archive.LIMIT + 1
	_check(Archive.expand(tampered).is_empty(), "Aceitou expansão acima do limite")
	var missing := packed.duplicate()
	missing.fighters = packed.fighters.filter(func(fd: Dictionary) -> bool: return fd.has("hist"))
	_check(Archive.expand(missing).is_empty(), "Permitiu perder a ficha de um histórico agrupado")
	var too_large := ("{}\nNDL2 %d\n" % (GM.MAX_RAW_BYTES + 1)).to_utf8_buffer()
	_check(GM.decode(too_large).is_empty(), "Aceitou cabeçalho excessivo")
	print("HISTÓRICO · %d atletas · %d registros · NDL1 %d bytes · NDL2 %d bytes · %d falhas" % [w.fighters.size(), count, old.size(), file.size(), failures])
	quit(1 if failures else 0)
