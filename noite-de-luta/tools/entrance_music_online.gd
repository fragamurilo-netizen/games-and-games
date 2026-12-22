extends SceneTree
## Busca de verdade um trecho e uma pesquisa no Deezer (precisa de internet e de janela ou Xvfb).

func _initialize() -> void:
	await process_frame
	var song := {"id": 717604, "file": ""}
	EntranceMusic.prepare(song)
	for i in 600:
		await create_timer(0.05).timeout
		if EntranceMusic.clip(song) != null:
			break
	var s := EntranceMusic.clip(song)
	print("trecho: ", "não veio" if s == null else "%.1f s" % s.get_length())
	var got := [null]
	EntranceMusic.search("thunderstruck", func(rows: Array): got[0] = rows)
	for i in 300:
		await create_timer(0.05).timeout
		if got[0] != null:
			break
	print("pesquisa: ", (got[0] as Array).slice(0, 2) if got[0] != null else "sem resposta")
	quit(0 if s != null else 1)
