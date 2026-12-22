extends RefCounted
## Detalhes dos lugares do campo na malha existente. O volume ocupável continua
## definido pela varanda, mirante, cerca, barracas e canoa originais.

const UP := Vector3.UP
const T := Vector2(WorldCell.S_PLAIN, 30.0)
const METAL := Color("#6f797c")
const IVORY := Color("#f4e6ca")
const WOOD := Color("#815634")


static func _board(c: WorldCell, f: Transform3D, at: Vector3, size: Vector3, col: Color) -> void:
	c.facades.box(f.translated_local(at), size, col, WorldCell.S_PLAIN, WorldCell.S_PLAIN, 0.0, 0.0, false)


static func _cloth(c: WorldCell, seed_v: int) -> Color:
	var colors: Array = c.data.wilds.cfg.caminhos.tecidos
	return Color(colors[posmod(seed_v, colors.size())])


static func supports(c: WorldCell, f: Transform3D, spacing: float, h: float, depth: float, wood: Color) -> void:
	for side: float in [-1.0, 1.0]:
		_board(c, f, Vector3(side * spacing, h * 0.5, 0), Vector3(0.11, h, depth), wood)
	_board(c, f, Vector3(0, h * 0.42, 0), Vector3(spacing * 2, 0.07, 0.06), wood.darkened(0.22))


static func camp(c: WorldCell, f: Transform3D, seed_v: int) -> void:
	# Cavaletes cruzados da mesa e das duas cadeiras, com cada pé apoiado no solo.
	for i in 3:
		var chair := i != 0
		var x := 0.0 if not chair else (-0.9 if i == 1 else 0.9)
		var origin := f * Vector3(x, 0, -0.9 if chair else 0)
		var h := 0.4 if chair else 0.72
		var edge := 0.20 if chair else 0.52
		for side: float in [-1.0, 1.0]:
			for cross_v: float in [-1.0, 1.0]:
				var reach := (0.2 if chair else 0.29) * cross_v
				var toe := origin + f.basis * Vector3((edge + 0.024 * cross_v) * side, 0, reach)
				toe.y = minf(c._ground(toe.x, toe.z), origin.y + h - 0.1) - 0.03
				var rise := origin.y + h - toe.y
				var b := f.basis * Basis(Vector3.RIGHT, atan2(-reach * 2.0, rise))
				var mid := toe + UP * rise * 0.5 - f.basis.z * reach
				_board(c, Transform3D(b, mid), Vector3.ZERO, Vector3(0.036, Vector2(rise, reach * 2.0).length(), 0.036), METAL)
	var shade := _cloth(c, seed_v)
	var jug := f * Vector3(-0.33, 0.745, 0.12)
	c.facades.cyl(jug, 0.095, 0.29, 10, shade, T)
	c.facades.cyl(jug + UP * 0.29, 0.077, 0.063, 10, METAL.darkened(0.55), T)
	_board(c, f, Vector3(-0.44, 0.92, 0.12), Vector3(0.058, 0.145, 0.038), shade)
	for side: float in [-1.0, 1.0]:
		var mug := f * Vector3(0.19 + side * 0.15, 0.745, -side * 0.12)
		c.facades.cyl(mug, 0.065, 0.117, 8, IVORY, T)
		c.facades.cyl(mug + UP * 0.12, 0.052, 0.005, 8, Color("#472a1a"), T)
	_board(c, f, Vector3(1, 0.455, 0.6), Vector3(0.62, 0.069, 0.42), IVORY)
	_board(c, f, Vector3(1, 0.488, 0.6), Vector3(0.3, 0.055, 0.076), METAL)


static func hammock(c: WorldCell, start: Vector3, end: Vector3, seed_v: int) -> void:
	# As pontas acompanham a altura real dos dois troncos. A seção afunda
	# no meio, as listras correm de ponta a ponta ao longo da curva.
	var side := (end - start).cross(UP).normalized()
	var previous := PackedVector3Array()
	var base := _cloth(c, seed_v)
	var stripes := [base.darkened(0.28), IVORY, base, base, IVORY, base.darkened(0.28)]
	var widths := [-1.0, -0.87, -0.71, 0.0, 0.71, 0.87, 1.0]
	for i in 11:
		var t := 0.13 + float(i) * 0.074
		var belly := sin(PI * t)
		var width := 0.52 * belly
		var center := start.lerp(end, t) + UP * (1.52 - 0.98 * belly)
		var section := PackedVector3Array()
		for across: float in widths:
			var p := center + side * across * width + UP * (0.19 * across * across * belly)
			section.append(p)
			if i == 0 or i == 10:
				c._wire_seg((start if i == 0 else end) + UP * 1.52, p, IVORY, 0.02, 0.014)
		if i > 0:
			for j in stripes.size():
				var a := previous[j]
				var b := previous[j + 1]
				var d := section[j]
				var n := (b - a).cross(d - a).normalized()
				c.facades.quad(a, b, section[j + 1], d, n, stripes[j], Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN, T)
				c.facades.quad(a, b, section[j + 1], d, -n, stripes[j], Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN, T)
		previous = section


static func laundry(c: WorldCell, f: Transform3D, seed_v: int) -> void:
	var a := f * Vector3(-2.5, 0, 0)
	var b := f * Vector3(2.5, 0, 0)
	a.y = c._ground(a.x, a.z) + 1.76
	b.y = c._ground(b.x, b.z) + 1.76
	c._wire_seg(a, b, METAL, 0.18, 0.012)
	# Duas metades evitam que uma peça atravesse a dobra do fio.
	for item in 6:
		if (item + seed_v) % 5 == 0:
			continue
		var t := (item + 0.5) / 6.0
		var place := a.lerp(b, t) - UP * (0.18 * (1.0 - absf(2.0 * t - 1.0)))
		var slope := atan2(b.y - a.y + (-0.36 if item < 3 else 0.36), 5.0)
		var hang := Transform3D(f.basis * Basis(Vector3.BACK, slope) * Basis(Vector3.RIGHT, -0.12 - 0.09 * sin(item)), place)
		var col := _cloth(c, seed_v + item)
		var towel := (item + seed_v) % 2 == 0
		var h := 0.93 if towel else 0.62
		_board(c, hang, Vector3(0, -h * 0.5, 0), Vector3(0.62 if towel else 0.42, h, 0.026), col)
		if towel:
			_board(c, hang, Vector3(0, -h + 0.083, 0), Vector3(0.63, 0.046, 0.032), IVORY)
		else:
			_board(c, hang, Vector3(0, -0.111, 0), Vector3(0.71, 0.20, 0.032), col)
		for side: float in [-1.0, 1.0]:
			_board(c, hang, Vector3(side * 0.185, 0.004, 0), Vector3(0.04, 0.079, 0.047), WOOD)


static func gate(c: WorldCell, b: Basis, center: Vector3) -> void:
	# Folhas recolhidas para dentro do quintal. O vão do caminho mede 3,6 m.
	for side: float in [-1.0, 1.0]:
		var hinge := center + b.x * (1.8 * side)
		var free := hinge - b.z * 1.67 + b.x * (side * 0.34)
		hinge.y = c._ground(hinge.x, hinge.z)
		free.y = c._ground(free.x, free.z)
		var dz := (free - hinge).normalized()
		var dx := UP.cross(dz).normalized()
		var frame := Transform3D(Basis(dx, dz.cross(dx), dz), free.lerp(hinge, 0.5))
		for k in 3:
			_board(c, frame, Vector3(0, 0.23 + k * 0.42, 0), Vector3(0.055, 0.103, 1.76), WOOD)
		for bar: float in [-0.78, 0.78]:
			_board(c, frame, Vector3(0, 0.65, bar), Vector3(0.084, 1.12, 0.11), WOOD.darkened(0.22))
		var brace := frame * Transform3D(Basis(Vector3.RIGHT, -0.49), Vector3(0.06, 0.65, 0))
		_board(c, brace, Vector3.ZERO, Vector3(0.05, 0.084, 1.79), WOOD.lightened(0.09))


static func canoe(c: WorldCell, pos: Vector3, b: Basis, length: float, paint: Color) -> void:
	# A proa sobe e afina mais que a popa. A largura das bancadas acompanha o costado.
	var half := length * 0.5
	var bow := pos + b.z * half
	var stern := pos - b.z * half
	if c._other_road_near(stern, bow, -1, 1.35):
		return
	var slope := atan2(c._ground(stern.x, stern.z) - c._ground(bow.x, bow.z), length)
	if absf(slope) > 0.23:
		return
	var f := Transform3D(b * Basis(Vector3.RIGHT, slope), pos)
	var g := c.facades
	var previous := PackedVector3Array()
	var bands := [WOOD, IVORY, paint, paint.darkened(0.32), paint.darkened(0.32), paint, IVORY, WOOD]
	for i in 13:
		var r := float(i) / 6.0 - 1.0
		var width := 0.61 - (0.57 if r > 0 else 0.35) * r * r
		var sheer := (0.27 if r > 0 else 0.15) * r * r
		var section := PackedVector3Array()
		for k in 9:
			var side := signf(k - 4)
			var v := absi(k - 4)
			var x := width * float([0.0, 0.63, 0.95, 1.0, 0.93][v]) * side
			var y := float([-0.058, 0.045, 0.409, 0.508, 0.515][v]) + sheer
			section.append(f * Vector3(x, y, r * half))
		if i == 0 or i == 12:
			var n := f.basis.z * signf(r)
			# Tampas da popa e da proa, inclusive a face interna.
			for face: float in [-1.0, 1.0]:
				var base := g.vert(f * Vector3(0, 0.27 + sheer, r * half), n * face, WOOD, Vector2.ZERO, T)
				for k in 9:
					g.vert(section[k], n * face, paint, Vector2.RIGHT, T)
				for k in 9:
					g._tri_face(base, base + k + 1, base + (k + 1) % 9 + 1, n * face)
		if i > 0:
			for k in 8:
				var a := previous[k]
				var e := previous[k + 1]
				var h := section[k]
				var n := (e - a).cross(h - a).normalized()
				g.quad(a, e, section[k + 1], h, n, bands[k], Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN, T)
				g.quad(a, e, section[k + 1], h, -n, WOOD, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN, T)
		if i in [3, 6, 9]:
			_board(c, f, Vector3(0, 0.4 + sheer, r * half), Vector3(width * 1.90, 0.067, 0.25), WOOD.lightened(0.24))
		previous = section
	# Remo preso às bancadas.
	_board(c, f, Vector3(0.13, 0.54, 0.24), Vector3(0.055, 0.055, 2.36), WOOD)
	_board(c, f, Vector3(0.13, 0.54, 1.22), Vector3(0.2, 0.056, 0.49), IVORY)
	c.boxes.append([f.translated_local(Vector3(0, 0.35, 0)), Vector3(1.3, 0.7, length)])


static func fishing_net(c: WorldCell, f: Transform3D) -> void:
	# Rede secando nos ganchos da lateral do quiosque da vila de pesca.
	for k in 13:
		var u := (k - 6) / 6.0
		var y := 2.36 - 0.43 * (1.0 - u * u)
		var p := f * Vector3(2.63, y, u * 1.41)
		var end := f * Vector3(2.79, y - 1.48, u * 1.12)
		c._wire_seg(p, end, METAL, 0.02, 0.01)
		if k % 2 == 0:
			c.facades.cyl(p - UP * 0.09, 0.069, 0.17, 8, IVORY if k % 4 else Color("#e77244"), T)
		if k == 0 or k == 12:
			_board(c, f, Vector3(2.56, y, u * 1.41), Vector3(0.19, 0.07, 0.07), WOOD)
	for k in 9:
		var t := k / 8.0
		var p := Vector3(2.63 + 0.16 * t, 2.36 - t * 1.48, 1.41 - 0.29 * t)
		c._wire_seg(f * p, f * Vector3(p.x, p.y, -p.z), IVORY if k == 0 else METAL, 0.43, 0.012)


static func driftwood(c: WorldCell, base: Vector3, yaw: float, length: float) -> void:
	var b := Basis(UP, yaw)
	if c._other_road_near(base - b.z * length * 0.5, base + b.z * length * 0.5, -1, 1.0):
		return
	var g := c.facades
	var last := PackedVector3Array()
	var center := base
	for i in 6:
		var t := float(i) / 5.0
		var radius := lerpf(0.219, 0.112, t)
		center = base + b * Vector3(sin(i * 1.62) * 0.11, 0, length * (t - 0.5))
		center.y = c._ground(center.x, center.z) + radius * 0.61
		var ring := PackedVector3Array()
		for k in 8:
			var a := k * TAU / 8.0
			ring.append(center + (b.x * cos(a) + UP * sin(a)) * radius)
		if i == 0 or i == 5:
			var n := b.z if i else -b.z
			var hub := g.vert(center, n, WOOD, Vector2.ZERO, T)
			for p in ring:
				g.vert(p, n, IVORY.darkened(0.27), Vector2.RIGHT, T)
			for k in 8:
				g._tri_face(hub, hub + k + 1, hub + (k + 1) % 8 + 1, n)
		if i > 0:
			for k in 8:
				var j := (k + 1) % 8
				var n := ((ring[k] + ring[j]) * 0.5 - center).normalized()
				var hue := Color("#8e7760").lightened(0.18 * absf(sin(k * 4.5)))
				g.quad(last[k], last[j], ring[j], ring[k], n, hue, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN, T)
		if i == 2 or i == 4:
			var joint := Transform3D(b * Basis(Vector3.BACK, -0.96 if i == 2 else 0.83), center)
			_board(c, joint, Vector3(0, 0.28, 0), Vector3(0.11, 0.56, 0.11), Color("#876d55"))
		last = ring
