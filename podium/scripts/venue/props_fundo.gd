extends RefCounted
## Cenário das corridas de meio-fundo e fundo: linhas curvas de largada, linha de corda livre, chegada, barreiras e fosso
## dos 3000 m com obstáculos, circuito de marcha com juízes e posto de água da estrada.

const R0 := 36.8
const LO := 396.084                # volta com o fosso por dentro
const R2 := 22.0                   # raio apertado antes e depois da reta do fosso
const CURVA := PI * R0
const VERDE := Color("#3fae6a")


## Linhas próprias de cada prova por cima da pista de 400 m.
static func pista(w: Node3D, kind: String, _n: int) -> void:
	var b := Build.new()
	b.color(Color.WHITE, 0.7).mat("pintura")
	match kind:
		"3000obs":
			_arco(b, 400.0 - (3000.0 - 7.0 * LO), 1.0)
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
static func chegada(w: Node3D) -> Array[PainelLed]:
	var b := Build.new()
	var outer := Venues.TR + 8 * Venues.LANE
	var fx := Venues.TL
	PropsPista.photo_cam(b, Transform3D(Basis(Vector3.UP, PI), Vector3(fx, 0, outer + 2.6)), 3.6)
	PropsPista.photo_cam(b, Transform3D(Basis.IDENTITY, Vector3(fx, 0, Venues.TR - 2.4)), 2.6)
	var clock := PropsPista.finish_clock(w, Props.facing(Vector3(fx + 4.5, 0, outer + 1.45), Vector3(fx - 30, 0, outer - 4)))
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


# ------------------------------------------------------------------ 3000 m com obstáculos

## Segunda curva desviada por dentro: arco da pista, arco de 22 m, reta do fosso, e a volta em espelho. O ângulo do
## primeiro arco é o que faz a volta medir exatamente 396,084 m.
static var _seg: Array = []        # [começo (m), comprimento, raio ou 0, origem, giro]


static func _segmentos() -> Array:
	if not _seg.is_empty():
		return _seg
	var alvo := LO - 400.0 + CURVA
	var a := 0.2
	var b := 1.4
	for k in 40:
		var m := (a + b) * 0.5
		if 2.0 * (R0 * m + R2 * (PI / 2 - m)) + 2.0 * (R0 - R2) * cos(m) > alvo:
			b = m
		else:
			a = m
	var beta := (a + b) * 0.5
	var p := Vector3(-Venues.TL, 0, -R0)
	var y := PI * 1.5
	var s := 200.0
	for e: Array in [[R0 * beta, R0], [R2 * (PI / 2 - beta), R2], [2.0 * (R0 - R2) * cos(beta), 0.0], [R2 * (PI / 2 - beta), R2], [R0 * beta, R0]]:
		_seg.append([s, e[0], e[1], p, y])
		var q := _anda(p, y, float(e[1]), float(e[0]))
		p = q.origin
		y += float(e[0]) / float(e[1]) if float(e[1]) > 0.0 else 0.0
		s += float(e[0])
	return _seg


static func _anda(p: Vector3, y: float, r: float, m: float) -> Transform3D:
	if r <= 0.0:
		return Transform3D(Basis(Vector3.UP, y), p + Vector3(sin(y), 0, cos(y)) * m)
	var c := p + Vector3(cos(y), 0, -sin(y)) * r
	var y2 := y + m / r
	return Transform3D(Basis(Vector3.UP, y2), c - Vector3(cos(y2), 0, -sin(y2)) * r)


static func _onde(s: float) -> Array:
	var l := _segmentos()
	for e: Array in l:
		if s < float(e[0]) + float(e[1]):
			return e
	return l[-1]


## Linha de medida da volta com obstáculos, s metros depois da chegada.
static func ponto_obs(s: float) -> Transform3D:
	if s < 200.0:
		return Venues.oval_point(s, Venues.TL, R0)
	var fim := 200.0 + LO - 400.0 + CURVA
	if s >= fim:
		return Venues.oval_point(s + 400.0 - LO, Venues.TL, R0)
	var e := _onde(s)
	return _anda(e[3], float(e[4]), float(e[2]), s - float(e[0]))


static func curva_obs(s: float) -> float:
	if s < CURVA:
		return 1.0 / R0
	if s < 200.0 or s >= 200.0 + LO - 400.0 + CURVA:
		return 0.0
	var r := float(_onde(s)[2])
	return 1.0 / r if r > 0.0 else 0.0


static func rumo_obs(s: float) -> Vector3:
	return ponto_obs(s).basis.z


## Quatro barreiras e o fosso por volta, a um quinto de volta uma da outra. Devolve as posições depois da chegada.
static func obstaculos(w: Node3D, alt: float) -> Array[float]:
	var l := _segmentos()
	var reta: Array = l[2]
	var fosso := float(reta[0]) + float(reta[1]) * 0.5 - 2.0
	var out: Array[float] = []
	for k in 5:
		out.append(fosso + (k - 3) * LO / 5.0)
	# pista do desvio, sobre o gramado
	var poly := PackedVector2Array()
	var volta := PackedVector2Array()
	var n := 44
	for i in n + 1:
		var q := ponto_obs(200.0 + (LO - 400.0 + CURVA) * i / n)
		var a := q * Vector3(0.45, 0, 0)
		var c := q * Vector3(-3.75, 0, 0)
		poly.append(Vector2(a.x, a.z))
		volta.append(Vector2(c.x, c.z))
	volta.reverse()
	poly.append_array(volta)
	Stage.patch(w, "tartan", poly, 0.02)
	var g := Build.new()
	# guias do desvio
	g.color(Color("#f4f4f2"), 0.6).mat("pintura")
	for i in n:
		var a := ponto_obs(200.0 + (LO - 400.0 + CURVA) * i / n)
		var c := ponto_obs(200.0 + (LO - 400.0 + CURVA) * (i + 1) / n)
		for x: float in [0.32, -3.62]:
			g.quad(a * Vector3(x + 0.025, 0.026, 0), a * Vector3(x - 0.025, 0.026, 0), c * Vector3(x - 0.025, 0.026, 0), c * Vector3(x + 0.025, 0.026, 0))
	for k in 5:
		var q := ponto_obs(out[k])
		if k == 3:
			_fosso(w, g, q, alt)
		else:
			_barreira(g, q * Transform3D(Basis.IDENTITY, Vector3(-1.38, 0, 0)), alt, 3.96 if k > 0 else 5.0)
	w.add_child(g.node())
	return out


## Barreira fixa: travessa de 12,7 cm em faixas, dois pés pesados que não tombam.
static func _barreira(b: Build, t: Transform3D, alt: float, larg: float) -> void:
	var old := b.xf
	b.at(t)
	for s: float in [-1.0, 1.0]:
		var x := s * (larg * 0.5 - 0.35)
		b.color(Color("#2b3040"), 0.5).mat("metal_pintado")
		b.beam(Vector3(x, 0.05, -0.7), Vector3(x, 0.05, 0.7), 0.12, 0.10, Vector3.UP)
		b.beam(Vector3(x, 0.08, 0), Vector3(x, alt - 0.12, 0), 0.10, 0.10, Vector3.FORWARD)
		b.beam(Vector3(x, 0.10, -0.55), Vector3(x, alt * 0.62, -0.03), 0.05, 0.05, Vector3.UP)
		b.beam(Vector3(x, 0.10, 0.55), Vector3(x, alt * 0.62, 0.03), 0.05, 0.05, Vector3.UP)
	_travessa(b, alt, larg)
	b.at(old)


static func _travessa(b: Build, alt: float, larg: float) -> void:
	var n := maxi(5, roundi(larg / 0.55))
	if n % 2 == 0:
		n += 1
	for q in n:
		b.color(Color("#f4f4f2") if q % 2 == 0 else Color("#d8322c"), 0.55).mat("madeira")
		b.box(Vector3(-larg * 0.5 + larg * (q + 0.5) / n, alt - 0.0635, 0), Vector3(larg / n, 0.127, 0.127), Basis.IDENTITY, 0.006)


## Fosso de 3,66 m: 50 cm de fundo junto da barreira, rampa até o nível da pista, água rente ao chão.
static func _fosso(w: Node3D, b: Build, t: Transform3D, alt: float) -> void:
	var larg := 3.66
	var c := t * Transform3D(Basis.IDENTITY, Vector3(-1.62, 0, 0))
	var p0 := c * Vector3(larg * 0.5, 0, 0.10)
	var p1 := c * Vector3(-larg * 0.5, 0, 3.66)
	Stage.hole(w, Rect2(minf(p0.x, p1.x), minf(p0.z, p1.z), absf(p1.x - p0.x), absf(p1.z - p0.z)))
	var old := b.xf
	b.at(c)
	var h := larg * 0.5
	b.color(Color("#7f3a2f"), 0.92).mat("borracha")
	b.quad(Vector3(h, -0.5, 0.10), Vector3(-h, -0.5, 0.10), Vector3(-h, -0.5, 0.42), Vector3(h, -0.5, 0.42))
	b.quad(Vector3(h, -0.5, 0.42), Vector3(-h, -0.5, 0.42), Vector3(-h, 0.0, 3.66), Vector3(h, 0.0, 3.66))
	b.color(Color("#b9bcc0"), 0.85).mat("concreto")
	b.quad(Vector3(h, 0.0, 0.10), Vector3(-h, 0.0, 0.10), Vector3(-h, -0.5, 0.10), Vector3(h, -0.5, 0.10))
	for s: float in [-1.0, 1.0]:
		b.tri(Vector3(s * h, 0.0, 0.10), Vector3(s * h, -0.5, 0.10), Vector3(s * h, 0.0, 3.66))
		b.tri(Vector3(s * h, 0.0, 0.10), Vector3(s * h, 0.0, 3.66), Vector3(s * h, -0.5, 0.10))
		b.color(Color("#e9ebee"), 0.7).mat("concreto")
		b.box(Vector3(s * (h + 0.06), 0.016, 1.88), Vector3(0.12, 0.05, 3.66))
		b.color(Color("#b9bcc0"), 0.85).mat("concreto")
	b.color(Color("#2b3040"), 0.5).mat("metal_pintado")
	for s: float in [-1.0, 1.0]:
		b.beam(Vector3(s * (h - 0.12), -0.5, 0.02), Vector3(s * (h - 0.12), alt - 0.12, 0.02), 0.12, 0.12, Vector3.FORWARD)
	_travessa(b, alt, larg)
	b.at(old)
	var m := Stage.water(w, Vector2(larg, 3.5), Vector3.ZERO, {"wave_h": 0.006, "clarity": 0.8, "deep": Color("#24566b"), "shallow": Color("#7fb6bd")}, 0.12)
	for n in w.get_children():
		if n is MeshInstance3D and (n as MeshInstance3D).material_override == m:
			(n as MeshInstance3D).transform = c * Transform3D(Basis.IDENTITY, Vector3(0, -0.035, 1.86))


## Passagem do fosso com o pé na barreira. z = posição do quadril em relação à travessa (m), alt = altura dela.
## O pé direito fica preso no alto, o corpo passa agachado por cima e cai com a perna esquerda perto do fim da rampa.
static func pe_na_barreira(z: float, hh: float, alt: float) -> Dictionary:
	var k := hh / 0.95
	var t := alt + 0.075
	var keys := [
		[-1.65, {"hip": Vector3(0, 0.96, 0) * k, "rot": Vector3(8, 0, 0), "spine": Vector3(8, 0, 0), "fl": Vector3(0.08, 0.10, 0.02), "fr": Vector3(-0.09, 0.62, -0.15), "al": Vector3(-35, 14, 0), "el": 85.0, "ar": Vector3(45, 14, 0), "er": 90.0}],
		[-0.95, {"hip": Vector3(0, 1.16, 0) * k, "rot": Vector3(10, 0, 0), "spine": Vector3(10, 0, 0), "fl": Vector3(0.08, 0.30, -0.62), "fr": Vector3(-0.08, t * 0.97, 0.62), "al": Vector3(35, 16, 0), "el": 85.0, "ar": Vector3(-20, 18, 0), "er": 80.0}],
		[-0.35, {"hip": Vector3(0, 1.36, 0) * k, "rot": Vector3(16, 0, 0), "spine": Vector3(14, 0, 0), "fl": Vector3(0.10, 0.72, -0.52), "fr": Vector3(-0.07, t, 0.35), "al": Vector3(30, 26, 0), "el": 70.0, "ar": Vector3(-30, 28, 0), "er": 60.0}],
		[0.15, {"hip": Vector3(0, 1.47, 0) * k, "rot": Vector3(18, 0, 0), "spine": Vector3(12, 0, 0), "fl": Vector3(0.10, 1.02, 0.02), "fr": Vector3(-0.07, t, -0.15), "al": Vector3(5, 34, 0), "el": 55.0, "ar": Vector3(10, 34, 0), "er": 55.0}],
		[0.70, {"hip": Vector3(0, 1.49, 0) * k, "rot": Vector3(14, 0, 0), "spine": Vector3(8, 0, 0), "fl": Vector3(0.09, 0.95, 0.46), "fr": Vector3(-0.07, t + 0.03, -0.68), "al": Vector3(-25, 32, 0), "el": 55.0, "ar": Vector3(35, 30, 0), "er": 65.0}],
		[1.50, {"hip": Vector3(0, 1.38, 0) * k, "rot": Vector3(8, 0, 0), "spine": Vector3(5, 0, 0), "fl": Vector3(0.08, 0.62, 0.48), "fr": Vector3(-0.09, 0.92, -0.52), "al": Vector3(-20, 38, 0), "el": 45.0, "ar": Vector3(25, 38, 0), "er": 50.0}],
		[2.45, {"hip": Vector3(0, 1.06, 0) * k, "rot": Vector3(6, 0, 0), "spine": Vector3(5, 0, 0), "fl": Vector3(0.07, 0.17, 0.42), "fr": Vector3(-0.09, 0.62, -0.42), "al": Vector3(-10, 34, 0), "el": 50.0, "ar": Vector3(15, 34, 0), "er": 55.0}],
		[2.95, {"hip": Vector3(0, 0.90, 0) * k, "rot": Vector3(10, 0, 0), "spine": Vector3(10, 0, 0), "fl": Vector3(0.07, 0.02, 0.02), "fr": Vector3(-0.09, 0.48, -0.30), "al": Vector3(-30, 22, 0), "el": 70.0, "ar": Vector3(35, 22, 0), "er": 75.0}],
		[3.55, {"hip": Vector3(0, 0.90, 0) * k, "rot": Vector3(12, 0, 0), "spine": Vector3(8, 0, 0), "fl": Vector3(0.08, 0.12, -0.56), "fr": Vector3(-0.08, 0.50, 0.24), "al": Vector3(25, 16, 0), "el": 85.0, "ar": Vector3(-30, 16, 0), "er": 85.0}],
		[4.30, {"hip": Vector3(0, 0.93, 0) * k, "rot": Vector3(8, 0, 0), "spine": Vector3(6, 0, 0), "fl": Vector3(0.09, 0.55, -0.50), "fr": Vector3(-0.08, 0.09, 0.10), "al": Vector3(-15, 14, 0), "el": 90.0, "ar": Vector3(20, 14, 0), "er": 90.0}],
	]
	return Athlete.sample_keys(keys, z)
