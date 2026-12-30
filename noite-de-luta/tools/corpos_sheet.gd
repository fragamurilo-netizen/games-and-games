extends SceneTree
## Prancha antes e depois da separação dos corpos: em cima sem ela, embaixo com ela, nos mesmos quadros.
## xvfb-run -a -s "-screen 0 1400x1000x24" godot --audio-driver Dummy --path . --resolution 480x480 --script res://tools/corpos_sheet.gd --
## --out=/tmp/corpos.png --lance=golpe:chute_corpo:body --quadros=18,22,26,32 [--giro=18] [--lente=22]

const DT := 1.0 / 60.0


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	AppSettings.fight_quality = 2
	var part := _arg("lance", "golpe:chute_corpo:body").split(":")
	var marks := Array(_arg("quadros", "18,22,26,32").split(",")).map(func(x: String) -> int: return int(x))
	var turns := Array(_arg("giro", "18").split(",")).map(func(x: String) -> float: return deg_to_rad(float(x)))
	var size := DisplayServer.window_get_size()
	var sheet := Image.create(size.x * marks.size(), size.y * 2 * turns.size(), false, Image.FORMAT_RGB8)
	for pass_n in 2:
		var w := GameWorld.new()
		w.rng.seed = 41
		var a := FighterGenerator.make(w, _arg("peso", "M77"), 74.0, 27, false, "BRA")
		var b := FighterGenerator.make(w, _arg("peso", "M77"), 74.0, 28, false, "USA")
		a.height_cm = 180
		b.height_cm = 180
		a.base = "muay_thai"
		b.base = "boxe"
		VisualIdentity.sync(a)
		VisualIdentity.sync(b)
		var st := FightStage2D.new()
		st.setup(w, a, b)
		st.size = Vector2(size)
		st.intro = false
		st.time_scale = AppSettings.FIGHT_MOTION[0]
		var view := FightView3D.new()
		view.setup(st)
		view.size = Vector2(size)
		view.apart = pass_n == 1
		root.add_child(view)
		st.set_process(false)
		view.set_process(false)
		RenderingServer.render_loop_enabled = false
		await process_frame
		for i in 60:
			st._process(DT)
			view._process(DT)
		var beat := {"r": 1, "t": 5.0, "side": 0, "dist": 1, "cage": false, "g": "", "top": -1, "pos": "solto"}
		match part[0]:
			"golpe":
				beat.merge({"type": "golpe", "k": part[1], "z": part[2], "hit": true, "def": "", "quality": 0.85, "dmg": 0.45, "impulse": 0.7, "cadence": 100}, true)
			"clinch":
				beat.merge({"type": "clinch", "pos": "clinch", "control": 0, "grip": part[1], "cage": part[1] == "grade", "plum": part[1] == "nuca"}, true)
			"queda":
				beat.merge({"type": "queda", "pos": "chao", "td": part[1], "ok": true, "top": 0, "g": "guarda"}, true)
		st.add_beat(beat)
		for tick in int(marks.max()) + 1:
			st._process(DT)
			view._process(DT)
			var col := marks.find(tick)
			if col < 0:
				continue
			var mid := Vector3.ZERO
			for f: Dictionary in view._figs:
				mid += (f.root as Node3D).transform * (f.body._world[Body3D.B_CHEST] as Transform3D).origin.lerp((f.body._world[Body3D.B_PELVIS] as Transform3D).origin, 0.5) * 0.5
			for n in turns.size():
				view._cam.fov = float(_arg("lente", "22"))
				view._cam.look_at_from_position(mid + Vector3(sin(turns[n]) * 17.0, 1.2, cos(turns[n]) * 17.0), mid)
				RenderingServer.render_loop_enabled = true
				await process_frame
				await process_frame
				RenderingServer.render_loop_enabled = false
				var shot := root.get_texture().get_image()
				shot.convert(Image.FORMAT_RGB8)
				sheet.blit_rect(shot, Rect2i(Vector2i.ZERO, size), Vector2i(col * size.x, (n * 2 + pass_n) * size.y))
		view.queue_free()
		await process_frame
	sheet.save_png(_arg("out", "/tmp/corpos.png"))
	quit()
