extends SceneTree
## Filma a noite inteira na vista 3D, quadro a quadro: a entrada, o locutor, a apresentação e a luta. Serve para o
## MMA e para o boxe (`--boxe`), e é com ele que se compara o antes e o depois de uma mudança na cerimônia.
## xvfb-run -a -s "-screen 0 1400x1000x24" godot --audio-driver Dummy --path . --resolution 854x480 --script res://tools/noite_filme.gd -- --dir=/tmp/filme [--boxe] [--titulo] [--sem-entrada] [--de=0] [--ate=40] [--cada=2] [--semente=78] [--rounds=4] [--div=2] [--qualidade=3] [--pula=9.5] [--diario]
## Depois: ffmpeg -framerate 30 -i /tmp/filme/%04d.png -pix_fmt yuv420p filme.mp4

const League := preload("res://scripts/systems/boxing_world.gd")

var W := 854
var H := 480


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


func _has(k: String) -> bool:
	return ("--" + k) in OS.get_cmdline_user_args()


func _initialize() -> void:
	var dir := _arg("dir", "/tmp/filme")
	var from := float(_arg("de", "0"))
	var to := float(_arg("ate", "40"))
	var every := int(_arg("cada", "2"))
	var seed_v := int(_arg("semente", "78"))
	var rounds := int(_arg("rounds", "4"))
	var diary := _has("diario")
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	AppSettings.fight_quality = int(_arg("qualidade", "3"))
	var size := DisplayServer.window_get_size()
	W = size.x
	H = size.y
	DirAccess.make_dir_recursive_absolute(dir)
	var st := FightStage2D.new()
	var boxing := _has("boxe")
	var mma: FightEngine
	var box
	var beats: Array = []
	if boxing:
		var l := League.new()
		l.generate(seed_v)
		var d := int(_arg("div", "2"))
		var title := _has("titulo")
		var fa: Fighter = l.w.fighter(l.ladder[d][0 if title else 3])
		var fb: Fighter = l.w.fighter(l.ladder[d][1 if title else 5])
		var row := l.quote(fa.id, fb.id)
		row.rounds = rounds
		row.title = title
		row.stage = "title" if title else "ranked"
		row.seed = seed_v
		row.red = fa.to_dict()
		row.blue = fb.to_dict()
		row.plans = []
		row.week = l.w.week
		box = l.open_match(row)
		st.setup_boxing(l.w, fa, fb, String(row.stage))
		st.boxing_card(row, int(l.crowns[d]) if title else 0)
		beats = box.run_round("", "").beats
	else:
		var w := GameWorld.new()
		w.rng.seed = seed_v
		var fa := FighterGenerator.make(w, "M77", 74.0, 0, false, "BRA")
		var fb := FighterGenerator.make(w, "M77", 72.0, 0, false, "USA")
		fa.nickname = "Pitbull"
		fa.record = {"w": 14, "l": 2, "d": 0}
		fb.record = {"w": 9, "l": 3, "d": 1}
		mma = FightEngine.new()
		var r := RandomNumberGenerator.new()
		r.seed = seed_v
		mma.setup(fa, fb, 3, false, r, {"narrate": true})
		st.setup(w, fa, fb)
		st.production = 2
		mma.begin_round()
	# O andamento de cada tela: a do MMA abre em 0,82 e a do boxe em 1.
	st.time_scale = 1.0 if _has("boxe") else AppSettings.FIGHT_MOTION[0]
	st.size = Vector2(W, H)
	st.intro = true
	st.walkout = not _has("sem-entrada")
	var view := FightView3D.new()
	view.setup(st, st._org, st.logo)
	view.size = Vector2(W, H)
	root.add_child(view)
	await process_frame
	st.set_process(false)
	view.set_process(false)
	var dt := 1.0 / 60.0
	var clock := 0.0
	var bi := 0
	var real := 0.0
	var tick := 0
	var shot := 0
	var warm := false
	var jump := float(_arg("pula", "0"))
	while real < to:
		if jump > 0.0 and st._walk_on() and real > 0.2:
			# Pula direto para um instante da entrada (segundos desde o começo dela).
			st._wk.t = jump
			real = jump
			jump = 0.0
		if not st.holding():
			clock += dt
		if boxing:
			while bi < beats.size() and float((beats[bi] as Dictionary)["t"]) <= clock:
				st.add_beat(beats[bi])
				bi += 1
			if bi >= beats.size() and st.idle() and box.result.is_empty() and box.round_no < box.rounds:
				beats = box.run_round("", "").beats
				bi = 0
				clock = 0.0
		else:
			while mma.round_live and mma.t <= clock:
				mma.step_round()
			while bi < mma.beats.size() and float((mma.beats[bi] as Dictionary)["t"]) <= clock:
				st.add_beat(mma.beats[bi])
				bi += 1
		st._process(dt)
		view._process(dt)
		real += dt
		tick += 1
		if diary and tick % 30 == 0:
			var act: Dictionary = st._act
			print("%6.2f %s p=%.2f anda=%s segura=%s" % [real, act.get("type", "-"), float(act.get("p", 0.0)), st._walk_on(), st.holding()])
		if real < from or tick % every != 0:
			continue
		await process_frame
		if not warm:
			warm = true
			continue
		root.get_texture().get_image().get_region(Rect2i(0, 0, W, H)).save_png("%s/%04d.png" % [dir, shot])
		shot += 1
	print("quadros=%d em %s" % [shot, dir])
	quit()
