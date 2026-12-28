extends RefCounted
## Mostra uma cena isolada e salva a imagem: --tool=cena --o=lote [--hora=20] [--zoom=1] [--seg=2]

func rodar(jogo: Node, args: Dictionary) -> int:
	OS.low_processor_usage_mode = false
	var m := Mundo.novo("Estúdio Alvorada", "medio", int(args.get("semente", 42)))
	var c: Control
	match String(args.get("o", "lote")):
		"lote":
			c = Lote.new()
			jogo.add_child(c)
			c.monta(m)
			c.define_hora(float(args.get("hora", 15)))
			if args.has("zoom"):
				c.centra(CenaIso.tela(float(args.get("x", 58)), float(args.get("y", 50))), float(args.zoom), true)
	var t0 := Time.get_ticks_msec()
	while Fabrica.ocupada():
		await jogo.get_tree().process_frame
	print("texturas em ", Time.get_ticks_msec() - t0, " ms")
	await jogo.get_tree().create_timer(float(args.get("seg", 1.5))).timeout
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/arte"))
	jogo.get_viewport().get_texture().get_image().save_png("res://build/arte/cena.png")
	return 0
