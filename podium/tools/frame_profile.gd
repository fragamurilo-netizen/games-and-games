extends Node
## Mede a partida real, separando criação dos atletas, aquecimento e quadros.
## --tool=frame_profile --ev=tenis_m --q=2 --start=8 --frames=120 --warm=12
## --hz=120 mede a conta por quadro de quem joga a 120 quadros por segundo.
## Sem tela só mede simulação e animação, sem tempos do dispositivo.

func quantile(xs: Array, p: float) -> float:
	if xs.is_empty():
		return 0.0
	xs.sort()
	return xs[clampi(ceili(xs.size() * p) - 1, 0, xs.size() - 1)]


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
	Gfx.apply(int(opt.get("q", 2)), 0, int(opt.get("aa", 0)))
	if draw:
		RenderingServer.viewport_set_measure_render_time(vp, true)
	Sport.draw_anim = true
	Cast.stub = false
	seed(420)
	var begin := Time.get_ticks_msec()
	var hud := Hud.new()
	var sport: Sport = load("res://scripts/sports/%s.gd" % ev["script"]).new()
	add_child(sport)
	if draw and Gfx.at(Gfx.ALTA):
		sport.add_child(Gfx.broadcast_grade())
	add_child(hud)
	hud.sport = sport
	hud.set_process(false)
	sport.setup(ev, Roster.make(ev, "BRA", 1), hud, 78)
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
		if i < warm:
			continue
		frame.append((Time.get_ticks_usec() - t0) * 0.001)
		sim.append(cost)
		peak = maxi(peak, OS.get_static_memory_usage())
		if draw:
			cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(vp))
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
			calls.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			primitives.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
			video.append(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)
			mem.append(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0)
	var report := {"prova": ev["id"], "qualidade": Gfx.level, "amostras": samples, "montagem_ms": build,
		"dispositivo": RenderingServer.get_video_adapter_name() if draw else "sem tela", "tamanho": str(get_viewport().size),
		"memoria_godot_MiB": peak / 1048576.0, "simulacao_ms": sim}
	if draw:
		report.merge({"quadro_ms": frame, "render_cpu_ms": cpu, "render_gpu_ms": gpu, "chamadas": calls,
			"primitivas": primitives, "texturas_MiB": mem, "video_MiB": video})
	for key: String in report.keys():
		if report[key] is Array:
			var vals: Array = report[key]
			report[key] = {"p50": quantile(vals, 0.5), "p95": quantile(vals, 0.95), "max": quantile(vals, 1.0)}
	print("MEDIDA ", JSON.stringify(report))
	Ctl.bot_on = false
	get_tree().quit()
