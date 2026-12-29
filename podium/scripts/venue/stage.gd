class_name Stage
extends RefCounted
const District := preload("res://scripts/venue/district.gd")
## Peças comuns de cenário: luz e céu, pisos, linhas, arquibancadas com público, placas, bandeiras,
## árvores. Cada esporte junta o que precisa.

const NAVY := Color("#0B1437")
const CORAL := Color("#FF5A4E")
const GOLD := Color("#FFC83D")
const TEAL := Color("#17C3B2")
const VIOLET := Color("#6C3BD1")
const CROWD_PAL := ["#d8d6d0", "#efece6", "#20232a", "#2a3344", "#454d5c", "#7c8187", "#8a3436", "#35527c", "#a98848", "#4c6551", "#8ba0ae", "#a27c6c"]

static var _floor_shader: Shader
static var _persons: Array = []
static var _chair: ArrayMesh
static var _chairs: Array = []
static var _boards: Texture2D
static var quality := 2            # 0 baixo, 1 médio, 2 alto (opções)


static func studio(parent: Node3D) -> void:
	sky(parent, "estudio")


## Céus fotográficos por hora e tempo: [nome, altura do sol na foto]. Os arquivos saem de tools/content/gerar_ceu_foto.py.
const CEUS := {
	"dia_sol": [["kloofendal_48d_partly_cloudy", 47.9], ["sunflowers", 43.0], ["kloofendal_38d_partly_cloudy", 37.9], ["kloofendal_43d_clear", 42.9]],
	"dia_nublado": [["aristea_wreck", 46.3], ["farm_field", 51.0]],
	"manha_sol": [["rustig_koppie", 28.3], ["qwantani_morning", 20.1]],
	"manha_nublado": [["evening_road_01", 16.4], ["aristea_wreck", 0.0]],
	"tarde_sol": [["qwantani_late_afternoon", 19.1], ["syferfontein_18d_clear", 18.3]],
	"tarde_nublado": [["evening_road_01", 16.4]],
	"garoa": [["kloofendal_overcast", 0.0], ["overcast_soil", 0.0]],
	"chuva": [["mud_road", 0.0], ["overcast_soil", 0.0]],
}


## Paisagens recortadas de fotos, por lugar: [nome, giro em graus a partir do sol]. Saem de tools/content/gerar_horizonte.py.
## Cada lugar tem uma lista para sol alto e outra para sol baixo ou tempo fechado, com a luz da foto parecida com a da prova.
const TERRAS := {
	"cidade": {"alto": [["kloofendal_48d_partly_cloudy", 0.0], ["green_point_park", 0.0]], "baixo": [["rooitou_park", 0.0], ["green_point_park", 0.0]]},
	"parque": {"alto": [["je_gray_park", 0.0], ["hilly_terrain_01", 0.0]], "baixo": [["je_gray_park", 0.0], ["rooitou_park", 0.0]]},
	"serra": {"alto": [["alps_field", 0.0]], "baixo": [["champagne_castle_1", 0.0], ["alps_field", 0.0]]},
	"vale": {"alto": [["alps_field", 0.0]], "baixo": [["alps_field", 0.0]]},
	"campo": {"alto": [["hilly_terrain_01", 0.0], ["autumn_hilly_field", 0.0]], "baixo": [["hilly_terrain_01", 0.0], ["autumn_hilly_field", 0.0]]},
	"arido": {"alto": [["klippad_sunrise_1", 0.0], ["autumn_hilly_field", 0.0]], "baixo": [["klippad_sunrise_1", 0.0], ["autumn_hilly_field", 0.0]]},
	"mar": {"alto": [["simons_town_rocks", 150.0]], "baixo": [["simons_town_rocks", 150.0]]},
}
static var _ceu: ShaderMaterial      # o céu da cena em montagem, para a paisagem entrar nele
static var sol_dir := Vector3.UP     # direção do sol da cena em montagem
static var _ceu_hora := "dia"
static var _ceu_sd := 0
static var _paisagem := false        # há paisagem de foto: morros e prédios modelados não entram


## Põe uma paisagem de foto no horizonte. Falso quando o céu da cena é o calculado (nível Baixo) ou falta o arquivo.
static func paisagem(lugar: String, giro := 0.0, corte := -90.0) -> bool:
	if _ceu == null or not Gfx.at(Gfx.MEDIA) or not TERRAS.has(lugar):
		return false
	var tipo := str(Clima.hoje.get("tipo", "sol"))
	var fechado := tipo in ["nublado", "garoa", "chuva"]
	var lista: Array = TERRAS[lugar]["alto" if _ceu_hora == "dia" and not fechado else "baixo"]
	var t: Array = lista[posmod(_ceu_sd / 7, lista.size())]
	var arq := "res://assets/ceu/terra_%s.webp" % t[0]
	if not ResourceLoader.exists(arq):
		return false
	_ceu.set_shader_parameter("terra", load(arq))
	_ceu.set_shader_parameter("terra_on", 1.0)
	_ceu.set_shader_parameter("terra_giro", deg_to_rad(float(t[1]) + giro))
	_ceu.set_shader_parameter("terra_corte", corte)
	var cor: Color = {"dia": Color(0.95, 1.0, 0.92), "manha": Color(1.06, 0.98, 0.88), "tarde": Color(1.12, 0.92, 0.74), "noite": Color(0.030, 0.036, 0.060)}[_ceu_hora]
	var forca := 1.0 if not fechado or _ceu_hora == "noite" else (0.72 if tipo == "nublado" else 0.52)
	_ceu.set_shader_parameter("terra_cor", Vector3(cor.r, cor.g, cor.b) * forca)
	_ceu.set_shader_parameter("terra_bruma", {"garoa": 0.42, "chuva": 0.62, "nublado": 0.14}.get(tipo, 0.07))
	_paisagem = true
	return true


## O céu da prova: hora do cenário, tempo sorteado em Clima e a semente da prova, sem gastar o sorteio da simulação.
## Vazio de noite, no nível Baixo e quando faltam os arquivos (vale o céu calculado).
static func ceu_foto(parent: Node3D, kind: String) -> Array:
	if kind == "noite" or not Gfx.at(Gfx.MEDIA):
		return []
	var tipo := str(Clima.hoje.get("tipo", "sol")) if parent is Sport else "sol"
	var chave := tipo if tipo in ["garoa", "chuva"] else "%s_%s" % [kind, "nublado" if tipo == "nublado" else "sol"]
	var opcoes: Array = CEUS.get(chave, [])
	if opcoes.is_empty():
		return []
	var sd := hash("%s%d" % [str((parent as Sport).ev.get("id", "")), int((parent as Sport).rng.seed)]) if parent is Sport else 0
	var c: Array = opcoes[posmod(sd, opcoes.size())]
	return c if ResourceLoader.exists("res://assets/ceu/foto_%s.webp" % c[0]) else []


## Céu, sol e ambiente. kind: dia, tarde, noite, manha, interno, estudio
static func sky(parent: Node3D, kind := "dia", sun_yaw := 35.0) -> Dictionary:
	var site := Lugares.prepare(parent, kind)
	if site != 0 and kind != "interno":
		sun_yaw += float([0, -14, 32, -62, 18][site])
	if not _persons.is_empty():
		verao(false)
	_ceu = null
	_paisagem = false
	if parent is Sport:
		Arvores.troca(str((parent as Sport).ev.get("id", "")))
	Build.fora = 0.0 if kind in ["interno", "estudio"] else 1.0
	Build.material()
	var we := WorldEnvironment.new()
	var e := Environment.new()
	we.environment = e
	# AgX: as cores fortes clareiam para o branco como na câmera de TV, sem estourar em cor pura
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = 0.84
	e.tonemap_agx_contrast = 1.45
	e.tonemap_agx_white = 8.0
	e.ssao_enabled = quality >= 1
	e.ssao_radius = 0.40 if quality >= 2 else 0.75
	e.ssao_intensity = 2.6
	e.ssao_power = 1.6
	e.ssao_light_affect = 0.24
	e.ssao_detail = 0.78 if quality >= 2 else 0.5
	e.ssao_sharpness = 0.88
	e.ssao_horizon = 0.045 if quality >= 2 else 0.06
	e.ssil_enabled = quality >= 2
	e.ssil_radius = 3.0
	e.ssil_intensity = 0.76
	e.ssil_normal_rejection = 1.15
	e.ssil_sharpness = 0.91
	e.glow_enabled = quality >= 1
	e.glow_intensity = 0.32
	if quality >= 2:
		e.set_glow_level(0, 0.0)
		e.set_glow_level(1, 0.34)
		e.set_glow_level(2, 0.74)
		e.set_glow_level(3, 0.28)
		e.set_glow_level(4, 0.40)
		e.glow_hdr_scale = 1.3
		e.glow_hdr_luminance_cap = 6.8
	e.glow_bloom = 0.02
	e.glow_hdr_threshold = 1.1
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.0
	e.adjustment_contrast = 1.0
	var sun := DirectionalLight3D.new()
	var bounce: DirectionalLight3D
	var shadow_level := Gfx.shadow_level()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if shadow_level >= Gfx.ALTA else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_blur = 1.6
	var spectators := 0.55 if kind == "interno" else 1.0
	if kind == "noite":
		spectators = 0.64
	parent.set_meta("crowd_phones", spectators < 0.8)
	RenderingServer.global_shader_parameter_set("crowd_light", spectators)
	RenderingServer.global_shader_parameter_set("quadra_luz", Vector4.ZERO)      # Lights acende quando o ginásio tem treliças
	# [altura do sol, força, cor, luz do céu, brilho do céu, exposição]
	var P := {
		"dia": [44.0, 3.25, Color(1, 0.935, 0.835), 0.84, 0.50, 0.95],
		"manha": [28.0, 2.75, Color(1, 0.87, 0.70), 1.0, 0.50, 1.02],
		"tarde": [17.0, 2.9, Color(1, 0.74, 0.47), 1.0, 0.50, 1.06],
		"noite": [58.0, 2.3, Color(0.93, 0.96, 1.0), 0.6, 0.0, 0.92],
	}
	if kind == "interno" or kind == "estudio":
		e.background_mode = Environment.BG_COLOR
		e.background_color = Color(0.52, 0.66, 0.82) if kind == "estudio" else Color(0.02, 0.025, 0.05)
		var sk := Sky.new()
		var sm := ShaderMaterial.new()
		sm.shader = load("res://assets/shaders/arena_sky.gdshader")
		sk.sky_material = sm
		sk.radiance_size = Sky.RADIANCE_SIZE_256
		sk.process_mode = Sky.PROCESS_MODE_QUALITY
		e.sky = sk
		e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
		e.ambient_light_energy = 0.65
		e.ssr_enabled = quality >= 2 and kind == "interno"
		e.ssr_max_steps = int(Gfx.pick([0, 0, 48, 80, 128]))
		e.tonemap_agx_contrast = 1.5
		e.adjustment_saturation = 1.012
		e.ssr_fade_in = 0.16
		e.ssr_fade_out = 1.55
		e.ssr_depth_tolerance = 0.15
		sun.shadow_blur = 3.5
		sun.rotation_degrees = Vector3(-62, sun_yaw, 0)
		sun.light_energy = 2.0
		sun.light_color = Color(1, 0.965, 0.90)
		var fill := DirectionalLight3D.new()
		fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		fill.rotation_degrees = Vector3(-23, sun_yaw + 138.0, 0)
		fill.light_energy = 0.66
		fill.light_specular = 0.34
		fill.light_color = Color(0.87, 0.93, 1.0)
		parent.add_child(fill)
		# contraluz dos refletores do outro lado: recorta os atletas do fundo escuro
		var rim := DirectionalLight3D.new()
		rim.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		rim.rotation_degrees = Vector3(-18, sun_yaw - 115.0, 0)
		rim.light_energy = 0.55
		rim.light_color = Color(1.0, 0.93, 0.82)
		rim.light_specular = 0.6
		parent.add_child(rim)
	else:
		var d: Array = P[kind]
		var nt := kind == "noite"
		sun.shadow_blur = 0.9
		# Do nível Alto para cima o sol tem tamanho: a sombra nasce nítida no pé e se desfaz com a distância.
		sun.light_angular_distance = 0.53 if shadow_level >= Gfx.ALTA and not nt else 0.0
		sun.shadow_opacity = 0.87 if not nt else 0.72
		sun.light_specular = 0.96 if not nt else 0.60
		sun.directional_shadow_max_distance = float(Gfx.pick([80.0, 90.0, 110.0, 180.0, 260.0]))
		var foto := ceu_foto(parent, kind)
		if not foto.is_empty() and float(foto[1]) > 0.0:
			d[0] = foto[1]      # a sombra no chão tem a altura do sol da foto
		sun.rotation_degrees = Vector3(-float(d[0]), sun_yaw, 0)
		sol_dir = sun.basis.z
		sun.light_energy = float(d[1])
		sun.light_color = d[2]
		e.ssao_intensity = 2.0
		e.ssao_radius = 0.36 if quality >= 2 else 0.62
		# Luz refletida pelo chão, larga e sem reflexo especular. Conserva
		# os traços do rosto e o volume da roupa no lado oposto ao sol.
		if not nt and Gfx.at(Gfx.MEDIA):
			bounce = DirectionalLight3D.new()
			# O céu lê LIGHT0. Excluir o rebote impede que a atmosfera
			# use uma luz vinda de baixo como se fosse a posição do sol.
			bounce.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
			bounce.rotation_degrees = Vector3(24, sun_yaw + 155.0, 0)
			bounce.light_color = Color(0.89, 0.93, 1.0) if kind == "dia" else Color(1.0, 0.88, 0.78)
			bounce.light_energy = 0.68 if kind == "dia" else 0.66
			bounce.light_specular = 0.0
			bounce.light_volumetric_fog_energy = 0.0
			parent.add_child(bounce)
		e.glow_hdr_threshold = 2.6      # só o sol, metal e LED brilham: o céu claro não vira véu
		e.glow_intensity = 0.28
		e.tonemap_agx_contrast = 1.43
		e.tonemap_exposure = float(d[5])
		var s := Sky.new()
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/sky.gdshader")
		_ceu = m
		_ceu_hora = kind
		_ceu_sd = absi(hash("%s%d" % [str((parent as Sport).ev.get("id", "")), int((parent as Sport).rng.seed)])) if parent is Sport else 0
		var hora := "dia" if nt else kind
		m.set_shader_parameter("atm", load("res://assets/ceu/atm_%s.exr" % hora))
		if foto.is_empty():
			m.set_shader_parameter("nuvens", load("res://assets/ceu/nuvens_%s.webp" % hora))      # 64 MB de vídeo: só quando ela aparece
		if not foto.is_empty():
			m.set_shader_parameter("foto", 1.0)
			m.set_shader_parameter("foto_suave", load("res://assets/ceu/foto_%s.exr" % foto[0]))
			m.set_shader_parameter("foto_detalhe", load("res://assets/ceu/foto_%s.webp" % foto[0]))
			e.set_meta("ceu", foto[0])
		m.set_shader_parameter("ganho", d[4])
		m.set_shader_parameter("sol_cor", d[2])
		m.set_shader_parameter("luz", {"dia": 1.0, "manha": 1.35, "tarde": 1.9, "noite": 1.0}[kind])
		e.set_meta("hora", kind)
		m.set_shader_parameter("noite", 1.0 if nt else 0.0)
		m.set_shader_parameter("cirros", 0.0 if quality < 1 else 0.6)
		if site != 0:
			m.set_shader_parameter("sea_layer", [0.0, 0.21, 0.58, 0.40, 0.07][site])
			m.set_shader_parameter("city_glow", [1.0, 0.70, 0.92, 1.7, 0.26][site])
			m.set_shader_parameter("viva", [1.25, 1.14, 1.03, 1.10, 1.31][site])
		s.sky_material = m
		s.radiance_size = Sky.RADIANCE_SIZE_256 if Gfx.at(Gfx.ULTRA) else Sky.RADIANCE_SIZE_128
		s.process_mode = Sky.PROCESS_MODE_QUALITY
		e.sky = s
		e.background_mode = Environment.BG_SKY
		e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		e.ambient_light_energy = float(d[3])
		if nt:
			e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			e.ambient_light_color = Color(0.5, 0.6, 0.9)
			e.ambient_light_energy = float(d[3])
		# bruma: a cor vem do próprio céu na direção do olhar, mais quente do lado do sol
		e.fog_enabled = true
		e.fog_light_color = {"dia": Color("#c4dcf2"), "manha": Color("#f4e2cc"), "tarde": Color("#f0b890"), "noite": Color("#141a30")}[kind]
		e.fog_light_energy = 0.25 if nt else 0.8
		# A neblina cresce em distância sem desbotar a primeira fileira.
		e.fog_mode = Environment.FOG_MODE_DEPTH
		e.fog_depth_begin = 13.0 if nt else 21.0
		e.fog_depth_end = 365.0 if nt else 460.0
		e.fog_depth_curve = 1.5
		e.fog_density = 0.27 if nt else 0.47
		if site != 0:
			e.fog_density *= float([1.0, 0.92, 1.08, 1.02, 0.76][site])
		if Gfx.at(Gfx.ULTRA):
			# As poças, o metal e a água podem refletir elementos da própria pista.
			e.ssr_enabled = true
			e.ssr_max_steps = 96 if Gfx.at(Gfx.CINEMA) else 64
			e.ssr_depth_tolerance = 0.19
			e.ssr_fade_in = 0.20
			e.ssr_fade_out = 1.5
		e.fog_aerial_perspective = 0.0 if nt else 0.75
		e.fog_sun_scatter = {"dia":0.17,"manha":0.24,"tarde":0.28,"noite":0.0}[kind]
		if not nt and Gfx.at(Gfx.ALTA):
			e.ssil_intensity = 0.91
			e.ssil_radius = 2.15
			e.ambient_light_energy *= 1.16
			e.tonemap_white = 5.8
		_haze = {"dia": Color("#a9c3e0"), "manha": Color("#b9c4cf"), "tarde": Color("#c8b09a"), "noite": Color("#101838")}[kind]
		e.fog_sky_affect = 0.0
		if not nt and parent is Sport and str(Clima.hoje.get("tipo", "sol")) == "nublado":
			# Nuvem na frente do sol: a luz direta cai e se espalha, a do céu sobe. A sombra fica, mas sem recorte.
			sun.light_energy *= 0.60
			sun.shadow_opacity *= 0.72
			sun.shadow_blur += 0.9
			if sun.light_angular_distance > 0.0:
				sun.light_angular_distance = 1.5
			sun.light_specular *= 0.35
			sun.light_color = sun.light_color.lerp(Color("#eef3ff"), 0.45)
			e.ambient_light_energy *= 1.08
			e.tonemap_exposure *= 1.10
			m.set_shader_parameter("foto_ganho", 1.38)
		FieldWeather.light(parent, e, sun, m, nt, parent.rain if parent is Sport else 0.0)
		if not foto.is_empty():
			m.set_shader_parameter("layers", 0)      # as nuvens já estão na foto
			if not nt and (not parent is Sport or parent.rain <= 0.0):
				# a paisagem de foto já tem o próprio ar: a névoa do jogo só amacia o fim do chão, sem azular o gramado
				e.fog_density *= 0.55
				e.fog_depth_end = 900.0
				e.fog_light_color = e.fog_light_color.lerp(Color("#d9d8cc"), 0.45)
			m.set_shader_parameter("storm", 0.35 * (parent.rain if parent is Sport else 0.0))
			if parent is Sport and str(Clima.hoje.get("tipo", "")) == "nublado":
				# sol filtrado: mais fraco, frio e de borda mole; o céu inteiro ilumina
				sun.light_energy *= 0.62
				sun.shadow_opacity *= 0.80
				sun.light_angular_distance = maxf(sun.light_angular_distance, 1.6) if Gfx.at(Gfx.ALTA) else 0.0
				sun.shadow_blur += 0.6
				sun.light_color = sun.light_color.lerp(Color(0.95, 0.97, 1.0), 0.45)
				e.ambient_light_energy *= 1.22
	# AgX trabalha na luz linear de alta faixa dinâmica, antes do letreiro.
	# Preserva o detalhe das áreas claras no sol e nos holofotes do salão.
	var indoor := kind == "interno"
	var dark := kind == "noite"
	e.tonemap_agx_white = 8.0 if indoor or dark else 7.0
	e.tonemap_agx_contrast = 1.32 if indoor or dark else 1.42
	e.tonemap_exposure *= 1.10 if indoor or dark else 1.16
	# Iluminação vertical para o plano de jogo. O refletor secundário
	# já existente ilumina os rostos de perfil sob o banco principal.
	if not indoor and not dark and kind != "estudio":
		e.ambient_light_energy *= 1.12
	_shadow_fit(sun, shadow_level, indoor, dark)
	if Gfx.at(Gfx.ALTA):
		e.ssao_radius = 0.22 if indoor else 0.23
		e.ssao_intensity = 1.55 if indoor else 1.52
		e.ssao_sharpness = 0.62
		e.ssao_detail = 0.88
		# Rejeitar luz vazada atrás dos jogadores e preservar a luz do rebote.
		e.ssil_normal_rejection = 1.42
		e.ssao_light_affect = 0.09
		e.ssao_power = 1.17
		e.glow_bloom = 0.0
		if dark:
			# Dois bancos de projetores. A luz de recorte fria vem da
			# arquibancada oposta, com uma sombra mais difusa no campo.
			# Na qualidade Alta há poucas amostras de sombra: um refletor largo sairia pontilhado.
			sun.light_angular_distance = 1.28 if shadow_level >= Gfx.ULTRA else (0.42 if shadow_level >= Gfx.ALTA else 0.0)
			sun.light_energy *= 0.89
			sun.light_color = Color(1.0, 0.965, 0.91)
			var bank := DirectionalLight3D.new()
			bank.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
			bank.rotation_degrees = Vector3(-31.0, sun_yaw + 148.0, 0.0)
			bank.light_energy = 0.77
			bank.light_specular = 0.75
			bank.light_color = Color(0.78, 0.89, 1.0)
			# A segunda fileira recorta a camisa e projeta uma sombra
			# de menor contraste no lado oposto. Limitar o alcance à área
			# em jogo preserva a resolução das duas cascatas.
			bank.shadow_enabled = shadow_level >= Gfx.ULTRA
			if bank.shadow_enabled:
				bank.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
				bank.directional_shadow_max_distance = 62.0
				bank.directional_shadow_split_1 = 0.30
				bank.directional_shadow_blend_splits = true
				bank.directional_shadow_fade_start = 0.72
				bank.shadow_opacity = 0.53
				bank.shadow_bias = 0.043
				bank.shadow_normal_bias = 0.76
				bank.shadow_blur = 2.3
				bank.light_angular_distance = 1.6
			parent.add_child(bank)
			e.ambient_light_energy *= 0.93
			e.volumetric_fog_length = maxf(104.0, e.volumetric_fog_length)
			e.volumetric_fog_anisotropy = 0.36
	Gfx.tune(e, not indoor and kind != "estudio")
	we.compositor = Borrao.compositor()
	parent.add_child(we)
	parent.add_child(sun)
	Lights.make(parent, sun, e, indoor).bounce = bounce
	return {"env": e, "sun": sun}


## Reservar duas cascatas para os detalhes de perto e o plano médio.
## Na terceira, manter o meio-campo e a área no mesmo mapa durante a
## panorâmica. Os limites são fixos por cenário para não pulsar com o zoom.
static func _shadow_fit(sun: DirectionalLight3D, level: int, indoor: bool, night: bool) -> void:
	var reach := sun.directional_shadow_max_distance
	sun.directional_shadow_fade_start = 0.86
	sun.directional_shadow_blend_splits = level >= Gfx.MEDIA
	if level < Gfx.ALTA:
		sun.directional_shadow_split_1 = clampf((16.0 if indoor else 25.0) / reach, 0.16, 0.34)
		sun.light_angular_distance = 0.0
		sun.shadow_blur = 2.2 if indoor else 1.4
		return
	sun.directional_shadow_split_1 = clampf((5.9 if indoor else 8.6)/reach,0.032,0.11)
	sun.directional_shadow_split_2 = clampf((16.0 if indoor else 26.0)/reach,0.115,0.30)
	sun.directional_shadow_split_3 = clampf((44.0 if indoor else 64.0)/reach,0.35,0.61)
	# O viés em unidades de texel é maior no mapa de 4K. A folga
	# mantém os apoios presos ao piso sob o sol baixo de fim de tarde.
	sun.shadow_normal_bias = 0.52 if level >= Gfx.ULTRA else 0.60
	sun.shadow_bias = 0.021 if level >= Gfx.ULTRA else 0.028
	sun.shadow_blur = 1.86 if indoor else clampf(sun.shadow_blur,1.34 if night else 1.08,2.0)


# ------------------------------------------------------------------ pisos e linhas

const FLOORS := {
	"liso": [0, "#888888", "#777777"], "tartan": [1, "#a5493a", "#8f3b2d"], "tartan_azul": [1, "#3a6a9e", "#305a8a"], "grama": [2, "#46602f", "#546f38"],
	"madeira": [3, "#d29a5c", "#b57c42"], "areia": [4, "#e6cf9c", "#cfb27a"], "concreto": [5, "#b4b4b0", "#9c9c98"], "terra": [6, "#a5764a", "#86592f"],
	"tatame": [7, "#e8c23a", "#e8c23a"], "lona": [8, "#dfe6ee", "#c8d2de"], "mato": [9, "#53683a", "#76804e"], "quadra_azul": [10, "#2a63b0", "#24569c"],
	"quadra_verde": [10, "#2f8a5c", "#27784f"], "asfalto": [11, "#5d5d5c", "#4d4d4d"],
}


## Relevo de cada piso: textura, metros por repetição, força, escurecimento e (mapas mat_*) variação de aspereza.
const RELIEF := {
	1: ["mat_borracha", 0.30, 0.6, 0.35, 0.12], 2: ["grama", 0.62, 0.95, 0.75], 3: ["mat_taco", 1.0, 1.0, 0.0], 4: ["areia", 1.9, 0.75, 0.35],
	5: ["mat_concreto", 1.5, 0.6, 0.3, 0.2], 6: ["foto_terra", 1.7, 0.9, 0.55, 0.1], 7: ["mat_tatame", 0.20, 0.38, 0.25, 0.12],
	8: ["mat_sintetico", 0.30, 0.22, 0.16, 0.12], 9: ["grama", 1.1, 1.0, 0.8], 10: ["mat_sintetico", 0.22, 0.4, 0.22, 0.16],
	11: ["mat_asfalto", 0.45, 0.85, 0.45, 0.2],
}


## Cor de foto por cima do tom do piso (tools/content/pack_cor.py): [mapa, metros por repetição, força]. Do nível Médio para cima.
const CORES := {4: ["cor_areia", 2.2, 0.42], 5: ["cor_concreto", 2.4, 0.75], 6: ["cor_terra", 1.8, 0.85], 9: ["cor_mato", 2.0, 0.62], 11: ["cor_asfalto", 2.2, 0.85]}


static func floor_mat(kind: String, over: Dictionary = {}) -> ShaderMaterial:
	if _floor_shader == null:
		_floor_shader = load("res://assets/shaders/floor.gdshader")
	var d: Array = FLOORS[kind]
	var m := ShaderMaterial.new()
	m.shader = _floor_shader
	m.set_shader_parameter("kind", d[0])
	m.set_shader_parameter("col", Color.html(d[1]))
	m.set_shader_parameter("col2", Color.html(d[2]))
	if d[0] == 2:
		m.set_shader_parameter("field_noise", Grass.field_noise())
	if RELIEF.has(d[0]):
		var rl: Array = RELIEF[d[0]]
		var relief: String = rl[0]
		# Os mapas fotográficos de 1K só entram no cache quando a cena os usa.
		if Gfx.at(Gfx.ALTA) and d[0] in [3, 5]:
			relief = "foto_taco" if d[0] == 3 else "foto_concreto"
			m.set_shader_parameter("photo", true)
		m.set_shader_parameter("relevo", Build.relief(relief))
		m.set_shader_parameter("rel_m", rl[1])
		m.set_shader_parameter("rel_k", rl[2])
		m.set_shader_parameter("rel_a", rl[3])
		if rl.size() > 4:
			m.set_shader_parameter("rel_r", rl[4])
	if CORES.has(d[0]) and Gfx.at(Gfx.MEDIA):
		var cf: Array = CORES[d[0]]
		m.set_shader_parameter("cor_foto", Build.relief(cf[0]))
		m.set_shader_parameter("cor_m", cf[1])
		m.set_shader_parameter("cor_k", cf[2])
	for k: String in over:
		m.set_shader_parameter(k, over[k])
	for k: String in ["col", "col2"]:
		var c: Color = m.get_shader_parameter(k)
		c = c.darkened(0.13) if kind == "madeira" else pigment(c)      # madeira só escurece: o verniz precisa de contraste
		m.set_shader_parameter(k, turf(c) if kind in ["grama", "mato"] else c)
	return m


## Verde de capim de verdade: puxa para o amarelo e escurece. Tinta sobre a grama (roxo, azul) fica como está.
static func turf(c: Color) -> Color:
	var g := c.h * 360.0
	if g < 65.0 or g > 165.0:
		return c
	return Color.from_hsv((101.0 + (g - 100.0) * 0.25) / 360.0, clampf(c.s * 0.95, 0.34, 0.52), minf(c.v * 0.98, 0.42), c.a)


## Cor que uma tinta, borracha ou lona de verdade consegue ter: nada reflete mais de 80% da luz nem é cor pura.
## Segura a saturação e o brilho das cores pedidas pelas provas, para o piso não parecer de plástico.
static func pigment(c: Color) -> Color:
	var s := c.s
	if s > 0.42:
		s = 0.42 + (s - 0.42) * 0.62
	var v := minf(c.v, 0.90)
	return Color.from_hsv(c.h, s, v * lerpf(1.0, 0.90, smoothstep(0.35, 0.8, c.s)), c.a)


static func ground(parent: Node3D, kind: String, size: Vector2, pos := Vector3.ZERO, over: Dictionary = {}) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size
	if kind == "areia" and Sport.draw_anim:
		pm.subdivide_width = clampi(int(size.x / 2.6), 4, 360)
		pm.subdivide_depth = clampi(int(size.y / 2.6), 4, 360)
	mi.mesh = pm
	if kind == "grama" and parent is Sport and is_zero_approx(pos.y) and not over.has("corte"):
		over = Grass.cut_options(parent.rng.seed,over)
	mi.material_override = floor_mat(kind, Grass.prep(kind, pos.y, over))
	mi.position = pos
	# Somente pisos que contêm o centro da prova influenciam o rebote.
	# Um canteiro lateral ou a área atrás da arquibancada não altera a cor.
	if absf(pos.x) <= size.x * 0.5 and absf(pos.z) <= size.y * 0.5 and (absf(pos.y) <= 0.15 or kind == "tatame"):
		var lights := parent.get_node_or_null("Luzes") as Lights
		if lights != null:
			lights.surface(mi.material_override as ShaderMaterial, pos.y)
	if parent is Sport and Sport.draw_anim and is_zero_approx(pos.x) and is_zero_approx(pos.z):
		var gym := kind=="lona" and str(parent.ev.get("p",{}).get("tipo","")) in ["solo","fita"]
		if kind=="tatame" or gym:
			if parent.cushion == null:
				parent.cushion = Sport.Padding.new()
			parent.cushion.bind(mi,gym)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	var h := size * 0.5
	var c := Vector2(pos.x, pos.z)
	Grass.add(mi, PackedVector2Array([c - h, c + Vector2(h.x, -h.y), c + h, c + Vector2(-h.x, h.y)]), pos.y)
	return mi


## Grama alta com lâminas 3D sobre uma malha própria de piso (margem de estrada, trilha): alt em metros.
static func grass3d(mi: MeshInstance3D, alt: float) -> void:
	var m := mi.material_override as ShaderMaterial
	if m == null or not Grass.on():
		return
	m.set_shader_parameter("alt", alt)
	m.set_shader_parameter("cel", clampf(alt * 0.55, 0.014, 0.05))
	Grass.shells(mi, m)


## Abre um buraco retangular em todos os pisos já criados (a caixa de areia fica abaixo do gramado).
static func hole(parent: Node, r: Rect2) -> void:
	for c in parent.get_children():
		if c is MeshInstance3D:
			var m := (c as MeshInstance3D).material_override as ShaderMaterial
			if m != null and m.shader == _floor_shader:
				m.set_shader_parameter("furo", Vector4(r.position.x, r.position.y, r.end.x, r.end.y))
		elif c is MultiMeshInstance3D:
			var g := (c as MultiMeshInstance3D).material_override as ShaderMaterial
			if g != null and (g.shader == Grass.shader() or c is Grass.Turf):
				g.set_shader_parameter("furo", Vector4(r.position.x, r.position.y, r.end.x, r.end.y))
		if c.get_child_count() > 0:
			hole(c, r)


## Polígono de piso (contorno em XZ).
static func patch(parent: Node3D, kind: String, poly: PackedVector2Array, y: float, over: Dictionary = {}) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var idx := Geometry2D.triangulate_polygon(poly)
	for t in range(0, idx.size(), 3):
		var a := poly[idx[t]]
		var b := poly[idx[t + 1]]
		var c := poly[idx[t + 2]]
		if (b - a).cross(c - a) < 0.0:
			var q := b
			b = c
			c = q
		for p: Vector2 in [a, b, c]:
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(p.x, y, p.y))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = floor_mat(kind, Grass.prep(kind, y, over))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	Grass.add(mi, poly, y)
	return mi


## Linhas pintadas. Cada item: ["l", x0, z0, x1, z1] reta, ["r", x0, z0, x1, z1] retângulo,
## ["c", x, z, raio, ang0, ang1] arco em graus, ["d", x, z, raio] disco cheio, ["f", x0, z0, x1, z1] retângulo cheio.
static func lines(parent: Node3D, items: Array, w := 0.05, color := Color.WHITE, y := 0.004) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := func(a: Vector2, b: Vector2, ww: float) -> void:
		var d := (b - a).normalized()
		var s := Vector2(-d.y, d.x) * ww * 0.5
		var e := Vector2.ZERO
		# UV: distância ao eixo da faixa e meia largura, para a borda da tinta sair irregular (line.gdshader)
		var hw := ww * 0.5
		var q := [[a - s - e, -hw], [b + s + e, hw], [b - s + e, -hw], [a - s - e, -hw], [a + s - e, hw], [b + s + e, hw]]
		for k: Array in q:
			var p: Vector2 = k[0]
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(float(k[1]), hw))
			st.set_uv2(Vector2(-d.y, d.x))
			st.add_vertex(Vector3(p.x, y, p.y))
	for it: Array in items:
		match str(it[0]):
			"l":
				seg.call(Vector2(it[1], it[2]), Vector2(it[3], it[4]), w)
			"r":
				var x0 := float(it[1])
				var z0 := float(it[2])
				var x1 := float(it[3])
				var z1 := float(it[4])
				var h := w * 0.5
				seg.call(Vector2(x0 - h, z0), Vector2(x1 + h, z0), w)
				seg.call(Vector2(x0 - h, z1), Vector2(x1 + h, z1), w)
				seg.call(Vector2(x0, z0), Vector2(x0, z1), w)
				seg.call(Vector2(x1, z0), Vector2(x1, z1), w)
			"f":
				var cy := (float(it[2]) + float(it[4])) * 0.5
				seg.call(Vector2(it[1], cy), Vector2(it[3], cy), absf(float(it[4]) - float(it[2])))
			"c", "d":
				var c := Vector2(it[1], it[2])
				var r := float(it[3])
				var a0 := deg_to_rad(float(it[4]) if it.size() > 4 else 0.0)
				var a1 := deg_to_rad(float(it[5]) if it.size() > 5 else 360.0)
				var n := maxi(8, int(absf(a1 - a0) * (6.0 + sqrt(r) * 4.0)))
				for i in n:
					var t0 := a0 + (a1 - a0) * i / n
					var t1 := a0 + (a1 - a0) * (i + 1) / n
					var p0 := Vector2(cos(t0), sin(t0))
					var p1 := Vector2(cos(t1), sin(t1))
					if str(it[0]) == "c":
						var q := [c + p0 * (r - w * 0.5), c + p0 * (r + w * 0.5), c + p1 * (r + w * 0.5), c + p1 * (r - w * 0.5)]
						var us := [-w * 0.5, w * 0.5, w * 0.5, -w * 0.5]
						for k: int in [0, 1, 2, 0, 2, 3]:
							st.set_normal(Vector3.UP)
							st.set_uv(Vector2(us[k], w * 0.5))
							st.set_uv2(p0 if k < 2 else p1)
							st.add_vertex(Vector3(q[k].x, y, q[k].y))
					else:
						var ud := [0.0, r, r]
						var pd := [c, c + p0 * r, c + p1 * r]
						for k in 3:
							st.set_normal(Vector3.UP)
							st.set_uv(Vector2(ud[k], r))
							st.set_uv2(Vector2.ZERO)
							st.add_vertex(Vector3(pd[k].x, y, pd[k].y))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/line.gdshader")
	m.set_shader_parameter("col", color)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	# no gramado, a tinta fica nas lâminas: as cascas da linha repetem a grama de baixo, pintadas
	if not items.is_empty() and Grass.on():
		var f: Array = items[0]
		Grass.paint(mi, parent, Vector2(f[1], f[2]) if str(f[0]) != "r" else Vector2(f[1], (float(f[2]) + float(f[4])) * 0.5), y, color)
	return mi


static func water(parent: Node3D, size: Vector2, pos: Vector3, over: Dictionary = {}, div := 0.6) -> ShaderMaterial:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size
	pm.subdivide_width = clampi(int(size.x / div), 1, 220)
	pm.subdivide_depth = clampi(int(size.y / div), 1, 220)
	mi.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/water.gdshader")
	m.set_shader_parameter("optical",Gfx.at(Gfx.ALTA))
	for k: String in over:
		m.set_shader_parameter(k, over[k])
	mi.material_override = m
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return m


# ------------------------------------------------------------------ público

static func hype(v: float) -> void:
	RenderingServer.global_shader_parameter_set("crowd_hype", v)


## Corpos do público (gerados por tools/gen_crowd.gd a partir do corpo dos atletas).
static func _people() -> Array:
	if _persons.is_empty():
		var pal := PackedColorArray()
		for c: String in CROWD_PAL:
			pal.append(Color.html(c))
		for i in 8:
			var m := ShaderMaterial.new()
			m.shader = load("res://assets/shaders/crowd.gdshader")
			m.set_shader_parameter("poses", load("res://assets/publico/poses%d.res" % i))
			m.set_shader_parameter("pal", pal)
			_persons.append([load("res://assets/publico/pessoa%d.res" % i), m])
	return _persons


## O canal COLOR dos corpos codifica parte, luz e coordenadas da roupa.
## No OpenGL um MultiMesh sem cor pode multiplicar esses dados por zero.
static func audience_instances(mesh: ArrayMesh, count: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = RenderingServer.get_current_rendering_method() == "gl_compatibility"
	mm.mesh = mesh
	mm.instance_count = count
	if mm.use_colors:
		for i in count:
			mm.set_instance_color(i, Color.WHITE)
	return mm


static func _chair_mesh() -> ArrayMesh:
	if _chair == null:
		var b := Build.new()
		b.color(Color.WHITE, 0.45)
		b.tube([Vector3(0, 0.05, 0.20), Vector3(0, 0.03, 0.10), Vector3(0, 0.03, -0.10), Vector3(0, 0.08, -0.17), Vector3(0, 0.24, -0.215), Vector3(0, 0.40, -0.235)], 0.018, 4)
		var pr := [Vector2(0.21, 0.055), Vector2(0.12, 0.03), Vector2(-0.10, 0.03), Vector2(-0.17, 0.08), Vector2(-0.215, 0.24), Vector2(-0.24, 0.42)]
		for i in pr.size() - 1:
			var p: Vector2 = pr[i]
			var q: Vector2 = pr[i + 1]
			b.quad(Vector3(-0.22, p.y, p.x), Vector3(-0.22, q.y, q.x), Vector3(0.22, q.y, q.x), Vector3(0.22, p.y, p.x))
			b.quad(Vector3(0.22, p.y - 0.02, p.x - 0.01), Vector3(0.22, q.y - 0.02, q.x - 0.02), Vector3(-0.22, q.y - 0.02, q.x - 0.02), Vector3(-0.22, p.y - 0.02, p.x - 0.01))
		b.color(Color(0.35, 0.36, 0.40), 0.5)
		b.box(Vector3(0, -0.14, -0.05), Vector3(0.05, 0.32, 0.06))
		# de longe: assento e encosto lisos com o pé; mais longe ainda, só as duas chapas
		var longe := []
		for k in 2:
			var c := Build.new()
			c.sharp = true
			c.color(Color.WHITE, 0.45)
			for i: Array in ([[0, 2], [2, 3], [3, 5]] if k == 0 else [[0, 3], [3, 5]]):
				var p: Vector2 = pr[i[0]]
				var q: Vector2 = pr[i[1]]
				c.quad(Vector3(-0.22, p.y, p.x), Vector3(-0.22, q.y, q.x), Vector3(0.22, q.y, q.x), Vector3(0.22, p.y, p.x))
				if k == 0:
					c.quad(Vector3(0.22, p.y - 0.02, p.x - 0.01), Vector3(0.22, q.y - 0.02, q.x - 0.02), Vector3(-0.22, q.y - 0.02, q.x - 0.02), Vector3(-0.22, p.y - 0.02, p.x - 0.01))
			if k == 0:
				c.color(Color(0.35, 0.36, 0.40), 0.5)
				c.box(Vector3(0, -0.14, -0.05), Vector3(0.05, 0.32, 0.06))
			longe.append([c.mesh(), 0.012 if k == 0 else 0.06])
		_chair = Build.com_longe(b.mesh(), longe)
	return _chair


## Cadeiras guardadas por _stand_part, desenhadas em blocos.
static func _flush_chairs(parent: Node3D) -> void:
	for v: MeshInstance3D in _voms:
		v.visibility_range_begin = 11.0
		v.visibility_range_begin_margin = 1.5
		v.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		parent.add_child(v)
	_voms = []
	var by: Dictionary = {}
	for c: Array in _chairs:
		var o: Vector3 = (c[0] as Transform3D).origin
		var key := Vector2i(int(floorf(o.x / 30.0)), int(floorf(o.z / 30.0)))
		if not by.has(key):
			by[key] = []
		by[key].append(c)
	_chairs.clear()
	for key: Vector2i in by:
		var list: Array = by[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _chair_mesh()
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i][0])
			mm.set_instance_color(i, list[i][1])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = Build.material()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# A ferragem sob o assento sai antes do encosto e da pessoa.
		mi.lod_bias = float(Gfx.pick([0.45, 0.56, 0.67, 0.84, 1.0]))
		parent.add_child(mi)


## Países da prova que usa este cenário (o do jogador primeiro), para vestir a torcida e escolher as bandeiras.
static func nations(parent: Node) -> Array:
	var out: Array = []
	var sp := Grass._scene(parent)
	# Em campo há só dois países, mesmo se a chave inteira está em people.
	if sp is TeamSport and sp.kind == "futebol" and sp.pitch == "campo" and sp.me >= 0 and sp.foe >= 0 and sp.people.size() > maxi(sp.me, sp.foe):
		return [str(sp.P().pais), str(sp.foe_p().pais)]
	if sp is Sport:
		for turn in 2:
			for p: Variant in (sp as Sport).people:
				if p is Dictionary and (p as Dictionary).has("pais") and (turn == 1 or bool((p as Dictionary).get("eu", false))):
					var cd := str((p as Dictionary)["pais"])
					if not out.has(cd):
						out.append(cd)
	return out


## Duas cores de torcida por país (até quatro países) nos materiais do público.
static func _dress(codes: Array) -> void:
	var cols := PackedColorArray()
	for cd: String in codes.slice(0, 4):
		for c: Dictionary in DB.countries:
			if str(c["cod"]) == cd:
				var l: Array = c["cores"]
				cols.append(Color.html(str(l[0])))
				cols.append(Color.html(str(l[1 if l.size() > 1 else 0])))
	var n := cols.size() / 2
	while cols.size() < 8:
		cols.append(Color.WHITE)
	for q: Array in _people():
		(q[1] as ShaderMaterial).set_shader_parameter("time_cor", cols)
		(q[1] as ShaderMaterial).set_shader_parameter("times", n)
		(q[1] as ShaderMaterial).set_shader_parameter("support", 0.0)
		(q[1] as ShaderMaterial).set_shader_parameter("calm", Hud.calm)


## Muda o uniforme e as bandeiras de mão e guarda-corpo na troca de
## adversário. Os materiais das bandeiras duram apenas a cena atual.
static func football_stands(g: TeamSport) -> void:
	if _persons.is_empty() or publico <= 0.0:
		return
	var codes := nations(g)
	if codes.size() != 2:
		return
	_dress(codes)
	var visitor := flag_tex(codes[1])
	for material: Material in g.get_meta("visitor_flags", []):
		if material is StandardMaterial3D:
			material.albedo_texture = visitor
		elif material is ShaderMaterial:
			material.set_shader_parameter("tex", visitor)


static func _visitor_flag(parent: Node, material: Material) -> void:
	var scene := Grass._scene(parent)
	if scene is TeamSport and scene.kind == "futebol" and scene.pitch == "campo":
		if not scene.has_meta("visitor_flags"):
			scene.set_meta("visitor_flags", [])
		var flags_: Array = scene.get_meta("visitor_flags")
		flags_.append(material)


## Atualiza os oito materiais somente na mudança de lance.
static func crowd_support(value: float) -> void:
	for q: Array in _persons:
		(q[1] as ShaderMaterial).set_shader_parameter("support", value)


## Roupa de praia na torcida e em volta: bermuda, regata, biquíni e pé no chão. O céu de cada prova desliga.
static func verao(liga: bool) -> void:
	for q: Array in _people():
		(q[1] as ShaderMaterial).set_shader_parameter("verao", 1.0 if liga else 0.0)


## Bandeira de mão: haste e pano com subdivisões para tremular (bandeirinha.gdshader).
static func _hand_flag() -> ArrayMesh:
	if _hflag == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var quad := func(x0: float, y0: float, x1: float, y1: float, u0: float, u1: float, a: float) -> void:
			var q := [[x0, y0, u0, 1.0], [x1, y0, u1, 1.0], [x1, y1, u1, 0.0], [x0, y1, u0, 0.0]]
			for k: int in [0, 1, 2, 0, 2, 3]:
				st.set_color(Color(1, 1, 1, a))
				st.set_uv(Vector2(q[k][2], q[k][3]))
				st.set_normal(Vector3.BACK)
				st.add_vertex(Vector3(q[k][0], q[k][1], 0))
		quad.call(-0.012, 0.0, 0.012, 1.5, 0.0, 0.0, 0.0)
		for i in 6:
			quad.call(0.012 + 0.14 * i, 0.94, 0.012 + 0.14 * (i + 1), 1.5, i / 6.0, (i + 1) / 6.0, 1.0)
		_hflag = st.commit()
	return _hflag


static var _hflag: ArrayMesh
static var _voms: Array = []       # bocas de acesso esperando entrar na cena
static var _drapes: Array = []     # faixas no guarda-corpo: [Transform3D, largura]
static var _empty: FastNoiseLite


## Faixas e bandeiras dos países da prova penduradas no guarda-corpo (lugares guardados por _stand_part).
static func _flush_drapes(parent: Node3D, codes: Array) -> void:
	var list := _drapes
	_drapes = []
	if not Sport.draw_anim or list.is_empty():
		return
	if codes.is_empty():
		codes = DB.countries.slice(0, 6).map(func(c: Dictionary) -> String: return c["cod"])
	# O desenho não precisa de um nó e um material para cada pano. O
	# tecido é único e cada delegação partilha uma textura substituível.
	var groups := {}
	for i in list.size():
		var t: Transform3D = list[i][0]
		var index := (i * 5 + int(absf(t.origin.x))) % mini(codes.size(), 4)
		if not groups.has(index):
			groups[index] = []
		groups[index].append(t.scaled_local(Vector3.ONE * float(list[i][1])))
	var cloth := QuadMesh.new()
	cloth.size = Vector2(1.0, 0.6)
	cloth.subdivide_width = [3, 7, 15][quality]
	cloth.subdivide_depth = [1, 2, 3][quality]
	for index: int in groups:
		var batch: Array = groups[index]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = cloth
		mm.instance_count = batch.size()
		for i in batch.size():
			mm.set_instance_transform(i, batch[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.extra_cull_margin = 0.35
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/guard_rail.gdshader")
		m.set_shader_parameter("tex", flag_tex(codes[index]))
		m.set_shader_parameter("wind", 0.0 if Hud.calm else 1.0)
		if index == 1:
			_visitor_flag(parent, m)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)


## Público nos lugares dados (Transform3D de cada cadeira). foot: gente de pé, sem cadeira.
## Os lugares vazios vêm em manchas (setores mais cheios, fileiras do alto mais vazias), não salpicados por igual.
static var publico := 1.0            # opção: quanto da arquibancada tem gente


static func crowd(parent: Node3D, seats: Array, fill := 0.86, sd := 7, foot := false) -> void:
	_flush_chairs(parent)
	var codes := nations(parent) if Sport.draw_anim else []
	_flush_drapes(parent, codes)
	if not Sport.draw_anim or seats.is_empty():
		return
	_dress(codes)
	if publico <= 0.0 or fill <= 0.0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var f: float = minf(0.985, fill * publico) * float([0.45, 0.75, 1.0][quality])
	if _empty == null:
		_empty = FastNoiseLite.new()
		_empty.frequency = 0.07
	_empty.seed = sd
	var y0 := 1e9
	var y1 := -1e9
	for t: Transform3D in seats:
		y0 = minf(y0, t.origin.y)
		y1 = maxf(y1, t.origin.y)
	var by: Dictionary = {}
	var lights: Array = []
	var hands: Array = []
	var site := Lugares.site_of(parent)
	var phones := bool(Grass._scene(parent).get_meta("crowd_phones", true))
	for t: Transform3D in seats:
		var u := (t.origin.y - y0) / maxf(y1 - y0, 0.5)
		var k := f * (1.06 + 0.42 * _empty.get_noise_2d(t.origin.x, t.origin.z + t.origin.y * 3.0)) * (1.0 - 0.22 * u * u)
		if foot:
			k = f
		if rng.randf() > k:
			continue
		var key := Vector3i(int(floorf(t.origin.x / 30.0)), int(floorf(t.origin.z / 30.0)), rng.randi() % 8)
		if not by.has(key):
			by[key] = []
		by[key].append(t)
		if not foot and quality >= 1:
			var e := rng.randf()
			if e < 0.05:
				if phones and (not Hud.calm or e >= 0.03):
					lights.append([t, e < 0.03])
			elif e < 0.064:
				hands.append(t)
	var ppl := _people()
	for key: Vector3i in by:
		var list: Array = by[key]
		var mm := audience_instances(ppl[key.z][0], list.size())
		for i in list.size():
			var t: Transform3D = list[i]
			var s := rng.randf_range(0.93, 1.05)
			var wd := s * rng.randf_range(0.93, 1.12)
			mm.set_instance_transform(i, Transform3D(t.basis.rotated(Vector3.UP, rng.randf_range(-0.22, 0.22)).scaled(Vector3(wd, s, wd)), t.origin + Vector3.UP * (0.30 * s if foot else 0.0)))
			mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf() * 0.97 * (-1.0 if foot else 1.0), pow(rng.randf(), 1.5), rng.randf()))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = ppl[key.z][1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if foot else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Os setores do fundo simplificam a silhueta antes dos atletas.
		# A equipe em pé junto à pista ainda aparece nos planos fechados.
		mi.lod_bias = float(Gfx.pick([0.50, 0.80, 1.20])) if foot else float(Gfx.pick([0.46, 0.67, 0.89, 1.06, 1.20]))
		parent.add_child(mi)
	# Os celulares só entram nos ginásios e jogos noturnos. Uma semente
	# separada deixa o balanço das bandeiras igual com ou sem flashes.
	if not lights.is_empty():
		var lamp_rng := RandomNumberGenerator.new()
		lamp_rng.seed = 57669 + sd
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		var qm := QuadMesh.new()
		mm.mesh = qm
		mm.instance_count = lights.size()
		for i in lights.size():
			var t: Transform3D = lights[i][0]
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, t * Vector3(lamp_rng.randf_range(-0.12, 0.12), 0.62, 0.30)))
			mm.set_instance_custom_data(i, Color(lamp_rng.randf(), 1.0 if lights[i][1] else 0.0, lamp_rng.randf(), lamp_rng.randf_range(0.5, 1.0)))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/torcida_luz.gdshader")
		if site > 0:
			m.set_shader_parameter("accent", Lugares.SEATS[site][1])
		m.set_shader_parameter("calm", Hud.calm)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Os celulares medem no máximo 34 cm. O quad de 1 m já cobre
		# o giro de frente para a lente com essa folga na profundidade.
		mi.extra_cull_margin = 0.20
		parent.add_child(mi)
	if not hands.is_empty() and not codes.is_empty():
		var nc := mini(codes.size(), 3)
		for c in nc:
			var part: Array = []
			for i in range(c, hands.size(), nc + 1):
				part.append(hands[i])
			if c == 0:
				for i in range(nc, hands.size(), nc + 1):
					part.append(hands[i])
			if part.is_empty():
				continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = _hand_flag()
			mm.instance_count = part.size()
			for i in part.size():
				var t: Transform3D = part[i]
				mm.set_instance_transform(i, Transform3D(t.basis.rotated(Vector3.UP, rng.randf_range(-0.5, 0.5)), t * Vector3(0.26, 0.42, 0.12)))
				mm.set_instance_custom_data(i, Color(rng.randf(), 0, 0, 0))
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			var m := ShaderMaterial.new()
			m.shader = load("res://assets/shaders/bandeirinha.gdshader")
			m.set_shader_parameter("calm", Hud.calm)
			m.set_shader_parameter("tex", flag_tex(codes[c]))
			if c == 1:
				_visitor_flag(parent, m)
			mi.material_override = m
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(mi)


## Seguranças de colete, de pé e de costas para o campo, e voluntários sentados em banquinhos, ao pé da
## arquibancada entre a e b. `back` aponta do campo para a arquibancada.
static func staff(parent: Node3D, a: Vector3, b: Vector3, back: Vector3, sd := 3) -> void:
	var L := a.distance_to(b)
	if L < 18.0 or not Sport.draw_anim:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = sd * 31 + int(L)
	var n := int(L / 14.0)
	var bd := Build.new()
	var ppl := _people()
	var up := Basis(Vector3.UP, atan2(back.x, back.z))
	var down := Basis(Vector3.UP, atan2(-back.x, -back.z))
	var who: Array = []
	for i in n:
		var p := a.lerp(b, (i + 0.5) / n) - back * 1.15
		p.y = a.y
		who.append([Transform3D(up, p + Vector3.UP * 0.30), -2.0])
		if i % 2 == 0 and i < n - 1:
			var q := a.lerp(b, (i + 1.0) / n) - back * 0.95
			q.y = a.y
			bd.color(Color("#2a3048"), 0.6)
			bd.box(q + Vector3.UP * 0.17, Vector3(0.34, 0.34, 0.34), down)
			who.append([Transform3D(down, q + Vector3.UP * 0.30 + down.z * 0.02), 3.0])
	# lixeiras nas pontas e um garrafeiro ao lado de cada voluntário
	for e: float in [0.04, 0.96]:
		var p := a.lerp(b, e) - back * 0.75
		p.y = a.y
		bd.color(Color("#5c6270"), 0.6)
		bd.lathe(p, [[0.19, 0.0], [0.23, 0.62], [0.0, 0.62]], 12)
		bd.color(TEAL if e < 0.5 else GOLD, 0.6)
		bd.lathe(p + Vector3.UP * 0.62, [[0.245, 0.0], [0.245, 0.05], [0.10, 0.11], [0.0, 0.11]], 12)
	for w: Array in who:
		if float(w[1]) > 2.5:
			var p := (w[0] as Transform3D).origin + (w[0] as Transform3D).basis.x * 0.5
			p.y = a.y
			bd.color(Color("#2457c8"), 0.6)
			bd.box(p + Vector3.UP * 0.11, Vector3(0.36, 0.22, 0.26), down)
			bd.color(Color("#e8f4ff"), 0.3)
			for i in 6:
				var q := p + down * Vector3((i % 3 - 1) * 0.10, 0.0, (i / 3 - 0.5) * 0.11)
				bd.cyl(q + Vector3.UP * 0.05, q + Vector3.UP * 0.30, 0.03, 6)
				bd.color(Color("#17c3b2"), 0.4)
				bd.cyl(q + Vector3.UP * 0.30, q + Vector3.UP * 0.33, 0.016, 6)
				bd.color(Color("#e8f4ff"), 0.3)
	parent.add_child(bd.node())
	# Agrupar por modelo dentro da mesma lateral, preservando as posições
	# e os tons originais. O colete continua identificado por pessoa.
	var groups := {}
	for w: Array in who:
		var k := rng.randi() % ppl.size()
		if not groups.has(k):
			groups[k] = []
		groups[k].append([w[0], Color(rng.randf(), w[1], pow(rng.randf(), 1.5), rng.randf())])
	for k: int in groups:
		var group: Array = groups[k]
		var mm := audience_instances(ppl[k][0], group.size())
		for i in group.size():
			mm.set_instance_transform(i, group[i][0])
			mm.set_instance_custom_data(i, group[i][1])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = ppl[k][1]
		parent.add_child(mi)


## Arquibancada reta: a = canto esquerdo da frente, b = canto direito (vistos do público), subindo
## para longe do campo. Devolve os lugares.
static func stand(parent: Node3D, a: Vector3, b: Vector3, rows: int, o: Dictionary = {}) -> Array:
	var site := Lugares.site_of(parent, true)
	o = Lugares.stands(site, o)
	Lights.mark_out(parent, [a, b])
	var bd := Build.new()
	var dir := (b - a).normalized()
	var back := dir.cross(Vector3.UP) if not bool(o.get("inv", false)) else -dir.cross(Vector3.UP)
	var out := _stand_part(bd, a, b, back, back, rows, o)
	# pontas fechadas, estrutura de fundo e, nas grandes, segundo anel com cobertura (ArchOut)
	out.append_array(ArchOut.stand_extra(parent, bd, a, b, back, rows, o))
	if site != 0:
		District.stand(parent, bd, a, b, back, rows, site)
	var nd := bd.node(null, true)
	parent.add_child(nd)
	var dp := back * (rows * float(o.get("depth", 0.82)))
	Grass.cut(nd, PackedVector2Array([Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(b.x + dp.x, b.z + dp.z), Vector2(a.x + dp.x, a.z + dp.z)]))
	if bool(o.get("apoio", true)) and a.y < 0.5:
		staff(parent, a, b, back, int(o.get("seed", 5)))
	# mastros com as bandeiras dos países no alto do fundo da arquibancada
	var wl := a.distance_to(b)
	if bool(o.get("mastros", true)) and rows >= 9 and wl > 20.0 and Sport.draw_anim:
		var codes := nations(parent)
		for c: Dictionary in DB.countries:
			if codes.size() < 12 and not codes.has(c["cod"]):
				codes.append(c["cod"])
		var nf := clampi(int(wl / 7.0), 3, 12)
		var top := a.y + float(o.get("base", 1.1)) - 0.35 + rows * float(o.get("rise", 0.42)) + 1.0
		var ini := a + dp + Vector3.UP * (top - a.y) + (b - a) * (0.5 / nf) + back * 0.25
		var rb := ArchOut.roof_back(a, b, rows, o)       # estádio com cobertura: mastros na borda de trás dela
		if rb.x > 0.0:
			ini = a + back * rb.x + Vector3.UP * (rb.y - a.y) + (b - a) * (0.5 / nf)
		var hold := Node3D.new()
		hold.transform = Transform3D(Basis(Vector3.UP, atan2(-dir.z, dir.x)), Vector3.ZERO)
		parent.add_child(hold)
		var list: Array = []
		for i in nf:
			list.append(codes[(i + int(o.get("seed", 5))) % codes.size()])
		flags(hold, hold.transform.affine_inverse() * ini, hold.transform.basis.inverse() * ((b - a) / nf), list, 5.0)
	if bool(o.get("crowd", true)):
		crowd(parent, out, float(o.get("fill", 0.86)), int(o.get("seed", 5)))
	return out


## Cor de plástico gasto pelo sol, para as cadeiras não gritarem.
static func _mute(c: Color) -> Color:
	# cadeira roxa quase não existe em arena de verdade: a cor da marca vira o azul de estádio
	if c.h > 0.68 and c.h < 0.86 and c.s > 0.3:
		c = Color("#2c4f86")
	var g := c.get_luminance()
	return c.lerp(Color(g, g, g), 0.48).darkened(0.22)


## Vestimenta do muro da frente da arquibancada: painéis de tecido com a identidade do evento, juntas, rodapé e capa de alumínio.
static func _muro(bd: Build, a: Vector3, b: Vector3, h: float, fundo: Vector3) -> void:
	var comp := a.distance_to(b)
	if comp < 6.0 or h < 0.7:
		return
	var d := (b - a) / comp
	var f := -Vector3(fundo.x, 0, fundo.z).normalized()
	var face := Basis(d, Vector3.UP, d.cross(Vector3.UP))
	var n := maxi(2, roundi(comp / 3.2))
	var w := comp / n
	var tons := [Color("#1c3f78"), Color("#1f5f74"), Color("#27366f"), Color("#1c3f78"), Color("#7c3d44")]
	var claros := [Color("#2f8f94"), Color("#3a63b8"), Color("#c8574c"), Color("#c99a3a"), Color("#e0dccf")]
	for i in n:
		var p := a + d * (w * i) + f * 0.012
		var k := (i * 7) % 5
		var y0 := 0.13
		var y1 := h - 0.05
		bd.color(tons[k], 0.85).mat("lona")
		bd.quad(p + d * 0.02 + Vector3.UP * y0, p + d * 0.02 + Vector3.UP * y1, p + d * (w - 0.02) + Vector3.UP * y1, p + d * (w - 0.02) + Vector3.UP * y0)
		# faixas diagonais que atravessam a junta, em dois tons
		for q: Array in [[0.10, 0.34, claros[k]], [0.40, 0.47, claros[(k + 2) % 5]]]:
			var x0 := w * float(q[0])
			var x1 := w * float(q[1])
			var inc := (y1 - y0) * (0.75 if i % 2 == 0 else -0.75)
			var des := maxf(0.0, -inc) + 0.05
			bd.color(q[2], 0.85).mat("lona")
			bd.quad(p + d * (x0 + des) + f * 0.004 + Vector3.UP * y0, p + d * (x0 + des + inc) + f * 0.004 + Vector3.UP * y1, p + d * (x1 + des + inc) + f * 0.004 + Vector3.UP * y1, p + d * (x1 + des) + f * 0.004 + Vector3.UP * y0)
		bd.color(Color("#8d939c"), 0.45).mat("metal_pintado")
		bd.box(p + Vector3.UP * h * 0.5, Vector3(0.03, h, 0.02), face)
	var meio := (a + b) * 0.5
	bd.color(Color("#777b80"), 0.9).mat("concreto")
	bd.box(meio + f * 0.03 + Vector3.UP * 0.06, Vector3(comp, 0.12, 0.08), face)
	bd.color(Color("#c3c7cd"), 0.4).mat("metal_escovado")
	bd.box(meio + f * 0.01 + Vector3.UP * (h + 0.015), Vector3(comp, 0.05, 0.12), face)


static func _stand_part(bd: Build, a: Vector3, b: Vector3, na: Vector3, nb: Vector3, rows: int, o: Dictionary) -> Array:
	var depth := float(o.get("depth", 0.82))
	var rise := float(o.get("rise", 0.42))
	var seat: Color = _mute(o.get("seat", VIOLET))
	var seat2: Color = _mute(o.get("seat2", CORAL))
	var seats: Array = []
	var c1 := Color(0.62, 0.64, 0.68)
	# parede da frente
	bd.color(o.get("wall", NAVY), 0.7)
	var h0 := float(o.get("base", 1.1))
	var fy := float(o.get("piso", 0.0))          # de onde sobe a parede da frente (anel de cima: do balanço)
	var fa := Vector3(a.x, fy, a.z)
	var fb := Vector3(b.x, fy, b.z)
	bd.quad(fa, Vector3(a.x, a.y + h0, a.z), Vector3(b.x, b.y + h0, b.z), fb)
	if fy <= 0.01 and a.y < 0.5 and not o.has("wall") and quality >= 1 and Sport.draw_anim:
		_muro(bd, fa, fb, a.y + h0, (na + nb).normalized())
	var tun: Array = o.get("tunel", [])          # [posição 0..1 ao longo do trecho, meia largura]: túnel dos atletas
	for r in rows:
		var y := a.y + h0 - 0.35 + r * rise
		var a0 := a + na * (r * depth) + Vector3.UP * (y - a.y)
		var b0 := b + nb * (r * depth) + Vector3.UP * (y - b.y)
		var a1 := a0 + na * depth
		var b1 := b0 + nb * depth
		bd.color(c1.darkened(0.12), 0.9)
		bd.quad(a0, a1, b1, b0)
		bd.color(c1.darkened(0.3), 0.9)
		bd.quad(a1, a1 + Vector3.UP * rise, b1 + Vector3.UP * rise, b1)
		# fileira de cadeiras, com corredor de escada a cada 22 lugares
		var m0 := a0.lerp(a1, 0.42)
		var m1 := b0.lerp(b1, 0.42)
		var L := m0.distance_to(m1)
		var d := (m1 - m0).normalized()
		var nn := ((na + nb) * 0.5).normalized()
		var sc := seat if (r / 4) % 2 == 0 else seat2
		var n := int(L / 0.56)
		var face := Basis(Vector3.UP, atan2(-nn.x, -nn.z))
		# boca de acesso (vomitório) a cada dois corredores: um túnel que sai no meio da arquibancada
		var rv := int(rows * 0.38)
		for i in n:
			var im := i % 22
			if not tun.is_empty() and r < 6 and absf(L * (i + 0.5) / n - L * float(tun[0])) < float(tun[1]) + 0.25:
				continue
			if n > 24 and rows >= 12 and r >= rv and r < rv + 5 and ((i + 3) / 22) % 2 == 1 and (im >= 20 or im <= 3) and i + 4 < n and i > 3:
				if im == 0 and r == rv:
					# malha própria: some quando a câmera fica colada nela (câmeras de dentro da arquibancada)
					var vb := Build.new()
					var c := m0 + d * (L * (i + 1.0) / n) - nn * (depth * 0.42)
					vb.color((o.get("wall", NAVY) as Color).lightened(0.16), 0.8)
					vb.box(c + nn * (depth * 2.5) + Vector3.UP * 1.15, Vector3(3.3, 2.3, depth * 5.0), face)
					vb.color(c1.darkened(0.1), 0.85)
					vb.box(c + nn * (depth * 2.5) + Vector3.UP * 2.33, Vector3(3.5, 0.08, depth * 5.0 + 0.1), face)
					for e: float in [-1.0, 1.0]:
						vb.box(c - nn * 0.06 + face.x * (1.28 * e) + Vector3.UP * 1.02, Vector3(0.28, 2.04, 0.1), face)
					vb.color(Color("#0f8a4a"), 0.4)
					vb.glow = 2.0
					vb.box(c - nn * 0.1 + Vector3.UP * 2.17, Vector3(0.72, 0.2, 0.04), face)
					# Setas e luz de balizamento na própria malha do acesso.
					if quality >= 1:
						vb.color(Color("#e2f9eb"), 0.48)
						vb.glow = 1.6
						for side: int in [-1, 1]:
							var middle := c - nn * 0.127 + Vector3.UP * 2.17 + face.x * (side * 0.165)
							vb.box(middle, Vector3(0.022, 0.13, 0.009), face)
							for arm: int in [-1, 1]:
								var angle := face * Basis(Vector3.BACK, -arm * 0.79)
								vb.box(middle + face.x * (0.032 * arm) - Vector3.UP * 0.032, Vector3(0.022, 0.095, 0.009), angle)
						vb.color(Color("#ffc986"), 0.56)
						vb.glow = 1.25
						for side: int in [-1, 1]:
							vb.box(c - nn * 0.123 + face.x * (side * 1.28) + Vector3.UP * 0.27, Vector3(0.16, 0.07, 0.035), face)
					vb.glow = 0.0
					vb.color(Color(0.035, 0.04, 0.055), 1.0)
					vb.box(c - nn * 0.02 + Vector3.UP * 1.02, Vector3(2.2, 2.04, 0.08), face)
					if quality >= 1:
						# Folhas duplas com janelas protegidas e barras antipânico.
						for side: int in [-1, 1]:
							var door := c - nn * 0.077 + face.x * (side * 0.548)
							vb.color(Color("#293245"), 0.54)
							vb.box(door + Vector3.UP * 1.025, Vector3(1.078, 2.017, 0.032), face)
							vb.color(Color("#596274"), 0.36)
							vb.box(door + Vector3.UP * 1.55, Vector3(0.65, 0.52, 0.039), face)
							vb.box(door + Vector3.UP * 0.16, Vector3(1.025, 0.26, 0.039), face)
							vb.color(Color("#142331"), 0.14)
							vb.box(door + Vector3.UP * 1.55, Vector3(0.604, 0.473, 0.047), face)
							vb.color(Color("#adb2ba"), 0.29)
							vb.box(door + Vector3.UP * 0.99 - nn * 0.041, Vector3(0.871, 0.078, 0.067), face)
					vb.color(o.get("wall", NAVY), 0.7)
					vb.box(c - nn * 0.04 + Vector3.UP * 2.17, Vector3(3.3, 0.26, 0.06), face)
					vb.color(Color(0.82, 0.84, 0.88), 0.3)
					var e0 := c - face.x * 1.6 + Vector3.UP * 2.3
					var e1 := c + face.x * 1.6 + Vector3.UP * 2.3
					for hh: float in [0.5, 0.95]:
						vb.tube([e0 + Vector3.UP * hh, e1 + Vector3.UP * hh], 0.02, 5)
					for k in 4:
						var q := e0.lerp(e1, k / 3.0)
						vb.cyl(q, q + Vector3.UP * 0.95, 0.018, 5)
					_voms.append(vb.node(null, true))
				continue
			if n > 24 and i % 22 in [0, 1]:
				if i % 22 == 0:
					var c := m0 + d * (L * (i + 1.0) / n)
					var w := L / n * 1.8
					# corrimão no meio da escada: um poste a cada dois degraus e o tubo acompanhando a subida
					if r < rows - 1:
						bd.color(Color(0.80, 0.82, 0.86), 0.3)
						var hr := c + nn * (depth * 0.1) + Vector3.UP * 0.82
						bd.tube([hr, hr + nn * depth + Vector3.UP * rise], 0.016, 5)
						if r % 2 == 0:
							bd.cyl(hr - Vector3.UP * 0.82, hr, 0.014, 5)
					bd.color(c1.darkened(0.02), 0.85)
					bd.box(c + nn * (depth * 0.33) + Vector3.UP * rise * 0.25, Vector3(w, rise * 0.5, depth * 0.5), face)
					bd.color(Color("#ffd23d"), 0.7)
					bd.box(c + nn * (depth * 0.085) + Vector3.UP * (rise * 0.5 + 0.004), Vector3(w, 0.008, 0.05), face)
					bd.box(c - nn * (depth * 0.40) + Vector3.UP * 0.004, Vector3(w, 0.008, 0.05), face)
				continue
			var t := Transform3D(face, m0 + d * (L * (i + 0.5) / n) + nn * 0.2 + Vector3.UP * 0.3)
			_chairs.append([t, sc.lerp(sc.darkened(0.25), fmod(i * 0.618, 1.0) * 0.5)])
			seats.append(t)
	# guarda-corpo na frente
	bd.color(Color(0.82, 0.84, 0.88), 0.3)
	var ra := a + Vector3.UP * h0
	var rb := b + Vector3.UP * h0
	for hh: float in [0.10, 0.34]:
		bd.tube([ra + Vector3.UP * hh, rb + Vector3.UP * hh], 0.02, 6)
	var np := maxi(1, int(ra.distance_to(rb) / 2.2))
	for i in np + 1:
		var q := ra.lerp(rb, i / float(np))
		bd.cyl(q - Vector3.UP * 0.1, q + Vector3.UP * 0.34, 0.018, 6)
	# faixas da torcida penduradas no guarda-corpo, espaçadas sem regra
	var wl := ra.distance_to(rb)
	var nrm := -((na + nb) * 0.5).normalized()
	var dk := 0
	var dx := 3.0 + fposmod(a.x * 0.37 + a.z * 0.61, 5.0)
	while dx < wl - 3.0 and bool(o.get("faixas", true)):
		var dw := 1.2 + fposmod(dx * 0.73, 1.0) * 0.5
		var dc := ra.lerp(rb, dx / wl) + Vector3.UP * (0.34 - dw * 0.3) + nrm * 0.06
		_drapes.append([Transform3D(Basis(Vector3.UP, atan2(nrm.x, nrm.z)).rotated(nrm, (fposmod(dx * 1.9, 1.0) - 0.5) * 0.05), dc), dw])
		dx += 8.0 + fposmod(dx * 3.17 + dk, 9.0)
		dk += 1
	# fundo
	bd.color(o.get("wall", NAVY), 0.7)
	var ty := a.y + h0 - 0.35 + rows * rise
	var ta := a + na * (rows * depth)
	var tb := b + nb * (rows * depth)
	var by := float(o.get("piso_fundo", 0.0))
	bd.quad(Vector3(ta.x, by, ta.z), Vector3(ta.x, ty + 1.0, ta.z), Vector3(tb.x, ty + 1.0, tb.z), Vector3(tb.x, by, tb.z))
	return seats


## Anel de estádio em volta de um oval (retas de comprimento 2*L em X e curvas de raio R em Z): ver ArchOut.bowl.
## o: base, depth, rise, seat, seat2, fill, segs, skip, roof (cobertura em balanço), anel2 (fileiras do anel de
## cima; 0 = sem), teloes, pira (peristilo com pira na cabeceira de x negativo), tunel, placas.
static func bowl(parent: Node3D, L: float, R: float, rows: int, o: Dictionary = {}) -> void:
	ArchOut.bowl(parent, L, R, rows, o)


## Material das placas de LED, um só para o jogo inteiro (as faixas das arquibancadas usam o mesmo).
static func board_mat() -> ShaderMaterial:
	if _board_mat == null:
		var img := MhBase._image("res://assets/ui/placas.png")
		img.generate_mipmaps()
		_boards = ImageTexture.create_from_image(img)
		_board_mat = ShaderMaterial.new()
		_board_mat.shader = load("res://assets/shaders/placa_led.gdshader")
		_board_mat.set_shader_parameter("tex", _boards)
		_board_mat.set_shader_parameter("ads", load("res://assets/marcas/arena.svg"))
	return _board_mat


## Placas de LED da identidade dos jogos ao longo de uma linha (placa_led.gdshader): gabinetes de alumínio com emenda,
## perfil de cima, rodapé e mão-francesa atrás; brilho próprio e troca de anúncio. A imagem olha para (b - a) x cima:
## quem vai de a para b tem o público da placa à direita. two: placa vista dos dois lados.
static func boards(parent: Node3D, a: Vector3, b: Vector3, h := 0.9, row := 0, two := false) -> void:
	var L := a.distance_to(b)
	if L < 0.05:
		return
	var unit := h * 16.0
	var n := maxi(1, int(ceilf(L / unit - 0.001)))
	var d := (b - a) / L
	var frente := d.cross(Vector3.UP)
	var pe := 0.045 if h > 0.6 else 0.02           # a tela não encosta no chão
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for lado in (2 if two else 1):
		var nrm := frente if lado == 0 else -frente
		var o := a if lado == 0 else b
		var e := d if lado == 0 else -d
		var solta := nrm * (0.052 if two else 0.0)
		for i in n:
			var x0 := i * unit
			var x1 := minf((i + 1) * unit, L)
			var u1 := (x1 - x0) / unit
			var rw := float(posmod(row + i + lado * 5, 12))
			var p := [o + e * x0 + Vector3.UP * pe, o + e * x1 + Vector3.UP * pe, o + e * x1 + Vector3.UP * h, o + e * x0 + Vector3.UP * h]
			var uv := [Vector2(0, rw + 0.999), Vector2(u1, rw + 0.999), Vector2(u1, rw + 0.001), Vector2(0, rw + 0.001)]
			var mt := [Vector2(x0, 0), Vector2(x1, 0), Vector2(x1, h - pe), Vector2(x0, h - pe)]
			for k: int in [0, 2, 1, 0, 3, 2]:
				st.set_color(Color.WHITE)
				st.set_normal(nrm)
				st.set_uv(uv[k])
				st.set_uv2(mt[k])
				st.add_vertex(p[k] + solta)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = board_mat()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	_board_frame(parent, a, d, frente, L, h, two)


## A armação das placas. O gabinete padrão tem 96 cm; a mão-francesa entra a cada dois, só em placa apoiada no chão.
static func _board_frame(parent: Node3D, a: Vector3, d: Vector3, frente: Vector3, L: float, h: float, two: bool) -> void:
	var f := Build.new()
	var bas := Basis(d, Vector3.UP, frente)
	var meio := a + d * L * 0.5
	var fundo := 0.10
	var eixo := 0.0 if two else -fundo * 0.5 - 0.003
	var at := func(x: float, y: float, z: float) -> Vector3: return a + d * x + Vector3.UP * y + frente * z
	f.color(Color("#15181d"), 0.5).mat("metal_pintado")
	f.box(meio + Vector3.UP * (h * 0.5 + 0.01) + frente * eixo, Vector3(L, h - 0.03, fundo), bas)
	f.color(Color("#aeb4bb"), 0.34).mat("metal_escovado")
	f.box(meio + Vector3.UP * (h + 0.012) + frente * (eixo + 0.004), Vector3(L + 0.02, 0.028, fundo + 0.022), bas)
	f.color(Color("#0c0d10"), 0.85).mat("borracha")
	f.box(meio + Vector3.UP * 0.021 + frente * (eixo + 0.004), Vector3(L, 0.042, fundo + 0.016), bas)
	if quality >= 1:
		var n := maxi(1, int(roundf(L / 0.96)))
		var passo := L / n
		f.color(Color("#8f969e"), 0.36).mat("metal_escovado")
		for x: float in [0.0, L]:
			f.box(at.call(x, h * 0.5, eixo + 0.004), Vector3(0.018, h, fundo + 0.020), bas)
		if not two:
			for i in n + 1:
				# travessa do gabinete e trava rápida
				f.box(at.call(i * passo, h * 0.5, -fundo - 0.009), Vector3(0.036, h - 0.06, 0.014), bas)
			if quality >= 2:
				f.color(Color("#0a0b0d"), 0.6).mat("plastico")
				for i in n:
					f.rbox(at.call((i + 0.5) * passo, h * 0.54, -fundo - 0.016), Vector3(0.40, h * 0.30, 0.030), 0.008, bas)
				if a.y < 0.10:
					f.color(Color("#8f969e"), 0.4).mat("metal_pintado")
					for i in range(0, n + 1, 2):
						var x := clampf(i * passo, 0.05, L - 0.05)
						f.beam(at.call(x, h * 0.82, -fundo - 0.01), at.call(x, 0.02, -fundo - 0.40), 0.028, 0.028, d)
						f.box(at.call(x, 0.010, -fundo - 0.23), Vector3(0.07, 0.018, 0.46), bas)
	parent.add_child(f.node())


static var _board_mat: ShaderMaterial
static var _flag_mats := {}


static func flag_tex(code: String) -> Texture2D:
	return load("res://assets/flags/%s.svg" % code)


## Mastros com bandeiras em fila: base, ponteira dourada, adriça e pano que tremula.
static func flags(parent: Node3D, a: Vector3, step: Vector3, codes: Array, h := 7.0) -> void:
	var b := Build.new()
	for i in codes.size():
		var p := a + step * i
		b.color(Color(0.85, 0.87, 0.9), 0.35)
		b.tube([p, p + Vector3.UP * h * 0.5, p + Vector3.UP * h], [0.06, 0.05, 0.035], 7)
		b.color(Color(0.45, 0.47, 0.52), 0.6)
		b.cyl(p, p + Vector3.UP * 0.12, 0.13, 10)
		b.color(Color("#e8b93a"), 0.25)
		b.ball(p + Vector3.UP * (h + 0.05), 0.075, 8)
		b.color(Color(0.92, 0.92, 0.9), 0.8)
		b.cyl(p + Vector3(0.05, 1.0, 0), p + Vector3(0.05, h - 0.05, 0), 0.006, 4)
		var cd := str(codes[i])
		if not _flag_mats.has(cd):
			var m := ShaderMaterial.new()
			m.shader = load("res://assets/shaders/flag.gdshader")
			m.set_shader_parameter("tex", flag_tex(cd))
			_flag_mats[cd] = m
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(1.8, 1.2) * (h / 7.0)
		qm.subdivide_width = 10
		q.mesh = qm
		q.material_override = _flag_mats[cd]
		q.position = p + Vector3(0.95 * h / 7.0, h - 0.68 * h / 7.0, 0)
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(q)
	parent.add_child(b.node())


static func trees(parent: Node3D, pts: Array, kind := "arvore", sd := 1) -> void:
	Arvores.planta(parent, pts, kind, sd)


## Morros ao longe: relevo de verdade em anel, com mata, capim seco e pedra nas encostas.
## lugar: chave de TERRAS; com céu fotográfico, a paisagem recortada de foto entra no lugar do relevo modelado. A sede escolhida
## manda na paisagem: morro seco no Vale, cidade na Costa e na Baía, serra nos Alpes.
static func hills(parent: Node3D, r := 420.0, h := 60.0, c1 := Color("#5f7a48"), sd := 3, lugar := "cidade", giro := 0.0) -> void:
	var site := Lugares.site_of(parent, true)
	if site != 0:
		lugar = ["cidade", "arido", "cidade", "cidade", "vale"][site]
	if paisagem(lugar, giro, 0.0 if lugar == "mar" else -90.0):
		return
	if site != 0:
		# A crista mais distante multiplica a altura por até três.
		# Preservar o céu acima dos refletores na câmera de campo.
		h = [60.0, 72.0, 19.0, 51.0, 122.0][site]
		c1 = [c1, Color("#aa9758"), Color("#6e854c"), Color("#3c7747"), Color("#2b5650")][site]
		sd += site * 13
	var no := FastNoiseLite.new()
	no.seed = sd
	no.frequency = 0.85 / r
	no.fractal_type = FastNoiseLite.FRACTAL_FBM
	no.fractal_octaves = 5
	no.fractal_gain = 0.42
	no.domain_warp_enabled = true
	no.domain_warp_amplitude = r * 0.22
	no.domain_warp_frequency = 0.6 / r
	var rid := FastNoiseLite.new()
	rid.seed = sd + 5
	rid.frequency = 0.0021 * 420.0 / r
	rid.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	rid.fractal_octaves = 4
	rid.fractal_gain = 0.40
	# grotas: sulcos que descem a encosta e separam as cristas
	var gro := FastNoiseLite.new()
	gro.seed = sd + 9
	gro.frequency = 0.0068 * 420.0 / r
	gro.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	gro.fractal_octaves = 3
	gro.fractal_gain = 0.45
	var na := 420
	var nr := 54
	var P := PackedVector3Array()
	for j in nr + 1:
		var u := j / float(nr)
		var R := r * lerpf(0.92, 3.1, pow(u, 1.25))
		for i in na + 1:
			var a := TAU * (i % na) / na
			var x := cos(a) * R
			var z := sin(a) * R
			var ramp := smoothstep(0.0, 0.34, u) * lerpf(0.8, 3.0, u)
			var k := clampf(no.get_noise_2d(x, z) * 0.5 + 0.55, 0.0, 1.0)
			var y := h * ramp * (0.10 + 0.95 * k * k + 0.34 * k * (rid.get_noise_2d(x, z) * 0.5 + 0.5)) - 6.0
			y -= h * 0.17 * minf(ramp, 1.4) * k * (gro.get_noise_2d(x, z) * 0.5 + 0.5)
			P.append(Vector3(x, y, z))
	var N := PackedVector3Array()
	var I := PackedInt32Array()
	var w := na + 1
	for j in nr + 1:
		for i in w:
			var e := P[j * w + (i + 1) % na] - P[j * w + (i - 1 + na) % na]
			var f := P[mini(j + 1, nr) * w + i] - P[maxi(j - 1, 0) * w + i]
			var n := e.cross(f).normalized()
			N.append(n if n.y > 0.0 else -n)
	for j in nr:
		for i in na:
			var q := j * w + i
			I.append_array(PackedInt32Array([q, q + w, q + 1, q + 1, q + w, q + w + 1]))
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = P
	arr[Mesh.ARRAY_NORMAL] = N
	arr[Mesh.ARRAY_INDEX] = I
	var ms := ArrayMesh.new()
	ms.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = ms
	var haze_distance := maxf(r * 5.0, 2400.0)
	if site > 0:
		haze_distance = [2400.0, 1270.0, 1450.0, 1570.0, 1680.0][site]
	mi.material_override = mata_mat(c1, haze_distance)
	if site == Lugares.ALPS:
		(mi.material_override as ShaderMaterial).set_shader_parameter("snow_line", 119.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


static var _haze := Color("#a8c4e4")


## Mata, capim e pedra dos morros de fundo, com a névoa da hora do dia.
static func mata_mat(c1: Color, dist: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/morro.gdshader")
	m.set_shader_parameter("mata", c1.lerp(Color("#3c6e34"), 0.5).darkened(0.25))
	m.set_shader_parameter("capim", c1.lerp(Color("#93a355"), 0.4))
	m.set_shader_parameter("rocha", Build.relief("foto_rocha"))
	m.set_shader_parameter("longe", _haze)
	m.set_shader_parameter("dist", dist)
	return m


## Prédios ao longe, de formas variadas: torres com recuos, cilíndricas, lâminas com coroamento inclinado, gêmeas
## com passarela, torre sobre embasamento e zigurate; todos com platibanda, casa de máquinas, caixa-d'água ou antena.
static func skyline(parent: Node3D, center: Vector3, width: float, n := 40, sd := 2, hmax := 70.0) -> void:
	var site := Lugares.site_of(parent, true)
	if _paisagem and site != 3:
		return      # a paisagem de foto já tem a cidade; só a Baía de Tóquio mantém as torres na frente dela
	if site != 0:
		n = [40, 16, 21, 52, 12][site]
		hmax = [70.0, 39.0, 57.0, 98.0, 23.0][site]
		sd += site * 7
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var b := Build.new()
	var pal := [Color("#c9c2b4"), Color("#a9afb8"), Color("#8f9aa8"), Color("#d6d2ca"), Color("#9c8a78"), Color("#7f8fa6"), Color("#b9a48c"), Color("#5f6f86"), Color("#d8cdb8")]
	# telhado: platibanda, casa de máquinas, aparelhos de ar e caixa-d'água
	var top := func(p: Vector3, y: float, w: float, d: float, col: Color) -> void:
		b.color(col.darkened(0.18), 0.85)
		b.box(p + Vector3(0, y + 0.35, 0), Vector3(w + 0.5, 0.7, d + 0.5))
		b.color(col.darkened(0.35), 0.9)
		b.box(p + Vector3(0, y + 0.72, 0), Vector3(w - 0.6, 0.06, d - 0.6))
		b.color(Color("#8a8f98"), 0.8)
		b.box(p + Vector3(w * rng.randf_range(-0.2, 0.2), y + 1.9, d * rng.randf_range(-0.2, 0.2)), Vector3(w * 0.32, 2.4, d * 0.3))
		for k in 2 + rng.randi() % 3:
			b.box(p + Vector3(w * rng.randf_range(-0.38, 0.38), y + 1.1, d * rng.randf_range(-0.38, 0.38)), Vector3(1.6, 0.9, 1.1))
		if rng.randf() < 0.5:
			var tp := p + Vector3(w * rng.randf_range(-0.3, 0.3), y + 0.7, d * rng.randf_range(-0.3, 0.3))
			b.color(Color("#6f6a62"), 0.8)
			b.lathe(tp + Vector3.UP * 1.6, [[1.1, 0.0], [1.15, 2.0], [0.0, 2.7]], 10)
			for e: Array in [[-0.7, -0.7], [0.7, -0.7], [-0.7, 0.7], [0.7, 0.7]]:
				b.cyl(tp + Vector3(e[0], 0, e[1]), tp + Vector3(e[0], 1.6, e[1]), 0.07, 4)
	for i in int(n * 1.8):
		var x := (rng.randf() - 0.5) * width
		var mid := exp(-pow(x / (width * 0.20), 2.0))
		var h := rng.randf_range(7, 20) + mid * hmax * rng.randf_range(0.25, 1.15)
		var w := rng.randf_range(10, 20)
		var d := rng.randf_range(10, 20)
		var p := center + Vector3(x, -3, rng.randf_range(-45, 35))
		var col: Color = pal[rng.randi() % pal.size()]
		var kind := rng.randi() % 6
		b.color(col, 0.8)
		if h < 26.0:
			# prédio baixo: bloco (às vezes em L) com marquise e telhado equipado ou de duas águas
			b.box(p + Vector3(0, h * 0.5, 0), Vector3(w, h, d))
			if kind % 2 == 0:
				b.box(p + Vector3(w * 0.55, h * 0.36, d * 0.2), Vector3(w * 0.5, h * 0.72, d * 0.6))
				top.call(p + Vector3(w * 0.55, 0, d * 0.2), h * 0.72, w * 0.5, d * 0.6, col)
			b.color(col.darkened(0.3), 0.8)
			b.box(p + Vector3(0, 4.2, d * 0.5 + 0.6), Vector3(w * 0.9, 0.3, 1.4))
			if kind == 1 or kind == 3:
				b.color(Color("#8a4a3a") if kind == 1 else Color("#5a6068"), 0.85)
				b.at(Transform3D(Basis.IDENTITY, p + Vector3(0, h, 0)))
				b.prism(PackedVector2Array([Vector2(-w * 0.53, 0), Vector2(w * 0.53, 0), Vector2(0, w * 0.28)]), -d * 0.53, d * 0.53)
				b.at(Transform3D.IDENTITY)
			else:
				top.call(p, h, w, d, col)
			continue
		match kind:
			0, 1:
				# torre com recuos e platibanda em cada degrau
				var y := 0.0
				var k := 1.0
				var steps: Array = [0.68, 0.32] if h < 52 else [0.55, 0.27, 0.18]
				for f: float in steps:
					var hh := h * f
					b.color(col, 0.8)
					b.box(p + Vector3(0, y + hh * 0.5, 0), Vector3(w * k, hh, d * k))
					b.color(col.darkened(0.2), 0.85)
					b.box(p + Vector3(0, y + hh + 0.3, 0), Vector3(w * k + 0.5, 0.6, d * k + 0.5))
					# pilastras nos cantos
					for e: Array in [[-1, -1], [1, -1], [-1, 1], [1, 1]]:
						b.box(p + Vector3(w * k * 0.5 * float(e[0]), y + hh * 0.5, d * k * 0.5 * float(e[1])), Vector3(0.9, hh, 0.9))
					y += hh
					k *= 0.74
				b.color(Color("#8a8f98"), 0.6)
				b.cyl(p + Vector3(0, y, 0), p + Vector3(0, y + h * 0.18, 0), 0.35, 5)
				b.box(p + Vector3(0, y + 1.2, 0), Vector3(w * k * 0.8, 2.4, d * k * 0.8))
			2:
				# torre cilíndrica de vidro com anel no topo e pináculo
				var r := minf(w, d) * 0.5
				b.color(col.lerp(Color("#5f7896"), 0.5), 0.5)
				b.cyl(p, p + Vector3(0, h, 0), r, 16)
				b.color(col.darkened(0.25), 0.7)
				b.cyl(p + Vector3(0, h, 0), p + Vector3(0, h + 1.0, 0), r + 0.4, 16)
				b.cyl(p + Vector3(0, h + 1.0, 0), p + Vector3(0, h + 4.5, 0), r * 0.6, 12)
				b.lathe(p + Vector3(0, h + 4.5, 0), [[r * 0.6, 0.0], [r * 0.2, 2.0], [0.12, 2.6], [0.0, 12.0]], 8)
				for f: float in [0.33, 0.66]:
					b.cyl(p + Vector3(0, h * f, 0), p + Vector3(0, h * f + 0.5, 0), r + 0.25, 16)
			3:
				# lâmina com coroamento inclinado
				b.box(p + Vector3(0, h * 0.5, 0), Vector3(w, h, d * 0.6))
				b.at(Transform3D(Basis.IDENTITY, p + Vector3(0, h, 0)))
				b.prism(PackedVector2Array([Vector2(-w * 0.5, 0), Vector2(w * 0.5, 0), Vector2(w * 0.5, h * 0.06), Vector2(-w * 0.5, h * 0.2)]), -d * 0.3, d * 0.3)
				b.at(Transform3D.IDENTITY)
				b.color(col.darkened(0.25), 0.8)
				for e: float in [-1.0, 1.0]:
					b.box(p + Vector3(e * (w * 0.5 + 0.3), h * 0.5, 0), Vector3(0.6, h, d * 0.6 + 0.6))
				b.box(p + Vector3(0, 3.0, 0), Vector3(w + 4.0, 6.0, d + 2.0))
				b.cyl(p + Vector3(-w * 0.4, h, 0), p + Vector3(-w * 0.4, h * 1.32, 0), 0.25, 5)
			4:
				# torres gêmeas de alturas diferentes, com embasamento comum e passarela
				b.box(p + Vector3(0, 4.0, 0), Vector3(w * 1.5, 8.0, d))
				top.call(p, 8.0, w * 1.5, d, col)
				for e: float in [-1.0, 1.0]:
					var hh := h * (1.0 if e < 0 else 0.82)
					b.color(col if e < 0 else col.lerp(Color("#5f7896"), 0.35), 0.75)
					b.box(p + Vector3(e * w * 0.45, hh * 0.5, 0), Vector3(w * 0.5, hh, d * 0.7))
					b.color(col.darkened(0.2), 0.85)
					b.box(p + Vector3(e * w * 0.45, hh + 0.4, 0), Vector3(w * 0.5 + 0.5, 0.8, d * 0.7 + 0.5))
					b.box(p + Vector3(e * w * 0.45, hh + 1.8, 0), Vector3(w * 0.25, 2.2, d * 0.3))
				b.color(Color("#5f7896"), 0.5)
				b.box(p + Vector3(0, h * 0.55, 0), Vector3(w * 0.5, 3.2, d * 0.3))
			_:
				# torre oitavada sobre embasamento, com topo em zigurate e pináculo
				b.box(p + Vector3(0, 5.0, 0), Vector3(w * 1.2, 10.0, d * 1.2))
				b.color(col.darkened(0.2), 0.85)
				b.box(p + Vector3(0, 10.3, 0), Vector3(w * 1.2 + 0.6, 0.6, d * 1.2 + 0.6))
				b.color(col, 0.75)
				var r := minf(w, d) * 0.55
				b.cyl(p + Vector3(0, 10.0, 0), p + Vector3(0, h * 0.82, 0), r, 8)
				var y := h * 0.82
				for k in 4:
					var rr := r * (0.86 - k * 0.17)
					b.color(col.darkened(0.08 * k), 0.8)
					b.cyl(p + Vector3(0, y, 0), p + Vector3(0, y + h * 0.045, 0), rr, 8)
					y += h * 0.045
				b.color(Color("#8a8f98"), 0.6)
				b.cyl(p + Vector3(0, y, 0), p + Vector3(0, y + h * 0.2, 0), 0.3, 5)
	var mi := b.node(null, false)
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/building.gdshader")
	mi.material_override = m
	parent.add_child(mi)


## Treliça entre dois pontos: dois banzos e as diagonais.
static func truss(b: Build, a: Vector3, c: Vector3, h := 1.4, r := 0.07) -> void:
	var n := maxi(2, int(a.distance_to(c) / (h * 1.5)))
	var dn := Vector3.DOWN * h
	b.cyl(a, c, r, 5)
	b.cyl(a + dn, c + dn, r, 5)
	for i in n:
		var p := a.lerp(c, i / float(n))
		var q := a.lerp(c, (i + 1.0) / n)
		var m := p.lerp(q, 0.5)
		b.cyl(p, m + dn, r * 0.6, 4)
		b.cyl(m + dn, q, r * 0.6, 4)


## Ginásio completo (anéis, camarotes, parede, cobertura, passarelas e refletores): ver Arch.arena.
## o: seat, seat2, open (lados sem arquibancada: 0 z-, 1 z+, 2 x-, 3 x+), height, fill e, para variar o prédio,
## porte (0 pequeno, 1 médio, 2 grande), planta ("ret", "oval", "aquatico") e teto ("espacial", "arco", "forro").
## Sem essas três, o estilo vem da prova em cena (Arch.STYLES).
static func arena(parent: Node3D, hw: float, hd: float, rows := 14, o: Dictionary = {}) -> void:
	# Em ginástica e tiro as paredes são construídas antes da iluminação.
	Lugares.prepare(parent, "interno")
	Arch.arena(parent, hw, hd, rows, o)


## Fachos de luz descendo dos refletores.
static func _beams(parent: Node3D, pts: Array, h: float) -> void:
	if quality < 1:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Vector3 in pts:
		var aim := Vector3(-p.x * 0.35, -h * 0.8, -p.z * 0.75)
		for k in 14:
			var q: Array = []
			for e: Array in [[k, 0.0], [k + 1, 0.0], [k + 1, 1.0], [k, 1.0]]:
				var a := TAU * float(e[0]) / 14.0
				var d := Vector3(cos(a), 0, sin(a))
				q.append([p + d * lerpf(0.28, 2.6, e[1]) + aim * float(e[1]), d, e[1]])
			for v: int in [0, 1, 2, 0, 2, 3]:
				st.set_normal(q[v][1])
				st.set_uv(Vector2(q[v][2], 0))
				st.add_vertex(q[v][0])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/beam.gdshader")
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


## Bandeiras dos países penduradas em fila no teto, dos dois lados.
static func _banners(parent: Node3D, w: float, d: float, y: float) -> void:
	var codes: Array = DB.countries.map(func(c: Dictionary) -> String: return c["cod"])
	var n := clampi(int(w * 2 / 2.6), 4, 22)
	for s in 2:
		for i in n:
			var mi := MeshInstance3D.new()
			var q := QuadMesh.new()
			q.size = Vector2(1.8, 1.2)
			mi.mesh = q
			var m := StandardMaterial3D.new()
			m.albedo_texture = flag_tex(codes[(i * 2 + s) % codes.size()])
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.roughness = 0.9
			m.albedo_color = Color(0.82, 0.82, 0.82)
			mi.material_override = m
			mi.position = Vector3(-w + 2 * w * (i + 0.5) / n, y, d * (1 if s == 0 else -1))
			mi.rotation_degrees.y = 180.0 * (1 - s)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(mi)


## Rede esticada entre dois postes (vôlei, tênis, gaiola), com física: ver NetCloth.
static func net(parent: Node3D, a: Vector3, b: Vector3, h: float, cell := 0.1, band := 0.07, color := Color(0.95, 0.95, 0.95), sag := 0.0) -> NetCloth:
	var up := Vector3.UP * h
	return NetCloth.make(parent, a + up, b + up, b, a, {"cell": cell, "faixa": band, "cor": color, "folga": 0.3, "presa": "ced", "barriga": sag, "malha": clampf(a.distance_to(b) / 22.0, 0.05, 0.6)})


## Letreiro 3D simples.
static func label(parent: Node3D, text: String, pos: Vector3, size := 0.5, color := Color.WHITE, rot := Vector3.ZERO, font := "destaque") -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = load("res://assets/fonts/%s.ttf" % font)
	l.font_size = 96
	l.outline_size = 0
	l.pixel_size = size / 96.0
	l.modulate = color
	l.position = pos
	l.rotation_degrees = rot
	parent.add_child(l)
	return l
