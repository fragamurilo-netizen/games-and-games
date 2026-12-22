class_name Stage
extends RefCounted
## Peças comuns de cenário: luz e céu, pisos, linhas, arquibancadas com público, placas, bandeiras,
## árvores. Cada esporte junta o que precisa.

const NAVY := Color("#0B1437")
const CORAL := Color("#FF5A4E")
const GOLD := Color("#FFC83D")
const TEAL := Color("#17C3B2")
const VIOLET := Color("#6C3BD1")
const CROWD_PAL := ["#e6e4de", "#a83232", "#34508a", "#d8a83a", "#3f7a52", "#20242f", "#c46a3a", "#6a5a86", "#8fb0c4", "#b8b09c", "#b4788a", "#4a5560"]

static var _floor_shader: Shader
static var _persons: Array = []
static var _chair: ArrayMesh
static var _chairs: Array = []
static var _boards: Texture2D
static var quality := 2            # 0 baixo, 1 médio, 2 alto (opções)


static func studio(parent: Node3D) -> void:
	sky(parent, "estudio")


## Céu, sol e ambiente. kind: dia, tarde, noite, manha, interno, estudio
static func sky(parent: Node3D, kind := "dia", sun_yaw := 35.0) -> Dictionary:
	var we := WorldEnvironment.new()
	var e := Environment.new()
	we.environment = e
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 0.86
	e.tonemap_white = 6.0
	e.ssao_enabled = quality >= 1
	e.ssao_radius = 0.7
	e.ssao_intensity = 2.2
	e.ssao_light_affect = 0.15
	e.ssil_enabled = quality >= 2
	e.ssil_radius = 3.0
	e.ssil_intensity = 0.7
	e.glow_enabled = quality >= 1
	e.glow_intensity = 0.35
	e.glow_bloom = 0.02
	e.glow_hdr_threshold = 1.1
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.04
	e.adjustment_contrast = 1.03
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if quality >= 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_blur = 1.6
	RenderingServer.global_shader_parameter_set("crowd_light", 0.42 if kind == "interno" else 1.0)
	var P := {
		"dia": [52.0, 1.5, Color(1, 0.965, 0.89), 0.95, {}],
		"manha": [28.0, 1.4, Color(1, 0.9, 0.76), 0.9, {"top_col": Color("#4d8fd6"), "mid_col": Color("#a9cfee"), "hor_col": Color("#ffe9cf")}],
		"tarde": [17.0, 1.7, Color(1, 0.75, 0.48), 0.85, {"top_col": Color("#3b5fa8"), "mid_col": Color("#e8a27c"), "hor_col": Color("#ffcf8f"), "cloud_col": Color("#ffd9b8"), "shade_col": Color("#b0708a")}],
		"noite": [60.0, 1.35, Color(0.93, 0.96, 1.0), 0.75, {"top_col": Color("#050a1e"), "mid_col": Color("#0d1a3e"), "hor_col": Color("#2a3560"), "cloud_col": Color("#27305a"), "shade_col": Color("#141a38"), "cloud_amt": 0.4, "stars": 1.0, "ground_col": Color("#10131f")}],
	}
	if kind == "interno" or kind == "estudio":
		e.background_mode = Environment.BG_COLOR
		e.background_color = Color(0.52, 0.66, 0.82) if kind == "estudio" else Color(0.02, 0.025, 0.05)
		var sk := Sky.new()
		var sm := ShaderMaterial.new()
		sm.shader = load("res://assets/shaders/arena_sky.gdshader")
		sk.sky_material = sm
		sk.radiance_size = Sky.RADIANCE_SIZE_256
		sk.process_mode = Sky.PROCESS_MODE_QUALITY
		e.sky = sk
		e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
		e.ambient_light_energy = 0.75
		e.ssr_enabled = quality >= 2 and kind == "interno"
		e.ssr_max_steps = 48
		e.ssr_fade_in = 0.1
		sun.shadow_blur = 3.5
		sun.rotation_degrees = Vector3(-62, sun_yaw, 0)
		sun.light_energy = 1.7
		sun.light_color = Color(1, 0.97, 0.92)
		var fill := DirectionalLight3D.new()
		fill.rotation_degrees = Vector3(-35, sun_yaw + 160.0, 0)
		fill.light_energy = 0.55
		fill.light_color = Color(0.75, 0.85, 1.0)
		parent.add_child(fill)
	else:
		var d: Array = P[kind]
		sun.rotation_degrees = Vector3(-float(d[0]), sun_yaw, 0)
		sun.light_energy = float(d[1])
		sun.light_color = d[2]
		var s := Sky.new()
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/sky.gdshader")
		for k: String in d[4]:
			m.set_shader_parameter(k, d[4][k])
		s.sky_material = m
		s.radiance_size = Sky.RADIANCE_SIZE_128
		s.process_mode = Sky.PROCESS_MODE_QUALITY
		e.sky = s
		e.background_mode = Environment.BG_SKY
		e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		e.ambient_light_energy = float(d[3])
		if kind == "noite":
			e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			e.ambient_light_color = Color(0.5, 0.6, 0.9)
			e.ambient_light_energy = 0.6
		e.fog_enabled = true
		e.fog_light_color = {"dia": Color("#c4dcf2"), "manha": Color("#f4e2cc"), "tarde": Color("#f0b890"), "noite": Color("#18204a")}[kind]
		e.fog_density = 0.0007
		e.fog_sky_affect = 0.0
	parent.add_child(we)
	parent.add_child(sun)
	return {"env": e, "sun": sun}


# ------------------------------------------------------------------ pisos e linhas

const FLOORS := {
	"liso": [0, "#888888", "#777777"], "tartan": [1, "#a83c2c", "#90301f"], "tartan_azul": [1, "#2f6fb8", "#245a9c"], "grama": [2, "#3f8f35", "#4aa03e"],
	"madeira": [3, "#d29a5c", "#b57c42"], "areia": [4, "#e6cf9c", "#cfb27a"], "concreto": [5, "#b4b4b0", "#9c9c98"], "terra": [6, "#a5764a", "#86592f"],
	"tatame": [7, "#e8c23a", "#e8c23a"], "lona": [8, "#dfe6ee", "#c8d2de"], "mato": [9, "#5d9440", "#7fa552"], "quadra_azul": [1, "#2a63b0", "#24569c"],
	"quadra_verde": [1, "#2f8a5c", "#27784f"], "asfalto": [5, "#55585e", "#484b52"],
}


## Relevo de cada piso: textura, metros por repetição, força, escurecimento.
const RELIEF := {
	1: ["borracha", 0.32, 0.55, 0.35], 2: ["grama", 0.62, 0.95, 0.75], 4: ["areia", 1.9, 0.75, 0.35], 5: ["concreto", 1.4, 0.5, 0.25],
	6: ["areia", 2.6, 0.7, 0.4], 7: ["malha", 0.5, 0.3, 0.2], 8: ["malha", 0.35, 0.14, 0.12], 9: ["grama", 1.1, 1.0, 0.8],
}


static func floor_mat(kind: String, over: Dictionary = {}) -> ShaderMaterial:
	if _floor_shader == null:
		_floor_shader = load("res://assets/shaders/floor.gdshader")
	var d: Array = FLOORS[kind]
	var m := ShaderMaterial.new()
	m.shader = _floor_shader
	m.set_shader_parameter("kind", d[0])
	m.set_shader_parameter("col", Color.html(d[1]))
	m.set_shader_parameter("col2", Color.html(d[2]))
	if RELIEF.has(d[0]):
		var rl: Array = RELIEF[d[0]]
		m.set_shader_parameter("relevo", Build.relief(rl[0]))
		m.set_shader_parameter("rel_m", rl[1])
		m.set_shader_parameter("rel_k", rl[2])
		m.set_shader_parameter("rel_a", rl[3])
	for k: String in over:
		m.set_shader_parameter(k, over[k])
	return m


static func ground(parent: Node3D, kind: String, size: Vector2, pos := Vector3.ZERO, over: Dictionary = {}) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size
	mi.mesh = pm
	mi.material_override = floor_mat(kind, over)
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Polígono de piso (contorno em XZ).
static func patch(parent: Node3D, kind: String, poly: PackedVector2Array, y: float, over: Dictionary = {}) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var idx := Geometry2D.triangulate_polygon(poly)
	for t in range(0, idx.size(), 3):
		var a := poly[idx[t]]
		var b := poly[idx[t + 1]]
		var c := poly[idx[t + 2]]
		if (b - a).cross(c - a) < 0.0:
			var q := b
			b = c
			c = q
		for p: Vector2 in [a, b, c]:
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(p.x, y, p.y))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = floor_mat(kind, over)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Linhas pintadas. Cada item: ["l", x0, z0, x1, z1] reta, ["r", x0, z0, x1, z1] retângulo,
## ["c", x, z, raio, ang0, ang1] arco em graus, ["d", x, z, raio] disco cheio, ["f", x0, z0, x1, z1] retângulo cheio.
static func lines(parent: Node3D, items: Array, w := 0.05, color := Color.WHITE, y := 0.004) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := func(a: Vector2, b: Vector2, ww: float) -> void:
		var d := (b - a).normalized()
		var s := Vector2(-d.y, d.x) * ww * 0.5
		var e := Vector2.ZERO
		for p: Vector2 in [a - s - e, b + s + e, b - s + e, a - s - e, a + s - e, b + s + e]:
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(p.x, y, p.y))
	for it: Array in items:
		match str(it[0]):
			"l":
				seg.call(Vector2(it[1], it[2]), Vector2(it[3], it[4]), w)
			"r":
				var x0 := float(it[1])
				var z0 := float(it[2])
				var x1 := float(it[3])
				var z1 := float(it[4])
				var h := w * 0.5
				seg.call(Vector2(x0 - h, z0), Vector2(x1 + h, z0), w)
				seg.call(Vector2(x0 - h, z1), Vector2(x1 + h, z1), w)
				seg.call(Vector2(x0, z0), Vector2(x0, z1), w)
				seg.call(Vector2(x1, z0), Vector2(x1, z1), w)
			"f":
				var cy := (float(it[2]) + float(it[4])) * 0.5
				seg.call(Vector2(it[1], cy), Vector2(it[3], cy), absf(float(it[4]) - float(it[2])))
			"c", "d":
				var c := Vector2(it[1], it[2])
				var r := float(it[3])
				var a0 := deg_to_rad(float(it[4]) if it.size() > 4 else 0.0)
				var a1 := deg_to_rad(float(it[5]) if it.size() > 5 else 360.0)
				var n := maxi(8, int(absf(a1 - a0) * (6.0 + sqrt(r) * 4.0)))
				for i in n:
					var t0 := a0 + (a1 - a0) * i / n
					var t1 := a0 + (a1 - a0) * (i + 1) / n
					var p0 := Vector2(cos(t0), sin(t0))
					var p1 := Vector2(cos(t1), sin(t1))
					if str(it[0]) == "c":
						var q := [c + p0 * (r - w * 0.5), c + p0 * (r + w * 0.5), c + p1 * (r + w * 0.5), c + p1 * (r - w * 0.5)]
						for k: int in [0, 1, 2, 0, 2, 3]:
							st.set_normal(Vector3.UP)
							st.add_vertex(Vector3(q[k].x, y, q[k].y))
					else:
						for p: Vector2 in [c, c + p0 * r, c + p1 * r]:
							st.set_normal(Vector3.UP)
							st.add_vertex(Vector3(p.x, y, p.y))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/line.gdshader")
	m.set_shader_parameter("col", color)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func water(parent: Node3D, size: Vector2, pos: Vector3, over: Dictionary = {}, div := 0.6) -> ShaderMaterial:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size
	pm.subdivide_width = clampi(int(size.x / div), 1, 220)
	pm.subdivide_depth = clampi(int(size.y / div), 1, 220)
	mi.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/water.gdshader")
	for k: String in over:
		m.set_shader_parameter(k, over[k])
	mi.material_override = m
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return m


# ------------------------------------------------------------------ público

static func hype(v: float) -> void:
	RenderingServer.global_shader_parameter_set("crowd_hype", v)


## Corpos do público (gerados por tools/gen_crowd.gd a partir do corpo dos atletas).
static func _people() -> Array:
	if _persons.is_empty():
		var pal := PackedColorArray()
		for c: String in CROWD_PAL:
			pal.append(Color.html(c))
		for i in 8:
			var m := ShaderMaterial.new()
			m.shader = load("res://assets/shaders/crowd.gdshader")
			m.set_shader_parameter("poses", load("res://assets/publico/poses%d.res" % i))
			m.set_shader_parameter("pal", pal)
			_persons.append([load("res://assets/publico/pessoa%d.res" % i), m])
	return _persons


static func _chair_mesh() -> ArrayMesh:
	if _chair == null:
		var b := Build.new()
		b.color(Color.WHITE, 0.45)
		b.tube([Vector3(0, 0.05, 0.20), Vector3(0, 0.03, 0.10), Vector3(0, 0.03, -0.10), Vector3(0, 0.08, -0.17), Vector3(0, 0.24, -0.215), Vector3(0, 0.40, -0.235)], 0.018, 4)
		var pr := [Vector2(0.21, 0.055), Vector2(0.12, 0.03), Vector2(-0.10, 0.03), Vector2(-0.17, 0.08), Vector2(-0.215, 0.24), Vector2(-0.24, 0.42)]
		for i in pr.size() - 1:
			var p: Vector2 = pr[i]
			var q: Vector2 = pr[i + 1]
			b.quad(Vector3(-0.22, p.y, p.x), Vector3(-0.22, q.y, q.x), Vector3(0.22, q.y, q.x), Vector3(0.22, p.y, p.x))
			b.quad(Vector3(0.22, p.y - 0.02, p.x - 0.01), Vector3(0.22, q.y - 0.02, q.x - 0.02), Vector3(-0.22, q.y - 0.02, q.x - 0.02), Vector3(-0.22, p.y - 0.02, p.x - 0.01))
		b.color(Color(0.35, 0.36, 0.40), 0.5)
		b.box(Vector3(0, -0.14, -0.05), Vector3(0.05, 0.32, 0.06))
		_chair = b.mesh()
	return _chair


## Cadeiras guardadas por _stand_part, desenhadas em blocos.
static func _flush_chairs(parent: Node3D) -> void:
	var by: Dictionary = {}
	for c: Array in _chairs:
		var o: Vector3 = (c[0] as Transform3D).origin
		var key := Vector2i(int(floorf(o.x / 30.0)), int(floorf(o.z / 30.0)))
		if not by.has(key):
			by[key] = []
		by[key].append(c)
	_chairs.clear()
	for key: Vector2i in by:
		var list: Array = by[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _chair_mesh()
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i][0])
			mm.set_instance_color(i, list[i][1])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = Build.material()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)


## Público nos lugares dados (Transform3D de cada cadeira). foot: gente de pé, sem cadeira.
static func crowd(parent: Node3D, seats: Array, fill := 0.86, sd := 7, foot := false) -> void:
	_flush_chairs(parent)
	if not Sport.draw_anim:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var f: float = fill * float([0.45, 0.75, 1.0][quality])
	var by: Dictionary = {}
	for t: Transform3D in seats:
		if rng.randf() > f:
			continue
		var key := Vector3i(int(floorf(t.origin.x / 30.0)), int(floorf(t.origin.z / 30.0)), rng.randi() % 8)
		if not by.has(key):
			by[key] = []
		by[key].append(t)
	var ppl := _people()
	for key: Vector3i in by:
		var list: Array = by[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = ppl[key.z][0]
		mm.instance_count = list.size()
		for i in list.size():
			var t: Transform3D = list[i]
			var s := rng.randf_range(0.93, 1.05)
			mm.set_instance_transform(i, Transform3D(t.basis.rotated(Vector3.UP, rng.randf_range(-0.22, 0.22)).scaled(Vector3(s, s, s)), t.origin + Vector3.UP * (0.30 * s if foot else 0.0)))
			mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf() * (-1.0 if foot else 1.0), pow(rng.randf(), 1.5), rng.randf()))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = ppl[key.z][1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if foot else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.lod_bias = [0.5, 0.8, 1.2][quality]
		parent.add_child(mi)


## Arquibancada reta: a = canto esquerdo da frente, b = canto direito (vistos do público), subindo
## para longe do campo. Devolve os lugares.
static func stand(parent: Node3D, a: Vector3, b: Vector3, rows: int, o: Dictionary = {}) -> Array:
	var bd := Build.new()
	var dir := (b - a).normalized()
	var back := dir.cross(Vector3.UP) if not bool(o.get("inv", false)) else -dir.cross(Vector3.UP)
	var out := _stand_part(bd, a, b, back, back, rows, o)
	parent.add_child(bd.node(null, true))
	if bool(o.get("crowd", true)):
		crowd(parent, out, float(o.get("fill", 0.86)), int(o.get("seed", 5)))
	return out


static func _stand_part(bd: Build, a: Vector3, b: Vector3, na: Vector3, nb: Vector3, rows: int, o: Dictionary) -> Array:
	var depth := float(o.get("depth", 0.82))
	var rise := float(o.get("rise", 0.42))
	var seat: Color = o.get("seat", VIOLET)
	var seats: Array = []
	var c1 := Color(0.62, 0.64, 0.68)
	# parede da frente
	bd.color(o.get("wall", NAVY), 0.7)
	var h0 := float(o.get("base", 1.1))
	var fa := Vector3(a.x, 0, a.z)
	var fb := Vector3(b.x, 0, b.z)
	bd.quad(fa, fa + Vector3.UP * (a.y + h0), fb + Vector3.UP * (b.y + h0), fb)
	for r in rows:
		var y := a.y + h0 - 0.35 + r * rise
		var a0 := a + na * (r * depth) + Vector3.UP * (y - a.y)
		var b0 := b + nb * (r * depth) + Vector3.UP * (y - b.y)
		var a1 := a0 + na * depth
		var b1 := b0 + nb * depth
		bd.color(c1.darkened(0.12), 0.9)
		bd.quad(a0, a1, b1, b0)
		bd.color(c1.darkened(0.3), 0.9)
		bd.quad(a1, a1 + Vector3.UP * rise, b1 + Vector3.UP * rise, b1)
		# fileira de cadeiras, com corredor de escada a cada 22 lugares
		var m0 := a0.lerp(a1, 0.42)
		var m1 := b0.lerp(b1, 0.42)
		var L := m0.distance_to(m1)
		var d := (m1 - m0).normalized()
		var nn := ((na + nb) * 0.5).normalized()
		var sc := seat if (r / 4) % 2 == 0 else seat.lerp(o.get("seat2", CORAL), 0.85)
		var n := int(L / 0.56)
		var face := Basis(Vector3.UP, atan2(-nn.x, -nn.z))
		for i in n:
			if n > 24 and i % 22 in [0, 1]:
				if i % 22 == 0:
					var c := m0 + d * (L * (i + 1.0) / n)
					var w := L / n * 1.8
					bd.color(c1.darkened(0.02), 0.85)
					bd.box(c + nn * (depth * 0.33) + Vector3.UP * rise * 0.25, Vector3(w, rise * 0.5, depth * 0.5), face)
					bd.color(Color("#ffd23d"), 0.7)
					bd.box(c + nn * (depth * 0.085) + Vector3.UP * (rise * 0.5 + 0.004), Vector3(w, 0.008, 0.05), face)
					bd.box(c - nn * (depth * 0.40) + Vector3.UP * 0.004, Vector3(w, 0.008, 0.05), face)
				continue
			var t := Transform3D(face, m0 + d * (L * (i + 0.5) / n) + nn * 0.2 + Vector3.UP * 0.3)
			_chairs.append([t, sc.lerp(sc.darkened(0.25), fmod(i * 0.618, 1.0) * 0.5)])
			seats.append(t)
	# guarda-corpo na frente
	bd.color(Color(0.82, 0.84, 0.88), 0.3)
	var ra := a + Vector3.UP * h0
	var rb := b + Vector3.UP * h0
	for hh: float in [0.10, 0.34]:
		bd.tube([ra + Vector3.UP * hh, rb + Vector3.UP * hh], 0.02, 6)
	var np := maxi(1, int(ra.distance_to(rb) / 2.2))
	for i in np + 1:
		var q := ra.lerp(rb, i / float(np))
		bd.cyl(q - Vector3.UP * 0.1, q + Vector3.UP * 0.34, 0.018, 6)
	# fundo
	bd.color(o.get("wall", NAVY), 0.7)
	var ty := a.y + h0 - 0.35 + rows * rise
	var ta := a + na * (rows * depth)
	var tb := b + nb * (rows * depth)
	bd.quad(Vector3(ta.x, 0, ta.z), Vector3(ta.x, ty + 1.0, ta.z), Vector3(tb.x, ty + 1.0, tb.z), Vector3(tb.x, 0, tb.z))
	return seats


## Anel de arquibancada em volta de um oval (retas de comprimento 2*L em X e curvas de raio R em Z).
static func bowl(parent: Node3D, L: float, R: float, rows: int, o: Dictionary = {}) -> void:
	var pts: Array = []
	var segs := int(o.get("segs", 12))
	for i in segs + 1:
		var t := -PI / 2 + PI * i / segs
		pts.append([Vector3(L + cos(t) * R, 0, sin(t) * R), Vector3(cos(t), 0, sin(t))])
	for i in segs + 1:
		var t := PI / 2 + PI * i / segs
		pts.append([Vector3(-L + cos(t) * R, 0, sin(t) * R), Vector3(cos(t), 0, sin(t))])
	var bd := Build.new()
	var seats: Array = []
	var n := pts.size()
	var skip: Array = o.get("skip", [])
	for i in n:
		if i in skip:
			continue
		var p: Array = pts[i]
		var q: Array = pts[(i + 1) % n]
		if (p[0] as Vector3).distance_to(q[0]) < 0.01:
			continue
		seats.append_array(_stand_part(bd, q[0], p[0], q[1], p[1], rows, o))
	parent.add_child(bd.node(null, true))
	crowd(parent, seats, float(o.get("fill", 0.88)), 3)
	if bool(o.get("roof", true)):
		var rb := Build.new()
		var depth := float(o.get("depth", 0.82)) * rows
		var y := float(o.get("base", 1.1)) + rows * float(o.get("rise", 0.42)) + 6.0
		for i in n:
			if i in skip:
				continue
			var p: Array = pts[i]
			var q: Array = pts[(i + 1) % n]
			var pi: Vector3 = (p[0] as Vector3) + (p[1] as Vector3) * depth * 0.35 + Vector3.UP * (y + 2.0)
			var po: Vector3 = (p[0] as Vector3) + (p[1] as Vector3) * (depth + 2.0) + Vector3.UP * y
			var qi: Vector3 = (q[0] as Vector3) + (q[1] as Vector3) * depth * 0.35 + Vector3.UP * (y + 2.0)
			var qo: Vector3 = (q[0] as Vector3) + (q[1] as Vector3) * (depth + 2.0) + Vector3.UP * y
			rb.color(Color(0.93, 0.94, 0.97), 0.6)
			rb.quad(pi, po, qo, qi)
			rb.color([CORAL, GOLD, TEAL, VIOLET][i % 4], 0.6)
			rb.tube([pi, qi], 0.35, 6)
			rb.color(Color(0.8, 0.82, 0.86), 0.5)
			rb.cyl(Vector3(po.x, 0, po.z), po, 0.3, 6)
		parent.add_child(rb.node(null, true))


## Placas da identidade dos jogos ao longo de uma linha.
static func boards(parent: Node3D, a: Vector3, b: Vector3, h := 0.9, row := 0, two := false) -> void:
	if _boards == null:
		var img := MhBase._image("res://assets/ui/placas.png")
		_boards = ImageTexture.create_from_image(img)
	var L := a.distance_to(b)
	var unit := h * 16.0
	var n := maxi(1, int(ceilf(L / unit)))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var d := (b - a) / L
	var nrm := d.cross(Vector3.UP) * -1.0
	for i in n:
		var x0 := i * unit
		var x1 := minf((i + 1) * unit, L)
		var rw := (row + i) % 4
		var u1 := (x1 - x0) / unit
		var v0 := (rw + 0.02) / 4.0
		var v1 := (rw + 0.98) / 4.0
		var p := [a + d * x0, a + d * x1, a + d * x1 + Vector3.UP * h, a + d * x0 + Vector3.UP * h]
		var uv := [Vector2(0, v1), Vector2(u1, v1), Vector2(u1, v0), Vector2(0, v0)]
		for k: int in [0, 2, 1, 0, 3, 2]:
			st.set_normal(nrm)
			st.set_uv(uv[k])
			st.add_vertex(p[k])
		for k: int in ([0, 1, 2, 0, 2, 3] if not two else []):
			st.set_normal(-nrm)
			st.set_uv(Vector2(0.18, 0.02))
			st.add_vertex((p[k] as Vector3) - nrm * 0.05)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_texture = _boards
	m.roughness = 0.6
	m.emission_enabled = true
	m.emission_texture = _boards
	m.emission_energy_multiplier = 0.25
	mi.material_override = m
	parent.add_child(mi)


static func flag_tex(code: String) -> Texture2D:
	return load("res://assets/flags/%s.svg" % code)


## Mastros com bandeiras em fila.
static func flags(parent: Node3D, a: Vector3, step: Vector3, codes: Array, h := 7.0) -> void:
	var b := Build.new()
	b.color(Color(0.85, 0.87, 0.9), 0.35)
	for i in codes.size():
		var p := a + step * i
		b.cyl(p, p + Vector3.UP * h, 0.05, 6)
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(1.8, 1.35)
		qm.subdivide_width = 8
		q.mesh = qm
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/flag.gdshader")
		m.set_shader_parameter("tex", flag_tex(codes[i]))
		q.material_override = m
		q.position = p + Vector3(0.95, h - 0.75, 0)
		parent.add_child(q)
	parent.add_child(b.node())


static func trees(parent: Node3D, pts: Array, kind := "arvore", sd := 1) -> void:
	var b := Build.new()
	if kind == "palmeira":
		b.color("#8a6a48", 0.95)
		var tr: Array = []
		for i in 7:
			tr.append(Vector3(0.25 * sin(i * 0.35), i * 1.15, 0))
		b.tube(tr, [0.22, 0.18, 0.16, 0.15, 0.14, 0.13, 0.12], 7)
		var top: Vector3 = tr[-1]
		for i in 11:
			var a := TAU * i / 11.0
			var dv := Vector3(cos(a), 0, sin(a))
			var sd2 := Vector3(-dv.z, 0, dv.x)
			b.color(Color("#3c7a34").lerp(Color("#7a9a3e"), (i % 3) * 0.25), 0.9)
			var prev := top
			for k in 4:
				var u := (k + 1) / 4.0
				var nx := top + dv * 2.5 * u + Vector3.UP * (0.75 * sin(u * 2.2) - 1.7 * u * u)
				var w0 := 0.4 * sin(PI * (0.12 + 0.75 * k / 4.0))
				var w1 := 0.4 * sin(PI * (0.12 + 0.75 * u))
				b.quad(prev - sd2 * w0, nx - sd2 * w1, nx + sd2 * w1, prev + sd2 * w0)
				prev = nx
	elif kind == "pinheiro":
		b.color("#6a4a30", 0.95)
		b.cyl(Vector3.ZERO, Vector3(0, 2, 0), 0.18, 6)
		for i in 4:
			b.color(Color("#2f5f3a").lerp(Color("#4d8048"), i * 0.2), 0.95)
			b.lathe(Vector3(0, 1.0 + i * 1.35, 0), [[1.75 - i * 0.38, 0.0], [0.9 - i * 0.22, 0.9], [0.0, 2.1 - i * 0.1]], 9)
	else:
		b.color("#75573a", 0.95)
		b.tube([Vector3.ZERO, Vector3(0.05, 1.3, 0), Vector3(-0.05, 2.6, 0.1)], [0.2, 0.15, 0.1], 7)
		var rng := RandomNumberGenerator.new()
		rng.seed = 4
		for i in 9:
			var a := TAU * i / 8.0
			var p := Vector3(cos(a) * 1.05, 3.0 + rng.randf_range(-0.3, 0.7), sin(a) * 1.05) if i < 8 else Vector3(0, 4.1, 0)
			b.color(Color("#3f7d35").lerp(Color("#78a848"), rng.randf()), 0.95)
			b.ball(p, rng.randf_range(0.85, 1.25), 8)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = b.mesh()
	mm.instance_count = pts.size()
	var r2 := RandomNumberGenerator.new()
	r2.seed = sd
	for i in pts.size():
		var s := r2.randf_range(0.8, 1.35)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, r2.randf() * TAU).scaled(Vector3(s, s * r2.randf_range(0.9, 1.15), s)), pts[i]))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = Build.material()
	parent.add_child(mi)


## Morros ao longe, em anel.
static func hills(parent: Node3D, r := 420.0, h := 60.0, c1 := Color("#7d9a6a"), sd := 3) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var no := FastNoiseLite.new()
	no.seed = sd
	no.frequency = 0.9
	for layer in 3:
		var b := Build.new()
		var R := r * (1.0 + layer * 0.45)
		b.color(c1.lerp(Color("#a8c0d8"), 0.25 + 0.27 * layer), 1.0)
		var n := 200
		var prev := Vector3.ZERO
		for i in n + 1:
			var a := TAU * i / n
			var hh := h * (1.0 + layer * 0.75) * (0.55 + 0.75 * no.get_noise_2d(cos(a) * 3.0 + layer * 9.0, sin(a) * 3.0) + 0.12 * no.get_noise_2d(cos(a) * 14.0, sin(a) * 14.0 + layer * 5.0))
			var p := Vector3(cos(a) * R, hh, sin(a) * R)
			if i > 0:
				b.quad(Vector3(prev.x, -5, prev.z), Vector3(p.x, -5, p.z), p, prev)
			prev = p
		var mi := b.node(null, false)
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = m
		parent.add_child(mi)


## Prédios ao longe.
static func skyline(parent: Node3D, center: Vector3, width: float, n := 40, sd := 2, hmax := 70.0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var b := Build.new()
	for i in n:
		var x := (rng.randf() - 0.5) * width
		var mid := exp(-pow(x / (width * 0.22), 2.0))
		var h := rng.randf_range(8, 22) + mid * hmax * rng.randf_range(0.3, 1.0)
		var w := rng.randf_range(9, 18)
		var p := center + Vector3(x, 0, rng.randf_range(-25, 25))
		b.color(Color("#a8b6c6").lerp(Color("#d8cfc0"), rng.randf()).lerp(Color("#7f94ac"), rng.randf() * 0.6), 0.5)
		b.box(p + Vector3(0, h * 0.5, 0), Vector3(w, h, w))
		b.color(Color("#5f7890"), 0.2)
		for k in int(h / 4.0):
			b.box(p + Vector3(0, 2.0 + k * 4.0, 0), Vector3(w + 0.15, 1.3, w + 0.15))
	parent.add_child(b.node(null, false))


## Ginásio: arquibancada dos quatro lados, teto com treliças, refletores e telão.
static func arena(parent: Node3D, hw: float, hd: float, rows := 14, o: Dictionary = {}) -> void:
	var bd := Build.new()
	var seats: Array = []
	var so := {"base": 1.3, "seat": o.get("seat", VIOLET), "seat2": o.get("seat2", Color("#3b2a8a")), "wall": NAVY}
	var sides := [[Vector3(hw, 0, -hd), Vector3(-hw, 0, -hd), Vector3(0, 0, -1)], [Vector3(-hw, 0, hd), Vector3(hw, 0, hd), Vector3(0, 0, 1)],
		[Vector3(-hw, 0, -hd), Vector3(-hw, 0, hd), Vector3(-1, 0, 0)], [Vector3(hw, 0, hd), Vector3(hw, 0, -hd), Vector3(1, 0, 0)]]
	var open: Array = o.get("open", [])
	for i in 4:
		if i in open:
			continue
		var s: Array = sides[i]
		seats.append_array(_stand_part(bd, s[0], s[1], s[2], s[2], rows, so))
	var W := hw + rows * 0.82 + 3.0
	var D := hd + rows * 0.82 + 3.0
	var H := float(o.get("height", 13.0 + rows * 0.35))
	bd.color(Color("#141a36"), 0.95)
	for w: Array in [[Vector3(-W, 0, -D), Vector3(W, 0, -D)], [Vector3(W, 0, -D), Vector3(W, 0, D)], [Vector3(W, 0, D), Vector3(-W, 0, D)], [Vector3(-W, 0, D), Vector3(-W, 0, -D)]]:
		bd.quad(w[1], w[1] + Vector3.UP * H, w[0] + Vector3.UP * H, w[0])
	bd.color(Color("#0d1228"), 1.0)
	bd.quad(Vector3(-W, H, -D), Vector3(-W, H, D), Vector3(W, H, D), Vector3(W, H, -D))
	bd.color(Color("#39415f"), 0.6)
	var nt := int(W * 2 / 7.0)
	for i in nt + 1:
		var x := -W + 2 * W * i / nt
		bd.box(Vector3(x, H - 0.6, 0), Vector3(0.22, 0.22, D * 2))
		bd.box(Vector3(x, H - 1.8, 0), Vector3(0.16, 0.16, D * 2))
	bd.color(Color(1, 0.98, 0.92), 0.3)
	bd.glow = 3.0
	for i in nt:
		for z: float in [-0.55, -0.2, 0.2, 0.55]:
			bd.box(Vector3(-W + 2 * W * (i + 0.5) / nt, H - 1.9, z * D), Vector3(1.8, 0.12, 0.5))
	bd.glow = 0.0
	parent.add_child(bd.node(null, false))
	crowd(parent, seats, float(o.get("fill", 0.88)), 11)
	boards(parent, Vector3(-hw + 0.05, 0.02, -hd + 0.06), Vector3(hw - 0.05, 0.02, -hd + 0.06), 1.0, 0)
	boards(parent, Vector3(hw - 0.05, 0.02, hd - 0.06), Vector3(-hw + 0.05, 0.02, hd - 0.06), 1.0, 2)
	boards(parent, Vector3(hw - 0.06, 0.02, -hd), Vector3(hw - 0.06, 0.02, hd), 1.0, 1)
	boards(parent, Vector3(-hw + 0.06, 0.02, hd), Vector3(-hw + 0.06, 0.02, -hd), 1.0, 3)


## Rede (vôlei, tênis, gols): malha de fios em dois tons.
static func net(parent: Node3D, a: Vector3, b: Vector3, h: float, cell := 0.1, band := 0.07, color := Color(0.95, 0.95, 0.95), sag := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var L := a.distance_to(b)
	var pm := QuadMesh.new()
	pm.size = Vector2(L, h)
	pm.subdivide_width = 12
	mi.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/net.gdshader")
	m.set_shader_parameter("size", Vector2(L, h))
	m.set_shader_parameter("cell", cell)
	m.set_shader_parameter("band", band)
	m.set_shader_parameter("col", color)
	m.set_shader_parameter("sag", sag)
	mi.material_override = m
	mi.position = (a + b) * 0.5 + Vector3.UP * h * 0.5
	mi.rotation.y = atan2(-(b - a).z, (b - a).x)
	parent.add_child(mi)
	return mi


## Letreiro 3D simples.
static func label(parent: Node3D, text: String, pos: Vector3, size := 0.5, color := Color.WHITE, rot := Vector3.ZERO, font := "destaque") -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = load("res://assets/fonts/%s.ttf" % font)
	l.font_size = 96
	l.outline_size = 0
	l.pixel_size = size / 96.0
	l.modulate = color
	l.position = pos
	l.rotation_degrees = rot
	parent.add_child(l)
	return l
