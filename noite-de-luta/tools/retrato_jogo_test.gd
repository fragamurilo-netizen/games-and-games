extends SceneTree
## O retrato lido em segundo plano dentro do jogo: gerado e real, arquivo no aparelho, segunda abertura
## e atleta editado. Precisa de janela (ou Xvfb). MUNDO=arquivo reaproveita o mundo da prancha.
## godot --path . --script res://tools/retrato_jogo_test.gd -- [--foto=ARQUIVO.png --slug=nome-sobrenome]
var fails := 0


func check(ok: bool, what: String) -> void:
	print("ok   " if ok else "FALHA ", what)
	fails += int(not ok)


func _initialize() -> void:
	var photo := ""
	var slug := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--foto="): photo = a.substr(7)
		elif a.begins_with("--slug="): slug = a.substr(7)
	await process_frame
	var kept := OS.get_environment("MUNDO")
	RealWorld.pending = true
	var w: GameWorld = GameWorld.from_dict(bytes_to_var(FileAccess.get_file_as_bytes(kept))) if kept != "" and FileAccess.file_exists(kept) else WorldGenerator.generate(2027)
	var drawn: Fighter
	var real: Fighter
	for f: Fighter in w.fighters.values():
		if RealPhotos.eligible(f, w):
			if RealPhotos.slug(f.first, f.last) == slug: real = f
		elif drawn == null and not f.is_female() and HumanPortrait.usable(f, w):
			drawn = f
	check(drawn != null, "ha atleta gerado que pode ser lido")
	await _read(w, drawn, "gerado")
	if real != null:
		check(not HumanPortrait.usable(real, w), "real sem foto nao e lido")
		check(Rig2D.from_fighter(w, real, 1.0).face.portrait_key == "", "real sem foto segue a medida")
		DirAccess.make_dir_recursive_absolute(RealPhotos.DIR)
		DirAccess.copy_absolute(photo, RealPhotos.path_of(real))
		RealPhotos._has.clear()
		await _read(w, real, "real")
		real.look0["portrait_keys"] = ["hs"]
		check(not HumanPortrait.ensure(real, w) and Rig2D.from_fighter(w, real, 1.0).face.portrait_key == "", "real editado segue a edicao")
	var key := HumanPortrait.key_of(drawn, w)
	drawn.look = drawn.look.duplicate()
	drawn.look["hs"] = 3 if int(drawn.look.get("hs", 0)) != 3 else 4
	check(HumanPortrait.key_of(drawn, w) != key, "gerado editado pede outra leitura")
	print("RETRATO NO JOGO: ", fails, " falhas")
	quit(int(fails > 0))


func _read(w: GameWorld, f: Fighter, tag: String) -> void:
	var done := [false]
	var t := Time.get_ticks_msec()
	check(not HumanPortrait.ensure(f, w, func() -> void: done[0] = true), tag + " entra na fila")
	var worst := 0
	var last := Time.get_ticks_msec()
	while not done[0] and Time.get_ticks_msec() - t < 30000:
		await process_frame
		worst = maxi(worst, Time.get_ticks_msec() - last)
		last = Time.get_ticks_msec()
	print("     ", tag, " pronto em ", Time.get_ticks_msec() - t, " ms, maior parada ", worst, " ms")
	check(done[0], tag + " fica pronto")
	var key := HumanPortrait.key_of(f, w)
	check(Rig2D.from_fighter(w, f, 1.0).face.portrait_key == key, tag + " chega ao boneco")
	check(FileAccess.file_exists(HumanPortrait._file(key)), tag + " fica no aparelho")
	var before: Dictionary = HumanPortrait.pack(key)
	HumanPortrait._packs.clear()
	t = Time.get_ticks_msec()
	check(HumanPortrait.ensure(f, w), tag + " reabre do arquivo")
	print("     reaberto em ", Time.get_ticks_msec() - t, " ms")
	var after: Dictionary = HumanPortrait.pack(key)
	check(after.mapa is Texture2D and after.tom == before.tom and after.franja == before.franja, tag + " igual depois de reabrir")
