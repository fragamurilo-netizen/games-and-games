extends "res://tools/reality/game_shot.gd"

func _r_objetos() -> void:
	g.speed = 0
	var s: RefCounted = g.s
	var p: RefCounted = s.cast[s.player]
	var actor: Node = g.avatars[p.id]
	for i in 400:
		if actor.ready_body(): break
		await get_tree().process_frame
	s.now = 819.0
	s._weather_day(0)
	s._wx.forca = 0.0
	var only := arg("apenas", "")
	if only == "" or only == "objetos":
		g.hud.me._objects()
		await wait(0.6)
		await shot("objetos")
		g.hud.me.close()
	g.cam.set_process(false)
	g.hud.hide()
	g.cam.cam.fov = 46.0
	actor.selected = true
	for item in [["sinuca", Vector3(1.64, 1.33, 1.73), Vector3(0, 1.01, 0.45), 1.99], ["fornada", Vector3(-1.58, 1.52, -0.03), Vector3(0, 1.16, 0.29), 1.49], ["regar", Vector3(-1.57, 1.38, 0.74), Vector3(0, 1.12, 0.31), 1.72]]:
		if only != "" and only != item[0]: continue
		s._end_act(p)
		s.space.leave(p)
		s.do_activity(p, item[0])
		if p.act.is_empty():
			print("indisponível ", item[0])
			continue
		s.now = p.act.ini + 2.0
		p.trip = {}
		var st: Dictionary = g.stage.state(p, g.avatars)
		var pivot := Transform3D(Basis(Vector3.UP, p.yaw), p.loc)
		g.cam.cam.look_at_from_position(pivot * item[1], pivot * item[2])
		for k in 22:
			st.warp = k == 0
			actor.tick(st, item[3] / 22.0, item[3] / 22.0)
		await wait(0.45)
		print(p.loc, "   ", p.yaw, "    ", st.pose, "   ", actor.anim.pose_t)
		await shot(item[0])
	get_tree().quit()
