extends Node3D
## O que as pessoas deixam pela casa: caco de copo, poça, travesseiro jogado, roupa, comida no chão e recado.
## Lê a lista da simulação (acts.marcas) e só mexe no que mudou. Cada coisa aparece aos poucos e some limpa.

const Props = preload("res://scripts/reality/view/avatar_props.gd")
const ALCANCE := 26.0

static var _made: Dictionary = {}
var _nodes: Dictionary = {}          # chave -> {n, k}


func sync(marcas: Array, dt: float) -> void:
	var used := {}
	for m: Dictionary in marcas:
		var key := "%s%.3f%.2f" % [m["k"], m["abs"], (m["pos"] as Vector3).x]
		used[key] = true
		if not _nodes.has(key):
			var mi := MeshInstance3D.new()
			mi.mesh = _mesh(str(m["k"]), absi(hash(key)))
			mi.position = m["pos"]
			mi.rotation.y = float(absi(hash(key)) % 628) * 0.01
			mi.visibility_range_end = ALCANCE
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if m["k"] in ["travesseiro", "roupa"] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if m["k"] == "recado":
				mi.position.y += 1.52          # preso no vidro, na altura dos olhos
				mi.rotation.y = 0.0
			mi.scale = Vector3.ONE * 0.01
			add_child(mi)
			_nodes[key] = {"n": mi, "f": 0.0}
		var o: Dictionary = _nodes[key]
		if float(o["f"]) < 1.0:
			o["f"] = minf(1.0, float(o["f"]) + dt * (1.4 if m["k"] in ["agua", "comida"] else 5.0))
			(o["n"] as Node3D).scale = Vector3.ONE * maxf(0.01, smoothstep(0.0, 1.0, o["f"]))
	for key: String in _nodes.keys():
		if not used.has(key):
			(_nodes[key]["n"] as Node).queue_free()
			_nodes.erase(key)


func clear() -> void:
	sync([], 0.0)
	smoke({}, 0.0)


var _smoke: GPUParticles3D


## Fumaça da panela esquecida: {pos, ate} de acts.fumaca enquanto dura; vazio para de sair e o resto se desfaz.
func smoke(f: Dictionary, now: float) -> void:
	var on := not f.is_empty() and now < float(f.get("ate", 0.0))
	if not on:
		if _smoke != null:
			_smoke.emitting = false
		return
	if _smoke == null:
		_smoke = GPUParticles3D.new()
		_smoke.amount = 34
		_smoke.lifetime = 9.0
		_smoke.visibility_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 5, 6))
		_smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := ParticleProcessMaterial.new()
		m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		m.emission_sphere_radius = 0.10
		m.direction = Vector3.UP
		m.spread = 14.0
		m.gravity = Vector3.ZERO
		m.initial_velocity_min = 0.42
		m.initial_velocity_max = 0.62
		m.damping_min = 0.065           # para rente ao forro
		m.damping_max = 0.085
		m.scale_min = 0.7
		m.scale_max = 1.2
		var c := Curve.new()
		c.add_point(Vector2(0.0, 0.18))
		c.add_point(Vector2(0.35, 0.65))
		c.add_point(Vector2(1.0, 1.0))
		var ct := CurveTexture.new()
		ct.curve = c
		m.scale_curve = ct
		m.turbulence_enabled = true
		m.turbulence_noise_strength = 0.35
		m.turbulence_noise_scale = 2.2
		m.turbulence_influence_min = 0.03
		m.turbulence_influence_max = 0.08
		_smoke.process_material = m
		var q := QuadMesh.new()
		q.size = Vector2(1.7, 1.7)
		var sm := ShaderMaterial.new()
		sm.shader = preload("res://assets/shaders/reality_fumo.gdshader")
		q.material = sm
		_smoke.draw_pass_1 = q
		_smoke.emitting = false
		add_child(_smoke)
	if not _smoke.emitting:
		_smoke.position = (f["pos"] as Vector3) + Vector3(0, 1.05, 0)
		_smoke.emitting = true


static func _glass() -> StandardMaterial3D:
	var m := Props._mat("#d8ecf2", 0.04)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color.a = 0.42
	m.metallic_specular = 0.9
	return m


## Poça: contorno irregular, borda fina, quase só reflexo.
static func _puddle(rng: RandomNumberGenerator, r: float, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	var n := 40
	var ph := [rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU]
	var ring: Array = []
	for i in n:
		var a := TAU * i / n
		var k := r * (1.0 + 0.22 * sin(a * 2.0 + ph[0]) + 0.13 * sin(a * 3.0 + ph[1]) + 0.07 * sin(a * 7.0 + ph[2]))
		ring.append(Vector3(cos(a) * k, 0.0, sin(a) * k))
	for i in n:
		var p: Vector3 = ring[i]
		var q: Vector3 = ring[(i + 1) % n]
		var top := Vector3.UP * 0.0032
		for t: Array in [[Vector3.ZERO + top, Vector3.UP], [p * 0.93 + top, Vector3.UP], [q * 0.93 + top, Vector3.UP], [p * 0.93 + top, Vector3.UP], [p + Vector3.UP * 0.0012, (p.normalized() + Vector3.UP * 0.6).normalized()], [q * 0.93 + top, Vector3.UP],
			[q * 0.93 + top, Vector3.UP], [p + Vector3.UP * 0.0012, (p.normalized() + Vector3.UP * 0.6).normalized()], [q + Vector3.UP * 0.0012, (q.normalized() + Vector3.UP * 0.6).normalized()]]:
			st.set_normal(t[1])
			st.add_vertex(t[0])
	return st.commit()


static func _shard(rng: RandomNumberGenerator, size: float) -> Array:
	## Caco triangular com espessura, deitado e um pouco torto.
	var pr := PrismMesh.new()
	pr.size = Vector3(size * rng.randf_range(0.6, 1.3), size * rng.randf_range(0.7, 1.6), 0.0024)
	pr.left_to_right = rng.randf()
	return [pr, Basis.from_euler(Vector3(PI * 0.5 + rng.randf_range(-0.28, 0.28), rng.randf() * TAU, 0.0))]


static func _mesh(k: String, seed_v: int) -> Mesh:
	var v := seed_v % 4
	var id := "%s%d" % [k, v]
	if _made.has(id):
		return _made[id]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	var P: Array = []
	match k:
		"caco":
			var g := _glass()
			for i in 26:
				var d := sqrt(rng.randf()) * 0.34
				var a := rng.randf() * TAU
				var s := _shard(rng, rng.randf_range(0.008, 0.034) * (1.4 - d))
				P.append([s[0], Transform3D(s[1], Vector3(cos(a) * d, 0.006, sin(a) * d)), g])
			P.append([Props._cyl(0.031, 0.029, 0.012, 24), Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0.03, 0.007, 0.02)), g])
			_made[id] = Props._join(P)
		"agua", "bebida":
			var w := StandardMaterial3D.new()
			w.albedo_color = Color(0.62, 0.66, 0.70, 0.20) if k == "agua" else Color(0.50, 0.20, 0.06, 0.55)
			w.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			w.roughness = 0.03
			w.metallic_specular = 0.85
			w.cull_mode = BaseMaterial3D.CULL_DISABLED
			_made[id] = _puddle(rng, rng.randf_range(0.24, 0.40), w)
		"comida":
			var sauce := Props._mat("#8f2f17", 0.18)
			P.append([_puddle(rng, 0.10, sauce), Transform3D.IDENTITY, sauce])
			var grains: Array = []
			for i in 90:
				var d := absf(rng.randfn(0.0, 0.13))
				var a := rng.randf() * TAU
				grains.append(Transform3D(Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, 0.0)), Vector3(cos(a) * d, 0.004, sin(a) * d)))
			P.append(Props._many(Props._grain(0.0022, 0.0085), grains, Props._mat("#f3ecd8", 0.6)))
			for i in 5:
				var a := rng.randf() * TAU
				P.append([Props._ball(1.0), Transform3D(Basis(Vector3.UP, a).scaled(Vector3(0.026, 0.009, 0.016)), Vector3(cos(a) * 0.11, 0.008, sin(a) * 0.11)), Props._mat(["#7a4526", "#6fae3a", "#d5321f"][i % 3], 0.45)])
			_made[id] = Props._join(P)
		"travesseiro":
			_made[id] = _pillow(rng, Props._mat(["#efe9dd", "#d9a06b", "#8fb0b8", "#c9765a"][v], 0.95))
		"roupa":
			_made[id] = _cloth(rng, Props._mat(["#c9ccd2", "#35507a", "#a8433a", "#5f7f5a"][v], 0.95))
		"recado":
			P.append([Props._box(Vector3(0.076, 0.076, 0.0006)), Transform3D(Basis(Vector3.BACK, 0.06), Vector3.ZERO), Props._mat(["#ffe26b", "#ff9ecb", "#9fe08a", "#8fd3ff"][v], 0.9)])
			for i in 4:
				P.append([Props._box(Vector3(rng.randf_range(0.030, 0.056), 0.0022, 0.0008)), Transform3D(Basis(Vector3.BACK, 0.06), Vector3(-0.004, 0.022 - i * 0.013, -0.0006)), Props._mat("#23252e", 0.7)])
			_made[id] = Props._join(P)
		_:
			_made[id] = Props._ball(0.02)
	return _made[id]


## Travesseiro: caixa estufada, cantos em ponta e uma dobra no meio.
static func _pillow(rng: RandomNumberGenerator, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	var n := 16
	var dent := Vector2(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.3, 0.3))
	for side: float in [1.0, -1.0]:
		var off := 0 if side > 0.0 else (n + 1) * (n + 1)
		for j in n + 1:
			for i in n + 1:
				var u := Vector2(float(i) / n * 2.0 - 1.0, float(j) / n * 2.0 - 1.0)
				var puff := pow(maxf(0.0, (1.0 - pow(absf(u.x), 2.6)) * (1.0 - pow(absf(u.y), 2.6))), 0.55)
				var pinch := 1.0 - 0.07 * (1.0 - absf(u.x)) * absf(u.y) - 0.07 * (1.0 - absf(u.y)) * absf(u.x)
				var y := 0.075 * puff * (1.0 - 0.45 * exp(-u.distance_squared_to(dent) * 7.0))
				st.set_uv(u)
				st.add_vertex(Vector3(u.x * 0.31 * pinch, 0.078 + y * (side if side > 0.0 else -0.95), u.y * 0.21 * pinch))
		for j in n:
			for i in n:
				var a := off + j * (n + 1) + i
				var q := [a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1] if side > 0.0 else [a, a + n + 1, a + 1, a + 1, a + n + 1, a + n + 2]
				for z: int in q:
					st.add_index(z)
	st.generate_normals()
	return st.commit()


## Peça de roupa largada: pano amassado em volta de um monte baixo.
static func _cloth(rng: RandomNumberGenerator, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.frequency = 3.4
	var rings := 14
	var n := 48
	for j in rings + 1:
		var f := float(j) / rings
		for i in n:
			var a := TAU * i / n
			var r := f * (0.23 + 0.07 * sin(a * 2.0 + rng.seed % 7) + 0.035 * sin(a * 5.0))
			var p := Vector2(cos(a), sin(a)) * r
			var fold := absf(noise.get_noise_2d(p.x * 3.0, p.y * 3.0))
			var y := 0.008 + 0.095 * (1.0 - f * f) * (0.35 + 1.5 * fold) + 0.018 * fold * (1.0 - f)
			st.add_vertex(Vector3(p.x, y if j < rings else 0.003, p.y))
	for j in rings:
		for i in n:
			var a := j * n + i
			var b := j * n + (i + 1) % n
			for z: int in [a, b, a + n, b, b + n, a + n]:
				st.add_index(z)
	st.generate_normals()
	return st.commit()
