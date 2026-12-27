extends Node3D


const Avatar = preload("res://scripts/reality/view/avatar.gd")
const PALETTE := {"entrada": ["12399c", "34eed9"], "saida": ["442491", "ff4580"],
	"lider": ["34239d", "75dfff"], "final": ["70234d", "ffbd48"]}
const REACTIONS := {"entrada": ["sorriso_torto", "concorda", "sorriso"],
	"saida": ["engole", "olhos_molhados", "suspira"],
	"lider": ["espanto", "sorriso", "palmas"], "final": ["espanto", "mao_peito", "riso"]}
var lens := Camera3D.new()
var lead := Avatar.new()
var guest: Node3D
var led := ShaderMaterial.new()
var kind := ""
var accent := Color.WHITE
var _fx: MultiMesh
var _phase := -1
var _focus := Vector3.ZERO
var _compat := false
var _show := 0.0
var _composure := 0.0
var _joy := true


func setup(k: String, star: RefCounted, other: RefCounted, loaded: Dictionary) -> void:
	kind = k
	_show = 0.6 * star.t("extroversao") + 0.4 * star.t("impulsividade")
	_composure = 0.5 * star.t("autocontrole") + 0.5 * star.t("autoconfianca")
	if other:
		_joy = other.t("empatia") + other.t("autocontrole") > other.t("competitividade") + 0.16
	accent = Color(PALETTE[k][1])
	_compat = RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("08091d")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("c7d3f8")
	e.ambient_light_energy = 0.28
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = 0.98
	if not _compat:
		e.glow_enabled = true
		e.glow_strength = 0.66
		e.glow_intensity = 0.45
		e.glow_hdr_threshold = 1.4
		var dof := CameraAttributesPractical.new()
		dof.dof_blur_far_enabled = true
		dof.dof_blur_far_transition = 2.0
		dof.dof_blur_amount = 0.045
		lens.attributes = dof
	lens.environment = e
	lens.near = 0.06
	lens.far = 16.0
	add_child(lens)
	lens.position = Vector3(0, 1.5, 3.2)
	_lamp(Vector3(-1.35, 1.5, 1.65), 1.75, Color("fff0e3"), true)
	_lamp(Vector3(1.4, 0.42, 1.6), 0.82, Color("d0e7ff"))
	_lamp(Vector3(0.8, 0.8, -1.1), 1.95, accent.lerp(Color.WHITE, 0.43))
	_lamp(Vector3(-1.15, 0.7, -1.3), 1.2, Color("9ecbff"))
	_set_build()
	_actor(lead, star, loaded.get(star.id))
	if other != null:
		guest = Avatar.new()
		_actor(guest, other, loaded.get(other.id))


func _actor(a: Node3D, p: RefCounted, source: Node3D) -> void:
	add_child(a)
	a.selected = true
	a.set_personality(p.traits)
	var outfit: String = p.outfit if p.outfit.get_slice(":", 0) in ["casual", "festa", "prova"] else "casual"
	if kind == "lider": outfit = "prova:%d" % (p.id % 4)
	a.setup(p.looks, hash(p.nome), outfit, source, true)


func _lamp(dir: Vector3, power: float, tint: Color, shadows := false) -> void:
	var key := DirectionalLight3D.new()
	add_child(key)
	key.look_at(-dir)
	key.light_color = tint
	key.light_energy = power * ((0.3 if dir.z < 0.0 else 0.49) if _compat else 1.0)
	key.shadow_enabled = shadows
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 8.0
	key.shadow_blur = 1.36
	key.shadow_bias = 0.03 if _compat else 0.012
	key.shadow_normal_bias = 0.9 if _compat else 0.55


func _mesh(shape: Mesh, mat: Material, at: Vector3) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = shape
	item.material_override = mat
	item.position = at
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(item)
	return item


func _finish(color: Color, light := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.27
	m.metallic = 0.64
	if light:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = 0.55 if _compat else 1.55
	return m


func _set_build() -> void:
	led.shader = preload("res://assets/shaders/reality_stage.gdshader")
	led.set_shader_parameter("ink", Color(PALETTE[kind][0]))
	led.set_shader_parameter("accent", accent)
	var arc := CylinderMesh.new()
	arc.top_radius = 3.7
	arc.bottom_radius = 3.7
	arc.radial_segments = 96
	arc.height = 5.6
	arc.cap_top = false
	arc.cap_bottom = false
	_mesh(arc, led, Vector3(0, 1.8, 0))
	var metal := _finish(Color("24253e"))
	var neon := _finish(accent, true)
	var disc := CylinderMesh.new()
	disc.top_radius = 3.7
	disc.bottom_radius = 3.7
	disc.height = 0.11
	_mesh(disc, metal, Vector3(0, -0.056, 0))
	for r: float in [1.22, 1.28, 2.5, 3.56]:
		var ring := TorusMesh.new()
		ring.inner_radius = r - 0.014
		ring.outer_radius = r + 0.014
		_mesh(ring, neon, Vector3.ZERO)
	for i in range(-6, 7):
		if abs(i) < 3: continue
		var dir := Vector3(sin(i * 0.175), 0, -cos(i * 0.175))
		for j in 2:
			var fin := BoxMesh.new()
			fin.size = Vector3(0.12 if j == 0 else 0.021, 4.6, 0.12)
			_mesh(fin, metal if j == 0 else neon, dir * (3.4 - 0.1 * j) + Vector3.UP * 2.3).rotation.y = -i * 0.175
	if kind != "final": return
	var paper := BoxMesh.new()
	paper.size = Vector3(0.026, 0.049, 0.002)
	paper.material = _finish(Color("ffcd53"), true)
	_fx = MultiMesh.new()
	_fx.transform_format = MultiMesh.TRANSFORM_3D
	_fx.mesh = paper
	_fx.instance_count = 132
	var fall := MultiMeshInstance3D.new()
	fall.multimesh = _fx
	add_child(fall)


func _rain(t: float) -> void:
	for i in _fx.instance_count:
		var v := Vector3(2.6 * sin(i * 42.0) + 0.23 * sin(i + t * 3.5), 3.22 - fposmod(i * 0.725 + t * (0.87 + 0.22 * sin(i)), 3.35), -1.05 + 1.6 * cos(i * 105.5))
		if v.z > -0.35 and absf(v.x - 0.42) < 0.42: v.z -= 1.15
		_fx.set_instance_transform(i, Transform3D(Basis(Vector3(0.6, 0.8, 0), i + t * (3.0 + i % 4)), v))


func warm() -> bool:
	for a: Node3D in [lead, guest]:
		if a == null: continue
		a.tick({"warp": true, "pos": Vector3(0.42 if a == lead else -0.66, 0, 0)}, 0.025, 0.025)
	return lead.ready_body() and (guest == null or guest.ready_body())


func shoot(t: float, dt: float) -> void:
	var phase := 0 if t < 2.0 else (1 if t < 5.2 else 2)
	var cut := phase != _phase
	if cut:
		var reaction: String = REACTIONS[kind][phase]
		if kind == "saida" and phase == 1 and _composure > 0.56: reaction = "desvia"
		if kind == "lider" and phase == 1 and _show > 0.56: reaction = "riso"
		if kind == "entrada" and phase == 2 and _show > 0.52: reaction = "abana"
		lead.react(reaction, 0.61 + 0.39 * _show, 0.05 + 0.25 * _composure)
		if guest:
			var response: String = (["sorriso", "concorda", "palmas"] if _joy else ["engole", "suspira", "riso_preso"])[phase]
			guest.react(response, 0.85)
		_phase = phase
	led.set_shader_parameter("clock", t)
	if _fx: _rain(t)
	var happy := kind in ["lider", "final"]
	var emotion := "ansiedade" if phase == 0 else "felicidade"
	if kind == "saida" and phase > 0: emotion = "tristeza"
	if happy and phase == 2: emotion = "euforia"
	var pose := "celebrar" if happy and phase == 2 and t < 6.18 + _show else "ouvir"
	var target := Vector3(0.42, 0, 0)
	var direction := -0.16
	if kind == "entrada":
		target.z -= 1.56 * (1.0 - smoothstep(0.0, 1.54, t))
		target.x += 0.36 * (1.0 - smoothstep(0.0, 1.54, t))
	elif kind == "saida":
		var exit := smoothstep(5.85, 7.97, t)
		target += Vector3(-1.95, 0, -0.25) * exit
		direction -= 1.4 * smoothstep(5.56, 6.17, t)
	var eyes := Vector3(-0.18, 1.66, 2.8)
	if phase == 0 and guest: eyes = Vector3(-1.4, 1.63, 1.8)
	if kind == "saida" and phase == 1: eyes.y = 0.56
	if kind == "saida" and phase == 2: eyes = Vector3(-3, 1.57, 0)
	if kind == "entrada" and phase == 1: eyes = lens.global_position
	lead.tick({"pos": target, "yaw": direction, "look_at": eyes, "pose": pose, "emotion": emotion,
		"emo_w": 0.63 if phase > 0 else 0.47, "warp": t == 0.0}, dt, dt)
	if guest:
		guest.tick({"pos": Vector3(-0.66, 0, -0.14), "yaw": 0.55, "look_at": lead.head_pos(),
			"emotion": "felicidade" if _joy else "frustracao", "emo_w": 0.56, "pose": "ouvir", "warp": t == 0.0}, dt, dt)
	var head := lead.head_pos()
	_focus = head if cut else _focus.lerp(head, 1.0 - exp(-dt * 3.0))
	var aim := _focus
	match phase:
		0:
			var u := smoothstep(0, 2.7, t)
			lens.fov = 35.0 - 6.0 * u
			aim += Vector3(-0.4, -0.58 + 0.24 * u, 0)
			lens.position = Vector3(-1.2 + 1.25 * u, 1.09 + 0.37 * u, 3.27 - 0.74 * u)
			if kind == "saida":
				lens.position = Vector3(1.46 - u, 1.64, 2.8 - 0.6 * u)
			if kind == "lider":
				lens.position = Vector3(0.82 - u, 0.81 + 0.39 * u, 3.2 - 0.8 * u)
		1:
			var u := smoothstep(1.55, 5.8, t)
			lens.fov = 19.5 - 2.5 * u
			lens.position = aim + Vector3(-0.54 + 0.56 * u, 0.06, 1.88 - 0.18 * u)
			if kind == "saida": lens.position.x += 0.66
			aim += Vector3(-0.16, -0.068, 0)
		2:
			var u := smoothstep(4.8, 8.4, t)
			lens.fov = 29.5 + 4.0 * u
			aim = Vector3(0.02, 1.37 - 0.24 * u, 0)
			lens.position = Vector3(0.68 - 1.54 * u, 1.52 - 0.58 * u, 3.04 + 0.43 * u)
			if kind == "saida":
				aim.x = _focus.x - 0.23
				lens.position.x = aim.x - 0.4
	lens.look_at(aim)
	if lens.attributes:
		lens.attributes.dof_blur_far_distance = lens.position.distance_to(head) + 0.28
