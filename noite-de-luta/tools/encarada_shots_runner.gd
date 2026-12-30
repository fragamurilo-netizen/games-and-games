extends Node
## Encarada filmada quadro a quadro (4.21.0).
## godot --resolution 1280x720 --script res://tools/design_shots.gd -- --runner=encarada_shots_runner --out=DIR
## --from=S --to=S --fps=N grava só o trecho; --names=A,B escolhe os dois; --tall usa a tela em pé.

const Film := preload("res://scripts/ui/faceoff/faceoff_film.gd")
var out_dir := "user://encarada"


func _ready() -> void:
	var opt := {"from": 0.0, "to": 17.0, "fps": 0.5, "names": "", "hot": 0.0}
	var tall := false
	for a in OS.get_cmdline_user_args():
		for k: String in opt:
			if a.begins_with("--%s=" % k):
				opt[k] = a.get_slice("=", 1) if k == "names" else float(a.get_slice("=", 1))
		tall = tall or a == "--tall"
	AppSettings.real_ufc = true
	RealWorld.pending = true
	var w := Org.new_career("UFC", "UFC", "USA", Color.RED, Color.BLACK, 50000000., 2027, "Las Vegas", "UFC APEX", true)
	Tutorial.skip(w)
	GameManager.world = w
	RealWorld.sync(w)
	var state := w.rng.state
	var ev: FightEvent = null
	var b: Bout = null
	for it: FightEvent in (w.events.values() if w.events is Dictionary else w.events):
		if not it.done and Promotions.org_key(w, it) == "ufc" and not Card.bouts(w, it).is_empty():
			ev = it
			b = Card.bouts(w, it).back()
			break
	var picked: Array = []
	for want: String in String(opt.names).split(",", false):
		for f: Fighter in w.fighters.values():
			if f.display_name() == want:
				picked.append(f.id)
				break
	if picked.size() == 2:
		b.a = picked[0]
		b.b = picked[1]
	var layer := CanvasLayer.new()
	layer.layer = 90
	add_child(layer)
	var film: Control = Film.new()
	film.set_up(w, ev, b)
	film.hot = film.hot or float(opt.hot) > 0.0
	film.playing = false
	film.size = get_viewport().get_visible_rect().size
	layer.add_child(film)
	for i in 600:
		await get_tree().process_frame
		if i > 12 and Portraits.pending() == 0:
			break
	var n := 0
	var t := float(opt.from)
	while t < float(opt.to):
		film.clock = 0.0
		film.advance(t)
		film.playing = false
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(out_dir.path_join("q_%05d.jpg" % roundi(t * 1000.0)), 0.93)
		n += 1
		t += 1.0 / float(opt.fps)
	if w.rng.state != state:
		push_error("A encarada gastou sorteio da carreira")
	print("quadros ", n)
	get_tree().quit(int(w.rng.state != state))
