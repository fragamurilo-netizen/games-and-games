class_name StreetGraph
extends RefCounted
## Grafo das vias geradas de um pedaço do estado (várias células em volta do jogador). Serve para
## quem anda a pé (as duas calçadas e os recuos das esquinas) e para os carros (faixa da direita,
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
var _access_cache: Dictionary = {}      # portas repetidas das famílias, só até a troca de grafo
var _foot_edges: Dictionary = {}        # trechos por quadra, inclusive no meio de ruas longas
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
					# A ponta marcada no asfalto existe dentro da margem da área inicial.
					# Preserve só esse vértice, sem criar atalhos entre ruas próximas.
					var xy := Vector2(p.x, p.z)
					var linked_end := cls == WorldData.AVENIDA and (i == 0 or i == pts.size() - 1) and (int(fl[i]) & WorldData.V_LINK) != 0
					var inside := grow.has_point(xy) and (not exclude.has_point(xy) or (linked_end and not exclude.grow(-12.0).has_point(xy)))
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
		var lo := pos[a].min(pos[b])
		var hi := pos[a].max(pos[b])
		for z in range(floori(lo.z / BUCKET), floori(hi.z / BUCKET) + 1):
			for x in range(floori(lo.x / BUCKET), floori(hi.x / BUCKET) + 1):
				var bin := Vector2i(x, z)
				if not _foot_edges.has(bin):
					_foot_edges[bin] = []
				_foot_edges[bin].append(k)


func cls_of(a: int, b: int) -> int:
	return int(edge_cls.get(Vector2i(mini(a, b), maxi(a, b)), -1))


func hw_of(a: int, b: int) -> float:
	return float(edge_hw.get(Vector2i(mini(a, b), maxi(a, b)), 3.0))


func nearest(p: Vector3, for_car := false, max_r := 160.0, height_limit := INF) -> int:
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
				if absf(pos[n].y - p.y) > height_limit or g.get_point_connections(n).is_empty():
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


## Projeta a porta na calçada do mesmo lado. Só procurar o nó mais próximo
## levava a pessoa até o meio do cruzamento até para visitar o vizinho.
func _access(p: Vector3) -> Dictionary:
	if _access_cache.has(p):
		return _access_cache[p]
	var best := {}
	var score := INF
	var origin := Vector2i(floori(p.x / BUCKET), floori(p.z / BUCKET))
	for radius: int in [1, 5]:
		for z in range(origin.y - radius, origin.y + radius + 1):
			for x in range(origin.x - radius, origin.x + radius + 1):
				var edges: Variant = _foot_edges.get(Vector2i(x, z))
				if edges == null:
					continue
				for edge: Vector2i in edges:
					var a := pos[edge.x]
					var d := pos[edge.y] - a
					var ab := Vector3(d.x, 0.0, d.z)
					var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
					var center := a + d * t
					var normal := LaneNet.right_of(ab.normalized())
					var side := -1.0 if (p - center).dot(normal) < 0 else 1.0
					var pt := center + normal * _side(edge.x, edge.y) * side
					var cost := pt.distance_squared_to(p)
					if cost < score:
						score = cost
						best = {"edge": edge, "point": pt, "center": center, "node": edge.x if t < 0.5 else edge.y}
		if score < BUCKET * BUCKET:
			break
	if _access_cache.size() >= 2048:
		_access_cache.clear()
	_access_cache[p] = best
	return best


static func _append_walk(out: PackedVector3Array, point: Vector3) -> void:
	if out.is_empty() or out[-1].distance_squared_to(point) > 0.0225:
		out.append(point)


func _walk_dir(a: int, b: int) -> Vector3:
	var d := pos[b] - pos[a]
	return Vector3(d.x, 0.0, d.z).normalized()


func walk_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var first := _access(from)
	var last := _access(to)
	if first.is_empty() or last.is_empty():
		return PackedVector3Array([to])
	var out := PackedVector3Array([from])
	var s: Vector3 = first.point
	var e: Vector3 = last.point
	_append_walk(out, s)
	if first.edge == last.edge:
		# Na mesma quadra, atravessa perpendicularmente em vez de andar
		# em diagonal pelo asfalto. Não volta para a esquina já passada.
		var off: Vector3 = s - first.center
		if off.dot(e - last.center) < 0.0:
			_append_walk(out, last.center + off)
	else:
		var ids := foot.get_id_path(first.node, last.node)
		if ids.is_empty():
			return PackedVector3Array([to])
		# Inclui as duas meias quadras sem alterar a malha de A* compartilhada.
		var a: int = first.edge.x if first.edge.y == ids[0] else first.edge.y
		var b: int = last.edge.x if last.edge.y == ids[-1] else last.edge.y
		if ids.size() < 2 or ids[1] != a:
			ids.insert(0, a)
		if ids.size() < 2 or ids[-2] != b:
			ids.append(b)
		var side := -1.0 if (s - first.center).dot(LaneNet.right_of(_walk_dir(ids[0], ids[1]))) < 0 else 1.0
		for i in range(1, ids.size() - 1):
			var prev := ids[i - 1]
			var n := ids[i]
			var nxt := ids[i + 1]
			var incoming := _walk_dir(prev, n)
			var outgoing := _walk_dir(n, nxt)
			var u := LaneNet.right_of(incoming)
			var v := LaneNet.right_of(outgoing)
			var wi := _side(prev, n)
			var wo := _side(n, nxt)
			var side_out := side
			if i == ids.size() - 2 and wo > 0.0:
				side_out = -1.0 if (e - last.center).dot(v) < 0 else 1.0
			var center := pos[n]
			var entry := center + u * wi * side
			var exit := center + v * wo * side_out
			var front := incoming.dot(outgoing)
			var junction := astar.get_point_connections(n).size() >= 3
			# A faixa pintada começa a 90 cm da outra via. Guarde os dois
			# meios-fios para olhar os carros antes de dar o primeiro passo.
			if junction or front < 0.8 or side != side_out:
				var width := maxf(wi, wo)
				if junction:
					for m in astar.get_point_connections(n):
						width = maxf(width, hw_of(n, m) + 1.3)
				var approach := minf(width, pos[prev].distance_to(center) * 0.47)
				var departure := minf(width, pos[nxt].distance_to(center) * 0.47)
				if i == 1:
					approach = minf(approach, maxf(0.0, (center - s).dot(incoming)))
				if i == ids.size() - 2:
					departure = minf(departure, maxf(0.0, (e - center).dot(outgoing)))
				_append_walk(out, entry - incoming * approach)
				if absf(front) < 0.8:
					# Interseção das calçadas prolongadas. Numa curva interna
					# a pessoa contorna a quina. Na externa, cruza em L.
					var turn := (exit - entry).dot(incoming - outgoing * front) / (1.0 - front * front)
					_append_walk(out, entry + incoming * clampf(turn, -approach, width * 1.4))
				elif side != side_out:
					_append_walk(out, center + u * wi * side_out - incoming * approach)
				_append_walk(out, exit + outgoing * departure)
			else:
				_append_walk(out, (entry + exit) * 0.5)
			side = side_out
	_append_walk(out, e)
	_append_walk(out, to)
	out[-1] = to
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
