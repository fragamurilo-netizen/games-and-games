extends Node
## Sai do jogo no pior momento, com tarefas de fundo na fila. Se o processo não terminar sozinho, travou:
##   bash tools/reality/nuvem.sh sair cego 20 sair_test          (código 0 = fechou; 124 = travou)
## --cru=1 sai direto pelo motor, para mostrar o defeito que `leave.gd` contorna. --jogo=1 fecha no X no meio da temporada. --fila=N muda o tamanho da fila.
const Leave = preload("res://scripts/reality/leave.gd")


var ids: Array[int] = []


func _exit_tree() -> void:
	if not "--cru=1" in OS.get_cmdline_user_args():
		for id: int in ids:
			WorkerThreadPool.wait_for_task_completion(id)


func _ready() -> void:
	var n := 24
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fila="):
			n = int(a.get_slice("=", 1))
	await get_tree().process_frame
	if "--jogo=1" in OS.get_cmdline_user_args():
		# o X da janela no meio da temporada, com os corpos ainda sendo montados
		var g: Node = load("res://scripts/reality/game.gd").new()
		add_child(g)
		g.begin({"modo": "espectador", "seed": 5, "regras": {"participantes": 20, "dias": 60}, "jogador": -1})
		for i in 8:
			await get_tree().process_frame
		get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
		return
	for i in n:
		ids.append(WorkerThreadPool.add_task(func() -> void: OS.delay_msec(60 + i * 7), false, "ocupada"))
	print("saindo com ", n, " tarefas na fila")
	if "--cru=1" in OS.get_cmdline_user_args():
		get_tree().quit()
	else:
		Leave.close(get_tree())
