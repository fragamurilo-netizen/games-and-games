extends SceneTree
## Filma na vista 3D a luta de dois atletas do elenco, para ver o estilo próprio de cada um (`OwnStyle`, 4.33).
## xvfb-run -a -s "-screen 0 1400x1000x24" godot --audio-driver Dummy --path . --resolution 854x480 --script res://tools/estilos_filme.gd -- \
##   --dir=/tmp/filme --par=alex-pereira,magomed-ankalaev [--mundo=real|ficticio] [--de=4] [--ate=24] [--semente=11] [--cam=tv|inteiro]
## Depois: ffmpeg -framerate 30 -i /tmp/filme/%04d.png -pix_fmt yuv420p filme.mp4
## `--mundo=ficticio` filma os personagens do mundo fictício que nascem desses atletas (a chave continua a de origem).
## `--so-golpes` não filma: imprime os golpes do primeiro round de dez em dez segundos, para escolher `--de` e `--ate`.
## Com NDL_SEM_ESTILO_PROPRIO=1 sai o filme de antes, para comparar. Sem `--par` válido, lista as chaves do elenco.


func _initialize() -> void:
	var dir := "/tmp/filme"
	var from := 4.0
	var to := 24.0
	var pair := PackedStringArray()
	var seed_v := 11
	var cam := "tv"
	var world := "real"
	var script_only := false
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
		elif a.begins_with("--mundo="):
			world = a.get_slice("=", 1)
		elif a == "--so-golpes":
			script_only = true
	var size := DisplayServer.window_get_size()
	DirAccess.make_dir_recursive_absolute(dir)
	MirrorWorld.pending = world == "ficticio"
	RealWorld.pending = true
	var w := WorldGenerator.generate(2027)
	var cast := {}
	for f: Fighter in w.fighters.values():
		if RealWorld.is_real_fighter(f) and not f.retired:
			cast[OwnStyle.key(f)] = f
	if pair.size() != 2 or not cast.has(pair[0]) or not cast.has(pair[1]):
		var keys := cast.keys()
		keys.sort()
		print("Use --par=A,B com duas destas chaves:\n", ", ".join(PackedStringArray(keys)))
		quit(1)
		return
	var fa: Fighter = cast[pair[0]]
	var fb: Fighter = cast[pair[1]]
	for f: Fighter in [fa, fb]:
		print("%s: %s | %s | %s" % [f.display_name(), OwnStyle.stand_name(f), OwnStyle.mat_name(f), ", ".join(PackedStringArray(OwnStyle.weapon_names(f)))])
	var e := FightEngine.new()
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	e.setup(fa, fb, 3, false, r, {"narrate": true})
	if script_only:
		# Só o roteiro do primeiro round, de dez em dez segundos, para escolher o trecho a filmar (* é arma do atleta).
		e.begin_round()
		while e.round_live:
			e.step_round()
		var arms := [OwnStyle.card(fa)["armas"], OwnStyle.card(fb)["armas"]]
		var rows := {}
		for beat: Dictionary in e.beats:
			if int(beat.get("r", 1)) != 1 or not String(beat.get("type", "")) in ["golpe", "queda", "gnp", "fin"]:
				continue
			var slot := int(float(beat.get("t", 0.0)) / 10.0)
			var side := int(beat.get("side", 0))
			var k := String(beat.get("k", beat.get("type", "")))
			var mark := ("*" if side in [0, 1] and k in (arms[side] as Array) else "") + k + ("" if side == 0 else "'")
			rows[slot] = String(rows.get(slot, String(beat.get("pos", "")) + ":")) + " " + mark
		for slot: int in rows:
			print("%3d s %s" % [slot * 10, rows[slot]])
		quit()
		return
	var st := FightStage2D.new()
	st.setup(w, fa, fb)
	st.time_scale = AppSettings.FIGHT_MOTION[0]
	st.size = Vector2(size)
	st.intro = false
	var view := FightView3D.new()
	view.setup(st)
	view.size = Vector2(size)
	root.add_child(view)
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
	var thrown := [{}, {}]
	e.begin_round()
	while real < to and e.round_live:
		if not st.holding():
			clock += dt
		while e.round_live and e.t <= clock:
			e.step_round()
		while bi < e.beats.size() and float((e.beats[bi] as Dictionary)["t"]) <= clock:
			var beat: Dictionary = e.beats[bi]
			if String(beat.get("type", "")) == "golpe" and real >= from and int(beat.get("side", -1)) in [0, 1]:
				var k := String(beat.get("k", ""))
				thrown[int(beat.side)][k] = int((thrown[int(beat.side)] as Dictionary).get(k, 0)) + 1
			st.add_beat(beat)
			bi += 1
		st._process(dt)
		view._process(dt)
		real += dt
		tick += 1
		if real < from or tick % 2 != 0:
			continue
		if cam == "inteiro":
			# Os dois de corpo inteiro, de perto: guarda, mãos e pés de cada um.
			var a: Vector3 = view._figs[0].frame_hip
			var b: Vector3 = view._figs[1].frame_hip
			var mid := (a + b) * 0.5
			view._cam.fov = 30.0
			view._cam.look_at_from_position(Vector3(mid.x, 4.4, 19.0), Vector3(mid.x, 4.0, 0.0))
		await process_frame
		if not warm:
			warm = true
			continue
		root.get_texture().get_image().get_region(Rect2i(0, 0, size.x, size.y)).save_png("%s/%04d.png" % [dir, shot])
		shot += 1
	for i in 2:
		print("golpes de %s no trecho: %s" % [[fa, fb][i].display_name(), str(thrown[i])])
	print("quadros=%d em %s" % [shot, dir])
	quit()
