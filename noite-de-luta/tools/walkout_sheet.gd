extends SceneTree
## Folha de quadros da entrada em 3D, com o tempo da caminhada marcado à mão.
## xvfb-run -a godot --audio-driver Dummy --path . --script res://tools/walkout_sheet.gd -- --out=X.png
## --filme=de,até grava esse trecho da caminhada com --write-movie X.avi --fixed-fps 30, sem montar a folha.
##   [--at=0.6,2.4,4.5,7.2,9.8] [--w=390 --h=560] [--cols=3] [--q=2] [--quem=0,1] [--seed=5] [--real=alex-pereira,jon-jones] [--org=ufc] [--fem] [--boxe]


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var W := int(_arg("w", "390"))
	var H := int(_arg("h", "560"))
	var cols := int(_arg("cols", "3"))
	AppSettings.fight_quality = int(_arg("q", "2"))
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var w := GameWorld.new()
	w.rng.seed = int(_arg("seed", "5"))
	var div := "F57" if "--fem" in OS.get_cmdline_user_args() else "M77"
	var fa := FighterGenerator.make(w, div, 74.0, 0, false, "BRA")
	var fb := FighterGenerator.make(w, div, 72.0, 0, false, "USA")
	fa.nickname = "Pitbull"
	fa.record = {"w": 14, "l": 2, "d": 0}
	fb.record = {"w": 9, "l": 3, "d": 1}
	if _arg("real", "") != "":
		RealWorld.pending = true
		var kept := OS.get_environment("MUNDO")
		w = GameWorld.from_dict(bytes_to_var(FileAccess.get_file_as_bytes(kept))) if kept != "" else WorldGenerator.generate(2027)
		for f: Fighter in w.fighters.values():
			if RealPhotos.eligible(f, w):
				var key := RealPhotos.slug(f.first, f.last)
				if key == _arg("real", "").get_slice(",", 0): fa = f
				elif key == _arg("real", "").get_slice(",", 1): fb = f
	if _arg("ent", "") != "":
		fa.look["entrance"] = _arg("ent", "")
	var st := FightStage2D.new()
	if "--boxe" in OS.get_cmdline_user_args():
		st.setup_boxing(w, fa, fb)
	else:
		st.setup(w, fa, fb)
	var org := _arg("org", "")
	if org != "":
		var o: Dictionary = Promotions.ORGS.get(org, Promotions.ORGS["lgc"])
		st.production = 2
		st.apply_identity({"key": org, "logo": Promotions.top_short() if org in ["ufc", "lgc"] else String(o.get("logo", "")), "c1": Color(String(o["c1"])), "c2": Color(String(o["c2"]))})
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
	if not st._walk_on():
		print("ERRO a caminhada não começou")
		quit(1)
		return
	var film := _arg("filme", "")
	RenderingServer.render_loop_enabled = film != ""
	if film != "":
		for who in _arg("quem", "0,1").split(","):
			st._wk.t = st._wk.order.find(int(who)) * st._wk.seg_s + float(film.get_slice(",", 0))
			view._snap = true
			for i in int((float(film.get_slice(",", 1)) - float(film.get_slice(",", 0))) * 30.0):
				st._process(1.0 / 60.0)
				st._process(1.0 / 60.0)
				await process_frame
		quit()
		return
	var shots: Array[Image] = []
	for who in _arg("quem", "0,1").split(","):
		var slot := st._wk.order.find(int(who))
		var c: Dictionary = st._wk.cast[int(who)]
		print("Entra %s: %s | %s | passo %.2f/s" % [c.screen_name, c.song, c.ent, c.v])
		for at in _arg("at", "0.6,2.4,4.5,7.2,9.8").split(","):
			st._wk.t = slot * st._wk.seg_s + float(at) - 0.1
			for i in 6:
				st._process(1.0 / 60.0)
			view._snap = true
			# Só o quadro fotografado é desenhado (com --fixed-fps 60); a camiseta de pano precisa de alguns para assentar.
			for i in int(_arg("assenta", "20")):
				st._process(1.0 / 60.0)
				await process_frame
			RenderingServer.force_draw(false)
			shots.append(root.get_texture().get_image().get_region(Rect2i(0, 0, W, H)))
	var rows := ceili(shots.size() / float(cols))
	var sheet := Image.create(W * cols, H * rows, false, shots[0].get_format())
	for i in shots.size():
		sheet.blit_rect(shots[i], Rect2i(0, 0, W, H), Vector2i(i % cols * W, i / cols * H))
	sheet.save_png(_arg("out", "user://entrada.png"))
	print("folha ", shots.size())
	quit()
