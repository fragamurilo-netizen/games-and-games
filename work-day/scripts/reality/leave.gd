extends RefCounted
## Fecha o jogo sem travar. O motor (4.7.2) fica preso para sempre ao sair se ainda houver tarefa de baixa prioridade
## na fila: a linha de execução que acordou cedo demais não é chamada de novo. Corpo, som e efeito visual usam essa
## fila, então aqui tudo para, a fila esvazia e só então o programa fecha.


static func close(tree: SceneTree, code := 0) -> void:
	tree.root.propagate_call("set_process", [false])
	tree.root.propagate_call("set_physics_process", [false])
	RenderingServer.render_loop_enabled = false       # quadro novo pede efeito novo, e ele entraria na fila
	for i in 3:
		await tree.process_frame
	# a fila é por ordem de chegada: quando estas terminarem, nada mais está esperando antes delas
	var ids: Array[int] = []
	for i in maxi(8, OS.get_processor_count() * 2):
		ids.append(WorkerThreadPool.add_task(func() -> void: pass, false, "saída"))
	for id: int in ids:
		WorkerThreadPool.wait_for_task_completion(id)
	tree.quit(code)
