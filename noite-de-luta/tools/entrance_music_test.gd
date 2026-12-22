extends SceneTree
## Música de entrada: chaves do elenco real, reserva por gênero e escolha do jogador.
## godot --headless --path . --script res://tools/entrance_music_test.gd [-- --lista]

var _bad := 0


func _ok(cond: bool, what: String) -> void:
	if not cond:
		_bad += 1
		printerr("FALHOU: ", what)


func _initialize() -> void:
	await process_frame
	var all: Dictionary = EntranceMusic._data()["atletas"]
	var seen := {}
	var total := 0
	var with := 0
	var miss: Array[String] = []
	var world: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/mundo_real.json"))
	for div: String in world["categorias"]:
		for a: Dictionary in world["categorias"][div]:
			total += 1
			var key := EntranceMusic.key_of("%s %s" % [a["nome"], a["sobrenome"]])
			if all.has(key):
				with += 1
				seen[key] = true
	for key: String in all:
		if not seen.has(key):
			miss.append(key)
	print("elenco real com música registrada: %d de %d" % [with, total])
	if "--lista" in OS.get_cmdline_user_args():
		print("sem dono no elenco: ", ", ".join(miss))
	_ok(with > 200, "poucos atletas com música")
	for key: String in all:
		var it: Array = all[key]
		_ok(it.size() == 4 and String(it[0]) != "" and String(it[1]) != "", "linha " + key)
	var w := GameWorld.new()
	w.rng.seed = 5
	for nat: String in ["BRA", "USA", "RUS", "MEX", "NGA", "JPN", "GBR", "GEO"]:
		for i in 6:
			var f := FighterGenerator.make(w, "M70", 60.0, 26, false, nat)
			var n := Signature.night(f)
			_ok(String(n["song"]) != "" and String(n["artist"]) != "", "sem música " + String(n["genre"]))
			_ok(EntranceMusic._data()["generos"].has(n["genre"]), "gênero sem repertório: " + String(n["genre"]))
			_ok(Signature.night(f) == n, "a música muda sozinha")
	var me := FighterGenerator.make(w, "M70", 60.0, 26, false, "BRA")
	var before: Dictionary = Signature.night(me)["music"]
	EntranceMusic.choose(me, ["Teste", "Banda", 1, 100])
	_ok(String(Signature.night(me)["song"]) == "Teste" and EntranceMusic.chosen(me), "a escolha não vale")
	EntranceMusic.choose(me, [])
	_ok(Signature.night(me)["music"] == before, "não voltou à original")
	_ok(EntranceMusic._decode(PackedByteArray([1, 2, 3, 4, 5])) == null, "aceitou lixo como MP3")
	_ok(EntranceMusic.import_file(me, "res://project.godot") != "", "importou arquivo que não é MP3")
	print("entrada: %s" % ("ok" if _bad == 0 else "%d falhas" % _bad))
	quit(mini(_bad, 1))
