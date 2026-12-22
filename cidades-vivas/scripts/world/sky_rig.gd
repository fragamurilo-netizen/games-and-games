class_name SkyRig
extends Node3D
## Céu, sol, lua e ambiente. Segue o relógio: nascer pelo leste, sol alto ao norte (hemisfério
## sul), pôr pelo oeste, noite azulada. Atualiza cv_night (janelas e postes acendem).

var sun: DirectionalLight3D
var moon: DirectionalLight3D
var env: Environment
var world_env: WorldEnvironment
var sky_mat: ProceduralSkyMaterial
var night := 0.0
var fixed_hour := -1.0   ## para capturas de tela: força uma hora
var atmos: Atmosphere    ## quando existe, ela calcula céu, sol, lua, névoa e filtro (cap. 22)


func _ready() -> void:
	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#5d8fc4")
	sky_mat.sky_horizon_color = Color("#bcd3e0")
	sky_mat.ground_bottom_color = Color("#4a4f52")
	sky_mat.ground_horizon_color = Color("#a8b4ba")
	sky_mat.sun_angle_max = 20.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#2a3139")
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.65
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.0
	env.ssao_enabled = true
	env.ssao_radius = 0.86
	env.ssao_intensity = 1.4
	env.ssao_power = 1.4
	env.ssao_detail = 0.34
	env.ssao_horizon = 0.06
	env.ssao_light_affect = 0.28
	env.ssao_ao_channel_affect = 0.4
	env.ssil_enabled = bool(DB.cfg("grafico.ssil", true))
	env.ssil_radius = 4.0
	env.ssil_intensity = 0.8
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.1
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	env.adjustment_contrast = 1.04
	world_env = WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)
	sun = DirectionalLight3D.new()
	sun.name = "sol"
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 140.0
	sun.directional_shadow_blend_splits = true
	sun.shadow_blur = 0.72
	sun.shadow_bias = 0.055
	sun.shadow_normal_bias = 1.45
	sun.light_angular_distance = 0.53
	add_child(sun)
	moon = DirectionalLight3D.new()
	moon.name = "lua"
	moon.shadow_enabled = true
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	moon.directional_shadow_max_distance = 90.0
	moon.light_color = Color("#9fb6e6")
	add_child(moon)
	update_sky()


func _process(_delta: float) -> void:
	update_sky()


func update_sky() -> void:
	var h := fixed_hour if fixed_hour >= 0.0 else Clock.hour_f()
	if atmos:
		atmos.update(h)
		return
	# As prévias de interior e os testes sem clima também usam a câmera
	# a 90 m do personagem. No zoom fechado a segunda cascata precisa
	# cobrir a rua, sem desperdiçar resolução no espaço vazio até a lente.
	var cam := get_viewport().get_camera_3d()
	if cam and cam.projection == Camera3D.PROJECTION_ORTHOGONAL:
		var rig := cam.get_parent() as CameraRig
		if rig:
			var dist := maxf(cam.global_position.distance_to(rig.focus), 1.0)
			var reach := maxf(cam.size * 1.15, 10.0)
			sun.directional_shadow_max_distance = dist + reach
			sun.directional_shadow_split_1 = clampf((dist - reach) / (dist + reach), 0.08, 0.84)
			sun.directional_shadow_fade_start = 0.96
			moon.directional_shadow_max_distance = dist + reach
	else:
		sun.directional_shadow_max_distance = 140.0
		sun.directional_shadow_split_1 = 0.15
		moon.directional_shadow_max_distance = 90.0
	var theta := (h - 6.0) / 12.0 * PI
	var s := Vector3(cos(theta), sin(theta) * 0.88, -sin(theta) * 0.42).normalized()
	var sh := s.y
	var day := smoothstep(-0.08, 0.18, sh)
	night = 1.0 - smoothstep(-0.12, 0.1, sh)
	var golden := smoothstep(0.45, 0.05, sh) * day
	if sh > -0.05:
		sun.visible = true
		var dir := -s
		if absf(dir.y) > 0.999:
			dir = Vector3(0.01, -1, 0.0)
		sun.look_at_from_position(Vector3.ZERO, dir, Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.99 else Vector3.FORWARD)
		sun.light_color = Color("#fff4e2").lerp(Color("#ffa964"), golden)
		sun.light_energy = lerpf(0.0, 1.75, day) * (1.0 - golden * 0.3)
	else:
		sun.visible = false
	var m := Vector3(-0.4, 0.8, 0.45).normalized()
	moon.look_at_from_position(Vector3.ZERO, -m, Vector3.UP)
	moon.light_energy = 0.16 * night
	moon.visible = night > 0.02
	sky_mat.sky_top_color = Color("#0b1426").lerp(Color("#4f86c6"), day)
	sky_mat.sky_horizon_color = Color("#1b2438").lerp(Color("#c8dbe6"), day).lerp(Color("#f2a66a"), golden * 0.7)
	sky_mat.ground_horizon_color = sky_mat.sky_horizon_color
	env.ambient_light_energy = lerpf(0.1, 0.62, day)
	env.ambient_light_sky_contribution = lerpf(0.78, 0.86, day)
	env.ambient_light_color = Color("#263854").lerp(Color("#b8ada1"), day)
	env.background_color = Color("#0d121b").lerp(Color("#33404c"), day)
	env.tonemap_exposure = lerpf(1.1, 1.0, day)
	RenderingServer.global_shader_parameter_set("cv_night", night)
