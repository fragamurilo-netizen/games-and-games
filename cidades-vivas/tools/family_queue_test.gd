extends Node
## Compara um prédio montado de uma vez com o mesmo prédio em pequenos lotes.
## godot --headless --path . -- --tool=family_queue_test

var npcs := NpcManager.new()
var _fails := 0


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FALHA: ", msg)


func _run() -> void:
	var cv := CostaVerde.new()
	var direct := RegionSim.new()
	var sliced := RegionSim.new()
	if cv.data.load_all():
		direct.setup_region(self, cv, cv)
		sliced.setup_region(self, cv, cv)
		_compare(cv.data, direct, sliced)
	else:
		_check(false, "dados do mapa indisponíveis")
	direct.free()
	sliced.free()
	npcs.free()
	cv.free()
	print("FILA DE FAMÍLIAS: ", "ok" if _fails == 0 else "%d falhas" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)


func _compare(data: WorldData, direct: RegionSim, sliced: RegionSim) -> void:
	var b: Dictionary = {}
	for i in data._pred_n:
		var row := data.building(i)
		if direct.kinds[int(row["kind"])] == "torre" and int(row["floors"]) >= 8:
			b = row
			break
	if b.is_empty():
		_check(false, "nenhuma torre com oito andares no mapa")
		return
	var cell := CostaVerde.cell_of(Vector3(b["x"], 0, b["z"]))
	var bid := int(b["id"])
	for reg: RegionSim in [direct, sliced]:
		reg._active_cells[cell] = true
		reg._homes[cell] = [bid]
		var job := RegionSim.BuildingJob.new()
		job.cell = cell
		job.building = b
		job.kind = "torre"
		job.active = true
		reg._jobs.append(job)
	direct._job(direct._jobs.pop_back())
	var n := 0
	var saw_partial := false
	var saw_awake := false
	while not sliced._jobs.is_empty() and n < 10000:
		sliced._drain(120.0)
		n += 1
		if sliced._jobs.is_empty():
			break
		var job := sliced._jobs[-1]
		if job.batch and job.batch.index > 0:
			_check(sliced.by_id.is_empty() and sliced.by_building.is_empty(), "família parcial já publicada")
			if not saw_partial:
				# Simula o cancelamento e a entrada da mesma torre de volta na fila.
				sliced._jobs.clear()
				job.batch = null
				sliced._jobs.append(job)
				saw_partial = true
		if job.awake > 0:
			saw_awake = true
	_check(saw_partial and saw_awake, "não houve pausa nos dois estágios")
	_check(sliced._jobs.is_empty(), "fila não terminou")
	_check(direct.people.size() == sliced.people.size() and sliced.people.size() == sliced.by_id.size(), "total de moradores")
	_check(direct.by_building == sliced.by_building, "identificadores por prédio")
	_check(direct._body_nicks == sliced._body_nicks, "apelidos reservados")
	_check(direct.rng.state == sliced.rng.state, "estado do sorteio da região")
	for p: Person in direct.people:
		var q: Person = sliced.by_id.get(p.id)
		_check(q != null and _identity(p) == _identity(q), "morador %d divergente" % p.id)
	var home := Vector3(b["x"], 0, b["z"])
	var far := home + Vector3(WorldData.CELL * 6.0, 0.0, 0.0)
	sliced.traffic_cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/traffic/fluxo.json"))
	sliced.prime(far, 0.0)
	_check(sliced.by_id.is_empty() and sliced.by_building.is_empty() and sliced.people.is_empty(), "morador órfão ao descarregar")
	sliced.prime(home, 0.1)
	_check(sliced.people.size() == direct.people.size(), "morador ausente ou duplicado após voltar")
	for p: Person in direct.people:
		var q := sliced.person(p.id)
		_check(q != null and _identity(p) == _identity(q), "outra pessoa no retorno ao prédio %d" % bid)
	if not sliced.people.is_empty():
		var remembered: Person = sliced.people.front()
		sliced.mark(remembered)
		sliced.prime(far, 0.0)
		_check(sliced.people.is_empty(), "morador distante ainda ativo")
		sliced.prime(home, 0.1)
		_check(sliced.person(remembered.id) == remembered, "morador marcado não persistiu")
	# Cruza a divisa e volta antes do fim da tarefa. Depois atravessa novamente e
	# confirma que motoristas e pedestres passaram para a mesma rede.
	var neighbor := cell + Vector2i.RIGHT
	sliced._update_graph(neighbor, true)
	_check(sliced._road_job != null, "nova região sem preparação em segundo plano")
	sliced._update_graph(cell, false)
	_check(sliced._graph_center == cell and not sliced._road_job, "grafo atrasado sobrepôs o atual")
	sliced._update_graph(neighbor, true)
	sliced._update_graph(neighbor, false)
	_check(sliced._graph_center == neighbor and sliced.lanes.graph == sliced.graph, "rede e faixas fora de sincronia")
	print("%d moradores em %d lotes, cancelamento, retorno, persistência e troca de região" % [direct.people.size(), n])


func _identity(p: Person) -> Array:
	return [p.first, p.last, p.nick, p.age, p.sex, p.home_unit, p.money, p.looks, p.traits,
		p.get_meta("familia"), p.job, p.get_meta("trabalho", {}), p.pos, p.state, p.act_until]
