extends Node
## Fotografa só o fim de uma prova (roda, cumprimento, abraço), sem jogar até lá: rápido para conferir a cena.
## bash tools/run.sh --foto festa_shot --ev=tenis_m,basq_m --t=1.4,5 [--pre=20 passos antes do fim] [--perde] [--sd=1] --out=/tmp/f
func _ready() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--") and not s.begins_with("--tool"):
			a[s.get_slice("=", 0).trim_prefix("--")] = s.get_slice("=", 1) if "=" in s else "1"
	Save.dry = true
	Gfx.level = int(a.get("q", 1))
	Stage.quality = mini(Gfx.level, 2)
	RenderingServer.render_loop_enabled = false      # só o quadro da foto custa
	TvCam.mode = 0
	Diretor.force = true
	Sport.draw_anim = true
	add_child(Sfx.new())
	for id in str(a.get("ev", "tenis_m")).split(","):
		var sd := int(a.get("sd", 1))
		seed(sd)
		var ev := Roster.event(id)
		var hud := Hud.new()
		var s: Sport = (load("res://scripts/sports/%s.gd" % ev["script"]) as Script).new()
		add_child(s)
		s.add_child(Gfx.broadcast_grade())
		add_child(hud)
		hud.sport = s
		hud.set_process(false)
		hud.visible = false
		s.setup(ev, Roster.make(ev, "BRA", sd), hud, sd + 77)
		Cast.wait(Cast.start(s.specs()))
		s.build()
		Ctl.clear()
		Ctl.bot_on = true
		s.phase = "intro"
		s.cine._abriu = true
		s.start_play()
		for i in int(a.get("pre", 90)):
			Ctl.poll()
			s.step(1.0 / 60.0)
		if s is Duel:
			(s as Duel).stage = "f"
			(s as Duel).log_txt.append(["f", not a.has("perde"), ""])
			(s as Duel)._close()
		else:
			var rows: Array = []
			for i in s.people.size():
				rows.append({"p": s.people[(i + s.me) % s.people.size()], "valor": i, "txt": "%dº" % (i + 1)})
			s.finish(rows)
		s.cine._fechou = 1
		s.cine._vencedor()
		var t := 0.0
		for w: float in str(a.get("t", "1.4,5")).split_floats(","):
			while t < w:
				s.step(1.0 / 60.0)
				t += 1.0 / 60.0
				if w - t < 0.25:
					Cloth.tick()
			s.cine.tela.set_process(false)
			s.cine.tela._process(1.0 / 60.0)
			RenderingServer.render_loop_enabled = true
			for i in 3:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s_%s_%d.jpg" % [a.get("out", "/tmp/f"), id, roundi(w * 10.0)], 0.9)
			RenderingServer.render_loop_enabled = false
			print("foto %s %.1f s" % [id, w])
		hud.queue_free()
		s.queue_free()
		await get_tree().process_frame
	OS.kill(OS.get_process_id())
