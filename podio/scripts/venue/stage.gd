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
	e.tonemap_exposure = 0.84
	e.tonemap_white = 6.5
	e.ssao_enabled = quality >= 1
	e.ssao_radius = 0.75
	e.ssao_intensity = 2.6
	e.ssao_power = 1.6
	e.ssao_light_affect = 0.2
	e.ssil_enabled = quality >= 2
	e.ssil_radius = 3.0
	e.ssil_intensity = 0.7
	e.glow_enabled = quality >= 1
	e.glow_intensity = 0.35
	e.glow_bloom = 0.02
	e.glow_hdr_threshold = 1.1
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.03
	e.adjustment_contrast = 1.07
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if quality >= 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_blur = 1.6
	RenderingServer.global_shader_parameter_set("crowd_light", 0.42 if kind == "interno" else 1.0)
	var P := {
		"dia": [50.0, 1.95, Color(1, 0.955, 0.86), 0.66, {}],
		"manha": [28.0, 1.8, Color(1, 0.89, 0.74), 0.66, {"top_col": Color("#4d8fd6"), "mid_col": Color("#a9cfee"), "hor_col": Color("#ffe9cf")}],
		"tarde": [17.0, 2.1, Color(1, 0.74, 0.46), 0.62, {"top_col": Color("#3b5fa8"), "mid_col": Color("#e8a27c"), "hor_col": Color("#ffcf8f"), "cloud_col": Color("#ffd9b8"), "shade_col": Color("#b0708a")}],
		"noite": [58.0, 1.7, Color(0.93, 0.96, 1.0), 0.75, {"top_col": Color("#050a1e"), "mid_col": Color("#0d1a3e"), "hor_col": Color("#2a3560"), "cloud_col": Color("#27305a"), "shade_col": Color("#141a38"), "cloud_amt": 0.4, "stars": 1.0, "ground_col": Color("#10131f")}],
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
		e.ambient_light_energy = 0.55
		e.ssr_enabled = quality >= 2 and kind == "interno"
		e.ssr_max_steps = 48
		e.ssr_fade_in = 0.1
		sun.shadow_blur = 3.5
		sun.rotation_degrees = Vector3(-62, sun_yaw, 0)
		sun.light_energy = 2.0
		sun.light_color = Color(1, 0.965, 0.90)
		var fill := DirectionalLight3D.new()
		fill.rotation_degrees = Vector3(-35, sun_yaw + 160.0, 0)
		fill.light_energy = 0.5
		fill.light_color = Color(0.72, 0.83, 1.0)
		parent.add_child(fill)
		# contraluz dos refletores do outro lado: recorta os atletas do fundo escuro
		var rim := DirectionalLight3D.new()
		rim.rotation_degrees = Vector3(-18, sun_yaw - 115.0, 0)
		rim.light_energy = 0.55
		rim.light_color = Color(1.0, 0.93, 0.82)
		rim.light_specular = 0.6
		parent.add_child(rim)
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
		e.fog_density = 0.0004
		_haze = {"dia": Color("#a4c2e6"), "manha": Color("#b4c3d6"), "tarde": Color("#c08f92"), "noite": Color("#101838")}[kind]
		e.fog_sky_affect = 0.0
	parent.add_child(we)
	parent.add_child(sun)
	return {"env": e, "sun": sun}


# ------------------------------------------------------------------ pisos e linhas

const FLOORS := {
	"liso": [0, "#888888", "#777777"], "tartan": [1, "#a83c2c", "#90301f"], "tartan_azul": [1, "#2f6fb8", "#245a9c"], "grama": [2, "#47762f", "#568a3a"],
	"madeira": [3, "#d29a5c", "#b57c42"], "areia": [4, "#e6cf9c", "#cfb27a"], "concreto": [5, "#b4b4b0", "#9c9c98"], "terra": [6, "#a5764a", "#86592f"],
	"tatame": [7, "#e8c23a", "#e8c23a"], "lona": [8, "#dfe6ee", "#c8d2de"], "mato": [9, "#5a7f3e", "#7b9150"], "quadra_azul": [1, "#2a63b0", "#24569c"],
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


## Abre um buraco retangular em todos os pisos já criados (a caixa de areia fica abaixo do gramado).
static func hole(parent: Node, r: Rect2) -> void:
	for c in parent.get_children():
		if c is MeshInstance3D:
			var m := (c as MeshInstance3D).material_override as ShaderMaterial
			if m != null and m.shader == _floor_shader:
				m.set_shader_parameter("furo", Vector4(r.position.x, r.position.y, r.end.x, r.end.y))
		if c.get_child_count() > 0:
			hole(c, r)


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


## Cor de plástico gasto pelo sol, para as cadeiras não gritarem.
static func _mute(c: Color) -> Color:
	var g := c.get_luminance()
	return c.lerp(Color(g, g, g), 0.42).darkened(0.18)


static func _stand_part(bd: Build, a: Vector3, b: Vector3, na: Vector3, nb: Vector3, rows: int, o: Dictionary) -> Array:
	var depth := float(o.get("depth", 0.82))
	var rise := float(o.get("rise", 0.42))
	var seat: Color = _mute(o.get("seat", VIOLET))
	var seat2: Color = _mute(o.get("seat2", CORAL))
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
		var sc := seat if (r / 4) % 2 == 0 else seat2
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
			# lona clara em cima, treliça embaixo, refletores na ponta e anel colorido
			rb.color(Color(0.90, 0.91, 0.94), 0.6)
			rb.quad(pi, po, qo, qi)
			rb.color(Color(0.74, 0.76, 0.80), 0.8)
			var dd := Vector3.DOWN * 0.25
			rb.quad(qi + dd, qo + dd, po + dd, pi + dd)
			rb.color(_mute([CORAL, GOLD, TEAL, VIOLET][i % 4]), 0.6)
			rb.tube([pi, qi], 0.30, 6)
			rb.color(Color(0.80, 0.82, 0.86), 0.5)
			var seg := maxi(1, int(pi.distance_to(qi) / 9.0))
			for z in seg:
				var u := z / float(seg)
				var ti := pi.lerp(qi, u) + dd
				var to := po.lerp(qo, u) + dd
				truss(rb, ti, to, 1.3, 0.08)
				rb.cyl(Vector3(to.x, 0, to.z), to, 0.28, 7)
				rb.cyl(to + Vector3.DOWN * 5.0, ti.lerp(to, 0.45) + Vector3.DOWN * 1.2, 0.12, 5)
			var fl := maxi(1, int(pi.distance_to(qi) / 3.0))
			for z in fl:
				var c := pi.lerp(qi, (z + 0.5) / fl) + Vector3.DOWN * 0.75
				var fc := Basis(Vector3.UP, atan2(-(p[1] as Vector3).x, -(p[1] as Vector3).z))
				rb.color(Color("#20263c"), 0.5)
				rb.box(c, Vector3(1.5, 0.55, 0.3), fc)
				rb.color(Color(1, 0.98, 0.93), 0.3)
				rb.glow = 0.9
				rb.box(c + fc.z * 0.17, Vector3(1.3, 0.38, 0.05), fc)
				rb.glow = 0.0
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
	if pts.is_empty():
		return
	# duas ou três formas por espécie, para o bosque não parecer carimbado
	var nv := 1 if pts.size() < 6 else (3 if kind == "arvore" else 2)
	for q in nv:
		var part: Array = []
		for i in range(q, pts.size(), nv):
			part.append(pts[i])
		_tree_set(parent, part, kind, sd * 7 + q, q)


static func _leaf_mat(tex: String) -> ShaderMaterial:
	if not _leaf.has(tex):
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/folha.gdshader")
		m.set_shader_parameter("tex", Build.relief(tex))
		_leaf[tex] = m
	return _leaf[tex]


## Cartão de folhas: centro c, eixos x e y, normal de sombra n, claridade l e balanço w.
static func _card(st: SurfaceTool, c: Vector3, x: Vector3, y: Vector3, n: Vector3, col: Color, l: float, w: float) -> void:
	var q := [[-1.0, -1.0, 0.0, 1.0], [1.0, -1.0, 1.0, 1.0], [1.0, 1.0, 1.0, 0.0], [-1.0, 1.0, 0.0, 0.0]]
	for i: int in [0, 1, 2, 0, 2, 3]:
		var e: Array = q[i]
		st.set_color(Color(col.r, col.g, col.b, w))
		st.set_uv(Vector2(e[2], e[3]))
		st.set_uv2(Vector2(l, 0))
		st.set_normal(n)
		st.add_vertex(c + x * float(e[0]) + y * float(e[1]))


static func _tree_set(parent: Node3D, pts: Array, kind: String, sd: int, form: int) -> void:
	var b := Build.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rg := RandomNumberGenerator.new()
	rg.seed = 40 + form * 13
	var tex := "folhas"
	if kind == "palmeira":
		tex = "palma"
		b.color("#8a6f52", 0.95)
		var tr: Array = []
		var rr: Array = []
		var bend := 0.32 + 0.3 * form
		for i in 15:
			tr.append(Vector3(bend * sin(i * 0.17), i * 0.52, bend * 0.3 * sin(i * 0.1)))
			rr.append(lerpf(0.21, 0.115, i / 14.0) * (1.10 if i % 2 else 0.97) * (1.35 if i == 0 else 1.0))
		b.tube(tr, rr, 9)
		var top: Vector3 = tr[-1]
		b.color("#6e5a34", 0.9)
		for i in 5:
			var a := TAU * i / 5.0
			b.ball(top + Vector3(cos(a) * 0.17, -0.18, sin(a) * 0.17), 0.11, 7)
		for i in 17:
			var a := TAU * i / 17.0 * 2.0 + rg.randf_range(-0.15, 0.15)
			var rise := lerpf(1.0, -0.35, i / 16.0)
			var dv := Vector3(cos(a), 0, sin(a))
			var sdv := Vector3(-dv.z, 0, dv.x)
			var col := Color("#4f8a38").lerp(Color("#8fa044"), rg.randf() * 0.5) if i < 14 else Color("#9a8a4e")
			var L := rg.randf_range(2.5, 3.1)
			var prev := top
			for k in 5:
				var u := (k + 1) / 5.0
				var nx := top + dv * L * u * (1.0 - 0.18 * u) + Vector3.UP * (rise * 1.5 * u - 2.3 * u * u)
				var up := (nx - prev).cross(sdv).normalized()
				if up.y < 0.0:
					up = -up
				var hw := 0.52
				for tq: Array in [[prev, -1.0, 0.0], [nx, -1.0, 1.0], [nx, 1.0, 1.0], [prev, -1.0, 0.0], [nx, 1.0, 1.0], [prev, 1.0, 0.0]]:
					var v0 := 1.0 - (k + float(tq[2])) / 5.0
					st.set_color(Color(col.r, col.g, col.b, 0.6 * u))
					st.set_uv(Vector2(0.5 + 0.5 * float(tq[1]), v0))
					st.set_uv2(Vector2(0.75 + 0.25 * u, 0))
					st.set_normal(up)
					# as laterais caem, como na folha de verdade
					st.add_vertex((tq[0] as Vector3) + sdv * hw * float(tq[1]) - Vector3.UP * 0.16 * u)
				prev = nx
	elif kind == "pinheiro":
		tex = "agulhas"
		b.color("#64503c", 0.95)
		var H := 7.2 + form * 1.2
		b.tube([Vector3.ZERO, Vector3(0, H * 0.5, 0), Vector3(0, H, 0)], [0.17, 0.10, 0.02], 8)
		var rows := 15
		for j in rows:
			var u := j / float(rows - 1)
			var y := lerpf(0.9, H - 0.25, u)
			var R := lerpf(1.95, 0.30, pow(u, 0.85))
			var m := int(lerpf(9.0, 4.0, u))
			for i in m:
				var a := TAU * (i + rg.randf() * 0.5) / m + j * 0.7
				var dv := Vector3(cos(a), lerpf(-0.30, 0.55, u), sin(a)).normalized()
				var sv := Vector3(-sin(a), 0, cos(a))
				var c := Vector3(0, y, 0) + dv * R * 0.5
				var col := Color("#3d6b45").lerp(Color("#5d8a50"), rg.randf() * 0.7)
				_card(st, c, sv * R * 0.46, dv * R * 0.52, (Vector3(dv.x, 0.75, dv.z)).normalized(), col, lerpf(0.55, 1.0, u), 0.35)
	else:
		b.color("#6d543c", 0.95)
		var hh := 2.3 + 0.35 * form
		b.tube([Vector3.ZERO, Vector3(0.04, 0.12, 0), Vector3(0.05, hh * 0.55, 0), Vector3(-0.05, hh, 0.08), Vector3(0.05, hh + 1.3, 0)], [0.27, 0.19, 0.15, 0.12, 0.04], 9)
		var blobs: Array = [[Vector3(0, hh + 1.55, 0), 1.35]]
		var m := 5 + form
		for i in m:
			var a := TAU * i / m + rg.randf_range(-0.25, 0.25)
			var p := Vector3(cos(a) * rg.randf_range(0.95, 1.35), hh + rg.randf_range(0.35, 1.25), sin(a) * rg.randf_range(0.95, 1.35))
			blobs.append([p, rg.randf_range(0.85, 1.15)])
			b.tube([Vector3(0, hh * rg.randf_range(0.65, 0.95), 0), p * 0.55 + Vector3(0, hh * 0.42, 0), p], [0.075, 0.05, 0.02], 6)
		var mid := Vector3(0, hh + 0.9, 0)
		var base := Color("#4c7d38") if form != 1 else Color("#6a8f3c")
		for q: Array in blobs:
			var c0: Vector3 = q[0]
			var R := float(q[1])
			for i in 26:
				var dv := Vector3(rg.randfn(), rg.randfn() * 0.9 + 0.12, rg.randfn()).normalized()
				var c := c0 + dv * R * rg.randf_range(0.55, 0.95)
				var nn := ((c - mid).normalized() * 0.7 + dv * 0.5 + Vector3.UP * 0.35).normalized()
				# cartão perto da superfície, virado para fora com folga
				var f := (dv + Vector3(rg.randfn(), rg.randfn(), rg.randfn()) * 0.45).normalized()
				var x := f.cross(Vector3.UP if absf(f.y) < 0.9 else Vector3.RIGHT).normalized().rotated(f, rg.randf() * TAU)
				var y := f.cross(x)
				var sz := rg.randf_range(0.50, 0.72)
				var l := clampf(0.35 + 0.34 * (c.y - hh) / 1.6 + 0.30 * (c - mid).length() / 2.0, 0.25, 1.0)
				_card(st, c, x * sz, y * sz, nn, base.lerp(Color("#86a64a"), rg.randf() * 0.45), l, 0.8)
	var r2 := RandomNumberGenerator.new()
	r2.seed = sd
	var xs: Array[Transform3D] = []
	for i in pts.size():
		var s := r2.randf_range(0.8, 1.35)
		xs.append(Transform3D(Basis(Vector3.UP, r2.randf() * TAU).scaled(Vector3(s, s * r2.randf_range(0.9, 1.15), s)), pts[i]))
	for q: Array in [[b.mesh(), Build.material()], [st.commit(), _leaf_mat(tex)]]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = q[0]
		mm.instance_count = xs.size()
		for i in xs.size():
			mm.set_instance_transform(i, xs[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = q[1]
		parent.add_child(mi)


static var _leaf := {}


## Morros ao longe: relevo de verdade em anel, com mata, capim seco e pedra nas encostas.
static func hills(parent: Node3D, r := 420.0, h := 60.0, c1 := Color("#5f7a48"), sd := 3) -> void:
	var no := FastNoiseLite.new()
	no.seed = sd
	no.frequency = 0.85 / r
	no.fractal_type = FastNoiseLite.FRACTAL_FBM
	no.fractal_octaves = 5
	no.fractal_gain = 0.42
	no.domain_warp_enabled = true
	no.domain_warp_amplitude = r * 0.22
	no.domain_warp_frequency = 0.6 / r
	var rid := FastNoiseLite.new()
	rid.seed = sd + 5
	rid.frequency = 0.0021 * 420.0 / r
	rid.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	rid.fractal_octaves = 4
	rid.fractal_gain = 0.36
	var na := 300
	var nr := 34
	var P := PackedVector3Array()
	for j in nr + 1:
		var u := j / float(nr)
		var R := r * lerpf(0.92, 3.1, pow(u, 1.25))
		for i in na + 1:
			var a := TAU * (i % na) / na
			var x := cos(a) * R
			var z := sin(a) * R
			var ramp := smoothstep(0.0, 0.34, u) * lerpf(0.8, 3.0, u)
			var k := clampf(no.get_noise_2d(x, z) * 0.5 + 0.55, 0.0, 1.0)
			var y := h * ramp * (0.10 + 0.95 * k * k + 0.28 * k * (rid.get_noise_2d(x, z) * 0.5 + 0.5)) - 6.0
			P.append(Vector3(x, y, z))
	var N := PackedVector3Array()
	var I := PackedInt32Array()
	var w := na + 1
	for j in nr + 1:
		for i in w:
			var e := P[j * w + (i + 1) % na] - P[j * w + (i - 1 + na) % na]
			var f := P[mini(j + 1, nr) * w + i] - P[maxi(j - 1, 0) * w + i]
			var n := e.cross(f).normalized()
			N.append(n if n.y > 0.0 else -n)
	for j in nr:
		for i in na:
			var q := j * w + i
			I.append_array(PackedInt32Array([q, q + w, q + 1, q + 1, q + w, q + w + 1]))
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = P
	arr[Mesh.ARRAY_NORMAL] = N
	arr[Mesh.ARRAY_INDEX] = I
	var ms := ArrayMesh.new()
	ms.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = ms
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/morro.gdshader")
	m.set_shader_parameter("mata", c1.lerp(Color("#3c6e34"), 0.5).darkened(0.25))
	m.set_shader_parameter("capim", c1.lerp(Color("#93a355"), 0.4))
	m.set_shader_parameter("longe", _haze)
	m.set_shader_parameter("dist", maxf(r * 5.0, 2400.0))
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


static var _haze := Color("#a8c4e4")


## Prédios ao longe, com recuos, coberturas e janelas.
static func skyline(parent: Node3D, center: Vector3, width: float, n := 40, sd := 2, hmax := 70.0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var b := Build.new()
	for i in int(n * 1.8):
		var x := (rng.randf() - 0.5) * width
		var mid := exp(-pow(x / (width * 0.20), 2.0))
		var h := rng.randf_range(7, 20) + mid * hmax * rng.randf_range(0.25, 1.15)
		var w := rng.randf_range(10, 20)
		var d := rng.randf_range(10, 20)
		var p := center + Vector3(x, -3, rng.randf_range(-45, 35))
		b.color([Color("#c9c2b4"), Color("#a9afb8"), Color("#8f9aa8"), Color("#d6d2ca"), Color("#9c8a78")][rng.randi() % 5], 0.8)
		var y := 0.0
		var k := 1.0
		# prédio alto recua em dois ou três degraus
		var steps: Array = [1.0] if h < 30 else ([0.68, 0.32] if h < 52 else [0.55, 0.27, 0.18])
		for f: float in steps:
			var hh := h * f
			b.box(p + Vector3(0, y + hh * 0.5, 0), Vector3(w * k, hh, d * k))
			y += hh
			k *= 0.74
		if h > 45:
			b.cyl(p + Vector3(0, y, 0), p + Vector3(0, y + h * 0.16, 0), 0.35, 5)
	var mi := b.node(null, false)
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/building.gdshader")
	mi.material_override = m
	parent.add_child(mi)


## Treliça entre dois pontos: dois banzos e as diagonais.
static func truss(b: Build, a: Vector3, c: Vector3, h := 1.4, r := 0.07) -> void:
	var n := maxi(2, int(a.distance_to(c) / (h * 1.5)))
	var dn := Vector3.DOWN * h
	b.cyl(a, c, r, 5)
	b.cyl(a + dn, c + dn, r, 5)
	for i in n:
		var p := a.lerp(c, i / float(n))
		var q := a.lerp(c, (i + 1.0) / n)
		var m := p.lerp(q, 0.5)
		b.cyl(p, m + dn, r * 0.6, 4)
		b.cyl(m + dn, q, r * 0.6, 4)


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
	bd.color(Color("#2a3150"), 0.95)
	var top := 1.3 - 0.35 + rows * 0.42 + 1.0       # topo da arquibancada
	for w: Array in [[Vector3(-W, 0, -D), Vector3(W, 0, -D)], [Vector3(W, 0, -D), Vector3(W, 0, D)], [Vector3(W, 0, D), Vector3(-W, 0, D)], [Vector3(-W, 0, D), Vector3(-W, 0, -D)]]:
		var wa: Vector3 = w[0]
		var wb: Vector3 = w[1]
		bd.color(Color("#2a3150"), 0.95)
		bd.quad(wb, wb + Vector3.UP * H, wa + Vector3.UP * H, wa)
		# painéis acústicos e pilares
		var wd := (wb - wa).normalized()
		var wn := wd.cross(Vector3.UP) * -1.0
		if (wa + wn).length() > wa.length():
			wn = -wn
		var np := int(wa.distance_to(wb) / 3.2)
		for i in np:
			var c := wa.lerp(wb, (i + 0.5) / np) + wn * 0.12
			var bs := Basis(Vector3.UP, atan2(wn.x, wn.z))
			bd.color(Color("#3d4568") if i % 2 == 0 else Color("#343b5c"), 0.95)
			if H - top > 3.0:
				bd.box(c + Vector3.UP * (top + (H - top) * 0.5), Vector3(2.7, (H - top) * 0.72, 0.16), bs)
			if i % 3 == 0:
				bd.color(Color("#4a5274"), 0.7)
				bd.box(wa.lerp(wb, float(i) / np) + wn * 0.2 + Vector3.UP * H * 0.5, Vector3(0.45, H, 0.45), bs)
	# telhado de chapa e vigas nos dois sentidos
	bd.color(Color("#1d2340"), 1.0)
	bd.quad(Vector3(-W, H, -D), Vector3(-W, H, D), Vector3(W, H, D), Vector3(W, H, -D))
	bd.color(Color("#262d4c"), 0.9)
	for i in int(W * 2 / 1.4):
		bd.box(Vector3(-W + i * 1.4, H - 0.06, 0), Vector3(0.14, 0.12, D * 2))
	bd.color(Color("#8b93ad"), 0.45)
	var nt := maxi(3, int(W * 2 / 8.0))
	for i in nt + 1:
		truss(bd, Vector3(-W + 2 * W * i / nt, H - 0.3, -D), Vector3(-W + 2 * W * i / nt, H - 0.3, D), 1.7, 0.09)
	for z: float in [-0.62, 0.0, 0.62]:
		truss(bd, Vector3(-W, H - 0.6, z * D), Vector3(W, H - 0.6, z * D), 1.2, 0.07)
	# passarelas com refletores
	var beams: Array = []
	for z: float in [-0.62, 0.62]:
		bd.color(Color("#2b3150"), 0.8)
		bd.box(Vector3(0, H - 2.4, z * D), Vector3(W * 1.7, 0.08, 0.9))
		for i in nt * 2:
			var c := Vector3(-W * 0.8 + 1.6 * W * (i + 0.5) / (nt * 2), H - 2.75, z * D)
			bd.color(Color("#15192c"), 0.5)
			bd.box(c, Vector3(0.75, 0.5, 0.6))
			bd.color(Color(1, 0.98, 0.92), 0.3)
			bd.glow = 3.2
			bd.box(c + Vector3(0, -0.27, 0), Vector3(0.62, 0.05, 0.48))
			bd.glow = 0.0
			if i % 2 == 0:
				beams.append(c)
	_beams(parent, beams, H - 2.8)
	# faixa de luz no alto da arquibancada e bandeiras no teto
	var ry := top - 0.7
	var hw2 := hw + rows * 0.82 - 0.05
	var hd2 := hd + rows * 0.82 - 0.05
	boards(parent, Vector3(-hw, ry, -hd2), Vector3(hw, ry, -hd2), 0.7, 1)
	boards(parent, Vector3(hw, ry, hd2), Vector3(-hw, ry, hd2), 0.7, 3)
	boards(parent, Vector3(hw2, ry, -hd), Vector3(hw2, ry, hd), 0.7, 0)
	boards(parent, Vector3(-hw2, ry, hd), Vector3(-hw2, ry, -hd), 0.7, 2)
	_banners(parent, W * 0.80, D * 0.80, H - 2.6)
	parent.add_child(bd.node(null, false))
	crowd(parent, seats, float(o.get("fill", 0.88)), 11)
	boards(parent, Vector3(-hw + 0.05, 0.02, -hd + 0.06), Vector3(hw - 0.05, 0.02, -hd + 0.06), 1.0, 0)
	boards(parent, Vector3(hw - 0.05, 0.02, hd - 0.06), Vector3(-hw + 0.05, 0.02, hd - 0.06), 1.0, 2)
	boards(parent, Vector3(hw - 0.06, 0.02, -hd), Vector3(hw - 0.06, 0.02, hd), 1.0, 1)
	boards(parent, Vector3(-hw + 0.06, 0.02, hd), Vector3(-hw + 0.06, 0.02, -hd), 1.0, 3)


## Fachos de luz descendo dos refletores.
static func _beams(parent: Node3D, pts: Array, h: float) -> void:
	if quality < 1:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Vector3 in pts:
		var aim := Vector3(-p.x * 0.35, -h * 0.8, -p.z * 0.75)
		for k in 14:
			var q: Array = []
			for e: Array in [[k, 0.0], [k + 1, 0.0], [k + 1, 1.0], [k, 1.0]]:
				var a := TAU * float(e[0]) / 14.0
				var d := Vector3(cos(a), 0, sin(a))
				q.append([p + d * lerpf(0.28, 2.6, e[1]) + aim * float(e[1]), d, e[1]])
			for v: int in [0, 1, 2, 0, 2, 3]:
				st.set_normal(q[v][1])
				st.set_uv(Vector2(q[v][2], 0))
				st.add_vertex(q[v][0])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/beam.gdshader")
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


## Bandeiras dos países penduradas em fila no teto, dos dois lados.
static func _banners(parent: Node3D, w: float, d: float, y: float) -> void:
	var codes: Array = DB.countries.map(func(c: Dictionary) -> String: return c["cod"])
	var n := clampi(int(w * 2 / 2.6), 4, 22)
	for s in 2:
		for i in n:
			var mi := MeshInstance3D.new()
			var q := QuadMesh.new()
			q.size = Vector2(1.8, 1.2)
			mi.mesh = q
			var m := StandardMaterial3D.new()
			m.albedo_texture = flag_tex(codes[(i * 2 + s) % codes.size()])
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.roughness = 0.9
			m.albedo_color = Color(0.82, 0.82, 0.82)
			mi.material_override = m
			mi.position = Vector3(-w + 2 * w * (i + 0.5) / n, y, d * (1 if s == 0 else -1))
			mi.rotation_degrees.y = 180.0 * (1 - s)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(mi)


## Rede esticada entre dois postes (vôlei, tênis, gaiola), com física: ver NetCloth.
static func net(parent: Node3D, a: Vector3, b: Vector3, h: float, cell := 0.1, band := 0.07, color := Color(0.95, 0.95, 0.95), sag := 0.0) -> NetCloth:
	var up := Vector3.UP * h
	return NetCloth.make(parent, a + up, b + up, b, a, {"cell": cell, "faixa": band, "cor": color, "folga": 0.3, "presa": "ced", "barriga": sag, "malha": clampf(a.distance_to(b) / 22.0, 0.05, 0.6)})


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
