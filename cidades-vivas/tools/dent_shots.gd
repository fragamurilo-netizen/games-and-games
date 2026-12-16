extends Node
## Fotos da lataria: carro inteiro e depois de bater de frente num muro a 45 km/h.
## xvfb-run godot --path . --rendering-driver vulkan -- --tool=dent_shots --out=/tmp/lataria

var _out := "/tmp/lataria"


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _box(world: Node3D, at: Vector3, size: Vector3) -> void:
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = Mats.surface("cimento_liso")
	sb.add_child(mi)
	sb.position = at
	world.add_child(sb)


func _run() -> void:
	var world := Node3D.new()
	add_child(world)
	var sky := SkyRig.new()
	sky.fixed_hour = 15.0
	world.add_child(sky)
	_box(world, Vector3(0, -0.5, 0), Vector3(80, 1, 80))
	_box(world, Vector3(0, 1.0, 6.0), Vector3(6, 2, 0.4))
	var v := Vehicle.new()
	v.setup(DB.vehicles["sedan"], Color(0.15, 0.35, 0.6))
	world.add_child(v)
	v.set_mode(Vehicle.PLAYER)
	v.global_position = Vector3(0, 0, -2.0)
	var rig := CameraRig.new()
	world.add_child(rig)
	rig.focus = Vector3(0, 0.7, 0)
	rig.zoom = 6.0
	rig.yaw_deg = 35.0
	rig._apply(true)
	await _shot("%s/inteiro.png" % _out)
	v.speed = 45.0 / 3.6
	for i in 60:
		v.drive(1.0 / 60.0, 0.6, 0.0, 0.0, false)
		await get_tree().physics_frame
	v.global_position.z -= 2.5      # recua para a frente aparecer
	rig.focus = v.global_position + Vector3(0, 0.7, 1.5)
	rig.yaw_deg = 160.0
	rig.zoom = 4.5
	rig._apply(true)
	await _shot("%s/frente.png" % _out)
	print("amassados: ", v.damage.dents if v.damage else 0, " regiões ", v.damage.region if v.damage else {}, " soltas ", v.damage.dropped.keys() if v.damage else [])
	get_tree().quit()


func _shot(path: String) -> void:
	for i in 3:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(path)
	print("foto: ", path)
