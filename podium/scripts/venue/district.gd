extends RefCounted
## A estrutura se prende à própria arquibancada. No fundo reverso ela
## desaparece junto com as cadeiras quando o trilho da transmissão passa.
## O anel original continua responsável por acessos, assentos e seus LODs.


static func stand(parent: Node3D, b: Build, a: Vector3, c: Vector3, back: Vector3, rows: int, site: int) -> void:
	var half := a.distance_to(c) * 0.5
	var y := rows * 0.42 + 0.75
	var depth := rows * 0.82
	var end := absf(back.z) > 0.9
	var xf := Arch.fr(a.lerp(c, 0.5) + back * (depth + 1.9), back)
	b.at(xf)
	var colors: Array = Lugares.SEATS[site]
	var label_y := y + 3.1
	var label_z := 0.83
	match site:
		Lugares.PASADENA:
			if end:
				_arcades(b, half, y)
				label_y = y + 7.7
				# A cornija avança 1,125 m para dentro do estádio.
				# Deixar a placa e a face das letras à frente da alvenaria.
				label_z = 1.55
			else:
				_press(b, half, y)
				label_y = y + 6.4
				label_z = 2.35
		Lugares.COAST:
			_sails(b, half, y, depth, colors)
		Lugares.TOKYO:
			# A fachada e os camarotes são os de ArchOut. O letreiro
			# passa por cima da segunda tribuna e acompanha seu tamanho.
			if rows >= 15:
				var upper := int(rows * 0.5)
				y += 3.4 + upper * 0.54
				xf.origin += back * (0.6 + upper * 0.8)
				b.at(xf)
			label_y = y + 3.1
			_eaves(b, half, y, colors)
		Lugares.ALPS:
			_timber(b, half, y, depth, colors)
			if end:
				# Os contraventamentos chegam a 61% do beiral. A placa
				# pende do trecho livre, sem ocultar letras com a escora.
				label_z = depth * 0.72
				for side: float in [-1.0, 1.0]:
					var x := 6.6 * side
					b.color("#594734").beam(Vector3(x, label_y, 0), Vector3(x, label_y, label_z - 0.4), 0.23, 0.26)
	if end or site == Lugares.PASADENA:
		b.color(colors[2], 0.44).box(Vector3(0, label_y, label_z - 0.34), Vector3(16, 2.0, 0.6))
		b.glow = 0.8
		b.color(colors[1], 0.32).box(Vector3(0, label_y - 0.90, label_z), Vector3(16, 0.13, 0.08))
		b.glow = 0.0
		if Sport.draw_anim:
			Stage.label(parent, Lugares.SIGNS[site], xf * Vector3(0, label_y + 0.05, label_z + 0.06), 1.38, Color.WHITE, Vector3(0, rad_to_deg(xf.basis.get_euler().y), 0))
	b.at(Transform3D.IDENTITY)


## Galeria de alvenaria de vãos redondos, cornija e um frontão recuado.
static func _arcades(b: Build, half: float, y: float) -> void:
	var n := 9
	var bay := (half - 1.0) * 2.0 / n
	var radius := (bay - 1.2) * 0.5
	var top := y + 3.45 + radius
	for i in n + 1:
		var x := (i - n * 0.5) * bay
		b.color("#c49a75").mat("concreto").box(Vector3(x, top * 0.5, 0), Vector3(1.20, top, 1.5))
		b.color("#f0d9b1").box(Vector3(x, y + 3.0, 0), Vector3(1.48, 0.46, 1.7))
		if i == n:
			break
		for k in 12:
			var start := k * PI / 12.0
			var finish := (k + 1) * PI / 12.0
			var p := Vector3(x + bay * 0.5 + cos(start) * radius, y + 3.25 + sin(start) * radius, 0.75)
			var q := Vector3(x + bay * 0.5 + cos(finish) * radius, y + 3.25 + sin(finish) * radius, 0.75)
			b.color("#ebc99c" if k % 2 else "#e6c296").mat("concreto")
			b.quad(p, q, Vector3(q.x, top, q.z), Vector3(p.x, top, p.z))
			b.color("#ad8166")
			b.quad(p, q, q + Vector3.FORWARD * 1.5, p + Vector3.FORWARD * 1.5)
		b.color("#b96347").box(Vector3(x + bay * 0.5, top + 0.18, 0), Vector3(bay, 0.36, 2.25))
	b.color("#d8a877").box(Vector3(0, y + 7.14, -0.4), Vector3(19.5, 4.1, 1.3))
	b.color("#994835").box(Vector3(0, y + 9.32, -0.3), Vector3(20, 0.34, 2.3))


## Tribuna de imprensa: vidro fumê em três planos, varandas recuadas.
static func _press(b: Build, half: float, y: float) -> void:
	var width := half * 1.40
	b.color("#ab805a").box(Vector3(0, y * 0.5, -1.8), Vector3(width, y, 6.2))
	for j in 2:
		var h := y + 1.8 + j * 3.1
		b.color("#ad805e").box(Vector3(0, h, -1.8), Vector3(width, 3.3, 5.6))
		b.color("#23394a", 0.18).box(Vector3(0, h, 1.28), Vector3(width, 2.32, 0.48))
		b.color("#f1d9b0").box(Vector3(0, h + 1.4, -1.4), Vector3(width + 2.3, 0.48, 7.0))
		for i in 23:
			var x := width * ((i + 0.5) / 23.0 - 0.5)
			b.color("#ede7d8").box(Vector3(x, h, 1.56), Vector3(0.20, 2.6, 0.22))
			b.glow = 0.64
			b.color("#ffe1ab").box(Vector3(x + 0.9, h + 0.82, 1.54), Vector3(1.28, 0.075, 0.04))
			b.glow = 0.0


## Velas dobradas entre mastros. A borda livre fica sempre atrás da
## primeira fileira. Os tirantes sustentam a ponta e o contrapeso externo.
static func _sails(b: Build, half: float, y: float, depth: float, colors: Array) -> void:
	var n := maxi(4, roundi(half / 7.4))
	var bay := half * 2.0 / n
	for i in n + 1:
		var x := -half + i * bay
		var tip := Vector3(x, y + 9.4, depth * 0.72)
		var pole := Vector3(x, y + 12.8, 0)
		b.color("#dbe5df", 0.35)
		b.tube([Vector3(x, 0, 0), pole], [0.46, 0.19], 8)
		b.cyl(tip, pole, 0.066, 5)
		b.cyl(pole, Vector3(x, 0, -5.5), 0.06, 5)
		b.cyl(tip, pole - Vector3.UP * 6.2, 0.18, 6)
		if i == n:
			break
		var valley := tip + Vector3(bay * 0.5, -3.2, 1.5)
		var root := pole - Vector3.UP * 6.5
		var across := Vector3.RIGHT * bay
		b.color("#efece1" if i % 2 else "#d1e4e7").mat("lona")
		b.tri(root, tip, valley)
		b.tri(root, valley, root + across)
		b.tri(root + across, valley, tip + across)
		b.color(colors[0], 0.42)
		b.beam(tip, valley, 0.33, 0.45)
		b.beam(valley, tip + across, 0.33, 0.45)
		b.beam(root, root + across, 0.44, 0.63)
	b.color(colors[2]).box(Vector3(0, y + 2.95, 0), Vector3(half * 2, 1.72, 0.45))


## Frisos horizontais escalonados e aletas verticais de proteção solar.
static func _eaves(b: Build, half: float, y: float, colors: Array) -> void:
	for j in 3:
		b.color(colors[2]).box(Vector3(0, y + 1.6 + j * 1.29, 0), Vector3(half * 2, 0.65, 0.55))
		b.color("#b7764b", 0.63).box(Vector3(0, y + 1.9 + j * 1.29, 0.32), Vector3(half * 2, 0.20, 0.63))
	for k in roundi(half * 1.5) + 1:
		var x := -half + k * (half * 2.0 / roundi(half * 1.5))
		b.color("#b5814c" if k % 2 else "#d2a065", 0.56)
		b.box(Vector3(x, y + 2.52, -0.26), Vector3(0.30, 4.95, 0.68), Basis(Vector3.UP, 0.55), 0.0)


## Lamela de madeira, escora diagonal e beiral em dente de serra.
static func _timber(b: Build, half: float, y: float, depth: float, colors: Array) -> void:
	var n := 2 * ceili(half / 9.0)
	var bay := half * 2.0 / n
	for i in n + 1:
		var x := -half + i * bay
		var top := Vector3(x, y + (8.3 if i % 2 else 5.3), 0)
		var reach := Vector3(0, 0.9, depth * 0.91)
		b.color("#9a5c34").box(Vector3(x, top.y * 0.5, 0), Vector3(0.44, top.y, 0.66))
		b.color("#be8b5a").beam(top, top + reach, 0.48, 0.64)
		b.beam(Vector3(x, y + 1.8, 0), top + reach * 0.61, 0.34, 0.54)
		if i == n:
			break
		var next := Vector3(x + bay, y + (5.3 if i % 2 else 8.3), 0)
		b.color("#d1b28b" if i % 2 else "#bb956c")
		b.quad(top, next, next + reach, top + reach)
		b.color(colors[2], 0.45).beam(top + reach, next + reach, 0.30, 0.82)
		b.color("#79492f").beam(top, next, 0.26, 0.58)
		for k in 3:
			var off := reach * ((k + 1) / 4.0) - Vector3.UP * 0.15
			b.beam(top + off, next + off, 0.24, 0.23)
	b.color(colors[2]).box(Vector3(0, y + 3.0, 0), Vector3(half * 2, 1.5, 0.36))


static func district(parent: Node3D, sx: float, sz: float, rows: int, site: int) -> void:
	var depth := rows * 0.82
	var tree_kind := "palmeira" if site <= Lugares.COAST else ("pinheiro" if site == Lugares.ALPS else "arvore")
	var trees := Node3D.new()
	trees.name = "Alameda"
	parent.add_child(trees)
	var scale_y := [1.0, 1.86, 1.65, 1.38, 1.76][site] as float
	trees.scale.y = scale_y
	var points := []
	var gap := depth + (10.0 if site != Lugares.TOKYO else 12.0 + rows * 0.42)
	for side: float in [-1.0, 1.0]:
		for i in 10:
			points.append(Vector3(side * (sx + gap + sin(i) * 1.4), 0, sz * (i * 0.2 - 0.9)))
		for i in 5:
			points.append(Vector3(side * (13 + (sx - 13) * (i + 0.4) / 5.0), 0, -sz - gap - cos(i)))
	Stage.trees(trees, points, tree_kind, 290 + site)
	if site not in [Lugares.COAST, Lugares.TOKYO]:
		return
	var b := Build.new()
	if site == Lugares.COAST:
		# Frente portuária ao fundo. Pórticos, lanças de inclinação
		# diferente e cabos de aço, todos na mesma malha distante.
		for k in 3:
			var origin := Vector3(-114 + k * 61, 0, -245 + 11 * k)
			b.at(Transform3D(Basis(Vector3.UP, 0.27).scaled(Vector3.ONE * 0.72), origin))
			var mast := Vector3(0, 87, 0)
			var tip := Vector3(57, 52 + k * 8, 0)
			b.color("#0c6577", 0.6)
			for s: float in [-1.0, 1.0]:
				b.beam(Vector3(12 * s, 0, 0), mast, 2.6, 2.4)
			b.color("#cc6037")
			b.beam(Vector3(-26, 51, 0), Vector3(0, 51, 0), 3.4, 3.5)
			b.beam(Vector3(0, 51, 0), tip, 2.6, 2.7)
			b.color("#485059").cyl(mast, tip, 0.21, 5)
			b.cyl(mast, Vector3(-26, 51, 0), 0.25, 5)
			b.cyl(tip, tip - Vector3.UP * 26, 0.15, 5)
	else:
		# Torre de transmissão com duas plataformas de observação.
		b.at(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.69), Vector3(85, 0, -302)))
		for j in 8:
			var r := float(j)
			b.color("#d14b37" if j % 2 else "#f5e6d3")
			for side: float in [-1.0, 1.0]:
				var x := 20.0 * exp(-r * 0.36) * side
				var next := x * exp(-0.36)
				b.beam(Vector3(x, r * 18, 0), Vector3(next, r * 18 + 18, 0), 2.2, 2.1)
				b.beam(Vector3(-x, r * 18, 0), Vector3(next, r * 18 + 18, 0), 0.73, 0.73)
		for y: float in [72.0, 126.0]:
			b.color("#141d36").cyl(Vector3.UP * y, Vector3.UP * (y + 7.0), 14.0 - y * 0.06, 12)
			b.glow = 1.3
			b.color("#ffb364").ring(Vector3.UP * (y + 3.5), 14.0 - y * 0.06, 0.88)
			b.glow = 0.0
		b.color("#af3327").cyl(Vector3.UP * 144.0, Vector3.UP * 171.0, 1.0, 6)
	var mi := b.node(null, false)
	mi.name = "Horizonte"
	parent.add_child(mi)


## Tratamentos acústicos entre a cornija e o caixilho. Tudo na mesma
## malha da parede, sem acrescentar material nem ponto de luz por vão.
static func wall_panel(b: Build, w: float, low: float, high: float, index: int, site: int) -> void:
	var y := (low + high) * 0.5
	var h := high - low
	if h < 0.5:
		return
	var hw := w * 0.5 - 0.34
	var colors: Array = Lugares.SEATS[site]
	b.color(colors[2], 0.88).box(Vector3(0, y, 0.09), Vector3(hw * 2.0, h, 0.14), Basis.IDENTITY, 0.0)
	match site:
		Lugares.PASADENA:
			# Friso em degraus e aletas de latão.
			for j in range(-2, 3):
				var height := h * (0.98 - 0.23 * absf(j))
				var x := hw * j * 0.36
				b.color("#af674b").box(Vector3(x, low + height * 0.5, 0.21), Vector3(hw * 0.33, height, 0.09), Basis.IDENTITY, 0.0)
				b.glow = 0.58
				b.color(colors[1]).box(Vector3(x, low + height, 0.24), Vector3(hw * 0.33, 0.08, 0.10), Basis.IDENTITY, 0.0)
				b.glow = 0.0
		Lugares.COAST:
			# Quebra de onda em painéis acústicos dobrados.
			var a := Vector3(-hw, y + sin(index * 0.8) * h * 0.36, 0.38)
			var c := Vector3(hw, y + sin((index + 1) * 0.8) * h * 0.36, 0.38)
			b.color(colors[0]).quad(Vector3(-hw, low, 0.17), a, c, Vector3(hw, low, 0.17))
			b.glow = 0.7
			b.color(colors[1]).beam(a, c, 0.09, 0.14)
			b.glow = 0.0
		Lugares.TOKYO:
			# Treliça de painéis em losango sobre o fundo índigo.
			var n := maxi(1, roundi(h / 2.6))
			for j in n:
				var p := Vector3(0, low + h * (j + 0.5) / n, 0.22)
				var dx := Vector3.RIGHT * hw
				var dy := Vector3.UP * h * 0.5 / n
				b.color("#cc9867" if (index + j) % 2 else "#e6cda8", 0.48)
				for s: float in [-1.0, 1.0]:
					b.beam(p + dx * s, p + dy, 0.10, 0.16)
					b.beam(p + dx * s, p - dy, 0.10, 0.16)
		Lugares.ALPS:
			# Lamelas de seção variável e mãos francesas inclinadas.
			var n := maxi(2, roundi(hw * 4.0))
			for j in n:
				var x := hw * ((j + 0.5) * 2.0 / n - 1.0)
				b.color("#b07850" if j % 2 else "#d1a573").box(Vector3(x, y, 0.22), Vector3(hw * 1.34 / n, h, 0.12), Basis.IDENTITY, 0.0)
			b.color("#754322").beam(Vector3(-hw, low, 0.32), Vector3(0, high, 0.32), 0.13, 0.18)
			b.beam(Vector3(hw, low, 0.32), Vector3(0, high, 0.32), 0.13, 0.18)
