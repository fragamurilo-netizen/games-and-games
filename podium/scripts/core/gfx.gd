class_name Gfx
extends Node
## Qualidade gráfica do jogo inteiro. Cinco níveis em `Gfx.level`; quem desenha pergunta com `Gfx.at()` ou `Gfx.pick()`.
## `Stage.quality` (0 a 2) continua valendo para o que já existia e segue o nível: Ultra e Cinematográfica contam como 2.
##
## Também cuida da resolução dinâmica: quando a placa de vídeo passa do tempo da meta, a cena 3D é desenhada menor
## (os menus e o placar não mudam) e volta a crescer quando sobra tempo.

const BAIXA := 0
const MEDIA := 1
const ALTA := 2
const ULTRA := 3
const CINEMA := 4
const NAMES := ["Baixa", "Média", "Alta", "Ultra", "Cinematográfica"]
const GRADES := ["Natural", "Transmissão", "Cinema", "Sem filtro"]
# Conservar os índices dos perfis salvos. O modo espacial escolhe somente
# um entre MSAA, FXAA e SMAA. A reconstrução temporal faz o próprio AA.
const EDGES := ["Espacial", "Temporal (TAA)", "FSR 2 · Qualidade", "FSR 2 · Equilibrado", "Superamostragem", "FSR 2 · Ajustável", "FSR 2 · Desempenho", "FSR 2 · Nativo"]
const SUPERSAMPLE := 4
const FSR_CUSTOM := 5
const FSR_FAST := 6
const FSR_NATIVE := 7
const FSR_METHODS := [2, 3, FSR_CUSTOM, FSR_FAST, FSR_NATIVE]
const FIXED_SCALES := [2, 3, SUPERSAMPLE, FSR_FAST, FSR_NATIVE]
const SCALE_NAMES := ["Por qualidade", "100%", "90%", "85%", "75%", "67%", "58%", "50%"]
const SCALE_VALUES := [0.0, 1.0, 0.90, 0.85, 0.75, 0.67, 0.58, 0.50]
const SAMPLE_NAMES := ["Por qualidade", "Desligado", "MSAA 2×", "MSAA 4×", "MSAA 8×", "FXAA", "SMAA"]
const FXAA := 5
const SMAA := 6
const MIN_NAMES := ["50%", "60%", "67%", "75%", "85%", "100%"]
const MIN_VALUES := [0.5, 0.6, 0.667, 0.75, 0.85, 1.0]
const SHARP_NAMES := ["Automática", "Suave", "Moderada", "Forte", "Máxima"]
const SHARP_VALUES := [0.0, 1.0, 0.5, 0.2, 0.0]
const FILTER_NAMES := ["Por qualidade", "2×", "4×", "8×", "16×"]
const DETAIL_NAMES := ["Por qualidade", "Perto", "Normal", "Longe"]
const WINDOW_NAMES := ["Livre", "1024 × 576", "1280 × 720", "1600 × 900", "1920 × 1080", "2560 × 1440", "3840 × 2160 · 4K"]
const WINDOW_SIZES := [Vector2i.ZERO, Vector2i(1024, 576), Vector2i(1280, 720), Vector2i(1600, 900),
	Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)]
static var scale_option := 0
static var sample_option := 0
static var min_option := 0
static var sharp_option := 0
static var filter_option := 0
static var detail_option := 0
static var _applied := []
static var _window_option := -1
const PIXEL_LIMIT := 3840.0 * 2160.0
static var reconstruction := 0
static var profile := 0
# Ajustes que passam por cima do nível: 0 é sempre "Por qualidade".
const SHADOWS := ["Por qualidade", "Baixas", "Médias", "Altas", "Ultra"]
const LIGHTS := ["Por qualidade", "Só oclusão", "Espaço de tela", "Global (SDFGI)"]
const MIRRORS := ["Por qualidade", "Sempre", "Desligados"]
const AIRS := ["Por qualidade", "Sempre", "Desligado"]
const LIMITS := [0, 30, 60, 90, 120, 144, 240]
static var shadows := 0
static var bounce := 0
static var mirror := 0
static var air := 0
const FPS := [0, 30, 60, 120, 90, 144]      # manter os valores gravados das metas originais
const FPS_NAMES := ["Desligada", "30 fps", "60 fps", "120 fps", "90 fps", "144 fps"]

const SCALE := [0.6, 0.77, 1.0, 1.0, 1.0]
const MSAA := [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_4X, Viewport.MSAA_8X]
const SHADOW := [2048, 4096, 4096, 8192, 8192]
const ANISO := [Viewport.ANISOTROPY_4X, Viewport.ANISOTROPY_8X, Viewport.ANISOTROPY_16X]
const LOWEST := 0.5                # menor escala que a resolução automática usa

static var level := ALTA
static var target := 0             # meta de quadros por segundo; 0 desliga a resolução automática
static var scale := 1.0            # escala em uso agora
static var gpu_ms := 0.0           # tempo da placa de vídeo no quadro, alisado
# O painel F3 calcula percentis sem ordenar nem alocar vetores em cada quadro.
static var monitor := false
static var stats := ""
const HISTORY := 300
const LOD_PIXELS := [3.35, 2.25, 1.45, 1.0, 0.70]
var _frames := PackedFloat32Array()
var _cursor := 0
var _count := 0
var _refresh := 0.0
var _last_tick := 0
var _hold := 0.0
var _press := 0.0
var _relax := 0.0
var _version := -1
var _resolution := Vector2i.ZERO
static var _changed := 0


## Verdadeiro do nível pedido para cima: `if Gfx.at(Gfx.ULTRA):`
static func at(n: int) -> bool:
	return level >= n


## O valor do nível atual numa lista de até cinco; faltando, vale o último: `Gfx.pick([64, 128, 256])`
static func pick(a: Array) -> Variant:
	return a[mini(level, a.size() - 1)]


## O modo de superamostragem trabalha em conjunto com a
## reprojeção temporal. A interface fica sempre na resolução nativa.
static func oversample(size: Vector2) -> float:
	return clampf(sqrt(PIXEL_LIMIT / maxf(1.0, size.x * size.y)), 1.0, 2.0)


static func max_scale() -> float:
	if reconstruction == SUPERSAMPLE:
		return oversample((Engine.get_main_loop() as SceneTree).root.size)
	if reconstruction == 2:
		return 0.667
	if reconstruction == 3:
		return 0.588
	if reconstruction == FSR_FAST:
		return 0.50
	if reconstruction == FSR_NATIVE:
		return 1.0
	if scale_option > 0:
		return SCALE_VALUES[scale_option]
	if reconstruction == FSR_CUSTOM:
		return 1.0
	return SCALE[level]


static func min_scale(top: float) -> float:
	return minf(top, MIN_VALUES[min_option]) if target > 0 else top


## Tamanho estimado da cena antes da ampliação. O placar sempre usa a saída inteira.
static func scene_size(output: Vector2i) -> Vector2i:
	return Vector2i(roundi(output.x * scale), roundi(output.y * scale))


## Nível para começar, pelo nome da placa: RTX e RX 6000 para cima abrem no Ultra; a resolução automática segura os quadros.
static func sugere(nome: String, tipo: int) -> int:
	if tipo in [RenderingDevice.DEVICE_TYPE_CPU, RenderingDevice.DEVICE_TYPE_VIRTUAL_GPU]:
		return BAIXA
	var r := RegEx.new()
	r.compile("(?i)(rtx|rx|gtx|arc)\\D{0,6}([abv]?\\d{3,4})")
	var m := r.search(nome)
	if m == null:
		return MEDIA if tipo == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU else ALTA
	var n := int(m.get_string(2).lstrip("abvABV"))
	match m.get_string(1).to_lower():
		"rtx":
			return ALTA if n in [2050, 3050, 4050] else ULTRA
		"rx":
			return ULTRA if n >= 6600 and n < 10000 else ALTA if n >= 5500 or n >= 570 and n < 1000 else MEDIA
		"gtx":
			return ALTA if n >= 1060 else MEDIA
	return ALTA


## O jogo aplica toda a página de opções após cada comando. Uma mudança de
## áudio ou controle não deve apagar o histórico de GPU nem refazer o atlas.
static func configure(o: Dictionary) -> void:
	var selected := [o.quality, o.fps, o.reconstrucao, o.sombra, o.escala_3d, o.msaa, o.anisotropia, o.detalhe_3d,
		o.get("escala_min", 0), o.get("nitidez_fsr", 0)]
	if selected == _applied:
		return
	shadows = clampi(int(o.sombra), 0, SHADOWS.size() - 1)
	apply(int(o.quality), FPS[clampi(int(o.fps), 0, FPS.size() - 1)], int(o.reconstrucao),
		int(o.escala_3d), int(o.msaa), int(o.anisotropia), int(o.detalhe_3d),
		int(o.get("escala_min", 0)), int(o.get("nitidez_fsr", 0)))
	_applied = selected


## Limita o tamanho da janela ao espaço útil do monitor atual, preservando 16:9.
static func fit_window(option: int, usable: Vector2i) -> Vector2i:
	var size: Vector2i = WINDOW_SIZES[clampi(option, 0, WINDOW_SIZES.size() - 1)]
	if size == Vector2i.ZERO or usable.x <= 0 or usable.y <= 0:
		return Vector2i.ZERO
	var factor := minf(1.0, minf(float(usable.x) / size.x, float(usable.y) / size.y))
	return Vector2i(Vector2(size) * factor)


static func set_window(option: int, full: bool) -> void:
	if full:
		_window_option = -1
		return
	if option == _window_option:
		return
	_window_option = option
	if option <= 0:
		return
	var screen := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
	var border := DisplayServer.window_get_size_with_decorations() - DisplayServer.window_get_size()
	var size := fit_window(option, screen.size - border)
	if size != Vector2i.ZERO:
		DisplayServer.window_set_size(size)
		DisplayServer.window_set_position(screen.position + (screen.size - size - border) / 2)


## O tamanho do atlas, a filtragem e a penumbra das luzes usam a
## mesma opção, mesmo quando a sombra é escolhida à parte do perfil.
static func shadow_level() -> int:
	return level if shadows == 0 else [BAIXA, MEDIA, ALTA, CINEMA][clampi(shadows, 1, 4) - 1]


static func apply(n: int, fps := 0, method := 0, size := 0, samples := 0, filtering := 0, detail := 0, minimum := 0, sharpness := 0) -> void:
	_applied = []
	scale_option = clampi(size, 0, SCALE_NAMES.size() - 1)
	sample_option = clampi(samples, 0, SAMPLE_NAMES.size() - 1)
	min_option = clampi(minimum, 0, MIN_VALUES.size() - 1)
	sharp_option = clampi(sharpness, 0, SHARP_NAMES.size() - 1)
	filter_option = clampi(filtering, 0, FILTER_NAMES.size() - 1)
	detail_option = clampi(detail, 0, DETAIL_NAMES.size() - 1)
	reconstruction = clampi(method,0,EDGES.size()-1)
	if RenderingServer.get_current_rendering_method() != "forward_plus":
		reconstruction = 0
	level = clampi(n, 0, NAMES.size() - 1)
	target = 0 if reconstruction in [FSR_NATIVE, FSR_FAST] else fps
	Stage.quality = mini(level, 2)
	scale = max_scale()
	gpu_ms = 0.0
	_changed += 1
	if DisplayServer.get_name() == "headless":
		return
	var vp := (Engine.get_main_loop() as SceneTree).root
	vp.msaa_3d = msaa_mode()
	vp.use_taa = reconstruction in [1, SUPERSAMPLE]
	# FSR 2 acumula quadros mesmo quando o TAA do motor está desligado.
	RenderingServer.global_shader_parameter_set("temporal_paint", 1.0 if reconstruction != 0 else 0.0)
	# Distância projetada em pixels. O nível mais caro guarda mais
	# detalhe nas malhas progressivas do público e dos equipamentos.
	vp.mesh_lod_threshold = LOD_PIXELS[level] if detail_option == 0 else [3.35, 1.45, 0.70][detail_option - 1]
	vp.anisotropic_filtering_level = pick(ANISO) if filter_option == 0 else [Viewport.ANISOTROPY_2X,
		Viewport.ANISOTROPY_4X, Viewport.ANISOTROPY_8X, Viewport.ANISOTROPY_16X][filter_option - 1]
	vp.screen_space_aa = screen_aa()
	var sl := shadow_level()
	RenderingServer.directional_shadow_atlas_set_size(SHADOW[sl], sl < ALTA)
	var quality: RenderingServer.ShadowQuality = [RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW,
		RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM,
		RenderingServer.SHADOW_QUALITY_SOFT_HIGH, RenderingServer.SHADOW_QUALITY_SOFT_ULTRA][sl]
	RenderingServer.directional_soft_shadow_filter_set_quality(quality)
	RenderingServer.positional_soft_shadow_filter_set_quality(quality)
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		# O raio de contato e o de luz indireta têm escalas diferentes.
		# Priorizar a oclusão em resolução plena. A luz difusa tolera
		# meia resolução até a qualidade Ultra, poupando banda de memória.
		var ao := level as RenderingServer.EnvironmentSSAOQuality
		var gi := level as RenderingServer.EnvironmentSSILQuality
		RenderingServer.environment_set_ssao_quality(ao, level < ALTA, 0.72, 2, 38.0, 92.0)
		RenderingServer.environment_set_ssil_quality(gi, level < CINEMA, 0.63, 3, 31.0, 78.0)
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), target > 0 or monitor)
	_rescale(vp)


## Opções de imagem sobre o ambiente já montado. Quem monta um ambiente chama por último.
static func tune(e: Environment, open_air: bool) -> void:
	if RenderingServer.get_current_rendering_method() != "forward_plus":
		return
	if bounce > 0:
		e.ssil_enabled = bounce == 2
		e.ssao_enabled = true
	# A luz global rebate no chão, nas arquibancadas e nos muros. Só ao ar livre: no ginásio o reflexo do lugar já faz isso.
	e.sdfgi_enabled = bounce == 3 and open_air
	if e.sdfgi_enabled:
		e.sdfgi_cascades = 5
		e.sdfgi_min_cell_size = 0.25
		e.sdfgi_use_occlusion = true
		e.sdfgi_bounce_feedback = 0.4
		e.sdfgi_energy = 1.0
		e.sdfgi_y_scale = Environment.SDFGI_Y_SCALE_75_PERCENT
	if mirror == 1 and not e.ssr_enabled:
		e.ssr_enabled = true
		e.ssr_max_steps = 64
		e.ssr_depth_tolerance = 0.19
		e.ssr_fade_in = 0.18
		e.ssr_fade_out = 1.5
	elif mirror == 2:
		e.ssr_enabled = false
	if air == 1 and not e.volumetric_fog_enabled:
		e.volumetric_fog_enabled = true
		e.volumetric_fog_density = 0.00035 if open_air else 0.0010
		e.volumetric_fog_length = 96.0
		e.volumetric_fog_anisotropy = 0.42
		e.volumetric_fog_sky_affect = 0.0
		e.volumetric_fog_ambient_inject = 0.14 if open_air else 0.0
	elif air == 2:
		e.volumetric_fog_enabled = false


static func msaa_mode() -> int:
	if reconstruction != 0 or sample_option in [FXAA, SMAA]:
		return Viewport.MSAA_DISABLED
	# O Vulkan por software só tem 1 e 4 amostras: com 2 a profundidade chega zerada aos shaders e a água sai opaca.
	var requested: int = MSAA[level] if sample_option == 0 else sample_option - 1
	if requested == Viewport.MSAA_2X and RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_CPU:
		return Viewport.MSAA_4X
	return requested


static func screen_aa() -> Viewport.ScreenSpaceAA:
	if reconstruction != 0:
		return Viewport.SCREEN_SPACE_AA_DISABLED
	if sample_option == SMAA and RenderingServer.get_current_rendering_method() == "forward_plus":
		return Viewport.SCREEN_SPACE_AA_SMAA
	if sample_option in [FXAA, SMAA] or (level == BAIXA and sample_option == 0):
		return Viewport.SCREEN_SPACE_AA_FXAA
	return Viewport.SCREEN_SPACE_AA_DISABLED


static func aa_label() -> String:
	if reconstruction in FSR_METHODS:
		return "FSR 2"
	if reconstruction in [1, SUPERSAMPLE]:
		return "TAA + SSAA" if scale > 1.0 else "TAA"
	match screen_aa():
		Viewport.SCREEN_SPACE_AA_SMAA: return "SMAA"
		Viewport.SCREEN_SPACE_AA_FXAA: return "FXAA"
	var samples := msaa_mode()
	return SAMPLE_NAMES[samples + 1] if samples > 0 else "Sem AA"


static func sharpness_value() -> float:
	# No Godot, zero corresponde ao máximo de nitidez.
	if sharp_option > 0:
		return SHARP_VALUES[sharp_option]
	return 0.42 if reconstruction in FSR_METHODS else 0.2


static func _rescale(vp: Viewport) -> void:
	# O redimensionador do motor já usa mips mais finos ao reduzir a escala.
	# Compensa parte desse viés quando faltam amostras para o detalhe fino.
	vp.texture_mipmap_bias = clampf((1.0 - scale) * 0.72, 0.0, 0.36)
	if reconstruction == SUPERSAMPLE and scale > 1.0:
		# A saída ainda tem o mesmo tamanho. Não traga de volta o
		# ruído das tramas mais finas que um pixel de saída.
		vp.texture_mipmap_bias = 0.75 * log(scale) / log(2.0)
	if reconstruction in FSR_METHODS:
		# O FSR 2 faz sua própria acumulação temporal. Evite uma segunda passagem.
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
	else:
		var fsr := scale < 0.99 and RenderingServer.get_current_rendering_method() == "forward_plus"
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if fsr else Viewport.SCALING_3D_MODE_BILINEAR
	vp.fsr_sharpness = sharpness_value()
	vp.scaling_3d_scale = scale


## Passe final antes dos elementos de interface. Abaixo de Alta o jogo
## preserva o orçamento de resolução e não copia a tela para esta etapa.
static func broadcast_grade() -> ColorRect:
	var plane := ColorRect.new()
	plane.set_anchors_preset(Control.PRESET_FULL_RECT)
	plane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var grade := ShaderMaterial.new()
	update_grade(grade)
	plane.material = grade
	return plane


static func update_grade(grade: ShaderMaterial) -> void:
	grade.shader = preload("res://assets/shaders/broadcast_cinema.gdshader") if profile == 2 else preload("res://assets/shaders/broadcast.gdshader")
	grade.set_shader_parameter("look", profile)
	grade.set_shader_parameter("detail", [0.28, 0.42, 0.19, 0.0][profile])
	grade.set_shader_parameter("grao", 0.0 if Hud.calm else 1.0)


func _init() -> void:
	name = "Gfx"
	process_mode = Node.PROCESS_MODE_ALWAYS


static func show_monitor(enabled: bool, vp: Viewport) -> void:
	monitor = enabled
	stats = ""
	_changed += 1
	if DisplayServer.get_name() != "headless":
		RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), monitor or target > 0)


func _sample(dt: float, ms: float) -> void:
	# O delta do motor pode ser limitado em travadas longas. Para F3,
	# meça o intervalo real sem alterar o passo da simulação.
	var now := Time.get_ticks_usec()
	var elapsed := now - _last_tick
	_last_tick = now
	if elapsed <= 0 or elapsed == now:
		return
	_frames[_cursor] = elapsed * 0.001
	_cursor = (_cursor + 1) % HISTORY
	_count = mini(_count + 1, HISTORY)
	_refresh += dt
	if _refresh < 0.5 or _count < 2:
		return
	_refresh = 0.0
	var values := _frames.slice(0, _count)
	values.sort()
	var p95 := values[ceili(0.95 * _count) - 1]
	var low := ""
	if _count >= 100:
		var n := ceili(0.01 * _count)
		var worst := 0.0
		for i in n:
			worst += values[-1 - i]
		low = "1%% mais lento %.0f fps  ·  " % (1000.0 * n / worst)
	var vram := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0
	var calls := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var measured := "GPU %.1f ms" % ms if ms > 0.0 else "GPU sem leitura"
	stats = "%sP95 %.1f ms  ·  %s  ·  %d chamadas  ·  VRAM %.0f MiB" % [low, p95, measured, calls, vram]


func _process(dt: float) -> void:
	if reconstruction == SUPERSAMPLE and _resolution != get_tree().root.size:
		_resolution = get_tree().root.size
		scale = max_scale() if target <= 0 else minf(scale, max_scale())
		_rescale(get_tree().root)
	if target <= 0 and not monitor:
		return
	if _version != _changed:
		_version = _changed
		_last_tick = 0
		_refresh = 0.0
		stats = ""
		_frames.resize(HISTORY)
		_count = 0
		_cursor = 0
		_press = 0.0
		_relax = 0.0
		_hold = 0.4
	var vp := get_tree().root
	var ms := RenderingServer.viewport_get_measured_render_time_gpu(vp.get_viewport_rid())
	if monitor:
		_sample(dt, ms)
	if target <= 0 or ms <= 0.0 or not is_finite(ms):
		return
	var s := adapt(dt, ms)
	if absf(s - scale) > 0.001:
		scale = s
		_rescale(vp)


## Um corte ou compilação de shader não derruba a resolução. Reduz só
## com pressão sustentada. Para recuperar, exige folga por tempo maior.
func adapt(dt: float, ms: float) -> float:
	var budget := 1000.0 / maxi(target, 1)
	var tick := clampf(dt, 0.0, 0.05)
	var cost := minf(ms, budget * 2.5)
	gpu_ms = cost if gpu_ms <= 0.0 else lerpf(gpu_ms, cost, 1.0 - exp(-tick * 9.0))
	_hold -= tick
	_press = _press + tick if ms > budget * 0.97 else 0.0
	_relax = _relax + tick if gpu_ms < budget * 0.72 else 0.0
	if _hold > 0.0 or (_press < 0.12 and _relax < 0.75):
		return scale
	var top := max_scale()
	var s := clampf(next_scale(scale, gpu_ms, budget, top), min_scale(top), top)
	if absf(s - scale) > 0.001:
		_hold = 0.36
		_press = 0.0
		_relax = 0.0
	return s


## Próxima escala: cai na proporção do estouro (o custo cresce com a área) e sobe devagar, com folga para não oscilar.
static func next_scale(now: float, ms: float, budget: float, top: float) -> float:
	if ms > budget * 0.95:
		return snappedf(maxf(LOWEST, now * maxf(0.8, sqrt(budget * 0.85 / ms))), 0.01)
	if ms < budget * 0.70 and now < top:
		return minf(top, now + 0.04)
	return now
