extends SceneTree
## Folha da tela de confronto: os dois atletas, a transmissão do jogo e os pacotes da Oficina, no computador, no celular
## deitado e em pé.
## xvfb-run -a -s "-screen 0 1600x900x24" godot --audio-driver Dummy --path . --script res://tools/confronto_sheet.gd -- --out=/tmp/confronto
##   [--so=jogo,sabado,arena] [--tela=pc,deitado,em_pe] [--mais: compara tudo o que a ficha sabe comparar] [--t=segundos]
const FRAMES := {"pc": Vector2i(1600, 900), "deitado": Vector2i(1000, 450), "em_pe": Vector2i(600, 1298)}


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.trim_prefix("--%s=" % k)
	return d


func _initialize() -> void:
	var out := _arg("out", "/tmp/confronto")
	var only := _arg("so", "jogo").split(",", false)
	var screens := _arg("tela", "").split(",", false)
	var at := _arg("t", "3").to_float()
	OS.low_processor_usage_mode = false
	AppSettings.reduce_motion = false
	DirAccess.make_dir_recursive_absolute(out)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	await process_frame
	var w := GameWorld.new()
	w.rng.seed = 101
	var a := FighterGenerator.make(w, "M70", 82, 28)
	var b := FighterGenerator.make(w, "M70", 80, 31)
	w.fighters[a.id] = a
	w.fighters[b.id] = b
	var looks := [["jogo", {}]]
	for p: Array in TvPackage.presets():
		looks.append([p[0], TvPackage.clean(p[2])])
	for look: Array in looks:
		if look[0] not in only:
			continue
		for frame: String in FRAMES:
			if not screens.is_empty() and frame not in screens:
				continue
			var data: Dictionary = look[1].duplicate()
			if "--mais" in OS.get_cmdline_user_args():
				data["ficha"] = TvPackage.TAPE.map(func(o: Array) -> String: return o[0])
			for extra in _arg("campo", "").split(",", false):
				data[extra.get_slice(":", 0)] = extra.get_slice(":", 1) if not extra.get_slice(":", 1).is_valid_float() else extra.get_slice(":", 1).to_float()
			var vp := SubViewport.new()
			vp.size = FRAMES[frame]
			vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			root.add_child(vp)
			var stage := FightStage2D.new()
			stage.setup(w, a, b)
			stage.spatial_view = true
			stage.bout_info = {"event": "CAGEPULSE 12", "slot": "Luta principal", "div": "Leve", "rounds": 5, "title": look[0] == "ouro"}
			stage.bug = {"a": a.short_name().to_upper(), "b": b.short_name().to_upper(), "ta": "C", "tb": "3"}
			stage.set_weigh({"kg": [70.2, 70.3], "night_kg": [77.0, 78.1]})
			TvSkin.on_air = TvSkin.of(data)
			var card: Control = (load(_arg("ficha", "res://scripts/ui/fight2d/versus_card.gd")) as GDScript).new(stage)
			vp.add_child(card)
			card.size = Vector2(FRAMES[frame])
			for i in 2:
				card.call(&"_make", i)
			for _n in 10:
				await process_frame
			card.visible = true
			card.set(&"_k", 1.0)
			card.set(&"_t", at)
			(card.get(&"_front") as Control).size = card.size
			card.call(&"_layout")
			card.queue_redraw()
			(card.get(&"_front") as Control).queue_redraw()
			for _n in 2:
				await process_frame
				await RenderingServer.frame_post_draw
			vp.get_texture().get_image().save_png("%s/%s_%s.png" % [out, frame, look[0]])
			vp.queue_free()
			stage.free()
			await process_frame
	# Um retrato que ainda está saindo procura a árvore depois do fim.
	while not HumanPortrait._queue.is_empty():
		await process_frame
	print("CONFRONTO folha em ", out)
	quit()
