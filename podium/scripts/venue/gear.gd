class_name Gear
extends RefCounted
## Equipamentos: bicicletas, barcos, bolas, raquetes, armas, obstáculos.

const Bn = preload("res://scripts/athlete/bones.gd")

const BIKES := {
	"estrada": {"wr": 0.335, "zr": -0.42, "zf": 0.58, "bb": 0.27, "crank": 0.17, "bar": Vector3(0.2, 0.93, 0.5), "tronco": 46.0, "tw": 0.013, "col": "#ff5a4e"},
	"pista": {"wr": 0.335, "zr": -0.40, "zf": 0.55, "bb": 0.28, "crank": 0.165, "bar": Vector3(0.17, 0.82, 0.52), "tronco": 58.0, "tw": 0.012, "col": "#17c3b2"},
	"mtb": {"wr": 0.36, "zr": -0.46, "zf": 0.66, "bb": 0.32, "crank": 0.17, "bar": Vector3(0.34, 1.02, 0.46), "tronco": 36.0, "tw": 0.027, "col": "#ffc83d", "sela": 0.86},
	"bmx": {"wr": 0.25, "zr": -0.36, "zf": 0.56, "bb": 0.29, "crank": 0.175, "bar": Vector3(0.33, 0.98, 0.36), "tronco": 30.0, "tw": 0.025, "col": "#8f6bff", "sela": 0.62},
}


static func _wheel(b: Dictionary, disc: bool) -> MeshInstance3D:
	var w := Build.new()
	var R: float = b["wr"]
	var detail := Stage.quality >= 2
	var sections := 60 if detail else 32
	var tire := float(b["tw"])
	w.color(Color("#17181d"),0.86).mat("borracha")
	w.ring(Vector3.ZERO,R-tire,tire,Vector3.RIGHT,sections,12 if detail else 8)
	if detail:
		for direction: float in [-1.0,1.0]:
			w.color("#484849",0.68).mat("vinil")
			w.ring(Vector3(direction*tire*0.87,0,0),R-tire*1.45,0.00145,Vector3.RIGHT,sections,4)
		if tire > 0.020:
			w.color("#242529",0.89).mat("borracha")
			for j in 56:
				var radial := Vector3(0,cos(TAU*j/56),sin(TAU*j/56))
				var tangent := Vector3.RIGHT.cross(radial)
				var dim := tire*0.69
				var a := radial*(R-0.004) + Vector3.RIGHT*(0.003 if j%2 else -0.003)
				w.tube([a-Vector3.RIGHT*dim,a+tangent*0.005+radial*0.003,a+Vector3.RIGHT*dim],0.0036,5)
	w.color(Color("#2a2d36") if R > 0.3 else Color(str(b["col"])), 0.35)
	w.ring(Vector3.ZERO, R - float(b["tw"]) * 2.6, 0.012, Vector3.RIGHT, 32, 6)
	if disc:
		w.color(Color("#23262e"), 0.35)
		for s: float in [-1.0, 1.0]:
			for i in 28:
				var t0 := TAU * i / 28
				var t1 := TAU * (i + 1) / 28
				var r := R - float(b["tw"]) * 2.4
				w.tri(Vector3(0.012 * s, 0, 0), Vector3(0.004 * s, cos(t0) * r, sin(t0) * r), Vector3(0.004 * s, cos(t1) * r, sin(t1) * r))
	else:
		w.color(Color("#c8ccd6"), 0.3)
		var n := (32 if tire>0.020 else 24) if detail else 16
		for i in n:
			var t := TAU*i/n
			var angle := t + (0.41 if i%4 < 2 else -0.41)
			var hub := Vector3(0.025 if i%2 else -0.025,0.014*cos(angle),0.014*sin(angle))
			w.tube([hub, Vector3(0,cos(t),sin(t))*(R-2.45*tire)],0.00125,4)
		if detail:
			w.color("#858e99",0.31).mat("metal_escovado")
			for side: float in [-1,1]:
				w.cyl(Vector3(side*0.021,0,0),Vector3(side*0.026,0,0),0.021,16)
			w.cyl(Vector3(0,R-2.75*tire,0),Vector3(0,R-2.75*tire-0.027,0),0.0032,8)
	w.color(Color("#3a3d46"), 0.3)
	w.cyl(Vector3(-0.05, 0, 0), Vector3(0.05, 0, 0), 0.018, 8)
	return w.node()


## Bicicleta em pé na origem (chão), frente para +Z. Filhos: "Quadro", "Garfo" (garfo, mesa e guidão, que esterçam),
## "Tras", "Frente", "Pedal".
static func bike(kind: String, color := Color(0, 0, 0, 0)) -> Node3D:
	var b: Dictionary = BIKES[kind]
	var n := Node3D.new()
	var c := color if color.a > 0 else Color(str(b["col"]))
	var R: float = b["wr"]
	var zr: float = b["zr"]
	var zf: float = b["zf"]
	var bb := Vector3(0, float(b["bb"]), 0)
	var bar: Vector3 = b["bar"]
	var low := kind in ["bmx", "mtb"]
	var seat := Vector3(0, 0.62 if kind == "bmx" else (0.78 if low else 0.84), -0.2)
	var head := Vector3(0, bar.y - 0.08 if not low else R * 2 + 0.12, zf - 0.16)
	var hd2 := head + Vector3(0, -0.13, 0.035)
	var f := Build.new()
	f.color(c, 0.3)
	var th := 0.02 if kind != "pista" else 0.024
	f.tube([bb, hd2], th * 1.15, 8)
	f.tube([Vector3(0, seat.y - 0.14, seat.z * 0.85), head + Vector3(0, -0.02, 0)], th, 8)
	f.tube([bb, seat], th * 0.9, 8)
	f.cyl(hd2 - Vector3(0, 0.02, 0), head + Vector3(0, 0.03, 0), 0.022, 8)
	for s: float in [-1.0, 1.0]:
		f.tube([Vector3(0.045 * s, R, zr), Vector3(0.02 * s, seat.y - 0.17, seat.z * 0.8)], 0.008, 6)
		f.tube([Vector3(0.05 * s, R, zr), Vector3(0.03 * s, bb.y, bb.z - 0.03)], 0.01, 6)
	var g := Build.new()
	g.color(Color("#1a1c22"), 0.4)
	for s: float in [-1.0, 1.0]:
		g.tube([Vector3(0.05 * s, R, zf), Vector3(0.05 * s, R * 2.0 + 0.04, zf - 0.06), hd2 + Vector3(0, -0.02, 0)], 0.011 if not low else 0.017, 6)
	if kind == "bmx":
		# pedaleiras nos quatro eixos, para deslizar no ferro
		for s: float in [-1.0, 1.0]:
			for q: Array in [[f, zr], [g, zf]]:
				var pega: Build = q[0]
				pega.color("#8d949c", 0.36).mat("metal_escovado")
				pega.cyl(Vector3(0.055 * s, R, q[1]), Vector3(0.158 * s, R, q[1]), 0.019, 16)
				pega.color("#2a2c31", 0.6).cyl(Vector3(0.158 * s, R, q[1]), Vector3(0.161 * s, R, q[1]), 0.013, 12)
	f.color("#1c1e24",0.52).mat("couro")
	f.at(Transform3D(Basis.from_scale(Vector3(1.0,0.34,1.0)), Vector3.UP*(seat.y + 0.029)*0.66))
	f.tube([seat+Vector3(0,0.04,-0.077),seat+Vector3(0,0.034,-0.023),seat+Vector3(0,0.027,0.055),seat+Vector3(0,0.026,0.18),seat+Vector3(0,0.024,0.193)],[0.028,0.068,0.036,0.023,0.008],16)
	f.at(Transform3D.IDENTITY)
	if Stage.quality >= 1:
		# Coroa e pinhão compartilham o plano do ramo esticado da corrente.
		var rear := Vector3(-0.045,R,zr)
		var front := Vector3(-0.045,bb.y,0)
		f.color("#616773",0.35).mat("metal_escovado")
		f.cyl(rear-Vector3.RIGHT*0.004,rear+Vector3.RIGHT*0.004,0.038,22)
		for side: float in [-1,1]:
			f.cyl(rear+Vector3.UP*0.038*side,front+Vector3.UP*0.090*side,0.0047,7)
		if low:
			for side: float in [-1,1]:
				var palm := Vector3(side*bar.x,bar.y,bar.z)
				g.color("#242528",0.85).mat("borracha")
				g.cyl(palm-Vector3.RIGHT*0.108*side,palm+Vector3.RIGHT*0.015*side,0.017,14)
				g.color(c,0.35)
				g.cyl(palm-Vector3.RIGHT*0.108*side,palm-Vector3.RIGHT*0.098*side,0.019,14)
			if kind == "bmx":
				g.cyl(Vector3(-0.14,bar.y-0.04,bar.z),Vector3(0.14,bar.y-0.04,bar.z),0.009,10)
	if kind == "mtb" or kind == "bmx":
		g.tube([head + Vector3(0, 0.03, 0), Vector3(0, bar.y - (0.16 if kind == "bmx" else 0.02), bar.z)], 0.014, 6)
		if kind == "bmx":
			g.tube([Vector3(-bar.x, bar.y, bar.z), Vector3(-0.16, bar.y - 0.01, bar.z), Vector3(-0.07, bar.y - 0.17, bar.z + 0.02), Vector3(0.07, bar.y - 0.17, bar.z + 0.02), Vector3(0.16, bar.y - 0.01, bar.z), Vector3(bar.x, bar.y, bar.z)], 0.011, 7)
		else:
			g.tube([Vector3(-bar.x - 0.03, bar.y, bar.z), Vector3(bar.x + 0.03, bar.y, bar.z)], 0.013, 7)
	else:
		g.tube([head + Vector3(0, 0.03, 0), Vector3(0, bar.y + 0.05, bar.z - 0.06)], 0.014, 6)
		var pts: Array = []
		var dy := 0.05
		g.tube([Vector3(-bar.x, bar.y + dy, bar.z - 0.06), Vector3(bar.x, bar.y + dy, bar.z - 0.06)], 0.012, 7)
		for s: float in [-1.0, 1.0]:
			g.tube([Vector3(bar.x * s, bar.y + dy, bar.z - 0.06), Vector3(bar.x * s, bar.y + dy, bar.z + 0.04), Vector3(bar.x * s, bar.y - 0.02, bar.z + 0.07), Vector3(bar.x * s, bar.y - 0.1, bar.z + 0.02), Vector3(bar.x * s, bar.y - 0.11, bar.z - 0.07)], 0.013, 7)
			pts.append(s)
	var fn := f.node()
	fn.name = "Quadro"
	n.add_child(fn)
	var gn := g.node()
	gn.name = "Garfo"
	n.add_child(gn)
	for w: Array in [["Tras", zr], ["Frente", zf]]:
		var m := _wheel(b, kind == "pista" and w[0] == "Tras")
		m.name = w[0]
		m.position = Vector3(0, R, w[1])
		n.add_child(m)
	var p := Build.new()
	var cr: float = b["crank"]
	p.color(Color("#2b2e36"), 0.35)
	p.ring(Vector3(-0.045,0,0),0.09,0.006,Vector3.RIGHT,36,6)
	for i in 5:
		var radial := Vector3(0,cos(TAU*i/5),sin(TAU*i/5))
		p.tube([Vector3(-0.045,0,0),Vector3(-0.045,0,0)+radial*0.09],[0.012,0.005],7)
	p.tube([Vector3(0.06, 0, 0), Vector3(0.075, cr, 0)], 0.011, 6)
	p.tube([Vector3(-0.06, 0, 0), Vector3(-0.075, -cr, 0)], 0.011, 6)
	# O eixo gira com o pedivela. Cada plataforma gira em seu próprio
	# rolamento e inclina com a sola, sem dar uma volta de ponta-cabeça.
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		p.cyl(Vector3(0.074 * side, cr * side, 0), Vector3(0.155 * side, cr * side, 0), 0.006, 8)
		var platform := Build.new()
		platform.color("#22272e", 0.57)
		var half := 0.044 if low else 0.034
		for face: float in [-1.0, 1.0]:
			platform.box(Vector3(0, 0, half * face), Vector3(0.091, 0.017, 0.012))
			platform.box(Vector3(0.039 * face, 0, 0), Vector3(0.012, 0.017, half * 2.0))
		platform.box(Vector3.ZERO, Vector3(0.081, 0.018, 0.024))
		var step := platform.node()
		step.name = "ApoioE" if i == 0 else "ApoioD"
		step.transform = pedal(kind, 0.0, i)
		n.add_child(step)
	p.cyl(Vector3(-0.06, 0, 0), Vector3(0.06, 0, 0), 0.018, 8)
	var pn := p.node()
	pn.name = "Pedal"
	pn.position = bb
	n.add_child(pn)
	return n


## Referência comum à animação do pé e ao desenho do pedal.
static func pedal(kind: String, phase: float, side: int) -> Transform3D:
	var b: Dictionary = BIKES[kind]
	var t := TAU * (phase + side * 0.5)
	var crank: float = b["crank"]
	var tilt := (0.155 + 0.12 * cos(t - 0.40)) * (0.54 if kind in ["bmx", "mtb"] else 1.0)
	var axle := Vector3(0.12 if side == 0 else -0.12, float(b["bb"]) + crank * cos(t), crank * sin(t))
	return Transform3D(Basis(Vector3.RIGHT, tilt), axle)


## Gira rodas (metros andados) e pedais (fase).
static func spin(n: Node3D, kind: String, meters: float, ph: float) -> void:
	var R: float = BIKES[kind]["wr"]
	n.get_node("Tras").rotation.x = meters / R
	(n.get_node("Frente") as Node3D).transform = Transform3D(Basis(Vector3.RIGHT, fposmod(meters / R, TAU)), Vector3(0, R, float(BIKES[kind]["zf"])))
	n.get_node("Pedal").rotation.x = TAU * ph
	n.get_node("ApoioE").transform = pedal(kind, ph, 0)
	n.get_node("ApoioD").transform = pedal(kind, ph, 1)


## Eixo da direção: um ponto do tubo da frente e o sentido dele, no espaço da bicicleta.
static func eixo_direcao(kind: String) -> Array:
	var b: Dictionary = BIKES[kind]
	var low := kind in ["bmx", "mtb"]
	var head := Vector3(0, (b["bar"] as Vector3).y - 0.08 if not low else float(b["wr"]) * 2 + 0.12, float(b["zf"]) - 0.16)
	return [head, Vector3(0, 0.13, -0.035).normalized()]


## Vira o guidão, o garfo e a roda da frente em torno do tubo da direção. Chamar depois de `spin`.
static func steer(n: Node3D, kind: String, angle: float) -> void:
	var e := eixo_direcao(kind)
	var o: Vector3 = e[0]
	var giro := Basis(e[1] as Vector3, angle)
	var t := Transform3D(giro, o - giro * o)
	(n.get_node("Garfo") as Node3D).transform = t
	var w := n.get_node("Frente") as Node3D
	w.transform = t * w.transform


## Capacete preso à cabeça do atleta. kind: bike, aero, boxe, hipismo, beisebol, skate, esgrima, cricket, flag, bone
## Óculos esportivos envolventes: lente única curva, armação em cima, apoio do nariz e hastes até as orelhas.
static func glasses(a: Athlete, frame := Color("#101114"), lens := Color("#15171c")) -> Node3D:
	var b := Build.new()
	var hd: Vector3 = a.gp[4]
	var el: Vector3 = a.gp[20] - hd
	var er: Vector3 = a.gp[21] - hd
	var ey := (el.y + er.y) * 0.5
	var half := absf(el.x - er.x) * 0.5
	var W := half * 2.3
	var z0 := (el.z + er.z) * 0.5 + half * 1.38
	var n := 16
	var top: Array = []
	var bot: Array = []
	for i in n + 1:
		var s := -1.0 + 2.0 * i / n
		var z := z0 - half * 0.95 * s * s - half * 1.25 * pow(s, 4.0)
		var notch := exp(-pow(s / 0.16, 2.0))
		top.append(Vector3(W * s, ey + half * (0.80 - 0.22 * s * s), z + half * 0.05))
		bot.append(Vector3(W * s, ey - half * (0.92 - 0.52 * notch - 0.40 * s * s * s * s), z - half * 0.16 * (1.0 - notch)))
	b.color(lens.darkened(0.24), 0.13).mat("polido")
	for i in n:
		b.quad(bot[i], bot[i + 1], top[i + 1], top[i])
		b.quad(top[i], top[i + 1], bot[i + 1], bot[i])
	b.color(frame, 0.35).mat("plastico")
	b.tube(top, half * 0.085, 6)
	b.tube(bot, half * 0.035, 5)
	# apoio do nariz
	for sx: float in [-1.0, 1.0]:
		b.tube([bot[n / 2] + Vector3(sx * half * 0.20, half * 0.05, -half * 0.05), bot[n / 2] + Vector3(sx * half * 0.30, -half * 0.22, -half * 0.42)], half * 0.05, 5)
	# hastes largas na frente, finas atrás da orelha
	for sx: float in [-1.0, 1.0]:
		var t0: Vector3 = (top[n] as Vector3).lerp(bot[n], 0.35) if sx > 0.0 else (top[0] as Vector3).lerp(bot[0], 0.35)
		b.color(frame,0.32).mat("plastico")
		b.tube([t0, t0 + Vector3(sx * half * 0.14, half * 0.02, -half * 1.5), t0 + Vector3(sx * half * 0.06, -half * 0.18, -half * 3.0), t0 + Vector3(-sx * half * 0.04, -half * 0.62, -half * 3.5)], [half * 0.13, half * 0.09, half * 0.06, half * 0.05], 6)
		b.color(lens.lightened(0.09),0.34).mat("metal_pintado")
		b.rbox(t0 + Vector3(sx * 0.002,0,-0.011), Vector3(0.008,0.010,0.025),0.003)
		if Stage.quality > 0:
			b.color("#d7d7cc",0.28).mat("metal_escovado")
			b.rivet(t0 + Vector3(sx * 0.006, 0, -0.009), Vector3.RIGHT * sx,0.002)
	return a.attach(4, b.node())


## Aba curva de boné ou viseira: chapa fina com espessura, mais larga junto da testa.
static func _brim(b: Build, o: Vector3, r: float, lift := 0.0) -> void:
	var n := 12
	var inn: Array = []
	var out: Array = []
	for i in n + 1:
		var x := -1.0 + 2.0 * i / n
		var zi := r * (0.90 + 0.46 * sqrt(maxf(0.0, 1.0 - x * x * 0.8)))
		var zo := r * (1.36 + 0.66 * sqrt(maxf(0.0, 1.0 - x * x * 0.92)))
		inn.append(o + Vector3(x * r * 0.80, r * (lift + 0.06 - 0.09 * x * x), zi))
		out.append(o + Vector3(x * r * 0.76, r * (lift - 0.05 - 0.14 * x * x), zo))
	var th := Vector3(0, r * 0.035, 0)
	for i in n:
		b.quad(inn[i] + th, inn[i + 1] + th, out[i + 1] + th, out[i] + th)
		b.quad(out[i] - th, out[i + 1] - th, inn[i + 1] - th, inn[i] - th)
		b.quad(out[i] + th, out[i + 1] + th, out[i + 1] - th, out[i] - th)
	b.quad(inn[0] + th, out[0] + th, out[0] - th, inn[0] - th)
	b.quad(out[n] + th, inn[n] + th, inn[n] - th, out[n] - th)


## Viseira: faixa de tecido na testa e aba curva, com a copa aberta para o cabelo.
static func visor(a: Athlete, c := Color.WHITE) -> Node3D:
	var b := Build.new()
	var hd: Vector3 = a.gp[4]
	var top := a.height() - hd.y
	var r := top * 0.48 * 1.08
	var o := Vector3(0, top * 0.62 - r * 0.24, 0.012 - r * 0.15)
	b.color(c, 0.9)
	var pc: Array = []
	for i in 4:
		var t := deg_to_rad(lerpf(-4.0, 20.0, i / 3.0))
		pc.append([cos(t) * r * 1.17, sin(t) * r * 1.12])
	b.at(Transform3D(Basis(Vector3.RIGHT, -0.04), o + Vector3(0, r * 0.08, 0)))
	b.lathe(Vector3.ZERO, pc, 24, Vector3(0.94, 0.99, 1.20))
	b.at(Transform3D.IDENTITY)
	_brim(b, o, r, 0.04)
	return a.attach(4, b.node())


## Prova do uniforme no editor. Na partida, a modalidade controla as
## trocas de equipamento (por exemplo, de boné para capacete na rebatida).
static func preview_kit(a: Athlete, kind: String) -> void:
	var c: Color = a.kit.get("top_col", Color.WHITE)
	match kind:
		"beisebol", "cricket", "arbitro":
			helmet(a, "bone", c.darkened(0.16))
		"ciclismo": helmet(a, "integral" if a.kit.get("street_style", 0) == 4 else "bike", c)
		"hipismo":
			helmet(a, "hipismo", Color("#15151c"))
			botas(a)
		"skate": helmet(a, "skate", c)
		"esgrima": helmet(a, "esgrima")
		"colete":
			helmet(a, "skate", a.kit.get("top_col2", Color.WHITE))
			vest(a, c)
		"vela": vest(a, Hud.CORAL)
		"dobok":
			Protecao.taekwondo(a, Color("#bc2030"))
		"natacao": goggles(a)
		"goleiro": keeper_gloves(a)
		"boxe", "boxe_azul":
			boxing_pair(a, c)


static func turban(a: Athlete, style: int, c: Color, accent: Color) -> Node3D:
	return preload("res://scripts/athlete/headwear.gd").turban(a, style, c, accent)


static func helmet(a: Athlete, kind: String, c := Color.WHITE) -> Node3D:
	var b := Build.new()
	var hd: Vector3 = a.gp[4]
	var top := a.height() - hd.y
	var r := top * 0.48
	var o := Vector3(0, top * 0.62, 0.012)
	var crown: Vector3 = a.body["L"].get("copa", Vector3(1.08 * r, o.y - 0.20 * r, o.z - 0.20 * r))
	match kind:
		"bone":
			preload("res://scripts/athlete/headwear.gd").cap(b, crown, c)
		"bike", "skate", "hipismo", "beisebol", "cricket":
			b.color(c, 0.35)
			var sc := Vector3(0.94, 0.96, 1.19) if kind != "bike" else Vector3(0.95, 1.02, 1.30)
			# o crânio fica atrás do eixo da cabeça: casco centrado nele e folgado para o cabelo caber
			r = crown.x
			o = Vector3(0, crown.y + r * 0.17, crown.z)
			var prof: Array = []
			for i in 11:
				var t := deg_to_rad(lerpf(-16.5, 90, i / 10.0))
				prof.append([cos(t) * r * 1.22, sin(t) * r * 1.22])
			# borda sobe na testa e desce na nuca
			b.at(Transform3D(Basis(Vector3.RIGHT, -0.12), o))
			b.lathe(Vector3.ZERO, prof, 32, sc)
			# Perfil de borracha encaixado sobre o forro do capacete.
			var lip := []
			for j in 32:
				var a0 := TAU * j / 32.0
				lip.append(Vector3(cos(a0) * float(prof[0][0]), float(prof[0][1]), sin(a0) * float(prof[0][0])) * sc)
			b.color(Color("#242733"), 0.71)
			b.tube(lip, 0.0032, 5, true)
			b.at(Transform3D.IDENTITY)
			if kind == "bike":
				# aberturas de ventilação compridas, em leque, na casca, e regulagem na nuca
				b.color(c.darkened(0.82), 0.75)
				for kx: float in [-0.62, -0.32, 0.0, 0.32, 0.62]:
					for jz: float in [-0.55, 0.0, 0.55]:
						var dv := Vector3(kx, 0.82 - absf(kx) * 0.25, jz).normalized()
						b.ball(o + dv * sc * r * 1.13, r * 0.15, 8, Vector3(0.50, 0.30, 2.1))
				b.color(Color("#1c1c22"), 0.6)
				b.ball(o + Vector3(0, -r * 0.34, -r * 1.48), r * 0.13, 8, Vector3(1.6, 1.0, 0.6))
			if kind in ["bike", "skate", "hipismo"]:
				# tiras: da têmpora e de trás da orelha até debaixo do queixo, com fecho (medidas do próprio rosto)
				b.color(Color("#1c1c22"), 0.8)
				var eye: Vector3 = (a.gp[20] as Vector3) - hd
				var mouth: Vector3 = ((a.gp[26] as Vector3) + (a.gp[27] as Vector3)) * 0.5 - hd
				var fu := absf(eye.x) / 0.032
				var under := Vector3(0, mouth.y - 0.066 * fu, mouth.z - 0.040 * fu)
				for sx: float in [-1.0, 1.0]:
					var jn := Vector3(sx * maxf(0.081 * fu, r * 0.96), mouth.y + 0.012 * fu, eye.z - 0.072 * fu)
					b.tube([o + Vector3(sx * r * 1.04, -r * 0.16, r * 0.50), jn], 0.003, 5)
					b.tube([o + Vector3(sx * r * 1.02, -r * 0.20, -r * 0.60), jn], 0.003, 5)
					b.tube([jn, Vector3(sx * maxf(0.063 * fu, r * 0.76), mouth.y - 0.040 * fu, mouth.z - 0.054 * fu), under], 0.003, 5)
				b.color(Color("#d8dce4"), 0.4)
				b.box(under + Vector3(0.022 * fu, 0.006, 0.004), Vector3(0.014, 0.009, 0.008))
			if kind == "skate":
				b.color(c.darkened(0.92), 0.72)
				for sx: float in [-1.0, 1.0]:
					for kz: float in [-0.60, -0.17, 0.29]:
						var unit := Vector3(sx * 0.61, 0.74, kz).normalized()
						var vent := Basis(Vector3.RIGHT, -0.12) * (unit * sc * 1.188 * r)
						b.ball(o + vent, r * 0.078, 8, Vector3(1.0, 0.62, 1.4))
			if kind in ["hipismo", "beisebol", "cricket"]:
				b.color(c.darkened(0.25), 0.45)
				b.box(o + Vector3(0, -r * 0.30, r * 1.58), Vector3(r * 1.25, r * 0.09, r * 0.62), Basis(Vector3.RIGHT, 0.2))
			if kind == "cricket":
				b.color(Color("#c8ccd4"), 0.3)
				for k in 5:
					var y := -r * (0.62 + k * 0.24)
					b.tube([o + Vector3(-r * 1.0, y, r * 0.5), o + Vector3(-r * 0.6, y, r * 1.6), o + Vector3(r * 0.6, y, r * 1.6), o + Vector3(r * 1.0, y, r * 0.5)], 0.004, 5)
				# protetores de orelha
				b.color(c, 0.35)
				for k: float in [-1.0, 1.0]:
					b.ball(o + Vector3(k * r * 0.98, -r * 0.62, r * 0.10), r * 0.52, 12, Vector3(0.22, 0.85, 0.85))
		"integral":
			# A viseira parte da sobrancelha e o arco inferior contorna o
			# maxilar. A abertura fica na altura dos olhos deste atleta.
			var eyes := float(a.body["L"]["eye_y"]) - hd.y
			r = crown.x
			o = Vector3(0, eyes + r * 0.42, crown.z)
			var edge := Color("#191e29")
			b.color(c, 0.34)
			var pr: Array = []
			for i in 13:
				var t := deg_to_rad(lerpf(-16, 90, i / 12.0))
				pr.append([cos(t) * r * 1.26, sin(t) * r * 1.26])
			b.at(Transform3D(Basis(Vector3.RIGHT, -0.135), o))
			b.lathe(Vector3.ZERO, pr, 36, Vector3(0.97, 0.98, 1.20))
			b.at(Transform3D.IDENTITY)
			b.color(edge, 0.54)
			_brim(b, o, r, 0.072)
			# Reforços laterais do casco, acolchoamento e pino da aba.
			for side: float in [-1.0, 1.0]:
				b.color(c, 0.34)
				b.ball(o + Vector3(side * 0.94, -0.48, -0.10) * r, r, 14, Vector3(0.27, 0.76, 0.74))
				b.color(edge, 0.60)
				b.ball(o + Vector3(side * 0.918, -0.54, 0.29) * r, r, 12, Vector3(0.215, 0.568, 0.49))
				b.rivet(o + Vector3(side * 1.14, -0.12, 0.51) * r, Vector3(side, 0, 0), 0.007)
			var bar: Array = []
			var seam: Array = []
			for j in 17:
				var t := (float(j) / 16.0 - 0.5) * PI
				var p := Vector3(0.985 * sin(t), -0.71 - 0.76 * cos(t), 0.29 + 1.39 * cos(t))
				bar.append(o + p * r)
				seam.append(o + (p + Vector3(0, 0.17, 0.025)) * r)
			b.color(c, 0.36)
			b.tube(bar, r * 0.209, 10)
			b.color(edge, 0.64)
			b.tube(seam, r * 0.062, 7)
			b.rbox(o + Vector3(0, -1.47, 1.86) * r, Vector3(0.64, 0.32, 0.095) * r, 0.006)
			b.color(c.lightened(0.15), 0.42)
			for vent in range(-2, 3):
				b.box(o + Vector3(vent * 0.107, -1.47, 1.91) * r, Vector3(0.027, 0.208, 0.021) * r)
		"boxe":
			b.color(c, 0.45)
			b.ball(o + Vector3(0, r * 0.16, -r * 0.30), r * 1.20, 20, Vector3(0.86, 0.98, 0.98))
			for s: float in [-1.0, 1.0]:
				b.tube([o + Vector3(s * r * 0.86, r * 0.35, r * 0.1), o + Vector3(s * r * 0.90, -r * 0.35, r * 0.12), o + Vector3(s * r * 0.62, -r * 0.98, r * 0.42), o + Vector3(0, -r * 1.12, r * 0.62)], r * 0.2, 7)
			b.tube([o + Vector3(-r * 0.80, r * 0.62, r * 0.35), o + Vector3(0, r * 0.66, r * 0.88), o + Vector3(r * 0.80, r * 0.62, r * 0.35)], r * 0.19, 7)
		"esgrima":
			b.color(Color("#2c2f38"), 0.45)
			b.ball(o + Vector3(0, -r * 0.28, r * 0.2), r * 1.2, 20, Vector3(0.88, 1.18, 1.02))
			b.color(Color("#f2f3f7"), 0.8)
			b.ball(o + Vector3(0, -r * 0.18, -r * 0.12), r * 1.24, 20, Vector3(0.9, 1.14, 0.95))
			b.lathe(o + Vector3(0, -r * 1.75, r * 0.15), [[r * 0.95, 0], [r * 0.85, r * 0.6]], 16)
			# tela de arame na frente e faixa de cor do lado
			b.color(Color("#8e939f"), 0.35)
			for k in 7:
				var u := (k - 3) / 3.0
				var w := sqrt(maxf(0.0, 1.0 - u * u * 0.8))
				b.tube([o + Vector3(u * r * 0.86, -r * 1.25 * w, r * (0.2 + 1.04 * w * 0.55)), o + Vector3(u * r * 0.9, -r * 0.28, r * (0.2 + 1.24 * w)), o + Vector3(u * r * 0.86, r * 0.75 * w, r * (0.2 + 1.04 * w * 0.6))], 0.0016, 4)
			for k in 7:
				var v := -1.15 + k * 0.30
				var w2 := sqrt(maxf(0.0, 1.0 - pow((v + 0.28) / 1.2, 2.0)))
				b.tube([o + Vector3(-r * 0.92 * w2, r * v, r * 0.45), o + Vector3(0, r * v, r * (0.2 + 1.24 * w2)), o + Vector3(r * 0.92 * w2, r * v, r * 0.45)], 0.0016, 4)
		"arqueiro":
			pass
	var n := b.node()
	a.attach(4, n)
	return n


## Colete medido no tronco (Protecao.colete): flutua, hogu ou receptor.
static func vest(a: Athlete, c: Color, tipo := "flutua") -> Node3D:
	return Protecao.colete(a, c, tipo)


## Óculos de natação ou de sol.
static func goggles(a: Athlete, c := Color("#1a2a4a"), big := false) -> Node3D:
	var hd: Vector3 = a.gp[Bn.CABECA]
	var left: Vector3 = a.gp[Bn.OLHO_E] - hd
	var right: Vector3 = a.gp[Bn.OLHO_D] - hd
	var k := clampf(absf(left.x - right.x) / 0.064,0.86,1.19)
	var crown: Vector3 = a.body.L.get("copa",Vector3(0.082,0.08,-0.012) * k)
	var temple := maxf(0.082 * k, crown.x * 1.05)
	var b := Build.new()
	var y := (left.y + right.y) * 0.5
	var z := (left.z + right.z) * 0.5 + 0.021 * k
	var rx := (0.028 if big else 0.024) * k
	var ry := (0.019 if big else 0.015) * k
	var n := 24 if Stage.quality > 0 else 14
	# A vedação de silicone segue a borda da lente e se apoia no
	# contorno orbital. Os centros usam os olhos de cada atleta.
	for eye: Vector3 in [left,right]:
		var s := signf(eye.x)
		var seal: Array = []
		var rim: Array = []
		var center: Vector3 = eye + Vector3(0,0,0.021 * k)
		for j in n:
			var t := TAU * float(j) / n
			var q := center + Vector3(rx*cos(t),ry*sin(t),-s*0.004*cos(t)*k)
			seal.append(q - Vector3(0,0,0.006*k))
			rim.append(q + Vector3(0,0,0.001*k))
		b.color("#243442",0.47).mat("borracha")
		b.tube(seal,0.0054*k,7,true)
		b.color(c.lightened(0.18),0.30).mat("plastico")
		b.tube(rim,0.0027*k,6,true)
		b.color(c.lerp(Color("#087599"),0.32),0.12).mat("polido")
		b.at(Transform3D(Basis(Vector3.UP,s * 0.17),center))
		b.ball(Vector3.ZERO,rx,18,Vector3(1.0,ry/rx,0.39))
		b.at(Transform3D.IDENTITY)
		var latch := center + Vector3(s*(rx+0.002),0,-0.004*k)
		b.color("#182330",0.42).mat("plastico")
		b.rbox(latch,Vector3(0.011,0.012,0.009)*k,0.002)
		b.color("#94aebb",0.37).mat("metal_escovado")
		b.rivet(latch + Vector3(0,0,0.004*k),Vector3.BACK,0.002*k)
		# Duas tiras fecham na parte de trás da touca.
		b.color(c.darkened(0.17),0.52).mat("borracha")
		for lane: float in [-1.0,1.0]:
			var path: Array = [latch]
			for j in 10:
				var theta := lerpf(0.56,PI, j / 9.0)
				var splay := smoothstep(0.55,2.30,theta)
				path.append(Vector3(s*temple*sin(theta), y + k * (0.020 + 0.019*lane)*splay, crown.z + temple*1.24*cos(theta)))
			b.tube(path,0.0026*k,5)
	b.color("#263b4a",0.44).mat("borracha")
	var half := absf(left.x-right.x)*0.5 - rx
	b.tube([Vector3(-half,y,z+0.004*k),Vector3(0,y+0.004*k,z+0.010*k),Vector3(half,y,z+0.004*k)],0.0032*k,6)
	return a.attach(Bn.CABECA,b.node())


# ------------------------------------------------------------------ armas, tacos e luvas (detalhe)

## Arma de tiro esportivo com o cano em +Z e a empunhadura perto da origem. kind: pistola, carabina, skeet.
static func gun(kind: String, accent := Color("#ff5a4e")) -> Node3D:
	var b := Build.new()
	var steel := Color("#23262e")
	var alu := Color("#aeb4c0")
	if kind == "pistola":
		# pistola de ar: cano fino, cilindro de ar embaixo, mira regulável e punho anatômico de madeira
		b.color(steel, 0.32).mat("metal_escovado")
		b.cyl(Vector3(0, 0.058, -0.02), Vector3(0, 0.058, 0.27), 0.0085, 22)
		b.rbox(Vector3(0,0.052,0.01),Vector3(0.026,0.034,0.15),0.003)
		_surface_inlay(b,Vector3(0,0.052,-0.048),0.013,0.113,accent)
		b.cyl(Vector3(0, 0.058, 0.245), Vector3(0, 0.058, 0.285), 0.0125, 22)
		b.color(alu, 0.22).mat("metal_escovado")
		b.cyl(Vector3(0, 0.030, 0.035), Vector3(0, 0.030, 0.225), 0.0135, 22)
		b.color(accent, 0.4).mat("metal_pintado")
		b.cyl(Vector3(0, 0.030, 0.225), Vector3(0, 0.030, 0.238), 0.0142, 22)
		_sleeve_finish(b,Vector3(0,0.030,0.225),0.0135,accent)
		b.color(steel, 0.4)
		# miras: alça atrás e massa na frente
		for sx: float in [-1.0, 1.0]:
			b.box(Vector3(sx * 0.008, 0.078, -0.055), Vector3(0.005, 0.012, 0.006))
		b.box(Vector3(0, 0.072, -0.055), Vector3(0.024, 0.006, 0.012))
		b.box(Vector3(0, 0.076, 0.27), Vector3(0.004, 0.016, 0.006))
		# guarda-mato e gatilho
		b.tube([Vector3(0, 0.034, 0.02), Vector3(0, 0.008, 0.028), Vector3(0, 0.0, 0.0), Vector3(0, 0.012, -0.028), Vector3(0, 0.034, -0.03)], 0.0028, 10)
		b.color(alu, 0.3).mat("metal_escovado")
		b.tube([Vector3(0, 0.032, 0.0), Vector3(0, 0.014, 0.004)], 0.0026, 10)
		b.color(Color("#9a6a3a"), 0.62).mat("madeira")
		b.tube([Vector3(0, 0.040, -0.035), Vector3(0, 0.0, -0.048), Vector3(0, -0.045, -0.066), Vector3(0, -0.075, -0.076)], [0.021, 0.024, 0.025, 0.022], 18)
		b.color(Color("#84582e"), 0.62).mat("madeira")
		b.rbox(Vector3(0,-0.078,-0.060),Vector3(0.050,0.012,0.060),0.005,Basis(Vector3.RIGHT,0.25))
		b.color("#583726",0.75).mat("couro")
		for sign_x: float in [-1,1]:
			b.color("#583726",0.75).mat("couro")
			b.ball(Vector3(0.021*sign_x,-0.031,-0.061),0.008,16,Vector3(0.56,3.2,1.89))
			if Stage.quality > 0:
				var emboss: Array = []
				for j in 20:
					var angle := j * TAU / 20.0
					emboss.append(Vector3(0.0234*sign_x,-0.031+0.021*sin(angle),-0.061+0.012*cos(angle)))
				b.color("#856044",0.56).mat("couro")
				b.tube(emboss,0.00072,4,true)
		b.color("#84582e",0.62).mat("madeira")
		b.box(Vector3(0, 0.030, -0.070), Vector3(0.030, 0.020, 0.035), Basis(Vector3.RIGHT, -0.3))
		return b.node()
	var shot := kind == "skeet"
	if shot:
		# espingarda de dois canos sobrepostos, com fita de mira, coronha e telha de madeira
		b.color(steel, 0.28).mat("metal_escovado")
		b.cyl(Vector3(0, 0.050, 0.10), Vector3(0, 0.050, 0.86), 0.0105, 22)
		b.cyl(Vector3(0, 0.029, 0.10), Vector3(0, 0.029, 0.86), 0.0105, 22)
		b.box(Vector3(0, 0.0395, 0.48), Vector3(0.006, 0.020, 0.74))
		b.box(Vector3(0, 0.0625, 0.48), Vector3(0.008, 0.004, 0.76))
		for z: float in [0.12, 0.30, 0.48, 0.66, 0.84]:
			b.box(Vector3(0, 0.059, z), Vector3(0.005, 0.006, 0.006))
		b.color(Color("#f2f2ee"), 0.5)
		b.ball(Vector3(0, 0.067, 0.85), 0.003, 6)
		b.color(Color("#3a3d46"), 0.25).mat("metal_escovado")
		b.rbox(Vector3(0,0.038,0.03),Vector3(0.034,0.056,0.17),0.006)
		_surface_inlay(b,Vector3(0,0.040,-0.04),0.017,0.145,Color("#cd9955"))
		b.tube([Vector3(0, 0.068, 0.0), Vector3(0, 0.074, -0.03)], 0.004, 10)
		b.color(steel, 0.4)
		b.tube([Vector3(0, 0.012, 0.06), Vector3(0, -0.012, 0.05), Vector3(0, -0.018, 0.015), Vector3(0, -0.006, -0.02), Vector3(0, 0.012, -0.03)], 0.0028, 10)
		b.tube([Vector3(0, 0.010, 0.02), Vector3(0, -0.008, 0.024)], 0.0026, 10)
		b.color(Color("#8a5428"), 0.42).mat("madeira")
		b.tube([Vector3(0, 0.030, 0.12), Vector3(0, 0.022, 0.22), Vector3(0, 0.020, 0.40)], [0.019, 0.023, 0.019], 18)
		b.tube([Vector3(0, 0.030, -0.05), Vector3(0, 0.005, -0.10), Vector3(0, -0.012, -0.20), Vector3(0, -0.020, -0.37)], [0.020, 0.021, 0.027, 0.036], 18)
		# Lâminas de madeira alternadas e veio contínuo na lateral.
		for side: float in [-1.0,1.0]:
			b.color("#643d2b",0.55).mat("madeira")
			b.ball(Vector3(side*0.027,-0.015,-0.274),0.009,14,Vector3(0.57,1.70,8.30))
			if Stage.quality > 0:
				for j in 4:
					var y := -0.020 + j * 0.0033
					b.color("#b38250" if j%2 == 0 else "#563325",0.49).mat("madeira")
					b.tube([Vector3(side*0.029,y,-0.222),Vector3(side*0.032,y+0.001,-0.268),Vector3(side*0.032,y-0.002,-0.313)],0.00068,4)
		b.color(Color("#1c1c20"), 0.8).mat("borracha")
		b.rbox(Vector3(0,-0.020,-0.378),Vector3(0.040,0.105,0.016),0.007)
		for j in 11:
			b.rbox(Vector3(0,-0.059+j*0.008,-0.386),Vector3(0.032,0.003,0.002),0.001)
		return b.node()
	# carabina de ar: cano pesado, cilindro de ar, dióptro, túnel de mira e coronha de alumínio regulável
	b.color(steel, 0.3).mat("metal_escovado")
	b.cyl(Vector3(0, 0.050, 0.10), Vector3(0, 0.050, 0.82), 0.0105, 22)
	b.cyl(Vector3(0, 0.050, 0.80), Vector3(0, 0.050, 0.86), 0.0125, 22)
	b.color(alu, 0.22).mat("metal_escovado")
	b.cyl(Vector3(0, 0.024, 0.16), Vector3(0, 0.024, 0.52), 0.0125, 22)
	b.color(accent, 0.4).mat("metal_pintado")
	b.cyl(Vector3(0, 0.024, 0.52), Vector3(0, 0.024, 0.535), 0.0132, 22)
	_sleeve_finish(b,Vector3(0,0.024,0.52),0.0125,accent)
	b.color(steel, 0.35).mat("metal_escovado")
	b.rbox(Vector3(0,0.040,0.05),Vector3(0.034,0.050,0.20),0.004)
	_surface_inlay(b,Vector3(0,0.04,-0.035),0.017,0.166,accent)
	# dióptro (mira de trás) e túnel com o anel (mira da frente)
	b.cyl(Vector3(0, 0.086, -0.045), Vector3(0, 0.086, 0.01), 0.010, 22)
	b.box(Vector3(0, 0.072, -0.015), Vector3(0.016, 0.020, 0.03))
	b.cyl(Vector3(0.012, 0.086, -0.02), Vector3(0.024, 0.086, -0.02), 0.006, 22)
	b.ring(Vector3(0, 0.074, 0.83), 0.0095, 0.0022, Vector3(0, 0, 1), 26, 8)
	b.box(Vector3(0, 0.062, 0.83), Vector3(0.004, 0.008, 0.02))
	# guarda-mato, gatilho e punho
	b.tube([Vector3(0, 0.016, 0.075), Vector3(0, -0.010, 0.068), Vector3(0, -0.016, 0.03), Vector3(0, -0.004, -0.005), Vector3(0, 0.016, -0.012)], 0.0028, 10)
	b.color(alu, 0.3).mat("metal_escovado")
	b.tube([Vector3(0, 0.014, 0.035), Vector3(0, -0.004, 0.04)], 0.0026, 10)
	b.color(accent, 0.45).mat("metal_pintado")
	b.tube([Vector3(0, 0.018, -0.02), Vector3(0, -0.03, -0.045), Vector3(0, -0.075, -0.06)], [0.019, 0.021, 0.018], 18)
	b.tube([Vector3(0, 0.014, 0.10), Vector3(0, 0.006, 0.22), Vector3(0, 0.004, 0.46)], [0.021, 0.024, 0.020], 18)
	# coronha vazada: trilho, apoio do rosto e soleira com gancho
	b.color(alu, 0.3).mat("metal_escovado")
	b.box(Vector3(0, 0.020, -0.19), Vector3(0.018, 0.022, 0.30))
	b.box(Vector3(0, -0.030, -0.22), Vector3(0.012, 0.010, 0.24))
	b.color(accent, 0.45).mat("metal_pintado")
	b.rbox(Vector3(0,0.060,-0.20),Vector3(0.036,0.030,0.15),0.008)
	b.color("#2d313d",0.68).mat("couro")
	b.rbox(Vector3(0,0.075,-0.20),Vector3(0.035,0.008,0.146),0.003)
	for side: float in [-1.0,1.0]:
		b.color("#999ca1",0.29).mat("metal_escovado")
		for z: float in [-0.253,-0.147]:
			b.rivet(Vector3(0.018*side,0.059,z),Vector3.RIGHT*side,0.0035)
		b.color(accent.darkened(0.42),0.55).mat("couro")
		b.tube([Vector3(side*0.0174,0.074,-0.263),Vector3(side*0.0174,0.074,-0.137)],0.00093,5)
	b.color(Color("#1c1c20"), 0.8).mat("borracha")
	b.box(Vector3(0, 0.0, -0.345), Vector3(0.034, 0.125, 0.014))
	b.tube([Vector3(0, -0.062, -0.345), Vector3(0, -0.085, -0.33), Vector3(0, -0.092, -0.30)], 0.006, 10)
	return b.node()


## Filetes de acabamento, faixa fosca e anéis de cor. Integram a
## malha estática do equipamento sem alterar nenhum ponto de uso.
static func _sleeve_finish(b: Build, end: Vector3, radius: float, accent: Color) -> void:
	b.color("#232833",0.62).mat("borracha")
	b.cyl(end - Vector3.BACK*0.030, end - Vector3.BACK*0.008, radius+0.00044,14)
	if Stage.quality == 0:
		return
	b.color(accent.lightened(0.12),0.30).mat("metal_pintado")
	for t: float in [0.004,0.032,0.039]:
		b.ring(end - Vector3.BACK*t,radius,0.00076,Vector3.BACK,16,5)
	b.color("#8b9299",0.27).mat("metal_escovado")
	for side: float in [-1.0,1.0]:
		for j in 3:
			b.box(end + Vector3(radius*side,0,-0.024+0.005*j),Vector3(0.0014,0.007,0.0023),Basis(Vector3.RIGHT,0.42))


## Filete de pintura, gravação e rebites externos do equipamento de competição.
static func _surface_inlay(b: Build, start: Vector3, w: float, length: float, accent: Color) -> void:
	for side: float in [-1,1]:
		var p := start+Vector3.RIGHT*(w+0.00022)*side
		b.color(accent,0.39).mat("metal_pintado")
		b.box(p+Vector3(0,-0.007,length*0.5),Vector3(0.0006,0.0015,length))
		for k in 4:
			var mark := p+Vector3(0,0,length*(0.30+0.052*k))
			b.box(mark,Vector3(0.0006,0.009,0.0026),Basis(Vector3.RIGHT,0.43))
		b.color("#b3b7bd",0.32).mat("metal_escovado")
		for t: float in [0.045,0.95]:
			var q := p+Vector3(0,0.002,length*t)
			b.cyl(q,q+Vector3.RIGHT*side*0.001,0.0023,12)
	b.mat("metal_escovado")


## Taco de golfe com a empunhadura na origem e a cabeça em +Z. k: 0 madeira (driver), 1 ferro, 2 putter.
static func club(k: int) -> Node3D:
	var b := Build.new()
	var L := 0.98 if k == 0 else 0.92
	# empunhadura de borracha com tampa e vara que afina até a cabeça
	b.color(Color("#1e2026"), 0.85)
	b.tube([Vector3(0, 0, -0.085), Vector3(0, 0, 0.05), Vector3(0, 0, 0.20)], [0.0135, 0.0125, 0.0105], 18)
	b.color("#535969",0.70).mat("borracha")
	for i in 11:
		var z := -0.069 + 0.023 * i
		b.ring(Vector3(0,0,z),0.0134 - 0.00024*i,0.00056,Vector3(0.14,0,1).normalized(),18,4)
	b.color(Color("#d8dce4"), 0.5)
	b.cyl(Vector3(0, 0, -0.088), Vector3(0, 0, -0.084), 0.012, 10)
	b.color(Color("#cfd4dc"), 0.2)
	b.tube([Vector3(0, 0, 0.20), Vector3(0, 0, L * 0.6), Vector3(0, 0, L - 0.03)], [0.0062, 0.0050, 0.0042], 8)
	b.color(Color("#22252d"), 0.3)
	b.cyl(Vector3(0, 0, L - 0.05), Vector3(0, 0, L - 0.012), 0.0068, 8)
	if k == 0:
		# cabeça grande e oca, face clara com ranhuras e sola prateada
		b.color(Color("#16181e"), 0.2)
		b.ball(Vector3(-0.022, 0.040, L + 0.004), 0.052, 36, Vector3(0.95, 1.22, 0.66))
		b.color(Color("#d8dce4"), 0.3)
		b.rbox(Vector3(0.022, 0.042, L + 0.006), Vector3(0.008, 0.086, 0.044), 0.0038)
		b.color(Color("#3a3d46"), 0.4)
		for i in 5:
			b.box(Vector3(0.0265, 0.042, L - 0.010 + i * 0.008), Vector3(0.001, 0.070, 0.0015))
		b.color(Color("#ff5a4e"), 0.4)
		b.box(Vector3(-0.022, 0.060, L + 0.039), Vector3(0.030, 0.006, 0.002))
	elif k == 1:
		# lâmina de ferro inclinada, com ranhuras na face
		var tilt := Basis(Vector3(0, 1, 0), 0.45)
		b.color(Color("#c4c9d2"), 0.22)
		b.box(Vector3(0, 0.036, L + 0.012), Vector3(0.016, 0.082, 0.042), tilt)
		b.box(Vector3(-0.006, 0.036, L + 0.028), Vector3(0.020, 0.086, 0.012), tilt)
		b.color(Color("#3a3d46"), 0.4)
		for i in 5:
			b.box(tilt * Vector3(0.0088, 0, -0.012 + i * 0.006) + Vector3(0, 0.040, L + 0.012), Vector3(0.001, 0.062, 0.0012), tilt)
	else:
		# putter de cabeça larga com linha de mira
		b.color(Color("#c4c9d2"), 0.25)
		b.box(Vector3(0, 0.024, L + 0.006), Vector3(0.024, 0.112, 0.026))
		b.box(Vector3(-0.022, 0.024, L + 0.006), Vector3(0.024, 0.070, 0.020))
		b.color(Color("#16181e"), 0.5)
		b.box(Vector3(-0.012, 0.024, L - 0.0075), Vector3(0.040, 0.004, 0.001))
	return b.node()


## A base da almofada deve apontar para o pulso. A palma empunhando
## um cabo tem um desvio lateral de 3 cm, inadequado para esta peça.
static func boxing_pair(a: Athlete, col: Color) -> void:
	var skin: ShaderMaterial = a.body["skin"]
	for side: int in [1, -1]:
		var wrist := Bn.MAO_E if side == 1 else Bn.MAO_D
		var middle: Vector3 = a.gp[Bn.finger(side, 2, 0)] - a.gp[wrist]
		var axis := middle.normalized()
		var x := Vector3.BACK.cross(axis).normalized()
		var size := clampf(middle.length() / 0.11, 0.92, 1.13)
		var basis := Basis(x, axis.cross(x), axis).scaled(Vector3.ONE * size)
		var glove := boxing_glove(col, side)
		var key := "boxing_left" if side == 1 else "boxing_right"
		glove.tree_entered.connect(skin.set_shader_parameter.bind(key, true))
		glove.tree_exiting.connect(skin.set_shader_parameter.bind(key, false))
		a.attach(wrist, glove, Transform3D(basis, middle * 0.86))
	a.grip = [1.0, 1.0]


## Corte longitudinal da espuma. O dorso avança sobre os nós dos dedos,
## a palma é achatada e a última seção volta em direção à mão fechada.
const KNUCKLES := [
	Vector4(0.000,0.045,0.047,-0.063),Vector4(0.002,0.048,0.052,-0.048),
	Vector4(0.009,0.051,0.065,-0.017),Vector4(0.010,0.057,0.075,0.007),
	Vector4(0.006,0.062,0.078,0.034),Vector4(0.001,0.058,0.072,0.054),
	Vector4(-0.004,0.046,0.061,0.071),Vector4(-0.008,0.028,0.044,0.082),
	Vector4(-0.010,0.012,0.024,0.087),Vector4(-0.010,0.0,0.0,0.088)
]


static func _pad_point(row: int, angle: float) -> Vector3:
	var s: Vector4 = KNUCKLES[row]
	var x := cos(angle)
	var y := sin(angle)
	var p := Vector3(s.x+signf(x)*pow(absf(x),0.82)*s.y,signf(y)*pow(absf(y),0.82)*s.z,s.w)
	# O enchimento é mais espesso sobre o indicador e o dedo médio.
	p.z += 0.003*sin(angle)*sin(row*PI/9.0)
	return p


static func _pad_normal(row: int, angle: float) -> Vector3:
	if row == 9:
		return Vector3.BACK
	var tangent := _pad_point(row,angle+0.015)-_pad_point(row,angle-0.015)
	var across := _pad_point(row+1,angle)-_pad_point(maxi(0,row-1),angle)
	return tangent.cross(across).normalized()


static func _knuckles(b: Build, c: Color, side: float) -> void:
	var steps := 48 if Gfx.at(Gfx.ALTA) else 28
	var flip := Vector3(side,1,1)
	for k in steps:
		var angle := TAU*k/steps
		var end := TAU*(k+1)/steps
		var face := cos((angle+end)*0.5)>-0.38
		b.color(c if face else c.darkened(0.26),0.42 if face else 0.58).mat("couro")
		for row in 9:
			var lo := flip*_pad_point(row,angle)
			var hi := flip*_pad_point(row,end)
			var tip := flip*_pad_point(row+1,angle)
			var top := flip*_pad_point(row+1,end)
			var a := flip*_pad_normal(row,angle)
			var d := flip*_pad_normal(row,end)
			var f := flip*_pad_normal(row+1,angle)
			var g := flip*_pad_normal(row+1,end)
			b._trin(lo,a,hi,d,tip,f)
			if row<8:
				b._trin(hi,d,top,g,tip,f)
	# As duas costuras seguem a junção do couro com o painel respirável.
	for edge: float in [-1.0,1.0]:
		var theta := edge*1.96
		var seam := []
		for row in 9:
			var pos := flip*_pad_point(row,theta)
			seam.append(pos)
			if row>0 and Gfx.at(Gfx.ALTA):
				var previous := flip*_pad_point(row-1,theta-edge*0.064)
				var current := flip*_pad_point(row,theta-edge*0.064)
				var offset := flip*_pad_normal(row,theta)*0.0010
				b.color(c.lightened(0.25),0.72).mat("tecido")
				for j in 4:
					b.cyl(previous.lerp(current,j*0.25)+offset,previous.lerp(current,j*0.25+0.15)+offset,0.00053,5)
		b.color(c.darkened(0.48),0.56).mat("couro")
		b.tube(seam,0.00155,7)
	# Dupla nervura de proteção sobre o dorso.
	for j in 2:
		var stripe := []
		for n in 17:
			var a := lerpf(-0.48,0.48,n/16.0)
			var row := 2+j
			stripe.append(flip*(_pad_point(row,a)+_pad_normal(row,a)*0.0006))
		b.color(c.darkened(0.12),0.38).mat("couro")
		b.tube(stripe,0.00135,6)
	b.at(Transform3D.IDENTITY)


## Luva de boxe: mão acolchoada, polegar à parte, punho com faixa e debrum. Origem no centro da mão, dedos em +Z.
## lado: 1 esquerda, -1 direita (o polegar fica para dentro).
static func boxing_glove(c: Color, lado := 1.0) -> MeshInstance3D:
	var b := Build.new()
	_knuckles(b,c,lado)
	var palm := Vector3(-lado * 0.045, -0.005, -0.005)
	b.color(c.darkened(0.26), 0.59).mat("couro")
	b.ball(palm, 0.043, 18, Vector3(0.55, 1.16, 1.39))
	b.tube([Vector3(-lado * 0.064, -0.040, 0.028), Vector3(-lado * 0.069, -0.008, 0.026),
		Vector3(-lado * 0.066, 0.030, 0.025)], 0.0035, 6)
	for i in 4:
		for j in 2:
			b.ball(palm + Vector3(-lado * 0.023, -0.024 + i * 0.011, -0.009 + j * 0.012), 0.0019, 6)
	# Polegar curvado e preso à lateral da almofada.
	b.color(c.darkened(0.10), 0.46).mat("couro")
	b.tube([Vector3(-lado * 0.030, 0.040, -0.044), Vector3(-lado * 0.047, 0.049, -0.007),
		Vector3(-lado * 0.050, 0.038, 0.021)], [0.018, 0.030, 0.024], 22)
	b.ball(Vector3(-lado * 0.050, 0.038, 0.021), 0.024, 24)
	b.color(c.darkened(0.38), 0.59).mat("couro")
	b.tube([Vector3(-lado*0.052,0.068,-0.022),Vector3(-lado*0.062,0.071,-0.004),Vector3(-lado*0.071,0.056,0.010),Vector3(-lado*0.074,0.039,0.021)],0.0016,8)
	b.color(c.darkened(0.25), 0.52)
	b.ring(Vector3(0, 0, -0.054), 0.050, 0.004, Vector3.BACK, 24, 6)
	# Punho em duas voltas, passador, debrum e etiqueta de tamanho.
	b.color(Color("#ebece7"), 0.72).mat("tecido")
	b.cyl(Vector3(0, 0, -0.052), Vector3(0, 0, -0.125), 0.049, 24)
	b.color(c, 0.46).mat("couro")
	b.cyl(Vector3(0, 0, -0.073), Vector3(0, 0, -0.112), 0.0504, 24)
	for z: float in [-0.057, -0.073, -0.112, -0.125]:
		b.color(c.darkened(0.24), 0.53)
		b.ring(Vector3(0, 0, z), 0.049, 0.0021, Vector3.BACK, 24, 5)
	b.color(c.darkened(0.33),0.66).mat("couro")
	for j in 3:
		var z := -0.105 + 0.010*j
		b.tube([Vector3(-0.048*lado,-0.018,z),Vector3(-0.053*lado,0.0,z+0.003),Vector3(-0.048*lado,0.018,z+0.005)],0.00165,7)
	b.color(c.darkened(0.28), 0.60)
	b.box(Vector3(lado * 0.049, 0.0, -0.093), Vector3(0.006, 0.044, 0.032), Basis.IDENTITY, 0.002)
	b.color(Color("#f1eee7"), 0.68)
	b.box(Vector3(lado * 0.052, 0.0, -0.093), Vector3(0.002, 0.031, 0.018), Basis.IDENTITY, 0.0006)
	if Gfx.at(Gfx.ALTA):
		# Etiqueta de dez onças na cinta, legível dos dois lados.
		b.color(Color("#232a33"), 0.70)
		var x := lado * 0.05355
		b.tube([Vector3(x, lado * 0.009, -0.095), Vector3(x, lado * 0.005, -0.098),
			Vector3(x, lado * 0.005, -0.088)], 0.0011, 6)
		var zero := []
		for i in 12:
			var arc := TAU * i / 12.0
			zero.append(Vector3(x, -lado * 0.004 + 0.0036 * cos(arc), -0.093 + 0.005 * sin(arc)))
		b.tube(zero, 0.0011, 6, true)
	return b.node()


## O eixo entre indicador e mínimo orienta as placas do dorso. O látex
## acompanha os dedos pelas próprias falanges, preservando o gesto de pegar.
static func keeper_gloves(a: Athlete, c := Color("#f4f4f4"), c2 := Color("#1c1c22")) -> void:
	# O elenco da casa permanece entre partidas. A montagem da nova
	# rodada não deve empilhar outra luva em cada falange.
	if a.has_meta("keeper_gloves"):
		return
	a.set_meta("keeper_gloves",true)
	for side: int in [1, -1]:
		var hand := Bn.MAO_E if side == 1 else Bn.MAO_D
		var wrist: Vector3 = a.gp[hand]
		var middle: Vector3 = a.gp[Bn.finger(side, 2, 0)] - wrist
		var along := middle.normalized()
		var scale := clampf(middle.length() / 0.11, 0.77, 1.22)
		var width: Vector3 = a.gp[Bn.finger(side, 1, 0)] - a.gp[Bn.finger(side, 4, 0)]
		var back := width.cross(along).normalized() * side
		var across := along.cross(back)
		var b := Build.new()
		var accent: Color = a.kit.get("top_col", c2)
		b.at(Transform3D(Basis(across, along, back).scaled(Vector3.ONE * scale), Vector3.ZERO))
		# Placa de espuma, fitas flexíveis e acolchoamento da palma.
		b.color(c, 0.68).mat("vinil")
		b.ball(Vector3(0, 0.062, -0.006), 0.047, 16, Vector3(1.03, 1.30, 0.61))
		b.color(c2, 0.60)
		b.ball(Vector3(0, 0.065, 0.012), 0.045, 14, Vector3(1.05, 1.22, 0.30))
		for j in 4:
			var x := (j - 1.5) * 0.021
			b.color(c, 0.48).mat("vinil")
			b.tube([Vector3(x * 0.72, 0.028, 0.018), Vector3(x, 0.070, 0.018),
				Vector3(x, 0.106, 0.014)], [0.0065, 0.010, 0.009], 8)
		for j in 3:
			b.color(accent if j == 0 else c2, 0.48)
			var y := 0.042 + 0.011 * j
			b.tube([Vector3(-0.030, y, 0.025), Vector3(0, y + 0.006, 0.028), Vector3(0.030, y, 0.025)], 0.0026, 6)
		b.color(c2, 0.76)
		b.cyl(Vector3(0, -0.042, 0), Vector3(0, 0.008, 0), 0.036, 18)
		b.color(c, 0.57)
		b.cyl(Vector3(0, -0.034, 0), Vector3(0, -0.004, 0), 0.037, 18)
		b.color(accent, 0.53)
		b.box(Vector3(0, -0.019, 0.037), Vector3(0.043, 0.021, 0.006), Basis.IDENTITY, 0.002)
		a.attach(hand, b.node())
		for digit in 5:
			var first := Bn.finger(side, digit, 0)
			var axis: Vector3 = a.gp[first + 1] - a.gp[first]
			var finger := Build.new()
			var r := (0.014 if digit == 0 else (0.0108 if digit == 4 else 0.012)) * scale
			finger.color(c, 0.55).mat("vinil")
			finger.tube([Vector3.ZERO, axis], [r, r * 0.9], 9)
			finger.ball(axis, r * 0.91, 9)
			finger.color(c2, 0.64)
			finger.ring(axis * 0.8, r * 0.93, 0.0012, axis.normalized(), 9, 4)
			finger.color(accent, 0.51)
			finger.tube([back * r, axis * 0.56 + back * r], 0.0021, 5)
			a.attach(first, finger.node())
			if Gfx.at(Gfx.ALTA):
				# Corte enrolado da ponta. A última falange dobra para
				# dentro da palma sem arrastar a placa dos nós dos dedos.
				var distal: Vector3 = a.gp[first + 2] - a.gp[first + 1]
				var dir := (distal.normalized() - back * (0.08 if digit == 0 else 0.27)).normalized()
				var end := dir * scale * (0.020 if digit == 4 else 0.026)
				var cap := Build.new()
				cap.color(c, 0.63).mat("vinil")
				cap.tube([-dir * r, dir * r * 0.25, end], [r * 0.84, r * 0.98, r * 0.92], 10)
				cap.ball(end, r * 0.94, 10)
				cap.color(c2, 0.66)
				cap.ring(dir * r * 0.33, r * 0.975, 0.0008, dir, 10, 4)
				a.attach(first + 2, cap.node(null, false))


# ------------------------------------------------------------------ barcos

## Casco fino: comprimento L, boca W, altura H; proa em +Z.
static func hull(b: Build, L: float, W: float, H: float, deck := true, sharp := 1.6, open := Vector2(0, 0)) -> void:
	var n := 26
	var m := 8
	var ring := func(i: int) -> Array:
		var u := i / float(n)
		var z := (u - 0.5) * L
		var k := pow(maxf(0.0, 1.0 - pow(absf(u * 2.0 - 1.0), sharp * 1.6)), 0.75)
		var w := W * 0.5 * k
		var h := H * (0.55 + 0.45 * k)
		var lift := H * 0.25 * pow(absf(u * 2 - 1), 4.0)
		var out: Array = []
		for j in m + 1:
			var t := PI * j / m
			out.append(Vector3(cos(t) * w, H + lift - sin(t) * h, z))
		return out
	for i in n:
		var A: Array = ring.call(i)
		var B: Array = ring.call(i + 1)
		for j in m:
			b.quad(A[j], A[j + 1], B[j + 1], B[j])
		if deck:
			var z := (i / float(n) - 0.5) * L
			if z > open.x and z < open.y:
				continue
			var a0: Vector3 = A[0]
			var a1: Vector3 = A[m]
			var b0: Vector3 = B[0]
			var b1: Vector3 = B[m]
			var ma := (a0 + a1) * 0.5 + Vector3.UP * H * 0.18
			var mb := (b0 + b1) * 0.5 + Vector3.UP * H * 0.18
			b.quad(a0, b0, mb, ma)
			b.quad(ma, mb, b1, a1)


static func kayak(c: Color, c2: Color, slalom := false) -> Node3D:
	var b := Build.new()
	b.color(c, 0.3)
	var L := 5.2 if not slalom else 3.5
	hull(b, L, 0.42 if not slalom else 0.6, 0.27, true, 1.5 if not slalom else 1.3, Vector2(-0.42, 0.42))
	b.color(c2, 0.4)
	b.ring(Vector3(0, 0.29, 0.0), 0.24, 0.022, Vector3.UP, 20, 6)
	b.box(Vector3(0, 0.33, L * 0.36), Vector3(0.05, 0.05, 0.4))
	b.color(Color("#1a1c22"), 0.8)
	b.box(Vector3(0, 0.12, 0), Vector3(0.3, 0.06, 0.8))
	b.box(Vector3(0, 0.2, -0.24), Vector3(0.28, 0.2, 0.04))
	return b.node()


static func paddle() -> Node3D:
	var b := Build.new()
	# haste de carbono com empunhaduras e anéis pinga-gotas; pás em colher, assimétricas e desencontradas
	b.color(Color("#16181e"), 0.3)
	b.cyl(Vector3(-0.86, 0, 0), Vector3(0.86, 0, 0), 0.0145, 10)
	b.color(Color("#2a2d36"), 0.9)
	for s: float in [-1.0, 1.0]:
		b.cyl(Vector3(0.20 * s, 0, 0), Vector3(0.44 * s, 0, 0), 0.0165, 10)
		b.color(Color("#0e0f13"), 0.6)
		b.ring(Vector3(0.70 * s, 0, 0), 0.022, 0.006, Vector3.RIGHT, 12, 5)
		b.color(Color("#2a2d36"), 0.9)
	for s: float in [-1.0, 1.0]:
		var n := 12
		var up: Array = []
		var dn: Array = []
		var rot := Basis(Vector3.RIGHT, deg_to_rad(30.0 * s))
		for i in n + 1:
			var u := i / float(n)
			var x := (0.84 + 0.46 * u) * s
			# contorno em gota, mais cheio na ponta e com um lado mais comprido
			var hw := 0.092 * pow(sin(PI * clampf(u * 0.86 + 0.05, 0.0, 1.0)), 0.62)
			var spoon := 0.022 * sin(PI * u) + 0.012 * u * u
			up.append(Vector3(x, 0, 0) + rot * Vector3(0, hw * 1.08, spoon))
			dn.append(Vector3(x, 0, 0) + rot * Vector3(0, -hw * 0.90, spoon * 0.9))
		b.color(Hud.CORAL, 0.35)
		for i in n:
			var m0: Vector3 = ((up[i] as Vector3) + (dn[i] as Vector3)) * 0.5 + rot * Vector3(0, 0, -0.012 * sin(PI * i / float(n)))
			var m1: Vector3 = ((up[i + 1] as Vector3) + (dn[i + 1] as Vector3)) * 0.5 + rot * Vector3(0, 0, -0.012 * sin(PI * (i + 1) / float(n)))
			b.quad(up[i], up[i + 1], m1, m0)
			b.quad(m0, m1, dn[i + 1], dn[i])
			b.quad(m0, m1, up[i + 1], up[i])
			b.quad(dn[i], dn[i + 1], m1, m0)
		# nervura da pá e reforço na ponta
		b.color(Color("#16181e"), 0.3)
		b.tube([Vector3(0.84 * s, 0, 0), Vector3(1.02 * s, 0, 0) + rot * Vector3(0, 0, 0.004), Vector3(1.20 * s, 0, 0) + rot * Vector3(0, 0, 0.014)], [0.0145, 0.010, 0.004], 8)
	return b.node()


static func scull(c: Color) -> Node3D:
	var b := Build.new()
	b.color(c, 0.3)
	hull(b, 8.0, 0.36, 0.24, true, 1.7, Vector2(-0.75, 0.95))
	b.color(Color("#d8dce6"), 0.35)
	for s: float in [-1.0, 1.0]:
		b.tube([Vector3(0.12 * s, 0.24, -0.25), Vector3(0.8 * s, 0.4, 0.05)], 0.014, 6)
		b.tube([Vector3(0.12 * s, 0.24, 0.4), Vector3(0.8 * s, 0.4, 0.05)], 0.014, 6)
		b.cyl(Vector3(0.8 * s, 0.38, 0.05), Vector3(0.8 * s, 0.5, 0.05), 0.018, 8)
		b.box(Vector3(0.09 * s, 0.2, 0.0), Vector3(0.02, 0.02, 0.9))
	b.color(Color("#1a1c22"), 0.8)
	b.box(Vector3(0, 0.25, 0.62), Vector3(0.28, 0.02, 0.2), Basis(Vector3.RIGHT, -0.8))
	return b.node()


## Remo de palamenta: pivô na origem, cabo para -X (dentro), pá para +X.
static func oar(c: Color) -> Node3D:
	var b := Build.new()
	b.color(Color("#d8d2c4"), 0.4)
	b.cyl(Vector3(-0.82, 0, 0), Vector3(1.6, 0, 0), 0.02, 8)
	b.color(Color("#22252d"), 0.6)
	b.cyl(Vector3(-0.86, 0, 0), Vector3(-0.68, 0, 0), 0.021, 8)
	b.color(c, 0.4)
	b.box(Vector3(1.82, -0.02, 0), Vector3(0.48, 0.22, 0.015))
	return b.node()


# ------------------------------------------------------------------ bolas e raquetes

const BALLS := {
	"futebol": [0.11, "#f6f6f8", "#1b1f33"], "handebol": [0.092, "#f0c030", "#2457c8"], "basquete": [0.121, "#c4602a", "#1d1410"], "volei": [0.105, "#ffd23d", "#2457c8"], "praia": [0.105, "#ffd23d", "#f6f6f8"],
	"polo": [0.11, "#ffd23d", "#e8a820"], "tenis": [0.034, "#d8f23a", "#f4f8d0"], "mesa": [0.02, "#ffffff", "#f4f4f4"], "squash": [0.021, "#14161c", "#ffe23d"], "beisebol": [0.037, "#f8f6f0", "#c8202c"],
	"softbol": [0.049, "#dff03a", "#c8202c"], "cricket": [0.036, "#f4f2ee", "#c8202c"], "golfe": [0.0215, "#ffffff", "#e8e8ec"], "hoquei": [0.037, "#ffe23d", "#ffe23d"], "lacrosse": [0.032, "#ffffff", "#e8e8ec"],
}


const BALL_TIPO := {"futebol": 0, "handebol": 0, "basquete": 1, "polo": 1, "volei": 2, "praia": 2, "tenis": 3, "beisebol": 4, "softbol": 4,
	"cricket": 5, "golfe": 6, "hoquei": 6, "mesa": 9, "lacrosse": 7, "squash": 8}
static var _ball_mesh: Dictionary = {}


static func _ball_node(key: String, tipo: int, c1: Color, c2: Color, c3: Color, R: float, esc := Vector3.ONE, rug := 0.45) -> MeshInstance3D:
	var mk := "%s|%.4f|%d" % [key, R, int(Stage.quality >= 2)]
	if not _ball_mesh.has(mk):
		var sm := SphereMesh.new()
		sm.radius = 1.0
		sm.height = 2.0
		sm.radial_segments = (112 if R > 0.05 else 84) if Stage.quality >= 2 else (48 if R > 0.05 else 28)
		sm.rings = sm.radial_segments / 2
		# a esfera vira malha com a escala da bola já aplicada (as ovais não são redondas)
		var arr := sm.get_mesh_arrays()
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		for i in vs.size():
			var v := vs[i]
			vs[i] = v * esc * R
			ns[i] = (v / esc).normalized()
		arr[Mesh.ARRAY_VERTEX] = vs
		arr[Mesh.ARRAY_NORMAL] = ns
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/bola.gdshader")
		m.set_shader_parameter("sponsor",load("res://assets/marcas/vora.svg"))
		m.set_shader_parameter("tipo", tipo)
		m.set_shader_parameter("c1", c1)
		m.set_shader_parameter("c2", c2)
		m.set_shader_parameter("c3", c3)
		m.set_shader_parameter("esc", esc * R)
		m.set_shader_parameter("rug", rug)
		am.surface_set_material(0, m)
		_ball_mesh[mk] = am
	var mi := MeshInstance3D.new()
	mi.mesh = _ball_mesh[mk]
	if key == "tenis":
		preload("res://scripts/venue/ball_felt.gd").attach(mi,R)
	return mi


## Bola oval de rugby ou de futebol americano, com o eixo comprido em Z: gomos costurados e, na de couro, cadarço.
static func oval(flag := false) -> MeshInstance3D:
	if flag:
		return _ball_node("oval_flag", 21, Color("#8a4a26"), Color("#f4f4f0"), Color.WHITE, 0.10, Vector3(0.88, 0.88, 1.45))
	return _ball_node("oval_rugbi", 20, Color("#f4f4f0"), Color("#1f5fd0"), Color.WHITE, 0.10, Vector3(0.88, 0.88, 1.45))


## Bola de cada esporte, com gomos, costuras, canais, covinhas ou feltro pintados por pixel (bola.gdshader).
static func ball(kind: String, k := 1.0) -> MeshInstance3D:
	var d: Array = BALLS[kind]
	var c2 := Color(str(d[2]))
	if kind == "polo":
		c2 = Color("#1c1c22")
	# o basquete tem gomos creme; a de polo é toda da mesma cor
	var c3 := Color({"basquete": "#dfbf8a", "polo": str(d[1])}.get(kind, "#f6f6f2"))
	return _ball_node(kind, int(BALL_TIPO.get(kind, 7)), Color(str(d[1])), c2, c3, float(d[0]) * k, Vector3.ONE,
		float({"mesa": 0.35, "lacrosse": 0.6, "futebol": 0.4, "volei": 0.5, "praia": 0.55}.get(kind, 0.45)))


## A fita sobe em hélice em torno do cabo. O desenho acompanha o aperto
## da empunhadura, sem mudar o encaixe da mão nem o ponto de contato.
static func _binding(b: Build, start: float, length: float, radius: float, turns: int) -> void:
	if Stage.quality == 0:
		return
	var points := []
	var steps := turns * (16 if Stage.quality >= 2 else 10)
	for i in steps + 1:
		var u := float(i) / steps
		var angle := TAU * turns * u
		points.append(Vector3(cos(angle) * radius, start + u * length, sin(angle) * radius))
	b.tube(points,0.00053,4,false,-1)


static func _table_blade(c: Color) -> Node3D:
	# Sanduíche de madeira, espuma e borracha. A face preta é o reverso.
	var b := Build.new()
	var segments := 56 if Stage.quality >= 2 else 32
	var shape := Vector3(0.97,1.0,1.055)
	b.at(Transform3D(Basis(Vector3.RIGHT,PI/2.0),Vector3(0,0.12,0)))
	b.color("#dab881",0.57).mat("madeira")
	b.lathe(Vector3.ZERO,[[0,-0.003],[0.077,-0.003],[0.078,-0.0023],[0.078,0.0023],[0.077,0.003],[0,0.003]], segments, shape)
	b.color("#704728",0.6).mat("madeira")
	b.lathe(Vector3.ZERO,[[0.0781,-0.00045],[0.0781,0.00045]],segments,shape)
	for side: float in [-1,1]:
		b.at(Transform3D(Basis(Vector3.RIGHT,side*PI/2.0),Vector3(0,0.12,0)))
		b.color("#e8b472",0.77).mat("espuma")
		b.lathe(Vector3.ZERO, [[0.0776,0.003],[0.0776,0.0047]],segments,shape)
		b.color("#b8182c" if side > 0 else "#1e2127",0.63).mat("vinil")
		b.lathe(Vector3.ZERO,[[0.0778,0.0047],[0.0778,0.0062],[0.077,0.0068],[0,0.0068]],segments,shape)
	# Cabo côncavo com lâminas contrastantes e uma pastilha de cor.
	b.at(Transform3D.IDENTITY)
	b.color("#bd8d5e",0.51).mat("madeira")
	b.lathe(Vector3.ZERO,[[0,-0.054],[0.014,-0.054],[0.016,-0.052],[0.015,-0.041],[0.012,0.014],[0.013,0.032],[0.018,0.052],[0.012,0.056],[0,0.056]],24,Vector3(1,1,0.76))
	for side: float in [-1,1]:
		b.color("#543427",0.54).mat("madeira")
		b.tube([Vector3(0,-0.051,side*0.0116),Vector3(0,0.014,side*0.0087),Vector3(0,0.032,side*0.0094),Vector3(0,0.051,side*0.013)],0.0015,7)
		b.color(c,0.35).mat("vinil")
		b.ball(Vector3(0,-0.029,side*0.0113),0.0065,16,Vector3(1,1.65,0.21))
	return b.node()


## Cabo na origem (palma), cabeça para +Y, face para +Z.
## Estêncil Vora nas próprias cordas. Os cortes são as interseções com
## o V em coordenadas da face. Nenhum plano opaco cobre os espaços.
static func _string_paint(b: Build, a: Vector3, d: Vector3, center: Vector3, radius: Vector2, thickness: float, ink: Color) -> void:
	var p := Vector2(a.x-center.x,a.y-center.y)/radius
	var q := Vector2(d.x-center.x,d.y-center.y)/radius
	var cuts := PackedFloat32Array([0.0,1.0])
	for sign_x: float in [-1.0,1.0]:
		var slope := Vector2(sign_x,-0.76)
		var delta := (q-p).dot(slope)
		for edge: float in [0.12,0.32]:
			var t := (edge-p.dot(slope))/delta
			if t>0.0 and t<1.0:
				cuts.append(t)
	if q.y != p.y:
		cuts.append(clampf((0.32-p.y)/(q.y-p.y),0.0,1.0))
	cuts.sort()
	for k in range(1,cuts.size()):
		var u := cuts[k-1]
		var v := cuts[k]
		if v-u < 0.0001:
			continue
		var mid := p.lerp(q,0.5*(u+v))
		var local := absf(mid.x)-0.76*mid.y
		var paint := mid.y<0.32 and local>0.12 and local<0.32
		b.color(ink if paint else Color("#e2e4e2"),0.47).mat("plastico")
		b.tube([a.lerp(d,u),a.lerp(d,v)],thickness,5)


static func racket(kind: String, c: Color) -> Node3D:
	if kind == "mesa":
		return _table_blade(c)
	var b := Build.new()
	var light := kind == "badminton"
	# do meio da empunhadura ao centro das cordas; a de tênis fica com 69 cm no total, como a oficial
	var center := Vector3(0,{"tenis":0.40,"badminton":0.52,"squash":0.50}[kind],0)
	var neck := 0.80 if kind == "tenis" else 1.0
	var radius: Vector2 = {"tenis":Vector2(0.125,0.165),"badminton":Vector2(0.095,0.12),"squash":Vector2(0.10,0.15)}[kind]
	var detailed := Stage.quality >= 2
	var grip := 0.013 if light else 0.0165
	var width := 0.0045 if light else 0.0075
	var sides := 12 if detailed else 8
	var charcoal := Color("#1b2027")
	var finish := Color("#e2e4e2")
	b.color(finish,0.74).mat("couro")
	b.lathe(Vector3.ZERO,[[0,-0.119],[grip*1.13,-0.119],[grip,-0.099],[grip,0.084],[grip*0.94,0.094],[0,0.094]],16)
	b.color("#aab0b2",0.78).mat("couro")
	_binding(b,-0.097,0.173,grip,11)
	b.color(charcoal,0.53).mat("borracha")
	b.lathe(Vector3.ZERO,[[0,-0.125],[grip*1.13,-0.124],[grip*1.16,-0.116],[grip*1.10,-0.11]],24)
	b.lathe(Vector3.ZERO,[[grip*1.02,0.074],[grip*1.04,0.086],[grip,0.092],[0.006,0.118],[0,0.118]],20)
	b.color(c,0.34).mat("pintura")
	b.cyl(Vector3(0,0.082,0),Vector3(0,0.085,0),grip*1.06,20)
	b.lathe(Vector3.ZERO,[[grip*0.97,0.089],[grip*1.005,0.092],[0.009,0.106],[0.008,0.128],[0,0.128]],20)
	# Perfil mais estreito na ponta e mais profundo na lateral.
	b.at(Transform3D(Basis.from_scale(Vector3(1,1,1.37)),Vector3.ZERO))
	if light:
		b.tube([Vector3(0,0.10,0),Vector3(0,0.36,0),Vector3(0,0.401,0)],[0.004,0.0036,0.005],12)
	else:
		for side: float in [-1,1]:
			var end := center + Vector3(radius.x*side*0.8,-radius.y*0.6,0)
			b.tube([Vector3(0.004*side,0.10,0),Vector3(0.012*side,0.10+0.077*neck,0),
				Vector3(radius.x*0.48*side,0.10+0.216*neck*neck*0.98 if kind == "tenis" else 0.316,0),end],[0.009,0.0074,0.0084,width],sides)
	var loop := []
	var guard := []
	var count := 72 if detailed else 44
	for i in count:
		var a := TAU * i / count
		loop.append(center+Vector3(radius.x*cos(a),radius.y*sin(a),0))
	for i in range(4,count/2-3):
		var a := TAU * i / count
		guard.append(center+Vector3((radius.x+width*0.76)*cos(a),(radius.y+width*0.76)*sin(a),0))
	b.tube(loop,width,sides,true,-1)
	b.color(charcoal,0.57).mat("borracha")
	b.tube(guard,width*0.46,8,false,-1)
	b.at(Transform3D.IDENTITY)
	# Planos separados para as cordas horizontais e verticais.
	var pattern: Vector2i = {"tenis":Vector2i(16,19),"badminton":Vector2i(22,23),"squash":Vector2i(14,18)}[kind]
	for axis in 2:
		for i in pattern[axis]:
			var u := (float(i+1)/(pattern[axis]+1)*2-1) * 0.96
			var span := sqrt(1.0-u*u)
			var z := -0.00052 if axis == 0 else 0.00052
			var a := center + (Vector3(u*radius.x,-span*radius.y,z) if axis == 0 else Vector3(-span*radius.x,u*radius.y,z))
			var d := center + (Vector3(u*radius.x,span*radius.y,z) if axis == 0 else Vector3(span*radius.x,u*radius.y,z))
			var gauge := 0.00051 if light else 0.00071
			if not detailed:
				b.color(finish,0.47).mat("plastico")
				b.tube([a,d],gauge,3)
			else:
				_string_paint(b,a,d,center,radius,gauge,c.darkened(0.52))
				b.color(charcoal,0.55).mat("plastico")
				for point: Vector3 in [a,d]:
					var dir := (center-point).normalized()
					b.cyl(point,point+dir*(width+0.002),0.00145,6)
	return b.node()


static func shuttle() -> Node3D:
	# Dezesseis penas com haste, ponta arredondada, sobreposição e
	# amarrações. A cortiça continua na origem física da peteca.
	var b := Build.new()
	b.color("#f4ece0",0.69).mat("vinil")
	b.lathe(Vector3.ZERO,[[0,-0.009],[0.012,-0.009],[0.013,0],[0.0124,0.005],[0.010,0.009],[0.006,0.012],[0,0.013]],28)
	b.color("#196e54",0.62).mat("vinil")
	b.lathe(Vector3.ZERO,[[0.0123,-0.0093],[0.0131,-0.008],[0.0133,-0.0042],[0.0125,-0.0035]],30)
	for i in 16:
		var angle := TAU*i/16.0
		var out := Vector3(cos(angle),0,sin(angle))
		var tangent := Vector3(-out.z,0,out.x)
		var edge := (tangent + out*0.30).normalized()
		var tip := out*0.032 + tangent*0.003 + Vector3.DOWN*0.073
		var root := out*0.011 + Vector3.DOWN*0.008
		b.color("#dfdcd0",0.7)
		b.tube([root,root.lerp(tip,0.55),tip],[0.00088,0.00064,0.00034],6)
		b.color("#f8f8f3" if i%2 else "#f2f1ea",0.78).mat("plastico")
		var left := root.lerp(tip,0.27)
		var right := left
		for pair: Array in [[0.43,0.0038],[0.64,0.0060],[0.90,0.0068],[0.98,0.0057],[1.0,0.0036]]:
			var p := root.lerp(tip,pair[0])
			var a := p-edge*float(pair[1])
			var d := p+edge*float(pair[1])
			if left == right:
				b.tri(left,a,d)
				b.tri(left,d,a)
			else:
				b.quad(left,a,d,right)
				b.quad(right,d,a,left)
			left = a
			right = d
	for u: float in [0.22,0.32]:
		b.color("#e9e6df",0.62)
		b.ring(Vector3.DOWN*(0.008+u*0.065),0.0116+u*0.021,0.00058,Vector3.UP,36,5)
	return b.node()


## Alvo do modo robusto: prende um nó na mão direita (s=1) com giro em graus.
static func to_hand(a: Athlete, s: int, n: Node3D, rot := Vector3.ZERO, off := Vector3.ZERO) -> void:
	a.hold(s, n)
	n.rotation_degrees = rot
	n.position += off
	a.grip[s] = 1.0


# ------------------------------------------------------------------ beisebol, softbol e críquete

## Taco com o cabo na origem e a ponta em +Z (ver Strokes.place).
static func bat(kind: String, c := Color("#c89a5c")) -> Node3D:
	var b := Build.new()
	var lay := Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO)
	var smooth := 36 if Stage.quality >= 2 else 22
	b.at(lay)
	if kind == "cricket":
		b.color(c, 0.75).mat("borracha")
		b.lathe(Vector3.ZERO,[[0,-0.04],[0.019,-0.04],[0.019,-0.035],[0.017,-0.031],[0.0165,0.26],[0.021,0.32],[0,0.32]],smooth)
		b.color(c.darkened(0.28),0.79).mat("borracha")
		_binding(b,-0.03,0.28,0.0169,17)
		b.at(Transform3D.IDENTITY)
		# A lombada central afina no ombro e no pé. A frente é plana.
		var cross := [Vector2(0.016,-0.050),Vector2(0.016,0.050),Vector2(0.015,0.053),Vector2(0.012,0.054),
			Vector2(-0.004,0.054),Vector2(-0.008,0.051),Vector2(-0.027,0.018),Vector2(-0.034,0.009),
			Vector2(-0.036,0),Vector2(-0.034,-0.009),Vector2(-0.027,-0.018),Vector2(-0.008,-0.051),
			Vector2(-0.004,-0.054),Vector2(0.012,-0.054),Vector2(0.015,-0.053)]
		var previous := []
		for row: Array in [[0.268,0.29,0.38],[0.282,0.76,0.50],[0.301,0.98,0.65],[0.318,1,0.68],[0.59,1,1],[0.71,1,1],[0.832,1,0.71],[0.852,0.96,0.64],[0.86,0.85,0.56]]:
			var next := []
			for pt: Vector2 in cross:
				next.append(Vector3(pt.x if pt.x > 0.0 else pt.x*row[2],pt.y*row[1],row[0]))
			b.color("#e5c691" if row[0] < 0.852 else "#323441",0.5).mat("madeira" if row[0] < 0.852 else "borracha")
			for i in next.size():
				var j := (i+1)%next.size()
				if previous.is_empty():
					b.tri(Vector3(0,0,row[0]),next[i],next[j])
				else:
					b.quad(previous[i],next[i],next[j],previous[j])
				if row[0] == 0.86:
					b.tri(Vector3(0,0,row[0]),next[j],next[i])
			previous = next
		b.color(c,0.4).mat("vinil")
		b.rbox(Vector3(0.0165,0,0.414),Vector3(0.0015,0.069,0.127),0.0006)
		for i in 3:
			b.color(c.lightened(0.38),0.42).mat("vinil")
			b.beam(Vector3(0.0175,-0.028,0.364+0.012*i),Vector3(0.0175,0.028,0.383+0.012*i),0.004,0.0006,Vector3.RIGHT)
	else:
		var soft := kind == "softbol"
		b.color("#191a20",0.7).mat("borracha")
		b.lathe(Vector3.ZERO,[[0,-0.035],[0.019,-0.035],[0.023,-0.033],[0.025,-0.030],[0.025,-0.022],[0.022,-0.018],[0.015,-0.011],[0.013,-0.003],[0.013,0.24]],smooth)
		b.color("#464953",0.76).mat("borracha")
		_binding(b,-0.003,0.239,0.013,14)
		b.color(c,0.27 if soft else 0.46).mat("metal_pintado" if soft else "madeira")
		var profile := [[0.01285,0.238],[0.0132,0.275],[0.015,0.36],[0.019,0.44],[0.0245,0.52],
			[0.029,0.58],[0.0325,0.64],[0.0335,0.69],[0.0335,0.79],[0.033,0.805],[0.031,0.819],
			[0.029,0.824],[0.025,0.828],[0.021,0.829],[0.019,0.828],[0.017,0.824],[0.014,0.820],[0,0.818]]
		b.lathe(Vector3.ZERO,profile,smooth)
		b.color("#d9dade" if soft else "#502a1d",0.43).mat("pintura")
		b.lathe(Vector3.ZERO,[[0.0134,0.229],[0.0138,0.231],[0.0138,0.24],[0.0132,0.243]],smooth)
		b.lathe(Vector3.ZERO,[[0.0337,0.696],[0.0337,0.701]],smooth)
		b.lathe(Vector3.ZERO,[[0.0337,0.706],[0.0337,0.709]],smooth)
		if soft:
			b.lathe(Vector3.ZERO,[[0.0336,0.71],[0.0336,0.756]],smooth)
			b.color("#232931",0.6).mat("borracha")
			b.lathe(Vector3.ZERO,[[0.0336,0.79],[0.0339,0.804],[0.033,0.816],[0.029,0.827],[0.02,0.83],[0,0.83]],smooth)
	# A origem e o nó pai são usados para orientar a rebatida.
	var n := Node3D.new()
	n.add_child(b.node())
	return n


## Luva de couro na mão esquerda. kind: campo, receptor, guarda (críquete, nas duas mãos).
static func mitt(a: Athlete, s := 0, kind := "campo") -> Node3D:
	var b := Build.new()
	var cc := {"campo": Color("#8a4f28"), "receptor": Color("#5a3018"), "guarda": Color("#e8e2d0")}[kind] as Color
	var f := -1.0 if s == 0 else 1.0        # lado dos dedos no suporte da mão
	var k := {"campo": 1.0, "receptor": 1.18, "guarda": 0.78}[kind] as float
	b.color(cc, 0.6)
	b.ball(Vector3(f * 0.045, 0.0, 0.0) * k, 0.088 * k, 14, Vector3(1.0, 1.05, 0.42))
	b.color(cc.darkened(0.12), 0.6)
	for i in 4:
		var y := (-0.062 + i * 0.036) * k
		b.tube([Vector3(f * 0.03, y * 0.9, 0.012) * k, Vector3(f * (0.135 - absf(i - 1.4) * 0.008), y, 0.012 * k), Vector3(f * (0.185 - absf(i - 1.4) * 0.012) * k, y * 0.95, -0.02 * k)], 0.019 * k, 7)
	b.tube([Vector3(f * 0.0, 0.06, 0.0) * k, Vector3(f * 0.06, 0.105, -0.006) * k, Vector3(f * 0.125, 0.108, -0.03) * k], 0.021 * k, 7)
	if kind != "guarda":
		b.color(cc.lightened(0.15), 0.7)
		for i in 3:
			b.tube([Vector3(f * (0.07 + i * 0.03), 0.045, 0.0) * k, Vector3(f * (0.07 + i * 0.027), 0.10, -0.012) * k], 0.006, 5)
	var n := b.node()
	a.hold(s, n)
	a.grip[s] = 0.35
	return n


## Caneleiras do rebatedor de críquete.
static func leg_pads(a: Athlete, c := Color("#f2f2ee")) -> Array:
	return Protecao.perneiras_criquete(a, c)


## Bota de montaria: cano de couro até abaixo do joelho, medido na própria perna (pele e culote), com a borda mais alta por fora,
## vincos no tornozelo, zíper atrás e vivo no topo. O pé é o modelo RIDING de footwear.gd.
static func botas(a: Athlete, c := Color("#17120f"), vivo := Color("#4a3224")) -> void:
	const VOLTA := 28
	const ALTO := 22
	var malha: Mesh = (a.body["mesh"] as MeshInstance3D).mesh
	for s in 2:
		var kn: Vector3 = a.gp[Bn.CANELA_E if s == 0 else Bn.CANELA_D]
		var an: Vector3 = a.gp[Bn.PE_E if s == 0 else Bn.PE_D]
		var fora := 1.0 if s == 0 else -1.0
		var y0 := 0.106 * a.height() / 1.75
		var y1 := kn.y - 0.045
		# raio da perna por altura e ângulo, em volta da linha joelho-tornozelo
		var raio := PackedFloat32Array()
		raio.resize(VOLTA * (ALTO + 1))
		for k in malha.get_surface_count():
			for p: Vector3 in malha.surface_get_arrays(k)[Mesh.ARRAY_VERTEX]:
				if p.x * fora < 0.0 or p.y < y0 - 0.02 or p.y > y1 + 0.03:
					continue
				var eixo := an.lerp(kn, (p.y - an.y) / (kn.y - an.y))
				var q := Vector2(p.x - eixo.x, p.z - eixo.z)
				if q.length() > 0.14:
					continue
				var i := posmod(roundi(q.angle() / TAU * VOLTA), VOLTA)
				var j := clampi(roundi((p.y - y0) / (y1 - y0) * ALTO), 0, ALTO)
				raio[j * VOLTA + i] = maxf(raio[j * VOLTA + i], q.length())
		# o que faltou vem do vizinho de cima e de baixo; depois o couro alisa o músculo
		for passo in ALTO:
			for j in ALTO + 1:
				for i in VOLTA:
					if raio[j * VOLTA + i] <= 0.0:
						raio[j * VOLTA + i] = maxf(raio[mini(j + 1, ALTO) * VOLTA + i], maxf(raio[maxi(j - 1, 0) * VOLTA + i], maxf(raio[j * VOLTA + (i + 1) % VOLTA], raio[j * VOLTA + (i + VOLTA - 1) % VOLTA]) * 0.99))
		for passo in 3:
			var liso := raio.duplicate()
			for j in ALTO + 1:
				for i in VOLTA:
					var viz := (raio[j * VOLTA + (i + 1) % VOLTA] + raio[j * VOLTA + (i + VOLTA - 1) % VOLTA] + raio[mini(j + 1, ALTO) * VOLTA + i] + raio[maxi(j - 1, 0) * VOLTA + i]) * 0.25
					liso[j * VOLTA + i] = maxf(raio[j * VOLTA + i], viz)
			raio = liso
		var P := PackedVector3Array()
		for j in ALTO + 1:
			var u := j / float(ALTO)
			for i in VOLTA:
				var g := TAU * i / VOLTA
				var d := Vector3(cos(g), 0, sin(g))
				# borda espanhola: sobe por fora e na frente, desce na dobra do joelho
				var topo := y1 + 0.020 * maxf(d.x * fora, 0.0) + 0.012 * maxf(d.z, 0.0) - 0.016 * maxf(-d.z, 0.0)
				var y := lerpf(y0, topo, u)
				var eixo := an.lerp(kn, (y - an.y) / (kn.y - an.y))
				var r := raio[j * VOLTA + i] + 0.0045 + 0.004 * smoothstep(0.75, 1.0, u)
				# couro acumulado sobre o tornozelo
				r += (0.0030 * sin(u * 62.0 + sin(g * 2.0) * 1.3) + 0.0035) * (1.0 - smoothstep(0.05, 0.30, u))
				P.append(Vector3(eixo.x, y, eixo.z) + d * r - kn)
		var N := PackedVector3Array()
		for j in ALTO + 1:
			for i in VOLTA:
				var du := P[j * VOLTA + (i + 1) % VOLTA] - P[j * VOLTA + (i + VOLTA - 1) % VOLTA]
				var dv := P[mini(j + 1, ALTO) * VOLTA + i] - P[maxi(j - 1, 0) * VOLTA + i]
				N.append(dv.cross(du).normalized())
		var b := Build.new()
		b.color(c, 0.26).mat("couro")
		for j in ALTO:
			for i in VOLTA:
				var i1 := (i + 1) % VOLTA
				var q: Array = [j * VOLTA + i, j * VOLTA + i1, (j + 1) * VOLTA + i1, (j + 1) * VOLTA + i]
				b._trin(P[q[0]], N[q[0]], P[q[1]], N[q[1]], P[q[2]], N[q[2]])
				b._trin(P[q[0]], N[q[0]], P[q[2]], N[q[2]], P[q[3]], N[q[3]])
		var borda: Array = []
		for i in VOLTA:
			borda.append(P[ALTO * VOLTA + i] - Vector3(0, 0.002, 0))
		b.color(vivo, 0.45).mat("couro")
		b.tube(borda, 0.0036, 6, true)
		# zíper na costura de trás e alça de calçar
		var tras := VOLTA * 3 / 4
		var trilho: Array = []
		for j in range(1, ALTO + 1):
			trilho.append(P[j * VOLTA + tras] + N[j * VOLTA + tras] * 0.0008)
		b.color(Color("#0c0a09"), 0.5).mat("couro")
		b.tube(trilho, 0.0030, 5)
		b.color(Color("#a8abb2"), 0.3).mat("metal")
		b.box(P[ALTO * VOLTA + tras] + Vector3(0, -0.016, -0.004), Vector3(0.005, 0.018, 0.003))
		a.attach(Bn.CANELA_E if s == 0 else Bn.CANELA_D, b.node())


## Máscara, peitoral e caneleiras do receptor. Devolve as peças.
static func catcher(a: Athlete, c: Color) -> Array:
	return Protecao.receptor(a, c)


## Três estacas de 71 cm com as travessas soltas. Devolve [nó, estacas, travessas].
static func wicket() -> Array:
	var n := Node3D.new()
	var st: Array = []
	for i in 3:
		var b := Build.new()
		b.color(Color("#ff5a4e"), 0.4)
		b.cyl(Vector3.ZERO, Vector3(0, 0.71, 0), 0.018, 10)
		b.color(Color("#ffd23d"), 0.4)
		b.cyl(Vector3(0, 0.40, 0), Vector3(0, 0.52, 0), 0.0185, 10)
		var m := b.node()
		m.position = Vector3(0, 0, (i - 1) * 0.0955)
		n.add_child(m)
		st.append(m)
	var ba: Array = []
	for i in 2:
		var b := Build.new()
		b.color(Color("#f4e2b8"), 0.5)
		b.cyl(Vector3(0, 0, -0.052), Vector3(0, 0, 0.052), 0.008, 6)
		var m := b.node()
		m.position = Vector3(0, 0.718, (i - 0.5) * 0.0955)
		n.add_child(m)
		ba.append(m)
	return [n, st, ba]
