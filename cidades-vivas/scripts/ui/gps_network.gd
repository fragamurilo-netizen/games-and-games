extends RefCounted
## Grafo compacto de Costa Verde. O carregamento e as buscas são serializados
## em uma tarefa de fundo. Nenhum objeto da cena é consultado pelo trabalhador.
const FWD := 16
const BACK := 32
const WALK := 64
const FERRY := 10
const RANGE := 220.0

var xyz := PackedVector3Array()
var edges := PackedInt32Array()
var keys := PackedInt32Array()
var offsets := PackedInt32Array()
var ids := PackedInt32Array()
var car := PackedInt32Array()
var walk := PackedInt32Array()
var graph: AStar2D
var walking := false
var result := {}
var task := -1


func request(start: Vector3, target: Vector3, foot: bool) -> void:
	if task == -1:
		task = WorkerThreadPool.add_task(_work.bind(start, target, foot), false, "GPS")


func _work(start: Vector3, target: Vector3, foot: bool) -> void:
	result = solve(start, target, foot)
	result.merge({"from": start, "target": target, "foot": foot})


func poll() -> Dictionary:
	if task == -1 or not WorkerThreadPool.is_task_completed(task):
		return {}
	finish()
	return result


func finish() -> void:
	if task != -1:
		WorkerThreadPool.wait_for_task_completion(task)
		task = -1


func load_data() -> bool:
	var bytes := FileAccess.get_file_as_bytes("res://data/world/gps.dat")
	if bytes.size() < 20 or bytes.slice(0, 4).get_string_from_ascii() != "CVG1":
		return false
	var n := bytes.decode_u32(4)
	var m := bytes.decode_u32(8)
	var k := bytes.decode_u32(12)
	var count := bytes.decode_u32(16)
	if bytes.size() != 24 + 20 * n + 12 * m + 8 * k + 4 * count:
		return false
	var off := 20 + 12 * n
	var pts := bytes.slice(20, off).to_float32_array()
	xyz.resize(n)
	for i in n:
		xyz[i] = Vector3(pts[i*3], pts[i*3+1], pts[i*3+2])
	edges = bytes.slice(off, off + m * 12).to_int32_array()
	off += m * 12
	keys = bytes.slice(off, off + k * 4).to_int32_array()
	off += k * 4
	offsets = bytes.slice(off, off + (k + 1) * 4).to_int32_array()
	off += (k + 1) * 4
	ids = bytes.slice(off, off + 4 * count).to_int32_array()
	off += 4 * count
	car = bytes.slice(off, off + 4 * n).to_int32_array()
	walk = bytes.slice(off + 4 * n).to_int32_array()
	return true


func _build(foot: bool) -> void:
	walking = foot
	graph = AStar2D.new()
	graph.reserve_space(xyz.size() + 2)
	var mask := WALK if foot else FWD | BACK
	for i in range(0, edges.size(), 3):
		var meta := edges[i+2]
		if not meta & mask:
			continue
		var a := edges[i]
		var b := edges[i+1]
		if not graph.has_point(a):
			graph.add_point(a, _flat(xyz[a]))
		if not graph.has_point(b):
			graph.add_point(b, _flat(xyz[b]))
		if foot or (meta & (FWD | BACK)) == (FWD | BACK):
			graph.connect_points(a, b)
		elif meta & FWD:
			graph.connect_points(a, b, false)
		else:
			graph.connect_points(b, a, false)


static func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


## Projeta no segmento, não no cruzamento mais próximo. Mantém um candidato
## por componente conexa, para não prender a rota numa rua isolada do bairro.
func _snap(p: Vector3, foot: bool, height: bool) -> Dictionary:
	var found := {}
	var center := _flat(p)
	var components := walk if foot else car
	var mask := WALK if foot else FWD | BACK
	var seen := {}
	for z in range(floori((p.z - RANGE)/96), floori((p.z + RANGE)/96)+1):
		for x in range(floori((p.x - RANGE)/96), floori((p.x + RANGE)/96)+1):
			var key := x + z*4096
			var b := keys.bsearch(key)
			if b >= keys.size() or keys[b] != key:
				continue
			for j in range(offsets[b], offsets[b+1]):
				var i := ids[j] * 3
				if seen.has(i) or not edges[i+2] & mask:
					continue
				seen[i] = true
				var a := xyz[edges[i]]
				var v := xyz[edges[i+1]]
				var dir := _flat(v - a)
				var t := clampf((center - _flat(a)).dot(dir) / maxf(dir.length_squared(), 0.001), 0, 1)
				var q := a.lerp(v, t)
				var dist := center.distance_squared_to(_flat(q))
				if height:
					dist += minf(900.0, (q.y - p.y) * (q.y - p.y) * 2.0)
				var group := components[edges[i]]
				if dist <= RANGE*RANGE and (not found.has(group) or dist < found[group].dist):
					found[group] = {"dist": dist, "point": q, "edge": i, "t": t}
	return found


func _attach(id: int, item: Dictionary, start: bool) -> void:
	var i: int = item.edge
	var meta := edges[i+2]
	graph.add_point(id, _flat(item.point))
	for j in 2:
		var end := edges[i+j]
		var allowed := FWD if (j == 1) == start else BACK
		if walking or meta & allowed or absf(float(j) - item.t) < 0.0001:
			graph.connect_points(id if start else end, end if start else id, false)


func _meta(a: int, b: int) -> int:
	var p := xyz[a]
	var key := floori(p.x/96.0) + 4096 * floori(p.z/96.0)
	var at := keys.bsearch(key)
	if at < keys.size() and keys[at] == key:
		for j in range(offsets[at], offsets[at+1]):
			var i := ids[j] * 3
			if (edges[i] == a and edges[i+1] == b) or (edges[i] == b and edges[i+1] == a):
				return edges[i+2]
	# Só os embarques não pertencem a células de via.
	for i in range(edges.size()-3, -1, -3):
		if (edges[i+2] & 15) != FERRY:
			break
		if (edges[i] == a and edges[i+1] == b) or (edges[i] == b and edges[i+1] == a):
			return edges[i+2]
	return 0


func solve(start: Vector3, target: Vector3, foot: bool) -> Dictionary:
	if xyz.is_empty() and not load_data():
		return {}
	var starts := _snap(start, foot, start.y != 0.0)
	var ends := _snap(target, foot, target.y != 0.0)
	var best := INF
	var chosen := -1
	for key: int in starts:
		if ends.has(key):
			var score: float = starts[key].dist + ends[key].dist
			if score < best:
				best = score
				chosen = key
	if chosen < 0:
		return {}
	if graph == null or walking != foot:
		_build(foot)
	var s: Dictionary = starts[chosen]
	var t: Dictionary = ends[chosen]
	var n := xyz.size()
	_attach(n, s, true)
	_attach(n+1, t, false)
	if s.edge == t.edge and (foot or edges[s.edge+2] & (FWD if s.t <= t.t else BACK)):
		graph.connect_points(n, n+1, false)
	var path := graph.get_id_path(n, n+1)
	graph.remove_point(n)
	graph.remove_point(n+1)
	if path.is_empty():
		return {}
	var line := PackedVector3Array([s.point])
	var info := PackedInt32Array()
	for j in range(1, path.size()):
		var a := path[j-1]
		var b := path[j]
		var p: Vector3 = t.point if b == n+1 else xyz[b]
		if _flat(line[-1]).distance_squared_to(_flat(p)) < 0.0025:
			continue
		line.append(p)
		info.append(edges[s.edge+2] if a == n else (edges[t.edge+2] if b == n+1 else _meta(a, b)))
	var left := PackedFloat32Array()
	left.resize(line.size())
	left[-1] = _flat(target - line[-1]).length()
	for j in range(line.size()-2, -1, -1):
		left[j] = left[j+1] + _flat(line[j] - line[j+1]).length()
	return {"line": line, "left": left, "info": info}
