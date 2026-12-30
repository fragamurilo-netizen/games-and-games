extends SceneTree
## Prova de que uma otimização não mudou a luta: grava a posição de cada osso, as poses e a câmera, quadro a
## quadro, nas cinco cenas da bancada e em lutas inteiras do motor. Sem tela, passo fixo.
##   godot --headless --audio-driver Dummy --path . --script res://tools/pose_igual.gd -- --out=/tmp/antes [--par=medio] [--cenas=...,luta] [--quadros=300]
## Rode na versão de antes e na de depois e compare com tools/pose_compara.py.
## A cena "luta" recebe os lances de uma luta sorteada pelo motor, com intervalo, até --lances=28.


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _arg(key: String, fallback: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % key):
			return a.get_slice("=", 1)
	return fallback


func _run() -> void:
	var out := _arg("out", "user://pose")
	DirAccess.make_dir_recursive_absolute(out)
	AppSettings.pc_profile = AppSettings.GraphicsProfile.AUTO
	AppSettings.mobile_profile = AppSettings.GraphicsProfile.AUTO
	AppSettings.fight_quality = 1
	AppSettings.world_real = false
	AppSettings.cinema = true
	AppSettings.reduce_motion = false
	var bench: FightBench = load("res://scripts/lab/fight_bench.gd").new()
	root.add_child(bench)
	bench.pair = _arg("par", "medio")
	for code: String in _arg("cenas", "trocacao,clinch,chao,luta").split(","):
		bench.mount("arena" if code == "luta" else code)
		await process_frame
		if code == "luta":
			bench._script = ""
			bench._beats = _bout(bench)
		var bones := FileAccess.open("%s/%s_%s.f32" % [out, bench.pair, code], FileAccess.WRITE)
		var marks := FileAccess.open("%s/%s_%s.txt" % [out, bench.pair, code], FileAccess.WRITE)
		var cost := [0, 0]
		var n := int(_arg("quadros", "300")) * (6 if code == "luta" else 1)
		for i in n:
			bench.advance(FightBench.STEP)
			cost[0] += bench._brain_us
			cost[1] += bench._view_us
			var flat := PackedFloat32Array()
			var where: Transform3D = bench.view._cam.global_transform
			flat.append_array([where.origin.x, where.origin.y, where.origin.z, bench.view._cam.fov])
			for fig: Dictionary in bench.view._figs:
				var skel: Skeleton3D = fig.body.skel
				for bone in skel.get_bone_count():
					var t := skel.get_bone_global_pose(bone)
					flat.append_array([t.origin.x, t.origin.y, t.origin.z, t.basis.x.x, t.basis.y.y, t.basis.z.z])
			var state := []
			for r: Rig2D in bench.stage.rigs + [bench.stage.ref]:
				var keys := r.pose.keys()
				keys.sort()
				state.append([r.px, r.dir, keys.map(func(k: String) -> Variant: return r.pose[k]), r.feet, r.feet_up])
			bones.store_32(flat.size())
			bones.store_buffer(flat.to_byte_array())
			marks.store_line("%s %s %d" % [str(hash(var_to_bytes(state))), "-" if bench.stage._act.is_empty() else String(bench.stage._act.b.type), int(bench.stage._between)])
			if i % 60 == 59:
				await process_frame
		bones.close()
		marks.close()
		print("POSE %-8s %-9s %d quadros · palco %.3f ms · cena %.3f ms" % [bench.pair, code, n, cost[0] / 1000.0 / n, cost[1] / 1000.0 / n])
	bench.clear()
	quit()


## Primeiros lances de uma luta do motor, com os mesmos dois atletas da cena. O fim do primeiro round entra
## antes da hora, para o intervalo (técnicos, banquinho) também ser conferido.
func _bout(bench: FightBench) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = FightBench.SEED
	var e := FightEngine.new()
	e.setup(bench.fighters[0], bench.fighters[1], 3, false, rng, {"narrate": true})
	e.run_all()
	var first := []
	var rest := []
	for b: Dictionary in e.beats:
		if int(b.r) == 1 and first.size() < int(_arg("lances", "28")) and String(b.type) != "fim_round":
			first.append(b.duplicate(true))
		elif int(b.r) == 1 and String(b.type) == "fim_round":
			rest.append(b.duplicate(true))
		elif int(b.r) == 2:
			rest.append(b.duplicate(true))
	print("LANCES %d no primeiro round, %d depois" % [first.size(), rest.size()])
	return first + rest
