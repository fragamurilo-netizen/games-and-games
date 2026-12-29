class_name Rapids
extends Node3D
## Canal artificial de corredeiras: traçado, correnteza, degraus, ondas paradas e remansos atrás dos blocos.
## Coordenadas (s, x): metros rio abaixo e metros para a direita de quem desce. `flow`, `h` e `point` servem à física.

const HW := 5.5
const HALF := 0.85                 # meia largura da porta

var c: Curve3D
var L := 200.0
var chao := -4.6                   # altura do terreno em volta: tem de ficar abaixo do fundo do canal na chegada
var vazao := 1.0                   # volume de água do dia: a corrente inteira anda mais ou menos
var frames: Array[Transform3D] = []
var drops: Array = []              # [s, x da língua, altura]
var blocks: Array = []             # [s, lado, quanto entra no canal]
var gates: Array = []              # {s, x, d, n: nó, l, r: varas, sw: balanço}
var mat: ShaderMaterial


func build(parent: Node3D, pts: Array, p_drops: Array, p_blocks: Array) -> void:
	parent.add_child(self)
	drops = p_drops
	blocks = p_blocks
	c = Venues.curve(pts, 0.27)
	L = c.get_baked_length()
	for i in int(L * 2.0) + 2:
		frames.append(Venues.road_xf(c, i * 0.5))


func frame(s: float) -> Transform3D:
	var f := clampf(s * 2.0, 0.0, frames.size() - 1.001)
	var i := int(f)
	return frames[i].interpolate_with(frames[i + 1], f - i)


func point(s: float, x: float, y: float) -> Vector3:
	var t := frame(s)
	var q := t.origin - t.basis.x * x
	return Vector3(q.x, y, q.z)


## Direção no mundo de um rumo no canal (0 = rio abaixo, + para a direita).
func dir(s: float, psi: float) -> Vector3:
	var t := frame(s)
	return t.basis.z * cos(psi) - t.basis.x * sin(psi)


func level(s: float) -> float:
	var y := -0.012 * s
	for d: Array in drops:
		y -= float(d[2]) * smoothstep(-1.4, 1.0, s - float(d[0]))
	return y


## Quanto o ponto está dentro de um remanso (0 a 1) e de que lado fica a margem.
func eddy(s: float, x: float) -> float:
	var e := 0.0
	for b: Array in blocks:
		var u := s - float(b[0])
		if u < 0.0 or u > 10.5:
			continue
		var out := float(b[2])
		var a := smoothstep(0.3, 1.6, u) * (1.0 - smoothstep(7.2, 10.2, u))
		var inn := x * float(b[1]) - (HW - out)
		if out > HW:                       # pedra no meio do canal
			inn = 1.0 - absf(x - float(b[3]))
			a = smoothstep(0.3, 1.0, u) * (1.0 - smoothstep(2.4, 4.6, u))
		e = maxf(e, a * smoothstep(-0.55, 0.55, inn))
	return e


func flow(s: float, x: float) -> Vector2:
	var v := 2.95 * (1.0 - 0.5 * pow(absf(x) / HW, 4.0))
	for d: Array in drops:
		var u := s - float(d[0])
		v += 0.9 * exp(-u * u / 14.0) * exp(-pow((x - float(d[1])) / 2.6, 2.0))
	var side := 0.0
	for b: Array in blocks:
		var u := s - float(b[0])
		if absf(u) < 5.0 and float(b[2]) <= HW:
			side -= float(b[1]) * 1.5 * exp(-pow((u + 1.2) / 1.7, 2.0)) * smoothstep(-1.0, 3.5, x * float(b[1]))
	var e := eddy(s, x)
	return Vector2(lerpf(v, -0.85, e), lerpf(side, 0.0, e)) * vazao


## Onda parada de rio: crista fina, cava larga.
static func _crest(w: float) -> float:
	return 2.13 * exp(w - 1.0) - 0.99


func h(s: float, x: float) -> float:
	var y := level(s)
	for d: Array in drops:
		var u := s - float(d[0])
		if u > -1.0 and u < 22.0:
			var A := (0.30 + 0.75 * float(d[2])) * smoothstep(-1.0, 0.9, u) * exp(-maxf(u, 0.0) / 6.5)
			y += A * _crest(-cos((u - 0.4) * 1.75)) * 0.66 * exp(-pow((x - float(d[1])) / (1.7 + u * 0.09), 2.0))
	for b: Array in blocks:
		var u := s - float(b[0])
		if absf(u) < 4.0 and float(b[2]) <= HW:
			y += 0.20 * exp(-pow((u + 1.5) / 0.9, 2.0)) * smoothstep(-0.8, 0.6, x * float(b[1]) - (HW - float(b[2])))
	return y - 0.10 * eddy(s, x)


func foam(s: float, x: float) -> float:
	var f := 0.10
	for d: Array in drops:
		var u := s - float(d[0])
		if u > -0.6 and u < 20.0:
			var g := exp(-pow((x - float(d[1])) / (2.0 + u * 0.12), 2.0))
			f += g * exp(-u / 6.0) * smoothstep(-0.6, 0.8, u) * (0.60 + 0.55 * maxf(0.0, -cos((u + 0.35) * 1.75)))
			f += 0.20 * exp(-u / 9.0) * smoothstep(0.0, 2.0, u)
	var e := eddy(s, x)
	f += 1.4 * e * (1.0 - e)                 # linha de encontro do remanso com a corrente
	for b: Array in blocks:
		var u := s - float(b[0])
		if absf(u) < 3.0 and float(b[2]) <= HW:
			f += 0.55 * exp(-pow((u + 1.3) / 0.9, 2.0)) * smoothstep(-1.0, 0.4, x * float(b[1]) - (HW - float(b[2])))
	return clampf(f - 0.10 * e, 0.0, 1.0)


# ------------------------------------------------------------------ cenário

## Uma fileira de pontos da água de margem a margem. Roda em várias linhas de execução: só lê o canal.
func _row(i: int, ds: float, n: int, out: Array) -> void:
	var s := i * ds
	var lv := level(s)
	var p := PackedVector3Array()
	var v := PackedVector2Array()
	var c4 := PackedColorArray()
	for k in n + 1:
		var x := lerpf(-HW, HW, k / float(n))
		var fl := flow(s, x)
		var f := foam(s, x)
		var y := h(s, x)
		p.append(point(s, x, y))
		v.append(Vector2(fl.y, fl.x))
		c4.append(Color(f, clampf(0.18 + f * 0.9, 0.0, 1.0), clampf(0.5 + (y - lv) * 0.5, 0.0, 1.0), clampf((HW - absf(x)) / HW, 0.0, 1.0)))
	out[i] = [p, v, c4]


func surface() -> void:
	var ds: float = Gfx.pick([0.36, 0.27, 0.20, 0.16, 0.14])
	var n: int = Gfx.pick([32, 40, 56, 68, 78])
	var m := int((L - 1.0) / ds)
	var rows: Array = []
	rows.resize(m + 1)
	var id := WorkerThreadPool.add_group_task(_row.bind(ds, n, rows), m + 1)
	WorkerThreadPool.wait_for_group_task_completion(id)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for i in m + 1:
		var q: Array = rows[i]
		for k in n + 1:
			st.set_uv(Vector2(lerpf(-HW, HW, k / float(n)), i * ds))
			st.set_uv2(q[1][k])
			st.set_color(q[2][k])
			st.add_vertex(q[0][k])
	for i in m:
		for k in n:
			var q := i * (n + 1) + k
			for w: int in [q, q + n + 1, q + 1, q + 1, q + n + 1, q + n + 2]:
				st.add_index(w)
	st.generate_normals()
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mat = ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/corredeira.gdshader")
	for k: String in ["ruido", "marola"]:
		mat.set_shader_parameter(k, AguaTexturas.mar(k))
	mat.set_shader_parameter("bolhas", AguaTexturas.mar("espuma"))
	mat.set_shader_parameter("rolo_t", AguaTexturas.mar("rolo"))
	mi.material_override = mat
	mi.extra_cull_margin = 0.5
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_spray()


## Respingo parado em cada rolo e em cada bloco que a corrente bate de frente.
func _spray() -> void:
	var sun: DirectionalLight3D = null
	for n: Node in get_parent().get_children():
		if n is DirectionalLight3D:
			sun = n
			break
	var gm := ShaderMaterial.new()
	gm.shader = load("res://agua/shaders/gotas.gdshader")
	gm.set_shader_parameter("atlas", AguaTexturas.mar("respingo"))
	if sun != null:
		var col := sun.light_color.srgb_to_linear() * sun.light_energy * 0.385
		gm.set_shader_parameter("sol_dir", sun.global_basis.z if sun.is_inside_tree() else sun.basis.z)
		gm.set_shader_parameter("sol_cor", Vector3(col.r, col.g, col.b))
	var dens: float = Gfx.pick([0.0, 0.5, 1.0, 1.4, 1.8])
	if dens <= 0.0:
		return
	for d: Array in drops:
		for k in 2:                              # o rolo principal e a segunda onda, menor
			var s := float(d[0]) + 1.55 + k * 3.5
			_jet(gm, s, float(d[1]), Vector3(1.9 + 0.3 * k, 0.12, 0.55), (0.55 + 1.5 * float(d[2])) * (1.0 - 0.45 * k), int((170 - 70 * k) * dens))
	for b: Array in blocks:
		if float(b[2]) <= HW:
			_jet(gm, float(b[0]) - 0.9, float(b[1]) * (HW - float(b[2]) * 0.55), Vector3(float(b[2]) * 0.45, 0.1, 0.25), 0.45, int(80 * dens))


func _jet(gm: ShaderMaterial, s: float, x: float, half: Vector3, force: float, count: int) -> void:
	if s > L - 2.0 or count < 4:
		return
	var p := GPUParticles3D.new()
	p.amount = count
	p.lifetime = 0.85
	p.preprocess = 0.8
	p.fixed_fps = 0
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-5, -2, -5), Vector3(10, 6, 12))
	var pm := ShaderMaterial.new()
	pm.shader = load("res://assets/shaders/corredeira_gotas.gdshader")
	pm.set_shader_parameter("abre", half)
	pm.set_shader_parameter("forca", force)
	pm.set_shader_parameter("corrente", Vector3(0.0, 0.0, flow(s, x).x))
	p.process_material = pm
	var q := QuadMesh.new()
	q.material = gm
	p.draw_pass_1 = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.transform = Transform3D(frame(s).basis, point(s, x, h(s, x) + 0.04))
	add_child(p)


## Barcos na água: [s, x, rumo, velocidade em relação à água (s, x)]. O casco levanta a água, abre um V e deixa rastro.
func boats(list: Array) -> void:
	if mat == null:
		return
	var a := PackedVector4Array()
	var v := PackedVector4Array()
	for q: Array in list.slice(0, 4):
		var psi := float(q[2])
		var rel: Vector2 = q[3]
		a.append(Vector4(q[1], q[0], cos(psi), sin(psi)))
		v.append(Vector4(rel.y, rel.x, clampf(rel.length() / 2.2, 0.15, 1.2), 0.0))
	var n := a.size()
	a.resize(4)
	v.resize(4)
	mat.set_shader_parameter("barcos", a)
	mat.set_shader_parameter("barcos_v", v)
	mat.set_shader_parameter("n_barcos", n)


func _strip(x0: float, x1: float, n: int, mat: Material, fy: Callable) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1 if n == 1 else 0)
	var m := int(L)
	for i in m + 1:
		for k in n + 1:
			var x := lerpf(x0, x1, k / float(n))
			st.add_vertex(point(i, x, float(fy.call(float(i), k / float(n)))))
	for i in m:
		for k in n:
			var q := i * (n + 1) + k
			for w: int in [q, q + n + 1, q + 1, q + 1, q + n + 1, q + n + 2]:
				st.add_index(w)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	add_child(mi)


## Muros de concreto, calçada, gramado, blocos coloridos no canal, público e árvores.
func scenery(rg: RandomNumberGenerator, out_y := 0.9) -> void:
	var wall := Stage.floor_mat("concreto", {"col": Color("#c9c6bd"), "col2": Color("#b0ada4")})
	(wall as ShaderMaterial).set_shader_parameter("furo", Vector4.ZERO)
	# talude de capim natural: ondula, mistura tons e recebe moitas, capim alto e pedras
	var gr := Stage.floor_mat("mato", {"col": Color("#4f6b34"), "col2": Color("#7d8748")})
	var no := FastNoiseLite.new()
	no.seed = 12
	no.frequency = 0.16
	no.fractal_octaves = 3
	var talude := func(s: float, v: float, x: float) -> float:
		var q := point(s, x, 0.0)
		return lerpf(level(s) + out_y, chao, smoothstep(0.12, 1.0, v)) + 0.42 * no.get_noise_2d(q.x, q.z) * smoothstep(0.06, 0.30, v) * (1.0 - 0.8 * smoothstep(0.85, 1.0, v))
	var top := func(s: float) -> float: return level(s) + out_y
	for sg: float in [-1.0, 1.0]:
		var x0 := sg * HW
		var x1 := sg * (HW + 0.02)
		var up := func(s: float, u: float) -> float:
			var v := u if sg > 0.0 else 1.0 - u
			return lerpf(level(s) - 1.2, float(top.call(s)), v)
		_strip(minf(x0, x1), maxf(x0, x1), 1, wall, up)
		x0 = sg * HW
		x1 = sg * (HW + 1.5)
		_strip(minf(x0, x1), maxf(x0, x1), 1, wall, func(s: float, _u: float) -> float: return float(top.call(s)))
		x0 = x1
		x1 = sg * (HW + 13.0)
		_strip(minf(x0, x1), maxf(x0, x1), 18, gr, func(s: float, u: float) -> float:
			var v := u if sg > 0.0 else 1.0 - u
			return float(talude.call(s, v, sg * (HW + 1.5 + 11.5 * v))))
	_strip(-HW, HW, 1, Stage.floor_mat("concreto", {"col": Color("#7d8078"), "col2": Color("#5f665f")}), func(s: float, _u: float) -> float: return level(s) - 1.15)
	var b := Build.new()
	var cl := [Hud.CORAL, Hud.TEAL, Hud.GOLD, Color("#3a62d8")]
	for i in blocks.size():
		var q: Array = blocks[i]
		var s := float(q[0])
		var t := frame(s)
		var lv := level(s)
		b.color(cl[i % 4], 0.55)
		if float(q[2]) > HW:
			b.at(Transform3D(t.basis, point(s, float(q[3]), lv)))
			b.lathe(Vector3(0, -1.0, 0), [[0.62, 0.0], [0.62, 1.1], [0.5, 1.35], [0.0, 1.42]], 16)
			continue
		var out := float(q[2])
		b.at(Transform3D(t.basis, point(s, float(q[1]) * (HW - out * 0.5), lv)))
		b.box(Vector3(0, -0.25, 0), Vector3(out, 1.9, 1.1))
		b.color(Color.WHITE, 0.6)
		b.box(Vector3(0, 0.72, 0), Vector3(out - 0.1, 0.05, 1.0))
	b.at(Transform3D.IDENTITY)
	add_child(b.node())
	# público nas calçadas dos dois lados
	var seats: Array = []
	for i in range(4, int(L) - 4):
		for sg: float in [-1.0, 1.0]:
			for row in 2:
				if rg.randf() < 0.42:
					continue
				var t := frame(i)
				var x := sg * (HW + 2.0 + row * 0.9 + rg.randf() * 0.3)
				var p := point(i + rg.randf(), x, 0.0)
				p.y = float(top.call(float(i))) + 0.42
				var fd := t.basis.x * sg
				seats.append(Transform3D(Basis(Vector3.UP, atan2(fd.x, fd.z)), p))
	Stage.crowd(self, seats, 0.95, 4, true)
	var plantas := {"arbusto": [], "capim": [], "pedra": []}
	for i in int(L * 7.0):
		var s := rg.randf_range(1.0, L - 1.0)
		var sg := 1.0 if rg.randf() < 0.5 else -1.0
		var v := rg.randf_range(0.22, 1.0)
		var x := sg * (HW + 1.5 + 11.5 * v)
		var p := point(s, x, 0.0)
		p.y = float(talude.call(s, v, x)) - 0.05
		# na dobra do canal o talude de um lado passa perto do outro braço: ali não nasce nada
		var perto := c.get_closest_point(Vector3(p.x, 0, p.z))
		if Vector2(perto.x - p.x, perto.z - p.z).length() < absf(x) - 0.6 or no.get_noise_2d(p.x * 0.7 + 60.0, p.z * 0.7) < lerpf(0.10, -0.12, v):
			continue
		var tipo := "capim" if rg.randf() < 0.74 else ("arbusto" if rg.randf() < 0.72 else "pedra")
		(plantas[tipo] as Array).append(p)
	for tipo: String in plantas:
		Arvores.planta(self, plantas[tipo], tipo, 40 + tipo.length())
	var rail := Build.new()
	rail.color(Color("#e8ebf0"), 0.4)
	for sg: float in [-1.0, 1.0]:
		var pts: Array = []
		for i in range(0, int(L), 3):
			var p := point(i, sg * (HW + 1.35), float(top.call(float(i))) + 0.95)
			pts.append(p)
			rail.cyl(p - Vector3(0, 0.95, 0), p, 0.022, 6)
		rail.tube(pts, 0.025, 6)
	add_child(rail.node())


## Portas suspensas: {s, x, d}. d = 1 desce (verde), -1 sobe (vermelha).
func hang(list: Array, numbers := true) -> void:
	for i in list.size():
		var q: Array = list[i]
		var s := float(q[0])
		var x := float(q[1])
		var d := int(q[2])
		var y := maxf(h(s, x), level(s)) + 0.22
		var t := frame(s)
		var col := Color("#1fa85a") if d > 0 else Color("#e2342e")
		var wire := Build.new()
		wire.color(Color("#30343c"), 0.5)
		var yt := level(s) + 3.35
		wire.cyl(point(s, -HW - 0.8, yt), point(s, HW + 0.8, yt), 0.012, 5)
		for sg: float in [-1.0, 1.0]:
			wire.cyl(point(s, sg * (HW + 0.8), level(s) + 0.8), point(s, sg * (HW + 0.8), yt + 0.15), 0.045, 7)
		add_child(wire.node())
		var g := {"s": s, "x": x, "d": d, "sw": [0.0, 0.0], "sv": [0.0, 0.0], "p": [], "ok": 0}
		for sg: float in [-1.0, 1.0]:
			var pole := Build.new()
			var H := yt - y
			for k in 9:
				pole.color(col if k % 2 == 0 else Color.WHITE, 0.45)
				var a := -H + k * (minf(H, 1.9) / 9.0)
				pole.cyl(Vector3(0, a, 0), Vector3(0, a + minf(H, 1.9) / 9.0, 0), 0.026, 8)
			pole.color(Color("#30343c"), 0.5)
			pole.cyl(Vector3(0, -H + minf(H, 1.9), 0), Vector3.ZERO, 0.006, 4)
			var n := pole.node()
			add_child(n)
			n.transform = Transform3D(t.basis, point(s, x + sg * HALF, yt))
			(g["p"] as Array).append(n)
		if numbers:
			for face: float in [0.0, PI]:
				var lb := Stage.label(self, str(i + 1), point(s, x, yt + 0.32) + t.basis.z * (0.03 if face == 0.0 else -0.03), 0.42, Color.WHITE)
				lb.basis = t.basis * Basis(Vector3.UP, face)
			var pl := Build.new()
			pl.color(col, 0.6)
			pl.at(Transform3D(t.basis, point(s, x, yt + 0.32)))
			pl.box(Vector3.ZERO, Vector3(0.62, 0.5, 0.03))
			add_child(pl.node())
		gates.append(g)


## Balanço das varas depois de um toque.
func swing(dt: float) -> void:
	for g: Dictionary in gates:
		for k in 2:
			var a := float(g["sw"][k])
			var v := float(g["sv"][k])
			if a == 0.0 and v == 0.0:
				continue
			v += (-7.5 * a - 0.7 * v) * dt
			a += v * dt
			if absf(a) < 0.002 and absf(v) < 0.01:
				a = 0.0
				v = 0.0
			g["sw"][k] = a
			g["sv"][k] = v
			var n: Node3D = g["p"][k]
			n.basis = frame(float(g["s"])).basis * Basis(Vector3.RIGHT, -a)
