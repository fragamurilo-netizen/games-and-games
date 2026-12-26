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
const EDGES := ["Por qualidade", "Temporal (TAA)", "FSR 2 · Qualidade", "FSR 2 · Equilibrado"]
static var reconstruction := 0
static var profile := 0
const FPS := [0, 30, 60, 120]      # metas de quadros da opção "Resolução automática" (0 = desligada)

const SCALE := [0.6, 0.77, 1.0, 1.0, 1.0]
const MSAA := [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_4X, Viewport.MSAA_8X]
const SHADOW := [2048, 4096, 4096, 8192, 8192]
const LOWEST := 0.5                # menor escala que a resolução automática usa

static var level := ALTA
static var target := 0             # meta de quadros por segundo; 0 desliga a resolução automática
static var scale := 1.0            # escala em uso agora
static var gpu_ms := 0.0           # tempo da placa de vídeo no quadro, alisado
var _hold := 0.0


## Verdadeiro do nível pedido para cima: `if Gfx.at(Gfx.ULTRA):`
static func at(n: int) -> bool:
	return level >= n


## O valor do nível atual numa lista de até cinco; faltando, vale o último: `Gfx.pick([64, 128, 256])`
static func pick(a: Array) -> Variant:
	return a[mini(level, a.size() - 1)]


static func max_scale() -> float:
	if reconstruction == 2:
		return 0.667
	if reconstruction == 3:
		return 0.588
	return SCALE[level]


static func apply(n: int, fps := 0, method := 0) -> void:
	reconstruction = clampi(method,0,EDGES.size()-1)
	if RenderingServer.get_current_rendering_method() != "forward_plus":
		reconstruction = 0
	level = clampi(n, 0, NAMES.size() - 1)
	target = fps
	Stage.quality = mini(level, 2)
	scale = max_scale()
	if DisplayServer.get_name() == "headless":
		return
	var vp := (Engine.get_main_loop() as SceneTree).root
	vp.msaa_3d = MSAA[level] if reconstruction == 0 else Viewport.MSAA_DISABLED
	vp.use_taa = reconstruction == 1
	RenderingServer.directional_shadow_atlas_set_size(SHADOW[level], level < ALTA)
	var quality: RenderingServer.ShadowQuality = pick([RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW,
		RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM,
		RenderingServer.SHADOW_QUALITY_SOFT_HIGH, RenderingServer.SHADOW_QUALITY_SOFT_ULTRA])
	RenderingServer.directional_soft_shadow_filter_set_quality(quality)
	RenderingServer.positional_soft_shadow_filter_set_quality(quality)
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), target > 0)
	_rescale(vp)


static func _rescale(vp: Viewport) -> void:
	if reconstruction >= 2:
		# O FSR 2 faz sua própria acumulação temporal. Evite uma segunda passagem.
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
		vp.fsr_sharpness = 0.42
	else:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if scale < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR
		vp.fsr_sharpness = 0.2
	vp.scaling_3d_scale = scale


## Passe final antes dos elementos de interface. Abaixo de Alta o jogo
## preserva o orçamento de resolução e não copia a tela para esta etapa.
static func broadcast_grade() -> ColorRect:
	var plane := ColorRect.new()
	plane.set_anchors_preset(Control.PRESET_FULL_RECT)
	plane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var grade := ShaderMaterial.new()
	grade.shader = preload("res://assets/shaders/broadcast.gdshader")
	grade.set_shader_parameter("look", profile)
	plane.material = grade
	return plane


func _init() -> void:
	name = "Gfx"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(dt: float) -> void:
	if target <= 0:
		return
	var vp := get_tree().root
	var ms := RenderingServer.viewport_get_measured_render_time_gpu(vp.get_viewport_rid())
	if ms <= 0.0:
		return
	gpu_ms = ms if gpu_ms <= 0.0 else lerpf(gpu_ms, ms, 0.1)
	_hold -= dt
	if _hold > 0.0:
		return
	var s := next_scale(scale, gpu_ms, 1000.0 / target, max_scale())
	if absf(s - scale) > 0.001:
		scale = s
		_hold = 0.5                # espera o efeito aparecer na medida antes de mexer de novo
		_rescale(vp)


## Próxima escala: cai na proporção do estouro (o custo cresce com a área) e sobe devagar, com folga para não oscilar.
static func next_scale(now: float, ms: float, budget: float, top: float) -> float:
	if ms > budget * 0.95:
		return snappedf(maxf(LOWEST, now * maxf(0.8, sqrt(budget * 0.85 / ms))), 0.01)
	if ms < budget * 0.70 and now < top:
		return minf(top, now + 0.04)
	return now
