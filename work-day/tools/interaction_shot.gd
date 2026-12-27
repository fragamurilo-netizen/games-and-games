extends Node
## Captura uma ação da simulação com a malha e o esqueleto do jogo.
## --tool=interaction_shot --empresa=agencia --item=geladeira --frames=36 --out=...
func _ready() -> void:
	var args := {"empresa":"agencia", "item":"geladeira", "frames":"3", "out":"user://objetos"}
	for a in OS.get_cmdline_user_args():
		var pair := a.trim_prefix("--").split("=", true, 1)
		if pair.size() == 2:
			args[pair[0]] = pair[1]
	DirAccess.make_dir_recursive_absolute(args.out)
	var sim := OfficeSim.new()
	sim.setup(args.empresa, "m", 42)
	var builder := OfficeBuilder.new()
	add_child(builder)
	builder.build(sim.layout, {"empresa_nome": sim.company.nome, "andar": sim.layout.data.andar})
	builder.set_daylight(11.0)
	builder.set_lights_on(true)
	CameraRig.cutaway_enabled = false
	RenderingServer.global_shader_parameter_set("cv_cut_height", sim.layout.height + 1.0)
	var camera := Camera3D.new()
	add_child(camera)
	camera.fov = 46
	var worker := Worker.new()
	add_child(worker)
	worker.objects = builder.objects
	worker.setup_boss(sim)
	while not worker.ready_body():
		worker.tick(0, 0)
		await get_tree().process_frame
	for e in sim.staff:
		e.slot = {}
	sim.reserved.clear()
	for item in builder.objects.targets:
		if item.recipe != args.item:
			continue
		var error := builder.objects.use(sim, item.index)
		if not error.is_empty():
			push_error(error)
			get_tree().quit(1)
			return
		while sim.boss.moving:
			sim._boss_update(0.1)
		var xf: Transform3D = item.xf
		camera.position = xf * Vector3(1.22, 2.18, 2.66)
		camera.look_at(xf * Vector3(0, 1.04, 0.45))
		worker._display_ready = false
		var pose: String = sim.boss.pose
		sim.boss.pose = "em_pe"
		worker.tick(0, 0)
		sim.boss.pose = pose
		for frame in 3:
			await RenderingServer.frame_post_draw
		var count := maxi(2, int(args.frames))
		var step := 0
		for frame in count:
			var until := roundi(173.0 * frame / (count - 1))
			while step < until:
				if step == 118:
					sim._boss_release_service()
				builder.objects.advance(sim, 1.0 / 60.0)
				worker.tick(1.0 / 60.0, 1.0 / 60.0)
				step += 1
			await RenderingServer.frame_post_draw
			var path := str(args.out).path_join("%s_%03d.png" % [args.item, frame])
			if get_viewport().get_texture().get_image().save_png(path) != OK:
				push_error(path)
				get_tree().quit(1)
				return
			print(path)
		get_tree().quit()
		return
	push_error("Objeto ausente nesta empresa")
	get_tree().quit(1)
