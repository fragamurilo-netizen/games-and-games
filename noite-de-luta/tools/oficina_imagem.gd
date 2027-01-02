extends SceneTree
## Fotos da Oficina na luta 3D: o mesmo instante com cada filtro ou cada câmera pronta.
## xvfb-run -a -s "-screen 0 1400x1000x24" godot --audio-driver Dummy --fixed-fps 30 --path . --resolution 960x540 \
##   --script res://tools/oficina_imagem.gd -- --tipo=filtro|camera --dir=/tmp/oficina [--so=cinema,neon] [--cena=trocacao] [--quadros=40] [--qualidade=2] [--joga] [--chao]


func _initialize() -> void:
	var kind := "filtro"
	var dir := "/tmp/oficina"
	var only := PackedStringArray()
	var scene := "trocacao"
	var frames := 40
	var plays := false
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	AppSettings.fight_quality = 2
	AppSettings.sound = false
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		if a.begins_with("--tipo="):
			kind = v
		elif a.begins_with("--dir="):
			dir = v
		elif a.begins_with("--so="):
			only = v.split(",")
		elif a.begins_with("--cena="):
			scene = v
		elif a.begins_with("--quadros="):
			frames = int(v)
		elif a.begins_with("--qualidade="):
			AppSettings.fight_quality = int(v)
		elif a == "--joga":
			plays = true
	DirAccess.make_dir_recursive_absolute(dir)
	await process_frame
	var bench := FightBench.new()
	bench.size = Vector2(DisplayServer.window_get_size())
	root.add_child(bench)
	await bench.meet()
	var rows := [{"id": "", "nome": "padrao", "dados": {}}]
	for row: Dictionary in Workshop.presets(kind):
		if only.is_empty() or String(row.id).trim_prefix("jogo:") in only:
			rows.append(row)
	RenderingServer.render_loop_enabled = false
	for row: Dictionary in rows:
		Workshop.use(kind, row.id)
		if bench.view == null or kind == "camera":
			bench.mount(scene)
			if plays:
				bench.stage.set_direct(0) if bench.stage.has_method(&"set_direct") else null
			bench.lead_in()
			for i in frames:
				bench.advance()
		if kind == "filtro" and bench.view._grade != null:
			bench.view._feed.settle(bench.view._grade)
		RenderingServer.render_loop_enabled = true
		for i in 3:
			await RenderingServer.frame_post_draw
		var name := String(row.id).trim_prefix("jogo:")
		root.get_texture().get_image().save_png("%s/%s.png" % [dir, name if name != "" else "_padrao"])
		RenderingServer.render_loop_enabled = false
		print("foto: %s  plano=%s lente=%.1f olho=%s" % [name, bench.view._shot, bench.view._cam.fov, bench.view._cam.position])
	quit()
