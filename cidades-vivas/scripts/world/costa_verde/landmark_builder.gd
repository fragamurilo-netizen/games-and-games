class_name LandmarkBuilder
extends RefCounted
## A forma dos marcos do mapa (os lugares com nome do mundo.json; regras em data/world/marcos.json
## e o lugar exato escolhido pela Wilds): plataforma de petróleo no mar, farol, a queda grande da
## cachoeira com mirante, mosteiro com claustro, observatório com cúpulas, mirante de rio, ponte
## inacabada com guindaste largado, aldeia, garimpo abandonado, pista de terra com hangar, posto de
## estrada, motel de beira de rodovia, curva perigosa e praça de pedágio.
## Roda na thread da célula, como a WildBuilder: só escreve nos buffers da WorldCell.

const C = preload("res://scripts/world/costa_verde/world_cell.gd")

const CONCRETE := Color("#a7a399")
const STEEL := Color("#6f7477")
const RUST := Color("#7a4a2e")
const WHITE := Color("#eeeae0")
const YELLOW := Color("#e2b33c")
const DARK := Color("#2a2b2d")


static func reserve(c: WorldCell, s: Dictionary) -> void:
	## Chão ocupado (sem árvore em cima da obra).
	var x: float = s["x"]
	var z: float = s["z"]
	var rr: float = s["r"]
	match String(s["modelo"]):
		"veu", "curva", "pedagio":
			pass
		"pista":
			c._occ_rect(x, z, float(s["meia_largura"]) * 2.0 + 8.0, float(s["meio"]) * 2.0 + 30.0, s["rot"])
		"ponte_inacabada":
			c._occ_rect(x, z, 30.0, 30.0, s["rot"])
		"aldeia":
			c._occ_rect(x, z, rr * 2.0 + 12.0, rr * 2.0 + 12.0, s["rot"])
		_:
			# clareira com folga: árvore alta na borda tapa a obra vista de cima
			c._occ_rect(x, z, rr * 2.0 + 28.0, rr * 2.0 + 28.0, s["rot"])


static func per_cell(c: WorldCell, s: Dictionary) -> void:
	## Partes que cruzam várias células e são desenhadas em cada uma (o chão da pista).
	if String(s["modelo"]) == "pista":
		var u := Vector2(float(s["eixo"][0]), float(s["eixo"][1]))
		var mid := Vector2(s["x"], s["z"])
		var hl: float = s["meio"]
		_dirt_band(c, mid - u * hl, mid + u * hl, float(s["meia_largura"]), Color("#8a6b4c"))


static func build(c: WorldCell, s: Dictionary, r: RandomNumberGenerator) -> void:
	match String(s["modelo"]):
		"plataforma":
			_platform(c, s, r)
		"farol":
			_lighthouse(c, s, r)
		"veu":
			_great_fall(c, s, r)
		"mosteiro":
			_monastery(c, s, r)
		"observatorio":
			_observatory(c, s, r)
		"mirante_rio":
			_river_deck(c, s, r)
		"ponte_inacabada":
			_unfinished_bridge(c, s, r)
		"aldeia":
			_village(c, s, r)
		"garimpo":
			_mining_camp(c, s, r)
		"pista":
			_airstrip(c, s, r)
		"posto_estrada":
			_truck_stop(c, s, r)
		"motel":
			_motel(c, s, r)
		"curva":
			_dangerous_curve(c, s, r)
		"pedagio":
			_toll_plaza(c, s, r)


# ------------------------------------------------------------------ peças

static func _frame(s: Dictionary) -> Transform3D:
	## Origem do marco (no chão aplainado), com a frente (+Z) virada para quem chega.
	return Transform3D(Basis(Vector3.UP, float(s["rot"])), Vector3(s["x"], float(s.get("y", 0.0)), s["z"]))


static func _seed(s: Dictionary) -> float:
	return fmod(float(s["semente"]) * 0.137, 1.0) * 0.9


static func _beam(buf: GeoBuf, a: Vector3, b: Vector3, t: float, col: Color, st: int, seed_v := 0.3) -> void:
	## Viga de seção quadrada t de a até b.
	var d := b - a
	var L := d.length()
	if L < 0.01:
		return
	var zz := d / L
	var up := Vector3.UP if absf(zz.y) < 0.95 else Vector3.RIGHT
	var xx := up.cross(zz).normalized()
	var yy := zz.cross(xx)
	buf.box(Transform3D(Basis(xx, yy, zz), (a + b) * 0.5), Vector3(t, t, L), col, st, st, seed_v)


static func _cyl(buf: GeoBuf, base: Vector3, r: float, height: float, segs: int, col: Color, t2: Vector2, cap := true) -> void:
	## Cilindro sem janelas desenhadas (o shader só abre janela em parede de 2 m ou mais).
	buf.cyl(base, r, height, segs, Color(col, 0.01), t2, cap)


static func _solid(c: WorldCell, xf: Transform3D, size: Vector3, col: Color, side: int, top: int, seed_v: float, ground := 0.0, front := -1) -> void:
	## Caixa com colisão.
	c.facades.box(xf, size, col, side, top, seed_v, ground, true, front)
	c.boxes.append([xf, size])


static func _rail(c: WorldCell, a: Vector3, b: Vector3, h: float, col: Color, st := C.S_METAL) -> void:
	## Guarda-corpo: montantes a cada ~1,8 m, corrimão e travessa do meio.
	var L := a.distance_to(b)
	var n := maxi(1, int(ceil(L / 1.8)))
	for k in n + 1:
		var p := a.lerp(b, float(k) / n)
		_beam(c.structs, p, p + Vector3(0, h, 0), 0.06, col, st)
	_beam(c.structs, a + Vector3(0, h, 0), b + Vector3(0, h, 0), 0.07, col, st)
	_beam(c.structs, a + Vector3(0, h * 0.5, 0), b + Vector3(0, h * 0.5, 0), 0.04, col, st)


static func _lattice(c: WorldCell, base: Vector3, basis: Basis, w0: float, w1: float, h: float, step: float, col: Color, t := 0.2) -> void:
	## Torre de treliça de base quadrada w0 que afina até w1 no alto.
	var n := maxi(1, int(ceil(h / step)))
	var corner := func(k: int, y: float) -> Vector3:
		var ww := lerpf(w0, w1, y / h) * 0.5
		var sx := -1.0 if k == 0 or k == 3 else 1.0
		var sz := -1.0 if k < 2 else 1.0
		return base + basis * Vector3(sx * ww, y, sz * ww)
	for k in 4:
		_beam(c.structs, corner.call(k, 0.0), corner.call(k, h), t, col, C.S_METAL)
	for i in n:
		var y0 := h * i / n
		var y1 := h * (i + 1) / n
		for k in 4:
			var k2 := (k + 1) % 4
			_beam(c.structs, corner.call(k, y1), corner.call(k2, y1), t * 0.6, col, C.S_METAL)
			_beam(c.structs, corner.call(k, y0), corner.call(k2, y1) if i % 2 == 0 else corner.call(k, y1), t * 0.45, col, C.S_METAL)
			if i % 2 == 1:
				_beam(c.structs, corner.call(k2, y0), corner.call(k, y1), t * 0.45, col, C.S_METAL)


static func _dirt_band(c: WorldCell, a: Vector2, b: Vector2, hw: float, col: Color) -> void:
	## Faixa de terra batida (pista, pátio) de a até b, na parte que cai nesta célula.
	var cell := Rect2(c.ox - 4.0, c.oz - 4.0, C.CELL + 8.0, C.CELL + 8.0)
	var L := a.distance_to(b)
	var dir := (b - a) / maxf(L, 0.01)
	var side := Vector2(-dir.y, dir.x)
	var n := maxi(1, int(ceil(L / 4.0)))
	var lanes := maxi(1, int(ceil(hw * 2.0 / 4.0)))
	for k in n:
		var p0 := a + dir * (L * k / n)
		var p1 := a + dir * (L * (k + 1) / n)
		if not cell.has_point((p0 + p1) * 0.5):
			continue
		for j in lanes:
			var s0 := -hw + hw * 2.0 * j / lanes
			var s1 := -hw + hw * 2.0 * (j + 1) / lanes
			var q := [p0 + side * s0, p1 + side * s0, p1 + side * s1, p0 + side * s1]
			var v: Array = []
			for e: Vector2 in q:
				v.append(Vector3(e.x, c._ground(e.x, e.y) + 0.05, e.y))
				c._occ_mark(e.x, e.y)
			var shade := col.darkened(0.06 * sin(p0.x * 0.31 + p0.y * 0.17 + j))
			c.trails_buf.quad(v[0], v[1], v[2], v[3], Vector3.UP, shade, Vector2(s0, 0), Vector2(s0, 4), Vector2(s1, 4), Vector2(s1, 0), Vector2(0, 0))


static func _lamp(c: WorldCell, p: Vector3, col := Color("#ffd89a"), lit := true) -> void:
	c.structs.box(Transform3D(Basis.IDENTITY, p), Vector3(0.35, 0.25, 0.35), col, C.S_GLOW, C.S_GLOW, 0.5)
	if lit:
		c.lights.append(p)


static func _truck(c: WorldCell, xf: Transform3D, col: Color, trailer: Color, r: RandomNumberGenerator) -> void:
	## Carreta estacionada (cavalo e baú), para cenário.
	var cab := xf * Transform3D(Basis.IDENTITY, Vector3(0, 1.9, 6.6))
	_solid(c, cab, Vector3(2.5, 2.6, 2.6), col, C.S_METAL, C.S_METAL, 0.2)
	c.facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(0, 2.45, 7.92)), Vector3(2.2, 1.0, 0.05), Color("#26333a"), C.S_PLAIN, C.S_PLAIN, 0.2)
	c.facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.95, 7.95)), Vector3(2.4, 0.5, 0.12), Color("#c9c9c4"), C.S_METAL, C.S_METAL, 0.2)
	var box_len := r.randf_range(11.0, 13.5)
	var tr := xf * Transform3D(Basis.IDENTITY, Vector3(0, 2.55, 5.0 - box_len * 0.5 - 0.3))
	_solid(c, tr, Vector3(2.55, 3.0, box_len), trailer, C.S_CONTAINER if r.randf() < 0.5 else C.S_METAL, C.S_METAL, r.randf())
	for zz: float in [7.0, 4.4, 3.2, 5.0 - box_len + 2.2, 5.0 - box_len + 1.0]:
		for sx: float in [-1.0, 1.0]:
			var wp := xf * Vector3(sx * 1.12, 0.0, zz)
			var wb := xf.basis * Basis(Vector3.FORWARD, PI * 0.5)
			c.structs.box(Transform3D(wb, wp + Vector3(0, 0.5, 0)), Vector3(1.0, 0.3, 1.0), Color("#1d1d1e"), C.S_PLAIN, C.S_PLAIN, 0.1)


# ------------------------------------------------------------------ plataforma de petróleo

static func _platform(c: WorldCell, s: Dictionary, r: RandomNumberGenerator) -> void:
	var b := Basis(Vector3.UP, float(s["semente"]) * 0.01)
	var sea: float = c.data.sea_level
	var o := Vector3(s["x"], sea, s["z"])
	var sd := _seed(s)
	var floor_y := c._ground(o.x, o.z)
	var deck1 := sea + 22.0
	var deck2 := sea + 30.0
	var hx := 18.0
	var hz := 15.0
	var legcol := Color("#d6c43a")
	# jaqueta: quatro pernas e contraventamento acima e um pouco abaixo d'água
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var lp := o + b * Vector3(sx * hx, 0, sz * hz)
			_cyl(c.structs, Vector3(lp.x, floor_y, lp.z), 1.7, deck1 - floor_y, 12, legcol, Vector2(C.S_METAL, 0.4), false)
			c.boxes.append([Transform3D(b, Vector3(lp.x, sea + 10.0, lp.z)), Vector3(3.2, 24.0, 3.2)])
	for lvl: float in [sea - 6.0, sea + 4.0, sea + 13.0]:
		for k in 4:
			var ca := [Vector3(-hx, 0, -hz), Vector3(hx, 0, -hz), Vector3(hx, 0, hz), Vector3(-hx, 0, hz)]
			var a: Vector3 = o + b * (ca[k] as Vector3)
			var e: Vector3 = o + b * (ca[(k + 1) % 4] as Vector3)
			a.y = lvl
			e.y = lvl
			_beam(c.structs, a, e, 0.8, legcol, C.S_METAL)
			_beam(c.structs, a, e + Vector3(0, 9.0, 0) if lvl < sea + 13.0 else e, 0.55, legcol, C.S_METAL)
	# convés de baixo e de cima
	_solid(c, Transform3D(b, o + Vector3(0, deck1 - sea, 0)), Vector3(hx * 2.0 + 8.0, 1.4, hz * 2.0 + 8.0), Color("#8d8f8a"), C.S_METAL, C.S_GRID, sd)
	_solid(c, Transform3D(b, o + b * Vector3(-3.0, deck2 - sea, -2.0)), Vector3(hx * 2.0, 1.2, hz * 2.0), Color("#8d8f8a"), C.S_METAL, C.S_GRID, sd)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_cyl(c.structs, o + b * Vector3(sx * (hx - 2.0) - 3.0, deck1 - sea, sz * (hz - 2.0) - 2.0), 0.6, deck2 - deck1, 8, legcol, Vector2(C.S_METAL, sd))
	# módulos de processo (tubulação e tanques) no convés de baixo
	for k in 5:
		var q := o + b * Vector3(-hx + 4.0 + k * 7.0, deck1 - sea + 0.7, hz + 1.5)
		_cyl(c.structs, q, 1.3, 5.5, 10, Color("#c9c9c2") if k % 2 == 0 else Color("#3f6f8f"), Vector2(C.S_METAL, sd))
	for k in 6:
		var y := deck1 - sea + 1.6 + k * 0.7
		_beam(c.structs, o + b * Vector3(-hx - 3.0, y, hz + 3.6), o + b * Vector3(hx + 3.0, y, hz + 3.6), 0.35, Color("#b9b8b0") if k % 2 == 0 else Color("#7c3b2c"), C.S_METAL)
	# acomodações: bloco branco de quatro andares com janelas
	var acc := Transform3D(b, o + b * Vector3(hx - 6.0, deck2 - sea + 6.6, -hz + 7.0))
	_solid(c, acc, Vector3(12.0, 12.0, 12.0), Color("#efeee8"), C.S_PLASTER, C.S_LAJE, sd, deck2 + 0.6, C.S_PLASTER + C.FRONT)
	c.facades.box(acc * Transform3D(Basis.IDENTITY, Vector3(0, 6.2, 0)), Vector3(12.6, 0.4, 12.6), Color("#e06a1c"), C.S_PLAIN, C.S_PLAIN, sd)
	# heliponto em balanço sobre as acomodações
	var hp := o + b * Vector3(hx + 5.0, deck2 - sea + 13.5, -hz + 7.0)
	_cyl(c.structs, hp, 11.0, 0.6, 8, Color("#3d4a43"), Vector2(C.S_PLAIN, sd))
	c.boxes.append([Transform3D(b, hp + Vector3(0, 0.3, 0)), Vector3(18.0, 0.6, 18.0)])
	for k in 3:
		var hb := Basis(Vector3.UP, float(s["semente"]) * 0.01)
		var off := [Vector3(-1.6, 0.65, 0), Vector3(1.6, 0.65, 0), Vector3(0, 0.65, 0)]
		var sz := [Vector3(0.6, 0.05, 5.0), Vector3(0.6, 0.05, 5.0), Vector3(3.2, 0.05, 0.6)]
		c.structs.box(Transform3D(hb, hp + hb * (off[k] as Vector3)), sz[k], YELLOW, C.S_PLAIN, C.S_PLAIN, sd)
	for k in 4:
		var a := k * PI * 0.5 + PI * 0.25
		_beam(c.structs, hp + Vector3(cos(a) * 8.0, 0, sin(a) * 8.0), o + b * Vector3(hx - 1.0, deck2 - sea + 1.0, -hz + 7.0 + (k - 1.5) * 3.0), 0.4, STEEL, C.S_METAL)
	# torre de perfuração (treliça) e tocha na ponta do braço
	_lattice(c, o + b * Vector3(-hx + 8.0, deck2 - sea + 0.6, -hz + 8.0), b, 9.0, 2.6, 42.0, 4.2, Color("#d9d2c2"), 0.32)
	c.facades.box(Transform3D(b, o + b * Vector3(-hx + 8.0, deck2 - sea + 3.0, -hz + 8.0)), Vector3(10.0, 4.0, 10.0), Color("#c45a2a"), C.S_METAL, C.S_METAL, sd)
	var boom_a := o + b * Vector3(-hx - 2.0, deck1 - sea + 2.0, 0)
	var boom_e := o + b * Vector3(-hx - 30.0, deck1 - sea + 26.0, 0)
	for k in 3:
		var off2 := [Vector3(0, 0, -1.2), Vector3(0, 0, 1.2), Vector3(0, 1.8, 0)]
		_beam(c.structs, boom_a + b * (off2[k] as Vector3), boom_e + b * (off2[k] as Vector3) * 0.4, 0.35, STEEL, C.S_METAL)
	for k in 8:
		var t0 := k / 8.0
		_beam(c.structs, boom_a.lerp(boom_e, t0) + b * Vector3(0, 0, -1.2 * (1.0 - t0 * 0.6)), boom_a.lerp(boom_e, t0 + 0.125) + b * Vector3(0, 1.8 * (1.0 - t0 * 0.6), 0), 0.2, STEEL, C.S_METAL)
	_cyl(c.structs, boom_e, 0.5, 2.5, 8, Color("#ff8a2a"), Vector2(C.S_GLOW, 0.5))
	c.fires.append(boom_e + Vector3(0, 2.6, 0))
	# guindastes de pedestal
	for k in 2:
		var cp := o + b * Vector3(hx - 4.0 if k == 0 else -hx + 18.0, deck2 - sea + 0.6, hz - 3.0 if k == 0 else -hz + 2.0)
		_cyl(c.structs, cp, 1.2, 6.0, 10, YELLOW, Vector2(C.S_METAL, sd))
		var cab := Transform3D(b * Basis(Vector3.UP, 0.8 + k * 2.2), cp + Vector3(0, 7.0, 0))
		c.facades.box(cab, Vector3(3.0, 2.5, 3.6), YELLOW, C.S_METAL, C.S_METAL, sd)
		_beam(c.structs, cab * Vector3(0, 0, 1.5), cab * Vector3(0, 14.0, 20.0), 0.7, YELLOW, C.S_METAL)
		_beam(c.structs, cab * Vector3(0, 2.0, -1.0), cab * Vector3(0, 14.0, 20.0), 0.08, DARK, C.S_METAL)
	# baleeiras laranja nos turcos
	for k in 3:
		var lb := Transform3D(b, o + b * Vector3(-6.0 + k * 7.0, deck1 - sea + 3.5, -hz - 5.0))
		c.facades.box(lb, Vector3(6.0, 2.4, 2.6), Color("#f06a17"), C.S_PLAIN, C.S_PLAIN, sd)
	# guarda-corpo e luzes nos cantos
	for k in 4:
		var ca := [Vector3(-hx - 4.0, 0, -hz - 4.0), Vector3(hx + 4.0, 0, -hz - 4.0), Vector3(hx + 4.0, 0, hz + 4.0), Vector3(-hx - 4.0, 0, hz + 4.0)]
		var a: Vector3 = o + b * (ca[k] as Vector3) + Vector3(0, deck1 - sea + 0.7, 0)
		var e: Vector3 = o + b * (ca[(k + 1) % 4] as Vector3) + Vector3(0, deck1 - sea + 0.7, 0)
		_rail(c, a, e, 1.1, Color("#d6c43a"))
		_lamp(c, a + Vector3(0, 4.0, 0), Color("#ffcf7a"), k % 2 == 0)


# ------------------------------------------------------------------ farol

static func _lighthouse(c: WorldCell, s: Dictionary, r: RandomNumberGenerator) -> void:
	var xf := _frame(s)
	var b := xf.basis
	var o := xf.origin
	var sd := _seed(s)
	var red := Color("#b8352b")
	# base de pedra
	_cyl(c.structs, o + Vector3(0, -1.0, 0), 4.2, 1.6, 16, Color("#8c857a"), Vector2(C.S_STONE, sd))
	# torre em faixas brancas e vermelhas, afinando
	var y := 0.6
	var n := 8
	for k in n:
		var rr := lerpf(3.3, 2.2, float(k) / n)
		_cyl(c.structs, o + Vector3(0, y, 0), rr, 3.3, 16, WHITE if k % 2 == 0 else red, Vector2(C.S_PLASTER, sd), k == n - 1)
		y += 3.3
	c.boxes.append([Transform3D(Basis.IDENTITY, o + Vector3(0, y * 0.5, 0)), Vector3(5.0, y, 5.0)])
	# porta e janelinhas da escada
	c.facades.box(Transform3D(b, o + b * Vector3(0, 1.7, 3.25)), Vector3(1.2, 2.2, 0.2), Color("#3e5a6b"), C.S_WOOD, C.S_WOOD, sd)
	for k in 4:
		var wy := 5.0 + k * 5.6
		var rr := lerpf(3.3, 2.2, wy / y) + 0.04
		var a := float(k) * 1.7
		c.facades.box(Transform3D(Basis(Vector3.UP, a), o + Vector3(sin(a) * rr, wy, cos(a) * rr)), Vector3(0.5, 0.9, 0.1), DARK, C.S_PLAIN, C.S_PLAIN, sd)
	# varanda, lanterna de vidro, lâmpada e cúpula
	_cyl(c.structs, o + Vector3(0, y, 0), 3.0, 0.35, 16, DARK, Vector2(C.S_METAL, sd))
	for k in 16:
		var a := TAU * k / 16.0
		var a2 := TAU * (k + 1) / 16.0
		var p0 := o + Vector3(cos(a) * 2.9, y + 0.35, sin(a) * 2.9)
		var p1 := o + Vector3(cos(a2) * 2.9, y + 0.35, sin(a2) * 2.9)
		_beam(c.structs, p0, p0 + Vector3(0, 1.0, 0), 0.05, DARK, C.S_METAL)
		_beam(c.structs, p0 + Vector3(0, 1.0, 0), p1 + Vector3(0, 1.0, 0), 0.06, DARK, C.S_METAL)
	_cyl(c.structs, o + Vector3(0, y + 0.35, 0), 1.55, 2.8, 12, Color("#9fc4cf"), Vector2(C.S_PLAIN, sd), false)
	_cyl(c.structs, o + Vector3(0, y + 0.9, 0), 0.75, 1.4, 10, Color("#ffe7a3"), Vector2(C.S_GLOW, 0.5))
	var cy := y + 3.15
	for k in 5:
		_cyl(c.structs, o + Vector3(0, cy + k * 0.35, 0), lerpf(1.8, 0.25, k / 4.0), 0.36, 12, Color("#2f4a3c"), Vector2(C.S_METAL, sd))
	c.lights.append(o + Vector3(0, y + 1.6, 0))
	# casa do faroleiro e muro baixo
	var house := xf * Transform3D(Basis.IDENTITY, Vector3(7.5, 1.5, -1.0))
	_solid(c, house, Vector3(6.0, 3.0, 8.0), WHITE, C.S_PLASTER, C.S_LAJE, sd, o.y, C.S_PLASTER + C.FRONT)
	c.facades.gable(house * Transform3D(Basis.IDENTITY, Vector3(0, 1.5, 0)), 6.0, 8.0, 1.6, 0.4, red.darkened(0.2), C.S_TELHA, sd)
	for k in 4:
		var ca := [Vector3(-12, 0, -11), Vector3(12, 0, -11), Vector3(12, 0, 11), Vector3(-12, 0, 11)]
		var a: Vector3 = ca[k]
		var e: Vector3 = ca[(k + 1) % 4]
		if k == 2:
			# portão na frente
			_solid(c, xf * Transform3D(Basis.IDENTITY, Vector3(7.0, 0.5, 11)), Vector3(10.0, 1.0, 0.4), WHITE, C.S_MURO, C.S_MURO, sd, o.y)
			_solid(c, xf * Transform3D(Basis.IDENTITY, Vector3(-7.0, 0.5, 11)), Vector3(10.0, 1.0, 0.4), WHITE, C.S_MURO, C.S_MURO, sd, o.y)
			continue
		var m := (a + e) * 0.5
		var L := a.distance_to(e)
		_solid(c, xf * Transform3D(Basis(Vector3.UP, 0.0 if k % 2 == 0 else PI * 0.5), m + Vector3(0, 0.5, 0)), Vector3(L, 1.0, 0.4), WHITE, C.S_MURO, C.S_MURO, sd, o.y)
	for k in 7:
		var a := r.randf() * TAU
		WildBuilder._rock(c, WildBuilder._g(c, o + Vector3(cos(a), 0, sin(a)) * r.randf_range(14.0, 22.0)), Vector3(2.2, 1.4, 1.8) * r.randf_range(0.7, 1.6), a)


# ------------------------------------------------------------------ cachoeira Véu da Noiva

static func _great_fall(c: WorldCell, s: Dictionary, r: RandomNumberGenerator) -> void:
	WildBuilder._waterfall(c, s, r)
	if not s.has("mirante"):
		return
	var lk := Vector2(float(s["mirante"][0]), float(s["mirante"][1]))
	var top := Vector3(float(s["topo"][0]), float(s["topo"][1]), float(s["topo"][2]))
	var p := WildBuilder._g(c, Vector3(lk.x, 0, lk.y))
	var toward := Vector3(top.x - p.x, 0, top.z - p.z).normalized()
	var b := Basis(Vector3.UP, atan2(toward.x, toward.z))
	var wood := Color("#6d4f35")
	var sd := _seed(s)
	# deque de madeira em balanço para a queda, com guarda-corpo e bancos
	var deck := Transform3D(b, p + b * Vector3(0, 0.35, 2.0))
	_solid(c, deck, Vector3(7.0, 0.2, 8.0), wood, C.S_WOOD, C.S_WOOD, sd)
	for sx: float in [-3.2, 3.2]:
		for sz: float in [-1.6, 2.0, 5.6]:
			var pp := p + b * Vector3(sx, 0.3, sz)
			_cyl(c.structs, Vector3(pp.x, c._ground(pp.x, pp.z) - 2.0, pp.z), 0.12, pp.y - c._ground(pp.x, pp.z) + 2.0, 6, wood.darkened(0.3), Vector2(C.S_WOOD, sd))
	var rc := [Vector3(-3.5, 0.45, -2.0), Vector3(-3.5, 0.45, 6.0), Vector3(3.5, 0.45, 6.0), Vector3(3.5, 0.45, -2.0)]
	for k in 3:
		_rail(c, p + b * (rc[k] as Vector3), p + b * (rc[k + 1] as Vector3), 1.1, wood, C.S_WOOD)
	c.boxes.append([Transform3D(b, p + b * Vector3(0, 1.0, 6.0)), Vector3(7.0, 1.2, 0.2)])
	for sx: float in [-1.6, 1.6]:
		c.facades.box(Transform3D(b, p + b * Vector3(sx, 0.85, -0.4)), Vector3(1.8, 0.08, 0.45), wood.lightened(0.1), C.S_WOOD, C.S_WOOD, sd)
	# placa de madeira na entrada do deque
	var pq := p + b * Vector3(-4.6, 0, -2.6)
	pq.y = c._ground(pq.x, pq.z)
	for sx: float in [-0.7, 0.7]:
		_beam(c.structs, pq + b * Vector3(sx, 0, 0), pq + b * Vector3(sx, 2.2, 0), 0.12, wood, C.S_WOOD)
	c.facades.box(Transform3D(b, pq + Vector3(0, 1.75, 0)), Vector3(1.8, 0.8, 0.08), Color("#8a6a45"), C.S_WOOD, C.S_WOOD, sd)
	# pedrona na borda do topo
	for k in 6:
		var a := r.randf() * TAU
		var q := top + Vector3(cos(a), 0, sin(a)) * r.randf_range(float(s["largura"]) * 0.55, float(s["largura"]) * 0.9)
		q.y = c._ground(q.x, q.z) - 0.4
		WildBuilder._rock(c, q, Vector3(3.2, 2.6, 2.8) * r.randf_range(0.8, 1.5), a)


# ------------------------------------------------------------------ mosteiro

static func _monastery(c: WorldCell, s: Dictionary, r: RandomNumberGenerator) -> void:
	var xf := _frame(s)
	var o := xf.origin
	var sd := _seed(s)
	var wall_c := Color("#ece5d6")
	var stone := Color("#9a8f7d")
	var roof := Color("#8f4a2f")
	var gy := o.y
	# embasamento de pedra para o terreno que cai
	c.facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(0, -1.4, -1.0)), Vector3(46.0, 2.8, 44.0), stone, C.S_STONE, C.S_STONE, sd, gy - 2.8)
	# igreja: nave, fachada com frontão e torre sineira
	var nave := xf * Transform3D(Basis.IDENTITY, Vector3(-9.0, 4.5, 4.0))
	_solid(c, nave, Vector3(10.0, 9.0, 20.0), wall_c, C.S_STONE, C.S_LAJE, 60.0 + sd, gy, C.S_STONE + C.FRONT)
	c.facades.gable(xf * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-9.0, 9.0, 4.0)), 20.0, 10.0, 3.4, 0.5, roof, C.S_TELHA, sd)
	c.facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(-9.0, 10.4, 14.05)), Vector3(10.0, 2.8, 0.4), wall_c, C.S_STONE, C.S_STONE, sd, gy)
	c.facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(-9.0, 12.2, 14.05)), Vector3(4.0, 1.0, 0.4), wall_c, C.S_STONE, C.S_STONE, sd, gy)
	# cruz no alto do frontão
	c.facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(-9.0, 13.6, 14.05)), Vector3(0.22, 1.8, 0.22), DARK, C.S_METAL, C.S_METAL, sd)
	c.facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(-9.0, 14.0, 14.05)), Vector3(1.0, 0.2, 0.22), DARK, C.S_METAL, C.S_METAL, sd)
	# portal e rosácea
	c.facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(-9.0, 1.9, 14.1)), Vector3(2.2, 3.8, 0.12), Color("#5a3a22"), C.S_WOOD, C.S_WOOD, sd)
	_cyl(c.structs, xf * Vector3(-9.0, 6.6, 14.0), 1.0, 0.3, 12, Color("#3b5c7a"), Vector2(C.S_GLASS, sd))
	# torre
	var tw := xf * Transform3D(Basis.IDENTITY, Vector3(-2.2, 10.0, 12.0))
	_solid(c, tw, Vector3(4.6, 20.0, 4.6), wall_c, C.S_STONE, C.S_LAJE, 60.0 + sd, gy)
	for k in 4:
		var a := k * PI * 0.5
		c.facades.box(tw * Transform3D(Basis(Vector3.UP, a), Basis(Vector3.UP, a) * Vector3(0, 6.6, 2.32)), Vector3(1.4, 2.4, 0.1), DARK, C.S_PLAIN, C.S_PLAIN, sd)
	c.facades.gable(tw * Transform3D(Basis.IDENTITY, Vector3(0, 10.0, 0)), 4.6, 4.6, 3.6, 0.4, roof.darkened(0.15), C.S_TELHA, sd, true)
	_cyl(c.structs, tw * Vector3(0, 5.6, 0), 0.7, 1.1, 10, Color("#8a6b3a"), Vector2(C.S_METAL, sd))
	# claustro: quatro alas de dois andares em volta do pátio, com arcada
	var cc := Vector3(9.0, 0, -3.0)
	var wings := [[Vector3(0, 0, -9.5), Vector3(24.0, 6.4, 5.0)], [Vector3(0, 0, 9.5), Vector3(24.0, 6.4, 5.0)],
		[Vector3(9.5, 0, 0), Vector3(5.0, 6.4, 14.0)], [Vector3(-9.5, 0, 0), Vector3(5.0, 6.4, 14.0)]]
	for wg: Array in wings:
		var wp: Vector3 = cc + (wg[0] as Vector3)
		var sz: Vector3 = wg[1]
		var wxf := xf * Transform3D(Basis.IDENTITY, wp + Vector3(0, sz.y * 0.5, 0))
		_solid(c, wxf, sz, wall_c, C.S_PLASTER, C.S_LAJE, 32.0 + fmod(sd + 0.3, 1.0), gy, C.S_PLASTER + C.FRONT)
		var rb := Basis.IDENTITY if sz.x > sz.z else Basis(Vector3.UP, PI * 0.5)
		c.facades.gable(xf * Transform3D(rb, wp + Vector3(0, sz.y, 0)), maxf(sz.x, sz.z), minf(sz.x, sz.z), 1.6, 0.5, roof, C.S_TELHA, sd)
	# arcada: colunas em volta do pátio e o alpendre
	var hx := 7.0 - 1.6
	var hz := 7.0 - 1.6
	for k in 4:
		var ca := [Vector3(-hx, 0, -hz), Vector3(hx, 0, -hz), Vector3(hx, 0, hz), Vector3(-hx, 0, hz)]
		var a: Vector3 = cc + (ca[k] as Vector3)
		var e: Vector3 = cc + (ca[(k + 1) % 4] as Vector3)
		var L := a.distance_to(e)
		var nn := int(L / 2.2)
		for j in nn + 1:
			var p := xf * a.lerp(e, float(j) / nn)
			_cyl(c.structs, p, 0.2, 3.0, 8, wall_c, Vector2(C.S_STONE, sd))
		var mid := (a + e) * 0.5
		var out := (mid - cc).normalized()
		var lb := Basis(Vector3.UP, atan2(out.x, out.z)) * Basis(Vector3.RIGHT, 0.32)
		c.facades.box(xf * Transform3D(lb, mid + out * 0.8 + Vector3(0, 3.4, 0)), Vector3(L + 3.2, 0.12, 2.4), roof, C.S_TELHA, C.S_TELHA, sd)
	# poço e cruzeiro no pátio, horta e cemiterinho atrás
	_cyl(c.structs, xf * (cc + Vector3(0, 0, 0)), 0.9, 0.9, 12, stone, Vector2(C.S_STONE, sd))
	_beam(c.structs, xf * (cc + Vector3(-0.8, 0.9, 0)), xf * (cc + Vector3(-0.8, 2.6, 0)), 0.12, Color("#5e4632"), C.S_WOOD)
	_beam(c.structs, xf * (cc + Vector3(0.8, 0.9, 0)), xf * (cc + Vector3(0.8, 2.6, 0)), 0.12, Color("#5e4632"), C.S_WOOD)
	_beam(c.structs, xf * (cc + Vector3(-0.9, 2.5, 0)), xf * (cc + Vector3(0.9, 2.5, 0)), 0.1, Color("#5e4632"), C.S_WOOD)
	for k in 4:
		var q := xf * (cc + Vector3(-3.5 + k * 2.3, 0, 3.2 if k % 2 == 0 else -3.2))
		c._plant("arbusto", q, 0.7)
	for row in 5:
		var q := xf * Vector3(-13.0 + row * 2.0, 0.1, -14.0)
		c.facades.box(Transform3D(xf.basis, q), Vector3(1.0, 0.25, 10.0), Color("#5a4632"), C.S_PLAIN, C.S_PLAIN, sd)
		for j in 4:
			c._plant("horta", xf * Vector3(-13.0 + row * 2.0, 0.2, -17.5 + j * 2.3), 0.8)
	for j in 3:
		for k in 4:
			var q := xf * Vector3(-1.0 + k * 1.6, 0, -16.5 + j * 2.0)
			_beam(c.structs, q, q + Vector3(0, 1.0, 0), 0.1, WHITE, C.S_PLASTER)
			_beam(c.structs, q + xf.basis * Vector3(-0.3, 0.72, 0), q + xf.basis * Vector3(0.3, 0.72, 0), 0.08, WHITE, C.S_PLASTER)
	# muro de pedra com portão em frente à igreja, adro e lampiões
	var H := 22.0
	var segs := [[Vector3(-H, 0, -H), Vector3(H, 0, -H)], [Vector3(H, 0, -H), Vector3(H, 0, H)],
		[Vector3(H, 0, H), Vector3(-5.6, 0, H)], [Vector3(-12.4, 0, H), Vector3(-H, 0, H)], [Vector3(-H, 0, H), Vector3(-H, 0, -H)]]
	for sg: Array in segs:
		var a: Vector3 = sg[0]
		var e: Vector3 = sg[1]
		var m := (a + e) * 0.5
		var L := a.distance_to(e)
		var wb := Basis(Vector3.UP, atan2(e.x - a.x, e.z - a.z) + PI * 0.5)
		_solid(c, xf * Transform3D(wb, m + Vector3(0, 1.3, 0)), Vector3(L + 0.5, 2.6, 0.6), stone, C.S_STONE, C.S_STONE, sd, gy)
	for sx: float in [-12.6, -5.4]:
		_solid(c, xf * Transform3D(Basis.IDENTITY, Vector3(sx, 1.8, H)), Vector3(1.0, 3.6, 1.0), stone, C.S_STONE, C.S_STONE, sd, gy)
		_lamp(c, xf * Vector3(sx, 3.9, H), Color("#ffd89a"), sx < -6.0)
	c.facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(-9.0, 3.8, H)), Vector3(8.2, 0.5, 0.8), stone, C.S_STONE, C.S_STONE, sd, gy)
	c.facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(-9.0, 0.06, 18.0)), Vector3(10.0, 0.12, 8.0), Color("#b9b1a2"), C.S_STONE, C.S_STONE, sd, gy)
	for k in 3:
		c._plant("mangueira" if k == 1 else "ipe_amarelo", xf * Vector3(14.0 - k * 4.0, 0, 16.5), 0.8)


# ------------------------------------------------------------------ observatório

static func _dome(c: WorldCell, base: Vector3, rr: float, col: Color, sd: float, slit_yaw: float) -> void:
	## Cúpula de anéis com a fenda de observação.
	var n := 6
	for k in n:
		var a0 := PI * 0.5 * k / n
		var a1 := PI * 0.5 * (k + 1) / n
		var y0 := sin(a0) * rr
		var y1 := sin(a1) * rr
		_cyl(c.structs, base + Vector3(0, y0, 0), cos(a0) * rr, y1 - y0, 20, col, Vector2(C.S_METAL, sd), k == n - 1)
	var sb := Basis(Vector3.UP, slit_yaw)
	for k in 5:
		var a := PI * 0.5 * (k + 0.5) / 5.0
		var p := base + sb * Vector3(0, sin(a) * rr, cos(a) * rr)
		c.structs.box(Transform3D(sb * Basis(Vector3.RIGHT, -a), p), Vector3(rr * 0.32, 0.05, rr * PI * 0.5 / 5.0 + 0.05), DARK, C.S_PLAIN, C.S_PLAIN, sd)


static func _observatory(c: WorldCell, s: Dictionary, r: RandomNumberGenerator) -> void:
	var xf := _frame(s)
	var o := xf.origin
	var sd := _seed(s)
	var gy := o.y
	c.facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(0, -1.0, -2.0)), Vector3(34.0, 2.0, 30.0), Color("#8c857a"), C.S_STONE, C.S_LAJE, sd, gy - 2.0)
	# cúpula grande sobre o tambor branco
	var big := xf * Vector3(-5.0, 0, -6.0)
	_cyl(c.structs, big, 7.2, 6.5, 20, WHITE, Vector2(C.S_PLASTER, sd))
	c.boxes.append([Transform3D(xf.basis, big + Vector3(0, 3.25, 0)), Vector3(12.0, 6.5, 12.0)])
	_dome(c, big + Vector3(0, 6.5, 0), 7.0, Color("#c9cdd0"), sd, float(s["rot"]) + 0.7)
	c.facades.box(Transform3D(xf.basis, big + xf.basis * Vector3(0, 1.2, 7.2)), Vector3(1.6, 2.4, 0.2), Color("#3e5a6b"), C.S_METAL, C.S_METAL, sd)
	# cúpula menor no anexo quadrado
	var small := xf * Transform3D(Basis.IDENTITY, Vector3(9.0, 2.2, -8.0))
	_solid(c, small, Vector3(8.0, 4.4, 8.0), WHITE, C.S_PLASTER, C.S_LAJE, sd, gy, C.S_PLASTER + C.FRONT)
	_dome(c, small.origin + Vector3(0, 2.2, 0), 3.4, Color("#c9cdd0"), sd, float(s["rot"]) - 1.1)
	# prédio de controle e alojamento
	var ctl := xf * Transform3D(Basis.IDENTITY, Vector3(4.0, 1.8, 5.0))
	_solid(c, ctl, Vector3(16.0, 3.6, 7.0), Color("#e6e3da"), C.S_PLASTER, C.S_LAJE, sd, gy, C.S_GLASS + C.FRONT)
	c.facades.box(ctl * Transform3D(Basis.IDENTITY, Vector3(0, 1.95, 0)), Vector3(16.6, 0.3, 7.6), Color("#9aa3a6"), C.S_PLAIN, C.S_PLAIN, sd)
	for k in 3:
		_beam(c.structs, ctl * Vector3(-6.0 + k * 2.0, 2.1, -2.0), ctl * Vector3(-6.0 + k * 2.0, 4.6 + k, -2.0), 0.06, STEEL, C.S_METAL)
	# mastro de rádio em treliça com luz vermelha no alto
	var mast := xf * Vector3(13.0, 0, 6.0)
	_lattice(c, mast, xf.basis, 1.4, 0.5, 24.0, 2.0, Color("#c9c9c2"), 0.12)
	c.structs.box(Transform3D(Basis.IDENTITY, mast + Vector3(0, 24.3, 0)), Vector3(0.4, 0.4, 0.4), Color("#ff2a1a"), C.S_GLOW, C.S_GLOW, 0.5)
	# estacionamento, cerca e caminho até as cúpulas
	c.facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(-5.0, 0.05, 9.5)), Vector3(14.0, 0.1, 6.0), Color("#77756f"), C.S_LAJE, C.S_LAJE, sd, gy)
	for k in 4:
		var ca := [Vector3(-16, 0, -15), Vector3(16, 0, -15), Vector3(16, 0, 13), Vector3(-16, 0, 13)]
		var a: Vector3 = xf * (ca[k] as Vector3)
		var e: Vector3 = xf * (ca[(k + 1) % 4] as Vector3)
		if k == 2:
			e = xf * Vector3(2.0, 0, 13)
		WildBuilder._wire_fence(c, WildBuilder._g(c, a), WildBuilder._g(c, e), sd)
	_lamp(c, xf * Vector3(-5.0, 3.2, 12.0), Color("#ffd89a"), true)
	for k in 5:
		var a := r.randf() * TAU
		WildBuilder._rock(c, WildBuilder._g(c, o + Vector3(cos(a), 0, sin(a)) * r.randf_range(19.0, 26.0)), Vector3(2.0, 1.4, 1.8) * r.randf_range(0.7, 1.5), a)


# ------------------------------------------------------------------ mirante do encontro dos rios

static func _river_deck(c: WorldCell, s: Dictionary, r: RandomNumberGenerator) -> void:
	var xf := _frame(s)
	var b := xf.basis
	var o := xf.origin
	var sd := _seed(s)
	var wood := Color("#7a5a3c")
	var water := float(s.get("agua", o.y - 2.0))
	var dy := maxf(o.y, water + 1.6) + 0.6
	# deque de palafita que avança sobre a água (frente = rio)
	var deck := Transform3D(b, Vector3(o.x, dy, o.z) + b * Vector3(0, 0, 7.0))
	_solid(c, deck, Vector3(9.0, 0.22, 18.0), wood, C.S_WOOD, C.S_WOOD, sd)
	for sx: float in [-4.2, 0.0, 4.2]:
		for k in 6:
			var pp := Vector3(o.x, 0, o.z) + b * Vector3(sx, 0, -1.5 + k * 3.4)
			var gy := minf(c._ground(pp.x, pp.z), water - 1.0)
			_cyl(c.structs, Vector3(pp.x, gy, pp.z), 0.14, dy - gy, 6, wood.darkened(0.35), Vector2(C.S_WOOD, sd))
	var rc := [Vector3(-4.5, 0.1, 0.0), Vector3(-4.5, 0.1, 16.0), Vector3(4.5, 0.1, 16.0), Vector3(4.5, 0.1, 0.0)]
	for k in 3:
		_rail(c, deck * (rc[k] as Vector3) - b * Vector3(0, 0, 7.0) + b * Vector3(0, 0, 0), deck * (rc[k + 1] as Vector3) - b * Vector3(0, 0, 7.0), 1.05, wood, C.S_WOOD)
	c.boxes.append([Transform3D(b, Vector3(o.x, dy + 0.6, o.z) + b * Vector3(0, 0, 16.0)), Vector3(9.0, 1.2, 0.2)])
	# quiosque coberto de palha no meio do deque, bancos e painel
	var kq := Vector3(o.x, dy, o.z) + b * Vector3(0, 0, 9.0)
	for sx: float in [-2.2, 2.2]:
		for sz: float in [-2.0, 2.0]:
			_cyl(c.structs, kq + b * Vector3(sx, 0, sz), 0.12, 2.6, 6, wood.darkened(0.2), Vector2(C.S_WOOD, sd))
	c.facades.gable(Transform3D(b, kq + Vector3(0, 2.6, 0)), 5.4, 5.0, 1.9, 0.6, Color("#b59a63"), C.S_PALHA, sd, true)
	for sz: float in [6.0, 12.0]:
		c.facades.box(Transform3D(b, Vector3(o.x, dy + 0.45, o.z) + b * Vector3(-3.6, 0, sz)), Vector3(0.45, 0.08, 2.0), wood.lightened(0.1), C.S_WOOD, C.S_WOOD, sd)
	var pn := Vector3(o.x, dy, o.z) + b * Vector3(3.2, 0, 1.0)
	_beam(c.structs, pn, pn + Vector3(0, 1.8, 0), 0.1, wood, C.S_WOOD)
	c.facades.box(Transform3D(b * Basis(Vector3.RIGHT, -0.4), pn + Vector3(0, 1.6, 0)), Vector3(1.4, 0.9, 0.06), Color("#3f5a3f"), C.S_PLAIN, C.S_PLAIN, sd)
	# escada do chão para o deque e canoas na margem
	var st := Vector3(o.x, 0, o.z) + b * Vector3(0, 0, -2.4)
	var sy := c._ground(st.x, st.z)
	var steps := maxi(1, int((dy - sy) / 0.2))
	for k in mini(steps, 12):
		var q := st + b * Vector3(0, 0, k * 0.2)
		c.facades.box(Transform3D(b, Vector3(q.x, sy + (k + 0.5) * (dy - sy) / steps, q.z)), Vector3(2.0, 0.12, 0.3), wood, C.S_WOOD, C.S_WOOD, sd)
	for k in 2:
		var cq := Vector3(o.x, 0, o.z) + b * Vector3(6.5 + k * 1.6, 0, 3.0 + k * 0.6)
		var cb := b * Basis(Vector3.UP, 0.25 - k * 0.4)
		c.facades.box(Transform3D(cb, Vector3(cq.x, maxf(c._ground(cq.x, cq.z), water) + 0.25, cq.z)), Vector3(0.9, 0.45, 5.2), Color("#6b4a2e") if k == 0 else Color("#2f5d6e"), C.S_WOOD, C.S_WOOD, sd)


# ------------------------------------------------------------------ ponte inacabada

static func _unfinished_bridge(c: WorldCell, s: Dictionary, r: RandomNumberGenerator) -> void:
	var xf := _frame(s)
	var b := xf.basis
	var o := xf.origin
	var sd := _seed(s)
	var deck_y: float = s["tabuleiro"]
	var water: float = s["agua"]
	var span: float = s["vao"]
	var dw := 13.0
	var gap := 42.0
	var n := maxi(3, int(span / gap))
	var built := maxi(2, int(n * 0.42))
	var conc := CONCRETE
	# cabeceira (encontro) na margem
	var ab := Transform3D(b, Vector3(o.x, (o.y + deck_y) * 0.5 - 1.0, o.z) + b * Vector3(0, 0, -4.0))
	_solid(c, ab, Vector3(dw + 2.0, deck_y - o.y + 2.0, 10.0), conc, C.S_PLAIN, C.S_LAJE, sd, o.y - 2.0)
	var ramp_len := 30.0
	for k in 6:
		var t0 := float(k) / 6.0
		var p := Vector3(o.x, 0, o.z) + b * Vector3(0, 0, -9.0 - (k + 0.5) * ramp_len / 6.0)
		var gy := c._ground(p.x, p.z)
		var yy := lerpf(deck_y, gy, t0 + 0.08)
		c.facades.box(Transform3D(b, Vector3(p.x, (yy + gy) * 0.5, p.z)), Vector3(dw, maxf(yy - gy, 0.3) + 0.4, ramp_len / 6.0 + 0.1), conc.darkened(0.05), C.S_PLAIN, C.S_LAJE, sd, gy)
	# pilares no rio: pares de colunas com travessa; os primeiros com tabuleiro em cima
	for i in range(1, n + 1):
		var p := Vector3(o.x, 0, o.z) + b * Vector3(0, 0, i * gap)
		var gy := minf(c._ground(p.x, p.z), water - 2.0)
		var full := i <= built + 3
		var top := deck_y - 1.6 if full else lerpf(water + 2.0, deck_y - 6.0, r.randf())
		if i > built + 5:
			top = water + r.randf_range(0.5, 3.0)
		for sx: float in [-4.2, 4.2]:
			var cp := p + b * Vector3(sx, 0, 0)
			_cyl(c.structs, Vector3(cp.x, gy, cp.z), 1.3, top - gy, 12, conc, Vector2(C.S_PLAIN, sd + 0.2))
			c.boxes.append([Transform3D(b, Vector3(cp.x, (gy + top) * 0.5, cp.z)), Vector3(2.4, top - gy, 2.4)])
			if not full or i == built + 3:
				# ferros de espera saindo do topo
				for k in 6:
					var rp := Vector3(cp.x, top, cp.z) + Vector3(cos(k * 1.05) * 0.9, 0, sin(k * 1.05) * 0.9)
					_beam(c.structs, rp, rp + Vector3(r.randf_range(-0.2, 0.2), r.randf_range(1.2, 2.4), r.randf_range(-0.2, 0.2)), 0.04, RUST, C.S_METAL)
		if full and i <= built + 3:
			_solid(c, Transform3D(b, Vector3(p.x, deck_y - 0.8, p.z)), Vector3(dw + 1.0, 1.6, 3.0), conc, C.S_PLAIN, C.S_PLAIN, sd)
		# tabuleiro (vigas e laje) até onde a obra chegou
		if i <= built:
			var mid := Vector3(o.x, deck_y + 0.4, o.z) + b * Vector3(0, 0, (i - 0.5) * gap)
			_solid(c, Transform3D(b, mid), Vector3(dw, 0.8, gap + 0.2), conc.lightened(0.04), C.S_PLAIN, C.S_LAJE, sd)
			for sx: float in [-4.5, -1.5, 1.5, 4.5]:
				c.facades.box(Transform3D(b, mid + b * Vector3(sx, -1.2, 0)), Vector3(0.8, 1.6, gap), conc.darkened(0.08), C.S_PLAIN, C.S_PLAIN, sd)
			# mureta New Jersey nas bordas
			for sx: float in [-dw * 0.5 + 0.25, dw * 0.5 - 0.25]:
				_solid(c, Transform3D(b, mid + b * Vector3(sx, 0.8, 0)), Vector3(0.5, 0.9, gap + 0.2), conc, C.S_PLAIN, C.S_PLAIN, sd)
	# ponta do tabuleiro cortada, com ferragem e fôrma de madeira pendurada
	var tip := Vector3(o.x, deck_y + 0.4, o.z) + b * Vector3(0, 0, built * gap)
	for k in 14:
		var sx := -dw * 0.5 + 0.5 + k * (dw - 1.0) / 13.0
		var a := tip + b * Vector3(sx, r.randf_range(-0.3, 0.3), 0)
		_beam(c.structs, a, a + b * Vector3(r.randf_range(-0.2, 0.2), r.randf_range(-1.4, 0.2), r.randf_range(1.0, 2.6)), 0.04, RUST, C.S_METAL)
	c.facades.box(Transform3D(b * Basis(Vector3.RIGHT, 0.5), tip + b * Vector3(-2.0, -1.8, 1.2)), Vector3(4.0, 0.06, 2.4), Color("#8a6a45"), C.S_WOOD, C.S_WOOD, sd)
	# barreira de concreto e placa na entrada da ponte
	for k in 4:
		var q := Vector3(o.x, deck_y + 0.45, o.z) + b * Vector3(-4.5 + k * 3.0, 0, 6.0)
		_solid(c, Transform3D(b * Basis(Vector3.UP, r.randf_range(-0.15, 0.15)), q), Vector3(2.4, 0.9, 0.6), Color("#c8c3b5") if k % 2 == 0 else Color("#c0392b"), C.S_PLAIN, C.S_PLAIN, sd)
	# guindaste de torre largado no tabuleiro
	var cr := Vector3(o.x, deck_y + 0.8, o.z) + b * Vector3(4.0, 0, maxf(built - 1.5, 1.0) * gap)
	_lattice(c, cr, b, 2.0, 2.0, 30.0, 2.5, Color("#c89b2c"), 0.18)
	var jib_b := Basis(Vector3.UP, float(s["rot"]) + 1.9)
	for k in 2:
		_beam(c.structs, cr + Vector3(0, 30.0 + k * 1.4, 0) - jib_b * Vector3(0, 0, 9.0), cr + Vector3(0, 30.0 + k * 1.4, 0) + jib_b * Vector3(0, 0, 32.0), 0.4, Color("#c89b2c"), C.S_METAL)
	c.facades.box(Transform3D(jib_b, cr + Vector3(0, 29.0, 0) - jib_b * Vector3(0, 0, 8.0)), Vector3(2.4, 2.0, 3.0), CONCRETE.darkened(0.2), C.S_PLAIN, C.S_PLAIN, sd)
	_beam(c.structs, cr + Vector3(0, 30.0, 0) + jib_b * Vector3(0, 0, 24.0), cr + Vector3(0, 8.0, 0) + jib_b * Vector3(0, 0, 24.0), 0.05, DARK, C.S_METAL)
	# canteiro de obras abandonado na margem: contêiner, betoneira, ferro e mato
	var yard := Vector3(o.x, 0, o.z) + b * Vector3(16.0, 0, -12.0)
	var yy := c._ground(yard.x, yard.z)
	_solid(c, Transform3D(b, Vector3(yard.x, yy + 1.3, yard.z)), Vector3(6.0, 2.6, 2.4), Color("#5e7b8a"), C.S_CONTAINER, C.S_METAL, sd, yy)
	_cyl(c.structs, Vector3(yard.x, yy, yard.z) + b * Vector3(-6.0, 0.6, 3.0), 0.8, 1.4, 10, Color("#d8862a"), Vector2(C.S_METAL, sd))
	for k in 5:
		var q := Vector3(yard.x, yy + 0.15 + k * 0.12, yard.z) + b * Vector3(-2.0, 0, 5.0)
		c.facades.box(Transform3D(b * Basis(Vector3.UP, 1.57), q), Vector3(0.6, 0.1, 9.0), RUST, C.S_METAL, C.S_METAL, sd)
	for k in 8:
		var q := Vector3(o.x, 0, o.z) + b * Vector3(r.randf_range(-14.0, 18.0), 0, r.randf_range(-24.0, -6.0))
		c._plant("capim_alto", WildBuilder._g(c, q), r.randf_range(0.8, 1.3))


# ------------------------------------------------------------------ aldeia

static func _village(c: WorldCell, s: Dictionary, r: RandomNumberGenerator) -> void:
	## Aldeia de hoje: casa grande comunitária de palha, casas de madeira em volta do pátio,
	## escola e posto de saúde de alvenaria, caixa d'água, roças e campo de futebol de terra.
	var xf := _frame(s)
	var b := xf.basis
	var o := xf.origin
	var sd := _seed(s)
	var wood := Color("#7b5a3d")
	var straw := Color("#b59a63")
	# pátio de terra batida no meio
	for k in 3:
		var a := Vector2(o.x, o.z) + Vector2(b.z.x, b.z.z) * (-14.0 + k * 14.0)
		_dirt_band(c, a - Vector2(b.x.x, b.x.z) * 14.0, a + Vector2(b.x.x, b.x.z) * 14.0, 7.5, Color("#8c6a4a"))
	# casa grande (comunitária) de palha até perto do chão
	var big := xf * Transform3D(Basis.IDENTITY, Vector3(0, 0, -24.0))
	for sx: float in [-6.5, 6.5]:
		for k in 6:
			_cyl(c.structs, big * Vector3(sx, 0, -10.0 + k * 4.0), 0.18, 2.2, 6, wood.darkened(0.3), Vector2(C.S_WOOD, sd))
	c.facades.gable(big * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, 1.4, 0)), 24.0, 13.0, 6.6, 1.2, straw, C.S_PALHA, sd)
	c.facades.box(big * Transform3D(Basis.IDENTITY, Vector3(0, 1.6, 11.6)), Vector3(10.0, 3.2, 0.2), straw.darkened(0.1), C.S_PALHA, C.S_PALHA, sd)
	c.facades.box(big * Transform3D(Basis.IDENTITY, Vector3(0, 1.1, 11.75)), Vector3(1.6, 2.2, 0.1), Color("#2c2017"), C.S_PLAIN, C.S_PLAIN, sd)
	c.boxes.append([big * Transform3D(Basis.IDENTITY, Vector3(0, 2.5, 0)), Vector3(12.0, 5.0, 22.0)])
	# casas de madeira em volta do pátio (umas de palha, outras de zinco)
	var n := 9
	for k in n:
		var a := PI * 0.25 + PI * 1.5 * k / (n - 1)
		var rad := r.randf_range(30.0, 40.0)
		var hp := Vector3(sin(a) * rad, 0, cos(a) * rad)
		var hb := Basis(Vector3.UP, atan2(-hp.x, -hp.z))
		var w := r.randf_range(5.5, 7.5)
		var d := r.randf_range(6.0, 8.0)
		var hxf := xf * Transform3D(hb, hp)
		var gy := c._ground((xf * hp).x, (xf * hp).z)
		var stilt := 0.6
		var hx2 := Transform3D(hxf.basis, Vector3(hxf.origin.x, gy + stilt + 1.3, hxf.origin.z))
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var pp := hxf * Vector3(sx * (w * 0.5 - 0.2), 0, sz * (d * 0.5 - 0.2))
				_cyl(c.structs, Vector3(pp.x, gy - 0.2, pp.z), 0.13, stilt + 0.3, 6, wood.darkened(0.35), Vector2(C.S_WOOD, sd))
		_solid(c, hx2, Vector3(w, 2.6, d), wood.lightened(r.randf_range(-0.05, 0.12)), C.S_WOOD, C.S_WOOD, sd + k * 0.07, gy + stilt, C.S_WOOD + C.FRONT)
		var palha := k % 3 != 1
		c.facades.gable(hx2 * Transform3D(Basis.IDENTITY, Vector3(0, 1.3, 0)), w, d, 2.0 if palha else 1.2, 0.8 if palha else 0.4, straw if palha else Color("#8e9396"), C.S_PALHA if palha else C.S_ZINCO, sd)
		# escadinha de entrada e varal
		c.facades.box(Transform3D(hx2.basis, hx2 * Vector3(0, -1.3 - stilt * 0.5, d * 0.5 + 0.4)), Vector3(1.2, stilt, 0.6), wood, C.S_WOOD, C.S_WOOD, sd)
		if r.randf() < 0.5:
			var v0 := hxf * Vector3(w * 0.5 + 0.6, 0, -1.0)
			var v1 := hxf * Vector3(w * 0.5 + 0.6, 0, 3.0)
			_beam(c.structs, WildBuilder._g(c, v0), WildBuilder._g(c, v0) + Vector3(0, 1.8, 0), 0.08, wood, C.S_WOOD)
			_beam(c.structs, WildBuilder._g(c, v1), WildBuilder._g(c, v1) + Vector3(0, 1.8, 0), 0.08, wood, C.S_WOOD)
			c._wire_seg(WildBuilder._g(c, v0) + Vector3(0, 1.75, 0), WildBuilder._g(c, v1) + Vector3(0, 1.75, 0), Color("#d8d4c8"), 0.15)
	# escola e posto de saúde (alvenaria, telhado de zinco)
	var school := xf * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-40.0, 1.6, 8.0))
	var gys := c._ground(school.origin.x, school.origin.z)
	school.origin.y = gys + 1.6
	_solid(c, school, Vector3(14.0, 3.2, 7.0), Color("#cfe0e8"), C.S_PLASTER, C.S_LAJE, sd, gys, C.S_PLASTER + C.FRONT)
	c.facades.gable(school * Transform3D(Basis.IDENTITY, Vector3(0, 1.6, 0)), 14.0, 7.0, 1.2, 0.6, Color("#8e9396"), C.S_ZINCO, sd)
	var clinic := xf * Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(40.0, 1.6, 6.0))
	var gyc := c._ground(clinic.origin.x, clinic.origin.z)
	clinic.origin.y = gyc + 1.6
	_solid(c, clinic, Vector3(10.0, 3.2, 7.0), WHITE, C.S_PLASTER, C.S_LAJE, sd, gyc, C.S_PLASTER + C.FRONT)
	c.facades.box(clinic * Transform3D(Basis.IDENTITY, Vector3(0, 0.9, 3.52)), Vector3(10.0, 0.35, 0.05), Color("#2f8a5a"), C.S_PLAIN, C.S_PLAIN, sd)
	c.facades.gable(clinic * Transform3D(Basis.IDENTITY, Vector3(0, 1.6, 0)), 10.0, 7.0, 1.0, 0.6, Color("#8e9396"), C.S_ZINCO, sd)
	# caixa d'água numa torre de madeira e placa solar
	var tank := xf * Vector3(30.0, 0, -18.0)
	tank.y = c._ground(tank.x, tank.z)
	_lattice(c, tank, b, 2.4, 2.0, 6.0, 2.0, wood.darkened(0.2), 0.16)
	c.facades.box(Transform3D(b, tank + Vector3(0, 6.1, 0)), Vector3(2.8, 0.15, 2.8), wood, C.S_WOOD, C.S_WOOD, sd)
	_cyl(c.structs, tank + Vector3(0, 6.2, 0), 1.05, 1.6, 12, Color("#2f6db0"), Vector2(C.S_METAL, sd))
	c.facades.box(Transform3D(b * Basis(Vector3.RIGHT, -0.45), xf * Vector3(40.0, 3.9, 6.0) + Vector3(0, gyc - o.y, 0)), Vector3(3.2, 0.06, 2.0), Color("#1f2f4a"), C.S_GRID, C.S_GRID, sd)
	# campo de futebol de terra com traves de madeira
	var fc := xf * Vector3(0, 0, 44.0)
	_dirt_band(c, Vector2(fc.x, fc.z) - Vector2(b.x.x, b.x.z) * 22.0, Vector2(fc.x, fc.z) + Vector2(b.x.x, b.x.z) * 22.0, 13.0, Color("#93734f"))
	for sx: float in [-21.0, 21.0]:
		var gp := xf * Vector3(sx, 0, 44.0)
		gp.y = c._ground(gp.x, gp.z)
		for sz: float in [-2.6, 2.6]:
			_beam(c.structs, gp + b * Vector3(0, 0, sz), gp + b * Vector3(0, 2.3, sz), 0.12, Color("#e8e2d4"), C.S_WOOD)
		_beam(c.structs, gp + b * Vector3(0, 2.3, -2.6), gp + b * Vector3(0, 2.3, 2.6), 0.12, Color("#e8e2d4"), C.S_WOOD)
	# roças de mandioca e bananal atrás das casas
	for k in 40:
		var a := r.randf() * TAU
		var q := o + Vector3(cos(a), 0, sin(a)) * r.randf_range(48.0, 60.0)
		c._plant("bananeira" if k % 4 == 0 else "arbusto", WildBuilder._g(c, q), r.randf_range(0.7, 1.0))
	# fogo de chão no pátio com pedras em volta
	var fp := o + b * Vector3(0, 0, -2.0)
	fp.y = c._ground(fp.x, fp.z)
	for k in 8:
		var a := TAU * k / 8.0
		WildBuilder._rock(c, fp + Vector3(cos(a) * 0.9, -0.15, sin(a) * 0.9), Vector3(0.5, 0.35, 0.45), a, false)


# ------------------------------------------------------------------ garimpo abandonado

static func _tarp_shack(c: WorldCell, xf: Transform3D, w: float, d: float, tarp: Color, sd: float) -> void:
	var wood := Color("#6e5238")
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var pp := xf * Vector3(sx * w * 0.5, 0, sz * d * 0.5)
			var gy := c._ground(pp.x, pp.z)
			_beam(c.structs, Vector3(pp.x, gy, pp.z), Vector3(pp.x, xf.origin.y + (2.4 if sz < 0 else 2.0), pp.z), 0.1, wood, C.S_WOOD)
	c.facades.box(Transform3D(xf.basis * Basis(Vector3.RIGHT, 0.12), xf * Vector3(0, 2.25, 0)), Vector3(w + 0.8, 0.05, d + 0.9), tarp, C.S_PLAIN, C.S_PLAIN, sd)
	c.facades.box(Transform3D(xf.basis, xf * Vector3(0, 1.0, -d * 0.5)), Vector3(w, 2.0, 0.05), tarp.darkened(0.15), C.S_PLAIN, C.S_PLAIN, sd)
	c.facades.box(Transform3D(xf.basis, xf * Vector3(0, 0.45, 0.3)), Vector3(w * 0.8, 0.12, 1.2), wood, C.S_WOOD, C.S_WOOD, sd)


static func _mining_camp(c: WorldCell, s: Dictionary, r: RandomNumberGenerator) -> void:
	var xf := _frame(s)
	var b := xf.basis
	var o := xf.origin
	var sd := _seed(s)
	# cavas com água barrenta e montes de rejeito
	for k in 4:
		var a := PI * 0.9 + k * 0.6 + r.randf_range(-0.2, 0.2)
		var cp := o + b * Vector3(sin(a) * 26.0, 0, cos(a) * 26.0)
		var rad := r.randf_range(6.0, 10.0)
		var poly := PackedVector2Array()
		for j in 10:
			var aa := TAU * j / 10.0
			var rr := rad * r.randf_range(0.75, 1.1)
			poly.append(Vector2(cp.x + cos(aa) * rr, cp.z + sin(aa) * rr * 0.75))
		c.waters.append({"poly": poly, "y": c._ground(cp.x, cp.z) + 0.06, "kind": "barrento"})
		for j in 5:
			var aa := r.randf() * TAU
			var q := cp + Vector3(cos(aa), 0, sin(aa)) * (rad + r.randf_range(2.0, 6.0))
			q.y = c._ground(q.x, q.z) - 0.8
			WildBuilder._rock(c, q, Vector3(4.5, 2.2, 3.8) * r.randf_range(0.7, 1.4), aa, false)
	# barracos de lona
	var tarps := [Color("#2c4f8a"), Color("#1c1c1e"), Color("#3a6a3a"), Color("#2c4f8a"), Color("#8a8f91")]
	for k in 5:
		var hp := Vector3(-14.0 + k * 7.0, 0, 8.0 + (k % 2) * 3.0)
		var gp := xf * hp
		var sx := Transform3D(b * Basis(Vector3.UP, r.randf_range(-0.2, 0.2)), Vector3(gp.x, c._ground(gp.x, gp.z), gp.z))
		_tarp_shack(c, sx, r.randf_range(3.6, 4.8), r.randf_range(3.2, 4.2), tarps[k], sd)
	# calha (cobra fumando) de madeira em cavaletes, motor de bomba e mangueira
	var sl0 := xf * Vector3(10.0, 0, -6.0)
	var sl1 := xf * Vector3(10.0, 0, -18.0)
	var y0 := c._ground(sl0.x, sl0.z) + 1.6
	var y1 := c._ground(sl1.x, sl1.z) + 0.7
	var mid := (Vector3(sl0.x, y0, sl0.z) + Vector3(sl1.x, y1, sl1.z)) * 0.5
	var dirv := Vector3(sl1.x, y1, sl1.z) - Vector3(sl0.x, y0, sl0.z)
	var cb := Basis(Vector3.UP, atan2(dirv.x, dirv.z)) * Basis(Vector3.RIGHT, atan2(y0 - y1, Vector2(dirv.x, dirv.z).length()))
	c.facades.box(Transform3D(cb, mid), Vector3(1.0, 0.1, dirv.length()), Color("#6e5238"), C.S_WOOD, C.S_WOOD, sd)
	for sx: float in [-0.55, 0.55]:
		c.facades.box(Transform3D(cb, mid + cb * Vector3(sx, 0.2, 0)), Vector3(0.06, 0.4, dirv.length()), Color("#6e5238"), C.S_WOOD, C.S_WOOD, sd)
	for k in 4:
		var q := Vector3(sl0.x, y0, sl0.z).lerp(Vector3(sl1.x, y1, sl1.z), k / 3.0)
		var gy := c._ground(q.x, q.z)
		_beam(c.structs, Vector3(q.x, gy, q.z) + b * Vector3(-0.6, 0, 0), q + Vector3(0, -0.05, 0), 0.08, Color("#6e5238"), C.S_WOOD)
		_beam(c.structs, Vector3(q.x, gy, q.z) + b * Vector3(0.6, 0, 0), q + Vector3(0, -0.05, 0), 0.08, Color("#6e5238"), C.S_WOOD)
	var pump := WildBuilder._g(c, xf * Vector3(14.0, 0, -4.0))
	_solid(c, Transform3D(b, pump + Vector3(0, 0.45, 0)), Vector3(1.4, 0.9, 0.9), Color("#8a3b2a"), C.S_METAL, C.S_METAL, sd)
	_cyl(c.structs, pump + b * Vector3(0.9, 0.2, 0), 0.32, 0.6, 10, RUST, Vector2(C.S_METAL, sd))
	c._wire_seg(pump + Vector3(0, 0.5, 0), Vector3(sl0.x, y0 + 0.3, sl0.z), Color("#1a1a1a"), 0.3, 0.06)
	# tambores de combustível enferrujados, carrinho de mão e um trator velho largado
	for k in 7:
		var q := WildBuilder._g(c, xf * Vector3(-18.0 + r.randf_range(-3.0, 3.0), 0, -4.0 + k * 1.1))
		if r.randf() < 0.3:
			c.facades.box(Transform3D(b * Basis(Vector3.FORWARD, PI * 0.5), q + Vector3(0, 0.3, 0)), Vector3(0.6, 0.9, 0.6), RUST, C.S_METAL, C.S_METAL, sd)
		else:
			_cyl(c.structs, q, 0.3, 0.9, 10, RUST if k % 2 == 0 else Color("#2f5d4e"), Vector2(C.S_METAL, sd))
	var tr := WildBuilder._g(c, xf * Vector3(-6.0, 0, -14.0))
	var tb := b * Basis(Vector3.UP, 0.7)
	_solid(c, Transform3D(tb, tr + Vector3(0, 1.1, 0)), Vector3(1.6, 1.0, 3.2), Color("#9a5a2a").darkened(0.2), C.S_METAL, C.S_METAL, sd)
	c.facades.box(Transform3D(tb, tr + tb * Vector3(0, 2.0, -0.6)), Vector3(1.2, 1.0, 1.2), RUST, C.S_METAL, C.S_METAL, sd)
	for sz: float in [-1.0, 1.1]:
		for sx: float in [-1.0, 1.0]:
			var wr := 0.75 if sz < 0 else 0.45
			c.structs.box(Transform3D(tb * Basis(Vector3.FORWARD, PI * 0.5), tr + tb * Vector3(sx * 1.0, wr, sz)), Vector3(wr * 2.0, 0.35, wr * 2.0), Color("#1d1d1e"), C.S_PLAIN, C.S_PLAIN, sd)
	for k in 14:
		var a := r.randf() * TAU
		c._plant("arbusto_seco" if k % 2 == 0 else "capim_alto", WildBuilder._g(c, o + Vector3(cos(a), 0, sin(a)) * r.randf_range(10.0, 40.0)), r.randf_range(0.7, 1.2))


# ------------------------------------------------------------------ pista clandestina

static func _airstrip(c: WorldCell, s: Dictionary, r: RandomNumberGenerator) -> void:
	var u := Vector3(float(s["eixo"][0]), 0, float(s["eixo"][1]))
	var side := Vector3(-u.z, 0, u.x)
	var hl: float = s["meio"]
	var hw: float = s["meia_largura"]
	var mid := Vector3(s["x"], 0, s["z"])
	var b := Basis(Vector3.UP, atan2(u.x, u.z))
	var sd := _seed(s)
	# marcos de pneu pintado nas bordas
	for k in int(hl * 2.0 / 50.0) + 1:
		for sdd: float in [-1.0, 1.0]:
			var q := mid + u * (-hl + k * 50.0) + side * sdd * (hw + 0.8)
			q.y = c._ground(q.x, q.z)
			_cyl(c.structs, q, 0.45, 0.35, 10, WHITE, Vector2(C.S_PLAIN, sd))
	# hangar na cabeceira, ao lado da pista
	var head := mid + u * (hl + 6.0) + side * (hw + 14.0)
	head.y = c._ground(head.x, head.z)
	var hb := b * Basis(Vector3.UP, PI * 0.5)
	var hg := Transform3D(hb, head + Vector3(0, 3.2, 0))
	c.facades.box(hg * Transform3D(Basis.IDENTITY, Vector3(0, 0, -6.5)), Vector3(18.0, 6.4, 0.2), Color("#8e9396"), C.S_ZINCO, C.S_ZINCO, sd, head.y)
	for sx: float in [-9.0, 9.0]:
		_solid(c, hg * Transform3D(Basis.IDENTITY, Vector3(sx, 0, 0)), Vector3(0.2, 6.4, 13.0), Color("#8e9396"), C.S_ZINCO, C.S_ZINCO, sd, head.y)
	c.facades.gable(hg * Transform3D(Basis.IDENTITY, Vector3(0, 3.2, 0)), 18.6, 13.6, 1.2, 0.3, Color("#7f8487"), C.S_ZINCO, sd)
	c.boxes.append([hg * Transform3D(Basis.IDENTITY, Vector3(0, 0, -6.5)), Vector3(18.0, 6.4, 0.3)])
	# avião pequeno de asa alta parado na frente do hangar
	var pl := head + hb * Vector3(0, 0, 11.0)
	var pb := hb * Basis(Vector3.UP, 0.3)
	var body := Color("#e9e6de")
	_solid(c, Transform3D(pb, pl + Vector3(0, 1.45, 0)), Vector3(1.2, 1.3, 7.6), body, C.S_METAL, C.S_METAL, sd)
	c.facades.box(Transform3D(pb, pl + pb * Vector3(0, 2.25, 0.8)), Vector3(10.6, 0.14, 1.5), body, C.S_METAL, C.S_METAL, sd)
	c.facades.box(Transform3D(pb, pl + pb * Vector3(0, 1.75, -3.6)), Vector3(3.6, 0.1, 0.9), body, C.S_METAL, C.S_METAL, sd)
	c.facades.box(Transform3D(pb, pl + pb * Vector3(0, 2.4, -3.6)), Vector3(0.1, 1.3, 1.1), Color("#b8352b"), C.S_METAL, C.S_METAL, sd)
	c.facades.box(Transform3D(pb, pl + pb * Vector3(0, 1.5, 0.0)), Vector3(1.24, 0.12, 7.0), Color("#b8352b"), C.S_PLAIN, C.S_PLAIN, sd)
	c.facades.box(Transform3D(pb, pl + pb * Vector3(0, 1.95, 1.6)), Vector3(1.22, 0.5, 1.6), Color("#26333a"), C.S_PLAIN, C.S_PLAIN, sd)
	c.facades.box(Transform3D(pb, pl + pb * Vector3(0, 1.45, 3.9)), Vector3(1.9, 0.12, 0.1), DARK, C.S_METAL, C.S_METAL, sd)
	for k in 2:
		_beam(c.structs, pl + pb * Vector3((-1.0 if k == 0 else 1.0) * 0.6, 1.3, 0.7), pl + pb * Vector3((-1.0 if k == 0 else 1.0) * 2.6, 2.2, 0.7), 0.06, body, C.S_METAL)
	for wp: Vector3 in [Vector3(-1.1, 0.3, 0.4), Vector3(1.1, 0.3, 0.4), Vector3(0, 0.25, 3.0)]:
		c.structs.box(Transform3D(pb * Basis(Vector3.FORWARD, PI * 0.5), pl + pb * wp), Vector3(0.6, 0.18, 0.6), Color("#1d1d1e"), C.S_PLAIN, C.S_PLAIN, sd)
	# tambores de combustível, biruta e barraca de lona
	for k in 6:
		var q := head + hb * Vector3(-11.5 - (k % 3) * 0.7, 0, -3.0 + (k / 3) * 0.7)
		q.y = c._ground(q.x, q.z)
		_cyl(c.structs, q, 0.3, 0.9, 10, Color("#2f5d8a") if k % 2 == 0 else RUST, Vector2(C.S_METAL, sd))
	var ws := mid + u * (hl - 30.0) - side * (hw + 6.0)
	ws.y = c._ground(ws.x, ws.z)
	_beam(c.structs, ws, ws + Vector3(0, 6.0, 0), 0.1, WHITE, C.S_METAL)
	for k in 4:
		var q := ws + Vector3(0, 5.8, 0) + side * (0.35 + k * 0.45)
		c.structs.box(Transform3D(Basis(Vector3.UP, atan2(side.x, side.z)), q), Vector3(0.55 - k * 0.08, 0.55 - k * 0.08, 0.44), Color("#ee6a1c") if k % 2 == 0 else WHITE, C.S_PLAIN, C.S_PLAIN, sd)
	var tent := Transform3D(hb, Vector3(head.x, 0, head.z) + hb * Vector3(12.0, 0, 2.0))
	tent.origin.y = c._ground(tent.origin.x, tent.origin.z)
	_tarp_shack(c, tent, 4.0, 3.6, Color("#1c1c1e"), sd)


# ------------------------------------------------------------------ posto de estrada

static func _truck_stop(c: WorldCell, s: Dictionary, r: RandomNumberGenerator) -> void:
	var xf := _frame(s)
	var b := xf.basis
	var o := xf.origin
	var sd := _seed(s)
	var brand := Color("#1d6a3a")
	var gy := o.y
	# pátio de concreto
	# (vai até a beira do asfalto: caminhão entra direto da rodovia)
	c.facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(0, -0.15, 3.0)), Vector3(76.0, 0.4, 72.0), Color("#8f8c84"), C.S_PLAIN, C.S_LAJE, sd, gy - 0.35)
	# cobertura com bombas (de carro na frente, de caminhão na lateral)
	var cov := xf * Transform3D(Basis.IDENTITY, Vector3(-8.0, 6.6, 16.0))
	_solid(c, cov, Vector3(34.0, 1.0, 16.0), brand, C.S_PLAIN, C.S_PLAIN, sd)
	c.facades.box(cov * Transform3D(Basis.IDENTITY, Vector3(0, -0.6, 0)), Vector3(33.0, 0.2, 15.0), Color("#f2f0ea"), C.S_GLOW, C.S_PLAIN, sd)
	c.facades.box(cov * Transform3D(Basis.IDENTITY, Vector3(0, 0.15, 8.05)), Vector3(34.0, 0.4, 0.1), Color("#f2b632"), C.S_GLOW, C.S_GLOW, sd)
	for sx: float in [-12.0, 0.0, 12.0]:
		for sz: float in [-4.0, 4.0]:
			var pp := cov * Vector3(sx, -6.6, sz)
			_cyl(c.structs, pp, 0.3, 6.1, 10, Color("#e8e8e8"), Vector2(C.S_PLAIN, sd))
			c.boxes.append([Transform3D(b, pp + Vector3(0, 3.0, 0)), Vector3(0.6, 6.0, 0.6)])
			# ilha com duas bombas
			_solid(c, Transform3D(b, pp + Vector3(0, 0.12, 0)), Vector3(1.2, 0.25, 6.0), Color("#c9c6bd"), C.S_PLAIN, C.S_PLAIN, sd)
			for k in 2:
				var bp := pp + b * Vector3(0, 0.95, -1.8 + k * 3.6)
				_solid(c, Transform3D(b, bp), Vector3(0.7, 1.4, 1.0), Color("#f4f4f4"), C.S_PLAIN, C.S_PLAIN, sd)
				c.facades.box(Transform3D(b, bp + Vector3(0, 0.5, 0)), Vector3(0.72, 0.25, 1.02), brand, C.S_PLAIN, C.S_PLAIN, sd)
	# loja de conveniência e restaurante (churrascaria de estrada)
	var shop := xf * Transform3D(Basis.IDENTITY, Vector3(-10.0, 2.4, -14.0))
	_solid(c, shop, Vector3(30.0, 4.8, 13.0), Color("#f1ece0"), C.S_PLASTER, C.S_LAJE, sd, gy, C.S_SHOP + C.FRONT)
	c.facades.box(shop * Transform3D(Basis.IDENTITY, Vector3(0, 2.9, 6.6)), Vector3(30.4, 1.2, 0.3), brand, C.S_GLOW, C.S_PLAIN, sd)
	c.facades.box(shop * Transform3D(Basis.IDENTITY, Vector3(0, 2.5, 0)), Vector3(30.6, 0.3, 13.6), Color("#bdbab2"), C.S_PLAIN, C.S_PLAIN, sd)
	c.facades.box(shop * Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0, 0.6, 8.4)), Vector3(30.0, 0.1, 3.8), Color("#a65233"), C.S_TELHA, C.S_TELHA, sd)
	for k in 6:
		_cyl(c.structs, shop * Vector3(-14.0 + k * 5.6, -2.4, 10.0), 0.12, 2.9, 6, Color("#5e4632"), Vector2(C.S_WOOD, sd))
	# mesas na varanda
	for k in 5:
		var tq := shop * Vector3(-12.0 + k * 6.0, -1.65, 8.6)
		c.facades.box(Transform3D(b, tq), Vector3(1.6, 0.08, 0.9), Color("#d8d2c4"), C.S_PLAIN, C.S_PLAIN, sd)
		_cyl(c.structs, tq - Vector3(0, 0.75, 0), 0.06, 0.75, 6, DARK, Vector2(C.S_METAL, sd))
	# borracharia com pilha de pneus
	var tyre := xf * Transform3D(Basis.IDENTITY, Vector3(22.0, 2.0, -16.0))
	_solid(c, tyre, Vector3(10.0, 4.0, 8.0), Color("#e2b33c"), C.S_PLASTER, C.S_LAJE, sd, gy, C.S_SHOP + C.FRONT)
	c.facades.box(tyre * Transform3D(Basis(Vector3.RIGHT, 0.1), Vector3(0, 2.15, 0.4)), Vector3(10.6, 0.08, 9.4), Color("#8e9396"), C.S_ZINCO, C.S_ZINCO, sd)
	for k in 3:
		for j in 6:
			var tq := tyre * Vector3(-3.5 + k * 1.3, -2.0 + j * 0.28, 5.4)
			_cyl(c.structs, tq, 0.5, 0.26, 10, Color("#1b1b1c"), Vector2(C.S_PLAIN, sd))
	# totem alto com a marca (visto da rodovia)
	var tot := xf * Vector3(30.0, 0, 28.0)
	_cyl(c.structs, tot + Vector3(0, gy - tot.y, 0), 0.4, 14.0, 10, Color("#d8d8d2"), Vector2(C.S_METAL, sd))
	c.facades.box(Transform3D(b, tot + Vector3(0, gy - tot.y + 15.6, 0)), Vector3(4.5, 3.6, 0.6), brand, C.S_GLOW, C.S_PLAIN, sd)
	c.facades.box(Transform3D(b, tot + Vector3(0, gy - tot.y + 12.6, 0)), Vector3(3.8, 2.2, 0.5), Color("#f2f0ea"), C.S_GLOW, C.S_PLAIN, sd)
	# carretas estacionadas no pátio de trás
	var cols := [Color("#c0392b"), Color("#f2f0ea"), Color("#2f5d8a"), Color("#e2b33c")]
	for k in 3:
		var tp := xf * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(14.0 + k * 0.0, 0.05, 2.0 + k * 4.6))
		tp = Transform3D(tp.basis, tp.origin + tp.basis * Vector3(0, 0, -6.0 + k * 2.0))
		_truck(c, tp, cols[k], cols[(k + 1) % 4].lightened(0.1), r)
	for k in 4:
		_lamp(c, xf * Vector3(-30.0 + k * 20.0, 7.5, 30.0), Color("#ffe4b0"), k % 2 == 0)


# ------------------------------------------------------------------ motel de estrada

static func _motel(c: WorldCell, s: Dictionary, r: RandomNumberGenerator) -> void:
	var xf := _frame(s)
	var b := xf.basis
	var o := xf.origin
	var sd := _seed(s)
	var gy := o.y
	var wall_c := Color("#e9c3cf")
	var neon := Color("#ff4fa3")
	# muro alto na frente com portaria e pórtico
	for sx: float in [-1.0, 1.0]:
		_solid(c, xf * Transform3D(Basis.IDENTITY, Vector3(sx * 14.0, 1.6, 22.0)), Vector3(20.0, 3.2, 0.4), wall_c.darkened(0.1), C.S_MURO, C.S_MURO, sd, gy)
	var por := xf * Transform3D(Basis.IDENTITY, Vector3(0, 4.6, 22.0))
	c.facades.box(por, Vector3(8.8, 1.4, 2.0), Color("#3b2a4a"), C.S_PLAIN, C.S_PLAIN, sd)
	c.facades.box(por * Transform3D(Basis.IDENTITY, Vector3(0, 0.0, 1.02)), Vector3(8.0, 0.25, 0.05), neon, C.S_GLOW, C.S_GLOW, sd)
	for sx: float in [-4.2, 4.2]:
		_solid(c, xf * Transform3D(Basis.IDENTITY, Vector3(sx, 2.0, 22.0)), Vector3(0.5, 4.0, 1.6), Color("#3b2a4a"), C.S_PLAIN, C.S_PLAIN, sd, gy)
	var cab := xf * Transform3D(Basis.IDENTITY, Vector3(-3.0, 1.4, 19.0))
	_solid(c, cab, Vector3(2.2, 2.8, 2.6), Color("#3b2a4a"), C.S_PLASTER, C.S_LAJE, sd, gy, C.S_GLASS + C.FRONT)
	# letreiro alto: estrela de neon num mastro
	var pole := xf * Vector3(12.0, 0, 25.0)
	_cyl(c.structs, Vector3(pole.x, gy, pole.z), 0.3, 11.0, 8, Color("#cfcfca"), Vector2(C.S_METAL, sd))
	var star := Vector3(pole.x, gy + 12.6, pole.z)
	for k in 5:
		var a := TAU * k / 5.0
		var tip := star + b * Vector3(sin(a) * 2.2, cos(a) * 2.2, 0)
		_beam(c.structs, star, tip, 0.35, Color("#ffd23a"), C.S_GLOW)
	c.facades.box(Transform3D(b, star + Vector3(0, -2.8, 0)), Vector3(4.6, 1.3, 0.4), neon, C.S_GLOW, C.S_PLAIN, sd)
	# suítes com garagem, em U em volta do pátio de manobra
	var n := 6
	for side: float in [-1.0, 1.0]:
		for k in n:
			var zz := 15.0 - k * 6.2
			var sx := side * 13.0
			var ga := xf * Transform3D(Basis(Vector3.UP, -side * PI * 0.5), Vector3(sx, 0, zz))
			var gw := 5.6
			# garagem (aberta para o pátio, com cortina) e quarto atrás
			_solid(c, Transform3D(ga.basis, ga * Vector3(0, 1.4, -3.0)), Vector3(gw, 2.8, 6.0), wall_c, C.S_PLASTER, C.S_LAJE, sd + k * 0.03, gy)
			c.facades.box(Transform3D(ga.basis, ga * Vector3(0, 1.5, 0.05)), Vector3(gw - 0.6, 2.4, 0.05), Color("#5a2a48") if k % 2 == 0 else Color("#2f2a4a"), C.S_PLAIN, C.S_PLAIN, sd)
			_solid(c, Transform3D(ga.basis, ga * Vector3(0, 1.6, -9.0)), Vector3(gw, 3.2, 6.0), wall_c.lightened(0.05), C.S_PLASTER, C.S_LAJE, sd + k * 0.03, gy)
			c.facades.box(Transform3D(ga.basis, ga * Vector3(0, 2.95, -0.1)), Vector3(gw, 0.15, 0.1), neon, C.S_GLOW, C.S_GLOW, sd)
			c.facades.box(Transform3D(ga.basis, ga * Vector3(0, 3.3, -6.0)), Vector3(gw + 0.3, 0.3, 12.4), Color("#b9a9b0"), C.S_PLAIN, C.S_PLAIN, sd)
	# bloco do fundo (administração, lavanderia) e palmeiras no pátio
	var back := xf * Transform3D(Basis.IDENTITY, Vector3(0, 1.8, -24.0))
	_solid(c, back, Vector3(20.0, 3.6, 8.0), wall_c.darkened(0.05), C.S_PLASTER, C.S_LAJE, sd, gy, C.S_PLASTER + C.FRONT)
	c.facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(0, -0.1, -2.0)), Vector3(18.0, 0.3, 50.0), Color("#5f5f5c"), C.S_LAJE, C.S_LAJE, sd, gy - 0.25)
	for k in 3:
		c._plant("coqueiro", xf * Vector3(-3.0 + k * 3.0, 0, 27.0), 0.8)
	for k in 4:
		_lamp(c, xf * Vector3(0, 4.5, 14.0 - k * 10.0), Color("#ff9ad0"), k % 2 == 0)


# ------------------------------------------------------------------ curva perigosa

static func _road_frames(c: WorldCell, s: Dictionary, reach: float) -> Array:
	## Pontos da via em volta do marco: [{p: Vector3, t: Vector3, n: Vector3, d: distância ao longo}].
	var rd := c.data.road(int(s["via_id"]))
	var pts: PackedVector3Array = rd["pts"]
	var i0: int = s["via_i"]
	var out: Array = []
	var acc := 0.0
	var k := i0
	while k > 0 and acc < reach:
		acc += pts[k].distance_to(pts[k - 1])
		k -= 1
	var d := -acc
	for i in range(k, pts.size() - 1):
		var a := pts[i]
		var e := pts[i + 1]
		var L := a.distance_to(e)
		var t := (e - a) / maxf(L, 0.01)
		var steps := maxi(1, int(L / 2.0))
		for j in steps:
			var p := a.lerp(e, float(j) / steps)
			var th := Vector3(t.x, 0, t.z).normalized()
			out.append({"p": p, "t": th, "n": Vector3(-th.z, 0, th.x), "d": d + L * j / steps})
		d += L
		if d > reach:
			break
	return out


static func _dangerous_curve(c: WorldCell, s: Dictionary, r: RandomNumberGenerator) -> void:
	var fr := _road_frames(c, s, float(s["r"]))
	if fr.size() < 6:
		return
	var hw: float = s["via_hw"]
	var sd := _seed(s)
	# lado de fora da curva: para onde a via não vira
	var t0: Vector3 = fr[0]["t"]
	var t1: Vector3 = fr[fr.size() - 1]["t"]
	var turn := t0.cross(t1).y
	var out_sign := -1.0 if turn > 0.0 else 1.0
	# defensa metálica no lado de fora, com um trecho torto e caído
	var broken := r.randi_range(fr.size() / 3, fr.size() / 2)
	var prev := Vector3.INF
	for i in fr.size():
		var f: Dictionary = fr[i]
		var p: Vector3 = f["p"] + (f["n"] as Vector3) * out_sign * (hw + 0.8)
		p.y = (f["p"] as Vector3).y
		if i % 2 == 0:
			_beam(c.structs, p - Vector3(0, 0.3, 0), p + Vector3(0, 0.75, 0), 0.12, STEEL, C.S_METAL)
		if prev != Vector3.INF and absi(i - broken) > 2:
			_beam(c.structs, prev + Vector3(0, 0.6, 0), p + Vector3(0, 0.6, 0), 0.32, Color("#b9bcbd"), C.S_METAL)
			c.boxes.append([Transform3D(Basis(Vector3.UP, atan2(p.x - prev.x, p.z - prev.z)), (prev + p) * 0.5 + Vector3(0, 0.5, 0)), Vector3(0.2, 1.0, prev.distance_to(p))])
		elif prev != Vector3.INF and i == broken:
			var down := p + (f["n"] as Vector3) * out_sign * 1.6 + Vector3(0, -0.4, 0)
			_beam(c.structs, prev + Vector3(0, 0.6, 0), down, 0.32, Color("#9fa3a4"), C.S_METAL)
		prev = p
	# placas de seta (zebradas) a cada 14 m no lado de fora, e de aviso antes da curva
	for i in range(3, fr.size() - 3, 7):
		var f: Dictionary = fr[i]
		var n: Vector3 = f["n"]
		var p: Vector3 = f["p"] + n * out_sign * (hw + 2.0)
		var gy := c._ground(p.x, p.z)
		p.y = maxf(gy, (f["p"] as Vector3).y - 1.0)
		var face := Basis(Vector3.UP, atan2(-n.x * out_sign, -n.z * out_sign))
		_beam(c.structs, p, p + Vector3(0, 2.0, 0), 0.08, STEEL, C.S_METAL)
		c.facades.box(Transform3D(face, p + Vector3(0, 1.75, 0)), Vector3(0.8, 0.8, 0.04), YELLOW, C.S_PLAIN, C.S_PLAIN, sd)
		var dir_s := 1.0 if turn > 0.0 else -1.0
		for k in 2:
			c.facades.box(Transform3D(face * Basis(Vector3.FORWARD, dir_s * (0.75 if k == 0 else -0.75)), p + Vector3(0, 1.75 + (0.13 if k == 0 else -0.13), 0) + face * Vector3(0, 0, 0.03)), Vector3(0.12, 0.42, 0.02), DARK, C.S_PLAIN, C.S_PLAIN, sd)
	for e in 2:
		var f: Dictionary = fr[0] if e == 0 else fr[fr.size() - 1]
		var t: Vector3 = (f["t"] as Vector3) * (1.0 if e == 0 else -1.0)
		var n: Vector3 = f["n"]
		var side := 1.0 if e == 0 else -1.0
		var p: Vector3 = f["p"] + n * side * (hw + 1.8)
		p.y = c._ground(p.x, p.z)
		var face := Basis(Vector3.UP, atan2(-t.x, -t.z))
		_beam(c.structs, p, p + Vector3(0, 2.2, 0), 0.08, STEEL, C.S_METAL)
		c.facades.box(Transform3D(face * Basis(Vector3.FORWARD, PI * 0.25), p + Vector3(0, 2.2, 0)), Vector3(0.75, 0.75, 0.04), YELLOW, C.S_PLAIN, C.S_PLAIN, sd)
		c.facades.box(Transform3D(face, p + Vector3(0, 2.2, 0) + face * Vector3(0, 0, 0.03)), Vector3(0.12, 0.5, 0.02), DARK, C.S_PLAIN, C.S_PLAIN, sd)
	# cruzes de beira de estrada com flores, e um oratório
	var mid_i := fr.size() / 2
	for k in 4:
		var f: Dictionary = fr[clampi(mid_i + (k - 2) * 3 + r.randi_range(-1, 1), 0, fr.size() - 1)]
		var n: Vector3 = f["n"]
		var p: Vector3 = f["p"] + n * out_sign * (hw + 2.6 + r.randf_range(0.0, 1.2))
		p.y = c._ground(p.x, p.z)
		var cb := Basis(Vector3.UP, atan2(n.x, n.z) + r.randf_range(-0.2, 0.2))
		var wc := WHITE if k % 2 == 0 else Color("#5e4632")
		_beam(c.structs, p, p + Vector3(0, 1.1, 0), 0.08, wc, C.S_WOOD)
		_beam(c.structs, p + cb * Vector3(-0.3, 0.8, 0), p + cb * Vector3(0.3, 0.8, 0), 0.07, wc, C.S_WOOD)
		for j in 3:
			c.structs.box(Transform3D(cb, p + cb * Vector3(-0.25 + j * 0.25, 0.08, 0.18)), Vector3(0.14, 0.16, 0.14), [Color("#d8304a"), Color("#f2d16b"), Color("#f0f0f0")][j], C.S_PLAIN, C.S_PLAIN, sd)
	var fo: Dictionary = fr[clampi(mid_i + 6, 0, fr.size() - 1)]
	var on: Vector3 = fo["n"]
	var op: Vector3 = fo["p"] + on * out_sign * (hw + 4.8)
	op.y = c._ground(op.x, op.z)
	var ob := Basis(Vector3.UP, atan2(-on.x * out_sign, -on.z * out_sign))
	_solid(c, Transform3D(ob, op + Vector3(0, 0.6, 0)), Vector3(1.4, 1.2, 1.0), WHITE, C.S_PLASTER, C.S_LAJE, sd, op.y)
	c.facades.box(Transform3D(ob, op + Vector3(0, 1.6, 0)), Vector3(1.0, 0.8, 0.8), WHITE, C.S_PLASTER, C.S_PLASTER, sd)
	c.facades.gable(Transform3D(ob, op + Vector3(0, 2.0, 0)), 1.2, 1.0, 0.45, 0.15, Color("#3e6fa0"), C.S_PLAIN, sd)
	c.facades.box(Transform3D(ob, op + Vector3(0, 1.55, 0.41)), Vector3(0.6, 0.55, 0.02), DARK, C.S_PLAIN, C.S_PLAIN, sd)
	for j in 4:
		_cyl(c.structs, op + ob * Vector3(-0.45 + j * 0.3, 1.2, 0.55), 0.03, 0.12, 5, Color("#fff4d6"), Vector2(C.S_GLOW, 0.5), true)


# ------------------------------------------------------------------ praça de pedágio

static func _toll_plaza(c: WorldCell, s: Dictionary, r: RandomNumberGenerator) -> void:
	var xf := _frame(s)
	var b := xf.basis          # z = sentido da via, x = de um lado ao outro
	var o := xf.origin
	var hw: float = s["via_hw"]
	var sd := _seed(s)
	var roof_c := Color("#2f6f9f")
	var span := hw * 2.0 + 10.0
	# cobertura sobre a via inteira e os acostamentos
	var roof := xf * Transform3D(Basis.IDENTITY, Vector3(0, 6.6, 0))
	_solid(c, roof, Vector3(span, 1.1, 13.0), roof_c, C.S_PLAIN, C.S_PLAIN, sd)
	c.facades.box(roof * Transform3D(Basis.IDENTITY, Vector3(0, -0.65, 0)), Vector3(span - 0.4, 0.2, 12.6), Color("#f2f0ea"), C.S_GLOW, C.S_PLAIN, sd)
	for sz: float in [-6.55, 6.55]:
		c.facades.box(roof * Transform3D(Basis.IDENTITY, Vector3(0, 0.1, sz)), Vector3(span, 0.5, 0.1), Color("#f2b632"), C.S_GLOW, C.S_GLOW, sd)
	# ilhas com cabines: no canteiro do meio e nos dois acostamentos (fora das faixas)
	var islands: Array = [-(hw + 1.8), hw + 1.8]
	if hw > 8.0:
		islands.append(0.0)
	for ix: float in islands:
		var ip := xf * Vector3(ix, 0, 0)
		var iy := o.y
		_solid(c, Transform3D(b, Vector3(ip.x, iy + 0.12, ip.z)), Vector3(1.4, 0.3, 18.0), Color("#d8d4c8"), C.S_PLAIN, C.S_PLAIN, sd)
		for sz: float in [-7.8, 7.8]:
			c.facades.box(Transform3D(b, Vector3(ip.x, iy + 0.25, ip.z) + b * Vector3(0, 0, sz)), Vector3(1.4, 0.06, 2.2), YELLOW, C.S_PLAIN, C.S_PLAIN, sd)
		var bt := Transform3D(b, Vector3(ip.x, iy + 1.75, ip.z))
		_solid(c, bt, Vector3(1.3, 2.9, 2.6), Color("#e9e6de"), C.S_PLASTER, C.S_LAJE, sd, iy + 0.3, C.S_GLASS + C.FRONT)
		c.facades.box(bt * Transform3D(Basis.IDENTITY, Vector3(0, 1.55, 0)), Vector3(1.6, 0.2, 2.9), roof_c, C.S_PLAIN, C.S_PLAIN, sd)
		_cyl(c.structs, Vector3(ip.x, iy + 0.3, ip.z) + b * Vector3(0, 0, 4.5), 0.35, 6.2, 10, Color("#d8d8d2"), Vector2(C.S_METAL, sd))
		_cyl(c.structs, Vector3(ip.x, iy + 0.3, ip.z) + b * Vector3(0, 0, -4.5), 0.35, 6.2, 10, Color("#d8d8d2"), Vector2(C.S_METAL, sd))
		# cancela levantada e semáforo por faixa
		for sdd: float in [-1.0, 1.0]:
			if absf(ix + sdd * 0.8) > hw + 3.0:
				continue
			var cp := Vector3(ip.x, iy, ip.z) + b * Vector3(sdd * 0.75, 0, 2.0)
			c.facades.box(Transform3D(b, cp + Vector3(0, 0.6, 0)), Vector3(0.3, 1.2, 0.3), YELLOW, C.S_PLAIN, C.S_PLAIN, sd)
			_beam(c.structs, cp + Vector3(0, 1.1, 0), cp + Vector3(0, 3.6, 0) + b * Vector3(sdd * 0.6, 0, 0), 0.08, Color("#f0f0f0"), C.S_PLAIN)
			c.structs.box(Transform3D(b, roof * Vector3(ix + sdd * 2.6, -0.9, 6.0)), Vector3(0.5, 0.5, 0.15), Color("#38d86a") if r.randf() < 0.7 else Color("#ff3a2a"), C.S_GLOW, C.S_GLOW, 0.5)
	# prédio da administração ao lado e postes de luz na pista
	var side := 1.0 if (s["semente"] as int) % 2 == 0 else -1.0
	var adm := xf * Vector3(side * (hw + 16.0), 0, 10.0)
	var ay := c._ground(adm.x, adm.z)
	var axf := Transform3D(b * Basis(Vector3.UP, -side * PI * 0.5), Vector3(adm.x, ay + 1.8, adm.z))
	_solid(c, axf, Vector3(14.0, 3.6, 8.0), Color("#e9e6de"), C.S_PLASTER, C.S_LAJE, sd, ay, C.S_GLASS + C.FRONT)
	c.facades.box(axf * Transform3D(Basis.IDENTITY, Vector3(0, 1.95, 0)), Vector3(14.4, 0.3, 8.4), roof_c, C.S_PLAIN, C.S_PLAIN, sd)
	c.facades.box(Transform3D(b, Vector3(adm.x, ay + 0.05, adm.z) + b * Vector3(0, 0, -10.0)), Vector3(14.0, 0.1, 12.0), Color("#6a6964"), C.S_LAJE, C.S_LAJE, sd, ay)
	for sz: float in [-1.0, 1.0]:
		_lamp(c, xf * Vector3(0, 6.0, sz * 6.0), Color("#fff0d0"), true)
