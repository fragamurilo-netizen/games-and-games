class_name Atmosphere
extends Node3D
## Céu, luz, sombra, névoa e filtro (cap. 22). Fica por cima do `SkyRig` (que só monta os nós):
## quando existe, o `SkyRig.update_sky` passa a conta para cá.
##
## - Sol e lua na posição real para a latitude da Costa Verde e a data do calendário; cor e força
##   da luz do sol saem da atmosfera que ela atravessa (mesma conta do `sky.gdshader`).
## - Céu físico (`sky.gdshader`): dispersão, nuvens com vento, estrelas, Via Láctea, lua com fase.
## - Névoa que esmaece a distância com a cor do próprio céu (perspectiva atmosférica), neblina da
##   manhã no baixo, chuva que fecha a visão. Na câmera isométrica a conta usa uma distância
##   "virtual" (o que fica mais para o alto da tela está mais longe).
## - Sombras: mapa maior, filtro suave de verdade (PCSS pelo tamanho do sol), cascatas ajustadas
##   ao que a câmera vê; sombra de nuvem passando no chão.
## - Temporal com relâmpago (clarão, raio no céu, luz piscando) e trovão com atraso pela distância.
## - Filtro: cor por momento do dia e por tempo (tabela 3D de cor), exposição que se adapta,
##   reflexo no chão molhado, névoa volumétrica com raios de sol e lente (`LensFx`).
##
## Números em `data/atmosphere.json`. Qualidade em `grafico.qualidade` do config
## (baixa, media, alta, ultra).

static var current: Atmosphere

const RE := 6360e3
const RA := 6420e3
const BR := Vector3(5.802e-6, 13.558e-6, 33.1e-6)
const BM := 3.996e-6
const HR := 8000.0
const HM := 1200.0

var sky: SkyRig
var mat: ShaderMaterial
var cfg: Dictionary = {}
var quality := "alta"
var latitude := -23.0
var fixed_hour := -1.0
var sun_dir := Vector3.UP
var moon_dir := Vector3.DOWN
var moon_phase := 0.5
var day := 1.0
var night := 0.0
var cloud := 0.12
var cloud_dark := 0.0
var wind_off := Vector2.ZERO
var haze := 1.0
var light_pollution := 0.55
var dust := 0.0
var _night_fill := Color(0.15, 0.19, 0.27)
var rainbow := 0.0
var horizon := Color(0.6, 0.7, 0.8)
var zenith := Color(0.3, 0.45, 0.7)
var sun_trans := Vector3.ONE
var flash := 0.0
var flash_dir := Vector3(0, 0.3, 1)
var strikes := 0                    ## quantos raios caíram (para testes)
var thunders: Array = []            ## [segundos até o som, distância m]
var lens: LensFx
var cam_attr: CameraAttributesPractical
var flash_light: DirectionalLight3D
var bolt: MeshInstance3D
var cloud_decals: Array[Decal] = []
var audio: WeatherAudio
var rng := RandomNumberGenerator.new()
var _bolt_t := 0.0
var _flash_seq: Array = []
var _next_strike := 8.0
var _slow_t := 0.0
var _sky_sun := Vector3.ZERO
var _sky_flash := 0.0
var _cloud_ambient := Vector3.ZERO
var _lut_key := Vector4(-9, -9, -9, -9)
var _lut_t := 0.0
var _last_real := 0.0
var _sky_t := 0.0
var _sky_interval := 0.083
var _lut_job: GradeJob
var _street := false            ## câmera de rua (1ª ou 3ª pessoa) em uso
var _lut_task := -1


# A geração das 4.913 amostras da tabela pode levar quase um quadro.
# Só o envio da textura montada precisa acontecer na linha principal.
class GradeJob:
	var images: Array[Image] = []

	func run(k: Vector4) -> void:
		images = Atmosphere._lut_images(k, 17)


func _exit_tree() -> void:
	if _lut_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_lut_task)
		_lut_task = -1
	if current == self:
		current = null
		RenderingServer.global_shader_parameter_set("cv_lamp_sensor", 0.0)
		RenderingServer.global_shader_parameter_set("cv_window_lights", Vector3(0.5, 0.45, 1.0))


static func build(parent: Node3D, s: SkyRig) -> Atmosphere:
	var a := Atmosphere.new()
	a.name = "Atmosfera"
	a.sky = s
	s.atmos = a
	parent.add_child(a)
	return a


func _ready() -> void:
	current = self
	rng.seed = 7741
	var f := FileAccess.open("res://data/atmosphere.json", FileAccess.READ)
	if f:
		var v: Variant = JSON.parse_string(f.get_as_text())
		if v is Dictionary:
			cfg = v
	latitude = float(cfg.get("latitude", -23.0))
	light_pollution = float(cfg.get("poluicao_luminosa", 0.55))
	quality = str(DB.cfg("grafico.qualidade", cfg.get("qualidade_padrao", "alta")))
	_sky_interval = 1.0 / clampf(float(q("ceu_hz", 12.0)), 1.0, 60.0)
	if Weather.current:
		Weather.current._detail = clampf(float(q("detalhe_agua", 2.0)), 0.0, 3.0)
		Weather.current._publish()
	cloud = _target_cloud()
	_build_sky()
	_apply_quality()
	_build_lightning()
	if DisplayServer.get_name() != "headless":
		_build_cloud_shadows()
		audio = WeatherAudio.new()
		audio.name = "SomDoClima"
		add_child(audio)
	update(fixed_hour if fixed_hour >= 0.0 else Clock.hour_f())


func q(key: String, default: Variant) -> Variant:
	## Valor da tabela de qualidade atual (data/atmosphere.json, "qualidade").
	## Em 1ª e 3ª pessoa, a tabela "perspectiva" do mesmo nível vale por cima.
	if _street:
		var s: Dictionary = cfg.get("perspectiva", {}).get(quality, {})
		if s.has(key):
			return s[key]
	var t: Dictionary = cfg.get("qualidade", {}).get(quality, {})
	return t.get(key, default)


# ------------------------------------------------------------------ montagem

func _build_sky() -> void:
	mat = ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/sky.gdshader")
	var s := sky.env.sky
	s.sky_material = mat
	s.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	s.radiance_size = Sky.RADIANCE_SIZE_128 if quality in ["baixa", "media"] else Sky.RADIANCE_SIZE_256
	mat.set_shader_parameter("economy", quality in ["baixa", "media"])
	sky.env.background_mode = Environment.BG_SKY
	sky.env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	sky.env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	sky.env.tonemap_mode = Environment.TONE_MAPPER_AGX
	sky.env.fog_enabled = true
	sky.env.fog_sun_scatter = 0.0


func _apply_quality() -> void:
	var env := sky.env
	# sombras do sol: mapa maior, filtro suave, PCSS pelo diâmetro aparente do sol
	var atlas := int(q("sombra_mapa", 4096))
	# A câmera cobre morros e fachadas a centenas de metros. Quantizar a
	# profundidade em 16 bits desenhava faixas na areia e em asfalto plano.
	RenderingServer.directional_shadow_atlas_set_size(atlas, false)
	RenderingServer.directional_soft_shadow_filter_set_quality(int(q("sombra_filtro", RenderingServer.SHADOW_QUALITY_SOFT_HIGH)))
	RenderingServer.positional_soft_shadow_filter_set_quality(int(q("sombra_filtro", RenderingServer.SHADOW_QUALITY_SOFT_HIGH)))
	var sun := sky.sun
	var cuts := int(q("sombra_cortes", 2))
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if cuts >= 4 else (DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if cuts >= 2 else DirectionalLight3D.SHADOW_ORTHOGONAL)
	sun.directional_shadow_blend_splits = true
	sun.light_angular_distance = float(cfg.get("sol_diametro_graus", 0.53))
	sun.shadow_blur = float(q("sombra_blur", 0.8))
	sun.shadow_bias = 0.102
	sun.shadow_normal_bias = 1.98
	sun.directional_shadow_pancake_size = 30.0
	sun.light_specular = 1.0
	# resolução do 3D: abaixo de 1 a placa desenha menos pixels e o FSR sobe para a tela
	# (o menu, o mapa e os textos continuam na resolução cheia)
	var vp := get_viewport()
	if vp != null:
		var sc := clampf(float(q("escala_3d", 1.0)), 0.5, 1.0)
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if sc < 0.999 else Viewport.SCALING_3D_MODE_BILINEAR
		vp.scaling_3d_scale = sc
	# névoa volumétrica (raios de sol entre prédios e árvores, neblina com volume)
	env.volumetric_fog_enabled = bool(q("volumetrica", true))
	env.volumetric_fog_density = 0.0
	env.volumetric_fog_anisotropy = 0.62
	env.volumetric_fog_detail_spread = 2.0
	env.volumetric_fog_gi_inject = 0.0
	env.volumetric_fog_ambient_inject = 0.0
	env.volumetric_fog_sky_affect = 0.0
	env.volumetric_fog_temporal_reprojection_enabled = true
	RenderingServer.environment_set_volumetric_fog_volume_size(int(q("volumetrica_res", 96)), int(q("volumetrica_prof", 64)))
	# reflexos em espaço de tela: chão molhado, vidro, lataria
	env.ssr_enabled = bool(q("ssr", true))
	env.ssr_max_steps = int(q("ssr_passos", 48))
	env.ssr_fade_in = 0.15
	env.ssr_fade_out = 2.0
	env.ssr_depth_tolerance = 0.4
	# oclusão de ambiente mais firme perto (pé no chão, quina, embaixo do carro)
	env.ssao_enabled = bool(q("ssao", true))
	# Na isométrica a lente fica a 90 m do foco, mesmo no zoom mais próximo.
	# Oclusão curta junto ao chão ancora bancos, paredes e os pés do personagem.
	env.ssao_radius = 0.82
	env.ssao_intensity = float(q("ssao_forca", 1.35))
	env.ssao_power = 1.4
	env.ssao_detail = float(q("ssao_detalhe", 0.28))
	env.ssao_horizon = 0.06
	env.ssao_sharpness = 0.98
	env.ssao_light_affect = 0.28
	env.ssao_ao_channel_affect = 0.4
	RenderingServer.environment_set_ssao_quality(int(q("ssao_qualidade", RenderingServer.ENV_SSAO_QUALITY_HIGH)), true, 0.5, 2, 115.0, 300.0)
	env.ssil_enabled = bool(q("ssil", true)) and (_street or bool(DB.cfg("grafico.ssil", true)))
	env.ssil_radius = 5.0
	env.ssil_intensity = 1.0
	env.ssil_sharpness = 0.98
	# iluminação global de verdade (só ultra): luz que rebate na areia e na parede
	env.sdfgi_enabled = bool(q("sdfgi", false))
	if env.sdfgi_enabled:
		env.sdfgi_use_occlusion = true
		env.sdfgi_cascades = 6
		env.sdfgi_min_cell_size = 0.25
		env.sdfgi_energy = 0.9
	# brilho em volta de luz forte (sol na água, farol, poste à noite)
	env.glow_enabled = true
	env.glow_normalized = false
	env.glow_intensity = 0.42
	env.glow_strength = 1.0
	env.glow_bloom = 0.025
	env.glow_hdr_threshold = 1.0
	env.glow_hdr_scale = 2.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.set_glow_level(0, 0.0)
	env.set_glow_level(1, 0.6)
	env.set_glow_level(2, 0.8)
	env.set_glow_level(3, 1.0)
	env.set_glow_level(4, 0.6)
	env.set_glow_level(5, 0.3)
	if cam_attr:
		return     # trocou só a vista: câmera, lente e cor já estão montadas
	# exposição: o olho se adapta devagar (sair da garagem para o sol)
	cam_attr = CameraAttributesPractical.new()
	cam_attr.auto_exposure_enabled = bool(q("exposicao_auto", true))
	cam_attr.auto_exposure_scale = 0.42
	cam_attr.auto_exposure_speed = 0.6
	cam_attr.auto_exposure_min_sensitivity = 50.0
	cam_attr.auto_exposure_max_sensitivity = 320.0
	sky.world_env.camera_attributes = cam_attr
	# filtro de lente (grão, vinheta, borda colorida, calor no asfalto, nitidez)
	if bool(q("lente", true)) and RenderingServer.get_rendering_device() != null:
		lens = LensFx.new()
		var comp := Compositor.new()
		comp.compositor_effects = [lens]
		sky.world_env.compositor = comp
	# tabela de cor (cor por momento do dia)
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.0
	env.adjustment_saturation = 1.0


func _build_lightning() -> void:
	flash_light = DirectionalLight3D.new()
	flash_light.name = "relampago"
	flash_light.light_color = Color(0.82, 0.86, 1.0)
	flash_light.shadow_enabled = false
	flash_light.light_energy = 0.0
	flash_light.visible = false
	add_child(flash_light)
	bolt = MeshInstance3D.new()
	bolt.name = "raio"
	bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.85, 0.9, 1.0)
	m.emission_enabled = true
	m.emission = Color(0.8, 0.86, 1.0)
	m.emission_energy_multiplier = 18.0
	m.disable_fog = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	bolt.material_override = m
	bolt.visible = false
	add_child(bolt)


func _build_cloud_shadows() -> void:
	## Sombra de nuvem: decalques grandes que escurecem o chão (e quem está nele) e andam com o
	## vento. Textura repete nas bordas, então 3x3 decalques cobrem a câmera sem costura.
	if not bool(q("sombra_nuvem", true)):
		return
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 1.0 / 32.0
	noise.fractal_octaves = 4
	noise.seed = 91
	for y in n:
		for x in n:
			# ruído que repete: média ponderada de 4 cópias deslocadas
			var fx := float(x) / n
			var fy := float(y) / n
			var a := noise.get_noise_2d(x, y)
			var b := noise.get_noise_2d(x - n, y)
			var c := noise.get_noise_2d(x, y - n)
			var d := noise.get_noise_2d(x - n, y - n)
			var v := lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy)
			var s := smoothstep(0.02, 0.22, v)
			img.set_pixel(x, y, Color(0.0, 0.0, 0.02, s))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	var size := float(cfg.get("sombra_nuvem_m", 420.0))
	for i in 9:
		var dc := Decal.new()
		dc.name = "sombra_nuvem_%d" % i
		dc.size = Vector3(size, 600.0, size)
		dc.texture_albedo = tex
		dc.albedo_mix = 1.0
		dc.upper_fade = 0.0
		dc.lower_fade = 0.0
		dc.normal_fade = 0.0
		dc.cull_mask = 0xFFFFF
		dc.modulate = Color(1, 1, 1, 0.0)
		add_child(dc)
		cloud_decals.append(dc)


# ------------------------------------------------------------------ astronomia

func day_of_year() -> int:
	var d := Clock.date()
	var md := [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334]
	return int(md[int(d["month"]) - 1]) + int(d["day"])


static func solar_dir(lat_deg: float, doy: float, hour: float) -> Vector3:
	## Direção do sol (leste = +X, norte = -Z, alto = +Y) pela declinação do dia e pela hora solar.
	var dec := deg_to_rad(-23.44) * cos(TAU / 365.0 * (doy + 10.0))
	var ha := deg_to_rad((hour - 12.0) * 15.0)
	var lat := deg_to_rad(lat_deg)
	var east := -cos(dec) * sin(ha)
	var up := sin(lat) * sin(dec) + cos(lat) * cos(dec) * cos(ha)
	var north := cos(lat) * sin(dec) - sin(lat) * cos(dec) * cos(ha)
	return Vector3(east, up, -north).normalized()


func moon_phase_now() -> float:
	## 0 lua nova, 0,5 cheia. Mês sinódico desde uma lua nova conhecida (18/01/2026).
	var d := Clock.date()
	var u := Time.get_unix_time_from_datetime_dict({"year": d["year"], "month": d["month"], "day": d["day"], "hour": 0, "minute": 0, "second": 0})
	var days := (float(u) - 1768765920.0) / 86400.0 + Clock.hour_f() / 24.0
	return fposmod(days / 29.530589, 1.0)


func _astro(h: float) -> void:
	var doy := float(day_of_year())
	sun_dir = solar_dir(latitude, doy, h)
	moon_phase = moon_phase_now()
	# a lua anda atrasada do sol: cheia nasce quando o sol se põe
	var mh := fposmod(h - moon_phase * 24.0, 24.0)
	var mdoy := doy + 182.0 * sin(moon_phase * PI)
	moon_dir = solar_dir(latitude, mdoy, mh)


# ------------------------------------------------------------------ dispersão (mesma do shader)

static func _ray_sphere(ro: Vector3, rd: Vector3, r: float) -> Vector2:
	var b := ro.dot(rd)
	var c := ro.dot(ro) - r * r
	var d := b * b - c
	if d < 0.0:
		return Vector2(1e9, -1e9)
	d = sqrt(d)
	return Vector2(-b - d, -b + d)


static func transmittance(sd: Vector3, mie_k: float) -> Vector3:
	var ro := Vector3(0, RE + 50.0, 0)
	if _ray_sphere(ro, sd, RE).x > 0.0:
		return Vector3.ZERO
	var tl := _ray_sphere(ro, sd, RA).y
	var seg := tl / 8.0
	var odr := 0.0
	var odm := 0.0
	for j in 8:
		var qp := ro + sd * (seg * (j + 0.5))
		var hh := maxf(qp.length() - RE, 0.0)
		odr += exp(-hh / HR) * seg
		odm += exp(-hh / HM) * seg
	var tau := BR * odr + Vector3.ONE * BM * mie_k * 1.11 * odm
	return Vector3(exp(-tau.x), exp(-tau.y), exp(-tau.z))


static func scatter(rd: Vector3, sd: Vector3, mie_k: float, n := 8, l := 3) -> Vector3:
	var ro := Vector3(0, RE + 50.0, 0)
	var tmax := _ray_sphere(ro, rd, RA).y
	var g := _ray_sphere(ro, rd, RE)
	if g.x > 0.0:
		tmax = minf(tmax, g.x)
	var seg := tmax / n
	var odr := 0.0
	var odm := 0.0
	var sr := Vector3.ZERO
	var sm := Vector3.ZERO
	for i in n:
		var p := ro + rd * (seg * (i + 0.5))
		var hh := p.length() - RE
		var hr := exp(-hh / HR) * seg
		var hm := exp(-hh / HM) * seg
		odr += hr
		odm += hm
		var tl := _ray_sphere(p, sd, RA).y
		var segl := tl / l
		var odrl := 0.0
		var odml := 0.0
		var lit := true
		for j in l:
			var qp := p + sd * (segl * (j + 0.5))
			var hl := qp.length() - RE
			if hl < 0.0:
				lit = false
				break
			odrl += exp(-hl / HR) * segl
			odml += exp(-hl / HM) * segl
		if lit:
			var tau := BR * (odr + odrl) + Vector3.ONE * BM * mie_k * 1.11 * (odm + odml)
			var att := Vector3(exp(-tau.x), exp(-tau.y), exp(-tau.z))
			sr += att * hr
			sm += att * hm
	var mu := rd.dot(sd)
	var pr := 3.0 / (16.0 * PI) * (1.0 + mu * mu)
	var gg := 0.76
	var pm := 3.0 / (8.0 * PI) * ((1.0 - gg * gg) * (1.0 + mu * mu)) / ((2.0 + gg * gg) * pow(1.0 + gg * gg - 2.0 * gg * mu, 1.5))
	return sr * BR * pr + sm * BM * mie_k * pm


static func _col(v: Vector3) -> Color:
	return Color(v.x, v.y, v.z)


# ------------------------------------------------------------------ quadro a quadro

func _real_delta() -> float:
	var t := Time.get_ticks_msec() / 1000.0
	var d := clampf(t - _last_real, 0.0, 0.25) if _last_real > 0.0 else 0.0
	_last_real = t
	return d


func update(h: float) -> void:
	var dt := _real_delta()
	_astro(h)
	var wx := Weather.current
	var rain := wx.rain if wx else 0.0
	var fogw := wx.fog if wx else 0.0
	var wind := wx.gust_wind if wx else 3.0
	# nuvem segue o tempo devagar (a frente chega em minutos)
	var tc := _target_cloud()
	cloud = move_toward(cloud, tc, dt * (0.024 if tc > cloud else 0.014))
	cloud_dark = clampf(rain * 1.1 + maxf(cloud - 0.75, 0.0) * 1.2, 0.0, 1.0)
	haze = 1.0 + rain * 2.5 + fogw * 4.0 + cloud * 0.6 + float(cfg.get("umidade_base", 0.4))
	var wdir := wx.wind_dir if wx else Vector2(-0.342, -0.94)
	wind_off += wdir * wind * 0.0015 * dt
	# A iluminação do céu sai da cidade gradualmente. Fora dela ficam
	# visíveis as estrelas e o brilho frio da lua. Poeira baixa com chuva.
	if wx and not wx.regional.stations.is_empty():
		var urban := float(wx.local_weather.luz)
		light_pollution = lerpf(light_pollution, urban, 1.0 - exp(-dt * 0.9))
		var dryness := float(wx.local_weather.seca) * (1.0 - wx.wet)
		var target := dryness * smoothstep(1.0, 9.0, wind)
		dust = lerpf(dust, target, 1.0 - exp(-dt * 0.5))
		haze += dust * 1.65
	# claro e escuro
	var sh := sun_dir.y
	day = smoothstep(-0.06, 0.16, sh)
	night = 1.0 - smoothstep(-0.14, 0.06, sh)
	sky.night = night
	RenderingServer.global_shader_parameter_set("cv_night", night)
	sun_trans = transmittance(sun_dir, haze) if sh > -0.1 else Vector3.ZERO
	_update_lights(rain)
	_slow_t -= dt
	# Mudança de hora, teleporte e aceleração do relógio não podem deixar o céu atrasado.
	var refresh := _slow_t <= 0.0 or sun_dir.distance_squared_to(_sky_sun) > 0.000025
	if refresh:
		_slow_t = 0.25
		_sky_sun = sun_dir
		_update_horizon()
	_update_rainbow(rain, dt)
	_update_lightning(dt)
	# Mexer em qualquer parâmetro do céu invalida o mapa de reflexos inteiro. Na
	# isométrica o céu só entra na luz ambiente e nos reflexos, salvo num clarão.
	var cam := _cam()
	_sky_t -= dt
	if refresh or flash != _sky_flash or (_sky_t <= 0.0 and cam and cam.projection == Camera3D.PROJECTION_PERSPECTIVE):
		_sky_t = _sky_interval
		_sky_flash = flash
		_update_sky_uniforms()
	_update_fog(rain, fogw)
	_update_exposure()
	_update_cloud_shadows()
	_update_grade(rain, dt)
	if lens:
		_update_lens(rain)
	if audio:
		audio.step(dt, rain, wind, thunders)


func _target_cloud() -> float:
	var wx := Weather.current
	if wx == null:
		return 0.12
	var c: Dictionary = wx.cfg.get("visual", {}).get("nuvens", {})
	return float(c.get(wx.state, 0.2))


func _update_lights(rain: float) -> void:
	var sun := sky.sun
	var sh := sun_dir.y
	var overcast := smoothstep(0.45, 1.0, cloud)
	if sh > -0.04:
		sun.visible = true
		var dir := -sun_dir
		sun.look_at_from_position(Vector3.ZERO, dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.FORWARD)
		var tr := sun_trans
		var mx := maxf(maxf(tr.x, tr.y), maxf(tr.z, 0.0001))
		# A transmitância já é linear. O Godot recebe a cor da luz em sRGB.
		sun.light_color = Color(tr.x / mx, tr.y / mx, tr.z / mx).linear_to_srgb()
		var lum := tr.x * 0.2126 + tr.y * 0.7152 + tr.z * 0.0722
		var e := float(cfg.get("sol_forca", 2.6)) * pow(lum, 0.55) * smoothstep(-0.04, 0.06, sh)
		e *= 1.0 - 0.82 * overcast - 0.1 * rain
		sun.light_energy = e
		# A penumbra aumenta antes de o céu fechar. Com o lóbulo
		# direto residual, evita desenhar cascatas praticamente invisíveis.
		sun.shadow_blur = float(q("sombra_blur", 0.8)) * (1.0 + overcast * 0.95)
		sun.shadow_opacity = (1.0 - smoothstep(0.12, 1.0, overcast)) * smoothstep(0.01, 0.13, e)
		sun.shadow_enabled = sun.shadow_opacity > 0.01
		sun.light_volumetric_fog_energy = 1.0 - overcast
	else:
		sun.visible = false
	_fit_shadows()
	var moon := sky.moon
	var illum := 0.5 - 0.5 * cos(moon_phase * TAU)
	var mup := smoothstep(-0.02, 0.15, moon_dir.y)
	moon.visible = night > 0.05 and mup > 0.0 and illum > 0.03
	if moon.visible:
		moon.look_at_from_position(Vector3.ZERO, -moon_dir, Vector3.UP if absf(moon_dir.y) < 0.99 else Vector3.FORWARD)
		moon.light_energy = float(cfg.get("lua_forca", 0.22)) * illum * mup * night * (1.0 - 0.8 * overcast)
		moon.light_color = Color(0.66, 0.76, 1.0)
		moon.shadow_opacity = (1.0 - overcast) * smoothstep(0.005, 0.044, moon.light_energy)
		moon.shadow_enabled = moon.shadow_opacity > 0.05
	# ambiente: o céu ilumina (radiância do shader); de noite um piso azulado para não virar breu
	var env := sky.env
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	# À noite as nuvens devolvem a luz urbana. A regra diurna de cortar
	# energia na chuva escurecia duas vezes o asfalto já molhado.
	var fill_energy := lerpf(1.0 - 0.15 * rain, 1.0 + 0.34 * rain * light_pollution, night)
	env.ambient_light_energy = float(cfg.get("ambiente_forca", 0.75)) * fill_energy
	# O céu encoberto devolve parte da luz dos bairros às ruas.
	# Na hora azul a luz difusa sustenta os rostos mesmo antes dos postes.
	var urban_reflection := light_pollution * (0.65 + overcast * 0.35)
	var moonlit := illum * mup * (1.0 - overcast)
	# O asfalto molhado absorve a luz longe dos postes. Um mínimo difuso
	# preserva o meio-fio e os pedestres sem estourar as vitrines.
	_night_fill = Color(0.285, 0.341, 0.425).lerp(Color(0.413, 0.432, 0.494), urban_reflection)
	_night_fill += Color(0.061, 0.075, 0.094, 0.0) * moonlit
	_night_fill = _night_fill.lerp(Color(0.49, 0.55, 0.62), rain * 0.38)
	var blue_hour := 1.0 - smoothstep(0.0, 0.125, absf(sh + 0.04))
	var twilight := _night_fill.lerp(Color(0.40, 0.485, 0.61), blue_hour * 0.76)
	# Luz rebatida pelo piso reduz o azul nas faces à sombra. A cor da
	# manhã é dourada e a do fim de tarde tende ao coral.
	var golden := (1.0 - smoothstep(0.02, 0.43, sh)) * (1.0 - overcast)
	var warm := Color(0.73, 0.59, 0.45) if sun_dir.x > 0.0 else Color(0.76, 0.52, 0.45)
	var bounce := Color(0.56, 0.56, 0.54).lerp(warm, golden)
	bounce = bounce.lerp(Color(0.48, 0.53, 0.59), overcast)
	env.ambient_light_sky_contribution = lerpf(0.17, 0.86 - overcast * 0.08 - golden * 0.15, day)
	env.ambient_light_color = twilight.lerp(bounce, day)
	env.glow_intensity = 0.42 + night * (0.12 + 0.10 * rain)
	env.glow_hdr_threshold = lerpf(1.0, 0.72, night)
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY


## Trocou entre a isométrica e a rua (1ª ou 3ª pessoa): cada uma tem a sua lista de efeitos.
func set_street_view(on: bool) -> void:
	if on == _street:
		return
	_street = on
	_apply_quality()


func _fit_shadows() -> void:
	## Cascatas do sol onde a câmera realmente vê. Na isométrica tudo fica a ~`distance` da lente:
	## a 1ª cascata cobre só o ar e o alto dos prédios, as outras três apertam a cena (sombra nítida).
	var cam := _cam()
	var sun := sky.sun
	if cam == null:
		return
	if cam.projection == Camera3D.PROJECTION_ORTHOGONAL:
		# Em projeção ortográfica a penumbra por distância do PCSS criava
		# faixas no relevo. Aqui usamos apenas a filtragem suave do atlas.
		if sun.light_angular_distance != 0.0:
			sun.light_angular_distance = 0.0
		var d := cam.global_position.distance_to(_focus_point())
		var z := cam.size
		var mx := d + z * 0.95
		sun.directional_shadow_max_distance = mx
		sky.moon.directional_shadow_max_distance = mx
		sky.moon.directional_shadow_fade_start = 0.95
		var s1 := clampf((d - z * 0.9) / mx, 0.05, 0.8)
		var s2 := clampf((d - z * 0.2) / mx, s1 + 0.02, 0.9)
		var s3 := clampf((d + z * 0.3) / mx, s2 + 0.02, 0.97)
		sun.directional_shadow_split_1 = s1
		sun.directional_shadow_split_2 = s2
		sun.directional_shadow_split_3 = s3
		sun.directional_shadow_fade_start = 0.95
	else:
		if sun.light_angular_distance == 0.0:
			sun.light_angular_distance = float(cfg.get("sol_diametro_graus", 0.53))
		sun.directional_shadow_max_distance = float(q("sombra_distancia", cfg.get("sombra_distancia_m", 300.0)))
		var cuts := sun.directional_shadow_mode
		if _street and cuts == DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS:
			# a primeira faixa cobre uns 10 m: sombra nítida no pé, no rosto e no banco do carro
			var far := sun.directional_shadow_max_distance
			sun.directional_shadow_split_1 = 10.0 / far
			sun.directional_shadow_split_2 = 32.0 / far
			sun.directional_shadow_split_3 = 95.0 / far
		else:
			sun.directional_shadow_split_1 = 0.05 if not _street else 0.14
			sun.directional_shadow_split_2 = 0.15
			sun.directional_shadow_split_3 = 0.4
		sun.directional_shadow_fade_start = 0.8
		sky.moon.directional_shadow_max_distance = 90.0


func _update_horizon() -> void:
	## Cor média do horizonte e do alto do céu (para a névoa ter a cor do céu atrás dela).
	var se := float(cfg.get("ceu_energia", 22.0))
	var acc := Vector3.ZERO
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		acc += scatter(Vector3(cos(a), 0.04, sin(a)).normalized(), sun_dir, haze)
	acc = acc / 4.0 * se
	var zen := scatter(Vector3.UP, sun_dir, haze) * se
	_cloud_ambient = zen * 1.4 + Vector3(0.002, 0.003, 0.006) * night
	var nightc := Vector3(0.012, 0.018, 0.034) + Vector3(0.05, 0.03, 0.015) * light_pollution
	acc += nightc * night
	zen += nightc * 0.6 * night
	# nuvem fechada: cinza com a luz que passa
	var grey_l := (acc.x + acc.y + acc.z) / 3.0
	var grey := Vector3(grey_l, grey_l * 1.03, grey_l * 1.08) * lerpf(0.9, 0.55, cloud_dark)
	acc = acc.lerp(grey, smoothstep(0.4, 1.0, cloud))
	zen = zen.lerp(grey, smoothstep(0.4, 1.0, cloud))
	horizon = _col(acc)
	zenith = _col(zen)


func _update_sky_uniforms() -> void:
	mat.set_shader_parameter("sun_dir", sun_dir)
	mat.set_shader_parameter("direct_sun", sun_trans)
	mat.set_shader_parameter("cloud_ambient", _cloud_ambient)
	mat.set_shader_parameter("twinkle_time", _last_real)
	mat.set_shader_parameter("moon_dir", moon_dir)
	mat.set_shader_parameter("sun_energy", float(cfg.get("ceu_energia", 22.0)))
	mat.set_shader_parameter("haze", haze)
	mat.set_shader_parameter("moon_phase", moon_phase)
	mat.set_shader_parameter("moon_light", 0.5 - 0.5 * cos(moon_phase * TAU))
	mat.set_shader_parameter("night", night)
	mat.set_shader_parameter("cloud_cover", cloud)
	mat.set_shader_parameter("cloud_dark", cloud_dark)
	mat.set_shader_parameter("cloud_offset", wind_off)
	mat.set_shader_parameter("light_pollution", light_pollution)
	mat.set_shader_parameter("flash", flash)
	mat.set_shader_parameter("flash_dir", flash_dir)
	mat.set_shader_parameter("rainbow", rainbow)
	mat.set_shader_parameter("star_rot", Clock.hour_f() / 24.0 * TAU)


func _cam() -> Camera3D:
	return get_viewport().get_camera_3d() if is_inside_tree() else null


func visibility_m() -> float:
	var wx := Weather.current
	var v := float(cfg.get("visibilidade_limpo_m", 28000.0)) / maxf(haze * 0.6, 1.0)
	v /= 1.0 + dust * 2.8
	if wx:
		v = minf(v, wx.visibility_m())
	return v


func _update_fog(rain: float, fogw: float) -> void:
	## Esmaecer a distância. Perspectiva: névoa exponencial de verdade, com a cor do céu.
	## Isométrica: névoa por profundidade numa distância "virtual" (o alto da tela fica mais longe).
	var env := sky.env
	var vis := visibility_m()
	var cam := _cam()
	var iso := cam == null or cam.projection == Camera3D.PROJECTION_ORTHOGONAL
	var fogc := horizon.lerp(Color(0.62, 0.65, 0.68) * lerpf(0.06, 1.0, day), clampf(fogw + rain * 0.6, 0.0, 1.0))
	var rig := cam.get_parent() as CameraRig if cam else null
	# A lente ortográfica compõe a névoa no mesmo passe do contorno.
	# O cálculo padrão gerava placas verdes sobre o asfalto de ruas longas.
	var screen_fog := iso and rig != null and rig.outline != null
	env.fog_enabled = not screen_fog
	env.fog_light_color = fogc
	env.fog_light_energy = 1.0
	env.fog_sun_scatter = 0.12 * day * (1.0 - cloud)
	var ground := 0.0
	if cam:
		ground = cam.global_position.y - (cam.global_position.y - _focus_y())
	if iso:
		var dist := 90.0
		var z := 26.0
		if cam:
			z = cam.size
			dist = cam.global_position.distance_to(_focus_point())
		# o alto da tela "está" a uns zoom*k metros a mais que o pé da tela
		var virtual_extent := z * float(cfg.get("iso_distancia_virtual", 14.0))
		var amount := 1.0 - exp(-3.0 * virtual_extent / vis)
		# Com ar limpo, o contraluz não deve esconder as ruas do fundo.
		amount *= lerpf(0.72, 1.0, minf(1.0, 1.6 * rain + 2.0 * fogw))
		amount = clampf(amount + float(cfg.get("iso_esmaecer_min", 0.05)) + z * 0.0012, 0.0, 0.96)
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_depth_begin = maxf(dist - z * 0.55, 1.0)
		env.fog_depth_end = dist + z * 0.9
		env.fog_depth_curve = 1.6
		env.fog_density = amount
		env.fog_aerial_perspective = 0.0
		env.fog_sky_affect = 0.0
		env.fog_height = ground + lerpf(6.0, 30.0, fogw)
		env.fog_height_density = fogw * 0.08
		if screen_fog:
			var veil := rig.outline.material_override as ShaderMaterial
			var sky_tint := Vector3(fogc.r, fogc.g, fogc.b).clamp(Vector3.ZERO, Vector3.ONE)
			var mist := Vector3(0.55, 0.68, 0.81).lerp(sky_tint, 0.22) * lerpf(0.026, 1.0, day)
			# O primeiro plano usa a mesma profundidade da lente. A cor do véu
			# acompanha a cidade, o pó no ar e os últimos minutos de sol.
			var amber := smoothstep(-0.035, 0.04, sun_dir.y) * (1.0 - smoothstep(0.04, 0.32, sun_dir.y))
			mist = mist.lerp(Vector3(0.98, 0.61, 0.42), amber * (1.0 - cloud) * 0.44)
			mist = mist.lerp(Vector3(0.85, 0.67, 0.49), dust * day * 0.65)
			mist += Vector3(0.058, 0.036, 0.018) * night * light_pollution * (0.4 + fogw * 0.6)
			if rig.indoor:
				amount = 0.0
				env.fog_density = 0.0
			veil.set_shader_parameter("haze", Vector4(mist.x, mist.y, mist.z, amount))
			veil.set_shader_parameter("reach", Vector4(dist - z * 0.32, dist + z * 0.94, env.fog_height, 0.0 if rig.indoor else fogw * 0.04))
		env.volumetric_fog_density = 0.0
		env.volumetric_fog_length = dist + z
	else:
		env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
		env.fog_density = 3.0 / vis
		env.fog_aerial_perspective = lerpf(0.85, 0.15, clampf(fogw + rain, 0.0, 1.0))
		env.fog_sky_affect = clampf(fogw * 1.2 + rain * 0.7, 0.0, 1.0)
		# neblina mais grossa no baixo (vale, beira-mar de manhã)
		env.fog_height = ground + lerpf(80.0, 25.0, fogw)
		env.fog_height_density = float(cfg.get("neblina_baixa", 0.0006)) + fogw * 0.05
		env.volumetric_fog_length = 220.0
		env.volumetric_fog_density = (float(cfg.get("volumetrica_limpo", 0.0015)) + fogw * 0.03 + rain * 0.008) if env.volumetric_fog_enabled else 0.0
		env.volumetric_fog_albedo = Color(0.9, 0.92, 0.95)
	env.volumetric_fog_emission = Color(0, 0, 0)
	if env.volumetric_fog_enabled and iso and (not rig or not rig.indoor):
		# na isométrica a volumétrica só aparece com neblina ou chuva (raio de sol vira véu)
		env.volumetric_fog_density = fogw * 0.02 + rain * 0.004


func _focus_point() -> Vector3:
	var cam := _cam()
	if cam == null:
		return Vector3.ZERO
	var rig := cam.get_parent() as CameraRig
	if rig:
		return rig.focus
	return cam.global_position + -cam.global_transform.basis.z * 90.0


func _focus_y() -> float:
	return _focus_point().y


func _update_exposure() -> void:
	## Exposição base por luz do ambiente; a automática ajusta em cima (olho se adaptando).
	var env := sky.env
	var e := lerpf(float(cfg.get("exposicao_noite", 1.6)), float(cfg.get("exposicao_dia", 1.0)), day)
	e *= 1.0 + 0.25 * smoothstep(0.5, 1.0, cloud) * day
	env.tonemap_exposure = e
	env.tonemap_white = 6.0
	if cam_attr:
		cam_attr.exposure_multiplier = 1.0
		# só de dia: de noite a automática clareava a cena inteira (noite é escura, quem ilumina
		# são os postes e as janelas)
		cam_attr.auto_exposure_enabled = bool(q("exposicao_auto", true)) and float(cfg.get("exposicao_auto_liga", 1.0)) > 0.5 and day > 0.5
		cam_attr.auto_exposure_scale = float(cfg.get("exposicao_auto_alvo", 0.42))
		# de noite o olho não pode "clarear" a cena inteira: noite é escura, quem ilumina são os postes
		cam_attr.auto_exposure_max_sensitivity = lerpf(float(cfg.get("exposicao_auto_max_noite", 110.0)), 320.0, day)


func _update_cloud_shadows() -> void:
	if cloud_decals.is_empty():
		return
	var cam := _cam()
	if cam == null:
		return
	var size := float(cfg.get("sombra_nuvem_m", 420.0))
	# só nuvem espalhada faz mancha; céu fechado vira sombra uniforme (sol fraco)
	var broken := smoothstep(0.08, 0.3, cloud) * (1.0 - smoothstep(0.7, 0.92, cloud))
	var a := broken * day * float(cfg.get("sombra_nuvem_forca", 0.38))
	var on := a > 0.01
	if not on and not cloud_decals[0].visible:
		return
	var f := _focus_point()
	# a sombra cai na direção oposta ao sol: desloca pelo vento e pela altura da nuvem
	var off := Vector3(wind_off.x, 0, wind_off.y) * 1000.0
	if sun_dir.y > 0.05:
		off -= Vector3(sun_dir.x, 0, sun_dir.z) / sun_dir.y * 1600.0
	var base := Vector3(floorf((f.x - off.x) / size) * size + off.x, f.y, floorf((f.z - off.z) / size) * size + off.z)
	var i := 0
	for gx in [-1, 0, 1]:
		for gz in [-1, 0, 1]:
			var dc := cloud_decals[i]
			dc.visible = on
			dc.global_position = base + Vector3(gx * size + size * 0.5, 0, gz * size + size * 0.5)
			dc.modulate = Color(1, 1, 1, a)
			i += 1


func _update_rainbow(rain: float, dt: float) -> void:
	## Arco-íris: chuva fraca no fim, sol baixo (abaixo de 42°) e céu abrindo.
	var tgt := 0.0
	var wx := Weather.current
	if wx and rain > 0.02 and rain < 0.5 and wx.rain_target < rain and sun_dir.y > 0.03 and sun_dir.y < 0.66:
		tgt = (1.0 - cloud) * 0.9
	rainbow = move_toward(rainbow, tgt, dt * 0.05) if dt > 0.0 else tgt


# ------------------------------------------------------------------ relâmpago e trovão

func _update_lightning(dt: float) -> void:
	var wx := Weather.current
	var rng_s: Array = []
	if wx:
		rng_s = (wx.cfg.get("estados", {}).get(wx.state, {}) as Dictionary).get("raios_s", [])
	if rng_s.size() == 2 and dt > 0.0 and wx.rain >= 0.42:
		_next_strike -= dt
		if _next_strike <= 0.0:
			strike()
			_next_strike = rng.randf_range(float(rng_s[0]), float(rng_s[1]))
	if _flash_seq.is_empty() and thunders.is_empty() and flash <= 0.0 and _bolt_t <= 0.0:
		return
	# clarão pisca 2-4 vezes
	var f := 0.0
	var keep: Array = []
	for s: Array in _flash_seq:
		s[0] -= dt
		var on: bool = s[0] <= 0.0 and (s[0] > -s[1] or not s[3])
		if on:
			f = maxf(f, float(s[2]))
			s[3] = true        # todo piscar aparece pelo menos num quadro, mesmo com fps baixo
		if s[0] > -s[1] or not s[3]:
			keep.append(s)
	_flash_seq = keep
	flash = f
	flash_light.visible = f > 0.01
	flash_light.light_energy = f * 1.6
	if f > 0.01:
		flash_light.look_at_from_position(Vector3.ZERO, -flash_dir.normalized(), Vector3.UP)
	_bolt_t -= dt
	bolt.visible = _bolt_t > 0.0
	for i in range(thunders.size() - 1, -1, -1):
		var event: Array = thunders[i]
		event[0] -= dt
		if event[0] <= -10.0:
			thunders.remove_at(i)


func strike(dist := -1.0) -> void:
	## Um raio: escolhe onde cai, pisca o céu e a luz, desenha o raio e agenda o trovão
	## (som a 343 m/s: a 3 km, o trovão vem 9 s depois do clarão).
	strikes += 1
	if dist < 0.0:
		dist = rng.randf_range(600.0, 9000.0)
	var ang := rng.randf() * TAU
	flash_dir = Vector3(cos(ang), rng.randf_range(0.15, 0.5), sin(ang)).normalized()
	var k := clampf(1.6 - dist / 6000.0, 0.25, 1.6)
	var t := 0.0
	for i in rng.randi_range(2, 4):
		_flash_seq.append([t, rng.randf_range(0.04, 0.1), k * rng.randf_range(0.5, 1.0), false])
		t += rng.randf_range(0.05, 0.18)
	thunders.append([dist / 343.0, dist])
	var cam := _cam()
	if cam and dist < 5000.0:
		_draw_bolt(_focus_point() + Vector3(cos(ang), 0, sin(ang)) * dist, cam)
		_bolt_t = t + 0.08


func _draw_bolt(ground: Vector3, cam: Camera3D) -> void:
	var top := ground + Vector3(rng.randf_range(-200, 200), 1600.0, rng.randf_range(-200, 200))
	var pts: Array[Vector3] = [top]
	var p := top
	var steps := 26
	for i in steps:
		var tt := float(i + 1) / steps
		var tgt := top.lerp(ground, tt)
		p = tgt + Vector3(rng.randf_range(-60, 60), rng.randf_range(-15, 15), rng.randf_range(-60, 60)) * (1.0 - tt * 0.7)
		pts.append(p)
	pts[pts.size() - 1] = ground
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var view := cam.global_position
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var w := lerpf(9.0, 3.0, float(i) / pts.size())
		var side := (b - a).cross(view - a).normalized() * w
		st.add_vertex(a - side)
		st.add_vertex(a + side)
		st.add_vertex(b + side)
		st.add_vertex(a - side)
		st.add_vertex(b + side)
		st.add_vertex(b - side)
	bolt.mesh = st.commit()


# ------------------------------------------------------------------ filtro de cor

func _moment() -> Vector4:
	## (dourado, hora azul, noite, nublado) de 0 a 1, arredondado para trocar a tabela pouco.
	var sh := sun_dir.y
	var golden := smoothstep(0.0, 0.04, sh) * smoothstep(0.32, 0.06, sh)
	var blue := smoothstep(-0.14, -0.04, sh) * smoothstep(0.03, -0.02, sh)
	var nt := night * (1.0 - blue)
	var over := smoothstep(0.45, 1.0, cloud)
	return Vector4(snappedf(golden, 0.05), snappedf(blue, 0.05), snappedf(nt, 0.05), snappedf(over, 0.05))


func _update_grade(rain: float, dt: float) -> void:
	if not bool(q("filtro_cor", true)):
		return
	_lut_t -= dt
	if _lut_task >= 0:
		if not WorkerThreadPool.is_task_completed(_lut_task):
			return
		WorkerThreadPool.wait_for_task_completion(_lut_task)
		_lut_task = -1
		sky.env.adjustment_color_correction = _lut_texture(_lut_job.images)
		_lut_job = null
	var k := _moment()
	if k == _lut_key or (_lut_t > 0.0 and dt > 0.0):
		return
	_lut_key = k
	_lut_t = 0.5
	if sky.env.adjustment_color_correction == null:
		sky.env.adjustment_color_correction = make_lut(k)
	else:
		_lut_job = GradeJob.new()
		_lut_task = WorkerThreadPool.add_task(_lut_job.run.bind(k), false, "Cor do céu")


static func grade(c: Vector3, k: Vector4) -> Vector3:
	## Uma cor depois do tonemap -> cor final. Curva em S leve, sombras um pouco frias, luzes
	## quentes no dourado, tudo azulado na hora azul, noite fria e menos saturada, nublado lavado.
	var golden := k.x * 0.6
	var blue := k.y
	var nt := k.z
	var over := k.w
	var lum := c.dot(Vector3(0.2126, 0.7152, 0.0722))
	# saturação
	var sat := 1.12 - 0.14 * over - 0.16 * nt + 0.06 * golden
	c = Vector3(lum, lum, lum).lerp(c, sat)
	# lift / gain por momento
	# Sombras abertas no azul, mantendo branco neutro em reboco, placas e pintura.
	var lift := Vector3(0.022, 0.028, 0.041) * (1.0 - lum) * (1.0 - over) + Vector3(0.0, 0.006, 0.02) * nt + Vector3(0.006, 0.0, 0.02) * blue
	# Levanta os meios-tons escuros na chuva. Mantém o preto nas frestas
	# e o branco das luminárias, sem aplicar outro passe à imagem.
	var shadow := (nt + blue) * smoothstep(0.0, 0.135, lum) * (1.0 - smoothstep(0.15, 0.65, lum))
	lift += Vector3(0.025, 0.031, 0.036) * shadow * (1.0 + 0.4 * over)
	var gain := Vector3(1.0, 1.0, 1.0) + Vector3(0.06, 0.015, -0.07) * golden + Vector3(-0.05, -0.01, 0.07) * blue + Vector3(-0.06, -0.01, 0.06) * nt + Vector3(-0.02, 0.0, 0.03) * over
	c = lift + c * gain
	# curva em S (contraste) que preserva o meio
	var con := 1.065 - 0.065 * over + 0.02 * golden
	c = Vector3(_s(c.x, con), _s(c.y, con), _s(c.z, con))
	return c.clamp(Vector3.ZERO, Vector3.ONE)


static func _s(x: float, con: float) -> float:
	x = clampf(x, 0.0, 1.0)
	var y := 0.5 + (x - 0.5) * con
	# amacia as pontas para não estourar nem esmagar o preto
	var t := x * x * (3.0 - 2.0 * x)
	return clampf(lerpf(y, t, (con - 1.0) * 0.8), 0.0, 1.0)


static func make_lut(k: Vector4, n := 17) -> ImageTexture3D:
	return _lut_texture(_lut_images(k, n))


static func _lut_images(k: Vector4, n: int) -> Array[Image]:
	var imgs: Array[Image] = []
	for b in n:
		var img := Image.create(n, n, false, Image.FORMAT_RGB8)
		for g in n:
			for r in n:
				var o := grade(Vector3(r, g, b) / float(n - 1), k)
				img.set_pixel(r, g, Color(o.x, o.y, o.z))
		imgs.append(img)
	return imgs


static func _lut_texture(imgs: Array[Image]) -> ImageTexture3D:
	var n := imgs.size()
	var tex := ImageTexture3D.new()
	tex.create(Image.FORMAT_RGB8, n, n, n, false, imgs)
	return tex


func _update_lens(rain: float) -> void:
	var cam := _cam()
	var persp := cam != null and cam.projection == Camera3D.PROJECTION_PERSPECTIVE
	lens.grain = float(q("grao", 0.0))
	lens.vignette = float(cfg.get("vinheta", 0.22))
	lens.chroma = float(cfg.get("borda_colorida", 0.0025)) if persp else 0.0
	lens.sharpen = float(q("nitidez", 0.25))
	# calor tremendo sobre o asfalto: sol alto, seco, perto do meio-dia; só se vê de lado
	var heat := smoothstep(0.55, 0.85, sun_dir.y) * (1.0 - cloud) * (1.0 - (Weather.current.wet if Weather.current else 0.0))
	lens.heat = heat * (1.0 if persp else 0.0)
