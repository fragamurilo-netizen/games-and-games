class_name FieldWeather
extends RefCounted
## Um sorteio por partida, independente da IA. O corte e o tempo têm ciclos diferentes.
const OPTIONS := ["Por partida", "Seco", "Garoa", "Chuva forte"]
static var mode := 0
static var _drops: Shader


## Provas que não param com chuva: os campos, o atletismo, a estrada, o golfe, os barcos, a trilha, o hipismo, o arco e o tiro ao prato.
## Tênis, beisebol, críquete, praia, skate, escalada e BMX param ou são adiados, e seguem no seco.
const NA_CHUVA := ["rugby", "flag", "race_track", "race_pace", "field_throw", "field_jump", "boat_race", "slalom", "golf", "equestrian", "archery", "laser_run", "obstacle", "skeet"]


static func intensity(ev: Dictionary, seed_id: int) -> float:
	if ev.get("p",{}).has("modalidade"):
		return 0.0
	var tipo := str(ev.get("p", {}).get("tipo", ""))
	var script := str(ev.get("script", ""))
	if tipo not in ["futebol","lacrosse","hoquei","rugby","flag","mtb"] and script not in NA_CHUVA:
		return 0.0
	if Clima.coberto(ev):
		return 0.0
	if mode == 0:
		return [0.0, 0.0, 0.43, 0.0, 0.0, 0.0, 1.0][posmod(seed_id, 7)]
	return [0.0, 0.43, 1.0][clampi(mode-1, 0, 2)]


static func surface(cut: Array, rain: float) -> Vector2:
	# A lâmina fina acelera o rolamento. Quando o gramado satura, a água freia a bola.
	return Vector2(cut[4] * (1.0 - 0.29*rain + 0.61*rain*rain*rain), cut[5] * (1.0 - 0.24*rain))


static func light(parent: Node3D, env: Environment, sun: DirectionalLight3D, sky: ShaderMaterial, night: bool, rain: float) -> void:
	sky.set_shader_parameter("storm", rain)
	sky.set_shader_parameter("layers", int(Gfx.pick([0,0,5,9,12])))
	if rain > 0.0:
		sun.light_energy *= lerpf(1.0,0.40,rain)
		sun.shadow_opacity *= lerpf(1.0,0.48,rain)
		sun.shadow_blur += 1.1 * rain
		sun.light_color = sun.light_color.lerp(Color("#dfeaff"), rain * 0.68)
		env.fog_depth_end = lerpf(env.fog_depth_end,147.0,rain)
		env.fog_light_color = env.fog_light_color.lerp(Color("#39425a") if night else Color("#8d8c91"),rain)
		if not night:
			env.fog_aerial_perspective = lerpf(env.fog_aerial_perspective, 0.25, rain)      # arquibancada, árvore e serra somem na mesma cor
		env.fog_density += 0.15 * rain
		env.fog_sun_scatter *= 1.0 - 0.65 * rain
		env.ambient_light_energy *= 1.0 + 0.45 * rain
		# O céu encoberto alarga os reflexos do sol. À noite a cena
		# usa os projetores de estádio, sem simular um segundo sol.
		if not night and Gfx.at(Gfx.ALTA):
			sun.light_angular_distance = lerpf(sun.light_angular_distance, 1.08, rain)
			sun.light_specular *= maxf(0.0, 1.0 - rain * 1.6)       # sem disco de sol não há rastro de brilho na água
			env.fog_depth_begin = lerpf(env.fog_depth_begin, 7.5, rain)
		env.tonemap_exposure *= 1.0 + 0.14 * rain
		if Sport.draw_anim:
			_rain(parent, rain)
	if Gfx.at(Gfx.ULTRA) or (rain > 0.0 and Gfx.at(Gfx.ALTA)):
		env.volumetric_fog_enabled = true
		env.volumetric_fog_density = 0.00035 + rain * 0.0020
		env.volumetric_fog_length = 129.0 if rain > 0 else 96.0
		env.volumetric_fog_albedo = Color(0.78, 0.83, 0.90)
		env.volumetric_fog_anisotropy = 0.42
		env.volumetric_fog_detail_spread = 1.55
		env.volumetric_fog_sky_affect = 0.0
		env.volumetric_fog_ambient_inject = 0.14
		sun.light_volumetric_fog_energy = 1.8 if night else 1.05


## Uma malha instanciada para os dois planos de chuva. O shader recicla
## cada gota quando ela deixa o volume da câmera. O chão fica em y = 0.
static func _rain(parent: Node3D, intensity_value: float) -> void:
	if _drops == null:
		_drops = load("res://assets/shaders/showers.gdshader")
	var sm := ShaderMaterial.new()
	sm.shader = _drops
	sm.set_shader_parameter("calm",Hud.calm)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = sm
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	mm.instance_count = int(lerpf(0.44, 1.0, intensity_value) * float(Gfx.pick([1750, 3700, 7400, 11200, 15360])))
	var buf := PackedFloat32Array()
	buf.resize(mm.instance_count * 12)
	for i in mm.instance_count:
		buf[i * 12] = 1.0
		buf[i * 12 + 5] = 1.0
		buf[i * 12 + 10] = 1.0
	mm.buffer = buf
	var field := MultiMeshInstance3D.new()
	field.name = "Chuva"
	field.multimesh = mm
	field.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	field.custom_aabb = AABB(Vector3(-250, -50, -250), Vector3(500, 300, 500))
	parent.add_child(field)
