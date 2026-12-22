extends Node
## godot --headless --path . -- --tool=gps_test
const GPS := preload("res://scripts/ui/gps_network.gd")
const GpsNavigationScript := preload("res://scripts/ui/gps_navigation.gd")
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
	_smart(cities)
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


## Rota mais rápida, chegada, meia-volta, trânsito parado e manobras faladas.
func _smart(cities: Array) -> void:
	# 1) entre cidades a rota usa mais avenida e rodovia e traz a hora de chegada
	for i in mini(cities.size() - 1, 4):
		var t0 := Time.get_ticks_msec()
		var r := network.solve(cities[i], cities[i + 1], false)
		var ms := Time.get_ticks_msec() - t0
		if r.is_empty():
			continue
		var eta: PackedFloat32Array = r.get("eta", PackedFloat32Array())
		_check(eta.size() == r.line.size(), "Chegada em cada ponto")
		if eta.size() != r.line.size():
			continue
		var fast := 0.0
		for j in r.info.size():
			_check(eta[j] >= eta[j + 1], "Chegada decrescente")
			if (r.info[j] & 15) in [1, 3, 4]:
				fast += r.left[j] - r.left[j + 1]
		print("rápida: %d m, %s, %d%% em avenida/rodovia, %d ms" % [roundi(r.left[0]),
			GpsNavigationScript.eta_text(eta[0]), roundi(fast / maxf(r.left[0], 1.0) * 100.0), ms])
	# 2) quem sai apontando para longe do destino não recebe meia-volta de graça
	var a := Vector3(-35, 0, 30)
	var b := Vector3(265, 0, 30)
	var ahead := network.solve(a, b, false, Vector2(1, 0))
	var back := network.solve(a, b, false, Vector2(-1, 0))
	if not ahead.is_empty() and not back.is_empty():
		print("meia-volta: de frente %s, de costas %s" % [GpsNavigationScript.eta_text(ahead.eta[0]), GpsNavigationScript.eta_text(back.eta[0])])
		_check(float(back.eta[0]) >= float(ahead.eta[0]), "Meia-volta sem custo")
	# 3) trânsito parado no meio da rota: desvia, ou ao menos a chegada fica mais tarde
	if cities.size() >= 2:
		var from: Vector3 = cities[0]
		var to: Vector3 = cities[1]
		var free := network.solve(from, to, false)
		if not free.is_empty():
			var jam: Array = []
			var n: int = free.line.size()
			for j in range(n * 4 / 10, n * 6 / 10):
				jam.append([GPS._flat(free.line[j]), 1.0])
			var slow := network.solve(from, to, false, Vector2.ZERO, jam)
			var shared := 0
			for j in range(n * 4 / 10, n * 6 / 10):
				for q in slow.line:
					if GPS._flat(q).distance_to(GPS._flat(free.line[j])) < 3.0:
						shared += 1
						break
			print("trânsito: livre %s, com fila %s, %d de %d pontos da fila mantidos" % [GpsNavigationScript.eta_text(free.eta[0]),
				GpsNavigationScript.eta_text(slow.eta[0]), shared, n * 6 / 10 - n * 4 / 10])
			_check(shared < n * 6 / 10 - n * 4 / 10 or float(slow.eta[0]) > float(free.eta[0]), "Fila ignorada")
	# 4) dirigindo pela rota, as manobras faladas mudam pelo caminho
	var trip := GpsNavigationScript.new()
	trip.network = network
	var dest: Vector3 = cities[1] if cities.size() > 1 else Vector3(265, 0, 30)
	var here: Vector3 = cities[0] if cities.size() > 0 else Vector3(-35, 0, 30)
	trip.update(here, dest, false)
	while network.task != -1:
		OS.delay_msec(1)
		trip.update(here, dest, false)
	_check(not trip.line.is_empty() and trip.eta_left >= 0.0, "Rota de carro")
	var said := []
	var line := trip.line
	for j in range(0, line.size() - 1):
		for k in 4:
			var p := line[j].lerp(line[j + 1], k / 4.0)
			trip.update(p, dest, false)
			if said.is_empty() or said[-1] != trip.instruction.get_slice(" em ", 0):
				said.append(trip.instruction.get_slice(" em ", 0))
	print("manobras: ", " > ".join(said.slice(0, 30)))
	var turns := said.filter(func(x: String) -> bool: return x.begins_with("Vire") or x.begins_with("Mantenha") or x.begins_with("Pegue") or x.begins_with("Entre"))
	_check(turns.size() >= 2, "Manobras faladas")
