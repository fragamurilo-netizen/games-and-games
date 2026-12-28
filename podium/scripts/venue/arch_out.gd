class_name ArchOut
extends RefCounted
## Arquitetura dos estádios e do entorno ao ar livre: segundo anel com camarotes, cobertura em balanço com mastros e
## tirantes, fachada, torres de iluminação, telões, pira, estacionamento, ruas e postes. Usado por Stage.bowl,
## Stage.stand e pelos locais de Venues.

const CONC := Color(0.60, 0.61, 0.64)
const STEEL := Color(0.86, 0.88, 0.91)


## Divide os trechos [pos, normal] em vãos de até `bay` metros medidos a `off` metros da frente.
## Devolve nós [pos, normal sem normalizar, primeiro do trecho?]; o último nó fecha a fila.
static func bays(nodes: Array, closed: bool, bay: float, off: float, skip: Array) -> Array:
	var out: Array = []
	var n := nodes.size()
	var last := n if closed else n - 1
	for i in last:
		var a: Array = nodes[i]
		var c: Array = nodes[(i + 1) % n]
		if i in skip:
			if not out.is_empty() and out[-1] != null:
				out.append(null)
			continue
		var pa: Vector3 = a[0]
		var pc: Vector3 = c[0]
		var na: Vector3 = a[1]
		var nc: Vector3 = c[1]
		var L := (pa + na * off).distance_to(pc + nc * off)
		if L < 0.05:
			continue
		var k := maxi(1, int(round(L / bay)))
		for j in k:
			out.append([pa.lerp(pc, j / float(k)), na.lerp(nc, j / float(k))])
		var nxt := (i + 1) % n
		if i == last - 1 or (nxt in skip):
			out.append([pc, nc])
			if closed and i == last - 1 and not (0 in skip) and out[0] != null:
				pass
	return out


## Torre de iluminação treliçada: quatro pernas que afinam, travamentos, escada, plataforma e um painel inclinado
## de refletores virado para `aim`.
static func light_tower(b: Build, p: Vector3, h: float, aim: Vector3, cols := 7, rows := 5) -> void:
	var d := aim - p
	d.y = 0.0
	d = d.normalized()
	var s := Vector3(-d.z, 0, d.x)
	var w0 := h * 0.075
	var w1 := h * 0.026
	b.color(Color(0.80, 0.82, 0.86), 0.4)
	var lv := maxi(5, int(h / 4.5))
	var prev: Array = []
	for i in lv + 1:
		var u := i / float(lv)
		var w := lerpf(w0, w1, u)
		var y := h * u
		var q := [p + (d + s) * w + Vector3.UP * y, p + (d - s) * w + Vector3.UP * y, p + (-d - s) * w + Vector3.UP * y, p + (-d + s) * w + Vector3.UP * y]
		if i > 0:
			for k in 4:
				Arch.bar(b, prev[k], q[k], 0.11)
				Arch.bar(b, prev[k], q[(k + 1) % 4], 0.05)
				Arch.bar(b, q[k], q[(k + 1) % 4], 0.05)
		prev = q
	b.color(Color(0.45, 0.47, 0.52), 0.8)
	b.box(p + Vector3.UP * 0.4, Vector3(w0 * 2.6, 0.8, w0 * 2.6), Basis(Vector3.UP, atan2(d.x, d.z)))
	# escada com guarda-corpo e plataforma no alto
	b.color(Color(0.72, 0.74, 0.78), 0.4)
	for e: float in [-0.25, 0.25]:
		Arch.bar(b, p - d * (w0 + 0.1) + s * e + Vector3.UP * 0.8, p - d * (w1 + 0.1) + s * e + Vector3.UP * h, 0.025)
	var bs := Basis(Vector3.UP, atan2(d.x, d.z))
	b.color(Color("#3a4058"), 0.6)
	b.box(p + Vector3.UP * (h + 0.05), Vector3(w1 * 2 + 2.4, 0.1, w1 * 2 + 2.0), bs)
	b.color(Color(0.80, 0.82, 0.86), 0.4)
	var pw := w1 + 1.2
	for hh: float in [0.55, 1.05]:
		b.tube([p + (d + s) * pw + Vector3.UP * (h + hh), p + (-d + s) * pw + Vector3.UP * (h + hh), p + (-d - s) * pw + Vector3.UP * (h + hh), p + (d - s) * pw + Vector3.UP * (h + hh)], 0.025, 4)
	# painel de refletores: quadro, travessas e lâmpadas com aba
	var tilt := Basis(s, 0.30)
	var up := tilt * Vector3.UP
	var fw := tilt * d
	var cw := cols * 0.95
	var ch := rows * 0.95
	var c := p + Vector3.UP * (h + 1.2 + ch * 0.5) + d * 0.6
	b.color(Color("#2a3048"), 0.5)
	for e: float in [-1.0, 1.0]:
		Arch.bar(b, c + s * e * cw * 0.5 - up * ch * 0.5, c + s * e * cw * 0.5 + up * ch * 0.5, 0.07)
		Arch.bar(b, c + s * e * cw * 0.3 - up * ch * 0.5 - fw * 0.1, p + s * e * w1 + Vector3.UP * h, 0.06)
	for r in rows + 1:
		Arch.bar(b, c - s * cw * 0.5 + up * (r - rows * 0.5) * 0.95, c + s * cw * 0.5 + up * (r - rows * 0.5) * 0.95, 0.05)
	for r in rows:
		for k in cols:
			var lp := c + s * (k - (cols - 1) * 0.5) * 0.95 + up * (r - (rows - 1) * 0.5) * 0.95 + fw * 0.12
			b.color(Color("#1a1e2c"), 0.5)
			b.tube([lp - fw * 0.22, lp + fw * 0.1], [0.2, 0.36], 8)
			b.color(Color(1, 0.98, 0.93), 0.3)
			b.glow = 1.5
			b.tube([lp + fw * 0.09, lp + fw * 0.1], [0.32, 0.32], 8)
			b.glow = 0.0


## Telão: moldura, estrutura atrás e tela acesa com o nome dos jogos. t: base com z para onde a tela olha.
static func big_screen(parent: Node3D, b: Build, t: Transform3D, w: float, h: float) -> void:
	b.at(t)
	b.color(Color("#141a30"), 0.5)
	b.box(Vector3(0, 0, -0.5), Vector3(w + 1.0, h + 1.0, 1.0))
	b.color(Color("#0b1437"), 0.2)
	b.glow = 0.55
	b.box(Vector3(0, 0, 0.02), Vector3(w, h, 0.04))
	b.glow = 1.4
	b.color(Stage.CORAL, 0.3)
	b.box(Vector3(0, h * 0.5 - 0.3, 0.05), Vector3(w, 0.5, 0.02))
	b.color(Stage.TEAL, 0.3)
	b.box(Vector3(-w * 0.25, -h * 0.5 + 0.2, 0.05), Vector3(w * 0.5, 0.3, 0.02))
	b.color(Stage.GOLD, 0.3)
	b.box(Vector3(w * 0.25, -h * 0.5 + 0.2, 0.05), Vector3(w * 0.5, 0.3, 0.02))
	b.glow = 0.0
	# módulos da tela e estrutura de trás
	b.color(Color("#1c2440"), 0.3)
	var nx := maxi(2, int(w / 3.0))
	for i in range(1, nx):
		b.box(Vector3(-w * 0.5 + w * i / nx, 0, 0.045), Vector3(0.03, h, 0.01))
	b.color(Color(0.62, 0.65, 0.71), 0.45)
	for i in nx + 1:
		var x := -w * 0.5 + w * i / nx
		Arch.bar(b, Vector3(x, -h * 0.5, -1.0), Vector3(x, h * 0.5, -1.0), 0.08)
		Arch.bar(b, Vector3(x, -h * 0.5, -1.0), Vector3(x, h * 0.5, -2.2), 0.06)
	b.at(Transform3D.IDENTITY)
	var yaw := rad_to_deg(t.basis.get_euler().y)
	Stage.label(parent, "MUNDIAIS 2028", t * Vector3(0, h * 0.12, 0.08), h * 0.36, Color.WHITE, Vector3(0, yaw, 0))
	Stage.label(parent, "LOS ANGELES", t * Vector3(0, -h * 0.24, 0.08), h * 0.22, Stage.GOLD, Vector3(0, yaw, 0))


## Pira cerimonial fictícia: torre esguia, taça em pétalas e chama acesa.
static func cauldron(b: Build, p: Vector3, h: float) -> void:
	b.color(Color(0.86, 0.87, 0.90), 0.35)
	b.lathe(p, [[2.2, 0.0], [2.0, 0.6], [1.1, 1.2], [0.75, h * 0.5], [0.55, h - 3.0], [0.9, h - 1.6], [0.0, h - 1.6]], 16)
	b.color(Color("#c9a24a"), 0.25)
	for k in 4:
		b.ring(p + Vector3.UP * (h * (0.2 + 0.18 * k)), lerpf(1.0, 0.62, k / 3.0) + 0.06, 0.07, Vector3.UP, 16, 5)
	# taça: doze pétalas abertas
	for i in 12:
		var a := TAU * i / 12.0
		var d := Vector3(cos(a), 0, sin(a))
		var s := Vector3(-d.z, 0, d.x)
		var base := p + Vector3.UP * (h - 1.7)
		var m := base + d * 2.0 + Vector3.UP * 1.3
		var tip := base + d * 3.1 + Vector3.UP * 3.0
		b.color(Color("#d8b25a") if i % 2 == 0 else Color("#c79a3c"), 0.22)
		b.quad(base + d * 0.5 - s * 0.2, base + d * 0.5 + s * 0.2, m + s * 0.62, m - s * 0.62)
		b.tri(m - s * 0.62, m + s * 0.62, tip)
	b.color(Color("#2a2a2e"), 0.6)
	b.lathe(p + Vector3.UP * (h - 1.0), [[0.5, 0.0], [1.9, 1.0], [0.0, 1.0]], 14)
	# chama em camadas
	b.glow = 4.0
	for f: Array in [[Color(1.0, 0.36, 0.08), 1.45, 4.6, 0.0], [Color(1.0, 0.62, 0.12), 1.0, 3.6, 0.25], [Color(1.0, 0.88, 0.45), 0.55, 2.4, -0.2]]:
		b.color(f[0], 0.4)
		var r := float(f[1])
		var hh := float(f[2])
		b.lathe(p + Vector3(float(f[3]) * 0.4, h, float(f[3]) * 0.3), [[r * 0.5, 0.0], [r, hh * 0.18], [r * 0.82, hh * 0.42], [r * 0.4, hh * 0.72], [0.0, hh]], 10)
	b.glow = 0.0


## Segundo anel, camarotes, fachada e cobertura em balanço atrás de uma fila de trechos de arquibancada.
## nodes: [frente, normal] de cada nó dos trechos já construídos (anel de baixo). Devolve os lugares novos.
## o: base, depth, rise, ay (altura do pé), rows, anel2 (fileiras de cima), roof, skip (trechos sem anel de cima e
## sem cobertura), seat, seat2, luz (refletores na borda), faixa (frente de LED).
static func grand(parent: Node3D, bd: Build, gl: Build, nodes: Array, closed: bool, o: Dictionary) -> Array:
	var seats: Array = []
	var q := Stage.quality
	var rows := int(o["rows"])
	var depth := float(o.get("depth", 0.82))
	var rise := float(o.get("rise", 0.42))
	var ay := float(o.get("ay", 0.0))
	var R2 := int(o.get("anel2", 0))
	var roof := bool(o.get("roof", true))
	var skip: Array = o.get("skip", [])
	var d1 := rows * depth
	var y1 := ay + float(o.get("base", 1.1)) - 0.35 + rows * rise
	var dS := d1 + 1.8
	var dU := d1 + 0.6
	var y2 := y1 + 3.4
	var off3 := (dU + R2 * 0.8) if R2 > 0 else d1
	var y3 := (y2 + R2 * 0.54) if R2 > 0 else y1
	var offW := off3 + (2.4 if R2 > 0 else 1.5)
	var n := nodes.size()
	var last := n if closed else n - 1
	var up := Vector3.UP
	# ---- anel de cima
	var leds: Array = []
	if R2 > 0:
		var uo := {"base": 0.9, "seat": o.get("seat2", Stage.CORAL), "seat2": o.get("seat", Stage.VIOLET), "wall": o.get("wall", Stage.NAVY), "depth": 0.8, "rise": 0.54, "piso": y2 - 1.2, "piso_fundo": y2 - 1.2, "faixas": false}
		for i in last:
			if i in skip:
				continue
			var a: Array = nodes[i]
			var c: Array = nodes[(i + 1) % n]
			var pa: Vector3 = (a[0] as Vector3) + (a[1] as Vector3) * dU
			var pc: Vector3 = (c[0] as Vector3) + (c[1] as Vector3) * dU
			pa.y = y2 - 0.55
			pc.y = y2 - 0.55
			if pa.distance_to(pc) < 0.05:
				continue
			seats.append_array(Stage._stand_part(bd, pc, pa, c[1], a[1], R2, uo))
			leds.append([pa + up * (-0.5) - (a[1] as Vector3) * 0.05, pc + up * (-0.5) - (c[1] as Vector3) * 0.05])
			var prev_skip := (not closed and i == 0) or (((i - 1 + n) % n) in skip)
			var next_skip := (not closed and i == last - 1) or (((i + 1) % n) in skip)
			if prev_skip:
				Arch.end_wall(bd, pa, a[1], R2, 0.8, 0.54, y2, y2 - 1.2, o.get("wall", Stage.NAVY))
			if next_skip:
				Arch.end_wall(bd, pc, c[1], R2, 0.8, 0.54, y2, y2 - 1.2, o.get("wall", Stage.NAVY))
		if q >= 1 and bool(o.get("faixa", true)):
			Arch.ribbon(parent, leds, 0.8, 2)
	# ---- vãos: camarotes, corredores, fachada, mastros e cobertura
	var bl := bays(nodes, closed, float(o.get("vao", 7.5)), offW, skip)
	var dI := maxf(d1 * 0.32, 3.0)                 # borda de dentro da cobertura
	var yr := y3 + (5.6 if R2 > 0 else 6.2)        # cobertura no fundo
	var yt := yr + (offW - dI) * 0.13             # e na ponta
	var ym := yr + (offW - dI) * 0.42             # topo do mastro
	var lamps: Array = []
	var nb := bl.size()
	for i in nb:
		if bl[i] == null:
			continue
		var a: Array = bl[i]
		var pa: Vector3 = a[0]
		var na: Vector3 = a[1]
		var nn := na.normalized()
		pa.y = 0.0
		var has_next := i + 1 < nb and bl[i + 1] != null
		var first := i == 0 or bl[i - 1] == null
		if closed and i == nb - 1 and not has_next and bl[0] != null and (bl[0][0] as Vector3).distance_to(pa) < 0.2:
			continue
		# pilar da fachada e mastro
		var wp := pa + na * offW
		bd.color(CONC, 0.85)
		var ft := Arch.fr(wp, nn)
		bd.at(ft)
		bd.box(Vector3(0, (y3 + 1.2) * 0.5, 0), Vector3(0.7, y3 + 1.2, 1.1))
		bd.box(Vector3(0, y1 - 0.25, 0.9), Vector3(0.5, 0.5, 1.4))
		bd.at(Transform3D.IDENTITY)
		if roof:
			var tip := pa + na * dI + up * yt
			var back := wp + nn * 1.2 + up * yr
			var mast := wp + up * ym
			bd.color(STEEL, 0.4)
			bd.tube([wp + up * (y3 + 1.0), wp + up * (yr + 1.0), mast], [0.34, 0.30, 0.16], 8)
			bd.ball(mast, 0.26, 6)
			# treliça radial que afina até a ponta
			var m := maxi(4, int((offW - dI) / 3.2))
			var pt := back
			var pb := back + Vector3.DOWN * 2.0
			for k in range(1, m + 1):
				var u := k / float(m)
				var t2 := back.lerp(tip, u)
				var b2 := t2 + Vector3.DOWN * lerpf(2.0, 0.35, u)
				Arch.bar(bd, pt, t2, 0.11)
				Arch.bar(bd, pb, b2, 0.09)
				Arch.bar(bd, pb, t2, 0.05)
				Arch.bar(bd, t2, b2, 0.045)
				pt = t2
				pb = b2
			# tirantes do mastro à ponta e ao meio, e estai para trás até o bloco de ancoragem
			Arch.bar(bd, mast, back.lerp(tip, 0.94), 0.045)
			Arch.bar(bd, mast, back.lerp(tip, 0.55), 0.04)
			var anchor := wp + nn * (5.5 + (ym - y3) * 0.22)
			Arch.bar(bd, mast, anchor + up * 0.8, 0.05)
			bd.color(CONC, 0.9)
			bd.box(anchor + up * 0.45, Vector3(1.4, 0.9, 1.4), Basis(Vector3.UP, atan2(nn.x, nn.z)))
			if first or not has_next:
				# fechamento da ponta da cobertura
				bd.color(STEEL, 0.4)
				Arch.bar(bd, back + Vector3.DOWN * 2.0, wp + up * (y3 + 1.0), 0.07)
		if not has_next:
			continue
		var c: Array = bl[i + 1]
		var pc: Vector3 = c[0]
		var nc: Vector3 = c[1]
		pc.y = 0.0
		var wq := pc + nc * offW
		var nm := (na + nc).normalized()
		var bw := wp.distance_to(wq)
		if R2 > 0:
			Arch._suite(bd, gl, pa + na * dS, pc + nc * dS, nn, nc.normalized(), y1, 3.3, i % 9 == 4, i)
			bd.color(Color(0.50, 0.51, 0.55), 0.9)
			bd.quad(pa + na * d1 + up * y1, pa + na * dS + up * y1, pc + nc * dS + up * y1, pc + nc * d1 + up * y1)
			bd.color(Color("#2b3044"), 0.8)
			bd.quad(pa + na * dU + up * (y2 - 1.2), pa + na * dS + up * (y2 - 0.1), pc + nc * dS + up * (y2 - 0.1), pc + nc * dU + up * (y2 - 1.2))
			bd.color(Color(0.48, 0.49, 0.53), 0.9)
			bd.quad(pa + na * off3 + up * y3, wp + up * y3, wq + up * y3, pc + nc * off3 + up * y3)
		# fachada: embasamento com portões, faixa de vidro do corredor, brises e viga de coroamento
		_facade(bd, gl, wp, wq, nm, y1, y3, i, R2 > 0)
		if roof:
			var tip_a := pa + na * dI + up * yt
			var tip_c := pc + nc * dI + up * yt
			var back_a := wp + nn * 1.2 + up * yr
			var back_c := wq + nc.normalized() * 1.2 + up * yr
			# lona clara em painéis, com a faixa da ponta translúcida
			var cut_a := back_a.lerp(tip_a, 0.72)
			var cut_c := back_c.lerp(tip_c, 0.72)
			var sag := Vector3.DOWN * 0.0
			bd.color(Color(0.93, 0.94, 0.96) if i % 2 == 0 else Color(0.88, 0.89, 0.92), 0.6)
			bd.quad(back_a, back_c, cut_c + sag, cut_a + sag)
			gl.quad(cut_a, cut_c, tip_c, tip_a)
			bd.color(Color(0.70, 0.72, 0.77), 0.6)
			bd.quad(back_a, back_a + Vector3.DOWN * 1.2, back_c + Vector3.DOWN * 1.2, back_c)
			# terças, viga de borda colorida e passarela de manutenção
			bd.color(STEEL, 0.4)
			for u: float in [0.25, 0.5, 0.72]:
				Arch.bar(bd, back_a.lerp(tip_a, u) + Vector3.DOWN * 0.15, back_c.lerp(tip_c, u) + Vector3.DOWN * 0.15, 0.06)
			bd.color(Stage._mute([Stage.CORAL, Stage.GOLD, Stage.TEAL, Stage.VIOLET][(i / 3) % 4]), 0.55)
			bd.tube([tip_a, tip_c], 0.26, 6)
			bd.color(Color("#3a4058"), 0.6)
			var ca := back_a.lerp(tip_a, 0.9) + Vector3.DOWN * 1.0
			var cc := back_c.lerp(tip_c, 0.9) + Vector3.DOWN * 1.0
			bd.quad(ca - nn * 0.4, ca + nn * 0.4, cc + nc.normalized() * 0.4, cc - nc.normalized() * 0.4)
			Arch.bar(bd, ca - nn * 0.4 + up * 0.9, cc - nc.normalized() * 0.4 + up * 0.9, 0.02)
			# refletores na borda, virados para o campo
			if bool(o.get("luz", true)):
				var nl := maxi(1, int(tip_a.distance_to(tip_c) / (2.2 if q >= 2 else 4.0)))
				for k in nl:
					var lp := tip_a.lerp(tip_c, (k + 0.5) / nl) + Vector3.DOWN * 0.35
					var aim := lp - nm * 30.0
					aim.y = 0.0
					Arch.spot(bd, lp, aim, 1.5)
	return Arch.thin(seats)


## Fachada de um vão entre dois pilares (wp, wq), vista de fora: n aponta para fora.
static func _facade(b: Build, gl: Build, wp: Vector3, wq: Vector3, n: Vector3, y1: float, y3: float, idx: int, tall: bool) -> void:
	var up := Vector3.UP
	var w := wp.distance_to(wq)
	var t := Arch.fr(wp.lerp(wq, 0.5), -n)        # z para fora
	b.at(t)
	var top := y3 + 1.2
	# parede de fundo e embasamento
	b.color(Color(0.72, 0.73, 0.76), 0.85)
	b.box(Vector3(0, top * 0.5, -0.2), Vector3(w, top, 0.25))
	b.color(Color(0.40, 0.42, 0.47), 0.85)
	b.box(Vector3(0, 0.45, 0.0), Vector3(w, 0.9, 0.3))
	var g0 := minf(y1 - 0.6, 4.2)
	if idx % 2 == 0:
		# portão: vão escuro, moldura, catracas e marquise
		b.color(Color(0.05, 0.055, 0.07), 1.0)
		b.box(Vector3(0, 1.45, 0.02), Vector3(w * 0.62, 2.9, 0.1))
		b.color(Stage._mute([Stage.CORAL, Stage.TEAL, Stage.GOLD, Stage.VIOLET][(idx / 2) % 4]), 0.6)
		b.box(Vector3(0, 3.15, 0.9), Vector3(w * 0.7, 0.18, 2.0))
		b.box(Vector3(0, 3.45, 0.1), Vector3(w * 0.7, 0.5, 0.2))
		b.color(Color(0.80, 0.82, 0.86), 0.3)
		for e: float in [-0.3, 0.3]:
			b.cyl(Vector3(e * w, 0, 1.75), Vector3(e * w, 3.1, 1.75), 0.06, 6)
		var nt := maxi(2, int(w * 0.6 / 0.9))
		for k in nt:
			var x := -w * 0.28 + w * 0.56 * k / maxf(nt - 1, 1.0)
			b.box(Vector3(x, 0.5, 0.5), Vector3(0.16, 1.0, 0.9))
			b.cyl(Vector3(x + 0.08, 0.85, 0.5), Vector3(x + 0.5, 0.85, 0.5), 0.02, 4)
	else:
		# painel cego com frisos e janela de bilheteria
		b.color(Color(0.62, 0.63, 0.67), 0.85)
		for k in 3:
			b.box(Vector3(0, 1.3 + k * 0.9, 0.0), Vector3(w - 0.9, 0.08, 0.12))
		b.color(Color("#20283c"), 0.2)
		b.box(Vector3(0, 1.6, -0.04), Vector3(w * 0.3, 0.9, 0.06))
	# laje do corredor e guarda-corpo de vidro
	b.color(Color(0.56, 0.57, 0.60), 0.85)
	b.box(Vector3(0, g0 + 0.2, 0.25), Vector3(w, 0.4, 1.0))
	if tall:
		gl.at(t)
		gl.quad(Vector3(-w * 0.5 + 0.4, g0 + 0.4, 0.7), Vector3(-w * 0.5 + 0.4, g0 + 1.5, 0.7), Vector3(w * 0.5 - 0.4, g0 + 1.5, 0.7), Vector3(w * 0.5 - 0.4, g0 + 0.4, 0.7))
		# faixa envidraçada dos camarotes e do corredor
		gl.quad(Vector3(-w * 0.5 + 0.4, y1 + 0.6, -0.05), Vector3(-w * 0.5 + 0.4, y1 + 3.0, -0.05), Vector3(w * 0.5 - 0.4, y1 + 3.0, -0.05), Vector3(w * 0.5 - 0.4, y1 + 0.6, -0.05))
		gl.at(Transform3D.IDENTITY)
		b.color(Color("#1a2236"), 0.3)
		b.box(Vector3(0, y1 + 1.8, -0.1), Vector3(w - 0.8, 2.4, 0.06))
		b.color(Color(0.80, 0.82, 0.86), 0.35)
		for k in range(1, 4):
			b.box(Vector3(-w * 0.5 + 0.4 + (w - 0.8) * k / 4.0, y1 + 1.8, -0.02), Vector3(0.07, 2.4, 0.1))
		b.box(Vector3(0, y1 + 0.55, 0.0), Vector3(w - 0.7, 0.14, 0.2))
		b.box(Vector3(0, y1 + 3.05, 0.0), Vector3(w - 0.7, 0.14, 0.2))
	# brises verticais no trecho de cima
	var f0 := (y1 + 3.5) if tall else (g0 + 1.0)
	if top - f0 > 1.5:
		b.color(Color(0.88, 0.89, 0.91), 0.5)
		var nf := maxi(3, int(w / 1.05))
		for k in nf:
			var x := -w * 0.5 + 0.5 + (w - 1.0) * (k + 0.5) / nf
			b.box(Vector3(x, (f0 + top) * 0.5, 0.25), Vector3(0.09, top - f0 - 0.3, 0.6), Basis(Vector3.UP, 0.5))
		b.color(Color(0.34, 0.37, 0.45), 0.8)
		b.box(Vector3(0, (f0 + top) * 0.5, -0.05), Vector3(w - 0.7, top - f0 - 0.4, 0.05))
	# viga de coroamento
	b.color(Color(0.80, 0.81, 0.84), 0.7)
	b.box(Vector3(0, top + 0.2, 0.1), Vector3(w, 0.55, 0.7))
	b.at(Transform3D.IDENTITY)


## Anel de estádio: anel de baixo (como sempre), mais segundo anel, camarotes, fachada, cobertura com mastros e
## tirantes, telões nas cabeceiras, faixa de LED na mureta das curvas, túnel central e, se pedido, peristilo com pira.
static func bowl(parent: Node3D, L: float, R: float, rows: int, o: Dictionary) -> void:
	Lights.mark_out(parent, [Vector3(-L - R, 0, -R), Vector3(L + R, 0, R)])
	var q := Stage.quality
	var segs := int(o.get("segs", 18 if q >= 2 else 12))
	var pts: Array = []
	for i in segs + 1:
		var t := -PI / 2 + PI * i / segs
		pts.append([Vector3(L + cos(t) * R, 0, sin(t) * R), Vector3(cos(t), 0, sin(t))])
	for i in segs + 1:
		var t := PI / 2 + PI * i / segs
		pts.append([Vector3(-L + cos(t) * R, 0, sin(t) * R), Vector3(cos(t), 0, sin(t))])
	var n := pts.size()
	var bd := Build.new()
	var gl := Build.new()
	var seats: Array = []
	var skip: Array = (o.get("skip", []) as Array).duplicate()
	var roof := bool(o.get("roof", true))
	var R2 := int(o.get("anel2", int(rows * 0.5) if roof else 0))
	var pira := bool(o.get("pira", false))
	var base := float(o.get("base", 1.1))
	var depth := float(o.get("depth", 0.82))
	var rise := float(o.get("rise", 0.42))
	# trecho do túnel: meio da reta de trás (z negativo)
	var tunnel := -1
	var leds: Array = []
	for i in n:
		var p: Array = pts[i]
		var qn: Array = pts[(i + 1) % n]
		var len := (p[0] as Vector3).distance_to(qn[0])
		if len < 0.01:
			skip.append(i)
			continue
		if i in skip:
			continue
		var so := o.duplicate()
		if len > 30.0 and (p[0] as Vector3).z < 0.0 and tunnel < 0 and bool(o.get("tunel", base < 2.5)):
			tunnel = i
			so["tunel"] = [0.5, 2.3]
			Arch._portal(parent, bd, ((p[0] as Vector3) + (qn[0] as Vector3)) * 0.5, p[1], 0.0, rise, depth, o.get("seat", Stage.VIOLET))
		seats.append_array(Stage._stand_part(bd, qn[0], p[0], qn[1], p[1], rows, so))
		if len > 30.0:
			Arch.aisles(parent, bd, qn[0], p[0], p[1], rows, so)
		if len < 30.0:
			leds.append([(p[0] as Vector3) - (p[1] as Vector3) * 0.06 + Vector3.UP * 0.02, (qn[0] as Vector3) - (qn[1] as Vector3) * 0.06 + Vector3.UP * 0.02])
	if bool(o.get("placas", base < 2.5)) and q >= 1:
		Arch.ribbon(parent, leds, minf(base - 0.1, 1.1), 1)
	# peristilo com a pira: três trechos na cabeceira de x negativo ficam sem anel de cima e sem cobertura
	var gap: Array = skip.duplicate()
	if pira:
		var mid := segs + 1 + segs / 2
		var half := 1 if segs < 16 else 2
		for k in range(mid - half, mid + half):
			gap.append(k)
	var go := {"rows": rows, "base": base, "depth": depth, "rise": rise, "anel2": R2, "roof": roof, "skip": gap, "seat": o.get("seat", Stage.VIOLET), "seat2": o.get("seat2", Stage.CORAL), "wall": o.get("wall", Stage.NAVY), "luz": roof, "vao": float(o.get("vao", 9.0))}
	if R2 > 0 or roof:
		seats.append_array(grand(parent, bd, gl, pts, true, go))
	var d1 := rows * depth
	var y1 := base - 0.35 + rows * rise
	var y3 := (y1 + 3.4 + R2 * 0.54) if R2 > 0 else y1
	var off3 := (d1 + 0.6 + R2 * 0.8) if R2 > 0 else d1
	if pira:
		_peristyle(parent, bd, Vector3(-L - R - d1 - 1.0, 0, 0), y1, R * 0.36)
	# telões pendurados na borda da cobertura, nas duas cabeceiras (na da pira, em cima do peristilo fica a taça)
	if bool(o.get("teloes", roof)):
		for e: float in ([1.0] if pira else [1.0, -1.0]):
			var dI := maxf(d1 * 0.32, 3.0)
			var yr := y3 + (5.6 if R2 > 0 else 6.2) + (off3 + 2.4 - dI) * 0.13
			var t := Transform3D(Basis(Vector3.UP, -e * PI * 0.5), Vector3(e * (L + R + dI + 0.8), yr - 4.6, 0))
			big_screen(parent, bd, t, 22.0, 7.5)
	parent.add_child(bd.node(null, true))
	parent.add_child(gl.node(Arch.glass(), false))
	Stage.crowd(parent, seats, float(o.get("fill", 0.88)), 3)


## Peristilo: fileira de arcos altos na cabeceira, com a pira no arco central e mastros de bandeira em cima.
static func _peristyle(parent: Node3D, b: Build, p: Vector3, y1: float, half: float) -> void:
	var h := y1 + 9.0
	var n := 7
	var w := half * 2.0 / n
	b.at(Transform3D(Basis(Vector3.UP, PI * 0.5), p))
	for i in n + 1:
		var x := -half + i * w
		b.color(Color(0.86, 0.84, 0.78), 0.85)
		b.box(Vector3(x, h * 0.5, 0), Vector3(1.5, h, 2.4))
		b.color(Color(0.74, 0.72, 0.66), 0.85)
		b.box(Vector3(x, 0.6, 0), Vector3(1.9, 1.2, 2.8))
		b.box(Vector3(x, h - 3.2, 0), Vector3(1.8, 0.4, 2.7))
	for i in n:
		var cx := -half + (i + 0.5) * w
		var rr := (w - 1.5) * 0.5
		var big := i == n / 2
		# arco: aduelas em volta do vão
		b.color(Color(0.86, 0.84, 0.78), 0.85)
		for k in 10:
			var a0 := PI * k / 10.0
			var a1 := PI * (k + 1) / 10.0
			var p0 := Vector3(cx + cos(a0) * rr, h - 3.0 + sin(a0) * rr, 0)
			var p1 := Vector3(cx + cos(a1) * rr, h - 3.0 + sin(a1) * rr, 0)
			var o0 := Vector3(p0.x, h + (3.0 if big else 0.0), 0)
			var o1 := Vector3(p1.x, h + (3.0 if big else 0.0), 0)
			for z: float in [-1.2, 1.2]:
				b.quad(p0 + Vector3(0, 0, z), o0 + Vector3(0, 0, z), o1 + Vector3(0, 0, z), p1 + Vector3(0, 0, z))
			b.color(Color(0.78, 0.76, 0.70), 0.85)
			b.quad(p0 + Vector3(0, 0, -1.2), p0 + Vector3(0, 0, 1.2), p1 + Vector3(0, 0, 1.2), p1 + Vector3(0, 0, -1.2))
			b.color(Color(0.86, 0.84, 0.78), 0.85)
		b.box(Vector3(cx, h + (3.0 if big else 0.0) + 0.3, 0), Vector3(w + (0.6 if big else 0.0), 0.6, 2.9))
	b.color(Color(0.74, 0.72, 0.66), 0.85)
	b.box(Vector3(0, h + 1.0, 0), Vector3(half * 2.0 + 2.0, 0.5, 3.2))
	b.at(Transform3D.IDENTITY)
	cauldron(b, p + Vector3(0, y1 + 12.6, 0), 15.0)
	b.color(Color(0.86, 0.84, 0.78), 0.85)
	b.box(p + Vector3(0, y1 + 12.3, 0), Vector3(5.5, 0.6, 5.5))
	if Sport.draw_anim:
		var codes: Array = Stage.nations(parent)
		for cd: Dictionary in DB.countries:
			if codes.size() < 12 and not codes.has(cd["cod"]):
				codes.append(cd["cod"])
		var hold := Node3D.new()
		hold.transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), p + Vector3(0.0, h + 1.25, 0))
		parent.add_child(hold)
		Stage.flags(hold, Vector3(-half + 1.0, 0, 0), Vector3((half * 2.0 - 2.0) / 5.0, 0, 0), codes.slice(0, 3), 6.0)
		Stage.flags(hold, Vector3(half * 0.36, 0, 0), Vector3((half * 0.64 - 1.0) / 2.0, 0, 0), codes.slice(3, 6), 6.0)


## Acabamento de uma arquibancada reta: paredes laterais em degraus, estrutura de fundo e, nas grandes (estádio de
## campo), segundo anel com camarotes e cobertura em balanço. Devolve os lugares do anel de cima.
static func stand_extra(parent: Node3D, bd: Build, a: Vector3, b: Vector3, back: Vector3, rows: int, o: Dictionary) -> Array:
	var depth := float(o.get("depth", 0.82))
	var rise := float(o.get("rise", 0.42))
	var base := float(o.get("base", 1.1))
	var L := a.distance_to(b)
	Arch.aisles(parent, bd, a, b, back, rows, o)
	var big := rows >= 15 and L >= 50.0 and bool(o.get("cobertura", true)) and absf(a.y) < 1.0
	var teto := bool(o.get("teto", false)) and not big     # um anel só, com cobertura leve em balanço e fachada
	var wall: Color = o.get("wall", Stage.NAVY)
	var y0 := a.y + base - 0.35
	var ybot := minf(a.y, 0.0) - 0.3
	for p: Vector3 in [a, b]:
		Arch.end_wall(bd, p, back, rows, depth, rise, y0, ybot, wall)
	var d1 := rows * depth
	var y1 := y0 + rows * rise
	if big or teto:
		var gl := Build.new()
		var go := {"rows": rows, "base": base, "depth": depth, "rise": rise, "ay": a.y, "anel2": int(o.get("anel2", int(rows * 0.5))) if big else 0, "roof": true, "seat": o.get("seat", Stage.VIOLET), "seat2": o.get("seat2", Stage.CORAL), "wall": wall}
		var seats := grand(parent, bd, gl, [[a, back], [b, back]], false, go)
		parent.add_child(gl.node(Arch.glass(), false))
		return seats
	# estrutura tubular atrás: montantes, travessas e contraventamento em X, com guarda-corpo no alto
	if rows >= 6:
		var dir := (b - a).normalized()
		var nb := maxi(1, int(round(L / 4.5)))
		var bk0 := a + back * (d1 + 0.12)
		bd.color(Color(0.70, 0.72, 0.77), 0.45)
		for i in nb + 1:
			var p := bk0 + dir * (L * i / nb)
			Arch.bar(bd, Vector3(p.x, ybot, p.z), Vector3(p.x, y1 + 1.1, p.z), 0.06)
			Arch.bar(bd, Vector3(p.x, ybot, p.z) + back * 1.4, Vector3(p.x, y1 * 0.6, p.z), 0.045)
			if i < nb:
				var q := bk0 + dir * (L * (i + 1) / nb)
				for hh: float in [0.35, 0.7, 1.0]:
					Arch.bar(bd, Vector3(p.x, a.y + (y1 - a.y) * hh, p.z), Vector3(q.x, a.y + (y1 - a.y) * hh, q.z), 0.04)
				if i % 2 == 0:
					Arch.bar(bd, Vector3(p.x, a.y + 0.2, p.z), Vector3(q.x, a.y + (y1 - a.y) * 0.7, q.z), 0.035)
					Arch.bar(bd, Vector3(q.x, a.y + 0.2, q.z), Vector3(p.x, a.y + (y1 - a.y) * 0.7, p.z), 0.035)
		bd.color(Color(0.82, 0.84, 0.88), 0.3)
		Arch.bar(bd, bk0 + Vector3.UP * (y1 + 1.35 - bk0.y), bk0 + dir * L + Vector3.UP * (y1 + 1.35 - bk0.y), 0.03)
		# faixa de cor no alto do fundo
		bd.color(Stage._mute(o.get("seat", Stage.VIOLET)), 0.7)
		bd.quad(bk0 + back * 0.03 + Vector3.UP * (y1 + 0.2 - bk0.y), bk0 + back * 0.03 + Vector3.UP * (y1 + 1.0 - bk0.y), bk0 + dir * L + back * 0.03 + Vector3.UP * (y1 + 1.0 - bk0.y), bk0 + dir * L + back * 0.03 + Vector3.UP * (y1 + 0.2 - bk0.y))
	return []


## Quatro torres de iluminação nos cantos de um campo cercado por arquibancadas retas (sx, sz = frente delas)
## e dois bancos de reservas cobertos na lateral de x negativo.
## rows > 0 (fileiras das arquibancadas laterais): fecha os dois cantos do fundo em leque, com anel de cima e
## cobertura, e monta o entorno (esplanada, rua de acesso, estacionamento e árvores).
static func field_lights(parent: Node3D, sx: float, sz: float, h := 46.0, rows := 0) -> void:
	var b := Build.new()
	var far := 9.0
	var site := Lugares.site_of(parent, true)
	if rows >= 15:
		far = roof_back(Vector3(0, 0, 0), Vector3(60, 0, 0), rows, {}).x * 0.72 + 6.0
		_field_corners(parent, sx, sz, rows)
		_field_surround(parent, sx, sz, rows)
	if site != 0:
		Stage.District.district(parent, sx, sz, rows, site)
	for e: Array in [[-1, -1], [1, -1], [-1, 1], [1, 1]]:
		var k := far if int(e[1]) < 0 or site != 0 else 9.0
		var p := Vector3(float(e[0]) * (sx + k), 0, float(e[1]) * (sz + k))
		light_tower(b, p, h + (6.0 if k > 9.0 else 0.0), Vector3(float(e[0]) * sx * 0.2, 0, float(e[1]) * sz * 0.2))
	# bancos de reservas cobertos, um de cada lado do meio-campo
	var seats: Array = []
	for e: float in [-1.0, 1.0]:
		seats.append_array(Props.bench(b, Props.xf(Vector3(-sx + 3.3, 0, e * 11.0), 90.0), 6.6, Stage.TEAL if e < 0 else Stage.CORAL, true))
	Props.people(parent, seats, true, 31)
	parent.add_child(b.node(null, true))


## Cantos do fundo de um campo com três arquibancadas retas (fundo em z = -sz, laterais em x = ±sx): leque de
## arquibancada com anel de cima, camarotes, fachada e cobertura, para o estádio não ter frestas nos cantos.
static func _field_corners(parent: Node3D, sx: float, sz: float, rows: int) -> void:
	var bd := Build.new()
	var gl := Build.new()
	var seats: Array = []
	var m := 5 if Stage.quality >= 2 else 3
	var site := Lugares.site_of(parent, true)
	var so := Lugares.stands(site, {"seed": 7})
	var go := {"rows": rows, "base": 1.1, "depth": 0.82, "rise": 0.42, "ay": 0.0, "anel2": int(rows * 0.5), "roof": true, "seat": Stage.VIOLET, "seat2": Stage.CORAL, "wall": Stage.NAVY, "vao": 6.0}
	for e: float in [1.0, -1.0]:
		var t0 := -PI * 0.5 if e > 0.0 else PI
		var c := Vector3(e * (sx - 0.02), 0, -sz + 0.02)
		var nodes: Array = []
		for k in m + 1:
			var t := t0 + PI * 0.5 * k / m
			var nr := Vector3(cos(t), 0, sin(t))
			nodes.append([c + nr * 0.03, nr])
		for k in m:
			seats.append_array(Stage._stand_part(bd, nodes[k + 1][0], nodes[k][0], nodes[k + 1][1], nodes[k][1], rows, so))
		if bool(so.get("cobertura", true)):
			go["seat"] = so.get("seat", Stage.VIOLET)
			go["seat2"] = so.get("seat2", Stage.CORAL)
			seats.append_array(grand(parent, bd, gl, nodes, false, go))
	parent.add_child(bd.node(null, true))
	if bool(so.get("cobertura", true)):
		parent.add_child(gl.node(Arch.glass(), false))
	Stage.crowd(parent, seats, 0.88, 17)


## Entorno de um estádio de campo: esplanada de concreto, rua de acesso com postes atrás do fundo e das laterais,
## estacionamentos e renques de árvores.
static func _field_surround(parent: Node3D, sx: float, sz: float, rows: int) -> void:
	var D := roof_back(Vector3(0, 0, 0), Vector3(60, 0, 0), rows, {}).x + 26.0
	var pl := PackedVector2Array()
	for k in 13:
		var t := PI + PI * 0.5 * k / 12.0
		pl.append(Vector2(-sx + cos(t) * D, -sz + sin(t) * D))
	for k in 13:
		var t := -PI * 0.5 + PI * 0.5 * k / 12.0
		pl.append(Vector2(sx + cos(t) * D, -sz + sin(t) * D))
	pl.append(Vector2(sx + D, sz + 6.0))
	pl.append(Vector2(-sx - D, sz + 6.0))
	Stage.patch(parent, "concreto", pl, -0.04, {"col": Color("#a9a69c"), "col2": Color("#9a978e")})
	street(parent, Vector3(-sx - D - 30.0, 0, -sz - D - 6.0), Vector3(sx + D + 30.0, 0, -sz - D - 6.0), 3)
	parking(parent, Vector3(0, 0, -sz - D - 42.0), Vector2((sx + D) * 2.0, 56), 0.0, 6)
	if Stage.quality >= 1:
		for e: float in [-1.0, 1.0]:
			street(parent, Vector3(e * (sx + D + 6.0), 0, -sz - D), Vector3(e * (sx + D + 6.0), 0, sz + 6.0), 4 + int(e))
			parking(parent, Vector3(e * (sx + D + 42.0), 0, -sz * 0.3), Vector2(56, sz * 1.6), 0.0, 8 + int(e))
	var tr: Array = []
	for k in 16:
		var t := PI + PI * k / 15.0
		tr.append(Vector3(cos(t) * (sx + D - 4.0) * (1.0 if absf(cos(t)) > 0.5 else 1.15), 0, -sz + sin(t) * (D - 4.0)))
	for e: float in [-1.0, 1.0]:
		for k in 6:
			tr.append(Vector3(e * (sx + D - 4.0), 0, -sz + 12.0 + k * (sz * 2.0 - 10.0) / 5.0))
	var site := Lugares.site_of(parent, true)
	Stage.trees(parent, tr, ["arvore", "palmeira", "palmeira", "arvore", "pinheiro"][site], 12)


## Linhas de Stage.lines levadas do sistema local t para o mundo (só retas).
static func _to_world(t: Transform3D, it: Array) -> Array:
	var out: Array = []
	for l: Array in it:
		var a := t * Vector3(l[1], 0, l[2])
		var c := t * Vector3(l[3], 0, l[4])
		out.append(["l", a.x, a.z, c.x, c.z])
	return out


static func _rect(t: Transform3D, x0: float, z0: float, x1: float, z1: float) -> PackedVector2Array:
	var o := PackedVector2Array()
	for q: Vector3 in [t * Vector3(x0, 0, z0), t * Vector3(x1, 0, z0), t * Vector3(x1, 0, z1), t * Vector3(x0, 0, z1)]:
		o.append(Vector2(q.x, q.z))
	return o


## Estacionamento: asfalto, vagas pintadas, carros simples e postes de luz. c = centro, yaw em radianos.
static func parking(parent: Node3D, c: Vector3, size: Vector2, yaw := 0.0, sd := 4) -> void:
	var t := Transform3D(Basis(Vector3.UP, yaw), c)
	Stage.patch(parent, "asfalto", _rect(t, -size.x * 0.5, -size.y * 0.5, size.x * 0.5, size.y * 0.5), c.y + 0.02)
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var it: Array = []
	var b := Build.new()
	var cars := {}
	var nr := maxi(1, int(size.y / 17.0))
	var nc := int(size.x / 2.6) - 2
	for r in nr:
		var z0 := -size.y * 0.5 + 4.0 + r * 17.0
		it.append(["l", -nc * 1.3, z0 + 5.0, nc * 1.3, z0 + 5.0])
		for k in nc + 1:
			var x := (k - nc * 0.5) * 2.6
			it.append(["l", x, z0, x, z0 + 10.0])
		for k in nc:
			for sg in 2:
				if rng.randf() < 0.72:
					_car(cars, t * Transform3D(Basis(Vector3.UP, PI * sg + rng.randf_range(-0.04, 0.04)), Vector3((k + 0.5 - nc * 0.5) * 2.6, 0.02, z0 + 2.5 + sg * 5.0)), rng)
		# postes de luz no canteiro
		for k in range(0, nc + 1, 8):
			lamp_post(b, t * Vector3((k - nc * 0.5) * 2.6, 0.02, z0 + 5.0), 9.0, yaw, true)
	Stage.lines(parent, _to_world(t, it), 0.10, Color(0.9, 0.9, 0.86), c.y + 0.03)
	parent.add_child(b.node(null, true))
	_flush_cars(parent, cars)


const CAR_COLS := ["#d8dade", "#2a2d34", "#8a8f98", "#a82a2a", "#2a4a8a", "#e8e4d8", "#3a5a48", "#c8b070"]
static var _car_mesh: Dictionary = {}   # [cor, furgão, qualidade] -> malha: cada modelo é gerado uma vez só


## Anota um carro em `cars`; quem chama entrega a lista a _flush_cars, que desenha todos como instâncias.
static func _car(cars: Dictionary, t: Transform3D, rng: RandomNumberGenerator) -> void:
	var key := [rng.randi() % CAR_COLS.size(), rng.randf() < 0.25, Stage.quality]
	if not cars.has(key):
		cars[key] = []
	cars[key].append(t)


static func _flush_cars(parent: Node3D, cars: Dictionary) -> void:
	for key: Array in cars:
		if not _car_mesh.has(key):
			_car_mesh[key] = Build.com_lods(_car_model(Color(CAR_COLS[key[0]]), key[1]))
		var list: Array = cars[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _car_mesh[key]
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = Build.material()
		parent.add_child(mi)


static func _car_model(col: Color, van: bool) -> ArrayMesh:
	var b := Build.new()
	var hh := 1.05 if van else 0.72
	b.color(col, 0.3)
	# carroceria: prisma de perfil arredondado
	var prof := PackedVector2Array([Vector2(-2.1, 0.28), Vector2(-2.15, 0.62), Vector2(-1.9, hh), Vector2(-1.2 if not van else -1.9, hh + (0.52 if not van else 0.75)), Vector2(0.55, hh + (0.55 if not van else 0.78)), Vector2(1.15, hh + 0.05), Vector2(2.05, hh - 0.08), Vector2(2.2, 0.5), Vector2(2.15, 0.28)])
	b.at(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3.ZERO))
	b.prism(prof, -0.86, 0.86)
	# vidros e faróis
	b.color(Color("#1c2430"), 0.12)
	for z: float in [-0.87, 0.87]:
		b.quad(Vector3(-1.75, hh + 0.04, z), Vector3(-1.2 if not van else -1.8, hh + 0.45, z), Vector3(0.5, hh + 0.47, z), Vector3(1.0, hh + 0.04, z))
	b.quad(Vector3(0.6, hh + 0.5, -0.74), Vector3(1.12, hh + 0.08, -0.74), Vector3(1.12, hh + 0.08, 0.74), Vector3(0.6, hh + 0.5, 0.74))
	b.color(Color("#f4f0e0"), 0.2)
	for z: float in [-0.6, 0.6]:
		b.box(Vector3(2.16, 0.62, z), Vector3(0.06, 0.14, 0.34))
	b.color(Color("#8a1c1c"), 0.3)
	for z: float in [-0.62, 0.62]:
		b.box(Vector3(-2.13, 0.68, z), Vector3(0.06, 0.14, 0.3))
	# rodas
	b.color(Color("#15161a"), 0.8)
	for x: float in [-1.35, 1.4]:
		for z: float in [-0.8, 0.8]:
			b.cyl(Vector3(x, 0.33, z - 0.1), Vector3(x, 0.33, z + 0.1), 0.33, 10)
	return b.mesh()


## Poste de rua: fuste que afina, braço curvo e luminária. arm_yaw: para onde o braço aponta; dois: braço dos dois lados.
static func lamp_post(b: Build, p: Vector3, h := 8.5, arm_yaw := 0.0, two := false) -> void:
	b.color(Color(0.52, 0.55, 0.60), 0.45)
	b.tube([p, p + Vector3.UP * 0.9, p + Vector3.UP * h], [0.13, 0.09, 0.055], 7)
	b.cyl(p, p + Vector3.UP * 0.25, 0.2, 8)
	for e: float in ([1.0, -1.0] if two else [1.0]):
		var d := Vector3(cos(arm_yaw), 0, sin(arm_yaw)) * e
		b.color(Color(0.52, 0.55, 0.60), 0.45)
		b.tube([p + Vector3.UP * (h - 0.3), p + Vector3.UP * (h + 0.25) + d * 0.5, p + Vector3.UP * (h + 0.4) + d * 1.5, p + Vector3.UP * (h + 0.36) + d * 2.1], [0.05, 0.045, 0.04, 0.04], 6)
		b.color(Color("#3a3f4c"), 0.5)
		b.box(p + Vector3.UP * (h + 0.34) + d * 2.3, Vector3(0.7, 0.12, 0.3), Basis(Vector3.UP, -atan2(d.z, d.x)))
		b.color(Color(1, 0.96, 0.85), 0.3)
		b.glow = 0.9
		b.box(p + Vector3.UP * (h + 0.27) + d * 2.3, Vector3(0.6, 0.03, 0.24), Basis(Vector3.UP, -atan2(d.z, d.x)))
		b.glow = 0.0


## Rua de serviço atrás de uma arquibancada: asfalto com faixa, calçada, postes, bancos e carros estacionados.
static func street(parent: Node3D, a: Vector3, c: Vector3, sd := 2, w := 7.0) -> void:
	var L := a.distance_to(c)
	if L < 8.0:
		return
	var d := (c - a) / L
	var t := Transform3D(Basis(Vector3.UP, atan2(-d.z, d.x)), (a + c) * 0.5)
	Stage.patch(parent, "asfalto", _rect(t, -L * 0.5, -w * 0.5, L * 0.5, w * 0.5), a.y + 0.02)
	Stage.patch(parent, "concreto", _rect(t, -L * 0.5, w * 0.5, L * 0.5, w * 0.5 + 2.4), a.y + 0.07)
	var it: Array = [["l", -L * 0.5, -w * 0.5 + 0.2, L * 0.5, -w * 0.5 + 0.2], ["l", -L * 0.5, w * 0.5 - 0.2, L * 0.5, w * 0.5 - 0.2]]
	var x := -L * 0.5 + 2.0
	while x < L * 0.5 - 4.0:
		it.append(["l", x, 0.0, x + 2.6, 0.0])
		x += 6.5
	Stage.lines(parent, _to_world(t, it), 0.12, Color(0.92, 0.9, 0.8), a.y + 0.04)
	var b := Build.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	x = -L * 0.5 + 4.0
	var k := 0
	var fd := t.basis * Vector3(0, 0, -1)
	while x < L * 0.5 - 3.0:
		lamp_post(b, t * Vector3(x, 0.07, w * 0.5 + 0.5), 8.5, atan2(fd.z, fd.x))
		if k % 2 == 0:
			# banco e lixeira na calçada
			b.at(t)
			b.color(Color("#7a5a3c"), 0.7)
			b.box(Vector3(x + 4.0, 0.52, w * 0.5 + 1.9), Vector3(1.6, 0.06, 0.42))
			b.box(Vector3(x + 4.0, 0.82, w * 0.5 + 2.12), Vector3(1.6, 0.34, 0.05))
			b.color(Color("#3a3f4c"), 0.6)
			for e: float in [-0.7, 0.7]:
				b.box(Vector3(x + 4.0 + e, 0.3, w * 0.5 + 1.9), Vector3(0.06, 0.46, 0.4))
			b.lathe(Vector3(x + 5.6, 0.07, w * 0.5 + 1.9), [[0.2, 0.0], [0.24, 0.7], [0.0, 0.7]], 10)
			b.at(Transform3D.IDENTITY)
		x += 16.0
		k += 1
	var cars := {}
	x = -L * 0.5 + 5.0
	while x < L * 0.5 - 5.0:
		if rng.randf() < 0.55:
			_car(cars, t * Transform3D(Basis(Vector3.UP, PI * 0.5 + rng.randf_range(-0.03, 0.03)), Vector3(x, 0.02, -w * 0.5 + 1.25)), rng)
		x += 5.6
	parent.add_child(b.node(null, true))
	_flush_cars(parent, cars)


## Onde fica a borda de trás da cobertura de uma arquibancada reta grande: x = distância da frente, y = altura.
## Devolve x = 0 quando a arquibancada não ganha cobertura.
static func roof_back(a: Vector3, b: Vector3, rows: int, o: Dictionary) -> Vector2:
	var big := rows >= 15 and a.distance_to(b) >= 50.0 and bool(o.get("cobertura", true)) and absf(a.y) < 1.0
	if not big and not bool(o.get("teto", false)):
		return Vector2.ZERO
	var R2 := int(o.get("anel2", int(rows * 0.5))) if big else 0
	var d1 := rows * float(o.get("depth", 0.82))
	var y1 := a.y + float(o.get("base", 1.1)) - 0.35 + rows * float(o.get("rise", 0.42))
	if R2 > 0:
		return Vector2(d1 + 0.6 + R2 * 0.8 + 2.4 + 1.2, y1 + 3.4 + R2 * 0.54 + 5.6)
	return Vector2(d1 + 1.5 + 1.2, y1 + 6.2)


## Nós [frente, normal] de um oval (retas de 2*L em X, curvas de raio R), na ordem que Stage.bowl usa.
static func oval_nodes(L: float, R: float, segs: int) -> Array:
	var pts: Array = []
	for i in segs + 1:
		var t := -PI / 2 + PI * i / segs
		pts.append([Vector3(L + cos(t) * R, 0, sin(t) * R), Vector3(cos(t), 0, sin(t))])
	for i in segs + 1:
		var t := PI / 2 + PI * i / segs
		pts.append([Vector3(-L + cos(t) * R, 0, sin(t) * R), Vector3(cos(t), 0, sin(t))])
	return pts
