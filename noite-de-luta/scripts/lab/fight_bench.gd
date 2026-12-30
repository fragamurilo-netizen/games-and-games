class_name FightBench
extends Control
## Bancada de medição da luta 3D. Monta sempre as mesmas cinco cenas, com os mesmos atletas, os mesmos
## lances e passo fixo, e mede quanto cada quadro custa neste aparelho. Serve à tela "Laboratório" e à
## linha de comando (`tools/bancada.gd`), para que duas versões do jogo possam ser comparadas.
## O passo fixo faz o quadro N ter a mesma pose num celular lento e num PC rápido.

signal progress(text: String, part: float)
signal finished(report: Dictionary)

const FORMAT := 1
const STEP := 1.0 / 30.0
const SEED := 237
## Quadros desenhados antes de medir: criação de materiais e envio de texturas ficam de fora da média.
const WARM := 8
const CODES := ["rosto", "trocacao", "clinch", "chao", "arena"]
const NAMES := {"rosto": "Rosto de perto", "trocacao": "Trocação em pé", "clinch": "Clinch",
	"chao": "Luta no chão", "arena": "Arena inteira"}
## Pares de atletas: [divisão, base, nação] de cada lado.
const PAIRS := {
	"medio": [["M77", "boxe", "BRA"], ["M77", "muay_thai", "USA"]],
	"pesado": [["M120", "wrestling", "USA"], ["M120", "boxe", "NGA"]],
	"mulheres": [["F52", "muay_thai", "BRA"], ["F52", "jiu_jitsu", "CHN"]],
}

var stage: FightStage2D
var view: FightView3D
var pair := "medio"
var still := false ## Só imagens: não mede tempo.
var frames := 90
var scenes: Array = CODES
var capture: Callable ## Chamado com (código, quadro) nos quadros de `shots`.
var shots: Array = []
var _beats: Array = []
var _plot := {}
var _script := ""
var _brain_us := 0
var _view_us := 0
var _stop := false


static func _b(type: String, side: int, pos: String, data: Dictionary = {}) -> Dictionary:
	var part := pos.split(":")
	var b := {"r": 1, "t": 12.3, "type": type, "side": side, "pos": part[0], "g": part[1] if part.size() > 1 else "",
		"top": int(part[2]) if part.size() > 2 else -1, "cage": false, "dist": 1}
	b.merge(data, true)
	return b


## Lances de cada cena. `lead` é quanto a cena anda, sem desenhar, antes de começar a contar, e `again` é
## o lance de onde a fila recomeça numa medição longa.
static func plot(code: String) -> Dictionary:
	var S := "solto"
	match code:
		"trocacao":
			return {"lead": 1.0, "again": 0, "beats": [
				_b("golpe", 0, S, {"k": "jab", "z": "head", "hit": true, "dmg": 0.31, "quality": 0.76}),
				_b("golpe", 0, S, {"k": "direto", "z": "head", "hit": true, "dmg": 0.4, "quality": 0.8}),
				_b("golpe", 1, S, {"k": "chute_baixo", "z": "leg", "hit": true, "dmg": 0.45}),
				_b("golpe", 1, S, {"k": "gancho", "z": "head", "hit": false, "def": "block"}),
				_b("golpe", 0, S, {"k": "chute_corpo", "z": "body", "hit": true, "dmg": 0.5})]}
		"clinch":
			return {"lead": 3.0, "again": 0, "beats": [
				_b("clinch", 1, "clinch", {"control": 1, "grip": "nuca", "tie": 0.72, "plum": true}),
				_b("golpe", 1, "clinch", {"control": 1, "grip": "nuca", "tie": 0.45, "k": "joelhada_curta", "z": "body", "hit": true, "dmg": 0.56}),
				_b("clinch", 0, "clinch", {"control": 0, "grip": "cintura", "tie": 0.79, "switch": true}),
				_b("golpe", 0, "clinch", {"control": 0, "grip": "cintura", "k": "soco_curto", "z": "head", "hit": true, "dmg": 0.43})]}
		"chao":
			return {"lead": 4.6, "again": 4, "beats": [
				_b("clinch", 0, "clinch", {"control": 0, "grip": "cintura", "tie": 0.79}),
				_b("queda", 0, "chao:meia:0", {"td": "trip", "ok": true, "pin": 0.67}),
				_b("gnp", 0, "chao:meia:0", {"gk": "martelo", "hit": true, "dmg": 0.47, "z": "head", "pin": -0.61}),
				_b("passa", 0, "chao:lateral:0"),
				_b("gnp", 0, "chao:lateral:0", {"gk": "joelhada", "hit": true, "dmg": 0.5, "z": "body"})]}
	return {"lead": 1.0, "beats": []}


## Sem tela (`--headless`) nada é desenhado e o sinal do servidor não chega.
func _drawn() -> void:
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame
	else:
		await RenderingServer.frame_post_draw


func cancel() -> void:
	_stop = true


func _mount(code: String) -> void:
	clear()
	seed(SEED)
	var w := GameWorld.new()
	w.rng.seed = SEED
	var who: Array = PAIRS[pair]
	var made: Array[Fighter] = []
	for i in 2:
		var f := FighterGenerator.make(w, who[i][0], [82.0, 79.0][i], [27, 29][i], false, who[i][2])
		f.base = who[i][1]
		f.southpaw = false
		made.append(f)
	stage = FightStage2D.new()
	stage.setup(w, made[0], made[1])
	stage._snd_rng.seed = SEED
	stage.intro = false
	stage.time_scale = AppSettings.FIGHT_MOTION[0]
	stage.set_clock(1, "4:12")
	view = FightView3D.new()
	view.setup(stage)
	add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# A bancada dá o passo dos dois: o tempo real do aparelho não entra na pose.
	stage.set_process(false)
	view.set_process(false)
	_script = code
	_plot = plot(code)
	_beats = (_plot.beats as Array).duplicate(true)


func clear() -> void:
	if view != null:
		view.queue_free()
		remove_child(view)
	view = null
	stage = null


func advance() -> void:
	if stage.idle():
		if _beats.is_empty() and _plot.has("again"):
			_beats = (_plot.beats as Array).slice(int(_plot.again)).duplicate(true)
		if not _beats.is_empty():
			stage.add_beat(_beats.pop_front())
	var t0 := Time.get_ticks_usec()
	stage._process(STEP)
	var t1 := Time.get_ticks_usec()
	view._process(STEP)
	_brain_us = t1 - t0
	_view_us = Time.get_ticks_usec() - t1
	if _script == "rosto":
		var fig: Dictionary = view._figs[0]
		var goal: Vector3 = fig.frame_head
		view._cam.fov = 22.0
		view._cam.look_at_from_position(goal + Vector3(float(fig.rig.dir) * 4.6, 0.25, 3.2), goal - Vector3.UP * 0.25)
	elif _script == "arena":
		view._cam.fov = 42.0
		view._cam.look_at_from_position(Vector3(0.0, 15.5, 41.0), Vector3(0, 4.5, 0))


static func stats(values: Array) -> Dictionary:
	if values.is_empty():
		return {}
	var sorted := values.duplicate()
	sorted.sort()
	var sum := 0.0
	for v: float in sorted:
		sum += v
	var last := sorted.size() - 1
	return {"media": snappedf(sum / sorted.size(), 0.001), "p50": snappedf(sorted[int(last * 0.5)], 0.001),
		"p95": snappedf(sorted[int(last * 0.95)], 0.001), "p99": snappedf(sorted[int(last * 0.99)], 0.001),
		"max": snappedf(sorted[last], 0.001)}


static func software(adapter: String) -> bool:
	var gpu := adapter.to_lower()
	return ["llvmpipe", "swiftshader", "softpipe", "software", "basic render"].any(func(s: String) -> bool: return gpu.contains(s))


static func machine() -> Dictionary:
	var adapter := RenderingServer.get_video_adapter_name()
	return {"sistema": OS.get_name(), "aparelho": OS.get_model_name(), "processador": OS.get_processor_name(),
		"nucleos": OS.get_processor_count(), "ram_mb": int(OS.get_memory_info().get("physical", 0)) / 1048576,
		"video": adapter, "api": RenderingServer.get_video_adapter_api_version(),
		"video_por_software": software(adapter), "celular": OS.has_feature("mobile"),
		"hz": snappedf(DisplayServer.screen_get_refresh_rate(), 0.1)}


## Uma cena. Devolve os tempos, em ms, e a carga de desenho.
func _scene(code: String) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	_mount(code)
	var mount_ms := (Time.get_ticks_usec() - t0) / 1000.0
	for i in 2:
		await get_tree().process_frame
	# O avanço até o começo da cena não desenha nada.
	RenderingServer.viewport_set_update_mode(view._vp.get_viewport_rid(), RenderingServer.VIEWPORT_UPDATE_DISABLED)
	for i in roundi(float(_plot.lead) / STEP):
		advance()
		if i % 12 == 11:
			await get_tree().process_frame
	view._vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var rid := view._vp.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	var first := 0.0
	var then := Time.get_ticks_usec()
	for i in (3 if still else WARM):
		advance()
		await _drawn()
		var now := Time.get_ticks_usec()
		first = maxf(first, (now - then) / 1000.0)
		then = now
	var got := {"quadro": [], "palco": [], "cena": [], "desenho": [], "placa": []}
	var calls := 0
	var tris := 0
	var last_shot: int = shots.max() if still and not shots.is_empty() else frames - 1
	for i in frames:
		if _stop or i > last_shot:
			break
		advance()
		if still and i not in shots:
			# Só as imagens interessam: os quadros do meio não são desenhados.
			continue
		await _drawn()
		var now := Time.get_ticks_usec()
		got.quadro.append((now - then) / 1000.0)
		then = now
		got.palco.append(_brain_us / 1000.0)
		got.cena.append(_view_us / 1000.0)
		got.desenho.append(RenderingServer.viewport_get_measured_render_time_cpu(rid))
		got.placa.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
		for kind: int in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
			calls += RenderingServer.viewport_get_render_info(rid, kind, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
			tris += RenderingServer.viewport_get_render_info(rid, kind, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
		if capture.is_valid() and i in shots:
			capture.call(code, i)
			then = Time.get_ticks_usec()
	var n := maxi(1, got.quadro.size())
	var out := {"nome": NAMES[code], "quadros": got.quadro.size(), "montagem_ms": snappedf(mount_ms, 0.1),
		"primeiro_quadro_ms": snappedf(first, 0.1), "chamadas": calls / n, "triangulos": tris / n,
		"resolucao": [view._vp.size.x, view._vp.size.y],
		"video_mb": snappedf(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0, 0.1),
		"texturas_mb": snappedf(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0, 0.1),
		"nos": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))}
	for key: String in got:
		out[key + "_ms"] = stats(got[key])
	return out


func run() -> Dictionary:
	_stop = false
	var old := {"fps": Engine.max_fps, "low": OS.low_processor_usage_mode, "vsync": DisplayServer.window_get_vsync_mode(),
		"sound": AppSettings.sound, "music": AppSettings.music}
	Engine.max_fps = 0
	OS.low_processor_usage_mode = false
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	AppSettings.sound = false
	AppSettings.music = false
	var report := {"formato": FORMAT, "versao": String(ProjectSettings.get_setting("application/config/version")),
		"quando": Time.get_datetime_string_from_system(false, true), "maquina": machine(), "par": pair,
		"depuracao": OS.is_debug_build(), "cenas": {}}
	for i in scenes.size():
		if _stop:
			break
		var code: String = scenes[i]
		progress.emit(NAMES[code], float(i) / scenes.size())
		report.cenas[code] = await _scene(code)
		if i == 0:
			report["nivel"] = view._quality.level
			report["adaptativa"] = view._quality.adaptive
	clear()
	Engine.max_fps = old.fps
	OS.low_processor_usage_mode = old.low
	DisplayServer.window_set_vsync_mode(old.vsync)
	AppSettings.sound = old.sound
	AppSettings.music = old.music
	report["cancelada"] = _stop
	report["resumo"] = summary(report)
	finished.emit(report)
	return report


## O número que vale para o jogador é o da cena mais pesada, e não a média de todas.
static func summary(report: Dictionary) -> Dictionary:
	var worst := ""
	var ms := 0.0
	for code: String in report.cenas:
		var t: Dictionary = report.cenas[code].quadro_ms
		if not t.is_empty() and float(t.p95) > ms:
			ms = t.p95
			worst = code
	if worst == "":
		return {}
	return {"cena_mais_pesada": worst, "p95_ms": ms, "fps_na_mais_pesada": snappedf(1000.0 / float(report.cenas[worst].quadro_ms.media), 0.1),
		"cumpre_60": ms <= 16.67, "cumpre_30": ms <= 33.34}
