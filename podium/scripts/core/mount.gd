class_name Mount
extends RefCounted
## Montagem de cena em segundo plano: a tela de carregamento continua se mexendo enquanto a arena fica pronta.
##
## O trabalho roda em outra linha com os nós FORA da árvore; quem chamou põe a raiz na árvore quando `run` volta.
## Dentro da montagem não valem `global_transform`, `global_position` nem `look_at`, que exigem a árvore:
## use `Mount.world(no)` e `Basis.looking_at`. Um trabalho por vez, porque o cenário guarda listas estáticas.

static var progress := 0.0         # 0 a 1, para a tela de carregamento
static var tempos := {}            # ms de cada etapa da última prova montada: roteiro, elenco, cena (tools/desempenho.gd)
static var _task := -1
static var _busy := false


## Roda o trabalho em outra linha e volta quando ele termina. Chamar com await.
static func run(job: Callable) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	while _busy:
		await tree.process_frame
	_busy = true
	if DisplayServer.get_name() == "headless":
		# sem tela, a engine guarda as malhas numa lista que não aceita duas linhas ao mesmo tempo
		job.call()
		_busy = false
		return
	_task = WorkerThreadPool.add_task(job, true, "montagem")
	while _task >= 0 and not WorkerThreadPool.is_task_completed(_task):
		await tree.process_frame
	finish()


## Espera o trabalho em curso (ao sair do jogo, para não apagar o que a outra linha ainda usa).
static func finish() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	_busy = false


## Transformação no mundo, mesmo com o nó ainda fora da árvore.
static func world(n: Node3D) -> Transform3D:
	if n.is_inside_tree():
		return n.global_transform
	var t := n.transform
	var p := n.get_parent()
	while p is Node3D:
		t = (p as Node3D).transform * t
		p = p.get_parent()
	return t


## Prova inteira, do roteiro ao último atleta. Devolve o esporte montado e ainda fora da árvore.
static func event(ev: Dictionary, people: Array, hud: Hud, dif: int, sd := 0) -> Sport:
	var tree := Engine.get_main_loop() as SceneTree
	progress = 0.0
	tempos = {}
	var t0 := Time.get_ticks_msec()
	var box: Array = [null, []]
	await run(func() -> void:
		var s: Sport = (load("res://scripts/sports/%s.gd" % ev["script"]) as Script).new()
		s.dif = dif
		s.setup(ev, people, hud, sd)
		box[0] = s
		box[1] = s.specs())
	progress = 0.1
	tempos["roteiro"] = Time.get_ticks_msec() - t0
	t0 = Time.get_ticks_msec()
	var s: Sport = box[0]
	var id := Cast.start(box[1])
	# Decodifica o piso em paralelo com os corpos. A segunda etapa de
	# montagem só consulta a textura depois que esse trabalho termina.
	if DisplayServer.get_name() != "headless" and Sport.draw_anim:
		await run(Build.prepare_floor.bind(str(ev["id"])))
	var n := maxf(1.0, (box[1] as Array).size())
	while not Cast.ready(id):
		progress = 0.1 + 0.4 * minf(1.0, WorkerThreadPool.get_group_processed_element_count(id) / n)
		await tree.process_frame
	Cast.wait(id)
	progress = 0.5
	tempos["elenco"] = Time.get_ticks_msec() - t0
	t0 = Time.get_ticks_msec()
	var tick := func() -> void:
		progress = 0.5 + 0.48 * (1.0 - exp(-(Time.get_ticks_msec() - t0) / 1500.0))
	tree.process_frame.connect(tick)
	await run(s.build)
	tree.process_frame.disconnect(tick)
	tempos["cena"] = Time.get_ticks_msec() - t0
	progress = 1.0
	return s
