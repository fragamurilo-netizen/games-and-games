extends SceneTree
## Retratos grandes de lutadores escolhidos de uma folha por país (mesmo sorteio da face_sheet).
## xvfb-run -a -s "-screen 0 2000x2000x24" godot --path . --resolution 1500x1000 --script res://tools/portrait_pick.gd -- --nations=BRA,RUS,USA --seed=77 --cols=6 --pick=1:0,2:0 --size=480 --out=/tmp/p.png
## --fem: lutadoras; --per=N retratos por linha na saída.

func _initialize() -> void:
	var out := "/tmp/pick.png"
	var nations: Array = ["BRA"]
	var seed_base := 77
	var cols := 6
	var px := 480
	var per := 3
	var fem := false
	var picks: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--nations="):
			nations = Array(a.substr(10).split(","))
		elif a.begins_with("--seed="):
			seed_base = int(a.substr(7))
		elif a.begins_with("--cols="):
			cols = int(a.substr(7))
		elif a.begins_with("--size="):
			px = int(a.substr(7))
		elif a.begins_with("--per="):
			per = int(a.substr(6))
		elif a == "--fem":
			fem = true
		elif a.begins_with("--pick="):
			for s in a.substr(7).split(","):
				var rc := s.split(":")
				picks.append(Vector2i(int(rc[0]), int(rc[1])))
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var bg := ColorRect.new()
	bg.color = Color("#0B0B0D")
	bg.size = Vector2(4000, 4000)
	root.add_child(bg)
	var w := GameWorld.new()
	w.rng.seed = seed_base
	var divs := ["M57", "M61", "M66", "M70", "M77", "M84", "M93", "M120"] if not fem else ["F52", "F57", "F61", "F66"]
	var n := 0
	for r in nations.size():
		for k in cols:
			var div: String = divs[(k * divs.size()) / maxi(1, cols)]
			var f := FighterGenerator.make(w, div, w.rng.randf_range(58.0, 80.0), 0, false, String(nations[r]))
			if not picks.is_empty() and not picks.has(Vector2i(r, k)):
				continue
			var v := PortraitView.new()
			v.position = Vector2(6 + (n % per) * (px + 6), 6 + (n / per) * (px + 6))
			v.size = Vector2(px, px)
			v.set_face(f.face_seed, f.eth, w.age_of(f), f.look)
			root.add_child(v)
			n += 1
	await process_frame
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png(out)
	print("ok ", out)
	quit()
