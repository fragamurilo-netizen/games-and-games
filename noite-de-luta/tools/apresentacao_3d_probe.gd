extends SceneTree
## Mede os dois cantos da apresentação na cena real a 60 Hz.
## godot --headless --path . --script res://tools/apresentacao_3d_probe.gd
## Com tela, --resolution 960x540 e -- --out=/tmp/entrada [--div=F57] [--semente=18] [--q=2].
const STEP := 1.0 / 60.0
var errors := 0


func _arg(key: String, fallback: String) -> String:
	for opt in OS.get_cmdline_user_args():
		if opt.begins_with("--" + key + "="):
			return opt.get_slice("=", 1)
	return fallback


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	OS.low_processor_usage_mode = false
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	AppSettings.fight_quality = int(_arg("q", "1"))
	AppSettings.reduce_motion = false
	var out := _arg("out", "")
	if out != "":
		if DisplayServer.get_name() == "headless" or DirAccess.make_dir_recursive_absolute(out) != OK:
			push_error("Use uma tela e uma pasta gravável para as capturas.")
			quit(1)
			return
		await _measure(DisplayServer.window_get_size(), _arg("div", "M77"), out)
	else:
		await _measure(Vector2i(960, 540), "M77", "")
		await _measure(Vector2i(390, 630), "F57", "")
	print("apresentacao_3d_probe: %d falhas" % errors)
	quit(int(errors > 0))


func _measure(size: Vector2i, div: String, out: String) -> void:
	var w := GameWorld.new()
	w.rng.seed = int(_arg("semente", "18"))
	var a := FighterGenerator.make(w, div, 74., 25, false, "BRA", "boxe")
	var b := FighterGenerator.make(w, div, 74., 25, false, "USA", "wrestling")
	var stage := FightStage2D.new()
	stage.setup(w, a, b)
	stage.production = 0
	stage.walkout = false
	stage.size = size
	var view := FightView3D.new()
	view.setup(stage)
	view.size = size
	root.add_child(view)
	stage.set_process(false)
	view.set_process(false)
	await process_frame
	stage.add_beat({"type":"round", "side":-1, "pos":"solto", "top":-1, "g":"", "cage":false, "dist":1, "r":1, "n":1, "t":0.0})
	var span := [Rect2(), Rect2()]
	var samples := [0, 0]
	print("Apresentação ", div, " ", size)
	for tick in 360:
		stage._process(STEP)
		view._process(STEP)
		var p := stage._intro_p()
		if p >= .44:
			break
		if p < 0.0 or view._scene not in ["azul", "vermelho"]:
			continue
		var i := FightStage2D._intro_who(p)
		var at: Vector3 = view._figs[i].frame_head
		var xy := view._cam.unproject_position(at) / Vector2(view._vp.size)
		span[i] = Rect2(xy, Vector2.ZERO) if samples[i] == 0 else span[i].expand(xy)
		samples[i] += 1
		if not xy.is_finite() or view._cam.is_position_behind(at) or not Rect2(.19,.10,.62,.48).has_point(xy):
			errors += 1
		if out != "" and samples[i] in [9, 56, 94]:
			OS.low_processor_usage_mode = false
			print("Foto ", view._scene, " ", samples[i])
			for n in 3:
				await RenderingServer.frame_post_draw
			if root.get_texture().get_image().save_png(out.path_join("%s-%03d.png" % [view._scene, samples[i]])) != OK:
				errors += 1
	for i in 2:
		print(div, " ", size, " canto ", i, " quadros ", samples[i], " centro da cabeça ", span[i])
		if samples[i] < 20:
			errors += 1
	view.queue_free()
	await process_frame
