class_name Entorno
extends RefCounted
## O que existe em volta de um local de prova no campo: terreno que ondula até os morros, bosques e árvores soltas,
## arbustos, capim alto, caminho de terra com cerca, vila do evento com tendas e gente, sítios ao longe.
## Uso: `Entorno.campo(self, Rect2(-60, -40, 120, 80), {"r": 420, "sd": 3, "vila": Vector3(70, 0, 20)})`.
## O retângulo é a área plana da prova (com as arquibancadas): dentro dele nada é posto.

const ANEIS := [0.0, 5.0, 11.0, 19.0, 29.0, 41.0, 56.0, 74.0, 96.0, 122.0, 152.0, 186.0, 224.0, 268.0, 318.0, 374.0, 436.0, 505.0, 580.0]


## Distância ao retângulo (0 dentro).
static func fora(r: Rect2, x: float, z: float) -> float:
	var dx := maxf(maxf(r.position.x - x, x - r.end.x), 0.0)
	var dz := maxf(maxf(r.position.y - z, z - r.end.y), 0.0)
	return sqrt(dx * dx + dz * dz)


static func ruido(sd: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = sd
	n.frequency = 0.0085
	n.fractal_octaves = 4
	n.fractal_gain = 0.45
	return n


## Altura do terreno: plano junto da prova, depois ondula cada vez mais e cai um pouco para receber o pé dos morros.
static func altura(no: FastNoiseLite, r: Rect2, x: float, z: float, y0: float, onda: float) -> float:
	var d := fora(r, x, z)
	var k := smoothstep(6.0, 95.0, d)
	return y0 - 0.02 + k * onda * (no.get_noise_2d(x, z) * 3.4 + 0.9 * no.get_noise_2d(x * 3.1 + 40.0, z * 3.1)) + 1.4 * onda * smoothstep(60.0, 260.0, d)


static func campo(w: Node3D, r: Rect2, o: Dictionary = {}) -> void:
	if not Sport.draw_anim:
		return
	var sd := int(o.get("sd", 3))
	var raio := float(o.get("r", 420.0))
	var y0 := float(o.get("y", 0.0))
	var onda := float(o.get("onda", 1.0))
	var no := ruido(sd)
	var y := func(x: float, z: float) -> float: return altura(no, r, x, z, y0, onda)
	_terreno(w, r, raio, y, o)
	var rg := RandomNumberGenerator.new()
	rg.seed = sd * 31 + 5
	var c := r.get_center()
	var mata := FastNoiseLite.new()
	mata.seed = sd + 9
	mata.frequency = 0.013
	var evita: Array = o.get("evita", [])          # [Rect2] sem árvore (rua, estacionamento, linha de visão)
	var livre := func(x: float, z: float) -> bool:
		for q: Rect2 in evita:
			if q.has_point(Vector2(x, z)):
				return false
		return true
	# bosques onde o ruído manda, mais fechados longe; perto só árvore solta
	var especie := str(o.get("especie", "arvore"))
	var perto: Array = []
	var longe: Array = []
	var n: int = [260, 520, 900][Stage.quality]
	for i in n * 3:
		if perto.size() + longe.size() >= n:
			break
		var a := rg.randf() * TAU
		var d := raio * sqrt(rg.randf_range(0.004, 0.86))
		var x := c.x + cos(a) * d
		var z := c.y + sin(a) * d
		var f := fora(r, x, z)
		if f < 20.0 or not livre.call(x, z):
			continue
		var m := mata.get_noise_2d(x, z)
		if m < lerpf(0.30, -0.05, smoothstep(30.0, 200.0, f)) and rg.randf() > 0.07:
			continue
		var p := Vector3(x, y.call(x, z) - 0.12, z)
		if f < 95.0:
			perto.append(p)
		else:
			longe.append(p)
	Arvores.planta(w, perto, especie, sd + 2)
	Arvores.planta(w, longe, especie, sd + 3)
	# mistura uma segunda espécie no bosque de longe
	var outra: Array = []
	for i in longe.size() / 4:
		var p: Vector3 = longe[rg.randi() % longe.size()] + Vector3(rg.randf_range(-7, 7), 0, rg.randf_range(-7, 7))
		if fora(r, p.x, p.z) > 40.0:
			outra.append(p)
	Arvores.planta(w, outra, str(o.get("outra", "pinheiro")), sd + 4)
	var moita: Array = []
	var capim: Array = []
	var pedras: Array = []
	for i in [120, 300, 620][Stage.quality]:
		var a := rg.randf() * TAU
		var d := rg.randf_range(4.0, 80.0)
		var e := Vector2(cos(a), sin(a))
		var q := c + e * (r.size.length() * 0.5 + d)
		var f := fora(r, q.x, q.y)
		if f < 7.0 or f > 85.0 or not livre.call(q.x, q.y):
			continue
		var p := Vector3(q.x, y.call(q.x, q.y) - 0.05, q.y)
		if rg.randf() < 0.06:
			pedras.append(p)
		elif rg.randf() < 0.24:
			moita.append(p)
		elif mata.get_noise_2d(q.x * 2.0, q.y * 2.0) > -0.05:
			capim.append(p)
	Arvores.planta(w, moita, "arbusto", sd + 5)
	Arvores.planta(w, capim, "capim", sd + 6)
	Arvores.planta(w, pedras, "pedra", sd + 7)
	if bool(o.get("cerca", true)):
		_cerca(w, r.grow(6.5), y, evita)
	for k in int(o.get("sitios", 3)):
		var a := float(o.get("sitio_ang", 0.9)) + k * 2.1 + rg.randf_range(-0.3, 0.3)
		var d := raio * rg.randf_range(0.42, 0.62)
		var p := Vector3(c.x + cos(a) * d, 0, c.y + sin(a) * d)
		p.y = y.call(p.x, p.z)
		_sitio(w, p, a + PI, rg)
	if o.has("vila"):
		var v: Vector3 = o["vila"]
		v.y = y.call(v.x, v.z)
		vila(w, v, atan2(c.x - v.x, c.y - v.z), sd, int(o.get("tendas", 6)))


## Malha em anéis que nascem do retângulo da prova e vão até embaixo dos morros.
static func _terreno(w: Node3D, r: Rect2, raio: float, y: Callable, o: Dictionary) -> void:
	var na := 128
	var c := r.get_center()
	var meia := r.size * 0.5
	var P := PackedVector3Array()
	var N := PackedVector3Array()
	var I := PackedInt32Array()
	var nr := 0
	for d: float in ANEIS:
		nr += 1
		for i in na + 1:
			var a := TAU * i / na
			var e := Vector2(cos(a), sin(a))
			var t := minf(meia.x / maxf(absf(e.x), 1e-5), meia.y / maxf(absf(e.y), 1e-5))
			var q := c + e * (t + d)
			var h: float = y.call(q.x, q.y)
			P.append(Vector3(q.x, h, q.y))
			N.append(Vector3(float(y.call(q.x - 1.5, q.y)) - float(y.call(q.x + 1.5, q.y)), 3.0, float(y.call(q.x, q.y - 1.5)) - float(y.call(q.x, q.y + 1.5))).normalized())
		if d > raio * 1.02:
			break
	for j in nr - 1:
		for i in na:
			var q := j * (na + 1) + i
			I.append_array(PackedInt32Array([q, q + 1, q + na + 1, q + 1, q + na + 2, q + na + 1]))
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = P
	arr[Mesh.ARRAY_NORMAL] = N
	arr[Mesh.ARRAY_INDEX] = I
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = Stage.floor_mat("mato", {"col": o.get("cor", Color("#5d7040")), "col2": o.get("cor2", Color("#83874f"))})
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w.add_child(mi)


## Cerca de mourões e duas réguas, acompanhando o terreno, com uma porteira aberta no meio de cada lado comprido.
static func _cerca(w: Node3D, r: Rect2, y: Callable, evita: Array) -> void:
	var b := Build.new()
	b.color(Color("#8b7355"), 0.9).mat("madeira")
	var cantos := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for k in 4:
		var a: Vector2 = cantos[k]
		var e: Vector2 = cantos[(k + 1) % 4]
		var n := maxi(2, int(a.distance_to(e) / 2.8))
		var ant := Vector3.INF
		for i in n + 1:
			var q := a.lerp(e, i / float(n))
			var fecha := absf(i / float(n) - 0.5) * a.distance_to(e) < 5.0
			for z: Rect2 in evita:
				if z.has_point(q):
					fecha = true
			if fecha:
				ant = Vector3.INF
				continue
			var p := Vector3(q.x, y.call(q.x, q.y), q.y)
			b.cyl(p - Vector3.UP * 0.2, p + Vector3.UP * 1.18, 0.062, 7)
			if ant != Vector3.INF:
				for h: float in [0.52, 0.98]:
					b.beam(ant + Vector3.UP * h, p + Vector3.UP * h, 0.035, 0.105)
			ant = p
	w.add_child(b.node())


## Casa de sítio com varanda, galpão, silo e um renque de árvores.
static func _sitio(w: Node3D, p: Vector3, yaw: float, rg: RandomNumberGenerator) -> void:
	var b := Build.new()
	var parede := Color.html(["#e8e0cf", "#d9c9ae", "#c9d2d4"][rg.randi() % 3])
	b.color(parede, 0.85)
	b.box(Vector3(0, 1.6, 0), Vector3(11, 3.4, 7))
	b.color(Color("#8c4a36"), 0.85)
	b.at(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, 3.2, 0)))
	b.prism(PackedVector2Array([Vector2(-4.4, 0), Vector2(4.4, 0), Vector2(0, 2.5)]), -6.1, 6.1)
	b.at(Transform3D.IDENTITY)
	b.color(Color("#6c5a48"), 0.8)
	b.box(Vector3(0, 2.7, 5.0), Vector3(11, 0.14, 3.0), Basis(Vector3.RIGHT, 0.16))
	for i in 5:
		b.cyl(Vector3(-5.2 + i * 2.6, 0, 6.2), Vector3(-5.2 + i * 2.6, 2.5, 6.2), 0.08, 6)
	b.color(Color("#2b3a44"), 0.2)
	for x: float in [-3.6, -1.4, 3.6]:
		b.box(Vector3(x, 1.8, 3.52), Vector3(1.1, 1.2, 0.06))
	b.color(Color("#5a3c28"), 0.8)
	b.box(Vector3(1.3, 1.1, 3.52), Vector3(1.0, 2.2, 0.06))
	b.color(Color("#9a3f34"), 0.85)
	b.box(Vector3(21, 2.6, -4), Vector3(12, 5.4, 9))
	b.color(Color("#8f9499"), 0.5)
	b.at(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(21, 5.2, -4)))
	b.prism(PackedVector2Array([Vector2(-5.2, 0), Vector2(5.2, 0), Vector2(3.2, 2.4), Vector2(0, 3.4), Vector2(-3.2, 2.4)]), -6.4, 6.4)
	b.at(Transform3D.IDENTITY)
	b.color(Color("#c3c8cc"), 0.35)
	b.lathe(Vector3(31, -0.3, -4), [[2.2, 0.0], [2.2, 9.5], [1.6, 11.0], [0.0, 11.7]], 16)
	var n := b.node()
	n.transform = Transform3D(Basis(Vector3.UP, yaw), p)
	w.add_child(n)
	var t: Array = []
	for i in 7:
		t.append(n.transform * Vector3(-14.0 - (i % 2) * 5.0, 0, -14.0 + i * 5.0))
	Arvores.planta(w, t, "arvore", 13)


## Vila do evento: tendas de ponta em duas fileiras, mesas, gente circulando, bandeirolas e barracas de comida.
static func vila(w: Node3D, p: Vector3, yaw: float, sd := 5, n := 6) -> void:
	if not Sport.draw_anim:
		return
	var rg := RandomNumberGenerator.new()
	rg.seed = sd * 17
	var t := Transform3D(Basis(Vector3.UP, yaw), p)
	var b := Build.new()
	var pe: Array = []
	var sentada: Array = []
	var cores := [Color.WHITE, Stage.TEAL, Color.WHITE, Stage.CORAL, Color.WHITE, Stage.GOLD, Color.WHITE, Stage.VIOLET]
	for i in n:
		var fila := i % 2
		var x := (i / 2 - (n / 2 - 1) * 0.5) * 6.4
		var q := t * Transform3D(Basis(Vector3.UP, 0.0 if fila == 0 else PI), Vector3(x, 0, -5.2 if fila == 0 else 5.2))
		PropsPrecisao.tent(b, q, cores[(i + sd) % cores.size()], 4.6)
		if i % 3 == 0:
			sentada.append_array(Props.table(b, q * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, 0.4)), 2.6, {}))
		else:
			b.color(Color("#e9e4d8"), 0.8)
			b.box(q * Vector3(0, 0.5, 1.2), Vector3(3.6, 1.0, 0.7), q.basis)
			pe.append(q * Transform3D(Basis(Vector3.UP, 0.0), Vector3(rg.randf_range(-1.0, 1.0), 0, 0.2)))
		for k in 3:
			pe.append(q * Transform3D(Basis(Vector3.UP, PI + rg.randf_range(-0.6, 0.6)), Vector3(rg.randf_range(-2.0, 2.0), 0, rg.randf_range(2.4, 4.2))))
	for i in 5:
		pe.append(t * Transform3D(Basis(Vector3.UP, rg.randf() * TAU), Vector3(rg.randf_range(-n * 1.7, n * 1.7), 0, rg.randf_range(-0.6, 0.6))))
	# varal de bandeirolas de uma fileira à outra
	for i in int(n / 2.0) + 1:
		var x := (i - n * 0.25) * 6.4
		var a := t * Vector3(x, 3.6, -3.0)
		var c := t * Vector3(x, 3.6, 3.0)
		var ant := a
		for k in range(1, 13):
			var u := k / 12.0
			var q := a.lerp(c, u) - Vector3.UP * 0.55 * sin(u * PI)
			b.color(Color("#d8d8d4"), 0.6)
			b.cyl(ant, q, 0.008, 4)
			b.color(cores[(k + i) % 7 + 1] if (k + i) % 7 + 1 < cores.size() else Stage.CORAL, 0.8).mat("lona")
			b.tri(ant.lerp(q, 0.15), ant.lerp(q, 0.85), ant.lerp(q, 0.5) - Vector3.UP * 0.30)
			b.tri(ant.lerp(q, 0.85), ant.lerp(q, 0.15), ant.lerp(q, 0.5) - Vector3.UP * 0.30)
			ant = q
	w.add_child(b.node())
	Props.people(w, pe, false, sd + 60)
	Props.people(w, sentada, true, sd + 61)
	Stage.flags(w, t * Vector3(-n * 1.6 - 3.0, 0, -7.5), t.basis * Vector3(0, 0, 3.0), ["BRA", "JPN", "FRA", "USA", "KEN"], 7.5)


## Quarteirão em volta de uma praça de provas: rua com carros e postes dos quatro lados, prédios com loja no térreo na
## primeira fila, outros mais altos atrás e a silhueta da cidade ao longe. `r` é a praça inteira, com arquibancadas.
## o: lados = quais têm prédio (0 fundo, 1 direita, 2 frente, 3 esquerda), sd, longe (distância da silhueta).
static func cidade(w: Node3D, r: Rect2, o: Dictionary = {}) -> void:
	if not Sport.draw_anim:
		return
	var sd := int(o.get("sd", 5))
	var rg := RandomNumberGenerator.new()
	rg.seed = sd
	var y0 := float(o.get("y", -0.10))
	var q := Stage.quality
	var chao := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(760, 760)
	chao.mesh = pm
	chao.material_override = Stage.floor_mat("asfalto", {"col": Color("#6a6a69"), "col2": Color("#5b5b5a")})
	chao.position = Vector3(r.get_center().x, y0 - 0.06, r.get_center().y)
	chao.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w.add_child(chao)
	var pal := [Color("#e8d8bc"), Color("#d89a78"), Color("#f0ece4"), Color("#b8c8d0"), Color("#e0b868"), Color("#c87860"), Color("#a8bca0"), Color("#d8c0a8"), Color("#c9d2b8"), Color("#e6c7c0")]
	var c := r.get_center()
	for lado: int in o.get("lados", [0, 1, 2, 3]):
		# sistema do lado: x ao longo da rua, z para longe da praça
		var ang: float = [PI, PI * 0.5, 0.0, -PI * 0.5][lado]
		var fundo := (r.size.y if lado % 2 == 0 else r.size.x) * 0.5
		var comp := (r.size.x if lado % 2 == 0 else r.size.y) + 34.0
		var t := Transform3D(Basis(Vector3.UP, ang), Vector3(c.x, y0, c.y))
		ArchOut.street(w, t * Vector3(-comp * 0.5, 0, fundo + 5.0), t * Vector3(comp * 0.5, 0, fundo + 5.0), sd + lado, 8.0)
		var b := Build.new()
		var x := -comp * 0.5 - 6.0
		var n := 0
		while x < comp * 0.5 + 6.0:
			var dw := rg.randf_range(10.0, 16.0)
			var dd := rg.randf_range(10.0, 14.0)
			var hh := rg.randf_range(10.0, 25.0)
			var frente := Basis(Vector3.UP, ang) * Basis(Vector3.UP, PI * 0.5)
			var p := t * Vector3(x + dw * 0.5, 0.05, fundo + 13.5 + dd * 0.5)
			ArchCity.building(b, Transform3D(frente, p), dw, dd, hh, pal[rg.randi() % pal.size()], rg, q)
			if rg.randf() < 0.85:
				var hb := hh + rg.randf_range(8.0, 30.0)
				ArchCity.back_building(b, Transform3D(frente, t * Vector3(x + dw * 0.5, -0.5, fundo + 13.5 + dd + rg.randf_range(14.0, 20.0))), dw * rg.randf_range(0.8, 1.05), 12.0, hb, pal[rg.randi() % pal.size()].darkened(0.08), rg)
			x += dw + (0.4 if rg.randf() < 0.82 else 7.0)
			n += 1
			if n % 5 == 0:
				w.add_child(b.node())
				b = Build.new()
		w.add_child(b.node())
		# árvores da calçada em frente aos prédios
		var arv: Array = []
		var k := -comp * 0.5 + 6.0
		while k < comp * 0.5:
			arv.append(t * Vector3(k, 0.0, fundo + 11.4))
			k += rg.randf_range(12.0, 17.0)
		Arvores.planta(w, arv, str(o.get("especie", "arvore")), sd + 20 + lado)
		var s := Node3D.new()
		s.transform = t * Transform3D(Basis.IDENTITY, Vector3(0, 0, float(o.get("longe", 330.0))))
		s.rotate_object_local(Vector3.UP, PI)
		w.add_child(s)
		Stage.skyline(s, Vector3.ZERO, 620.0, 26, sd + lado, 105.0)
