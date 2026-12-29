class_name ShootRange
extends RefCounted
## Os três estandes do tiro esportivo: 10 m em ginásio, 50 m ao ar livre com bandeirolas de vento, e 25 m com alvos de
## luz verde e vermelha. A linha de tiro fica em X0 e o alvo em +X. Devolvem onde ficam postos, alvos, monitores e telões.

const X0 := -3.0
const GAP := 1.6


static func lane_z(k: int, n: int, gap := GAP) -> float:
	return (k - (n - 1) * 0.5) * gap


## Estande de 10 m: linha de tiro com um posto por atleta, alvos eletrônicos a 10 m, parede de fundo com para-balas e dois
## telões, e atrás dos atiradores os técnicos, o júri, as câmeras e a arquibancada.
static func indoor(w: Node3D, n: int, kind: String, R: float, title: String) -> Dictionary:
	var tela: Array = []
	Stage.arena(w, 13, maxf(10.0, n * GAP * 0.5 + 2.6), 10, {"open": [3], "height": 11.0, "seat": Color("#2457c8"), "seat2": Color("#17c3b2")})
	Stage.sky(w, "interno", 60)
	Stage.ground(w, "concreto", Vector2(60, 50), Vector3.ZERO, {"col": Color("#4c5676"), "col2": Color("#465070")})
	# tapete da linha de tiro e corredor dos alvos
	Stage.ground(w, "lona", Vector2(3.4, n * GAP + 1.2), Vector3(X0 - 0.4, 0.012, 0), {"col": Color("#27304f"), "col2": Color("#232b48")})
	var items: Array = [["l", X0 + 0.42, -n * GAP * 0.5, X0 + 0.42, n * GAP * 0.5]]
	for k in n + 1:
		items.append(["l", X0 + 1.3, (k - n * 0.5) * GAP, X0 + 9.2, (k - n * 0.5) * GAP])
	Stage.lines(w, items, 0.05, Color("#ff5a4e"), 0.016)
	var b := Build.new()
	var hz := n * GAP * 0.5 + 1.4
	# parede de fundo: painéis, para-balas e viga de luz
	b.color(Color("#dfe2ea"), 0.8)
	b.box(Vector3(X0 + 10.75, 3.0, 0), Vector3(0.3, 6.0, hz * 2 + 6))
	b.color(Color("#3b4262"), 0.85)
	for k in int(hz * 2 / 1.2) + 1:
		b.box(Vector3(X0 + 10.57, 1.35, -hz + k * 1.2), Vector3(0.06, 1.9, 1.12))
	b.color(Stage.NAVY, 0.7)
	b.box(Vector3(X0 + 10.57, 2.42, 0), Vector3(0.08, 0.16, hz * 2))
	b.color(Stage.CORAL, 0.6)
	b.box(Vector3(X0 + 10.56, 2.56, 0), Vector3(0.08, 0.06, hz * 2))
	b.color(Props.DARK, 0.5)
	b.box(Vector3(X0 + 9.5, 2.95, 0), Vector3(0.5, 0.12, hz * 2))
	b.color(Color(1.0, 0.97, 0.9), 0.3)
	b.glow = 2.6
	b.box(Vector3(X0 + 9.5, 2.88, 0), Vector3(0.36, 0.03, hz * 2 - 0.4))
	b.glow = 0.0
	b.color(Props.STEEL, 0.4)
	for s: float in [-1.0, 1.0]:
		b.cyl(Vector3(X0 + 9.5, 3.0, s * (hz - 0.2)), Vector3(X0 + 10.6, 3.6, s * (hz - 0.2)), 0.03, 6)
	# mureta baixa na frente dos alvos e laterais do corredor
	b.color(Color("#2b3150"), 0.8)
	b.box(Vector3(X0 + 9.3, 0.3, 0), Vector3(0.12, 0.6, hz * 2))
	for s: float in [-1.0, 1.0]:
		b.color(Color("#353c5c"), 0.85)
		b.box(Vector3(X0 + 5.4, 1.1, s * hz), Vector3(10.6, 2.2, 0.12))
		b.color(Stage.TEAL, 0.6)
		b.box(Vector3(X0 + 5.4, 2.24, s * hz), Vector3(10.6, 0.08, 0.14))
	# trilhos no teto do corredor (um par por posto)
	b.color(Props.STEEL, 0.4)
	for k in n:
		for dz: float in [-0.12, 0.12]:
			b.cyl(Vector3(X0 + 1.2, 2.75, lane_z(k, n) + dz), Vector3(X0 + 9.5, 2.75, lane_z(k, n) + dz), 0.012, 5)
	b.box(Vector3(X0 + 1.2, 2.78, 0), Vector3(0.08, 0.08, hz * 2))
	for s: float in [-1.0, 1.0]:
		b.cyl(Vector3(X0 + 1.2, 0, s * hz), Vector3(X0 + 1.2, 2.8, s * hz), 0.04, 8)
	# postos e alvos
	var fps: Array = []
	var cs: Array = []
	for k in n:
		var z := lane_z(k, n)
		fps.append(PropsPrecisao.firing_point(b, Props.xf(Vector3(X0, 0, z), 90.0), GAP))
		var c := Vector3(X0 + 10.0, 1.4, z)
		cs.append(c)
		PropsPrecisao.e_target(w, b, Props.xf(c, -90.0), kind, R, char(65 + k))
		# cadeira e bolsa atrás de cada posto
		Props.chair(b, Props.xf(Vector3(X0 - 2.0, 0, z + 0.2), 90.0))
		Props.bag(b, Props.xf(Vector3(X0 - 1.9, 0, z - 0.45), 20.0 + k * 31.0), [Stage.NAVY, Stage.CORAL, Stage.TEAL][k % 3])
	# técnicos, júri e câmeras atrás
	var seats: Array = []
	for k in n:
		seats.append(Props.chair(b, Props.xf(Vector3(X0 - 4.2, 0, lane_z(k, n) * 1.1), 90.0), Stage.TEAL))
		if k % 3 == 0:
			PropsPrecisao.scope(b, Props.xf(Vector3(X0 - 3.5, 0, lane_z(k, n) * 1.1 + 0.5), 90.0), 1.05)
	Props.barrier(b, Vector3(X0 - 5.2, 0, -hz), Vector3(X0 - 5.2, 0, hz))
	w.add_child(b.node())
	Props.people(w, seats, true, 5)
	Props.officials(w, Props.xf(Vector3(X0 - 6.6, 0, 0), 90.0), 4.2, {"txt": "JÚRI"})
	Props.camera_crew(w, Props.xf(Vector3(X0 - 3.0, 0, hz - 0.6), 150.0))
	Props.camera_crew(w, Props.xf(Vector3(X0 + 0.2, 0, -hz + 0.5), 35.0))
	Props.camera_crew(w, Props.xf(Vector3(X0 - 7.4, 0, -6.0), 75.0), 1.8)
	# telões da final sobre os alvos
	for s: float in [-1.0, 1.0]:
		tela.append(Props.scoreboard(w, Props.xf(Vector3(X0 + 10.5, 3.15, s * 3.3), -90.0), 5.6, 2.5, 0.0, title))
	Stage.label(w, "JOGOS MUNDIAIS 2028", Vector3(X0 + 10.52, 2.42, 0), 0.13, Color.WHITE, Vector3(0, -90, 0))
	var out: Array = []
	for k in n:
		out.append({"p": Vector3(X0, 0, lane_z(k, n)), "alvo": [cs[k]], "mon": fps[k]["mon"], "placa": fps[k]["placa"]})
	return {"postos": out, "tela": tela, "flags": [], "luz": []}


## Estande aberto: laje coberta na linha de tiro, gramado até a linha de alvos a `dist` metros, defletores no alto,
## barranco atrás. cols: alvos por posto (5 no tiro rápido). mat: colchonete no chão (três posições).
static func outdoor(w: Node3D, n: int, kind: String, R: float, title: String, dist: float, cols: int, gap: float, mat: bool) -> Dictionary:
	var hz := n * gap * 0.5 + 1.6
	Stage.sky(w, "dia", 65.0)
	Stage.ground(w, "grama", Vector2(320, 260), Vector3(30, -0.02, 0), {"scale": 0.9})
	Stage.patch(w, "grama", PackedVector2Array([Vector2(X0 + 2.2, -hz), Vector2(X0 + dist + 1.0, -hz), Vector2(X0 + dist + 1.0, hz), Vector2(X0 + 2.2, hz)]), 0.006, {"col": Color("#62a850"), "col2": Color("#58a048"), "corte": 0, "scale": 1.2})
	Stage.ground(w, "concreto", Vector2(9.6, hz * 2 + 2.0), Vector3(X0 - 2.6, 0.006, 0), {"col": Color("#a7a9b0"), "col2": Color("#9b9da6")})
	Stage.ground(w, "lona", Vector2(3.6, hz * 2 - 1.2), Vector3(X0 - 0.3, 0.016, 0), {"col": Color("#27304f"), "col2": Color("#232b48")})
	var items: Array = [["l", X0 + 0.75, -hz + 0.6, X0 + 0.75, hz - 0.6]]
	for k in n + 1:
		items.append(["l", X0 - 2.0, (k - n * 0.5) * gap, X0 + 1.4, (k - n * 0.5) * gap])
	Stage.lines(w, items, 0.05, Color("#ff5a4e"), 0.022)
	var b := Build.new()
	# cobertura da linha de tiro: pilares, viga, telha e forro com luz
	b.color(Color("#c9ccd4"), 0.5).mat("metal_pintado")
	var np := maxi(3, int(hz * 2 / 5.0) + 1)
	for k in np:
		var z := lerpf(-hz, hz, k / float(np - 1))
		for x: float in [X0 - 6.6, X0 + 1.9]:
			b.cyl(Vector3(x, 0, z), Vector3(x, 3.5 if x < X0 else 3.9, z), 0.075, 12)
		b.beam(Vector3(X0 - 6.9, 3.5, z), Vector3(X0 + 2.6, 3.95, z), 0.12, 0.2, Vector3.UP)
	b.color(Color("#e6e8ee"), 0.7)
	b.quad(Vector3(X0 - 7.3, 3.62, -hz - 0.6), Vector3(X0 + 2.9, 4.1, -hz - 0.6), Vector3(X0 + 2.9, 4.1, hz + 0.6), Vector3(X0 - 7.3, 3.62, hz + 0.6))
	b.color(Color("#3a4262"), 0.8)
	b.quad(Vector3(X0 - 7.3, 3.70, hz + 0.6), Vector3(X0 + 2.9, 4.18, hz + 0.6), Vector3(X0 + 2.9, 4.18, -hz - 0.6), Vector3(X0 - 7.3, 3.70, -hz - 0.6))
	b.color(Stage.CORAL, 0.6)
	b.box(Vector3(X0 + 2.92, 4.06, 0), Vector3(0.08, 0.34, hz * 2 + 1.2))
	# defletores: painéis suspensos que não deixam bala sair do estande
	for d: float in [dist * 0.28, dist * 0.6]:
		b.color(Color("#7b8296"), 0.7).mat("metal_pintado")
		for s: float in [-1.0, 1.0]:
			b.cyl(Vector3(X0 + d, 0, s * hz), Vector3(X0 + d, 5.4, s * hz), 0.09, 10)
		b.color(Color("#9a7448"), 0.85).mat("madeira")
		b.box(Vector3(X0 + d, 4.7, 0), Vector3(0.12, 1.3, hz * 2))
		b.color(Stage.NAVY, 0.7)
		b.box(Vector3(X0 + d - 0.07, 4.12, 0), Vector3(0.02, 0.14, hz * 2))
	# muros laterais e casa dos alvos
	for s: float in [-1.0, 1.0]:
		b.color(Color("#cfc8b8"), 0.9)
		b.box(Vector3(X0 + dist * 0.5 + 1.0, 1.1, s * (hz + 0.35)), Vector3(dist + 1.0, 2.2, 0.22))
		b.color(Stage.TEAL, 0.7)
		b.box(Vector3(X0 + dist * 0.5 + 1.0, 2.25, s * (hz + 0.35)), Vector3(dist + 1.0, 0.1, 0.28))
	b.color(Color("#bfc3cd"), 0.85)
	b.box(Vector3(X0 + dist + 1.6, 1.7, 0), Vector3(0.4, 3.4, hz * 2 + 0.6))
	b.color(Color("#2c3352"), 0.85)
	b.box(Vector3(X0 + dist + 1.36, 1.15, 0), Vector3(0.1, 1.9, hz * 2 - 0.2))
	b.color(Stage.NAVY, 0.7)
	b.box(Vector3(X0 + dist + 0.9, 3.35, 0), Vector3(1.9, 0.14, hz * 2 + 0.8))
	b.color(Color("#4f7f42"), 0.95).mat("tecido")
	for q: Array in [[2.4, 0.0, 6.0, 3.4], [6.0, 3.4, 9.0, 4.6], [9.0, 4.6, 14.0, 0.0]]:
		b.quad(Vector3(X0 + dist + float(q[0]), q[1], hz + 14), Vector3(X0 + dist + float(q[0]), q[1], -hz - 14), Vector3(X0 + dist + float(q[2]), q[3], -hz - 14), Vector3(X0 + dist + float(q[2]), q[3], hz + 14))
	var out: Array = []
	var luz: Array = []
	var num := 0
	for k in n:
		var z := lane_z(k, n, gap)
		var al: Array = []
		for c in cols:
			var zz := z + (c - (cols - 1) * 0.5) * 0.75
			var p := Vector3(X0 + dist, 1.4 if kind != "carabina50" else 1.0, zz)
			al.append(p)
			num += 1
			PropsPrecisao.range_target(w, b, Props.xf(p, -90.0), kind, R, str(num) if cols > 1 else char(65 + k))
			if cols > 1 or kind == "rapido":
				luz.append(PropsPrecisao.target_lamp(w, p + Vector3(-0.02, 0.42, 0)))
		# posto: tapete, monitor num pedestal baixo e placa na viga
		var t := Props.xf(Vector3(X0, 0, z), 90.0)
		if mat:
			b.color(Color("#3a4a6a"), 0.95).mat("tecido")
			b.rbox(Vector3(X0 - 0.45, 0.035, z), Vector3(2.1, 0.03, 0.82), 0.012)
			b.color(Color("#1d2338"), 0.95).mat("tecido")
			b.cyl(Vector3(X0 - 1.75, 0.09, z - 0.30), Vector3(X0 - 1.75, 0.09, z + 0.02), 0.075, 14)      # rolo de joelho
		else:
			b.color(Color("#d9dbe2"), 0.5)
			b.box(Vector3(X0 + 0.55, 0.78, z), Vector3(0.44, 0.04, minf(gap - 0.5, 1.2)))
			b.color(Stage.NAVY, 0.8)
			for s: float in [-1.0, 1.0]:
				b.box(Vector3(X0 + 0.55, 0.38, z + s * (minf(gap - 0.5, 1.2) * 0.5 - 0.03)), Vector3(0.44, 0.76, 0.03))
		var mz := z + minf(gap * 0.5 - 0.12, 0.72)
		b.color(Props.DARK, 0.4)
		b.cyl(Vector3(X0 + 0.55, 0, mz), Vector3(X0 + 0.55, 0.50 if mat else 1.0, mz), 0.018, 8)
		var my := 0.62 if mat else 1.12
		var mb := Basis(Vector3.UP, -PI * 0.5) * Basis(Vector3.RIGHT, -0.35)
		b.box(Vector3(X0 + 0.55, my, mz), Vector3(0.34, 0.24, 0.03), mb)
		b.color(Color(0.10, 0.16, 0.32), 0.25)
		b.glow = 1.1
		b.box(Vector3(X0 + 0.55, my, mz) + mb * Vector3(0, 0, 0.017), Vector3(0.31, 0.21, 0.004), mb)
		b.color(Color(0.04, 0.06, 0.14), 0.3)
		b.glow = 0.5
		b.box(Vector3(X0 + 2.0, 3.35, z), Vector3(0.03, 0.34, 0.92))
		b.glow = 0.0
		out.append({"p": Vector3(X0, 0.05 if mat else 0.0, z), "alvo": al, "mon": Transform3D(mb, Vector3(X0 + 0.55, my, mz) + mb * Vector3(0, 0, 0.021)),
			"placa": Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(X0 + 1.982, 3.35, z))})
	var seats: Array = []
	for k in n:
		seats.append(Props.chair(b, Props.xf(Vector3(X0 - 4.9, 0, lane_z(k, n, gap) * 0.98), 90.0), Stage.TEAL))
		Props.bag(b, Props.xf(Vector3(X0 - 3.3, 0, lane_z(k, n, gap) + 0.5), 20.0 + k * 31.0), [Stage.NAVY, Stage.CORAL, Stage.TEAL][k % 3])
		if k % 2 == 0:
			PropsPrecisao.scope(b, Props.xf(Vector3(X0 - 4.0, 0, lane_z(k, n, gap) + 0.45), 90.0), 1.05)
	Props.barrier(b, Vector3(X0 - 6.4, 0, -hz), Vector3(X0 - 6.4, 0, hz))
	w.add_child(b.node())
	Props.people(w, seats, true, 5)
	Props.officials(w, Props.xf(Vector3(X0 - 5.6, 0, hz - 1.6), 90.0), 3.0, {"txt": "JÚRI"})
	Props.camera_crew(w, Props.xf(Vector3(X0 - 3.4, 0, -hz + 0.7), 40.0))
	Props.camera_crew(w, Props.xf(Vector3(X0 + 1.2, 0, hz - 0.6), 200.0))
	Stage.stand(w, Vector3(X0 - 9.0, 0, -hz - 3.0), Vector3(X0 - 9.0, 0, hz + 3.0), 9)
	Stage.hills(w, 420, 60)
	var tr: Array = []
	for k in 34:
		tr.append(Vector3(X0 + dist + 18 + (k * 7) % 16, 0, -50 + k * 3.0))
	for k in 12:
		tr.append(Vector3(X0 + 6 + k * 5.5, 0, -hz - 8 - (k * 5) % 7))
		tr.append(Vector3(X0 + 4 + k * 5.5, 0, hz + 8 + (k * 3) % 7))
	Stage.trees(w, tr, "arvore", 3)
	var flags: Array = []
	if kind == "carabina50":
		for d: float in [10.0, 30.0]:
			for k in range(0, n + 1, 2):
				flags.append(PropsPrecisao.wind_flag(w, Vector3(X0 + d, 0, (k - n * 0.5) * gap), 1.15, Stage.GOLD if d < 20.0 else Stage.CORAL))
	var tela: Array = []
	for s: float in [-1.0, 1.0]:
		tela.append(Props.scoreboard(w, Props.xf(Vector3(X0 + dist + 0.6, 3.45, s * minf(hz * 0.5, 4.6)), -90.0), 6.4, 2.9, 0.0, title))
	return {"postos": out, "tela": tela, "flags": flags, "luz": luz}
