extends Node
## Gera as imagens do menu com as plantas, materiais e luzes do próprio jogo.
## Godot com Vulkan, --resolution 1600x900 -- --tool=company_shot --out=...
const VIEWS := {
	"agencia": [Vector3(6.8, 1.65, 12.4), Vector3(4.3, 1.1, 10.1), 9.0],
	"advocacia": [Vector3(5.3, 1.55, 4.5), Vector3(2.9, 1.1, 2.2), 16.5],
	"atendimento": [Vector3(4.5, 1.85, 11.9), Vector3(8.5, 1.05, 9.9), 11.0],
}

func _ready() -> void:
	var out := "user://shots"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	var camera := Camera3D.new()
	add_child(camera)
	camera.fov = 42.0
	CameraRig.cutaway_enabled = false
	for id: String in VIEWS:
		var view: Array = VIEWS[id]
		var sim := OfficeSim.new()
		sim.setup(id, "m", 42)
		var owners := {}
		for e in sim.staff:
			if e.mesa != "":
				owners[e.mesa] = e.desk_owner()
		var office := OfficeBuilder.new()
		add_child(office)
		office.build(sim.layout, {"empresa_nome": sim.company["nome"], "andar": sim.layout.data["andar"], "donos": owners})
		office.set_daylight(view[2])
		office.set_lights_on(true)
		RenderingServer.global_shader_parameter_set("cv_cut_height", sim.layout.height + 1.0)
		camera.position = view[0]
		camera.look_at(view[1])
		for frame in 10:
			await RenderingServer.frame_post_draw
		var shot := get_viewport().get_texture().get_image()
		var path := out.path_join(id + ".webp")
		if shot.save_webp(path, true, 0.92) != OK:
			push_error("Erro ao gravar " + path)
			get_tree().quit(1)
			return
		print(path)
		office.queue_free()
		await get_tree().process_frame
	Mats._cache.clear()
	Mats._maps.clear()
	await RenderingServer.frame_post_draw
	get_tree().quit()
