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
