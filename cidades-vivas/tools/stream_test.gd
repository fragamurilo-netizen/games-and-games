extends Node
## godot --headless --path . -- --tool=stream_test
## Cronometra preparação real, não FPS. Valida os resultados sem limites de tempo frágeis.
## O cache é temporário e não lê nem apaga células de uma partida.

const ORIGIN := Vector3(600, 0, -900)
const FAR := Vector3(-12000, 0, -20000)
var _errors := 0


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if not ok:
		_errors += 1
		push_error(msg)


func _run() -> void:
	var path := "user://teste_stream_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var c := CostaVerde.new()
	add_child(c)
	c.set_process(false)
	var t := Time.get_ticks_usec()
	if not c.setup(null, null, path):
		get_tree().quit(1)
		return
	print("MAPA %.1f ms, índice %.1f ms" % [_ms(t), c.data.wilds.ms_index])
	_check(not c.data.wilds.cache_hit, "o teste começou com cache prévio")
	_check_horizon(c)
	var reopened := WorldData.new()
	_check(reopened.load_all(path), "reabertura do mapa")
	_check(reopened.wilds.cache_hit, "o índice não foi reaproveitado")
	_check(var_to_bytes(reopened.wilds.snapshot()) == var_to_bytes(c.data.wilds.snapshot()), "índice rural mudou na releitura")
	var ref: WeakRef = weakref(reopened)
	reopened = null
	_check(ref.get_ref() == null, "o índice reteve o mapa anterior")
	var signatures := {}
	for p: Vector3 in [ORIGIN, FAR, ORIGIN, FAR]:
		for k in c.cells.keys():
			c._free_cell(k)
		await get_tree().process_frame
		var before: int = c.stats["hits"]
		t = Time.get_ticks_usec()
		c.preload_around(p)
		var elapsed := _ms(t)
		var sig := _fingerprint(c)
		print("CÉLULAS %s %.1f ms · %d · %s" % [p, elapsed, c.cells.size(), sig])
		_check(c.cells.size() == 9, "faltou célula na pré-carga")
		var second := signatures.has(p)
		_check(int(c.stats["hits"]) - before == (9 if second else 0), "uso incorreto de cache")
		_check(not second or signatures[p] == sig, "mudaram malhas, luzes ou colisões")
		signatures[p] = sig
		_check_lights(c, p)
	await _settle(c)
	var windows: int = c.stats["windows"]
	t = Time.get_ticks_usec()
	for i in 5000:
		c._process(1.0 / 60)
	print("JANELA 5000 chamadas %.2f ms" % _ms(t))
	_check(c.stats["windows"] == windows, "janela refeita sem mudança")
	_check_cache(c)
	# Foco mudou com trabalhadores ainda executando; teletransporte exige o chão na hora.
	c.focus = ORIGIN
	c._process(0.016)
	_check(c._tasks.has(CostaVerde.cell_of(ORIGIN)), "o centro não foi priorizado")
	c.preload_around(ORIGIN, 0)
	_check(c.cells.has(CostaVerde.cell_of(ORIGIN)), "pré-carga não esperou o pedido em voo")
	c.focus = FAR
	await _settle(c)
	for k: Vector2i in c.cells:
		_check(CostaVerde._keep(k, CostaVerde.cell_of(FAR)), "célula antiga ficou fora da janela")
	print("ESTATÍSTICAS ", c.stats)
	c.free()
	for file in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(path)
	print("RESULTADO: %d erros" % _errors)
	get_tree().quit(1 if _errors else 0)


func _settle(c: CostaVerde) -> void:
	var start := Time.get_ticks_msec()
	while c._dirty or c._missing() or not c._tasks.is_empty():
		var before: int = c.stats["cells"]
		c._process(0.016)
		_check(int(c.stats["cells"]) - before <= 1, "mais de uma montagem assíncrona no quadro")
		_check(c._tasks.size() <= CostaVerde.MAX_TASKS, "excesso de tarefas")
		if Time.get_ticks_msec() - start > 60000:
			_check(false, "janela pendente após um minuto")
			break
		await get_tree().process_frame
	_check(c.cells.size() == 25, "janela não tem 5 × 5 células")


func _check_cache(c: CostaVerde) -> void:
	var k := CostaVerde.cell_of(FAR)
	var key := "%d_%d" % [k.x, k.y]
	var cache := c.data.cache
	var expected := WorldCell.build(c.data, c.veg, k.x, k.y)
	var original := expected.snapshot(c._multimesh_buffers(expected))
	_check(var_to_bytes(original) == var_to_bytes(cache.read_entry(key, c._signature)), "buffers do disco diferem da geração")
	_check(cache.read_entry(key, "outra".sha256_buffer()).is_empty(), "assinatura obsoleta aceita")
	var f := FileAccess.open(cache.directory.path_join(key + ".bin"), FileAccess.WRITE)
	f.store_32(1)
	f.close()
	_check(cache.read_entry(key, c._signature).is_empty(), "arquivo truncado aceito")
	var hits: int = c.stats["hits"]
	c._free_cell(k)
	c.preload_around(FAR, 0)
	_check(c.stats["hits"] == hits and c.cells.has(k), "falha ao regenerar célula")
	_check(var_to_bytes(original) == var_to_bytes(cache.read_entry(key, c._signature)), "arquivo não foi recuperado")


func _check_lights(c: CostaVerde, p: Vector3) -> void:
	var all := []
	for cell: CostaVerde.Cell in c.cells.values():
		for lamp: Vector3 in cell.lights:
			if Vector2(lamp.x - p.x, lamp.z - p.z).length_squared() < 120.0 * 120.0:
				all.append(lamp)
	_check(c.lights_near(p, 120.0) == all, "o recorte dos postes removeu luzes próximas")


func _check_horizon(c: CostaVerde) -> void:
	# Compara com a grade contínua original, inclusive a última faixa de largura irregular.
	var d := c.data
	var step := CostaVerde.FAR_STEP
	var count := 0
	var line := PackedFloat32Array()
	var cols := (d.w - 1) / step + 1
	line.resize(cols)
	for j in (d.h - 1) / step + 1:
		var next := PackedFloat32Array()
		next.resize(cols)
		for i in cols:
			next[i] = d._hpx(i * step, j * step) - 0.6
			if j and i and maxf(maxf(line[i - 1], line[i]), maxf(next[i - 1], next[i])) >= d.sea_level - 6.0:
				count += 2
		line = next
	var tri := 0
	var nearby := 0
	var area := Rect2(ORIGIN.x - 400, ORIGIN.z - 400, 800, 800)
	for block: MeshInstance3D in c.far.get_children():
		var n := (block.mesh as ArrayMesh).surface_get_array_index_len(0) / 3
		tri += n
		var box := block.mesh.get_aabb()
		if Rect2(box.position.x, box.position.z, box.size.x, box.size.z).intersects(area):
			nearby += n
	print("HORIZONTE %d triângulos, %d nos blocos que tocam 800 × 800 m" % [tri, nearby])
	_check(count == tri and nearby > 0 and nearby < tri, "recorte do horizonte alterou a grade")


func _ms(start: int) -> float:
	return (Time.get_ticks_usec() - start) / 1000.0


func _fingerprint(c: CostaVerde) -> int:
	var values := []
	var keys := c.cells.keys()
	keys.sort()
	for k: Vector2i in keys:
		var cell: CostaVerde.Cell = c.cells[k]
		values.append([k, cell.lights])
		for child in cell.root.get_children():
			if child is MultiMeshInstance3D:
				values.append(child.multimesh.buffer)
			elif child is MeshInstance3D:
				for i in child.mesh.get_surface_count():
					values.append(child.mesh.surface_get_arrays(i))
			elif child is StaticBody3D:
				for id in child.get_shape_owners():
					var s: Shape3D = child.shape_owner_get_shape(id, 0)
					values.append(child.shape_owner_get_transform(id))
					if s is ConcavePolygonShape3D:
						values.append(s.get_faces())
					elif s is BoxShape3D:
						values.append(s.size)
					elif s is CylinderShape3D:
						values.append([s.radius, s.height])
	return hash(var_to_bytes(values))
