class_name Gear
extends RefCounted
## Equipamentos: bicicletas, barcos, bolas, raquetes, armas, obstáculos.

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


## Capacete preso à cabeça do atleta. kind: bike, aero, boxe, hipismo, beisebol, skate, esgrima, cricket, flag
static func helmet(a: Athlete, kind: String, c := Color.WHITE) -> Node3D:
	var b := Build.new()
	var hd: Vector3 = a.gp[4]
	var top := a.height() - hd.y
	var r := top * 0.48
	var o := Vector3(0, top * 0.62, 0.012)
	if kind != "arqueiro":
		a.tuck_hair()
	match kind:
		"bike", "skate", "hipismo", "beisebol", "cricket":
			b.color(c, 0.35)
			var sc := Vector3(0.86, 0.92, 1.12) if kind != "skate" else Vector3(0.96, 1.02, 1.12)
			var prof: Array = []
			for i in 9:
				var t := deg_to_rad(lerpf(-8 if kind == "bike" else 0, 90, i / 8.0))
				prof.append([cos(t) * r * 1.16, sin(t) * r * 1.16])
			if kind != "bike":                  # aba que desce até a orelha
				prof.push_front([r * 1.12, -r * 0.34])
				prof.push_front([r * 1.04, -r * 0.36])
			b.lathe(o, prof, 22, sc)
			if kind == "bike":
				b.color(c.darkened(0.75), 0.6)
				for k: float in [-0.55, 0.0, 0.55]:
					b.box(o + Vector3(k * r * 0.75, r * (0.98 - absf(k) * 0.42), 0.0), Vector3(r * 0.16, r * 0.1, r * 1.3), Basis(Vector3.FORWARD, k * 0.9))
			if kind in ["hipismo", "beisebol", "cricket"]:
				b.color(c.darkened(0.25), 0.45)
				b.box(o + Vector3(0, -r * 0.18, r * 1.42), Vector3(r * 1.25, r * 0.09, r * 0.62), Basis(Vector3.RIGHT, 0.2))
			if kind == "cricket":
				b.color(Color("#c8ccd4"), 0.3)
				for k in 5:
					var y := -r * (0.45 + k * 0.22)
					b.tube([o + Vector3(-r * 0.95, y, r * 0.55), o + Vector3(-r * 0.5, y, r * 1.4), o + Vector3(r * 0.5, y, r * 1.4), o + Vector3(r * 0.95, y, r * 0.55)], 0.004, 5)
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
static func vest(a: Athlete, c: Color) -> void:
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
	a.attach(2, b.node())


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


## Prancha de surfe: bico em +Z, deque para cima, quilhas embaixo do rabo.
static func surfboard(c: Color, L := 1.86, W := 0.49) -> Node3D:
	var b := Build.new()
	var n := 30
	var m := 6
	var sec := func(i: int) -> Array:
		var u := i / float(n)
		var z := (u - 0.5) * L
		var w := W * 0.5 * pow(maxf(sin(PI * pow(clampf(u * 0.90 + 0.085, 0, 1), 0.86)), 0.0), 0.62)
		if i == n:
			w = 0.004
		var rock := 0.11 * pow(maxf(0.0, u * 2.0 - 1.0), 2.4) + 0.035 * pow(maxf(0.0, 1.0 - u * 2.0), 2.2)
		var th := 0.030 * pow(maxf(0.05, sin(PI * clampf(u * 0.94 + 0.03, 0, 1))), 0.5)
		var top: Array = []
		var bot: Array = []
		for j in m + 1:
			var x := lerpf(-1.0, 1.0, j / float(m))
			var e := sqrt(maxf(0.0, 1.0 - pow(absf(x), 3.2)))
			top.append(Vector3(x * w, rock + th * e, z))
			bot.append(Vector3(x * w, rock - th * 0.8 * e, z))
		return [top, bot]
	for i in n:
		var A: Array = sec.call(i)
		var B: Array = sec.call(i + 1)
		for j in m:
			var u := i / float(n)
			var stripe := absf(j - 2.5) < 1.0
			b.color(c if (u > 0.60 and u < 0.70) or (stripe and u > 0.70) else (Color("#22262e") if u < 0.20 and u > 0.03 else Color("#f6f5ef")), 0.22 if u >= 0.20 else 0.8)
			b.quad(A[0][j], B[0][j], B[0][j + 1], A[0][j + 1])
			b.color(Color("#f2f1ea") if u < 0.5 else c.lerp(Color.WHITE, 0.25), 0.2)
			b.quad(A[1][j], A[1][j + 1], B[1][j + 1], B[1][j])
	b.color(Color("#1c2028"), 0.4)
	for q: Array in [[0.0, -0.80], [0.13, -0.66], [-0.13, -0.66]]:
		var o := Vector3(q[0], 0.0, q[1] * L / 1.86)
		for sx: float in [-1.0, 1.0]:
			b.quad(o + Vector3(sx * 0.004, 0.01, 0.06), o + Vector3(sx * 0.004, 0.01, -0.05), o + Vector3(sx * 0.002, -0.11, -0.09), o + Vector3(sx * 0.002, -0.10, -0.04))
			b.quad(o + Vector3(sx * 0.002, -0.10, -0.04), o + Vector3(sx * 0.002, -0.11, -0.09), o + Vector3(sx * 0.004, 0.01, -0.05), o + Vector3(sx * 0.004, 0.01, 0.06))
	return b.node()


## Vela triangular em pé: testa em z = 0, retranca para -Z. A barriga vem do parâmetro "camber".
static func sail(h: float, foot: float, y0: float, code: String, c: Color, roach := 0.10, clear := 0.0) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nu := 10
	var nv := 18
	for j in nv + 1:
		for i in nu + 1:
			var u := i / float(nu)
			var v := j / float(nv)
			var w := foot * (1.0 - v) + foot * roach * 4.0 * v * (1.0 - v) + 0.10 * v
			st.set_uv(Vector2(u, v))
			st.set_normal(Vector3.RIGHT)
			st.add_vertex(Vector3(0, y0 + v * h - 0.14 * u * (1.0 - v), -u * w))
	for j in nv:
		for i in nu:
			var k := j * (nu + 1) + i
			for q: int in [k, k + 1, k + nu + 2, k, k + nu + 2, k + nu + 1]:
				st.add_index(q)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/sail.gdshader")
	m.set_shader_parameter("col", c)
	m.set_shader_parameter("clear_", clear)
	m.set_shader_parameter("flag", Stage.flag_tex(code))
	mi.material_override = m
	mi.extra_cull_margin = 1.0
	return mi


## Casco de monotipo com popa reta, proa em +Z.
static func dinghy(c: Color, L := 4.2, W := 1.36, H := 0.36) -> Node3D:
	var b := Build.new()
	var n := 24
	var m := 8
	var ring := func(i: int) -> Array:
		var u := i / float(n)
		var w := W * 0.5 * minf(1.0, 0.80 + 0.55 * u) * pow(maxf(0.0, 1.0 - pow(u, 3.4)), 0.72)
		var out: Array = []
		var keel := 0.22 * pow(u, 5.0)
		for j in m + 1:
			var t := PI * j / m
			out.append(Vector3(cos(t) * w, lerpf(H + 0.05 * u, keel, pow(sin(t), 0.62)), (u - 0.5) * L))
		return out
	for i in n:
		var A: Array = ring.call(i)
		var B: Array = ring.call(i + 1)
		b.color(Color("#f4f6f8"), 0.18)
		for j in m:
			if j == 0 or j == m - 1:
				b.color(c, 0.2)
			else:
				b.color(Color("#f4f6f8"), 0.18)
			b.quad(A[j], A[j + 1], B[j + 1], B[j])
		var zc := ((i + 0.5) / n - 0.5) * L
		var pit := zc > -1.45 and zc < 0.32
		var sg := [1.0, -1.0]
		for s: float in sg:
			var a0: Vector3 = A[0] if s > 0 else A[m]
			var b0: Vector3 = B[0] if s > 0 else B[m]
			var ia := Vector3(0.30 * s if pit else 0.0, a0.y + 0.035, a0.z)
			var ib := Vector3(0.30 * s if pit else 0.0, b0.y + 0.035, b0.z)
			b.color(Color("#e9edf0"), 0.35)
			if s > 0:
				b.quad(a0, b0, ib, ia)
			else:
				b.quad(a0, ia, ib, b0)
			if pit:
				var da := Vector3(ia.x * 0.9, 0.13, ia.z)
				var db := Vector3(ib.x * 0.9, 0.13, ib.z)
				if s > 0:
					b.quad(ia, ib, db, da)
				else:
					b.quad(ia, da, db, ib)
				b.color(Color("#d4d9de"), 0.6)
				if s > 0:
					b.quad(da, db, Vector3(0, 0.13, db.z), Vector3(0, 0.13, da.z))
				else:
					b.quad(da, Vector3(0, 0.13, da.z), Vector3(0, 0.13, db.z), db)
	var S: Array = ring.call(0)
	b.color(Color("#e4e8ec"), 0.3)
	for j in m:
		b.tri(S[j], Vector3(0, H, -L * 0.5), S[j + 1])
	b.color(Color("#22262e"), 0.7)
	b.box(Vector3(0, 0.22, -0.55), Vector3(0.06, 0.02, 1.5))
	b.box(Vector3(0, -0.28, 0.30), Vector3(0.035, 0.75, 0.38))
	return b.node()


## Skate com a lixa em y = 0 e o bico em +Z. Rodas ficam em y = -0.115.
static func skateboard(c: Color) -> Node3D:
	var b := Build.new()
	var n := 20
	var pt := func(i: int, s: float, up: float) -> Vector3:
		var u := i / float(n) * 2.0 - 1.0
		var w := 0.103 * pow(maxf(0.0, 1.0 - pow(absf(u), 9.0)), 0.5)
		return Vector3(w * s, 0.055 * pow(maxf(0.0, (absf(u) - 0.62) / 0.38), 1.5) + up + 0.006 * absf(s), u * 0.405)
	for i in n:
		b.color(Color("#1a1b20"), 0.95)
		for s: float in [-1.0, 0.0]:
			b.quad(pt.call(i, s, 0.0), pt.call(i, s + 1.0, 0.0), pt.call(i + 1, s + 1.0, 0.0), pt.call(i + 1, s, 0.0))
			b.color(c if (i / 3) % 2 == 0 else c.lightened(0.5), 0.3)
			b.quad(pt.call(i, s, -0.012), pt.call(i + 1, s, -0.012), pt.call(i + 1, s + 1.0, -0.012), pt.call(i, s + 1.0, -0.012))
			b.color(Color("#1a1b20"), 0.95)
		b.color(Color("#c79a62"), 0.6)
		for s: float in [-1.0, 1.0]:
			b.quad(pt.call(i, s, 0.0), pt.call(i + 1, s, 0.0), pt.call(i + 1, s, -0.012), pt.call(i, s, -0.012))
	for z: float in [-0.215, 0.215]:
		b.color(Color("#b8bcc6"), 0.25)
		b.box(Vector3(0, -0.035, z), Vector3(0.05, 0.045, 0.06))
		b.cyl(Vector3(-0.085, -0.075, z), Vector3(0.085, -0.075, z), 0.012, 8)
		b.box(Vector3(0, -0.062, z), Vector3(0.12, 0.022, 0.026))
		b.color(Color("#f2efe4"), 0.4)
		for s: float in [-1.0, 1.0]:
			b.cyl(Vector3(0.078 * s, -0.088, z), Vector3(0.112 * s, -0.088, z), 0.027, 12)
	return b.node()


## Taco com o cabo na origem e a ponta em +Y. Críquete tem a lâmina virada para +X.
static func bat(kind: String, c: Color) -> Node3D:
	var b := Build.new()
	if kind == "cricket":
		b.color(c, 0.8)
		b.cyl(Vector3(0, -0.06, 0), Vector3(0, 0.27, 0), 0.017, 10)
		b.color(Color("#e2c690"), 0.5)
		var pr := PackedVector2Array([Vector2(0.014, 0.25), Vector2(0.016, 0.82), Vector2(-0.012, 0.83), Vector2(-0.046, 0.70), Vector2(-0.034, 0.36), Vector2(-0.012, 0.25)])
		b.prism(pr, -0.054, 0.054)
		b.color(c, 0.5)
		b.box(Vector3(0.0165, 0.45, 0), Vector3(0.002, 0.16, 0.08))
		return b.node()
	var wood := Color("#c89a5a") if kind == "beisebol" else Color("#d8dce4")
	b.color(Color("#1c1e26"), 0.8)
	b.lathe(Vector3.ZERO, [[0.0, -0.075], [0.026, -0.073], [0.026, -0.058], [0.0135, -0.05], [0.0135, 0.20]], 14)
	b.color(wood, 0.35)
	b.lathe(Vector3.ZERO, [[0.0135, 0.20], [0.016, 0.33], [0.025, 0.47], [0.033, 0.60], [0.034, 0.74], [0.028, 0.775], [0.0, 0.785]], 14)
	b.color(c, 0.35)
	b.lathe(Vector3.ZERO, [[0.0205, 0.40], [0.0255, 0.46]], 14)
	return b.node()


## Luva de couro para a mão esquerda.
static func mitt(a: Athlete, c := Color("#8a4f26"), k := 1.0) -> Node3D:
	var b := Build.new()
	b.color(c, 0.7)
	b.ball(Vector3(0, 0.02, 0.02), 0.115 * k, 14, Vector3(1.0, 1.15, 0.42))
	b.color(c.darkened(0.35), 0.8)
	b.ball(Vector3(0, 0.02, 0.05), 0.075 * k, 12, Vector3(1.0, 1.1, 0.30))
	b.color(c.lightened(0.12), 0.7)
	for i in 4:
		var x := (i - 1.5) * 0.045 * k
		b.tube([Vector3(x, 0.08 * k, 0.015), Vector3(x * 1.15, 0.155 * k, 0.035), Vector3(x * 1.1, 0.185 * k, 0.065)], 0.021 * k, 7)
	var n := b.node()
	a.hold(0, n)
	return n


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
