extends "res://tools/drive_test.gd"
## godot --headless --fixed-fps 60 --path . -- --tool=aceleracao_test

const DT := 1.0 / 60.0


func _run() -> void:
	var yard := Node3D.new()
	add_child(yard)
	_box(yard, Vector3(100, 1, 6000), Transform3D(Basis.IDENTITY, Vector3(0, -0.5, 0)))
	for id in ["hatch", "sedan", "suv"]:
		var car := _car(yard, id, Vector3.ZERO)
		await _frames(2)
		await _check_drive(car)
		car.free()
	print("Aceleração e freio: %d falhas" % _fails)
	get_tree().quit(1 if _fails else 0)


func _check_drive(car: Vehicle) -> void:
	var peak := 0.0
	var vmax := car.max_speed()
	var largest_gain := 0.0
	for i in 1800:
		var before := car.speed
		car.drive(DT, 1.0, 0.0, 0.0, false)
		largest_gain = maxf(largest_gain, (car.speed - before) / DT)
		peak = maxf(peak, car.speed)
		await get_tree().physics_frame
	print("%s chegou a %.2f de %.2f km/h. Maior aceleração %.2f m/s²" % [car.kind, peak * 3.6, vmax * 3.6, largest_gain])
	if peak < vmax * 0.98 or peak > vmax + 0.001 or largest_gain > float(car.def.acel) + 0.01:
		_fail(car.kind + " fora da curva do motor")
	var coast := car.speed
	for i in 60:
		car.drive(DT, 0.0, 0.0, 0.0, false)
		await get_tree().physics_frame
	if car.speed >= coast - 1.0:
		_fail(car.kind + " continuou acelerando sem comando")
	car.speed = vmax + 5.0
	car.drive(DT, 1.0, 0.0, 0.0, false)
	if car.speed >= vmax + 5.0 or car.speed < vmax + 4.8:
		_fail(car.kind + " corrigiu bruscamente velocidade acima do limite")
	for i in 480:
		car.drive(DT, 0.15, 1.0, 0.0, false)
		await get_tree().physics_frame
	if absf(car.speed) > 0.01 or not car.braking:
		_fail(car.kind + " ignorou o freio com os dois pedais pressionados")
	for i in 20:
		car.drive(DT, 1.0, 0.0, 0.0, true)
		await get_tree().physics_frame
	if absf(car.speed) > 0.01:
		_fail(car.kind + " arrancou com freio de mão puxado")
	for i in 600:
		car.drive(DT, 0.0, 1.0, 0.0, false)
		await get_tree().physics_frame
	if absf(car.speed + vmax * 0.25) > 0.02:
		_fail(car.kind + " velocidade de ré fora do limite")
