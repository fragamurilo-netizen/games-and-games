extends SceneTree
## Distribuição observada, sem forçar percentuais por categoria.
## --n=2000 --seed=7 --out=res://imagens/1.16.0/validacao/distribuicao.json
## O conjunto principal usa confrontos próximos; um conjunto separado cobre diferenças de rating.

func _initialize() -> void:
	var n := 2000
	var seed_v := 7
	var only: PackedStringArray = []
	var out := "res://imagens/1.16.0/validacao/distribuicao.json"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--n="):
			n = int(arg.substr(4))
		elif arg.begins_with("--seed="):
			seed_v = int(arg.substr(7))
		elif arg.begins_with("--out="):
			out = arg.substr(6)
		elif arg.begins_with("--div="):
			only = arg.substr(6).split(",")
	var report := {"semente": seed_v, "por_divisao": n, "versao": ProjectSettings.get_setting("application/config/version"), "divisoes": [],
		"metodo": "Confrontos gerados de nível próximo; suplemento independente com níveis separados. Rating registrado antes da luta; faixas usam a diferença absoluta observada, não o nível pedido ao gerador."}
	var t0 := Time.get_ticks_msec()
	for div: Dictionary in DataDB.divisions():
		if not only.is_empty() and not String(div["id"]) in only:
			continue
		var w := GameWorld.new()
		w.rng.seed = seed_v + int(hash(div["id"]))
		var row := {"divisao": div["id"], "n": n, "metodos": {"KO": 0, "TKO": 0, "FIN": 0, "DEC": 0, "EMP": 0}, "rating_gap": {}}
		for i in n + maxi(100, n / 5):
			var level := w.rng.randf_range(48.0, 80.0)
			var supplement := i >= n
			var fa := FighterGenerator.make(w, div["id"], level + w.rng.randf_range(-6, 6))
			var fb := FighterGenerator.make(w, div["id"], level + (w.rng.randf_range(12, 30) if supplement else w.rng.randf_range(-6, 6)))
			var sim := FightEngine.new()
			sim.setup(fa, fb, 5 if i % 10 == 0 else 3, false, w.rng, {"narrate": false, "ko": div["ko"]})
			var res := sim.run_all()
			if not supplement:
				row["metodos"][res["method"]] += 1
			var gap := absf(fa.rating - fb.rating)
			var band := "0–99" if gap < 100 else ("100–199" if gap < 200 else ("200–349" if gap < 350 else "350+"))
			if not row["rating_gap"].has(band):
				row["rating_gap"][band] = {"n": 0, "favorito": 0, "zebra": 0, "empate": 0}
			var bucket: Dictionary = row["rating_gap"][band]
			bucket["n"] += 1
			var winner := int(res["winner"])
			if winner < 0:
				bucket["empate"] += 1
			elif winner == (0 if fa.rating > fb.rating else 1):
				bucket["favorito"] += 1
			else:
				bucket["zebra"] += 1
		report["divisoes"].append(row)
		print(JSON.stringify(row))
	report["duracao_ms"] = Time.get_ticks_msec() - t0
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	var file := FileAccess.open(out, FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t") + "\n")
	print("Distribuição concluída em ", report["duracao_ms"], " ms; ", out)
	quit()
