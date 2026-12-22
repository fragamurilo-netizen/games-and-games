class_name Venues
extends RefCounted
## Locais de competição completos.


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


## Raias da pista de 400 m: raio interno 36,5 m, 8 raias de 1,22 m, retas de 84,39 m.
static func track_lines(parent: Node3D) -> void:
	var it: Array = []
	for i in 9:
		var r := 36.5 + i * 1.22
		it.append(["l", -42.2, r, 48.0 + 15.0, r])
		it.append(["l", -42.2, -r, 42.2, -r])
		it.append(["c", -42.2, 0.0, r, 90.0, 270.0])
		it.append(["c", 42.2, 0.0, r, -90.0, 90.0])
	Stage.lines(parent, it, 0.05)
