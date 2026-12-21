extends Node
## godot --path . -- --tool=gps_shots --out=/tmp/gps
## Sem saída de imagem, confere navegação e controles com o mapa pausado.
var g: Node
var output := ""
var failures := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			output = a.substr(6)
	if output != "":
		DirAccess.make_dir_recursive_absolute(output)
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_viewport().disable_3d = true
	_run.call_deferred()


func _ready_route() -> void:
	var until := Time.get_ticks_msec() + 15000
	while g.hud.gps.network.task != -1 and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	if g.hud.route.size() < 2:
		printerr("ERROR: GPS sem rota para ", g.hud.waypoint)
		failures += 1


func _shot(label: String, frames: int) -> void:
	for i in frames:
		await get_tree().process_frame
	if output == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(output.path_join(label + ".png"))


func _run() -> void:
	g = load("res://scripts/game_root.gd").new()
	add_child(g)
	for i in 12:
		await get_tree().process_frame
	var sm: StateMap = g.state_map
	g.hud.set_waypoint(Vector3(-100, 0, 30))
	await _ready_route()
	await _shot("hud", 8)
	if output != "" and DisplayServer.get_name() != "headless":
		g.hud.map_view.get_texture().get_image().save_png(output.path_join("mini.png"))
	sm.open()
	sm.fit_route()
	await _shot("percurso", 55)
	sm.mark_world(Vector2(-4768.5, -32343.3))
	sm._mark_gps()
	sm.fit_route()
	await _ready_route()
	await _shot("estadual", 5)
	if not g.hud.gps.has_ferry:
		printerr("ERROR: travessia sem indicação da balsa")
		failures += 1
	sm._clear_gps()
	sm.center = Vector2(0, -60)
	sm.zoom = 2.8
	await _shot("orla", 12)
	sm._toggle_waypoint(sm._to_screen(Vector2(35, 20)))
	await _ready_route()
	sm._switch_mode()
	await _ready_route()
	sm._switch_mode()
	await _ready_route()
	sm._clear_gps()
	sm.close()
	if g.hud.waypoint.is_finite() or get_tree().paused:
		failures += 1
	print("GPS • interface • %d falhas" % failures)
	get_tree().quit(1 if failures else 0)
