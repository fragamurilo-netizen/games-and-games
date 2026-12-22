class_name BackyardFill
extends RefCounted
## Miolo de quarteirão. Quadra de bairro brasileiro não tem pátio vazio no meio: cada lote vai da
## calçada até o meio da quadra, e o que sobra atrás do prédio é quintal. Aqui o miolo é repartido
## entre os prédios (o lote de cada um segue para o fundo até a linha do meio; os lotes das ruas
## laterais têm a vez primeiro) e cada pedaço ganha muro de divisa, piso, edícula de laje com
## caixa d'água, árvore, varal, tanque e as coisas de quem mora ali. Lojas ganham pátio de serviço;
## escola e delegacia, pátio cimentado com árvore. Tudo sai de data/rua.json ("quintais").

const C := 0.5                  ## lado da célula da grade do miolo (m)
const BUILDING := -3
const NONE := -2

class Lot:
	var b: Building
	var rect: Rect2             ## pegada do prédio (planta inteira, com jardim da frente)
	var front := Vector2.ZERO   ## para onde a frente olha
	var claim := Rect2()        ## pegada + fundo até o meio da quadra
	var side := false           ## de frente para a rua lateral (tem a vez primeiro)
	var kind := "casa"          ## casa | comercio | publico
	var floor_mat: Material
	var wall_mat: Material
	var cells: Array = []       ## Vector2i das células do quintal


class Q:
	var R: Rect2
	var nx := 0
	var nz := 0
	var own := PackedInt32Array()
	var busy := PackedByteArray()
	var lots: Array = []
	var rng := RandomNumberGenerator.new()

	func idx(i: int, j: int) -> int:
		return j * nx + i

	func at(i: int, j: int) -> int:
		if i < 0 or j < 0 or i >= nx or j >= nz:
			return -9
		return own[j * nx + i]

	func center(i: int, j: int) -> Vector2:
		return R.position + Vector2((i + 0.5) * C, (j + 0.5) * C)

	func cell_of(p: Vector2) -> Vector2i:
		return Vector2i(int(floor((p.x - R.position.x) / C)), int(floor((p.y - R.position.y) / C)))


static func build(r: CityBuilder.Result) -> void:
	var cfg: Dictionary = DB.street.get("quintais", {})
	if cfg.is_empty():
		return
	var holder := Node3D.new()
	holder.name = "quintais"
	r.root.add_child(holder)
	var body := StaticBody3D.new()
	body.name = "quintais_colisao"
	body.collision_layer = 1
	body.collision_mask = 0
	holder.add_child(body)
	var solid := MeshBatch.new()
	var flat := MeshBatch.new()
	for q in r.quadras:
		var qd: Dictionary = q["def"]
		if qd.get("praca", false) or String(qd.get("miolo", "")) == "":
			continue
		_quadra(r, cfg, q, solid, flat, holder, body)
	var mi := MeshInstance3D.new()
	mi.name = "quintais_muros"
	mi.mesh = solid.commit()
	holder.add_child(mi)
	var mf := MeshInstance3D.new()
	mf.name = "quintais_piso"
	mf.mesh = flat.commit()
	mf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mf)


static func _footprint(b: Building) -> Rect2:
	var xf := b.world_xf()
	var hw := b.plan.w * 0.5
	var hd := b.plan.d * 0.5
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for c: Vector3 in [Vector3(-hw, 0, -hd), Vector3(hw, 0, -hd), Vector3(hw, 0, hd), Vector3(-hw, 0, hd)]:
		var p := xf * c
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.z))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.z))
	return Rect2(lo, hi - lo)


static func _pick(rng: RandomNumberGenerator, weights: Dictionary) -> String:
	var tot := 0.0
	for k in weights:
		tot += float(weights[k])
	var x := rng.randf() * tot
	for k in weights:
		x -= float(weights[k])
		if x <= 0.0:
			return String(k)
	return String(weights.keys()[0]) if not weights.is_empty() else ""


static func _quadra(r: CityBuilder.Result, cfg: Dictionary, q: Dictionary, solid: MeshBatch, flat: MeshBatch, holder: Node3D, body: StaticBody3D) -> void:
	var rect: Rect2 = q["rect"]
	var qd: Dictionary = q["def"]
	var cal: Dictionary = qd.get("calcada", {})
	var x0 := rect.position.x + maxf(float(cal.get("W", 0)), 0.15)
	var z0 := rect.position.y + maxf(float(cal.get("N", 0)), 0.15)
	var x1 := rect.end.x - maxf(float(cal.get("E", 0)), 0.15)
	var z1 := rect.end.y - maxf(float(cal.get("S", 0)), 0.15)
	if x1 - x0 < 6.0 or z1 - z0 < 6.0:
		return
	var s := Q.new()
	s.R = Rect2(x0, z0, x1 - x0, z1 - z0)
	s.nx = int(ceil(s.R.size.x / C))
	s.nz = int(ceil(s.R.size.y / C))
	s.rng.seed = absi(hash("quintal:%s" % q["id"]))
	var mid := s.R.get_center()
	# lotes: prédios que caem nesta quadra
	for b: Building in r.buildings:
		var fr := _footprint(b)
		if not fr.intersects(s.R):
			continue
		var lt := Lot.new()
		lt.b = b
		lt.rect = fr
		var f3 := b.world_xf().basis * Vector3(0, 0, 1)
		lt.front = Vector2(roundf(f3.x), roundf(f3.z))
		lt.side = absf(lt.front.x) > 0.5
		lt.kind = "publico" if b.kind == "publico" else ("comercio" if b.kind == "comercio" else "casa")
		# o lote segue para o fundo até a linha do meio da quadra
		if lt.front.y > 0.5 and fr.position.y > mid.y:
			lt.claim = Rect2(fr.position.x, mid.y, fr.size.x, fr.position.y - mid.y)
		elif lt.front.y < -0.5 and fr.end.y < mid.y:
			lt.claim = Rect2(fr.position.x, fr.end.y, fr.size.x, mid.y - fr.end.y)
		elif lt.front.x > 0.5 and fr.position.x > mid.x:
			lt.claim = Rect2(mid.x, fr.position.y, fr.position.x - mid.x, fr.size.y)
		elif lt.front.x < -0.5 and fr.end.x < mid.x:
			lt.claim = Rect2(fr.end.x, fr.position.y, mid.x - fr.end.x, fr.size.y)
		var pisos: Dictionary = cfg.get("pisos_publico" if lt.kind == "publico" else ("pisos_comercio" if lt.kind == "comercio" else "pisos"), {})
		lt.floor_mat = Mats.surface(_pick(s.rng, pisos))
		lt.wall_mat = Mats.surface(_pick(s.rng, cfg.get("muros", {"reboco_cinza": 1})))
		s.lots.append(lt)
	if s.lots.is_empty():
		return
	# faixa entre a fachada e a calçada: fica livre (nada de muro na frente de loja ou de casa)
	var fronts: Array = []
	for lt: Lot in s.lots:
		var fr := lt.rect
		if lt.front.y > 0.5:
			fronts.append(Rect2(fr.position.x - 0.5, fr.end.y - 0.3, fr.size.x + 1.0, s.R.end.y - fr.end.y + 1.0))
		elif lt.front.y < -0.5:
			fronts.append(Rect2(fr.position.x - 0.5, s.R.position.y - 0.7, fr.size.x + 1.0, fr.position.y - s.R.position.y + 1.0))
		elif lt.front.x > 0.5:
			fronts.append(Rect2(fr.end.x - 0.3, fr.position.y - 0.5, s.R.end.x - fr.end.x + 1.0, fr.size.y + 1.0))
		elif lt.front.x < -0.5:
			fronts.append(Rect2(s.R.position.x - 0.7, fr.position.y - 0.5, fr.position.x - s.R.position.x + 1.0, fr.size.y + 1.0))
	# áreas que não são de ninguém: quadra de esporte e o que estiver solto no miolo
	var open_rects: Array = []
	for qe in qd.get("quadras_esporte", []):
		var rr: Array = qe["ret"]
		open_rects.append(Rect2(rr[0], rr[1], rr[2] - rr[0], rr[3] - rr[1]).grow(2.5))
	var loose: Array = []
	for o in r.def.get("objetos", []):
		var at := Vector2(float(o["at"][0]), float(o["at"][1]))
		if s.R.grow(0.5).has_point(at):
			loose.append(at)
	# dono de cada célula
	var far := float(cfg.get("sem_dono_alem_de", 14.0))
	s.own.resize(s.nx * s.nz)
	s.busy.resize(s.nx * s.nz)
	s.busy.fill(0)
	for j in s.nz:
		for i in s.nx:
			var p := s.center(i, j)
			var o := NONE
			var on_b := false
			for li in s.lots.size():
				if (s.lots[li] as Lot).rect.has_point(p):
					on_b = true
					break
			if on_b:
				o = BUILDING
			else:
				var in_open := false
				for orr: Rect2 in open_rects:
					if orr.has_point(p):
						in_open = true
						break
				for frr: Rect2 in fronts:
					if frr.has_point(p):
						in_open = true
						break
				if not in_open:
					o = _owner(s, p, far)
			s.own[s.idx(i, j)] = o
			for at: Vector2 in loose:
				if at.distance_to(p) < 1.6:
					s.busy[s.idx(i, j)] = 1
	for j in s.nz:
		for i in s.nx:
			var o := s.own[s.idx(i, j)]
			if o >= 0:
				(s.lots[o] as Lot).cells.append(Vector2i(i, j))
	_floors(s, flat)
	_walls(r, cfg, s, solid, body)
	for li in s.lots.size():
		var lt: Lot = s.lots[li]
		if lt.cells.size() < 8:
			continue
		_dress(r, cfg, s, li, solid, holder, body)


static func _owner(s: Q, p: Vector2, far: float) -> int:
	## Lote que fica com a célula: primeiro os das ruas laterais, depois os da frente e do fundo
	## (o mais perto pelo fundo); fora de qualquer lote, o prédio mais perto, se não for longe.
	var best := -1
	var best_d := INF
	for pass_side: bool in [true, false]:
		for li in s.lots.size():
			var lt: Lot = s.lots[li]
			if lt.side != pass_side or not lt.claim.has_area() or not lt.claim.has_point(p):
				continue
			var d := _rect_dist(lt.rect, p)
			if d < best_d:
				best_d = d
				best = li
		if best >= 0:
			return best
	for li in s.lots.size():
		var d := _rect_dist((s.lots[li] as Lot).rect, p)
		if d < best_d:
			best_d = d
			best = li
	return best if best_d <= far else NONE


static func _rect_dist(rc: Rect2, p: Vector2) -> float:
	var dx := maxf(maxf(rc.position.x - p.x, p.x - rc.end.x), 0.0)
	var dz := maxf(maxf(rc.position.y - p.y, p.y - rc.end.y), 0.0)
	return sqrt(dx * dx + dz * dz)


# ------------------------------------------------------------------ piso

static func _floors(s: Q, flat: MeshBatch) -> void:
	var y := CityBuilder.CURB_H + 0.004
	for j in s.nz:
		var i := 0
		while i < s.nx:
			var o := s.own[s.idx(i, j)]
			if o < 0:
				i += 1
				continue
			var i0 := i
			while i < s.nx and s.own[s.idx(i, j)] == o:
				i += 1
			var a := Vector2(s.R.position.x + i0 * C, s.R.position.y + j * C)
			var b := Vector2(minf(s.R.position.x + i * C, s.R.end.x), minf(a.y + C, s.R.end.y))
			flat.quad(Vector3(a.x, y, a.y), Vector3(b.x, y, a.y), Vector3(b.x, y, b.y), Vector3(a.x, y, b.y), Vector3.UP, (s.lots[o] as Lot).floor_mat)


# ------------------------------------------------------------------ muros

static func _walls(r: CityBuilder.Result, cfg: Dictionary, s: Q, solid: MeshBatch, body: StaticBody3D) -> void:
	## Arestas entre donos diferentes viram muro de divisa; arestas do quintal na borda da quadra
	## viram muro da frente (com portão quando o trecho é largo). Trechos colineares se juntam.
	var h_div := float(cfg.get("muro_divisa_h", 1.9))
	var h_fr := float(cfg.get("muro_frente_h", 2.1))
	var t := float(cfg.get("espessura", 0.14))
	var gate_min := float(cfg.get("portao_min", 3.0))
	# verticais: linha x = i (entre célula i-1 e i), por j; horizontais: linha z = j, por i
	var vert := {}
	var horz := {}
	for j in s.nz:
		for i in range(0, s.nx + 1):
			var a := s.at(i - 1, j)
			var b := s.at(i, j)
			var k := _edge_kind(a, b)
			if k != "":
				vert[Vector2i(i, j)] = [k, a if a >= 0 else b]
	for j in range(0, s.nz + 1):
		for i in s.nx:
			var a := s.at(i, j - 1)
			var b := s.at(i, j)
			var k := _edge_kind(a, b)
			if k != "":
				horz[Vector2i(i, j)] = [k, a if a >= 0 else b]
	for line_i in range(0, s.nx + 1):
		var j := 0
		while j < s.nz:
			if not vert.has(Vector2i(line_i, j)):
				j += 1
				continue
			var e: Array = vert[Vector2i(line_i, j)]
			var j0 := j
			while j < s.nz and vert.has(Vector2i(line_i, j)) and (vert[Vector2i(line_i, j)] as Array)[0] == e[0]:
				j += 1
			var x := clampf(s.R.position.x + line_i * C, s.R.position.x, s.R.end.x)
			var za := s.R.position.y + j0 * C
			var zb := minf(s.R.position.y + j * C, s.R.end.y)
			za -= _ext(s, line_i - 1, line_i, j0 - 1, true)
			zb += _ext(s, line_i - 1, line_i, j, true)
			var lt: Lot = s.lots[int(e[1])]
			if e[0] == "frente" and lt.kind != "casa":
				continue
			_wall_run(r, s, solid, body, Vector2(x, za), Vector2(x, zb), h_fr if e[0] == "frente" else h_div, t, lt.wall_mat, e[0] == "frente" and lt.kind == "casa" and zb - za >= gate_min)
	for line_j in range(0, s.nz + 1):
		var i := 0
		while i < s.nx:
			if not horz.has(Vector2i(i, line_j)):
				i += 1
				continue
			var e: Array = horz[Vector2i(i, line_j)]
			var i0 := i
			while i < s.nx and horz.has(Vector2i(i, line_j)) and (horz[Vector2i(i, line_j)] as Array)[0] == e[0]:
				i += 1
			var z := clampf(s.R.position.y + line_j * C, s.R.position.y, s.R.end.y)
			var xa := s.R.position.x + i0 * C
			var xb := minf(s.R.position.x + i * C, s.R.end.x)
			xa -= _ext(s, line_j - 1, line_j, i0 - 1, false)
			xb += _ext(s, line_j - 1, line_j, i, false)
			var lt: Lot = s.lots[int(e[1])]
			if e[0] == "frente" and lt.kind != "casa":
				continue
			_wall_run(r, s, solid, body, Vector2(xa, z), Vector2(xb, z), h_fr if e[0] == "frente" else h_div, t, lt.wall_mat, e[0] == "frente" and lt.kind == "casa" and xb - xa >= gate_min)


static func _edge_kind(a: int, b: int) -> String:
	if a == b:
		return ""
	if a == BUILDING or b == BUILDING:
		return ""
	if a == -9 or b == -9:
		return "frente" if maxi(a, b) >= 0 else ""
	if a >= 0 or b >= 0:
		return "divisa"
	return ""


static func _ext(s: Q, ca: int, cb: int, k: int, vertical: bool) -> float:
	## Ponta do trecho: entra no prédio vizinho (sem fresta entre muro e parede) ou fecha a quina.
	var a := s.at(ca, k) if vertical else s.at(k, ca)
	var b := s.at(cb, k) if vertical else s.at(k, cb)
	if a == BUILDING or b == BUILDING:
		return 0.45
	return 0.07


static func _wall_run(r: CityBuilder.Result, s: Q, solid: MeshBatch, body: StaticBody3D, a: Vector2, b: Vector2, h: float, t: float, mat: Material, gate: bool) -> void:
	var y0 := CityBuilder.CURB_H
	var len := a.distance_to(b)
	if len < 0.1:
		return
	var pieces: Array = [[a, b]]
	var dir := (b - a) / len
	if gate:
		# portão de ferro de 1 m no meio (fechado, só de enfeite; passa-se pelo vão do lado)
		var m := (a + b) * 0.5 + dir * s.rng.randf_range(-len * 0.2, len * 0.2)
		pieces = [[a, m - dir * 0.55], [m + dir * 0.55, b]]
		var gc := m
		var yaw := atan2(dir.x, dir.y) + PI * 0.5
		var gm := Mats.surface("metal_escuro")
		solid.box_at(Vector3(gc.x, y0 + h * 0.45, gc.y), Vector3(1.1, 0.05, 0.04), gm, Color.WHITE, yaw)
		solid.box_at(Vector3(gc.x, y0 + 0.08, gc.y), Vector3(1.1, 0.05, 0.04), gm, Color.WHITE, yaw)
		solid.box_at(Vector3(gc.x, y0 + h * 0.9, gc.y), Vector3(1.1, 0.05, 0.04), gm, Color.WHITE, yaw)
		for k in 7:
			var off := -0.48 + k * 0.16
			var bp := gc + dir * off
			solid.box_at(Vector3(bp.x, y0 + h * 0.46, bp.y), Vector3(0.025, h * 0.9, 0.025), gm)
	for pc: Array in pieces:
		var pa: Vector2 = pc[0]
		var pb: Vector2 = pc[1]
		var l := pa.distance_to(pb)
		if l < 0.05:
			continue
		var c := (pa + pb) * 0.5
		var yaw := atan2(dir.x, dir.y)
		solid.box_at(Vector3(c.x, y0 + h * 0.5, c.y), Vector3(t, h, l), mat, Color.WHITE, yaw)
		# capa do muro
		solid.box_at(Vector3(c.x, y0 + h + 0.025, c.y), Vector3(t + 0.06, 0.05, l + 0.04), mat, Color(0.82, 0.82, 0.8), yaw)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(t, h, l)
		cs.shape = bs
		cs.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(c.x, y0 + h * 0.5, c.y))
		body.add_child(cs)
		r.nav_blocks.append(Rect2(minf(pa.x, pb.x) - t * 0.5, minf(pa.y, pb.y) - t * 0.5, absf(pb.x - pa.x) + t, absf(pb.y - pa.y) + t))


# ------------------------------------------------------------------ o que tem no quintal

static func _dress(r: CityBuilder.Result, cfg: Dictionary, s: Q, li: int, solid: MeshBatch, holder: Node3D, body: StaticBody3D) -> void:
	var lt: Lot = s.lots[li]
	var area := lt.cells.size() * C * C
	var rng := s.rng
	if lt.kind == "casa":
		var ed: Dictionary = cfg.get("edicula", {})
		if area >= float(ed.get("area_min", 34)) and rng.randf() < float(ed.get("chance", 0.6)):
			_edicula(r, cfg, s, li, solid, holder, body)
		_trees(cfg, s, li, holder, body, area)
		var vr: Dictionary = cfg.get("varal", {})
		if rng.randf() < float(vr.get("chance", 0.6)):
			_varal(cfg, s, li, solid)
		if rng.randf() < float(cfg.get("tanque", 0.7)):
			_against_building(s, li, "tanque", holder, body)
		var nn: Array = cfg.get("coisas_n", [1, 4])
		for k in rng.randi_range(int(nn[0]), int(nn[1])):
			_thing(s, li, _pick(rng, cfg.get("coisas", {})), holder, body)
	elif lt.kind == "comercio":
		var nn: Array = cfg.get("coisas_comercio_n", [1, 3])
		for k in rng.randi_range(int(nn[0]), int(nn[1])):
			_thing(s, li, _pick(rng, cfg.get("coisas_comercio", {})), holder, body)
		if area > 40.0:
			_trees(cfg, s, li, holder, body, area * 0.4)
	else:
		_trees(cfg, s, li, holder, body, area * 0.7)


static func _fits(s: Q, li: int, c: Vector2, size: Vector2, margin := 0.0) -> bool:
	var a := s.cell_of(c - size * 0.5 - Vector2(margin, margin) + Vector2(0.01, 0.01))
	var b := s.cell_of(c + size * 0.5 + Vector2(margin, margin) - Vector2(0.01, 0.01))
	for j in range(a.y, b.y + 1):
		for i in range(a.x, b.x + 1):
			if s.at(i, j) != li or s.busy[s.idx(i, j)] != 0:
				return false
	return true


static func _mark(s: Q, c: Vector2, size: Vector2) -> void:
	var a := s.cell_of(c - size * 0.5)
	var b := s.cell_of(c + size * 0.5)
	for j in range(maxi(a.y, 0), mini(b.y + 1, s.nz)):
		for i in range(maxi(a.x, 0), mini(b.x + 1, s.nx)):
			s.busy[s.idx(i, j)] = 1


static func _spot(s: Q, li: int, size: Vector2, margin: float, tries := 40, far_from_house := false) -> Variant:
	## Centro onde cabe um retângulo do tamanho dado dentro do quintal (ou null).
	var lt: Lot = s.lots[li]
	var cand: Array = []
	for t in tries:
		var cl: Vector2i = lt.cells[s.rng.randi() % lt.cells.size()]
		var c := s.center(cl.x, cl.y)
		# alinha a borda do retângulo à grade (assim encosta no muro)
		c += Vector2(fmod(size.x * 0.5, C), fmod(size.y * 0.5, C)) - Vector2(C * 0.5, C * 0.5)
		if _fits(s, li, c, size, margin):
			if not far_from_house:
				return c
			cand.append(c)
	if cand.is_empty():
		return null
	var best: Vector2 = cand[0]
	for c: Vector2 in cand:
		if _rect_dist(lt.rect, c) > _rect_dist(lt.rect, best):
			best = c
	return best


static func _edicula(r: CityBuilder.Result, cfg: Dictionary, s: Q, li: int, solid: MeshBatch, holder: Node3D, body: StaticBody3D) -> void:
	## Edícula no fundo do quintal: quartinho/lavanderia de laje, com caixa d'água em cima.
	var ed: Dictionary = cfg.get("edicula", {})
	var lt: Lot = s.lots[li]
	var sizes: Array = ed.get("tam", [[3.0, 4.0]])
	var sz: Array = sizes[s.rng.randi() % sizes.size()]
	var size := Vector2(float(sz[0]), float(sz[1]))
	if s.rng.randf() < 0.5:
		size = Vector2(size.y, size.x)
	var spot: Variant = _spot(s, li, size, 0.0, 80, true)
	if spot == null:
		size = Vector2(size.y, size.x)
		spot = _spot(s, li, size, 0.0, 80, true)
	if spot == null:
		return
	var c: Vector2 = spot
	var h := float(ed.get("altura", 2.75))
	var y0 := CityBuilder.CURB_H
	var wall := Mats.surface(_pick(s.rng, ed.get("paredes", {"tinta_branca": 1})))
	solid.box_at(Vector3(c.x, y0 + h * 0.5, c.y), Vector3(size.x, h, size.y), wall)
	# laje com beiral e platibanda baixinha
	var laje := Mats.surface("cimento_liso")
	solid.box_at(Vector3(c.x, y0 + h + 0.06, c.y), Vector3(size.x + 0.3, 0.12, size.y + 0.3), laje, Color(0.9, 0.9, 0.88))
	# porta e janela viradas para a casa
	var to_house := lt.rect.get_center() - c
	var face := Vector2(signf(to_house.x), 0.0) if absf(to_house.x) * size.y > absf(to_house.y) * size.x else Vector2(0.0, signf(to_house.y))
	var half := size * 0.5
	var door := Mats.surface("metal_escuro")
	var glass := Mats.surface("vidro_escuro")
	var n3 := Vector3(face.x, 0, face.y)
	var along := Vector3(face.y, 0, -face.x)
	var wall_c := Vector3(c.x, 0, c.y) + n3 * ((half.x if face.x != 0.0 else half.y) + 0.02)
	var span := half.y if face.x != 0.0 else half.x
	var dp := wall_c + along * (-span * 0.45)
	solid.box(Transform3D(Basis(along, Vector3.UP, n3), Vector3(dp.x, y0 + 1.05, dp.z)), Vector3(0.8, 2.1, 0.04), door)
	var wp := wall_c + along * (span * 0.35)
	solid.box(Transform3D(Basis(along, Vector3.UP, n3), Vector3(wp.x, y0 + 1.55, wp.z)), Vector3(1.0, 0.9, 0.04), glass)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(size.x, h, size.y)
	cs.shape = bs
	cs.transform = Transform3D(Basis.IDENTITY, Vector3(c.x, y0 + h * 0.5, c.y))
	body.add_child(cs)
	r.nav_blocks.append(Rect2(c - half, size))
	_mark(s, c, size + Vector2(1.0, 1.0))
	if s.rng.randf() < float(ed.get("caixa_dagua", 0.85)):
		var cp := c + Vector2((half.x - 0.9) * (1.0 if s.rng.randf() < 0.5 else -1.0), (half.y - 0.9) * (1.0 if s.rng.randf() < 0.5 else -1.0))
		_object(holder, null, "caixa_dagua", Transform3D(Basis(Vector3.UP, s.rng.randf() * TAU), Vector3(cp.x, y0 + h + 0.12, cp.y)))


static func _trees(cfg: Dictionary, s: Q, li: int, holder: Node3D, body: StaticBody3D, area: float) -> void:
	var ar: Dictionary = cfg.get("arvores", {})
	var n := mini(int(ar.get("max", 3)), int(round(area / float(ar.get("m2_por_arvore", 38)) + s.rng.randf_range(-0.6, 0.6))))
	var sc: Array = ar.get("escala", [0.55, 0.85])
	for k in n:
		var sp: Variant = _spot(s, li, Vector2(1.5, 1.5), 0.5, 30)
		if sp == null:
			return
		var c: Vector2 = sp
		var kind := _pick(s.rng, ar.get("tipos", {"arvore_copa": 1}))
		var scale := s.rng.randf_range(float(sc[0]), float(sc[1]))
		if kind == "arbusto":
			scale = s.rng.randf_range(1.0, 1.6)
		var xf := Transform3D(Basis(Vector3.UP, s.rng.randf() * TAU).scaled(Vector3.ONE * scale), Vector3(c.x, CityBuilder.CURB_H, c.y))
		_object(holder, body, kind, xf, Vector3(0.4, 2.5, 0.4) if kind != "arbusto" else Vector3(0.8, 0.8, 0.8))
		_mark(s, c, Vector2(2.5, 2.5))


static func _varal(cfg: Dictionary, s: Q, li: int, solid: MeshBatch) -> void:
	## Varal de arame entre dois pontaletes, com roupa colorida pendurada.
	var vr: Dictionary = cfg.get("varal", {})
	var cl: Array = vr.get("comp", [3.0, 5.5])
	var L := s.rng.randf_range(float(cl[0]), float(cl[1]))
	var along_x := s.rng.randf() < 0.5
	var size := Vector2(L, 1.0) if along_x else Vector2(1.0, L)
	var sp: Variant = _spot(s, li, size, 0.0, 40)
	if sp == null:
		along_x = not along_x
		size = Vector2(size.y, size.x)
		sp = _spot(s, li, size, 0.0, 40)
	if sp == null:
		return
	var c: Vector2 = sp
	_mark(s, c, size)
	var h := float(vr.get("altura", 1.75))
	var y0 := CityBuilder.CURB_H
	var dir := Vector2(1, 0) if along_x else Vector2(0, 1)
	var a := c - dir * (L * 0.5 - 0.1)
	var b := c + dir * (L * 0.5 - 0.1)
	var pole := Mats.surface("madeira_obra") if DB.surfaces.has("madeira_obra") else Mats.surface("metal_cinza")
	for p: Vector2 in [a, b]:
		solid.box_at(Vector3(p.x, y0 + h * 0.5, p.y), Vector3(0.06, h, 0.06), pole)
	var wire := Mats.surface("metal_cinza")
	var yaw := 0.0 if along_x else PI * 0.5
	var mid := (a + b) * 0.5
	var nrm := Vector2(-dir.y, dir.x)
	for side: float in [-0.18, 0.18]:
		var m := mid + nrm * side
		solid.box_at(Vector3(m.x, y0 + h - 0.05, m.y), Vector3(L - 0.2, 0.012, 0.012), wire, Color.WHITE, yaw)
	for p: Vector2 in [a, b]:
		solid.box_at(Vector3(p.x, y0 + h - 0.05, p.y), Vector3(0.5, 0.03, 0.03) if not along_x else Vector3(0.03, 0.03, 0.5), pole)
	var cloth := Mats.surface("tecido_bege")
	var cols: Array = vr.get("roupas", ["#ffffff"])
	var u := 0.35
	while u < L - 0.6:
		var w := s.rng.randf_range(0.3, 0.7)
		var hh := s.rng.randf_range(0.35, 0.75)
		var side := -0.18 if s.rng.randf() < 0.5 else 0.18
		var p := a + dir * (u + w * 0.5) + nrm * side
		var col := DB.col(cols[s.rng.randi() % cols.size()])
		solid.box_at(Vector3(p.x, y0 + h - 0.05 - hh * 0.5, p.y), Vector3(w, hh, 0.02) if along_x else Vector3(0.02, hh, w), cloth, col)
		u += w + s.rng.randf_range(0.05, 0.4)


static func _against_building(s: Q, li: int, obj: String, holder: Node3D, body: StaticBody3D) -> void:
	## Tanque de lavar roupa encostado na parede dos fundos da casa.
	var lt: Lot = s.lots[li]
	var cells := lt.cells.duplicate()
	for t in 30:
		var cl: Vector2i = cells[s.rng.randi() % cells.size()]
		for dv: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if s.at(cl.x + dv.x, cl.y + dv.y) != BUILDING:
				continue
			var c := s.center(cl.x, cl.y)
			if not _fits(s, li, c, Vector2(0.5, 0.5)):
				continue
			# frente do objeto (+z) virada para longe da parede
			var away := Vector3(-dv.x, 0, -dv.y)
			var basis := Basis(Vector3.UP.cross(away).normalized(), Vector3.UP, away)
			_object(holder, body, obj, Transform3D(basis, Vector3(c.x, CityBuilder.CURB_H, c.y)))
			_mark(s, c, Vector2(1.5, 1.5))
			return


static func _thing(s: Q, li: int, obj: String, holder: Node3D, body: StaticBody3D) -> void:
	if obj == "" or not DB.objects.has(obj):
		return
	var def: Dictionary = DB.objects[obj]
	var tam: Array = def.get("tam", [0.6, 0.6, 0.6])
	var size := Vector2(float(tam[0]), float(tam[1]))
	var sp: Variant = _spot(s, li, size, 0.5, 30)
	if sp == null:
		return
	var c: Vector2 = sp
	var yaw := float(s.rng.randi() % 4) * PI * 0.5 + s.rng.randf_range(-0.25, 0.25)
	_object(holder, body, obj, Transform3D(Basis(Vector3.UP, yaw), Vector3(c.x, CityBuilder.CURB_H, c.y)))
	_mark(s, c, size + Vector2(1.0, 1.0))


static func _object(holder: Node3D, body: StaticBody3D, obj: String, xf: Transform3D, coll := Vector3.ZERO) -> void:
	## Objeto de enfeite (sem física solta nem uso pelos moradores): nó visual e caixa de colisão.
	if not DB.objects.has(obj):
		return
	var node := ObjectBuilder.instantiate(obj, absi(hash(xf.origin)) % 97)
	node.transform = xf
	holder.add_child(node)
	if body == null:
		return
	var def: Dictionary = DB.objects[obj]
	if not def.get("bloqueia", true):
		return
	var tam: Array = def.get("tam", [0.5, 0.5, 0.5])
	var size := coll if coll != Vector3.ZERO else Vector3(float(tam[0]) * 0.9, minf(float(tam[2]) if tam.size() > 2 else 1.0, 2.0), float(tam[1]) * 0.9)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.transform = Transform3D(xf.basis.orthonormalized(), xf.origin + Vector3(0, size.y * 0.5, 0))
	body.add_child(cs)
