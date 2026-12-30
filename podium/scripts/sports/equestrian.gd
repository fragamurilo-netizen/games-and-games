class_name Equestrian
extends Sport
## Hipismo. Saltos: percurso de obstáculos de vara numa arena de areia, contra o tempo concedido.
## Concurso completo: cross-country a galope por obstáculos fixos, dosando o fôlego do cavalo.
## Saltos, empate no primeiro lugar: desempate num percurso curto contra o relógio, como na final individual olímpica.
## Adestramento: reprise de movimentos com nota de 0 a 10 em cada um: ritmo dos cascos, impulsão do cavalo dentro da
## faixa que a figura pede ({y} perna, {x} meia-parada) e transição preparada. O cavalo esquenta, se assusta e pode
## romper a andadura. Cinco juízes, cada um com o seu olho.
## O cavalo segue a linha do percurso sozinho: o jogador cuida do ritmo e da hora de cada salto.

const COATS := ["castanho", "alazao", "tordilho", "zaino", "preto", "branco"]

var kind := "saltos"
var horse: Horse
var footing: Sand
var path := Curve3D.new()
var L := 1.0
var s := 0.0
var v := 0.0
var pace := 6.2                    # ritmo pedido (m/s)
var vmin := 4.6
var vmax := 7.6
var vref := 6.25                   # velocidade do tempo concedido
var fences: Array = []             # {s, h, w, tipo, vara: [nós], feito}
var nxt := 0
var faults := 0.0
var refusals := 0
var clock := 0.0
var allowed := 60.0
var state := "espera"              # espera, percurso, recusa, fim
var energy := 1.0
var jmp: Dictionary = {}           # salto em curso: {t, T, h}
var falling: Array = []            # varas caindo: {n, v, w}
var rival: Array = []              # por pessoa: [faltas, tempo] ou [nota]
var stop_t := 0.0
var recovery_from := 0.0
var recovery_to := 0.0
var bypass := 0.0
var landing := 0.0
var takeoff_queued := false
var last_q := ""
# adestramento
var rh: Rhythm
var moves: Array = []              # {nome, gait, v, d, k, coll}
var mi := 0
var mt := 0.0
var notes: Array = []
var marks: Array = []
var _sum: Array = []
var _cnt: Array = []
var kv := 1.0
var tens := 0.4                    # impulsão: energia do cavalo na mão do cavaleiro, 0 apagado a 1 explodindo
var calor := 1.0                   # quanto este cavalo esquenta
var _imp := 0.0                    # soma da impulsão dentro da faixa no movimento
var meia := 9.0                    # tempo desde a última meia-parada
var prep_ok := false               # a transição para o movimento atual foi preparada
var rompeu := false
var sustos: Array = []             # instantes em que o cavalo se assusta: [t, força, texto]
var juizes: Array = []             # porcentagem de cada um dos cinco juízes
var _bias: Array = []
var _bot_t := 0.0
# desempate dos saltos
var jo := {}                       # {ordem, res: {i: [faltas, tempo]}, vivo}
var s_ini := 0.0                   # onde começa o percurso em disputa


func _setup() -> void:
	kind = str(ev["p"].get("tipo", "saltos"))
	intro_len = 6.0
	hype_base = 0.25
	match kind:
		"adestramento": _arena_dressage()
		"cce": _field()
		_: _arena_jumps()
	L = path.get_baked_length()
	for f: Dictionary in fences:
		var l: Array = []
		for n: Node3D in f["vara"]:
			l.append(n.transform)
		f["pos0"] = l
	var p: Dictionary = people[me]
	horse = Horse.create(COATS[int(p.get("semente", 1)) % COATS.size()], int(p.get("semente", 1)) % 9, Color("#f2f2ee"), Person.col(p["pais"], 0))
	add_child(horse)
	for i in ath.size():
		ath[i].visible = i == me
	var a := A()
	a.get_parent().remove_child(a)
	horse.add_child(a)
	Gear.helmet(a, "hipismo", Color("#15151c"))
	Gear.botas(a)
	Horse.estribos(a)
	if kind == "adestramento":
		_plan_test()
	else:
		allowed = snappedf(L / vref + 2.0, 1.0)
	_rivals()
	s = 0.0
	_place(0.0)
	horse.gait_to("parado", 0.0)
	horse.step(0.001)
	horse.ride(a, 0.0)


# ------------------------------------------------------------------ percurso

## Linha suave por pontos (Catmull-Rom), amostrada de metro em metro.
func _spline(pts: Array, closed := false) -> void:
	var n := pts.size()
	path.bake_interval = 0.5
	for i in (n if closed else n - 1):
		var p0: Vector3 = pts[(i - 1 + n) % n] if closed or i > 0 else pts[0]
		var p1: Vector3 = pts[i % n]
		var p2: Vector3 = pts[(i + 1) % n]
		var p3: Vector3 = pts[(i + 2) % n] if closed or i + 2 < n else pts[n - 1]
		var steps := maxi(2, int(p1.distance_to(p2) / 1.5))
		for k in steps:
			var u := k / float(steps)
			path.add_point(0.5 * ((2.0 * p1) + (-p0 + p2) * u + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * u * u + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * u * u * u))
	if not closed:
		path.add_point(pts[n - 1])


func _at(d: float) -> Transform3D:
	d = clampf(d, 0.0, L - 0.05)
	var p := path.sample_baked(d)
	var f := (path.sample_baked(minf(d + 0.8, L)) - path.sample_baked(maxf(d - 0.8, 0.0)))
	f.y = 0.0
	f = f.normalized() if f.length() > 0.001 else Vector3(0, 0, 1)
	return Transform3D(Basis(Vector3.UP.cross(f).normalized(), Vector3.UP, f), p)


func _curv(d: float) -> float:
	return _at(d).basis.z.signed_angle_to(_at(d + 3.0).basis.z, Vector3.UP) / 3.0


func _place(dt: float) -> void:
	var t := _at(s)
	if bypass != 0.0:
		t.origin += t.basis.x * bypass
	horse.transform = t
	horse.bend = clampf(rad_to_deg(_curv(s)) * 6.0, -14.0, 14.0)
	horse.v = v
	if dt > 0.0:
		horse.step(dt)
		if footing != null:
			for i in horse.hoofs.size():
				footing.hoof(i, horse.to_global(horse.hoofs[i]), t.basis.z, v)
			footing.track([], dt)
		if horse.steps > 0 and v > 0.5:
			Sfx.play("galope" if v > 4.0 else "passo", 0.22 + 0.05 * horse.steps, randf_range(0.92, 1.08))


func _arena_jumps() -> void:
	Stage.sky(self, str(ev["p"].get("ceu", "dia")), 40.0)
	Stage.ground(self, "grama", Vector2(150, 126), Vector3(0, -0.15, 0))
	if Sport.draw_anim:
		footing = Sand.make(self, Rect2(-48, -32, 96, 64), 0.0, 0.0, 240, {"res": 0.071, "ondula": 0.009, "rastelo": 0.62})
	Stage.hills(self, 420, 60, Color("#5f7a48"), 3, "parque")
	Entorno.campo(self, Rect2(-75, -63, 150, 126), {"sd": 4, "y": -0.13, "vila": Vector3(92, 0, 30)})
	Stage.stand(self, Vector3(44, 0, -37), Vector3(-44, 0, -37), 14)
	Stage.stand(self, Vector3(-44, 0, 37), Vector3(44, 0, 37), 14, {"seed": 5})
	Stage.boards(self, Vector3(-46, 0, -33.2), Vector3(46, 0, -33.2), 1.0, 0)
	Stage.boards(self, Vector3(46, 0, 33.2), Vector3(-46, 0, 33.2), 1.0, 1)
	var tr: Array = []
	for i in 26:
		tr.append(Vector3(-78 + (i % 2) * 156, 0, -60 + i * 4.8))
	Stage.trees(self, tr, "arvore", 4)
	_rail_fence(48.0, 32.0)
	# quatro linhas ligadas por curvas largas: uma serpentina sem cruzamentos
	var pts: Array = []
	var zs := [21.0, 7.0, -7.0, -21.0]
	for k in 4:
		var dir := 1.0 if k % 2 == 0 else -1.0
		pts.append(Vector3(-34.0 * dir, 0, zs[k]))
		pts.append(Vector3(-12.0 * dir, 0, zs[k]))
		pts.append(Vector3(12.0 * dir, 0, zs[k]))
		pts.append(Vector3(34.0 * dir, 0, zs[k]))
		if k < 3:
			pts.append(Vector3(41.0 * dir, 0, zs[k] - 7.0))
	_spline(pts)
	L = path.get_baked_length()
	var plan := [[13.0, "vertical", 1.30], [34.0, "oxer", 1.35], [55.0, "vertical", 1.40],
		[99.0, "muro", 1.35], [121.0, "oxer", 1.40], [142.0, "triplice", 1.45],
		[185.0, "vertical", 1.45], [207.0, "dupla", 1.40], [215.5, "dupla2", 1.40], [240.0, "ria", 1.30],
		[272.0, "oxer", 1.45], [296.0, "vertical", 1.50], [320.0, "oxer", 1.50]]
	for i in plan.size():
		if float(plan[i][0]) < L - 8.0:
			_fence(float(plan[i][0]), str(plan[i][1]), float(plan[i][2]), i)
	_gate(2.0, "LARGADA")
	_gate(L - 2.0, "CHEGADA")
	_dress_jumps()
	vref = 6.25


func _field() -> void:
	Stage.sky(self, str(ev["p"].get("ceu", "manha")), 60.0)
	Stage.ground(self, "mato", Vector2(460, 330), Vector3(0, -0.03, 92))
	Stage.hills(self, 460, 80, Color("#5f7a48"), 3, "campo")
	Entorno.campo(self, Rect2(-230, -73, 460, 330), {"r": 460, "sd": 6, "cerca": false, "vila": Vector3(30, 0, -92)})
	var pts: Array = []
	var rg := RandomNumberGenerator.new()
	rg.seed = 31
	var n := 22
	for i in n:
		var a := TAU * i / n
		var r := 1.0 + 0.16 * sin(a * 3.0 + 0.6) + 0.10 * sin(a * 5.0)
		pts.append(Vector3(sin(a) * 150.0 * r, 0, -cos(a) * 92.0 * r + 92.0))
	_spline(pts)
	L = path.get_baked_length()
	# o caminho aparado na grama alta e as árvores em volta
	var lane := PackedVector2Array()
	var back: Array = []
	for i in int(L / 4.0) + 1:
		var t := _at(minf(i * 4.0, L - 0.1))
		lane.append(Vector2(t.origin.x + t.basis.x.x * 5.0, t.origin.z + t.basis.x.z * 5.0))
		back.append(Vector2(t.origin.x - t.basis.x.x * 5.0, t.origin.z - t.basis.x.z * 5.0))
	back.reverse()
	lane.append_array(PackedVector2Array(back))
	Stage.patch(self, "grama", lane, 0.0)
	var tr: Array = []
	for i in 150:
		var t := _at(rg.randf() * L)
		var side := 1.0 if rg.randf() < 0.5 else -1.0
		tr.append(t.origin + t.basis.x * side * rg.randf_range(11.0, 46.0))
	Stage.trees(self, tr, "arvore", 6)
	Stage.stand(self, Vector3(74, 0, -40), Vector3(-14, 0, -40), 9)
	var tipos := ["tronco", "sebe", "mesa", "tronco", "agua", "sebe", "casinha", "tronco", "mesa", "sebe", "tronco", "agua", "casinha", "sebe"]
	var k := 0
	var d := 40.0
	while d < L - 30.0 and k < tipos.size():
		_fence(d, tipos[k], 1.10 if tipos[k] != "agua" else 0.55, k)
		d += 52.0 + 9.0 * sin(k * 2.1)
		k += 1
	_gate(2.0, "LARGADA")
	_gate(L - 2.0, "CHEGADA")
	_dress_field()
	vmin = 6.0
	vmax = 11.0
	vref = 9.0
	pace = 8.6


func _rail_fence(hx: float, hz: float) -> void:
	var b := Build.new()
	b.color(Color("#f4f4f0"), 0.6)
	for sx: float in [-1.0, 1.0]:
		for y: float in [0.45, 0.95]:
			b.cyl(Vector3(-hx, y, hz * sx), Vector3(hx, y, hz * sx), 0.035, 6)
			b.cyl(Vector3(hx * sx, y, -hz), Vector3(hx * sx, y, hz), 0.035, 6)
	var x := -hx
	while x <= hx + 0.1:
		for sz: float in [-1.0, 1.0]:
			b.box(Vector3(x, 0.55, hz * sz), Vector3(0.09, 1.1, 0.09))
		x += 4.0
	var z := -hz
	while z <= hz + 0.1:
		for sx: float in [-1.0, 1.0]:
			b.box(Vector3(hx * sx, 0.55, z), Vector3(0.09, 1.1, 0.09))
		z += 4.0
	add_child(b.node())


func _gate(d: float, txt: String) -> void:
	var t := _at(d)
	var b := Build.new()
	for sx: float in [-1.0, 1.0]:
		b.color(Stage.CORAL if sx < 0 else Color("#f4f4f0"), 0.6)
		b.box(t * Vector3(sx * 3.4, 0.9, 0), Vector3(0.14, 1.8, 0.14))
		b.color(Hud.GOLD, 0.5)
		b.ball(t * Vector3(sx * 3.4, 1.9, 0), 0.12, 10)
	add_child(b.node())
	Stage.label(self, txt, t * Vector3(0, 0.02, 0.9), 0.7, Color(1, 1, 1, 0.75), Vector3(-90, rad_to_deg(atan2(t.basis.z.x, t.basis.z.z)) + 180.0, 0))


## Obstáculo no ponto d do percurso. As varas são nós à parte, para poder cair.
func _fence(d: float, tipo: String, h: float, idx: int) -> void:
	var t := _at(d)
	var root := Node3D.new()
	root.transform = t
	add_child(root)
	var w := 3.6
	var b := Build.new()
	var cols := [Color("#d8303a"), Color("#2a5ad0"), Color("#17a86a"), Color("#f2b61e"), Color("#8f4fd0")]
	var c: Color = cols[idx % cols.size()]
	var vara: Array = []
	var fixo := kind == "cce"
	var deep := {"oxer": 1.25, "triplice": 1.9, "mesa": 1.6, "casinha": 1.3, "agua": 3.2, "ria": 2.6}.get(tipo, 0.0) as float
	if fixo:
		w = 5.4
		match tipo:
			"tronco":
				b.color(Color("#7a5232"), 0.9)
				b.cyl(Vector3(-w * 0.5, h * 0.62, 0), Vector3(w * 0.5, h * 0.62, 0), h * 0.40, 14)
				b.color(Color("#5e3e24"), 0.9)
				for sx: float in [-1.0, 1.0]:
					b.cyl(Vector3(sx * w * 0.36, 0, -0.35), Vector3(sx * w * 0.36, h * 0.5, 0), 0.14, 8)
					b.cyl(Vector3(sx * w * 0.36, 0, 0.35), Vector3(sx * w * 0.36, h * 0.5, 0), 0.14, 8)
			"sebe":
				b.color(Color("#7a5232"), 0.9)
				b.box(Vector3(0, h * 0.35, 0), Vector3(w, h * 0.7, 0.5))
				# corpo podado e, em cima, os ramos soltos que o cavalo escova ao passar
				Jardim.sebe(b, Vector3(0, h * 0.86, 0), Vector3(w * 0.98, h * 0.5, 0.62), Color("#466f34"), 0.085)
				Jardim.sebe(b, Vector3(0, h * 1.12, 0), Vector3(w * 0.95, h * 0.18, 0.44), Color("#5d8440"), 0.13)
			"mesa":
				b.color(Color("#8a6238"), 0.85)
				b.box(Vector3(0, h * 0.94, 0), Vector3(w, 0.12, deep))
				for sx: float in [-1.0, 1.0]:
					b.box(Vector3(sx * w * 0.42, h * 0.45, 0), Vector3(0.16, h * 0.9, deep * 0.9))
				b.color(Color("#6e4c2a"), 0.85)
				b.box(Vector3(0, h * 0.5, -deep * 0.5), Vector3(w, h, 0.06))
			"casinha":
				b.color(Color("#e8e2d2"), 0.85)
				b.box(Vector3(0, h * 0.36, 0), Vector3(w * 0.8, h * 0.72, deep))
				b.color(Stage.CORAL, 0.8)
				b.box(Vector3(0, h * 0.84, -deep * 0.26), Vector3(w * 0.86, 0.06, deep * 0.66), Basis(Vector3.RIGHT, 0.55))
				b.box(Vector3(0, h * 0.84, deep * 0.26), Vector3(w * 0.86, 0.06, deep * 0.66), Basis(Vector3.RIGHT, -0.55))
			"agua":
				b.color(Color("#7a5232"), 0.9)
				b.cyl(Vector3(-w * 0.5, h * 0.5, -deep * 0.5), Vector3(w * 0.5, h * 0.5, -deep * 0.5), h * 0.34, 12)
				Lago.make(self, Vector2(w + 1.5, deep + 3.0), t * Vector3(0, 0.03, 1.4), {"div": 0.4, "alt": 0.008, "comp": 1.6, "mexida": 0.22}).basis = t.basis
		b.color(Stage.CORAL, 0.6)
		b.box(Vector3(-w * 0.5 - 0.3, 0.9, 0), Vector3(0.1, 1.8, 0.1))
		b.color(Color("#f4f4f0"), 0.6)
		b.box(Vector3(w * 0.5 + 0.3, 0.9, 0), Vector3(0.1, 1.8, 0.1))
	else:
		# pés com asas, varas listradas nos suportes
		var rows: Array = []
		match tipo:
			"vertical", "dupla", "dupla2":
				rows = [[0.0, h], [0.0, h - 0.32], [0.0, h - 0.64]]
			"oxer":
				rows = [[-deep * 0.5, h - 0.05], [-deep * 0.5, h - 0.40], [deep * 0.5, h]]
			"triplice":
				rows = [[-deep * 0.5, h - 0.55], [0.0, h - 0.25], [deep * 0.5, h]]
			"ria":
				rows = [[-deep * 0.5 + 0.2, h]]
			"muro":
				rows = [[0.0, h]]
		if tipo == "muro":
			b.color(Color("#c8beb0"), 0.9)
			b.box(Vector3(0, (h - 0.14) * 0.5, 0), Vector3(w * 0.8, h - 0.14, 0.42))
			b.color(Color("#a8866a"), 0.9)
			for r in 4:
				for q in 6:
					b.box(Vector3(-w * 0.34 + q * w * 0.136 + (0.1 if r % 2 else 0.0), 0.14 + r * (h - 0.3) / 4.0, 0.215), Vector3(w * 0.12, 0.012, 0.01))
		if tipo == "ria":
			Lago.make(self, Vector2(w, deep), t * Vector3(0, 0.025, 0.25), {"div": 0.4, "alt": 0.004, "comp": 1.2, "mexida": 0.16, "fundo": Color("#1c5f86"), "raso": Color("#3f9cc4")}).basis = t.basis
			Jardim.sebe(b, Vector3(0, 0.22, -deep * 0.5 - 0.05), Vector3(w, 0.44, 0.32))
		var zs := {}
		for r: Array in rows:
			zs[float(r[0])] = maxf(float(zs.get(float(r[0]), 0.0)), float(r[1]))
		var zmin := 99.0
		for z: float in zs:
			zmin = minf(zmin, z)
			for sx: float in [-1.0, 1.0]:
				_wing(b, sx, w, float(zs[z]), z, c, idx)
		# suportes de metal de cada vara
		b.color(Color("#c9ced8"), 0.35)
		for r: Array in rows:
			for sx: float in [-1.0, 1.0]:
				b.box(Vector3(sx * (w * 0.5 + 0.05), float(r[1]) - 0.055, float(r[0])), Vector3(0.07, 0.025, 0.13))
				b.box(Vector3(sx * (w * 0.5 + 0.075), float(r[1]) - 0.02, float(r[0])), Vector3(0.02, 0.09, 0.11))
		if tipo != "ria" and tipo != "muro":
			_flowers(b, w * 0.9, zmin - 0.42, c, idx)
			# vara de chão, que marca a base do salto
			b.color(Color("#f4f4f0"), 0.5)
			b.cyl(Vector3(-w * 0.5, 0.05, zmin - 0.18), Vector3(w * 0.5, 0.05, zmin - 0.18), 0.048, 10)
		if tipo == "muro":
			# pilares e capa do muro
			b.color(Color("#a8866a"), 0.9)
			for sx: float in [-1.0, 1.0]:
				b.box(Vector3(sx * w * 0.42, h * 0.5 + 0.06, 0), Vector3(0.36, h + 0.12, 0.52))
				b.color(Color("#e8e2d2"), 0.8)
				b.box(Vector3(sx * w * 0.42, h + 0.15, 0), Vector3(0.44, 0.07, 0.60))
				b.ball(Vector3(sx * w * 0.42, h + 0.29, 0), 0.11, 12)
				b.color(Color("#a8866a"), 0.9)
			b.color(Color("#e8e2d2"), 0.8)
			b.box(Vector3(0, h - 0.11, 0), Vector3(w * 0.72, 0.06, 0.50))
		for r: Array in rows:
			var pole := Build.new()
			for q in 6:
				pole.color(c if q % 2 == 0 else Color("#f4f4f0"), 0.5)
				pole.cyl(Vector3(-w * 0.5 + q * w / 6.0, 0, 0), Vector3(-w * 0.5 + (q + 1) * w / 6.0, 0, 0), 0.048, 10)
			var pn := pole.node()
			pn.position = Vector3(0, float(r[1]), float(r[0]))
			root.add_child(pn)
			vara.append(pn)
	root.add_child(b.node())
	if not fixo or tipo != "agua":
		Stage.label(root, str(fences.size() + 1), Vector3(-w * 0.5 - (0.55 if not fixo else 0.3), h + 0.45, 0.06), 0.4, Color.WHITE, Vector3(0, 0, 0))
	fences.append({"s": d, "h": h, "w": w, "tipo": tipo, "vara": vara, "feito": false, "deep": deep, "ref": 0})


## Asa do obstáculo: dois montantes com pés, travessas ou treliça, esfera no topo e um pinheirinho no vaso.
func _wing(b: Build, sx: float, w: float, h: float, z: float, c: Color, idx: int) -> void:
	var x0 := sx * (w * 0.5 + 0.12)
	var x1 := sx * (w * 0.5 + 1.02)
	var h0 := h + 0.42
	var h1 := h * 0.62 + 0.30
	var white := Color("#f4f4f0")
	b.color(white, 0.55)
	b.box(Vector3(x0, h0 * 0.5, z), Vector3(0.09, h0, 0.09))
	b.box(Vector3(x1, h1 * 0.5, z), Vector3(0.09, h1, 0.09))
	for x: float in [x0, x1]:
		b.box(Vector3(x, 0.035, z), Vector3(0.10, 0.07, 0.62))
	b.color(Hud.GOLD, 0.35)
	b.ball(Vector3(x0, h0 + 0.07, z), 0.075, 12)
	b.ball(Vector3(x1, h1 + 0.06, z), 0.06, 12)
	match idx % 3:
		0:
			# travessas horizontais em duas cores, com a de cima em rampa
			for k in 5:
				var y := 0.16 + k * (h1 - 0.22) / 4.0
				b.color(c if k % 2 == 0 else white, 0.55)
				b.box(Vector3((x0 + x1) * 0.5, y, z), Vector3(0.84, 0.075, 0.04))
			b.color(c, 0.55)
			b.cyl(Vector3(x0, h0 - 0.10, z), Vector3(x1, h1 - 0.05, z), 0.035, 8)
		1:
			# painel cheio com faixa diagonal
			b.color(c, 0.55)
			b.box(Vector3((x0 + x1) * 0.5, h1 * 0.5, z), Vector3(0.84, h1 - 0.16, 0.035))
			b.color(white, 0.55)
			b.cyl(Vector3(x0, 0.16, z + 0.02), Vector3(x1, h1 - 0.10, z + 0.02), 0.045, 6)
			b.cyl(Vector3(x0, 0.16, z - 0.02), Vector3(x1, h1 - 0.10, z - 0.02), 0.045, 6)
			b.cyl(Vector3(x0, h0 - 0.10, z), Vector3(x1, h1 - 0.05, z), 0.035, 8)
		_:
			# treliça
			b.color(c, 0.55)
			for k in 4:
				var u0 := k / 4.0
				var u1 := (k + 1) / 4.0
				b.cyl(Vector3(lerpf(x0, x1, u0), 0.12, z), Vector3(lerpf(x0, x1, u1), lerpf(h0, h1, u1) - 0.12, z), 0.022, 6)
				b.cyl(Vector3(lerpf(x0, x1, u1), 0.12, z), Vector3(lerpf(x0, x1, u0), lerpf(h0, h1, u0) - 0.12, z), 0.022, 6)
			b.color(white, 0.55)
			b.box(Vector3((x0 + x1) * 0.5, 0.12, z), Vector3(0.84, 0.07, 0.04))
			b.cyl(Vector3(x0, h0 - 0.10, z), Vector3(x1, h1 - 0.05, z), 0.035, 8)
	_conifer(b, Vector3(sx * (w * 0.5 + 1.55), 0, z + 0.1), 1.15 + 0.35 * ((idx + int(sx + 1.0)) % 2))


## Pinheirinho de vaso.
func _conifer(b: Build, p: Vector3, h: float) -> void:
	Jardim.vaso(b, p, h)


## Canteiro baixo com flores, na frente do obstáculo.
func _flowers(b: Build, w: float, z: float, c: Color, idx: int) -> void:
	b.color(Color("#f4f4f0"), 0.6)
	b.box(Vector3(0, 0.11, z), Vector3(w, 0.22, 0.28))
	var cols := [c, Color("#ffd23a"), Color("#f4f4f0"), Color("#ff6fa8")]
	for i in idx % 4:
		cols.append(cols.pop_front())
	Jardim.canteiro(b, Vector3(0, 0.25, z), Vector3(w * 0.97, 0.13, 0.25), cols)


## Tenda branca de evento: quatro postes, saia e teto em pirâmide.
func _tent(b: Build, p: Vector3, sz: float, c := Color("#f4f4f0")) -> void:
	b.color(Color("#c9ced8"), 0.4)
	for sx: float in [-1.0, 1.0]:
		for sz2: float in [-1.0, 1.0]:
			b.cyl(p + Vector3(sx * sz * 0.5, 0, sz2 * sz * 0.5), p + Vector3(sx * sz * 0.5, 2.3, sz2 * sz * 0.5), 0.04, 8)
	b.color(c, 0.85)
	b.at(Transform3D(Basis(Vector3.UP, PI * 0.25), p))
	b.lathe(Vector3.ZERO, [[sz * 0.74, 2.05], [sz * 0.74, 2.35], [sz * 0.36, 3.0], [0.0, 3.45]], 4)
	b.at(Transform3D.IDENTITY)
	b.color(Stage.CORAL, 0.6)
	b.ball(p + Vector3(0, 3.5, 0), 0.09, 8)


## Cabine de juiz: casinha elevada, com janela, telhado e escada.
func _hut(b: Build, p: Vector3, yaw: float, w := 3.0, tall := 0.0) -> void:
	var t := Transform3D(Basis(Vector3.UP, yaw), p)
	b.at(t)
	b.color(Color("#c9ced8"), 0.5)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			b.box(Vector3(sx * w * 0.45, (0.5 + tall) * 0.5, sz * 0.8), Vector3(0.10, 0.5 + tall, 0.10))
	b.color(Color("#e8e2d2"), 0.8)
	b.box(Vector3(0, 0.56 + tall, 0), Vector3(w + 0.2, 0.12, 2.1))
	b.box(Vector3(0, 1.05 + tall, 0), Vector3(w, 0.9, 1.9))
	b.box(Vector3(0, 2.52 + tall, -0.8), Vector3(w, 0.5, 0.3))
	for sx: float in [-1.0, 1.0]:
		b.box(Vector3(sx * (w * 0.5 - 0.06), 2.0 + tall, 0), Vector3(0.12, 1.0, 1.9))
	b.color(Color("#141a2c"), 0.15)
	b.box(Vector3(0, 2.0 + tall, -0.6), Vector3(w - 0.3, 0.95, 0.06))
	b.color(Stage.NAVY, 0.6)
	b.box(Vector3(0, 2.86 + tall, 0), Vector3(w + 0.7, 0.10, 2.7), Basis(Vector3.RIGHT, 0.06))
	b.color(Stage.CORAL, 0.6)
	b.box(Vector3(0, 0.80 + tall, 0.96), Vector3(w, 0.36, 0.03))
	b.at(Transform3D.IDENTITY)


## Público em pé atrás da cerca, olhando para dentro.
func _standing(a: Vector3, c: Vector3, n: int, face: Vector3, sd: int, deep := 2) -> void:
	var seats: Array = []
	var bs := Basis.looking_at(-face, Vector3.UP)
	var rg := RandomNumberGenerator.new()
	rg.seed = sd
	for i in n:
		for k in deep:
			var p := a.lerp(c, (i + rg.randf() * 0.7) / n) - face * (k * 0.7 + rg.randf() * 0.3)
			seats.append(Transform3D(bs, p))
	Stage.crowd(self, seats, 0.8, sd, true)


func _dress_jumps() -> void:
	var b := Build.new()
	# floreiras ao longo da cerca
	var x := -44.0
	while x <= 44.1:
		for sz: float in [-1.0, 1.0]:
			b.color(Color("#f4f4f0"), 0.6)
			b.box(Vector3(x, 0.2, sz * 32.6), Vector3(1.4, 0.4, 0.45))
			Jardim.canteiro(b, Vector3(x, 0.47, sz * 32.6), Vector3(1.32, 0.20, 0.38), [[Stage.CORAL, Color("#ffd23a"), Color("#f4f4f0")][int(absf(x)) % 3], Color("#f4f4f0")], 45.0, 0.05)
		x += 8.0
	# torre do júri, placar e tendas nas cabeceiras
	_hut(b, Vector3(-51.5, 0, 0), -PI * 0.5, 4.2, 1.6)
	b.color(Stage.NAVY, 0.5)
	b.box(Vector3(51.6, 3.4, 0), Vector3(0.3, 3.2, 7.0))
	b.box(Vector3(51.6, 0.9, -2.8), Vector3(0.22, 1.8, 0.22))
	b.box(Vector3(51.6, 0.9, 2.8), Vector3(0.22, 1.8, 0.22))
	for k in 5:
		_tent(b, Vector3(-56.0, 0, -22.0 + k * 5.2) if k < 2 else Vector3(-56.0, 0, 11.0 + (k - 2) * 5.2), 4.2)
	# pórtico de entrada da pista
	var g := _at(0.0)
	b.color(Stage.NAVY, 0.5)
	for sx: float in [-1.0, 1.0]:
		b.box(g * Vector3(sx * 4.6, 2.0, -6.0), Vector3(0.5, 4.0, 0.5))
	b.box(g * Vector3(0, 4.2, -6.0), Vector3(10.0, 0.9, 0.5), g.basis)
	add_child(b.node())
	Stage.label(self, "JOGOS MUNDIAIS 2028", Vector3(51.42, 4.3, 0), 0.62, Color.WHITE, Vector3(0, -90, 0))
	Stage.label(self, "HIPISMO · SALTOS", Vector3(51.42, 3.2, 0), 0.5, Hud.GOLD, Vector3(0, -90, 0))
	Stage.label(self, "PISTA", g * Vector3(0, 4.2, -5.72), 0.6, Color.WHITE, Vector3(0, rad_to_deg(atan2(g.basis.z.x, g.basis.z.z)), 0))
	var cods: Array = []
	for p: Dictionary in people:
		cods.append(p["pais"])
	Stage.flags(self, Vector3(-49.5, 0, -26.0), Vector3(0, 0, 7.4), cods, 7.5)
	_standing(Vector3(50.0, 0, -30.0), Vector3(50.0, 0, -6.0), 26, Vector3(-1, 0, 0), 11)
	_standing(Vector3(50.0, 0, 6.0), Vector3(50.0, 0, 30.0), 26, Vector3(-1, 0, 0), 12)


func _dress_dressage() -> void:
	var b := Build.new()
	# as cinco cabines dos juízes, em volta do picadeiro
	_hut(b, Vector3(0, 0, 34.6), 0.0, 3.4)
	_hut(b, Vector3(-7.0, 0, 34.6), 0.0, 2.2)
	_hut(b, Vector3(7.0, 0, 34.6), 0.0, 2.2)
	_hut(b, Vector3(13.6, 0, 0), -PI * 0.5, 2.2)
	_hut(b, Vector3(-13.6, 0, 0), PI * 0.5, 2.2)
	# postes da cerquinha e canteiros nos cantos
	b.color(Color("#f4f4f0"), 0.6)
	var z := -30.0
	while z <= 30.1:
		for sx: float in [-1.0, 1.0]:
			b.box(Vector3(sx * 10.0, 0.19, z), Vector3(0.09, 0.38, 0.09))
		z += 4.0
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			b.color(Color("#f4f4f0"), 0.6)
			b.box(Vector3(sx * 11.4, 0.25, sz * 31.4), Vector3(1.2, 0.5, 1.2))
			Jardim.bola(b, Vector3(sx * 11.4, 0.80, sz * 31.4), 0.52)
			for k in 4:
				# flores nos quatro cantos do cachepô, em volta da bola podada
				var ang := PI * 0.25 + k * PI * 0.5
				Jardim.canteiro(b, Vector3(sx * 11.4 + 0.62 * cos(ang), 0.55, sz * 31.4 + 0.62 * sin(ang)), Vector3(0.30, 0.12, 0.30), [[Stage.CORAL, Color("#ffd23a")][int(sx + sz + 2.0) % 2]], 110.0, 0.05)
		_conifer(b, Vector3(sx * 12.2, 0, -12.0), 1.5)
		_conifer(b, Vector3(sx * 12.2, 0, 12.0), 1.5)
	for k in 3:
		_tent(b, Vector3(-8.0 + k * 8.0, 0, -41.0), 5.0)
	add_child(b.node())
	var cods: Array = []
	for p: Dictionary in people:
		cods.append(p["pais"])
	Stage.flags(self, Vector3(-13.0, 0, -36.5), Vector3(3.7, 0, 0), cods, 7.0)
	_standing(Vector3(-9.0, 0, -35.0), Vector3(9.0, 0, -35.0), 22, Vector3(0, 0, 1), 21)


func _dress_field() -> void:
	var b := Build.new()
	var seats: Array = []
	var rg := RandomNumberGenerator.new()
	rg.seed = 77
	# cordas dos dois lados da pista, com estacas, e gente assistindo junto dos obstáculos
	var d := 0.0
	var prev := [Vector3.ZERO, Vector3.ZERO]
	while d < L:
		var t := _at(d)
		for k in 2:
			var sx := -1.0 if k == 0 else 1.0
			var p := t.origin + t.basis.x * sx * 6.2
			b.color(Color("#f4f4f0"), 0.7)
			b.cyl(p, p + Vector3(0, 1.0, 0), 0.03, 6)
			if d > 0.0:
				b.color(Color("#e8e2d2"), 0.8)
				b.cyl(prev[k] + Vector3(0, 0.92, 0), p + Vector3(0, 0.92, 0), 0.012, 4)
			prev[k] = p
		d += 6.0
	for f: Dictionary in fences:
		var t2 := _at(float(f["s"]) - 6.0)
		for k in 16:
			var sx2 := -1.0 if k % 2 == 0 else 1.0
			var p2 := t2.origin + t2.basis.x * sx2 * rg.randf_range(7.0, 9.4) + t2.basis.z * rg.randf_range(-7.0, 9.0)
			seats.append(Transform3D(Basis.looking_at(-(t2.origin + t2.basis.z * 6.0 - p2).normalized() * Vector3(1, 0, 1), Vector3.UP), p2))
		# fardos de feno ao lado do obstáculo
		var t3 := _at(float(f["s"]))
		b.color(Color("#d9b45a"), 0.95)
		for sx3: float in [-1.0, 1.0]:
			b.at(Transform3D(t3.basis, t3.origin + t3.basis.x * sx3 * (float(f["w"]) * 0.5 + 1.4)))
			b.box(Vector3(0, 0.25, 0), Vector3(1.1, 0.5, 0.6))
			b.box(Vector3(0.1, 0.75, 0.05), Vector3(0.9, 0.5, 0.55), Basis(Vector3.UP, 0.4))
			b.at(Transform3D.IDENTITY)
		if str(f["tipo"]) == "agua":
			# juncos e pedras na beira da água
			for k in 22:
				var p3 := t3.origin + t3.basis.x * rg.randf_range(-3.6, 3.6) * 1.05 + t3.basis.z * (1.4 + (2.6 if k % 2 == 0 else -1.9) + rg.randf_range(-0.3, 0.3))
				if k % 3 == 0:
					b.color(Color("#8a8d8a"), 0.8)
					b.ball(p3 + Vector3(0, 0.05, 0), rg.randf_range(0.18, 0.34), 8, Vector3(1.3, 0.6, 1.0))
				else:
					b.color(Color("#4f7a3a"), 0.9)
					for q in 4:
						b.cyl(p3 + Vector3(q * 0.05, 0, 0), p3 + Vector3(q * 0.05 + rg.randf_range(-0.1, 0.1), rg.randf_range(0.6, 1.1), rg.randf_range(-0.1, 0.1)), 0.012, 4)
	add_child(b.node())
	Stage.crowd(self, seats, 0.85, 31, true)
	var cods: Array = []
	for p: Dictionary in people:
		cods.append(p["pais"])
	var t0 := _at(4.0)
	Stage.flags(self, t0.origin + Vector3(-14.0, 0, -9.0), Vector3(3.6, 0, 0), cods, 7.0)
	var b2 := Build.new()
	_tent(b2, t0.origin + Vector3(-8.0, 0, -14.0), 5.0)
	_tent(b2, t0.origin + Vector3(0.0, 0, -14.0), 5.0)
	_hut(b2, _at(L - 2.0).origin + Vector3(0, 0, -9.0), PI, 3.4, 1.2)
	add_child(b2.node())


func _rivals() -> void:
	for i in people.size():
		var u := clampf((power(i) - 0.35) / 0.65, 0.0, 1.05)
		var gallop := athlete_plan(i)
		if kind == "adestramento":
			# figuras e conjunto pesam mais que a média; o susto do cavalo acontece com todos
			var f := clampf((0.4 * power(i) + 0.25 * dom(i, "figuras") + 0.2 * dom(i, "conjunto") + 0.15 * dom(i, "cavalo") - 0.35) / 0.65, 0.0, 1.05)
			var x := 69.9 + 18.4 * f + rng.randfn(0.0, 1.9 + 0.55 * gallop)
			if rng.randf() < 0.34 - 0.22 * dom(i, "cavalo"):
				x -= rng.randf_range(1.5, 5.0)
			rival.append([snappedf(clampf(x, 58.0, 93.5), 0.001)])
		elif kind == "cce":
			var pen := 0.0
			if rng.randf() < 0.42 - 0.32 * u + 0.06 * gallop:
				pen += 20.0
			var over := maxf(0.0, rng.randfn(6.0 - 9.0 * u - 2.0 * gallop, 5.0))
			rival.append([snappedf(pen + over * 0.4, 0.1), snappedf(allowed + over - (rng.randf_range(0.0, 5.0) if over <= 0.0 else 0.0), 0.1)])
		else:
			var f := 0.0
			for k in 13:
				if rng.randf() < 0.178 - 0.09 * dom(i, "aproximacao") - 0.045 * dom(i, "cavalo") + 0.018 * gallop:
					f += 4.0
			rival.append([f, snappedf(allowed - rng.randf_range(0.4, 5.5) - 2.0 * u - 1.25 * gallop, 0.01)])


# ------------------------------------------------------------------ adestramento

func _arena_dressage() -> void:
	Stage.sky(self, str(ev["p"].get("ceu", "tarde")), 30.0)
	Stage.ground(self, "grama", Vector2(110, 130), Vector3(0, -0.15, 0))
	if Sport.draw_anim:
		footing = Sand.make(self, Rect2(-17, -38, 34, 76), 0.0, 0.0, 240, {"res": 0.071, "ondula": 0.009, "rastelo": 0.62})
	Stage.hills(self, 420, 60, Color("#5f7a48"), 3, "parque")
	Entorno.campo(self, Rect2(-55, -65, 110, 130), {"sd": 7, "y": -0.13, "vila": Vector3(74, 0, -30)})
	Stage.stand(self, Vector3(-21, 0, -36), Vector3(-21, 0, 36), 12)
	Stage.stand(self, Vector3(21, 0, 36), Vector3(21, 0, -36), 12, {"seed": 4})
	Stage.stand(self, Vector3(-16, 0, 42), Vector3(16, 0, 42), 8, {"seed": 9})
	var b := Build.new()
	b.color(Color("#f4f4f0"), 0.6)
	# cerquinha baixa do picadeiro de 20 x 60 e as letras
	for sx: float in [-1.0, 1.0]:
		b.box(Vector3(sx * 10.0, 0.16, 0), Vector3(0.05, 0.32, 60.0))
		b.box(Vector3(sx * 5.6, 0.16, 30.0), Vector3(8.8, 0.32, 0.05))
		b.box(Vector3(sx * 5.6, 0.16, -30.0), Vector3(8.8, 0.32, 0.05))
	var letras := {"A": Vector3(0, 0, -31.4), "C": Vector3(0, 0, 31.4), "K": Vector3(11.2, 0, -24), "E": Vector3(11.2, 0, 0), "H": Vector3(11.2, 0, 24),
		"F": Vector3(-11.2, 0, -24), "B": Vector3(-11.2, 0, 0), "M": Vector3(-11.2, 0, 24)}
	for k: String in letras:
		var p: Vector3 = letras[k]
		b.color(Color("#f4f4f0"), 0.7)
		b.box(p + Vector3(0, 0.3, 0), Vector3(0.5, 0.6, 0.5))
		Stage.label(self, k, p + Vector3(0.26 if p.x < 0 else (-0.26 if p.x > 0 else 0.0), 0.32, 0.26 if p.z < -30 else (-0.26 if p.z > 30 else 0.0)), 0.42, Color("#15151c"),
			Vector3(0, 90 if p.x < 0 else (-90 if p.x > 0 else (0 if p.z < 0 else 180)), 0))
		Jardim.bola(b, p + Vector3(0, 0.74, 0), 0.24, Vector3(1.1, 0.85, 1.1), Jardim.VERDE, 0.055)
	add_child(b.node())
	var pts := [Vector3(0, 0, -36), Vector3(0, 0, -20), Vector3(0, 0, 0), Vector3(0, 0, 18), Vector3(-5, 0, 27.5), Vector3(-9, 0, 20), Vector3(-9, 0, 4), Vector3(-9, 0, -14),
		Vector3(-6, 0, -26), Vector3(0, 0, -28.4), Vector3(6, 0, -26), Vector3(9, 0, -14), Vector3(0, 0, 0), Vector3(-9, 0, 14), Vector3(-8.4, 0, 24), Vector3(-3, 0, 28.3),
		Vector3(4, 0, 28.3), Vector3(8.6, 0, 23), Vector3(9, 0, 8), Vector3(9, 0, -6), Vector3(5, 0, -15), Vector3(0, 0, -13), Vector3(0, 0, -2), Vector3(0, 0, 4)]
	_spline(pts)
	_dress_dressage()


func _plan_test() -> void:
	moves = [
		{"nome": "Entrada a trote reunido", "imp": 0.50, "peso": 1, "gait": "trote", "v": 3.1, "d": 11.5, "k": ["left", "right"], "T": 0.74, "coll": 0.5},
		{"nome": "Parada e saudação", "imp": 0.28, "peso": 1, "gait": "parado", "v": 0.0, "d": 3.2, "k": ["b"], "T": 1.6, "coll": 0.3},
		{"nome": "Trote de trabalho", "imp": 0.48, "peso": 1, "gait": "trote", "v": 3.4, "d": 12.0, "k": ["left", "right"], "T": 0.74, "coll": 0.2},
		{"nome": "Trote alongado", "imp": 0.72, "peso": 1, "gait": "trote", "v": 4.9, "d": 8.0, "k": ["left", "right"], "T": 0.70, "coll": 0.0},
		{"nome": "Passage", "imp": 0.78, "peso": 2, "gait": "passage", "v": 1.6, "d": 9.0, "k": ["up", "up"], "T": 1.02, "coll": 1.0},
		{"nome": "Piaffe", "imp": 0.70, "peso": 2, "gait": "piaffe", "v": 0.15, "d": 7.0, "k": ["down", "up"], "T": 1.06, "coll": 1.0},
		{"nome": "Passo livre", "imp": 0.22, "peso": 1, "gait": "passo", "v": 1.75, "d": 8.0, "k": ["left", "right"], "T": 1.08, "coll": 0.0},
		{"nome": "Galope reunido", "imp": 0.56, "peso": 1, "gait": "galope_e", "v": 4.4, "d": 10.0, "k": ["a", "a"], "T": 0.60, "coll": 0.6, "cada": 2},
		{"nome": "Mudanças de pé", "imp": 0.64, "peso": 2, "gait": "galope_e", "v": 4.7, "d": 9.0, "k": ["left", "right"], "T": 0.60, "coll": 0.5, "cada": 2, "troca": true},
		{"nome": "Trote na linha central", "imp": 0.50, "peso": 1, "gait": "trote", "v": 3.2, "d": 9.0, "k": ["left", "right"], "T": 0.74, "coll": 0.5},
		{"nome": "Parada final", "imp": 0.28, "peso": 1, "gait": "parado", "v": 0.0, "d": 3.2, "k": ["b"], "T": 1.6, "coll": 0.3},
	]
	var dist := 0.0
	for m: Dictionary in moves:
		dist += float(m["v"]) * float(m["d"])
	kv = (L - 0.6) / dist
	var t0 := 1.2
	for i in moves.size():
		var m: Dictionary = moves[i]
		m["t0"] = t0
		var step := float(m["T"]) * float(m.get("cada", 1))
		var n := maxi(1, int((float(m["d"]) - 0.9) / step))
		for q in n:
			notes.append({"b": t0 + 0.8 + q * step, "k": m["k"][q % (m["k"] as Array).size()], "m": i})
		t0 += float(m["d"])
		marks.append(-1.0)
		_sum.append(0.0)
		_cnt.append(0)
	rh = Rhythm.new(func(i: int) -> Dictionary: return notes[i] if i < notes.size() else {}, _judge, 1.0)
	rh.window = 0.20 * Sport.ease_k()
	calor = clampf(1.35 - 0.6 * dom(me, "conjunto") + rng.randfn(0.0, 0.12), 0.7, 1.5)
	for k in 5:
		_bias.append(rng.randfn(0.0, 0.16))
	var fim_t := t0
	for k in (2 if rng.randf() < 0.45 else 1):
		var qual: Array = [["UM GUARDA-SOL ABRIU NA ARQUIBANCADA", 0.34], ["APLAUSO FORA DE HORA", 0.26], ["O CAVALO VIU UMA SOMBRA NA CERCA", 0.30], ["O TELÃO PISCOU", 0.28]][rng.randi() % 4]
		sustos.append([rng.randf_range(fim_t * (0.14 + 0.45 * k), fim_t * (0.50 + 0.42 * k)), float(qual[1]) * clampf(1.45 - 0.7 * dom(me, "cavalo"), 0.7, 1.3), qual[0]])


func _judge(n: Dictionary, q: float, g: String) -> void:
	var i := int(n.get("m", 0))
	_sum[i] += q
	_cnt[i] += 1
	last_q = g
	if g == "perfeito":
		hype = minf(1.0, hype + 0.03)


func _dressage(dt: float) -> void:
	rh.window = (0.20 - 0.025 * game_plan) * Sport.ease_k()
	clock += dt
	meia += dt
	# perna e meia-parada não são notas do ritmo: não contam como tecla errada
	rh.strict = not (Ctl.hit("x") or Ctl.hit("y"))
	rh.step(dt)
	var m: Dictionary = moves[mi]
	mt = clock - float(m["t0"])
	_impulsao(m, dt)
	if mt >= float(m["d"]):
		_nota(m)
		mi += 1
		if mi >= moves.size():
			_finish_dressage()
			return
		m = moves[mi]
		prep_ok = meia < 1.7
		rompeu = false
		_imp = 0.0
		# o nome entra na faixa do alto: o letreiro grande cobria o cavaleiro a cada figura
		Hud.speak(str(m["nome"]) + (". transição preparada" if prep_ok else ". sem meia-parada"))
		mt = 0.0
	var g := str(m["gait"])
	if m.get("troca", false):
		g = "galope_e" if int(mt / (float(m["T"]) * 2.0)) % 2 == 0 else "galope_d"
	if horse.gait != g:
		horse.gait_to(g, 0.3)
	# a impulsão aparece no corpo: apagado encurta e abaixa, quente avança e se fecha
	v = move_toward(v, float(m["v"]) * kv * clampf(1.0 + 0.10 * (tens - float(m["imp"])), 0.94, 1.06), dt * 3.5)
	horse.coll = move_toward(horse.coll, clampf(float(m["coll"]) + 0.35 * (tens - float(m["imp"])), 0.0, 1.0), dt * 1.5)
	s = minf(s + v * dt, L - 0.1)
	_place(dt)
	horse.ride(A(), 0.0, 0.0, 0.0, 0.03 * absf(sin(horse.ph * TAU)) if g == "trote" else 0.0)


## Energia do cavalo: a perna sobe, a meia-parada recolhe; ele esquenta sozinho nas figuras reunidas e com os erros.
func _impulsao(m: Dictionary, dt: float) -> void:
	if Ctl.held("y"):
		tens += dt * 0.42
	if Ctl.held("x"):
		tens -= dt * 0.50
	if Ctl.hit("x"):
		meia = 0.0
	var sobe := 0.018 + 0.045 * float(m["coll"])
	tens += dt * sobe * calor * (1.0 if str(m["gait"]) != "parado" else -2.0)
	tens -= dt * 0.03 * float(rh.last in ["perfeito", "bom"] and tens > 0.35)
	if not sustos.is_empty() and clock >= float(sustos[0][0]):
		var x: Array = sustos.pop_front()
		tens += float(x[1])
		hud.say(str(x[2]), "{x} acalma o cavalo".replace("{x}", Ctl.label("x")), Hud.CORAL, 1.8)
		Sfx.aww(0.3)
		note("susto %.2f" % float(x[1]))
	tens = clampf(tens, 0.0, 1.05)
	_imp += dt * clampf(1.15 - absf(tens - float(m["imp"])) / 0.26, 0.0, 1.0)
	if tens >= 1.0 and not rompeu:
		rompeu = true
		tens = 0.72
		hud.say("ROMPEU A ANDADURA", "Impulsão demais", Hud.CORAL, 1.6)
		Sfx.aww(0.5)


## Nota do movimento que acabou, de 0 a 10 em meios pontos: a média dos cinco juízes.
func _nota(m: Dictionary) -> void:
	var ritmo := pow(float(_sum[mi]) / maxf(1.0, float(_cnt[mi])), 1.35)
	var imp := clampf(_imp / maxf(0.5, float(m["d"])), 0.0, 1.0)
	var base := 1.2 + (5.0 + 0.45 * game_plan) * ritmo + 2.75 * imp + (0.75 if prep_ok or mi == 0 else 0.1)
	if rompeu:
		base = minf(base, 5.0)
	var soma := 0.0
	for k in 5:
		var x := snappedf(clampf(base + float(_bias[k]) + rng.randfn(0.0, 0.28), 0.0, 10.0), 0.5)
		if juizes.size() < 5:
			juizes.append(0.0)
		juizes[k] += x * int(m["peso"])
		soma += x
	marks[mi] = soma / 5.0
	note("%s: ritmo %.2f impulsão %.2f preparo %s nota %.1f" % [m["nome"], ritmo, imp, str(prep_ok), marks[mi]])
	hud.pop(Sport.num(marks[mi], 1), Hud.GOLD if float(marks[mi]) >= 8.0 else Hud.WHITE, Vector2(hud.W * 0.5, hud.H * 0.36), 1.4)
	if float(marks[mi]) >= 8.4:
		cheer(0.5)


func _finish_dressage() -> void:
	state = "fim"
	var pesos := 0
	for m: Dictionary in moves:
		pesos += int(m["peso"])
	var tot := 0.0
	for k in 5:
		juizes[k] = float(juizes[k]) / pesos * 10.0
		tot += float(juizes[k])
	var pct := snappedf(tot / 5.0, 0.001)
	rival[me] = [pct]
	hud.say(Sport.num(pct, 3) + " %", "Nota final", Hud.GOLD, 2.6)
	cheer(clampf((pct - 60.0) / 25.0, 0.2, 1.0))
	horse.gait_to("parado", 0.4)
	horse.gesto = {"t": 0.0, "nota": 1.0 if pct >= 78.0 else (0.3 if pct >= 68.0 else -0.4)}
	finish(_order(), 3.0)


# ------------------------------------------------------------------ saltos e cross

func _course(dt: float) -> void:
	clock += dt
	var a := A()
	if state == "recusa":
		# Recuo a passo. Na segunda recusa a dupla contorna o obstáculo.
		stop_t = maxf(0.0, stop_t - dt)
		var retry := recovery_to < recovery_from
		var u := clampf(1.0 - stop_t / 4.8, 0.0, 1.0)
		var before := s
		if retry:
			s = lerpf(recovery_from, recovery_to, smoothstep(0.0, 1.0, u))
		else:
			bypass = 3.4 * sin(PI * smoothstep(0.0, 1.0, u))
			s = lerpf(recovery_from, recovery_to, smoothstep(0.35, 1.0, u))
		v = (s - before) / maxf(0.0001, dt)
		if stop_t <= 0.0:
			bypass = 0.0
			state = "percurso"
		_place(dt)
		horse.ride(a, 0.4)
		return
	var dv := (1.0 if Ctl.held("up") else 0.0) - (1.0 if Ctl.held("down") else 0.0)
	pace = clampf(pace + dv * dt * 2.4, vmin, vmax)
	var want := pace
	if kind == "cce":
		# fôlego: acima do galope de cruzeiro ele gasta; abaixo, recupera
		energy = clampf(energy - dt * maxf(0.0, pace - 8.8) * 0.030 + dt * maxf(0.0, 8.2 - pace) * 0.012, 0.0, 1.0)
		if energy < 0.12:
			want = minf(want, 7.0)
	# nas curvas fechadas o cavalo não consegue ir tão rápido
	var cv := maxf(absf(_curv(s)), absf(_curv(s + 1.0 + v * 0.5)))
	if cv > 0.01:
		want = minf(want, sqrt(4.2 / cv))
	if jmp.is_empty():
		landing = maxf(0.0, landing - dt)
		var drive := (3.0 + 0.54 * game_plan) * lerpf(0.70, 1.0, energy)
		v = move_toward(v, want, dt * (drive if want > v else 5.0 - 0.9 * game_plan))
		v = maxf(0.0, v - landing * 9.0 * dt)
	var g := "galope_e" if _curv(s) >= 0.0 else "galope_d"
	if v < 2.3:
		g = "passo"
	elif v < 4.3:
		g = "trote"
	elif kind == "cce" and v > 8.4:
		g = "corrida"
	if horse.gait != g and jmp.is_empty():
		horse.gait_to(g, 0.3)
	s += v * dt
	# o salto
	if not jmp.is_empty():
		jmp["t"] += dt
		var u := float(jmp["t"]) / float(jmp["T"])
		horse.ju = u
		horse.jh = 4.0 * float(jmp["h"]) * u * (1.0 - u)
		if u >= 1.0:
			horse.ju = -1.0
			horse.jh = 0.0
			# A velocidade normal no pouso cresce com a altura, sem alterar a pontuação.
			var impact := sqrt(2.0 * 9.81 * float(jmp["h"]))
			landing = 0.055 * impact + 0.06 * (1.0 - energy)
			Ctl.rumble(0.18,0.09 * impact,0.115)
			jmp = {}
			cam.shake = maxf(cam.shake, 0.12)
	elif nxt < fences.size():
		var f: Dictionary = fences[nxt]
		var gap := float(f["s"]) - s
		var ideal := _ideal(f)
		# No perfil acessível, guarde só o toque que antecede a marca
		# por até 140 ms. A ajuda não transforma um toque distante em salto.
		var lead := maxf(0.0,Ctl.aid(Ctl.Aid.TIMING)) * v * 0.14
		var pressed := Ctl.hit("a") and gap < ideal + 5.0
		if pressed and gap > ideal and gap <= ideal + lead:
			takeoff_queued = true
		if (takeoff_queued and gap <= ideal) or (pressed and not takeoff_queued):
			takeoff_queued = false
			_take_off(f, gap - ideal)
		elif gap < 0.85:
			_refuse(f)
	_fall(dt)
	_place(dt)
	horse.ride(a, 1.0, sin(PI * clampf(horse.ju, 0.0, 1.0)) if horse.ju >= 0.0 else 0.0)
	if s >= L - 2.0:
		_end()


func _ideal(f: Dictionary) -> float:
	# A marca acompanha a velocidade para o ápice coincidir com o centro do obstáculo.
	return clampf(v * sqrt(2.0 * _rise(f) / 9.81), 1.5, 4.8)


func _rise(f: Dictionary) -> float:
	# A flexão das pernas contribui para a folga sobre a vara.
	return clampf(float(f["h"]) * 0.72 + 0.10 + 0.045 * float(f["deep"]), 0.55, 1.45)


func _take_off(f: Dictionary, err: float) -> void:
	var e := absf(err)
	var rise := _rise(f)
	jmp = {"t": 0.0, "T": sqrt(8.0 * rise / 9.81), "h": rise}
	f["feito"] = true
	nxt += 1
	note("salto %s erro %.2f v %.1f" % [f["tipo"], err, v])
	var k := Sport.ease_k() * (0.90 + 0.15 * dom(me, "aproximacao"))
	var txt := "NO PONTO" if e < 0.5 * k else ("BOM" if e < 1.1 * k else ("LONGE" if err > 0.0 else "EM CIMA"))
	var bad := e >= 1.1 * k
	# o ritmo também conta: rápido demais achata o salto nos verticais; devagar demais não cobre a largura
	var p := 0.03 if e < 0.5 * k else (0.16 if not bad else 0.72)
	if str(f["tipo"]) in ["vertical", "dupla", "dupla2", "muro"]:
		p += maxf(0.0, v - 6.9) * 0.22
	else:
		p += maxf(0.0, 5.6 - v) * 0.28
	if kind == "cce":
		if bad and e > 2.0 * k:
			# obstáculo fixo não cai: o erro grande vira refugo
			jmp = {}
			f["feito"] = false
			nxt -= 1
			_refuse(f)
			return
		hud.pop(txt, Hud.GOLD if e < 0.5 * k else Hud.WHITE)
		if e < 0.5 * k:
			cheer(0.4)
		return
	p *= 1.28 - 0.40 * dom(me, "cavalo")
	if rng.randf() < p and not (f["vara"] as Array).is_empty():
		faults += 4.0
		var vr: Array = f["vara"]
		var pn: Node3D = vr[vr.size() - 1] if err <= 0.0 or vr.size() < 3 else vr[0]
		falling.append({"n": pn, "v": Vector3(randf_range(-0.4, 0.4), 0.6, v * 0.45), "w": randf_range(-2.0, 2.0), "t": 0.25 if err <= 0.0 else 0.5})
		hud.pop(txt + " · DERRUBOU +4", Hud.CORAL)
		Sfx.play("barra", 0.8)
		Sfx.aww(0.5)
		if pn == vr[0]:
			horse.tuck_f = 0.55
		else:
			horse.tuck_t = 0.55
	else:
		horse.tuck_f = 1.0
		horse.tuck_t = 1.0
		hud.pop(txt, Hud.GOLD if e < 0.5 * k else Hud.WHITE)
		if e < 0.5 * k:
			cheer(0.45)
			Sfx.play("ok", 0.4)


func _refuse(f: Dictionary) -> void:
	takeoff_queued = false
	refusals += 1
	f["ref"] = int(f["ref"]) + 1
	faults += 20.0 if kind == "cce" else 4.0
	state = "recusa"
	recovery_from = s
	recovery_to = maxf(0.0, s - 9.0)
	stop_t = 5.15
	Ctl.rumble(0.25,0.46,0.18)
	horse.gait_to("passo", 0.2)
	hud.say("REFUGOU", "+%d · aperte {a} na marca" % (20 if kind == "cce" else 4), Hud.CORAL, 1.8)
	Sfx.aww(0.6)
	cam.shake = 0.3
	if int(f["ref"]) >= 2:
		# segunda recusa no mesmo obstáculo: segue adiante, com a penalidade
		f["feito"] = true
		nxt += 1
		recovery_to = float(f["s"]) + 4.0


func _fall(dt: float) -> void:
	for d: Dictionary in falling:
		d["t"] -= dt
		if float(d["t"]) > 0.0:
			continue
		var n: Node3D = d["n"]
		if n.position.y <= 0.06:
			continue
		d["v"] += Vector3(0, -9.8, 0) * dt
		n.position += (d["v"] as Vector3) * dt
		n.rotation.y += float(d["w"]) * dt
		if n.position.y < 0.06:
			n.position.y = 0.06


func _end() -> void:
	state = "fim"
	if not jo.is_empty():
		_jo_fim()
		return
	var over := maxf(0.0, clock - allowed)
	var tf := ceilf(over) if kind != "cce" else snappedf(over * 0.4, 0.1)
	faults += tf
	rival[me] = [faults, clock]
	horse.gait_to("trote", 0.5)
	horse.gesto = {"t": 0.0, "nota": 1.0 if faults <= 0.0 else (0.2 if faults <= 4.0 else -0.6)}
	if faults <= 0.0:
		hud.say("PERCURSO LIMPO", Sport.fmt_time(clock) + " s", Hud.GOLD, 2.6)
		cheer(1.0)
	else:
		hud.say((Sport.num(faults, 0) + " PONTOS") if kind != "cce" else (Sport.num(faults, 1) + " PONTOS"), Sport.fmt_time(clock) + " s" + (" · %s por tempo" % Sport.num(tf, 0 if kind != "cce" else 1) if tf > 0.0 else ""), Hud.WHITE, 2.6)
		cheer(0.4)
	if kind == "saltos" and _jo_abre():
		return
	finish(_order(), 3.2)


# ------------------------------------------------------------------ desempate dos saltos

## Quem empatou no primeiro lugar volta para o desempate: metade final do percurso, contra o relógio. Falso se não há.
func _jo_abre() -> bool:
	var menos := 1.0e9
	for r: Array in rival:
		menos = minf(menos, float(r[0]))
	var l: Array = []
	for i in people.size():
		if float(rival[i][0]) == menos:
			l.append(i)
	if l.size() < 2 or not bool((ev.get("fase", {}) as Dictionary).get("final", true)):
		return false
	for k in range(l.size() - 1, 0, -1):
		var q := rng.randi_range(0, k)
		var tmp: int = l[k]
		l[k] = l[q]
		l[q] = tmp
	s_ini = float(fences[6]["s"]) - 15.0
	jo = {"ordem": l, "res": {}, "entrou": l.has(me)}
	note("desempate entre %d conjuntos" % l.size())
	for i: int in l:
		if i == me:
			break
		jo["res"][i] = _jo_rival(i)
	if not l.has(me):
		for i: int in l:
			jo["res"][i] = _jo_rival(i)
		return false
	after(2.6, func() -> void:
		var k := l.find(me)
		hud.say("DESEMPATE CONTRA O RELÓGIO", "%d conjuntos empatados · %d obstáculos · %s" % [l.size(), fences.size() - 6, "você abre" if k == 0 else ("você fecha" if k == l.size() - 1 else "você é o %dº a entrar" % (k + 1))], Hud.GOLD, 3.0))
	after(5.4, _jo_larga)
	return true


## Volta de um rival no desempate: quem corre mais arrisca mais. Mesmos obstáculos, mesma régua do jogador.
func _jo_rival(i: int) -> Array:
	var d := decide(i, {"placar": 0.0, "resta": 0.2})
	var corre := clampf(0.45 * float(d["agr"]) + 0.35 * float(d["risco"]) + 0.3 * (dom(i, "linha") - 0.4), 0.0, 1.0)
	var f := 0.0
	for k in fences.size() - 6:
		if rng.randf() < 0.145 - 0.10 * dom(i, "aproximacao") - 0.03 * dom(i, "cavalo") + 0.10 * corre:
			f += 4.0
	return [f, snappedf((L - 2.0 - s_ini) / lerpf(6.35, 7.35, corre) + 0.9 + rng.randfn(0.0, 0.35), 0.01)]


func _jo_larga() -> void:
	for k in fences.size():
		var f: Dictionary = fences[k]
		f["feito"] = k < 6
		f["ref"] = 0
		var vr: Array = f["vara"]
		for n in vr.size():
			(vr[n] as Node3D).transform = f["pos0"][n]
	falling = []
	nxt = 6
	s = s_ini
	v = 4.0
	faults = 0.0
	clock = 0.0
	vmax = 8.7
	vref = 7.1
	pace = 6.6
	allowed = snappedf((L - s_ini) / 5.6, 1.0)
	jmp = {}
	horse.ju = -1.0
	horse.jh = 0.0
	horse.gesto = {}
	state = "percurso"
	_place(0.0)
	_cams()
	cam.cut(cam.pos, cam.at, cam.zoom)
	Sfx.play("sino", 0.6)


## Melhor resultado do desempate até agora: [i, faltas, tempo] ou vazio.
func _jo_alvo() -> Array:
	var b: Array = []
	for i: int in jo["res"]:
		var r: Array = jo["res"][i]
		if b.is_empty() or float(r[0]) < float(b[1]) or (float(r[0]) == float(b[1]) and float(r[1]) < float(b[2])):
			b = [i, r[0], r[1]]
	return b


func _jo_fim() -> void:
	faults += ceilf(maxf(0.0, clock - allowed))
	var antes := _jo_alvo()
	jo["res"][me] = [faults, clock]
	horse.gait_to("trote", 0.5)
	var lidera := int(_jo_alvo()[0]) == me
	horse.gesto = {"t": 0.0, "nota": 1.0 if lidera else (0.1 if faults <= 0.0 else -0.6)}
	hud.say("%s · %s s" % ["LIMPO" if faults <= 0.0 else "%d PONTOS" % int(faults), Sport.fmt_time(clock)], "VOCÊ LIDERA O DESEMPATE" if lidera else "%s segue na frente" % str(people[int(antes[0])]["sobrenome"]), Hud.GOLD if lidera else Hud.WHITE, 2.4)
	cheer(1.0 if lidera else 0.4)
	note("desempate: eu %d em %.2f" % [int(faults), clock])
	# quem entra depois do jogador ainda pode passar
	var wait := 2.6
	var l: Array = jo["ordem"]
	for k in range(l.find(me) + 1, l.size()):
		var i: int = l[k]
		after(wait, func() -> void:
			var b := _jo_alvo()
			var r := _jo_rival(i)
			jo["res"][i] = r
			var passou := int(_jo_alvo()[0]) == i
			hud.say("%s · %s · %s s" % [str(people[i]["sobrenome"]).to_upper(), "LIMPO" if float(r[0]) <= 0.0 else "%d PONTOS" % int(r[0]), Sport.fmt_time(float(r[1]))], "assume a liderança" if passou else "%s continua na frente" % ("você" if int(b[0]) == me else str(people[int(b[0])]["sobrenome"])), Hud.CORAL if passou else Hud.WHITE, 1.9)
			(Sfx.aww(0.4) if passou else cheer(0.4)))
		wait += 2.1
	after(wait, func() -> void: finish(_order(), 2.6))


func _order() -> Array:
	var rows: Array = []
	for i in people.size():
		var r: Array = rival[i]
		if kind == "adestramento":
			var done := i != me or state == "fim"
			rows.append({"p": people[i], "valor": float(r[0]) if done else -1.0, "txt": (Sport.num(float(r[0]), 3) + " %") if done else ""})
		else:
			var done2 := i != me or state == "fim"
			var f := float(r[0]) if done2 else 999.0
			var tx := ""
			if done2:
				tx = (Sport.num(f, 0) if kind != "cce" else Sport.num(f, 1)) + " · " + Sport.fmt_time(float(r[1]), 1)
			var key := f * 1000.0 + float(r[1])
			if not jo.is_empty() and (jo["ordem"] as Array).has(i):
				# empatados no primeiro lugar: vale o desempate; quem ainda não entrou fica atrás de quem já entrou
				key = f * 1000.0 + 900.0
				if (jo["res"] as Dictionary).has(i):
					var q: Array = jo["res"][i]
					key = f * 1000.0 + float(q[0]) * 20.0 + float(q[1]) * 0.1
					tx = "%d/%d · %s" % [int(f), int(q[0]), Sport.fmt_time(float(q[1]))]
				else:
					tx = "%d/–" % int(f)
			rows.append({"p": people[i], "valor": key, "txt": tx})
	return Sport.rank(rows, kind != "adestramento")


# ------------------------------------------------------------------ laço

func _process(dt: float) -> void:
	if phase == "intro" and horse != null:
		horse.look = 4.0 * sin(pt * 0.7)
		horse.step(dt)
		horse.ride(A(), 0.0)


func _play() -> void:
	state = "percurso"
	clock = 0.0
	if kind == "adestramento":
		hud.say(str(moves[0]["nome"]).to_upper(), "Aperte as teclas no ritmo dos cascos", Hud.WHITE, 1.8)
	else:
		hud.say("VALENDO", "%d obstáculos · tempo concedido %d s" % [fences.size(), int(allowed)], Hud.WHITE, 1.8)
		v = 3.0
		Sfx.play("sino", 0.6)


func _tick(dt: float) -> void:
	if state == "fim":
		if not jo.is_empty() and phase == "play":
			# entre o percurso e o desempate o conjunto trota na arena
			v = move_toward(v, 2.6, dt * 3.0)
			s = minf(s + v * dt, L - 0.1)
			horse.ju = -1.0
			horse.jh = 0.0
			_fall(dt)
			_place(dt)
			if not horse.gesto.is_empty():
				horse.gesto["t"] = float(horse.gesto["t"]) + dt
			horse.ride(A(), 0.0)
			_cams()
		return
	if kind == "adestramento":
		_dressage(dt)
	else:
		_course(dt)
	_cams()


func _after(dt: float) -> void:
	v = move_toward(v, 0.0 if kind == "adestramento" else 3.3, dt * 3.0)
	s = minf(s + v * dt, L - 0.1)
	if horse.ju >= 0.0:
		horse.ju = -1.0
		horse.jh = 0.0
	_place(dt)
	if not horse.gesto.is_empty():
		horse.gesto["t"] = float(horse.gesto["t"]) + dt
	horse.ride(A(), 0.0)
	_cams()
	super._after(dt)


func _intro_cam(u: float) -> void:
	var t := _at(0.0)
	cam.to(t.origin + t.basis.z * lerpf(9.0, 6.0, u) + t.basis.x * lerpf(-6.0, 4.5, u) + Vector3(0, lerpf(3.0, 1.9, u), 0), t.origin + Vector3(0, 1.5, 0), 40, 3.0)


func _cams() -> void:
	var t := horse.global_transform
	var c := t.origin + Vector3(0, 1.5 + horse.jh * 0.5, 0)
	if kind == "adestramento":
		# câmera alta na lateral, como a da mesa dos juízes
		var cp := Vector3(13.5, 4.2, clampf(c.z * 0.6, -18.0, 18.0))
		cam.to(cp, c, clampf(rad_to_deg(2.0 * atan(3.1 / cp.distance_to(c))), 12.0, 40.0), 3.0)
		return
	if phase == "fim":
		cam.to(c + t.basis.z * 8.0 + t.basis.x * 3.0 + Vector3(0, 0.6, 0), c, 36, 3.0)
		return
	# atrás e um pouco de lado, mostrando o próximo obstáculo
	cam.to(c - t.basis.z * 8.5 + t.basis.x * 2.6 + Vector3(0, 2.3, 0), c + t.basis.z * 6.0 + Vector3(0, -0.4, 0), 46, 4.5)


func _chase() -> Array:
	if phase == "intro" or horse == null:
		return []
	return [horse.global_position + Vector3(0, 0.8, 0), horse.global_rotation.y, 6.5, 3.2]


func _hud(h: Hud) -> void:
	if phase == "intro":
		return
	h.board(str(ev["prova"]), _order())
	if kind == "adestramento":
		h.clock("%d/%d" % [mini(mi + 1, moves.size()), moves.size()], "movimento")
		if state != "fim" and mi < moves.size():
			var nova := mi > 0 and mt < 1.8
			h.slab(Rect2(h.W * 0.5 - 330, 44, 660, 88), Color(Hud.NAVY, 0.9), 14)
			h.text(Vector2(h.W * 0.5, 72), str(moves[mi]["nome"]) + ("  ·  vale em dobro" if int(moves[mi]["peso"]) > 1 else ""), 30, Hud.GOLD if nova else Hud.WHITE, "texto_forte", 0, 0, 620)
			var sub := "última figura" if mi == moves.size() - 1 else "a seguir: " + str(moves[mi + 1]["nome"]).to_lower()
			if nova:
				sub = "transição preparada" if prep_ok else "sem meia-parada: a transição perdeu ponto"
			h.text(Vector2(h.W * 0.5, 108), sub, 20, (Hud.TEAL if prep_ok else Hud.CORAL) if nova else Hud.DIM.lightened(0.3), "texto_forte", 0, 0, 620)
			rh.draw(h)
			var alvo := float(moves[mi]["imp"])
			h.bar(Rect2(h.W * 0.5 - 220, h.H - 206, 440, 16), tens, Hud.TEAL, Vector2(alvo - 0.16, alvo + 0.16), Vector2(alvo - 0.05, alvo + 0.05), "Impulsão" + ("  ·  quente demais" if tens > alvo + 0.16 else ("  ·  falta energia" if tens < alvo - 0.16 else "")))
			var resta := float(moves[mi]["d"]) - mt
			if resta < 1.6 and mi < moves.size() - 1 and meia > 1.7:
				h.hint("{x} meia-parada: prepara " + str(moves[mi + 1]["nome"]).to_lower(), h.H - 250, 23)
			var x := h.W - 348.0
			for i in marks.size():
				if float(marks[i]) >= 0.0:
					h.rect(Rect2(x + (i % 6) * 50, 150 + (i / 6) * 42, 46, 38), Color(Hud.NAVY2, 0.9), 4)
					h.text(Vector2(x + (i % 6) * 50 + 23, 169 + (i / 6) * 42), Sport.num(marks[i], 1), 22, Hud.GOLD if float(marks[i]) >= 8.0 else Hud.WHITE, "numero")
			h.hint("Ritmo dos cascos na linha  ·  {y} perna, mais impulsão  ·  {x} meia-parada, acalma e prepara", h.H - 50, 23)
		elif state == "fim" and juizes.size() == 5:
			var xj := h.W * 0.5 - 330.0
			for k in 5:
				h.slab(Rect2(xj + k * 134, h.H - 170, 126, 74), Color(Hud.NAVY, 0.92), 12)
				h.text(Vector2(xj + k * 134 + 63, h.H - 150), "JUIZ EM " + ["E", "H", "C", "M", "B"][k], 17, Hud.DIM.lightened(0.3), "texto_forte")
				h.text(Vector2(xj + k * 134 + 63, h.H - 120), Sport.num(float(juizes[k]), 1), 30, Hud.WHITE, "numero")
		return
	h.clock(Sport.fmt_time(clock, 1), "tempo concedido %d s" % int(allowed))
	var x2 := h.W - 348.0
	h.slab(Rect2(x2, 150, 300, 44), Color(Hud.CORAL if faults > 0.0 else Hud.NAVY, 0.92), 12)
	h.text(Vector2(x2 + 150, 172), "%s PONTOS PERDIDOS" % (Sport.num(faults, 0) if kind != "cce" else Sport.num(faults, 1)), 22, Hud.WHITE, "texto_forte")
	h.bar(Rect2(x2, 204, 300, 10), clampf((s - s_ini) / (L - s_ini), 0, 1), Hud.CORAL)
	if not jo.is_empty() and state != "fim":
		var b := _jo_alvo()
		h.slab(Rect2(x2, 226, 300, 40), Color(Hud.NAVY2, 0.94), 12)
		h.text(Vector2(x2 + 150, 246), "DESEMPATE · VOCÊ ABRE" if b.is_empty() else "A BATER: %s %d · %s" % [people[int(b[0])]["pais"], int(b[1]), Sport.fmt_time(float(b[2]))], 21, Hud.GOLD, "texto_forte")
	if state == "fim":
		return
	h.bar(Rect2(h.W * 0.5 - 220, h.H - 150, 440, 16), inverse_lerp(vmin, vmax, pace), Hud.TEAL, Vector2(inverse_lerp(vmin, vmax, vref - 0.5), inverse_lerp(vmin, vmax, vref + 0.7)), Vector2(-1, -1), "Ritmo")
	if kind == "cce":
		h.bar(Rect2(h.W * 0.5 - 220, h.H - 118, 440, 12), energy, Hud.GOLD, Vector2(-1, -1), Vector2(-1, -1), "Fôlego")
	if nxt < fences.size() and jmp.is_empty() and state == "percurso":
		var f: Dictionary = fences[nxt]
		var gap := float(f["s"]) - s
		var ideal := _ideal(f)
		if gap < ideal + 16.0:
			var delta := gap - ideal
			var lead := maxf(0.5,maxf(0.0,Ctl.aid(Ctl.Aid.TIMING)) * v * 0.14)
			h.ring(clampf(1.0 - delta / 16.0,0.0,1.0),delta >= -0.5 and delta <= lead,"a","PRONTO" if takeoff_queued else "SALTE")
	h.hint("{up}{down} ritmo do galope  ·  {a} salta quando o anel fecha" + ("  ·  acima da faixa o cavalo cansa" if kind == "cce" else ""), h.H - 50, 24)


func _bot(_dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	if state == "fim" or phase != "play":
		return
	if kind == "adestramento":
		rh.bot(0.5, rng)
		# impulsão: corrige com atraso e erro de mão, e prepara quase todas as transições
		_bot_t -= _dt
		if _bot_t <= 0.0:
			_bot_t = 0.35
			set_meta("bot_alvo", float(moves[mi]["imp"]) + rng.randfn(0.0, 0.11))
			set_meta("bot_prep", rng.randf() < 0.30)
		var e := float(get_meta("bot_alvo")) - tens
		Ctl.bot_btn["y"] = e > 0.07
		Ctl.bot_btn["x"] = e < -0.07 or (float(moves[mi]["d"]) - mt < 1.4 and meia > 1.7 and bool(get_meta("bot_prep")))
		return
	Ctl.bot_dir.y = 1.0 if pace < vref + 0.1 else (-1.0 if pace > vref + 0.5 else 0.0)
	if nxt < fences.size() and jmp.is_empty() and state == "percurso":
		var f: Dictionary = fences[nxt]
		if not has_meta("bot_e") or int(get_meta("bot_n", -1)) != nxt:
			set_meta("bot_e", rng.randfn(0.0, 0.42))
			set_meta("bot_n", nxt)
		Ctl.bot_btn["a"] = float(f["s"]) - s <= _ideal(f) + float(get_meta("bot_e"))
