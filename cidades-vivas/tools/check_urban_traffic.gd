extends Node
## godot --headless --path . -- --tool=check_urban_traffic
## Um cruzamento isolado permite segurar cada fase sem depender do relógio da partida.

var _failures := 0


func _check(ok: bool, detail: String) -> void:
	if not ok:
		_failures += 1
		printerr("Falha de trânsito urbano: ", detail)


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var tr := Traffic.new()
	add_child(tr)
	tr.set_physics_process(false)
	tr.rng.seed = 34
	tr.net = RoadNet.new()
	tr.net.build({"ruas": [
		{"id": "leste", "de": [-64, 0], "ate": [64, 0], "faixas": [2, 2], "semaforo": true},
		{"id": "sul", "de": [0, -64], "ate": [0, 64], "faixas": [1, 1]}
	]})
	tr._flow = JSON.parse_string(FileAccess.get_file_as_string("res://data/traffic/fluxo.json"))
	var peak := tr._target_for(8.0, false)
	_check(peak > tr.target_cars and tr._target_for(3.0, false) < tr.target_cars, "hora de pico e madrugada")
	_check(tr._target_for(8.0, true) < peak, "rotina de fim de semana")
	_check(tr._open_entry() == -1, "evitar criação no entorno visível")
	tr.focus = Vector3(0, 0, 1000)
	_check(tr._open_entry() >= 0, "entrada distante disponível")
	var it: RoadNet.Inter = tr.net.inters[0]
	var curb := Vector3(-it.half.x - 0.5, 0, it.half.y + 1.0)
	tr.time = tr.net.green + tr.net.yellow + tr.net.all_red + 1.0
	_check(tr.pedestrian_signal(curb, Vector3.RIGHT) == 2, "sinal fechado para a travessia")
	_check(tr.pedestrian_signal(curb + Vector3.RIGHT, Vector3.RIGHT) == -1, "não interromper travessia em curso")
	var left: RoadNet.Edge
	var opposing: RoadNet.Edge
	for id in it.conns:
		var conn: RoadNet.Edge = tr.net.edges[id]
		if conn.axis == 0 and conn.direction == 1 and conn.turn == "esquerda":
			left = conn
		if conn.axis == 0 and conn.direction == -1 and conn.turn == "reto":
			opposing = conn
	var lane: RoadNet.Edge = tr.net.edges[left.prev[0]]
	var other_lane: RoadNet.Edge = tr.net.edges[opposing.prev[0]]
	var bus := tr._spawn("onibus", lane.id, 3.0)
	bus.v.is_bus = true
	bus.path = [left.id, left.next[0]]
	bus.spd = 12.0
	for i in 300:
		tr._drive(bus, 0.05)
	var clearance := lane.length - bus.s - bus.v.length * 0.5 - CityBuilder.STOP_BACK
	_check(bus.edge == lane.id and bus.spd < 0.1 and clearance >= 0 and clearance < 1.2, "ônibus precisa respeitar a retenção com o para-choque")
	tr.time = tr.net.green + 0.1
	_check(tr._may_enter(bus, lane, left, clearance) == "amarelo", "veículo já parado aguarda o verde")
	tr.time = 0.0
	_check(tr.pedestrian_signal(curb, Vector3.RIGHT) == 0, "sinal verde paralelo")
	var car := tr._spawn("sedan", other_lane.id, other_lane.length - 16.0)
	car.spd = 8.0
	car.path = [opposing.id]
	_check(tr._may_enter(bus, lane, left, clearance) == "contramao", "conversão à esquerda cede ao sentido oposto")
	var walker := car.v.global_position + Vector3(-10, 0, -2)
	_check(tr.crossing_risk(walker, Vector3.BACK, true, 7.0, 1.5) != 0, "pedestre detecta carro aproximando")
	_check(tr.crossing_risk(walker, Vector3.LEFT, true, 7.0, 1.5) == 0, "tráfego paralelo não bloqueia pedestre")
	tr.release(car.v)
	car.v.queue_free()
	for i in 100:
		tr._drive(bus, 0.05)
	_check(bus.edge != lane.id, "ônibus retoma a marcha no verde")
	var exit: RoadNet.Edge = tr.net.edges[tr.net.exits[0]]
	var local := tr._spawn("sedan", exit.id, exit.length - 1.5)
	tr.focus = local.v.global_position
	local.v.set_meta("boarding", true)
	var initial := local.s
	tr._drive(local, 0.05)
	_check(local.s == initial and local.spd == 0.0, "veículo aguarda embarque")
	local.v.remove_meta("boarding")
	tr._drive(local, 0.05)
	_check(not local.gone, "não remover veículo visível na saída")
	tr.focus = Vector3(0, 0, 1000)
	tr._drive(local, 0.05)
	_check(local.gone, "liberar veículo distante no fim da via")
	# O caminho pede uma faixa vizinha ocupada. Ela nunca vira a próxima rua,
	# o que mandaria o veículo ao começo do quarteirão.
	var merge := tr._spawn("sedan", lane.id, lane.length - 7.0)
	var blocker := tr._spawn("sedan", lane.siblings[0], merge.s)
	merge.path = [blocker.edge]
	merge.spd = 8.0
	blocker.spd = 0.0
	var before := merge.v.global_position
	for tick in 30:
		tr._drive(merge, 0.05)
	_check(merge.edge == lane.id and merge.v.global_position.distance_to(before) < 1.0, "troca bloqueada sem teleporte")
	tr.release(blocker.v)
	blocker.v.queue_free()
	for tick in 50:
		before = merge.v.global_position
		tr._drive(merge, 0.05)
		_check(merge.v.global_position.distance_to(before) < 0.6, "continuidade na mudança de faixa")
	_check(merge.edge == lane.siblings[0], "retomar mudança quando houver espaço")
	print("Trânsito urbano: pico %d, madrugada %d, folga do ônibus %.2f m, %d falha(s)." % [peak, tr._target_for(3.0, false), clearance, _failures])
	get_tree().quit(1 if _failures else 0)
