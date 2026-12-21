extends Node3D
## godot --headless --path . -- --tool=car_access_test
## Um pátio isolado exercita o mesmo comando e as transições da partida.

var g
var pl: Player
var v: Vehicle
var checks := 0
var failures := 0


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(reason)


func _animate(expected: int, driver := false) -> void:
	_check(pl.mode == Player.BOARDING and v.has_meta("boarding"), "reservar o carro durante a animação")
	var elapsed := 0.0
	var max_gap := 0.0
	var open := false
	var halfway := false
	var ejected := false
	var visible_body := true
	while pl.mode == Player.BOARDING and elapsed < 3.5:
		var old := pl.body.global_position
		pl._physics_process(1.0 / 60.0)
		elapsed += 1.0 / 60.0
		max_gap = maxf(max_gap, old.distance_to(pl.body.global_position))
		visible_body = visible_body and pl.body.visible
		if pl._access:
			open = open or (pl._access.opened > 0.9 and v._doors != null)
			halfway = halfway or (pl._access.seated > 0.25 and pl._access.seated < 0.75)
			if float(v.get_meta("driver_exit", 0.0)) >= 1.0:
				ejected = true
			if pl._access.seated > 0.1 and driver:
				_check(ejected, "não sentar em cima do motorista")
	_check(pl.mode == expected and elapsed >= 1.0, "chegada ao estado %d" % expected)
	_check(visible_body and open and halfway, "corpo visível passando pela porta aberta")
	_check(max_gap < 0.22, "trajeto contínuo, maior passo %.3f m" % max_gap)
	_check(driver == ejected, "retirada do motorista só no roubo")
	_check(not v.has_meta("boarding") and not v.has_meta("driver_exit") and v._doors == null, "fechar e liberar a porta")


func _run() -> void:
	g = load("res://scripts/game_root.gd").new()
	add_child(g)
	if not g.built:
		await g.ready_to_play
	pl = g.player
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(45, 1, 45)
	shape.shape = box
	ground.add_child(shape)
	add_child(ground)
	ground.position = Vector3(10, 155, 0)
	await get_tree().physics_frame
	v = Vehicle.new()
	v.setup(DB.vehicles.sedan, Color.BLUE)
	add_child(v)
	v.position = ground.position + Vector3.UP * 0.5
	v.rotation.y = 0.76
	g.traffic.parked.append(v)
	pl.release_for_teleport()
	pl.global_position = v.exit_point() + Vector3.UP * 0.06
	v.locked = true
	v.speed = 6.0
	pl._try_enter_vehicle()
	_check(pl.mode == Player.FOOT, "impedir entrada em velocidade")
	v.speed = 0.0
	pl._try_enter_vehicle()
	var pending := pl._access
	pl._try_enter_vehicle()
	_check(pl._access == pending, "ignorar comando repetido")
	_animate(Player.DRIVE)
	_check(not v.locked and v.mode == Vehicle.PLAYER and pl.vehicle == v, "carro destrancado sob controle do jogador")
	v.speed = 9.0
	pl._exit_vehicle()
	_check(pl.mode == Player.DRIVE, "impedir saída em velocidade")
	v.speed = 0.0
	pl._exit_vehicle()
	_animate(Player.FOOT)
	_check(pl.vehicle == null and v.mode == Vehicle.PARKED, "veículo estacionado")
	var right := v.parts.exit_left
	right.x *= -1.0
	pl.global_position = v.to_global(right)
	pl._try_enter_vehicle()
	for i in 36:
		pl._physics_process(1.0 / 60.0)
	_check(v._doors != null and pl._access.side < 0.0, "porta direita")
	pl.release_for_teleport()
	_check(pl.mode == Player.FOOT and not v.has_meta("boarding") and v._doors == null, "cancelamento pelo mapa")
	g.traffic.parked.erase(v)
	var car := Traffic.Car.new()
	car.v = v
	g.traffic.cars.append(car)
	v.set_mode(Vehicle.AI)
	pl.global_position = v.exit_point()
	pl._try_enter_vehicle()
	_animate(Player.DRIVE, true)
	_check(g.traffic.car_of(v) == null and v in g.loose_vehicles, "transferência única do carro")
	pl._exit_vehicle()
	_animate(Player.FOOT)
	_check(g.all_vehicles().count(v) == 1 and pl._nearest_vehicle(3.2) == v, "reencontrar o carro que foi tomado")
	pl._try_enter_vehicle()
	_animate(Player.DRIVE)
	Input.action_press("mover_frente")
	Pad.active = false
	pl._drive(1.0 / 60.0)
	Input.action_release("mover_frente")
	_check(absf(v.speed) < 0.05, "movimento vertical do analógico após mexer o mouse não acelera")
	Input.action_press("pedal_frente")
	for i in 12:
		pl._drive(1.0 / 60.0)
	Input.action_release("pedal_frente")
	_check(v.speed > 0.2, "pedal do teclado acelera")
	pl.release_for_teleport()
	_check(pl.mode == Player.FOOT and v.mode == Vehicle.PARKED, "saída forçada independente da velocidade")
	# O táxi mantém o motorista e a viagem. Só o passageiro muda de lugar.
	g.loose_vehicles.erase(v)
	v.is_taxi = true
	v.set_mode(Vehicle.AI)
	g.traffic.cars.append(car)
	pl.global_position = v.exit_point()
	pl._try_enter_vehicle()
	_check(pl.mode == Player.FOOT, "o passageiro não entra por cima do taxista")
	pl.global_position = v.to_global(right)
	pl._try_enter_vehicle()
	_animate(Player.TAXI)
	_check(v.mode == Vehicle.AI and g.traffic.car_of(v) == car, "condutor do táxi preservado")
	pl._taxi_leave()
	_animate(Player.FOOT)
	_check(pl._taxi == null and car.taxi_job.is_empty(), "táxi liberado depois de fechar a porta")
	g.traffic.release(v)
	print("Acesso aos carros · %d verificações, %d falhas" % [checks, failures])
	get_tree().quit(1 if failures else 0)
