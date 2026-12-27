extends Node

const Game = preload("res://scripts/reality/game.gd")
var args := {"out": "/tmp/cinema", "tipo": "final", "fps": "0", "seed": "5206", "ator": "0"}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a: args[a.substr(2).get_slice("=", 0)] = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(args.out)
	var g := Game.new()
	g.s = Game.Season.new()
	g.s.create({"participantes": 12, "dias": 21, "modo": "espectador"}, int(args.seed))
	g.ui = CanvasLayer.new()
	g.cam = Game.TvCamera.new()
	g.hud = Control.new()
	g.audio = Game.Audio.new()
	for item: Node in [g.ui, g.cam, g.audio]: add_child(item)
	g.ui.add_child(g.hud)
	g.cam.set_process(false)
	var id := clampi(int(args.ator), 0, 11)
	var other := (id + 1) % 12 if args.tipo == "final" else -1
	if args.ator == "real" and args.tipo == "final":
		g.s.run_until(30.0 * 1440.0)
		if not g.s.finished:
			push_error("temporada ainda não chegou à final")
			get_tree().quit(2)
			return
		id = g.s.champion
		other = g.s.out_order[-1].id
		print("dia ", g.s.day(), " | ganhou ", id, " | vice ", other)
	g.feature(args.tipo, id, other)
	var film: Control = g.replay
	film.set_process(false)
	film.fixed_time = true
	var fps := int(args.fps)
	var n := 0
	var start := Time.get_ticks_msec()
	while film.elapsed < 0:
		film._process(0.01)
		await RenderingServer.frame_post_draw
		if g.replay == null:
			push_error("o avatar não carregou")
			get_tree().quit(1)
			return
	print("montagem ", Time.get_ticks_msec() - start, " ms")
	start = Time.get_ticks_msec()
	var steps := maxi(12, fps)
	while n < 8 * steps:
		if n > 0: film._process(1.0 / steps)
		if fps > 0 or n in [16, 43, 78]:
			await RenderingServer.frame_post_draw
			var file := "%s/%s-%04d.jpg" % [args.out, args.tipo, n]
			var err := get_viewport().get_texture().get_image().save_jpg(file, 0.96)
			if err: push_error("foto %s" % file)
		n += 1
	print("final ", n, " passos em ", Time.get_ticks_msec() - start, " ms")
	film.finish()
	g.offline.free()
	g.refiner.free()
	g.free()
	await get_tree().process_frame
	get_tree().quit()
