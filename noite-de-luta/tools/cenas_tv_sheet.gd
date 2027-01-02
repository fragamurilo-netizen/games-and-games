extends SceneTree
## Folha das cenas gravadas (`data/corpo3d/cenas_tv.bin`) no corpo de quem vai aparecer na TV: uma linha por cena, no tempo.
## xvfb-run -a -s "-screen 0 1400x1000x24" godot --audio-driver Dummy --path . --script res://tools/cenas_tv_sheet.gd -- --out=/tmp/cenas.png
##   [--cenas=festa_bracos,festa_corre] [--n=8] [--w=240 --h=300] [--quem=0|1|coach|girl|ref|rep] [--giro=0.6] [--de=0 --ate=99] [--fem] [--semente=5] [--q=2] [--espelho] [--perto]
const Tape := preload("res://scripts/ui/fight2d/tv_tape.gd")
const Actor := preload("res://scripts/ui/fight2d/tv_actor_3d.gd")


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


func _initialize() -> void:
	OS.low_processor_usage_mode = false
	var W := int(_arg("w", "240"))
	var H := int(_arg("h", "300"))
	var n := int(_arg("n", "8"))
	AppSettings.fight_quality = int(_arg("q", "2"))
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	await process_frame
	Tape.ready()
	var names: PackedStringArray = _arg("cenas", "").split(",", false)
	if names.is_empty():
		names = PackedStringArray(Tape._clips.keys())
	var w := GameWorld.new()
	w.rng.seed = int(_arg("semente", "5"))
	var fem := "--fem" in OS.get_cmdline_user_args()
	var div := "F57" if fem else "M77"
	var st := FightStage2D.new()
	st.setup(w, FighterGenerator.make(w, div, 74.0, 0, false, "BRA"), FighterGenerator.make(w, div, 72.0, 0, false, "USA"))
	st.production = 2
	st.size = Vector2(W, H)
	var view := FightView3D.new()
	view.setup(st, st._org, st.logo)
	view.size = Vector2(W, H)
	root.add_child(view)
	await process_frame
	st.set_process(false)
	view.set_process(false)
	view._hud.visible = false
	for i in 4:
		st._process(1.0 / 60.0)
		view._process(1.0 / 60.0)
	var who := _arg("quem", "0")
	var fig: Dictionary = {}
	match who:
		"0", "1": fig = view._figs[int(who)]
		"ref": fig = view._ref_fig
		"coach": fig = view._guest(st.coaches[0], 0.0)
		"girl": fig = view._guest(st.girl, 0.0)
		"locutor": fig = view._guest(st.announcer, 0.0)
	var sheet := Image.create(W * n, H * names.size(), false, Image.FORMAT_RGBA8)
	var turn := float(_arg("giro", "0.6"))
	var mirrored := "--espelho" in OS.get_cmdline_user_args()
	RenderingServer.render_loop_enabled = false
	for row in names.size():
		var clip: String = names[row]
		var long := Tape.length(clip) if Tape.stride(clip) == 0.0 else 2.0 * Tape.stride(clip)
		var from := minf(float(_arg("de", "0")), long)
		var to := minf(float(_arg("ate", "99")), long)
		for k in n:
			var t := lerpf(from, to, k / maxf(1.0, n - 1.0))
			st._process(1.0 / 60.0)
			view._process(1.0 / 60.0)
			for f: Dictionary in view._figs + [view._ref_fig]:
				f.root.visible = is_same(f, fig)
			fig.root.visible = true
			var f := Tape.read(clip, t)
			if mirrored:
				f = Tape.mirror(f)
			var at := Transform3D.IDENTITY
			var p := Actor.points(fig.rig, fig.body, f, at)
			var eyes := Actor.gaze(f, at)
			Actor.wear(view, fig, p, eyes[0], eyes[1])
			var u: float = fig.rig.height_k
			var near := "--perto" in OS.get_cmdline_user_args()
			var look: Vector3 = Vector3(p[0].x, (6.4 if near else 4.6) * u, p[0].z)
			view._cam.fov = 24.0
			var far := (12.0 if near else 27.0) * u
			view._cam.look_at_from_position(look + Vector3(cos(turn), 0.10, sin(turn)) * far, look)
			RenderingServer.render_loop_enabled = true
			await process_frame
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var img := view._vp.get_texture().get_image()
			RenderingServer.render_loop_enabled = false
			img.convert(Image.FORMAT_RGBA8)
			if img.get_size() != Vector2i(W, H):
				img.resize(W, H)
			sheet.blit_rect(img, Rect2i(0, 0, W, H), Vector2i(k * W, row * H))
		print(clip, " ", snappedf(long, 0.01), " s")
	sheet.save_png(_arg("out", "/tmp/cenas.png"))
	quit()
