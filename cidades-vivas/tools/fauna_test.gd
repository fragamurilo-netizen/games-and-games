extends Node
## Verifica todas as variantes e os cavalos. Com --out em modo gráfico, salva uma foto por espécie.
var _out := ""
var _failed := false
var _camera: Camera3D


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out=") and DisplayServer.get_name() != "headless":
			_out = arg.substr(6)
	_run.call_deferred()


func _run() -> void:
	if _out != "":
		DirAccess.make_dir_recursive_absolute(_out)
		_camera = Camera3D.new()
		_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		add_child(_camera)
		var light := DirectionalLight3D.new()
		light.rotation_degrees = Vector3(-48, 35, 0)
		light.light_energy = 1.24
		add_child(light)
		var env := WorldEnvironment.new()
		env.environment = Environment.new()
		env.environment.background_mode = Environment.BG_COLOR
		env.environment.background_color = Color("#cbdbda")
		env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.environment.ambient_light_color = Color.WHITE
		env.environment.ambient_light_energy = 0.36
		add_child(env)
	var count := 0
	for id: String in DB.animals["especies"]:
		var data: Dictionary = DB.animals["especies"][id]
		for i in maxi(1, data.get("variantes", []).size()):
			var model := AnimalBuilder.instantiate(id, i)
			await _verify(model, id, i == 0)
			count += 1
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var breeds: Dictionary = DB.horses["racas"]
	for id: String in breeds:
		var horse := HorseBuilder.instantiate(HorseBuilder.roll(rng, id))
		await _verify(horse, "cavalo", id == breeds.keys()[0])
	print("fauna_test: %d variantes e %d raças de cavalos" % [count, breeds.size()])
	get_tree().quit(1 if _failed else 0)


func _verify(model: Node3D, id: String, photo: bool) -> void:
	add_child(model)
	var textured := false
	var bounds := AABB()
	for node: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node.mesh
		bounds = bounds.merge(node.global_transform * mesh.get_aabb())
		for i in mesh.get_surface_count():
			var m := mesh.surface_get_material(i) as ShaderMaterial
			if m == null:
				continue
			var t := m.get_shader_parameter("coat") as Texture2D
			if t != null and t.get_width() >= 512:
				textured = true
	if not textured:
		push_error("Modelo sem textura: " + id)
		_failed = true
	if _out != "" and photo:
		var center := bounds.get_center()
		_camera.size = maxf(bounds.size.y, bounds.size.z * 0.85) * 1.23
		_camera.position = center + Vector3(4.0, 1.4, 2.0)
		_camera.look_at(center)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, id])
	model.free()
