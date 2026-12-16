extends Node
## Todos os veículos lado a lado, de perto, de dia e à noite (faróis, sirene), para conferir o visual.
## xvfb-run godot --path . --rendering-driver vulkan -- --tool=preview_vehicles --out=/tmp/veiculos

var _out := "/tmp/veiculos"


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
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
		if vd["id"] == "lancha":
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
	for i in 4:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(path)
	print("foto: ", path)
