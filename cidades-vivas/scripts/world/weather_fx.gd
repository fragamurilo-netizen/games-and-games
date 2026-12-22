class_name WeatherFx
extends Node3D
## O que se vê do clima (cap. 22): céu fechado e luz do sol fraca com nuvem, neblina na chuva,
## gotas caindo em volta da câmera e anéis de chuva na água (`rain` no `water.gdshader`).
## Não mexe no `SkyRig`: roda depois dele no quadro (`process_priority`) e ajusta o que ele acabou
## de calcular (sol, céu, ambiente, neblina). Quantidades em `data/weather.json`, campo `visual`.

var sky: SkyRig
var rain_ps: GPUParticles3D
var cloud := 0.0               # 0..1, segue o estado do tempo devagar
var _cfg: Dictionary = {}
var _last_rain := -1.0
var _tilt := -1.0


static func build(parent: Node3D, s: SkyRig) -> WeatherFx:
	var fx := WeatherFx.new()
	fx.name = "ClimaVisual"
	fx.sky = s
	fx.process_priority = 50
	parent.add_child(fx)
	return fx


func _ready() -> void:
	if Weather.current:
		_cfg = Weather.current.cfg.get("visual", {})
	if DisplayServer.get_name() != "headless":
		# A Atmosphere aplica a qualidade depois de montar WeatherFx.
		_build_rain.call_deferred()


func _build_rain() -> void:
	rain_ps = GPUParticles3D.new()
	rain_ps.name = "chuva"
	var factor := float(Atmosphere.current.q("chuva_escala", 1.0)) if Atmosphere.current else 1.0
	rain_ps.amount = maxi(roundi(float(_cfg.get("gotas", 6000)) * factor), 1)
	rain_ps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rain_ps.fixed_fps = 30 if factor < 1.0 else 60
	rain_ps.lifetime = 1.35
	rain_ps.preprocess = 1.25
	rain_ps.visibility_aabb = AABB(Vector3(-53, -36, -53), Vector3(106, 40, 106))
	rain_ps.local_coords = false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(32, 1, 32)
	pm.direction = Vector3.DOWN
	pm.spread = 2.5
	pm.initial_velocity_min = 17.0
	pm.initial_velocity_max = 21.0
	pm.gravity = Vector3(0, -1.4, 0)
	pm.collision_mode = ParticleProcessMaterial.COLLISION_DISABLED
	rain_ps.process_material = pm
	# gota = risco fino e alongado na direção da queda
	var qm := QuadMesh.new()
	qm.size = Vector2(0.038, 0.73)
	var sm := ShaderMaterial.new()
	sm.shader = load("res://assets/shaders/rain_streak.gdshader")
	qm.material = sm
	rain_ps.draw_pass_1 = qm
	rain_ps.emitting = false
	add_child(rain_ps)


func target_cloud() -> float:
	var wx := Weather.current
	if wx == null:
		return 0.0
	var c: Dictionary = _cfg.get("nuvens", {"sol": 0.05, "nublado": 0.65, "chuva": 0.85, "temporal": 1.0})
	return float(c.get(wx.state, 0.0))


func _process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	var wx := Weather.current
	if wx == null:
		return
	var rain := wx.rain
	if rain != _last_rain:
		_last_rain = rain
		if Ocean.current and Ocean.current.mat_near:
			Ocean.current.mat_near.set_shader_parameter("rain", rain)
		# A água do mapa e as piscinas leem cv_weather diretamente.
	if sky and sky.atmos == null:
		cloud = move_toward(cloud, target_cloud(), delta * 0.02)
		_grade(rain)
	if rain_ps == null:
		return
	var cam := get_viewport().get_camera_3d()
	var rig := cam.get_parent() as CameraRig if cam else null
	if rain < 0.015 or cam == null or (rig and rig.indoor):
		if rain_ps.visible:
			rain_ps.emitting = false
			rain_ps.visible = false
		return
	# A câmera pode estar na serra, a centenas de metros do plano y = 0.
	var focus := rig.focus if rig else cam.global_position - cam.global_basis.z * 12.0
	var tilt := minf(wx.gust_wind * 0.032, 0.66)
	var drift := Vector3(wx.wind_dir.x, 0, wx.wind_dir.y) * tilt
	var emitter := focus + Vector3.UP * 19.0 - drift * 15.0
	var restart := not rain_ps.visible or rain_ps.global_position.distance_squared_to(emitter) > 900.0
	rain_ps.global_position = emitter
	if absf(tilt - _tilt) > 0.006:
		_tilt = tilt
		var pm := rain_ps.process_material as ParticleProcessMaterial
		pm.direction = (Vector3.DOWN + drift).normalized()
	rain_ps.amount_ratio = clampf(rain, 0.05, 1.0)
	rain_ps.visible = true
	rain_ps.emitting = true
	if restart:
		rain_ps.restart()


func _grade(rain: float) -> void:
	## Por cima do que o SkyRig pôs neste quadro: nuvem apaga o sol e acinzenta o céu.
	var c := cloud
	sky.sun.light_energy *= 1.0 - 0.72 * c
	sky.sun.shadow_opacity = 1.0 - 0.6 * c
	var grey := Color("#8d969c").lerp(Color("#5c656c"), rain)
	sky.sky_mat.sky_top_color = sky.sky_mat.sky_top_color.lerp(grey * (1.0 - sky.night * 0.85), c * 0.85)
	sky.sky_mat.sky_horizon_color = sky.sky_mat.sky_horizon_color.lerp(grey.lightened(0.15) * (1.0 - sky.night * 0.85), c * 0.8)
	sky.sky_mat.ground_horizon_color = sky.sky_mat.sky_horizon_color
	sky.env.ambient_light_energy *= 1.0 - 0.2 * c
	sky.env.adjustment_saturation = lerpf(1.08, 0.86, c)
	var fog := rain * float(_cfg.get("neblina_chuva", 0.012))
	sky.env.fog_enabled = fog > 0.0005
	sky.env.fog_light_color = grey
	sky.env.fog_density = fog
	sky.env.fog_sky_affect = 0.3
