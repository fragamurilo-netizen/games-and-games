extends Node
## Todos os veículos lado a lado, de perto, de dia e à noite (faróis, sirene), para conferir o visual.
## --modelos=carros para revisar a frota ou --modelos=sedan,cupe_gt para incluir fotos das placas.
## xvfb-run godot --path . --rendering-driver vulkan -- --tool=preview_vehicles --out=/tmp/veiculos

var _models := PackedStringArray()
var _out := "/tmp/veiculos"


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--modelos="):
			_models = a.substr(10).split(",")
		if a.begins_with("--out="):
			_out = a.substr(6)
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
			if v.plate.is_empty():
				continue
			v.show()
			v.position = Vector3.ZERO
			var st: Dictionary = v.parts.seats[0]
			var driver := HumanBuilder.instantiate({"idade": 32, "sexo": "m", "altura": 1.85, "cabelo": "curto", "blusa": "camisa", "cor_blusa": "#b77842", "calca": "calca_jeans"})
			v.parts.root.add_child(driver)
			driver.position = st["p"]
			var anim := HumanAnimator.new()
			anim.setup(driver.get_node("esqueleto"), driver.get_meta("j"), 1)
			anim.sit_in_car(st)
			anim.update(0.1)
			cam.position = v.position + Vector3(4.2, 2.35, v.length * 0.5 + 3.2)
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


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("foto: ", path)
