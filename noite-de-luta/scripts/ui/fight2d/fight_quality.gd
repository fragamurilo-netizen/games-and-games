extends RefCounted
## A resolução adaptativa só altera o palco 3D. O placar mantém a resolução
## da interface e o motor de luta mantém o passo da simulação.

const Profile := AppSettings.GraphicsProfile
const AUTO := -1
const PERFORMANCE := 0
const BALANCED := 1
const HIGH := 2
const ULTRA := 3
const MSAA := [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_4X]
## Desvio máximo, em pontos da imagem 3D, para trocar uma malha pela versão com menos triângulos.
const MESH_ERROR := [3.0, 2.0, 1.0, 1.0]
const DENSITY := [0.74, 0.92, 1.12, 1.42]
const MOBILE_PIXELS := [520000, 1080000, 2880000, 8294400]
const DESKTOP_PIXELS := [900000, 1640000, 3686400, 14745600]
const CROWD_ROWS := [4, 6, 7, 8]
## Filas do chão em que a torcida tem corpo em 3D; as outras são figuras.
const CROWD_BODIES := [0, 1, 3, 5]
const PHONES := [104, 260, 420, 580]
const BANKS := [16, 32, 48, 56]

static var _detected: Dictionary[bool, int] = {}

var level: int
var mobile: bool
var adaptive: bool
var maximum: bool
var factor := 1.0
var _frames := 0
var _seconds := 0.0
var _streak := 0


static func recommend(handheld: bool, memory_mb: int, threads: int, adapter: String) -> int:
	var gpu := adapter.to_lower()
	for software: String in ["llvmpipe", "swiftshader", "softpipe", "software rasterizer", "basic render driver"]:
		if gpu.contains(software):
			return PERFORMANCE
	if (memory_mb > 0 and memory_mb < 3500) or threads <= 2:
		return PERFORMANCE
	if handheld:
		# A RAM compartilhada também atende às texturas da interface.
		return PERFORMANCE if threads <= 4 else BALANCED
	if threads < 6 or (memory_mb > 0 and memory_mb < 7000) or gpu.contains("intel") or gpu.is_empty():
		return BALANCED
	return HIGH


static func resolve(requested: int = AUTO, handheld: bool = OS.has_feature("mobile")) -> int:
	if requested != AUTO:
		return clampi(requested, PERFORMANCE, ULTRA)
	if not _detected.has(handheld):
		var ram := int(OS.get_memory_info().get("physical", 0)) / 1048576
		_detected[handheld] = recommend(handheld, ram, OS.get_processor_count(), RenderingServer.get_video_adapter_name())
	return _detected[handheld]


static func _level(requested: int, handheld: bool, profile: int) -> int:
	match profile:
		Profile.MAXIMUM:
			return ULTRA
		Profile.DETAIL:
			return BALANCED if handheld else ULTRA
		Profile.SPEED:
			return PERFORMANCE if handheld else HIGH
	return resolve(requested, handheld)


static func current() -> int:
	return level_for(OS.has_feature("mobile"))


static func level_for(handheld: bool) -> int:
	return _level(AppSettings.fight_quality, handheld, AppSettings.graphics_profile(handheld))


## Um item dos ajustes de imagem (GraphicsOptions): o que a pessoa escolheu ou o do nível geral.
static func of(key: String) -> int:
	return GraphicsOptions.current(key, current())


## O mesmo item no nível desta luta.
func pick(key: String) -> int:
	return GraphicsOptions.current(key, level, mobile)


func _init(requested: int = AUTO, handheld: bool = OS.has_feature("mobile"), profile: int = Profile.AUTO) -> void:
	level = _level(requested, handheld, profile)
	mobile = handheld
	maximum = profile == Profile.MAXIMUM
	adaptive = not maximum and (requested == AUTO or profile != Profile.AUTO)


## O sincronismo vertical pode limitar um PC de 120 FPS a um monitor de 60 Hz.
## Em modo Livre, uma frequência desconhecida não deve impor teto ao motor.
static func sample_target(limit: int, refresh: float) -> float:
	if limit <= 0:
		return refresh if refresh > 0.0 else 60.0
	return minf(limit, refresh) if refresh > 0.0 else float(limit)


## Escala pela área efetivamente visível (inclusive DPI e zoom da janela).
## Um só fator conserva a proporção e limita memória mesmo em ultrawide.
func resolution(logical: Vector2, scale: Vector2) -> Vector2i:
	var physical := logical * scale.abs()
	if physical.x < 1.0 or physical.y < 1.0:
		return Vector2i(2, 2)
	var budget := float(MOBILE_PIXELS[level] if mobile else DESKTOP_PIXELS[level])
	# No Máximo, duas amostras por eixo antes da redução ao tamanho
	# da janela. 1080p usa 3840 × 2160 nas duas plataformas.
	var max_side := 4096.0 if mobile else 6144.0
	var own := pick("resolucao")
	if own > 0:
		# Escolha da pessoa: só o lado máximo da textura limita, e a escala automática não mexe.
		var fixed := minf(own / 100.0, max_side / maxf(physical.x, physical.y))
		return Vector2i((physical * fixed).round()).maxi(2)
	var ratio := minf(2.0 if maximum else DENSITY[level], sqrt(budget / (physical.x * physical.y)))
	ratio = minf(ratio, max_side / maxf(physical.x, physical.y)) * factor
	return Vector2i((physical * ratio).round()).maxi(2)


## A qualidade manual mantém a escala fixa. Uma pausa, a criação
## de um material ou um único quadro lento não mudam a resolução.
func sample(dt: float, target_fps: float = 60.0) -> bool:
	if not adaptive or dt <= 0.0 or dt > 0.15:
		return false
	_seconds += dt
	_frames += 1
	if _seconds < 1.5:
		return false
	var rate := float(_frames) / _seconds
	_frames = 0
	_seconds = 0.0
	if rate < target_fps * 0.75:
		_streak = mini(0, _streak) - 1
	elif rate > target_fps * 0.94:
		_streak = maxi(0, _streak) + 1
	else:
		_streak = 0
	var before := factor
	if _streak <= -2:
		factor = maxf(0.72, factor - 0.14)
		_streak = 0
	elif _streak >= 4:
		factor = minf(1.0, factor + 0.07)
		_streak = 0
	return not is_equal_approx(before, factor)
