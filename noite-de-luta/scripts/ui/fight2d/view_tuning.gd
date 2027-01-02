class_name ViewTuning
extends RefCounted
## Aplica os ajustes de imagem (`GraphicsOptions`) numa luta aberta, item por item. A vista chama `apply()` ao nascer e
## a cada mudança na pausa. O que nasce com a cena (corpo, cabelo, torcida, refletores) não muda aqui: `stale()` diz
## que ela precisa ser remontada.

const Quality := preload("res://scripts/ui/fight2d/fight_quality.gd")
const LENS := preload("res://scripts/ui/fight2d/arena_lens.gdshader")
const BORN := ["corpo", "cabelo", "torcida", "luzes", "texturas"]
const AA := [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_8X]
const FILTERS := [RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW,
	RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_HIGH]
## No GL a luz com sombra é somada depois do tom; sem sombra ela entra antes, e a luta inteira escurecia um terço.
## Medido na lona e na pele: com este ganho as duas ficam iguais às da luta com sombra.
const BARE := 2.7
## Lado do mapa de sombra do painel do teto.
const MAPS := {true: [1024, 2048, 4096, 4096], false: [2048, 4096, 4096, 8192]}

var view: FightView3D
## Quanto do tremor do golpe, do rastro da mão e do halo das luzes chega à câmera.
var shake := 1.0
var trail := 1.0
var halo := 1.0
## Abertura da lente: [imagem limpa de jogo, câmera de transmissão].
var focus := Vector2.ZERO
var _rev := -1
var _eased := 0
var _born := {}
var _plain: ShaderMaterial
var _bare := 1.0


func _init(host: FightView3D) -> void:
	view = host


func pick(key: String) -> int:
	return view._quality.pick(key)


## Algo que só nasce com a cena mudou desde que ela foi montada?
func stale() -> bool:
	return BORN.any(func(key: String) -> bool: return _born.get(key, pick(key)) != pick(key))


## Chamado a cada quadro: custa uma comparação.
func follow() -> void:
	if DevicePower.follow():
		GraphicsOptions.pace()
		view._resize_surface()
	if _rev != GraphicsOptions.rev or _eased != view._quality._eased():
		apply()


func apply() -> void:
	_rev = GraphicsOptions.rev
	_eased = view._quality._eased()
	if _born.is_empty():
		for key: String in BORN:
			_born[key] = pick(key)
	_edges(pick("suavizacao"))
	_shadows(pick("sombras"))
	_contact(pick("oclusao"), pick("rebatida"))
	_camera()
	_light(pick("clarao"), pick("brilho"), pick("contraste"), pick("saturacao"), pick("nitidez"))
	_air(pick("nevoa"))
	_scene()
	view._effects.tune(pick("efeitos"))
	view._resize_surface()


func _edges(v: int) -> void:
	view._vp.msaa_3d = AA[v]
	if ArenaRender.advanced():
		view._vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if v == 1 or v >= 3 else Viewport.SCREEN_SPACE_AA_DISABLED
	elif view._grade != null:
		# O motor do celular não tem suavização na tela: quem faz é o acabamento da transmissão.
		view._grade.set_shader_parameter(&"soft_edge", v == 1)


func _shadows(v: int) -> void:
	var sun := view._sun
	var rs := RenderingServer
	sun.shadow_enabled = v > 0
	sun.directional_shadow_mode = [DirectionalLight3D.SHADOW_ORTHOGONAL, DirectionalLight3D.SHADOW_ORTHOGONAL,
		DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS][v]
	sun.directional_shadow_blend_splits = v == 3
	sun.shadow_opacity = 0.77 if v >= 2 else 0.68
	sun.shadow_blur = [1.0, 1.0, 1.65, 1.88][v]
	# No celular o mapa de sombra tem 16 bits e quatro amostras: com o desvio do PC a cabeça raspada, o
	# ombro e o antebraço saíam listrados pela própria sombra.
	sun.shadow_bias = 0.03 if view._adv else 0.055
	sun.shadow_normal_bias = (.76 if v >= 2 else 1.1) if view._adv else 1.9
	var bare := BARE if v == 0 and not view._adv else 1.0
	view._g_key *= bare / _bare
	sun.light_energy *= bare / _bare
	_bare = bare
	rs.directional_shadow_atlas_set_size(MAPS[view._quality.mobile][v], true)
	rs.directional_soft_shadow_filter_set_quality(FILTERS[v])
	ArenaRender.sun(sun, v)
	if view._adv:
		view._vp.positional_shadow_atlas_size = [1024, 2048, 4096, 8192][v]
		rs.positional_soft_shadow_filter_set_quality([rs.SHADOW_QUALITY_HARD, rs.SHADOW_QUALITY_SOFT_LOW,
			rs.SHADOW_QUALITY_SOFT_MEDIUM, rs.SHADOW_QUALITY_SOFT_HIGH][v])
	if view._pc != null:
		view._pc.shade(v > 0)


## Sombra de contato: no computador a do motor, que vê a cena inteira; no celular a da própria lente.
func _contact(v: int, bounce: int) -> void:
	if not ArenaRender.full():
		return
	var env := view._env
	env.ssao_enabled = v > 0
	env.ssil_enabled = bounce > 0
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_HIGH if v >= 2 else RenderingServer.ENV_SSAO_QUALITY_MEDIUM,
		true, 0.5, 2, 50.0, 300.0)


## A lente só existe quando alguém a usa: ela copia a imagem inteira antes do alambrado.
func _camera() -> void:
	shake = [0.0, 0.5, 1.0][pick("tremor")]
	var blur := pick("foco")
	var smear := pick("rastro")
	trail = [0.0, 0.62, 1.0][smear]
	focus = [Vector2.ZERO, Vector2(0.12, 0.62), Vector2(0.45, 1.10)][blur]
	var fine := view._quality.level == Quality.ULTRA
	# No Forward+ a lente ainda dá o recorte fino de pele e luva a partir de Alto.
	var contact := pick("oclusao") if not ArenaRender.full() else (pick("oclusao") if view._quality.level >= Quality.HIGH else 0)
	var wanted := AppSettings.cinema and (blur > 0 or smear > 0 or contact > 0 or (view._adv and view._quality.level >= Quality.HIGH))
	if not wanted:
		if view._lens != null:
			view._clear_exposure()
			view._lens_pane.queue_free()
			view._lens_pane = null
			view._lens = null
		return
	if view._lens == null:
		var lens := ShaderMaterial.new()
		lens.shader = LENS
		lens.render_priority = -127
		var pane := MeshInstance3D.new()
		var screen := QuadMesh.new()
		screen.size = Vector2(2., 2.)
		pane.mesh = screen
		pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pane.material_override = lens
		pane.extra_cull_margin = 200.0
		view._cam.add_child(pane)
		view._lens_pane = pane
		view._lens = lens
	view._lens.set_shader_parameter(&"fine_lens", fine)
	view._lens.set_shader_parameter(&"contact", contact)
	view._lens.set_shader_parameter(&"aperture", aperture(maxf(0.0, view._air)))


func aperture(air: float) -> float:
	return lerpf(focus.x, focus.y, air) * (1.0 if view._quality.level == Quality.ULTRA else 0.82)


func glow(air: float) -> float:
	return lerpf(0.22, 0.5, air) * halo


## A névoa nasce com a cena (`FightView3D._build_world`); aqui só a força dela. Nas entradas a vista a apaga.
const FOG := [0.0, 0.30, 0.52]

func _air(v: int) -> void:
	fog = v
	view._env.fog_density = FOG[v]
	view._env.fog_enabled = v > 0 and AppSettings.cinema and not view._walk_light


var fog := 1


## O que se mexe em volta da luta, a textura vista de lado e, no computador, o que só o motor de lá faz.
func _scene() -> void:
	var crowd := pick("publico_move")
	var hold := AppSettings.reduce_motion
	view._fans.set_shader_parameter(&"still", float(hold or crowd < 2))
	if view._people != null:
		view._people.mat.set_shader_parameter(&"still", float(hold or crowd < 1))
	view._jumbo.pace(pick("telao"))
	view._effects.keep = [0, 24, 1 << 20][pick("marcas")]
	view._vp.anisotropic_filtering_level = {1: Viewport.ANISOTROPY_DISABLED, 2: Viewport.ANISOTROPY_2X, 4: Viewport.ANISOTROPY_4X,
		8: Viewport.ANISOTROPY_8X, 16: Viewport.ANISOTROPY_16X}[pick("filtro")]
	if not ArenaRender.full():
		return
	view._vp.use_taa = pick("taa") > 0 and pick("ampliacao") < 2
	var mirror := pick("reflexos")
	view._env.ssr_enabled = mirror > 0
	view._env.ssr_max_steps = 96 if mirror >= 2 else 40


func _light(shine: int, percent: int, contrast: int, colour: int, crisp: int) -> void:
	halo = [0.0, 0.7, 1.0][shine]
	view._env.glow_enabled = AppSettings.cinema and shine > 0
	view._env.glow_intensity = glow(maxf(0.0, view._air))
	var k := percent / 100.0
	if view._grade != null:
		view._grade.set_shader_parameter(&"bright", k)
		view._grade.set_shader_parameter(&"own_tone", Vector2(contrast, colour) / 100.0)
		view._grade.set_shader_parameter(&"crisp", [0.0, 1.0, 2.1][crisp])
		return
	# Sem o acabamento de cinema, um material mínimo só para o brilho.
	var touched := percent != 100 or contrast != 100 or colour != 100
	if _plain == null and touched:
		_plain = ShaderMaterial.new()
		_plain.shader = preload("res://scripts/ui/fight2d/plain_grade.gdshader")
	if _plain != null:
		_plain.set_shader_parameter(&"bright", k)
		_plain.set_shader_parameter(&"own_tone", Vector2(contrast, colour) / 100.0)
	view._surface.material = _plain if touched else null
