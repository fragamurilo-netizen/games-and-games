extends SceneTree
## Prancha rápida da luta 3D para comparar corpo, rosto, luz e postura antes e depois de uma mudança.
## Cada linha é uma dupla no mesmo instante da luta, vista pela transmissão, de corpo inteiro e de perto.
## xvfb-run -a -s "-screen 0 1400x1000x24" godot --audio-driver Dummy --path . --resolution 960x600 --script res://tools/realismo_sheet.gd -- --out=/tmp/p.png [--div=M77] [--semente=11] [--em=6,9] [--cams=tv,inteiro,a,b] [--par=boxe,muay_thai] [--reais=alex-pereira,jon-jones] [--suor=0.6] [--qualidade=3]

func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


func _initialize() -> void:
	var size := DisplayServer.window_get_size()
	var times := _arg("em", "6").split(",")
	var cams := _arg("cams", "tv,inteiro,a,b").split(",")
	var pair := _arg("par", "boxe,muay_thai").split(",")
	var div := _arg("div", "M77")
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	AppSettings.fight_quality = int(_arg("qualidade", "3"))
	var w := GameWorld.new()
	w.rng.seed = int(_arg("semente", "11"))
	var fa: Fighter
	var fb: Fighter
	var real := _arg("reais", "")
	if real == "":
		fa = FighterGenerator.make(w, div, 74.0, 0, false, "BRA")
		fb = FighterGenerator.make(w, div, 74.0, 0, false, "USA")
	else:
		fa = _real(w, real.get_slice(",", 0))
		fb = _real(w, real.get_slice(",", 1))
	fa.base = pair[0]
	fb.base = pair[1]
	var e := FightEngine.new()
	var r := RandomNumberGenerator.new()
	r.seed = w.rng.seed
	e.setup(fa, fb, 3, false, r, {"narrate": true})
	var st := FightStage2D.new()
	st.setup(w, fa, fb)
	st.time_scale = AppSettings.FIGHT_MOTION[0]
	st.size = size
	st.intro = false
	var view := FightView3D.new()
	view.setup(st)
	view.size = size
	root.add_child(view)
	await process_frame
	st.set_process(false)
	view.set_process(false)
	var sheet := Image.create(size.x * cams.size(), size.y * times.size(), false, Image.FORMAT_RGB8)
	var dt := 1.0 / 60.0
	var clock := 0.0
	var bi := 0
	var now := 0.0
	e.begin_round()
	for row in times.size():
		RenderingServer.render_loop_enabled = false
		while now < float(times[row]) and e.round_live:
			if not st.holding():
				clock += dt
			while e.round_live and e.t <= clock:
				e.step_round()
			while bi < e.beats.size() and float((e.beats[bi] as Dictionary)["t"]) <= clock:
				st.add_beat(e.beats[bi])
				bi += 1
			st._process(dt)
			view._process(dt)
			now += dt
		RenderingServer.render_loop_enabled = true
		var home := view._cam.global_transform
		var fov := view._cam.fov
		var a: Vector3 = view._figs[0].frame_hip
		var b: Vector3 = view._figs[1].frame_hip
		var mid := (a + b) * 0.5
		var toward := (b - a).normalized()
		# A primeira leitura da tela depois de andar a luta sem desenhar sai preta.
		view._hud.visible = false
		for i in 3:
			await process_frame
		for col in cams.size():
			match cams[col]:
				"tv":
					view._cam.global_transform = home
					view._cam.fov = fov
				"inteiro":
					view._cam.fov = 24.0
					view._cam.look_at_from_position(Vector3(mid.x, 5.0, 19.0), Vector3(mid.x, 3.9, 0.0))
				"lado_a":
					view._cam.fov = 21.0
					view._cam.look_at_from_position(a + Vector3(2.0, 0.6, 17.0), a + Vector3(0.6, 0.1, 0))
				"lado_b":
					view._cam.fov = 21.0
					view._cam.look_at_from_position(b + Vector3(-2.0, 0.6, 17.0), b + Vector3(-0.6, 0.1, 0))
				"a":
					view._cam.fov = 15.0
					view._cam.look_at_from_position(a + toward * 7.0 + Vector3(0, 3.3, 9.0), a + Vector3(0, 2.7, 0))
				"b":
					view._cam.fov = 15.0
					view._cam.look_at_from_position(b - toward * 7.0 + Vector3(0, 3.3, 9.0), b + Vector3(0, 2.7, 0))
				"peito":
					view._cam.fov = 17.0
					view._cam.look_at_from_position(b - toward * 11.0 + Vector3(0, 2.2, 10.0), b + Vector3(0, 1.2, 0))
				"cara_a", "cara_b":
					# O rosto em três quartos, do lado do rival.
					var who := 0 if cams[col] == "cara_a" else 1
					var body: Human3D = view._figs[who].body
					var face := body.skel.global_transform * body.skel.get_bone_global_pose(Human3D.B_HEAD).origin
					view._cam.fov = 9.0
					view._cam.look_at_from_position(face + toward * (7.0 if who == 0 else -7.0) + Vector3(0, 0.4, 7.0), face)
				"ombro_a", "ombro_b", "dorso_a", "dorso_b":
					# Escápula e deltoide de trás: o lado que a guarda estica.
					var who := 0 if String(cams[col]).ends_with("a") else 1
					var body: Human3D = view._figs[who].body
					var chest := body.skel.global_transform * body.skel.get_bone_global_pose(Human3D.B_CHEST).origin
					var ahead := toward if who == 0 else -toward
					view._cam.fov = 12.0
					view._cam.look_at_from_position(chest + (ahead * 5.0 if String(cams[col]).begins_with("ombro") else ahead * -7.0) + Vector3(0, 1.6, 8.0), chest + Vector3(0, 0.3, 0))
				"mao_a", "mao_b":
					# As duas luvas de um atleta, vistas do lado do rival e um pouco de cima.
					var who := 0 if cams[col] == "mao_a" else 1
					var body: Human3D = view._figs[who].body
					var hands := (body.skel.get_bone_global_pose(Human3D.B_HAND).origin + body.skel.get_bone_global_pose(Human3D.B_HAND + 1).origin) * 0.5
					hands = body.skel.global_transform * hands
					view._cam.fov = 13.0
					view._cam.look_at_from_position(hands + toward * (6.0 if who == 0 else -6.0) + Vector3(0, 2.2, 8.0), hands)
				"costas":
					view._cam.fov = 26.0
					view._cam.look_at_from_position(a - toward * 9.0 + Vector3(0, 3.5, 7.0), a + Vector3(0, 0.9, 0))
			for i in 3:
				await process_frame
			var img := root.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(img, Rect2i(Vector2i.ZERO, size), Vector2i(size.x * col, size.y * row))
		view._cam.global_transform = home
		view._cam.fov = fov
	sheet.save_png(_arg("out", "/tmp/realismo.png"))
	print("ok")
	quit()


func _real(w: GameWorld, key: String) -> Fighter:
	for f: Fighter in w.fighters.values():
		if String(f.look.get("real_key", "")) == key:
			return f
	return FighterGenerator.make(w, "M77", 80.0, 0, false, "BRA")
