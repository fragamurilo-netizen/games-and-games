extends SceneTree
## Filma a noite inteira na vista 3D, quadro a quadro: a entrada, o locutor, a apresentação e a luta. Serve para o
## MMA e para o boxe (`--boxe`), e é com ele que se compara o antes e o depois de uma mudança na cerimônia.
## xvfb-run -a -s "-screen 0 1400x1000x24" godot --audio-driver Dummy --path . --resolution 854x480 --script res://tools/noite_filme.gd -- --dir=/tmp/filme [--boxe] [--titulo] [--sem-entrada] [--de=0] [--ate=40] [--cada=2] [--semente=78] [--rounds=4] [--div=2] [--qualidade=3] [--pula=9.5] [--diario] [--direto]
## `--cabine` liga narrador, comentarista, placar e os rounds seguintes; `--legenda` escreve a fala na imagem.
## Com som: rode de novo a mesma noite com `--som` e `--write-movie /tmp/som.avi --fixed-fps 60`. Essa volta não desenha o 3D e só
## serve pelo áudio; "som começa em" diz quantos segundos cortar do começo para casar com os quadros.
## Depois: ffmpeg -framerate 30 -i /tmp/filme/%04d.png -pix_fmt yuv420p filme.mp4
## `--trechos=0:5,31:38.5` guarda só esses pedaços da noite (`trecho_quadro.png`) e para no último; `--parte=i/n` divide os quadros entre n
## processos abertos ao mesmo tempo na mesma pasta; `--corta=40:285` pula esse pedaço do relógio do 1º round; `--anuncio` segue até
## o resultado lido. Sem `--direto`, para o som da outra volta casar.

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
	var sound_only := _has("som")
	var cuts: Array[Vector2] = []
	for piece in _arg("trechos", "").split(",", false):
		cuts.append(Vector2(float(piece.get_slice(":", 0)), float(piece.get_slice(":", 1))))
	if not cuts.is_empty():
		to = cuts[-1].y
	var part := _arg("parte", "0/1").split("/")
	var skip := _arg("corta", "")
	AppSettings.versus_face = int(_arg("rosto", "0"))
	seed(seed_v)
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
	var booth: BroadcastBooth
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
		fa.record.merge({"w": 14, "l": 2, "d": 0, "ko_w": 8, "sub_w": 3, "dec_w": 3, "ko_l": 1, "sub_l": 0, "dec_l": 1}, true)
		fb.record.merge({"w": 9, "l": 3, "d": 1, "ko_w": 4, "sub_w": 3, "dec_w": 2, "ko_l": 1, "sub_l": 1, "dec_l": 1}, true)
		mma = FightEngine.new()
		var r := RandomNumberGenerator.new()
		r.seed = seed_v
		mma.setup(fa, fb, 3, false, r, {"narrate": true})
		if _has("contrato"):
			# A noite do Contender Series: o estúdio pequeno e a mesa de quem contrata.
			var ev := FightEvent.new()
			ev.kind = "dwcs"
			st.setup(w, fa, fb)
			st._ev = ev
		else:
			st.setup(w, fa, fb)
		if _has("cabine"):
			st.set_scorebug({"a": fa.short_name(), "b": fb.short_name(), "ta": "", "tb": "", "title": "", "rounds": 3})
			AppSettings.booth = 2 if _has("legenda") else 1
			booth = BroadcastBooth.attach(st, [fa.short_name(), fb.short_name()], false, {"main": true, "styles": ["trocacao", "chao"]})
			booth._rng.seed = seed_v
			booth.follow = false
			booth.offline = true
			booth.loud = sound_only
			booth.set_process(false)
		st.production = 2
		st.bout_info = {"event": "CagePulse 1", "div": "Meio-médio", "slot": "Luta principal", "rounds": 3, "title": _has("titulo")}
		if _has("contrato"):
			st.bout_info["venue"] = "UFC APEX"
			st._select_venue()
		if _has("marca"):
			st._mark_w = load("res://assets/brand/ufc/cinturao.png")
		st.set_weigh({"kg": [77.1, 76.8]})
		mma.begin_round()
	# O andamento de cada tela: a do MMA abre em 0,82 e a do boxe em 1.
	st.time_scale = 1.0 if _has("boxe") else AppSettings.FIGHT_MOTION[0]
	st.size = Vector2(W, H)
	st.intro = true
	st.walkout = not _has("sem-entrada")
	var view := FightView3D.new()
	view.setup(st, st._org, st.logo)
	view.size = Vector2(W, H)
	if diary:
		print("sede=%s meia jaula=%.1f" % [st.building.key, view._bowl.apothem if view._bowl != null else 0.0])
	# O palco só fala quando está visível dentro de uma tela.
	var host := Control.new()
	root.add_child(host)
	# `--plano` filma a vista 2D.
	var flat := _has("plano")
	if flat:
		view.release()
		host.add_child(st)
		st.size = Vector2(W, H)
	else:
		host.add_child(view)
	if sound_only:
		view._vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var caption := Label.new()
	if _has("legenda"):
		caption.position = Vector2(W * 0.1, H * 0.04)
		caption.size = Vector2(W * 0.8, H * 0.08)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.add_theme_font_override(&"font", Fonts.ui(650, 82))
		caption.add_theme_font_size_override(&"font_size", int(H * 0.042))
		caption.add_theme_color_override(&"font_color", Color.WHITE)
		caption.add_theme_constant_override(&"outline_size", 8)
		caption.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.8))
		root.add_child(caption)
	await process_frame
	st.set_process(false)
	view.set_process(false)
	OS.low_processor_usage_mode = false
	if not cuts.is_empty():
		RenderingServer.render_loop_enabled = false
	if sound_only:
		view._vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		print("som começa em %.3f" % (Engine.get_process_frames() / 60.0))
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
			if skip != "" and mma.round_no == 1 and clock >= float(skip.get_slice(":", 0)) and st.idle():
				# O meio do round fica de fora: o palco retoma do lance que vier depois.
				clock = float(skip.get_slice(":", 1))
				skip = ""
				while mma.round_live and mma.t <= clock:
					mma.step_round()
				while bi < mma.beats.size() and float((mma.beats[bi] as Dictionary)["t"]) <= clock:
					bi += 1
			while bi < mma.beats.size() and float((mma.beats[bi] as Dictionary)["t"]) <= clock:
				st.add_beat(mma.beats[bi])
				bi += 1
			if booth != null:
				st.set_clock(mma.round_no, Fmt.clock(FightEngine.ROUND_S - minf(clock, FightEngine.ROUND_S)))
				if not mma.round_live and not mma.finished and st.idle() and clock > FightEngine.ROUND_S + 23.0:
					mma.between_rounds()
					while bi < mma.beats.size():
						st.add_beat(mma.beats[bi])
						bi += 1
					mma.begin_round()
					clock = 0.0
		st._process(dt)
		if booth != null:
			booth._process(dt)
			if diary and booth.caption != "" and booth.caption != caption.text:
				print("%6.2f fala [%s] %s" % [real, booth.key, booth.caption])
			caption.text = booth.caption
		if sound_only:
			# O 3D anda junto, sem desenhar: é ele que dá a hora de alguns lances.
			view._process(dt)
			await process_frame
		elif not flat and (not _has("direto") or real > from - 3.0):
			# `--direto` só acorda o 3D perto do trecho pedido: chega ao fim do round em segundos.
			view._process(dt)
		if not boxing and _has("anuncio") and st._ended and not st._ann_on and st.idle():
			# Como na tela da luta: o anúncio só é pedido depois do lance e da reprise.
			var won := int(mma.result.get("winner", 0))
			var how := String(mma.result.get("detail", ""))
			st.result_info = {"side": won, "name": st._fgt[won].display_name(), "method": how.substr(0, 1).to_upper() + how.substr(1),
				"when": "%s %d · %s" % [I18n.t("ROUND"), mma.round_no, Fmt.elapsed(float(mma.result.get("time", 0.0)))], "caption": "", "cards": [],
				"round": mma.round_no, "secs": float(mma.result.get("time", 0.0)), "rounds": 3}
			st.announce(_has("titulo"), "E O NOVO CAMPEÃO!" if _has("titulo") else "")
		real += dt
		tick += 1
		if diary and tick % 30 == 0:
			var act: Dictionary = st._act
			print("%6.2f %s p=%.2f anda=%s segura=%s relógio=%.0f fila=%d%s" % [real, act.get("type", "-"), float(act.get("p", 0.0)), st._walk_on(), st.holding(), clock, st._queue.size(), "" if mma == null else " round=%d vivo=%s fim=%s" % [mma.round_no, mma.round_live, mma.finished]])
		if sound_only or real < from or tick % every != 0:
			continue
		var piece := -1
		if not cuts.is_empty():
			for n in cuts.size():
				if real >= cuts[n].x and real < cuts[n].y:
					piece = n
			if piece < 0:
				continue
			shot += 1
			if shot % int(part[1]) != int(part[0]):
				continue
			if FileAccess.file_exists("%s/%02d_%05d.png" % [dir, piece, shot]):
				# Uma parte que caiu no meio recomeça sem redesenhar o que já está no disco.
				continue
		if _arg("segue", "") != "":
			# `--segue=x,y,z,lente` anda junto de quem entra (ou do canto 0/1 com um quinto número), a essa distância.
			var off := _arg("segue", "").split_floats(",")
			var star: int = int(off[4]) if off.size() > 4 else st._wk.who()
			var root3: Vector3 = view._figs[star].root.transform * (view._figs[star].at.hip as Vector3 if view._figs[star].has("at") else Vector3(0, 4, 0))
			view._cam.look_at_from_position(root3 + Vector3(off[0], off[1], off[2]), root3)
			view._cam.fov = off[3]
		elif _has("olho") or _arg("olho", "") != "":
			# `--olho=x,y,z,ax,ay,az,lente` olha a cena de um ponto fixo: é como se confere uma passada de lado.
			var eye := _arg("olho", "").split_floats(",")
			view._cam.look_at_from_position(Vector3(eye[0], eye[1], eye[2]), Vector3(eye[3], eye[4], eye[5]))
			view._cam.fov = eye[6]
		if flat:
			# O retrato chega de outra linha de execução, no relógio de verdade.
			OS.delay_msec(400)
		RenderingServer.render_loop_enabled = true
		await process_frame
		if not warm:
			warm = true
			if cuts.is_empty():
				continue
			await RenderingServer.frame_post_draw
			await process_frame
		if not cuts.is_empty():
			await RenderingServer.frame_post_draw
			RenderingServer.render_loop_enabled = false
			root.get_texture().get_image().get_region(Rect2i(0, 0, W, H)).save_png("%s/%02d_%05d.png" % [dir, piece, shot])
			continue
		root.get_texture().get_image().get_region(Rect2i(0, 0, W, H)).save_png("%s/%04d.png" % [dir, shot])
		shot += 1
	print("quadros=%d em %s" % [shot, dir])
	quit()
