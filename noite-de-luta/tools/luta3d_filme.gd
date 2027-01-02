extends SceneTree
## Filma a luta de verdade do motor na vista 3D, quadro a quadro, para comparar antes e depois de uma mudança.
## xvfb-run -a -s "-screen 0 1400x1000x24" godot --audio-driver Dummy --path . --resolution 720x480 --script res://tools/luta3d_filme.gd -- --dir=/tmp/filme [--de=4] [--ate=16] [--par=boxe,muay_thai] [--semente=11] [--cam=tv|perto|frente|busto|inteiro] [--cada=2] [--div=M77] [--qualidade=2] [--diario] [--placar]
## Depois: ffmpeg -framerate 30 -i /tmp/filme/%04d.png -pix_fmt yuv420p filme.mp4
## `--cam=perto` filma de lado na altura do quadril; `--cam=frente` olha por trás de um atleta, para ver a bacia de frente.

var W := 720
var H := 480


func _initialize() -> void:
	var dir := "/tmp/filme"
	var from := 4.0
	var to := 16.0
	var pair := PackedStringArray(["boxe", "muay_thai"])
	var seed_v := 11
	var cam := "tv"
	var every := 2
	var div := "M77"
	var diary := false
	var board := "--placar" in OS.get_cmdline_user_args()
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	AppSettings.fight_quality = 3
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dir="):
			dir = a.get_slice("=", 1)
		elif a.begins_with("--de="):
			from = float(a.get_slice("=", 1))
		elif a.begins_with("--ate="):
			to = float(a.get_slice("=", 1))
		elif a.begins_with("--par="):
			pair = a.get_slice("=", 1).split(",")
		elif a.begins_with("--semente="):
			seed_v = int(a.get_slice("=", 1))
		elif a.begins_with("--cam="):
			cam = a.get_slice("=", 1)
		elif a.begins_with("--cada="):
			every = maxi(1,int(a.get_slice("=", 1)))
		elif a.begins_with("--div="):
			div = a.get_slice("=", 1)
		elif a == "--diario":
			diary = true
		elif a.begins_with("--qualidade="):
			AppSettings.fight_quality = int(a.get_slice("=", 1))
	var size := DisplayServer.window_get_size()
	W = size.x
	H = size.y
	DirAccess.make_dir_recursive_absolute(dir)
	var w := GameWorld.new()
	w.rng.seed = seed_v
	var fa := FighterGenerator.make(w, div, 74.0, 0, false, "BRA")
	var fb := FighterGenerator.make(w, div, 74.0, 0, false, "USA")
	fa.base = pair[0]
	fb.base = pair[1]
	var e := FightEngine.new()
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	e.setup(fa, fb, 3, false, r, {"narrate": true})
	var st := FightStage2D.new()
	st.setup(w, fa, fb)
	st.time_scale = AppSettings.FIGHT_MOTION[0]
	st.size = Vector2(W, H)
	st.intro = false
	var view := FightView3D.new()
	view.setup(st)
	view.size = Vector2(W, H)
	if board:
		# Como na tela da luta: placar no pé e mais nada.
		st.set_scorebug({"a": fa.last.to_upper(), "b": fb.last.to_upper(), "ta": "C", "tb": "3", "title": "", "rounds": 3})
		st.bout_info = {"event": "CagePulse 1", "div": Matchmaker.division_name(div), "slot": "Luta principal", "rounds": 3, "title": false}
		st.set_theater(true, true)
	root.add_child(view)
	# Só depois de _ready o Godot termina de habilitar _process nos
	# dois nós. Daqui em diante, somente o relógio do filme avança.
	await process_frame
	st.set_process(false)
	view.set_process(false)
	var dt := 1.0 / 60.0
	var clock := 0.0
	var bi := 0
	var real := 0.0
	var tick := 0
	var shot := 0
	var warm := false
	e.begin_round()
	var tail := 0.0
	while tick < ceili(to * 60.0):
		# O filme atravessa o fim do round, o intervalo e a reprise, como a tela da luta.
		if not e.round_live and bi >= e.beats.size() and (clock >= FightEngine.ROUND_S or e.finished):
			tail += dt
			if st.idle() or tail > 40.0:
				if e.finished or e.round_no >= e.rounds:
					break
				e.between_rounds()
				while bi < e.beats.size():
					st.add_beat(e.beats[bi])
					bi += 1
				if e.finished:
					break
				for i in 2:
					e.apply_corner(i)
				e.begin_round()
				clock = 0.0
				tail = 0.0
		if not st.holding():
			clock += dt
		while e.round_live and e.t <= clock:
			e.step_round()
		while bi < e.beats.size() and float((e.beats[bi] as Dictionary)["t"]) <= clock:
			st.add_beat(e.beats[bi])
			bi += 1
		if board:
			st.set_clock(e.round_no, Fmt.clock(maxf(0.0, FightEngine.ROUND_S - clock)))
		st._process(dt)
		view._process(dt)
		real += dt
		tick += 1
		if diary and tick % 12 == 0 and real >= from:
			var act: Dictionary = st._act
			var beat: Dictionary = act.get("b", {})
			print("%6.2f %s/%s %.2f pos=%s plano=%s idade=%.1f gap=%.2f" % [real, act.get("type", "-"), beat.get("k", ""), float(act.get("p", 0.0)), st.st.pos, view._shot, view._shot_age,
				absf((st.rigs[1] as Rig2D).px - (st.rigs[0] as Rig2D).px)])
		if tick < ceili(from * 60.0) or tick % every != 0:
			continue
		# Exige --fixed-fps: entre uma foto e outra a tela não desenha, e o filme sai várias vezes mais rápido.
		RenderingServer.render_loop_enabled = true
		if cam != "tv":
			var a: Vector3 = view._figs[0].frame_hip
			var b: Vector3 = view._figs[1].frame_hip
			var mid := (a + b) * 0.5
			view._hud.visible = false
			if cam == "perto":
				view._cam.fov = 40.0
				view._cam.look_at_from_position(Vector3(mid.x, 4.2, 15.0), Vector3(mid.x, 3.6, 0.0))
			elif cam == "busto":
				# De três quartos, do peito para cima do atleta da esquerda: rosto, cabelo, barba, ombro e pele.
				var toward := (b - a).normalized()
				view._cam.fov = 15.0
				view._cam.look_at_from_position(a + toward * 7.0 + Vector3(0, 3.3, 9.0), a + Vector3(0, 2.7, 0))
			elif cam.begins_with("um"):
				# Um atleta só, de corpo inteiro e de perto: um0 ou um1 de lado, um0f de frente, um0t de três quartos.
				var who := int(cam.substr(2, 1))
				var spot: Vector3 = view._figs[who].frame_hip
				var fwd := ((view._figs[1 - who].frame_hip as Vector3) - spot).normalized()
				var off := Vector3(0, 0, 1)
				if cam.ends_with("f"):
					off = (fwd + Vector3(0, 0, 0.25)).normalized()
				elif cam.ends_with("t"):
					off = (fwd + Vector3(0, 0, 1.0)).normalized()
				view._cam.fov = 27.0
				view._cam.look_at_from_position(Vector3(spot.x, 4.3, spot.z) + off * 20.0, Vector3(spot.x, 4.1, spot.z))
			elif cam == "inteiro":
				# Os dois de corpo inteiro, de perto: proporção, músculo, calção, mãos e pés.
				view._cam.fov = 30.0
				view._cam.look_at_from_position(Vector3(mid.x, 4.4, 19.0), Vector3(mid.x, 4.0, 0.0))
			else:
				var back := (a - b).normalized()
				view._cam.fov = 36.0
				view._cam.look_at_from_position(a + back * 11.0 + Vector3(0, 1.6, 0), b + Vector3(0, 0.6, 0))
		# Esperar o quadro renderizado, sem deixar o relógio de parede
		# avançar o movimento entre a pose calculada e a foto.
		var elapsed := view._t
		await RenderingServer.frame_post_draw
		if view._t != elapsed or st.is_processing():
			push_error("Relógio da cena avançou durante a captura")
			quit(1)
			return
		if not warm:
			# A primeira leitura da tela depois de andar a luta sem desenhar sai preta: o filme começa na seguinte.
			warm = true
			await RenderingServer.frame_post_draw
		root.get_texture().get_image().get_region(Rect2i(0, 0, W, H)).save_png("%s/%04d.png" % [dir, shot])
		shot += 1
		RenderingServer.render_loop_enabled = every <= 2
	print("quadros=%d em %s" % [shot, dir])
	quit()
