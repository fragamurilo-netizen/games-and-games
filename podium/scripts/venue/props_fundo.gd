extends RefCounted
## Cenário das corridas de meio-fundo e fundo: linhas curvas de largada, linha de corda livre, chegada, barreiras e fosso
## dos 3000 m com obstáculos, circuito de marcha com juízes e posto de água da estrada.

const R0 := 36.8
const VERDE := Color("#3fae6a")


## Linhas próprias de cada prova por cima da pista de 400 m.
static func pista(w: Node3D, kind: String, _n: int) -> void:
	var b := Build.new()
	b.color(Color.WHITE, 0.7).mat("pintura")
	match kind:
		"800":
			# linha de corda livre: arco verde no começo da reta oposta
			b.color(VERDE, 0.7)
			_arco(b, PI * R0 + 1.0, 0.0)
		"1500":
			_arco(b, 100.0, 1.0)
		"5000":
			_arco(b, 200.0, 1.0)
		"10000":
			_arco(b, 0.0, 1.0)
	w.add_child(b.node(null, false))


## Faixa de 5 cm atravessando a pista, adiantada por fora (linha curva de largada).
static func _arco(b: Build, s: float, k: float) -> void:
	var antes: Transform3D
	for i in 25:
		var x := -0.3 + i * 0.408
		var q := ponto(s + x * x * 0.012 * k + 0.35 * k, x)
		if i > 0:
			b.quad(antes * Vector3(0, 0.009, 0.025), antes * Vector3(0, 0.009, -0.025), q * Vector3(0, 0.009, -0.025), q * Vector3(0, 0.009, 0.025))
		antes = q


static func ponto(s: float, x: float) -> Transform3D:
	var q := Venues.oval_point(s, Venues.TL, R0)
	q.origin -= q.basis.x * x
	return q


## Chegada: foto-finish, relógio, juízes na arquibancadinha, sino e câmera. Devolve o relógio.
static func chegada(w: Node3D) -> Dictionary:
	var b := Build.new()
	var outer := Venues.TR + 8 * Venues.LANE
	var fx := Venues.TL
	PropsPista.photo_cam(b, Transform3D(Basis(Vector3.UP, PI), Vector3(fx, 0, outer + 2.6)), 3.6)
	PropsPista.photo_cam(b, Transform3D(Basis.IDENTITY, Vector3(fx, 0, Venues.TR - 2.4)), 2.6)
	var clock := PropsPista.finish_clock(w, Props.facing(Vector3(fx + 4.5, 0, outer + 2.2), Vector3(fx - 30, 0, outer - 4)))
	Props.camera_crew(w, Props.facing(Vector3(fx + 14, 0, Venues.TR - 3.5), Vector3(fx - 10, 0, Venues.TR + 4)), 0.0)
	var jt := Props.facing(Vector3(fx + 1.0, 0, Venues.TR - 7.5), Vector3(fx + 1.0, 0, Venues.TR + 10))
	Props.steps(b, jt, 4.2, 1.1, 4, Color("#2d3a63"))
	var seats: Array = []
	for row in 4:
		for k in 5:
			if (row + k) % 3 != 2:
				seats.append(jt * Transform3D(Basis.IDENTITY, Vector3(-1.6 + k * 0.8, 1.1 / 4.0 * (row + 1), (3 - row) * 0.28 + 0.1)))
	Props.people(w, seats, true, 41)
	_sino(b, Props.facing(Vector3(fx - 3.0, 0, Venues.TR - 1.6), Vector3(fx - 3.0, 0, Venues.TR + 6)))
	w.add_child(b.node())
	return clock


## Sino da última volta: cavalete de aço com a campana de bronze.
static func _sino(b: Build, t: Transform3D) -> void:
	var old := b.xf
	b.at(t)
	b.color(Color("#2d3a63"), 0.5).mat("metal_pintado")
	for s: float in [-0.34, 0.34]:
		b.tube([Vector3(s, 0, -0.24), Vector3(s, 1.25, 0), Vector3(s, 0, 0.24)], 0.022, 7)
	b.cyl(Vector3(-0.38, 1.25, 0), Vector3(0.38, 1.25, 0), 0.024, 8)
	b.color(Color("#b98a3a"), 0.28).mat("cromado")
	b.cyl(Vector3(0, 1.20, 0), Vector3(0, 1.08, 0), 0.07, 14)
	b.cyl(Vector3(0, 1.08, 0), Vector3(0, 0.92, 0), 0.11, 16)
	b.cyl(Vector3(0, 0.92, 0), Vector3(0, 0.87, 0), 0.155, 18)
	b.at(old)
