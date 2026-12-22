class_name SkatePark
extends RefCounted
## Pistas de skate (GDD cap. 15 e 40) e as linhas de grind do mundo.
##   · Onde: procura sozinho terreno plano e livre (nada de prédio, rua, morro, areia, água nem
##     objeto) na grade da navegação, perto do começo e da orla, com distância mínima entre
##     pistas. Tenta o modelo grande primeiro e vai diminuindo (data/rides.json, "pistas").
##   · Peças: banco (rampa inclinada com plataforma e borda de ferro), funbox (sobe, topo, desce,
##     com corrimão de descida), caixote (borda de concreto com cantoneira), corrimão reto e
##     rampinha de pulo. Tudo com colisão: o skate sobe a rampa pela física do chão e voa ao
##     sair da borda; bater de frente no ferro derruba.
##   · Grind: toda borda de caixote, corrimão e meio-fio dos quarteirões vira uma linha em
##     `lines` ({a, b, kind}); o SkateRide encaixa nelas.
##   · Piso: dentro da pista o chão conta como liso (`paved`).

const LAYER_WORLD := 1

static var lines: Array = []          # [{a: Vector3, b: Vector3, kind: "ferro"|"borda", name}]
static var parks: Array = []          # [{xf: Transform3D, half: Vector2, name}]


static func reset() -> void:
	lines.clear()
	parks.clear()


## Monta as pistas e registra as linhas de grind dos meios-fios.
static func build_all(parent: Node3D, game: Node) -> void:
	reset()
	var cfg: Dictionary = DB.rides.get("pistas", {})
	var res: CityBuilder.Result = game.city
	if bool((DB.rides.get("skate", {}).get("grind", {}) as Dictionary).get("meio_fio", true)):
		for q: Dictionary in res.quadras:
			var r: Rect2 = q["rect"]
			var y := CityBuilder.CURB_H
			var c := [Vector3(r.position.x, y, r.position.y), Vector3(r.end.x, y, r.position.y), Vector3(r.end.x, y, r.end.y), Vector3(r.position.x, y, r.end.y)]
			for i in 4:
				lines.append({"a": c[i], "b": c[(i + 1) % 4], "kind": "borda", "name": "meio-fio"})
	var nav: Nav = game.nav
	if nav == null:
		return
	var free := _free_map(nav, res)
	var spawn: Vector3 = res.spawn
	var want := int(cfg.get("quantas", 3))
	var sep := float(cfg.get("distancia_min", 45.0))
	var placed: Array = []
	for model: Dictionary in cfg.get("modelos", []):
		if placed.size() >= want:
			break
		var site := _find_site(nav, res, free, model, spawn, placed, sep)
		if site.is_empty():
			continue
		placed.append(site["pos"])
		build_park(parent, res, model, site["xf"])
		_mark_used(nav, free, site)


## Uma pista no transform dado (centro no chão). Usado também pelos testes.
static func build_park(parent: Node3D, res: CityBuilder.Result, model: Dictionary, xf: Transform3D) -> Node3D:
	var root := Node3D.new()
	root.name = "pista_" + String(model.get("id", "skate"))
	parent.add_child(root)
	root.global_transform = xf
	var tam: Array = model.get("tam", [12, 8])
	var half := Vector2(float(tam[0]) * 0.5, float(tam[1]) * 0.5)
	parks.append({"xf": xf, "half": half, "name": String(model.get("nome", "Pista de skate"))})
	var b := MeshBatch.new()
	var concrete := Mats.surface("cimento_liso")
	# piso da pista (só visual: o chão já é o do quarteirão/terreno) e a mureta baixa
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.006, 0)), Vector3(half.x * 2.0, 0.012, half.y * 2.0), 0.004, concrete)
	var body := StaticBody3D.new()
	body.name = "colisao"
	body.collision_layer = LAYER_WORLD
	body.collision_mask = 0
	root.add_child(body)
	for pc: Dictionary in model.get("pecas", []):
		var pxf := Transform3D(Basis(Vector3.UP, deg_to_rad(float(pc.get("rot", 0)))), Vector3(float(pc.get("x", 0)), 0, float(pc.get("z", 0))))
		match String(pc.get("tipo", "")):
			"banco":
				var R := float(pc.get("rampa", 2.5))
				var H := float(pc.get("alt", 1.0))
				var D := float(pc.get("deck", 1.2))
				var W := float(pc.get("larg", 8.0))
				var prof := [Vector2(0, 0), Vector2(R, H), Vector2(R + D, H), Vector2(R + D, 0)]
				_wedge(b, body, pxf, prof, W, -(R + D) * 0.5, concrete)
				# borda de ferro (coping) no alto da rampa: dá para grindar
				var za := -(R + D) * 0.5 + R
				_rail_mesh(b, pxf * Vector3(-W * 0.5, H + 0.02, za), pxf * Vector3(W * 0.5, H + 0.02, za), 0.03, false)
				_line(root, pxf * Vector3(-W * 0.5, H + 0.05, za), pxf * Vector3(W * 0.5, H + 0.05, za), "ferro", "borda do banco")
			"rampinha":
				var R := float(pc.get("rampa", 1.5))
				var H := float(pc.get("alt", 0.4))
				var W := float(pc.get("larg", 1.6))
				_wedge(b, body, pxf, [Vector2(0, 0), Vector2(R, H), Vector2(R, 0)], W, -R * 0.5, concrete)
			"funbox":
				var R := float(pc.get("rampa", 1.6))
				var H := float(pc.get("alt", 0.45))
				var T := float(pc.get("topo", 3.0))
				var W := float(pc.get("larg", 3.0))
				var z0 := -(2.0 * R + T) * 0.5
				_wedge(b, body, pxf, [Vector2(0, 0), Vector2(R, H), Vector2(R + T, H), Vector2(2.0 * R + T, 0)], W, z0, concrete)
				# as duas quinas de cima são bordas
				for sx: float in [-1.0, 1.0]:
					var a := pxf * Vector3(sx * W * 0.5, H, z0 + R)
					var c := pxf * Vector3(sx * W * 0.5, H, z0 + R + T)
					_rail_mesh(b, a, c, 0.02, false)
					_line(root, a + Vector3(0, 0.02, 0), c + Vector3(0, 0.02, 0), "borda", "quina do caixote")
				if bool(pc.get("corrimao_descida", false)):
					# corrimão que desce pela rampa de saída, no meio
					var top := pxf * Vector3(0, H + 0.34, z0 + R + T - 0.2)
					var bot := pxf * Vector3(0, 0.34, z0 + 2.0 * R + T + 0.5)
					_rail_mesh(b, top, bot, 0.025, true, body)
					_line(root, top + Vector3(0, 0.025, 0), bot + Vector3(0, 0.025, 0), "ferro", "corrimão de descida")
			"caixote":
				var L := float(pc.get("comp", 4.0))
				var H := float(pc.get("alt", 0.3))
				var W := float(pc.get("larg", 0.5))
				var bxf := pxf * Transform3D(Basis.IDENTITY, Vector3(0, H * 0.5, 0))
				b.rbox(bxf, Vector3(W, H, L), 0.02, concrete)
				_box_col(body, bxf, Vector3(W, H, L))
				for sx: float in [-1.0, 1.0]:
					var a := pxf * Vector3(sx * W * 0.5, H, -L * 0.5)
					var c := pxf * Vector3(sx * W * 0.5, H, L * 0.5)
					_rail_mesh(b, a, c, 0.012, false)
					_line(root, a + Vector3(0, 0.01, 0), c + Vector3(0, 0.01, 0), "borda", "caixote")
			"corrimao":
				var L := float(pc.get("comp", 5.0))
				var H := float(pc.get("alt", 0.34))
				var a := pxf * Vector3(0, H, -L * 0.5)
				var c := pxf * Vector3(0, H, L * 0.5)
				_rail_mesh(b, a, c, 0.025, true, body, H)
				_line(root, a + Vector3(0, 0.025, 0), c + Vector3(0, 0.025, 0), "ferro", "corrimão")
	var mi := MeshInstance3D.new()
	mi.name = "pista"
	mi.mesh = b.commit()
	root.add_child(mi)
	return root


## Ponto dentro de alguma pista (o piso conta como liso para o skate).
static func paved(p: Vector3) -> bool:
	for pk: Dictionary in parks:
		var l: Vector3 = (pk["xf"] as Transform3D).affine_inverse() * p
		var h: Vector2 = pk["half"]
		if absf(l.x) <= h.x and absf(l.z) <= h.y:
			return true
	return false


# ------------------------------------------------------------------ peças

static func _wedge(b: MeshBatch, body: StaticBody3D, pxf: Transform3D, prof: Array, W: float, z0: float, mat: Material) -> void:
	## Perfil (z, y) estendido na largura W (eixo x da peça). Visual e colisão do mesmo perfil.
	var poly := PackedVector2Array()
	var pts := PackedVector3Array()
	for v: Vector2 in prof:
		poly.append(Vector2(-(v.x + z0), v.y))
		for sx: float in [-1.0, 1.0]:
			pts.append(pxf * Vector3(sx * W * 0.5, v.y, v.x + z0))
	# extrude vai ao longo de z: gira 90 graus para ir ao longo de x
	b.extrude(pxf * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO), poly, W, mat, Color.WHITE, 0.03)
	var cs := CollisionShape3D.new()
	var sh := ConvexPolygonShape3D.new()
	sh.points = pts
	cs.shape = sh
	body.add_child(cs)


static func _box_col(body: StaticBody3D, xf: Transform3D, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.transform = xf
	body.add_child(cs)


static func _rail_mesh(b: MeshBatch, a: Vector3, c: Vector3, r: float, posts: bool, body: StaticBody3D = null, drop := 0.34) -> void:
	## Tubo de aço de `a` a `c`; com postes até `drop` metros abaixo do ferro (o chão).
	var steel := Mats.painted(Color(0.55, 0.57, 0.6), 0.28, 0.9)
	b.tube(PackedVector3Array([a, c]), PackedFloat32Array([r, r]), steel, Color.WHITE, 10)
	if not posts:
		return
	var L := a.distance_to(c)
	var n := maxi(2, int(ceil(L / 2.2)) + 1)
	for i in n:
		var p := a.lerp(c, float(i) / (n - 1))
		var base := p - Vector3(0, drop, 0)
		b.tube(PackedVector3Array([base, p]), PackedFloat32Array([r * 0.9, r * 0.9]), steel, Color.WHITE, 8)
	if body:
		# o ferro é obstáculo de verdade (bater de frente derruba)
		var cs := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = r + 0.01
		cap.height = L + 2.0 * r
		cs.shape = cap
		var dir := (c - a).normalized()
		var bas := Basis(Quaternion(Vector3.UP, dir))
		cs.transform = Transform3D(bas, (a + c) * 0.5)   # tudo no sistema da pista
		body.add_child(cs)
		# postes
		for i in n:
			var p := a.lerp(c, float(i) / (n - 1))
			var pc := CollisionShape3D.new()
			var pb := BoxShape3D.new()
			pb.size = Vector3(0.05, drop, 0.05)
			pc.shape = pb
			pc.transform = Transform3D(Basis.IDENTITY, p - Vector3(0, drop * 0.5, 0))
			body.add_child(pc)


static func _line(root: Node3D, a: Vector3, c: Vector3, kind: String, nm: String) -> void:
	## `a` e `c` no sistema da pista; a lista guarda no mundo.
	var g := root.global_transform
	lines.append({"a": g * a, "b": g * c, "kind": kind, "name": nm})


# ------------------------------------------------------------------ onde pôr

static func _free_map(nav: Nav, res: CityBuilder.Result) -> PackedByteArray:
	## 1 = célula livre para pista (plana, sem prédio, rua, morro, objeto, areia ou água).
	var out := PackedByteArray()
	out.resize(nav.size.x * nav.size.y)
	var tr := res.terrain
	for z in nav.size.y:
		for x in nav.size.x:
			var c := Vector2i(x, z)
			var ok := not nav.grid.is_point_solid(c) and nav.grid.get_point_weight_scale(c) < 2.0 and nav.bid_map[z * nav.size.x + x] < 0
			if ok and tr:
				var wx := nav.origin.x + x + 0.5
				var wz := nav.origin.y + z + 0.5
				ok = not (tr.surface_at(wx, wz) in ["areia", "areia_molhada", "lama"]) and tr.height(wx, wz) > tr.sea_level + 0.3
			out[z * nav.size.x + x] = 1 if ok else 0
	return out


static func _sat(nav: Nav, free: PackedByteArray) -> PackedInt32Array:
	var W := nav.size.x + 1
	var s := PackedInt32Array()
	s.resize(W * (nav.size.y + 1))
	for z in nav.size.y:
		var row := 0
		for x in nav.size.x:
			row += free[z * nav.size.x + x]
			s[(z + 1) * W + x + 1] = s[z * W + x + 1] + row
	return s


static func _find_site(nav: Nav, res: CityBuilder.Result, free: PackedByteArray, model: Dictionary, spawn: Vector3, placed: Array, sep: float) -> Dictionary:
	var tam: Array = model.get("tam", [12, 8])
	var sat := _sat(nav, free)
	var W := nav.size.x + 1
	var best := {}
	var best_score := INF
	var sc := nav.cell_of(spawn)
	for rot in [0, 1]:
		var w := int(ceil(float(tam[0 if rot == 0 else 1]))) + 2
		var d := int(ceil(float(tam[1 if rot == 0 else 0]))) + 2
		for z0 in range(0, nav.size.y - d, 2):
			for x0 in range(0, nav.size.x - w, 2):
				var n := sat[(z0 + d) * W + x0 + w] - sat[z0 * W + x0 + w] - sat[(z0 + d) * W + x0] + sat[z0 * W + x0]
				if n < w * d:
					continue
				var cc := Vector2i(x0 + w / 2, z0 + d / 2)
				var center := nav.cell_pos(cc)
				var dist := Vector2(cc - sc).length()
				if dist < 10.0 + maxf(w, d) * 0.5:
					continue
				var far := false
				for p: Vector3 in placed:
					if p.distance_to(center) < sep:
						far = true
				if far:
					continue
				# plano de verdade: amostra os cantos e o meio
				var h0 := CityBuilder.ground_y(res, Vector2(center.x, center.z))
				var flat := true
				for k in 9:
					var q := Vector2(center.x + (k % 3 - 1) * w * 0.45, center.z + (k / 3 - 1) * d * 0.45)
					if absf(CityBuilder.ground_y(res, q) - h0) > 0.06:
						flat = false
						break
				if not flat:
					continue
				var score := dist
				if score < best_score:
					best_score = score
					center.y = h0
					best = {"pos": center, "xf": Transform3D(Basis(Vector3.UP, PI * 0.5 * rot), center), "cells": Rect2i(x0, z0, w, d)}
	return best


static func _mark_used(nav: Nav, free: PackedByteArray, site: Dictionary) -> void:
	var r: Rect2i = site["cells"]
	for z in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			free[z * nav.size.x + x] = 0
