extends Node3D
## godot --headless --path . -- --tool=divisas_test
## Usa os traçados reais de Porto Aurora e as duas faixas de cada mão.
var traffic := Traffic.new()
var tr := RegionTraffic.new()
var region := RegionSim.new()
var loose_vehicles: Array = []
var sim: SimWorld
var player: Player
var npcs: NpcManager
var failures := 0
var transfers := 0
var biggest_step := 0.0


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		printerr("FALHA: ", msg)


func _step(v: Vehicle, previous: Vector3) -> void:
	var distance := previous.distance_to(v.global_position)
	biggest_step = maxf(biggest_step, distance)
	_check(distance < 1.1, "salto de %.2f m em 50 ms" % distance)


func _run() -> void:
	region.data = WorldData.new()
	if not region.data.load_all():
		get_tree().quit(1)
		return
	var res := CityBuilder._begin(DB.cities["porto_aurora"], self)
	CityBuilder._prepare_surface(res)
	region.data.pa_terrain = res.terrain
	region.holder = Node3D.new()
	add_child(traffic)
	traffic.net = res.net
	traffic.city = res
	traffic.set_physics_process(false)
	traffic.rng.seed = 123
	add_child(tr)
	tr.setup(self, region)
	tr.set_physics_process(false)
	region._update_graph(Vector2i.ZERO, false)
	tr._graph = region.graph
	tr.net = region.lanes
	tr._connect_city()
	tr._slow_t = 999.0
	tr.parking._t = 999.0
	_check(traffic.outlets.size() == 6 and tr._inbound.size() == 6, "faltam faixas nas divisas")
	for id: int in traffic.outlets:
		var e: RoadNet.Edge = traffic.net.edges[id]
		var link: Vector3i = traffic.outlets[id]
		var entry: RoadNet.Edge = tr._inbound[Vector2i(link.x, link.z)]
		region.focus = e.pts[-1]
		traffic.focus = region.focus
		# Saída. O mesmo veículo deve manter seu motorista e continuar em movimento.
		var local := traffic._spawn("sedan", id, e.length - 0.2)
		var v := local.v
		v.driver_id = 321
		local.spd = 8.0
		var before := v.global_position
		traffic._drive(local, 0.05)
		traffic._cleanup()
		var car := tr.car_of(v)
		_check(car != null and not v.is_queued_for_deletion() and v.driver_id == 321 and traffic.car_of(v) == null, "perda ou duplicação ao sair")
		if not car:
			continue
		transfers += 1
		_step(v, before)
		_check(not tr.can_receive(link, 4.0), "não reservaram espaço entre os carros")
		for i in 18:
			before = v.global_position
			tr._physics_process(0.05)
			_step(v, before)
		_check(car.spd > 0.5 and car.s > 2.0, "parou na saída")
		tr._drop(car)
		v.free()
		# Volta pela mão oposta, até a faixa urbana correspondente.
		var length := tr.net.length(link.y, link.x)
		car = tr.add_car("sedan", link.y, link.x, length - 10.0, null, link.z)
		car.spd = 8.0
		v = car.v
		v.driver_id = 654
		for i in 50:
			before = v.global_position
			tr._physics_process(0.05)
			_step(v, before)
			if traffic.car_of(v):
				break
		local = traffic.car_of(v)
		_check(local and local.edge == entry.id and local.spd > 0.5 and v.driver_id == 654 and tr.car_of(v) == null, "retorno sem continuidade")
		if local:
			transfers += 1
			traffic.release(v)
		else:
			tr._drop(car)
		v.free()
	print("Divisas de Porto Aurora: %d passagens, maior passo %.2f m em 50 ms, %d falha(s)" % [transfers, biggest_step, failures])
	region.holder.free()
	region.data.wilds.data = null
	region.free()
	get_tree().quit(1 if failures else 0)
