extends Node
## --tool=story_shot --company=agencia --out=... (Vulkan)
## --record salva um trecho da conversa em PNGs numerados a 12 fps.
const FPS := 12

func _ready() -> void:
	var out := "user://historia"
	var id := "agencia"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		if a.begins_with("--company="):
			id = a.substr(10)
	DirAccess.make_dir_recursive_absolute(out)
	var g: Node = load("res://scripts/game.gd").new()
	add_child(g)
	g.set_process(false)
	g._start(id)
	g.sim.hour = 10.0
	g.builder.set_daylight(g.sim.hour)
	g.builder.set_lights_on(true)
	var actors: Dictionary = g.story.arc.actors()
	var team: Array = [g.boss_w, g.workers[actors.a.id], g.workers[actors.b.id]]
	print("Montando protagonistas de ", id)
	var deadline := Time.get_ticks_msec() + 180000
	while not team.all(func(w: Worker) -> bool: return w.ready_body()):
		if Time.get_ticks_msec() > deadline:
			push_error("O elenco da história não ficou pronto")
			get_tree().quit(1)
			return
		for w: Worker in team:
			w.tick(0.0, 0.0)
		await get_tree().process_frame
	var story: Node = g.story
	story.auto_play = false
	story.play(0)
	if story.stage == null:
		push_error("A cena não foi aberta")
		get_tree().quit(1)
		return
	print("Cena pronta ", story.arc.book.title)
	var result := OK
	if "--record" in OS.get_cmdline_user_args():
		result = await _record(story, out)
	else:
		result = await _shots(story, out, id)
	story.close()
	g.queue_free()
	await get_tree().process_frame
	get_tree().quit(result)


func _shots(story: Node, out: String, id: String) -> Error:
	for i in 6:
		for step in 25:
			story.step(1.0 / 30.0, false)
		for settle in 3:
			await RenderingServer.frame_post_draw
		var path := out.path_join("%s_%02d.png" % [id, i])
		var error := get_viewport().get_texture().get_image().save_png(path)
		if error != OK:
			return error
		print(path)
		if story.deciding:
			story.choose(0)
		else:
			story.advance()
	return OK


func _record(story: Node, out: String) -> Error:
	var frame := 0
	story.advance() # A primeira fala é uma tomada da pasta.
	for line in 2:
		var frames := ceili(float(story.stage.duration) * FPS)
		for i in frames:
			for step in 3:
				story.step(1.0 / (FPS * 3.0), false)
			await RenderingServer.frame_post_draw
			var path := out.path_join("story_%04d.png" % frame)
			var error := get_viewport().get_texture().get_image().save_png(path)
			if error != OK:
				return error
			frame += 1
		print(frame, " quadros a ", FPS, " fps")
		story.advance()
	return OK
