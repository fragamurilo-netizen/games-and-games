extends SceneTree
## Folha de perto de quem leva a placa do round: o corpo, a placa com as duas mãos e cada mão em close, para conferir a pega.
## xvfb-run -a godot --audio-driver Dummy --path . --script res://tools/placa_sheet.gd -- --out=/tmp/p.png [--de=0 --ate=19] [--t=2.0,4.2] [--q=2] [--mao=1]
## Com `--medir` não desenha: escreve a distância de cada punho ao lugar da borda em todo o trajeto. Roda com `--headless`.
const Card := preload("res://scripts/ui/fight2d/tv_card_3d.gd")
const RingCast := preload("res://scripts/ui/fight2d/ring_cast.gd")
const CELL := Vector2i(640, 900)


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var dry := "--medir" in OS.get_cmdline_user_args()
	AppSettings.fight_quality = int(_arg("q", "2"))
	AppSettings.cinema = true
	seed(5)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	await process_frame
	var w := GameWorld.new()
	w.rng.seed = 5
	var fa := FighterGenerator.make(w, "M77", 74.0, 0, false, "BRA")
	var fb := FighterGenerator.make(w, "M77", 72.0, 0, false, "USA")
	var st := FightStage2D.new()
	st.setup(w, fa, fb)
	st.production = 2
	st.intro = false
	st.bout_info = {"event": "CagePulse 1", "div": "Meio-médio", "slot": "Luta principal", "rounds": 3, "title": false}
	st.set_scorebug({"a": fa.last, "b": fb.last, "ta": "", "tb": "", "title": "", "rounds": 3})
	st.size = CELL
	var host := Control.new()
	root.add_child(host)
	var view := FightView3D.new()
	view.setup(st, st._org, st.logo)
	view.size = CELL
	host.add_child(view)
	await process_frame
	st.set_process(false)
	view.set_process(false)
	view._hud.visible = false
	RenderingServer.render_loop_enabled = false
	st._process(1.0 / 60.0)
	view._process(1.0 / 60.0)
	var girls: Array = RingCast.everyone().slice(int(_arg("de", "0")), int(_arg("ate", "19")))
	var times := Array(_arg("t", "2.0,4.2").split(",")).map(func(x: String) -> float: return float(x))
	var sheet := Image.create_empty(CELL.x * 2, CELL.y * girls.size() * times.size(), false, Image.FORMAT_RGB8)
	var row := 0
	var bad := 0
	for who: Dictionary in girls:
		if not dry:
			RingCast.ensure(who, w)
			var t0 := Time.get_ticks_msec()
			while HumanPortrait.pack(HumanPortrait.key_of(RingCast.card(who, w), w)).is_empty() and Time.get_ticks_msec() - t0 < 45000:
				await process_frame
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([who.nome, "placa"])
		var rig := Rig2D.ring_girl(rng, w, who)
		rig.shorts = st._org
		var card := Card.new(view)
		card.who = rig
		card.number = int(_arg("numero", "2"))
		card.oneh = int(_arg("mao", "0"))
		var far := 0.0
		for n in (360 if dry else times.size()):
			var t: float = n / 60.0 if dry else times[n]
			for k in (1 if dry else 3):
				card.since = t - (0 if dry else 2 - k) / 60.0
				view._dt = 1.0 / 60.0
				view._t += 1.0 / 60.0
				card.cast()
				view._tv.contact.settle(1.0 / 60.0, "placa" if dry else "placa%d" % n, false)
			var fig: Dictionary = view._cast[rig]
			var body: Human3D = fig.body
			var u := rig.height_k
			var turn := view._board.global_basis.orthonormalized()
			var spots: Array[Vector3] = []
			for s in 2:
				if body.waves[s]:
					spots.append((body._world[Human3D.B_HAND + s] as Transform3D).origin)
					continue
				var at: Vector3 = (body._world[Human3D.B_HAND + s] as Transform3D).origin + (body.clasp[s] as Basis) * Human3D.PINCH_AT * u
				spots.append(at)
				var on := turn.transposed() * (at - view._board.global_position) / u
				far = maxf(far, maxf(absf(on.y + Card.GRIP.y), maxf(absf(on.z - Card.GRIP.z), absf(absf(on.x) - Card.GRIP.x) - 0.04)))
			if dry:
				continue
			var mid := view._board.global_position
			var shots := [[(body._world[Human3D.B_HEAD] as Transform3D).origin - Vector3.UP * 0.9 * u, 5.6], [(body._world[Human3D.B_HEAD] as Transform3D).origin + Vector3.UP * 0.1 * u, 1.9]]
			for i in 2:
				var tall: float = shots[i][1] * u
				view._cam.fov = 24.0
				var off := (turn.z + turn.x * (0.25 if i != 3 else -0.25)).normalized() * tall * 0.5 / tan(deg_to_rad(12.0))
				view._cam.near = 0.05
				view._cam.look_at_from_position(shots[i][0] + off, shots[i][0])
				RenderingServer.render_loop_enabled = true
				await process_frame
				await RenderingServer.frame_post_draw
				await RenderingServer.frame_post_draw
				var img := view._vp.get_texture().get_image()
				img.convert(Image.FORMAT_RGB8)
				img.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
				sheet.blit_rect(img, Rect2i(Vector2i.ZERO, CELL), Vector2i(i * CELL.x, row * CELL.y))
				RenderingServer.render_loop_enabled = false
			row += 1
		print("%s: borda da placa a %.1f cm do lugar da mao" % [who.nome, far / 3.5 * 100.0])
		if far > 0.02:
			bad += 1
		view._cast[rig].root.visible = false
	if not dry:
		sheet.save_png(_arg("out", "/tmp/placa.png"))
	print("PLACA %d pessoas, %d com a mao fora do lugar" % [girls.size(), bad])
	quit(1 if bad > 0 else 0)
