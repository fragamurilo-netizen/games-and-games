extends Node
## Monta um prédio sozinho e tira fotos (fora, com recorte, de noite).
## xvfb-run godot --path . --rendering-driver vulkan -- --tool=preview_building --id=casa_terrea --out=/tmp/prev

var _id := "casa_terrea"
var _out := "/tmp/prev"


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--id="):
			_id = a.substr(5)
		elif a.begins_with("--out="):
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
	pm.size = Vector2(60, 60)
	ground.mesh = pm
	ground.material_override = Mats.surface("grama")
	world.add_child(ground)
	var side := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(60, 0.15, 4)
	side.mesh = sm
	side.position = Vector3(0, 0.075, 10.5)
	side.material_override = Mats.surface("calcada")
	world.add_child(side)
	var index := WorldIndex.new()
	var def: Dictionary = DB.buildings[_id]
	var t0 := Time.get_ticks_msec()
	var b := BuildingBuilder.build(def, {"pos": [0, 0], "rot": 0}, 0, index)
	print("prédio montado em %d ms, %d objetos" % [Time.get_ticks_msec() - t0, index.objects.size()])
	world.add_child(b)
	var rig := CameraRig.new()
	world.add_child(rig)
	rig.focus = Vector3(0, 0, 0)
	rig.zoom = 24.0
	rig._apply(true)
	for i in 4:
		await get_tree().process_frame
	await _shot("%s/%s_fora.png" % [_out, _id])
	rig.yaw_deg = 225.0
	rig._apply(true)
	await _shot("%s/%s_fora_costas.png" % [_out, _id])
	rig.yaw_deg = 45.0
	rig.zoom = 18.0
	rig._apply(true)
	b.set_cut(0)
	RenderingServer.global_shader_parameter_set("cv_cut_building", 0.0)
	RenderingServer.global_shader_parameter_set("cv_focus", Vector3(0, 0.2, 0))
	await _shot("%s/%s_dentro.png" % [_out, _id])
	sky.fixed_hour = 21.0
	sky.update_sky()
	b.set_lights(true)
	await _shot("%s/%s_noite.png" % [_out, _id])
	get_tree().quit()


func _shot(path: String) -> void:
	for i in 3:
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("foto: ", path)
