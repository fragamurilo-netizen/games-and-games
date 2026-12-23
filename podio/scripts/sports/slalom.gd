extends Sport
## Canoagem slalom: descida contra o relógio numa corredeira, com portas verdes (a favor da água) e vermelhas (contra).
## A física corre no plano do canal: s (metros rio abaixo), x (lado, + esquerda) e psi (proa; 0 = rio abaixo, + esquerda).

const DS := 0.5
const W := 6.0
const FIN := 214.0
const WAY := [[-6, -12], [0, 10], [10, 40], [2, 76], [-16, 108], [-14, 144], [8, 176], [14, 210], [6, 250], [4, 280]]
## s, x, tipo (d a favor, u contra)
const GATES := [[15, 1.4, "d"], [26, -1.6, "d"], [37, 1.8, "d"], [50, -4.0, "u"], [61, 0.8, "d"], [72, 2.6, "d"], [83, -1.6, "d"], [95, 4.0, "u"], [106, -0.6, "d"], [117, -2.6, "d"], [128, 1.2, "d"],
	[140, -4.0, "u"], [151, 0.4, "d"], [162, 2.8, "d"], [173, -1.2, "d"], [185, 4.0, "u"], [196, 0.2, "d"], [206, -2.0, "d"]]
## pedras: s, x, raio
const ROCKS := [[45.6, -5.2, 1.25], [90.6, 5.2, 1.25], [135.6, -5.2, 1.25], [180.6, 5.2, 1.25], [55, 2.6, 0.75], [78, 4.0, 0.8], [111, 1.9, 0.75], [123, 3.7, 0.7], [156, -1.4, 0.8], [168, 1.4, 0.75], [33, -3.4, 0.8], [201, 2.8, 0.8]]
## ondas paradas: s, comprimento do trem, altura
const WAVES := [[20, 9, 0.24], [41, 7, 0.30], [66, 9, 0.28], [87, 7, 0.32], [111, 8, 0.26], [132, 8, 0.34], [156, 9, 0.28], [177, 8, 0.34], [200, 9, 0.26]]
const GAP := 0.95                   # meia largura da porta

var path := PackedVector2Array()
var tang := PackedVector2Array()
var plen := 0.0
var a: Athlete
var boat: Node3D
var pad: Node3D
var s := 1.0
var x := 0.0
var psi := 0.0
var vs := 0.0
var vx := 0.0
var w := 0.0
var ph := 0.0
var stroke := 0.0
var lean := 0.0
var pit := 0.0
var clock := 0.0
var go := -3.0
var pens := 0
var nextg := 0
var done := -1.0
var burst := 1.0
var gates: Array = []               # {s, x, k, n: [nó, nó], sw: [ang, vel, ang, vel], st, lx}
var rivals: Array = []
var foam: GPUParticles3D
var spray: GPUParticles3D
var last_s := 0.0
var bot_up := -1
var bump_t := 0.0
var arrow: MeshInstance3D
var aim := ImmediateMesh.new()


func _setup() -> void:
	hype_base = 0.24
	intro_len = 6.0
	a = ath[me]
	for i in ath.size():
		ath[i].visible = i == me
	_line()
	_channel()
	_gates()
	var c := Person.col(P()["pais"], 0)
	boat = Node3D.new()
	add_child(boat)
	boat.add_child(Gear.kayak(c if c.get_luminance() < 0.85 else Person.col(P()["pais"], 1), Person.col(P()["pais"], 1), true))
	pad = Gear.paddle()
	add_child(pad)
	Gear.helmet(a, "skate", Person.col(P()["pais"], 1) if c.get_luminance() < 0.5 else c)
	Gear.vest(a, c.darkened(0.15))
	foam = Fx.burst(self, "agua", 26)
	spray = Fx.burst(self, "agua", 60)
	for i in people.size():
		if i == me:
			rivals.append({"t": 0.0, "p": 0})
			continue
		var q := 0
		for k in GATES.size():
			if rng.randf() < 0.075 - 0.05 * power(i):
				q += 2
		if rng.randf() < 0.05:
			q += 50
		rivals.append({"t": snappedf(rng.randfn(99.0 - 14.0 * power(i), 1.5) + byd(4.0, 0.0, -2.5), 0.01), "p": q})
	arrow = MeshInstance3D.new()
	arrow.mesh = aim
	var am := StandardMaterial3D.new()
	am.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	am.vertex_color_use_as_albedo = true
	am.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	am.cull_mode = BaseMaterial3D.CULL_DISABLED
	arrow.material_override = am
	arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(arrow)
	_pose(0.0)


# ------------------------------------------------------------------ canal

func _line() -> void:
	var pts := PackedVector2Array()
	for i in WAY.size() - 1:
		var P0 := _wp(i - 1)
		var P1 := _wp(i)
		var P2 := _wp(i + 1)
		var P3 := _wp(i + 2)
		for k in 40:
			var u := k / 40.0
			pts.append(0.5 * (2.0 * P1 + (P2 - P0) * u + (2.0 * P0 - 5.0 * P1 + 4.0 * P2 - P3) * u * u + (3.0 * P1 - P0 - 3.0 * P2 + P3) * u * u * u))
	path = PackedVector2Array([pts[0]])
	var acc := 0.0
	for i in range(1, pts.size()):
		var d := pts[i - 1].distance_to(pts[i])
		var q := DS - acc
		while q <= d:
			path.append(pts[i - 1].lerp(pts[i], q / d))
			q += DS
		acc = d - (q - DS)
	plen = (path.size() - 1) * DS
	for i in path.size():
		tang.append((path[mini(i + 3, path.size() - 1)] - path[maxi(i - 3, 0)]).normalized())


static func _wp(i: int) -> Vector2:
	var q: Array = WAY[clampi(i, 0, WAY.size() - 1)]
	return Vector2(q[0], q[1])


func _tan(q: float) -> Vector2:
	var i := clampf(q / DS, 0.0, tang.size() - 1.001)
	return tang[int(i)].lerp(tang[int(i) + 1], i - int(i)).normalized()


## Nível médio da água: desce em degraus.
static func _lvl(q: float) -> float:
	var y := 6.0 - q * 0.0225
	for v: Array in WAVES:
		y -= 0.10 * smoothstep(float(v[0]) - 4.0, float(v[0]), q)
	return y


## Ondas paradas depois de cada degrau e o travesseiro de água na frente das pedras.
func _wav(q: float, lx: float) -> float:
	var y := 0.0
	for v: Array in WAVES:
		var d := q - float(v[0])
		if d > -2.0 and d < float(v[1]) + 4.0:
			var e := smoothstep(-2.0, 0.5, d) * (1.0 - smoothstep(float(v[1]) * 0.4, float(v[1]) + 4.0, d))
			y += float(v[2]) * e * cos(d * 2.15 + 0.25 * lx) * (1.0 - 0.45 * absf(lx) / W)
	for r: Array in ROCKS:
		var ds := q - (float(r[0]) - float(r[2]) * 1.1)
		var dx := lx - float(r[1])
		y += 0.22 * exp(-(ds * ds * 1.6 + dx * dx * 1.1) / float(r[2]))
		var dd := q - (float(r[0]) + float(r[2]) * 1.3)
		y -= 0.16 * exp(-(dd * dd * 0.9 + dx * dx * 1.2) / float(r[2]))
	return y


func _at(q: float, lx: float, y := 0.0) -> Vector3:
	var i := clampf(q / DS, 0.0, path.size() - 1.001)
	var p := path[int(i)].lerp(path[int(i) + 1], i - int(i))
	var t_ := _tan(q)
	return Vector3(p.x + t_.y * lx, _lvl(q) + y, p.y - t_.x * lx)


## Corrente em (s, x): (rio abaixo, para a esquerda).
func _flow(q: float, lx: float) -> Vector2:
	var u := 2.7 * (1.0 - 0.62 * pow(absf(lx) / W, 2.4))
	for v: Array in WAVES:
		u += 0.5 * exp(-pow((q - float(v[0])) / 4.0, 2.0)) * (1.0 - 0.6 * absf(lx) / W)
	var c := Vector2(u, 0.0)
	for r: Array in ROCKS:
		var rr: float = r[2]
		var big := rr > 1.0
		var L := rr * (3.6 if big else 2.4)
		var ds := (q - float(r[0]) - L * 0.62) / L
		var dx := (lx - float(r[1])) / (rr * (1.75 if big else 1.15))
		var e := exp(-(ds * ds * 1.7 + dx * dx) * 1.1)
		c = c.lerp(Vector2(-0.75 if big else 0.2, 0.0), clampf(e * 1.25, 0.0, 1.0))
		# desvia na frente da pedra
		var df := q - float(r[0]) + rr
		if df > -3.0 and df < 0.5 and absf(dx) < 1.6:
			c.y += signf(lx - float(r[1]) + 0.01) * 0.9 * (1.0 - absf(dx) / 1.6)
	return c


func _ribbon(xs: Array, f: Callable, mat: Material, water := false, step_ := DS) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := int(plen / step_)
	var m := xs.size()
	for i in n + 1:
		var q := i * step_
		for lx: float in xs:
			if water:
				var u := _flow(q, lx).x
				var fo := 0.0
				var ag := 0.25
				for v: Array in WAVES:
					var d := q - float(v[0])
					if d > -1.5 and d < float(v[1]):
						fo = maxf(fo, (1.0 - smoothstep(0.0, float(v[1]), d)) * (0.55 + 0.45 * cos(d * 2.15 + 0.25 * lx + 0.7)))
						ag = maxf(ag, 1.0 - d / float(v[1]))
				for r: Array in ROCKS:
					var dd := Vector2(q - float(r[0]), lx - float(r[1])).length() / float(r[2])
					fo = maxf(fo, 1.15 - absf(dd - 1.05) * 1.3)
					if q > float(r[0]):
						fo = maxf(fo, 0.75 * exp(-pow((absf(lx - float(r[1])) - float(r[2])) * 2.2, 2.0)) * (1.0 - smoothstep(0.0, 6.0, q - float(r[0]))))
				fo = maxf(fo, smoothstep(W - 0.8, W, absf(lx)) * 0.65)
				st.set_color(Color(clampf(fo, 0, 1), clampf(0.5 + u / 9.0, 0, 1), clampf(ag, 0, 1)))
				st.set_uv(Vector2(lx, q))
			st.add_vertex(f.call(q, lx))
	for i in n:
		for k in m - 1:
			var o := i * m + k
			for e: int in [o, o + 1, o + m + 1, o, o + m + 1, o + m]:
				st.add_index(e)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	if water:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _bank(q: float, lx: float) -> Vector3:
	var ax := absf(lx)
	var y := -1.2
	if ax > W + 0.05:
		y = 0.75
	if ax > 9.0:
		y = 0.80
	if ax > 13.0:
		y = 0.80 + (ax - 13.0) * 0.42
	if ax > 24.0:
		y = 5.4
	if ax > 38.0:
		y = -6.0
	return _at(q, lx, y)


func _channel() -> void:
	Stage.sky(self, str(ev["p"].get("hora", "dia")), 40.0)
	Stage.ground(self, "grama", Vector2(620, 620), Vector3(0, -1.0, 130))
	var xs: Array = []
	for i in 29:
		xs.append(-W + W * 2.0 * i / 28.0)
	var wm := ShaderMaterial.new()
	wm.shader = load("res://assets/shaders/rapids.gdshader")
	_ribbon(xs, func(q: float, lx: float) -> Vector3: return _at(q, lx, _wav(q, lx)), wm, true)
	var con := Stage.floor_mat("concreto", {"col": Color("#c3c0b8"), "col2": Color("#aeaba2")})
	_ribbon([-9.0, -W - 0.9, -W + 0.15], _bank, con)
	_ribbon([W - 0.15, W + 0.9, 9.0], _bank, con)
	var gr := Stage.floor_mat("grama")
	_ribbon([-60.0, -38.0, -24.0, -13.0, -9.0], _bank, gr, false, 2.0)
	_ribbon([9.0, 13.0, 24.0, 38.0, 60.0], _bank, gr, false, 2.0)
	# pedras
	var b := Build.new()
	for r: Array in ROCKS:
		var rr: float = r[2]
		var p := _at(r[0], r[1])
		b.color(Color("#7d776c"), 0.55)
		b.ball(p + Vector3(0, -0.10, 0), rr, 9, Vector3(1.0, 0.62, 1.1))
		b.color(Color("#8d867a"), 0.8)
		b.ball(p + Vector3(rr * 0.25, 0.10 * rr, rr * 0.18), rr * 0.72, 7, Vector3(1.0, 0.72, 0.9))
	for i in 150:
		var q := rng.randf_range(2, plen - 2)
		var sg := -1.0 if rng.randf() < 0.5 else 1.0
		var p := _at(q, sg * rng.randf_range(W - 0.1, W + 0.9), 0.0)
		b.color(Color("#8d867a").darkened(rng.randf() * 0.25), 0.9)
		b.ball(p, rng.randf_range(0.25, 0.65), 7, Vector3(1.1, 0.8, 1.0))
	# rampa de largada
	var g := _at(0.2, 0.0, 0.5)
	b.color(Color("#1c2850"), 0.5)
	var bs := Basis(Vector3.UP, atan2(_tan(1.0).x, _tan(1.0).y))
	b.at(Transform3D(bs, g))
	b.box(Vector3(0, 0.05, -2.2), Vector3(11, 0.25, 3.0))
	for sg: float in [-1.0, 1.0]:
		b.box(Vector3(sg * 5.4, 2.2, -1.0), Vector3(0.4, 4.4, 0.4))
	b.box(Vector3(0, 4.3, -1.0), Vector3(11.2, 0.9, 0.5))
	b.at(Transform3D.IDENTITY)
	add_child(b.node())
	Stage.label(self, "JOGOS MUNDIAIS 2028", g + bs * Vector3(0, 4.3, -1.28), 0.62, Color.WHITE, Vector3(0, rad_to_deg(atan2(_tan(1.0).x, _tan(1.0).y)) + 180.0, 0))
	# chegada
	var fb := Build.new()
	var e := _at(FIN, 0.0)
	var fs := Basis(Vector3.UP, atan2(_tan(FIN).x, _tan(FIN).y))
	fb.at(Transform3D(fs, e))
	for sg: float in [-1.0, 1.0]:
		fb.color(Color("#1c2850"), 0.5)
		fb.box(Vector3(sg * 7.6, 3.0, 0), Vector3(0.5, 6.0, 0.5))
	fb.box(Vector3(0, 5.6, 0), Vector3(15.6, 1.1, 0.6))
	add_child(fb.node())
	Stage.label(self, "CHEGADA", e + Vector3(0, 5.6, 0) - fs * Vector3(0, 0, 0.32), 0.8, Color.WHITE, Vector3(0, rad_to_deg(atan2(_tan(FIN).x, _tan(FIN).y)) + 180.0, 0))
	# público nos barrancos
	var seats: Array = []
	for sg: float in [-1.0, 1.0]:
		for r in 7:
			var q := 6.0
			while q < plen - 6.0:
				if rng.randf() < 0.80 - 0.05 * r:
					var ax := 14.2 + r * 1.35
					var p := _at(q + rng.randf_range(-0.2, 0.2), sg * ax, 0.80 + (ax - 13.0) * 0.42 - 0.03)
					var t_ := _tan(q)
					var inw := Vector2(t_.y, -t_.x) * -sg
					seats.append(Transform3D(Basis(Vector3.UP, atan2(inw.x, inw.y)), p))
				q += 0.92
	Stage.crowd(self, seats, 1.0, 5, true)
	for sg: float in [-1.0, 1.0]:
		for i in 8:
			var q0 := 14.0 + i * 26.0
			Stage.boards(self, _at(q0 + (0.0 if sg > 0 else 20.0), sg * 11.6, 0.78), _at(q0 + (20.0 if sg > 0 else 0.0), sg * 11.6, 0.78), 0.75, i % 4)
	var tr: Array = []
	for i in 130:
		var q := rng.randf_range(0, plen)
		var sg := -1.0 if i % 2 else 1.0
		var ax := rng.randf_range(25.0, 36.0)
		tr.append(_at(q, sg * ax, 5.3))
	Stage.trees(self, tr, "arvore", 3)
	Stage.skyline(self, Vector3(-40, 0, 470), 460, 44, 6, 80.0)
	Stage.hills(self, 560.0, 100.0, Color("#6f7a48"), 5)


func _gates() -> void:
	var lines_ := Build.new()
	lines_.color(Color("#d8dbe0"), 0.5)
	for i in GATES.size():
		var G: Array = GATES[i]
		var up: bool = G[2] == "u"
		var gs: float = G[0]
		var c := Color("#e2302a") if up else Color("#12a050")
		var nodes: Array = []
		for sg: float in [-1.0, 1.0]:
			var b := Build.new()
			var n := 8
			for k in n:
				b.color(c if k % 2 == 0 else Color.WHITE, 0.45)
				b.cyl(Vector3(0, -2.0 + k * 0.25, 0), Vector3(0, -2.0 + (k + 1) * 0.25, 0), 0.028, 8)
			b.color(Color("#d8dbe0"), 0.5)
			b.cyl(Vector3(0, 0, 0), Vector3(0, 1.9, 0), 0.006, 4)
			var no := b.node()
			add_child(no)
			no.position = _at(gs, float(G[1]) + sg * GAP, 2.22)
			nodes.append(no)
		var y := 4.1
		lines_.cyl(_at(gs, -9.4, y), _at(gs, 9.4, y), 0.015, 5)
		for sg: float in [-1.0, 1.0]:
			lines_.cyl(_at(gs, sg * 9.4, 0.6), _at(gs, sg * 9.4, y + 0.1), 0.07, 8)
		var t_ := _tan(gs)
		var lb := Stage.label(self, str(i + 1), _at(gs, G[1], 2.75), 0.62, Color.WHITE, Vector3(0, rad_to_deg(atan2(t_.x, t_.y)) + (180.0 if not up else 0.0), 0))
		lb.outline_size = 34
		lb.outline_modulate = c
		lb.double_sided = true
		gates.append({"s": gs, "x": float(G[1]), "k": G[2], "n": nodes, "sw": [0.0, 0.0, 0.0, 0.0], "st": 0, "hit": false, "yaw": atan2(t_.x, t_.y), "lb": lb})
	add_child(lines_.node())


# ------------------------------------------------------------------ descida

func _play() -> void:
	hud.say("Canoagem slalom", "Verde a favor da água, vermelha contra", Hud.GOLD, 2.4)
	go = -3.0


func _tick(dt: float) -> void:
	bump_t = maxf(0.0, bump_t - dt)
	if go < 0.0:
		var g0 := go
		go += dt
		for q: float in [-2.0, -1.0]:
			if g0 < q and go >= q:
				Sfx.play("bipe", 0.7)
		if go >= 0.0:
			Sfx.play("bipe_fino", 0.9)
			vs = 1.5
	elif done < 0.0:
		clock += dt
		_drive(dt)
		_check()
		if s >= FIN:
			_end()
	else:
		done += dt
		_drift(dt)
	_swing(dt)
	_pose(dt)
	_camera(dt)
	_arrow()
	Sfx.loop("corredeira", 0.55)


func _drive(dt: float) -> void:
	var fw := 0.0
	if Ctl.held("a") or Ctl.dir.y > 0.4:
		fw = 1.0
	elif Ctl.dir.y < -0.4:
		fw = -0.75
	var bst := false
	if Ctl.held("b") and burst > 0.02:
		bst = true
		fw = 1.55
		burst = maxf(0.0, burst - dt * 0.34)
	else:
		burst = minf(1.0, burst + dt * 0.055)
	var st := -Ctl.dir.x
	var U := _flow(s, x)
	var d := Vector2(cos(psi), sin(psi))
	var n := Vector2(-d.y, d.x)
	var rel := Vector2(vs, vx) - U
	var rf := rel.dot(d)
	var rl := rel.dot(n)
	# remada com pulso
	var hz := (1.25 if not bst else 1.6) if fw != 0.0 else (1.0 if absf(st) > 0.2 else 0.25)
	ph = fposmod(ph + dt * hz * 0.72 * (1.0 if fw >= 0.0 else -1.0), 1.0)
	var pulse := 0.72 + 0.28 * cos(ph * TAU * 2.0)
	var acc := fw * 5.6 * pulse - rf * absf(rf) * 0.42 - rf * 0.25
	rf += acc * dt
	rl *= exp(-dt * 2.6)
	rel = d * rf + n * rl
	var v := U + rel
	vs = v.x
	vx = v.y
	# giro: remada de varredura, mais o giro que a água dá quando pega proa e popa em correntes diferentes
	var tq := (_flow(s + d.x * 1.3, x + d.y * 1.3) - _flow(s - d.x * 1.3, x - d.y * 1.3)).dot(n) * 0.30
	var goal := st * (2.35 - 0.35 * clampf(rf / 3.0, 0, 1)) + tq * byd(0.5, 0.9, 1.1)
	w = lerpf(w, goal, 1.0 - exp(-dt * 5.0))
	psi = wrapf(psi + w * dt, -PI, PI)
	s += vs * dt
	x += vx * dt
	# margens e pedras
	if absf(x) > W - 0.55:
		x = signf(x) * (W - 0.55)
		if absf(vx) > 0.8:
			_bump(0.75)
		vx = -vx * 0.3
	s = maxf(s, 0.5)
	for r: Array in ROCKS:
		var q := Vector2(s - float(r[0]), x - float(r[1]))
		var lim := float(r[2]) + 0.42
		for e: float in [-1.1, 0.0, 1.1]:
			var c := q + d * e
			if c.length() < lim:
				var nn := c.normalized()
				var push := lim - c.length()
				s += nn.x * push
				x += nn.y * push
				var into := Vector2(vs, vx).dot(nn)
				if into < 0.0:
					if into < -0.9:
						_bump(0.55)
					vs -= nn.x * into * 1.25
					vx -= nn.y * into * 1.25
					w += e * nn.dot(n) * 1.2
				q = Vector2(s - float(r[0]), x - float(r[1]))
	if fw > 0.0 and int(t * 5.0) != int((t - dt) * 5.0) and rf > 1.6:
		Fx.at(foam, _at(s + d.x * 1.5, x + d.y * 1.5, _wav(s, x) + 0.1), Vector3.UP)
	if fw != 0.0 and fposmod(ph * 2.0, 1.0) < dt * hz * 1.5:
		Sfx.play("remada", 0.30, 1.2)


func _bump(k: float) -> void:
	if bump_t > 0.0:
		return
	bump_t = 0.5
	vs *= k
	vx *= k
	cam.shake = 0.35
	Sfx.play("queda", 0.5, 1.2)
	Ctl.rumble(0.6, 0.5, 0.18)
	Fx.at(spray, _at(s, x, 0.4), Vector3.UP)
	hud.pop("BATEU", Hud.CORAL, Vector2(hud.W * 0.5, hud.H * 0.38))


func _check() -> void:
	# toque nas balizas: qualquer porta perto
	var d := Vector2(cos(psi), sin(psi))
	for i in gates.size():
		var g: Dictionary = gates[i]
		if absf(float(g["s"]) - s) > 3.0:
			continue
		for k in 2:
			var px := float(g["x"]) + (-GAP if k == 0 else GAP)
			var c := Vector2(float(g["s"]) - s, px - x)
			var al := clampf(c.dot(d), -0.4, 0.5)
			if (c - d * al).length() < 0.22:
				var sw: Array = g["sw"]
				if absf(float(sw[k * 2 + 1])) < 0.6:
					sw[k * 2 + 1] = 3.2 * (1.0 if vs > 0.0 else -1.0)
				if not bool(g["hit"]) and (i == nextg or i == nextg - 1):
					g["hit"] = true
					pens += 2
					hud.pop("TOCOU  +2 s", Hud.CORAL, Vector2(hud.W * 0.5, hud.H * 0.34))
					Sfx.play("barra", 0.5, 1.4)
					Ctl.rumble(0.3, 0.2, 0.1)
					note("toque na porta %d" % (i + 1))
	if nextg < gates.size():
		var g: Dictionary = gates[nextg]
		var gs: float = g["s"]
		var up: bool = g["k"] == "u"
		var crossed := (last_s < gs and s >= gs) if not up else (last_s > gs and s <= gs)
		if crossed and absf(x - float(g["x"])) < GAP:
			g["st"] = 1
			(g["lb"] as Label3D).modulate = Color(1, 1, 1, 0.25)
			nextg += 1
			note("porta %d %s t=%.1f" % [nextg, g["k"], clock])
			Sfx.play("ok", 0.45)
			if not bool(g["hit"]):
				hud.pop("LIMPA" if not up else "SUBIU LIMPA", Hud.TEAL, Vector2(hud.W * 0.5, hud.H * 0.34), 0.8 if not up else 1.0)
				cheer(0.35 if not up else 0.6)
		elif s > gs + (5.0 if not up else 11.0):
			g["st"] = -1
			nextg += 1
			pens += 50
			hud.say("Perdeu a porta %d" % nextg, "50 segundos de penalidade", Hud.CORAL, 1.6)
			Sfx.aww(0.8)
			note("perdeu porta %d x=%.1f" % [nextg, x])
	last_s = s


func _end() -> void:
	for k in range(nextg, gates.size()):
		pens += 50
	done = 0.0
	Sfx.play("buzina", 0.6)
	var tot := clock + pens
	hud.say(Sport.fmt_time(tot), "Sem penalidade" if pens == 0 else "%s + %d de penalidade" % [Sport.fmt_time(clock), pens], Hud.TEAL if pens == 0 else Hud.GOLD, 2.8)
	cheer(1.0 if pens == 0 else 0.6)
	after(3.0, func() -> void: finish(_table(), 2.0))


func _drift(dt: float) -> void:
	vs = lerpf(vs, 1.6, 1.0 - exp(-dt * 0.8))
	vx = lerpf(vx, 0.0, 1.0 - exp(-dt * 2.0))
	s = minf(s + vs * dt, plen - 6.0)
	x = lerpf(x, 0.0, dt * 0.4)
	psi = lerp_angle(psi, 0.25, 1.0 - exp(-dt * 1.5))
	ph = lerpf(ph, 0.0, 1.0 - exp(-dt * 3.0))


func _swing(dt: float) -> void:
	for g: Dictionary in gates:
		if absf(float(g["s"]) - s) > 40.0:
			continue
		var sw: Array = g["sw"]
		for k in 2:
			sw[k * 2 + 1] = (float(sw[k * 2 + 1]) - float(sw[k * 2]) * 9.0 * dt) * exp(-dt * 0.8)
			sw[k * 2] = float(sw[k * 2]) + float(sw[k * 2 + 1]) * dt
			var wind := 0.02 * sin(t * 1.3 + float(g["s"]) + k)
			(g["n"][k] as Node3D).basis = Basis(Vector3.UP, float(g["yaw"])) * Basis(Vector3.RIGHT, -float(sw[k * 2]) * 0.6 + wind)


func _pose(dt: float) -> void:
	var t_ := _tan(s)
	var yaw := atan2(t_.x, t_.y) + psi
	var d := Vector2(cos(psi), sin(psi))
	var n := Vector2(-d.y, d.x)
	var y := (_wav(s, x) + _wav(s + d.x, x + d.y) + _wav(s - d.x, x - d.y)) / 3.0
	var sl := (_wav(s + d.x * 1.3, x + d.y * 1.3) + _lvl(s + d.x * 1.3) - _wav(s - d.x * 1.3, x - d.y * 1.3) - _lvl(s - d.x * 1.3)) / 2.6
	var U := _flow(s, x)
	var rl := (Vector2(vs, vx) - U).dot(n)
	pit = lerpf(pit, atan(sl), 1.0 - exp(-dt * 9.0)) if dt > 0.0 else atan(sl)
	lean = lerpf(lean, clampf(-w * 0.13 + rl * 0.10, -0.5, 0.5), 1.0 - exp(-dt * 6.0)) if dt > 0.0 else 0.0
	var bob := 0.03 * sin(t * 3.1) + 0.02 * sin(t * 5.3 + 1.0)
	# giro com a popa afundada nas portas contra a corrente
	var stern := clampf(absf(w) - 1.7, 0.0, 0.8) * 0.16
	boat.transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -pit - stern) * Basis(Vector3.BACK, lean), _at(s, x, y + bob - 0.09))
	a.global_transform = boat.global_transform
	var act := 1.0 if go >= 0.0 and done < 0.0 else 0.35
	var rig := Moves.caiaque(a, ph, act)
	rig["rot"] = Vector3(10 + rad_to_deg(pit) * 0.6, 0, 0)
	rig["spine"] = (rig["spine"] as Vector3) + Vector3(4, 0, -rad_to_deg(lean) * 0.7)
	if done > 0.6 and pens < 50:
		# comemora com o remo no alto
		var u := smoothstep(0.6, 1.2, done)
		rig["pad_c"] = (rig["pad_c"] as Vector3).lerp(Vector3(0, 1.45, 0.15), u)
		rig["pad_x"] = (rig["pad_x"] as Vector3).lerp(Vector3(1, 0, 0), u).normalized()
		rig["hl"] = (rig["pad_c"] as Vector3) + (rig["pad_x"] as Vector3) * 0.36
		rig["hr"] = (rig["pad_c"] as Vector3) - (rig["pad_x"] as Vector3) * 0.36
	a.set_rig(rig, 0.05 if dt > 0.0 else 0.0)
	var ax: Vector3 = rig["pad_x"]
	var zz := ax.cross(Vector3.UP).normalized()
	pad.global_transform = boat.global_transform * Transform3D(Basis(ax, zz.cross(ax), zz), rig["pad_c"])


func _camera(_dt: float) -> void:
	if done > 0.5:
		cam.to(_at(minf(s + 6.0, plen - 1.0), x + 3.2, 1.9), _at(s, x, 0.8), 40, 2.5)
		return
	# atrás do barco, puxada para o sentido do rio
	var look := lerpf(0.0, psi, 0.45) if absf(psi) < 1.9 else psi * 0.45
	var bk := Vector2(-cos(look), -sin(look)) * 6.4
	var p := _at(clampf(s + bk.x, 0.0, plen), clampf(x + bk.y, -8.0, 8.0), 3.5)
	if s + bk.x < 0.0:
		var t_ := _tan(0.0)
		p -= Vector3(t_.x, 0, t_.y) * -(s + bk.x)
	var q := _at(s + cos(look) * 4.6, x + sin(look) * 3.6, 0.5)
	cam.to(p, q, 54, 5.5)


func _intro_cam(u: float) -> void:
	_pose(0.0)
	cam.to(_at(lerpf(74, 9, u), lerpf(9, 3.5, u), lerpf(9.0, 2.0, u)), _at(lerpf(50, 1.5, u), 0.0, 0.7), 50, 3.0)


## Seta na água apontando para a próxima porta.
func _arrow() -> void:
	aim.clear_surfaces()
	if nextg >= gates.size() or done >= 0.0 or go < -2.9:
		return
	var g: Dictionary = gates[nextg]
	var up: bool = g["k"] == "u"
	var c := Color("#ff5a4e") if up else Color("#2ce08a")
	aim.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var dirn := -1.0 if up else 1.0
	for k in 3:
		var q := float(g["s"]) - dirn * (0.7 + k * 0.85) + dirn * fposmod(t * 0.9, 0.85)
		var al := 0.85 - k * 0.25
		for sg: float in [-1.0, 1.0]:
			var P := [Vector2(q + dirn * 0.35, 0), Vector2(q + dirn * 0.10, 0), Vector2(q - dirn * 0.25, 0.42 * sg), Vector2(q, 0.42 * sg)]
			for i: int in [0, 1, 2, 0, 2, 3]:
				var v: Vector2 = P[i]
				aim.surface_set_color(Color(c, al))
				aim.surface_add_vertex(_at(v.x, float(g["x"]) + v.y, _wav(v.x, float(g["x"])) + 0.24))
	aim.surface_end()


# ------------------------------------------------------------------ tela, resultado e robô

func _table() -> Array:
	var rows: Array = []
	for i in people.size():
		var r: Dictionary = rivals[i]
		var val: float = float(r["t"]) + int(r["p"]) if i != me else clock + pens
		var q: int = int(r["p"]) if i != me else pens
		rows.append({"p": people[i], "valor": snappedf(val, 0.01), "txt": Sport.fmt_time(val) + ("" if q == 0 else " (+%d)" % q)})
	return rank(rows, true)


func _hud(h: Hud) -> void:
	if phase == "intro":
		return
	h.clock(Sport.fmt_time(clock, 1), "+%d s" % pens if pens > 0 else "Sem penalidade")
	h.name_card(P(), "", str(ev["prova"]), 48.0, 60.0)
	if go < 0.0:
		h.text(Vector2(h.W * 0.5, h.H * 0.40), str(int(ceilf(-go))), 120, Hud.WHITE, "destaque", 0, 10)
	if done >= 0.0:
		if done > 1.4:
			h.board(str(ev["prova"]), _table(), 48.0, 150.0)
		return
	if nextg < gates.size():
		var g: Dictionary = gates[nextg]
		var up: bool = g["k"] == "u"
		h.slab(Rect2(h.W * 0.5 - 190, 40, 380, 54), Color("#c4282a") if up else Color("#0f8a48"), 14)
		h.text(Vector2(h.W * 0.5, 67), "Porta %d  ·  %s" % [nextg + 1, "suba contra a água" if up else "a favor da água"], 27, Hud.WHITE, "texto_forte")
		# tirinha das portas
		for i in gates.size():
			var q: Dictionary = gates[i]
			var c := Color("#e2302a") if q["k"] == "u" else Color("#12a050")
			if int(q["st"]) == -1:
				c = Color(0.3, 0.3, 0.35)
			var p := Vector2(h.W * 0.5 - (gates.size() - 1) * 10.5 + i * 21.0, 112)
			h.draw_circle(p, 8 if i != nextg else 10, Color(c, 1.0 if int(q["st"]) == 0 else 0.45), true, -1, true)
			if bool(q["hit"]):
				h.draw_arc(p, 9, 0, TAU, 18, Hud.GOLD, 2.5, true)
	h.bar(Rect2(h.W * 0.5 - 130, h.H - 112, 260, 14), burst, Hud.GOLD, Vector2(-1, -1), Vector2(-1, -1), "Arrancada")
	h.hint("{left}{right} gira  ·  {a} rema  ·  {down} segura  ·  {b} arrancada", h.H - 50, 24)


func _bot(_dt: float) -> void:
	Ctl.bot_btn["a"] = false
	Ctl.bot_btn["b"] = false
	Ctl.bot_dir = Vector2.ZERO
	if go < 0.0 or done >= 0.0:
		return
	var tgt := Vector2(FIN + 5.0, 0.0)
	var k := nextg
	# perdeu a porta verde: já pensa na seguinte
	if k < gates.size() and gates[k]["k"] == "d" and s > float(gates[k]["s"]) + 0.2:
		k += 1
	var up := false
	if k < gates.size():
		var g: Dictionary = gates[k]
		var gs: float = g["s"]
		var gx: float = g["x"]
		tgt = Vector2(gs, gx)
		if g["k"] == "u":
			var sg := signf(gx)
			if bot_up != k:
				if s < gs + 1.9:
					tgt = Vector2(gs + 2.6, gx - sg * (2.3 if s < gs + 0.4 else 0.6))
				else:
					bot_up = k
			if bot_up == k:
				up = true
				tgt = Vector2(gs - 1.4, gx)
				if s > gs + 5.0:
					tgt = Vector2(gs + 1.0, gx + sg * 0.4)
	var to := tgt - Vector2(s, x)
	var U := _flow(s, x)
	var dirv := Vector2.ZERO
	if up:
		dirv = to.normalized() * 3.0 - U
	else:
		# velocidade de lado que faz chegar alinhado, um pouco antes da porta
		var tm := maxf(to.x - 1.6, 0.6) / maxf(vs, 2.0)
		var dy := to.y - vx * 0.40
		var lat := clampf(dy / tm, -absf(dy) * 1.5, absf(dy) * 1.5)
		lat = clampf(lat, -2.6, 2.6)
		dirv = Vector2(clampf(4.9 - absf(lat) * 1.1, 1.8, 5.2), lat) - U
	# foge das pedras
	for r: Array in ROCKS:
		var q := Vector2(s - float(r[0]), x - float(r[1]))
		if q.length() < float(r[2]) + 2.6 and q.x < 0.5:
			dirv.y += signf(q.y + 0.001) * 2.2 * (1.0 - q.length() / (float(r[2]) + 2.6)) * 1.6
	var want := dirv.angle()
	if not up:
		var lim := lerpf(0.35, 1.25, clampf((to.x - 0.8) / 3.0, 0, 1))
		want = clampf(want, -lim, lim)
	var e := angle_difference(psi, want)
	if OS.has_environment("RASTRO2") and fposmod(clock, 0.2) < 0.017:
		print("%.1f s=%.1f x=%.2f v=%.1f,%.1f psi=%.0f want=%.0f alvo=%.1f,%.1f" % [clock, s, x, vs, vx, rad_to_deg(psi), rad_to_deg(want), tgt.x, tgt.y])
	Ctl.bot_dir.x = -clampf(e * 2.4 - w * 0.25, -1, 1)
	if absf(e) < 0.75:
		Ctl.bot_btn["a"] = true
		if up and burst > 0.3 or k >= gates.size():
			Ctl.bot_btn["b"] = true
	elif absf(e) > 1.4:
		Ctl.bot_dir.y = -1.0 if not up and to.x < 3.0 else 0.0
