extends SceneTree
## Trecho de uma luta de verdade do motor tocada no palco 2D, quadro a quadro, como na tela da
## luta (o relógio do round acompanha o tempo real na velocidade normal). Salva os quadros em PNG
## numa pasta; com ffmpeg vira vídeo para comparar antes e depois.
## xvfb-run -a -s "-screen 0 900x700x24" godot --path . --resolution 780x560 --script res://tools/fight_reel.gd -- \
##   --out=/tmp/reel [--seed=3] [--ba=boxe --bb=muay_thai] [--secs=20] [--from=0] [--fps=30] [--every=1] \
##   [--speed=1] [--intro] [--org=ufc] [--sw=568 --sh=384] [--div=M77] [--fem] [--rounds=3] [--stand]
##   [--ring] [--simples] [--sheet=/tmp/f.png --cols=6 --scale=0.5]
## ffmpeg -framerate 30 -i /tmp/reel/f%05d.png -pix_fmt yuv420p /tmp/reel.mp4

var SW := 568
var SH := 384


func _initialize() -> void:
	var out := "/tmp/reel"
	var seed_v := 3
	var base_a := "boxe"
	var base_b := "muay_thai"
	var secs := 20.0
	var from := 0.0
	var fps := 30.0
	var every := 1
	var speed := AppSettings.FIGHT_SPEEDS[0]
	var with_intro := false
	var org_arg := ""
	var div := ""
	var fem := false
	var n_rounds := 3
	var sheet := ""
	var cols := 6
	var scale := 0.5
	var stand := false
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		if a.begins_with("--out="):
			out = v
		elif a.begins_with("--seed="):
			seed_v = int(v)
		elif a.begins_with("--ba="):
			base_a = v
		elif a.begins_with("--bb="):
			base_b = v
		elif a.begins_with("--secs="):
			secs = float(v)
		elif a.begins_with("--from="):
			from = float(v)
		elif a.begins_with("--fps="):
			fps = float(v)
		elif a.begins_with("--every="):
			every = maxi(1, int(v))
		elif a.begins_with("--speed="):
			speed = float(v)
		elif a == "--intro":
			with_intro = true
		elif a.begins_with("--org="):
			org_arg = v
		elif a.begins_with("--sw="):
			SW = int(v)
		elif a.begins_with("--sh="):
			SH = int(v)
		elif a.begins_with("--div="):
			div = v
		elif a == "--fem":
			fem = true
		elif a.begins_with("--rounds="):
			n_rounds = int(v)
		elif a.begins_with("--sheet="):
			sheet = v
		elif a.begins_with("--cols="):
			cols = int(v)
		elif a.begins_with("--scale="):
			scale = float(v)
		elif a == "--stand":
			# Os dois só em pé (para olhar a trocação).
			stand = true
	if div == "":
		div = "F57" if fem else "M77"
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var w := GameWorld.new()
	w.rng.seed = seed_v
	var fa := FighterGenerator.make(w, div, 74.0, 0, false, "BRA")
	var fb := FighterGenerator.make(w, div, 74.0, 0, false, "USA")
	fa.base = base_a
	fb.base = base_b
	fa.record = {"w": 14, "l": 2, "d": 0}
	fb.record = {"w": 9, "l": 3, "d": 1}
	var e := FightEngine.new()
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	e.setup(fa, fb, n_rounds, false, r, {"narrate": true})
	if stand:
		for i in 2:
			e.plans[i]["jogo"] = 0
	var bg := ColorRect.new()
	bg.color = Color("#1A1B20")
	bg.size = Vector2(4000, 4000)
	root.add_child(bg)
	var st := FightStage2D.new()
	st.setup(w, fa, fb)
	st.time_scale = AppSettings.FIGHT_MOTION[0]
	if org_arg != "":
		var o: Dictionary = Promotions.ORGS.get(org_arg, Promotions.ORGS["lgc"])
		st.production = 2
		st.apply_identity({"key": org_arg, "logo": Promotions.top_short() if org_arg in ["ufc", "lgc"] else String(o.get("logo", "")), "c1": Color(String(o["c1"])), "c2": Color(String(o["c2"]))})
		st.set_scorebug({"a": fa.last.to_upper(), "b": fb.last.to_upper(), "ta": "C", "tb": "4", "title": "", "rounds": n_rounds})
	# A mesma sequência permite comparar as bordas da lona e o modo sem pós-processamento.
	if "--ring" in OS.get_cmdline_user_args():
		st.ring = true
	if "--simples" in OS.get_cmdline_user_args():
		AppSettings.cinema = false
	st.custom_minimum_size = Vector2.ZERO
	st.position = Vector2.ZERO
	st.size = Vector2(SW, SH)
	root.add_child(st)
	await process_frame
	st.set_process(false)
	if not with_intro:
		st.intro = false
	DirAccess.make_dir_recursive_absolute(out)
	var dt := 1.0 / fps
	var clock := 0.0
	var bi := 0
	var real := 0.0
	var n := 0
	var shots: Array = []
	e.begin_round()
	var guard := 0
	while real < from + secs and guard < 200000:
		guard += 1
		if not st.holding():
			clock += dt * speed
		while e.round_live and e.t <= clock:
			e.step_round()
		while bi < e.beats.size() and float((e.beats[bi] as Dictionary)["t"]) <= clock:
			st.add_beat(e.beats[bi])
			bi += 1
		# Fim do round: espera o palco esvaziar, faz o intervalo curto e abre o seguinte.
		if not e.round_live and bi >= e.beats.size() and st.idle() and clock >= FightEngine.ROUND_S:
			if e.finished or e.round_no >= e.rounds:
				if real > from + 1.0:
					pass
			else:
				e.between_rounds()
				while bi < e.beats.size():
					st.add_beat(e.beats[bi])
					bi += 1
				for k in int(fps * 6.0):
					st._process(dt)
				e.begin_round()
				clock = 0.0
		st.set_clock(e.round_no, Fmt.clock(maxf(0, FightEngine.ROUND_S - clock)))
		st._process(dt)
		if real >= from:
			if n % every == 0:
				await process_frame
				await process_frame
				var im := root.get_texture().get_image().get_region(Rect2i(0, 0, SW, SH))
				if sheet != "":
					shots.append(im)
				else:
					im.save_png("%s/f%05d.png" % [out, n / every])
			n += 1
		real += dt
	if sheet != "":
		var cw := int(SW * scale)
		var ch := int(SH * scale)
		var rows := int(ceil(float(shots.size()) / float(cols)))
		var sh := Image.create(cols * (cw + 4) + 4, rows * (ch + 4) + 4, false, Image.FORMAT_RGBA8)
		sh.fill(Color("#1A1B20"))
		for i in shots.size():
			var im2: Image = shots[i]
			im2.convert(Image.FORMAT_RGBA8)
			im2.resize(cw, ch, Image.INTERPOLATE_LANCZOS)
			sh.blit_rect(im2, Rect2i(0, 0, cw, ch), Vector2i(4 + (i % cols) * (cw + 4), 4 + (i / cols) * (ch + 4)))
		sh.save_png(sheet)
	print("ok ", out, " quadros=", n / every, " relogio=", clock, " round=", e.round_no, " fim=", e.finished)
	quit()
