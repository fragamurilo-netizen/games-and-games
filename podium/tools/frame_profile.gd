extends Node
## Mede a partida real, separando criação dos atletas, aquecimento e quadros.
## --tool=frame_profile --ev=tenis_m --q=2 --start=8 --frames=120 --warm=12
## --hz=120 mede a conta por quadro de quem joga a 120 quadros por segundo.
## Sem tela só mede simulação e animação, sem tempos do dispositivo.

## Ordenar só ao final e fora da janela de medição.
static func summarize(xs: Array) -> Dictionary:
	xs.sort()
	var n := xs.size()
	var sum := 0.0
	for x: float in xs:
		sum += x
	return {"media": sum / n, "p50": xs[ceili(n * 0.5) - 1], "p95": xs[ceili(n * 0.95) - 1],
		"p99": xs[ceili(n * 0.99) - 1], "max": xs[-1]}


## Recebe os tempos em milissegundos já ordenados por summarize.
static func pacing(ordered: Array, mean: float, hz: float) -> Dictionary:
	var count := ceili(ordered.size() * 0.01)
	var slow := 0.0
	for i in count:
		slow += float(ordered[-1 - i])
	var over := 0
	for x: float in ordered:
		if x > 1000.0 / hz:
			over += 1
	return {"fps_medio": 1000.0 / maxf(mean, 0.001), "fps_1pct_low": 1000.0 * count / maxf(slow, 0.001),
		"quadros_acima_do_orcamento": over, "orcamento_ms": 1000.0 / hz}


func _ready() -> void:
	var opt := {}
	for arg: String in OS.get_cmdline_user_args():
		if "=" in arg:
			opt[arg.get_slice("=", 0).trim_prefix("--")] = arg.get_slice("=", 1)
	var ev := Roster.event(str(opt.get("ev", "tenis_m")))
	var samples := clampi(int(opt.get("frames", 120)), 2, 3600)
	var hz := clampf(float(opt.get("hz", 60.0)), 24.0, 480.0)
	var warm := clampi(int(opt.get("warm", 12)), 2, 600)
	var start := clampf(float(opt.get("start", 8.0)), 0.0, 120.0)
	var draw := DisplayServer.get_name() != "headless"
	var vp := get_viewport().get_viewport_rid()
	var target := clampi(int(opt.get("meta", 0)), 0, 240) if draw else 0
	Gfx.apply(int(opt.get("q", 2)), target, int(opt.get("aa", 0)))
	if target > 0:
		add_child(Gfx.new())
	if draw:
		RenderingServer.viewport_set_measure_render_time(vp, true)
	Sport.draw_anim = true
	Cast.stub = false
	var sd := int(opt.get("sd", 420))
	seed(sd)
	var begin := Time.get_ticks_msec()
	var hud := Hud.new()
	var sport: Sport = load("res://scripts/sports/%s.gd" % ev["script"]).new()
	add_child(sport)
	if draw and Gfx.at(Gfx.ALTA):
		sport.add_child(Gfx.broadcast_grade())
	add_child(hud)
	hud.sport = sport
	hud.set_process(false)
	sport.setup(ev, Roster.make(ev, "BRA", 1), hud, int(opt.get("partida", 78)))
	Cast.wait(Cast.start(sport.specs()))
	sport.build()
	var build := Time.get_ticks_msec() - begin
	Ctl.clear()
	Ctl.bot_on = true
	var DT := 1.0 / hz
	for i in roundi(start * hz):
		Ctl.poll()
		sport.step(DT)
		hud._process(DT)
	var sim := []
	var frame := []
	var gpu := []
	var cpu := []
	var calls := []
	var primitives := []
	var mem := []
	var video := []
	var scales := []
	var last_draw := 0
	var peak := 0
	for i in warm + samples:
		if not draw:
			# a distância até a câmera é guardada por quadro do motor: sem virar o quadro ela ficaria parada
			await get_tree().process_frame
		var t0 := Time.get_ticks_usec()
		Ctl.poll()
		sport.step(DT)
		hud._process(DT)
		var cost := (Time.get_ticks_usec() - t0) * 0.001
		if draw:
			await RenderingServer.frame_post_draw
			# De um fim de desenho ao próximo, inclusive a espera entre quadros.
			var now := Time.get_ticks_usec()
			if i >= warm:
				frame.append((now - last_draw) * 0.001)
			last_draw = now
		if i < warm:
			continue
		sim.append(cost)
		peak = maxi(peak, OS.get_static_memory_usage())
		if draw:
			scales.append(Gfx.scale)
			cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(vp))
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
			calls.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			primitives.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
			video.append(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)
			mem.append(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0)
	var report := {"prova": ev["id"], "qualidade": Gfx.level, "amostras": samples, "montagem_ms": build,
		"godot": Engine.get_version_info().string, "cpu": OS.get_processor_name(),
		"metodo": RenderingServer.get_current_rendering_method(), "reconstrucao": Gfx.EDGES[Gfx.reconstruction],
		"meta": target, "semente": sd, "partida": int(opt.get("partida", 78)), "hz": hz, "aquecimento": warm, "inicio_s": start,
		"dispositivo": RenderingServer.get_video_adapter_name() if draw else "sem tela", "tamanho": str(get_viewport().size),
		"memoria_godot_MiB": peak / 1048576.0, "simulacao_ms": sim}
	if draw:
		report.merge({"quadro_ms": frame, "escala": scales, "render_cpu_ms": cpu, "render_gpu_ms": gpu, "chamadas": calls,
			"vsync": DisplayServer.window_get_vsync_mode(), "api": RenderingServer.get_current_rendering_driver_name(),
			"primitivas": primitives, "texturas_MiB": mem, "video_MiB": video})
	for key: String in report.keys():
		if report[key] is Array:
			report[key] = summarize(report[key])
	if draw:
		report.merge(pacing(frame, report.quadro_ms.media, target if target > 0 else hz))
	print("MEDIDA ", JSON.stringify(report))
	Ctl.bot_on = false
	# A última apresentação ainda usa texturas da arena. Solte a cena
	# fora da janela cronometrada, antes de encerrar o dispositivo.
	if draw:
		RenderingServer.viewport_set_measure_render_time(vp, false)
	hud.queue_free()
	sport.queue_free()
	Sfx.cala()
	for i in 12:
		await get_tree().process_frame
	get_tree().quit()
