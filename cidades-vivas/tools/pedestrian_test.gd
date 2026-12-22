extends Node
## godot --headless --path . -- --tool=pedestrian_test
## Cruza uma rua da área inicial com relógio, carros e fila controlados.

var sim := SimWorld.new()
var traffic := Traffic.new()
var failures := 0
var checks := 0


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		printerr("FALHA: ", label)
		failures += 1


func _pedestrian(id: int, x := -5.5) -> Person:
	var p := Person.new()
	p.id = id
	p.state = Person.WALK
	p.on_screen = true
	p.pos = Vector3(x, 0, 5.5)
	p.path = PackedVector3Array([p.pos, Vector3(9, 0, 5.5)])
	p.yaw = PI * 0.5
	return p


func _signal() -> void:
	var p := _pedestrian(1)
	var start := p.pos
	traffic.time = 24.0
	sim._walk(p, 0.1)
	_check(p.path_i == 1 and p.halt and p.pos == start, "entrou no vermelho")
	_check(p.get_meta("gesto_rua", "") == "olhar_faixa", "não olhou para os lados")
	var crowd := Crowd.new()
	var follower := _pedestrian(2, -6.2)
	follower.path_i = 1
	for i in 20:
		crowd.step(0.05, [p, follower], Vector3.INF, null)
	_check(follower.pace < 0.01 and follower.dodge == 0.0, "ultrapassou a fila")
	crowd.step(0.1, [p], p.pos - Vector3.RIGHT * 0.25, null)
	_check(p.pos.x <= start.x + 0.001, "empurrão colocou alguém na pista")
	traffic.time = 42.0
	sim._walk(p, 0.1)
	_check(p.pos == start and p.halt, "furou o sinal depois de esperar")
	traffic.time = traffic.net.cycle() + 1.0
	for i in 35:
		crowd.step(0.05, [p], Vector3.INF, null)
		sim._walk(p, 0.05)
		traffic.time += 0.05
	_check(not p.halt and p.pos.x > -4.0, "não retomou a caminhada")
	traffic.time += 24.0
	var before := p.pos.x
	sim._walk(p, 0.1)
	_check(not p.halt and p.pos.x > before, "parou no asfalto após mudança de sinal")
	var late := _pedestrian(3)
	traffic.time = traffic.net.green + 0.7
	sim._walk(late, 0.1)
	traffic.time += 1.0
	sim._walk(late, 0.1)
	_check(late.halt and late.pos.x == start.x, "iniciou a travessia no amarelo")


func _cars() -> void:
	var v := Vehicle.new()
	add_child(v)
	var p := _pedestrian(7)
	p.path_i = 1
	traffic.time = 50.0
	v.mode = Vehicle.PLAYER
	v.position = p.pos + Vector3(2.2, 0, 6)
	v.velocity = Vector3.FORWARD * 12
	_check(Intent.local_wait(p, traffic, v) and p.get_meta("gesto_rua", "") == "recuo_faixa", "ignorou o carro do jogador")
	traffic.time += 1.0
	v.position.z -= 12.0
	_check(not Intent.local_wait(p, traffic, v), "esperou depois que a traseira passou")
	v.position = p.pos + Vector3(2.2, 4, 6)
	traffic.time += 1.0
	_check(not Intent.local_wait(p, traffic, v), "esperou carro de um viaduto")
	var c := Traffic.Car.new()
	c.v = v
	c.spd = 12.0
	traffic.cars.append(c)
	for side in [-1, 1]:
		v.position = p.pos + Vector3(2.2, 0, side * 6.0)
		v.rotation.y = 0.0 if side < 0 else PI
		var risk := traffic.crossing_risk(p.pos, Vector3.RIGHT, false, 12, 1.25)
		_check(absi(risk) == 2, "não percebeu carro vindo do lado %d" % side)
	traffic.cars.clear()
	v.free()


func _run() -> void:
	sim.street_traffic = traffic
	traffic.net = RoadNet.new()
	traffic.net.bounds = Rect2(-50, -50, 100, 100)
	var corner := RoadNet.Inter.new()
	corner.lights = true
	corner.half = Vector2(4, 4)
	traffic.net.inters.append(corner)
	_signal()
	_cars()
	traffic.free()
	sim.free()
	print("Pedestres, travessias e fila: %d verificações, %d falhas" % [checks, failures])
	get_tree().quit(1 if failures or checks != 13 else 0)
