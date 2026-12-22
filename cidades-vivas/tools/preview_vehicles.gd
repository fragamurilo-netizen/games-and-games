extends Node
## Todos os veículos lado a lado, de perto, de dia e à noite (faróis, sirene), para conferir o visual.
## --modelos=carros para revisar a frota ou --modelos=sedan,cupe_gt para incluir fotos das placas.
## xvfb-run godot --path . --rendering-driver vulkan -- --tool=preview_vehicles --out=/tmp/veiculos

var _models := PackedStringArray()
var _out := "/tmp/veiculos"
var _naked := false      # --sem_gente: moto estacionada no descanso
var _inside := false     # --dentro: visão de quem dirige, painel, bancos e porta aberta
var _rider2 := false     # --garupa: leva passageiro nas motos


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--modelos="):
			_models = a.substr(10).split(",")
		if a.begins_with("--out="):
			_out = a.substr(6)
		if a == "--sem_gente":
			_naked = true
		if a == "--dentro":
			_inside = true
		if a == "--garupa":
			_rider2 = true
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	var world := Node3D.new()
	add_child(world)
	var sky := SkyRig.new()
	sky.fixed_hour = 15.5
	world.add_child(sky)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	ground.mesh = pm
	ground.material_override = Mats.surface("asfalto")
	world.add_child(ground)
	var t0 := Time.get_ticks_msec()
	var x := -14.0
	var vs: Array = []
	for vd: Dictionary in DB.vehicles.values():
		if "carros" in _models:
			if vd.get("classe") != "carro":
				continue
		elif vd["id"] == "lancha" or (not _models.is_empty() and not vd["id"] in _models):
			continue
		var v := Vehicle.new()
		var cols: Array = vd.get("cores", ["#cccccc"])
		v.setup(vd, Color(cols[0]), {"letreiro": "12  ORLA"})
		world.add_child(v)
		var w := float(vd.get("larg", 1.7))
		x += w * 0.5 + 0.9
		v.position = Vector3(x, 0, 0)
		x += w * 0.5
		vs.append(v)
	print("%d veículos em %d ms" % [vs.size(), Time.get_ticks_msec() - t0])
	if not _models.is_empty():
		var cam := Camera3D.new()
		world.add_child(cam)
		cam.current = true
		for v: Vehicle in vs:
			v.hide()
		for v: Vehicle in vs:
			if v.parts.seats.is_empty() or v.is_light():
				continue
			v.show()
			v.position = Vector3.ZERO
			var st: Dictionary = v.parts.seats[0]
			var driver := HumanBuilder.instantiate({"idade": 32, "sexo": "m", "altura": 1.85, "cabelo": "curto", "blusa": "camisa", "cor_blusa": "#b77842", "calca": "calca_jeans"})
			v.parts.root.add_child(driver)
			driver.position = st["p"]
			var anim := HumanAnimator.new()
			anim.setup(driver.get_node("esqueleto"), driver.get_meta("j"), 1)
			if st.has("moto"):
				v.set_mode(Vehicle.PLAYER)
				v.set_process(false)
				v.set_physics_process(false)
				anim.ride_moto(st, 0.0 if v.kind == "scooter" else 9.0, 0.0)
				anim._blend = 1.0
				RiderHelmet.put_on(driver, 2, v.kind == "scooter")
				if v.parts.seats.size() > 1 and _rider2:
					var rider := HumanBuilder.instantiate({"idade": 27, "sexo": "f", "altura": 1.66, "cabelo": "longo", "blusa": "camiseta", "cor_blusa": "#4a6f8c", "calca": "calca_jeans"})
					v.parts.root.add_child(rider)
					rider.position = v.parts.seats[1]["p"]
					var a2 := HumanAnimator.new()
					a2.setup(rider.get_node("esqueleto"), rider.get_meta("j"), 2)
					a2.ride_moto(v.parts.seats[1], 9.0, 0.0)
					a2._blend = 1.0
					RiderHelmet.put_on(rider, 3, v.kind == "scooter")
					a2.update(0.5)
			elif st.has("ceiling"):
				anim.sit_in_car(st)
				if st.get("capacete", false):
					RiderHelmet.put_on(driver, 2)
			else:
				anim.seat_h = float(st.get("h", 0.45))
				anim.set_pose(String(st.get("pose", "sentado")), 0.0)
			anim.update(0.1)
			if _naked:
				driver.queue_free()
				v.set_mode(Vehicle.PARKED)
			if v.two_wheels():
				cam.fov = 26
				for q in 3:
					cam.position = [Vector3(2.9, 1.25, 2.9), Vector3(-3.9, 1.0, 0.1), Vector3(-2.3, 1.6, -3.2)][q]
					cam.look_at(Vector3(0, 0.62 if _naked else 0.8, 0.05))
					await _shot("%s/%s_%d.png" % [_out, v.kind, q])
				v.hide()
				continue
			if _inside:
				await _cabin(cam, v, driver, anim)
				v.hide()
				continue
			cam.position = Vector3(-4.6, 1.9, -v.length * 0.5 - 3.0)
			cam.look_at(Vector3(0, float(v.def.alt) * 0.42, -0.4))
			cam.fov = 34
			await _shot("%s/%s_tras.png" % [_out, v.kind])
			cam.position = Vector3(8.6, 1.35, 0.0)
			cam.look_at(Vector3(0, float(v.def.alt) * 0.46, 0))
			await _shot("%s/%s_lado.png" % [_out, v.kind])
			cam.position = v.position + Vector3(3.4, 1.5, v.length * 0.5 + 3.4)
			cam.look_at(v.position + Vector3(0, float(v.def.alt) * 0.5, 0.45))
			cam.fov = 32
			await _shot("%s/%s.png" % [_out, v.kind])
			if "carros" in _models:
				v.hide()
				continue
			cam.position = v.position + Vector3(0, 0.55, v.length * 0.5 + 1.15)
			cam.look_at(v.position + Vector3(0, 0.4, v.length * 0.5))
			await _shot("%s/%s_placa.png" % [_out, v.kind])
			v.hide()
		get_tree().quit()
		return
	var rig := CameraRig.new()
	world.add_child(rig)
	rig.focus = Vector3(-4, 0.8, 0)
	rig.zoom = 9.0
	rig.yaw_deg = 30.0
	rig._apply(true)
	await _shot("%s/carros_frente.png" % _out)
	rig.yaw_deg = 210.0
	rig._apply(true)
	await _shot("%s/carros_tras.png" % _out)
	rig.focus = Vector3(x - 6.0, 0.8, 0)
	rig.yaw_deg = 40.0
	rig.zoom = 10.0
	rig._apply(true)
	await _shot("%s/onibus_motos.png" % _out)
	# noite: faróis, freio e sirene
	sky.fixed_hour = 21.0
	for v: Vehicle in vs:
		v.set_lights(true)
		v.set_brake(true)
		v.siren_on = true
	rig.focus = Vector3(-4, 0.8, 0)
	rig.zoom = 11.0
	rig.yaw_deg = 30.0
	rig._apply(true)
	for i in 10:
		await get_tree().process_frame
	await _shot("%s/noite.png" % _out)
	get_tree().quit()


func _cabin(cam: Camera3D, v: Vehicle, driver: Node3D, anim: HumanAnimator) -> void:
	var eye := v.driver_eye()
	cam.near = 0.03
	cam.fov = 72
	v.steer = 0.12
	v.spin_wheels(0.0)
	anim.wheel_turn = v.steering_angle()
	anim.update(0.6)
	anim.update(0.6)
	var sk: Skeleton3D = driver.get_node("esqueleto")
	sk.set_bone_pose_scale(HumanBuilder.CABECA, Vector3.ONE * 0.001)
	cam.position = eye
	cam.look_at(eye + Vector3(-0.10, -0.20, 1.0))
	await _shot("%s/%s_olhos.png" % [_out, v.kind])
	driver.hide()
	cam.fov = 64
	cam.position = Vector3(0, eye.y - 0.02, eye.z - 0.10)
	cam.look_at(Vector3(0, eye.y - 0.42, eye.z + 0.65))
	await _shot("%s/%s_painel.png" % [_out, v.kind])
	cam.position = Vector3(-0.05, eye.y - 0.03, eye.z + 0.36)
	cam.look_at(Vector3(0.05, eye.y - 0.45, eye.z - 0.6))
	await _shot("%s/%s_bancos.png" % [_out, v.kind])
	v.set_front_door(1.0, 1.0)
	cam.fov = 40
	cam.position = Vector3(2.5, 1.55, eye.z - 0.35)
	cam.look_at(Vector3(0.2, 0.72, eye.z + 0.12))
	await _shot("%s/%s_porta.png" % [_out, v.kind])
	cam.near = 0.05


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("foto: ", path)
