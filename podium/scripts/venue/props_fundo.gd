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


## Passagem de barreira: a pose depende só de onde o quadril está em relação à travessa (z, em metros), então o pé de
## ataque passa por cima dela em qualquer velocidade. take e land são o impulso e a queda desta passagem.
## Perna de ataque direita; esq troca os lados. solto 0 a 1: passagem alta, tronco mais em pé.
static func barreirista(z: float, take: float, land: float, hh: float, alt: float, esq := false, solto := 0.0) -> Dictionary:
	var k := hh / 0.95
	z = 2.1 * z / maxf(take, 0.6) if z < 0.0 else 1.45 * z / maxf(land, 0.6)
	var topo := maxf(alt + 0.255 * k, 0.95 * k + 0.09) + 0.07 * solto
	var pe := alt + 0.115                  # tornozelo de ataque sobre a travessa
	var deita := lerpf(0.5, 1.0, clampf((alt - 0.70) / 0.35, 0.0, 1.0)) * (1.0 - 0.35 * solto)
	var keys := [
		[-2.35, {"hip": Vector3(0, 0.93, 0) * k, "rot": Vector3(6, 0, 0), "spine": Vector3(8, 0, 0), "fl": Vector3(0.08, 0.10, -0.12) * k, "flf": Vector3(0.05, -0.25, 1), "flp": Vector3(0.1, 0, 1),
			"fr": Vector3(-0.09, 0.50, -0.05) * k, "frf": Vector3(0, -0.5, 1), "frp": Vector3(-0.1, 0.2, 1), "al": Vector3(0, 12, 0), "el": 90.0, "ar": Vector3(5, 12, 0), "er": 90.0}],
		[-2.10, {"hip": Vector3(0, 0.975, 0) * k, "rot": Vector3(9, 0, 0), "spine": Vector3(10, 0, 0), "fl": Vector3(0.07, 0.135, -0.40) * k, "flf": Vector3(0.05, -0.85, 0.7), "flp": Vector3(0.1, 0, 1),
			"fr": Vector3(-0.09, 0.62, 0.22) * k, "frf": Vector3(0, -0.25, 1), "frp": Vector3(-0.08, 0.5, 1), "al": Vector3(38, 14, 0), "el": 82.0, "ar": Vector3(-34, 14, 0), "er": 88.0}],
		[-1.45, {"hip": Vector3(0, lerpf(0.975 * k, topo, 0.62), 0), "rot": Vector3(11, 0, 0), "spine": Vector3(12 + 8 * deita, 0, 0), "fl": Vector3(0.09, 0.44, -0.74) * k, "flf": Vector3(0.1, -0.95, 0.15), "flp": Vector3(0.35, -0.1, 1),
			"fr": Vector3(-0.08 * k, lerpf(0.78 * k, pe, 0.55), 0.60 * k), "frf": Vector3(0, 0.55, 1), "frp": Vector3(-0.05, 0.9, 0.7), "al": Vector3(85, 14, 0), "el": 45.0, "ar": Vector3(-42, 16, 0), "er": 92.0}],
		[-0.80, {"hip": Vector3(0, topo - 0.015, 0), "rot": Vector3(13, 0, 0), "spine": Vector3(14 + 20 * deita, 0, 0), "fl": Vector3(0.18 * k, lerpf(0.80 * k, alt, 0.35), -0.62 * k), "flf": Vector3(0.45, -0.75, -0.1), "flp": Vector3(1, 0.0, 0.55),
			"fr": Vector3(-0.07 * k, pe + 0.03, 0.80 * k), "frf": Vector3(0, 0.95, 0.6), "frp": Vector3(-0.05, 1, 0.3), "al": Vector3(100, 10, 0), "el": 22.0, "ar": Vector3(-38, 20, 0), "er": 95.0}],
		[-0.25, {"hip": Vector3(0, topo, 0), "rot": Vector3(14, 0, 0), "spine": Vector3(14 + 22 * deita, 0, 0), "fl": Vector3(0.36 * k, alt + 0.03, -0.44 * k), "flf": Vector3(0.95, -0.25, 0.15), "flp": Vector3(1, 0.25, 0.35),
			"fr": Vector3(-0.07 * k, pe - 0.06, 0.78 * k), "frf": Vector3(0, 0.7, 0.8), "frp": Vector3(-0.05, 1, 0.4), "al": Vector3(84, 22, 0), "el": 25.0, "ar": Vector3(-25, 24, 0), "er": 92.0}],
		[0.12, {"hip": Vector3(0, topo - 0.02, 0), "rot": Vector3(13, 0, 0), "spine": Vector3(13 + 18 * deita, 0, 0), "fl": Vector3(0.37 * k, alt + 0.10, -0.16 * k), "flf": Vector3(0.95, -0.1, 0.35), "flp": Vector3(1, 0.45, 0.35),
			"fr": Vector3(-0.07 * k, lerpf(pe, 0.55 * k, 0.55), 0.66 * k), "frf": Vector3(0, 0.25, 1), "frp": Vector3(-0.05, 0.5, 1), "al": Vector3(38, 40, 0), "el": 45.0, "ar": Vector3(4, 22, 0), "er": 90.0}],
		[0.62, {"hip": Vector3(0, lerpf(0.965 * k, topo, 0.66), 0), "rot": Vector3(11, 0, 0), "spine": Vector3(12 + 10 * deita, 0, 0), "fl": Vector3(0.26 * k, maxf(alt * 0.98, 0.80 * k), 0.06 * k), "flf": Vector3(0.6, -0.1, 0.9), "flp": Vector3(0.85, 0.7, 0.8),
			"fr": Vector3(-0.07, 0.44, 0.44) * k, "frf": Vector3(0, -0.1, 1), "frp": Vector3(-0.05, 0.2, 1), "al": Vector3(-14, 34, 0), "el": 78.0, "ar": Vector3(30, 16, 0), "er": 88.0}],
		[1.10, {"hip": Vector3(0, lerpf(0.965 * k, topo, 0.26), 0), "rot": Vector3(9, 0, 0), "spine": Vector3(11 + 4 * deita, 0, 0), "fl": Vector3(0.13, 0.74, 0.24) * k, "flf": Vector3(0.15, -0.1, 1), "flp": Vector3(0.3, 0.8, 1),
			"fr": Vector3(-0.07, 0.21, 0.22) * k, "frf": Vector3(0, -0.4, 1), "frp": Vector3(-0.05, 0.1, 1), "al": Vector3(-34, 20, 0), "el": 90.0, "ar": Vector3(42, 13, 0), "er": 85.0}],
		[1.45, {"hip": Vector3(0, 0.965, 0) * k, "rot": Vector3(9, 0, 0), "spine": Vector3(10, 0, 0), "fl": Vector3(0.09, 0.62, 0.30) * k, "flf": Vector3(0.05, -0.1, 1), "flp": Vector3(0.12, 0.7, 1),
			"fr": Vector3(-0.07, 0.125, 0.02) * k, "frf": Vector3(0, -0.6, 1), "frp": Vector3(-0.05, 0.1, 1), "al": Vector3(-40, 14, 0), "el": 90.0, "ar": Vector3(45, 12, 0), "er": 85.0}],
		[1.85, {"hip": Vector3(0, 0.95, 0) * k, "rot": Vector3(8, 0, 0), "spine": Vector3(9, 0, 0), "fl": Vector3(0.08, 0.50, 0.44) * k, "flf": Vector3(0, 0.1, 1), "flp": Vector3(0.1, 0.4, 1),
			"fr": Vector3(-0.07, 0.125, -0.36) * k, "frf": Vector3(0, -0.8, 0.7), "frp": Vector3(-0.05, 0.1, 1), "al": Vector3(-20, 13, 0), "el": 90.0, "ar": Vector3(20, 12, 0), "er": 88.0}],
	]
	var r := Athlete.sample_keys(keys, z)
	var frente := (r["rot"] as Vector3).x + (r["spine"] as Vector3).x
	r["head"] = Vector3(-0.72 * frente, 0, 0)
	if esq:
		for p: Array in [["fl", "fr"], ["flf", "frf"], ["flp", "frp"]]:
			var a: Vector3 = r[p[0]]
			var b: Vector3 = r[p[1]]
			r[p[0]] = Vector3(-b.x, b.y, b.z)
			r[p[1]] = Vector3(-a.x, a.y, a.z)
		for p: Array in [["al", "ar"], ["el", "er"]]:
			var a: Variant = r[p[0]]
			r[p[0]] = r[p[1]]
			r[p[1]] = a
	return r


# ------------------------------------------------------------------ marcha atlética

## Circuito de 1 km numa avenida: duas pistas de rua separadas por um canteiro e um retorno em cada ponta.
const QM := 1000.0
const RM := 6.5                    # raio do retorno na linha de medida
const HM := (QM - TAU * RM) / 4.0  # meia reta
const SAI := 234.0                 # da chegada até o fim da reta
const MEIA_RUA := 10.8
const ZONA := 895.0                # entrada da zona de punição, em metros depois da chegada
const ZONA_X := -2.1               # lugar de quem cumpre, no bolsão do canteiro


static func ponto_marcha(s: float) -> Transform3D:
	return Venues.oval_point(s - SAI, HM, RM)


static func curva_marcha(s: float) -> float:
	var q := fposmod(s - SAI, QM)
	var c := PI * RM
	return 1.0 / RM if q < c or (q >= QM * 0.5 and q < QM * 0.5 + c) else 0.0


## Monta a avenida e os oficiais. Devolve {juizes, relogio, quadro, zona}.
static func marcha(w: Node3D, rng: RandomNumberGenerator) -> Dictionary:
	var c := Venues.curve([Vector3(-HM - 60, 0, 0), Vector3(-120, 0, 0), Vector3(120, 0, 0), Vector3(HM + 60, 0, 0)])
	_ceu(w, 0.0)
	Venues.road(w, c, {"cidade": true, "w": MEIA_RUA * 2.0, "publico": 360.0, "publico_antes": 0.5, "sd": 8})
	var b := Build.new()
	_canteiro(w, b)
	# chegada e largada pintadas, com pórtico só na faixa de quem chega
	b.color(Color.WHITE, 0.7).mat("pintura")
	for s: float in [0.0, QM - 97.5]:
		var q := ponto_marcha(s)
		b.quad(q * Vector3(0.45, 0.021, 0.03), q * Vector3(0.45, 0.021, -0.03), q * Vector3(-4.1, 0.021, -0.03), q * Vector3(-4.1, 0.021, 0.03))
	_portico(w, b, ponto_marcha(1.0) * Transform3D(Basis.IDENTITY, Vector3(-1.75, 0, 0)), "CHEGADA", 6.4, Hud.CORAL)
	# faixa azul da linha de medida
	b.color(Color("#2f6fd0"), 0.7).mat("pintura")
	for i in 250:
		if i % 2 == 0:
			var p := ponto_marcha(i * 4.0)
			var q := ponto_marcha(i * 4.0 + 2.0)
			b.quad(p * Vector3(0.04, 0.02, 0), p * Vector3(-0.04, 0.02, 0), q * Vector3(-0.04, 0.02, 0), q * Vector3(0.04, 0.02, 0))
	var out := {"juizes": []}
	var perto := ponto_marcha(3.2)
	out["relogio"] = PropsPista.finish_clock(w, Props.facing(perto * Vector3(1.9, 0.14, 0), perto * Vector3(-1.0, 0, -22.0)))
	# quadro dos cartões, voltado para quem vem
	var qd := ponto_marcha(QM - 38.0)
	out["quadro"] = Props.scoreboard(w, Props.facing(qd * Vector3(2.4, 0.14, 0), qd * Vector3(-0.5, 0, -16.0)), 2.5, 1.7, 0.75, "CARTÕES")
	out["zona"] = _zona(w, b)
	# mesa de água na reta oposta
	_mesas(b, ponto_marcha(432.5) * Transform3D(Basis.IDENTITY, Vector3(-4.35, 0.0, 0)), 3)
	w.add_child(b.node())
	# oito juízes, uns no canteiro e outros junto da grade
	var lugar := [70.0, 158.0, 262.0, 352.0, 452.0, 566.0, 700.0, 852.0]
	for k in lugar.size():
		var s := fposmod(float(lugar[k]) + rng.randf_range(-10, 10) + SAI, QM)
		var fora := k % 3 == 1
		var q := ponto_marcha(s)
		var a := Cast.make(Person.create(["USA", "BRA", "FRA", "JPN", "MEX", "ITA", "AUS", "KEN"][k], "f" if k % 2 else "m", "tecnico", rng), "arbitro")
		w.add_child(a)
		var t := Props.facing(q * (Vector3(-4.2, 0.0, 0) if fora else Vector3(1.05, 0.14, 0)), q * Vector3(-1.2, 0, -9.0))
		a.transform = t
		var j := {"s": s, "a": a, "t": 0.0, "tipo": true, "fora": fora, "placas": [placa(true), placa(false)]}
		a.hold(1, j["placas"][0])
		a.hold(1, j["placas"][1])
		a.hold(0, _prancheta())
		a.grip = [1.0, 1.0]
		a.set_process(false)
		(out["juizes"] as Array).append(j)
		juiz(j, 0.0)
		a.advance(0.0)
	return out


static func _ceu(w: Node3D, cx: float) -> void:
	Stage.sky(w, "manha", 60.0)
	Stage.ground(w, "mato", Vector2(3400, 2000), Vector3(cx, -1.0, 0))
	var h := Node3D.new()
	w.add_child(h)
	h.position = Vector3(cx, -2, 0)
	Stage.hills(h, 900.0, 130.0, Color("#6f8f66"), 5)


## Pórtico de treliça sobre a linha: duas torres com lastro, viga e lona com o nome nos dois lados.
static func _portico(w: Node3D, b: Build, t: Transform3D, texto: String, larg: float, cor: Color) -> void:
	var old := b.xf
	b.at(t)
	var hw := larg * 0.5
	for sg: float in [-1.0, 1.0]:
		b.color(Color("#c9cdd6"), 0.38).mat("galvanizado")
		for e: Array in [[-0.17, -0.17], [0.17, -0.17], [-0.17, 0.17], [0.17, 0.17]]:
			b.cyl(Vector3(sg * hw + e[0], 0, e[1]), Vector3(sg * hw + e[0], 5.35, e[1]), 0.025, 7)
		for i in 13:
			var y := 0.2 + i * 0.4
			var z := 0.17 if i % 2 == 0 else -0.17
			for x: float in [-0.17, 0.17]:
				b.cyl(Vector3(sg * hw + x, y, z), Vector3(sg * hw + x, y + 0.4, -z), 0.012, 5)
			b.cyl(Vector3(sg * hw - z, y, -0.17), Vector3(sg * hw + z, y + 0.4, -0.17), 0.012, 5)
			b.cyl(Vector3(sg * hw - z, y, 0.17), Vector3(sg * hw + z, y + 0.4, 0.17), 0.012, 5)
		b.color(Color("#2b3040"), 0.6).mat("concreto")
		b.box(Vector3(sg * (hw + 0.02), 0.14, 0), Vector3(0.62, 0.28, 1.0), Basis.IDENTITY, 0.03)
	b.color(Color("#c9cdd6"), 0.38).mat("galvanizado")
	for y: float in [4.05, 5.35]:
		for z: float in [-0.17, 0.17]:
			b.cyl(Vector3(-hw, y, z), Vector3(hw, y, z), 0.025, 7)
	b.color(cor, 0.8).mat("tecido")
	b.box(Vector3(0, 4.7, 0), Vector3(larg - 0.5, 1.22, 0.42), Basis.IDENTITY, 0.0)
	b.color(Color("#f4f4f2"), 0.8).mat("tecido")
	for y: float in [4.13, 5.27]:
		b.box(Vector3(0, y, 0), Vector3(larg - 0.5, 0.07, 0.43), Basis.IDENTITY, 0.0)
	b.at(old)
	for sg: float in [-1.0, 1.0]:
		var n := Node3D.new()
		n.transform = t
		w.add_child(n)
		Stage.label(n, texto, Vector3(0, 4.7, 0.235 * sg), 0.82, Color.WHITE, Vector3(0, 0 if sg > 0 else 180, 0))


## Canteiro central de pontas redondas: guia de concreto, grama, sebes, flores e palmeiras.
static func _canteiro(w: Node3D, b: Build) -> void:
	var r := RM - 0.45
	var fora := PackedVector2Array()
	var dentro := PackedVector2Array()
	for sg: float in [1.0, -1.0]:
		for i in 17:
			var y := (-PI / 2 + PI * i / 16.0)
			var d := Vector2(cos(y) * sg, sin(y) * sg)
			fora.append(Vector2(HM * sg, 0) + d * r)
			dentro.append(Vector2(HM * sg, 0) + d * (r - 0.16))
	Stage.patch(w, "mato", dentro, 0.13)
	b.color(Color("#c9cac6"), 0.85).mat("concreto")
	var n := fora.size()
	for i in n:
		var a := fora[i]
		var c := fora[(i + 1) % n]
		var a2 := dentro[i]
		var c2 := dentro[(i + 1) % n]
		b.quad(Vector3(a.x, 0.14, a.y), Vector3(a2.x, 0.14, a2.y), Vector3(c2.x, 0.14, c2.y), Vector3(c.x, 0.14, c.y))
		b.quad(Vector3(a.x, 0.0, a.y), Vector3(a.x, 0.14, a.y), Vector3(c.x, 0.14, c.y), Vector3(c.x, 0.0, c.y))
	var pts: Array = []
	var x := -HM + 8.0
	var k := 0
	while x < HM - 6.0:
		pts.append(Vector3(x, 0.13, 0))
		if k % 2 == 0 and absf(x) < HM - 14.0:
			Jardim.sebe(b, Vector3(x + 6.5, 0.42, 0), Vector3(8.0, 0.58, 1.1))
		x += 13.0
		k += 1
	Stage.trees(w, pts, "palmeira", 12)
	# placas de publicidade fictícia antes da chegada
	var p0 := ponto_marcha(QM - 34.0) * Vector3(1.2, 0.14, 0)
	var p1 := ponto_marcha(QM - 4.0) * Vector3(1.2, 0.14, 0)
	Stage.boards(w, p1, p0, 0.8)


## Bolsão pavimentado no canteiro, com grade, relógio e letreiro.
static func _zona(w: Node3D, b: Build) -> Dictionary:
	var q := ponto_marcha(ZONA + 3.0)
	var old := b.xf
	b.at(q)
	b.color(Color("#8d4038"), 0.9).mat("borracha")
	b.box(Vector3(2.0, 0.075, 0), Vector3(3.3, 0.15, 12.0), Basis.IDENTITY, 0.0)
	b.color(Color("#f4f4f2"), 0.7).mat("pintura")
	for z: float in [-5.9, 5.9]:
		b.box(Vector3(2.0, 0.155, z), Vector3(3.3, 0.012, 0.06), Basis.IDENTITY, 0.0)
	b.box(Vector3(0.42, 0.155, 0), Vector3(0.06, 0.012, 11.8), Basis.IDENTITY, 0.0)
	b.at(old)
	for i in 4:
		ArchCity.barrier(b, q * Vector3(3.7, 0.14, -6.0 + i * 3.0), q * Vector3(3.7, 0.14, -3.0 + i * 3.0), Stage._mute(Stage.CORAL), true, true)
	Stage.label(w, "ZONA DE PUNIÇÃO", q * Vector3(3.62, 0.74, 0), 0.42, Color.WHITE, Vector3(0, rad_to_deg(q.basis.get_euler().y) - 90.0, 0))
	var d := Props.scoreboard(w, Props.facing(q * Vector3(3.0, 0.14, 5.2), q * Vector3(0.6, 0, -6.0)), 1.1, 0.55, 1.0, "")
	Props.board_text(d, "t", "2:00", Vector2.ZERO, 0.6, Color("#ffd23d"))
	return d


## Fila de mesas de água com garrafas, viradas para quem passa (+X do quadro t).
static func _mesas(b: Build, t: Transform3D, n: int) -> void:
	var cores := [Color("#17c3b2"), Color("#ff6b5b"), Color("#ffc83d")]
	for k in n:
		var m := t * Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0, 0, (k - (n - 1) * 0.5) * 2.7))
		Props.table(b, m, 2.3, {"col": Color("#1c4f9c"), "mon": 0, "cad": 0})
		var old := b.xf
		b.at(m)
		for i in 11:
			for f in 2:
				if (i * 7 + f * 3 + k) % 6 != 0:
					Props.bottle(b, Vector3(-1.0 + i * 0.2, 0.757, 0.08 + f * 0.17), cores[(i + k) % 3], 0.21)
		b.at(old)


## Placa amarela do juiz: til para perda de contato, ângulo para joelho dobrado. Desenho nos dois lados.
static func placa(contato: bool) -> Node3D:
	var b := Build.new()
	b.color(Color("#20242f"), 0.6).mat("plastico")
	b.cyl(Vector3(0, -0.07, 0), Vector3(0, 0.10, 0), 0.013, 8)
	b.color(Color("#ffd21f"), 0.55).mat("plastico")
	b.cyl(Vector3(0, 0.23, -0.004), Vector3(0, 0.23, 0.004), 0.135, 28)
	b.color(Color("#15171d"), 0.7).mat("plastico")
	for z: float in [-0.007, 0.007]:
		var pts: Array = []
		if contato:
			for i in 13:
				var u := i / 12.0
				pts.append(Vector3(-0.085 + 0.17 * u, 0.23 + 0.034 * sin(u * TAU), z))
		else:
			pts = [Vector3(-0.06, 0.305, z), Vector3(0.065, 0.23, z), Vector3(-0.06, 0.155, z)]
		b.tube(pts, 0.011, 6)
	return b.node()


static func _prancheta() -> Node3D:
	var b := Build.new()
	b.color(Color("#5b4632"), 0.6).mat("madeira")
	b.box(Vector3(0.0, 0.06, 0.02), Vector3(0.012, 0.32, 0.23))
	b.color(Color("#f6f6f2"), 0.8).mat("papel")
	b.box(Vector3(0.008, 0.05, 0.02), Vector3(0.004, 0.27, 0.20))
	return b.node()


## Juiz da marcha: inclinado, olhando os pés de quem vem; ergue a placa por j.t segundos.
static func juiz(j: Dictionary, dt: float) -> void:
	var a: Athlete = j["a"]
	j["t"] = maxf(0.0, float(j["t"]) - dt)
	var on := float(j["t"]) > 0.0
	var pl: Array = j["placas"]
	(pl[0] as Node3D).visible = bool(j["tipo"])
	(pl[1] as Node3D).visible = not bool(j["tipo"])
	var r := {"spine": Vector3(24, 0, 0), "rot": Vector3(9, 0, 0), "al": Vector3(38, 6, 0), "el": 78.0, "ar": Vector3(14, 8, 0), "er": 24.0, "tl": Vector3(12, 7, 0), "kl": 20.0, "tr": Vector3(12, 7, 0), "kr": 20.0, "hip": Vector3(0, a.hip_h * 0.975, -0.05)}
	if on:
		r["spine"] = Vector3(6, 0, 0)
		r["ar"] = Vector3(96, 10, 0)
		r["er"] = 34.0
	a.set_rig(r, 0.22)
	if dt > 0.0:
		a.advance(dt)


## Metros de uma passada completa (dois passos).
static func passo_marcha(v: float, hh: float) -> float:
	return 2.32 * hh / 0.976 * pow(clampf(v, 1.0, 6.0) / 4.25, 0.60)


## Marcha atlética. ph 0 = calcanhar esquerdo toca o chão. A perna da frente fica reta do contato até passar da vertical, o
## quadril gira e cai do lado livre, os cotovelos ficam a 90 graus. ct abre um voo visível; jo dobra o joelho de apoio.
static func marchador(ph: float, v: float, hh: float, ct: float, jo: float) -> Dictionary:
	var k := hh / 0.976
	var volta := passo_marcha(v, hh)
	var chao := minf(1.0 * k, 0.515 * volta) * (1.0 - 0.13 * smoothstep(0.45, 1.0, ct))
	var ap := chao / volta
	ph = fposmod(ph, 1.0)
	var cs := cos(TAU * ph)
	var sn := sin(TAU * ph)
	var gira := 13.0 * clampf(v / 4.2, 0.4, 1.15)
	var cai := 5.5
	var dobra := 0.045 * smoothstep(0.40, 1.0, jo) * k
	var r := {"rot": Vector3(3.5, -gira * cs, -cai * sn), "spine": Vector3(2.5, gira * 1.75 * cs, cai * 1.5 * sn), "head": Vector3(-3, -gira * 0.6 * cs, -cai * 0.35 * sn)}
	# altura do quadril: a que deixa reta a perna que acabou de tocar o chão
	var q := fposmod(ph, 0.5)
	q = minf(q, 0.5 - q)
	var pe := _pe_marcha(q, ap, chao, k)
	var zh := 0.111 * sin(deg_to_rad(gira * cos(TAU * q))) * k
	var alto := pe.y + sqrt(maxf(0.2, pow(0.899 * k, 2.0) - pow(pe.z - zh, 2.0))) + 0.007 * k - 0.111 * sin(deg_to_rad(cai * sin(TAU * q))) * k
	r["hip"] = Vector3(0.018 * k * sn, alto - dobra + 0.018 * k * smoothstep(0.5, 1.0, ct) * absf(cs), 0)
	for e: Array in [["fl", ph, 1.0], ["fr", fposmod(ph + 0.5, 1.0), -1.0]]:
		var f := _pe_marcha(float(e[1]), ap, chao, k)
		var sg: float = e[2]
		r[e[0]] = Vector3(sg * f.x, f.y, f.z)
		var g := deg_to_rad(_ponta(float(e[1]), ap))
		r[str(e[0]) + "f"] = Vector3(0.05 * sg, sin(g), cos(g))
	r["al"] = Vector3(-16.0 - 36.0 * cs, 12, 0)
	r["ar"] = Vector3(-16.0 + 36.0 * cs, 12, 0)
	r["el"] = 92.0 + 8.0 * cs
	r["er"] = 92.0 - 8.0 * cs
	return r


## Inclinação do pé (graus, ponta para cima positivo) na fase f da passada.
static func _ponta(f: float, ap: float) -> float:
	if f < ap:
		var u := f / ap
		return 22.0 * (1.0 - smoothstep(0.0, 0.20, u)) - 58.0 * smoothstep(0.48, 1.0, u)
	var w := (f - ap) / (1.0 - ap)
	return lerpf(-58.0, 22.0, smoothstep(0.0, 0.85, w))


## Tornozelo em relação ao quadril: apoio que rola do calcanhar à ponta e balanço baixo.
static func _pe_marcha(f: float, ap: float, chao: float, k: float) -> Vector3:
	if f < ap:
		var u := f / ap
		var g := deg_to_rad(-minf(0.0, _ponta(f, ap)))
		var c := deg_to_rad(maxf(0.0, _ponta(f, ap)))
		var z := 0.38 * k * chao / (1.0 * k) - chao * u + (0.13 - 0.13 * cos(g) + 0.069 * sin(g)) * k
		return Vector3(0.028 * k, (0.069 * cos(g) + 0.13 * sin(g) + 0.05 * sin(c)) * k, z)
	var w := (f - ap) / (1.0 - ap)
	var de := _pe_marcha(ap * 0.9999, ap, chao, k)
	var ate := _pe_marcha(0.0, ap, chao, k)
	var m := lerpf(w, smoothstep(0.0, 1.0, w), 0.72)
	return Vector3((0.028 + 0.05 * sin(PI * w)) * k, lerpf(de.y, ate.y, w) + 0.125 * k * sin(PI * pow(w, 0.72)), lerpf(de.z, ate.z, m))


# ------------------------------------------------------------------ maratona

## Rua da cidade com largada, chegada e o posto de água, que a prova leva para onde precisa. Devolve o posto.
static func maratona(w: Node3D, c: Curve3D, s0: float, s1: float) -> Node3D:
	_ceu(w, 600.0)
	Venues.road(w, c, {"cidade": true, "w": 9.0, "publico": 620.0, "publico_antes": 0.4})
	var b := Build.new()
	_portico(w, b, Venues.road_xf(c, s0), "LARGADA", 9.8, Hud.TEAL)
	_portico(w, b, Venues.road_xf(c, s1), "CHEGADA", 9.8, Hud.CORAL)
	b.color(Color.WHITE, 0.7).mat("pintura")
	for s: float in [s0, s1]:
		var q := Venues.road_xf(c, s)
		b.quad(q * Vector3(4.2, 0.022, 0.05), q * Vector3(4.2, 0.022, -0.05), q * Vector3(-4.2, 0.022, -0.05), q * Vector3(-4.2, 0.022, 0.05))
	# linha azul do caminho mais curto
	b.color(Color("#2f6fd0"), 0.7).mat("pintura")
	var L := c.get_baked_length()
	var d := 8.0
	while d < L - 12.0:
		var p := Venues.road_xf(c, d)
		var q := Venues.road_xf(c, d + 3.0)
		b.quad(p * Vector3(0.35, 0.021, 0), p * Vector3(0.25, 0.021, 0), q * Vector3(0.25, 0.021, 0), q * Vector3(0.35, 0.021, 0))
		d += 6.0
	w.add_child(b.node())
	var m := Node3D.new()
	w.add_child(m)
	var bm := Build.new()
	_mesas(bm, Transform3D(Basis.IDENTITY, Vector3(-3.95, 0.0, 0)), 4)
	m.add_child(bm.node())
	Stage.label(m, "ÁGUA", Vector3(-4.35, 2.35, -5.6), 0.5, Color("#1c4f9c"), Vector3(0, 180, 0))
	m.visible = false
	return m


## Garrafa que vai na mão.
static func garrafa() -> Node3D:
	var b := Build.new()
	Props.bottle(b, Vector3(0, -0.10, 0), Color("#17c3b2"), 0.2)
	return b.node()
