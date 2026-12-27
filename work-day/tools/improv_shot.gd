extends Node
## --tool=improv_shot --out=/tmp/lance
## Enquadra a ação e a reação na mesma tomada de cinco segundos.
func _ready() -> void:
	var out := "user://lance"
	var photos := "--photos" in OS.get_cmdline_user_args()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out)
	var sim := OfficeSim.new()
	sim.setup("agencia", "m", 78)
	sim._next_check = INF
	var e: Employee = sim.by_id.camila
	e.status = "presente"
	e.moving = false
	e.pos = Vector3(6.32, 0, 3.08)
	e.yaw = -1.11
	e.pose = "em_pe"
	e.slot = {}
	sim.boss.merge({"pos":Vector3(3.91, 0.0, 4.35), "pose":"em_pe", "sentado":false, "yaw":PI * 0.5}, true)
	var boss := Worker.new()
	var peer := Worker.new()
	boss.setup_boss(sim)
	peer.setup_employee(e,sim)
	add_child(boss)
	add_child(peer)
	while not boss.ready_body() or not peer.ready_body():
		boss.tick(0,0)
		peer.tick(0,0)
		await get_tree().process_frame
	var office := OfficeBuilder.new()
	add_child(office)
	office.build(sim.layout, {"empresa_nome":sim.company.nome, "andar":11})
	office.set_daylight(10.5)
	office.set_lights_on(true)
	CameraRig.cutaway_enabled = false
	RenderingServer.global_shader_parameter_set("cv_cut_height", sim.layout.height + 1.0)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 60
	cam.position = Vector3(5.23,1.36,6.54)
	cam.look_at(Vector3(5.12,1.06,4.35))
	cam.make_current()
	Worker.view_cam = cam
	sim.boss.task = {"acao":"improv","id":"sport","choice":0,"target":"","message":"","quote":1000,"basket":Vector3(6.34,0,4.35)}
	sim.improv.begin(sim.boss.task)
	print("Lance ",sim.improv.visual("boss")," / plateia ",sim.improv.visual(e.id))
	if sim.improv.active.is_empty():
		get_tree().quit(1)
		return
	for i in 3:
		await RenderingServer.frame_post_draw
	for frame in 50:
		for i in 6:
			sim.tick(1.0/90.0)
			boss.tick(1.0/60.0,1.0/60.0)
			peer.tick(1.0/60.0,1.0/60.0)
		if photos and not frame in [24, 31, 33, 36, 43]:
			continue
		boss._bubble.hide()
		peer._bubble.hide()
		await RenderingServer.frame_post_draw
		var path := out.path_join("lance_%04d.png" % frame)
		if get_viewport().get_texture().get_image().save_png(path) != OK:
			push_error(path)
			get_tree().quit(1)
			return
	Worker.view_cam = null
	for node in get_children():
		node.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit()
