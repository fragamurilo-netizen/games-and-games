class_name WildBuilder
extends RefCounted
## A forma dos lugares do campo (Wilds) dentro de uma célula do mapa: cabana de madeira, casa de
## campo com terreiro, cerca, poço, galinheiro e horta, acampamento com barracas e fogueira,
## caverna (lapa) na encosta, mirante com cruzeiro, lagoa com taboa, cachoeira em degraus com poços,
## povoado na beira da estrada (casas, capela, venda, bar, escola, pracinha, postes) e as trilhas
## de terra. Roda na thread da célula: só escreve nos buffers da WorldCell.

const C = preload("res://scripts/world/costa_verde/world_cell.gd")
const CRAFT = preload("res://scripts/world/costa_verde/field_craft.gd")


static func build(c: WorldCell) -> void:
	var w: Wilds = c.data.wilds
	if w == null:
		return
	var here := Vector2i(c.cx, c.cz)
	# trilhas primeiro (marcam o chão para as plantas não nascerem em cima)
	for t: Dictionary in w.trails_in_cell(c.cx, c.cz):
		_trail(c, t["pts"])
	for s: Dictionary in w.sites_in_cell(c.cx, c.cz):
		_reserve(c, s)
		if String(s["tipo"]) == "marco":
			LandmarkBuilder.per_cell(c, s)
		if w.home_cell(s) != here:
			continue
		var r := RandomNumberGenerator.new()
		r.seed = int(s.get("semente", s["id"])) * 31 + 7
		match String(s["tipo"]):
			"lagoa":
				_pond(c, s, r)
			"cabana":
				_cabin(c, s, r)
			"casa_campo":
				_farmhouse(c, s, r)
			"acampamento":
				_camp(c, s, r)
			"caverna":
				_cave(c, s, r)
			"mirante":
				_lookout(c, s, r)
			"cachoeira":
				_waterfall(c, s, r)
			"povoado":
				_village(c, s, r)
			"piquete":
				_paddock(c, s, r)
			"marco":
				LandmarkBuilder.build(c, s, r)
	preload("res://scripts/world/costa_verde/shore_details.gd").build(c)


static func _reserve(c: WorldCell, s: Dictionary) -> void:
	## Chão ocupado (sem árvore no meio da casa, da barraca ou da lagoa).
	var x: float = s["x"]
	var z: float = s["z"]
	match String(s["tipo"]):
		"povoado":
			for h: Dictionary in s["casas"]:
				c._occ_rect(h["x"], h["z"], float(h["w"]) + 14.0, float(h["d"]) + 12.0, h["rot"])
		"lagoa":
			var rr: float = float(s["r"]) * 1.35
			c._occ_rect(x, z, rr * 2.0 * float(s["sx"]), rr * 2.0 / float(s["sx"]), -float(s["rot"]))
		"cachoeira":
			pass
		"marco":
			LandmarkBuilder.reserve(c, s)
		"piquete":
			c._occ_rect(x, z, float(s["w"]) + 2.0, float(s["d"]) + 2.0, s["rot"])
		"caverna":
			c._occ_rect(x, z, 16.0, 16.0, s["rot"])
		_:
			var rr: float = s["r"]
			c._occ_rect(x, z, rr * 2.0, rr * 2.0, s["rot"])


static func _g(c: WorldCell, p: Vector3) -> Vector3:
	return Vector3(p.x, c._ground(p.x, p.z), p.z)


static func _rock(c: WorldCell, p: Vector3, size: Vector3, yaw: float, solid := true) -> void:
	c._plant_xf("rocha", Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(size.x / 1.8, size.y / 1.6, size.z / 1.8)), p))
	if solid and size.y > 0.7:
		c.boxes.append([Transform3D(Basis(Vector3.UP, yaw), p + Vector3(0, size.y * 0.35, 0)), Vector3(size.x * 0.9, size.y * 0.8, size.z * 0.9)])


# ------------------------------------------------------------------ trilha

static func _trail(c: WorldCell, pts: PackedVector2Array) -> void:
	var dirt := Color("#7b6247")
	var cell := Rect2(c.ox - 12.0, c.oz - 12.0, C.CELL + 24.0, C.CELL + 24.0)
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		if not cell.has_point(a) and not cell.has_point(b):
			continue
		var L := a.distance_to(b)
		var n := maxi(1, int(ceil(L / 2.5)))
		var dir := (b - a) / maxf(L, 0.01)
		var side := Vector2(-dir.y, dir.x)
		var prev_l := Vector3.INF
		var prev_r := Vector3.INF
		for k in n + 1:
			var p := a.lerp(b, float(k) / n)
			var wd := 0.62 + 0.18 * sin(p.x * 0.37 + p.y * 0.21)
			var l2 := p - side * wd
			var r2 := p + side * wd
			var l := Vector3(l2.x, c._ground(l2.x, l2.y) + 0.06, l2.y)
			var r := Vector3(r2.x, c._ground(r2.x, r2.y) + 0.06, r2.y)
			if c.data.flags_at(p.x, p.y) & (WorldData.F_VIA | WorldData.F_URB):
				prev_l = Vector3.INF
				continue
			c._occ_mark(p.x, p.y)
			c._occ_mark(l.x, l.z)
			c._occ_mark(r.x, r.z)
			if prev_l != Vector3.INF:
				var shade := dirt.darkened(0.08 * sin(p.x * 0.9 + p.y * 0.5))
				c.trails_buf.quad(prev_l, prev_r, r, l, Vector3.UP, shade, Vector2(-wd, 0), Vector2(wd, 0), Vector2(wd, 2.5), Vector2(-wd, 2.5), Vector2(0, 0))
			prev_l = l
			prev_r = r


# ------------------------------------------------------------------ lagoa

static func _pond(c: WorldCell, s: Dictionary, r: RandomNumberGenerator) -> void:
	var poly := Wilds.pond_outline(s, 44)
	var lvl: float = s["nivel"]
	c.waters.append({"poly": poly, "y": lvl, "kind": "lago"})
	# taboa e capim alto na beira, algumas pedras
	for i in poly.size():
		var p := poly[i]
		var ctr := Vector2(s["x"], s["z"])
		var out := (p - ctr).normalized()
		if r.randf() < 0.55:
			var q := p + out * r.randf_range(-1.5, 1.8)
			c._plant("taboa", Vector3(q.x, c._ground(q.x, q.y) - 0.05, q.y), r.randf_range(0.8, 1.3))
		if r.randf() < 0.35:
			var q2 := p + out * r.randf_range(2.0, 5.0)
			c._plant("capim_alto", Vector3(q2.x, c._ground(q2.x, q2.y) - 0.05, q2.y), r.randf_range(0.8, 1.4))
		if r.randf() < 0.08:
			var q3 := p + out * r.randf_range(1.0, 3.0)
			_rock(c, _g(c, Vector3(q3.x, 0, q3.y)), Vector3(1.0, 0.6, 1.2) * r.randf_range(0.7, 1.6), r.randf() * TAU, false)
	# vitórias-régias / aguapés
	for k in r.randi_range(3, 9):
		var a := r.randf() * TAU
		var d := r.randf_range(0.2, 0.75) * float(s["r"])
		var q := Vector3(float(s["x"]) + cos(a) * d, lvl + 0.03, float(s["z"]) + sin(a) * d)
		c.structs.cyl(q, r.randf_range(0.35, 0.9), 0.02, 9, Color("#4f7d36"), Vector2(C.S_PLAIN, 30.0 + k))
	# trapiche de pesca
	if r.randf() < 0.4:
		var i := r.randi() % poly.size()
		var edge := poly[i]
		var into := (Vector2(s["x"], s["z"]) - edge).normalized()
		var yaw := atan2(into.x, into.y)
		var b := Basis(Vector3.UP, yaw)
		var start := Vector3(edge.x, lvl + 0.45, edge.y) - Vector3(into.x, 0, into.y) * 2.0
		var L := r.randf_range(5.0, 8.0)
		c.facades.box(Transform3D(b, start + b * Vector3(0, 0, L * 0.5)), Vector3(1.4, 0.12, L), Color("#8a6a48"), C.S_WOOD, C.S_WOOD, 0.3)
		for k in int(L / 2.0) + 1:
			for sx: float in [-0.6, 0.6]:
				var pp := start + b * Vector3(sx, 0, k * 2.0)
				c.structs.cyl(Vector3(pp.x, lvl - 1.5, pp.z), 0.08, 2.0, 6, Color("#5e4632"), Vector2(C.S_WOOD, 30.0))
		c.boxes.append([Transform3D(b, start + b * Vector3(0, -0.1, L * 0.5)), Vector3(1.4, 0.3, L)])


# ------------------------------------------------------------------ cabana

static func _cabin(c: WorldCell, s: Dictionary, r: RandomNumberGenerator) -> void:
	var w: float = s["w"]
	var d: float = s["d"]
	var b := Basis(Vector3.UP, float(s["rot"]))
	var p0 := _g(c, Vector3(s["x"], 0, s["z"]))
	var old: bool = s.get("abandonada", false)
	var wood := Color("#7a5638") if not old else Color("#6b5d4e")
	var seed_v := fmod(float(s["semente"]) * 0.137, 1.0) * 0.9
	var y := p0.y + 0.45
	var o := Vector3(p0.x, y, p0.z)
	# base de pedra e assoalho
	c.facades.box(Transform3D(b, o - Vector3(0, 0.25, 0)), Vector3(w + 0.4, 0.6, d + 0.4), Color("#8c857a"), C.S_STONE, C.S_WOOD, seed_v, p0.y - 0.6)
	# paredes de tábua (porta e janelas na frente pelo shader)
	c.facades.box(Transform3D(b, o + Vector3(0, 1.35, 0)), Vector3(w, 2.7, d), wood, C.S_WOOD, C.S_WOOD, 30.0 + seed_v, y, true, C.S_WOOD + C.FRONT)
	# telhado
	var roof := Color("#6f6a62") if r.randf() < 0.5 else Color("#5b4636")
	if old:
		roof = Color("#7c5b44")
	c.facades.gable(Transform3D(b, o + Vector3(0, 2.7, 0)), w, d, 1.5, 0.6, roof, C.S_ZINCO if roof.r < 0.45 or old else C.S_TELHA, seed_v)
	# varanda com dois esteios e banco
	var front := o + b * Vector3(0, -0.2, d * 0.5 + 1.0)
	c.facades.box(Transform3D(b, front), Vector3(w, 0.18, 2.0), wood.darkened(0.15), C.S_WOOD, C.S_WOOD, seed_v)
	for sx: float in [-1.0, 1.0]:
		var pp := o + b * Vector3(sx * (w * 0.5 - 0.2), -0.2, d * 0.5 + 1.85)
		c.structs.cyl(pp, 0.1, 2.6, 6, wood.darkened(0.3), Vector2(C.S_WOOD, 30.0 + seed_v))
	c.facades.box(Transform3D(b * Basis(Vector3.RIGHT, -0.18), o + b * Vector3(0, 2.55, d * 0.5 + 1.0)), Vector3(w + 0.4, 0.08, 2.3), roof, C.S_ZINCO, C.S_ZINCO, seed_v)
	c.facades.box(Transform3D(b, o + b * Vector3(w * 0.25, 0.25, d * 0.5 + 1.6)), Vector3(1.6, 0.08, 0.4), wood.lightened(0.1), C.S_WOOD, C.S_WOOD, seed_v)
	CRAFT.supports(c, Transform3D(b, o + b * Vector3(w * 0.25, -0.11, d * 0.5 + 1.6)), 0.58, 0.33, 0.34, wood)
	# chaminé de fogão a lenha
	if not old or r.randf() < 0.5:
		c.facades.box(Transform3D(b, o + b * Vector3(-w * 0.5 - 0.35, 1.9, -d * 0.2)), Vector3(0.7, 3.8, 0.8), Color("#857a6c"), C.S_STONE, C.S_STONE, seed_v, y)
	# lenha empilhada, toco com machado, tambor d'água
	var side := o + b * Vector3(w * 0.5 + 1.1, -0.45, 0)
	for k in 4:
		c.facades.box(Transform3D(b, side + b * Vector3(0, 0.15 + k * 0.28, 0)), Vector3(0.9, 0.26, 2.2), Color("#6e4f33").lightened(0.04 * k), C.S_WOOD, C.S_WOOD, seed_v)
	c._plant("toco", _g(c, o + b * Vector3(w * 0.5 + 2.6, 0, d * 0.5 + 2.4)), 1.0)
	c.structs.cyl(_g(c, o + b * Vector3(-w * 0.5 + 0.6, 0, d * 0.5 + 2.6)), 0.32, 0.9, 10, Color("#3e5a6b") if not old else Color("#7b4f33"), Vector2(C.S_METAL, 30.0 + seed_v))
	# colisão: casa e varanda
	c.boxes.append([Transform3D(b, o + Vector3(0, 1.35, 0)), Vector3(w, 2.9, d)])
	c.boxes.append([Transform3D(b, front), Vector3(w, 0.4, 2.0)])
	if not old:
		c.lights.append(o + b * Vector3(0, 2.4, d * 0.5 + 0.3))
	else:
		# mato tomando conta
		for k in 6:
			var q := o + b * Vector3(r.randf_range(-w, w) * 0.7, 0, r.randf_range(-d, d) * 0.8 + d * 0.5)
			c._plant("arbusto", _g(c, q), r.randf_range(0.6, 1.1))


# ------------------------------------------------------------------ casa de campo

static func _farmhouse(c: WorldCell, s: Dictionary, r: RandomNumberGenerator) -> void:
	var w: float = s["w"]
	var d: float = s["d"]
	var rot: float = s["rot"]
	var b := Basis(Vector3.UP, rot)
	var ctr := Vector3(s["x"], 0, s["z"])
	var pal: int = s["pal"]
	var kind := C.K_SITIO if pal % 3 != 0 else C.K_CASA
	c._building({"id": -1, "x": ctr.x, "z": ctr.z, "w": w, "d": d, "rot": rot, "floors": 1, "kind": kind, "pal": pal, "flags": 0, "dist": 0, "base": -9999.0})
	var seed_v := fmod(pal * 0.6180339, 1.0) * 0.98
	# terreiro cercado (cerca de arame com mourões; porteira na frente)
	var hw := w * 0.5 + r.randf_range(7.0, 11.0)
	var hd := d * 0.5 + r.randf_range(8.0, 12.0)
	var corners := [Vector3(-hw, 0, -hd), Vector3(hw, 0, -hd), Vector3(hw, 0, hd), Vector3(-hw, 0, hd)]
	for k in 4:
		var a: Vector3 = ctr + b * (corners[k] as Vector3)
		var e: Vector3 = ctr + b * (corners[(k + 1) % 4] as Vector3)
		if k == 2:
			# frente: porteira no meio
			var mid := (a + e) * 0.5
			var dir := (e - a).normalized()
			_wire_fence(c, a, mid - dir * 1.8, seed_v)
			_wire_fence(c, mid + dir * 1.8, e, seed_v)
			var gq := _g(c, mid)
			CRAFT.gate(c, b, gq)
			c.trails_buf_strip(gq, _g(c, Vector3(s["estrada"][0], 0, s["estrada"][1])), 3.0, Color("#86704f"))
			c.trails_buf_strip(gq, _g(c, ctr + b * Vector3(0, 0, d * 0.5 + 0.5)), 1.6, Color("#8f7a5a"))
		else:
			_wire_fence(c, a, e, seed_v)
	# poço com telhadinho
	var wp := _g(c, ctr + b * Vector3(-w * 0.5 - 3.0, 0, d * 0.5 + 3.0))
	c.structs.cyl(wp, 0.75, 0.85, 12, Color("#9a948a"), Vector2(C.S_STONE, 30.0 + seed_v))
	for sx: float in [-0.7, 0.7]:
		c.facades.box(Transform3D(b, wp + b * Vector3(sx, 1.1, 0)), Vector3(0.1, 1.6, 0.1), Color("#6e5039"), C.S_WOOD, C.S_WOOD, seed_v)
	c.facades.gable(Transform3D(b, wp + Vector3(0, 1.9, 0)), 1.8, 1.4, 0.5, 0.1, Color("#8f4a2f"), C.S_TELHA, seed_v)
	c.boxes.append([Transform3D(b, wp + Vector3(0, 0.45, 0)), Vector3(1.5, 0.9, 1.5)])
	# galinheiro
	var gp := _g(c, ctr + b * Vector3(w * 0.5 + 4.5, 0, -d * 0.25))
	c.facades.box(Transform3D(b, gp + Vector3(0, 0.8, 0)), Vector3(3.2, 1.6, 2.4), Color("#8a6a48"), C.S_WOOD, C.S_WOOD, seed_v, gp.y)
	c.facades.gable(Transform3D(b, gp + Vector3(0, 1.6, 0)), 3.2, 2.4, 0.4, 0.2, Color("#8d9093"), C.S_ZINCO, seed_v)
	c.boxes.append([Transform3D(b, gp + Vector3(0, 0.8, 0)), Vector3(3.2, 1.6, 2.4)])
	# horta em canteiros
	var hp := ctr + b * Vector3(-w * 0.5 - 4.0, 0, -d * 0.5 - 4.0)
	for row in 4:
		for k in 6:
			var q := _g(c, hp + b * Vector3(-row * 1.1, 0, -k * 0.9))
			c._plant("horta", q, r.randf_range(0.8, 1.1))
	# caixa d'água no alto, varal, casinha de cachorro
	var tp := _g(c, ctr + b * Vector3(w * 0.5 + 1.8, 0, d * 0.5 - 1.0))
	for sx: float in [-0.5, 0.5]:
		for sz: float in [-0.5, 0.5]:
			c.structs.cyl(tp + b * Vector3(sx, 0, sz), 0.07, 3.2, 5, Color("#6e5039"), Vector2(C.S_WOOD, 30.0))
	c.structs.cyl(tp + Vector3(0, 3.2, 0), 0.7, 1.0, 12, Color("#3d6f8f"), Vector2(C.S_PLAIN, 30.0 + seed_v))
	var vp := ctr + b * Vector3(-w * 0.25, 0, -d * 0.5 - 3.0)
	for sx: float in [-2.5, 2.5]:
		c.structs.cyl(_g(c, vp + b * Vector3(sx, 0, 0)), 0.04, 1.8, 5, Color("#cfcac0"), Vector2(C.S_PLAIN, 30.0))
	CRAFT.laundry(c, Transform3D(b, vp), int(s.semente))
	var dp := _g(c, ctr + b * Vector3(w * 0.5 + 1.5, 0, d * 0.5 + 2.5))
	c.facades.box(Transform3D(b, dp + Vector3(0, 0.4, 0)), Vector3(0.9, 0.8, 1.1), Color("#9c6b3f"), C.S_WOOD, C.S_WOOD, seed_v, dp.y)
	c.facades.gable(Transform3D(b, dp + Vector3(0, 0.8, 0)), 0.9, 1.1, 0.35, 0.1, Color("#8f4a2f"), C.S_TELHA, seed_v)
	# árvores de quintal: mangueira e bananeiras
	c._plant("mangueira", _g(c, ctr + b * Vector3(-w * 0.5 - 5.0, 0, d * 0.5 + 6.0)), r.randf_range(0.9, 1.2))
	for k in 3:
		c._plant("bananeira", _g(c, ctr + b * Vector3(w * 0.5 + 5.0 + k * 1.6, 0, d * 0.5 + 4.0 + r.randf() * 2.0)), r.randf_range(0.9, 1.2))
	c.lights.append(_g(c, ctr + b * Vector3(0, 0, d * 0.5 + 0.6)) + Vector3(0, 2.6, 0))


static func _wire_fence(c: WorldCell, a: Vector3, e: Vector3, seed_v: float) -> void:
	var L := Vector2(e.x - a.x, e.z - a.z).length()
	if L < 0.5:
		return
	var n := maxi(1, int(ceil(L / 2.6)))
	var yaw := atan2(e.x - a.x, e.z - a.z)
	var bb := Basis(Vector3.UP, yaw)
	var prev := Vector3.INF
	for k in n + 1:
		var p := _g(c, a.lerp(e, float(k) / n))
		c.structs.cyl(p, 0.06, 1.25, 5, Color("#6e5039"), Vector2(C.S_WOOD, 30.0 + seed_v), true)
		if prev != Vector3.INF:
			var m := (prev + p) * 0.5
			var seg := Vector2(p.x - prev.x, p.z - prev.z).length()
			var tilt := atan2(p.y - prev.y, seg)
			for hy: float in [0.45, 0.8, 1.1]:
				c.facades.box(Transform3D(bb * Basis(Vector3.RIGHT, -tilt), m + Vector3(0, hy, 0)), Vector3(0.015, 0.015, seg), Color("#8b8d8f"), C.S_METAL, C.S_METAL, seed_v)
			c.boxes.append([Transform3D(bb, m + Vector3(0, 0.6, 0)), Vector3(0.1, 1.2, seg)])
		prev = p


# ------------------------------------------------------------------ acampamento

const TENT := ["#d35400", "#2e86c1", "#27ae60", "#c0392b", "#f1c40f", "#7f8c8d", "#16a085", "#8e44ad"]


static func _camp(c: WorldCell, s: Dictionary, r: RandomNumberGenerator) -> void:
	var ctr := _g(c, Vector3(s["x"], 0, s["z"]))
	var rot: float = s["rot"]
	var seed_v := fmod(float(s["semente"]) * 0.31, 1.0) * 0.9
	# fogueira: roda de pedras, lenha, luz
	for k in 9:
		var a := TAU * k / 9.0
		var q := ctr + Vector3(cos(a), 0, sin(a)) * 0.75
		_rock(c, _g(c, q), Vector3(0.36, 0.25, 0.3), a, false)
	for k in 3:
		c.facades.box(Transform3D(Basis(Vector3.UP, k * 1.05) * Basis(Vector3.RIGHT, 0.3), ctr + Vector3(0, 0.15, 0)), Vector3(0.12, 0.12, 0.9), Color("#3a2a1c"), C.S_WOOD, C.S_WOOD, seed_v)
	c.fires.append(ctr + Vector3(0, 0.2, 0))
	c.lights.append(ctr + Vector3(0, 0.8, 0))
	# troncos de sentar
	for k in 3:
		var a := rot + PI * 0.6 + k * 0.75
		var q := _g(c, ctr + Vector3(sin(a), 0, cos(a)) * 2.4)
		c.facades.box(Transform3D(Basis(Vector3.UP, a + PI * 0.5), q + Vector3(0, 0.2, 0)), Vector3(0.4, 0.4, 1.8), Color("#6e4f33"), C.S_WOOD, C.S_WOOD, seed_v)
	# barracas em leque, de frente para o fogo
	var n: int = s["barracas"]
	for k in n:
		var a := rot + PI + (k - (n - 1) * 0.5) * 0.7
		var q := _g(c, ctr + Vector3(sin(a), 0, cos(a)) * r.randf_range(5.5, 7.5))
		_tent(c, q, a + PI, Color(TENT[r.randi() % TENT.size()]), r.randf_range(1.9, 2.6), r)
	# lona esticada, mesa dobrável, caixa térmica, varal entre árvores
	var lq := _g(c, ctr + Vector3(sin(rot), 0, cos(rot)) * 4.0)
	var lb := Basis(Vector3.UP, rot)
	for sx: float in [-1.6, 1.6]:
		for sz: float in [-1.3, 1.3]:
			c.structs.cyl(lq + lb * Vector3(sx, 0, sz), 0.03, 2.1 if sz < 0 else 1.7, 5, Color("#aaaaaa"), Vector2(C.S_METAL, 30.0))
	c.facades.box(Transform3D(lb * Basis(Vector3.RIGHT, 0.15), lq + Vector3(0, 1.95, 0)), Vector3(3.4, 0.03, 2.8), Color(TENT[(r.randi() + 3) % TENT.size()]).darkened(0.2), C.S_PLAIN, C.S_PLAIN, seed_v)
	c.facades.box(Transform3D(lb, lq + Vector3(0, 0.72, 0)), Vector3(1.2, 0.05, 0.7), Color("#d9d4c8"), C.S_PLAIN, C.S_PLAIN, seed_v)
	c.facades.box(Transform3D(lb, lq + lb * Vector3(1.0, 0.22, 0.6)), Vector3(0.6, 0.42, 0.4), Color("#2e86c1"), C.S_PLAIN, C.S_PLAIN, seed_v)
	CRAFT.camp(c, Transform3D(lb, lq), int(s.semente))
	for k in 2:
		var cq := lq + lb * Vector3(-0.9 + k * 1.8, 0, -0.9)
		c.facades.box(Transform3D(lb, cq + Vector3(0, 0.4, 0)), Vector3(0.5, 0.05, 0.5), Color("#1f5f3f"), C.S_PLAIN, C.S_PLAIN, seed_v)
		c.facades.box(Transform3D(lb, cq + lb * Vector3(0, 0.68, -0.25)), Vector3(0.5, 0.55, 0.04), Color("#1f5f3f"), C.S_PLAIN, C.S_PLAIN, seed_v)
	if r.randf() < 0.6:
		# rede entre duas árvores
		var h0 := _g(c, ctr + Vector3(sin(rot + 1.3), 0, cos(rot + 1.3)) * 8.5)
		var h1 := h0 + Vector3(sin(rot + 2.8), 0, cos(rot + 2.8)) * 3.6
		h1 = _g(c, h1)
		c._plant("mata_media", h0, 0.8)
		c._plant("mata_media", h1, 0.8)
		CRAFT.hammock(c, h0, h1, int(s.semente))


static func _tent(c: WorldCell, q: Vector3, yaw: float, col: Color, L: float, r: RandomNumberGenerator) -> void:
	## Barraca canadense (duas águas) com a porta para +Z.
	var b := Basis(Vector3.UP, yaw)
	var hw := L * 0.45
	var h := L * 0.55
	var hl := L * 0.5
	var t2 := Vector2(C.S_PLAIN, r.randf())
	var A := q + b * Vector3(-hw, 0.02, -hl)
	var B := q + b * Vector3(hw, 0.02, -hl)
	var Cc := q + b * Vector3(hw, 0.02, hl)
	var D := q + b * Vector3(-hw, 0.02, hl)
	var R0 := q + b * Vector3(0, h, -hl)
	var R1 := q + b * Vector3(0, h, hl)
	c.facades.quad(A, D, R1, R0, b * Vector3(-h, hw, 0).normalized(), col, Vector2(0, 0), Vector2(L, 0), Vector2(L, 1), Vector2(0, 1), t2)
	c.facades.quad(B, Cc, R1, R0, b * Vector3(h, hw, 0).normalized(), col.darkened(0.1), Vector2(0, 0), Vector2(L, 0), Vector2(L, 1), Vector2(0, 1), t2)
	# fundo fechado e frente com a porta mais escura
	var i0 := c.facades.vert(A, b * Vector3(0, 0, -1), col.darkened(0.15), Vector2(0, 0), t2)
	var i1 := c.facades.vert(B, b * Vector3(0, 0, -1), col.darkened(0.15), Vector2(1, 0), t2)
	var i2 := c.facades.vert(R0, b * Vector3(0, 0, -1), col.darkened(0.15), Vector2(0.5, 1), t2)
	c.facades._tri_face(i0, i1, i2, b * Vector3(0, 0, -1))
	var j0 := c.facades.vert(D, b * Vector3(0, 0, 1), col.darkened(0.05), Vector2(0, 0), t2)
	var j1 := c.facades.vert(Cc, b * Vector3(0, 0, 1), col.darkened(0.05), Vector2(1, 0), t2)
	var j2 := c.facades.vert(R1, b * Vector3(0, 0, 1), col.darkened(0.05), Vector2(0.5, 1), t2)
	c.facades._tri_face(j0, j1, j2, b * Vector3(0, 0, 1))
	var k0 := c.facades.vert(q + b * Vector3(-hw * 0.4, 0.03, hl + 0.01), b * Vector3(0, 0, 1), Color(0.08, 0.08, 0.09), Vector2(0, 0), t2)
	var k1 := c.facades.vert(q + b * Vector3(hw * 0.4, 0.03, hl + 0.01), b * Vector3(0, 0, 1), Color(0.08, 0.08, 0.09), Vector2(1, 0), t2)
	var k2 := c.facades.vert(q + b * Vector3(0, h * 0.75, hl + 0.01), b * Vector3(0, 0, 1), Color(0.08, 0.08, 0.09), Vector2(0.5, 1), t2)
	c.facades._tri_face(k0, k1, k2, b * Vector3(0, 0, 1))
	c.boxes.append([Transform3D(b, q + Vector3(0, h * 0.35, 0)), Vector3(hw * 1.6, h * 0.7, L)])


# ------------------------------------------------------------------ caverna

static func _cave(c: WorldCell, s: Dictionary, r: RandomNumberGenerator) -> void:
	## Lapa: boca virada morro abaixo, paredes e teto de pedra, salão com chão de terra.
	var rot: float = s["rot"]
	var b := Basis(Vector3.UP, rot)
	var mouth := _g(c, Vector3(s["x"], 0, s["z"]))
	var inward := b * Vector3(0, 0, -1)
	var stone := Color("#7d766b")
	var seed_v := fmod(float(s["semente"]) * 0.21, 1.0) * 0.9
	var y := mouth.y
	# paredes laterais e do fundo (blocos de pedra arredondados por cima)
	for side: float in [-1.0, 1.0]:
		for k in 4:
			var q := mouth + b * Vector3(side * r.randf_range(2.4, 3.2), 0, -k * 3.0 - 0.5)
			q.y = y
			_rock(c, q + Vector3(0, -0.4, 0), Vector3(3.6, 5.2, 3.6) * r.randf_range(0.9, 1.25), r.randf() * TAU, false)
			c.boxes.append([Transform3D(b, mouth + b * Vector3(side * 3.0, 2.0, -k * 3.0 - 0.5)), Vector3(1.6, 5.0, 3.2)])
	for k in 3:
		_rock(c, mouth + b * Vector3(-2.5 + k * 2.5, -0.4, -12.5) + Vector3(0, y - mouth.y, 0), Vector3(3.8, 5.5, 3.6), r.randf() * TAU, false)
	c.boxes.append([Transform3D(b, mouth + b * Vector3(0, 2.0, -13.0)), Vector3(8.0, 5.0, 1.6)])
	# teto: laje de pedra por cima de tudo (some quando o jogador está embaixo)
	c.facades.box(Transform3D(b, mouth + b * Vector3(0, 4.6, -6.5)), Vector3(8.6, 1.6, 13.5), stone, C.S_STONE, C.S_STONE, seed_v, y, false)
	_rock(c, mouth + b * Vector3(0, 4.8, -6.5), Vector3(9.5, 3.5, 13.0), rot, false)
	c.boxes.append([Transform3D(b, mouth + b * Vector3(0, 4.8, -6.5)), Vector3(8.6, 1.6, 13.5)])
	# breu lá dentro, chão de terra e estalactites
	c.facades.box(Transform3D(b, mouth + b * Vector3(0, 2.0, -11.7)), Vector3(4.8, 4.0, 0.2), Color(0.04, 0.035, 0.03), C.S_PLAIN, C.S_PLAIN, seed_v)
	c.facades.box(Transform3D(b, mouth + b * Vector3(0, 0.02, -6.0)), Vector3(4.8, 0.04, 12.0), Color("#4d4136"), C.S_PLAIN, C.S_PLAIN, seed_v)
	for k in 7:
		var q := mouth + b * Vector3(r.randf_range(-1.8, 1.8), 3.7, -r.randf_range(2.5, 11.0))
		c._plant_xf("rocha", Transform3D(Basis(Vector3.RIGHT, PI).scaled(Vector3(0.12, r.randf_range(0.4, 0.9), 0.12)), q))
	# pedras soltas na entrada
	for k in 5:
		var q := mouth + b * Vector3(r.randf_range(-4.0, 4.0), 0, r.randf_range(0.5, 4.0))
		_rock(c, _g(c, q), Vector3(0.8, 0.5, 0.7) * r.randf_range(0.6, 1.5), r.randf() * TAU, false)
	# sinal de gente: fogueira velha e cobertor (esconderijo)
	if r.randf() < 0.5:
		c.facades.box(Transform3D(b, mouth + b * Vector3(0.8, 0.05, -8.0)), Vector3(1.0, 0.06, 1.9), Color("#5d4a6b"), C.S_PLAIN, C.S_PLAIN, seed_v)
		c.facades.box(Transform3D(b, mouth + b * Vector3(-1.0, 0.05, -6.5)), Vector3(0.9, 0.05, 0.9), Color("#1c1915"), C.S_PLAIN, C.S_PLAIN, seed_v)


# ------------------------------------------------------------------ mirante

static func _lookout(c: WorldCell, s: Dictionary, r: RandomNumberGenerator) -> void:
	var b := Basis(Vector3.UP, float(s["rot"]))
	var p := _g(c, Vector3(s["x"], 0, s["z"]))
	var wood := Color("#7a5a3c")
	var seed_v := fmod(float(s["semente"]) * 0.41, 1.0) * 0.9
	c.facades.box(Transform3D(b, p + Vector3(0, 0.35, 0)), Vector3(5.0, 0.15, 4.0), wood, C.S_WOOD, C.S_WOOD, seed_v)
	for sx: float in [-2.3, 2.3]:
		for sz: float in [-1.8, 1.8]:
			c.structs.cyl(p + b * Vector3(sx, -0.6, sz), 0.08, 1.95, 6, wood.darkened(0.25), Vector2(C.S_WOOD, 30.0))
	for k in 3:
		var a := Vector3(-2.4, 1.0, 1.9) if k == 0 else (Vector3(2.4, 1.0, 1.9) if k == 1 else Vector3(-2.4, 1.0, -1.9))
		var e := Vector3(2.4, 1.0, 1.9) if k == 0 else (Vector3(2.4, 1.0, -1.9) if k == 1 else Vector3(-2.4, 1.0, 1.9))
		var m := p + b * ((a + e) * 0.5)
		c.facades.box(Transform3D(b, m), Vector3(0.08, 0.08, (e - a).length()) if k != 0 else Vector3((e - a).length(), 0.08, 0.08), wood, C.S_WOOD, C.S_WOOD, seed_v)
	c.boxes.append([Transform3D(b, p + Vector3(0, 0.3, 0)), Vector3(5.0, 0.3, 4.0)])
	# cruzeiro de madeira e banco
	var cq := p + b * Vector3(0, 0, -3.5)
	cq.y = c._ground(cq.x, cq.z)
	c.facades.box(Transform3D(b, cq + Vector3(0, 2.0, 0)), Vector3(0.22, 4.0, 0.22), Color("#5e4632"), C.S_WOOD, C.S_WOOD, seed_v)
	c.facades.box(Transform3D(b, cq + Vector3(0, 3.0, 0)), Vector3(1.8, 0.2, 0.2), Color("#5e4632"), C.S_WOOD, C.S_WOOD, seed_v)
	c.boxes.append([Transform3D(b, cq + Vector3(0, 2.0, 0)), Vector3(0.3, 4.0, 0.3)])
	c.facades.box(Transform3D(b, p + b * Vector3(0, 0.75, 1.2)), Vector3(2.0, 0.08, 0.45), wood.lightened(0.1), C.S_WOOD, C.S_WOOD, seed_v)
	CRAFT.supports(c, Transform3D(b, p + b * Vector3(0, 0.425, 1.2)), 0.78, 0.30, 0.42, wood)
	# pedras em volta do pico
	for k in 6:
		var a := r.randf() * TAU
		_rock(c, _g(c, p + Vector3(cos(a), 0, sin(a)) * r.randf_range(5.0, 9.0)), Vector3(1.6, 1.1, 1.4) * r.randf_range(0.7, 1.8), a)


# ------------------------------------------------------------------ cachoeira

static func _waterfall(c: WorldCell, s: Dictionary, r: RandomNumberGenerator) -> void:
	var m := c.data.wilds.fall_mod(s)
	if m.is_empty():
		return
	var T := Vector3(float(m[4]), float(m[6]), float(m[5]))
	var u := Vector3(float(m[9]), 0, float(m[10]))
	var side := Vector3(-u.z, 0, u.x)
	var Lr: float = m[11]
	var hw: float = m[12]
	var n: int = int(m[8])
	var kind := String(s.get("cor", "verde"))
	var prev_lvl: float = T.y
	for k in n:
		var t0 := float(k) / n
		var t1 := float(k + 1) / n
		var lvl := Wilds.fall_level(m, (k + 0.5) / n) + 0.02
		var a := T + u * (t0 * Lr + 0.4)
		var e := T + u * (t1 * Lr + (0.6 if k == n - 1 else 0.0))
		var hwk := hw * (1.0 + 0.25 * sin(k * 2.1))
		var poly := PackedVector2Array([
			Vector2(a.x - side.x * hwk, a.z - side.z * hwk), Vector2(e.x - side.x * hwk, e.z - side.z * hwk),
			Vector2(e.x + side.x * hwk, e.z + side.z * hwk), Vector2(a.x + side.x * hwk, a.z + side.z * hwk)])
		c.waters.append({"poly": poly, "y": lvl, "kind": kind, "flow": 0.6})
		# a queda (lâmina) da borda de cima até o poço
		var lip := T + u * (t0 * Lr)
		var top_y := prev_lvl + 0.02
		var drop := top_y - lvl
		var segs := 6
		for sk in segs:
			var f0 := float(sk) / segs
			var f1 := float(sk + 1) / segs
			# curva da água caindo: sai para a frente e despenca
			var p0 := lip + u * (sqrt(f0) * 1.4) + Vector3(0, top_y - drop * f0 * f0 - lip.y, 0)
			var p1 := lip + u * (sqrt(f1) * 1.4) + Vector3(0, top_y - drop * f1 * f1 - lip.y, 0)
			var wv := hw * 0.85
			var nn := (u * (p0.y - p1.y) + Vector3(0, 1.4 / segs, 0)).normalized()
			c.falls_buf.quad(p0 - side * wv, p0 + side * wv, p1 + side * wv, p1 - side * wv, nn, Color(1, 1, 1, 1),
				Vector2(-wv, f0 * drop), Vector2(wv, f0 * drop), Vector2(wv, f1 * drop), Vector2(-wv, f1 * drop), Vector2(drop, 0))
		# espuma no pé da queda
		var fq := lip + u * 1.9
		fq.y = lvl + 0.04
		c.falls_buf.quad(fq - side * hw - u * 1.2, fq + side * hw - u * 1.2, fq + side * hw + u * 2.4, fq - side * hw + u * 2.4, Vector3.UP, Color(1, 1, 1, 0.7),
			Vector2(-hw, 0), Vector2(hw, 0), Vector2(hw, 3.6), Vector2(-hw, 3.6), Vector2(0, 1))
		c.mists.append(Vector3(fq.x, lvl + 0.6, fq.z))
		# pedras na borda de cada degrau
		for sd: float in [-1.0, 1.0]:
			for kk in 3:
				var q := lip + side * sd * (hw + r.randf_range(0.2, 2.5)) + u * r.randf_range(-1.5, 2.0)
				q.y = maxf(c._ground(q.x, q.z), lvl) - 0.4
				_rock(c, q, Vector3(2.4, 2.2, 2.0) * r.randf_range(0.7, 1.5), r.randf() * TAU)
		prev_lvl = lvl
	# paredão: pedras grandes nos lados ao longo do trecho
	for k in int(Lr / 5.0):
		for sd: float in [-1.0, 1.0]:
			var q := T + u * (k * 5.0 + r.randf_range(0.0, 3.0)) + side * sd * (hw + r.randf_range(2.0, 7.0))
			q.y = c._ground(q.x, q.z) - 0.6
			_rock(c, q, Vector3(3.0, 3.2, 3.0) * r.randf_range(0.6, 1.4), r.randf() * TAU)


# ------------------------------------------------------------------ piquete e baia

static func _paddock(c: WorldCell, s: Dictionary, r: RandomNumberGenerator) -> void:
	## Piquete de cavalos: cerca de três tábuas com porteira, baia coberta, cocho e feno.
	var b := Basis(Vector3.UP, float(s["rot"]))
	var ctr := Vector3(s["x"], 0, s["z"])
	var hw: float = float(s["w"]) * 0.5
	var hd: float = float(s["d"]) * 0.5
	var seed_v := fmod(float(s["semente"]) * 0.17, 1.0) * 0.9
	var wood := Color("#8a6a48") if r.randf() < 0.6 else Color("#e8e2d4")
	var corners := [Vector3(-hw, 0, -hd), Vector3(hw, 0, -hd), Vector3(hw, 0, hd), Vector3(-hw, 0, hd)]
	for k in 4:
		var a: Vector3 = ctr + b * (corners[k] as Vector3)
		var e: Vector3 = ctr + b * (corners[(k + 1) % 4] as Vector3)
		if k == 2:
			var mid := (a + e) * 0.5
			var dir := (e - a).normalized()
			_rail_fence(c, a, mid - dir * 2.0, wood, seed_v)
			_rail_fence(c, mid + dir * 2.0, e, wood, seed_v)
			var gq := _g(c, mid)
			c.facades.box(Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.z)), gq + Vector3(0, 0.7, 0)), Vector3(0.08, 1.3, 3.8), wood.darkened(0.1), C.S_WOOD, C.S_WOOD, seed_v)
			c.boxes.append([Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.z)), gq + Vector3(0, 0.8, 0)), Vector3(0.15, 1.6, 4.0)])
		else:
			_rail_fence(c, a, e, wood, seed_v)
	# baia coberta encostada na cerca do fundo, aberta para dentro
	if s.get("baia", true):
		var sw := minf(hw * 1.2, 12.0)
		var sq := _g(c, ctr + b * Vector3(0, 0, -hd + 2.4))
		var y := sq.y
		c.facades.box(Transform3D(b, sq + b * Vector3(0, 1.4, -1.9)), Vector3(sw, 2.8, 0.2), Color("#7a5638"), C.S_WOOD, C.S_WOOD, seed_v, y)
		for sx: float in [-1.0, 1.0]:
			c.facades.box(Transform3D(b, sq + b * Vector3(sx * sw * 0.5, 1.4, 0)), Vector3(0.2, 2.8, 4.0), Color("#7a5638"), C.S_WOOD, C.S_WOOD, seed_v, y)
		for k in int(sw / 3.2):
			c.facades.box(Transform3D(b, sq + b * Vector3(-sw * 0.5 + (k + 1) * 3.2, 0.7, -0.6)), Vector3(0.12, 1.4, 2.4), Color("#6e4f33"), C.S_WOOD, C.S_WOOD, seed_v)
		for sx: float in [-1.0, 1.0]:
			c.structs.cyl(_g(c, sq + b * Vector3(sx * sw * 0.5, 0, 1.9)), 0.11, 2.6, 6, Color("#5e4632"), Vector2(C.S_WOOD, 30.0))
		c.facades.box(Transform3D(b * Basis(Vector3.RIGHT, 0.12), sq + b * Vector3(0, 2.85, 0)), Vector3(sw + 0.8, 0.08, 4.8), Color("#8d9093"), C.S_ZINCO, C.S_ZINCO, seed_v)
		c.facades.box(Transform3D(b, sq + Vector3(0, 0.02, 0)), Vector3(sw, 0.04, 3.8), Color("#a08a5a"), C.S_PLAIN, C.S_PLAIN, seed_v)
		c.boxes.append([Transform3D(b, sq + b * Vector3(0, 1.4, -1.9)), Vector3(sw, 2.8, 0.3)])
		for sx: float in [-1.0, 1.0]:
			c.boxes.append([Transform3D(b, sq + b * Vector3(sx * sw * 0.5, 1.4, 0)), Vector3(0.3, 2.8, 4.0)])
	# cocho d'água e fardos de feno
	var tq := _g(c, ctr + b * Vector3(hw - 2.5, 0, 0))
	c.facades.box(Transform3D(b, tq + Vector3(0, 0.35, 0)), Vector3(0.8, 0.7, 2.6), Color("#8d9093"), C.S_METAL, C.S_METAL, seed_v)
	c.facades.box(Transform3D(b, tq + Vector3(0, 0.66, 0)), Vector3(0.6, 0.04, 2.4), Color("#4f7d8f"), C.S_PLAIN, C.S_PLAIN, seed_v)
	c.boxes.append([Transform3D(b, tq + Vector3(0, 0.35, 0)), Vector3(0.8, 0.7, 2.6)])
	for k in r.randi_range(2, 5):
		var q := _g(c, ctr + b * Vector3(-hw + 2.0 + k * 1.3, 0, -hd + 6.0 + r.randf() * 0.5))
		c.structs.cyl(q, 0.6, 1.1, 12, Color("#c9a85a"), Vector2(C.S_PLAIN, 30.0 + seed_v))


static func _rail_fence(c: WorldCell, a: Vector3, e: Vector3, col: Color, seed_v: float) -> void:
	## Cerca de curral: mourão a cada 2,5 m e três tábuas.
	var L := Vector2(e.x - a.x, e.z - a.z).length()
	if L < 0.5:
		return
	var n := maxi(1, int(ceil(L / 2.5)))
	var bb := Basis(Vector3.UP, atan2(e.x - a.x, e.z - a.z))
	var prev := Vector3.INF
	for k in n + 1:
		var p := _g(c, a.lerp(e, float(k) / n))
		c.facades.box(Transform3D(bb, p + Vector3(0, 0.7, 0)), Vector3(0.14, 1.55, 0.14), col.darkened(0.25), C.S_WOOD, C.S_WOOD, seed_v)
		if prev != Vector3.INF:
			var m := (prev + p) * 0.5
			var seg := Vector2(p.x - prev.x, p.z - prev.z).length()
			var tilt := atan2(p.y - prev.y, seg)
			for hy: float in [0.45, 0.85, 1.25]:
				c.facades.box(Transform3D(bb * Basis(Vector3.RIGHT, -tilt), m + Vector3(0, hy, 0)), Vector3(0.05, 0.16, seg + 0.1), col, C.S_WOOD, C.S_WOOD, seed_v)
			c.boxes.append([Transform3D(bb, m + Vector3(0, 0.8, 0)), Vector3(0.15, 1.6, seg)])
		prev = p


# ------------------------------------------------------------------ povoado

static func _village(c: WorldCell, s: Dictionary, r: RandomNumberGenerator) -> void:
	var church_at := Vector3.INF
	for h: Dictionary in s["casas"]:
		var kind := C.K_CASA
		match String(h["kind"]):
			"igreja":
				kind = C.K_IGREJA
			"venda", "bar":
				kind = C.K_COMERCIO
			"escola":
				kind = C.K_CASA
		var pal: int = h["pal"]
		c._building({"id": -1, "x": h["x"], "z": h["z"], "w": h["w"], "d": h["d"], "rot": h["rot"], "floors": h["floors"],
			"kind": kind, "pal": pal, "flags": C.FL_WALL if kind == C.K_CASA and pal % 4 == 0 else 0, "dist": 0, "base": -9999.0})
		var b := Basis(Vector3.UP, float(h["rot"]))
		var front := _g(c, Vector3(h["x"], 0, h["z"]) + b * Vector3(0, 0, float(h["d"]) * 0.5 + 0.2))
		if String(h["kind"]) == "igreja":
			church_at = front + b * Vector3(0, 0, 6.0)
		# quintal com fruteira atrás e poste na frente
		if r.randf() < 0.6:
			c._plant("mangueira" if r.randf() < 0.5 else "bananeira", _g(c, Vector3(h["x"], 0, h["z"]) + b * Vector3(r.randf_range(-3, 3), 0, -float(h["d"]) * 0.5 - 4.0)), r.randf_range(0.8, 1.1))
		if r.randf() < 0.45:
			var lp := front + b * Vector3(float(h["w"]) * 0.5, 0, 2.6)
			c.lamps.append(Transform3D(b, _g(c, lp)))
			c.lights.append(_g(c, lp) + Vector3(0, 6.5, 0))
	# pracinha na frente da capela: piso, bancos, árvore e cruzeiro
	if church_at != Vector3.INF:
		var p := _g(c, church_at)
		c.facades.box(Transform3D(Basis.IDENTITY, p + Vector3(0, 0.03, 0)), Vector3(12.0, 0.08, 12.0), Color("#b9ad98"), C.S_PLAIN, C.S_PLAIN, 0.2)
		c._occ_rect(p.x, p.z, 12.0, 12.0, 0.0)
		for k in 4:
			var a := k * PI * 0.5 + 0.4
			var q := p + Vector3(cos(a), 0, sin(a)) * 4.5
			c.facades.box(Transform3D(Basis(Vector3.UP, a), q + Vector3(0, 0.45, 0)), Vector3(1.6, 0.08, 0.45), Color("#7a5a3c"), C.S_WOOD, C.S_WOOD, 0.3)
		c._plant("ipe_amarelo", p + Vector3(0, 0, 0), 1.0)
		c.lights.append(p + Vector3(0, 4.0, 0))


# ------------------------------------------------------------------ pedras nas encostas

static func scree(c: WorldCell) -> void:
	## Pedras soltas e afloramentos onde a encosta é íngreme (serra), mais para o alto.
	var w: Wilds = c.data.wilds
	if w == null:
		return
	var lim := float(w.mtn.get("pedras_inclinacao", 0.42))
	var tries := int(w.mtn.get("pedras_por_celula", 70))
	var r := RandomNumberGenerator.new()
	r.seed = hash(Vector2i(c.cx, c.cz)) + 515
	for k in tries:
		var x := c.ox + r.randf() * C.CELL
		var z := c.oz + r.randf() * C.CELL
		if not c._occ_free(x, z) or c.data.flags_at(x, z) & (WorldData.F_VIA | WorldData.F_URB | WorldData.F_AGUA):
			continue
		var h := c.grid_h(x, z)
		if h < 60.0:
			continue
		var gx := (c.grid_h(x + 2.5, z) - c.grid_h(x - 2.5, z)) / 5.0
		var gz := (c.grid_h(x, z + 2.5) - c.grid_h(x, z - 2.5)) / 5.0
		var sl := Vector2(gx, gz).length()
		if sl < lim:
			continue
		var big := r.randf() < 0.25
		var sz := Vector3(r.randf_range(1.4, 3.0), r.randf_range(0.9, 2.2), r.randf_range(1.4, 3.0)) * (2.2 if big else 1.0)
		_rock(c, Vector3(x, h - sz.y * 0.25, z), sz, r.randf() * TAU, true)
		c._occ_rect(x, z, sz.x, sz.z, 0.0)
		# pedrinhas ao redor (cascalho que rolou)
		for j in 3:
			var q := Vector3(x + r.randf_range(-4, 4), 0, z + r.randf_range(-4, 4))
			q.y = c.grid_h(q.x, q.z) - 0.1
			_rock(c, q, Vector3(0.6, 0.35, 0.5) * r.randf_range(0.6, 1.4), r.randf() * TAU, false)


static func scatter(c: WorldCell, sp: String, x: float, z: float, scale_v: float, sink: float) -> void:
	# A dispersão muda X/Z. No barranco ou na borda do talhão a altura e a reserva
	# daquele ponto podem ser diferentes das que a amostra original encontrou.
	if not c._occ_free(x, z) or c.data.flags_at(x, z) & WorldData.F_AGUA:
		c.rng.randf()  # mantém o sorteio da orientação das plantas seguintes
		return
	var y := c.grid_h(x, z)
	if y < c.data.sea_level + 0.15:
		c.rng.randf()
		return
	c._plant(sp, Vector3(x, y - sink, z), scale_v)


static func finish_plants(c: WorldCell) -> void:
	# A grade deixa a busca local. O tronco e a copa saem juntos, inclusive nas
	# cabeceiras das pontes. A lista de colisões também contém postes e placas.
	if c._road_grid.is_empty() or c.trunks.is_empty():
		return
	var removed := {}
	var keep: Array = []
	for tk: Array in c.trunks:
		var p: Vector3 = tk[0]
		if c._road_hw_at(Vector2(p.x, p.z), -1, float(tk[1]) + 0.7, p.y) >= 0.0:
			removed[p] = true
		else:
			keep.append(tk)
	if removed.is_empty():
		return
	c.trunks = keep
	for id: String in c.plants:
		if c.veg.collision_radius(id) <= 0.0:
			continue
		var list: Array = c.plants[id]
		var write := 0
		for xf: Transform3D in list:
			if not removed.has(xf.origin):
				list[write] = xf
				write += 1
		list.resize(write)
