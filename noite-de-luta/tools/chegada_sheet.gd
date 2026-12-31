extends SceneTree
## Folha de quadros da chegada ao ringue (RingEntry): escada, cordas ou portão, saudação e canto.
## xvfb-run -a godot --audio-driver Dummy --path . --script res://tools/chegada_sheet.gd -- --out=X.png
##   [--boxe] [--at=1.2,3.2,4.9,5.6,6.2,6.9,8.4,10.6,14.6] [--w=640 --h=400] [--cols=3] [--q=2] [--quem=1,0] [--seed=5] [--ent=festa]

const League := preload("res://scripts/systems/boxing_world.gd")


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var W := int(_arg("w", "640"))
	var H := int(_arg("h", "400"))
	var cols := int(_arg("cols", "3"))
	AppSettings.fight_quality = int(_arg("q", "2"))
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var st := FightStage2D.new()
	if "--boxe" in OS.get_cmdline_user_args():
		var l := League.new()
		l.generate(int(_arg("seed", "78")))
		var fa: Fighter = l.w.fighter(l.ladder[2][0])
		var fb: Fighter = l.w.fighter(l.ladder[2][1])
		if _arg("ent", "") != "":
			fa.look["entrance"] = _arg("ent", "")
		var row := l.quote(fa.id, fb.id)
		st.setup_boxing(l.w, fa, fb, "title")
		st.boxing_card(row, int(l.crowns[2]))
	else:
		var w := GameWorld.new()
		w.rng.seed = int(_arg("seed", "5"))
		var fa := FighterGenerator.make(w, "M77", 74.0, 0, false, "BRA")
		var fb := FighterGenerator.make(w, "M77", 72.0, 0, false, "USA")
		fa.nickname = "Pitbull"
		fa.record = {"w": 14, "l": 2, "d": 0}
		fb.record = {"w": 9, "l": 3, "d": 1}
		if _arg("ent", "") != "":
			fa.look["entrance"] = _arg("ent", "")
		st.setup(w, fa, fb)
		st.production = 2
	st.size = Vector2(W, H)
	st.walkout = true
	var view := FightView3D.new()
	view.setup(st, st._org, st.logo)
	view.size = Vector2(W, H)
	root.add_child(view)
	await process_frame
	st.set_process(false)
	st.add_beat({"type": "round", "side": -1, "pos": "solto", "top": -1, "g": "", "cage": false, "dist": 1, "r": 1, "n": 1, "t": 0.0})
	for i in 4:
		st._process(1.0 / 60.0)
	if not st._walk_on() or st._wk.arrive_s <= 0.0:
		print("ERRO a chegada não está ligada")
		quit(1)
		return
	var shots: Array[Image] = []
	for who in _arg("quem", "1,0").split(","):
		var slot: int = st._wk.order.find(int(who))
		for at in _arg("at", "1.2,3.2,4.9,5.6,6.2,6.9,8.4,10.6,14.6").split(","):
			st._wk.t = slot * st._wk.seg_s + Walkout.WALK_S + float(at) - 0.1
			for i in 6:
				st._process(1.0 / 60.0)
			view._snap = true
			for i in 3:
				await process_frame
			shots.append(root.get_texture().get_image().get_region(Rect2i(0, 0, W, H)))
	var rows := ceili(shots.size() / float(cols))
	var sheet := Image.create(W * cols, H * rows, false, shots[0].get_format())
	for i in shots.size():
		sheet.blit_rect(shots[i], Rect2i(0, 0, W, H), Vector2i(i % cols * W, i / cols * H))
	sheet.save_png(_arg("out", "user://chegada.png"))
	print("folha ", shots.size())
	quit()
