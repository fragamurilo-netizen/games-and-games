extends Node
## Comparação de materiais com câmera, pose e luz fixas.
## --tool=portrait_study --out=/pasta [--ids=patricia,marcio,camila]
var folder := "user://portraits"
var subjects := PackedStringArray(["patricia", "marcio", "camila"])
var camera: Camera3D
var bodies: Array[Node3D] = []
var eyes := []
var failed := false


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Os retratos precisam do renderizador 3D ativo.")
		get_tree().quit(1)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = arg.substr(6)
		elif arg.begins_with("--ids="):
			subjects = arg.substr(6).split(",")
	DirAccess.make_dir_recursive_absolute(folder)
	DB.use_company("agencia")
	var layout := OfficeLayout.new()
	layout.build(DB.office)
	var cast := NpcStore.base_cast(DB.company, layout)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("596c74")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d5e3f2")
	env.ambient_light_energy = 0.51
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssao_enabled = true
	camera = Camera3D.new()
	add_child(camera)
	camera.environment = env
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.position = Vector3(0, 1.52, 2.55)
	camera.size = 0.54
	camera.current = true
	for lighting: Array in [[-31, 36, 1.7, "ffe6ca"], [-10, -63, 0.49, "ebf5ff"], [-28, 140, 1.95, "d6ebff"]]:
		var lamp := DirectionalLight3D.new()
		lamp.rotation_degrees = Vector3(lighting[0], lighting[1], 0)
		lamp.light_energy = lighting[2]
		lamp.shadow_enabled = lamp.light_energy == 1.7
		lamp.light_color = Color(lighting[3])
		add_child(lamp)
	var jobs := []
	for id: String in subjects:
		for person: Dictionary in cast:
			if person.id != id:
				continue
			var look: Dictionary = person.aparencia.duplicate(true)
			look.merge({"nome": person.nome, "sexo": person.sexo, "idade": person.idade}, true)
			jobs.append(HumanBuilder.start(look))
	for i in jobs.size():
		var job: HumanBuilder.BuildJob = jobs[i]
		while not job.done():
			await get_tree().process_frame
		var body := HumanBuilder.assemble(job.take())
		add_child(body)
		var sk: Skeleton3D = body.get_node("esqueleto")
		eyes.append(sk.get_bone_global_rest(HumanBuilder.Bn.OLHO_E).origin.y)
		bodies.append(body)
	if bodies.size() != 3:
		push_error("Escolha três pessoas da agência.")
		get_tree().quit(1)
		return
	await _shot("frente", 0.48, 0.0)
	await _shot("perfil", 0.48, 45.0)
	await _shot("retrato", 0.81, 12.0)
	await _shot("distancia", 1.95, 12.0)
	get_tree().quit(1 if failed else 0)


func _shot(key: String, zoom: float, degrees: float) -> void:
	var wide := zoom > 1.5
	camera.position.y = 0.95 if wide else 1.53
	camera.size = zoom
	for i in bodies.size():
		var body := bodies[i]
		body.position = Vector3((i - 1) * zoom * 0.657, 0 if wide else 1.53 - float(eyes[i]) + 0.118 * zoom, 0.12 if i == 1 else 0.0)
		body.rotation_degrees.y = degrees if i != 2 else -degrees
	for _i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var shot := get_viewport().get_texture().get_image()
	if shot.save_png(folder.path_join(key + ".png")) != OK:
		failed = true
	print("PORTRAIT ", key)
