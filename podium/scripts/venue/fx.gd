class_name Fx
extends RefCounted
## Partículas simples: respingo, poeira, faíscas, confete.


static func burst(parent: Node3D, kind: String, amount := 40) -> GPUParticles3D:
	var D := {
		# cor, tamanho, vel min, vel max, abertura, gravidade, vida
		"agua": [Color(0.92, 0.97, 1.0, 0.9), 0.05, 1.2, 4.2, 40.0, 9.8, 0.75],
		"poeira": [Color("#b9a27a", 0.15), 0.52, 0.3, 1.5, 75.0, 0.25, 1.1],
		"areia": [Color("#dcc28e", 0.95), 0.016, 0.9, 3.6, 42.0, 9.8, 0.75],
		"terra": [Color("#8a6238"), 0.045, 1.0, 3.4, 45.0, 9.8, 0.7],
		"saibro": [Color("#c06a44", 0.20), 0.34, 0.3, 1.3, 60.0, 0.9, 0.9],
		"grama": [Color("#6d8a3c", 0.95), 0.012, 0.7, 2.4, 55.0, 9.8, 0.55],
		"magnesio": [Color(0.93, 0.94, 0.95, 0.13), 0.34, 0.15, 0.8, 90.0, 0.25, 1.5],
		"faisca": [Color("#ffd870"), 0.02, 1.0, 3.5, 90.0, 6.0, 0.35],
		"prato": [Color("#ff7a2a"), 0.05, 1.5, 6.0, 180.0, 9.8, 1.0],
		"suor": [Color(0.9, 0.95, 1.0, 0.8), 0.018, 1.0, 3.0, 60.0, 9.8, 0.45],
	}
	var d: Array = D[kind]
	var p := GPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.amount = amount
	p.lifetime = d[6]
	p.explosiveness = 0.92
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3.UP
	m.spread = d[4]
	m.initial_velocity_min = d[2]
	m.initial_velocity_max = d[3]
	m.gravity = Vector3(0, -float(d[5]), 0)
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = 0.18
	m.scale_min = 0.4
	m.scale_max = 1.3
	var g := Gradient.new()
	g.set_color(0, d[0])
	g.set_color(1, Color(d[0], 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	m.color_ramp = gt
	p.process_material = m
	if kind == "agua" or kind == "suor":
		# a gota estica no rumo da queda; o eixo Y da partícula leva esse rumo até o desenho
		m.particle_flag_align_y = true
		m.scale_min = 0.35
		m.scale_max = 1.5
		m.damping_min = 0.2
		m.damping_max = 1.4
		p.draw_pass_1 = _drops(1.0 if kind == "agua" else 0.55, 1.0 if kind == "agua" else 0.0)
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if kind == "agua":
			p.amount = int(amount * 2.2)
	elif kind in ["poeira", "magnesio", "saibro"]:
		p.draw_pass_1 = _nuvem(float(d[1]))
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.damping_min = 0.8
		m.damping_max = 2.2
	else:
		p.draw_pass_1 = _quad(float(d[1]))
	p.visibility_aabb = AABB(Vector3(-6, -3, -6), Vector3(12, 12, 12))
	parent.add_child(p)
	return p


static func _nuvem(s: float) -> Mesh:
	var q := QuadMesh.new()
	var mt := ShaderMaterial.new()
	mt.shader = load("res://assets/shaders/poeira.gdshader")
	mt.set_shader_parameter("tamanho", s)
	q.material = mt
	return q


static func _drops(size: float, tufts: float) -> Mesh:
	var q := QuadMesh.new()
	var mt := ShaderMaterial.new()
	mt.shader = load("res://assets/shaders/respingo.gdshader")
	mt.set_shader_parameter("atlas", AguaTexturas.mar("respingo"))
	mt.set_shader_parameter("grossura", size)
	mt.set_shader_parameter("tufos", tufts)
	q.material = mt
	return q


static func _quad(s: float) -> Mesh:
	var q := SphereMesh.new()
	q.radius = s * 0.5
	q.height = s
	q.radial_segments = 6
	q.rings = 3
	var mt := StandardMaterial3D.new()
	mt.vertex_color_use_as_albedo = true
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.roughness = 0.4
	q.material = mt
	return q


static func at(p: GPUParticles3D, pos: Vector3, dir := Vector3.UP) -> void:
	if not Sport.draw_anim:
		return
	p.global_position = pos
	(p.process_material as ParticleProcessMaterial).direction = dir
	p.restart()
	Replay.fx(p, pos, dir)


static func confetti(parent: Node3D, pos: Vector3, box := Vector3(6, 1, 4)) -> void:
	for c: Color in [Hud.CORAL, Hud.GOLD, Hud.TEAL, Hud.VIOLET]:
		var p := GPUParticles3D.new()
		p.amount = 90
		p.lifetime = 5.0
		p.preprocess = 0.5
		var m := ParticleProcessMaterial.new()
		m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		m.emission_box_extents = box
		m.direction = Vector3(0, -1, 0)
		m.spread = 40
		m.initial_velocity_min = 0.2
		m.initial_velocity_max = 0.9
		m.gravity = Vector3(0, -0.9, 0)
		m.angular_velocity_min = -300
		m.angular_velocity_max = 300
		m.particle_flag_rotate_y = true
		m.color = c
		p.process_material = m
		var q := QuadMesh.new()
		q.size = Vector2(0.07, 0.04)
		var mt := StandardMaterial3D.new()
		mt.vertex_color_use_as_albedo = true
		mt.cull_mode = BaseMaterial3D.CULL_DISABLED
		mt.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		q.material = mt
		p.draw_pass_1 = q
		parent.add_child(p)
		p.position = pos
