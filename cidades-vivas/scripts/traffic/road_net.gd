class_name RoadNet
extends RefCounted
## Malha viária a partir das "ruas" da cidade: acha os cruzamentos, corta as ruas em trechos, cria
## as faixas (mão dupla, mão única, canteiro, estacionamento) e as conversões dentro de cada
## cruzamento (reto, direita, esquerda) como curvas. Tudo vira "arestas" (faixa ou conversão) com
## uma polilinha; os veículos andam por elas. Também sabe os semáforos (fases por eixo com onda
## verde), as preferenciais e os conflitos entre conversões, e acha caminhos (A*).
## Mão de direção: brasileira (dirige-se pela direita).

const SAMPLE := 1.5

class Road:
	var id := ""
	var name := ""
	var a := Vector2.ZERO
	var b := Vector2.ZERO
	var axis := 0                 # 0 = ao longo de X, 1 = ao longo de Z
	var fwd := 1
	var back := 1
	var lw := 3.3
	var median := 0.0
	var park := 0.0
	var sidewalk := 3.0
	var half := 4.0
	var speed := 13.9
	var lights := false
	var prio := 1
	var def: Dictionary = {}
	var inters: Array = []        # ids dos cruzamentos, ordenados ao longo da rua

	func dir() -> Vector2:
		return (b - a).normalized()

	func t_of(p: Vector2) -> float:
		return (p - a).dot(dir())

	func lane_offset(direction: int, i: int) -> float:
		## Deslocamento lateral (para a direita do sentido) do centro da faixa i (0 = mais à esquerda).
		var n := fwd if direction > 0 else back
		var other := back if direction > 0 else fwd
		var base := median * 0.5 if other > 0 else -n * lw * 0.5
		return base + (i + 0.5) * lw


class Inter:
	var id := 0
	var pos := Vector2.ZERO
	var half := Vector2.ZERO      # meia largura em x e em z
	var roads: Array = []         # ids de rua
	var lights := false
	var offset := 0.0             # defasagem do ciclo (onda verde)
	var stop_axes: Array = []     # eixos que têm "PARE"
	var occupants: Dictionary = {} # veículo (instance id) -> aresta
	var conns: Array = []

	func rect() -> Rect2:
		return Rect2(pos - half, half * 2.0)


class Edge:
	var id := 0
	var kind := 0                 # 0 faixa, 1 conversão
	var pts := PackedVector3Array()
	var cum := PackedFloat32Array()
	var length := 0.0
	var road := ""
	var direction := 1
	var lane := 0
	var lanes_here := 1
	var from_inter := -1
	var to_inter := -1            # faixa: cruzamento no fim; conversão: o próprio cruzamento
	var inter := -1
	var next: Array = []
	var prev: Array = []
	var speed := 13.9
	var turn := ""                # conversão: reto, direita, esquerda
	var axis := 0                 # eixo de quem chega (para o semáforo)
	var conflicts: Dictionary = {}
	var siblings: Array = []      # faixas paralelas do mesmo trecho e sentido (troca de faixa)
	var entry := false            # começa na borda do mapa
	var exit := false             # termina na borda do mapa
	var vehicles: Array = []

	func point_at(s: float) -> Vector3:
		s = clampf(s, 0.0, length)
		var i := cum.bsearch(s)
		if i <= 0:
			return pts[0]
		if i >= pts.size():
			return pts[pts.size() - 1]
		var seg := cum[i] - cum[i - 1]
		var t := (s - cum[i - 1]) / seg if seg > 0.0 else 0.0
		return pts[i - 1].lerp(pts[i], t)

	func tangent_at(s: float) -> Vector3:
		s = clampf(s, 0.0, length)
		var i := clampi(cum.bsearch(s), 1, pts.size() - 1)
		return (pts[i] - pts[i - 1]).normalized()


var roads: Dictionary = {}
var inters: Array = []
var edges: Array = []
var lanes_by_road: Dictionary = {}     # road id -> Array[edge id]
var entries: Array = []
var exits: Array = []
var green := 18.0
var yellow := 3.0
var all_red := 2.0
var bounds := Rect2()


func build(city: Dictionary) -> void:
	var tr: Dictionary = city.get("transito", {})
	green = float(tr.get("verde", 18.0))
	yellow = float(tr.get("amarelo", 3.0))
	all_red = float(tr.get("vermelho_total", 2.0))
	for rd in city.get("ruas", []):
		var r := Road.new()
		r.def = rd
		r.id = rd["id"]
		r.name = rd.get("nome", r.id)
		r.a = Vector2(rd["de"][0], rd["de"][1])
		r.b = Vector2(rd["ate"][0], rd["ate"][1])
		r.axis = 0 if absf(r.b.x - r.a.x) > absf(r.b.y - r.a.y) else 1
		r.fwd = int(rd["faixas"][0])
		r.back = int(rd["faixas"][1])
		r.lw = float(rd.get("largura_faixa", 3.3))
		r.median = float(rd.get("canteiro", 0.0))
		r.park = float(rd.get("estacionamento", 0.0))
		r.sidewalk = float(rd.get("calcada", 3.0))
		r.speed = float(rd.get("velocidade", 13.9))
		r.lights = rd.get("semaforo", false)
		r.prio = int(rd.get("prioridade", 1))
		r.half = ((r.fwd + r.back) * r.lw + r.median + 2.0 * r.park) * 0.5
		roads[r.id] = r
		bounds = Rect2(r.a, Vector2.ZERO) if roads.size() == 1 else bounds
		bounds = bounds.expand(r.a).expand(r.b)
	_find_intersections()
	_build_lanes()
	_build_connectors()
	_compute_conflicts()
	_setup_control()


func _find_intersections() -> void:
	var ids := roads.keys()
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			var r1: Road = roads[ids[i]]
			var r2: Road = roads[ids[j]]
			if r1.axis == r2.axis:
				continue
			var h: Road = r1 if r1.axis == 0 else r2
			var v: Road = r2 if r1.axis == 0 else r1
			var p := Vector2(v.a.x, h.a.y)
			var hx0 := minf(h.a.x, h.b.x) - 0.01
			var hx1 := maxf(h.a.x, h.b.x) + 0.01
			var vz0 := minf(v.a.y, v.b.y) - 0.01
			var vz1 := maxf(v.a.y, v.b.y) + 0.01
			if p.x < hx0 or p.x > hx1 or p.y < vz0 or p.y > vz1:
				continue
			var it := Inter.new()
			it.id = inters.size()
			it.pos = p
			it.half = Vector2(v.half, h.half)
			it.roads = [h.id, v.id]
			inters.append(it)
			h.inters.append(it.id)
			v.inters.append(it.id)
	for r: Road in roads.values():
		r.inters.sort_custom(func(x: int, y: int) -> bool: return r.t_of(inters[x].pos) < r.t_of(inters[y].pos))


func _along_half(it: Inter, r: Road) -> float:
	return it.half.x if r.axis == 0 else it.half.y


func _build_lanes() -> void:
	for r: Road in roads.values():
		lanes_by_road[r.id] = []
		var length := r.a.distance_to(r.b)
		# pontos de corte: [t_ini, t_fim, inter_ini, inter_fim]
		var cuts: Array = []
		var t := 0.0
		var prev_i := -1
		for ii in r.inters:
			var it: Inter = inters[ii]
			var tc := r.t_of(it.pos)
			var t_end := tc - _along_half(it, r)
			if t_end - t > 0.5:
				cuts.append([t, t_end, prev_i, ii])
			t = tc + _along_half(it, r)
			prev_i = ii
		if length - t > 0.5:
			cuts.append([t, length, prev_i, -1])
		var d := r.dir()
		var right := Vector2(-d.y, d.x)  # direita de quem anda em +d (x->z: (1,0) -> (0,1))
		for c in cuts:
			for direction: int in [1, -1]:
				var n := r.fwd if direction > 0 else r.back
				var group: Array = []
				for li in n:
					var off := r.lane_offset(direction, li)
					var side := right * direction
					var p0 := r.a + d * float(c[0]) + side * off
					var p1 := r.a + d * float(c[1]) + side * off
					var e := Edge.new()
					e.kind = 0
					e.road = r.id
					e.direction = direction
					e.lane = li
					e.lanes_here = n
					e.speed = r.speed
					e.axis = r.axis
					if direction > 0:
						e.pts = _line(p0, p1)
						e.from_inter = c[2]
						e.to_inter = c[3]
						e.entry = c[2] == -1 and float(c[0]) < 0.6
						e.exit = c[3] == -1
					else:
						e.pts = _line(p1, p0)
						e.from_inter = c[3]
						e.to_inter = c[2]
						e.entry = c[3] == -1
						e.exit = c[2] == -1 and float(c[0]) < 0.6
					_finish(e)
					group.append(e)
					lanes_by_road[r.id].append(e.id)
					if e.entry:
						entries.append(e.id)
					if e.exit:
						exits.append(e.id)
				for e1: Edge in group:
					for e2: Edge in group:
						if e1 != e2 and absi(e1.lane - e2.lane) == 1:
							e1.siblings.append(e2.id)


func _line(a: Vector2, b: Vector2) -> PackedVector3Array:
	var out := PackedVector3Array()
	var n := maxi(1, int(ceil(a.distance_to(b) / 12.0)))
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		out.append(Vector3(p.x, 0.0, p.y))
	return out


func _finish(e: Edge) -> void:
	e.id = edges.size()
	e.cum.resize(e.pts.size())
	var acc := 0.0
	for i in e.pts.size():
		if i > 0:
			acc += e.pts[i].distance_to(e.pts[i - 1])
		e.cum[i] = acc
	e.length = acc
	edges.append(e)


func _build_connectors() -> void:
	for it: Inter in inters:
		var ins: Array = []
		var outs: Array = []
		for e: Edge in edges:
			if e.kind != 0:
				continue
			if e.to_inter == it.id:
				ins.append(e)
			if e.from_inter == it.id:
				outs.append(e)
		for a: Edge in ins:
			var da := a.tangent_at(a.length)
			for b: Edge in outs:
				var db := b.tangent_at(0.0)
				var dot := da.dot(db)
				if dot < -0.5:
					continue   # sem retorno
				var turn := "reto"
				if dot < 0.5:
					var cr := da.x * db.z - da.z * db.x
					turn = "direita" if cr > 0.0 else "esquerda"
				if not _lanes_match(a, b, turn):
					continue
				var c := Edge.new()
				c.kind = 1
				c.inter = it.id
				c.from_inter = it.id
				c.to_inter = it.id
				c.turn = turn
				c.axis = roads[a.road].axis
				c.road = a.road
				c.direction = a.direction
				c.speed = 13.0 if turn == "reto" else (6.0 if turn == "direita" else 7.5)
				var p0 := a.pts[a.pts.size() - 1]
				var p3 := b.pts[0]
				if turn == "reto":
					c.pts = PackedVector3Array([p0, p3])
				else:
					var k := p0.distance_to(p3) * 0.5
					c.pts = _bezier(p0, p0 + da * k, p3 - db * k, p3, 10)
				_finish(c)
				a.next.append(c.id)
				c.prev.append(a.id)
				c.next.append(b.id)
				b.prev.append(c.id)
				it.conns.append(c.id)


func _lanes_match(a: Edge, b: Edge, turn: String) -> bool:
	match turn:
		"reto":
			return mini(a.lane, b.lanes_here - 1) == b.lane or (a.lane >= b.lanes_here and b.lane == b.lanes_here - 1)
		"direita":
			return a.lane == a.lanes_here - 1 and b.lane == b.lanes_here - 1
		"esquerda":
			return a.lane == 0 and b.lane == 0
	return false


func _bezier(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, n: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in n + 1:
		var t := float(i) / n
		var u := 1.0 - t
		out.append(p0 * u * u * u + p1 * 3.0 * u * u * t + p2 * 3.0 * u * t * t + p3 * t * t * t)
	return out


func _compute_conflicts() -> void:
	for it: Inter in inters:
		for i in it.conns.size():
			for j in range(i + 1, it.conns.size()):
				var a: Edge = edges[it.conns[i]]
				var b: Edge = edges[it.conns[j]]
				if a.prev[0] == b.prev[0]:
					continue  # mesma faixa de entrada: um atrás do outro
				var hit: bool = a.next[0] == b.next[0] or _polys_cross(a.pts, b.pts)
				if hit:
					a.conflicts[b.id] = true
					b.conflicts[a.id] = true


func _polys_cross(p: PackedVector3Array, q: PackedVector3Array) -> bool:
	for i in range(1, p.size()):
		var a0 := Vector2(p[i - 1].x, p[i - 1].z)
		var a1 := Vector2(p[i].x, p[i].z)
		for j in range(1, q.size()):
			var b0 := Vector2(q[j - 1].x, q[j - 1].z)
			var b1 := Vector2(q[j].x, q[j].z)
			if Geometry2D.segment_intersects_segment(a0, a1, b0, b1) != null:
				return true
	return false


func _setup_control() -> void:
	for it: Inter in inters:
		var h: Road = roads[it.roads[0]]
		var v: Road = roads[it.roads[1]]
		it.lights = h.lights or v.lights
		# onda verde ao longo da via com semáforo (eixo X)
		it.offset = fposmod(it.pos.x / 13.0, cycle())
		if not it.lights:
			if h.prio > v.prio:
				it.stop_axes = [1]
			elif v.prio > h.prio:
				it.stop_axes = [0]
			else:
				it.stop_axes = [0, 1]


func cycle() -> float:
	return 2.0 * (green + yellow + all_red)


func signal_state(it: Inter, axis: int, time: float) -> int:
	## 0 verde, 1 amarelo, 2 vermelho (para quem chega pelo eixo dado).
	if not it.lights:
		return 0
	var t := fposmod(time + it.offset, cycle())
	var phase_len := green + yellow + all_red
	var mine := 0 if axis == 0 else 1
	var ph := 0 if t < phase_len else 1
	var tt := t - ph * phase_len
	if ph != mine:
		return 2
	if tt < green:
		return 0
	if tt < green + yellow:
		return 1
	return 2


func nearest_lane(p: Vector3, max_d := 30.0, direction_hint := Vector3.ZERO) -> Array:
	## [edge id, s] da faixa mais próxima de p (só faixas, não conversões).
	var best := -1
	var best_s := 0.0
	var best_d := max_d
	for e: Edge in edges:
		if e.kind != 0:
			continue
		var a := e.pts[0]
		var b := e.pts[e.pts.size() - 1]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
		var q := a + ab * t
		var d := Vector2(p.x - q.x, p.z - q.z).length()
		if direction_hint != Vector3.ZERO and ab.normalized().dot(direction_hint) < 0.3:
			d += 6.0
		if d < best_d:
			best_d = d
			best = e.id
			best_s = t * e.length
	return [best, best_s]


func find_path(from_edge: int, to_edge: int) -> Array:
	## A* entre arestas (custo = comprimento / velocidade, com pena para conversão à esquerda).
	if from_edge < 0 or to_edge < 0:
		return []
	if from_edge == to_edge:
		return [from_edge]
	var goal: Edge = edges[to_edge]
	var gpos := goal.pts[0]
	var open := {from_edge: true}
	var came := {}
	var g := {from_edge: 0.0}
	var f := {from_edge: 0.0}
	var guard := 0
	while not open.is_empty() and guard < 20000:
		guard += 1
		var cur := -1
		var cf := INF
		for k in open:
			if f[k] < cf:
				cf = f[k]
				cur = k
		if cur == to_edge:
			var path := [cur]
			while came.has(cur):
				cur = came[cur]
				path.push_front(cur)
			return path
		open.erase(cur)
		var ce: Edge = edges[cur]
		var prev_was_change: bool = came.has(cur) and (edges[came[cur]] as Edge).siblings.has(cur)
		var cand: Array = ce.next.duplicate()
		if not prev_was_change:
			cand.append_array(ce.siblings)
		for nx in cand:
			var ne: Edge = edges[nx]
			var cost := ne.length / maxf(ne.speed, 1.0)
			if ne.turn == "esquerda":
				cost += 6.0
			if ce.siblings.has(nx):
				cost = 4.0 + ce.length * 0.02
			var ng: float = g[cur] + cost
			if not g.has(nx) or ng < g[nx]:
				g[nx] = ng
				came[nx] = cur
				var np := ne.pts[ne.pts.size() - 1]
				f[nx] = ng + np.distance_to(gpos) / 17.0
				open[nx] = true
	return []


func edge_near_point(p: Vector2) -> int:
	var r := nearest_lane(Vector3(p.x, 0, p.y), 60.0)
	return r[0]


func route_through(points: Array) -> Array:
	## Caminho que começa na entrada mais próxima do 1º ponto e passa pelos cruzamentos/saídas dos
	## demais (usado nas linhas de ônibus).
	if points.size() < 2:
		return []
	var p0 := Vector2(points[0][0], points[0][1])
	var p1 := Vector2(points[1][0], points[1][1])
	var start := _best_edge_towards(p0, p1, true)
	if start < 0:
		return []
	var path := [start]
	for i in range(1, points.size()):
		var target := Vector2(points[i][0], points[i][1])
		var nxt: Vector2 = Vector2(points[i + 1][0], points[i + 1][1]) if i + 1 < points.size() else target + (target - Vector2(points[i - 1][0], points[i - 1][1])).normalized() * 10.0
		var goal := _best_edge_towards(target, nxt, i == points.size() - 1)
		if goal < 0:
			return []
		var seg := find_path(path[path.size() - 1], goal)
		if seg.is_empty():
			push_warning("linha sem caminho até %s" % [target])
			return []
		seg.pop_front()
		path.append_array(seg)
	return path


func _best_edge_towards(p: Vector2, toward: Vector2, at_point: bool) -> int:
	## Faixa que sai de perto de p na direção de toward (ou que chega em p, se at_point e for saída).
	var dir := (toward - p).normalized()
	var best := -1
	var best_d := 1e9
	for e: Edge in edges:
		if e.kind != 0 or e.lane != e.lanes_here - 1:
			continue
		var a := Vector2(e.pts[0].x, e.pts[0].z)
		var b := Vector2(e.pts[e.pts.size() - 1].x, e.pts[e.pts.size() - 1].z)
		if (b - a).normalized().dot(dir) < 0.7:
			continue
		var d := a.distance_to(p)
		if at_point and e.exit:
			d = minf(d, b.distance_to(p))
		if d < best_d:
			best_d = d
			best = e.id
	return best


func inter_at(p: Vector3) -> int:
	for it: Inter in inters:
		if it.rect().grow(0.5).has_point(Vector2(p.x, p.z)):
			return it.id
	return -1


func on_road(p: Vector3) -> bool:
	for r: Road in roads.values():
		var rect := Rect2(r.a, r.b - r.a).abs().grow_individual(r.half if r.axis == 1 else 0.0, r.half if r.axis == 0 else 0.0, r.half if r.axis == 1 else 0.0, r.half if r.axis == 0 else 0.0)
		if rect.has_point(Vector2(p.x, p.z)):
			return true
	return false


func road_rect(r: Road) -> Rect2:
	var rect := Rect2(r.a, r.b - r.a).abs()
	if r.axis == 0:
		return rect.grow_individual(0, r.half, 0, r.half)
	return rect.grow_individual(r.half, 0, r.half, 0)
