extends SceneTree
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var mode := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mode="): mode = int(a.get_slice("=",1))
	var vp := SubViewport.new()
	vp.size = Vector2i(256,256)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if mode >= 1 and mode != 8 and mode != 10:
		vp.positional_shadow_atlas_size = 8192
	if mode >= 2 and mode != 8 and mode != 11:
		for q in 4:
			vp.set_positional_shadow_atlas_quadrant_subdiv(q, Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_4)
	if mode >= 3:
		RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
	root.add_child(vp)
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color.BLACK
	var we := WorldEnvironment.new(); we.environment = env; vp.add_child(we)
	var cam := Camera3D.new(); vp.add_child(cam); cam.look_at_from_position(Vector3(6,7,11) if mode >= 21 else Vector3(0,30,30), Vector3.ZERO)
	if mode >= 21: cam.fov = 38.0; cam.near = 0.3; cam.far = 640.0
	var floor := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(60,60); floor.mesh = pm; vp.add_child(floor)
	var box := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(3,8,3); box.mesh = bm; box.position = Vector3(0,4,0); box.layers = 2; vp.add_child(box)
	var sp := SpotLight3D.new(); sp.spot_range = 77.0; sp.spot_angle = 27.0; sp.spot_attenuation = 0.55; sp.light_energy = 40.0; sp.shadow_enabled = true
	if mode >= 4:
		sp.light_size = 0.9; sp.shadow_bias = 0.06; sp.shadow_normal_bias = 1.4; sp.shadow_opacity = 0.82; sp.shadow_blur = 1.2
	vp.add_child(sp); sp.look_at_from_position(Vector3(33,40,0), Vector3(0,3,0))
	if mode >= 5:
		sp.queue_free()
		for k in (2 if mode == 9 else 6):
			var a := TAU * (k + 0.5) / 6
			var s2 := SpotLight3D.new(); s2.spot_range = 77.0; s2.spot_angle = 27.0; s2.spot_attenuation = 0.55; s2.light_energy = 3.0; s2.shadow_enabled = true
			s2.light_size = 0.9; s2.shadow_bias = 0.06; s2.shadow_normal_bias = 1.4
			if mode >= 18:
				s2.shadow_opacity = 0.82; s2.shadow_blur = 1.2; s2.spot_angle_attenuation = 0.72; s2.light_specular = 0.9; s2.light_volumetric_fog_energy = 3.0
			if mode >= 19:
				s2.spot_range = 76.95
			if mode >= 20:
				var from := Vector3(sin(a)*36.9, 40.5, cos(a)*36.9)
				s2.transform = Transform3D(Basis.looking_at(Vector3(-sin(a) * 2.0, 3.0, -cos(a) * 2.0) - from, Vector3.UP), from)
				vp.add_child(s2)
			else:
				vp.add_child(s2); s2.look_at_from_position(Vector3(sin(a)*31.5, 40.5, cos(a)*31.5), Vector3(-sin(a)*2.0, 3.0, -cos(a)*2.0))
	if mode >= 31:
		load("res://scripts/ui/fight2d/arena_render.gd").viewport(vp, 3)
	if mode >= 32:
		we.environment = load("res://scripts/ui/fight2d/arena_light.gd").environment(3, Color("#8fb0ff"), Color("#8c8f96"))
		env = we.environment
	if mode == 34:
		env.ambient_light_energy = 0.0
	if mode == 35:
		env.ambient_light_energy = 0.0; env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	if mode == 36:
		env.ambient_light_energy = 0.03
	if mode == 33:
		load("res://scripts/ui/fight2d/arena_render.gd").environment(env, 3, true)
	if mode >= 12:
		vp.msaa_3d = Viewport.MSAA_4X
	if mode >= 13:
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA; vp.use_debanding = true
	if mode >= 14:
		var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-60,21,0); sun.light_energy = 0.3; sun.shadow_enabled = true
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS; sun.directional_shadow_max_distance = 46.0; vp.add_child(sun)
		RenderingServer.directional_shadow_atlas_set_size(8192, true)
	if mode >= 15:
		env.ssao_enabled = true; env.ssil_enabled = true; env.glow_enabled = true
	if mode >= 16:
		env.volumetric_fog_enabled = true; env.volumetric_fog_density = 0.001
	if mode >= 17:
		vp.size = Vector2i(960,540)
	if mode == 6:
		vp.debug_draw = Viewport.DEBUG_DRAW_SHADOW_ATLAS
	if mode == 7:
		RenderingServer.render_loop_enabled = false
	for k in 6:
		await process_frame
	RenderingServer.force_draw()
	var img := vp.get_texture().get_image()
	img.save_png("/tmp/exp/g_spot_%d.png" % mode)
	# sombra esperada à esquerda da caixa (x negativo)
	print("SPOT mode ", mode, " lit=%.3f shadow=%.3f" % [img.get_pixel(128, 200).r, img.get_pixel(90, 120).r])
	quit()
