extends "res://tools/drive_test.gd"
## godot --headless --fixed-fps 60 --path . -- --tool=tracao_test
## Veículos e pedestres sob o clima do jogo. Pista idêntica para todos os tempos.
## A cidade não é necessária no pátio. A última etapa carrega a costa de verdade.

const DT := 1.0 / 60.0


func _run() -> void:
	var weather := Weather.build(self, 2026)
	weather.set_process(false)
	var yard := Node3D.new()
	add_child(yard)
	_box(yard, Vector3(400, 1, 400), Transform3D(Basis.IDENTITY, Vector3(0, -0.5, 0)))
	var dry := await _braking(yard, weather, "sol", 0.0)
	var shower := await _braking(yard, weather, "chuva", 8.0)
	var storm := await _braking(yard, weather, "temporal", 16.0)
	if dry < 8.0 or dry > 12.0 or not (dry < shower and shower < storm and dry * 1.25 < storm):
		_fail("distâncias de frenagem incoerentes")
	var wet_player := Player.new()
	wet_player.process_mode = Node.PROCESS_MODE_DISABLED
	yard.add_child(wet_player)
	wet_player._ground_walk(DT)
	var wet_acceleration := wet_player._foot_accel
	if float(Terrain.ground_at(Vector3.ZERO, true).atrito) < 0.99:
		_fail("a chuva molhou o interior de um prédio")
	var paved := float(Terrain.ground_at(Vector3.ZERO).atrito)
	var aquaplaning := _car(yard, "sedan", Vector3(25, 0, 0))
	aquaplaning.speed = 34.0
	await _frames(2)
	aquaplaning.chassis.sample(DT)
	if aquaplaning.chassis.grip > paved * 0.85:
		_fail("faltou perda de contato na pista encharcada em alta velocidade")
	if Terrain.ground_at(Vector3.ZERO).atrito != paved:
		_fail("alterou a configuração compartilhada do piso")
	weather.force_stable("sol")
	wet_player._ground_walk(1.0)
	if wet_player._foot_accel <= wet_acceleration or not is_equal_approx(wet_player._foot_accel, 18.0):
		_fail("aceleração dos pés não acompanhou o estado do piso")
	await _dynamics(yard)
	yard.queue_free()
	await _frames(2)
	await _world_surface()
	print("Tração e piso. Falhas %d" % _fails)
	get_tree().quit(1 if _fails else 0)


func _braking(yard: Node3D, weather: Weather, state: String, lane: float) -> float:
	weather.force_stable(state)
	var car := _car(yard, "sedan", Vector3(lane, 0, -100))
	await _frames(2)
	car.speed = 50.0 / 3.6
	var start := car.global_position
	for i in 250:
		car.drive(DT, 0.0, 1.0, 0.0, false)
		await get_tree().physics_frame
		if car.speed < 0.05:
			break
	var dist := car.global_position.distance_to(start)
	print("Freada de 50 km/h com %s em %.2f m, aderência %.2f" % [state, dist, car.chassis.grip])
	for i in 8:
		car.drive(DT, 0.0, 1.0, 0.0, false)
		await get_tree().physics_frame
	if absf(car.speed) > 0.05:
		_fail("o pedal passou da freada para a ré sem parar")
	for i in 20:
		car.drive(DT, 0.0, 1.0, 0.0, false)
		await get_tree().physics_frame
	if car.speed > -0.12:
		_fail("manter o pedal pressionado não engatou a ré")
	return dist


func _dynamics(yard: Node3D) -> void:
	var angle := atan(0.15)
	var incline := Basis(Vector3.RIGHT, -angle)
	_box(yard, Vector3(32, 1, 100), Transform3D(incline, Vector3(100, 10, 0) - incline.y * 0.5))
	var uphill := _car(yard, "sedan", Vector3(90, 10, 0))
	var downhill := _car(yard, "sedan", Vector3(100, 10, 0), PI)
	var parked := _car(yard, "sedan", Vector3(110, 10, 0))
	var mud := _car(yard, "sedan", Vector3(-10, 0, 0))
	mud.chassis.fixed_ground = Terrain.conditions("terra", 1.0)
	var drift := _car(yard, "sedan", Vector3(-40, 0, 0))
	var flying := _car(yard, "sedan", Vector3(-80, 4, 0))
	drift.speed = 80.0 / 3.6
	flying.speed = 16.0
	uphill.speed = 12.0
	downhill.speed = 12.0
	await _frames(2)
	var slide := 0.0
	var drift_gain := 0.0
	var airborne_error := 0.0
	for i in 90:
		uphill.drive(DT, 0.0, 0.0, 0.0, false)
		downhill.drive(DT, 0.0, 0.0, 0.0, false)
		parked.drive(DT, 0.0, 0.0, 0.0, true)
		mud.drive(DT, 1.0, 0.0, 0.0, false)
		var before := Vector2(drift.speed, drift.chassis.v_lat).length()
		drift.drive(DT, 0.0, 0.0, 1.0, i > 20)
		drift_gain = maxf(drift_gain, drift.velocity.length() - before)
		slide = maxf(slide, drift.chassis.sliding)
		if i < 40:
			flying.drive(DT, 0.0, 1.0, 1.0, true)
			airborne_error = maxf(airborne_error, flying.velocity.distance_to(Vector3.BACK * 16.0))
		await get_tree().physics_frame
	print("Aclive/declive em 15%% com motor solto %.2f / %.2f m/s. Lama %.2f m/s. Derrapagem %.2f. Ganho de velocidade por giro %.5f" % [uphill.speed, downhill.speed, mud.speed, slide, drift_gain])
	if downhill.speed - uphill.speed < 3.0 or parked.global_position.distance_to(Vector3(110, 10, 0)) > 0.05:
		_fail("peso na ladeira ou retenção do freio de mão incorreto")
	if mud.speed < 0.5 or mud.chassis.wheelspin < 0.1:
		_fail("a lama deve deixar o veículo arrancar patinando")
	if slide < 0.5 or drift_gain > 0.001:
		_fail("derrapagem ausente ou com ganho de energia")
	if airborne_error > 0.001:
		_fail("o motorista conseguiu frear ou dirigir sem contato com a pista")


func _world_surface() -> void:
	var terrain := Terrain.new()
	terrain.setup({}, [])
	var city := Node3D.new()
	add_child(city)
	var sea := Ocean.build(terrain, city)
	sea.set_process(false)
	var region := CostaVerde.new()
	add_child(region)
	region.set_process(false)
	if not region.setup(terrain, city):
		_fail("mapa regional indisponível")
		return
	var crest := Vector3(16885, 0, -13210)
	region.preload_around(crest, 0)
	crest.y = region.ground_height(crest.x, crest.z)
	var d := Terrain.ground_at(crest)
	print("Duna em %s tem %s e atrito %.2f" % [crest, d.tipo, d.atrito])
	if d.tipo != "areia" or d.andar >= 1.0:
		_fail("piso das dunas não participou da física")
	if Terrain.ground_at(crest + Vector3.UP * 3.0).tipo != "pavimento":
		_fail("a cobertura acima da duna virou areia")
	var line := Vector3(17120, 0, -13210)
	region.preload_around(line, 0)
	var depth := Water.depth_at(line.x, line.z)
	if Water.at_p(line) != sea or depth < 2.0 or Water.depth_at(crest.x, crest.z) > 0.0:
		_fail("coluna de água incorreta na costa regional")
	var amplitudes := []
	for state in ["sol", "temporal"]:
		Weather.current.force_stable(state)
		var amplitude := 0.0
		for j in 240:
			sea.t = j / 10.0
			amplitude = maxf(amplitude, absf(sea.height_at(line.x, line.z) - sea.sea_level - sea.tide))
		amplitudes.append(amplitude)
	print("Fundo do mar %.2f m abaixo da superfície. Excursão máxima com sol/temporal %.2f / %.2f m" % [depth, amplitudes[0], amplitudes[1]])
	if amplitudes[0] <= 0.01 or amplitudes[1] < amplitudes[0] * 1.5:
		_fail("o temporal não agitou o mar fora da fatia")
	var car := Node3D.new()
	add_child(car)
	car.global_position = line
	car.global_position.y = sea.height_at(line.x, line.z) - 0.33
	var drag := sea.car_step(car, DT)
	if absf(drag * drag - sea.car_step(car, DT * 2.0)) > 0.0001:
		_fail("arrasto na água depende da taxa de atualização")
	Weather.current.force_stable("sol")
	var city_road := Vector3(539, 28, -2531)
	region.preload_around(city_road, 0)
	if Terrain.ground_at(city_road).tipo != "pavimento":
		_fail("a ponte foi confundida com a margem")
	# Isola as cabeceiras do tráfego e dos sistemas de campanha.
	if "--pontes" in OS.get_cmdline_user_args():
		var car_test := _car(city, "sedan", city_road)
		for rid: int in [9610, 9292, 7024, 8888, 8145]:
			var run := await _drive_road(car_test, region, region.data.road(rid))
			print("Via %d, %s" % [rid, run])
			if run.hits > 0 or run.dmg > 0.0 or run.stuck or run.off_y >= 1.5:
				_fail("acesso bloqueado na via %d" % rid)
	region.queue_free()
	city.queue_free()
	await _frames(2)
	if terrain.region != null:
		_fail("a fatia manteve o mapa anterior ao sair")
	Terrain.current = null
