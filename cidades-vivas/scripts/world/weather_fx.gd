class_name WeatherFx
extends Node3D
## O que se vê do clima (cap. 22): céu fechado e luz do sol fraca com nuvem, neblina na chuva,
## gotas caindo em volta da câmera e anéis de chuva na água (`rain` no `water.gdshader`).
## Não mexe no `SkyRig`: roda depois dele no quadro (`process_priority`) e ajusta o que ele acabou
## de calcular (sol, céu, ambiente, neblina). Quantidades em `data/weather.json`, campo `visual`.

const RAIN_RENDER_LAYER := 1 << 19 # reservada à precipitação, não à física da cena

var sky: SkyRig
var rain_ps: GPUParticles3D
var cloud := 0.0               # 0..1, segue o estado do tempo devagar
var _cfg: Dictionary = {}
var _cut_box: GPUParticlesCollisionBox3D
var _cut_material: ShaderMaterial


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
		_build_rain()


func _build_rain() -> void:
	rain_ps = GPUParticles3D.new()
	rain_ps.name = "chuva"
	rain_ps.amount = int(_cfg.get("gotas", 6000))
	rain_ps.lifetime = 1.1
	rain_ps.preprocess = 1.0
	rain_ps.visibility_aabb = AABB(Vector3(-40, -30, -40), Vector3(80, 60, 80))
	rain_ps.local_coords = false
	rain_ps.layers = RAIN_RENDER_LAYER
	rain_ps.collision_base_size = 0.28 # metade da altura visual de uma gota (~0,55 m)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(32, 1, 32)
	pm.direction = Vector3(0.12, -1, 0.05)
	pm.spread = 3.0
	pm.initial_velocity_min = 17.0
	pm.initial_velocity_max = 21.0
	pm.gravity = Vector3(0, -9.8, 0)
	pm.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
	rain_ps.process_material = pm
	# gota = risco fino e alongado na direção da queda
	var qm := QuadMesh.new()
	qm.size = Vector2(0.018, 0.55)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	sm.albedo_color = Color(0.78, 0.84, 0.9, 0.35)
	sm.disable_receive_shadows = true
	qm.material = sm
	rain_ps.draw_pass_1 = qm
	rain_ps.emitting = false
	add_child(rain_ps)


func cut_shelter(b: Building) -> void:
	if not rain_ps:
		return
	var shelter: GPUParticlesCollisionBox3D
	if b and b.cut_level >= 0 and b.lot.get("abrigo_chuva", false):
		shelter = b.get_node_or_null("AbrigoChuva_%d" % b.cut_level) as GPUParticlesCollisionBox3D
	if shelter == _cut_box:
		return
	_cut_box = shelter
	if not shelter:
		rain_ps.material_override = null
		return
	if not _cut_material:
		_cut_material = ShaderMaterial.new()
		_cut_material.shader = preload("res://assets/shaders/rain_cutaway.gdshader")
	_cut_material.set_shader_parameter("shelter_inverse", shelter.global_transform.affine_inverse())
	_cut_material.set_shader_parameter("shelter_half_size", Vector2(shelter.size.x, shelter.size.z) * 0.5)
	_cut_material.set_shader_parameter("cut_floor_world_y", b.global_position.y + b.plan.floor_y(b.cut_level))
	rain_ps.material_override = _cut_material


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
	cloud = move_toward(cloud, target_cloud(), delta * 0.02)
	var rain := wx.rain
	if Ocean.current and Ocean.current.mat_near:
		Ocean.current.mat_near.set_shader_parameter("rain", rain)
	Water.set_rain(rain)
	if sky and sky.atmos == null:
		_grade(rain)      # com a Atmosphere, céu, nuvem e neblina são dela
	if rain_ps:
		var cam := get_viewport().get_camera_3d()
		if cam:
			var f := cam.global_position
			var fw := -cam.global_transform.basis.z
			if fw.y < -0.05:
				f += fw * ((0.0 - f.y) / fw.y)        # onde a câmera olha, no chão
			rain_ps.global_position = f + Vector3(0, 22, 0)
		rain_ps.emitting = rain > 0.05
		rain_ps.amount_ratio = clampf(rain, 0.05, 1.0)
		var pm := rain_ps.process_material as ParticleProcessMaterial
		var w := wx.wind
		pm.direction = Vector3(0.012 * w, -1, 0.006 * w)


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
