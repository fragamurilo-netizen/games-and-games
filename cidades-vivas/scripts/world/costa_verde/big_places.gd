class_name BigPlaces
extends RefCounted
## A forma dos lugares grandes do mapa (lista "grandes" do data/world/marcos.json, posição achada
## pela Wilds._big_places): autódromo com pista asfaltada de 4,4 km, zebras, caixas de brita,
## guard-rail, boxes, torre, arquibancadas, pórtico de largada e estacionamento; terminal de
## passageiros dos aeroportos (pátio, pista de táxi, fingers, aviões estacionados, torre de controle,
## estacionamento); zoológico com recintos (a Wildlife põe os bichos presos neles); e campings.
##
## Cada lugar cobre várias células: tudo é montado em per_cell, e cada peça só sai na célula onde
## está o meio dela (não duplica na divisa). Roda na thread da célula: só escreve nos buffers.

const C = preload("res://scripts/world/costa_verde/world_cell.gd")

const ASPH := 23        # classes novas do road.gdshader
const KERB := 24
const GRAVEL := 25
const CHECKER := 26
const TAXI := 27
const APRON := 28
const WALK := 20

const WHITE := Color("#eeeae0")
const CONCRETE := Color("#b4b0a6")
const DARK := Color("#2a2b2d")
const STEEL := Color("#8b9195")

static var _circuit: Dictionary = {}


# ------------------------------------------------------------------ dados prontos (thread principal)

static func prepare() -> void:
	## Lê o traçado do autódromo e calcula a curva uma vez (antes das threads das células).
	if not _circuit.is_empty():
		return
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/autodromo.json"))
	if not raw is Dictionary:
		return
	var cfg: Dictionary = raw
	var ctrl: Array = cfg["pontos"]
	var P: Array = []
	for q: Array in ctrl:
		P.append(Vector2(float(q[0]), float(q[1])))
	var n := P.size()
	# curva densa e depois refeita a passo constante
	var dense: Array = []
	for i in n:
		for k in 24:
			dense.append(_cr(P[(i - 1 + n) % n], P[i], P[(i + 1) % n], P[(i + 2) % n], k / 24.0))
	var stp := float(cfg.get("passo", 4.0))
	var pts := PackedVector2Array([dense[0]])
	var acc := 0.0
	for i in range(1, dense.size() + 1):
		var a: Vector2 = dense[i - 1]
		var b: Vector2 = dense[i % dense.size()]
		var L := a.distance_to(b)
		while acc + L >= stp:
			var t := (stp - acc) / L
			a = a.lerp(b, t)
			L = a.distance_to(b)
			pts.append(a)
			acc = 0.0
		acc += L
	if pts[pts.size() - 1].distance_to(pts[0]) < stp * 0.5:
		pts.remove_at(pts.size() - 1)
	var N := pts.size()
	var tan := PackedVector2Array()
	var rad := PackedFloat32Array()     # raio com sinal (+ = curva para a esquerda, lado +x do avanço)
	var arc := PackedFloat32Array()
	var s := 0.0
	for i in N:
		var a := pts[(i - 1 + N) % N]
		var b := pts[(i + 1) % N]
		tan.append((b - a).normalized())
		arc.append(s)
		s += pts[i].distance_to(pts[(i + 1) % N])
	for i in N:
		var a := pts[(i - 3 + N) % N]
		var m := pts[i]
		var b := pts[(i + 3) % N]
		var cr := (m - a).cross(b - m)
		var la := a.distance_to(m)
		var lb := m.distance_to(b)
		var lc := a.distance_to(b)
		var area := absf(cr) * 0.5
		var R := (la * lb * lc) / maxf(4.0 * area, 0.001)
		rad.append(R * signf(cr) if area > 0.01 else 1e6)
	# o quanto dá para abrir para cada lado sem entrar em outro trecho da pista (zebra, brita, barreira)
	var room_l := PackedFloat32Array()
	var room_r := PackedFloat32Array()
	var grid := {}
	for i in N:
		var k := Vector2i(int(floor(pts[i].x / 60.0)), int(floor(pts[i].y / 60.0)))
		if not grid.has(k):
			grid[k] = []
		(grid[k] as Array).append(i)
	for i in N:
		var p := pts[i]
		var nl := Vector2(-tan[i].y, tan[i].x)
		var best_l := 80.0
		var best_r := 80.0
		var k0 := Vector2i(int(floor(p.x / 60.0)), int(floor(p.y / 60.0)))
		for dz in range(-2, 3):
			for dx in range(-2, 3):
				for j: int in grid.get(k0 + Vector2i(dx, dz), []):
					var di := absi(i - j)
					if mini(di, N - di) < 18:
						continue
					var d := pts[j] - p
					var side := d.dot(nl)
					var along := absf(d.dot(tan[i]))
					if along > 16.0:
						continue
					if side > 0.0:
						best_l = minf(best_l, side)
					else:
						best_r = minf(best_r, -side)
		room_l.append(best_l)
		room_r.append(best_r)
	_circuit = {"cfg": cfg, "pts": pts, "tan": tan, "rad": rad, "arc": arc, "len": s, "room_l": room_l, "room_r": room_r}


static func circuit() -> Dictionary:
	return _circuit


static func _cr(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t * t * t)


static func zoo_pens(s: Dictionary) -> Array:
	## Recintos do zoológico no sistema do marco: [x, z, largura, fundo, espécie, lago?]. Usado pela
	## montagem e pela Wildlife (que solta os bichos dentro).
	var hl: float = s["meio"]
	var hw: float = s["meia_largura"]
	var list := [["onca_pintada", false], ["anta", true], ["capivara", true], ["jacare", true],
		["onca_parda", false], ["veado", false], ["quati", false], ["cachorro_do_mato", false], ["tatu", false], ["javali", false]]
	var out: Array = []
	var cols := 5
	var pw := (hw * 2.0 - 60.0) / cols
	for i in list.size():
		var row := i / cols
		var col := i % cols
		var x := -hw + 30.0 + pw * (col + 0.5)
		var z := (-hl * 0.5 + 10.0) if row == 0 else (hl * 0.18)
		out.append([x, z, pw - 14.0, hl * 0.52 if row == 0 else hl * 0.46, list[i][0], list[i][1]])
	return out


static func to_world(s: Dictionary, lx: float, lz: float) -> Vector2:
	var u: Array = s["eixo"]
	var ux := float(u[0])
	var uz := float(u[1])
	return Vector2(float(s["x"]) + uz * lx + ux * lz, float(s["z"]) - ux * lx + uz * lz)


static func to_local(s: Dictionary, wx: float, wz: float) -> Vector2:
	var u: Array = s["eixo"]
	var ux := float(u[0])
	var uz := float(u[1])
	var rx := wx - float(s["x"])
	var rz := wz - float(s["z"])
	return Vector2(rx * uz - rz * ux, rx * ux + rz * uz)


# ------------------------------------------------------------------ entrada da célula

static func reserve(c: WorldCell, s: Dictionary) -> void:
	## Chão sem plantas do mato: o retângulo inteiro (o camping guarda as árvores e marca só o que monta).
	if String(s["modelo"]) == "camping":
		return
	var hl: float = s["meio"]
	var hw: float = s["meia_largura"]
	for j in C.OCC_N:
		for i in C.OCC_N:
			var wx := c.ox + (i + 0.5) * C.OCC_RES
			var wz := c.oz + (j + 0.5) * C.OCC_RES
			var lp := to_local(s, wx, wz)
			if absf(lp.x) < hw + 6.0 and absf(lp.y) < hl + 6.0:
				c.occ[j * C.OCC_N + i] = 1


static func build(c: WorldCell, s: Dictionary) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = int(s.get("semente", 1)) * 977 + c.cx * 31 + c.cz * 7
	match String(s["modelo"]):
		"autodromo":
			_autodromo(c, s, r)
		"aeroporto":
			_airport(c, s, r)
		"zoologico":
			_zoo(c, s, r)
		"camping":
			_camping(c, s, r)


# ------------------------------------------------------------------ peças

static func _here(c: WorldCell, w: Vector2) -> bool:
	return w.x >= c.ox and w.x < c.ox + C.CELL and w.y >= c.oz and w.y < c.oz + C.CELL


static func _near_cell(c: WorldCell, w: Vector2, m: float) -> bool:
	return w.x >= c.ox - m and w.x < c.ox + C.CELL + m and w.y >= c.oz - m and w.y < c.oz + C.CELL + m


static func _P(c: WorldCell, s: Dictionary, lx: float, lz: float, lift := 0.0) -> Vector3:
	var w := to_world(s, lx, lz)
	return Vector3(w.x, c._ground(w.x, w.y) + lift, w.y)


static func _basis(s: Dictionary, yaw := 0.0) -> Basis:
	return Basis(Vector3.UP, float(s["rot"]) + yaw)


static func _xf(c: WorldCell, s: Dictionary, lx: float, lz: float, yaw := 0.0, lift := 0.0) -> Transform3D:
	return Transform3D(_basis(s, yaw), _P(c, s, lx, lz, lift))


static func _floor_quad(c: WorldCell, s: Dictionary, cls: int, x0: float, z0: float, x1: float, z1: float, lift: float, tile := 6.0) -> void:
	## Piso plano (classe do road.gdshader) num retângulo local, em ladrilhos de "tile" m; cada ladrilho
	## só sai na célula do meio dele.
	var nx := maxi(1, int(ceil((x1 - x0) / tile)))
	var nz := maxi(1, int(ceil((z1 - z0) / tile)))
	for j in nz:
		for i in nx:
			var a := x0 + (x1 - x0) * i / nx
			var b := x0 + (x1 - x0) * (i + 1) / nx
			var e := z0 + (z1 - z0) * j / nz
			var f := z0 + (z1 - z0) * (j + 1) / nz
			if not _here(c, to_world(s, (a + b) * 0.5, (e + f) * 0.5)):
				continue
			var p0 := _P(c, s, a, e, lift)
			var p1 := _P(c, s, b, e, lift)
			var p2 := _P(c, s, b, f, lift)
			var p3 := _P(c, s, a, f, lift)
			c.roads.quad(p0, p1, p2, p3, Vector3.UP, Color.WHITE, Vector2(a, e), Vector2(b, e), Vector2(b, f), Vector2(a, f), Vector2(cls, 0.0))


static func _band(c: WorldCell, s: Dictionary, cls: int, la: Vector2, lb: Vector2, hw: float, lift: float, x_off := 0.0, s0 := 0.0) -> void:
	## Faixa reta de piso de la até lb (local), em pedaços de 6 m.
	var L := la.distance_to(lb)
	if L < 0.1:
		return
	var dir := (lb - la) / L
	var nrm := Vector2(-dir.y, dir.x)
	var segs := maxi(1, int(ceil(L / 6.0)))
	for k in segs:
		var a := la + dir * (L * k / segs)
		var b := la + dir * (L * (k + 1) / segs)
		if not _here(c, to_world(s, (a.x + b.x) * 0.5, (a.y + b.y) * 0.5)):
			continue
		var q := [a - nrm * hw, b - nrm * hw, b + nrm * hw, a + nrm * hw]
		var v: Array = []
		for e: Vector2 in q:
			v.append(_P(c, s, e.x, e.y, lift))
		var sa := s0 + L * k / segs
		var sb := s0 + L * (k + 1) / segs
		c.roads.quad(v[0], v[1], v[2], v[3], Vector3.UP, Color.WHITE, Vector2(x_off - hw, sa), Vector2(x_off - hw, sb), Vector2(x_off + hw, sb), Vector2(x_off + hw, sa), Vector2(cls, 0.0))


static func _solid(c: WorldCell, xf: Transform3D, size: Vector3, col: Color, side: int, top: int, sd: float, front := -1) -> void:
	c.facades.box(xf, size, col, side, top, sd, xf.origin.y - size.y * 0.5, true, front)
	c.boxes.append([xf, size])


static func _beam(buf: GeoBuf, a: Vector3, b: Vector3, t: float, col: Color, st: int, sd := 0.3) -> void:
	LandmarkBuilder._beam(buf, a, b, t, col, st, sd)


static func _lamp_post(c: WorldCell, base: Vector3, h: float, arm: Vector3, sd: float) -> void:
	_beam(c.structs, base, base + Vector3(0, h, 0), 0.18, STEEL, C.S_METAL, sd)
	_beam(c.structs, base + Vector3(0, h, 0), base + Vector3(0, h, 0) + arm, 0.1, STEEL, C.S_METAL, sd)
	LandmarkBuilder._lamp(c, base + Vector3(0, h - 0.2, 0) + arm)
	c.glows.append(base + arm)
	c.trunks.append([base, 0.18, h])


static func _sign(c: WorldCell, xf: Transform3D, w: float, h: float, bg: Color, fg: Color, text: String, sd: float) -> void:
	c._sign_plate(xf, w, h, bg, fg, text, sd, 2)


static func _tube(buf: GeoBuf, xf: Transform3D, stations: Array, segs: int, col: Color, st: int, sd: float) -> void:
	## Tubo deitado ao longo de +Z local: stations = [[z, raio, raio vertical?], ...] (pontas fechadas).
	var rings: Array = []
	for stn: Array in stations:
		var ring: Array = []
		var z: float = stn[0]
		var rx: float = stn[1]
		var ry: float = stn[2] if stn.size() > 2 else rx
		for k in segs:
			var a := TAU * k / segs
			var nl := Vector3(cos(a) / maxf(rx, 0.01), sin(a) / maxf(ry, 0.01), 0.0).normalized()
			ring.append([xf * Vector3(cos(a) * rx, sin(a) * ry, z), (xf.basis * nl).normalized()])
		rings.append(ring)
	for j in rings.size() - 1:
		var r0: Array = rings[j]
		var r1: Array = rings[j + 1]
		for k in segs:
			var k2 := (k + 1) % segs
			var i0 := buf.vert(r0[k][0], r0[k][1], col, Vector2(k, j), Vector2(st, sd))
			var i1 := buf.vert(r0[k2][0], r0[k2][1], col, Vector2(k + 1, j), Vector2(st, sd))
			var i2 := buf.vert(r1[k2][0], r1[k2][1], col, Vector2(k + 1, j + 1), Vector2(st, sd))
			var i3 := buf.vert(r1[k][0], r1[k][1], col, Vector2(k, j + 1), Vector2(st, sd))
			var a: Vector3 = r0[k][0]
			var b: Vector3 = r0[k2][0]
			var cc: Vector3 = r1[k2][0]
			if (b - a).cross(cc - a).dot(r0[k][1]) > 0.0:
				buf.tri(i0, i2, i1)
				buf.tri(i0, i3, i2)
			else:
				buf.tri(i0, i1, i2)
				buf.tri(i0, i2, i3)


# ------------------------------------------------------------------ autódromo

static func _autodromo(c: WorldCell, s: Dictionary, r: RandomNumberGenerator) -> void:
	var cir := _circuit
	if cir.is_empty():
		return
	var cfg: Dictionary = cir["cfg"]
	var pts: PackedVector2Array = cir["pts"]
	var tan: PackedVector2Array = cir["tan"]
	var rad: PackedFloat32Array = cir["rad"]
	var arc: PackedFloat32Array = cir["arc"]
	var rl: PackedFloat32Array = cir["room_l"]
	var rr: PackedFloat32Array = cir["room_r"]
	var N := pts.size()
	var hw := float(cfg.get("largura", 14.0)) * 0.5
	var zr := float(cfg.get("zebra_raio", 160.0))
	var zw := float(cfg.get("zebra_largura", 1.4))
	var gr := float(cfg.get("brita_raio", 120.0))
	var gw := float(cfg.get("brita_largura", 28.0))
	var folga := float(cfg.get("barreira_folga", 12.0))
	var sd := 0.37
	var bx: Dictionary = cfg["boxes"]
	var pit_x := float(bx["x"])
	var pit_z0 := float(bx["z0"])
	var pit_z1 := float(bx["z1"])
	for i in N:
		var j := (i + 1) % N
		var a := pts[i]
		var b := pts[j]
		var mid := to_world(s, (a.x + b.x) * 0.5, (a.y + b.y) * 0.5)
		if not _near_cell(c, mid, 0.0) or not _here(c, mid):
			continue
		var na := Vector2(-tan[i].y, tan[i].x)
		var nb := Vector2(-tan[j].y, tan[j].x)
		var sa := arc[i]
		var sb := arc[i] + a.distance_to(b)
		# asfalto (dois pedaços para a pintura seguir o eixo)
		for half: float in [-1.0, 1.0]:
			var o0 := 0.0
			var o1 := hw * half
			var q0 := _P(c, s, a.x + na.x * o0, a.y + na.y * o0, 0.06)
			var q1 := _P(c, s, b.x + nb.x * o0, b.y + nb.y * o0, 0.06)
			var q2 := _P(c, s, b.x + nb.x * o1, b.y + nb.y * o1, 0.06)
			var q3 := _P(c, s, a.x + na.x * o1, a.y + na.y * o1, 0.06)
			c.roads.quad(q0, q1, q2, q3, Vector3.UP, Color.WHITE, Vector2(o0, sa), Vector2(o0, sb), Vector2(o1, sb), Vector2(o1, sa), Vector2(ASPH, 0.0))
		var R := absf(rad[i])
		var outer := -1.0 if rad[i] > 0.0 else 1.0     # lado de fora da curva (+1 = +normal)
		for side: float in [-1.0, 1.0]:
			var room := (rl[i] if side > 0.0 else rr[i]) - hw - 3.0
			var x0 := hw * side
			# zebra nas curvas
			if R < zr and room > zw:
				var x1 := (hw + zw) * side
				var z0 := _P(c, s, a.x + na.x * x0, a.y + na.y * x0, 0.09)
				var z1 := _P(c, s, b.x + nb.x * x0, b.y + nb.y * x0, 0.09)
				var z2 := _P(c, s, b.x + nb.x * x1, b.y + nb.y * x1, 0.11)
				var z3 := _P(c, s, a.x + na.x * x1, a.y + na.y * x1, 0.11)
				c.roads.quad(z0, z1, z2, z3, Vector3.UP, Color.WHITE, Vector2(0, sa), Vector2(0, sb), Vector2(zw, sb), Vector2(zw, sa), Vector2(KERB, 0.0))
			var start := hw + (zw if R < zr else 0.0)
			# brita do lado de fora das curvas fechadas
			var gwid := 0.0
			if R < gr and side == outer and room > start + 4.0:
				gwid = minf(gw, room - start - 2.0)
				var g0 := start * side
				var g1 := (start + gwid) * side
				var p0 := _P(c, s, a.x + na.x * g0, a.y + na.y * g0, 0.05)
				var p1 := _P(c, s, b.x + nb.x * g0, b.y + nb.y * g0, 0.05)
				var p2 := _P(c, s, b.x + nb.x * g1, b.y + nb.y * g1, 0.05)
				var p3 := _P(c, s, a.x + na.x * g1, a.y + na.y * g1, 0.05)
				c.roads.quad(p0, p1, p2, p3, Vector3.UP, Color.WHITE, Vector2(0, sa), Vector2(0, sb), Vector2(gwid, sb), Vector2(gwid, sa), Vector2(GRAVEL, 0.0))
			# guard-rail do lado de fora (e dos dois lados na reta, menos onde fica o muro dos boxes)
			var on_straight := absf(a.x - (-300.0)) < 2.0 and a.y > pit_z0 - 40.0 and a.y < pit_z1 + 40.0
			if on_straight and side * na.x > 0.0:
				continue
			if side != outer and R < 400.0:
				continue
			var off := start + maxf(gwid + 2.0, folga)
			if off > (rl[i] if side > 0.0 else rr[i]) * 0.5:
				continue
			var ga := Vector2(a.x, a.y) + na * off * side
			var gb := Vector2(b.x, b.y) + nb * off * side
			var g0 := _P(c, s, ga.x, ga.y)
			var g1 := _P(c, s, gb.x, gb.y)
			var gm := (g0 + g1) * 0.5
			var L := Vector2(g1.x - g0.x, g1.z - g0.z).length()
			if L < 0.2:
				continue
			var yaw := atan2(g1.x - g0.x, g1.z - g0.z)
			var gxf := Transform3D(Basis(Vector3.UP, yaw), gm + Vector3(0, 0.55, 0))
			c.structs.box(gxf, Vector3(0.12, 0.34, L + 0.05), Color("#c9ccce"), C.S_METAL, C.S_METAL, sd)
			c.structs.box(Transform3D(gxf.basis, gm + Vector3(0, 0.3, 0)), Vector3(0.1, 0.6, 0.12), Color("#6d7275"), C.S_METAL, C.S_METAL, sd)
			c.boxes.append([Transform3D(gxf.basis, gm + Vector3(0, 0.45, 0)), Vector3(0.3, 0.9, L)])
			# pneus empilhados na saída das curvas fechadas
			if R < gr and side == outer and i % 2 == 0:
				for t in 3:
					LandmarkBuilder._cyl(c.structs, Vector3(gm.x, gm.y + t * 0.26, gm.z) + gxf.basis.x * (-0.55 * side), 0.34, 0.25, 10,
						Color("#1d1d1e") if t != 1 else (Color("#d23a2f") if i % 4 == 0 else WHITE), Vector2(C.S_PLAIN, sd))
	# linha de chegada, grid e pórtico de luzes
	var lz := float(cfg.get("largada_z", 0.0))
	_band(c, s, CHECKER, Vector2(-300.0 - hw, lz), Vector2(-300.0 + hw, lz), 0.9, 0.08)
	for k in 20:
		var gz := lz - 12.0 - k * 8.0
		var gx := -300.0 + (3.2 if k % 2 == 0 else -3.2)
		_band(c, s, CHECKER, Vector2(gx - 1.4, gz), Vector2(gx + 1.4, gz), 0.12, 0.08)
	var gant := to_world(s, -300.0, lz - 6.0)
	if _here(c, gant):
		var p0 := _P(c, s, -300.0 - hw - 1.5, lz - 6.0)
		var p1 := _P(c, s, -300.0 + hw + 1.5, lz - 6.0)
		_beam(c.structs, p0, p0 + Vector3(0, 7.2, 0), 0.45, STEEL, C.S_METAL, sd)
		_beam(c.structs, p1, p1 + Vector3(0, 7.2, 0), 0.45, STEEL, C.S_METAL, sd)
		c.trunks.append([p0, 0.4, 7.0])
		c.trunks.append([p1, 0.4, 7.0])
		var top := (p0 + p1) * 0.5 + Vector3(0, 7.0, 0)
		c.structs.box(Transform3D(_basis(s, PI * 0.5), top), Vector3(0.9, 1.2, hw * 2.0 + 3.0), DARK, C.S_METAL, C.S_METAL, sd)
		for k in 5:
			var lp := top + _basis(s) * Vector3(-2.4 + k * 1.2, -0.1, -0.5)
			c.structs.box(Transform3D(_basis(s), lp), Vector3(0.6, 0.6, 0.1), Color("#ff2a1c") if k < 3 else Color("#3b0b08"), C.S_GLOW, C.S_GLOW, 0.5)
	# boxes: pista de boxes, muro, garagens, paddock e torre
	var pw := 6.0
	_band(c, s, ASPH, Vector2(pit_x, pit_z0), Vector2(pit_x, pit_z1), pw, 0.07)
	_band(c, s, ASPH, Vector2(-300.0 + hw * 0.5, pit_z0 - 140.0), Vector2(pit_x, pit_z0), pw * 0.7, 0.065)
	_band(c, s, ASPH, Vector2(pit_x, pit_z1), Vector2(-300.0 + hw * 0.5, pit_z1 + 110.0), pw * 0.7, 0.065)
	var wall_x := -300.0 + hw + 3.0
	var nseg := int((pit_z1 - pit_z0) / 6.0)
	for k in nseg:
		var z0 := pit_z0 + k * 6.0
		var w := to_world(s, wall_x, z0 + 3.0)
		if not _here(c, w):
			continue
		var p := _P(c, s, wall_x, z0 + 3.0)
		var xf := Transform3D(_basis(s), p + Vector3(0, 0.6, 0))
		_solid(c, xf, Vector3(0.6, 1.2, 6.02), CONCRETE, C.S_PLAIN, C.S_PLAIN, sd)
		c.structs.box(Transform3D(xf.basis, p + Vector3(0, 2.6, 0)), Vector3(0.05, 2.8, 6.0), Color("#9aa0a3"), C.S_GRID, C.S_GRID, sd)
		if k % 3 == 0:
			_beam(c.structs, p + Vector3(0, 1.2, 0), p + Vector3(0, 4.1, 0), 0.08, STEEL, C.S_METAL, sd)
	var gx := float(bx["garagem_x"])
	var ng := int(bx["garagens"])
	var gwid2 := float(bx["garagem_largura"])
	var gd := float(bx["garagem_fundo"])
	var team := [Color("#c0392b"), Color("#1f4e8c"), Color("#f2b134"), Color("#16a085"), Color("#e67e22"), Color("#7f8c8d"), Color("#8e44ad"), Color("#2c3e50"), Color("#27ae60"), Color("#d35400")]
	var gz0 := -ng * gwid2 * 0.5
	for k in ng:
		var gzc := gz0 + (k + 0.5) * gwid2
		var cen := gx + gd * 0.5
		if not _here(c, to_world(s, cen, gzc)):
			continue
		var base := _P(c, s, cen, gzc)
		var xf := Transform3D(_basis(s, -PI * 0.5), base + Vector3(0, 4.5, 0))
		_solid(c, xf, Vector3(gwid2 + 0.02, 9.0, gd), Color("#dcdad4"), C.S_PLASTER, C.S_LAJE, sd + k * 0.01, C.S_GLASS + C.FRONT)
		var tc: Color = team[(k / 2) % team.size()]
		# porta da garagem aberta, faixa da equipe e o andar de cima envidraçado
		var face := Transform3D(_basis(s, -PI * 0.5), base + _basis(s) * Vector3(-gd * 0.5 - 0.03, 0, 0))
		c.facades.box(face * Transform3D(Basis.IDENTITY, Vector3(0, 2.4, 0.08)), Vector3(gwid2 - 2.0, 4.8, 0.1), Color("#1b1c1e"), C.S_PLAIN, C.S_PLAIN, sd)
		c.facades.box(face * Transform3D(Basis.IDENTITY, Vector3(0, 5.3, 0.1)), Vector3(gwid2, 0.7, 0.12), tc, C.S_PLAIN, C.S_PLAIN, sd)
		# carro de corrida estacionado na porta
		_race_car(c, Transform3D(_basis(s, -PI * 0.5), _P(c, s, gx - 3.0, gzc)), tc, sd)
	# laje de cima com o centro de imprensa (vidro) por toda a fileira
	var row_mid := to_world(s, gx + gd * 0.5, 0.0)
	if _here(c, row_mid):
		var p := _P(c, s, gx + gd * 0.5, 0.0)
		var L := ng * gwid2
		var xf := Transform3D(_basis(s, -PI * 0.5), p + Vector3(0, 12.0, 0))
		c.facades.box(xf, Vector3(L, 6.0, gd - 2.0), Color("#8fa7b8"), C.S_GLASS, C.S_LAJE, sd, p.y + 9.0)
		c.facades.box(Transform3D(xf.basis, p + Vector3(0, 15.3, 0)), Vector3(L + 4.0, 0.6, gd + 4.0), Color("#e6e3dc"), C.S_PLAIN, C.S_PLAIN, sd)
		_sign(c, Transform3D(_basis(s, -PI * 0.5), p + _basis(s) * Vector3(-gd * 0.5 - 2.2, 17.4, 0)), 60.0, 3.2, Color("#14161a"), Color("#f2f2f2"), String(s["nome"]).to_upper(), sd)
	# torre de controle da prova
	var tw: Dictionary = cfg["torre"]
	var twp := to_world(s, float(tw["x"]), float(tw["z"]))
	if _here(c, twp):
		var p := _P(c, s, float(tw["x"]), float(tw["z"]))
		var nf := int(tw.get("andares", 6))
		for f in nf:
			var xf := Transform3D(_basis(s, -PI * 0.5), p + Vector3(0, 2.0 + f * 4.0, 0))
			var wid := 16.0 + (2.0 if f == nf - 1 else 0.0)
			_solid(c, xf, Vector3(wid, 4.0, 14.0), Color("#9fb4c3") if f > 0 else Color("#d8d5ce"), C.S_GLASS, C.S_LAJE, sd + f * 0.05)
		c.facades.box(Transform3D(_basis(s), p + Vector3(0, nf * 4.0 + 0.4, 0)), Vector3(20.0, 0.8, 20.0), WHITE, C.S_PLAIN, C.S_PLAIN, sd)
		_beam(c.structs, p + Vector3(0, nf * 4.0 + 0.8, 0), p + Vector3(0, nf * 4.0 + 9.0, 0), 0.15, STEEL, C.S_METAL, sd)
		# pódio ao pé da torre
		for k in 3:
			var hgt: float = [1.6, 1.1, 0.8][k]
			var ox := [0.0, -2.2, 2.2][k] as float
			var q := p + _basis(s) * Vector3(ox, 0, 16.0)
			_solid(c, Transform3D(_basis(s), q + Vector3(0, hgt * 0.5, 0)), Vector3(2.0, hgt, 2.2), WHITE, C.S_PLAIN, C.S_PLAIN, sd)
	# paddock: carretas das equipes atrás das garagens
	for k in ng / 3:
		var tz := gz0 + (k * 3 + 1.5) * gwid2
		var tx := gx + gd + 26.0
		if not _here(c, to_world(s, tx, tz)):
			continue
		var tr := Transform3D(_basis(s, PI), _P(c, s, tx, tz))
		LandmarkBuilder._truck(c, tr, team[k % team.size()], Color("#e9e7e1"), r)
	_floor_quad(c, s, APRON, gx + gd, gz0 - 20.0, gx + gd + 50.0, -gz0 + 20.0, 0.05)
	_floor_quad(c, s, APRON, pit_x + pw, gz0, gx, -gz0, 0.06)
	# estacionamento do público
	var est: Dictionary = cfg["estacionamento"]
	var ex := float(est["x"])
	var ez := float(est["z"])
	var ew := float(est["largura"]) * 0.5
	var el := float(est["comprimento"]) * 0.5
	_floor_quad(c, s, APRON, ex - ew + 50.0, ez - el, ex + ew, ez + el, 0.05, 10.0)
	for k in int(el * 2.0 / 40.0):
		var lzp := ez - el + 20.0 + k * 40.0
		var w := to_world(s, ex + 25.0, lzp)
		if _here(c, w):
			_lamp_post(c, _P(c, s, ex + 25.0, lzp), 9.0, _basis(s) * Vector3(1.2, 0, 0), sd)
	# arquibancadas
	for g: Dictionary in cfg["arquibancadas"]:
		_grandstand(c, s, g, sd)
	# postes de luz na reta e na entrada
	for k in 16:
		var lzp := -460.0 + k * 60.0
		var w := to_world(s, -300.0 - hw - folga - 3.0, lzp)
		if _here(c, w):
			_lamp_post(c, _P(c, s, -300.0 - hw - folga - 3.0, lzp), 12.0, _basis(s) * Vector3(2.0, 0, 0), sd)
	# portão, guarita e a via que leva da estrada até a pista
	var gate: Array = s.get("portao", [-float(s["meia_largura"]) + 4.0, -560.0])
	var gl := Vector2(float(gate[0]), float(gate[1]))
	var join := _nearest_on_track(pts, Vector2(-300.0, gl.y))
	_band(c, s, ASPH, gl, Vector2(join.x - hw * 0.8, join.y), 4.5, 0.065)
	if _here(c, to_world(s, gl.x + 6.0, gl.y + 10.0)):
		var q := _P(c, s, gl.x + 6.0, gl.y + 10.0)
		_solid(c, Transform3D(_basis(s), q + Vector3(0, 1.5, 0)), Vector3(4.0, 3.0, 3.0), Color("#e9e5da"), C.S_PLASTER, C.S_LAJE, sd)
		_sign(c, Transform3D(_basis(s, PI * 0.5), _P(c, s, gl.x - 2.0, gl.y - 9.0, 3.2)), 9.0, 2.2, Color("#c0392b"), Color("#ffffff"), "Autódromo · Entrada", sd)
	# cerca em volta do terreno (aberta no portão)
	_perimeter(c, s, gl, 14.0, Color("#9aa0a3"), C.S_GRID, 2.4, false)


static func _nearest_on_track(pts: PackedVector2Array, p: Vector2) -> Vector2:
	var best := pts[0]
	var bd := 1e18
	for q in pts:
		var d := q.distance_squared_to(p)
		if d < bd:
			bd = d
			best = q
	return best


static func _perimeter(c: WorldCell, s: Dictionary, gate: Vector2, gap: float, col: Color, style: int, h: float, solid := true) -> void:
	## Cerca ou muro em volta do retângulo do lugar, com abertura no portão.
	var hl: float = float(s["meio"]) - 2.0
	var hw: float = float(s["meia_largura"]) - 2.0
	var corners := [Vector2(-hw, -hl), Vector2(hw, -hl), Vector2(hw, hl), Vector2(-hw, hl)]
	for e in 4:
		var a: Vector2 = corners[e]
		var b: Vector2 = corners[(e + 1) % 4]
		var L := a.distance_to(b)
		var n := int(ceil(L / 5.0))
		for k in n:
			var p0 := a.lerp(b, float(k) / n)
			var p1 := a.lerp(b, float(k + 1) / n)
			var m := (p0 + p1) * 0.5
			if m.distance_to(gate) < gap:
				continue
			if not _here(c, to_world(s, m.x, m.y)):
				continue
			var w0 := _P(c, s, p0.x, p0.y)
			var w1 := _P(c, s, p1.x, p1.y)
			c._fence(w0, w1, h, 0.08 if style == C.S_GRID else 0.25, col, style, 0.4, true)
			if style == C.S_GRID:
				_beam(c.structs, w0, w0 + Vector3(0, h + 0.1, 0), 0.07, STEEL, C.S_METAL)


static func _grandstand(c: WorldCell, s: Dictionary, g: Dictionary, sd: float) -> void:
	## Arquibancada em degraus: assentos, paredes do fundo e dos lados, cobertura opcional. A
	## frente (para onde o público olha) depende de "lado": -1 = +x, 1 = -x, 0 = -z, 2 = +z.
	var gxc := float(g["x"])
	var gzc := float(g["z"])
	var Lg := float(g["comprimento"])
	var rows := int(g.get("fileiras", 15))
	var lado := int(g.get("lado", -1))
	var yaw := 0.0
	match lado:
		-1:
			yaw = PI * 0.5
		1:
			yaw = -PI * 0.5
		0:
			yaw = PI
		2:
			yaw = 0.0
	# no sistema da arquibancada: +Z olha para a pista, fileiras sobem para -Z
	var b := _basis(s, yaw)
	var base := _P(c, s, gxc, gzc)
	var depth := rows * 0.85
	var rise := rows * 0.45
	var nseg := maxi(1, int(ceil(Lg / 12.0)))
	for k in nseg:
		var x0 := -Lg * 0.5 + Lg * k / nseg
		var x1 := -Lg * 0.5 + Lg * (k + 1) / nseg
		var xm := (x0 + x1) * 0.5
		var wmid := base + b * Vector3(xm, 0, -depth * 0.5)
		if not _here(c, Vector2(wmid.x, wmid.z)):
			continue
		var segw := x1 - x0
		# degraus com colisão de 2 em 2 fileiras
		for rw in range(0, rows, 2):
			var zz := -rw * 0.85 - 0.85
			var yy := 0.6 + rw * 0.45
			var xf := Transform3D(b, base + b * Vector3(xm, yy * 0.5, zz))
			_solid(c, xf, Vector3(segw + 0.02, yy, 1.7), Color("#a9a7a1"), C.S_PLAIN, C.S_PLAIN, sd)
		# assentos coloridos por cima (o S_SEATS desenha as cadeiras)
		var a0 := base + b * Vector3(x0, 0.7, 0.0)
		var a1 := base + b * Vector3(x1, 0.7, 0.0)
		var t1 := base + b * Vector3(x1, 0.7 + rise, -depth)
		var t0 := base + b * Vector3(x0, 0.7 + rise, -depth)
		var nrm := (b * Vector3(0, depth, rise)).normalized()
		var seat := Color("#c0392b") if k % 3 == 0 else (Color("#e9e5da") if k % 3 == 1 else Color("#1f4e8c"))
		c.facades.quad(a0, a1, t1, t0, nrm, seat, Vector2(0, 0), Vector2(segw, 0), Vector2(segw, depth), Vector2(0, depth), Vector2(C.S_SEATS, sd))
		# parede do fundo
		var w0 := base + b * Vector3(x0, 0, -depth - 0.3)
		var w1 := base + b * Vector3(x1, 0, -depth - 0.3)
		c.facades.quad(w0, w1, w1 + Vector3(0, rise + 2.0, 0), w0 + Vector3(0, rise + 2.0, 0), b * Vector3(0, 0, -1), Color("#d9d6cf"),
			Vector2(0, 0), Vector2(segw, 0), Vector2(segw, rise + 2.0), Vector2(0, rise + 2.0), Vector2(C.S_GRID, sd))
		if bool(g.get("coberta", false)):
			var rh := rise + 9.0
			c.facades.box(Transform3D(b, base + b * Vector3(xm, rh, -depth * 0.45)), Vector3(segw + 0.05, 0.4, depth + 6.0), Color("#eeeeea"), C.S_METAL, C.S_METAL, sd)
			for zc: float in [-depth - 0.2]:
				var cp := base + b * Vector3(x0, 0, zc)
				_beam(c.structs, cp, cp + Vector3(0, rh, 0), 0.35, STEEL, C.S_METAL, sd)
	# laterais
	for sx: float in [-1.0, 1.0]:
		var wmid := base + b * Vector3(sx * Lg * 0.5, 0, -depth * 0.5)
		if not _here(c, Vector2(wmid.x, wmid.z)):
			continue
		var p0 := base + b * Vector3(sx * Lg * 0.5, 0, 0)
		var p1 := base + b * Vector3(sx * Lg * 0.5, 0, -depth - 0.3)
		c.facades.quad(p0, p1, p1 + Vector3(0, rise + 2.0, 0), p0 + Vector3(0, 1.0, 0), b * Vector3(sx, 0, 0), Color("#d9d6cf"),
			Vector2(0, 0), Vector2(depth, 0), Vector2(depth, rise + 2.0), Vector2(0, 1.0), Vector2(C.S_PLAIN, sd))


static func _race_car(c: WorldCell, xf: Transform3D, col: Color, sd: float) -> void:
	## Carro de fórmula para cenário (monoposto aberto, asa na frente e atrás, rodas expostas).
	var b := xf.basis
	var p := xf.origin
	_tube(c.structs, Transform3D(b, p + b * Vector3(0, 0.42, 0)), [[-2.4, 0.05, 0.05], [-2.1, 0.32, 0.22], [-0.4, 0.42, 0.34], [0.6, 0.36, 0.3], [2.0, 0.16, 0.12], [2.55, 0.04, 0.04]], 10, col, C.S_METAL, sd)
	c.structs.box(Transform3D(b, p + b * Vector3(0, 0.38, -0.6)), Vector3(1.4, 0.4, 1.6), col, C.S_METAL, C.S_METAL, sd)
	c.structs.box(Transform3D(b, p + b * Vector3(0, 0.12, 2.55)), Vector3(1.8, 0.06, 0.45), DARK, C.S_METAL, C.S_METAL, sd)
	c.structs.box(Transform3D(b, p + b * Vector3(0, 0.95, -2.35)), Vector3(1.0, 0.08, 0.5), DARK, C.S_METAL, C.S_METAL, sd)
	for sx: float in [-0.5, 0.5]:
		c.structs.box(Transform3D(b, p + b * Vector3(sx, 0.7, -2.35)), Vector3(0.05, 0.6, 0.5), col, C.S_METAL, C.S_METAL, sd)
	c.structs.box(Transform3D(b, p + b * Vector3(0, 0.75, -0.3)), Vector3(0.36, 0.3, 0.36), Color("#f2d16b"), C.S_PLAIN, C.S_PLAIN, sd)
	var wb := b * Basis(Vector3.FORWARD, PI * 0.5)
	for wp: Vector3 in [Vector3(-0.85, 0.33, 1.6), Vector3(0.85, 0.33, 1.6), Vector3(-0.85, 0.36, -1.5), Vector3(0.85, 0.36, -1.5)]:
		c.structs.box(Transform3D(wb, p + b * wp), Vector3(0.68 if wp.z < 0 else 0.62, 0.38 if wp.z < 0 else 0.3, 0.68 if wp.z < 0 else 0.62), Color("#161617"), C.S_PLAIN, C.S_PLAIN, sd)


# ------------------------------------------------------------------ aeroporto

static func _airport(c: WorldCell, s: Dictionary, r: RandomNumberGenerator) -> void:
	## Sistema do marco: +Z sai da pista; a pista de pouso corre em x, a "pista_dist" m para -Z.
	var hl: float = s["meio"]          # meio fundo (ao longo de +Z)
	var hw: float = s["meia_largura"]  # meia frente (paralela à pista)
	var big := String(s.get("porte", "grande")) == "grande"
	var sd := 0.41
	var off: float = s["pista_dist"]
	var apron_z0 := -hl + 6.0
	var apron_z1 := apron_z0 + (150.0 if big else 110.0)
	var term_d := 50.0 if big else 34.0
	var term_z := apron_z1 + term_d * 0.5 + 4.0
	var term_w := minf(hw * 2.0 * (0.62 if big else 0.6), 340.0)
	# pista de táxi paralela, entre a pista de pouso e o pátio, e as ligações
	var taxi_z := -off + 75.0
	_band(c, s, TAXI, Vector2(-hw + 10.0, taxi_z), Vector2(hw - 10.0, taxi_z), 11.5, 0.07)
	for tx: float in [-hw + 12.0, hw - 12.0, -hw * 0.2, hw * 0.35]:
		_band(c, s, TAXI, Vector2(tx, taxi_z), Vector2(tx, apron_z0), 11.5, 0.075)
	for tx: float in [-hw + 12.0, hw - 12.0]:
		_band(c, s, TAXI, Vector2(tx, -off + 28.0), Vector2(tx, taxi_z), 11.5, 0.075)
	# pátio de concreto
	_floor_quad(c, s, APRON, -hw + 4.0, apron_z0, hw - 4.0, apron_z1, 0.06, 7.5)
	# terminal
	var n_stands := 8 if big else 4
	var stand_w := term_w / n_stands
	var tmid := to_world(s, 0.0, term_z)
	var tseg := maxi(1, int(ceil(term_w / 30.0)))
	for k in tseg:
		var x0 := -term_w * 0.5 + term_w * k / tseg
		var x1 := -term_w * 0.5 + term_w * (k + 1) / tseg
		var xm := (x0 + x1) * 0.5
		if not _here(c, to_world(s, xm, term_z)):
			continue
		var p := _P(c, s, xm, term_z)
		var xf := Transform3D(_basis(s), p + Vector3(0, 7.0, 0))
		_solid(c, xf, Vector3(x1 - x0 + 0.02, 14.0, term_d), Color("#a9bccb"), C.S_GLASS, C.S_LAJE, sd + k * 0.02, C.S_GLASS + C.FRONT)
		# cobertura em onda, mais larga que o prédio
		var y0 := p.y + 14.0
		for e in 6:
			var za := term_z - term_d * 0.5 - 6.0 + (term_d + 12.0) * e / 6.0
			var zb := term_z - term_d * 0.5 - 6.0 + (term_d + 12.0) * (e + 1) / 6.0
			var ha := y0 + 0.4 + sin(PI * e / 6.0) * 3.2
			var hb := y0 + 0.4 + sin(PI * (e + 1) / 6.0) * 3.2
			var w0 := to_world(s, x0, za)
			var w1 := to_world(s, x1, za)
			var w2 := to_world(s, x1, zb)
			var w3 := to_world(s, x0, zb)
			c.facades.quad(Vector3(w0.x, ha, w0.y), Vector3(w1.x, ha, w1.y), Vector3(w2.x, hb, w2.y), Vector3(w3.x, hb, w3.y), Vector3.UP,
				Color("#e8e8e4"), Vector2(0, 0), Vector2(x1 - x0, 0), Vector2(x1 - x0, zb - za), Vector2(0, zb - za), Vector2(C.S_METAL, sd))
	if _here(c, tmid):
		var p := _P(c, s, 0.0, term_z + term_d * 0.5 + 0.2)
		_sign(c, Transform3D(_basis(s), p + Vector3(0, 11.0, 0)), 70.0, 3.6, Color("#0f2340"), Color("#ffffff"), String(s["nome"]), sd)
	# fingers e aviões nas posições
	var liv := [Color("#1f4e8c"), Color("#c0392b"), Color("#f2b134"), Color("#16a085"), Color("#2c3e50"), Color("#e67e22")]
	for k in n_stands:
		var sx := -term_w * 0.5 + stand_w * (k + 0.5)
		var stand := to_world(s, sx, apron_z1 - 40.0)
		# linha de entrada amarela
		_band(c, s, TAXI, Vector2(sx, apron_z0 + 4.0), Vector2(sx, apron_z1 - 6.0), 0.18, 0.08)
		if _here(c, to_world(s, sx + 8.0, apron_z1 - 10.0)):
			var a := _P(c, s, sx + 8.0, apron_z1 + 2.0, 5.0)
			var bb := _P(c, s, sx + 6.0, apron_z1 - 20.0, 5.0)
			bb.y = a.y
			var L := a.distance_to(bb)
			var yaw := atan2(bb.x - a.x, bb.z - a.z)
			c.facades.box(Transform3D(Basis(Vector3.UP, yaw), (a + bb) * 0.5), Vector3(3.2, 3.0, L), Color("#c9ccce"), C.S_METAL, C.S_METAL, sd)
			_beam(c.structs, bb - Vector3(0, 1.5, 0), Vector3(bb.x, c._ground(bb.x, bb.z), bb.z), 0.4, STEEL, C.S_METAL, sd)
			c.trunks.append([Vector3(bb.x, c._ground(bb.x, bb.z), bb.z), 0.4, 4.0])
		if not _here(c, stand):
			continue
		if r.randf() < 0.2:
			continue
		var pl := _P(c, s, sx, apron_z1 - 38.0)
		_airliner(c, Transform3D(_basis(s, PI), pl), liv[(k + int(s["semente"])) % liv.size()], big and k % 3 == 0, sd)
		# carrinhos de bagagem e escada
		for t in 3:
			var q := _P(c, s, sx + 12.0 + t * 3.2, apron_z1 - 52.0)
			c.structs.box(Transform3D(_basis(s), q + Vector3(0, 0.6, 0)), Vector3(1.6, 0.9, 2.6), Color("#d9d6cf"), C.S_METAL, C.S_METAL, sd)
		var tug := _P(c, s, sx - 10.0, apron_z1 - 25.0)
		_solid(c, Transform3D(_basis(s), tug + Vector3(0, 0.9, 0)), Vector3(2.4, 1.8, 4.6), Color("#f2b134"), C.S_METAL, C.S_METAL, sd)
	# torre de controle numa ponta do pátio
	var tw := Vector2(hw - 30.0, apron_z1 + 20.0)
	if _here(c, to_world(s, tw.x, tw.y)):
		var p := _P(c, s, tw.x, tw.y)
		var th := 42.0 if big else 26.0
		_solid(c, Transform3D(_basis(s), p + Vector3(0, 3.0, 0)), Vector3(16.0, 6.0, 16.0), Color("#d8d5ce"), C.S_PLASTER, C.S_LAJE, sd)
		LandmarkBuilder._cyl(c.facades, p, 3.6, th, 16, Color("#e6e3dc"), Vector2(C.S_PLAIN, sd))
		c.trunks.append([p, 3.6, th])
		LandmarkBuilder._cyl(c.facades, p + Vector3(0, th, 0), 7.5, 0.8, 16, Color("#e6e3dc"), Vector2(C.S_PLAIN, sd))
		LandmarkBuilder._cyl(c.facades, p + Vector3(0, th + 0.8, 0), 7.0, 4.2, 16, Color("#3d5a73"), Vector2(C.S_GLASS, sd))
		LandmarkBuilder._cyl(c.facades, p + Vector3(0, th + 5.0, 0), 7.8, 0.7, 16, Color("#e6e3dc"), Vector2(C.S_PLAIN, sd))
		_beam(c.structs, p + Vector3(0, th + 5.7, 0), p + Vector3(0, th + 12.0, 0), 0.12, STEEL, C.S_METAL, sd)
		LandmarkBuilder._lamp(c, p + Vector3(0, th + 12.2, 0), Color("#ff3b2a"))
	# lado da cidade: meio-fio de embarque e estacionamento
	var land_z := term_z + term_d * 0.5
	_band(c, s, ASPH, Vector2(-term_w * 0.5, land_z + 12.0), Vector2(term_w * 0.5, land_z + 12.0), 6.0, 0.06)
	_floor_quad(c, s, APRON, -term_w * 0.5, land_z + 22.0, term_w * 0.5, hl - 6.0, 0.055, 10.0)
	for k in int(term_w / 45.0):
		var lx := -term_w * 0.5 + 20.0 + k * 45.0
		if _here(c, to_world(s, lx, land_z + 40.0)):
			_lamp_post(c, _P(c, s, lx, land_z + 40.0), 10.0, _basis(s) * Vector3(0, 0, 1.5), sd)
	# tanques de combustível no canto
	var fz := Vector2(-hw + 30.0, apron_z1 + 30.0)
	if _here(c, to_world(s, fz.x, fz.y)):
		for t in 3:
			var q := _P(c, s, fz.x + t * 14.0, fz.y)
			LandmarkBuilder._cyl(c.facades, q, 5.0, 9.0, 18, Color("#eeeeea"), Vector2(C.S_METAL, sd))
			c.trunks.append([q, 5.0, 9.0])
	# postes altos do pátio
	for k in int(hw * 2.0 / 90.0):
		var lx := -hw + 45.0 + k * 90.0
		if _here(c, to_world(s, lx, apron_z0 + 8.0)):
			_lamp_post(c, _P(c, s, lx, apron_z0 + 8.0), 18.0, _basis(s) * Vector3(0, 0, 1.0), sd)


static func _airliner(c: WorldCell, xf: Transform3D, tail: Color, wide: bool, sd: float) -> void:
	## Avião de passageiros (fuselagem em tubo, asa enflechada, motores sob a asa, deriva pintada).
	## +Z = nariz.
	var k := 1.3 if wide else 1.0
	var b := xf.basis
	var p := xf.origin
	var body := Color("#f2f2ef")
	var R := 1.95 * k
	var Lh := 19.0 * k
	var yc := 2.6 * k + 0.6
	var fus := Transform3D(b, p + Vector3(0, yc, 0))
	_tube(c.facades, fus, [[-Lh - 5.0 * k, 0.25, 0.6], [-Lh, R * 0.65, R * 0.8], [-Lh + 7.0 * k, R, R], [Lh - 4.0 * k, R, R], [Lh, R * 0.8, R * 0.75], [Lh + 2.2 * k, R * 0.35, R * 0.3], [Lh + 2.8 * k, 0.05, 0.05]], 14, body, C.S_METAL, sd)
	c.boxes.append([Transform3D(b, p + Vector3(0, yc, 0)), Vector3(R * 2.0, R * 2.0, Lh * 2.0)])
	# janelas e faixa da companhia
	c.facades.box(Transform3D(b, p + b * Vector3(0, yc + R * 0.35, 0)), Vector3(R * 2.02, 0.28, Lh * 1.6), Color("#1b2430"), C.S_PLAIN, C.S_PLAIN, sd)
	c.facades.box(Transform3D(b, p + b * Vector3(0, yc - R * 0.2, 0)), Vector3(R * 2.03, 0.3, Lh * 1.8), tail, C.S_PLAIN, C.S_PLAIN, sd)
	c.facades.box(Transform3D(b, p + b * Vector3(0, yc + R * 0.55, Lh + 0.4 * k)), Vector3(R * 1.2, 0.5, 1.4), Color("#1b2430"), C.S_PLAIN, C.S_PLAIN, sd)
	# asas enflechadas (duas metades) e estabilizadores
	for sx: float in [-1.0, 1.0]:
		var span := 17.0 * k
		var root := p + b * Vector3(sx * R * 0.6, yc - R * 0.55, 1.0 * k)
		var tip := p + b * Vector3(sx * (R + span), yc - R * 0.2, -9.0 * k)
		var chord_r := 7.5 * k
		var chord_t := 2.0 * k
		var dz := b * Vector3(0, 0, 1)
		var top := Vector3.UP
		c.facades.quad(root + dz * chord_r * 0.5, tip + dz * chord_t * 0.5, tip - dz * chord_t * 0.5, root - dz * chord_r * 0.5, top, body,
			Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(C.S_METAL, sd))
		c.facades.quad(root + dz * chord_r * 0.5 - Vector3(0, 0.35, 0), tip + dz * chord_t * 0.5 - Vector3(0, 0.12, 0), tip - dz * chord_t * 0.5 - Vector3(0, 0.12, 0), root - dz * chord_r * 0.5 - Vector3(0, 0.35, 0), -top, Color("#c9ccce"),
			Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(C.S_METAL, sd))
		# ponta da asa levantada
		c.facades.box(Transform3D(b, tip + Vector3(0, 0.9 * k, 0) - dz * 0.3), Vector3(0.12, 1.8 * k, chord_t * 0.8), tail, C.S_PLAIN, C.S_PLAIN, sd)
		# motor
		var eng := p + b * Vector3(sx * (R + 5.5 * k), yc - R * 1.05, 3.0 * k)
		_tube(c.facades, Transform3D(b, eng), [[-2.4 * k, 0.6 * k], [-1.8 * k, 0.95 * k], [1.6 * k, 1.05 * k], [2.0 * k, 0.95 * k]], 12, Color("#d9dadb"), C.S_METAL, sd)
		c.facades.box(Transform3D(b, eng + b * Vector3(0, 0, 2.05 * k)), Vector3(1.7 * k, 1.7 * k, 0.05), Color("#26292c"), C.S_PLAIN, C.S_PLAIN, sd)
		# estabilizador horizontal
		var hs0 := p + b * Vector3(sx * 0.6, yc + 0.3, -Lh - 2.5 * k)
		var hs1 := p + b * Vector3(sx * 7.0 * k, yc + 0.6, -Lh - 5.5 * k)
		c.facades.quad(hs0 + dz * 2.3 * k, hs1 + dz * 0.9 * k, hs1 - dz * 0.9 * k, hs0 - dz * 2.3 * k, top, body,
			Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(C.S_METAL, sd))
	# deriva
	var fin0 := p + b * Vector3(0, yc + R * 0.8, -Lh + 1.0 * k)
	var fin1 := p + b * Vector3(0, yc + R + 7.0 * k, -Lh - 5.0 * k)
	var dz2 := b * Vector3(0, 0, 1)
	var side := b * Vector3(1, 0, 0)
	for sgn: float in [-1.0, 1.0]:
		c.facades.quad(fin0 + dz2 * 2.0 * k + side * 0.15 * sgn, fin1 + dz2 * 1.2 * k + side * 0.08 * sgn, fin1 - dz2 * 1.6 * k + side * 0.08 * sgn, fin0 - dz2 * 5.5 * k + side * 0.15 * sgn, side * sgn, tail,
			Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(C.S_PLAIN, sd))
	# trem de pouso
	for wp: Vector3 in [Vector3(0, 0, Lh - 4.0 * k), Vector3(-2.4 * k, 0, -0.5 * k), Vector3(2.4 * k, 0, -0.5 * k)]:
		var g := p + b * wp
		_beam(c.structs, g + Vector3(0, 0.5, 0), g + Vector3(0, yc - R * 0.9, 0), 0.22, STEEL, C.S_METAL, sd)
		c.structs.box(Transform3D(b * Basis(Vector3.FORWARD, PI * 0.5), g + Vector3(0, 0.55, 0)), Vector3(1.1, 0.5, 1.1), Color("#161617"), C.S_PLAIN, C.S_PLAIN, sd)


# ------------------------------------------------------------------ zoológico

static func _zoo(c: WorldCell, s: Dictionary, r: RandomNumberGenerator) -> void:
	var hl: float = s["meio"]
	var hw: float = s["meia_largura"]
	var sd := 0.29
	var gate := Vector2(0.0, hl - 2.0)
	_perimeter(c, s, gate, 9.0, Color("#d8cfb9"), C.S_MURO, 2.6)
	# portal da entrada com bilheteria
	if _here(c, to_world(s, 0.0, hl - 6.0)):
		for sx: float in [-1.0, 1.0]:
			var q := _P(c, s, sx * 7.5, hl - 4.0)
			_solid(c, Transform3D(_basis(s), q + Vector3(0, 3.5, 0)), Vector3(2.2, 7.0, 2.2), Color("#8a6b4c"), C.S_STONE, C.S_STONE, sd)
		var top := _P(c, s, 0.0, hl - 4.0, 7.4)
		c.facades.box(Transform3D(_basis(s), top), Vector3(17.5, 1.4, 2.4), Color("#5b4632"), C.S_WOOD, C.S_WOOD, sd)
		_sign(c, Transform3D(_basis(s), top + _basis(s) * Vector3(0, 0, 1.3)), 15.0, 1.3, Color("#2e4d2a"), Color("#f4efe0"), String(s["nome"]), sd)
		var tk := _P(c, s, 14.0, hl - 14.0)
		_solid(c, Transform3D(_basis(s), tk + Vector3(0, 1.6, 0)), Vector3(6.0, 3.2, 4.0), Color("#e9e1cf"), C.S_PLASTER, C.S_TELHA, sd, C.S_SHOP + C.FRONT)
	# caminhos: eixo central, anel e travessa entre as fileiras de recintos
	_band(c, s, WALK, Vector2(0.0, hl - 2.0), Vector2(0.0, hl * 0.5 + 18.0), 3.0, 0.07)
	_band(c, s, WALK, Vector2(-hw + 16.0, -hl * 0.1 - 4.0), Vector2(hw - 16.0, -hl * 0.1 - 4.0), 2.5, 0.07)
	_band(c, s, WALK, Vector2(-hw + 16.0, hl * 0.5 + 18.0), Vector2(hw - 16.0, hl * 0.5 + 18.0), 2.5, 0.07)
	_band(c, s, WALK, Vector2(-hw + 16.0, -hl + 20.0), Vector2(hw - 16.0, -hl + 20.0), 2.5, 0.07)
	for sx: float in [-1.0, 1.0]:
		_band(c, s, WALK, Vector2(sx * (hw - 16.0), -hl + 20.0), Vector2(sx * (hw - 16.0), hl * 0.5 + 18.0), 2.5, 0.07)
	# recintos
	for pen: Array in zoo_pens(s):
		_zoo_pen(c, s, pen, r, sd)
	# lanchonete e sanitários perto da entrada
	var caf := Vector2(-28.0, hl - 40.0)
	if _here(c, to_world(s, caf.x, caf.y)):
		var q := _P(c, s, caf.x, caf.y)
		_solid(c, Transform3D(_basis(s), q + Vector3(0, 2.0, 0)), Vector3(16.0, 4.0, 10.0), Color("#efe2c2"), C.S_PLASTER, C.S_TELHA, sd, C.S_SHOP + C.FRONT)
		c.facades.gable(Transform3D(_basis(s), q + Vector3(0, 4.0, 0)), 17.0, 11.0, 1.6, 0.5, Color("#a65233"), C.S_TELHA, sd)
		_sign(c, Transform3D(_basis(s), q + _basis(s) * Vector3(0, 4.6, 5.6)), 8.0, 1.0, Color("#a65233"), Color("#ffffff"), "Lanchonete", sd)
		for t in 6:
			var mq := _P(c, s, caf.x - 6.0 + (t % 3) * 6.0, caf.y + 11.0 + (t / 3) * 5.0)
			LandmarkBuilder._cyl(c.structs, mq, 0.6, 0.75, 10, Color("#6f4a3a"), Vector2(C.S_WOOD, sd))
			c.structs.cyl(mq + Vector3(0, 0.75, 0), 1.4, 0.06, 14, Color("#e9c39b"), Vector2(C.S_WOOD, sd), true)
	var wc := Vector2(28.0, hl - 40.0)
	if _here(c, to_world(s, wc.x, wc.y)):
		var q := _P(c, s, wc.x, wc.y)
		_solid(c, Transform3D(_basis(s), q + Vector3(0, 1.7, 0)), Vector3(10.0, 3.4, 6.0), Color("#cfe0e8"), C.S_PLASTER, C.S_LAJE, sd)
		_sign(c, Transform3D(_basis(s), q + _basis(s) * Vector3(0, 3.8, 3.1)), 5.0, 0.8, Color("#2e4d2a"), Color("#ffffff"), "Sanitários", sd)
	# árvores de sombra ao longo dos caminhos e postes
	for k in int((hw * 2.0 - 40.0) / 16.0):
		var x := -hw + 24.0 + k * 16.0
		for z: float in [hl * 0.5 + 24.0, -hl + 13.0]:
			var w := to_world(s, x, z)
			if _here(c, w) and absf(x) > 6.0:
				c._plant("ipe_amarelo" if k % 3 == 0 else "mata_media", Vector3(w.x, c._ground(w.x, w.y), w.y), 0.8 + 0.1 * (k % 3))
		if k % 3 == 1 and _here(c, to_world(s, x, hl * 0.5 + 14.0)):
			_lamp_post(c, _P(c, s, x, hl * 0.5 + 14.0), 5.0, _basis(s) * Vector3(0, 0, 0.8), sd)
	for k in int((hl * 1.5) / 20.0):
		var z := -hl + 30.0 + k * 20.0
		for x: float in [-hw + 9.0, hw - 9.0]:
			var w := to_world(s, x, z)
			if _here(c, w):
				c._plant("mata_media" if k % 2 == 0 else "embauba", Vector3(w.x, c._ground(w.x, w.y), w.y), 0.9)


static func _zoo_pen(c: WorldCell, s: Dictionary, pen: Array, r: RandomNumberGenerator, sd: float) -> void:
	var px: float = pen[0]
	var pz: float = pen[1]
	var w: float = pen[2]
	var d: float = pen[3]
	var sp: String = pen[4]
	var pond: bool = pen[5]
	# mureta com grade alta em volta e placa
	var corners := [Vector2(px - w * 0.5, pz - d * 0.5), Vector2(px + w * 0.5, pz - d * 0.5), Vector2(px + w * 0.5, pz + d * 0.5), Vector2(px - w * 0.5, pz + d * 0.5)]
	for e in 4:
		var a: Vector2 = corners[e]
		var b: Vector2 = corners[(e + 1) % 4]
		var L := a.distance_to(b)
		var n := int(ceil(L / 5.0))
		for k in n:
			var p0 := a.lerp(b, float(k) / n)
			var p1 := a.lerp(b, float(k + 1) / n)
			var m := (p0 + p1) * 0.5
			if not _here(c, to_world(s, m.x, m.y)):
				continue
			var w0 := _P(c, s, p0.x, p0.y)
			var w1 := _P(c, s, p1.x, p1.y)
			c._fence(w0, w1, 0.9, 0.3, Color("#b9ad94"), C.S_STONE, sd, true)
			c._fence(w0 + Vector3(0, 0.9, 0), w1 + Vector3(0, 0.9, 0), 2.6, 0.05, Color("#5d6366"), C.S_GRID, sd, true)
	var sign_at := Vector2(px, pz + d * 0.5 + 2.0)
	if _here(c, to_world(s, sign_at.x, sign_at.y)):
		var names := {"onca_pintada": "Onça-pintada", "anta": "Anta", "capivara": "Capivara", "jacare": "Jacaré-de-papo-amarelo",
			"onca_parda": "Onça-parda", "veado": "Veado-catingueiro", "quati": "Quati", "cachorro_do_mato": "Cachorro-do-mato",
			"tatu": "Tatu-galinha", "javali": "Javali"}
		_sign(c, Transform3D(_basis(s), _P(c, s, sign_at.x, sign_at.y, 1.4)), 4.6, 0.8, Color("#2e4d2a"), Color("#f4efe0"), String(names.get(sp, sp)), sd)
	# lago (capivara, anta, jacaré), abrigo de madeira, pedras e árvores dentro
	var mid := to_world(s, px, pz)
	if _here(c, mid):
		if pond:
			var poly := PackedVector2Array()
			var rr := minf(w, d) * 0.22
			var cen := to_world(s, px + w * 0.18, pz - d * 0.12)
			for k in 20:
				var a := TAU * k / 20.0
				var wob := 1.0 + 0.12 * sin(a * 3.0 + px)
				poly.append(cen + Vector2(cos(a), sin(a)) * rr * wob)
			c.waters.append({"poly": poly, "y": c._ground(cen.x, cen.y) + 0.05, "kind": "lago"})
		var sh := _P(c, s, px - w * 0.3, pz - d * 0.3)
		_solid(c, Transform3D(_basis(s), sh + Vector3(0, 1.3, 0)), Vector3(5.0, 2.6, 4.0), Color("#7a5a3a"), C.S_WOOD, C.S_WOOD, sd)
		c.facades.gable(Transform3D(_basis(s), sh + Vector3(0, 2.6, 0)), 5.6, 4.6, 1.0, 0.3, Color("#8a7a52"), C.S_PALHA, sd)
		var mix: Array = ["rocha", "rocha", "mata_media", "mata_media", "embauba", "arbusto", "arbusto", "samambaia"]
		for k in 22:
			mix.append("capim_alto" if k % 3 == 0 else "capim")
		if sp == "capivara" or sp == "jacare" or sp == "anta":
			mix.append_array(["taboa", "taboa", "taboa"])
		for k in mix.size():
			var q := to_world(s, px + r.randf_range(-w * 0.42, w * 0.42), pz + r.randf_range(-d * 0.42, d * 0.42))
			c._plant(String(mix[k]), Vector3(q.x, c._ground(q.x, q.y), q.y), r.randf_range(0.6, 1.1))


# ------------------------------------------------------------------ camping

static func _camping(c: WorldCell, s: Dictionary, r: RandomNumberGenerator) -> void:
	var hl: float = s["meio"]
	var hw: float = s["meia_largura"]
	var sd := 0.53
	# recepção e banheiros com chuveiro
	var rec := Vector2(-hw + 14.0, hl - 12.0)
	if _here(c, to_world(s, rec.x, rec.y)):
		var q := _P(c, s, rec.x, rec.y)
		c._occ_rect(q.x, q.z, 14.0, 12.0, float(s["rot"]))
		_solid(c, Transform3D(_basis(s), q + Vector3(0, 1.6, 0)), Vector3(8.0, 3.2, 6.0), Color("#8a6b4c"), C.S_TIMBER, C.S_WOOD, sd, C.S_WOOD + C.FRONT)
		c.facades.gable(Transform3D(_basis(s), q + Vector3(0, 3.2, 0)), 9.0, 7.0, 1.6, 0.5, Color("#6f4a3a"), C.S_TELHA, sd)
		_sign(c, Transform3D(_basis(s), q + _basis(s) * Vector3(0, 4.2, 3.6)), 9.0, 1.1, Color("#3d5a2e"), Color("#f4efe0"), String(s["nome"]), sd)
	var wc := Vector2(hw - 16.0, 0.0)
	if _here(c, to_world(s, wc.x, wc.y)):
		var q := _P(c, s, wc.x, wc.y)
		c._occ_rect(q.x, q.z, 16.0, 12.0, float(s["rot"]))
		_solid(c, Transform3D(_basis(s), q + Vector3(0, 1.5, 0)), Vector3(10.0, 3.0, 6.0), Color("#e8e2d2"), C.S_PLASTER, C.S_LAJE, sd)
		_sign(c, Transform3D(_basis(s, -PI * 0.5), q + _basis(s) * Vector3(-5.1, 2.4, 0)), 5.0, 0.8, Color("#3d5a2e"), Color("#ffffff"), "Banheiros e chuveiros", sd)
	_band(c, s, 5, Vector2(rec.x, hl - 2.0), Vector2(rec.x + 10.0, -hl + 10.0), 2.0, 0.05)
	# lotes com barraca, mesa, churrasqueira; um ou outro com fogueira acesa
	var tents := [Color("#e67e22"), Color("#2e86c1"), Color("#27ae60"), Color("#c0392b"), Color("#f1c40f"), Color("#7f8c8d"), Color("#16a085")]
	var rows := int((hl * 2.0 - 40.0) / 26.0)
	for j in rows:
		for i in 3:
			var lx := -hw * 0.45 + i * hw * 0.42 + r.randf_range(-3.0, 3.0)
			var lz := -hl + 22.0 + j * 26.0 + r.randf_range(-2.0, 2.0)
			var w := to_world(s, lx, lz)
			if not _here(c, w):
				continue
			if r.randf() < 0.25:
				continue
			var q := _P(c, s, lx, lz)
			c._occ_rect(q.x, q.z, 10.0, 10.0, float(s["rot"]))
			var yaw := r.randf_range(-0.4, 0.4)
			var tb := _basis(s, yaw)
			var tcol: Color = tents[r.randi() % tents.size()]
			var tw := r.randf_range(2.2, 3.4)
			var tl := r.randf_range(2.4, 3.6)
			c.facades.gable(Transform3D(tb, q + Vector3(0, 0.05, 0)), tw, tl, r.randf_range(1.2, 1.6), 0.0, tcol, C.S_PLAIN, sd)
			c.facades.box(Transform3D(tb, q + tb * Vector3(0, 0.4, tl * 0.5)), Vector3(0.7, 0.8, 0.02), tcol.darkened(0.4), C.S_PLAIN, C.S_PLAIN, sd)
			var mesa := q + tb * Vector3(tw + 1.6, 0, 0)
			c.structs.box(Transform3D(tb, mesa + Vector3(0, 0.74, 0)), Vector3(0.9, 0.06, 1.8), Color("#8a6b4c"), C.S_WOOD, C.S_WOOD, sd)
			for bs: float in [-0.75, 0.75]:
				c.structs.box(Transform3D(tb, mesa + tb * Vector3(bs, 0.44, 0)), Vector3(0.3, 0.05, 1.8), Color("#7a5a3a"), C.S_WOOD, C.S_WOOD, sd)
			if r.randf() < 0.45:
				var f := q + tb * Vector3(-1.0, 0, -tl * 0.5 - 2.4)
				for k in 7:
					var a := TAU * k / 7.0
					c.structs.box(Transform3D(Basis.IDENTITY, f + Vector3(cos(a) * 0.55, 0.1, sin(a) * 0.55)), Vector3(0.25, 0.2, 0.25), Color("#7d7a73"), C.S_STONE, C.S_STONE, sd)
				c.fires.append(f + Vector3(0, 0.2, 0))
			else:
				var g := q + tb * Vector3(-tw - 1.0, 0, 0)
				_solid(c, Transform3D(tb, g + Vector3(0, 0.5, 0)), Vector3(0.9, 1.0, 0.7), Color("#b5653f"), C.S_BRICK, C.S_PLAIN, sd)
			if j % 2 == 0 and i == 1:
				_lamp_post(c, q + tb * Vector3(0, 0, -6.0), 3.6, Vector3.ZERO, sd)
