class_name ArenaRender
extends RefCounted
## Imagem avançada da luta 3D, só no PC: quando o jogo abre no renderizador Forward+ (placa com Vulkan
## ou Direct3D 12), a luta ganha o que o GL Compatibility do celular não desenha: refletores da treliça
## com sombra própria, penumbra que abre com a distância, oclusão de contato, luz que atravessa a pele
## e brilho em alta faixa. No celular e no PC sem essa placa nada aqui roda: `advanced()`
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
## Luz só de reflexo, na direção do painel e só para gente: devolve o brilho do suor que define o
## músculo. Energia baixa para quase não somar luz, reflexo alto. Nas marcas da lona ela não bate.
const SHINE_ENERGY := 0.10
const SHINE := 20.5
const RIM := 1.53
const FILL := 0.95
const AMBIENT := 2.84
const LAMPS := 1.0
## Refletores da treliça: quantos por nível (Alto e Ultra), energia de cada um e a altura em U.
const SPOTS := [0, 0, 3, 4]
const SPOT_ENERGY := 6.5
const SPOT_WALK := 1.0
const WEIGHTS_4: Array[float] = [2.33, 0.59, 0.53, 0.55]
const WEIGHTS_3: Array[float] = [2.02, 0.54, 0.44]

static var _method := ""

var _spots: Array[SpotLight3D] = []
var _shine: DirectionalLight3D
var _level := 0


## Verdadeiro em qualquer renderizador que trabalha com cor linear (Forward+ e Mobile).
static func advanced() -> bool:
	if _method == "":
		_method = RenderingServer.get_current_rendering_method()
	return _method != "gl_compatibility"


## Oclusão, luz que volta da lona e luz atravessando a pele só existem no Forward+.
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
	env.adjustment_saturation = 1.045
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
	# A escala ao redor do rosto é bem menor que a distância entre
	# os dois corpos. Evitar o halo escuro que atravessava o nariz.
	env.ssao_radius = 1.62
	env.ssao_intensity = 2.04
	env.ssao_power = 1.5
	env.ssao_detail = 0.60
	env.ssao_horizon = 0.06
	env.ssao_sharpness = 0.87
	env.ssao_light_affect = 0.30
	if level >= Quality.HIGH:
		# A lona clara devolve luz para a perna e o calção; o calção devolve cor para a coxa.
		env.ssil_enabled = true
		env.ssil_radius = 7.0
		env.ssil_intensity = 0.74
		env.ssil_sharpness = 0.98
		env.ssil_normal_rejection = 1.0


## Refletores da treliça em volta da jaula. Cada um faz a própria sombra, e as sombras se cruzam
## na lona em estrela, como na transmissão.
func build(parent: Node, level: int, ring: float, rig_y: float, tint: Color, key_from: Vector3) -> void:
	_level = level
	if not advanced():
		return
	_shine = DirectionalLight3D.new()
	_shine.basis = Basis.looking_at(-key_from, Vector3.UP)
	_shine.light_energy = SHINE_ENERGY
	_shine.light_specular = SHINE
	_shine.light_color = Color("#FFF8EE")
	_shine.light_cull_mask = 2
	_shine.shadow_enabled = false
	parent.add_child(_shine)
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
		# O painel frontal é quente. A luz cruzada recupera o detalhe do
		# lado oposto com temperatura mais alta, como a galeria ao fundo.
		sp.light_color = Color("#FFF6EB") if k == 0 else Color("#EFF5FF").lerp(tint, 0.06)
		# Os refletores quase não fazem brilho: com a câmera baixa, os do lado oposto viravam um véu
		# branco sobre as marcas pintadas na lona. O brilho da pele vem das luzes só de gente.
		sp.light_specular = 0.2
		# Painel com cerca de 12 cm de raio. A sombra ainda se fecha
		# perto do pé e se abre quando o corpo se afasta da lona.
		sp.light_size = 0.56
		sp.shadow_enabled = true
		# Só gente (camada 2) faz sombra nestes refletores. A treliça, os telões e as vigas ficam entre a
		# lâmpada e a jaula e poriam a lona inteira na sombra.
		sp.shadow_caster_mask = 2
		# Em ângulo rasante a sombra da própria canela cortava a perna
		# em faixas. O desvio acompanha a normal, sem separar o pé do chão.
		sp.shadow_bias = 0.045
		sp.shadow_normal_bias = 0.36
		sp.shadow_opacity = 0.86
		sp.shadow_blur = 1.18
		# A cena é montada antes de entrar na árvore: a posição vai direto na transformação local.
		var from := Vector3(sin(a) * ring, rig_y, cos(a) * ring)
		sp.transform = Transform3D(Basis.looking_at(Vector3(-sin(a) * 2.0, 3.0, -cos(a) * 2.0) - from, Vector3.UP), from)
		parent.add_child(sp)
		_spots.append(sp)


## Na entrada só o corredor fica aceso; a treliça baixa junto com o resto.
func dim(on: bool) -> void:
	if _shine != null:
		_shine.light_energy = SHINE_ENERGY * (0.2 if on else 1.0)
	for sp in _spots:
		sp.light_energy = (SPOT_WALK if on else SPOT_ENERGY) * 6.0 / maxf(1.0, _spots.size()) * float(sp.get_meta(&"share", 1.0))
