extends Node3D


const Models := preload("res://scripts/reality/view/prop_models.gd")
## Objetos que aparecem nas mãos conforme a pose (anim.items): copo, garfo, espátula, frigideira,
## prato, esponja, escova, halter, vassoura, roupa, cartas, fone, caixa da prova. Malhas feitas por
## código e divididas por todos. Fica dentro do esqueleto, então usa as coordenadas dele.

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
		push_warning("Objeto desconhecido: " + id)
		return _ball(0.02)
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
