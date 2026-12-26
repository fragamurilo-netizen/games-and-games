class_name Rapids
extends Node3D
## Canal artificial de corredeiras: traçado, correnteza, degraus, ondas paradas e remansos atrás dos blocos.
## Coordenadas (s, x): metros rio abaixo e metros para a direita de quem desce. `flow`, `h` e `point` servem à física.

const HW := 5.5
const HALF := 0.85                 # meia largura da porta

var c: Curve3D
var L := 200.0
var frames: Array[Transform3D] = []
var drops: Array = []              # [s, x da língua, altura]
var blocks: Array = []             # [s, lado, quanto entra no canal]
var gates: Array = []              # {s, x, d, n: nó, l, r: varas, sw: balanço}
var _wide := 1.0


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
	return Vector2(lerpf(v, -0.85, e), lerpf(side, 0.0, e))


func h(s: float, x: float) -> float:
	var y := level(s)
	for d: Array in drops:
		var u := s - float(d[0])
		if u > -1.0 and u < 22.0:
			var A := (0.30 + 0.75 * float(d[2])) * smoothstep(-1.0, 0.9, u) * exp(-maxf(u, 0.0) / 6.5)
			y += A * -cos((u - 0.4) * 1.75) * 0.62 * exp(-pow((x - float(d[1])) / (1.7 + u * 0.09), 2.0))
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

func surface() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var ds := 0.36
	var n := 32
	var m := int((L - 1.0) / ds)
	for i in m + 1:
		var s := i * ds
		for k in n + 1:
			var x := lerpf(-HW, HW, k / float(n))
			var fl := flow(s, x)
			var f := foam(s, x)
			st.set_uv(Vector2(x, s))
			st.set_uv2(Vector2(fl.y, fl.x))
			st.set_color(Color(f, clampf(0.18 + f * 0.9, 0, 1), 0))
			st.add_vertex(point(s, x, h(s, x)))
	for i in m:
		for k in n:
			var q := i * (n + 1) + k
			for w: int in [q, q + n + 1, q + 1, q + 1, q + n + 1, q + n + 2]:
				st.add_index(w)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mt := ShaderMaterial.new()
	mt.shader = load("res://assets/shaders/corredeira.gdshader")
	mt.set_shader_parameter("ruido", AguaTexturas.mar("ruido"))
	mt.set_shader_parameter("bolhas", AguaTexturas.mar("espuma"))
	mi.material_override = mt
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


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
	var gr := Stage.floor_mat("grama")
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
		_strip(minf(x0, x1), maxf(x0, x1), 6, gr, func(s: float, u: float) -> float:
			var v := u if sg > 0.0 else 1.0 - u
			return lerpf(float(top.call(s)), -4.6, smoothstep(0.35, 1.0, v)))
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
