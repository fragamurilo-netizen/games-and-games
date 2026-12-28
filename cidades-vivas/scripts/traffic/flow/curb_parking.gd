class_name CurbParking
extends Node
## Carros estacionados no meio-fio das ruas do mapa gerado, em volta do jogador. Cada vaga é
## fixa (a cada ~6,5 m do lado direito de cada mão, longe das esquinas) e tem sorte própria: o
## mesmo carro, da mesma cor, está na mesma vaga quando o jogador volta. A lotação segue a hora
## e o tipo de via: rua de bairro cheia à noite e mais vazia de dia; avenida, rodovia e estrada
## de terra sem vaga. Rua estreita de mão dupla tem vaga de um lado só (a larga, dos dois), e a mão desse
## lado anda mais perto do eixo para sobrar espaço (LaneNet.parks). Vaga que muda de ocupada
## para livre com a hora só muda longe da vista. São carros de verdade: o jogador pode tomar um, e o trânsito desvia deles.
## Números em data/traffic/fluxo.json, "estacionados".

const STEP := 1.0                      ## segundos entre as revisões

var traffic: RegionTraffic
var cfg: Dictionary = {}
var spots: Dictionary = {}             # chave da vaga -> Vehicle
var stats := {"vagas": 0, "ocupadas": 0, "tomados": 0}
var _t := 0.0
var _seen_edges: Dictionary = {}       # mãos de rua que já passaram pela revisão
var _ranges: Dictionary = {}           # mão de rua -> trecho dela onde pode ter vaga (início, fim)
var _weights: Array = []
var _wsum := 0.0
var _seed := 0


func setup(t: RegionTraffic) -> void:
	traffic = t
	name = "Estacionados"
	cfg = t.cfg.get("estacionados", {})
	_seed = int(DB.cfg("semente", 2026)) * 7919
	for id in DB.vehicles:
		var d: Dictionary = DB.vehicles[id]
		var w := float(d.get("transito", 0.0))
		if w > 0.0 and String(d.get("classe", "")) in ["carro", "moto"] and float(d.get("comp", 4.0)) <= 5.4 and String(d.get("servico", "")) == "":
			_weights.append([id, w])
			_wsum += w


func vehicles() -> Array:
	var out: Array = []
	for v: Variant in spots.values():
		if is_instance_valid(v):
			out.append(v)
	return out


func clear() -> void:
	for v: Variant in spots.values():
		if is_instance_valid(v):
			(v as Vehicle).queue_free()
	spots.clear()
	_seen_edges.clear()
	_ranges.clear()


## O número dos nós muda entre células. Mantém o veículo da vaga física
## e recalcula apenas os índices do trecho no grafo novo.
func rebind(previous: StreetGraph) -> void:
	_ranges.clear()
	_seen_edges.clear()
	_t = 0.0
	if not previous:
		return
	var mapped := {}
	for key: Vector3i in spots:
		if not is_instance_valid(spots[key]):
			continue
		var v: Vehicle = spots[key]
		var a := traffic._map_node(previous, key.x)
		var b := traffic._map_node(previous, key.y)
		var next := Vector3i(a, b, key.z)
		if a >= 0 and b >= 0 and a != b and traffic._graph.astar.are_points_connected(a, b) \
				and traffic.net.parks(a, b) and not mapped.has(next):
			mapped[next] = v
			_seen_edges[Vector2i(a, b)] = true
		else:
			traffic.retire(v)
	spots = mapped


## Lotação agora (0..1) para a classe de via.
func occupancy(cls: int) -> float:
	var by: Dictionary = cfg.get("lotacao", {})
	var row: Variant = by.get(str(cls), null)
	if row == null:
		return 0.0
	var h := Clock.hour_f()
	var night := Clock.in_window(h, 19.0, 7.0)
	var beat := traffic.rhythm()
	if cls == 0 and not beat.is_empty():       # rua comum: cada bairro enche numa hora
		row = beat["vagas"]
	return float((row as Array)[1 if night else 0])


func update(delta: float, focus: Vector3) -> void:
	_t -= delta
	if _t > 0.0 or traffic.net == null:
		return
	_t = STEP
	var graph: StreetGraph = traffic._graph
	var net: LaneNet = traffic.net
	var r_in := float(cfg.get("raio", 150.0))
	var r_out := r_in + 40.0
	var hide_r := float(cfg.get("fora_da_vista", 95.0))
	var gap := float(cfg.get("vaga_m", 6.5))
	var budget := int(cfg.get("por_revisao", 6))
	# quem foi tomado pelo jogador, batido ou ficou longe sai da lista
	for k: Variant in spots.keys():
		var v: Variant = spots[k]
		if not is_instance_valid(v):
			spots.erase(k)
			continue
		var veh := v as Vehicle
		if veh.mode != Vehicle.PARKED or veh.wrecked:
			spots.erase(k)
			stats["tomados"] += 1
			if not veh in traffic.game.loose_vehicles:
				traffic.game.loose_vehicles.append(veh)
			continue
		if not veh.has_meta("boarding") and veh.global_position.distance_squared_to(focus) > r_out * r_out and not traffic._in_view(veh.global_position):
			veh.queue_free()
			spots.erase(k)
	# vagas perto
	var seen := 0
	var filled := 0
	for e: Vector2i in _edges_near(graph, focus, r_in):
		var a := e.x
		var b := e.y
		var cls := graph.cls_of(a, b)
		var occ := occupancy(cls)
		if occ <= 0.0:
			continue
		if not net.parks(a, b):
			continue
		var L := net.length(a, b)
		# longe da esquina (o trecho pode ser só um pedaço da rua: no meio dela não perde vaga)
		var sr: Vector2 = _ranges.get(e, Vector2.INF)
		if sr == Vector2.INF:
			sr = Vector2(_corner_clear(graph, net, a, b, 7.0), L - _corner_clear(graph, net, b, a, 9.0))
			_ranges[e] = sr
		var s0 := sr.x
		var s1 := sr.y
		var n := int(floor((s1 - s0) / gap))
		for i in maxi(n, 0):
			var key := Vector3i(a, b, i)
			var s := s0 + (float(i) + 0.5) * gap
			var at := net.point(a, b, s, net.curb_off(a, b, 0.92))
			var d := Vector2(at.x - focus.x, at.z - focus.z).length()
			if d > r_in:
				continue
			seen += 1
			var r := RandomNumberGenerator.new()
			r.seed = hash(Vector3i(at.round())) ^ _seed
			var want := r.randf() < occ and not traffic.service.at_stop(at)
			var has := spots.has(key)
			if has:
				filled += 1
			if want == has or (want and budget <= 0):
				continue
			# Na primeira visita também protege as margens da câmera.
			if d < hide_r and (has or _seen_edges.has(e)):
				continue
			if traffic._in_view(at):
				continue
			if want:
				var v := _park(r, at, net.dir(a, b))
				if v:
					budget -= 1
					spots[key] = v
					filled += 1
			else:
				var parked: Vehicle = spots[key]
				if parked.has_meta("boarding") or traffic._in_view(parked.global_position):
					continue
				parked.queue_free()
				spots.erase(key)
				filled -= 1
		# Se o orçamento acabou antes de chegar a esta rua, tentamos de novo
		# na próxima revisão, sempre com a proteção da câmera.
		if budget > 0:
			_seen_edges[e] = true
	stats["vagas"] = seen
	stats["ocupadas"] = filled


## Quanto da ponta `a` do trecho a->b fica sem vaga: o cruzamento mais perto atrás de `a`, seguindo
## a mesma rua para longe de `b`, mais a folga. A rua pode começar a um palmo do cruzamento (um
## trecho de 1 m entre o nó da avenida e o primeiro nó da rua): sem isso o carro estacionava
## dentro do cruzamento e quem fazia a curva ficava parado atrás dele.
func _corner_clear(graph: StreetGraph, net: LaneNet, a: int, b: int, slack: float) -> float:
	var d := 0.0
	var prev := b
	var n := a
	for i in 12:
		if net.is_junction(n):
			return maxf(net.radius(n) + slack - d, 0.0)
		var nb := graph.car_neighbors(n)
		if nb.size() != 2:
			return 0.0
		var nx := int(nb[0]) if int(nb[0]) != prev else int(nb[1])
		d += net.length(n, nx)
		if d >= 13.0 + slack:          # raio máximo de cruzamento + folga: já está longe
			return 0.0
		prev = n
		n = nx
	return 0.0


func _edges_near(graph: StreetGraph, focus: Vector3, r: float) -> Array:
	var out: Array = []
	var seen := {}
	var nodes := graph.nodes_near(focus, r + 60.0)
	for a: int in nodes:
		for b: int in graph.car_neighbors(a):
			var k := Vector2i(a, b)
			if seen.has(k):
				continue
			seen[k] = true
			out.append(k)
	return out


func _park(r: RandomNumberGenerator, at: Vector3, d: Vector3) -> Vehicle:
	# Uma vaga remapeada pode já estar ocupada pelo jogador ou por um
	# veículo preservado no ponto em que o trecho mudou de numeração.
	for other: Variant in traffic.game.loose_vehicles:
		if is_instance_valid(other) and (other as Vehicle).global_position.distance_squared_to(at) < 5.5 * 5.5:
			return null
	for other: Variant in spots.values():
		if is_instance_valid(other) and (other as Vehicle).global_position.distance_squared_to(at) < 5.5 * 5.5:
			return null
	if traffic.game.get("household") and traffic.game.household.market.occupied(at):
		return null
	return make_parked(r, at, d)


## Um carro comum parado em `at`, de frente para `d` (modelo e cor pela sorte `r`). Também usado
## pelo Commuters para o carro do morador.
func make_parked(r: RandomNumberGenerator, at: Vector3, d: Vector3) -> Vehicle:
	if _weights.is_empty():
		return null
	var x := r.randf() * _wsum
	var kind := String(_weights[0][0])
	for w: Array in _weights:
		x -= float(w[1])
		if x <= 0.0:
			kind = String(w[0])
			break
	var def: Dictionary = DB.vehicles[kind]
	var cols: Array = def.get("cores", ["#7f8c8d"])
	var v: Vehicle = traffic.game.traffic.make_vehicle(kind, Color(String(cols[r.randi() % cols.size()])))
	if v.get_parent():
		v.get_parent().remove_child(v)
	traffic.add_child(v)
	v.set_mode(Vehicle.PARKED)
	v.driver_id = -1
	v.locked = r.randf() < float(cfg.get("trancado", 0.7))
	var y: float = traffic.region.data.height(at.x, at.z) if traffic.region and traffic.region.data else at.y
	v.global_position = Vector3(at.x, y, at.z)
	v.rotation.y = atan2(d.x, d.z) + (PI if r.randf() < 0.04 else 0.0) + r.randf_range(-0.03, 0.03)
	return v
