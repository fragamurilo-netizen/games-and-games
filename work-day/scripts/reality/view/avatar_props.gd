extends Node3D


## Objetos que aparecem nas mãos conforme a pose (anim.items): copo, garfo, espátula, frigideira,
## prato, esponja, escova, halter, vassoura, roupa, cartas, fone, caixa da prova. Malhas feitas por
## código e divididas por todos. Fica dentro do esqueleto, então usa as coordenadas dele.

const Models := preload("res://scripts/reality/view/prop_models.gd")

static var _meshes: Dictionary = {}
var _nodes: Dictionary = {}


func sync(a: Object) -> void:
	var used := {}
	for it: Array in a.items:
		var id: String = it[0]
		var key := id
		var xf: Transform3D
		if it[1] is Transform3D:
			xf = it[1]
		else:
			key = "%s%d" % [id, it[1]]
			xf = a.palm_at(a._cur_rot, a._cur_root, int(it[1]))
		var opts: Dictionary = it[2] if it.size() > 2 else {}
		if opts.has("index"):
			key += str(opts.index)
		if opts.has("side"):
			var palm: Vector3 = a.palm_at(a._cur_rot, a._cur_root, opts.side).origin
			var weight := lerpf(1.0, float(opts.weight), smoothstep(0.0, 1.0, a._blend))
			xf.origin += (palm - (opts.grip as Vector3)) * weight
		if not xf.is_finite():
			continue
		used[key] = true
		if not _nodes.has(key):
			var n: Node3D
			if id == "baforada":
				n = _smoke(16, 1.5, 0.55, 0.035)
			elif id == "jato":
				var j := CPUParticles3D.new()
				j.amount = 46
				j.lifetime = 0.42
				j.local_coords = false
				j.direction = Vector3(0, -0.4, 1)
				j.spread = 7.0
				j.initial_velocity_min = 0.7
				j.initial_velocity_max = 1.2
				j.gravity = Vector3(0, -9.8, 0)
				var pingo := _ball(0.0052)
				pingo.radial_segments = 6
				pingo.rings = 3
				pingo.material = _mat("#a8944e", 0.25)
				j.mesh = pingo
				j.layers = HumanBuilder.BODY_LAYER
				n = j
			else:
				var mi := MeshInstance3D.new()
				mi.layers = HumanBuilder.BODY_LAYER
				n = mi
				if id.begins_with("cigarro"):
					var fio := _smoke(9, 2.4, 0.16, 0.010)
					fio.position = Vector3(0.046 if id == "cigarro" else -0.046, -0.075, 0.022)
					fio.direction = Vector3.UP
					n.add_child(fio)
			add_child(n)
			_nodes[key] = n
			for f: Node in n.get_children():
				if f is CPUParticles3D and is_inside_tree():
					(f as CPUParticles3D).emitting = true
		if _nodes[key] is MeshInstance3D:
			var held := _nodes[key] as MeshInstance3D
			var asset := mesh(id, a.lod > 0)
			if held.mesh != asset:
				held.mesh = asset
			if id.begins_with("pf"):
				held.set_instance_shader_parameter("porcao", 1.0 - clampf(a.meal.progress, 0.0, 1.0))
			elif id in ["taca", "caipirinha", "copo"]:
				var cycle: float = a.pose_t / (3.9 + 0.7 * a._var)
				var amount := floorf(cycle) + smoothstep(0.24, 0.45, fposmod(cycle, 1.0))
				held.set_instance_shader_parameter("bebido", 0.94 * (1.0 - exp(-amount * 0.21)))
			elif opts.has("spoon"):
				held.set_instance_shader_parameter("colher", opts.spoon)
		(_nodes[key] as Node3D).transform = xf
		if _nodes[key] is CPUParticles3D:
			(_nodes[key] as CPUParticles3D).emitting = true
		(_nodes[key] as Node3D).visible = true
	for k: String in _nodes:
		if not used.has(k):
			if _nodes[k] is CPUParticles3D:
				(_nodes[k] as CPUParticles3D).emitting = false      # a fumaça que já saiu termina de subir
			else:
				(_nodes[k] as Node3D).visible = false


## Fumaça leve: cartões macios que crescem e somem subindo.
static func _smoke(n: int, life: float, speed: float, size: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = n
	p.lifetime = life
	p.local_coords = false
	p.emitting = false
	p.direction = Vector3(0, 0.15, 1)
	p.spread = 9.0
	p.gravity = Vector3(0, 0.22, 0)
	p.initial_velocity_min = speed * 0.7
	p.initial_velocity_max = speed
	p.damping_min = speed * 0.55
	p.damping_max = speed * 0.8
	p.angle_max = 360.0
	p.scale_amount_min = size
	p.scale_amount_max = size * 1.5
	var c := Curve.new()
	c.add_point(Vector2(0, 0.35))
	c.add_point(Vector2(1, 1.0))
	c.max_value = 6.0
	c.set_point_value(1, 5.5)
	p.scale_amount_curve = c
	var g := Gradient.new()
	g.set_color(0, Color(0.86, 0.88, 0.92, 0.30))
	g.set_color(1, Color(0.80, 0.83, 0.88, 0.0))
	p.color_ramp = g
	var q := QuadMesh.new()
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.billboard_keep_scale = true
	var t := GradientTexture2D.new()
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	t.gradient = Gradient.new()
	t.gradient.set_color(0, Color(1, 1, 1, 0.8))
	t.gradient.set_color(1, Color(1, 1, 1, 0))
	m.albedo_texture = t
	q.material = m
	p.mesh = q
	p.layers = HumanBuilder.BODY_LAYER
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


func clear() -> void:
	for k: String in _nodes:
		(_nodes[k] as Node3D).visible = false


static func _mat(hex: String, rough := 0.6, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.html(hex)
	m.roughness = rough
	m.metallic = metal
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## Muitas cópias da mesma peça numa superfície só.
static func _many(m: Mesh, xs: Array, mat: Material) -> Array:
	var st := SurfaceTool.new()
	for x: Transform3D in xs:
		st.append_from(m, 0, x)
	return [st.commit(), Transform3D.IDENTITY, mat]


static func _grain(sx: float, sy: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = sx
	s.height = sy
	s.radial_segments = 6
	s.rings = 3
	return s


static func _plate(kind: int, distant: bool) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = 90 + kind
	var P: Array = []
	var heap := func(at: Vector2, rad: float, hgt: float, n: int, sz: float) -> Array:
		var xs: Array = []
		for i in (maxi(6, n / 8) if distant else n):
			var d := sqrt(r.randf()) * rad
			var a := r.randf() * TAU
			var y := hgt * sqrt(maxf(0.0, 1.0 - pow(d / rad, 2.0))) * r.randf_range(0.72, 1.0)
			xs.append(Transform3D(Basis.from_euler(Vector3(r.randf() * TAU, r.randf() * TAU, r.randf() * TAU)), Vector3(at.x + cos(a) * d, 0.006 + y, at.y + sin(a) * d)).scaled_local(Vector3.ONE * r.randf_range(0.8, 1.15) * sz))
		return xs
	var dome := func(at: Vector2, rad: float, hgt: float) -> Transform3D:
		return Transform3D(Basis().scaled(Vector3(rad, hgt, rad)), Vector3(at.x, 0.003, at.y))
	var ball := _ball(1.0)
	match kind:
		0, 1:
			# arroz, feijão, bife (ou frango), alface e tomate
			P.append([ball, dome.call(Vector2(-0.032, -0.022), 0.040, 0.026), _mat("#efe9da", 0.8)])
			P.append(_many(_grain(0.0021, 0.0085), heap.call(Vector2(-0.032, -0.022), 0.043, 0.030, 240, 1.0), _mat("#fbf7ea", 0.55)))
			P.append([ball, dome.call(Vector2(0.034, -0.028), 0.036, 0.011), _mat("#3a1d14", 0.12)])
			P.append(_many(_grain(0.0042, 0.0062), heap.call(Vector2(0.034, -0.028), 0.034, 0.015, 90, 1.0), _mat("#4a2418" if kind == 0 else "#1c1412", 0.22)))
			var meat := "#6b3a22" if kind == 0 else "#c98a45"
			for k in 3:
				P.append([ball, Transform3D(Basis(Vector3.UP, 0.4 + k * 0.5).scaled(Vector3(0.034 - 0.006 * k, 0.0085, 0.021)), Vector3(0.010 + 0.014 * k, 0.012 + 0.002 * k, 0.038 - 0.004 * k)), _mat(meat, 0.38)])
			var marks: Array = []
			for k in 5:
				marks.append(Transform3D(Basis(Vector3.UP, 0.75), Vector3(-0.004 + 0.012 * k, 0.0212, 0.036)))
			P.append(_many(_box(Vector3(0.0022, 0.0012, 0.030)), marks, _mat("#2a150d", 0.5)))
			var leaves: Array = []
			for k in 7:
				leaves.append(Transform3D(Basis.from_euler(Vector3(r.randf_range(-0.7, 0.7), k * 0.9, r.randf_range(-0.6, 0.6))).scaled(Vector3(0.022, 0.0022, 0.017)), Vector3(-0.048 + 0.006 * (k % 3), 0.010 + 0.003 * k * 0.5, 0.040 - 0.005 * (k % 4))))
			P.append(_many(ball, leaves, _mat("#6fae3a", 0.45)))
			var toms: Array = []
			for k in 3:
				toms.append(Transform3D(Basis.from_euler(Vector3(0.35, 0, 0.2 * k)), Vector3(-0.064 + 0.013 * k, 0.020, 0.018 + 0.006 * k)))
			P.append(_many(_cyl(0.0125, 0.0125, 0.003, 18), toms, _mat("#d5321f", 0.2)))
			P.append(_many(_cyl(0.0095, 0.0095, 0.0034, 14), toms, _mat("#ee7a58", 0.25)))
			P.append(_many(_grain(0.0016, 0.003), heap.call(Vector2(0.056, 0.012), 0.017, 0.010, 90, 1.0), _mat("#d9a441", 0.9)))
		2:
			# macarrão ao molho com manjericão e queijo
			var fio: Array = []
			var tor := TorusMesh.new()
			tor.inner_radius = 0.0235
			tor.outer_radius = 0.0265
			tor.rings = 22
			tor.ring_segments = 5
			for k in 34:
				var a := r.randf() * TAU
				var d := sqrt(r.randf()) * 0.036
				fio.append(Transform3D(Basis.from_euler(Vector3(r.randf_range(-0.45, 0.45), r.randf() * TAU, r.randf_range(-0.45, 0.45))).scaled(Vector3(r.randf_range(0.7, 1.3), 1.0, r.randf_range(0.7, 1.2))), Vector3(cos(a) * d, 0.010 + 0.026 * (1.0 - d / 0.04) * r.randf(), sin(a) * d)))
			P.append(_many(tor, fio, _mat("#efc978", 0.35)))
			P.append([ball, Transform3D(Basis().scaled(Vector3(0.036, 0.012, 0.033)), Vector3(0.002, 0.030, 0.0)), _mat("#a8281a", 0.22)])
			P.append(_many(_grain(0.0052, 0.008), heap.call(Vector2(0.002, 0.0), 0.030, 0.040, 30, 1.0), _mat("#7a2418", 0.4)))
			P.append(_many(_box(Vector3(0.0016, 0.0009, 0.009)), heap.call(Vector2(0.0, 0.0), 0.034, 0.044, 60, 1.0), _mat("#fff3cf", 0.6)))
			var folha: Array = []
			for k in 3:
				folha.append(Transform3D(Basis.from_euler(Vector3(0.3, k * 2.1, 0.25)).scaled(Vector3(0.012, 0.0014, 0.0075)), Vector3(0.006 * cos(k * 2.1), 0.045, 0.006 * sin(k * 2.1))))
			P.append(_many(ball, folha, _mat("#2f7d2b", 0.35)))
		_:
			# hambúrguer com batata frita
			P.append([ball, Transform3D(Basis().scaled(Vector3(0.034, 0.010, 0.034)), Vector3(-0.026, 0.013, 0.0)), _mat("#c98340", 0.5)])
			P.append([_cyl(0.035, 0.035, 0.011, 24), Transform3D(Basis(), Vector3(-0.026, 0.026, 0)), _mat("#4a2716", 0.55)])
			P.append([_box(Vector3(0.062, 0.0026, 0.062)), Transform3D(Basis(Vector3.UP, 0.5), Vector3(-0.026, 0.0325, 0)), _mat("#f2b42c", 0.3)])
			var alf: Array = []
			for k in 8:
				alf.append(Transform3D(Basis.from_euler(Vector3(0.25 * sin(k * 2.0), k * 0.785, 0.3 * cos(k * 3.0))).scaled(Vector3(0.017, 0.0018, 0.013)), Vector3(-0.026 + cos(k * 0.785) * 0.026, 0.036, sin(k * 0.785) * 0.026)))
			P.append(_many(ball, alf, _mat("#79b843", 0.45)))
			P.append([ball, Transform3D(Basis().scaled(Vector3(0.036, 0.024, 0.036)), Vector3(-0.026, 0.040, 0)), _mat("#d08a42", 0.35)])
			var sem: Array = []
			for k in 26:
				var a := k * 2.4
				var d := 0.0055 * sqrt(float(k))
				sem.append(Transform3D(Basis(Vector3.UP, a), Vector3(-0.026 + cos(a) * d, 0.040 + 0.0245 * sqrt(maxf(0.0, 1.0 - pow(d / 0.036, 2.0))), sin(a) * d)))
			P.append(_many(_grain(0.0012, 0.0036), sem, _mat("#f7ebcf", 0.5)))
			P.append(_many(_box(Vector3(0.0062, 0.0062, 0.047)), heap.call(Vector2(0.044, 0.0), 0.030, 0.022, 30, 1.0), _mat("#edb94a", 0.5)))
	return P


static func _join(parts: Array) -> ArrayMesh:
	var out := ArrayMesh.new()
	for q: Array in parts:
		var st := SurfaceTool.new()
		st.append_from(q[0], 0, q[1])
		st.set_material(q[2])
		st.commit(out)
	return out


static func _cyl(r0: float, r1: float, h: float, sides := 20) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r1
	c.bottom_radius = r0
	c.height = h
	c.radial_segments = sides
	c.rings = 1
	return c


static func _box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b


static func _ball(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 16
	s.rings = 8
	return s


static func mesh(id: String, distant := false) -> Mesh:
	var key := id + "@longe" if distant else id
	if _meshes.has(key):
		return _meshes[key]
	var model := Models.new().build(id, distant)
	if model == null:
		_meshes[key] = _simple(id)
		return _meshes[key]
	if id in ["pf0", "pf1", "pf2", "pf3"]:
		for part: Array in _plate(int(id.right(1)), distant):
			var st := SurfaceTool.new()
			st.append_from(part[0], 0, part[1])
			var material := ShaderMaterial.new()
			material.shader = preload("res://assets/shaders/reality_porcao.gdshader")
			material.set_shader_parameter("albedo", part[2].albedo_color)
			material.set_shader_parameter("rugosidade", part[2].roughness)
			st.set_material(material)
			st.commit(model)
	_meshes[key] = model
	return model


static func _simple(id: String) -> Mesh:
	## Objetos que prop_models.gd não tem.
	var P: Array = []
	var I := Transform3D.IDENTITY
	var along := Basis(Vector3.RIGHT, PI * 0.5)        # cilindro deitado no eixo Z
	match id:
		"copo":
			var glass := _mat("#cfe6ee", 0.08)
			glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			glass.albedo_color.a = 0.34
			P = [[_cyl(0.026, 0.034, 0.1), I, glass], [_cyl(0.024, 0.029, 0.062), Transform3D(Basis(), Vector3(0, -0.014, 0)), _mat("#d9660f", 0.25)]]
		"pf0", "pf1", "pf2", "pf3":
			P = _plate(int(id.right(1)), false)
		"cigarro", "cigarro_d":
			var dir := 1.0 if id == "cigarro" else -1.0
			var deit := Basis(Vector3.BACK, PI * 0.5)
			var em := _mat("#ff5a1f", 0.8)
			em.emission_enabled = true
			em.emission = Color("#ff4a12")
			em.emission_energy_multiplier = 3.0
			P = [[_cyl(0.0038, 0.0038, 0.056, 12), Transform3D(deit, Vector3(0.012 * dir, -0.075, 0.022)), _mat("#f7f5f0", 0.8)], [_cyl(0.0039, 0.0039, 0.024, 12), Transform3D(deit, Vector3(-0.028 * dir, -0.075, 0.022)), _mat("#c98a4a", 0.8)],
				[_cyl(0.0034, 0.0036, 0.007, 10), Transform3D(deit, Vector3(0.0435 * dir, -0.075, 0.022)), em]]
		"taca":
			var gl := _mat("#dfeef2", 0.05)
			gl.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			gl.albedo_color.a = 0.26
			P = [[_cyl(0.030, 0.034, 0.062, 28), Transform3D(Basis(), Vector3(0, 0.052, 0)), gl], [_ball(0.034), Transform3D(Basis().scaled(Vector3(1, 0.62, 1)), Vector3(0, 0.024, 0)), gl], [_cyl(0.0032, 0.0032, 0.074, 12), Transform3D(Basis(), Vector3(0, -0.032, 0)), gl], [_cyl(0.032, 0.033, 0.003, 28), Transform3D(Basis(), Vector3(0, -0.069, 0)), gl],
				[_ball(0.031), Transform3D(Basis().scaled(Vector3(1, 0.60, 1)), Vector3(0, 0.025, 0)), _mat("#5e0f22", 0.1)], [_cyl(0.0315, 0.0305, 0.016, 28), Transform3D(Basis(), Vector3(0, 0.032, 0)), _mat("#6a1226", 0.08)]]
		"lata":
			P = [[_cyl(0.0325, 0.0325, 0.104, 30), I, _mat("#e2a72c", 0.22, 0.75)], [_cyl(0.0327, 0.0327, 0.040, 30), I, _mat("#c1121f", 0.3, 0.4)], [_cyl(0.026, 0.0325, 0.009, 30), Transform3D(Basis(), Vector3(0, 0.0565, 0)), _mat("#c9ced3", 0.2, 0.9)], [_cyl(0.0325, 0.027, 0.008, 30), Transform3D(Basis(), Vector3(0, -0.056, 0)), _mat("#c9ced3", 0.2, 0.9)]]
		"caipirinha":
			var vd := _mat("#e8f4ee", 0.05)
			vd.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			vd.albedo_color.a = 0.30
			var liq := _mat("#dff0b8", 0.08)
			liq.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			liq.albedo_color.a = 0.55
			var lim: Array = []
			var ice: Array = []
			for k in 5:
				lim.append(Transform3D(Basis.from_euler(Vector3(k * 1.3, k * 2.0, k * 0.7)), Vector3(cos(k * 1.9) * 0.016, -0.026 + 0.013 * k, sin(k * 1.9) * 0.016)))
				ice.append(Transform3D(Basis.from_euler(Vector3(k * 0.9, k * 1.7, k)), Vector3(cos(k * 1.9 + 2.0) * 0.014, -0.020 + 0.013 * k, sin(k * 1.9 + 2.0) * 0.014)))
			P = [[_cyl(0.036, 0.031, 0.088, 28), I, vd], [_cyl(0.0335, 0.029, 0.070, 28), Transform3D(Basis(), Vector3(0, -0.007, 0)), liq], _many(_cyl(0.0125, 0.0125, 0.004, 16), lim, _mat("#5fa52b", 0.3)), _many(_box(Vector3(0.015, 0.015, 0.015)), ice, _mat("#f3fbff", 0.05)), [_cyl(0.0028, 0.0028, 0.13, 8), Transform3D(Basis(Vector3.BACK, 0.22), Vector3(-0.012, 0.03, 0)), _mat("#e4573d", 0.5)]]
		"garfo":
			var st := _mat("#cdd3d8", 0.25, 0.85)
			P = [[_box(Vector3(0.009, 0.004, 0.085)), Transform3D(Basis(), Vector3(0, 0, 0.025)), st], [_box(Vector3(0.022, 0.003, 0.02)), Transform3D(Basis(), Vector3(0, 0, 0.076)), st]]
			for k in 4:
				P.append([_box(Vector3(0.0028, 0.002, 0.034)), Transform3D(Basis(), Vector3((k - 1.5) * 0.0062, 0, 0.102)), st])
		"comida":
			P = [[_ball(0.011), Transform3D(Basis().scaled(Vector3(1.2, 0.8, 1.1)), Vector3.ZERO), _mat("#c98a3e", 0.8)]]
		"espatula":
			P = [[_cyl(0.008, 0.008, 0.2, 10), Transform3D(along, Vector3(0, 0, 0.07)), _mat("#7a4a28", 0.7)], [_box(Vector3(0.05, 0.006, 0.075)), Transform3D(Basis(), Vector3(0, 0, 0.205)), _mat("#8f5a32", 0.7)]]
		"frigideira":
			var iron := _mat("#23252a", 0.45, 0.4)
			P = [[_cyl(0.105, 0.125, 0.045, 28), Transform3D(Basis(), Vector3(0, 0.0, 0)), iron], [_cyl(0.108, 0.108, 0.004, 28), Transform3D(Basis(), Vector3(0, 0.022, 0)), _mat("#d99a3f", 0.7)],
				[_box(Vector3(0.024, 0.014, 0.17)), Transform3D(Basis(), Vector3(0, 0.012, -0.20)), _mat("#17181a", 0.6)]]
			for k in 9:
				var g := k * 2.4
				P.append([_ball(0.014), Transform3D(Basis(), Vector3(cos(g) * 0.012 * sqrt(k) * 2.2, 0.027, sin(g) * 0.012 * sqrt(k) * 2.2)), _mat(["#c0392b", "#6f9e3f", "#f1d9a0"][k % 3], 0.7)])
		"tabua":
			var lad := _mat("#c99a63", 0.75)
			P = [[_box(Vector3(0.32, 0.018, 0.21)), I, lad]]
			var red := _mat("#c8372b", 0.35)
			var green := _mat("#4f8d35", 0.6)
			P.append(_many(_cyl(0.026, 0.026, 0.005, 18), [Transform3D(Basis(), Vector3(0.09, 0.012, 0.03)), Transform3D(Basis(Vector3.BACK, 0.25), Vector3(0.105, 0.016, 0.0)), Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(0.085, 0.015, -0.035)), Transform3D(Basis(), Vector3(0.12, 0.012, -0.05))], red))
			P.append([_ball(0.029), Transform3D(Basis().scaled(Vector3(1, 0.86, 1)), Vector3(-0.09, 0.033, 0.02)), red])
			var bits: Array = []
			for k in 14:
				bits.append(Transform3D(Basis.from_euler(Vector3(k, k * 1.7, k * 0.6)), Vector3(0.02 + 0.045 * cos(k * 2.4) * sqrt(k / 14.0), 0.013, 0.055 + 0.04 * sin(k * 2.4) * sqrt(k / 14.0))))
			P.append(_many(_box(Vector3(0.009, 0.004, 0.012)), bits, green))
		"faca":
			var aco := _mat("#cfd5da", 0.18, 0.9)
			P = [[_box(Vector3(0.017, 0.024, 0.115)), Transform3D(Basis(), Vector3(0, 0.004, 0.0)), _mat("#1d1e21", 0.5)], [_box(Vector3(0.0022, 0.034, 0.12)), Transform3D(Basis(), Vector3(0, 0, 0.117)), aco], [_box(Vector3(0.0020, 0.022, 0.05)), Transform3D(Basis(Vector3.RIGHT, 0.10), Vector3(0, -0.005, 0.195)), aco]]
		"colher_pau":
			var pau := _mat("#a8713f", 0.75)
			P = [[_cyl(0.0055, 0.0075, 0.21, 10), Transform3D(along, Vector3(0, 0, 0.075)), pau], [_ball(0.021), Transform3D(Basis().scaled(Vector3(1.0, 0.38, 1.35)), Vector3(0, 0, 0.198)), pau], [_ball(0.014), Transform3D(Basis().scaled(Vector3(1.0, 0.4, 1.2)), Vector3(0, 0.006, 0.198)), _mat("#c46a2a", 0.35)]]
		"pote":
			var louca := _mat("#e9e3d6", 0.3)
			P = [[_cyl(0.040, 0.058, 0.052, 26), I, louca], [_cyl(0.053, 0.053, 0.004, 26), Transform3D(Basis(), Vector3(0, 0.021, 0)), _mat("#8a5a2c", 0.8)]]
			var petisco: Array = []
			for k in 9:
				petisco.append(Transform3D(Basis.from_euler(Vector3(k, k * 2.1, k * 0.7)), Vector3(cos(k * 2.4) * 0.013 * sqrt(k), 0.028, sin(k * 2.4) * 0.013 * sqrt(k))))
			P.append(_many(_ball(0.0115), petisco, _mat("#d19a48", 0.75)))
		"conserva0", "conserva1", "conserva2":
			var n := int(id.right(1))
			P = [[_cyl(0.037, 0.037, 0.105, 28), I, _mat("#c9ced2", 0.28, 0.85)], [_cyl(0.0375, 0.0375, 0.082, 28), I, _mat(["#b8322a", "#2f7d4a", "#e0a02a"][n], 0.5)], [_cyl(0.0378, 0.0378, 0.026, 28), Transform3D(Basis(), Vector3(0, 0.012, 0)), _mat("#f4efe2", 0.55)]]
		"caneca":
			var ceram := _mat("#f1ece1", 0.22)
			P = [[_cyl(0.036, 0.040, 0.092, 28), I, ceram], [_cyl(0.0365, 0.0365, 0.003, 28), Transform3D(Basis(), Vector3(0, 0.0452, 0)), _mat("#3a2012", 0.12)]]
			var alca: Array = []
			for k in 7:
				var q := -1.25 + k * 0.42
				alca.append(Transform3D(Basis(Vector3.BACK, q), Vector3(0.038 + 0.023 * cos(q), 0.026 * sin(q), 0)))
			P.append(_many(_cyl(0.0052, 0.0052, 0.015, 8), alca, ceram))
		"garrafa_cafe":
			P = [[_cyl(0.052, 0.047, 0.20, 30), Transform3D(Basis(), Vector3(0, -0.02, 0)), _mat("#23262b", 0.35, 0.3)], [_cyl(0.046, 0.034, 0.045, 30), Transform3D(Basis(), Vector3(0, 0.10, 0)), _mat("#c9ced2", 0.25, 0.85)], [_cyl(0.030, 0.030, 0.022, 24), Transform3D(Basis(), Vector3(0, 0.132, 0)), _mat("#17181a", 0.5)],
				[_cyl(0.007, 0.007, 0.13, 10), Transform3D(Basis(), Vector3(0.066, 0.0, 0)), _mat("#17181a", 0.5)]]
		"taco":
			P = [[_cyl(0.0145, 0.0085, 0.70, 14), Transform3D(along, Vector3(0, 0, 0.35)), _mat("#3a1f14", 0.25)], [_cyl(0.0085, 0.0058, 0.70, 14), Transform3D(along, Vector3(0, 0, 1.05)), _mat("#dcb47a", 0.25)], [_cyl(0.0056, 0.0058, 0.014, 12), Transform3D(along, Vector3(0, 0, 1.407)), _mat("#3f6fb0", 0.9)]]
		"prato":
			var china := _mat("#f3efe6", 0.2)
			P = [[_cyl(0.075, 0.115, 0.014, 32), I, china], [_cyl(0.078, 0.078, 0.004, 32), Transform3D(Basis(), Vector3(0, 0.0075, 0)), _mat("#e2ddd0", 0.25)]]
		"esponja":
			P = [[_box(Vector3(0.095, 0.022, 0.06)), Transform3D(Basis(), Vector3(0, 0.014, 0)), _mat("#f2c531", 0.95)], [_box(Vector3(0.095, 0.008, 0.06)), Transform3D(Basis(), Vector3(0, -0.001, 0)), _mat("#3f8f4f", 0.95)]]
		"escova":
			P = [[_box(Vector3(0.010, 0.006, 0.15)), Transform3D(Basis(), Vector3(0, 0, 0.06)), _mat("#2f9bd8", 0.35)], [_box(Vector3(0.009, 0.011, 0.022)), Transform3D(Basis(), Vector3(0, 0.008, 0.123)), _mat("#f5f7f8", 0.8)]]
		"halter":
			var iron := _mat("#2a2c31", 0.4, 0.5)
			P = [[_cyl(0.014, 0.014, 0.15, 12), Transform3D(along, Vector3.ZERO), _mat("#b9bec4", 0.3, 0.8)]]
			for s in [-1, 1]:
				P.append([_cyl(0.042, 0.042, 0.045, 8), Transform3D(along, Vector3(0, 0, 0.085 * s)), iron])
		"vassoura":
			P = [[_cyl(0.011, 0.011, 1.2, 10), Transform3D(along, Vector3(0, 0, 0.6)), _mat("#2f7fb5", 0.45)]]
			P.append([_box(Vector3(0.30, 0.05, 0.05)), Transform3D(Basis(), Vector3(0, 0, 1.2)), _mat("#1d4f73", 0.6)])
			P.append([_box(Vector3(0.31, 0.055, 0.05)), Transform3D(Basis(), Vector3(0, 0, 1.24)), _mat("#e7ecef", 0.98)])
		"roupa":
			for k in 6:
				P.append([_ball(0.075), Transform3D(Basis.from_euler(Vector3(k, k * 2.1, k * 0.7)).scaled(Vector3(1.0, 0.62, 0.85)), Vector3(cos(k * 1.05) * 0.05, 0.012 * (k % 3), sin(k * 1.05) * 0.04)), _mat(["#e8e2d6", "#4aa8df", "#ff7f5c"][k % 3], 0.95)])
		"cartas":
			for k in 5:
				var fan := Basis(Vector3.BACK, deg_to_rad((2 - k) * 13.0))
				P.append([_box(Vector3(0.056, 0.086, 0.0008)), Transform3D(fan, fan * Vector3(0, 0.043, 0) + Vector3(0, -0.03, k * 0.0012)), _mat("#c0263b" if k % 2 else "#b01f34", 0.5)])
				P.append([_box(Vector3(0.050, 0.080, 0.0009)), Transform3D(fan, fan * Vector3(0, 0.043, 0) + Vector3(0, -0.03, k * 0.0012 - 0.0002)), _mat("#fbfaf5", 0.5)])
		"fone":
			var dark := _mat("#16171b", 0.4)
			var arc := TorusMesh.new()
			arc.inner_radius = 0.088
			arc.outer_radius = 0.102
			arc.rings = 24
			arc.ring_segments = 8
			P = [[arc, Transform3D(Basis(Vector3.RIGHT, PI * 0.5).scaled(Vector3(1, 1.25, 1)), Vector3(0, 0.055, 0.0)), dark]]
			for s in [-1, 1]:
				P.append([_cyl(0.036, 0.034, 0.028, 18), Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.088 * s, 0.03, 0.004)), dark])
				P.append([_cyl(0.022, 0.022, 0.03, 18), Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.091 * s, 0.03, 0.004)), _mat("#ff6a13", 0.4)])
		"caixa":
			P = [[_box(Vector3(0.30, 0.20, 0.22)), I, _mat("#ff6a13", 0.55)], [_box(Vector3(0.304, 0.05, 0.224)), I, _mat("#f7f3ea", 0.55)]]
		"colher":
			var steel := _mat("#cdd3d8", 0.25, 0.85)
			P = [[_cyl(0.0052, 0.0052, 0.24, 10), Transform3D(along, Vector3(0, 0, 0.09)), _mat("#8a5a34", 0.7)], [_ball(0.026), Transform3D(Basis().scaled(Vector3(0.35, 0.9, 1.3)), Vector3(0, 0, 0.232)), steel]]
		"panela":
			var alu := _mat("#b9bdc1", 0.32, 0.8)
			var side_on := Basis(Vector3.BACK, PI * 0.5)
			P = [[_cyl(0.092, 0.098, 0.105, 32), Transform3D(side_on, Vector3(0, 0, 0.235)), alu], [_cyl(0.099, 0.101, 0.008, 32), Transform3D(side_on, Vector3(-0.052, 0, 0.235)), alu], [_box(Vector3(0.016, 0.026, 0.16)), Transform3D(Basis(), Vector3(-0.030, 0, 0.065)), _mat("#1b1c1f", 0.5)]]
		"regador":
			# pendurado na mão: a palma fica na alça, o bico aponta para onde vão os dedos (-Y)
			var tin := _mat("#3f7f6a", 0.42, 0.25)
			var up := Basis(Vector3.RIGHT, PI * 0.5)
			P = [[_cyl(0.074, 0.070, 0.15, 28), Transform3D(up, Vector3(0, 0.0, -0.135)), tin], [_cyl(0.071, 0.071, 0.004, 28), Transform3D(up, Vector3(0, 0, -0.058)), _mat("#2f6352", 0.5, 0.2)],
				[_cyl(0.007, 0.014, 0.21, 14), Transform3D(Basis(Vector3.RIGHT, PI - 0.85), Vector3(0, -0.145, -0.115)), tin], [_cyl(0.024, 0.014, 0.022, 18), Transform3D(Basis(Vector3.RIGHT, PI - 0.85), Vector3(0, -0.222, -0.030)), tin]]
			for k in 9:
				var g := PI * k / 8.0
				P.append([_ball(0.0085), Transform3D(Basis(), Vector3(0, cos(g) * 0.062, -0.058 + sin(g) * 0.060)), tin])
		"almofada":
			P = [[_ball(0.17), Transform3D(Basis().scaled(Vector3(0.36, 1.0, 1.0)), Vector3(0, -0.10, 0.03)), _mat("#d9763f", 0.95)], [_box(Vector3(0.05, 0.27, 0.27)), Transform3D(Basis(), Vector3(0, -0.10, 0.03)), _mat("#cf6c37", 0.95)]]
		"batom_mao":
			P = [[_cyl(0.0085, 0.0085, 0.040, 14), Transform3D(Basis(), Vector3(0, -0.055, 0.030)), _mat("#1c1a1e", 0.25, 0.4)], [_cyl(0.0062, 0.0062, 0.022, 14), Transform3D(Basis(), Vector3(0, -0.084, 0.030)), _mat("#b3122e", 0.35)]]
		"violao":
			# tampo para +Z, braço para +X
			var wood := _mat("#b9743a", 0.32)
			var dark := _mat("#2b1710", 0.45)
			var face := Basis(Vector3.RIGHT, PI * 0.5)
			P = [[_cyl(0.186, 0.186, 0.092, 44), Transform3D(face, Vector3(-0.13, 0, 0)), _mat("#8a4a22", 0.35)], [_cyl(0.140, 0.140, 0.092, 40), Transform3D(face, Vector3(0.075, 0, 0)), _mat("#8a4a22", 0.35)],
				[_cyl(0.183, 0.183, 0.004, 44), Transform3D(face, Vector3(-0.13, 0, 0.047)), wood], [_cyl(0.137, 0.137, 0.004, 40), Transform3D(face, Vector3(0.075, 0, 0.047)), wood],
				[_cyl(0.047, 0.047, 0.002, 30), Transform3D(face, Vector3(0.035, 0, 0.0505)), dark], [_box(Vector3(0.022, 0.12, 0.010)), Transform3D(Basis(), Vector3(-0.17, 0, 0.053)), dark],
				[_box(Vector3(0.47, 0.050, 0.022)), Transform3D(Basis(), Vector3(0.42, 0, 0.042)), dark], [_box(Vector3(0.15, 0.066, 0.016)), Transform3D(Basis(Vector3.UP, 0.18), Vector3(0.725, 0, 0.030)), _mat("#6d3a1c", 0.4)]]
			for k in 6:
				P.append([_box(Vector3(0.82, 0.0009, 0.0009)), Transform3D(Basis(), Vector3(0.24, (k - 2.5) * 0.0075, 0.0585)), _mat("#d8d2c0", 0.3, 0.6)])
				P.append([_ball(0.006), Transform3D(Basis(), Vector3(0.69 + 0.035 * (k % 3), 0.040 if k < 3 else -0.040, 0.030)), _mat("#d9d9d9", 0.2, 0.9)])
		_:
			P = [[_ball(0.02), I, _mat("#ffffff")]]
	return _join(P)
