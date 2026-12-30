extends SceneTree
const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d
func _initialize() -> void:
	OS.low_processor_usage_mode = false
	var size := DisplayServer.window_get_size()
	var opens := _arg("abre", "0,0.24").split(",")
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	AppSettings.fight_quality = int(_arg("qualidade", "3"))
	var w := GameWorld.new()
	w.rng.seed = int(_arg("semente", "101"))
	var f := FighterGenerator.make(w, _arg("div", "M77"), 78.0, 0, false, "USA")
	var g := FighterGenerator.make(w, _arg("div", "M77"), 78.0, 0, false, "BRA")
	var st := FightStage2D.new()
	st.setup(w, f, g)
	st.size = size
	st.intro = false
	var view := FightView3D.new()
	view.setup(st)
	view.size = size
	root.add_child(view)
	await process_frame
	st.set_process(false)
	view.set_process(false)
	st._process(1.0 / 60.0)
	view._process(1.0 / 60.0)
	view._hud.visible = false
	for q: Dictionary in view._figs + [view._ref_fig]:
		if q.has("root"):
			q.root.visible = false
	var rig := Studio._studio_rig(w, f, 0)
	var holder := Node3D.new()
	view._vp.add_child(holder)
	var body := Human3D.make(rig, holder)
	Studio._stand(body, rig, HumanLocks.make(rig, holder))
	var views := [["palma", Vector3(-1, .1, .25)], ["dedão", Vector3(-.25, .1, 1)], ["ponta", Vector3(-.55, 1, .35)], ["dorso", Vector3(1, .25, .5)]]
	var sheet := Image.create(size.x * views.size(), size.y * opens.size(), false, Image.FORMAT_RGB8)
	var u := body.unit
	var at := Vector3(0, 0, 0)
	for row in opens.size():
		RenderingServer.render_loop_enabled = false
		var s := 0
		var ch: Transform3D = body.skel.get_bone_global_pose(Human3D.B_CHEST)
		var sh := body.skel.get_bone_global_pose(Human3D.side_bone(s, Body3D.P_UARM)).origin
		var fw := ch.basis.x.normalized()
		var el := sh + fw * 1.1 * u - Vector3.UP * .55 * u
		var wr := el + (fw * .8 + Vector3.UP * .75).normalized() * 1.2 * u
		body.pose_limb(Body3D.side_bone(s, Body3D.P_UARM), sh, el, Vector3.DOWN)
		body.pose_limb(Body3D.side_bone(s, Body3D.P_FARM), el, wr, Vector3.DOWN)
		body._curl[s] = -9.0
		body.pose_hand(s, (Vector3.UP * .7 + ch.basis.z.normalized() * .5), float(opens[row]), 0.0)
		body.settle(body.at(Body3D.B_PELVIS, body.rest_pos[Body3D.B_PELVIS]), fw)
		body.skel.force_update_all_bone_transforms()
		await process_frame
		var pose := body.skel.global_transform * body.skel.get_bone_global_pose(Human3D.B_HAND + s)
		var b := pose.basis.orthonormalized()
		at = pose.origin + b.y * .075 * body.H / 1.8
		var cm := pose.origin.distance_to((body.skel.global_transform * body.skel.get_bone_global_pose(Human3D.B_FING + 6)).origin) / 10.78
		at = pose.origin + b.y * cm * 7.0 - b.x * cm * 2.0
		RenderingServer.render_loop_enabled = true
		for col in views.size():
			var way: Vector3 = (b * (views[col][1] as Vector3)).normalized()
			var cam := view._cam
			cam.fov = 11.0 / float(_arg("zoom", "1"))
			cam.look_at_from_position(at + way * cm * 110.0, at, b.y if absf(way.dot(b.y)) < .8 else b.x)
			cam.near = .05
			if view._lens != null:
				view._lens.set_shader_parameter(&"focus_point", at)
			for k in 3:
				await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(img, Rect2i(Vector2i.ZERO, size), Vector2i(size.x * col, size.y * row))
	sheet.save_png(_arg("out", "/tmp/mao.png"))
	print("ok ", at)
	quit()
