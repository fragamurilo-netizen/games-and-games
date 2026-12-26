class_name PropsJogo
extends RefCounted
## Peças de jogo dos esportes de bola, com o acabamento da instalação oficial: cesta de basquete (tabela de vidro com
## moldura, fita de luz, aro com molas, rede de pano, braço e base acolchoada, relógio de posse), acabamento das traves
## (estacas e fitas da rede, suportes traseiros, luvas na base), bandeirinha de escanteio que balança, postes em H do
## rúgbi com protetor e postes de vôlei com antenas, proteção e cadeira do árbitro.
## As medidas de jogo (aro, tabela, largura do gol) vêm de quem chama: aqui só entra o que se vê.

const WHITE := Color("#f4f6fa")
const STEEL := Color("#c8ccd4")
const NAVY := Color("#16204a")


# ------------------------------------------------------------------ basquete

## Cesta completa do lado s (-1 ou 1). A tabela fica em z = s * (HL - 1,2) e o aro em z = s * (HL - 1,575).
## o: {"meia": true no 3x3 (base de rua, com rodas e proteção), "posse": segundos do relógio de posse}.
## Devolve {no (tudo), rede (nó no centro do aro: a prova pode esticar e girar), relogio (Label3D), luz (material da
## fita da tabela), panos (as tiras de NetCloth da rede)}.
static func hoop(parent: Node3D, s: float, HL: float, RIM: float, o: Dictionary = {}) -> Dictionary:
	var street := bool(o.get("meia", false))
	var bz := s * (HL - 1.2)
	var hz := s * (HL - 1.575)
	var hn := Node3D.new()
	parent.add_child(hn)
	var b := Build.new()
	var pad := Color("#e0603a") if street else Color("#2a3f9a")
	var Z := func(d: float) -> float: return s * (HL + d)
	# base com lastro e rodas; na frente, a proteção acolchoada até 2,15 m
	b.color(NAVY, 0.55).mat("metal_pintado")
	b.box(Vector3(0, 0.42, Z.call(2.15)), Vector3(1.25, 0.62, 1.9))
	b.color(Color("#0e1430"), 0.7).mat("ferro")
	b.box(Vector3(0, 0.80, Z.call(2.55)), Vector3(1.05, 0.22, 0.9))
	b.color(Color("#1a1c22"), 0.6).mat("borracha")
	for x: float in [-0.56, 0.56]:
		for d: float in [1.35, 2.95]:
			b.cyl(Vector3(x - 0.05, 0.10, Z.call(d)), Vector3(x + 0.05, 0.10, Z.call(d)), 0.10, 12)
	var ph := 1.5 if street else 1.12
	b.color(pad, 0.85).mat("vinil")
	b.rbox(Vector3(0, ph * 0.5 + 0.02, Z.call(1.14)), Vector3(1.36, ph, 0.16), 0.045)
	for x: float in [-0.68, 0.68]:
		b.rbox(Vector3(x, ph * 0.5 + 0.02, Z.call(1.75)), Vector3(0.10, ph, 1.1), 0.035)
	# costuras da capa e ilhoses da amarração
	b.color(pad.lightened(0.4), 0.9)
	for x: float in [-0.45, 0.0, 0.45]:
		b.seam([Vector3(x, 0.06, Z.call(1.14) - s * 0.082), Vector3(x, ph - 0.02, Z.call(1.14) - s * 0.082)], Vector3(0, 0, -s))
	b.color(pad, 0.85).mat("vinil")
	b.color(pad.lightened(0.25), 0.85).mat("vinil")
	b.box(Vector3(0, ph - 0.08, Z.call(1.055)), Vector3(1.36, 0.10, 0.02))
	# braço: duas longarinas da base até atrás da tabela, com travessas, escora e o pistão de regulagem
	var A := Vector3(0, 0.95, Z.call(2.25))
	var E := Vector3(0, 3.42, Z.call(0.25))
	var C := Vector3(0, 3.42, bz + s * 0.16)
	b.color(Color("#1d2a5c"), 0.45).mat("metal_pintado")
	for x: float in [-0.17, 0.17]:
		b.tube([A + Vector3(x, 0, 0), E + Vector3(x, 0, 0), C + Vector3(x, 0, 0)], 0.055, 8)
		b.cyl(Vector3(x, 0.75, Z.call(1.35)), A.lerp(E, 0.55) + Vector3(x, 0, 0), 0.04, 8)
	for k in 5:
		var q := A.lerp(E, (k + 0.6) / 5.0)
		b.cyl(q + Vector3(-0.17, 0, 0), q + Vector3(0.17, 0, 0), 0.03, 6)
	b.color(STEEL, 0.25).mat("cromado")
	b.cyl(Vector3(0, 0.78, Z.call(1.9)), A.lerp(E, 0.35), 0.035, 8)
	# espuma em volta do braço até 2,15 m, onde um jogador pode bater
	b.color(pad, 0.85).mat("vinil")
	var bd := (E - A).normalized()
	var p0 := A.lerp(E, 0.08)
	var p1 := A + bd * ((2.15 - A.y) / bd.y)
	b.rbox((p0 + p1) * 0.5, Vector3(0.52, 0.22, p0.distance_to(p1)), 0.06, Basis.looking_at(bd, Vector3.UP))
	# o braço também é acolchoado por baixo, onde um jogador pode bater
	b.color(pad, 0.85).mat("vinil")
	var mid := E.lerp(C, 0.5)
	b.rbox(mid + Vector3(0, -0.10, 0), Vector3(0.50, 0.16, absf(E.z - C.z) * 0.9), 0.05)
	# tabela: moldura de alumínio, quadrado de mira, proteção embaixo e suportes atrás
	b.color(WHITE, 0.35).mat("metal_pintado")
	for q: Array in [[0.0, 2.9, 1.84, 0.05], [0.0, 3.95, 1.84, 0.05], [-0.9, 3.425, 0.05, 1.05], [0.9, 3.425, 0.05, 1.05]]:
		b.box(Vector3(q[0], q[1], bz), Vector3(q[2], q[3], 0.05))
	for q: Array in [[0.0, 3.05, 0.64, 0.05], [0.0, 3.5, 0.64, 0.05], [-0.295, 3.275, 0.05, 0.45], [0.295, 3.275, 0.05, 0.45]]:
		b.box(Vector3(q[0], q[1], bz - s * 0.018), Vector3(q[2], q[3], 0.006))
	b.color(pad, 0.85).mat("vinil")
	b.rbox(Vector3(0, 2.885, bz - s * 0.01), Vector3(1.88, 0.07, 0.10), 0.028)
	for x: float in [-0.915, 0.915]:
		b.rbox(Vector3(x, 3.06, bz - s * 0.01), Vector3(0.06, 0.38, 0.10), 0.024)
	b.color(Color("#1d2a5c"), 0.45).mat("metal_pintado")
	for x: float in [-0.86, 0.86]:
		for y: float in [2.95, 3.9]:
			b.cyl(C + Vector3(signf(x) * 0.17, 0, 0), Vector3(x, y, bz + s * 0.03), 0.02, 6)
	# aro: chapa na tabela, caixa das molas, pescoço, anel, dois tirantes e os doze ganchos da rede
	b.color(Color("#ff5a1e"), 0.35).mat("metal_pintado")
	b.ring(Vector3(0, RIM, hz), 0.235, 0.014, Vector3.UP, 28, 8)
	b.box(Vector3(0, RIM - 0.045, bz - s * 0.012), Vector3(0.13, 0.13, 0.014))
	b.box(Vector3(0, RIM - 0.012, bz - s * 0.075), Vector3(0.11, 0.012, 0.15))
	b.box(Vector3(0, RIM - 0.05, bz - s * 0.045), Vector3(0.09, 0.07, 0.07))
	for x: float in [-1.0, 1.0]:
		b.cyl(Vector3(x * 0.05, RIM - 0.085, bz - s * 0.02), Vector3(x * 0.21, RIM - 0.01, hz + s * 0.11), 0.007, 6)
	b.color(STEEL, 0.25).mat("cromado")
	for x: float in [-0.028, 0.028]:
		for k in 5:
			b.ring(Vector3(x, RIM - 0.095, bz - s * (0.022 + k * 0.012)), 0.014, 0.004, Vector3(0, 0, 1), 10, 4)
	b.color(Color("#ffb08a"), 0.4).mat("metal_pintado")
	for i in 12:
		var a := TAU * (i + 0.5) / 12.0
		b.cyl(Vector3(cos(a) * 0.235, RIM - 0.012, hz + sin(a) * 0.235), Vector3(cos(a) * 0.235, RIM - 0.034, hz + sin(a) * 0.235), 0.005, 4)
	# relógio de posse em cima da tabela
	b.color(Color("#11141c"), 0.5).mat("plastico")
	b.box(Vector3(0, 4.26, bz + s * 0.04), Vector3(0.66, 0.46, 0.16))
	b.cyl(Vector3(-0.2, 3.97, bz + s * 0.04), Vector3(-0.2, 4.05, bz + s * 0.04), 0.02, 6)
	b.cyl(Vector3(0.2, 3.97, bz + s * 0.04), Vector3(0.2, 4.05, bz + s * 0.04), 0.02, 6)
	b.color(Color("#05060a"), 0.2).mat("tela")
	b.box(Vector3(0, 4.26, bz - s * 0.042), Vector3(0.58, 0.38, 0.005))
	# parafusos da moldura e da chapa do aro
	b.color(STEEL, 0.3)
	for x: float in [-0.9, -0.45, 0.0, 0.45, 0.9]:
		for y: float in [2.9, 3.95]:
			b.bolt(Vector3(x, y, bz - s * 0.025), Vector3(0, 0, -s), 0.009)
	for x: float in [-0.045, 0.045]:
		for y: float in [RIM - 0.085, RIM - 0.005]:
			b.bolt(Vector3(x, y, bz - s * 0.019), Vector3(0, 0, -s), 0.007)
	hn.add_child(b.node())
	var clk := Stage.label(hn, str(int(o.get("posse", 24))), Vector3(0, 4.25, bz - s * 0.05), 0.34, Color("#ff3b28"), Vector3(0, 0 if s < 0 else 180, 0), "numero")
	# vidro
	var gb := Build.new()
	gb.color(Color(0.82, 0.92, 1.0), 0.06).mat("vidro")
	gb.box(Vector3(0, 3.425, bz), Vector3(1.8, 1.05, 0.013))
	hn.add_child(gb.node(null, false))
	# fita de luz por dentro da moldura: acende vermelha quando o tempo de posse acaba
	var lb := Build.new()
	lb.color(Color.WHITE, 0.4)
	for q: Array in [[0.0, 2.935, 1.72, 0.018], [0.0, 3.915, 1.72, 0.018], [-0.865, 3.425, 0.018, 0.96], [0.865, 3.425, 0.018, 0.96]]:
		lb.box(Vector3(q[0], q[1], bz - s * 0.02), Vector3(q[2], q[3], 0.008))
	var led := StandardMaterial3D.new()
	led.albedo_color = Color("#4a1a18")
	led.roughness = 0.4
	led.emission_enabled = true
	led.emission = Color("#ff2a1a")
	led.emission_energy_multiplier = 0.0
	var ln := lb.node(led, false)
	hn.add_child(ln)
	# rede: doze tiras de pano presas no aro, que balançam quando a bola passa (HoopNet)
	var nd := HoopNet.new()
	nd.position = Vector3(0, RIM, hz)
	hn.add_child(nd)
	nd.build()
	return {"no": hn, "rede": nd, "relogio": clk, "luz": led, "panos": nd.panels}


## Atualiza o relógio de posse e a fita de luz de uma cesta: `sec` segundos restantes (negativo apaga o relógio).
static func hoop_clock(h: Dictionary, sec: float) -> void:
	var l: Label3D = h["relogio"]
	var t := "" if sec < -0.5 else str(int(ceilf(maxf(sec, 0.0))))
	if l.text != t:
		l.text = t
	(h["luz"] as StandardMaterial3D).emission_energy_multiplier = 3.0 if sec <= 0.0 and sec > -0.5 else 0.0


# ------------------------------------------------------------------ traves

## Acabamento de uma trave já montada: fitas que prendem a rede nos postes e no travessão, estacas no chão, suportes
## traseiros com cabo (futebol), luvas na base, flutuadores (polo). gw = meia largura, gh = altura, bk = fundo com sinal.
static func goal_trim(parent: Node3D, kind: String, gw: float, gh: float, bk: float, y: float, z: float) -> void:
	var b := Build.new()
	var sg := signf(bk)
	# fitas brancas a cada palmo, abraçando o poste por trás
	b.color(Color("#fdfdfd"), 0.8).mat("lona")
	var r := 0.065 if kind == "futebol" else 0.045
	var step := 0.42 if kind == "futebol" else 0.3
	for x: float in [-gw, gw]:
		var h := step * 0.5
		while h < gh:
			b.box(Vector3(x, y + h, z + sg * r * 0.6), Vector3(r * 2.3, 0.022, r * 1.5))
			h += step
	var x0 := -gw + step * 0.5
	while x0 < gw:
		b.box(Vector3(x0, y + gh, z + sg * r * 0.6), Vector3(0.022, r * 2.3, r * 1.5))
		x0 += step
	if kind == "polo":
		# gol flutuante: boias dos dois lados e atrás, na linha d'água
		for x: float in [-gw - 0.12, gw + 0.12]:
			b.color(Color("#f4f6fa"), 0.5).mat("plastico")
			b.tube([Vector3(x, y - 0.02, z), Vector3(x, y - 0.02, z + bk)], 0.085, 10)
			b.color(Color("#e8362c"), 0.5).mat("plastico")
			b.tube([Vector3(x, y - 0.02, z + bk * 0.42), Vector3(x, y - 0.02, z + bk * 0.58)], 0.09, 10)
		b.color(Color("#f4f6fa"), 0.5).mat("plastico")
		b.tube([Vector3(-gw - 0.12, y - 0.02, z + bk), Vector3(gw + 0.12, y - 0.02, z + bk)], 0.085, 10)
		parent.add_child(b.node())
		return
	if kind == "lacrosse":
		# estacas da rede até o vértice de trás
		b.color(Color("#3a3d46"), 0.6).mat("galvanizado")
		for k in 5:
			for x: float in [-1.0, 1.0]:
				var p := Vector3(x * gw, y, z).lerp(Vector3(0, y, z + bk), (k + 0.5) / 5.0)
				b.cyl(p + Vector3(0, 0.07, 0), p + Vector3(x * 0.03, -0.04, 0), 0.012, 5)
		parent.add_child(b.node())
		return
	# luvas de borracha onde o poste entra no piso
	b.color(Color("#2a2d36"), 0.7).mat("borracha")
	for x: float in [-gw, gw]:
		b.cyl(Vector3(x, y, z), Vector3(x, y + 0.05, z), r * 1.5, 12)
	if kind == "futebol":
		# estacas prendendo a barra de trás e os lados da rede na grama
		b.color(Color("#4a4d56"), 0.6).mat("galvanizado")
		var n := int(gw * 2.0 / 0.9)
		for i in n + 1:
			var p := Vector3(-gw + gw * 2.0 * i / n, y, z + bk)
			b.cyl(p + Vector3(0, 0.09, sg * 0.03), p + Vector3(0, -0.05, -sg * 0.03), 0.012, 5)
		for x: float in [-gw, gw]:
			for k in 3:
				var p := Vector3(x, y, z + bk * (k + 0.5) / 3.0)
				b.cyl(p + Vector3(signf(x) * 0.03, 0.09, 0), p + Vector3(-signf(x) * 0.03, -0.05, 0), 0.012, 5)
		# suportes traseiros: dois mastros atrás do gol com cabo até o alto da rede
		for x: float in [-gw - 0.35, gw + 0.35]:
			var foot := Vector3(x, y, z + bk * 1.55)
			var top := foot + Vector3(0, gh * 1.02, 0)
			b.color(Color("#d8dbe2"), 0.4).mat("metal_pintado")
			b.cyl(foot, top, 0.035, 8)
			b.color(Color("#2a2d36"), 0.7).mat("borracha")
			b.cyl(foot, foot + Vector3(0, 0.04, 0), 0.07, 10)
			b.color(Color("#e8e8ec"), 0.7).mat("tecido")
			b.cyl(top, Vector3(signf(x) * gw, y + gh * 0.92, z + bk * 0.45), 0.008, 4)
			b.cyl(top, Vector3(signf(x) * gw, y + gh, z), 0.006, 4)
	elif kind == "handebol":
		# sapatas que travam o gol no piso
		b.color(Color("#3a3d46"), 0.5).mat("ferro")
		for x: float in [-gw, gw]:
			b.box(Vector3(x, y + 0.012, z + bk), Vector3(0.22, 0.024, 0.16))
			b.cyl(Vector3(x, y + 0.02, z + bk), Vector3(x, y + 0.05, z + bk), 0.018, 6)
	parent.add_child(b.node())


## Bandeirinha de canto em haste flexível, com pano que balança no vento (flag.gdshader com cor chapada).
static func corner_flag(parent: Node3D, p: Vector3, col := Color("#ffd23d"), h := 1.5, yaw := 0.0) -> void:
	var b := Build.new()
	b.color(Color("#f2f2f0"), 0.5).mat("plastico")
	b.tube([Vector3.ZERO, Vector3(0.01, h * 0.5, 0), Vector3(0.03, h, 0.01)], 0.014, 6)
	b.color(Color("#2a2d36"), 0.7).mat("borracha")
	b.lathe(Vector3.ZERO, [[0.07, 0.0], [0.05, 0.03], [0.02, 0.09], [0.0, 0.09]], 10)
	var n := b.node()
	n.position = p
	n.rotation.y = yaw
	parent.add_child(n)
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.42, 0.32)
	qm.subdivide_width = 6
	q.mesh = qm
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/flag.gdshader")
	m.set_shader_parameter("tex", _solid(col))
	m.set_shader_parameter("amp", 0.35)
	q.material_override = m
	q.position = Vector3(0.03 + 0.21, h - 0.17, 0.01)
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(q)


static var _solids := {}


static func _solid(col: Color) -> Texture2D:
	var k := col.to_html()
	if not _solids.has(k):
		var img := Image.create(2, 2, false, Image.FORMAT_RGB8)
		img.fill(col)
		_solids[k] = ImageTexture.create_from_image(img)
	return _solids[k]


# ------------------------------------------------------------------ rúgbi

## Postes em H: 5,6 m entre os postes, travessão a 3 m, protetores acolchoados quadrados com faixas, ponteiras e
## fitinha de vento no alto. z = linha de gol.
static func rugby_posts(parent: Node3D, z: float, col := Color("#7a3fd0")) -> void:
	var b := Build.new()
	for x: float in [-2.8, 2.8]:
		b.color(WHITE, 0.4).mat("metal_pintado")
		b.tube([Vector3(x, 0, z), Vector3(x, 3.0, z), Vector3(x, 10.0, z)], [0.065, 0.06, 0.035], 10)
		b.ball(Vector3(x, 10.0, z), 0.045, 8)
		# braçadeira do travessão
		b.color(STEEL, 0.4).mat("galvanizado")
		b.cyl(Vector3(x, 2.93, z), Vector3(x, 3.07, z), 0.075, 10)
		# protetor: espuma de 30 cm com capa, faixas claras em cima e embaixo e fecho atrás
		b.color(col, 0.8).mat("vinil")
		b.rbox(Vector3(x, 1.0, z), Vector3(0.42, 2.0, 0.42), 0.07)
		b.color(col.lightened(0.55), 0.8).mat("vinil")
		b.rbox(Vector3(x, 1.86, z), Vector3(0.43, 0.16, 0.43), 0.074)
		b.rbox(Vector3(x, 0.14, z), Vector3(0.43, 0.16, 0.43), 0.074)
		b.color(col.darkened(0.35), 0.8).mat("vinil")
		b.box(Vector3(x, 2.02, z), Vector3(0.36, 0.05, 0.36))
		b.color(Color("#f0f0f0"), 0.9).mat("tecido")
		for k in 4:
			b.box(Vector3(x, 0.45 + k * 0.4, z + signf(z) * 0.215), Vector3(0.20, 0.035, 0.01))
	b.color(WHITE, 0.4).mat("metal_pintado")
	b.cyl(Vector3(-2.8, 3.0, z), Vector3(2.8, 3.0, z), 0.05, 10)
	parent.add_child(b.node())
	for x: float in [-2.8, 2.8]:
		var r := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.5, 0.07)
		qm.subdivide_width = 6
		r.mesh = qm
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/flag.gdshader")
		m.set_shader_parameter("tex", _solid(Color("#ff5a4e")))
		m.set_shader_parameter("amp", 0.5)
		r.material_override = m
		r.position = Vector3(x + 0.27, 9.9, z)
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(r)


# ------------------------------------------------------------------ vôlei

## Postes de vôlei em x = ±px: tubo com catraca e proteção acolchoada, antenas listradas e faixas laterais em
## x = ±hw, e a cadeira do primeiro árbitro num dos lados (com o árbitro sentado, se `arbitro`).
static func volley_posts(parent: Node3D, hw: float, px: float, net_h: float, col: Color, o: Dictionary = {}) -> void:
	var b := Build.new()
	var beach := bool(o.get("praia", false))
	for s: float in [-1.0, 1.0]:
		var x := px * s
		b.color(STEEL, 0.3).mat("metal_escovado")
		b.cyl(Vector3(x, 0, 0), Vector3(x, 2.55, 0), 0.05, 12)
		b.ball(Vector3(x, 2.55, 0), 0.052, 8)
		# catraca e manivela de esticar o cabo
		b.color(Color("#2a2d36"), 0.5).mat("ferro")
		b.box(Vector3(x, 1.25, 0.075), Vector3(0.10, 0.14, 0.08))
		b.cyl(Vector3(x, 1.25, 0.11), Vector3(x + 0.11, 1.20, 0.13), 0.01, 5)
		# proteção de espuma até 2 m
		b.color(col, 0.85).mat("vinil")
		b.cyl(Vector3(x, 0.03, 0), Vector3(x, 2.0, 0), 0.13, 14)
		b.color(col.lightened(0.5), 0.85).mat("vinil")
		b.cyl(Vector3(x, 1.80, 0), Vector3(x, 1.88, 0), 0.134, 14)
		# cabos da rede até o poste
		b.color(Color("#e8e8ec"), 0.6).mat("galvanizado")
		b.cyl(Vector3(x, net_h, 0), Vector3(hw * s, net_h, 0), 0.006, 4)
		b.cyl(Vector3(x, net_h - 1.0, 0), Vector3(hw * s, net_h - 1.0, 0), 0.006, 4)
		# faixa lateral branca e antena de 1,8 m (80 cm acima da rede) em listras de 10 cm
		b.color(Color.WHITE, 0.7).mat("lona")
		b.box(Vector3(hw * s, net_h - 0.5, 0.004), Vector3(0.05, 1.0, 0.004))
		for i in 18:
			b.color(Color("#d8202c") if i % 2 == 0 else Color.WHITE, 0.5).mat("plastico")
			b.cyl(Vector3(hw * s, net_h - 1.0 + i * 0.1, -0.012), Vector3(hw * s, net_h - 0.9 + i * 0.1, -0.012), 0.006, 6)
	# cadeira do primeiro árbitro: plataforma elevada atrás de um dos postes, com escada e proteção
	var cx := -(px + 0.75)
	b.color(Color("#2a2d36"), 0.5).mat("metal_pintado")
	for q: Array in [[-0.3, -0.3], [-0.3, 0.3], [0.3, -0.3], [0.3, 0.3]]:
		b.cyl(Vector3(cx + q[0] * 1.3, 0, q[1] * 1.3), Vector3(cx + q[0], 1.25, q[1]), 0.022, 6)
	b.color(Color("#3a4058"), 0.6).mat("metal_pintado")
	b.box(Vector3(cx, 1.27, 0), Vector3(0.72, 0.05, 0.72))
	for k in 4:
		b.box(Vector3(cx - 0.42 - k * 0.03, 0.26 + k * 0.26, 0), Vector3(0.16, 0.025, 0.46))
	b.color(STEEL, 0.3).mat("metal_escovado")
	for z: float in [-0.34, 0.34]:
		b.tube([Vector3(cx - 0.34, 1.29, z), Vector3(cx - 0.34, 2.15, z), Vector3(cx + 0.34, 2.15, z), Vector3(cx + 0.34, 1.29, z)], 0.018, 6)
	b.color(col, 0.85).mat("vinil")
	b.rbox(Vector3(cx + 0.36, 1.75, 0), Vector3(0.06, 0.8, 0.72), 0.025)
	if beach:
		b.color(Color("#f4f6fa"), 0.6).mat("lona")
		b.lathe(Vector3(cx, 2.75, 0), [[0.95, 0.0], [0.5, 0.2], [0.0, 0.3]], 14)
		b.color(STEEL, 0.3).mat("metal_escovado")
		b.cyl(Vector3(cx - 0.34, 2.15, -0.34), Vector3(cx, 2.8, 0), 0.015, 5)
	parent.add_child(b.node())
	if bool(o.get("arbitro", true)):
		Props.people(parent, [Transform3D(Basis(Vector3.UP, PI / 2), Vector3(cx - 0.05, 1.295, 0))], false, 41)
