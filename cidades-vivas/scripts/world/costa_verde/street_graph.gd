class_name StreetGraph
extends RefCounted
## Grafo das vias geradas de um pedaço do estado (várias células em volta do jogador). Serve para
## quem anda a pé (calçada do lado direito de quem caminha) e para os carros (faixa da direita,
## mão brasileira). As pontas das vias que se cruzam caem no mesmo nó porque o gerador grava o
## ponto do cruzamento nas duas (bandeira V_JUNCTION); o encaixe é por grade de 1,5 m.

const SNAP := 1.5
const BUCKET := 32.0
## Classes por onde carro anda (rua, avenida, rodovia, rodovia dupla, estrada de terra, vicinal).
const CAR_CLASSES := [0, 1, 3, 4, 5, 8]
## Classes por onde gente anda (sem rodovia, ferrovia nem pista de avião).
const FOOT_CLASSES := [0, 1, 2, 5, 8, 9]
const SPEED := {0: 11.0, 1: 15.0, 3: 21.0, 4: 24.0, 5: 8.5, 8: 9.5}

var astar := AStar2D.new()
var foot := AStar2D.new()
var pos := PackedVector3Array()          # posição (com altura) de cada nó
var edge_cls: Dictionary = {}            # Vector2i(menor, maior) -> classe
var edge_hw: Dictionary = {}             # Vector2i(menor, maior) -> meia largura
var _key: Dictionary = {}                # Vector2i encaixado -> nó
var _levels: Dictionary = {}             # nós do mesmo XZ em outro nível
var _bucket: Dictionary = {}             # Vector2i do balde -> PackedInt32Array de nós
var car_nodes := PackedInt32Array()      # nós que têm pelo menos uma ligação de carro
var car_len := 0.0
var bounds := Rect2()


## Vértices da via original a menos disto de um cruzamento são dispensados: o trecho que chega ao
## cruzamento fica reto e comprido o bastante para ter linha de retenção e curva de conversão.
const JUNCTION_CLEAR := 13.0
const SEG_BUCKET := 24.0
## Tolerância da junta entre dois leitos. Uma ponta em terra não autoriza um
## atalho de carro através de canteiro, calçada ou muro.
const T_SNAP := 0.15

func build(data: WorldData, c0: Vector2i, c1: Vector2i, exclude: Rect2) -> void:
	bounds = Rect2(Vector2(c0) * WorldData.CELL, Vector2(c1 - c0 + Vector2i.ONE) * WorldData.CELL)
	var grow := bounds.grow(40.0)
	var seen: Dictionary = {}
	# 1) trechos contínuos de cada via dentro da área (fora da fatia feita à mão e fora de túnel)
	var runs: Array = []                 # [{cls, hw, road, pts: Array[Vector3], ins: Array}]
	for cz in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			for rd: Dictionary in data.roads_in_cell(cx, cz):
				var id := int(rd["id"])
				if seen.has(id):
					continue
				seen[id] = true
				var cls := int(rd["cls"])
				if not (cls in CAR_CLASSES or cls in FOOT_CLASSES):
					continue
				var pts: PackedVector3Array = rd["pts"]
				var fl: PackedByteArray = rd["flags"]
				var cur: Array = []
				for i in pts.size():
					var p := pts[i]
					var inside := grow.has_point(Vector2(p.x, p.z)) and not exclude.has_point(Vector2(p.x, p.z))
					if not inside or (int(fl[i]) & WorldData.V_TUNNEL) != 0:
						if cur.size() >= 2:
							runs.append({"cls": cls, "hw": float(rd["hw"]), "road": id, "pts": cur, "ins": []})
						cur = []
						continue
					if cur.is_empty() or (cur[-1] as Vector3).distance_squared_to(p) > 0.01:
						cur.append(p)
				if cur.size() >= 2:
					runs.append({"cls": cls, "hw": float(rd["hw"]), "road": id, "pts": cur, "ins": []})
	# 2) onde as vias se cruzam: o gerador traça cada rua como uma linha solta, então o ponto do
	#    cruzamento é calculado aqui e entra como nó nas duas
	var grid: Dictionary = {}            # balde -> Array de [trecho, segmento]
	for ri in runs.size():
		var rp: Array = runs[ri]["pts"]
		for i in rp.size() - 1:
			var a: Vector3 = rp[i]
			var b: Vector3 = rp[i + 1]
			for bz in range(floori(minf(a.z, b.z) / SEG_BUCKET), floori(maxf(a.z, b.z) / SEG_BUCKET) + 1):
				for bx in range(floori(minf(a.x, b.x) / SEG_BUCKET), floori(maxf(a.x, b.x) / SEG_BUCKET) + 1):
					var k := Vector2i(bx, bz)
					if not grid.has(k):
						grid[k] = []
					(grid[k] as Array).append([ri, i])
	var done: Dictionary = {}
	for k: Vector2i in grid:
		var cell: Array = grid[k]
		for x in cell.size():
			for y in range(x + 1, cell.size()):
				var s1: Array = cell[x]
				var s2: Array = cell[y]
				var r1: Dictionary = runs[int(s1[0])]
				var r2: Dictionary = runs[int(s2[0])]
				if r1["road"] == r2["road"]:
					continue
				var key := Vector4i(int(s1[0]), int(s1[1]), int(s2[0]), int(s2[1]))
				if done.has(key):
					continue
				done[key] = true
				var a1: Vector3 = r1["pts"][int(s1[1])]
				var b1: Vector3 = r1["pts"][int(s1[1]) + 1]
				var a2: Vector3 = r2["pts"][int(s2[1])]
				var b2: Vector3 = r2["pts"][int(s2[1]) + 1]
				var hit: Variant = Geometry2D.segment_intersects_segment(Vector2(a1.x, a1.z), Vector2(b1.x, b1.z), Vector2(a2.x, a2.z), Vector2(b2.x, b2.z))
				if hit == null:
					continue
				var h2: Vector2 = hit
				var t1 := Vector2(a1.x, a1.z).distance_to(h2) / maxf(Vector2(a1.x, a1.z).distance_to(Vector2(b1.x, b1.z)), 0.001)
				var t2 := Vector2(a2.x, a2.z).distance_to(h2) / maxf(Vector2(a2.x, a2.z).distance_to(Vector2(b2.x, b2.z)), 0.001)
				var y1 := lerpf(a1.y, b1.y, t1)
				var y2 := lerpf(a2.y, b2.y, t2)
				if absf(y1 - y2) > 2.5:
					continue                 # uma passa por cima da outra (ponte, viaduto)
				var at := Vector3(h2.x, (y1 + y2) * 0.5, h2.y)
				(r1["ins"] as Array).append([int(s1[1]), t1, at])
				(r2["ins"] as Array).append([int(s2[1]), t2, at])
	# 3) ponta de rua que encosta em outra sem cruzar (T): liga a ponta ao ponto mais perto dela
	var tees: Array = []                 # [ponta, ponto na outra via, classe, meia largura]
	for ri in runs.size():
		var run: Dictionary = runs[ri]
		var rp: Array = run["pts"]
		for end_i: int in [0, rp.size() - 1]:
			var e: Vector3 = rp[end_i]
			var crossed := false
			for ins: Array in run["ins"]:
				if (ins[2] as Vector3).distance_to(e) < 6.0:
					crossed = true
					break
			if crossed:
				continue
			var best_d := 1e9
			var best: Array = []
			var kb := Vector2i(floori(e.x / SEG_BUCKET), floori(e.z / SEG_BUCKET))
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					for sg: Array in grid.get(kb + Vector2i(dx, dz), []):
						var o: Dictionary = runs[int(sg[0])]
						if o["road"] == run["road"]:
							continue
						var a: Vector3 = o["pts"][int(sg[1])]
						var b: Vector3 = o["pts"][int(sg[1]) + 1]
						var ab := Vector2(b.x - a.x, b.z - a.z)
						var t := clampf(Vector2(e.x - a.x, e.z - a.z).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
						var q := a.lerp(b, t)
						var d := Vector2(q.x - e.x, q.z - e.z).length()
						if d < best_d and d <= float(o["hw"]) + T_SNAP and absf(q.y - e.y) < 2.5:
							best_d = d
							best = [int(sg[0]), int(sg[1]), t, q]
			if best.is_empty():
				continue
			# Um T assado e arredondado a milímetros pode parar antes do eixo.
			# Mesmo a menos de 40 cm é preciso partir o trecho que o recebe.
			if best_d < 0.001 and (best[2] == 0.0 or best[2] == 1.0):
				continue
			(runs[int(best[0])]["ins"] as Array).append([int(best[1]), float(best[2]), best[3]])
			tees.append([e, best[3], int(run["cls"]), float(run["hw"])])
	# 4) nós e ligações, via por via, na ordem (vértices originais + cruzamentos)
	for run: Dictionary in runs:
		var rp: Array = run["pts"]
		var ins: Array = run["ins"]
		var seq: Array = []                  # [ponto, é cruzamento]
		if ins.is_empty():
			for p: Vector3 in rp:
				seq.append([p, false])
		else:
			ins.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
			var ii := 0
			for i in rp.size():
				seq.append([rp[i], i == 0 or i == rp.size() - 1])
				while ii < ins.size() and int(ins[ii][0]) == i:
					seq.append([ins[ii][2], true])
					ii += 1
			# vértice comum colado num cruzamento sai (o trecho que chega fica reto)
			var keep: Array = []
			for i in seq.size():
				if seq[i][1]:
					keep.append(seq[i])
					continue
				var near := false
				var j := i - 1
				while j >= 0 and (seq[j][0] as Vector3).distance_to(seq[i][0]) < JUNCTION_CLEAR:
					if seq[j][1] and j > 0:
						near = true
						break
					j -= 1
				j = i + 1
				while not near and j < seq.size() and (seq[j][0] as Vector3).distance_to(seq[i][0]) < JUNCTION_CLEAR:
					if seq[j][1] and j < seq.size() - 1:
						near = true
						break
					j += 1
				if not near:
					keep.append(seq[i])
			seq = keep
		var prev := -1
		for e: Array in seq:
			var n := _node(e[0])
			if prev >= 0 and prev != n:
				_link(prev, n, int(run["cls"]), float(run["hw"]))
			prev = n
	for t: Array in tees:
		var na := _node(t[0])
		var nb := _node(t[1])
		if na != nb:
			_link(na, nb, int(t[2]), float(t[3]))
	for k: Vector2i in edge_cls:
		var cls: int = edge_cls[k]
		if cls in CAR_CLASSES:
			car_len += pos[k.x].distance_to(pos[k.y])
	var has_car: Dictionary = {}
	for k: Vector2i in edge_cls:
		if int(edge_cls[k]) in CAR_CLASSES:
			has_car[k.x] = true
			has_car[k.y] = true
	for n in has_car:
		car_nodes.append(int(n))


func _node(p: Vector3) -> int:
	var k := Vector2i(roundi(p.x / SNAP), roundi(p.z / SNAP))
	if _key.has(k):
		var first: int = _key[k]
		if absf(pos[first].y - p.y) <= 2.5:
			return first
		for other: int in _levels.get(k, []):
			if absf(pos[other].y - p.y) <= 2.5:
				return other
	var n := pos.size()
	pos.append(p)
	if _key.has(k):
		if not _levels.has(k):
			_levels[k] = []
		_levels[k].append(n)
	else:
		_key[k] = n
	astar.add_point(n, Vector2(p.x, p.z))
	foot.add_point(n, Vector2(p.x, p.z))
	var b := Vector2i(floori(p.x / BUCKET), floori(p.z / BUCKET))
	if not _bucket.has(b):
		_bucket[b] = []                    # Array comum: com PackedInt32Array o "as" copiava e o balde ficava vazio
	(_bucket[b] as Array).append(n)
	return n


func _link(a: int, b: int, cls: int, hw: float) -> void:
	var k := Vector2i(mini(a, b), maxi(a, b))
	if edge_cls.has(k) and int(edge_cls[k]) in CAR_CLASSES:
		return
	edge_cls[k] = cls
	edge_hw[k] = hw
	if cls in CAR_CLASSES:
		astar.connect_points(a, b)
	if cls in FOOT_CLASSES:
		foot.connect_points(a, b)


func cls_of(a: int, b: int) -> int:
	return int(edge_cls.get(Vector2i(mini(a, b), maxi(a, b)), -1))


func hw_of(a: int, b: int) -> float:
	return float(edge_hw.get(Vector2i(mini(a, b), maxi(a, b)), 3.0))


func nearest(p: Vector3, for_car := false, max_r := 160.0) -> int:
	var best := -1
	var bd := max_r * max_r
	var b0 := Vector2i(floori((p.x - max_r) / BUCKET), floori((p.z - max_r) / BUCKET))
	var b1 := Vector2i(floori((p.x + max_r) / BUCKET), floori((p.z + max_r) / BUCKET))
	for bz in range(b0.y, b1.y + 1):
		for bx in range(b0.x, b1.x + 1):
			var arr: Variant = _bucket.get(Vector2i(bx, bz))
			if arr == null:
				continue
			for n: int in arr:
				var g: AStar2D = astar if for_car else foot
				if g.get_point_connections(n).is_empty():
					continue
				var d := Vector2(pos[n].x - p.x, pos[n].z - p.z).length_squared()
				if d < bd:
					bd = d
					best = n
	return best


## Nós de carro a até `r` metros de `p` (pelos baldes, sem varrer o grafo inteiro).
func nodes_near(p: Vector3, r: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var b0 := Vector2i(floori((p.x - r) / BUCKET), floori((p.z - r) / BUCKET))
	var b1 := Vector2i(floori((p.x + r) / BUCKET), floori((p.z + r) / BUCKET))
	for bz in range(b0.y, b1.y + 1):
		for bx in range(b0.x, b1.x + 1):
			var arr: Variant = _bucket.get(Vector2i(bx, bz))
			if arr == null:
				continue
			for n: int in arr:
				if Vector2(pos[n].x - p.x, pos[n].z - p.z).length_squared() < r * r and not astar.get_point_connections(n).is_empty():
					out.append(n)
	return out


func walk_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	## Caminho a pé pela calçada da direita. Numa curva fecha, atravessa pelo meio do
	## cruzamento (a faixa) em vez de cortar a quina do quarteirão. Sem ligação, vai reto.
	var out := PackedVector3Array()
	var a := nearest(from)
	var b := nearest(to)
	if a < 0 or b < 0:
		out.append(to)
		return out
	var ids := _drop_loops(foot.get_id_path(a, b))
	if ids.is_empty():
		out.append(to)
		return out
	var side_pts: Array[Vector3] = []
	for i in ids.size():
		var n: int = ids[i]
		var p := pos[n]
		var dir := Vector3.ZERO
		var off := 0.0
		if i + 1 < ids.size():
			dir = pos[ids[i + 1]] - p
			off = _side(n, ids[i + 1])
		elif i > 0:
			dir = p - pos[ids[i - 1]]
			off = _side(ids[i - 1], n)
		dir.y = 0.0
		if dir.length() > 0.2:
			p += Vector3(-dir.z, 0, dir.x).normalized() * off
		side_pts.append(p)
	out.append(from)
	for i in side_pts.size():
		var p: Vector3 = side_pts[i]
		if i > 0 and i + 1 < side_pts.size():
			var vin := p - side_pts[i - 1]
			var vout := side_pts[i + 1] - p
			vin.y = 0.0
			vout.y = 0.0
			if vin.length() > 0.4 and vout.length() > 0.4 and vin.normalized().dot(vout.normalized()) < 0.72:
				out.append(p)
				var mid := pos[int(ids[i])]
				mid.y = p.y
				out.append(mid)
				continue
		if out.size() > 0 and out[out.size() - 1].distance_squared_to(p) < 0.36:
			continue
		out.append(p)
	if out[out.size() - 1].distance_squared_to(to) > 0.25:
		out.append(to)
	return out


func _drop_loops(ids: PackedInt64Array) -> PackedInt64Array:
	## Se o caminho volta a um nó já visitado, corta o laço. A* quase não faz isso; o corte
	## segura um desvio que entraria em círculo na calçada.
	var seen: Dictionary = {}
	var out := PackedInt64Array()
	for id in ids:
		if seen.has(id):
			while out.size() > 0 and int(out[out.size() - 1]) != int(id):
				seen.erase(int(out[out.size() - 1]))
				out.remove_at(out.size() - 1)
			continue
		seen[int(id)] = true
		out.append(int(id))
	return out


func _side(a: int, b: int) -> float:
	var cls := cls_of(a, b)
	if cls == 2 or cls == 9:
		return 0.0                     # viela e passarela: anda no meio
	if cls == 5 or cls == 8:
		return hw_of(a, b) + 0.6       # estrada de terra: no acostamento
	return hw_of(a, b) + 1.3           # calçada


func lane_offset(a: int, b: int) -> float:
	var cls := cls_of(a, b)
	var hw := hw_of(a, b)
	match cls:
		1:
			return hw * 0.42           # avenida: faixa da direita do lado de cá do canteiro
		4:
			return hw * 0.45
		_:
			return hw * 0.48


func car_neighbors(n: int) -> PackedInt64Array:
	return astar.get_point_connections(n)


func random_car_edge(rng: RandomNumberGenerator, near: Vector3, r0: float, r1: float) -> Vector2i:
	## Uma aresta de carro a uma distância entre r0 e r1 de "near" (para nascer fora da vista).
	if car_nodes.is_empty():
		return Vector2i(-1, -1)
	for tries in 40:
		var n: int = car_nodes[rng.randi() % car_nodes.size()]
		var d := Vector2(pos[n].x - near.x, pos[n].z - near.z).length()
		if d < r0 or d > r1:
			continue
		var nb := astar.get_point_connections(n)
		if nb.is_empty():
			continue
		return Vector2i(n, nb[rng.randi() % nb.size()])
	return Vector2i(-1, -1)
