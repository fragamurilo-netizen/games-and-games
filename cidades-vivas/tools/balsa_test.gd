extends Node
## Travessia em partida completa. Os quatro lados têm que coincidir com a
## aresta da balsa no GPS e permanecer transitáveis após o desembarque.
var g: Node
var failures := 0


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _check(ok: bool, title: String) -> void:
	if not ok:
		printerr("FALHA: " + title)
		failures += 1


func _run() -> void:
	g = load("res://scripts/game_root.gd").new()
	add_child(g)
	var f = g.ferry
	var p: Player = g.player
	var gps = preload("res://scripts/ui/gps_network.gd").new()
	_check(gps.load_data(), "Dados de navegação")
	_check(f.stops.size() == 4 and f.quote().is_empty(), "Terminais ou consulta longe do cais")
	for i in range(0, gps.edges.size(), 3):
		var flag: int = gps.edges[i + 2]
		if flag & 15 == gps.FERRY:
			var id := (flag >> 8) * 2
			_check(f.stops[id].from.distance_to(gps.xyz[gps.edges[i]]) < 0.01, "Origem diferente do GPS")
			_check(f.stops[id].to.distance_to(gps.xyz[gps.edges[i + 1]]) < 0.01, "Destino diferente do GPS")
	for i in [0, 2]:
		var stop: Dictionary = f.stops[i]
		var a: Vector3 = stop.from
		var b: Vector3 = stop.to
		g.teleport_player(Vector2(a.x, a.z))
		for j in 6:
			await get_tree().physics_frame
		g.hud.set_waypoint(b + Vector3(100, 0, 0))
		var q: Dictionary = f.quote()
		print(stop.name, " embarque ", p.global_position, " referência ", a, " ", f.prompt())
		_check(not q.is_empty(), "Embarque a pé")
		if q.is_empty():
			continue
		var t := Clock.minutes
		Game.money = 100
		await f.board()
		_check(not f.busy and not get_tree().paused, "Desembarque")
		_check(f.quote().is_empty(), "Embarque repetido")
		_check(Game.money == 100 - int(q.fee) and absf(Clock.minutes - t - float(q.total)) < 0.3, "Tempo e tarifa")
		for j in 12:
			await get_tree().physics_frame
		print("a pé ", p.global_position, " referência ", b)
		_check(p.global_position.distance_to(b) < 8 and p.mode == Player.FOOT, "Margem correta")
		_check(not g.costa.data.is_water(p.global_position.x, p.global_position.z), "Desembarque em terra")
		_check(g.hud.waypoint.is_finite(), "GPS cancelado no desembarque")
		var v: Vehicle = null
		for car in g.traffic.parked:
			if is_instance_valid(car) and car.def.get("classe") == "carro":
				v = car
				break
		_check(v != null, "Carro para testar o retorno")
		if v == null:
			continue
		Clock.advance(2)
		p.vehicle = v
		p.mode = Player.DRIVE
		p._collide(false)
		v.set_mode(Vehicle.PLAYER)
		v.global_position = p.global_position
		v.speed = 10
		_check(bool(f.quote().get("brake", false)), "Carro em movimento no terminal")
		v.speed = 0
		Game.money = 0
		await f.board()
		_check(p.global_position.distance_to(b) < 8 and not f.busy, "Saldo insuficiente")
		Game.money = 100
		await f.board()
		for j in 20:
			await get_tree().physics_frame
		print("de carro ", p.global_position, " referência ", a)
		_check(p.vehicle == v and v.global_position.distance_to(a) < 8 and p.mode == Player.DRIVE, "Retorno dirigindo")
		_check(Game.money == 100 - int(stop.rate.veiculo), "Tarifa do veículo")
		p.release_for_teleport()
	print("Balsas · %d falhas" % failures)
	get_tree().quit(1 if failures else 0)
