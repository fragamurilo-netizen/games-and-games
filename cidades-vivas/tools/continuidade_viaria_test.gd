extends Node
## godot --headless --path . -- --tool=continuidade_viaria_test
## Simula a mesma rua antes e depois da troca do grafo, sem carregar o mapa.

class FlatRegion extends RegionSim:
	func _ground(_q: Vector3, _precise: bool) -> float:
		return 0.0

var tr := RegionTraffic.new()
var region := FlatRegion.new()
var loose_vehicles: Array = []
var player: Player
var npcs: NpcManager
var failures := 0


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		printerr("FALHA: ", msg)


func _road(cls: int, shift := false, split := false) -> StreetGraph:
	var g := StreetGraph.new()
	if shift:
		g._node(Vector3(125, 10, 0))
	var a := g._node(Vector3.LEFT * 580.0)
	var b := g._node(Vector3.RIGHT * 580.0)
	g.car_nodes.append(a)
	g.car_nodes.append(b)
	if split:
		var mid := g._node(Vector3.RIGHT * 55.0)
		g.car_nodes.append(mid)
		g._link(a, mid, cls, 5.2)
		g._link(mid, b, cls, 5.2)
	else:
		g._link(a, b, cls, 5.2)
	tr._graph = g
	tr.net = LaneNet.new()
	tr.net.build(g, tr.cfg)
	return g


func _run() -> void:
	add_child(tr)
	tr.set_physics_process(false)
	tr.region = region
	tr.game = self
	tr.cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/traffic/fluxo.json"))
	tr.parking = CurbParking.new()
	tr.add_child(tr.parking)
	tr.parking.setup(tr)
	region.focus = Vector3.ZERO
	region.cfg = {"carros_por_km": 10.0, "max_carros": 52}
	Clock.minutes = 480.0
	_road(WorldData.AVENIDA)
	var peak := tr._target()
	_check(tr._local_edge(region.focus).x >= 0, "avenida longa não recebeu trânsito no meio")
	Clock.minutes = 180.0
	_check(tr._target() < peak / 2.0, "sem queda de madrugada")
	Clock.minutes = 480.0
	_road(WorldData.ESTRADA_TERRA)
	var rural := tr._target()
	var old := _road(WorldData.RUA)
	_check(rural < tr._target() and tr._target() < peak, "classes de via sem diferença de fluxo")
	region.focus = Vector3.FORWARD * 500.0
	_check(tr._target() == 0, "a via fora do raio inflou o trânsito")
	region.focus = Vector3.ZERO

	var parked := Vehicle.new()
	tr.parking.add_child(parked)
	parked.set_mode(Vehicle.PARKED)
	parked.position = Vector3(30, 0, 4)
	tr.parking.spots[Vector3i(0, 1, 88)] = parked
	var shifted := _road(WorldData.RUA, true)
	tr.parking.rebind(old)
	_check(tr.parking.spots.get(Vector3i(1, 2, 88)) == parked and not parked.is_queued_for_deletion(), "perdeu o veículo da vaga")
	var c := RegionTraffic.RCar.new()
	c.v = Vehicle.new()
	tr.add_child(c.v)
	c.v.set_mode(Vehicle.AI)
	c.a = 1
	c.b = 2
	c.nxt = 1
	c.s = 570.0
	c.lat = 1.5
	c.spd = 8.0
	c.v.position = tr.net.point(c.a, c.b, c.s, c.lat)
	c.v.rotation.y = PI * 0.5
	tr.cars.append(c)
	var before := c.v.position
	_road(WorldData.RUA, true, true)
	tr._rehome(shifted)
	_check(tr.cars.has(c) and c.b == 3, "perdeu o carro ao dividir o trecho")
	var after := tr.net.point(c.a, c.b, c.s, c.lat)
	_check(before.distance_to(after) < 0.001 and c.spd == 8.0, "mudou de posição ou velocidade na troca")
	_boarding(c)
	tr.parking.rebind(shifted)
	_check(loose_vehicles.has(parked) and not parked.is_queued_for_deletion(), "apagou uma vaga próxima ao dividir a via")
	parked.set_mode(Vehicle.PLAYER)
	region.focus = Vector3.BACK * 500.0
	tr._slow_tick(region.focus)
	_check(not parked.is_queued_for_deletion() and not tr._retired.has(parked), "removeu o carro tomado pelo jogador")
	_signals()
	_visibility()
	print("Continuidade viária, pico avenida=%d terra=%d, deslocamento=%.4f m, falhas=%d" % [peak, rural, before.distance_to(after), failures])
	region.free()
	get_tree().quit(1 if failures else 0)


func _boarding(c: RegionTraffic.RCar) -> void:
	region.graph = tr._graph
	tr.poles = SignalPoles.new()
	tr.add_child(tr.poles)
	tr.parking._t = 2.0
	tr._slow_t = 2.0
	var at := c.v.global_position
	c.v.set_meta("boarding", true)
	for i in 60:
		tr._physics_process(1.0 / 60.0)
	_check(c.v.global_position.is_equal_approx(at) and c.spd == 0.0 and c.v.braking, "carro andou durante o embarque")
	c.v.remove_meta("boarding")
	c.v.set_mode(Vehicle.PLAYER)
	tr._physics_process(1.0 / 60.0)
	c.v.set_mode(Vehicle.PARKED)
	tr._physics_process(1.0 / 60.0)
	_check(not tr.cars.has(c) and loose_vehicles.has(c.v) and not c.v.is_queued_for_deletion(), "perdeu o carro ao estacionar")


func _signals() -> void:
	var g := StreetGraph.new()
	var center := g._node(Vector3.ZERO)
	g.car_nodes.append(center)
	for arm: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var n := g._node(arm * 100.0)
		g.car_nodes.append(n)
		g._link(center, n, WorldData.AVENIDA, 8.5)
	tr._graph = g
	tr.net = LaneNet.new()
	tr.net.build(g, tr.cfg)
	var j: LaneNet.Junction = tr.net.junctions[center]
	_check(j.ctrl == "semaforo", "o cruzamento de avenidas ficou sem sinal")
	var green := 0.0 if j.axis[1] == 0 else tr.net.g_main + tr.net.t_yellow + tr.net.t_allred
	var yellow := green + (tr.net.g_main if j.axis[1] == 0 else tr.net.g_side)
	var red := yellow + tr.net.t_yellow
	for size: float in [2.0, 4.3, 11.0]:
		var c := RegionTraffic.RCar.new()
		c.v = Vehicle.new()
		c.v.parts = VehicleBuilder.Parts.new()
		tr.add_child(c.v)
		c.v.length = size
		c.a = 1
		c.b = 0
		c.nxt = 2
		c.lat = tr.net.lane_off(c.a, c.b, 0)
		c.s = 40.0
		c.spd = 11.0
		tr._find_junction(c)
		tr.time = yellow - j.offset + 0.01
		_check(not tr._may_enter(c, j, 50.0), "não freou com espaço no amarelo")
		_check(tr._may_enter(c, j, size * 0.5 + 1.0), "freada brusca no amarelo")
		Clock.minutes = 180.0
		for i in 140:
			tr._drive(c, 0.066, false)
			tr.time += 0.066
		var line := 100.0 - j.radius - size * 0.5
		_check(c.spd < 0.1 and c.s <= line and c.s >= line - 2.0, "parada incorreta no vermelho, veículo de %.1f m" % size)
		tr.time = red - j.offset + 0.001
		c.s = line - 0.6
		c.spd = 8.0
		tr._advance(c, 1.2)
		_check(c.spd == 0.0 and c.s <= line, "avançou na mudança para vermelho")
		# Ao sair de um trecho curto o para-choque já pode estar sobre a
		# linha. Não deve recuar, entrar no cruzamento ou iniciar outra curva.
		c.s = line + 0.2
		c.spd = 2.0
		tr._advance(c, size)
		_check(c.spd == 0.0 and c.tu < 0.0 and is_equal_approx(c.s, line + 0.2), "não segurou o carro vindo de um trecho curto")
		tr.time = green - j.offset + 0.1
		for i in 40:
			tr._drive(c, 0.066, false)
			tr.time += 0.066
		_check(c.spd > 1.0 and c.s > line, "não retomou no verde")
		tr._leave_junction(c)
		c.v.free()


func _visibility() -> void:
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 70.0
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	add_child(cam)
	cam.position = Vector3(0, 0, 70)
	cam.make_current()
	_check(tr._in_view(Vector3.ZERO), "descartou veículo no centro da tela")
	_check(tr._in_view(Vector3(0, 38, 0)), "descartou veículo parcialmente visível na borda")
	_check(not tr._in_view(Vector3(0, 50, 0)), "veículo fora da margem da câmera")
	var unit := Responders.new()
	unit.traffic = tr
	var edge := Vector2i(1, 0)
	cam.position = Vector3(-95, 0, 70)
	_check(unit._dispatch_start(edge) < 0.0, "viatura apareceu em frente à câmera")
	cam.position = Vector3(150, 0, 70)
	_check(unit._dispatch_start(edge) > 0.0, "viatura sem local para sair fora da tela")
	region.focus = Vector3(-95, 0, 0)
	_check(unit._dispatch_start(edge) < 0.0, "viatura apareceu junto ao jogador")
	unit.free()
	cam.free()
