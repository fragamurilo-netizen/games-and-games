class_name PropsGinastica
extends RefCounted
## Aparelhos e entorno da ginástica artística, da rítmica e do nado artístico: trave, paralelas assimétricas, barra
## fixa, mesa de salto com pista, cavalo com alças, argolas, paralelas simétricas, trampolim, colchões, pódio dos
## aparelhos, banca de juízes, área de espera das atletas, aparelhos reserva da rítmica, cortina de entrada e, na
## piscina, arquibancada dos juízes em dois níveis e caixas de som subaquático.
## Tudo em Build, como em Props. As peças ficam em pé sobre a origem de `t` (o piso ou o tampo do pódio).

const WOOD := Color("#d8b888")
const STEEL := Color("#c8ccd8")
const MAT := Color("#3a8ae0")
const SUEDE := Color("#c9a27a")


## Colchão de chegada: c = centro no piso, h = espessura (20 cm o de base, 10 cm o adicional).
static func mat(b: Build, c: Vector3, sx: float, sz: float, h := 0.2, col := MAT) -> void:
	b.color(col, 0.9).mat("vinil")
	var rr := minf(0.035, h * 0.32)
	b.rbox(c + Vector3(0, h * 0.5, 0), Vector3(sx, h, sz), rr)
	b.color(col.darkened(0.3), 0.85).mat("vinil")
	b.rbox(c + Vector3(0, h * 0.2, 0), Vector3(sx + 0.012, h * 0.4, sz + 0.012), minf(rr, h * 0.19))
	# costura do contorno do tampo e alças de transporte nas laterais
	b.color(col.lightened(0.45), 0.9)
	var ix := sx * 0.5 - rr - 0.012
	var iz := sz * 0.5 - rr - 0.012
	var yy := h + 0.0006
	b.seam([c + Vector3(-ix, yy, -iz), c + Vector3(ix, yy, -iz), c + Vector3(ix, yy, iz), c + Vector3(-ix, yy, iz), c + Vector3(-ix, yy, -iz)], Vector3.UP, 0.02, 0.003)
	if h >= 0.15:
		b.color(col.darkened(0.45), 0.8).mat("lona")
		var na := maxi(1, int(sz / 2.0))
		for i in na:
			var zz := -sz * 0.5 + sz * (i + 0.5) / na
			for sd: float in [-1.0, 1.0]:
				var xx := sd * (sx * 0.5 + 0.008)
				b.tube([c + Vector3(xx, h * 0.62, zz - 0.11), c + Vector3(xx + sd * 0.02, h * 0.5, zz - 0.07), c + Vector3(xx + sd * 0.02, h * 0.5, zz + 0.07), c + Vector3(xx, h * 0.62, zz + 0.11)], 0.008, 5, false, -1.0)
	# emendas dos módulos
	b.color(col.darkened(0.16), 0.9).mat("vinil")
	var n := maxi(1, int(round(sz / 2.0)))
	for i in range(1, n):
		b.box(c + Vector3(0, h + 0.001, -sz * 0.5 + sz * i / n), Vector3(sx - 0.04, 0.003, 0.025))


## Faixa branca de chegada no colchão.
static func landing_lines(b: Build, c: Vector3, sx: float, sz: float, y: float) -> void:
	b.color(Color.WHITE, 0.9).mat("lona")
	for s: float in [-1.0, 1.0]:
		b.box(c + Vector3(s * sx * 0.5, y, 0), Vector3(0.05, 0.004, sz))
		b.box(c + Vector3(0, y, s * sz * 0.5), Vector3(sx, 0.004, 0.05))


## Trampolim de impulso: a parte alta fica em -Z (para onde a ginasta salta).
static func springboard(b: Build, t: Transform3D) -> void:
	var old := b.xf
	b.at(t)
	b.color(Color("#30364f"), 0.7).mat("metal_pintado")
	b.box(Vector3(0, 0.02, 0), Vector3(0.6, 0.04, 1.2))
	b.color(STEEL, 0.4).mat("cromado")
	for x: float in [-0.18, 0.18]:
		b.cyl(Vector3(x, 0.04, -0.42), Vector3(x, 0.17, -0.42), 0.035, 8)
	b.color(Color("#3a6ab0"), 0.85).mat("carpete")
	b.rbox(Vector3(0, 0.125, -0.02), Vector3(0.6, 0.03, 1.22), 0.012, Basis(Vector3.RIGHT, 0.155))
	b.color(Color.WHITE, 0.9).mat("lona")
	b.box(Vector3(0, 0.185, -0.36), Vector3(0.6, 0.006, 0.05), Basis(Vector3.RIGHT, 0.155))
	b.at(old)


## Trave de equilíbrio: 5 m x 10 cm, tampo a 1,25 m, ao longo de Z. Pés com sapatas reguláveis.
static func beam(b: Build, t: Transform3D, top := 1.25) -> void:
	var old := b.xf
	b.at(t)
	b.color(SUEDE, 0.85).mat("couro")
	b.rbox(Vector3(0, top - 0.065, 0), Vector3(0.10, 0.13, 5.0), 0.022)
	b.color(SUEDE.darkened(0.25), 0.8).mat("couro")
	b.rbox(Vector3(0, top - 0.1, 0), Vector3(0.13, 0.06, 4.96), 0.02)
	for s: float in [-2.5, 2.5]:
		b.box(Vector3(0, top - 0.065, s), Vector3(0.106, 0.134, 0.03))
	for s: float in [-1.75, 1.75]:
		b.color(STEEL, 0.3).mat("cromado")
		b.cyl(Vector3(0, 0.1, s), Vector3(0, top - 0.13, s), 0.05, 12)
		b.color(Color("#30364f"), 0.5).mat("metal_pintado")
		b.cyl(Vector3(0, 0.55, s), Vector3(0, 0.63, s), 0.065, 12)
		b.box(Vector3(0, top - 0.15, s), Vector3(0.2, 0.05, 0.3))
		# pé em T com sapatas
		b.color(STEEL, 0.35).mat("metal_pintado")
		b.box(Vector3(0, 0.08, s), Vector3(1.3, 0.07, 0.14))
		b.box(Vector3(0, 0.08, s + signf(s) * 0.25), Vector3(0.12, 0.06, 0.5))
		b.color(Color("#15192c"), 0.8).mat("borracha")
		for x: float in [-0.6, 0.6]:
			b.cyl(Vector3(x, 0, s), Vector3(x, 0.05, s), 0.07, 8)
	b.at(old)


## Cabos tensores de uma barra: do alto de cada montante até o piso, com esticador e ancoragem.
static func _cables(b: Build, x: float, y: float, z: float, dz: float) -> void:
	for sz: float in [-1.0, 1.0]:
		var a := Vector3(x, y, z)
		var c := Vector3(x * 1.75, 0.03, z + sz * dz)
		b.color(Color("#9aa0b4"), 0.4).mat("galvanizado")
		b.cyl(a, c, 0.006, 5)
		# esticador
		var m := a.lerp(c, 0.82)
		var d := (c - a).normalized()
		b.color(Color("#d8a23a"), 0.4).mat("metal_escovado")
		b.cyl(m - d * 0.09, m + d * 0.09, 0.016, 6)
		# ancoragem
		b.color(Color("#30364f"), 0.5).mat("metal_pintado")
		b.cyl(Vector3(c.x, 0, c.z), Vector3(c.x, 0.03, c.z), 0.07, 8)
		b.ring(c + Vector3(0, 0.03, 0), 0.03, 0.008, Vector3(1, 0, 0), 8, 5)


static func _upright(b: Build, x: float, y: float, z: float) -> void:
	b.color(STEEL, 0.3).mat("cromado")
	b.cyl(Vector3(x, 0.0, z), Vector3(x, y * 0.62, z), 0.034, 10)
	b.cyl(Vector3(x, y * 0.6, z), Vector3(x, y + 0.06, z), 0.024, 10)
	b.color(Color("#30364f"), 0.5).mat("metal_pintado")
	b.cyl(Vector3(x, y * 0.58, z), Vector3(x, y * 0.64, z), 0.045, 10)
	b.box(Vector3(x, 0.03, z), Vector3(0.36, 0.06, 0.5))
	b.cyl(Vector3(x - signf(x) * 0.03, y, z), Vector3(x + signf(x) * 0.05, y, z), 0.035, 8)


## Paralelas assimétricas: barra alta a 2,50 m em z = 0 e baixa a 1,70 m em z = gap (medidas do piso).
## Devolve [[altura, z], [altura, z]] no espaço de `t`.
static func uneven(b: Build, t: Transform3D, hi := 2.5, lo := 1.7, gap := 1.6) -> Array:
	var old := b.xf
	b.at(t)
	for br: Array in [[hi, 0.0, -1.0], [lo, gap, 1.0]]:
		var y: float = br[0]
		var z: float = br[1]
		b.color(WOOD, 0.35).mat("madeira")
		b.cyl(Vector3(-1.2, y, z), Vector3(1.2, y, z), 0.02, 10)
		for x: float in [-1.2, 1.2]:
			_upright(b, x, y, z)
			# cada montante tem um cabo para fora e a travessa que liga as duas barras embaixo
			var c := Vector3(x * 1.75, 0.03, z + float(br[2]) * 2.0)
			b.color(Color("#9aa0b4"), 0.4).mat("galvanizado")
			b.cyl(Vector3(x, y, z), c, 0.006, 5)
			var m := Vector3(x, y, z).lerp(c, 0.82)
			var d := (c - Vector3(x, y, z)).normalized()
			b.color(Color("#d8a23a"), 0.4).mat("metal_escovado")
			b.cyl(m - d * 0.09, m + d * 0.09, 0.016, 6)
			b.color(Color("#30364f"), 0.5).mat("metal_pintado")
			b.cyl(Vector3(c.x, 0, c.z), Vector3(c.x, 0.03, c.z), 0.07, 8)
	b.color(STEEL, 0.35).mat("metal_pintado")
	for x: float in [-1.2, 1.2]:
		b.box(Vector3(x, 0.03, gap * 0.5), Vector3(0.1, 0.05, gap))
	b.at(old)
	return [[hi, 0.0], [lo, gap]]


## Barra fixa: aço a 2,80 m do piso, com quatro cabos.
static func high_bar(b: Build, t: Transform3D, h := 2.8) -> Array:
	var old := b.xf
	b.at(t)
	b.color(Color("#e4e8f0"), 0.2).mat("cromado")
	b.cyl(Vector3(-1.2, h, 0), Vector3(1.2, h, 0), 0.014, 10)
	for x: float in [-1.2, 1.2]:
		_upright(b, x, h, 0.0)
		_cables(b, x, h, 0.0, 2.0)
	b.at(old)
	return [[h, 0.0]]


## Mesa de salto com pista de corrida (para +Z), trampolim e colchões de chegada (em -Z).
static func vault(b: Build, t: Transform3D, run := 16.0, h := 1.25) -> void:
	var old := b.xf
	b.at(t)
	# pista
	b.color(Color("#2f6fd0"), 0.9).mat("carpete")
	b.box(Vector3(0, 0.012, 1.4 + run * 0.5), Vector3(1.0, 0.024, run))
	b.color(Color.WHITE, 0.9).mat("lona")
	for s: float in [-0.5, 0.5]:
		b.box(Vector3(s, 0.026, 1.4 + run * 0.5), Vector3(0.05, 0.004, run))
	for k in int(run / 5.0) + 1:
		b.box(Vector3(0, 0.026, 1.4 + k * 5.0), Vector3(1.0, 0.004, 0.05))
	springboard(b, t * Transform3D(Basis.IDENTITY, Vector3(0, 0.024, 1.75)))
	b.at(t)
	# coluna e mesa (língua)
	b.color(Color("#30364f"), 0.5).mat("metal_pintado")
	b.box(Vector3(0, 0.03, 0), Vector3(1.2, 0.06, 1.4))
	b.color(STEEL, 0.3).mat("cromado")
	b.cyl(Vector3(0, 0.06, 0), Vector3(0, h - 0.22, 0), 0.09, 12)
	b.color(Color("#30364f"), 0.5).mat("metal_pintado")
	b.cyl(Vector3(0, h * 0.5, 0), Vector3(0, h * 0.5 + 0.1, 0), 0.11, 12)
	b.color(Color("#b8452f"), 0.8).mat("couro")
	b.rbox(Vector3(0, h - 0.11, 0.0), Vector3(0.95, 0.22, 1.2), 0.07, Basis.IDENTITY, 3)
	b.rbox(Vector3(0, h - 0.17, 0.66), Vector3(0.95, 0.17, 0.34), 0.07, Basis(Vector3.RIGHT, 0.5), 3)
	b.color(Color("#d0d4de"), 0.7).mat("couro")
	b.rbox(Vector3(0, h - 0.006, 0.0), Vector3(0.82, 0.02, 1.02), 0.009)
	# chegada: colchão de 20 cm com corredor marcado e o adicional de 10 cm
	mat(b, Vector3(0, 0, -3.9), 2.6, 6.0, 0.2)
	mat(b, Vector3(0, 0.2, -3.4), 2.0, 4.0, 0.1, Color("#2a6ad0"))
	b.color(Color.WHITE, 0.9).mat("lona")
	for s: float in [-0.47, 0.47]:
		b.box(Vector3(s, 0.303, -3.4), Vector3(0.05, 0.004, 4.0))
	b.at(old)


## Cavalo com alças: 1,60 m de comprimento, tampo a 1,15 m do piso, alças de 12 cm a 42 cm uma da outra.
static func pommel(b: Build, t: Transform3D) -> void:
	var old := b.xf
	b.at(t)
	mat(b, Vector3.ZERO, 4.0, 4.0, 0.1)
	b.color(Color("#30364f"), 0.5).mat("metal_pintado")
	b.box(Vector3(0, 0.13, 0), Vector3(0.9, 0.06, 0.7))
	b.color(STEEL, 0.3).mat("cromado")
	b.cyl(Vector3(0, 0.16, 0), Vector3(0, 0.86, 0), 0.07, 14)
	b.color(SUEDE.darkened(0.1), 0.8).mat("couro")
	b.tube([Vector3(-0.8, 0.975, 0), Vector3(-0.77, 0.975, 0), Vector3(-0.70, 0.975, 0), Vector3(0.70, 0.975, 0), Vector3(0.77, 0.975, 0), Vector3(0.8, 0.975, 0)], [0.10, 0.155, 0.175, 0.175, 0.155, 0.10], 18)
	b.color(Color("#d8d2c2"), 0.7).mat("lona")
	for x: float in [-0.36, 0.36]:
		b.ring(Vector3(x, 0.975, 0), 0.1752, 0.004, Vector3(1, 0, 0), 28, 6)
	b.color(Color("#e8e2d0"), 0.5).mat("plastico")
	for x: float in [-0.21, 0.21]:
		b.tube([Vector3(x, 1.12, -0.145), Vector3(x, 1.235, -0.13), Vector3(x, 1.268, -0.085), Vector3(x, 1.27, 0.0), Vector3(x, 1.268, 0.085), Vector3(x, 1.235, 0.13), Vector3(x, 1.12, 0.145)], 0.017, 10)
	b.at(old)


## Argolas: pórtico de 5,80 m; argolas a 2,80 m do piso (3 m de cabo). com = falso deixa só o pórtico, para a prova em que
## os cabos se mexem (ring_unit).
static func rings(b: Build, t: Transform3D, com := true) -> void:
	var old := b.xf
	b.at(t)
	if com:
		mat(b, Vector3.ZERO, 2.4, 6.0, 0.2)
	b.color(STEEL, 0.3).mat("cromado")
	for x: float in [-1.45, 1.45]:
		b.cyl(Vector3(x, 0, 0), Vector3(x, 5.62, 0), 0.045, 12)
		b.box(Vector3(x, 0.03, 0), Vector3(0.4, 0.06, 1.2))
		_cables(b, x, 5.4, 0.0, 3.2)
	b.tube([Vector3(-1.45, 5.62, 0), Vector3(-1.2, 5.82, 0), Vector3(1.2, 5.82, 0), Vector3(1.45, 5.62, 0)], 0.045, 12)
	for x: float in [-0.25, 0.25]:
		b.color(Color("#30364f"), 0.4).mat("metal_pintado")
		b.cyl(Vector3(x, 5.80, 0), Vector3(x, 5.70, 0), 0.03, 10)
		if com:
			_argola(b, Vector3(x, 5.8, 0), 3.0)
	b.at(old)


## Um cabo com a fita de couro e a argola de madeira, da ponta de cima (topo) para baixo; o fundo da argola fica a L.
static func _argola(b: Build, topo: Vector3, L: float) -> void:
	b.color(Color("#9aa0b4"), 0.4).mat("galvanizado")
	b.cyl(topo, topo + Vector3(0, -(L - 0.86), 0), 0.005, 6)
	b.cyl(topo + Vector3(0, -(L - 0.90), 0), topo + Vector3(0, -(L - 0.82), 0), 0.013, 8)
	b.color(Color("#e8e2d0"), 0.7).mat("lona")
	b.box(topo + Vector3(0, -(L - 0.52), 0), Vector3(0.006, 0.66, 0.035))
	b.color(WOOD, 0.4).mat("madeira")
	b.ring(topo + Vector3(0, -(L - 0.104), 0), 0.104, 0.014, Vector3(1, 0, 0), 28, 10)


## Cabo com argola que se mexe. Mire com ring_aim.
static func ring_unit(pai: Node, topo: Vector3, L := 3.0) -> Node3D:
	var b := Build.new()
	_argola(b, Vector3.ZERO, L)
	var n: Node3D = b.node()
	n.position = topo
	n.set_meta("L", L)
	pai.add_child(n)
	return n


## Aponta o cabo para a mão. eixo = direção da barra dentro da palma: a argola gira no cabo para acompanhar.
static func ring_aim(n: Node3D, topo: Vector3, mao: Vector3, eixo := Vector3(0, 0, 1)) -> void:
	var v := topo - mao
	var y := v.normalized()
	var x := y.cross(eixo)
	x = x.normalized() if x.length() > 0.25 else y.cross(Vector3(0, 0, 1)).normalized()
	n.transform = Transform3D(Basis(x, y * (v.length() / float(n.get_meta("L"))), x.cross(y)), topo)


## Paralelas simétricas: barras de 3,5 m a 2,0 m do piso.
static func pbars(b: Build, t: Transform3D) -> void:
	var old := b.xf
	b.at(t)
	mat(b, Vector3.ZERO, 3.2, 6.0, 0.2)
	b.color(Color("#30364f"), 0.5).mat("metal_pintado")
	b.box(Vector3(0, 0.23, 0), Vector3(0.9, 0.06, 2.5))
	for x: float in [-0.24, 0.24]:
		b.color(WOOD, 0.4).mat("madeira")
		b.cyl(Vector3(x, 2.0, -1.75), Vector3(x, 2.0, 1.75), 0.022, 10)
		for z: float in [-1.15, 1.15]:
			b.color(STEEL, 0.3).mat("cromado")
			b.cyl(Vector3(x * 1.5, 0.26, z), Vector3(x, 1.96, z), 0.03, 10)
			b.color(Color("#30364f"), 0.5).mat("metal_pintado")
			b.cyl(Vector3(x * 1.26, 1.0, z), Vector3(x * 1.22, 1.1, z), 0.042, 10)
	b.at(old)


## Pódio de aparelho com o tampo em y = 0 do nó devolvido (o piso do ginásio fica h abaixo).
static func podium(parent: Node3D, c: Vector3, hw: float, hd: float, h: float, o: Dictionary = {}) -> Node3D:
	var n := Node3D.new()
	n.position = Vector3(c.x, -h, c.z)
	parent.add_child(n)
	PropsLutas.platform(n, hw, hd, h, o)
	var top := Node3D.new()
	top.position = Vector3(c.x, 0, c.z)
	parent.add_child(top)
	return top


## Banca de juízes: mesa com monitores e gente, mais a plaquinha do painel ("PAINEL D", "PAINEL E").
static func judges(parent: Node3D, t: Transform3D, w: float, txt: String, mon := -1) -> void:
	Props.officials(parent, t, w, {"mon": mon if mon >= 0 else int(w / 0.85), "txt": txt, "col": Color("#1c2a5a")})
	Stage.label(parent, txt, t * Vector3(0, 0.36, 0.392), 0.2, Color(1, 1, 1, 0.9), Vector3(0, rad_to_deg(t.basis.get_euler().y), 0))


## Fila de cadeiras da área de espera, com bolsas e garrafas. Devolve os lugares.
static func wait_area(b: Build, t: Transform3D, n := 7, col := Color("#17C3B2")) -> Array:
	var seats: Array = []
	for i in n:
		var x := (i - (n - 1) * 0.5) * 0.72
		seats.append(Props.chair(b, t * Transform3D(Basis.IDENTITY, Vector3(x, 0, 0)), col))
		if i % 2 == 0:
			Props.bag(b, t * Transform3D(Basis(Vector3.UP, 0.4 * (i - 3)), Vector3(x + 0.1, 0, -0.75)), [Props.NAVY, Props.CORAL, Props.TEAL][i % 3], 0.6)
	Props.cooler(b, t * Transform3D(Basis.IDENTITY, Vector3((n * 0.5 + 0.6) * 0.72, 0, 0.1)))
	return seats


## Aparelhos reserva da rítmica na borda do tablado: arcos em pé, bolas, maças e fitas enroladas num suporte baixo.
static func rhythmic_rack(b: Build, t: Transform3D) -> void:
	var old := b.xf
	b.at(t)
	b.color(Color("#30364f"), 0.6).mat("carpete")
	b.box(Vector3(0, 0.06, 0), Vector3(1.6, 0.12, 0.5))
	var cols := [Color("#ff5a9e"), Color("#ffc83d"), Color("#17c3b2"), Color("#8f6bff")]
	for i in 2:
		b.color(cols[i], 0.4).mat("plastico")
		b.ring(Vector3(-0.55 + i * 0.1, 0.56, 0.0), 0.44, 0.012, Vector3(0.25 + i * 0.1, 0, 1).normalized(), 28, 6)
	for i in 2:
		b.color(cols[2 + i], 0.35).mat("borracha")
		b.ball(Vector3(0.1 + i * 0.26, 0.215, 0.05), 0.095, 12)
	for i in 2:
		b.color(cols[i], 0.4).mat("plastico")
		var p := Vector3(0.62, 0.15, -0.12 + i * 0.2)
		b.tube([p + Vector3(-0.2, 0, 0), p + Vector3(-0.12, 0, 0), p + Vector3(0.1, 0, 0), p + Vector3(0.2, 0, 0)], [0.014, 0.012, 0.03, 0.022], 8)
	# fita enrolada no estilete
	b.color(Color.WHITE, 0.4).mat("plastico")
	b.cyl(Vector3(-0.1, 0.14, -0.16), Vector3(0.45, 0.14, -0.16), 0.006, 5)
	b.color(Color("#ff5a4e"), 0.5).mat("tecido")
	b.cyl(Vector3(-0.16, 0.15, -0.16), Vector3(-0.1, 0.15, -0.16), 0.045, 10)
	b.at(old)


## Cortina de entrada: painel alto com vão no meio, faixas de luz e o nome dos Jogos.
static func curtain(parent: Node3D, t: Transform3D, w := 12.0, h := 4.2) -> void:
	var b := Build.new()
	b.at(t)
	b.color(Color("#141a3a"), 0.9).mat("tecido")
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(s * (w * 0.25 + 0.7), h * 0.5, 0), Vector3(w * 0.5 - 1.4, h, 0.25))
	b.box(Vector3(0, h - 0.6, 0), Vector3(2.8, 1.2, 0.25))
	b.color(Color("#0b1028"), 1.0).mat("tecido")
	b.box(Vector3(0, (h - 1.2) * 0.5, -0.6), Vector3(2.8, h - 1.2, 0.05))
	for s: float in [-1.0, 1.0]:
		b.color(Props.CORAL if s < 0 else Props.TEAL, 0.5)
		b.glow = 1.6
		b.box(Vector3(s * 1.45, (h - 1.2) * 0.5, 0.13), Vector3(0.08, h - 1.2, 0.02))
		b.glow = 0.0
	b.color(Props.GOLD, 0.5)
	b.glow = 1.2
	b.box(Vector3(0, h - 1.22, 0.13), Vector3(2.9, 0.06, 0.02))
	b.glow = 0.0
	parent.add_child(b.node())
	var yaw := rad_to_deg(t.basis.get_euler().y)
	Stage.label(parent, "JOGOS MUNDIAIS 2028", t * Vector3(0, h - 0.62, 0.14), 0.3, Color.WHITE, Vector3(0, yaw, 0))
	for s: float in [-1.0, 1.0]:
		Stage.label(parent, "PODIUM", t * Vector3(s * (w * 0.25 + 0.7), h * 0.55, 0.14), 0.7, Color(1, 1, 1, 0.5), Vector3(0, yaw, 0))


## Arquibancada dos juízes na borda da piscina: dois níveis com mesa corrida e gente. w = largura.
static func judge_stand(parent: Node3D, t: Transform3D, w := 6.0, txt := "EXECUÇÃO") -> void:
	var b := Build.new()
	b.at(t)
	b.color(Color("#30364f"), 0.8).mat("carpete")
	b.box(Vector3(0, 0.3, -1.9), Vector3(w + 0.4, 0.6, 1.6))
	b.color(Props.GOLD, 0.6).mat("metal_escovado")
	b.box(Vector3(0, 0.585, -1.09), Vector3(w + 0.4, 0.03, 0.02))
	Props.steps(b, t * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(w * 0.5 + 0.2, 0, -1.9)), 1.0, 0.6, 3)
	parent.add_child(b.node())
	judges(parent, t, w, txt)
	judges(parent, t * Transform3D(Basis.IDENTITY, Vector3(0, 0.6, -1.7)), w, "IMPRESSÃO ARTÍSTICA")


## Caixa de som subaquático presa na parede da piscina (a face olha para +Z da peça), com o cabo até a borda.
static func uw_speaker(b: Build, t: Transform3D) -> void:
	var old := b.xf
	b.at(t)
	b.color(Color("#e8eaf0"), 0.5).mat("plastico")
	b.rbox(Vector3(0, -0.9, 0.08), Vector3(0.42, 0.42, 0.16), 0.04)
	b.color(Color("#20263c"), 0.6).mat("borracha")
	b.cyl(Vector3(0, -0.9, 0.16), Vector3(0, -0.9, 0.175), 0.16, 14)
	b.color(Color("#15192c"), 0.7).mat("borracha")
	b.cyl(Vector3(0.12, -0.7, 0.04), Vector3(0.12, 0.02, 0.02), 0.012, 5)
	b.cyl(Vector3(0.12, 0.02, 0.02), Vector3(0.12, 0.02, -0.5), 0.012, 5)
	b.at(old)


## Caixa de som de borda (retorno da música para as nadadoras), virada para +Z.
static func deck_speaker(b: Build, t: Transform3D) -> void:
	var old := b.xf
	b.at(t)
	b.color(Color("#15192c"), 0.7).mat("plastico")
	b.cyl(Vector3(0, 0, 0), Vector3(0, 1.2, 0), 0.02, 6)
	b.lathe(Vector3.ZERO, [[0.25, 0.0], [0.25, 0.03], [0.02, 0.06]], 8)
	b.rbox(Vector3(0, 1.45, 0), Vector3(0.34, 0.52, 0.3), 0.03)
	b.color(Color("#3b4160"), 0.5).mat("tecido")
	b.cyl(Vector3(0, 1.36, 0.15), Vector3(0, 1.36, 0.16), 0.12, 12)
	b.cyl(Vector3(0, 1.6, 0.15), Vector3(0, 1.6, 0.16), 0.05, 10)
	b.at(old)
