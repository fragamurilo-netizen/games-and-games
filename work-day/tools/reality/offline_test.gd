extends Node

func _ready() -> void:
	var server := preload("res://scripts/reality/talk/offline.gd").new()
	var llm := preload("res://scripts/reality/talk/llm.gd").new()
	add_child(server)
	add_child(llm)
	server.changed.connect(func(t: String) -> void: print(t))
	if not server.launch():
		get_tree().quit(1)
		return
	var started := Time.get_ticks_msec()
	while server.pid > 0 and not server.online: await get_tree().process_frame
	if not server.online:
		get_tree().quit(2)
		return
	print("modelo pronto em ms ", Time.get_ticks_msec() - started)
	llm.configure(true, server.endpoint + "/v1/chat/completions", "vigiados")
	llm.token = server.token
	var base := "Hoje na casa, as escolhas na disputa mudam o clima entre os participantes."
	var result := []
	llm.refine("chamada_tv", {"cenas": "Lia venceu a prova de memória. Beto e Ana discutiram na cozinha."}, base, func(t: String) -> void: result.append(t))
	while result.is_empty(): await get_tree().process_frame
	print("chamada ", result[0], " em ms ", Time.get_ticks_msec() - started)
	server.stop()
	await get_tree().create_timer(0.5).timeout
	var ok: bool = server.pid == -1 and result[0] != base and llm.cache.size() == 1
	print("encerrado e geração verificada ", ok)
	get_tree().quit(0 if ok else 3)
