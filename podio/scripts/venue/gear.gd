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
	w.color(Color("#17181d"), 0.85)
	w.ring(Vector3.ZERO, R - float(b["tw"]), float(b["tw"]), Vector3.RIGHT, 32, 8)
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
		var n := 16
		for i in n:
			var t := TAU * i / n
			w.tube([Vector3(0.02 if i % 2 else -0.02, 0, 0), Vector3(0, cos(t), sin(t)) * (R - 0.03)], 0.0018, 4)
	w.color(Color("#3a3d46"), 0.3)
	w.cyl(Vector3(-0.05, 0, 0), Vector3(0.05, 0, 0), 0.018, 8)
	return w.node()


## Bicicleta em pé na origem (chão), frente para +Z. Filhos: "Tras", "Frente", "Pedal".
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
	f.color(Color("#1a1c22"), 0.4)
	for s: float in [-1.0, 1.0]:
		f.tube([Vector3(0.05 * s, R, zf), Vector3(0.05 * s, R * 2.0 + 0.04, zf - 0.06), hd2 + Vector3(0, -0.02, 0)], 0.011 if not low else 0.017, 6)
	f.box(seat + Vector3(0, 0.03, 0.0), Vector3(0.12, 0.04, 0.12))
	f.box(seat + Vector3(0, 0.03, 0.12), Vector3(0.05, 0.035, 0.18))
	if kind == "mtb" or kind == "bmx":
		f.tube([head + Vector3(0, 0.03, 0), Vector3(0, bar.y - (0.16 if kind == "bmx" else 0.02), bar.z)], 0.014, 6)
		if kind == "bmx":
			f.tube([Vector3(-bar.x, bar.y, bar.z), Vector3(-0.16, bar.y - 0.01, bar.z), Vector3(-0.07, bar.y - 0.17, bar.z + 0.02), Vector3(0.07, bar.y - 0.17, bar.z + 0.02), Vector3(0.16, bar.y - 0.01, bar.z), Vector3(bar.x, bar.y, bar.z)], 0.011, 7)
		else:
			f.tube([Vector3(-bar.x - 0.03, bar.y, bar.z), Vector3(bar.x + 0.03, bar.y, bar.z)], 0.013, 7)
	else:
		f.tube([head + Vector3(0, 0.03, 0), Vector3(0, bar.y + 0.05, bar.z - 0.06)], 0.014, 6)
		var pts: Array = []
		var dy := 0.05
		f.tube([Vector3(-bar.x, bar.y + dy, bar.z - 0.06), Vector3(bar.x, bar.y + dy, bar.z - 0.06)], 0.012, 7)
		for s: float in [-1.0, 1.0]:
			f.tube([Vector3(bar.x * s, bar.y + dy, bar.z - 0.06), Vector3(bar.x * s, bar.y + dy, bar.z + 0.04), Vector3(bar.x * s, bar.y - 0.02, bar.z + 0.07), Vector3(bar.x * s, bar.y - 0.1, bar.z + 0.02), Vector3(bar.x * s, bar.y - 0.11, bar.z - 0.07)], 0.013, 7)
			pts.append(s)
	var fn := f.node()
	fn.name = "Quadro"
	n.add_child(fn)
	for w: Array in [["Tras", zr], ["Frente", zf]]:
		var m := _wheel(b, kind == "pista" or (kind == "estrada" and w[0] == "nunca"))
		m.name = w[0]
		m.position = Vector3(0, R, w[1])
		n.add_child(m)
	var p := Build.new()
	var cr: float = b["crank"]
	p.color(Color("#2b2e36"), 0.35)
	p.ring(Vector3(-0.045, 0, 0), 0.09, 0.006, Vector3.RIGHT, 22, 5)
	p.tube([Vector3(0.06, 0, 0), Vector3(0.075, cr, 0)], 0.011, 6)
	p.tube([Vector3(-0.06, 0, 0), Vector3(-0.075, -cr, 0)], 0.011, 6)
	p.box(Vector3(0.12, cr, 0), Vector3(0.09, 0.018, 0.07))
	p.box(Vector3(-0.12, -cr, 0), Vector3(0.09, 0.018, 0.07))
	p.cyl(Vector3(-0.06, 0, 0), Vector3(0.06, 0, 0), 0.018, 8)
	var pn := p.node()
	pn.name = "Pedal"
	pn.position = bb
	n.add_child(pn)
	return n


## Gira rodas (metros andados) e pedais (fase).
static func spin(n: Node3D, kind: String, meters: float, ph: float) -> void:
	var R: float = BIKES[kind]["wr"]
	n.get_node("Tras").rotation.x = meters / R
	n.get_node("Frente").rotation.x = meters / R
	n.get_node("Pedal").rotation.x = TAU * ph


## Capacete preso à cabeça do atleta. kind: bike, aero, boxe, hipismo, beisebol, skate, esgrima, cricket, flag, bone
static func helmet(a: Athlete, kind: String, c := Color.WHITE) -> Node3D:
	var b := Build.new()
	var hd: Vector3 = a.gp[4]
	var top := a.height() - hd.y
	var r := top * 0.48
	var o := Vector3(0, top * 0.62, 0.012)
	match kind:
		"bone":
			# boné de tecido: copa justa, aba curva e botão
			b.color(c, 0.9)
			o += Vector3(0, -r * 0.26, -r * 0.16)
			r *= 1.08
			var pc: Array = []
			for i in 9:
				var t := deg_to_rad(lerpf(-6, 90, i / 8.0))
				pc.append([cos(t) * r * 1.16, sin(t) * r * 1.12])
			b.at(Transform3D(Basis(Vector3.RIGHT, -0.04), o + Vector3(0, r * 0.08, 0)))
			b.lathe(Vector3.ZERO, pc, 24, Vector3(0.94, 0.99, 1.20))
			b.at(Transform3D.IDENTITY)
			b.color(c.darkened(0.3), 0.9)
			b.ball(o + Vector3(0, r * 1.13, -r * 0.16), r * 0.07, 8)
			for i in 9:
				var x := (i - 4) / 4.0
				var z1 := r * (1.36 + 0.62 * sqrt(maxf(0.0, 1.0 - x * x * 0.92)))
				b.tube([o + Vector3(x * r * 0.74, r * (0.06 - 0.08 * x * x), r * (0.92 + 0.44 * sqrt(1.0 - x * x * 0.8))), o + Vector3(x * r * 0.72, r * (-0.04 - 0.12 * x * x), z1)], r * 0.13, 6)
		"bike", "skate", "hipismo", "beisebol", "cricket":
			b.color(c, 0.35)
			var sc := Vector3(0.93, 0.98, 1.20) if kind != "skate" else Vector3(0.92, 0.99, 1.12)
			# o crânio fica atrás do eixo da cabeça: casco centrado nele e folgado para o cabelo caber
			o += Vector3(0, -r * 0.20, -r * 0.20)
			r *= 1.08
			var prof: Array = []
			for i in 11:
				var t := deg_to_rad(lerpf(-4 if kind == "bike" else -24, 90, i / 10.0))
				prof.append([cos(t) * r * 1.22, sin(t) * r * 1.22])
			# borda sobe na testa e desce na nuca
			b.at(Transform3D(Basis(Vector3.RIGHT, -0.05), o))
			b.lathe(Vector3.ZERO, prof, 26, sc)
			b.at(Transform3D.IDENTITY)
			if kind == "bike":
				b.color(c.darkened(0.75), 0.6)
				for k: float in [-0.55, 0.0, 0.55]:
					b.box(o + Vector3(k * r * 0.75, r * (0.98 - absf(k) * 0.42), 0.0), Vector3(r * 0.16, r * 0.1, r * 1.3), Basis(Vector3.FORWARD, k * 0.9))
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
			b.color(c, 0.3)
			var pr: Array = []
			for i in 11:
				var t := deg_to_rad(lerpf(-42, 90, i / 10.0))
				pr.append([cos(t) * r * 1.2, sin(t) * r * 1.2])
			b.lathe(o + Vector3(0, r * 0.02, -r * 0.16), pr, 22, Vector3(0.9, 1.0, 1.02))
			b.tube([o + Vector3(-r * 1.0, -r * 0.55, r * 0.05), o + Vector3(-r * 0.72, -r * 0.92, r * 1.05), o + Vector3(0, -r * 0.98, r * 1.5), o + Vector3(r * 0.72, -r * 0.92, r * 1.05), o + Vector3(r * 1.0, -r * 0.55, r * 0.05)], r * 0.24, 8)
			b.color(c.darkened(0.45), 0.4)
			b.box(o + Vector3(0, r * 0.92, r * 1.05), Vector3(r * 1.35, r * 0.08, r * 1.0), Basis(Vector3.RIGHT, -0.12))
			b.color(Color("#141820"), 0.12)
			b.ball(o + Vector3(0, r * 0.02, r * 0.55), r * 0.86, 14, Vector3(0.95, 0.42, 0.72))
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
		"arqueiro":
			pass
	var n := b.node()
	a.attach(4, n)
	return n


## Colete rígido do taekwondo.
static func vest(a: Athlete, c: Color) -> Node3D:
	var b := Build.new()
	var hip: Vector3 = a.gp[0]
	var ch: Vector3 = a.gp[2]
	var w := absf((a.gp[6] as Vector3).x) * 1.02
	var top := (a.gp[6] as Vector3).y - 0.05
	var o := Vector3(0, hip.y - 0.02 - ch.y, 0.01)
	var h := top - hip.y
	b.color(c, 0.5)
	b.lathe(o, [[w * 0.80, 0.0], [w * 0.95, 0.03], [w * 0.98, h * 0.45], [w * 1.04, h * 0.72], [w * 0.92, h * 0.95], [w * 0.80, h * 1.0]], 22, Vector3(1, 1, 0.80))
	b.color(Color("#f4f4f4"), 0.5)
	b.lathe(o + Vector3(0, h * 0.40, 0), [[w * 0.985, 0.0], [w * 1.0, 0.0], [w * 1.02, h * 0.10], [w * 0.99, h * 0.10]], 22, Vector3(1, 1, 0.81))
	var n := b.node()
	a.attach(2, n)
	return n


## Óculos de natação ou de sol.
static func goggles(a: Athlete, c := Color("#1a2a4a"), big := false) -> void:
	var hd: Vector3 = a.gp[4]
	var top := a.height() - hd.y
	var b := Build.new()
	b.color(c, 0.15)
	var y := top * 0.45
	var z := top * 0.46
	for s: float in [-1.0, 1.0]:
		b.ball(Vector3(s * 0.032, y, z), 0.021 if not big else 0.03, 10, Vector3(1.25, 0.8, 0.6))
	b.color(c.darkened(0.4), 0.5)
	b.tube([Vector3(-0.012, y, z + 0.006), Vector3(0.012, y, z + 0.006)], 0.003, 5)
	for s: float in [-1.0, 1.0]:
		b.tube([Vector3(s * 0.052, y, z - 0.008), Vector3(s * 0.076, y + 0.01, z - 0.07), Vector3(s * 0.06, y + 0.02, -0.05)], 0.0035, 5)
	a.attach(4, b.node())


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
	b.color(Color("#22252d"), 0.4)
	b.cyl(Vector3(-0.9, 0, 0), Vector3(0.9, 0, 0), 0.014, 8)
	b.color(Hud.CORAL, 0.4)
	for s: float in [-1.0, 1.0]:
		b.ball(Vector3(1.06 * s, 0, 0), 0.24, 14, Vector3(1.0, 0.36, 0.07))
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
	"futebol": [0.11, "#f6f6f8", "#1b1f33"], "handebol": [0.092, "#f0c030", "#2457c8"], "basquete": [0.121, "#d9772e", "#2a1a12"], "volei": [0.105, "#ffd23d", "#2457c8"], "praia": [0.105, "#ffd23d", "#f6f6f8"],
	"polo": [0.11, "#ffd23d", "#e8a820"], "tenis": [0.034, "#d8f23a", "#f4f8d0"], "mesa": [0.02, "#ffffff", "#f4f4f4"], "squash": [0.021, "#14161c", "#ffe23d"], "beisebol": [0.037, "#f8f6f0", "#c8202c"],
	"softbol": [0.049, "#dff03a", "#c8202c"], "cricket": [0.036, "#f4f2ee", "#c8202c"], "golfe": [0.0215, "#ffffff", "#e8e8ec"], "hoquei": [0.037, "#ffe23d", "#ffe23d"], "lacrosse": [0.032, "#ffffff", "#e8e8ec"],
}


## Bola oval de rugby ou de futebol americano, com o eixo comprido em Z.
static func oval(flag := false) -> MeshInstance3D:
	var b := Build.new()
	b.color(Color("#8a4a26") if flag else Color("#f4f4f0"), 0.5)
	b.ball(Vector3.ZERO, 0.10, 20, Vector3(0.88, 0.88, 1.45))
	b.color(Color("#f4f4f0") if flag else Color("#1f5fd0"), 0.5)
	if flag:
		for i in 5:
			b.box(Vector3(0, 0.088 - absf(i - 2) * 0.002, (i - 2) * 0.022), Vector3(0.04, 0.006, 0.006))
	for z: float in [-0.075, 0.075]:
		b.ring(Vector3(0, 0, z), 0.0755, 0.006, Vector3.BACK, 22, 6)
	return b.node()


static func ball(kind: String, k := 1.0) -> MeshInstance3D:
	var d: Array = BALLS[kind]
	var R: float = float(d[0]) * k
	var c1 := Color(str(d[1]))
	var c2 := Color(str(d[2]))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ico: Array = []
	var g := (1.0 + sqrt(5.0)) / 2.0
	for s: float in [-1.0, 1.0]:
		for s2: float in [-1.0, 1.0]:
			ico.append(Vector3(0, s, g * s2).normalized())
			ico.append(Vector3(s, g * s2, 0).normalized())
			ico.append(Vector3(g * s2, 0, s).normalized())
	var tint := func(n: Vector3) -> Color:
		match kind:
			"futebol", "handebol":
				for v: Vector3 in ico:
					if n.dot(v) > 0.935:
						return c2
				return c1
			"basquete":
				if absf(n.x) < 0.035 or absf(n.y) < 0.035 or absf(absf(n.z) - 0.55 - 0.25 * n.y * n.y) < 0.04:
					return c2
				return c1
			"volei", "praia":
				return c2 if sin(atan2(n.x, n.z) * 3.0 + n.y * 3.0) > 0.25 else c1
			"beisebol", "softbol", "tenis", "cricket":
				var w := n.y - 0.45 * sin(2.0 * atan2(n.x, n.z)) if kind != "cricket" else n.y
				return c2 if absf(w) < 0.07 else c1
		return c1
	var S := 40 if float(d[0]) > 0.06 else 20
	var T := S / 2
	for i in T:
		for j in S:
			var q: Array = []
			for e: Array in [[0, 0], [1, 0], [1, 1], [0, 1]]:
				var th := PI * (i + int(e[0])) / T
				var ph := TAU * (j + int(e[1])) / S
				q.append(Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph)))
			var c: Color = tint.call((q[0] + q[1] + q[2] + q[3]).normalized())
			for x: int in [0, 1, 2, 0, 2, 3]:
				st.set_color(Color(c.r, c.g, c.b, 0.55))
				st.set_uv(Vector2.ZERO)
				st.set_normal(q[x])
				st.add_vertex(q[x] * R)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Build.material()
	return mi


## Raquete: cabo na origem (palma), cabeça para +Y, face para +Z.
static func racket(kind: String, c: Color) -> Node3D:
	var b := Build.new()
	var len := {"tenis": 0.52, "badminton": 0.52, "squash": 0.5, "mesa": 0.12}[kind] as float
	b.color(Color("#17181d"), 0.7)
	if kind == "mesa":
		b.color(Color("#c89a5c"), 0.7)
		b.box(Vector3(0, 0.0, 0), Vector3(0.028, 0.1, 0.024))
		b.color(Color("#c8202c"), 0.6)
		b.lathe(Vector3(0, 0, 0), [[0.0, 0.0], [0.078, 0.0], [0.078, 0.008], [0.0, 0.008]], 22)
		var n0 := Node3D.new()
		var h := Build.new()
		h.color(Color("#c89a5c"), 0.7)
		h.box(Vector3.ZERO, Vector3(0.028, 0.1, 0.022))
		h.color(Color("#c8202c"), 0.6)
		h.at(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.12, 0)))
		h.lathe(Vector3.ZERO, [[0.0, 0.0], [0.078, 0.0], [0.078, 0.008]], 22)
		h.color(Color("#17181d"), 0.6)
		h.lathe(Vector3.ZERO, [[0.078, -0.006], [0.078, 0.0], [0.0, 0.0], [0.0, -0.006], [0.078, -0.006]], 22)
		n0.add_child(h.node())
		return n0
	var R := {"tenis": Vector2(0.125, 0.165), "badminton": Vector2(0.095, 0.12), "squash": Vector2(0.1, 0.15)}[kind] as Vector2
	b.cyl(Vector3(0, -0.12, 0), Vector3(0, 0.1, 0), 0.016 if kind != "badminton" else 0.012, 8)
	b.color(c, 0.35)
	var ctr := Vector3(0, len, 0)
	if kind == "badminton":
		b.cyl(Vector3(0, 0.1, 0), Vector3(0, len - R.y, 0), 0.0045, 6)
	else:
		for s: float in [-1.0, 1.0]:
			b.tube([Vector3(0.006 * s, 0.1, 0), Vector3(R.x * 0.75 * s, len - R.y * 0.65, 0)], 0.009, 6)
	var pts: Array = []
	for i in 28:
		var t := TAU * i / 28
		pts.append(ctr + Vector3(cos(t) * R.x, sin(t) * R.y, 0))
	b.tube(pts, 0.0095 if kind != "badminton" else 0.006, 6, true)
	b.color(Color("#f2f2e4"), 0.8)
	var k := 9
	for i in range(1, k):
		var u := i / float(k) * 2.0 - 1.0
		var h2 := sqrt(1.0 - u * u)
		b.tube([ctr + Vector3(u * R.x, -h2 * R.y, 0), ctr + Vector3(u * R.x, h2 * R.y, 0)], 0.0013, 3)
		b.tube([ctr + Vector3(-h2 * R.x, u * R.y, 0), ctr + Vector3(h2 * R.x, u * R.y, 0)], 0.0013, 3)
	return b.node()


static func shuttle() -> Node3D:
	var b := Build.new()
	b.color(Color("#f8f8f4"), 0.8)
	b.ball(Vector3.ZERO, 0.014, 10)
	b.lathe(Vector3.ZERO, [[0.012, -0.004], [0.034, -0.075]], 14)
	b.color(Color("#2a9a5a"), 0.7)
	b.ring(Vector3(0, -0.006, 0), 0.014, 0.003, Vector3.UP, 14, 5)
	return b.node()


## Alvo do modo robusto: prende um nó na mão direita (s=1) com giro em graus.
static func to_hand(a: Athlete, s: int, n: Node3D, rot := Vector3.ZERO, off := Vector3.ZERO) -> void:
	a.hold(s, n)
	n.rotation_degrees = rot
	n.position += off
	a.grip[s] = 1.0


# ------------------------------------------------------------------ beisebol, softbol e críquete

## Taco com o cabo na origem e a ponta em +Z (ver Strokes.place). kind: beisebol, softbol, cricket.
static func bat(kind: String, c := Color("#c89a5c")) -> Node3D:
	var b := Build.new()
	var n := Node3D.new()
	var lay := Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO)
	if kind == "cricket":
		b.color(c, 0.5)
		b.cyl(Vector3(0, 0, -0.04), Vector3(0, 0, 0.30), 0.017, 10)
		# lâmina de salgueiro: face plana em +X e lombada atrás
		b.color(Color("#e8d2a0"), 0.55)
		var pf := PackedVector2Array([Vector2(0.016, -0.054), Vector2(0.016, 0.054), Vector2(-0.006, 0.054), Vector2(-0.036, 0.0), Vector2(-0.006, -0.054)])
		b.prism(pf, 0.30, 0.86)
		b.color(c.darkened(0.2), 0.5)
		b.box(Vector3(0.0165, 0, 0.42), Vector3(0.002, 0.07, 0.14))
	else:
		b.at(lay)
		b.color(Color("#17181d"), 0.8)
		b.lathe(Vector3.ZERO, [[0.0, -0.035], [0.025, -0.03], [0.025, -0.018], [0.0135, -0.006], [0.0125, 0.24]], 12)
		b.color(c, 0.35 if kind == "beisebol" else 0.2)
		b.lathe(Vector3.ZERO, [[0.0126, 0.24], [0.0150, 0.36], [0.0245, 0.52], [0.0325, 0.64], [0.0335, 0.79], [0.029, 0.82], [0.0, 0.83]], 14)
		if kind == "softbol":
			b.color(Color.WHITE, 0.3)
			b.lathe(Vector3.ZERO, [[0.0334, 0.62], [0.0342, 0.63], [0.0342, 0.67], [0.0334, 0.68]], 14)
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


## Caneleiras altas: críquete (acolchoadas) e receptor do beisebol.
static func leg_pads(a: Athlete, c := Color("#f2f2ee"), big := true) -> Array:
	var out: Array = []
	for s in 2:
		var kn: Vector3 = a.gp[Bn.CANELA_E if s == 0 else Bn.CANELA_D]
		var an: Vector3 = a.gp[Bn.PE_E if s == 0 else Bn.PE_D]
		var d := an - kn
		var b := Build.new()
		b.color(c, 0.6)
		var w := 0.105 if big else 0.085
		for i in 5:
			var x := (i - 2) * w * 0.40
			var z := 0.062 - absf(i - 2) * 0.012
			b.tube([Vector3(x, 0.16 if big else 0.06, z + 0.022), Vector3(x, 0.02, z + 0.026), d * 0.5 + Vector3(x, 0, z + 0.012), d * 0.94 + Vector3(x * 0.9, 0, z + 0.022)], w * 0.235, 7)
		b.color(c.darkened(0.35), 0.7)
		for h: float in [0.22, 0.6]:
			b.ring(d * h + Vector3(0, 0, 0.0), 0.066, 0.008, Vector3.UP, 16, 5)
		var n := b.node()
		a.attach(Bn.CANELA_E if s == 0 else Bn.CANELA_D, n)
		out.append(n)
	return out


## Máscara, peitoral e caneleiras do receptor. Devolve as peças.
static func catcher(a: Athlete, c: Color) -> Array:
	var out: Array = [helmet(a, "beisebol", c)]
	var hd: Vector3 = a.gp[4]
	var r := (a.height() - hd.y) * 0.48
	var o := Vector3(0, r / 0.48 * 0.62, 0.012)
	var b := Build.new()
	b.color(Color("#22252e"), 0.35)
	for k in 5:
		var y := r * (0.35 - k * 0.32)
		b.tube([o + Vector3(-r * 0.92, y, r * 0.5), o + Vector3(-r * 0.5, y, r * 1.35), o + Vector3(r * 0.5, y, r * 1.35), o + Vector3(r * 0.92, y, r * 0.5)], 0.006, 5)
	b.tube([o + Vector3(0, r * 0.4, r * 1.38), o + Vector3(0, -r * 0.95, r * 1.38)], 0.006, 5)
	var mk := b.node()
	a.attach(4, mk)
	out.append(mk)
	out.append(vest(a, c))
	out.append_array(leg_pads(a, c, false))
	return out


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
