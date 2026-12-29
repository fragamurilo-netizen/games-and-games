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
	Stage.bowl(w, TL + 8, 57.0, 22, {"base": 1.6, "pira": true})
	Stage.boards(w, Vector3(-TL - 8, 0, -56.6), Vector3(TL + 8, 0, -56.6), 1.1, 0)
	Stage.boards(w, Vector3(TL + 8, 0, 56.6), Vector3(-TL - 8, 0, 56.6), 1.1, 2)
	Stage.hills(w)
	Stage.skyline(w, Vector3(60, 0, -360), 520)
	# entorno: esplanada, ruas de acesso e estacionamentos dos dois lados
	Stage.patch(w, "concreto", oval(TL + 8, 57.0 + 46.0), -0.04, {"col": Color("#a9a69c"), "col2": Color("#9a978e")})
	for sg: float in [-1.0, 1.0]:
		ArchOut.street(w, Vector3(-150, 0, sg * 112), Vector3(150, 0, sg * 112), 3 + int(sg))
		ArchOut.parking(w, Vector3(0, 0, sg * 150), Vector2(200, 56), 0.0, 5 + int(sg))
	return r


static func _scoreboard(w: Node3D, p: Vector3, yaw: float) -> void:
	# telão sobre dois pórticos treliçados, com passarela de manutenção atrás
	var b := Build.new()
	var t := Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), p)
	ArchOut.big_screen(w, b, t, 24.0, 9.0)
	b.color(Color(0.74, 0.76, 0.80), 0.45)
	for e: float in [-8.0, 8.0]:
		var top := t * Vector3(e, -4.5, -1.2)
		var foot := Vector3(top.x, 0, top.z)
		for k: Array in [[-0.9, -0.9], [0.9, -0.9], [-0.9, 0.9], [0.9, 0.9]]:
			var q := t.basis * Vector3(float(k[0]), 0, float(k[1]))
			Arch.bar(b, foot + q * 1.6, top + q, 0.12)
		var nl := maxi(2, int(top.y / 3.5))
		for i in nl:
			var u0 := i / float(nl)
			var u1 := (i + 1.0) / nl
			for k in 4:
				var qa := t.basis * Vector3([-0.9, 0.9, 0.9, -0.9][k], 0, [-0.9, -0.9, 0.9, 0.9][k])
				var qb := t.basis * Vector3([0.9, 0.9, -0.9, -0.9][k], 0, [-0.9, 0.9, 0.9, -0.9][k])
				Arch.bar(b, foot.lerp(top, u0) + qa * lerpf(1.6, 1.0, u0), foot.lerp(top, u1) + qb * lerpf(1.6, 1.0, u1), 0.05)
				Arch.bar(b, foot.lerp(top, u1) + qa * lerpf(1.6, 1.0, u1), foot.lerp(top, u1) + qb * lerpf(1.6, 1.0, u1), 0.05)
		b.color(Color(0.45, 0.47, 0.52), 0.85)
		b.box(foot + Vector3.UP * 0.4, Vector3(4.6, 0.8, 4.6), t.basis)
		b.color(Color(0.74, 0.76, 0.80), 0.45)
	w.add_child(b.node())


static func _tiles(o: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/azulejo.gdshader")
	m.set_shader_parameter("ruido", AguaTexturas.mar("ruido"))
	for k: String in o:
		m.set_shader_parameter(k, o[k])
	return m


## Parque aquático: piscina de comprimento L (eixo X) e largura W, borda em y = 0.
## Devolve o material da água. Superfície em y = -0.12.
static func pool(w: Node3D, L: float, W: float, depth := 2.4, o: Dictionary = {}) -> AguaPiscina:
	var ceu := Stage.sky(w, "interno", 30.0)
	var hx := L * 0.5
	var hz := W * 0.5
	var ox := float(o.get("deck_x", 9.0))
	var oz := float(o.get("deck_z", 8.0))
	var tank := Vector4(0, 0, hx, hz)
	var b := Build.new()
	for r: Array in [[-hx - ox, -hz - oz, hx + ox, -hz], [-hx - ox, hz, hx + ox, hz + oz], [-hx - ox, -hz, -hx, hz], [hx, -hz, hx + ox, hz]]:
		b.quad(Vector3(r[0], 0, r[1]), Vector3(r[2], 0, r[1]), Vector3(r[2], 0, r[3]), Vector3(r[0], 0, r[3]))
	w.add_child(b.node(_tiles({"deck": true, "peca": Vector2(0.30, 0.30), "junta": 0.005, "amarra": 0.0, "aspero": 0.55, "tanque": tank,
		"cor": Color("#9fb0ba"), "cor2": Color("#8c9faa"), "rejunte": Color("#6d7c86")}), false))
	b = Build.new()
	for r: Array in [[Vector3(-hx, 0, -hz), Vector3(hx, 0, -hz)], [Vector3(hx, 0, -hz), Vector3(hx, 0, hz)], [Vector3(hx, 0, hz), Vector3(-hx, 0, hz)], [Vector3(-hx, 0, hz), Vector3(-hx, 0, -hz)]]:
		var a: Vector3 = r[0]
		var c: Vector3 = r[1]
		b.quad(a, c, c + Vector3.DOWN * depth, a + Vector3.DOWN * depth)
	b.quad(Vector3(-hx, -depth, -hz), Vector3(hx, -depth, -hz), Vector3(hx, -depth, hz), Vector3(-hx, -depth, hz))
	w.add_child(b.node(_tiles({"cor": Color("#5fbbdf"), "cor2": Color("#3fa3d0"), "rejunte": Color("#bfe0ea")}), false))
	b = Build.new()
	# borda colorida
	b.color(Stage.NAVY, 0.4)
	for r: Array in [[Vector3(-hx, 0.005, -hz - 0.15), Vector3(L + 0.6, 0.03, 0.3)], [Vector3(-hx, 0.005, hz + 0.15), Vector3(L + 0.6, 0.03, 0.3)]]:
		b.box(Vector3(0, 0.005, r[0].z), r[1])
	w.add_child(b.node())
	Stage.arena(w, hx + ox, hz + oz, int(o.get("rows", 13)), {"seat": Color("#1f6fc0"), "seat2": Color("#17c3b2"), "height": 20.0})
	var op := {"sol": ceu["sun"], "ceu": Color(0.55, 0.62, 0.70)}
	op.merge(o.get("agua", {}), true)
	return AguaPiscina.nova(w, Vector2(L, W), Vector3(0, -0.12, 0), op)


## Raia de remo e canoagem: água ao longo de X, com 8 raias de `lane` metros, largada em x = -L e chegada em x = 0.
## o: {k: metros de prova por metro de jogo, caiaque: bool, prova: título do telão}.
## Devolve {agua: Sea, lancha, luz: {red, green}, botas: [suportes de proa da canoagem], placar}.
static func regatta(w: Node3D, L: float, lane: float, sky := "manha", o: Dictionary = {}) -> Dictionary:
	var K := float(o.get("k", 1.0))
	var kay := bool(o.get("caiaque", false))
	var half := 4.0 * lane
	var bank := maxf(56.0, half + 20.0)
	Stage.sky(w, sky, 150.0)
	# lago artificial: ondinha curta de vento lateral, sem carneiro, água verde que fecha em dois metros
	var wm := Sea.make(w, {"alt": 0.045, "comp": 6.5, "dir": PI * 0.72, "vento": Vector2(-2.2, -1.6), "corrente": Vector2.ZERO, "carneiros": 0.0, "mexida": 0.50, "vida": 5.5,
		"fundo": Color("#123c42"), "raso": Color("#3f8582"), "absorve": Vector3(0.95, 0.42, 0.50), "raio": 1500.0, "seed": 5,
		"caixa": Vector4(-L * 1.0 - 290.0, -bank - 9.0, 410.0, bank + 9.0)})
	for sg: float in [-1.0, 1.0]:
		Stage.ground(w, "mato", Vector2(L + 900, 300), Vector3(-L * 0.5 + 60, 0.35, sg * (bank + 150)))
		Stage.ground(w, "concreto", Vector2(L + 300, 5), Vector3(-L * 0.5 + 40, 0.4, sg * (bank + 2.5)))
	Stage.ground(w, "mato", Vector2(400, 700), Vector3(490, 0.34, 0))
	var b := Build.new()
	b.color(Color("#8f8f88"), 0.95)
	for sg: float in [-1.0, 1.0]:
		b.box(Vector3(-L * 0.5 + 60, 0.1, sg * bank), Vector3(L + 700, 0.7, 0.5))
	b.box(Vector3(290, 0.1, 0), Vector3(0.6, 0.7, bank * 2.0 + 18.0))
	# boias de 10 em 10 m: vermelhas nos primeiros 100 m e nos últimos 250 m da prova, laranja a cada marca de distância
	var mark := 100.0 if kay else 500.0
	for k in 9:
		var z := (k - 4) * lane
		var x := 40.0
		while x > -L - 12:
			var real := (x + L) * K
			var c := Color("#ffc83d") if k % 2 else Color("#f4f4f4")
			if x > 0.0 or real < 100.0 or real > L * K - 250.0:
				c = Color("#ff4a3e")
			var big := x <= 0.0 and x > -L + 1.0 and absf(fposmod(real + mark * 0.5, mark) - mark * 0.5) < 5.0 * K
			if big:
				c = Color("#ff8a1e")
			b.color(c, 0.5).mat("plastico")
			b.ball(Vector3(x, 0.05, z), 0.26 if big else 0.16, 14)
			if big:
				b.color(Color("#f4f4f4"), 0.5).mat("plastico")
				b.ring(Vector3(x, 0.05, z), 0.258, 0.012, Vector3.UP, 20, 6)
			x -= 10.0
	PropsRaias.finish_line(b, half, lane)
	# largada: pontão, quem segura os barcos e torre do alinhador com semáforo
	var stern := -L - (2.6 if kay else 4.0)
	var holders := PropsRaias.start_pontoon(b, stern, lane, -bank)
	var botas: Array = []
	if kay:
		for k in 8:
			var g := Build.new()
			g.color(Color("#ffc83d"), 0.5)
			for s: float in [-1.0, 1.0]:
				g.box(Vector3(0.3, 0.1, 0.13 * s), Vector3(0.55, 0.2, 0.03), Basis(Vector3.UP, 0.25 * s))
			g.color(Color("#3a4058"), 0.6)
			g.box(Vector3(0.75, -0.02, 0), Vector3(0.4, 0.16, 0.6))
			var n := g.node()
			n.position = Vector3(-L + 2.45, 0, (k - 3.5) * lane)
			w.add_child(n)
			botas.append(n)
	else:
		Props.people(w, holders, true, 51)
	for k in 8:
		var z := (k - 3.5) * lane
		Stage.label(w, str(k + 1), Vector3(stern - 2.64, 0.78, z + 0.75), 0.6, Color.WHITE, Vector3(0, 90, 0), "numero")
	var luz := PropsRaias.starter_hut(w, Vector3(-L - 1.0, 0, -half - 5.5))
	# placas de distância dos dois lados
	var dd := mark
	while dd < L * K - 1.0:
		for sg: float in [-1.0, 1.0]:
			PropsRaias.dist_sign(w, b, Vector3(-L + dd / K, 0, sg * (half + 4.0)), "%d" % int(dd))
		dd += mark
	# chegada: torre, arquibancadas, câmeras e telão flutuante
	PropsRaias.boarding_dock(b, Vector3(-L * 0.5, 0, -bank + 2.0))
	Props.people(w, [Props.cam_tower(b, Props.facing(Vector3(12, 0.4, -bank - 1.6), Vector3(0, 0, 0)), 3.0, 2.2), Props.tv_cam(b, Props.facing(Vector3(-L - 9.0, 0.4, -bank - 1.5), Vector3(-L, 0, 0)))], false, 5)
	w.add_child(b.node())
	PropsRaias.finish_tower(w, Vector3(0, 0.4, -bank - 5.0))
	var placar := PropsRaias.floating_board(w, Vector3(-34.0, 0, -half - 9.0), str(o.get("prova", "FINAL")).to_upper() + " · FINAL")
	var lancha := PropsRaias.launch_boat(w)
	lancha.position = Vector3(-L - 26.0, 0, 0)
	Stage.stand(w, Vector3(-75, 0.4, -bank - 8.0), Vector3(-6, 0.4, -bank - 8.0), 14, {"base": 1.2, "inv": true})
	Stage.stand(w, Vector3(8, 0.4, -bank - 8.0), Vector3(60, 0.4, -bank - 8.0), 14, {"base": 1.2, "inv": true, "seed": 9})
	Stage.boards(w, Vector3(-120, 0.45, -bank - 1.2), Vector3(65, 0.45, -bank - 1.2), 1.1, 1)
	PropsRaias.boathouse(w, Vector3(-L * 0.5, 0.36, -bank - 22.0))
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var t: Array = []
	for i in 260:
		var x := r.randf_range(-L - 250, 330)
		var sg := -1.0 if r.randf() < 0.62 else 1.0
		var z := sg * (bank + r.randf_range(12, 94))
		if sg < 0 and x > -90 and x < 75:
			z -= 28
		if sg < 0 and absf(x + L * 0.5) < 26.0:
			z -= 34
		t.append(Vector3(x, 0.35, z))
	Stage.trees(w, t.slice(0, 150), "arvore", 3)
	Stage.trees(w, t.slice(150), "pinheiro", 4)
	Stage.hills(w, 520.0, 95.0, Color("#6f8f66"), 8, "serra")
	var cd := ["BRA", "USA", "JPN", "GBR", "GER", "FRA", "AUS", "ITA", "CAN", "CHN"]
	Stage.flags(w, Vector3(14, 0.4, -bank - 1.0), Vector3(4, 0, 0), cd, 8.0)
	return {"agua": wm, "lancha": lancha, "luz": luz, "botas": botas, "placar": placar}


## Estrada por uma Curve3D: asfalto, acostamento, terreno que acompanha a altura, árvores, casas,
## grades com público no fim. o: {w, cidade, inicio_publico, sd, margem}
static func road(w: Node3D, c: Curve3D, o: Dictionary = {}) -> void:
	var W := float(o.get("w", 9.0)) * 0.5
	var L := c.get_baked_length()
	var n := int(L / 3.0)
	var city := bool(o.get("cidade", false))
	var SW := 4.6 if city else 3.0              # largura da calçada (ou do acostamento)
	var strips := [[-W, W, 0.0, 0.0, "asfalto"], [-W - SW, -W, 0.05, 0.05, "concreto" if city else "mato"], [W, W + SW, 0.05, 0.05, "concreto" if city else "mato"], [-55.0, -W - SW, -1.0, 0.05, "mato"], [W + SW, 55.0, 0.05, -1.0, "mato"]]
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
		if mar and x0 == W + SW:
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
		if kind == "mato":
			Stage.grass3d(mi, 0.10 if absf(x0) < W + 4.0 and absf(x1) < W + 4.0 else 0.16)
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
	# postes de luz alternados dos dois lados (na cidade, mais juntos)
	var lp := Build.new()
	var gap := 8 if city else 22
	for i in range(2, n, gap):
		var A: Transform3D = P[i]
		var sg := 1.0 if (i / gap) % 2 == 0 else -1.0
		if mar and sg > 0.0:
			sg = -1.0
		var fd := A.basis.x * sg
		ArchOut.lamp_post(lp, A * Vector3(-sg * (W + 2.2), 0.05, 0), 8.5, atan2(fd.z, fd.x))
	w.add_child(lp.node(null, true))
	var r := RandomNumberGenerator.new()
	r.seed = int(o.get("sd", 3))
	var near := func(p: Vector3, d: float) -> bool:
		return Vector2(p.x, p.z).distance_to(Vector2(c.get_closest_point(p).x, c.get_closest_point(p).z)) < d
	var tr: Array = []
	for i in int(L / 7.0):
		var t: Transform3D = P[r.randi() % (n + 1)]
		var sg := -1.0 if r.randf() < 0.5 or mar else 1.0
		var off := r.randf_range(W + SW + 1.5, 34.0)
		var p := t.origin - t.basis.x * off * sg
		if near.call(p, W + SW + 1.0):
			continue
		p.y = lerpf(t.origin.y, minf(t.origin.y - 0.5, t.origin.y * 0.25), (off - W - SW) / (55.0 - W - SW))
		tr.append(p)
	Stage.trees(w, tr, "palmeira" if mar else "arvore", 5)
	if mar:
		var pl: Array = []
		for i in range(0, n, 8):
			pl.append(P[i] * Vector3(-W - 5.0, 0.0, 0))
		Stage.trees(w, pl, "palmeira", 9)
	if city:
		_city(w, P, W, mar, r, near)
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
			ArchCity.barrier(g, p0, p1, Stage._mute([Stage.NAVY, Stage.CORAL, Stage.TEAL, Stage.VIOLET][(i / 4) % 4]), s > from, Stage.quality >= 2)
			for row in 2:
				for k in 5:
					var q := p0.lerp(p1, (k + r.randf()) / 5.0) - A.basis.x * sg * (0.45 + row * 0.6)
					q.y += 0.55 + row * 0.12
					var fd := A.basis.x * sg
					seats.append(Transform3D(Basis(Vector3.UP, atan2(fd.x, fd.z)), q))
	w.add_child(g.node(null, true))
	Stage.crowd(w, seats, 0.95, 4, true)


## Cidade ao longo da rua: prédios de fachada completa dos dois lados (um só na orla), segunda fila ao fundo,
## mobília de calçada, galhardetes nos postes e faixas de pedestres. P: quadros da rua a cada 3 m.
static func _city(w: Node3D, P: Array, W: float, mar: bool, r: RandomNumberGenerator, near: Callable) -> void:
	var q := Stage.quality
	var n := P.size() - 1
	var pal := [Color("#e8d8bc"), Color("#d89a78"), Color("#f0ece4"), Color("#b8c8d0"), Color("#e0b868"), Color("#c87860"), Color("#a8bca0"), Color("#d8c0a8"), Color("#c9d2b8"), Color("#e6c7c0")]
	for sg: float in ([-1.0] if mar else [-1.0, 1.0]):
		var h := Build.new()
		var cnt := 0
		var i := 3
		var last := Vector3(1e9, 0, 0)
		var lastw := 0.0
		while i < n - 2:
			var t: Transform3D = P[i]
			var dw := r.randf_range(9.0, 15.0)
			var dd := r.randf_range(9.0, 13.0)
			var hh := r.randf_range(8.0, 26.0)
			var set := r.randf_range(0.6, 2.4)
			var p := t.origin - t.basis.x * sg * (W + 4.6 + set + dd * 0.5)
			if near.call(p, W + 4.4 + dd * 0.5) or p.distance_to(last) < (dw + lastw) * 0.5 + 0.8:
				i += 1
				continue
			var col: Color = pal[r.randi() % pal.size()]
			var yaw := atan2(t.basis.z.x, t.basis.z.z) + (0.0 if sg > 0.0 else PI)
			ArchCity.building(h, Transform3D(Basis(Vector3.UP, yaw), p + Vector3(0, -0.15, 0)), dw, dd, hh, col, r, q)
			# segunda fila, mais alta, para a rua não ficar com um prédio só de fundo
			if q >= 1 and r.randf() < 0.75:
				var hb := hh + r.randf_range(4.0, 16.0)
				var pb := p - t.basis.x * sg * (dd * 0.5 + r.randf_range(9.0, 14.0))
				if not near.call(pb, W + 12.0):
					ArchCity.back_building(h, Transform3D(Basis(Vector3.UP, yaw), pb + Vector3(0, -1.2, 0)), dw * r.randf_range(0.8, 1.1), 11.0, hb, pal[r.randi() % pal.size()].darkened(0.06), r)
			last = p
			lastw = dw
			cnt += 1
			i += maxi(1, int(dw / 3.0 * 0.5))
			# um pedaço de malha a cada seis prédios: o que está fora da câmera não é desenhado
			if cnt % 6 == 0:
				w.add_child(h.node())
				h = Build.new()
		w.add_child(h.node())
	# calçada: mobília, galhardetes nos postes e faixa de pedestres de tempos em tempos
	var f := Build.new()
	var cols := [Stage.CORAL, Stage.TEAL, Stage.GOLD, Stage.VIOLET]
	var k := 0
	for i in range(5, n - 2, 4):
		var A: Transform3D = P[i]
		for sg: float in ([-1.0] if mar else [-1.0, 1.0]):
			k += 1
			var kind := [0, 5, 1, 6, 0, 2, 5, 3, 0, 7, 5, 4][(k * 5 + i) % 12] as int
			if q < 1 and kind > 3:
				continue
			var fx := Transform3D(Basis(-A.basis.x * sg, Vector3.UP, -A.basis.z * sg), A * Vector3(-sg * (W + 3.6), 0.05, 0))
			ArchCity.furniture(f, fx, kind, Stage._mute(cols[k % 4]))
		if i % 60 == 1:
			ArchCity.crosswalk(f, A, W)
	for i in range(2, n, 8):
		var A: Transform3D = P[i]
		var sg := 1.0 if (i / 8) % 2 == 0 else -1.0
		if mar:
			sg = -1.0
		ArchCity.pole_banner(f, A * Vector3(-sg * (W + 2.2), 0.05, 0), A.basis.z, Stage._mute(cols[(i / 8) % 4]))
	w.add_child(f.node())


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
	Arch.hall(w, ArchOut.oval_nodes(VL + 1, VR + 9.5, 18 if Stage.quality >= 2 else 12), 13 * 0.82 + 3.2, 5.6 - 0.35 + 13 * 0.42, 19.5, 29.5, VL + 1)
	Stage.boards(w, Vector3(VL + 6, 0, -17), Vector3(-VL - 6, 0, -17), 1.0, 0, true)


# ------------------------------------------------------------------ beisebol e softbol

## Distância da cerca na direção ang (radianos, 0 = campo central).
static func fence(ang: float, line: float, center: float) -> float:
	return center - (center - line) * pow(minf(absf(ang) / (PI / 4.0), 1.0), 1.6)


static func polar(ang: float, r: float) -> Vector3:
	return Vector3(cos(ang) * r, 0, sin(ang) * r)


## Campo de beisebol: a casa fica na origem e o arremessador em +X. o: base, mound, line, center, wall, terra.
static func diamond(w: Node3D, o: Dictionary, sky := "dia") -> void:
	var B: float = o["base"]
	var R: float = o["mound"]
	var ln: float = o["line"]
	var ct: float = o["center"]
	var wall: float = o["wall"]
	var soft: bool = o.get("soft", false)
	var K := B / 27.43
	Stage.sky(w, sky, -52.0)
	Stage.ground(w, "mato", Vector2(1400, 1400), Vector3(60, -0.05, 0))
	Stage.ground(w, "grama", Vector2(ct + 60, ct * 1.7), Vector3(ct * 0.5 - 8.0, 0, 0), {"col": Color("#3f7430"), "col2": Color("#4b8437"), "corte": 1, "dir": Vector2(0.7071, 0.7071)})
	var clay := {"col": Color("#96694a"), "col2": Color("#87593c"), "rel_m": 0.9, "rel_k": 0.32, "rel_a": 0.2}
	# faixa de aviso junto à cerca
	var ring := PackedVector2Array()
	var N := 40
	for i in N + 1:
		var a := lerpf(-PI / 4 - 0.05, PI / 4 + 0.05, i / float(N))
		var p := polar(a, fence(a, ln, ct) + 0.4)
		ring.append(Vector2(p.x, p.z))
	for i in N + 1:
		var a := lerpf(PI / 4 + 0.05, -PI / 4 - 0.05, i / float(N))
		var p := polar(a, fence(a, ln, ct) - 4.2 * K - 0.5)
		ring.append(Vector2(p.x, p.z))
	Stage.patch(w, "terra", ring, 0.012, clay)
	# terra do diamante: arco de 29 m a partir do montinho
	var arc := PackedVector2Array([Vector2(-1.6, 0) * K])
	var ra := 28.9 * K
	for i in 33:
		var a := lerpf(-PI * 0.62, PI * 0.62, i / 32.0)
		var p := Vector2(R + cos(a) * ra, sin(a) * ra)
		p.y = clampf(p.y, -maxf(p.x, 0.0) - 1.6, maxf(p.x, 0.0) + 1.6)
		arc.append(p)
	Stage.patch(w, "terra", arc, 0.016, clay)
	if not soft:
		var g := 2.3 * K
		var c := B * 0.7071
		var sq := PackedVector2Array([Vector2(4.6, 0), Vector2(c - g * 0.4, -c + 4.0), Vector2(c + g * 0.2, -c + 4.0), Vector2(2.0 * c - 4.6, 0), Vector2(c + g * 0.2, c - 4.0), Vector2(c - g * 0.4, c - 4.0)])
		Stage.patch(w, "grama", sq, 0.024, {"col": Color("#417a32"), "col2": Color("#4d8839"), "corte": 1, "dir": Vector2(0.7071, 0.7071), "scale": 0.5})
	var circ := func(cx: float, r: float) -> PackedVector2Array:
		var out := PackedVector2Array()
		for i in 28:
			out.append(Vector2(cx + cos(TAU * i / 28) * r, sin(TAU * i / 28) * r))
		return out
	Stage.patch(w, "terra", circ.call(0.3, 3.96 * K + 0.6), 0.030, clay)
	var b := Build.new()
	if soft:
		Stage.lines(w, [["c", R, 0, 2.44]], 0.08, Color.WHITE, 0.034)
	else:
		# montinho de 25 cm com degrau suave
		b.color(Color("#96694a"), 0.95)
		b.lathe(Vector3(R - 0.45, 0, 0), [[2.74, 0.02], [2.0, 0.12], [1.2, 0.22], [0.8, 0.25], [0.0, 0.25]], 28)
	b.color(Color("#f6f6f2"), 0.7)
	var py := 0.045 if soft else 0.26
	b.box(Vector3(R, py, 0), Vector3(0.152, 0.03, 0.61))
	# casa: pentágono de borracha
	var hp := Build.new()
	hp.color(Color("#f8f8f5"), 0.6)
	hp.at(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO))
	hp.prism(PackedVector2Array([Vector2(0.43, -0.216), Vector2(0.43, 0.216), Vector2(0.216, 0.216), Vector2(0.0, 0.0), Vector2(0.216, -0.216)]), -0.05, -0.032)
	w.add_child(hp.node(null, false))
	for q: Vector3 in [Vector3(B * 0.7071, 0, B * 0.7071), Vector3(B * 1.4142, 0, 0), Vector3(B * 0.7071, 0, -B * 0.7071)]:
		b.box(q + Vector3(0, 0.055, 0), Vector3(0.38, 0.09, 0.38), Basis(Vector3.UP, PI / 4))
	# linhas de cal
	var L: Array = []
	for s: float in [-1.0, 1.0]:
		L.append(["l", 0.75, s * 0.75, ln * 0.7071 - 0.4, s * (ln * 0.7071 - 0.4)])
		L.append(["r", -0.7, s * 0.37, 1.13, s * 1.59])
	L += [["l", -0.7, -0.55, -2.4, -0.55], ["l", -0.7, 0.55, -2.4, 0.55], ["l", -2.4, -0.55, -2.4, 0.55]]
	Stage.lines(w, L, 0.09, Color(0.97, 0.97, 0.95), 0.037)
	# cerca acolchoada, faixa amarela em cima e postes
	for i in N:
		var a0 := lerpf(-PI / 4, PI / 4, i / float(N))
		var a1 := lerpf(-PI / 4, PI / 4, (i + 1) / float(N))
		var p0 := polar(a0, fence(a0, ln, ct))
		var p1 := polar(a1, fence(a1, ln, ct))
		b.color(Color("#1d4a34"), 0.8)
		b.quad(p1, p1 + Vector3.UP * wall, p0 + Vector3.UP * wall, p0)
		b.color(Color("#ffd23d"), 0.5)
		b.tube([p0 + Vector3.UP * wall, p1 + Vector3.UP * wall], 0.06, 6)
		if i % 5 == 2:
			Stage.boards(w, p0 + Vector3(0, 0.55, 0) - p0.normalized() * 0.12, p1 + Vector3(0, 0.55, 0) - p1.normalized() * 0.12, wall * 0.42, i)
	for s: float in [-1.0, 1.0]:
		var p := polar(s * PI / 4, ln)
		b.color(Color("#ffd23d"), 0.4)
		b.cyl(p, p + Vector3.UP * 13.0 * K, 0.10, 8)
	# fundo escuro atrás do montinho, para o batedor enxergar a bola
	var bk := ct + 7.0
	b.color(Color("#16352a"), 0.95)
	b.box(Vector3(bk, 4.5 * K + 1.0, 0), Vector3(0.4, 9.0 * K + 2.0, 26 * K))
	# muro e rede atrás da casa
	b.color(Color("#0b1437"), 0.7)
	var bs := 15.0 * K + 2.0
	var side := ln * 0.62
	var u := Vector3(0.7071, 0, 0.7071)
	var pr := [u * side + Vector3(-0.7071, 0, 0.7071) * 13.0 * K, Vector3(-bs * 0.55, 0, bs * 0.72), Vector3(-bs, 0, bs * 0.25), Vector3(-bs, 0, -bs * 0.25), Vector3(-bs * 0.55, 0, -bs * 0.72), Vector3(0.7071, 0, -0.7071) * side + Vector3(-0.7071, 0, -0.7071) * 13.0 * K]
	for i in 5:
		var p0: Vector3 = pr[i]
		var p1: Vector3 = pr[i + 1]
		b.quad(p1, p1 + Vector3.UP * 1.0, p0 + Vector3.UP * 1.0, p0)
		var dr := (p1 - p0).normalized()
		var bkv := Vector3(-dr.z, 0, dr.x) * -1.0
		if i in [1, 2, 3]:
			b.color(Color("#2a2f3c"), 0.5)
			b.cyl(p0, p0 + Vector3.UP * 9.0, 0.09, 7)
			b.cyl(p1, p1 + Vector3.UP * 9.0, 0.09, 7)
			b.color(Color("#0b1437"), 0.7)
			var nt := Stage.net(w, p0 + Vector3.UP * 1.0, p1 + Vector3.UP * 1.0, 8.0, 0.18, 0.05, Color(0.12, 0.13, 0.16), 0.0)
			nt.set_process(false)
		Stage.stand(w, p1 + bkv * 1.5, p0 + bkv * 1.5, 14 if not soft else 10, {"seed": i + 2, "base": 1.6, "seat": Stage.TEAL, "seat2": Stage.NAVY, "teto": true})
	# bancos de reservas cobertos: fosso rebaixado, mureta acolchoada, banco com encosto, cobertura em balanço
	for s: float in [-1.0, 1.0]:
		var d := Vector3(0.7071, 0, s * 0.7071)
		var nrm := Vector3(-0.7071, 0, s * 0.7071)
		var c := d * 19.0 * K + nrm * 11.2 * K
		var bz := Basis(Vector3.UP, atan2(nrm.x, nrm.z))
		var wl := 15.0 * K
		b.at(Transform3D(bz, c))
		b.color(Color("#0b1437"), 0.7)
		b.box(Vector3(0, 1.25, 1.75), Vector3(wl, 2.5, 0.16))
		for e: float in [-1.0, 1.0]:
			b.box(Vector3(e * wl * 0.5, 1.25, 0.6), Vector3(0.16, 2.5, 2.4))
		# cobertura com testeira, calha e pilares
		b.color(Color("#16204a"), 0.6)
		b.box(Vector3(0, 2.56, 0.45), Vector3(wl + 0.5, 0.14, 3.0), Basis(Vector3.RIGHT, 0.06))
		b.color(Color("#ffd23d"), 0.5)
		b.box(Vector3(0, 2.43, -1.03), Vector3(wl + 0.5, 0.26, 0.06))
		b.color(Color(0.80, 0.82, 0.86), 0.35)
		var np := maxi(3, int(wl / 3.2))
		for k in np + 1:
			var x := -wl * 0.5 + wl * k / np
			b.cyl(Vector3(x, 0, -0.95), Vector3(x, 2.4, -0.95), 0.045, 6)
		# mureta acolchoada e corrimão
		b.color(Color("#1d4a34"), 0.8)
		b.box(Vector3(0, 0.5, -1.0), Vector3(wl, 1.0, 0.14))
		b.color(Color("#ffd23d"), 0.4)
		b.cyl(Vector3(-wl * 0.5, 1.03, -1.0), Vector3(wl * 0.5, 1.03, -1.0), 0.04, 6)
		# banco de madeira com encosto, prateleira de capacetes e bebedouro
		b.color(Color("#a8845c"), 0.7)
		b.box(Vector3(0, 0.45, 1.2), Vector3(wl * 0.88, 0.07, 0.45))
		b.box(Vector3(0, 0.85, 1.48), Vector3(wl * 0.88, 0.5, 0.06))
		b.color(Color("#5c6270"), 0.6)
		for k in np + 1:
			b.box(Vector3(-wl * 0.44 + wl * 0.88 * k / np, 0.22, 1.2), Vector3(0.06, 0.44, 0.4))
		b.color(Color("#3a4058"), 0.6)
		b.box(Vector3(0, 1.9, 1.55), Vector3(wl * 0.88, 0.05, 0.3))
		for k in int(wl / 0.6):
			b.color([Color("#c8342c"), Color("#2457c8"), Color("#e8e4d8")][k % 3], 0.4)
			b.ball(Vector3(-wl * 0.42 + k * 0.6, 2.03, 1.55), 0.12, 8, Vector3(1, 0.85, 1.1))
		b.color(Color("#e8842c"), 0.5)
		b.lathe(Vector3(wl * 0.47, 0.0, 0.2), [[0.2, 0.0], [0.2, 0.75], [0.22, 0.78], [0.22, 1.2], [0.0, 1.25]], 12)
		b.at(Transform3D.IDENTITY)
	# torres de iluminação em volta do campo
	for tw: Array in [[-PI * 0.80, bs + 24.0], [PI * 0.80, bs + 24.0], [-PI * 0.36, ln + 22.0], [PI * 0.36, ln + 22.0], [-0.09, ct + 20.0], [0.09 + 0.3, ct + 22.0]]:
		ArchOut.light_tower(b, polar(float(tw[0]), float(tw[1])), 40.0, Vector3(ct * 0.35, 0, 0), 8, 5)
	w.add_child(b.node(null, true))
	# arquibancadas atrás da cerca e placar
	var st := 7
	for i in st:
		if i == 3:
			continue
		var a0 := lerpf(PI / 4 - 0.02, -PI / 4 + 0.02, i / float(st))
		var a1 := lerpf(PI / 4 - 0.02, -PI / 4 + 0.02, (i + 1) / float(st))
		var h := polar(a0, fence(a0, ln, ct) + 4.0)
		var g := polar(a1, fence(a1, ln, ct) + 4.0)
		Stage.stand(w, h, g, 9 if not soft else 6, {"seed": i + 11, "base": 3.0, "seat": Stage.CORAL, "seat2": Stage.NAVY, "fill": 0.8})
	_scoreboard(w, polar(0.30, ct + 26.0) + Vector3(0, 13.0, 0), -90.0 - 17.0)
	var pts: Array = []
	var rg := RandomNumberGenerator.new()
	rg.seed = 12
	for i in 90:
		var a := rg.randf_range(-1.15, 1.15)
		pts.append(polar(a, ct + rg.randf_range(28, 80)))
	Stage.trees(w, pts, "palmeira" if soft else "arvore", 6)
	var city := Node3D.new()
	city.position = Vector3(460, 0, -110)
	city.rotation.y = PI / 2
	w.add_child(city)
	Stage.hills(w, 640, 80)
	Stage.skyline(city, Vector3.ZERO, 360.0, 34, 5)
	# atrás das arquibancadas da casa: rua de acesso com postes e estacionamento
	ArchOut.street(w, Vector3(-bs - 34.0, 0, -bs - 30.0), Vector3(-bs - 34.0, 0, bs + 30.0), 4)
	ArchOut.parking(w, Vector3(-bs - 72.0, 0, 0), Vector2(58, 110), 0.0, 8)


## Campo oval de críquete: centro em (cx, 0), corda no raio R, faixa de jogo de x = 0 a x = pl.
static func cricket(w: Node3D, cx: float, R: float, pl: float, sky := "dia") -> void:
	Stage.sky(w, sky, -58.0)
	Stage.ground(w, "mato", Vector2(1400, 1400), Vector3(cx, -0.06, 0))
	var disc := func(r: float, n := 72) -> PackedVector2Array:
		var o := PackedVector2Array()
		for i in n:
			o.append(Vector2(cx + cos(TAU * i / n) * r, sin(TAU * i / n) * r))
		return o
	Stage.patch(w, "grama", disc.call(R + 9.0), 0.0, {"col": Color("#416f2f"), "col2": Color("#4c7d37"), "corte": 1, "scale": 1.5})
	Stage.patch(w, "grama", disc.call(27.4), 0.006, {"col": Color("#497a35"), "col2": Color("#54883e")})
	# faixas de terra batida: a do jogo no meio e as vizinhas mais verdes
	for i: int in [-2, -1, 1, 2]:
		var z := i * 3.6
		Stage.patch(w, "grama", PackedVector2Array([Vector2(-2.2, z - 1.6), Vector2(pl + 2.2, z - 1.6), Vector2(pl + 2.2, z + 1.6), Vector2(-2.2, z + 1.6)]), 0.010, {"col": Color("#6d8748"), "col2": Color("#6d8748"), "alt": 0.008, "cel": 0.011, "corte": 2})
	Stage.patch(w, "terra", PackedVector2Array([Vector2(-2.4, -1.52), Vector2(pl + 2.4, -1.52), Vector2(pl + 2.4, 1.52), Vector2(-2.4, 1.52)]), 0.014, {"col": Color("#c4ab7c"), "col2": Color("#b89d6c"), "rel_m": 1.6, "rel_k": 0.14, "rel_a": 0.12})
	# linhas: boleio (nas estacas), popping (1,22 m à frente) e as de retorno
	var L: Array = []
	for e in 2:
		var x := pl * e
		var s := 1.0 if e == 0 else -1.0
		L.append(["l", x, -1.32, x, 1.32])
		L.append(["l", x + s * 1.22, -1.83, x + s * 1.22, 1.83])
		for k: float in [-1.0, 1.0]:
			L.append(["l", x + s * 1.22, k * 1.32, x - s * 1.22, k * 1.32])
			L.append(["l", x, k * 0.89, x + s * 1.22, k * 0.89])
	Stage.lines(w, L, 0.05, Color(0.97, 0.97, 0.95), 0.020)
	# círculo interno de discos brancos e corda do limite
	var dots: Array = []
	for i in 36:
		dots.append(["d", cx + cos(TAU * i / 36) * 27.4, sin(TAU * i / 36) * 27.4, 0.18])
	Stage.lines(w, dots, 0.05, Color.WHITE, 0.022)
	var b := Build.new()
	for i in 72:
		var a0 := TAU * i / 72
		var a1 := TAU * (i + 1) / 72
		b.color(Color("#f4f4f0") if i % 6 != 0 else Stage.CORAL, 0.7)
		b.tube([Vector3(cx + cos(a0) * R, 0.09, sin(a0) * R), Vector3(cx + cos(a1) * R, 0.09, sin(a1) * R)], 0.10, 6)
	# telas de fundo escuras atrás dos dois lados: a bola branca aparece melhor
	for s: float in [-1.0, 1.0]:
		var x := cx + s * (R + 5.2)
		b.color(Color("#12161f"), 0.95)
		b.box(Vector3(x, 3.2, 0), Vector3(0.3, 5.6, 15.0))
		b.color(Color("#8c93a2"), 0.4)
		for k in 4:
			b.box(Vector3(x + s * 0.5, 0.25, (k - 1.5) * 4.4), Vector3(1.4, 0.5, 0.2))
	w.add_child(b.node(null, true))
	var N := 24
	for i in N:
		var a0 := TAU * i / N
		var a1 := TAU * (i + 1) / N
		if absf(sin((a0 + a1) * 0.5)) < 0.16:
			continue
		var q := func(a: float) -> Vector3: return Vector3(cx + cos(a) * (R + 6.4), 0, sin(a) * (R + 6.4))
		Stage.boards(w, q.call(a0), q.call(a1), 0.95, i)
	var c := Node3D.new()
	c.position = Vector3(cx, 0, 0)
	w.add_child(c)
	Stage.bowl(c, 1.0, R + 9.5, 16, {"base": 1.6, "segs": 20 if Stage.quality >= 2 else 14, "roof": true, "anel2": 0, "teloes": true, "vao": 10.5})
	# seis torres de iluminação, rua de contorno e estacionamento
	var tb := Build.new()
	for k in 6:
		var ta := TAU * (k + 0.5) / 6.0
		ArchOut.light_tower(tb, Vector3(cx + cos(ta) * (R + 44.0), 0, sin(ta) * (R + 44.0)), 52.0, Vector3(cx, 0, 0), 8, 6)
	w.add_child(tb.node())
	ArchOut.street(w, Vector3(cx - R - 60, 0, R + 58), Vector3(cx + R + 60, 0, R + 58), 6)
	ArchOut.parking(w, Vector3(cx, 0, R + 96), Vector2(180, 56), 0.0, 9)
	Stage.hills(w)
	var city := Node3D.new()
	city.position = Vector3(430, 0, 90)
	city.rotation.y = PI / 2
	w.add_child(city)
	Stage.skyline(city, Vector3.ZERO, 380.0, 34, 9)
