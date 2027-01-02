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
const LEVELS := ["Desempenho", "Equilibrado", "Alto", "Ultra"]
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
## Passo de cada quadro medido. Na linha de comando fica em 1/30, para as imagens andarem mais.
var step := STEP
var look := {} ## Ajustes de corpo dos dois atletas (chaves `an_*` do editor).
var dressing := Callable() ## Chamado com (atleta, lado) antes de a cena montar: a Oficina veste aqui a criação da vez.
var house := Callable() ## Chamado com o palco antes de a arena subir: a Oficina põe aqui a casa da noite.
var who: Array[Fighter] = [] ## Atletas da cena no lugar dos do `pair`.
## Estado forçado na prévia: suor, cansaço, sangue, hematoma e inchaço (0 a 1). Só no laboratório.
var condition := {}
var fighters: Array[Fighter] = [] ## Os dois atletas da cena montada.
var _beats: Array = []
var _plot := {}
var _script := ""
var _brain_us := 0
var _view_us := 0
var _stop := false
var _half := false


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


func _cast(w: GameWorld) -> Array[Fighter]:
	var cast: Array = PAIRS[pair]
	var made: Array[Fighter] = []
	for i in 2:
		var f := FighterGenerator.make(w, cast[i][0], [82.0, 79.0][i], [27, 29][i], false, cast[i][2])
		f.base = cast[i][1]
		f.southpaw = false
		f.look.merge(look, true)
		if i < who.size() and who[i] != null:
			f = Fighter.from_dict(who[i].to_dict())
		if dressing.is_valid():
			dressing.call(f, i)
		made.append(f)
	return made


## O rosto e o cabelo da luta saem do retrato, lido em segundo plano na primeira vez. Sem esperar por ele, a
## primeira cena saía com outro cabelo num aparelho e a seguinte já com o certo.
func meet() -> void:
	seed(SEED)
	var w := GameWorld.new()
	w.rng.seed = SEED
	for f in _cast(w):
		HumanPortrait.ensure(f, w)
	var limit := Time.get_ticks_msec() + 30000
	while not HumanPortrait._queue.is_empty() and Time.get_ticks_msec() < limit:
		await get_tree().process_frame


func mount(code: String) -> void:
	clear()
	seed(SEED)
	var w := GameWorld.new()
	w.rng.seed = SEED
	var made := _cast(w)
	fighters = made
	stage = FightStage2D.new()
	stage.setup(w, made[0], made[1])
	stage._snd_rng.seed = SEED
	stage.intro = false
	stage.time_scale = AppSettings.FIGHT_MOTION[0]
	stage.set_clock(1, "4:12")
	if house.is_valid():
		house.call(stage)
	view = FightView3D.new()
	view.setup(stage)
	add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# A bancada dá o passo dos dois: o tempo real do aparelho não entra na pose.
	stage.set_process(false)
	view.set_process(false)
	# O passo fixo enganaria o ajuste automático de resolução, que mede o tempo entre quadros.
	view._quality.adaptive = false
	_script = code
	_plot = plot(code)
	_beats = (_plot.beats as Array).duplicate(true)


func clear() -> void:
	if view != null:
		view.queue_free()
		remove_child(view)
	view = null
	stage = null


## Leva a cena até o ponto em que ela começa, sem desenhar os quadros do caminho.
func lead_in() -> void:
	for i in roundi(float(_plot.lead) / STEP):
		advance()


func _force() -> void:
	for r: Rig2D in stage.rigs:
		if condition.has("suor"):
			r.sheen = condition.suor
		if condition.has("cansaco"):
			r.winded = condition.cansaco
		if condition.has("sangue"):
			var v := float(condition.sangue)
			r.cut = v
			r.wear.blood = Vector4(v, v * 0.85, v * 0.7, v * 0.8)
			r.glove_blood = v * 0.7
		if condition.has("hematoma"):
			r.bruise = condition.hematoma
			r.body_dmg = condition.hematoma
		if condition.has("inchaco"):
			r.swelling = condition.inchaco


func advance(dt := STEP) -> void:
	if stage.idle():
		if _beats.is_empty() and _plot.has("again"):
			_beats = (_plot.beats as Array).slice(int(_plot.again)).duplicate(true)
		if not _beats.is_empty():
			stage.add_beat(_beats.pop_front())
	var t0 := Time.get_ticks_usec()
	stage._process(dt)
	if not condition.is_empty():
		_force()
	var t1 := Time.get_ticks_usec()
	view._process(dt)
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
	return {"media": snappedf(sum / sorted.size(), 0.001), "p50": snappedf(sorted[ceili(last * 0.5)], 0.001),
		"p95": snappedf(sorted[ceili(last * 0.95)], 0.001), "p99": snappedf(sorted[ceili(last * 0.99)], 0.001),
		"max": snappedf(sorted[last], 0.001)}


static func software(adapter: String) -> bool:
	var gpu := adapter.to_lower()
	return ["llvmpipe", "swiftshader", "softpipe", "software", "basic render"].any(func(s: String) -> bool: return gpu.contains(s))


static func machine() -> Dictionary:
	var adapter := RenderingServer.get_video_adapter_name()
	var hz := DisplayServer.screen_get_refresh_rate()
	return {"sistema": OS.get_name(), "aparelho": OS.get_model_name(), "processador": OS.get_processor_name(),
		"nucleos": OS.get_processor_count(), "ram_mb": int(OS.get_memory_info().get("physical", 0)) / 1048576,
		"video": adapter, "api": RenderingServer.get_video_adapter_api_version(),
		"video_por_software": software(adapter), "celular": OS.has_feature("mobile"),
		"hz": snappedf(hz, 0.1) if is_finite(hz) else -1.0}


## Uma cena. Devolve os tempos, em ms, e a carga de desenho.
func _scene(code: String) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	mount(code)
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
	if _half:
		view._quality.factor = 0.5
		view._resize_surface()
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
		advance(step)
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


var _old := {}


## Solta o limite de quadros e o sincronismo enquanto mede. `settle` devolve tudo.
func unleash() -> void:
	_stop = false
	_old = {"fps": Engine.max_fps, "low": OS.low_processor_usage_mode, "vsync": DisplayServer.window_get_vsync_mode(),
		"sound": AppSettings.sound, "music": AppSettings.music}
	Engine.max_fps = 0
	OS.low_processor_usage_mode = false
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	AppSettings.sound = false
	AppSettings.music = false


func settle() -> void:
	clear()
	Engine.max_fps = _old.fps
	OS.low_processor_usage_mode = _old.low
	DisplayServer.window_set_vsync_mode(_old.vsync)
	AppSettings.sound = _old.sound
	AppSettings.music = _old.music


func run() -> Dictionary:
	unleash()
	var report := {"formato": FORMAT, "versao": String(ProjectSettings.get_setting("application/config/version")),
		"quando": Time.get_datetime_string_from_system(false, true), "maquina": machine(), "par": pair,
		"depuracao": OS.is_debug_build(), "cenas": {}}
	await meet()
	for i in scenes.size():
		if _stop:
			break
		var code: String = scenes[i]
		progress.emit(NAMES[code], float(i) / scenes.size())
		report.cenas[code] = await _scene(code)
		if i == 0:
			report["nivel"] = view._quality.level
			report["adaptativa"] = view._quality.adaptive
	settle()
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
		"cumpre_60": holds(report, 60.0), "cumpre_30": holds(report, 30.0)}


## Segura a taxa na cena mais pesada? Com o sincronismo da tela ligado, o quadro oscila em volta de 16,7 ms
## mesmo num aparelho folgado; por isso a média tem 3% de folga e o p95, 20%.
static func holds(report: Dictionary, fps: float) -> bool:
	var ms := 1000.0 / fps
	return not report.cenas.is_empty() and report.cenas.values().all(func(c: Dictionary) -> bool:
		return not c.quadro_ms.is_empty() and float(c.quadro_ms.media) <= ms * 1.03 and float(c.quadro_ms.p95) <= ms * 1.2)


## O que segura o quadro: a mesma cena com metade da resolução. Se o tempo cai muito, é a placa de vídeo;
## se quase não muda, é o processador.
func limiter() -> Dictionary:
	var full: Dictionary = await _scene("trocacao")
	_half = true
	var half: Dictionary = await _scene("trocacao")
	_half = false
	if _stop or full.quadro_ms.is_empty() or half.quadro_ms.is_empty():
		return {}
	var a := float(full.quadro_ms.media)
	var b := float(half.quadro_ms.media)
	var scripts := float(half.palco_ms.media) + float(half.cena_ms.media)
	return {"inteira_ms": a, "metade_ms": b, "scripts_ms": scripts, "culpado": "placa" if b < a * 0.8 else "processador"}


## Mede a trocação em cada nível de qualidade e devolve o mais alto que segura 60 (ou 30) quadros.
func levels() -> Dictionary:
	var old := [AppSettings.fight_quality, AppSettings.pc_profile, AppSettings.mobile_profile]
	AppSettings.pc_profile = AppSettings.GraphicsProfile.AUTO
	AppSettings.mobile_profile = AppSettings.GraphicsProfile.AUTO
	var out := {"niveis": {}, "para_60": -1, "para_30": -1}
	for level in 4:
		if _stop:
			break
		progress.emit(LEVELS[level], level / 4.0)
		AppSettings.fight_quality = level
		var got: Dictionary = await _scene("trocacao")
		out.niveis[level] = got.quadro_ms
		var one := {"cenas": {"trocacao": got}}
		if holds(one, 60.0):
			out.para_60 = level
		if holds(one, 30.0):
			out.para_30 = level
		elif not got.quadro_ms.is_empty():
			# Os níveis de cima só pesam mais.
			break
	AppSettings.fight_quality = old[0]
	AppSettings.pc_profile = old[1]
	AppSettings.mobile_profile = old[2]
	return out
