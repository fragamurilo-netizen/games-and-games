extends Node3D
## Tudo o que as ações livres deixam no mundo: o que está na mão, o que está no ar, o que caiu no
## chão, respingos, onomatopeias e sons. Só apresenta `sim.free`; não decide nada.
const B = preload("res://scripts/actors/body/bones.gd")
const Stream = preload("res://scripts/actors/prank_stream.gd")
const COMIC := preload("res://assets/fonts/BarlowCondensed-ExtraBoldItalic.ttf")
const COLORS := {"soco": Color("fff0c2"), "papel": Color("f7f1de"), "creme": Color("fff3d6"), "cafe": Color("6b3d1e"), "metal": Color("ffd27a"), "baque": Color("ffe1b0")}
const LOUD := {"soco": 3.0, "bronca": -4.0, "grito": 3.0, "grito2": 0.0, "pum": 2.0, "tapa": 3.0, "sirene": 0.0, "batida": 0.0, "riso": -7.0, "ai": -6.0, "vento": -7.0, "papel": -4.0, "boing": -3.0, "palmas": -6.0}

var sim: OfficeSim
var game: Node
var shake := 0.0
var _shots := {}
var _marks := {}
var _held := {}            # pessoa -> [tipo, nó]
var _cream := {}           # pessoa -> [tipo, nó]
var _stream: Stream
var _cover: CensorMosaic
var _pee_from := -1.0
var _pops := 0
static var _meshes := {}


func bind(g: Node) -> void:
	game = g
	sim = g.sim
	name = "EfeitosDaZoeira"
	sim.free.burst.connect(_burst)
	Sfx.warm()


# ------------------------------------------------------------------ malhas

static func mesh(kind: String) -> ArrayMesh:
	if _meshes.has(kind):
		return _meshes[kind]
	var mb := MeshBatch.new()
	var at := Transform3D.IDENTITY
	match kind:
		"papel":
			# Papel amassado: uma esfera facetada, com vincos.
			var paper := Mats.painted(Color("f3eee0"), 0.92)
			var rng := RandomNumberGenerator.new()
			rng.seed = 11
			var pts: Array[Vector3] = []
			for i in 7:
				for j in 9:
					var a := PI * i / 6.0
					var b := TAU * j / 9.0
					pts.append(Vector3(sin(a) * cos(b), cos(a), sin(a) * sin(b)) * rng.randf_range(0.036, 0.055))
			for i in 6:
				for j in 9:
					var p := [pts[i * 9 + j], pts[i * 9 + (j + 1) % 9], pts[(i + 1) * 9 + (j + 1) % 9], pts[(i + 1) * 9 + j]]
					for t: Array in [[0, 1, 2], [0, 2, 3]]:
						var n: Vector3 = (p[t[1]] - p[t[0]]).cross(p[t[2]] - p[t[0]])
						if n.length_squared() < 1e-9:
							continue
						n = n.normalized()
						var mid: Vector3 = p[t[0]] + p[t[1]] + p[t[2]]
						if n.dot(mid) < 0.0:
							n = -n
						mb.tri(p[t[0]], p[t[1]], p[t[2]], n, paper, Color.WHITE)
		"aviao":
			var paper := Mats.painted(Color("fbf8ee"), 0.85)
			var nose := Vector3(0, 0, 0.13)
			for s: float in [-1.0, 1.0]:
				var wing := [nose, Vector3(0.082 * s, 0.016, -0.09), Vector3(0.008 * s, 0.0, -0.09)]
				var keel := [nose, Vector3(0.008 * s, 0.0, -0.09), Vector3(0, -0.032, -0.085)]
				for f: Array in [wing, keel]:
					var n: Vector3 = (f[1] - f[0]).cross(f[2] - f[0]).normalized()
					mb.tri(f[0], f[1], f[2], n, paper)
					mb.tri(f[0], f[2], f[1], -n, paper)
		"cafe":
			var cup := Mats.painted(Color("f4f0e6"), 0.6)
			mb.cyl(at, 0.032, 0.041, 0.098, cup)
			mb.cyl(at.translated(Vector3(0, 0.02, 0)), 0.0365, 0.040, 0.045, Mats.painted(Color("a3542b"), 0.8))
			mb.cyl(at.translated(Vector3(0, 0.049, 0)), 0.043, 0.041, 0.008, Mats.painted(Color("3b2418"), 0.4))
		"torta":
			mb.cyl(at, 0.115, 0.135, 0.028, Mats.painted(Color("cbd0d4"), 0.3, 0.8), Color.WHITE, 24)
			mb.cyl(at.translated(Vector3(0, 0.018, 0)), 0.128, 0.118, 0.022, Mats.painted(Color("d99a4e"), 0.8), Color.WHITE, 24)
			var cream := Mats.painted(Color("fffaf0"), 0.45, 0.0, 0.3)
			mb.sphere(at.translated(Vector3(0, 0.03, 0)), Vector3(0.105, 0.045, 0.105), cream)
			for i in 8:
				var a := TAU * i / 8.0
				mb.sphere(at.translated(Vector3(cos(a) * 0.082, 0.053, sin(a) * 0.082)), Vector3(0.024, 0.024, 0.024), cream)
			mb.sphere(at.translated(Vector3(0, 0.085, 0)), Vector3(0.021, 0.021, 0.021), Mats.painted(Color("c7202c"), 0.2, 0.0, 0.8))
		"grampeador":
			var red := Mats.painted(Color("c3342b"), 0.35, 0.0, 0.6)
			mb.rbox(at.translated(Vector3(0, -0.018, 0)), Vector3(0.036, 0.012, 0.15), 0.004, Mats.painted(Color("26292d"), 0.5))
			mb.rbox(at.translated(Vector3(0, 0.012, -0.004)) * Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3.ZERO), Vector3(0.034, 0.030, 0.145), 0.009, red)
			mb.box(at.translated(Vector3(0, -0.006, 0.03)), Vector3(0.018, 0.012, 0.09), Mats.painted(Color("c9ced2"), 0.25, 0.9))
		"sapato":
			var leather := Mats.painted(Color("3a2318"), 0.35, 0.0, 0.5)
			mb.rbox(at.translated(Vector3(0, -0.032, 0)), Vector3(0.088, 0.018, 0.275), 0.008, Mats.painted(Color("17110e"), 0.7))
			mb.sphere(at.translated(Vector3(0, -0.012, 0.062)), Vector3(0.043, 0.038, 0.076), leather)
			mb.rbox(at.translated(Vector3(0, 0.002, -0.058)), Vector3(0.076, 0.068, 0.145), 0.026, leather)
			mb.sphere(at.translated(Vector3(0, 0.036, -0.062)), Vector3(0.028, 0.009, 0.056), Mats.painted(Color("0c0807"), 0.95))
		"celular":
			mb.rbox(at, Vector3(0.074, 0.15, 0.009), 0.004, Mats.painted(Color("14171b"), 0.2, 0.2, 0.8))
			mb.box(at.translated(Vector3(0, 0, -0.0052)), Vector3(0.066, 0.138, 0.001), Mats.emissive(Color("9fd4ff"), 0.9))
			mb.sphere(at.translated(Vector3(-0.02, 0.055, 0.0055)), Vector3(0.008, 0.008, 0.003), Mats.emissive(Color("ffffff"), 2.5))
		"mancha_cafe", "mancha_creme", "poca_xixi":
			var tint: Color = {"mancha_cafe": Color("4a2a15d8"), "mancha_creme": Color("fff6e2f4"), "poca_xixi": Color("e8bd4ac0")}[kind]
			var wet := StandardMaterial3D.new()
			wet.albedo_color = tint
			wet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			wet.roughness = 0.14 if kind != "mancha_creme" else 0.55
			wet.cull_mode = BaseMaterial3D.CULL_DISABLED
			var size := 0.40 if kind == "poca_xixi" else 0.24
			for i in 30:
				var edge: Array[Vector3] = []
				for j: int in [i, i + 1]:
					var a := TAU * j / 30.0
					edge.append(Vector3(cos(a), 0, sin(a)) * size * (1.0 + 0.16 * sin(3.0 * a + size * 9.0) + 0.11 * sin(7.0 * a)))
				mb.tri(Vector3.ZERO, edge[1], edge[0], Vector3.UP, wet)
			if kind != "poca_xixi":
				for i in 6:
					var a := i * 2.4
					mb.sphere(at.translated(Vector3(cos(a), 0.0, sin(a)) * size * (1.35 + 0.3 * sin(i * 3.1))), Vector3(0.022, 0.004, 0.018), wet)
		"rosto_creme":
			# Creme em cima do rosto: uma massa irregular com pingos.
			var cream := Mats.painted(Color("fffaf0"), 0.45, 0.0, 0.3)
			for v: Array in [[0.0, 0.0, 0.0, 0.062], [0.035, 0.032, -0.008, 0.04], [-0.038, 0.026, -0.006, 0.042], [0.03, -0.038, -0.004, 0.036], [-0.028, -0.042, -0.006, 0.038], [0.0, 0.056, -0.02, 0.038], [0.012, -0.072, -0.012, 0.022]]:
				mb.sphere(at.translated(Vector3(v[0], v[1], v[2])), Vector3(v[3], v[3], v[3] * 0.42), cream)
			mb.sphere(at.translated(Vector3(-0.01, 0.005, 0.03)), Vector3(0.016, 0.016, 0.016), Mats.painted(Color("c7202c"), 0.2, 0.0, 0.8))
		"rosto_cafe":
			var wet := Mats.painted(Color("54301a"), 0.12, 0.0, 0.9)
			for v: Array in [[0.0, 0.03, 0.0, 0.013], [0.03, 0.01, -0.006, 0.010], [-0.032, 0.02, -0.006, 0.011], [0.018, -0.03, 0.0, 0.009], [-0.02, -0.045, 0.0, 0.010], [0.03, -0.055, -0.01, 0.007]]:
				mb.sphere(at.translated(Vector3(v[0], v[1], v[2])), Vector3(v[3], v[3] * 1.9, v[3] * 0.35), wet)
	var m := mb.commit()
	_meshes[kind] = m
	return m


func _node(kind: String) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh(kind)
	add_child(n)
	return n


# ------------------------------------------------------------------ quadro a quadro

func sync(delta: float) -> void:
	visible = not game.lift.is_offsite()
	_fly()
	_floor()
	var people := {sim.free.BOSS: game.boss_w}
	for id: String in game.workers:
		people[id] = game.workers[id]
	for id: String in people:
		_carry(id, people[id])
		_splattered(id, people[id])
	for table: Dictionary in [_held, _cream]:
		for id: String in table.keys():
			if not people.has(id):
				table[id][1].queue_free()
				table.erase(id)
	_gag()
	shake = maxf(0.0, shake - delta * 2.4)
	var cam: Camera3D = game.rig.cam
	cam.h_offset = sin(Time.get_ticks_msec() * 0.071) * 0.035 * shake * shake
	cam.v_offset = sin(Time.get_ticks_msec() * 0.093) * 0.030 * shake * shake


func _fly() -> void:
	var alive := {}
	for s: Dictionary in sim.free.shots:
		alive[s.id] = true
		if not _shots.has(s.id):
			_shots[s.id] = _node(s.what)
		var n: MeshInstance3D = _shots[s.id]
		var t: float = clampf((sim.abs_min - s.start) * 1.5 / s.flight, 0.0, 1.0)
		var from: Vector3 = s.from
		var to: Vector3 = s.to
		var p: Vector3 = from.lerp(to, t) + Vector3.UP * (4.0 * s.arc * t * (1.0 - t))
		var ahead: Vector3 = (to - from + Vector3.UP * (4.0 * s.arc * (1.0 - 2.0 * t))).normalized()
		n.position = p
		if s.what == "aviao":
			n.position += Vector3(sin(t * 9.0) * 0.05, sin(t * 13.0) * 0.04, 0)
			n.basis = Basis.looking_at(-ahead, Vector3.UP) * Basis(Vector3.BACK, sin(t * 11.0) * 0.4)
		elif s.what == "torta":
			n.basis = Basis(Quaternion(Vector3.UP, ahead)) * Basis(Vector3.UP, t * 5.0)
		else:
			n.basis = Basis(Vector3(0.6, 0.3, 0.74).normalized(), t * 13.0)
	for id: int in _shots.keys():
		if not alive.has(id):
			_shots[id].queue_free()
			_shots.erase(id)


func _floor() -> void:
	var alive := {}
	for m: Dictionary in sim.free.marks:
		alive[m.id] = true
		if _marks.has(m.id):
			continue
		var pieces: Array[Node3D] = []
		var kind: String = {"cafe": "mancha_cafe", "torta": "mancha_creme"}.get(m.what, m.what)
		var n := _node(kind)
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if kind != m.what or kind == "poca_xixi" else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		n.position = m.at + Vector3.UP * (0.012 if kind != m.what or kind == "poca_xixi" else (0.05 if kind == "papel" else 0.035))
		n.rotation.y = m.yaw
		pieces.append(n)
		if m.what in ["cafe", "torta"]:
			var solid := _node(m.what)
			solid.position = m.at + Vector3(0.16, 0.04 if m.what == "cafe" else 0.025, 0.07).rotated(Vector3.UP, m.yaw)
			solid.basis = Basis(Vector3.UP, m.yaw) * Basis(Vector3.RIGHT, PI * 0.5 if m.what == "cafe" else PI)
			pieces.append(solid)
		elif m.what == "poca_xixi":
			n.scale = Vector3.ONE * 0.2
			n.create_tween().tween_property(n, "scale", Vector3.ONE, 2.4)
		_marks[m.id] = pieces
	for id: int in _marks.keys():
		if not alive.has(id):
			for n: Node3D in _marks[id]:
				n.queue_free()
			_marks.erase(id)


## Mão direita ocupada com o objeto (antes de soltar) ou com o celular (filmando).
func _carry(id: String, w: Worker) -> void:
	var v := sim.free.visual(id)
	var want := ""
	if not v.is_empty() and w.visible and w.anim != null:
		if v.kind == "throw" and v.time < 0.42:
			want = v.holding
		elif v.kind == "film" and v.time > 0.25 and v.time < v.dur - 0.2:
			want = "celular"
	var now: Array = _held.get(id, [])
	if not now.is_empty() and now[0] != want:
		now[1].queue_free()
		_held.erase(id)
		now = []
	if want == "":
		return
	if now.is_empty():
		now = [want, _node(want)]
		_held[id] = now
	var hand := w.anim.sk.global_transform * w.anim.sk.get_bone_global_pose(B.MAO_D)
	var p := hand * Vector3(0.022, -w.anim.H * 0.058, 0.02)
	var n: Node3D = now[1]
	if want == "celular":
		var facing := Basis(Vector3.UP, w.rotation.y)
		n.global_transform = Transform3D(facing, p + facing * Vector3(0.02, 0.055, 0.03))
	elif want == "torta":
		n.global_transform = Transform3D(Basis(Vector3.UP, w.rotation.y) * Basis(Vector3.RIGHT, 0.5), p + Vector3.UP * 0.04)
	else:
		n.global_transform = Transform3D(hand.basis.orthonormalized(), p)


func _splattered(id: String, w: Worker) -> void:
	var want := sim.free.stain(id)
	var now: Array = _cream.get(id, [])
	if not now.is_empty() and (now[0] != want or not is_instance_valid(now[1])):
		if is_instance_valid(now[1]):
			now[1].queue_free()
		_cream.erase(id)
		now = []
	if want == "" or w.anim == null:
		return
	if now.is_empty():
		now = [want, _node("rosto_" + want)]
		_cream[id] = now
	var n: Node3D = now[1]
	n.visible = w.visible
	var head := w.anim.sk.global_transform * w.anim.sk.get_bone_global_pose(B.CABECA)
	n.global_transform = Transform3D(head.basis.orthonormalized(), head * Vector3(0, w.anim.H * 0.052, w.anim.H * 0.061))


## Xixi no canto: o mesmo jato e o mesmo mosaico obrigatório do confronto.
func _gag() -> void:
	var v := sim.free.visual(sim.free.BOSS)
	if v.get("kind", "") != "pee":
		if _stream != null:
			_stream.queue_free()
			_cover.queue_free()
			_stream = null
			_cover = null
		return
	var w: Worker = game.boss_w
	if w.anim == null:
		return
	var center: Vector3 = w.anim.sk.global_transform * w.anim.sk.get_bone_global_pose(B.RAIZ).origin
	center += w.global_basis * Vector3(0, -0.045 * w.anim.H, 0.095)
	if _stream == null or _pee_from != v.from:
		if _stream != null:
			_stream.queue_free()
			_cover.queue_free()
		_pee_from = v.from
		_cover = CensorMosaic.new()
		_cover.size = Vector2(0.73, 0.65)
		_cover.force_visible = true
		_cover.cell_px = 21.0
		add_child(_cover)
		_stream = Stream.new()
		add_child(_stream)
		_stream.build(center + w.global_basis.z * 0.08, w.global_position + w.global_basis.z * 0.98, false)
	_cover.global_position = center
	_cover.visible = v.time > 0.15 and v.time < v.dur - 0.25
	_stream.sample((v.time - 1.0) * 0.62)


# ------------------------------------------------------------------ respingo, texto e som

func _burst(kind: String, at: Vector3, text: String) -> void:
	if not is_inside_tree() or game.lift.is_offsite():
		return
	_sound(kind, at)
	if text != "":
		pop(text, at + Vector3.UP * 0.35, 1.35 if kind in ["sirene", "tapa", "creme", "soco"] else 1.0)
	match kind:
		"onda":
			shake = maxf(shake, 1.0)
			for i in 3:
				_ring(at, 0.13 * i)
		"nuvem":
			_puff(at - Vector3(sin(sim.boss.yaw), 0, cos(sim.boss.yaw)) * 0.25)
		"tapa", "baque", "sirene", "soco":
			shake = maxf(shake, 0.75 if kind != "soco" else 0.9)
		"palma":
			_spray(at, Color("ffe27a"), 9, 0.012, 1.8)
	if COLORS.has(kind):
		_spray(at, COLORS[kind], {"creme": 34, "cafe": 30, "papel": 8}.get(kind, 12), {"creme": 0.024, "cafe": 0.014}.get(kind, 0.012), {"creme": 2.4, "cafe": 2.6}.get(kind, 1.9))
		if kind in ["creme", "metal"]:
			shake = maxf(shake, 0.6)


func _sound(id: String, at: Vector3) -> void:
	if DisplayServer.get_name() == "headless" or not GameOptions.som() or id not in Sfx.ALL:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = Sfx.stream(id)
	p.unit_size = 7.0
	p.max_distance = 45.0
	p.volume_db = float(LOUD.get(id, -3.0)) + linear_to_db(maxf(0.01, float(GameOptions.get_value("volume")))) - 3.0
	p.pitch_scale = randf_range(0.92, 1.09)
	add_child(p)
	p.global_position = at
	p.finished.connect(p.queue_free)
	p.play()


## Onomatopeia de gibi: estoura, balança e some.
func pop(text: String, at: Vector3, size := 1.0) -> void:
	if _pops > 7:
		return
	_pops += 1
	var l := Label3D.new()
	l.text = text
	l.font = COMIC
	l.font_size = 84
	l.pixel_size = 0.0011
	l.fixed_size = true
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 9
	l.outline_render_priority = 8
	l.modulate = Color("ffd54a")
	l.outline_modulate = Color("7a1509")
	l.outline_size = 22
	add_child(l)
	l.global_position = at
	l.scale = Vector3.ONE * 0.2
	var t := l.create_tween()
	t.tween_property(l, "scale", Vector3.ONE * size, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(l, "position:y", at.y + 0.28, 0.75).set_ease(Tween.EASE_OUT)
	t.tween_property(l, "modulate:a", 0.0, 0.22)
	t.parallel().tween_property(l, "outline_modulate:a", 0.0, 0.22)
	t.tween_callback(func() -> void:
		_pops -= 1
		l.queue_free())


func _spray(at: Vector3, color: Color, amount: int, radius: float, speed: float) -> void:
	var p := CPUParticles3D.new()
	var drop := SphereMesh.new()
	drop.radius = radius
	drop.height = radius * 2.0
	drop.radial_segments = 6
	drop.rings = 3
	drop.material = Mats.painted(color, 0.5)
	p.mesh = drop
	p.amount = amount
	p.one_shot = true
	p.explosiveness = 0.95
	p.lifetime = 0.8
	p.direction = Vector3.UP
	p.spread = 85.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.5
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)


func _puff(at: Vector3) -> void:
	var p := CPUParticles3D.new()
	var cloud := QuadMesh.new()
	cloud.size = Vector2(0.34, 0.34)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(0.95, 0.5)
	g.gradient = Gradient.new()
	g.gradient.set_color(0, Color(1, 1, 1, 0.75))
	g.gradient.set_color(1, Color(1, 1, 1, 0))
	m.albedo_texture = g
	cloud.material = m
	p.mesh = cloud
	p.amount = 16
	p.one_shot = true
	p.explosiveness = 0.6
	p.lifetime = 2.6
	p.gravity = Vector3(0, 0.16, 0)
	p.spread = 70.0
	p.initial_velocity_min = 0.15
	p.initial_velocity_max = 0.6
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.9
	p.color = Color("b7cf63a0")
	var fade := Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = fade
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)


func _ring(at: Vector3, delay: float) -> void:
	var n := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.975
	t.outer_radius = 1.0
	t.rings = 40
	t.ring_segments = 4
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color("fff1b870")
	n.mesh = t
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	n.global_position = at
	n.scale = Vector3.ONE * 0.05
	var w := n.create_tween()
	w.tween_interval(delay)
	w.tween_property(n, "scale", Vector3(2.7, 1.0, 2.7), 0.62).set_ease(Tween.EASE_OUT)
	w.parallel().tween_property(m, "albedo_color:a", 0.0, 0.62)
	w.tween_callback(n.queue_free)
