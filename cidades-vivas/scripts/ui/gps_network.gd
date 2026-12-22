extends RefCounted
## Grafo compacto de Costa Verde. O carregamento e as buscas são serializados
## em uma tarefa de fundo. Nenhum objeto da cena é consultado pelo trabalhador.
##
## De carro a rota é a mais rápida, não a mais curta: cada via vale o tempo de passar por ela
## (rua 40 km/h, avenida 60, rodovia 90/110, terra 30), cada cruzamento custa a espera média
## (sinal, PARE, conversão), dar meia-volta logo na saída custa caro e os trechos com trânsito
## parado (retrato tirado na hora do pedido) ficam mais lentos. A pé vale a distância.
const FWD := 16
const BACK := 32
const WALK := 64
const JUNCTION := 128   ## na resposta: o ponto final do trecho é um cruzamento (3 ou mais braços)
const FERRY := 10
const RANGE := 220.0
## velocidade de cálculo por classe de via (m/s); a mais alta mede o custo em "metros de rodovia"
const SPEED := [11.1, 16.7, 4.0, 25.0, 30.5, 8.3, 8.0, 8.0, 13.9, 4.0, 4.0]
const V_MAX := 30.5
## espera média num cruzamento (s) por classe da via em que se chega
const JUNCTION_WAIT := [5.0, 3.5, 2.0, 0.0, 0.0, 3.0, 0.0, 0.0, 3.0, 2.0, 0.0]
const UTURN_WAIT := 25.0      ## meia-volta logo na saída (s)
const FERRY_WAIT := 300.0     ## espera média pela balsa (s)
const WALK_SPEED := 3.5        ## a pé o jogador anda e corre (Player.WALK 1,55, RUN 4,4)
const JAM_CELL := 24.0


## A* com custo por trecho (o AStar2D só sabe distância); a heurística continua a distância,
## que nunca passa do custo porque o custo é medido na velocidade da via mais rápida.
## Guarda os dados do custo consigo (sem apontar de volta para a rede, que o dono dela solta).
class TimedGraph extends AStar2D:
	var walking := false
	var degree := PackedInt32Array()
	var meta_of: Dictionary = {}     # a << 20 | b -> meta do trecho (os dois sentidos)
	var behind := -1                 # ponta do trecho de saída que fica atrás do carro
	var start_id := -1
	var jam: Dictionary = {}         # célula de JAM_CELL m -> segundos a mais por metro

	func _compute_cost(a: int, b: int) -> float:
		var pa := get_point_position(a)
		var pb := get_point_position(b)
		var d := pa.distance_to(pb)
		if walking:
			return d
		var meta: int = meta_of.get(a << 20 | b, 0)
		var cls := meta & 15
		if cls >= SPEED.size():
			cls = 0
		var t: float = d / SPEED[cls]
		if cls == FERRY:
			t += FERRY_WAIT
		elif degree[b] >= 3:
			t += JUNCTION_WAIT[cls]
		if a == start_id and b == behind:
			t += UTURN_WAIT
		if not jam.is_empty():
			var slow: float = jam.get(Vector2i(((pa + pb) * 0.5 / JAM_CELL).floor()), 0.0)
			t += d * slow
		return t * V_MAX


var xyz := PackedVector3Array()
var edges := PackedInt32Array()
var keys := PackedInt32Array()
var offsets := PackedInt32Array()
var ids := PackedInt32Array()
var car := PackedInt32Array()
var walk := PackedInt32Array()
var graph: TimedGraph
var walking := false
var result := {}
var task := -1


## heading: para onde o carro aponta (x, z); jam: [[posição x z, lentidão 0..1], ...] tirado do
## trânsito na hora (vazio = sem trânsito conhecido). Os dois só valem de carro.
func request(start: Vector3, target: Vector3, foot: bool, heading := Vector2.ZERO, jam: Array = []) -> void:
	if task == -1:
		task = WorkerThreadPool.add_task(_work.bind(start, target, foot, heading, jam), false, "GPS")


func _work(start: Vector3, target: Vector3, foot: bool, heading: Vector2, jam: Array) -> void:
	result = solve(start, target, foot, heading, jam)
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
	graph = TimedGraph.new()
	graph.walking = foot
	graph.reserve_space(xyz.size() + 2)
	var degree := graph.degree
	degree.resize(xyz.size() + 2)
	var meta_of := graph.meta_of
	var mask := WALK if foot else FWD | BACK
	for i in range(0, edges.size(), 3):
		var meta := edges[i+2]
		if not meta & mask:
			continue
		var a := edges[i]
		var b := edges[i+1]
		degree[a] += 1
		degree[b] += 1
		meta_of[a << 20 | b] = meta
		meta_of[b << 20 | a] = meta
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
	graph.degree = degree   # PackedInt32Array é cópia: devolve ao grafo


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


func _attach(id: int, item: Dictionary, start: bool, heading := Vector2.ZERO) -> void:
	var i: int = item.edge
	var meta := edges[i+2]
	graph.add_point(id, _flat(item.point))
	graph.meta_of[id << 20 | edges[i]] = meta
	graph.meta_of[id << 20 | edges[i+1]] = meta
	graph.meta_of[edges[i] << 20 | id] = meta
	graph.meta_of[edges[i+1] << 20 | id] = meta
	for j in 2:
		var end := edges[i+j]
		var allowed := FWD if (j == 1) == start else BACK
		if walking or meta & allowed or absf(float(j) - item.t) < 0.0001:
			graph.connect_points(id if start else end, end if start else id, false)
			# a ponta que fica atrás do carro pede meia-volta
			if start and heading != Vector2.ZERO and _flat(xyz[end] - item.point).dot(heading) < 0.0:
				graph.behind = end


func _meta(a: int, b: int) -> int:
	if graph.meta_of.has(a << 20 | b):
		return graph.meta_of[a << 20 | b]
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


func solve(start: Vector3, target: Vector3, foot: bool, heading := Vector2.ZERO, jam: Array = []) -> Dictionary:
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
	graph.start_id = n
	graph.behind = -1
	graph.jam.clear()
	if not foot:
		for item: Array in jam:
			var c := Vector2i((Vector2(item[0]) / JAM_CELL).floor())
			# trânsito parado: até 4x o tempo do trecho; a célula vizinha pega metade
			var slow := clampf(float(item[1]), 0.0, 1.0) * 3.0 / SPEED[0]
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					var k := c + Vector2i(dx, dz)
					var w := slow if dx == 0 and dz == 0 else slow * 0.5
					graph.jam[k] = maxf(float(graph.jam.get(k, 0.0)), w)
	_attach(n, s, true, Vector2.ZERO if foot else heading)
	_attach(n+1, t, false)
	if s.edge == t.edge and (foot or edges[s.edge+2] & (FWD if s.t <= t.t else BACK)):
		graph.connect_points(n, n+1, false)
	var path := graph.get_id_path(n, n+1)
	graph.remove_point(n)
	graph.remove_point(n+1)
	for k in [n << 20 | edges[s.edge], n << 20 | edges[s.edge+1], edges[s.edge] << 20 | n, edges[s.edge+1] << 20 | n,
			(n+1) << 20 | edges[t.edge], (n+1) << 20 | edges[t.edge+1], edges[t.edge] << 20 | (n+1), edges[t.edge+1] << 20 | (n+1)]:
		graph.meta_of.erase(k)
	if path.is_empty():
		return {}
	var line := PackedVector3Array([s.point])
	var info := PackedInt32Array()
	var secs := PackedFloat32Array()   # tempo de cada trecho (s)
	for j in range(1, path.size()):
		var a := path[j-1]
		var b := path[j]
		var p: Vector3 = t.point if b == n+1 else xyz[b]
		if _flat(line[-1]).distance_squared_to(_flat(p)) < 0.0025:
			continue
		var meta := edges[s.edge+2] if a == n else (edges[t.edge+2] if b == n+1 else _meta(a, b))
		if b < n and graph.degree[b] >= 3:
			meta |= JUNCTION
		var d := _flat(p - line[-1]).length()
		var cls := meta & 15
		var sec: float = d / WALK_SPEED if foot else d / SPEED[mini(cls, SPEED.size() - 1)] + \
			(FERRY_WAIT if cls == FERRY else (JUNCTION_WAIT[mini(cls, 10)] if meta & JUNCTION else 0.0))
		if not foot and not graph.jam.is_empty():
			sec += d * float(graph.jam.get(Vector2i((_flat(line[-1] + p) * 0.5 / JAM_CELL).floor()), 0.0))
		line.append(p)
		info.append(meta)
		secs.append(sec)
	var left := PackedFloat32Array()
	var eta := PackedFloat32Array()
	left.resize(line.size())
	eta.resize(line.size())
	left[-1] = _flat(target - line[-1]).length()
	eta[-1] = left[-1] / WALK_SPEED
	for j in range(line.size()-2, -1, -1):
		left[j] = left[j+1] + _flat(line[j] - line[j+1]).length()
		eta[j] = eta[j+1] + secs[j]
	return {"line": line, "left": left, "info": info, "eta": eta}
