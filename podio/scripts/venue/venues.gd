class_name Venues
extends RefCounted
## Locais de competição completos.

const TL := 42.195                 # metade da reta da pista
const TR := 36.5                   # raio da raia 1
const LANE := 1.22


## Contorno de oval: retas de 2*L em X e curvas de raio R.
static func oval(L: float, R: float, segs := 28) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in segs + 1:
		var t := -PI / 2 + PI * i / segs
		p.append(Vector2(L + cos(t) * R, sin(t) * R))
	for i in segs + 1:
		var t := PI / 2 + PI * i / segs
		p.append(Vector2(-L + cos(t) * R, sin(t) * R))
	return p


## Ponto da pista a s metros da chegada, correndo na raia (0 a 7). Devolve posição e direção.
static func track(s: float, lane: float, off := 0.0) -> Transform3D:
	var r := TR + (lane + 0.5) * LANE + off
	return oval_point(s, TL, r)


static func oval_point(s: float, L: float, r: float) -> Transform3D:
	var c := PI * r
	var total := 2.0 * c + 4.0 * L
	s = fposmod(s, total)
	var p: Vector3
	var yaw: float
	if s < c:
		var a := PI / 2 - s / r
		p = Vector3(L + cos(a) * r, 0, sin(a) * r)
		yaw = PI / 2 + s / r
	elif s < c + 2 * L:
		p = Vector3(L - (s - c), 0, -r)
		yaw = PI * 1.5
	elif s < 2 * c + 2 * L:
		var a := -PI / 2 - (s - c - 2 * L) / r
		p = Vector3(-L + cos(a) * r, 0, sin(a) * r)
		yaw = PI * 1.5 + (s - c - 2 * L) / r
	else:
		p = Vector3(-L + (s - 2 * c - 2 * L), 0, r)
		yaw = PI / 2
	return Transform3D(Basis(Vector3.UP, yaw), p)


static func track_length(lane: float) -> float:
	return TAU * (TR + (lane + 0.5) * LANE) + 4.0 * TL


## Estádio de atletismo. field: "" ou as marcas da prova de campo.
static func athletics(w: Node3D, sky := "dia") -> Dictionary:
	var r := Stage.sky(w, sky, 40.0)
	Stage.ground(w, "mato", Vector2(1200, 1200), Vector3(0, -0.06, 0))
	Stage.patch(w, "liso", oval(TL + 8, 56.0), -0.02, {"col": Color("#2a3a6e"), "col2": Color("#2a3a6e")})
	Stage.patch(w, "tartan", oval(TL, TR + 8 * LANE + 0.3), 0.0)
	Stage.patch(w, "tartan", PackedVector2Array([Vector2(-76, TR - 0.05), Vector2(-TL + 0.5, TR - 0.05), Vector2(-TL + 0.5, TR + 8 * LANE + 0.3), Vector2(-76, TR + 8 * LANE + 0.3)]), 0.002)
	Stage.patch(w, "grama", oval(TL, TR - 0.4), 0.01)
	var it: Array = []
	for i in 9:
		var rr := TR + i * LANE
		it.append(["l", -74.0, rr, TL + 14.0, rr])
		it.append(["l", -TL, -rr, TL, -rr])
		it.append(["c", -TL, 0.0, rr, 90.0, 270.0])
		it.append(["c", TL, 0.0, rr, -90.0, 90.0])
	Stage.lines(w, it, 0.05)
	Stage.lines(w, [["l", TL, TR, TL, TR + 8 * LANE]], 0.09, Color.WHITE, 0.006)
	for i in 8:
		var n := Stage.label(w, str(i + 1), Vector3(TL - 1.2, 0.01, TR + (i + 0.5) * LANE), 0.8, Color.WHITE, Vector3(-90, 90, 0), "numero")
		n.shaded = true
	Stage.bowl(w, TL + 8, 57.0, 22, {"base": 1.6})
	Stage.boards(w, Vector3(TL + 8, 0, -56.6), Vector3(-TL - 8, 0, -56.6), 1.1, 0)
	Stage.boards(w, Vector3(-TL - 8, 0, 56.6), Vector3(TL + 8, 0, 56.6), 1.1, 2)
	Stage.hills(w)
	Stage.skyline(w, Vector3(60, 0, -360), 520)
	_scoreboard(w, Vector3(-TL - 58, 22, 0), 90.0)
	return r


static func _scoreboard(w: Node3D, p: Vector3, yaw: float) -> void:
	var b := Build.new()
	b.color(Stage.NAVY, 0.6)
	b.box(Vector3.ZERO, Vector3(24, 9, 0.8))
	b.color(Stage.CORAL, 0.6)
	b.box(Vector3(0, 4.9, 0), Vector3(24, 0.8, 0.9))
	var n := b.node()
	n.position = p
	n.rotation_degrees.y = yaw
	w.add_child(n)
	Stage.label(n, "MUNDIAIS 2028", Vector3(0, 1.4, 0.45), 2.9, Color.WHITE)
	Stage.label(n, "LOS ANGELES", Vector3(0, -1.9, 0.45), 1.9, Stage.GOLD)


## Parque aquático: piscina de comprimento L (eixo X) e largura W, borda em y = 0.
## Devolve o material da água. Superfície em y = -0.12.
static func pool(w: Node3D, L: float, W: float, depth := 2.4, o: Dictionary = {}) -> AguaPiscina:
	var ceu := Stage.sky(w, "interno", 30.0)
	var b := Build.new()
	var tile := Color("#8fa3b0")
	var hx := L * 0.5
	var hz := W * 0.5
	var ox := float(o.get("deck_x", 9.0))
	var oz := float(o.get("deck_z", 8.0))
	b.color(tile, 0.35)
	for r: Array in [[-hx - ox, -hz - oz, hx + ox, -hz], [-hx - ox, hz, hx + ox, hz + oz], [-hx - ox, -hz, -hx, hz], [hx, -hz, hx + ox, hz]]:
		b.quad(Vector3(r[0], 0, r[1]), Vector3(r[2], 0, r[1]), Vector3(r[2], 0, r[3]), Vector3(r[0], 0, r[3]))
	b.color(Color("#3aa7d8"), 0.4)
	for r: Array in [[Vector3(-hx, 0, -hz), Vector3(hx, 0, -hz)], [Vector3(hx, 0, -hz), Vector3(hx, 0, hz)], [Vector3(hx, 0, hz), Vector3(-hx, 0, hz)], [Vector3(-hx, 0, hz), Vector3(-hx, 0, -hz)]]:
		var a: Vector3 = r[0]
		var c: Vector3 = r[1]
		b.quad(a, c, c + Vector3.DOWN * depth, a + Vector3.DOWN * depth)
	b.color(Color("#48b4e0"), 0.4)
	b.quad(Vector3(-hx, -depth, -hz), Vector3(hx, -depth, -hz), Vector3(hx, -depth, hz), Vector3(-hx, -depth, hz))
	# borda colorida
	b.color(Stage.NAVY, 0.4)
	for r: Array in [[Vector3(-hx, 0.005, -hz - 0.15), Vector3(L + 0.6, 0.03, 0.3)], [Vector3(-hx, 0.005, hz + 0.15), Vector3(L + 0.6, 0.03, 0.3)]]:
		b.box(Vector3(0, 0.005, r[0].z), r[1])
	w.add_child(b.node())
	Stage.arena(w, hx + ox, hz + oz, int(o.get("rows", 13)), {"seat": Color("#1f6fc0"), "seat2": Color("#17c3b2"), "height": 20.0})
	var op := {"sol": ceu["sun"], "ceu": Color(0.55, 0.62, 0.70)}
	op.merge(o.get("agua", {}), true)
	return AguaPiscina.nova(w, Vector2(L, W), Vector3(0, -0.12, 0), op)


## Raia de remo e canoagem: água ao longo de X, com 8 raias de w metros, chegada em x = 0.
static func regatta(w: Node3D, L: float, lane: float, sky := "manha") -> ShaderMaterial:
	Stage.sky(w, sky, 150.0)
	var wm := Stage.water(w, Vector2(L + 700, 130), Vector3(-L * 0.5 + 60, 0, 0), {"deep": Color("#0d3f5c"), "shallow": Color("#2a7f94"), "clarity": 0.15, "wave_h": 0.03, "wave_s": 0.9}, 2.0)
	for sg: float in [-1.0, 1.0]:
		Stage.ground(w, "mato", Vector2(L + 900, 300), Vector3(-L * 0.5 + 60, 0.35, sg * 206))
		Stage.ground(w, "concreto", Vector2(L + 300, 5), Vector3(-L * 0.5 + 40, 0.4, sg * 58.5))
	Stage.ground(w, "mato", Vector2(400, 700), Vector3(490, 0.34, 0))
	var b := Build.new()
	b.color(Color("#8f8f88"), 0.95)
	for sg: float in [-1.0, 1.0]:
		b.box(Vector3(-L * 0.5 + 60, 0.1, sg * 56), Vector3(L + 700, 0.7, 0.5))
	b.box(Vector3(290, 0.1, 0), Vector3(0.6, 0.7, 130))
	# boias
	for k in 9:
		var z := (k - 4) * lane
		var x := 40.0
		while x > -L - 40:
			b.color(Color("#ff4a3e") if x > -L * 0.12 else (Color("#ffc83d") if k % 2 else Color("#f4f4f4")), 0.5)
			b.ball(Vector3(x, 0.05, z), 0.16, 7)
			x -= 10.0
	# torre e linha de chegada
	b.color(Stage.NAVY, 0.6)
	b.box(Vector3(0, 5.0, -61), Vector3(5, 10, 5))
	b.color(Stage.CORAL, 0.6)
	b.box(Vector3(0, 10.3, -61), Vector3(6, 0.7, 6))
	b.color(Color("#9ad4e8"), 0.15)
	b.box(Vector3(0, 7.6, -58.45), Vector3(4, 2.4, 0.15))
	w.add_child(b.node())
	Stage.stand(w, Vector3(-75, 0.4, -64), Vector3(-6, 0.4, -64), 14, {"base": 1.2, "inv": true})
	Stage.stand(w, Vector3(8, 0.4, -64), Vector3(60, 0.4, -64), 14, {"base": 1.2, "inv": true, "seed": 9})
	Stage.boards(w, Vector3(65, 0.45, -57.2), Vector3(-120, 0.45, -57.2), 1.1, 1)
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var t: Array = []
	for i in 260:
		var x := r.randf_range(-L - 250, 330)
		var sg := -1.0 if r.randf() < 0.62 else 1.0
		var z := sg * r.randf_range(68, 150)
		if sg < 0 and x > -90 and x < 75:
			z -= 28
		t.append(Vector3(x, 0.35, z))
	Stage.trees(w, t.slice(0, 150), "arvore", 3)
	Stage.trees(w, t.slice(150), "pinheiro", 4)
	Stage.hills(w, 520.0, 95.0, Color("#6f8f66"), 8)
	var cd := ["BRA", "USA", "JPN", "GBR", "GER", "FRA", "AUS", "ITA", "CAN", "CHN"]
	Stage.flags(w, Vector3(14, 0.4, -57.0), Vector3(4, 0, 0), cd, 8.0)
	return wm


## Estrada por uma Curve3D: asfalto, acostamento, terreno que acompanha a altura, árvores, casas,
## grades com público no fim. o: {w, cidade, inicio_publico, sd, margem}
static func road(w: Node3D, c: Curve3D, o: Dictionary = {}) -> void:
	var W := float(o.get("w", 9.0)) * 0.5
	var L := c.get_baked_length()
	var n := int(L / 3.0)
	var city := bool(o.get("cidade", false))
	var strips := [[-W, W, 0.0, 0.0, "asfalto"], [-W - 3.0, -W, 0.05, 0.05, "concreto" if city else "mato"], [W, W + 3.0, 0.05, 0.05, "concreto" if city else "mato"], [-55.0, -W - 3.0, -1.0, 0.05, "mato"], [W + 3.0, 55.0, 0.05, -1.0, "mato"]]
	var mar := bool(o.get("mar", false))
	var P: Array = []
	for i in n + 1:
		P.append(road_xf(c, L * i / n))
	for sp: Array in strips:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var x0 := float(sp[0])
		var x1 := float(sp[1])
		var kind := str(sp[4])
		if mar and x0 == W + 3.0:
			x1 = 26.0
			kind = "areia"
		for i in n:
			var A: Transform3D = P[i]
			var B: Transform3D = P[i + 1]
			var q: Array = []
			for e: Array in [[A, x0, sp[2]], [A, x1, sp[3]], [B, x1, sp[3]], [B, x0, sp[2]]]:
				var t: Transform3D = e[0]
				var p := t.origin - t.basis.x * float(e[1])
				p.y = t.origin.y + float(e[2]) if float(e[2]) > -0.5 else (-0.6 if mar else minf(t.origin.y - 0.5, t.origin.y * 0.25))
				q.append(p)
			var nr: Vector3 = ((q[1] - q[0]) as Vector3).cross(q[3] - q[0]).normalized()
			if nr.y < 0:
				nr = -nr
			for k: int in [0, 1, 2, 0, 2, 3]:
				st.set_normal(nr)
				st.add_vertex(q[k])
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		var m := Stage.floor_mat(kind)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		w.add_child(mi)
	var b := Build.new()
	b.color(Color("#f0f0ec"), 0.8)
	for i in n:
		var A: Transform3D = P[i]
		var B: Transform3D = P[i + 1]
		for x: float in [-W + 0.25, W - 0.25]:
			b.quad(A * Vector3(-x - 0.06, 0.02, 0), A * Vector3(-x + 0.06, 0.02, 0), B * Vector3(-x + 0.06, 0.02, 0), B * Vector3(-x - 0.06, 0.02, 0))
		if i % 3 == 0:
			b.quad(A * Vector3(-0.06, 0.02, 0), A * Vector3(0.06, 0.02, 0), B * Vector3(0.06, 0.02, 0), B * Vector3(-0.06, 0.02, 0))
	w.add_child(b.node(null, false))
	var r := RandomNumberGenerator.new()
	r.seed = int(o.get("sd", 3))
	var near := func(p: Vector3, d: float) -> bool:
		return Vector2(p.x, p.z).distance_to(Vector2(c.get_closest_point(p).x, c.get_closest_point(p).z)) < d
	var tr: Array = []
	for i in int(L / 7.0):
		var t: Transform3D = P[r.randi() % (n + 1)]
		var sg := -1.0 if r.randf() < 0.5 or mar else 1.0
		var off := r.randf_range(W + 4.5, 34.0)
		var p := t.origin - t.basis.x * off * sg
		if near.call(p, W + 4.0):
			continue
		p.y = lerpf(t.origin.y, minf(t.origin.y - 0.5, t.origin.y * 0.25), (off - W - 3.0) / (52.0 - W))
		tr.append(p)
	Stage.trees(w, tr, "palmeira" if mar else "arvore", 5)
	if mar:
		var pl: Array = []
		for i in range(0, n, 8):
			pl.append(P[i] * Vector3(-W - 5.0, 0.0, 0))
		Stage.trees(w, pl, "palmeira", 9)
	if city:
		var h := Build.new()
		var i := 3
		while i < n - 2:
			var t: Transform3D = P[i]
			for sg: float in ([-1.0] if mar else [-1.0, 1.0]):
				var dw := r.randf_range(9, 15)
				var hh := r.randf_range(8, 26)
				var p := t.origin - t.basis.x * sg * (W + 4.5 + dw * 0.5 + r.randf_range(0, 2.5))
				if near.call(p, W + 3.5 + dw * 0.5):
					continue
				var col: Color = [Color("#e8d8bc"), Color("#d89a78"), Color("#f0ece4"), Color("#b8c8d0"), Color("#e0b868"), Color("#c87860"), Color("#a8bca0")][r.randi() % 7]
				var yaw := atan2(t.basis.z.x, t.basis.z.z)
				h.at(Transform3D(Basis(Vector3.UP, yaw), p + Vector3(0, -0.5, 0)))
				h.color(col, 0.85)
				h.box(Vector3(0, hh * 0.5, 0), Vector3(dw, hh, dw))
				h.color(col.darkened(0.2), 0.85)
				h.box(Vector3(0, hh + 0.2, 0), Vector3(dw + 0.5, 0.5, dw + 0.5))
				var fl := int(hh / 3.3)
				for f in fl:
					for k in 3:
						h.color(Color("#4a6478") if r.randf() < 0.85 else Color("#ffe6a0"), 0.2)
						h.box(Vector3(sg * dw * 0.5, 2.2 + f * 3.3, (k - 1) * dw * 0.3), Vector3(0.12, 1.5, dw * 0.18))
						h.box(Vector3((k - 1) * dw * 0.3, 2.2 + f * 3.3, -dw * 0.5), Vector3(dw * 0.18, 1.5, 0.12))
				if r.randf() < 0.6:
					h.color([Stage.CORAL, Stage.TEAL, Stage.GOLD, Color("#4a8a5a")][r.randi() % 4], 0.8)
					h.box(Vector3(sg * (dw * 0.5 + 0.7), 3.0, 0), Vector3(1.5, 0.12, dw * 0.8), Basis(Vector3.BACK, -sg * 0.25))
			i += r.randi_range(4, 6)
		w.add_child(h.node())
	# grades com público
	var seats: Array = []
	var g := Build.new()
	var from := float(o.get("publico", L - 130.0))
	for i in n:
		var s := L * i / n
		var dens := 1.0 if s > from else float(o.get("publico_antes", 0.25))
		for sg: float in [-1.0, 1.0]:
			if r.randf() > dens:
				continue
			var A: Transform3D = P[i]
			var B: Transform3D = P[i + 1]
			var p0 := A * Vector3(-sg * (W + 0.7), 0.1, 0)
			var p1 := B * Vector3(-sg * (W + 0.7), 0.1, 0)
			g.color([Stage.NAVY, Stage.CORAL, Stage.TEAL, Stage.VIOLET][(i / 4) % 4] if s > from else Color("#c4c8d0"), 0.6)
			g.quad(p0, p0 + Vector3.UP * 1.05, p1 + Vector3.UP * 1.05, p1)
			for row in 2:
				for k in 5:
					var q := p0.lerp(p1, (k + r.randf()) / 5.0) - A.basis.x * sg * (0.45 + row * 0.6)
					q.y += 0.55 + row * 0.12
					var fd := A.basis.x * sg
					seats.append(Transform3D(Basis(Vector3.UP, atan2(fd.x, fd.z)), q))
	w.add_child(g.node(null, false))
	Stage.crowd(w, seats, 0.95, 4, true)


## Posição na estrada a s metros do começo, frente +Z ao longo do caminho.
static func road_xf(c: Curve3D, s: float) -> Transform3D:
	var L := c.get_baked_length()
	s = clampf(s, 0.0, L)
	var p := c.sample_baked(s, true)
	var a := c.sample_baked(maxf(0.0, s - 0.8), true)
	var b := c.sample_baked(minf(L, s + 0.8), true)
	var f := (b - a).normalized()
	var x := Vector3.UP.cross(f).normalized()
	return Transform3D(Basis(x, f.cross(x), f), p)


static func curve(pts: Array, k := 0.25) -> Curve3D:
	var c := Curve3D.new()
	c.bake_interval = 1.0
	for i in pts.size():
		var a: Vector3 = pts[maxi(0, i - 1)]
		var b: Vector3 = pts[mini(pts.size() - 1, i + 1)]
		var d := (b - a) * k
		c.add_point(pts[i], -d, d)
	return c


## Pórtico inflável de chegada ou largada.
static func arch(w: Node3D, t: Transform3D, text: String, width := 11.0, col := Stage.CORAL) -> void:
	var b := Build.new()
	b.color(col, 0.6)
	var pts: Array = []
	for i in 13:
		var a := PI * i / 12
		pts.append(Vector3(cos(a) * width * 0.5, 0.0 + minf(sin(a) * 9.0, 4.8), 0))
	b.tube(pts, 0.55, 12)
	b.box(Vector3(0, 4.9, 0), Vector3(width * 0.8, 1.3, 0.9))
	var n := b.node()
	n.transform = t
	w.add_child(n)
	for sg: float in [-1.0, 1.0]:
		Stage.label(n, text, Vector3(0, 4.9, 0.47 * sg), 0.95, Color.WHITE, Vector3(0, 0 if sg > 0 else 180, 0))


## Velódromo de 250 m. Retas de 2*L e raio r; x é a distância para fora da linha interna.
const VL := 18.0
const VR := 28.333
static func velo_xf(s: float, x: float) -> Transform3D:
	var t := oval_point(s, VL, VR)
	var c := PI * VR
	var total := 2.0 * c + 4.0 * VL
	var u := fposmod(s, total)
	var d := 0.0                     # 0 na reta, 1 no meio da curva
	if u < c:
		d = sin(PI * u / c)
	elif u > c + 2 * VL and u < 2 * c + 2 * VL:
		d = sin(PI * (u - c - 2 * VL) / c)
	var bank := deg_to_rad(lerpf(13.0, 42.0, pow(d, 0.7)))
	var out := -t.basis.x
	var side := (out * cos(bank) + Vector3.UP * sin(bank))
	var p := t.origin + side * x
	return Transform3D(Basis(-side, (t.basis.z).cross(-side), t.basis.z), p)


static func velodrome(w: Node3D) -> void:
	Stage.sky(w, "interno", 40.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var total := TAU * VR + 4 * VL
	var n := 160
	var rows := [0.0, 1.8, 3.6, 5.4, 7.2]
	for i in n:
		var s0 := total * i / n
		var s1 := total * (i + 1) / n
		for k in rows.size() - 1:
			var A := velo_xf(s0, rows[k])
			var B := velo_xf(s0, rows[k + 1])
			var C := velo_xf(s1, rows[k + 1])
			var D := velo_xf(s1, rows[k])
			for t: Transform3D in [A, C, B, A, D, C]:
				st.set_normal(t.basis.y)
				st.add_vertex(t.origin)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Stage.floor_mat("madeira", {"col": Color("#d9a768"), "col2": Color("#c08d50")})
	w.add_child(mi)
	var b := Build.new()
	for L: Array in [[0.2, 0.07, Color("#17181d")], [0.9, 0.07, Color("#d8202c")], [2.5, 0.07, Color("#2050c0")]]:
		b.color(L[2], 0.5)
		for i in n:
			var s0 := total * i / n
			var s1 := total * (i + 1) / n
			var A := velo_xf(s0, L[0])
			var B := velo_xf(s0, float(L[0]) + float(L[1]))
			var C := velo_xf(s1, float(L[0]) + float(L[1]))
			var D := velo_xf(s1, L[0])
			b.quad(A * Vector3(0, 0.012, 0), B * Vector3(0, 0.012, 0), C * Vector3(0, 0.012, 0), D * Vector3(0, 0.012, 0))
	b.color(Color("#2a9ad8"), 0.6)
	for i in n:
		var s0 := total * i / n
		var s1 := total * (i + 1) / n
		var A := oval_point(s0, VL, VR)
		var A2 := oval_point(s0, VL, VR - 1.0)
		var B := oval_point(s1, VL, VR)
		var B2 := oval_point(s1, VL, VR - 1.0)
		b.quad(A.origin, B.origin, B2.origin, A2.origin)
	b.color(Color("#e8eaf0"), 0.4)
	for i in n:
		var A := velo_xf(total * i / n, 7.2)
		var B := velo_xf(total * (i + 1) / n, 7.2)
		b.quad(A.origin, A.origin + Vector3.UP * 1.1, B.origin + Vector3.UP * 1.1, B.origin)
	b.color(Color.WHITE, 0.6)
	for s: float in [0.0]:
		var A := velo_xf(s - 0.04, 0.0)
		var B := velo_xf(s + 0.04, 0.0)
		b.quad(A * Vector3(0, 0.014, 0), A * Vector3(-7.2, 0.014, 0), B * Vector3(-7.2, 0.014, 0), B * Vector3(0, 0.014, 0))
	w.add_child(b.node())
	Stage.patch(w, "concreto", oval(VL, VR - 1.0), 0.0, {"col": Color("#3a4a78"), "col2": Color("#344270")})
	Stage.bowl(w, VL + 1, VR + 9.5, 13, {"base": 5.6, "roof": false, "seat": Color("#2457c8"), "seat2": Color("#17c3b2")})
	var h := Build.new()
	h.color(Color("#10162e"), 1.0)
	h.lathe(Vector3(0, 0, 0), [[86.0, -1.0], [86.0, 24.0], [0.0, 31.0]], 48, Vector3(1.12, 1, 0.92))
	h.color(Color(1, 0.98, 0.92), 0.3)
	h.glow = 3.0
	for i in 14:
		for z: float in [-26, -9, 9, 26]:
			h.box(Vector3(-52 + i * 8, 23.0, z), Vector3(3.0, 0.15, 0.6))
	h.glow = 0.0
	w.add_child(h.node(null, false))
	Stage.boards(w, Vector3(VL + 6, 0, -17), Vector3(-VL - 6, 0, -17), 1.0, 0, true)
