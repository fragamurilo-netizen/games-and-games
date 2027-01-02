extends RefCounted
## Recolhe uma tarefa do WorkerThreadPool na linha principal sem travar.
## Quem monta corpo ou textura fora da linha principal pede coisas ao servidor de vídeo e espera a resposta, que só sai
## quando a linha principal atende a fila. Parar e esperar a tarefa prendia as duas: o jogo ficava aberto para sempre
## ao fechar com um atleta ainda em montagem.

## Tarefas de `start` ainda por recolher.
static var busy: Array[int] = []
## O que cada tarefa está montando: {tarefa: {"caixa": nó sem pai}}.
static var _made := {}


static func start(work: Callable, label: String, out := {}) -> int:
	var id := WorkerThreadPool.add_task(work, true, label)
	busy.append(id)
	_made[id] = out
	return id


static func collect(id: int) -> void:
	if busy.has(id):
		busy.erase(id)
		_made.erase(id)
		settle(id)


## Recolhe o que ainda está em montagem. Chamado ao fechar o jogo (`Portraits._exit_tree`).
static func drain() -> void:
	for id: int in busy.duplicate():
		var out: Dictionary = _made.get(id, {})
		collect(id)
		# A tela que pediu já fechou, e ninguém mais vem buscar este corpo.
		if is_instance_valid(out.get("caixa")):
			(out.caixa as Node).free()


static func settle(id: int) -> void:
	while not WorkerThreadPool.is_task_completed(id):
		RenderingServer.force_sync()
		OS.delay_msec(1)
	WorkerThreadPool.wait_for_task_completion(id)
