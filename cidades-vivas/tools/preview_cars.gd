extends Node
## Cada carro sozinho, de perto, de frente (3/4), de trás (3/4) e de lado, para caprichar o visual.
## xvfb-run godot --path . --rendering-driver vulkan -- --tool=preview_cars --out=/tmp/carros [--so=id1,id2] [--hora=15.5]
## --setas=1 (esquerda), -1 (direita) ou 2 (pisca-alerta) fotografa com as luzes acesas, mais a de ré.

var _out := "/tmp/carros"
var _only: Array = []
var _hour := 15.5
var _signal := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--so="):
			_only = Array(a.substr(5).split(","))
		elif a.begins_with("--hora="):
			_hour = float(a.substr(7))
		elif a.begins_with("--setas="):
			_signal = int(a.substr(8))
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	var world := Node3D.new()
	add_child(world)
	var sky := SkyRig.new()
	sky.fixed_hour = _hour
	world.add_child(sky)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	ground.mesh = pm
	ground.material_override = Mats.surface("asfalto")
	world.add_child(ground)
	var rig := CameraRig.new()
	world.add_child(rig)
	for vd: Dictionary in DB.vehicles.values():
		if String(vd.get("classe", "")) != "carro":
			continue
		if not _only.is_empty() and not (String(vd["id"]) in _only):
			continue
		var v := Vehicle.new()
		var cols: Array = vd.get("cores", ["#cccccc"])
		v.setup(vd, Color(cols[0]), {})
		world.add_child(v)
		if _hour > 19.0 or _hour < 5.5:
			v.set_lights(true)
		if _signal != 0:
			v.set_signal(_signal)
			v.set_reverse_light(true)
		var L := float(vd.get("comp", 4.4))
		rig.focus = Vector3(0, 0.75, 0)
		rig.zoom = L * 0.95 + 1.2
		for shot: Array in [["frente", 35.0], ["tras", 215.0], ["lado", 90.0]]:
			rig.yaw_deg = shot[1]
			rig._apply(true)
			await _shot("%s/%s_%s.png" % [_out, vd["id"], shot[0]])
		v.queue_free()
		await get_tree().process_frame
	get_tree().quit()


func _shot(path: String) -> void:
	for i in 4:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(path)
	print("foto: ", path)
