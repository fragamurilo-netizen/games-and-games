extends Node3D
## Compara pares de modelos na mesma escala com os materiais e a câmera da partida.
## godot --path . -- --tool=preview_catalogo --out=/tmp/catalogo

const SHOTS := [
	["viagem", "asfalto", "surfe", "camping", 5.65, 0.96, -34.0, 29.0],
	["entregas", "asfalto", "hortifruti", "gas", 5.7, 0.86, -146.0, 34.0],
	["estrada", "asfalto", "trilha", "cupe_raio", 5.6, 0.96, 42.0, 23.0],
	["cerrado", "grama_seca", "lobo_guara", "tamandua", 2.35, 0.52, 62.0, 17.0],
	["aves", "grama", "arara_caninde", "tucano", 1.25, 0.29, 51.0, 18.0],
	["campo", "grama", "cabra", "ovelha", 1.92, 0.48, 46.0, 20.0],
]

var output := ""
var errors := 0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out=") and DisplayServer.get_name() != "headless":
			output = arg.substr(6)
			DirAccess.make_dir_recursive_absolute(output)
	_run.call_deferred()


func _run() -> void:
	var sky := SkyRig.new()
	sky.fixed_hour = 14.5
	add_child(sky)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(80, 80)
	ground.mesh = plane
	add_child(ground)
	var rig := CameraRig.new()
	add_child(rig)
	rig.yaw_deg = 0.0
	for shot: Array in SHOTS:
		var group := Node3D.new()
		add_child(group)
		ground.material_override = Mats.surface(shot[1])
		rig.zoom = float(shot[4]) * 1.24
		rig.focus = Vector3.UP * float(shot[5])
		rig.pitch_deg = -float(shot[7])
		rig._apply(true)
		for i in 2:
			var id: String = shot[2 + i]
			var obj: Node3D
			if DB.vehicles.has(id):
				var model: Dictionary = DB.vehicles[id]
				obj = VehicleCache.build(model, Color(model.cores[0])).root
			elif DB.animals.especies.has(id):
				var animal := Animal.new()
				animal.setup(null, id, 0, Vector3.ZERO, 71)
				animal.state = Animal.IDLE
				animal._animate(0.1)
				obj = animal
			else:
				printerr("Falta o modelo ", id)
				errors += 1
				continue
			group.add_child(obj)
			obj.position.x = (i - 0.5) * float(shot[4]) * 0.89
			obj.rotation_degrees.y = float(shot[6]) * (1.0 if i == 0 else -1.0)
		if output != "":
			for j in 2:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			if get_viewport().get_texture().get_image().save_png(output.path_join(shot[0] + ".png")) != OK:
				errors += 1
		print("Catálogo · ", shot[0], " · ", group.get_child_count(), " modelos")
		group.free()
	get_tree().quit(1 if errors else 0)
