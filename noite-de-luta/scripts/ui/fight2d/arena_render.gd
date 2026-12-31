class_name ArenaRender
extends RefCounted
## Imagem avançada da luta 3D, só no PC: quando o jogo abre no renderizador Forward+ (placa com Vulkan
## ou Direct3D 12), a luta ganha o que o GL Compatibility do celular não desenha: refletores da treliça
## com sombra própria, penumbra que abre com a distância, oclusão de contato, luz que atravessa a pele,
## névoa com feixes e brilho em alta faixa. No celular e no PC sem essa placa nada aqui roda: `advanced()`
## devolve falso e a luta fica como sempre foi. Como funciona: docs/IMAGEM_PC.md.

const Quality := preload("res://scripts/ui/fight2d/fight_quality.gd")

## O GL soma a luz com sombra em sRGB, depois do tom, e por isso clareia mais do que a soma de luz de
## verdade. Estes ganhos devolvem ao Forward+ a exposição para a qual a luta foi acertada.
const KEY := 0.70 ## O "sol" fica só como o painel largo do teto; quem recorta são os refletores.
const RIM := 1.35
const FILL := 1.5
const AMBIENT := 1.2
const LAMPS := 1.0
## Refletores da treliça: quantos por nível (Alto e Ultra), energia de cada um e a altura em U.
const SPOTS := [0, 0, 4, 6]
const SPOT_ENERGY := 3.2
const SPOT_WALK := 0.6
const HAZE := 0.0012 ## Densidade da névoa da casa, por U. Acima de 0,006 a plateia some.

static var _method := ""

var _spots: Array[SpotLight3D] = []
var _level := 0
var dbg := 1.0 # DBG


## Verdadeiro em qualquer renderizador que trabalha com cor linear (Forward+ e Mobile).
static func advanced() -> bool:
	if _method == "":
		_method = RenderingServer.get_current_rendering_method()
	return _method != "gl_compatibility"


## Oclusão, luz atravessando a pele, névoa em volume e reflexo de tela só existem no Forward+.
static func full() -> bool:
	return advanced() and _method == "forward_plus"


## Nome para a tela de Opções e para o laboratório.
static func label() -> String:
	return "Avançada (Forward+)" if full() else ("Intermediária" if advanced() else "Compatível")


## Antisserrilhado, sombras e nitidez do palco da luta.
static func viewport(vp: SubViewport, level: int) -> void:
	if not advanced():
		return
	vp.use_debanding = true
	vp.positional_shadow_atlas_size = [1024, 2048, 4096, 8192][level]
	for q in 4:
		vp.set_positional_shadow_atlas_quadrant_subdiv(q, Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_4)
	if level >= Quality.HIGH:
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA
	var rs := RenderingServer
	rs.directional_shadow_atlas_set_size([2048, 4096, 4096, 8192][level], true)
	rs.positional_soft_shadow_filter_set_quality([rs.SHADOW_QUALITY_HARD, rs.SHADOW_QUALITY_SOFT_LOW,
		rs.SHADOW_QUALITY_SOFT_MEDIUM, rs.SHADOW_QUALITY_SOFT_HIGH][level])
	if not full():
		return
	rs.environment_set_ssao_quality(rs.ENV_SSAO_QUALITY_HIGH if level == Quality.ULTRA else rs.ENV_SSAO_QUALITY_MEDIUM, true, 0.5, 2, 50.0, 300.0)
	rs.environment_set_ssil_quality(rs.ENV_SSIL_QUALITY_MEDIUM, true, 0.5, 2, 50.0, 300.0)
	rs.sub_surface_scattering_set_quality(rs.SUB_SURFACE_SCATTERING_QUALITY_HIGH if level == Quality.ULTRA else rs.SUB_SURFACE_SCATTERING_QUALITY_MEDIUM)
	# 1 U = 21,5 cm: a luz anda perto de 1 cm dentro da pele.
	rs.sub_surface_scattering_set_scale(0.045, 0.012)
	rs.environment_set_volumetric_fog_volume_size(96 if level == Quality.ULTRA else 64, 96 if level == Quality.ULTRA else 64)
	rs.environment_set_volumetric_fog_filter_active(true)


## Ambiente: o que o Forward+ faz a mais com a mesma cena.
static func environment(env: Environment, level: int, cinema: bool) -> void:
	if not advanced():
		return
	if cinema and level >= Quality.BALANCED:
		env.glow_enabled = true
		env.glow_intensity = 0.5
		env.glow_bloom = 0.02
		env.glow_hdr_threshold = 1.1
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	if not full() or level < Quality.BALANCED:
		return
	# Oclusão de contato: axila, virilha, queixo, pé na lona e os dois corpos colados.
	env.ssao_enabled = true
	env.ssao_radius = 2.4
	env.ssao_intensity = 2.3
	env.ssao_power = 1.5
	env.ssao_detail = 0.6
	env.ssao_horizon = 0.06
	env.ssao_sharpness = 0.98
	env.ssao_light_affect = 0.30
	if level >= Quality.HIGH:
		# A lona clara devolve luz para a perna e o calção; o calção devolve cor para a coxa.
		env.ssil_enabled = true
		env.ssil_radius = 7.0
		env.ssil_intensity = 0.9
		env.ssil_sharpness = 0.98
		env.ssil_normal_rejection = 1.0
	if cinema and level >= Quality.HIGH:
		env.volumetric_fog_enabled = true
		env.volumetric_fog_density = HAZE
		env.volumetric_fog_albedo = Color(0.86, 0.90, 1.0)
		env.volumetric_fog_emission = Color.BLACK
		env.volumetric_fog_anisotropy = 0.62
		env.volumetric_fog_length = 260.0
		env.volumetric_fog_detail_spread = 2.0
		env.volumetric_fog_gi_inject = 0.0
		env.volumetric_fog_ambient_inject = 0.0
		env.volumetric_fog_sky_affect = 0.0
		env.volumetric_fog_temporal_reprojection_enabled = true
		env.volumetric_fog_temporal_reprojection_amount = 0.9


## Refletores da treliça em volta da jaula. Cada um faz a própria sombra, e as sombras se cruzam
## na lona em estrela, como na transmissão.
func build(parent: Node, level: int, ring: float, rig_y: float, tint: Color, wide: Array) -> void:
	_level = level
	if not advanced():
		return
	# As luzes largas (teto, contraluz, preenchimento) não têm sombra: na névoa elas acenderiam o ar
	# da casa inteira por igual. Só os refletores desenham feixe.
	for light: Light3D in wide:
		light.light_volumetric_fog_energy = 0.0
	var count: int = SPOTS[level]
	for k in count:
		var a := TAU * (k + 0.5) / count
		var sp := SpotLight3D.new()
		sp.spot_range = rig_y * 1.9
		sp.spot_angle = 27.0
		sp.spot_angle_attenuation = 0.72
		sp.spot_attenuation = 0.55
		sp.light_energy = SPOT_ENERGY * 6.0 / count
		# Lâmpadas de descarga da treliça: quase brancas, uma em cada três puxada para a cor da casa.
		sp.light_color = Color("#FFF6EA") if k % 3 != 1 else Color("#F2F6FF").lerp(tint, 0.06)
		sp.light_specular = 0.9
		sp.light_size = 0.9
		sp.shadow_enabled = true
		# Só gente (camada 2) faz sombra nestes refletores. A treliça, os telões e as vigas ficam entre a
		# lâmpada e a jaula e poriam a lona inteira na sombra.
		sp.shadow_caster_mask = 2
		sp.shadow_bias = 0.06
		sp.shadow_normal_bias = 1.4
		sp.shadow_opacity = 0.82
		sp.shadow_blur = 1.2
		sp.light_volumetric_fog_energy = 3.0
		var dbg := OS.get_environment("NDL_DBG") # DBG
		if dbg.contains("plain1"): sp.light_size = 0.0
		if dbg.contains("plain2"): sp.shadow_caster_mask = 0xFFFFFFFF
		if dbg.contains("plain3"): sp.shadow_bias = 0.1; sp.shadow_normal_bias = 1.0; sp.shadow_opacity = 1.0; sp.shadow_blur = 1.0
		# A cena é montada antes de entrar na árvore: a posição vai direto na transformação local.
		var from := Vector3(sin(a) * ring, rig_y, cos(a) * ring)
		sp.transform = Transform3D(Basis.looking_at(Vector3(-sin(a) * 2.0, 3.0, -cos(a) * 2.0) - from, Vector3.UP), from)
		parent.add_child(sp)
		_spots.append(sp)


## Na entrada só o corredor fica aceso; a treliça baixa junto com o resto.
func dim(on: bool) -> void:
	for sp in _spots:
		sp.light_energy = (SPOT_WALK if on else SPOT_ENERGY) * 6.0 / maxf(1.0, _spots.size()) * dbg # DBG
		sp.light_volumetric_fog_energy = 1.0 if on else 3.0
