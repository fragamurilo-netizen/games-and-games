extends "res://tools/fight_clip_runner.gd"
## Mede a tela real em tempo livre. Não usar --fixed-fps, --write-movie ou --headless.
## DISPLAY=:17 godot --path . --resolution 390x844 --disable-vsync \
##   --script res://tools/design_shots.gd -- --runner=broadcast_perf_runner --out=build/perf
## O resultado descreve este computador; não certifica 60 fps em aparelho Android.

var _samples: Array[float] = []
var _draw_calls: Array[float] = []
var _phases: Dictionary = {}
var _previous := 0


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var screen := UIManager.current()
		var ready := screen is FightScreen and Portraits.pending() == 0
		if ready and _previous > 0:
			_samples.append(float(now - _previous) / 1000.0)
			_draw_calls.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			var phase := String(screen.get("_state"))
			_phases[phase] = int(_phases.get(phase, 0)) + 1
		_previous = now if ready else 0
	_report()


func _stats(values: Array[float]) -> Dictionary:
	if values.is_empty():
		return {}
	var sorted := values.duplicate()
	sorted.sort()
	var sum := 0.0
	for v in sorted:
		sum += v
	return {"mean": sum / sorted.size(), "p50": sorted[int((sorted.size()-1)*0.50)],
		"p95": sorted[int((sorted.size()-1)*0.95)], "p99": sorted[int((sorted.size()-1)*0.99)],
		"max": sorted[-1]}


func _report() -> void:
	if _samples.is_empty():
		return
	var data := {"version": ProjectSettings.get_setting("application/config/version"),
		"frames": _samples.size(), "phases": _phases, "renderer": RenderingServer.get_video_adapter_name(),
		"os": OS.get_name(), "viewport": str(get_viewport().get_visible_rect().size),
		"window": str(DisplayServer.window_get_size()),
		"frame_ms": _stats(_samples),
		"frames_over_16_67_ms": _samples.filter(func(ms: float) -> bool: return ms > 1000.0/60.0).size(),
		"draw_calls": _stats(_draw_calls), "physical_android": false}
	var file := FileAccess.open(out_dir.path_join("desempenho.json"), FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data, "\t"))
	print("PERF TRANSMISSÃO ", JSON.stringify(data))
