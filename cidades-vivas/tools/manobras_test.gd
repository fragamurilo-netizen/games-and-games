extends Node
## godot --headless --path . -- --tool=manobras_test
## Mesma rua e mesmos obstáculos em todos os quadros. Executa direção, sensoriamento,
## frenagem e manobra, sem depender da taxa de quadros de quem roda o teste.

class Flat extends RegionSim:
	func _ground(_q: Vector3, _precise: bool) -> float:
		return 0.0


var failures := 0
var checks := 0
var cfg: Dictionary


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FALHA: ", msg)


func _case(kind: int, fps: int, opposing := false, rain := 0.0) -> Dictionary:
	var g := StreetGraph.new()
	var a := g._node(Vector3.ZERO)
	var b := g._node(Vector3.RIGHT * 180.0)
	g._link(a, b, WorldData.RUA, 5.2)
	g.car_nodes.append(a)
	g.car_nodes.append(b)
	var tr := RegionTraffic.new()
	tr.region = Flat.new()
	tr._graph = g
	tr.net = LaneNet.new()
	tr.net.build(g, cfg)
	tr.cfg = cfg
	tr._rain = rain
	var car := RegionTraffic.RCar.new()
	car.v = Vehicle.new()
	car.v.parts = VehicleBuilder.Parts.new()
	car.v.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(car.v)
	car.a = a
	car.b = b
	car.route = PackedInt64Array([b])
	car.s = 12.0
	car.spd = 9.0
	car.lat = tr.net.lane_off(a, b, 0)
	car.v.rotation.y = PI * 0.5
	tr._place(car, 0.0, true)
	var at := car.s + 24.0
	var ped := kind >= RegionTraffic.K_PED
	var hw := 0.3 if ped else 0.9
	var hl := 0.3 if ped else 2.0
	var off := 0.0 if ped else 0.55
	var q := tr.net.point(a, b, at, car.lat + off)
	tr._add_ob(q, Vector3.ZERO, Vector3.RIGHT, hw, hl, kind)
	if opposing:
		tr._add_ob(tr.net.point(a, b, at, car.lat - 2.8), Vector3.LEFT * 9.0, Vector3.LEFT, hw, hl, RegionTraffic.K_CAR)
	var gap := 1e9
	var skew := 0.0
	var overlap := false
	var elapsed := -1.0
	var initial_speed := 0.0
	var fastest_brake := 0.0
	for i in fps * 14:
		var speed := car.spd
		tr._drive(car, 1.0 / fps, true)
		if i == fps:
			initial_speed = car.spd
		fastest_brake = maxf(fastest_brake, (speed - car.spd) * fps)
		if absf(car.shift - off) < car.half_w + hw:
			var dist := absf(car.s - at) - car.v.length * 0.5 - hl
			gap = minf(gap, dist)
			overlap = overlap or dist < -0.01
		skew = maxf(skew, absf(car.shift))
		if car.s > at + 6.0 and not car.bypass and absf(car.shift) < 0.15:
			elapsed = float(i) / fps
			break
	_check(not overlap, "atravessou um obstáculo")
	_check(fastest_brake < 9.01, "mudança instantânea de velocidade")
	var out := {"tempo": elapsed, "espera": car.wait, "v1": initial_speed, "folga": gap, "desvio": skew, "contornos": tr.stats.contornos}
	car.v.free()
	tr.region.free()
	tr.free()
	return out


func _bus() -> void:
	var sim := SimWorld.new()
	var stop := {"uid": 3, "pos": Vector3.ZERO}
	var queue := [0, 1, 2]
	sim._waiting[3] = queue
	for id in queue:
		var person := Person.new()
		person.id = id
		person.state = Person.WAIT if id < 2 else Person.IDLE
		sim.people.append(person)
	sim.on_bus_at_stop(null, stop)
	_check(stop.embarques == 2 and stop.desembarques == 0, "contou na fila alguém que já saiu")
	_check(sim.people[0].state == Person.AWAY and sim.people[2].state == Person.IDLE, "embarque não respeitou a fila")
	sim.on_bus_at_stop(null, stop)
	_check(stop.embarques == 0 and sim._waiting[3].is_empty(), "contou a mesma fila na viagem seguinte")
	sim.free()


func _run() -> void:
	cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/traffic/fluxo.json"))
	for fps in [15, 30, 60]:
		var route := _case(RegionTraffic.K_STATIC, fps)
		print("Contorno a %d Hz: %s" % [fps, route])
		_check(route.tempo > 0 and route.tempo <= 12.0 and route.contornos == 1, "não contornou o veículo parado e voltou à faixa")
	var blocked := _case(RegionTraffic.K_STATIC, 60, true)
	_check(blocked.desvio == 0.0 and blocked.contornos == 0 and blocked.espera > 1, "ignorou carro na contramão na altura do destroço")
	var queue := _case(RegionTraffic.K_CAR, 60)
	var wet := _case(RegionTraffic.K_CAR, 60, false, 1.0)
	var adult := _case(RegionTraffic.K_PED, 60)
	var child := _case(RegionTraffic.K_CHILD, 60)
	print("Folga na fila, para adulto e para criança: %.2f, %.2f e %.2f m" % [queue.folga, adult.folga, child.folga])
	_check(queue.desvio == 0.0 and queue.espera > 1, "furou a fila")
	_check(wet.v1 < queue.v1, "chuva não antecipou a frenagem")
	_check(adult.folga > queue.folga + 0.3 and child.folga > adult.folga + 0.3, "não deixou espaço para travessia")
	_check(adult.desvio == 0.0 and child.desvio == 0.0, "tentou ultrapassar o pedestre")
	_bus()
	var busy := Traffic.stop_duration(5, 2, 0.0)
	_check(busy > Traffic.stop_duration(0, 0, 0.0), "parada não esperou os passageiros")
	_check(busy == Traffic.stop_duration(5, 0, 0.0), "portas não funcionaram em paralelo")
	_check(busy < Traffic.stop_duration(5, 2, 1.0), "embarque não esperou na chuva")
	print("manobras_test: %d verificações, %d falhas" % [checks, failures])
	get_tree().quit(1 if failures else 0)
