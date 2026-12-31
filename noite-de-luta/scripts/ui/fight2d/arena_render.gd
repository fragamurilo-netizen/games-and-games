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
const KEY := 0.24 ## O "sol" fica só como o painel largo do teto; quem recorta são os refletores.
## Nos níveis Desempenho e Equilibrado não há refletores: o painel do teto volta a ser a luz principal.
const KEY_PLAIN := 1.55
const FILL_PLAIN := 0.8
## Brilho das luzes de preenchimento, que só iluminam gente: é delas o reflexo do suor.
const FILL_SHINE := 2.6
const SUN_SHINE := 3.2
const RIM := 1.7
const FILL := 0.95
const AMBIENT := 4.0
const LAMPS := 1.0
## Refletores da treliça: quantos por nível (Alto e Ultra), energia de cada um e a altura em U.
const SPOTS := [0, 0, 3, 4]
const SPOT_ENERGY := 6.5
const SPOT_WALK := 1.0
const WEIGHTS_4: Array[float] = [2.2, 0.7, 0.4, 0.7]
const WEIGHTS_3: Array[float] = [1.9, 0.55, 0.55]
const HAZE := 0.00022 ## Densidade da névoa da casa, por U. Acima de 0,006 a plateia some.

static var _method := ""

var _spots: Array[SpotLight3D] = []
var _level := 0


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
	rs.sub_surface_scattering_set_scale(0.028, 0.012)
	rs.environment_set_volumetric_fog_volume_size(96 if level == Quality.ULTRA else 64, 96 if level == Quality.ULTRA else 64)
	rs.environment_set_volumetric_fog_filter_active(true)


## O painel largo do teto. A penumbra mais simples do Forward+ sai pontilhada, e a sombra somada em
## luz de verdade fica mais fraca do que a do GL: sobe um degrau de filtro e fecha a sombra.
static func sun(light: DirectionalLight3D, level: int) -> void:
	if not advanced():
		return
	var rs := RenderingServer
	rs.directional_soft_shadow_filter_set_quality([rs.SHADOW_QUALITY_SOFT_LOW, rs.SHADOW_QUALITY_SOFT_MEDIUM,
		rs.SHADOW_QUALITY_SOFT_HIGH, rs.SHADOW_QUALITY_SOFT_ULTRA][level])
	if level < Quality.HIGH:
		light.shadow_opacity = 0.9
	else:
		# O painel ficou fraco para os refletores recortarem, e com ele ia embora o reflexo do suor
		# que define o músculo. O reflexo volta sem a luz voltar; ele vem de cima e não lava a lona.
		light.light_specular = SUN_SHINE


## Ambiente: o que o Forward+ faz a mais com a mesma cena.
static func environment(env: Environment, level: int, cinema: bool) -> void:
	if not advanced():
		return
	# O ambiente pelo céu pintado enche a lona de luz no Forward+ e não obedece à energia: as sombras
	# somem. Aqui o ambiente é uma cor fria e fraca, e quem enche a sombra é a luz que volta da lona.
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.88, 0.89, 0.92)
	# A soma de luz de verdade passa inteira pelo AgX e sai mais chapada do que no GL (lá a luz com
	# sombra entra depois do tom): a pintura da lona e o músculo perdiam recorte. O contraste devolve.
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 1.12
	if cinema and level >= Quality.BALANCED:
		env.glow_enabled = true
		env.glow_intensity = 0.4
		env.glow_bloom = 0.0
		env.glow_hdr_threshold = 1.6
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
func build(parent: Node, level: int, ring: float, rig_y: float, tint: Color, wide: Array, key_from: Vector3) -> void:
	_level = level
	if not advanced():
		return
	# As luzes largas (teto, contraluz, preenchimento) não têm sombra: na névoa elas acenderiam o ar
	# da casa inteira por igual. Só os refletores desenham feixe.
	for light: Light3D in wide:
		light.light_volumetric_fog_energy = 0.0
	var count: int = SPOTS[level]
	var a0 := atan2(key_from.x, key_from.z)
	for k in count:
		# O primeiro refletor fica do lado do painel principal e é o mais forte: com todos iguais o
		# corpo perde o volume. Os outros enchem e desenham as sombras cruzadas.
		var a := a0 + TAU * k / count
		var share: float = (WEIGHTS_4[k] if count == 4 else (WEIGHTS_3[k] if count == 3 else 1.0))
		var sp := SpotLight3D.new()
		sp.spot_range = rig_y * 1.9
		sp.spot_angle = 27.0
		sp.spot_angle_attenuation = 0.72
		sp.spot_attenuation = 0.55
		sp.light_energy = SPOT_ENERGY * 6.0 / count * share
		sp.set_meta(&"share", share)
		# Lâmpadas de descarga da treliça: quase brancas, uma em cada três puxada para a cor da casa.
		sp.light_color = Color("#FFF6EA") if k % 3 != 1 else Color("#F2F6FF").lerp(tint, 0.06)
		# Os refletores quase não fazem brilho: com a câmera baixa, os do lado oposto viravam um véu
		# branco sobre as marcas pintadas na lona. O brilho da pele vem das luzes só de gente.
		sp.light_specular = 0.2
		sp.light_size = 0.22
		sp.shadow_enabled = true
		# Só gente (camada 2) faz sombra nestes refletores. A treliça, os telões e as vigas ficam entre a
		# lâmpada e a jaula e poriam a lona inteira na sombra.
		sp.shadow_caster_mask = 2
		# O desvio pela normal é multiplicado pelo tamanho do ponto do mapa de sombra, que aqui é grande
		# (lâmpada longe e fora do quadro): com 1,0 a sombra só nascia a meio corpo do chão.
		sp.shadow_bias = 0.03
		sp.shadow_normal_bias = 0.12
		sp.shadow_opacity = 0.94
		sp.shadow_blur = 1.0
		sp.light_volumetric_fog_energy = 0.12
		# A cena é montada antes de entrar na árvore: a posição vai direto na transformação local.
		var from := Vector3(sin(a) * ring, rig_y, cos(a) * ring)
		sp.transform = Transform3D(Basis.looking_at(Vector3(-sin(a) * 2.0, 3.0, -cos(a) * 2.0) - from, Vector3.UP), from)
		parent.add_child(sp)
		_spots.append(sp)


## Na entrada só o corredor fica aceso; a treliça baixa junto com o resto.
func dim(on: bool) -> void:
	for sp in _spots:
		sp.light_energy = (SPOT_WALK if on else SPOT_ENERGY) * 6.0 / maxf(1.0, _spots.size()) * float(sp.get_meta(&"share", 1.0))
		sp.light_volumetric_fog_energy = 1.6 if on else 0.12
