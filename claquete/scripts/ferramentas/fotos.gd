extends RefCounted
## Abre cada tela com uma partida em andamento e salva a imagem. Também é o teste de que nenhuma tela quebra.

func rodar(jogo: Node, args: Dictionary) -> int:
	var pasta: String = args.get("saida", "build/fotos")
	DirAccess.make_dir_recursive_absolute(pasta)
	OS.low_processor_usage_mode = false  # no modo econômico, tela parada não redesenha e a foto nunca chega
	RenderingServer.render_loop_enabled = false  # só desenha na hora da foto
	jogo.mostrar_menu()
	await foto(jogo, pasta, "00_menu")
	jogo.comecar("Estúdio Alvorada", "medio", 42)
	var m: Mundo = jogo.m
	await foto(jogo, pasta, "01_lote")
	jogo.ir("roteiros")
	await foto(jogo, pasta, "02_roteiros")
	m.roteiros.sort_custom(func(a, b): return a.leitura > b.leitura)
	var f := m.comprar_roteiro(m.roteiros[0].id)
	jogo.escalar(f.id, 0)
	var tela: Node = jogo.corpo.get_child(0)
	jogo.abrir_pessoa(tela._selecao()[0].id)
	await foto(jogo, pasta, "03_escalacao")
	# Clica nos botões de verdade: proposta aceita, verba, sinal verde e avanço de semana.
	jogo.escalar(f.id, 0)
	jogo.abrir_pessoa(jogo.corpo.get_child(0)._selecao()[0].id)
	if not clicar(jogo, "Fazer a proposta") or f.papeis[0].ator == "":
		print("SCRIPT ERROR: a proposta pelo pedido do agente não fechou")
		return 1
	await foto(jogo, pasta, "04_desenvolvimento")
	var r := Robo.new(m)
	r._montar(f)
	if f.fase == "desenvolvimento":
		jogo.atualizar()
		clicar(jogo, "Dar sinal verde")
	var antes := m.semana
	jogo.avancar(1)
	if m.semana != antes + 1:
		print("SCRIPT ERROR: a semana não avançou")
		return 1
	if f.fase == "desenvolvimento": m.negociacoes.clear()
	jogo.abrir_filme(f.id)
	await foto(jogo, pasta, "04_filme")
	r.max_filmes = 3
	var viu := {}
	for i in 260:
		if not m.pendencias.is_empty() and not viu.has(m.pendencias[0].tipo):
			viu[m.pendencias[0].tipo] = true
			jogo.fechar()
			jogo.atualizar()
			await foto(jogo, pasta, "05_decisao_" + m.pendencias[0].tipo)
		for x in m.meus("pronto"):
			if x.data < 0 and not viu.has("lanc") and m.pendencias.is_empty():
				viu.lanc = true
				m.testar_publico(x)
				jogo.abrir_filme(x.id)
				await foto(jogo, pasta, "06_lancamento")
		r.semana()
		if not m.avancar(): break
	while not m.pendencias.is_empty(): m.decidir(0)
	jogo.ir("painel")
	await foto(jogo, pasta, "07_painel")
	var fs := m.meus("catalogo")
	fs.sort_custom(func(a, b): return a.bilheteria > b.bilheteria)
	jogo.abrir_filme(fs[0].id)
	await foto(jogo, pasta, "08_resultado")
	jogo.ir("talentos")
	jogo.abrir_pessoa("c_fernandatorres")
	await foto(jogo, pasta, "09_talentos")
	for t in ["mercado", "premios", "estudio"]:
		jogo.ir(t)
		await foto(jogo, pasta, "10_" + t)
	return 0


func clicar(no: Node, texto: String) -> bool:
	for b in no.find_children("*", "Button", true, false):
		if b.text == texto and b.is_visible_in_tree() and not b.disabled:
			b.pressed.emit()
			return true
	print("SCRIPT ERROR: botão não encontrado: ", texto)
	return false


func foto(jogo: Node, pasta: String, nome: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 4: await jogo.get_tree().process_frame
	while Fabrica.ocupada(): await jogo.get_tree().process_frame
	await RenderingServer.frame_post_draw
	jogo.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [pasta, nome])
	RenderingServer.render_loop_enabled = false
	print("foto ", nome)
