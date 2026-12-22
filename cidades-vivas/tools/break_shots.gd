extends Node
## Fotos dos quebráveis: inteiros e depois de quebrar (cacos, tábuas, hidrante esguichando).
## xvfb-run godot --path . --rendering-driver vulkan -- --tool=break_shots --out=/tmp/quebra

var _out := "/tmp/quebra"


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
	sky.fixed_hour = 15.0
	world.add_child(sky)
	var ground := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(60, 1, 60)
	cs.shape = bs
	cs.position.y = -0.5
	ground.add_child(cs)
	var gm := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	gm.mesh = pm
	gm.material_override = Mats.surface("calcada")
	ground.add_child(gm)
	world.add_child(ground)
	var items: Array = []
	var x := -3.0
	for obj: String in ["painel_vidro", "cerca_madeira", "hidrante"]:
		var b := Breakable.make(DB.objects[obj], obj, ObjectBuilder.instantiate(obj, 0), Transform3D(Basis.IDENTITY, Vector3(x, 0, 0)))
		world.add_child(b)
		items.append(b)
		x += 3.0
	var rig := CameraRig.new()
	world.add_child(rig)
	rig.focus = Vector3(0, 1.0, 0)
	rig.zoom = 7.0
	rig.yaw_deg = 20.0
	rig._apply(true)
	await _shot("%s/inteiros.png" % _out)
	for b: Breakable in items:
		b.smash(Vector3(0, 0.5, 3.0))
	for i in 25:
		await get_tree().physics_frame
	await _shot("%s/quebrando.png" % _out)
	for i in 90:
		await get_tree().physics_frame
	await _shot("%s/quebrados.png" % _out)
	get_tree().quit()


func _shot(path: String) -> void:
	for i in 3:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(path)
	print("foto: ", path)
