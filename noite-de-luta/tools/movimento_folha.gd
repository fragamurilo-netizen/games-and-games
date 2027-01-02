extends SceneTree
## Fotografa a guarda de atletas do Mundo real na luta 3D, um por vez e todos do mesmo ângulo, para comparar com a transmissão.
## xvfb-run -a -s "-screen 0 800x800x24" godot --audio-driver Dummy --path . --resolution 420x560 --script res://tools/movimento_folha.gd -- \
##   --dir=/tmp/folha --nomes=alex-pereira,ilia-topuria [--fotos=2] [--qualidade=1]
## Sai NOME-0.png, NOME-1.png... Com NDL_SEM_MOVIMENTO=1 sai a guarda de antes.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var dir := "/tmp/folha"
	var names := PackedStringArray(["alex-pereira"])
	var shots := 2
	AppSettings.fight_quality = 1
	AppSettings.sound = false
	AppSettings.music = false
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dir="):
			dir = a.substr(6)
		elif a.begins_with("--nomes="):
			names = a.substr(8).split(",")
		elif a.begins_with("--fotos="):
			shots = int(a.substr(8))
		elif a.begins_with("--qualidade="):
			AppSettings.fight_quality = int(a.substr(12))
	DirAccess.make_dir_recursive_absolute(dir)
	var size := DisplayServer.window_get_size()
	RealWorld.pending = true
	var w := WorldGenerator.generate(2027)
	var cast := {}
	for f: Fighter in w.fighters.values():
		if RealWorld.is_real_fighter(f) and not f.retired:
			cast[OwnStyle.key(f)] = f
	for key in names:
		if not cast.has(key):
			print("fora do elenco: ", key)
			continue
		var fa: Fighter = cast[key]
		var keep := w.rng.state
		w.rng.seed = 41
		var fb := FighterGenerator.make(w, fa.division, 72.0, 0, fa.is_female(), "USA")
		w.rng.state = keep
		fb.base = "mma"
		fb.base2 = ""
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
		var tick := 0
		for shot in shots:
			# Sem golpe nenhum: só a guarda, o passo e as fintas. Cada foto sai uns segundos depois da outra.
			for n in 150 if shot == 0 else 70:
				st._process(1.0 / 60.0)
				view._process(1.0 / 60.0)
				tick += 1
			var hip: Vector3 = view._figs[0].frame_hip
			var foe: Vector3 = view._figs[1].frame_hip
			var front := ((foe - hip) * Vector3(1, 0, 1)).normalized()
			var side := front.cross(Vector3.UP).normalized()
			# Três quartos pela frente, do lado aberto do peito, como a câmera da grade.
			var eye := hip + side * 15.0 + front * 8.5 + Vector3(0, 1.1, 0)
			for lens in 3:
				view._cam.fov = 29.0
				view._cam.look_at_from_position(eye, hip + Vector3(0, 0.15, 0) + front * 0.6, Vector3.UP)
				await process_frame
			root.get_texture().get_image().get_region(Rect2i(0, 0, size.x, size.y)).save_png("%s/%s-%d.png" % [dir, key, shot])
		view.queue_free()
		await process_frame
		print("ok ", key)
	quit()
