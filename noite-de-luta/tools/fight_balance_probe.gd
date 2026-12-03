extends SceneTree
## Comparação pareada da revisão fisiológica com a implementação anterior.
## --before=res://build/fight_engine_antes_calibragem.gd --n=300
## Só usa nomes fictícios do gerador; a referência empírica fica agregada fora do elenco.

func _initialize() -> void:
	var old_path := ""
	var n := 300
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--before="):
			old_path = arg.substr(9)
		elif arg.begins_with("--n="):
			n = int(arg.substr(4))
	if old_path == "" or not FileAccess.file_exists(old_path):
		printerr("Informe --before com o script anterior sem class_name.")
		quit(1)
		return
	var old: Script = load(old_path)
	var rows: Array = []
	for div: Dictionary in DataDB.divisions():
		var world := GameWorld.new()
		world.rng.seed = 116 + hash(div["id"])
		var counts := [{"KO": 0, "TKO": 0, "FIN": 0, "DEC": 0, "EMP": 0}, {"KO": 0, "TKO": 0, "FIN": 0, "DEC": 0, "EMP": 0}]
		for k in n:
			var level := world.rng.randf_range(48, 82)
			var fa := FighterGenerator.make(world, div["id"], level + world.rng.randf_range(-6, 6))
			var fb := FighterGenerator.make(world, div["id"], level + world.rng.randf_range(-6, 6))
			for variant in 2:
				var r := RandomNumberGenerator.new()
				r.seed = 11600 + k
				var e = old.new() if variant == 0 else FightEngine.new()
				e.setup(fa, fb, 5 if k % 10 == 0 else 3, false, r, {"narrate": false, "ko": div["ko"]})
				var result: Dictionary = e.run_all()
				counts[variant][result["method"]] += 1
		var row := {"divisao": div["id"], "n": n, "antes": counts[0], "depois": counts[1]}
		rows.append(row)
		print(JSON.stringify(row))
	DirAccess.make_dir_recursive_absolute("res://imagens/1.16.0/validacao")
	var f := FileAccess.open("res://imagens/1.16.0/validacao/calibragem-pareada.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"amostra": rows, "antes": old_path, "semente_atletas": 116, "semente_luta": 11600,
		"sha256_antes_sem_class_name": FileAccess.get_sha256(old_path),
		"sha256_depois": FileAccess.get_sha256("res://scripts/systems/fight_engine.gd")}, "\t") + "\n")
	quit()
