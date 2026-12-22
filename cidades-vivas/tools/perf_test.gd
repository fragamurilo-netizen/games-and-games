extends Node
## Medição de desempenho (abertura e quadros jogando). Mostra quanto cada etapa da abertura levou
## (game_root.stage_ms), quanto tempo até dar para jogar, e depois mede os quadros com o jogador
## parado e andando de carro pelo mapa gerado (teleporta em linha reta, célula a célula):
##   godot --headless --path . -- --tool=perf_test [--quadros=400] [--etapas] [--limite=50]
##     [--qualidade=baixa|media|alta|ultra] [--opcoes]
## --opcoes usa as opções salvas do jogador (qualidade, tela cheia, VSync), como no jogo de verdade;
## --qualidade troca só a qualidade gráfica. Sem nenhuma das duas, vale a do config (média).
## Com tela, ainda imprime FPS, tempo de CPU e GPU de render e chamadas de desenho.
## --etapas monta a partida em etapas (como a tela de carregamento faz).
## --scripts mede depois quanto cada arquivo de script custa por quadro andando de carro.
## --hora=8 leva a simulação até as oito antes de medir. Para comparar percursos
## com o mesmo avanço de relógio, passe --fixed-fps 60 antes do separador --.
## Sai com erro se a média passar do limite de ms (padrão 50) ou se a abertura passar de 60 s.

var g: Node
var _frames := 400
var _staged := false
var _limit := 50.0
var _hour := -1.0
var _scripts := false
## --scripts: nós com script tirados do laço do motor; o medidor chama _process e
## _physics_process à mão e soma o tempo por arquivo de script
var _prof_nodes: Array = []
var _prof_ms := {}
var _prof_frames := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--quadros="):
			_frames = int(a.substr(10))
		elif a.begins_with("--hora="):
			var value := a.trim_prefix("--hora=")
			if not value.is_valid_float() or value.to_float() < 0.0 or value.to_float() >= 24.0:
				push_error("Hora inválida. Use um número entre 0 e 24, excluindo 24.")
				get_tree().quit(2)
				return
			_hour = value.to_float()
		elif a == "--etapas":
			_staged = true
		elif a.begins_with("--limite="):
			_limit = float(a.substr(9))
		elif a == "--scripts":
			_scripts = true
		elif a == "--opcoes":
			TitleScreen.apply_options(TitleScreen.load_options())
		elif a.begins_with("--qualidade="):
			DB.config["grafico"]["qualidade"] = a.substr(12)
	_run.call_deferred()


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	g = load("res://scripts/game_root.gd").new()
	g.name = "Jogo"
	g.staged = _staged
	add_child(g)
	if not g.built:
		await g.ready_to_play
	var t_open := Time.get_ticks_msec() - t0
	# o primeiro quadro depois de montar também conta (shaders, físicas novas)
	var tf := Time.get_ticks_msec()
	await get_tree().process_frame
	var t_first := Time.get_ticks_msec() - tf
	print("ABERTURA %d ms (+ %d ms no 1º quadro)%s" % [t_open, t_first, "  [em etapas]" if _staged else ""])
	var keys: Array = g.stage_ms.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return g.stage_ms[a] > g.stage_ms[b])
	for k: String in keys:
		if float(g.stage_ms[k]) >= 20.0:
			print("  %-22s %6d ms" % [k, int(g.stage_ms[k])])
	if _staged:
		print("  maior bloco sem desenhar: %d ms" % int(g.stage_max_block_ms))
	if _hour >= 0.0:
		Clock.advance(fposmod(_hour * 60.0 - Clock.minute_of_day(), 1440.0))
		print("Início da medição às ", Clock.hhmm())
	print("  qualidade %s · %s · %d threads · %s" % [DB.cfg("grafico.qualidade", "?"), RenderingServer.get_video_adapter_name(),
		OS.get_processor_count(), DisplayServer.get_name()])
	var still: Dictionary = await _measure(_frames, Vector3.ZERO)
	if g.region:
		print("  fila de famílias: %d prédios" % (int(g.region.call("queued")) if g.region.has_method("queued") else (g.region.get("_jobs") as Array).size()))
	_report("parado", still)
	var moving := {}
	if g.costa:
		# atravessa o mapa gerado a ~70 km/h (19 m/s) a partir de onde o jogador está
		moving = await _measure(_frames, Vector3(19.0, 0, 6.0))
		_report("andando", moving)
		var after: Dictionary = await _measure(_frames, Vector3.ZERO)
		_report("parado2", after)
		_census()
		if _scripts:
			await _profile(_frames, Vector3(19.0, 0, 6.0))
	var bad := float(still["avg"]) > _limit or t_open > 60000
	if g.region:
		var lc: Array = g.region.get("lod_count") if g.region.get("lod_count") != null else [0, 0]
		print("  moradores ativos: %d (perto %d, agenda %d), custo médio %.2f ms" % [
			g.region.people.size(), lc[0], lc[1], float(g.region.get("cost_ms"))])
	print("  carros: %d montados, %d cópias" % [VehicleCache.stats["built"], VehicleCache.stats["copied"]])
	print("RESULTADO: " + ("lento" if bad else "ok"))
	get_tree().quit(1 if bad else 0)


func _measure(n: int, vel: Vector3) -> Dictionary:
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var gpu := 0.0
	var cpu := 0.0
	var calls := 0.0
	var ticks0 := Engine.get_physics_frames()
	var times: Array = []
	var last := Time.get_ticks_usec()
	for i in n:
		if vel != Vector3.ZERO and g.player:
			var p: Vector3 = g.player.global_position + vel / 60.0
			if g.costa:
				p.y = g.costa.ground_height(p.x, p.z) + 0.3
			g.player.global_position = p
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		if i >= 5:
			times.append((now - last) / 1000.0)
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp)
			calls += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		last = now
	times.sort()
	var s := 0.0
	for t: float in times:
		s += t
	var slow := 0
	for t: float in times:
		if t > 50.0:
			slow += 1
	var k := float(maxi(times.size(), 1))
	return {"avg": s / k, "p95": times[int(times.size() * 0.95)], "max": times[-1], "slow": slow, "n": times.size(),
		"gpu": gpu / k, "cpu": cpu / k, "calls": calls / k,
		"ticks": float(Engine.get_physics_frames() - ticks0) / float(maxi(n, 1)),
		"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT)}


## Onde estão os nós da cena: abre as partes grandes (até 80 filhos, quatro níveis) e lista as maiores.
func _census() -> void:
	var total := _count(g)
	var rows: Array = []
	var open: Array = [[g, 0, ""]]
	while not open.is_empty():
		var e: Array = open.pop_back()
		for c: Node in (e[0] as Node).get_children():
			var k := _count(c)
			var label := "%s/%s" % [e[2], c.name] if e[2] != "" else String(c.name)
			if k > total / 20 and c.get_child_count() <= 80 and int(e[1]) < 4:
				open.append([c, int(e[1]) + 1, label])
			else:
				rows.append([k, "%s (%d filhos)" % [label, c.get_child_count()]])
	rows.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	print("NÓS por parte do jogo (%d no total):" % total)
	for r: Array in rows.slice(0, 14):
		print("  %-56s %6d" % [r[1], r[0]])


func _count(n: Node) -> int:
	var k := 1
	for c in n.get_children():
		k += _count(c)
	return k


## Tempo por script andando: ninguém fica de fora, os nós novos entram na próxima varredura.
func _profile(n: int, vel: Vector3) -> void:
	_prof_ms.clear()
	_prof_frames = 0
	for i in n:
		if i % 20 == 0:
			_prof_scan(get_tree().root)
		if vel != Vector3.ZERO and g.player:
			var p: Vector3 = g.player.global_position + vel / 60.0
			if g.costa:
				p.y = g.costa.ground_height(p.x, p.z) + 0.3
			g.player.global_position = p
		var dt := get_process_delta_time()
		var pdt := 1.0 / float(Engine.physics_ticks_per_second)
		var ticks := clampi(roundi(dt / pdt), 1, 8)
		for entry: Array in _prof_nodes:
			if not is_instance_valid(entry[0]) or not (entry[0] as Node).is_inside_tree():
				continue
			var node: Node = entry[0]
			var key: String = entry[1]
			if entry[2]:
				var t := Time.get_ticks_usec()
				node.call("_process", dt)
				_prof_ms[key] = float(_prof_ms.get(key, 0.0)) + (Time.get_ticks_usec() - t) / 1000.0
			if entry[3] and is_instance_valid(entry[0]):
				var t := Time.get_ticks_usec()
				for k in ticks:
					node.call("_physics_process", pdt)
				_prof_ms[key + " (física)"] = float(_prof_ms.get(key + " (física)", 0.0)) + (Time.get_ticks_usec() - t) / 1000.0
		_prof_frames += 1
		await get_tree().process_frame
	for entry: Array in _prof_nodes:
		if is_instance_valid(entry[0]):
			var node: Node = entry[0]
			node.set_process(entry[2])
			node.set_physics_process(entry[3])
	var keys: Array = _prof_ms.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return _prof_ms[a] > _prof_ms[b])
	var total := 0.0
	for k: String in keys:
		total += float(_prof_ms[k])
	print("SCRIPTS andando: %.1f ms por quadro no total" % (total / maxf(_prof_frames, 1)))
	for k: String in keys.slice(0, 25):
		print("  %-48s %6.2f ms" % [k, float(_prof_ms[k]) / maxf(_prof_frames, 1)])


func _prof_scan(root: Node) -> void:
	var seen := {}
	for e: Array in _prof_nodes:
		if is_instance_valid(e[0]):
			seen[e[0]] = true
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for c in node.get_children():
			stack.append(c)
		var sc: Script = node.get_script()
		if sc == null or seen.has(node):
			continue
		var pr := node.is_processing() and node.has_method("_process")
		var ph := node.is_physics_processing() and node.has_method("_physics_process")
		if not pr and not ph:
			continue
		node.set_process(false)
		node.set_physics_process(false)
		_prof_nodes.append([node, sc.resource_path.get_file(), pr, ph])


func _report(label: String, r: Dictionary) -> void:
	print("QUADROS %-8s média %.1f ms · p95 %.1f ms · pior %.1f ms · %d de %d acima de 50 ms" % [
		label, r["avg"], r["p95"], r["max"], r["slow"], r["n"]])
	print("  %.1f passos de física por quadro · %d nós na cena" % [r["ticks"], int(r["nodes"])])
	if DisplayServer.get_name() != "headless":
		print("  render: GPU %.1f ms · CPU %.1f ms · %d chamadas de desenho por quadro" % [r["gpu"], r["cpu"], int(r["calls"])])
