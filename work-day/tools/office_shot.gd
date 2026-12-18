extends Node
## Fotos do escritório vazio, sem simulação: para conferir geometria e luz.
## xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver vulkan --resolution 1600x900 -- --tool=office_shot --empresa=agencia --out=/tmp/wd

var out := "user://shots"
var empresa := "agencia"


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--empresa="):
			empresa = a.substr(10)
	DirAccess.make_dir_recursive_absolute(out)
	DB.use_company(empresa)
	var l := OfficeLayout.new()
	l.build(DB.office)
	var b := OfficeBuilder.new()
	add_child(b)
	b.build(l, {"empresa_nome": DB.company.get("nome", ""), "andar": int(l.data.get("andar", 10))})
	b.set_daylight(10.5)
	var rig := CameraRig.new()
	add_child(rig)
	rig.bounds = AABB(Vector3(-2, 0, -2), Vector3(l.W + 4, 2, l.D + 4))
	var views := [
		["geral", Vector3(l.W * 0.5, 0, l.D * 0.5), -35.0, -52.0, 34.0],
		["openspace", Vector3(10.5, 0.5, 12.0), -20.0, -38.0, 12.0],
		["chefe", Vector3(5.0, 0.5, 3.2), 150.0, -40.0, 9.0],
		["recepcao", Vector3(8.0, 0.5, 21.5), 20.0, -34.0, 11.0],
		["hall", Vector3(l.entrance.x, 0.8, l.D + 1.8), 200.0, -24.0, 7.5],
		["parede", Vector3(l.W * 0.5, 1.2, 8.0), 180.0, -14.0, 9.0],
	]
	for v: Array in views:
		rig.target = v[1]
		rig.yaw = deg_to_rad(v[2])
		rig.pitch = deg_to_rad(v[3])
		rig.distance = v[4]
		rig.snap()
		for i in 25:
			await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		img.save_png("%s/%s_%s.png" % [out, empresa, v[0]])
		print("foto ", v[0])
	get_tree().quit()
