extends Node
## godot --headless --path . -- --tool=gps_test
const GPS := preload("res://scripts/ui/gps_network.gd")
var network := GPS.new()
var failures := 0


func _check(ok: bool, message: String) -> void:
	if not ok:
		printerr("ERROR: " + message)
		failures += 1


func _route(a: Vector3, b: Vector3, walk := false) -> Dictionary:
	var result := network.solve(a, b, walk)
	_check(not result.is_empty(), "Sem rota entre %s e %s" % [a, b])
	if result.is_empty():
		return result
	var pts: PackedVector3Array = result.line
	var info: PackedInt32Array = result.info
	_check(pts.size() == info.size() + 1, "Metadados da linha")
	_check(GPS._flat(pts[-1] - b).length() <= GPS.RANGE, "Acesso distante do destino")
	for i in info.size():
		_check((info[i] & (GPS.WALK if walk else GPS.FWD | GPS.BACK)) != 0, "Sentido inválido em %d" % i)
		_check(result.left[i] >= result.left[i+1], "Distância restante")
	print("GPS ", a, " > ", b, " • ", pts.size(), " pontos • ", roundi(result.left[0]), " m")
	return result


func _ready() -> void:
	var start := Time.get_ticks_msec()
	if not network.load_data():
		printerr("ERROR: gps.dat ausente ou inválido")
		get_tree().quit(1)
		return
	var cities := []
	var metadata: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/mundo.json"))
	for city: Dictionary in metadata.cidades:
		if not city.get("vila", false):
			cities.append(Vector3(city.c[0], 0, city.c[1]))
	for i in cities.size():
		for j in range(i + 1, cities.size()):
			var r := _route(cities[i], cities[j])
			if not r.is_empty() and (i == 3 or j == 3):
				var ferry := false
				for meta in r.info:
					ferry = ferry or (meta & 15) == GPS.FERRY
				_check(ferry, "Travessia do Jaraqui")
	for end in [Vector3(-265, 0, 30), Vector3(265, 0, 30), Vector3(-35, 0, -265)]:
		var from := Vector3(-35, 0, 30)
		var r := _route(from, end)
		if not r.is_empty():
			_check(GPS._flat(r.line[-1] - end).length() < 5, "Emenda da orla %s" % end)
			_check(absf(r.left[0] - from.distance_to(end)) < 5, "Desvio na orla")
	# Os dois lados da quadra precisam ser acessíveis nas duas direções,
	# mesmo quando a via muda de largura e de nome no cruzamento.
	for pair in [[Vector3(-10, 5.6, -381.9), Vector3(125, 5.1, -385.4)],
			[Vector3(10, 7, -293), Vector3(135, 5.8, -301)]]:
		var west: Vector3 = pair[0]
		var east: Vector3 = pair[1]
		for r in [_route(west, east), _route(east, west), _route(west, east, true)]:
			if not r.is_empty():
				_check(absf(r.left[0] - east.distance_to(west)) < 2.5, "Interrupção na transversal de %s" % west)
	# A Travessa 130 era acessível por uma rede menor. São aproximadamente
	# 60 m até o primeiro quarteirão da Rua 42, acompanhando a curva.
	var corner := Vector3(5997.01, 785.38, -14527.04)
	var street := Vector3(5963.95, 785.05, -14513.04)
	for r in [_route(corner, street), _route(street, corner), _route(corner, street, true)]:
		if not r.is_empty():
			_check(r.left[0] > 40 and r.left[0] < 68, "Curva da Travessa 130")
	var n := Vector3(35, 0, -115)
	var s := Vector3(35, 0, 20)
	var up := _route(s, n)
	var down := _route(n, s)
	var foot := _route(s, n, true)
	if not up.is_empty() and not down.is_empty() and not foot.is_empty():
		_check(up.left[0] > 250 and down.left[0] < 136 and foot.left[0] < 136, "Mão única dos Pescadores")
	_check(network.solve(n, Vector3(50000, 0, 50000), true).is_empty(), "Sem atalho sobre o mar")
	_navigation()
	print("GPS • %d falhas • %d ms" % [failures, Time.get_ticks_msec() - start])
	get_tree().quit(1 if failures else 0)


func _navigation() -> void:
	var trip := preload("res://scripts/ui/gps_navigation.gd").new()
	trip.network = network
	var start := Vector3(-100, 0, -110)
	var dest := Vector3(80, 0, 30)
	trip.update(start, dest, true)
	while network.task != -1:
		OS.delay_msec(1)
		trip.update(start, dest, true)
	_check(not trip.line.is_empty(), "Rota a pé em segundo plano")
	var length := trip.remaining
	var along := Vector3(-100, 0, -65)
	trip.update(along, dest, true)
	_check(trip.remaining < length and network.task == -1, "Acompanhamento sem nova busca")
	trip._retry = 0
	var other := Vector3(70, 0, -125)
	trip.update(other, dest, true)
	_check(network.task != -1, "Recalcular após desvio")
	trip.update(other, Vector3.INF, true)
	while network.task != -1:
		OS.delay_msec(1)
		trip.update(other, Vector3.INF, true)
	_check(trip.line.is_empty() and trip.remaining == 0, "Descartar resposta de rota cancelada")
	trip.update(dest, dest, true)
	_check(trip.instruction == "Destino próximo" and network.task == -1, "Chegada sem nova busca")
