class_name RegionTraffic
extends Node
## Carros nas ruas geradas do estado, em volta do jogador (usa o mesmo StreetGraph dos moradores).
## Os carros são os mesmos Vehicle do trânsito da fatia (o jogador pode tomar um), andam na faixa
## da direita, seguem o da frente com distância segura, dão a vez em cruzamento ocupado, param
## para o jogador e para quem estiver na frente. Quem sai de perto renasce longe da vista, então a
## quantidade acompanha o tamanho da malha de ruas por perto.

const GAP := 7.0
const LOOK := 26.0

class RCar:
	var v: Vehicle
	var a := -1          # nó de onde veio
	var b := -1          # nó para onde vai
	var s := 0.0         # metros andados de a para b
	var spd := 0.0
	var v0 := 11.0
	var prev := -1
	var wait := 0.0

var game: Node
var region: RegionSim
var cars: Array = []
var rng := RandomNumberGenerator.new()
var _graph: StreetGraph
var _hold: Dictionary = {}          # nó de cruzamento -> carro que está passando
var _t := 0.0


func setup(g: Node, r: RegionSim) -> void:
	game = g
	region = r
	name = "TransitoDoEstado"
	rng.seed = int(DB.cfg("semente", 2026)) + 404


func vehicles() -> Array:
	var out: Array = []
	for c: RCar in cars:
		if is_instance_valid(c.v):
			out.append(c.v)
	return out


func _target() -> int:
	if _graph == null:
		return 0
	var per_km := float(region.cfg.get("carros_por_km", 7.0))
	# só a parte perto do jogador (o grafo cobre 5x5 células; carros ficam a ~400 m)
	var share := clampf(PI * 400.0 * 400.0 / maxf(_graph.bounds.get_area(), 1.0), 0.0, 1.0)
	return clampi(int(_graph.car_len / 1000.0 * per_km * share), 0, int(region.cfg.get("max_carros", 36)))


func _physics_process(delta: float) -> void:
	if region == null or region.graph == null:
		return
	if region.graph != _graph:
		_graph = region.graph
		_rehome()
	var focus: Vector3 = region.focus
	# carro tomado pelo jogador sai do trânsito
	for c: RCar in cars.duplicate():
		if not is_instance_valid(c.v) or c.v.mode != Vehicle.AI:
			_free_hold(c)
			cars.erase(c)
			if is_instance_valid(c.v) and not c.v in game.loose_vehicles:
				game.loose_vehicles.append(c.v)
	_t -= delta
	if _t <= 0.0:
		_t = 0.5
		var want := _target()
		var spawned := 0
		while cars.size() < want and spawned < 3:
			if not _spawn(focus, cars.size() < want / 2):
				break
			spawned += 1
		for c: RCar in cars.duplicate():
			var d := Vector2(c.v.global_position.x - focus.x, c.v.global_position.z - focus.z).length()
			if d > 470.0:
				_free_hold(c)
				c.v.queue_free()
				cars.erase(c)
	for c: RCar in cars:
		_drive(c, delta)


func _rehome() -> void:
	## Grafo novo: carros que ficaram sem caminho são recolocados.
	for c: RCar in cars.duplicate():
		var p := c.v.global_position
		var n := _graph.nearest(p, true, 25.0)
		if n < 0:
			c.v.queue_free()
			cars.erase(c)
			continue
		var nb := _graph.car_neighbors(n)
		if nb.is_empty():
			c.v.queue_free()
			cars.erase(c)
			continue
		c.a = n
		c.b = nb[rng.randi() % nb.size()]
		c.s = 0.0
	_hold.clear()


func _spawn(focus: Vector3, anywhere: bool) -> bool:
	var e := _graph.random_car_edge(rng, focus, 0.0 if anywhere else 160.0, 420.0)
	if e.x < 0:
		return false
	for o: RCar in cars:
		if is_instance_valid(o.v) and o.v.global_position.distance_to(_graph.pos[e.x]) < 14.0:
			return false
	var kind := _kind()
	var v: Vehicle = game.traffic.make_vehicle(kind)
	v.get_parent().remove_child(v)
	add_child(v)
	v.set_mode(Vehicle.AI)
	v.driver_id = -1
	var c := RCar.new()
	c.v = v
	c.a = e.x
	c.b = e.y
	c.s = rng.randf_range(0.0, _len(c))
	c.v0 = float(StreetGraph.SPEED.get(_graph.cls_of(c.a, c.b), 11.0)) * rng.randf_range(0.85, 1.1)
	c.spd = c.v0 * 0.6
	cars.append(c)
	_place(c, 1.0)
	return true


func _kind() -> String:
	var r := rng.randf()
	if r < 0.34:
		return "hatch"
	if r < 0.6:
		return "sedan"
	if r < 0.76:
		return "suv"
	if r < 0.88:
		return "picape"
	return "moto"


func _len(c: RCar) -> float:
	var p := _graph.pos[c.a]
	var q := _graph.pos[c.b]
	return Vector2(q.x - p.x, q.z - p.z).length()


func _drive(c: RCar, delta: float) -> void:
	if not is_instance_valid(c.v):
		return
	var L := _len(c)
	# o que tem na frente: carro, jogador, pessoa
	var fwd := c.v.global_transform.basis.z
	var here := c.v.global_position
	var obstacle := 1e9
	for o: RCar in cars:
		if o == c or not is_instance_valid(o.v):
			continue
		var d := o.v.global_position - here
		d.y = 0
		var ahead := d.dot(fwd)
		if ahead > 0.0 and ahead < LOOK and absf(d.dot(Vector3(fwd.z, 0, -fwd.x))) < 2.2:
			obstacle = minf(obstacle, ahead - (c.v.length + o.v.length) * 0.5)
	var pl: Node3D = game.player
	if pl:
		var tgt: Node3D = game.player.vehicle if game.player.vehicle else pl
		var d := tgt.global_position - here
		d.y = 0
		var ahead := d.dot(fwd)
		if ahead > 0.0 and ahead < LOOK and absf(d.dot(Vector3(fwd.z, 0, -fwd.x))) < 2.4:
			obstacle = minf(obstacle, ahead - c.v.length * 0.5 - 1.5)
	for nb: NpcBody in game.npcs.bodies.values():
		if not is_instance_valid(nb):
			continue
		var d := nb.global_position - here
		d.y = 0
		var ahead := d.dot(fwd)
		if ahead > 0.0 and ahead < 14.0 and absf(d.dot(Vector3(fwd.z, 0, -fwd.x))) < 1.6:
			obstacle = minf(obstacle, ahead - c.v.length * 0.5 - 1.0)
	# cruzamento: um de cada vez
	var to_node := L - c.s
	var deg := _graph.car_neighbors(c.b).size()
	if deg >= 3 and to_node < 12.0:
		var h: Variant = _hold.get(c.b)
		if h == null or not cars.has(h) or h == c:
			_hold[c.b] = c
		else:
			obstacle = minf(obstacle, to_node - 6.0)
	# velocidade (IDM simplificado)
	var v0 := c.v0
	if to_node < 20.0 and deg != 2:
		v0 = minf(v0, 6.5)
	var acc := 2.2 * (1.0 - pow(c.spd / maxf(v0, 0.1), 4.0))
	if obstacle < 1e8:
		var s_star := GAP * 0.5 + c.spd * 1.2
		acc -= 2.2 * pow(s_star / maxf(obstacle, 0.5), 2.0)
	c.spd = clampf(c.spd + acc * delta, 0.0, v0 * 1.05)
	c.v.braking = acc < -1.0
	c.s += c.spd * delta
	c.v.spin_wheels(c.spd * delta)
	while c.s >= L:
		c.s -= L
		if _hold.get(c.b) == c:
			_hold.erase(c.b)
		var nxt := _choose(c)
		c.prev = c.a
		c.a = c.b
		c.b = nxt
		c.v0 = float(StreetGraph.SPEED.get(_graph.cls_of(c.a, c.b), 11.0)) * rng.randf_range(0.85, 1.1)
		L = _len(c)
		if L < 0.01:
			break
	_place(c, delta)


func _choose(c: RCar) -> int:
	var nb := _graph.car_neighbors(c.b)
	var opts: Array = []
	var dir := _graph.pos[c.b] - _graph.pos[c.a]
	dir.y = 0
	dir = dir.normalized()
	for n: int in nb:
		if n == c.a and nb.size() > 1:
			continue
		var d2 := _graph.pos[n] - _graph.pos[c.b]
		d2.y = 0
		var straight := dir.dot(d2.normalized())
		var w := 1.0 + maxf(straight, 0.0) * 2.0
		if _graph.cls_of(c.b, n) == _graph.cls_of(c.a, c.b):
			w += 1.0
		opts.append([n, w])
	if opts.is_empty():
		return c.a
	var tot := 0.0
	for o: Array in opts:
		tot += float(o[1])
	var r := rng.randf() * tot
	for o: Array in opts:
		r -= float(o[1])
		if r <= 0.0:
			return int(o[0])
	return int(opts[-1][0])


func _place(c: RCar, delta: float) -> void:
	var p := _graph.pos[c.a]
	var q := _graph.pos[c.b]
	var L := maxf(_len(c), 0.01)
	var k := clampf(c.s / L, 0.0, 1.0)
	var at := p.lerp(q, k)
	var d := q - p
	d.y = 0
	d = d.normalized()
	var right := Vector3(-d.z, 0, d.x)
	at += right * _graph.lane_offset(c.a, c.b)
	var y := region._ground(Vector3(at.x, at.y + 1.0, at.z), true)
	var yaw := atan2(d.x, d.z)
	var cur := c.v.rotation.y
	c.v.global_position = Vector3(at.x, y, at.z)
	c.v.rotation.y = lerp_angle(cur, yaw, clampf(delta * 8.0, 0.0, 1.0))
	c.v.steer = clampf(angle_difference(cur, yaw) * 4.0, -0.5, 0.5)


func _free_hold(c: RCar) -> void:
	for k in _hold.keys():
		if _hold[k] == c:
			_hold.erase(k)
