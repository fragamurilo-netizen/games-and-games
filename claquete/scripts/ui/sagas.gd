class_name Sagas
extends RefCounted
## Mesa das franquias: a linha do tempo com as capas, a saúde da saga e tudo o que dá para fazer com ela.


static func monta(t: Tela) -> Control:
	var m: Mundo = t.m
	var fs := m.lancados().filter(func(f): return not f.get("empresa_anterior", false) and f.fase == "catalogo")
	if fs.is_empty(): return Tela.vazio("Nada para continuar ainda", "Quando um filme seu sair de cartaz, ele pode virar saga: sequência, prelúdio, spin-off, trilogia, encontro de franquias.")
	var grupos := {}
	for f in fs: grupos.get_or_add(Franquias.nome(f), []).append(f)
	var nomes := grupos.keys()
	var forca := func(k: String) -> float: return m.franquias[k].forca if m.franquias.has(k) else Franquias.vontade(grupos[k][0])
	nomes.sort_custom(func(a, b): return forca.call(a) + (20.0 if m.franquias.has(a) else 0.0) > forca.call(b) + (20.0 if m.franquias.has(b) else 0.0))
	var sel: String = t.est.get("saga", nomes[0])
	if not grupos.has(sel): sel = nomes[0]
	var lista := Ui.coluna([], 6)
	for k in nomes:
		var f: Dictionary = grupos[k][0]
		var v: float = forca.call(k)
		var sub := "%s, %d filmes" % [Franquias.forca_txt(v), m.franquias[k].filmes.size()] if m.franquias.has(k) else Franquias.forca_txt(v)
		var l := Ui.linha([Poster.novo(m, f, 44), Ui.cresce(Ui.coluna([Ui.corta(Ui.rot(k, 16, Ui.TINTA, true)), Ui.corta(Ui.rot(sub, 13, Ui.CINZA)), Ui.barra(v, Ui.cor_nota(v), 4)], 3))], 10)
		lista.add_child(Ui.clicavel(l, func():
			t.est.erase("saga_tipo")
			t.muda("saga", k), k == sel, 8))
	return Ui.linha([Tela.lateral(Tela.rola("sagas", lista), 290), Ui.enche(Tela.rola("saga", _detalhe(t, sel, grupos[sel])))], 18)


static func _detalhe(t: Tela, k: String, meus: Array) -> Control:
	var m: Mundo = t.m
	var fr: Dictionary = m.franquias.get(k, {})
	var todos := Franquias.filmes(m, fr) if fr else meus
	if t.est.get("saga_ordem", "estreia") == "historia" and fr: todos = Franquias.cronologia(m, fr)
	var alvo: Dictionary = {}
	for f in todos: if f.id == t.est.get("saga_filme", ""): alvo = f
	if alvo.is_empty() or alvo.fase != "catalogo":
		for f in todos: if f.fase == "catalogo": alvo = f
	var c := Ui.coluna([], 14)
	# cabeçalho e saúde
	var forca: float = fr.forca if fr else Franquias.vontade(alvo)
	var saude := Ui.linha([Ui.cresce(Ui.medidor("Vontade do público", forca, 150)), Ui.cresce(Ui.medidor("Cansaço", fr.get("fadiga", 0.0), 90))], 22)
	var plano := Ui.fluxo([], 8)
	if int(fr.get("plano", 0)) > 0:
		var feitos := Franquias.principais(m, fr)
		plano.add_child(Pecas.corpo_icone("ok" if fr.get("fechada", false) else "relogio", "Saga completa em %d filmes" % fr.plano if fr.get("fechada", false) else "Prometida em %d filmes, %d no ar" % [fr.plano, feitos], Ui.BOM if fr.get("fechada", false) else Ui.CINZA, 15))
	elif not alvo.get("empresa_anterior", false):
		for n in [3, 5]:
			var b := Ui.bot("Prometer uma trilogia" if n == 3 else "Prometer cinco filmes", func():
				if Franquias.anunciar(m, alvo, n): t.jogo.avisar("Saga anunciada. Você tem nove anos para cumprir.")
				t.refaz())
			b.tooltip_text = "Anima os fãs agora. Fechar a saga dá prestígio e público no último capítulo; não fechar em nove anos custa caro."
			plano.add_child(b)
	c.add_child(Ui.linha([Ui.cresce(Ui.coluna([Ui.corta(Ui.tit(k, 36)), Ui.rot(Franquias.forca_txt(forca), 15, Ui.CINZA)], 2)), plano], 14))
	c.add_child(saude)
	# linha do tempo
	var ordem := Ui.escolha([["estreia", "Ordem de estreia"], ["historia", "Ordem da história"]], t.est.get("saga_ordem", "estreia"), func(x): t.muda("saga_ordem", x), 13)
	var fita := Ui.linha([], 0)
	for i in todos.size():
		var f: Dictionary = todos[i]
		if i: fita.add_child(_elo())
		var laco: String = f.get("laco", "original")
		var ano := str(m.ano0 + int(f.lancado) / 52) if f.lancado >= 0 else "em produção"
		var cx := Ui.coluna([Poster.novo(m, f, 118), Ui.rot(Franquias.TIPOS[laco].nome if Franquias.TIPOS.has(laco) else "O primeiro", 12, Ui.legivel(Ui.destaque) if laco != "original" else Ui.CINZA, true), Ui.larg(Ui.corta(Ui.rot(f.titulo, 14, Ui.TINTA, true)), 118),
			Ui.rot("%s, nota %d" % [ano, int(f.critica)] if f.lancado >= 0 else ano, 12, Ui.CINZA)], 3)
		var id: String = f.id
		var clic := Ui.clicavel(cx, func():
			if f.fase == "catalogo":
				t.est.saga_filme = id
				t.est.erase("saga_tipo")
				t.refaz()
			else: t.jogo.abrir_filme(id), f.id == alvo.id, 8)
		fita.add_child(clic)
	var rolo := ScrollContainer.new()
	rolo.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rolo.custom_minimum_size.y = 268
	rolo.add_child(fita)
	c.add_child(Tela.secao("Linha do tempo", rolo, ordem if todos.size() > 1 else null))
	# o que fazer a partir do filme escolhido
	var tipo: String = t.est.get("saga_tipo", "")
	var g := Ui.grade(4, [], 10)
	for x in Franquias.TIPOS:
		var T: Dictionary = Franquias.TIPOS[x]
		var nao := Franquias.trava(m, alvo, x)
		var cart := Ui.coluna([Ui.rot(T.nome, 17, Ui.TINTA if nao == "" else Ui.CINZA, true), Ui.rot(T.desc if nao == "" else nao, 13, Ui.CINZA, false, true), Ui.espaco(), Ui.rot(m.dinheiro(Franquias.custo(m, x)), 14, Ui.TINTA if nao == "" else Ui.CINZA, true)], 5)
		cart.custom_minimum_size.y = 124
		var b := Ui.cresce(Ui.clicavel(cart, func(): if nao == "": t.muda("saga_tipo", x if tipo != x else ""), tipo == x, 12))
		if nao != "": b.modulate.a = 0.62
		g.add_child(b)
	c.add_child(Tela.secao("Depois de %s" % alvo.titulo, g))
	if tipo != "" and Franquias.trava(m, alvo, tipo) == "": c.add_child(_ficha(t, alvo, tipo))
	return c


static func _elo() -> Control:
	var x := Control.new()
	x.custom_minimum_size = Vector2(26, 0)
	x.draw.connect(func():
		x.draw_line(Vector2(0, 96), Vector2(26, 96), Ui.CINZA, 3.0)
		x.draw_circle(Vector2(13, 96), 5.0, Ui.AMARELO))
	return x


## Título, quem estrela, gênero e parceiro, antes de encomendar.
static func _ficha(t: Tela, f: Dictionary, tipo: String) -> Control:
	var m: Mundo = t.m
	var op: Dictionary = t.est.get_or_add("saga_op_" + tipo + f.id, {})
	var c := Ui.coluna([], 12)
	if tipo == "derivado":
		var ql := Ui.fluxo([], 8)
		var v := Franquias.queridos(f)
		if not op.has("papel"): op.papel = v[0][0]
		for q in v.slice(0, 5):
			var p: Dictionary = f.papeis[q[0]]
			var linha := Ui.coluna([Ui.rot(Nomes.chama(p), 16, Ui.TINTA, true), Ui.rot("%s, %s" % [Roteiro.TIPOS_PAPEL.get(p.tipo, p.tipo), m.pessoa(p.ator).nome if p.ator != "" else "sem ator"], 13, Ui.CINZA), Ui.linha([Ui.rot("Simpatia", 12, Ui.CINZA), Ui.larg(Ui.barra(q[1], Ui.cor_nota(q[1]), 5), 70)], 6)], 3)
			ql.add_child(Ui.clicavel(linha, func():
				op.papel = q[0]
				op.erase("titulo")
				t.refaz(), op.papel == q[0], 10))
		c.add_child(_campo("Quem ganha o filme", ql))
	if tipo == "encontro":
		var ps := Franquias.parceiras(m, f)
		if not op.has("com"): op.com = ps[0].id
		c.add_child(_campo("Encontra", Ui.escolha(ps.slice(0, 6).map(func(x): return [x.id, Franquias.nome(x)]), op.com, func(x):
			op.com = x
			op.erase("titulo")
			t.refaz(), 14)))
	if tipo in ["derivado", "recomeco", "encontro"]:
		if not op.has("genero"): op.genero = f.genero
		var ks: Array = Banco.generos.keys()
		c.add_child(_campo("Gênero", Ui.larg(Ui.opcoes(ks.map(func(x): return Banco.generos[x].nome), ks.find(op.genero), func(i):
			op.genero = ks[i]
			t.refaz()), 220)))
	var ts := Franquias.titulos(m, f, tipo, op)
	if not op.has("titulo"): op.titulo = ts[0]
	var campo := LineEdit.new()
	campo.text = op.titulo
	campo.max_length = 40
	campo.custom_minimum_size.x = 340
	campo.text_changed.connect(func(x): op.titulo = x)
	var ideias := Ui.fluxo([campo], 8)
	for x in ts: if x != op.titulo: ideias.add_child(Ui.clicavel(Ui.rot(x, 14), func():
		op.titulo = x
		t.refaz(), false, 7))
	c.add_child(_campo("Título", ideias))
	var b := Ui.bot("Encomendar por %s" % m.dinheiro(Franquias.custo(m, tipo)), func():
		var n := Franquias.criar(m, f, tipo, op)
		if n:
			t.est.erase("saga_tipo")
			m.salvar()
			t.jogo.abrir_filme(n.id)
		else: t.jogo.avisar(Franquias.trava(m, f, tipo)), true)
	c.add_child(Ui.linha([b, Ui.cresce(Ui.rot("O roteiro fica pronto em seis semanas. Os personagens entram com o passado deles, e o elenco anterior aparece no topo da lista.", 14, Ui.CINZA, false, true))], 14))
	return Tela.secao(Franquias.TIPOS[tipo].nome, Ui.painel(c, 18))


static func _campo(n: String, x: Control) -> Control:
	return Ui.linha([Ui.larg(Ui.rot(n, 14, Ui.CINZA), 130), Ui.cresce(x)], 10)
