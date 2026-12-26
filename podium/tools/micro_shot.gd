extends Node
## Foto de perto dos microdetalhes de cenário num estúdio: bash tools/run.sh --foto micro_shot --o=grama
## --o=grama (gramado, linhas, desgaste e grama alta), cesta, traves, torcida. Sai em /tmp/micro_<o>.jpg
func _ready() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			a[s.get_slice("=", 0).trim_prefix("--")] = s.get_slice("=", 1)
	var what := str(a.get("o", "grama"))
	Stage.quality = int(a.get("q", 2))     # --q=0|1|2: mede o custo por qualidade (imprime ms por quadro)
	var w := Node3D.new()
	add_child(w)
	Sport.draw_anim = true
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.fov = 45
	match what:
		"grama":
			Stage.sky(w, "dia", 30.0)
			# --sem: mesma cena sem as lâminas, para medir o custo da grama 3D
			Stage.ground(w, "mato", Vector2(200, 200), Vector3(0, -0.02, 0), {"alt": 0.0 if a.has("sem") else 0.14})
			Stage.ground(w, "grama", Vector2(24, 30), Vector3.ZERO, {"gasto": [Vector4(3, -4, 3, 2.5)], "alt": 0.0 if a.has("sem") else Grass.LAWN})
			Stage.patch(w, "terra", PackedVector2Array([Vector2(-6, -8), Vector2(-3, -8), Vector2(-3, -3), Vector2(-6, -3)]), 0.012)
			Stage.lines(w, [["l", -8.0, -2.0, 8.0, -2.0], ["c", 0.0, -2.0, 3.0, 0.0, 360.0]], 0.10, Color.WHITE, 0.014)
			var b := Build.new()
			b.color(Color("#f4f4f4"), 0.5)
			b.ball(Vector3(0.6, 0.11, -0.6), 0.11, 16)
			b.color(Color("#d8202c"), 0.5)
			b.box(Vector3(-1.2, 0.15, -1.5), Vector3(0.3, 0.3, 0.3))
			w.add_child(b.node())
			cam.position = Vector3(float(a.get("x", 0.0)), float(a.get("h", 0.9)), float(a.get("z", 3.2)))
			cam.look_at(Vector3(float(a.get("x", 0.0)) * 0.5, 0.0, -3.0))
		"cesta":
			Stage.sky(w, "interno", 40.0)
			Stage.ground(w, "madeira", Vector2(20, 30))
			var street := a.has("rua")
			var h := PropsJogo.hoop(w, -1.0, 14.0, 3.05, {"meia": street, "posse": 12 if street else 24})
			PropsJogo.hoop_clock(h, float(a.get("seg", 7)))
			cam.position = Vector3(float(a.get("x", 3.4)), float(a.get("h", 2.4)), -14.0 + float(a.get("z", 7.5)))
			cam.look_at(Vector3(0, float(a.get("ly", 2.3)), -14.0 - 0.3))
		"traves":
			Stage.sky(w, "dia", 30.0)
			Stage.ground(w, "grama", Vector2(60, 40))
			PropsJogo.goal_trim(w, "futebol", 3.66, 2.44, -2.0, 0.0, -6.0)
			var b := Build.new()
			b.color(Color("#f6f7fa"), 0.35)
			b.tube([Vector3(-3.66, 0, -6), Vector3(-3.66, 2.44, -6), Vector3(3.66, 2.44, -6), Vector3(3.66, 0, -6)], 0.06, 10)
			w.add_child(b.node())
			PropsJogo.corner_flag(w, Vector3(-6.5, 0, -5), Color("#ffd23d"))
			PropsJogo.rugby_posts(w, -14.0)
			PropsJogo.volley_posts(w, 4.5, 5.4, 2.43, Color("#2a55c0"))
			Stage.net(w, Vector3(-4.9, 1.43, 0), Vector3(4.9, 1.43, 0), 1.0, 0.1, 0.07)
			cam.position = Vector3(float(a.get("x", 2.0)), float(a.get("h", 2.6)), float(a.get("z", 9.0)))
			cam.look_at(Vector3(0, 1.6, -4.0))
		"torcida":
			Stage.sky(w, str(a.get("ceu", "interno")), 40.0)
			Stage.ground(w, "concreto", Vector2(80, 60))
			Stage.stand(w, Vector3(24, 0, -8), Vector3(-24, 0, -8), 14, {"seed": 4})
			Stage.boards(w, Vector3(-24, 0, -7.9), Vector3(24, 0, -7.9), 1.0, 0)
			Stage.hype(float(a.get("festa", 0.3)))
			cam.position = Vector3(float(a.get("x", 4.0)), float(a.get("h", 4.5)), float(a.get("z", 6.0)))
			cam.look_at(Vector3(float(a.get("x", 4.0)) - 2.0, float(a.get("ly", 3.5)), -12.0))
	for i in 14:
		await get_tree().process_frame
	var t0 := Time.get_ticks_usec()
	for i in 12:
		await RenderingServer.frame_post_draw
	print("%s q%d: %.0f ms por quadro" % [what, Stage.quality, (Time.get_ticks_usec() - t0) / 12000.0])
	get_viewport().get_texture().get_image().save_jpg("/tmp/micro_%s%s.jpg" % [what, str(a.get("n", ""))], 0.9)
	OS.kill(OS.get_process_id())
