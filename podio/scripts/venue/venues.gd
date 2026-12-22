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
static func pool(w: Node3D, L: float, W: float, depth := 2.4, o: Dictionary = {}) -> ShaderMaterial:
	Stage.sky(w, "interno", 30.0)
	var b := Build.new()
	var tile := Color("#e4eaee")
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
	return Stage.water(w, Vector2(L, W), Vector3(0, -0.12, 0), o.get("agua", {}), 0.35)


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
