extends "res://tools/drive_test.gd"
## godot --headless --fixed-fps 60 --path . -- --tool=direcao_test [--so=id1,id2]
## Pista de provas: cada veículo a motor do catálogo faz 0 a 100 km/h, freada de 80, curva no
## limite e uma escapada de freio de mão que o motorista corrige. Todos ao mesmo tempo, cada um
## no seu pedaço de asfalto. Imprime a ficha e cobra que os modelos sejam diferentes entre si,
## que ninguém ganhe velocidade do nada e que o carro volte a apontar para a frente.

const DT := 1.0 / 60.0
const GAP := 700.0


func _run() -> void:
	var only: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--so="):
			only = Array(a.substr(5).split(","))
	var yard := Node3D.new()
	add_child(yard)
	var cars: Array = []
	for d: Dictionary in DB.vehicles.values():
		if not d.get("classe") in ["carro", "moto", "onibus", "caminhao"] or d.has("carroceria_base"):
			continue
		if only.is_empty() or d.id in only:
			cars.append(d.id)
	var rows: Array = []
	for i in cars.size():
		var at := Vector3((i % 8) * GAP, 0, (i / 8) * 4000.0)
		_box(yard, Vector3(GAP - 10.0, 1, 3900), Transform3D(Basis.IDENTITY, at + Vector3(0, -0.5, 1500)))
		var v := _car(yard, cars[i], at)
		v.chassis.fixed_ground = {"tipo": "pavimento", "atrito": 1.0}
		rows.append({"v": v, "id": cars[i], "t100": -1.0, "trocas": 0, "marcha": 1})
	await _frames(2)
	# arrancada
	for i in 60 * 30:
		for r: Dictionary in rows:
			var v: Vehicle = r.v
			if r.t100 >= 0.0:
				continue
			v.drive(DT, 1.0, 0.0, 0.0, false)
			if v.power.gear > int(r.marcha):
				r.trocas += 1
			r.marcha = v.power.gear
			if v.speed >= 100.0 / 3.6:
				r.t100 = i * DT
		await get_tree().physics_frame
	# freada de 80 km/h
	await _reset(rows, 80.0 / 3.6)
	for r: Dictionary in rows:
		r.p0 = (r.v as Vehicle).global_position
	for i in 360:
		for r: Dictionary in rows:
			if (r.v as Vehicle).speed > 0.05:
				(r.v as Vehicle).drive(DT, 0.0, 1.0, 0.0, false)
				r.freada = (r.v as Vehicle).global_position.distance_to(r.p0)
		await get_tree().physics_frame
	# curva no limite a 60 km/h, volante todo virado e pé leve
	await _reset(rows, 60.0 / 3.6)
	for r: Dictionary in rows:
		r.g = 0.0
		r.solta = 0.0
	for i in 150:
		for r: Dictionary in rows:
			var v: Vehicle = r.v
			v.drive(DT, 0.4, 0.0, 1.0, false)
			if i > 60:
				r.g = maxf(r.g, absf(v.speed * v.chassis.yaw_rate) / 9.8)
				r.solta = maxf(r.solta, absf(v.chassis.drift_angle(v.speed)))
		await get_tree().physics_frame
	# freio de mão na curva, depois solta e corrige olhando para onde o carro vai
	await _reset(rows, 70.0 / 3.6)
	for r: Dictionary in rows:
		r.angulo = 0.0
		r.ganho = 0.0
	for i in 60 * 5:
		for r: Dictionary in rows:
			var v: Vehicle = r.v
			var before := Vector2(v.speed, v.chassis.v_lat).length()
			if i < 45:
				v.drive(DT, 0.0, 0.0, 0.8, true)
			else:
				v.drive(DT, 0.3, 0.0, 0.0, false)
			r.angulo = maxf(r.angulo, absf(v.chassis.drift_angle(v.speed)))
			if i < 45:
				r.ganho = maxf(r.ganho, v.velocity.length() - before)
			if i == 60 * 5 - 1:
				r.fim = absf(v.chassis.drift_angle(v.speed))
				r.giro_fim = absf(v.chassis.yaw_rate)
		await get_tree().physics_frame
	var times := {}
	for r: Dictionary in rows:
		var v: Vehicle = r.v
		print("%-22s %4d cv %-9s 0-100 %5.1f s  %d trocas  freada80 %5.1f m  curva %.2f g (deriva %4.1f°)  escapada %5.1f° -> %4.1f°" % [
			r.id, v.power.cv, v.power.drive, r.t100, r.trocas, r.freada, r.g, rad_to_deg(r.solta), rad_to_deg(r.angulo), rad_to_deg(r.fim)])
		if r.t100 >= 0.0:
			times["%.1f" % r.t100] = true
		if v.def.classe == "carro":
			_ok(r.t100 > 2.5 and r.t100 < 20.0, "%s faz 0 a 100 em %.1f s" % [r.id, r.t100])
			_ok(r.g > 0.65 and r.g < (1.9 if v.def.get("cockpit", false) else 1.45), "%s curva a %.2f g" % [r.id, r.g])
			_ok(rad_to_deg(r.solta) < 25.0, "%s roda sozinho na curva" % r.id)
			_ok(rad_to_deg(r.angulo) > 12.0, "%s não escapa no freio de mão" % r.id)
			_ok(rad_to_deg(r.fim) < 6.0 and r.giro_fim < 0.3, "%s não volta a apontar para a frente" % r.id)
		_ok(r.ganho < 0.01, "%s ganhou velocidade na derrapagem" % r.id)
		_ok(r.freada < (34.0 if v.def.classe in ["carro", "moto"] else 60.0), "%s freia em %.0f m" % [r.id, r.freada])
	if only.is_empty():
		_ok(times.size() > 20, "modelos demais com a mesma arrancada")
	print("direcao_test: %d veículos, %d falhas" % [rows.size(), _fails])
	get_tree().quit(1 if _fails else 0)


func _ok(cond: bool, msg: String) -> void:
	if not cond:
		_fail(msg)


func _reset(rows: Array, speed: float) -> void:
	for i in rows.size():
		var v: Vehicle = rows[i].v
		v.global_position = Vector3((i % 8) * GAP, 0, (i / 8) * 4000.0)
		v.rotation = Vector3.ZERO
		v.set_mode(Vehicle.PARKED)
		v.set_mode(Vehicle.PLAYER)
		v.speed = speed
		v.velocity = Vector3(0, 0, speed)
		v.steer = 0.0
		v._spin = 0.0
		v._vy = 0.0
		v.power.gear = v.power.gears
		v.chassis._longitudinal = 0.0
	await get_tree().physics_frame
