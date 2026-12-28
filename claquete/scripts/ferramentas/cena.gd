extends RefCounted
## Mostra uma cena ou tela e salva a imagem em build/arte/cena.png.
##   --tool=cena --o=lote [--hora=20] [--zoom=1 --x= --y=] [--seg=2]
##   --tool=cena --o=menu
##   --tool=cena --o=jogo [--local=roteiros] [--semanas=60] [--filme=1] [--pessoa=Q123] [--semente=42] [--nome=arquivo]

func rodar(jogo: Node, args: Dictionary) -> int:
	OS.low_processor_usage_mode = false
	match String(args.get("o", "lote")):
		"menu":
			jogo.mostrar_menu()
		"jogo":
			await partida(jogo, args)
		"lote":
			var m := Mundo.novo("Estúdio Alvorada", "medio", int(args.get("semente", 42)))
			var c := Lote.new()
			jogo.add_child(c)
			c.monta(m)
			c.define_hora(float(args.get("hora", 15)))
			if args.has("zoom"):
				c.centra(CenaIso.tela(float(args.get("x", 58)), float(args.get("y", 50))), float(args.zoom), true)
	await foto(jogo, args.get("nome", "cena"), float(args.get("seg", 1.2)))
	return 0


func partida(jogo: Node, args: Dictionary) -> void:
	jogo.comecar("Estúdio Alvorada", args.get("inicio", "medio"), int(args.get("semente", 42)))
	var m: Mundo = jogo.m
	var r := Robo.new(m)
	for i in int(args.get("semanas", 0)):
		r.semana()
		if not m.avancar(): break
	while not m.pendencias.is_empty() and not args.has("decisao"):
		m.decidir(0)
	if args.has("filme"):
		var fs := m.meus()
		if args.has("fase"): fs = m.meus(args.fase)
		if fs: jogo.filme_sel = fs[mini(int(args.filme), fs.size() - 1)].id
	if args.has("pessoa"): jogo.pessoa_sel = args.pessoa
	if args.has("local"): jogo.ir(args.local)
	else: jogo.atualizar()


static func foto(jogo: Node, nome: String, seg := 1.2) -> void:
	for i in 3: await jogo.get_tree().process_frame
	var t0 := Time.get_ticks_msec()
	while Fabrica.ocupada() and Time.get_ticks_msec() - t0 < 40000:
		await jogo.get_tree().process_frame
	await jogo.get_tree().create_timer(seg).timeout
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/arte"))
	jogo.get_viewport().get_texture().get_image().save_png("res://build/arte/%s.png" % nome)
