extends "res://tools/reality/game_shot.gd"

func _r_clima() -> void:
	g.speed = 0
	g.cam.set_process(false)
	var s: RefCounted = g.s
	var p: RefCounted = s.cast[s.player]
	var actor: Node = g.avatars[p.id]
	actor.selected = true
	s.now = 765.0
	s._weather_day(0)
	s._wx.forca = 0
	s._update(p)
	g.cam.cam.fov = 43.0
	var only := arg("apenas", "")
	for item in [["protetor", 1.4], ["nadar", 1.78], ["toalha", 2.12]]:
		s.do_activity(p, item[0], -1, 1)
		if p.act.is_empty():
			print("indisponível ", item[0])
			continue
		s.now = p.act.ini + minf(9.0, (p.act.ate - p.act.ini) * 0.81)
		p.trip = {}
		var st: Dictionary = g.stage.state(p, g.avatars)
		var pivot := Transform3D(Basis(Vector3.UP, p.yaw), p.loc)
		if item[0] == "nadar":
			g.cam.cam.look_at_from_position(pivot * Vector3(1.9, 1.71, 1.68), pivot * Vector3(0, 0.1, 0))
		else:
			g.cam.cam.look_at_from_position(pivot * Vector3(-0.99, 0.98, 1.93), pivot * Vector3(0, 0.47, 0.12))
		for i in 320:
			if actor.ready_body() and actor.outfit_id == p.outfit: break
			await get_tree().process_frame
		for k in 22:
			st.warp = k == 0
			actor.tick(st, item[1] / 22.0, item[1] / 22.0)
		g.hud.hide()
		await wait(0.32)
		print(item[0], "  ", p.loc, "  pele ", st.wet, "  cabelo ", st.wet_hair, "  proteção ", st.spf)
		if only == "" or only == item[0]: await shot(item[0])
		if item[0] == "nadar" and only in ["", "clima"]:
			g.hud.show()
			g.hud.me._pool()
			await wait(0.36)
			await shot("clima")
			g.hud.me.close()
		s.now = p.act.ate
		s._update(p)
		s._end_act(p)
		s.space.leave(p)
	get_tree().quit()
