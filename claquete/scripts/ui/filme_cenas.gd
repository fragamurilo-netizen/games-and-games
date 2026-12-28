class_name FilmeCenas
extends RefCounted
## As oito cenas-chave: antes de filmar, o storyboard em que se escolhe como cada uma será feita; depois, o que saiu.

static func monta(t: Tela, f: Dictionary) -> Control:
	var m: Mundo = t.m
	var k: int = clampi(t.est.get("cena", 0), 0, f.cenas.size() - 1)
	var tira := Ui.linha([], 6)
	for i in f.cenas.size(): tira.add_child(_quadrinho(t, f, i, i == k))
	var c: Dictionary = f.cenas[k]
	var grande := TextureRect.new()
	grande.texture = Quadro.textura(m, f, k, 768)
	grande.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	grande.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	Ui.enche(grande)
	grande.custom_minimum_size = Vector2(320, 180)
	var tipo: Dictionary = Banco.roteiros.tipos[c.tipo]
	var gente := []
	for i in c.quem:
		var p: Dictionary = f.papeis[i]
		gente.append("%s%s" % [p.nome, " (%s)" % m.pessoa(p.ator).nome if p.ator else ""])
	var esq := Ui.coluna([grande, Ui.linha([Ui.cresce(Ui.tit("%d. %s" % [k + 1, c.nome], 30)), Ui.etiqueta(tipo.nome), Ui.etiqueta("Noite" if c.noite else "Dia"), Ui.etiqueta("Externa" if c.ext else "Interna")], 8), Ui.rot(c.texto, 16, Ui.TINTA, false, true), Ui.rot("Em cena: " + ", ".join(gente), 14, Ui.CINZA, false, true)], 6)
	var dir := _planos(t, f, k) if int(c.filmada) < 0 else _filmada(t, f, k)
	dir.custom_minimum_size.x = 420
	return Ui.coluna([tira, Ui.enche(Ui.linha([Ui.enche(esq), dir], 20))], 12)


static func _quadrinho(t: Tela, f: Dictionary, i: int, sim: bool) -> Control:
	var c: Dictionary = f.cenas[i]
	var q := TextureRect.new()
	q.texture = Quadro.textura(t.m, f, i, 256)
	q.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	q.custom_minimum_size = Vector2(100, 62)
	Ui.cresce(q)
	var pe := Ui.linha([Ui.corta(Ui.rot(c.nome, 12, Ui.TINTA))], 4)
	if int(c.filmada) >= 0: pe.add_child(Ui.rot(str(int(c.nota)), 14, Ui.cor_nota(c.nota), true))
	elif c.abordagem != "": pe.add_child(Icone.no("ok", 13, Ui.BOM))
	var col := Ui.coluna([q, pe], 3)
	var p := Ui.clicavel(col, func(): t.muda("cena", i), sim, 4, Ui.PAINEL)
	Ui.cresce(p)
	if not c.corte: p.modulate = Color(1, 1, 1, 0.45)
	return p


static func pode_estimar(f: Dictionary, c: Dictionary) -> bool:
	return f.equipe.direcao.id != "" and f.equipe.fotografia.id != "" and f.equipe.musica.id != "" and c.quem.all(func(i): return f.papeis[i].ator != "") and f.papeis[0].ator != "" and f.papeis[1].ator != ""


static func _planos(t: Tela, f: Dictionary, k: int) -> Control:
	var m: Mundo = t.m
	var c: Dictionary = f.cenas[k]
	var est := pode_estimar(f, c)
	var l := Ui.coluna([], 5)
	var escolhe := func(a: String):
		c.abordagem = a
		c.sua = a != ""
		m.salvar()
		t.refaz()
	l.add_child(Ui.clicavel(Ui.coluna([Ui.rot("Deixar com a direção", 15, Ui.TINTA, true), Ui.rot("Quem dirige escolhe no dia, do jeito que domina.", 13, Ui.CINZA, false, true)], 1), escolhe.bind(""), c.abordagem == "", 9, Ui.PAINEL))
	var melhor := ""
	var topo := -1.0
	var vs := {}
	if est:
		for a in Producao.abordagens(m, c):
			vs[a] = Producao.valor_cena(m, f, c, a)
			if vs[a] > topo: topo = vs[a]; melhor = a
	for a in Producao.abordagens(m, c):
		var A: Dictionary = Banco.roteiros.abordagens[a]
		var info := []
		if float(A.custo) > 0: info.append(m.dinheiro(float(A.custo) * f.orcamento))
		if int(A.semanas) > 0: info.append("+%d semana%s" % [int(A.semanas), "" if int(A.semanas) == 1 else "s"])
		info.append("risco " + ("baixo" if float(A.risco) < 5 else ("médio" if float(A.risco) < 9 else "alto")))
		var x := Ui.coluna([Ui.linha([Ui.cresce(Ui.rot(A.nome, 15, Ui.TINTA, true)), Ui.rot(", ".join(info), 13, Ui.CINZA)]), Ui.rot(A.desc, 13, Ui.CINZA, false, true)], 1)
		if est: x.add_child(_faixa(vs[a], float(A.risco)))
		l.add_child(Ui.clicavel(x, escolhe.bind(a), c.abordagem == a, 9, Ui.PAINEL))
	var cab := Ui.coluna([Ui.tit("Como filmar", 26, Ui.destaque.lightened(0.3))], 4)
	if not est: cab.add_child(Ui.rot("Contrate a direção, a fotografia, a música e quem está em cena para ver quanto cada jeito rende.", 14, Ui.MEDIO, false, true))
	elif topo > 0: cab.add_child(Ui.rot("Com esta equipe, a melhor aposta é \"%s\"." % String(Banco.roteiros.abordagens[melhor].nome).to_lower() if m.nivel("producao") >= 2 else "A barra mostra o esperado e o quanto pode variar.", 14, Ui.CINZA, false, true))
	return Ui.coluna([cab, Tela.rola("planos", l)], 8)


static func _faixa(v: float, risco: float) -> Control:
	var b := Control.new()
	b.custom_minimum_size = Vector2(80, 16)
	b.draw.connect(func():
		var w := b.size.x - 34.0
		b.draw_style_box(Ui.caixa(Color("0d1016"), 3), Rect2(0, 5, w, 8))
		b.draw_style_box(Ui.caixa(Color(Ui.cor_nota(v), 0.35), 3), Rect2(w * clampf(v - risco, 0, 100) / 100.0, 5, w * (clampf(v + risco, 0, 100) - clampf(v - risco, 0, 100)) / 100.0, 8))
		b.draw_rect(Rect2(w * v / 100.0 - 1.5, 2, 3, 14), Ui.cor_nota(v))
		b.draw_string(Ui.forte, Vector2(w + 8, 15), str(int(v)), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Ui.TINTA))
	return b


static func _filmada(t: Tela, f: Dictionary, k: int) -> Control:
	var m: Mundo = t.m
	var c: Dictionary = f.cenas[k]
	var A: Dictionary = Banco.roteiros.abordagens[c.abordagem]
	var col := Ui.coluna([Ui.linha([Ui.selo(c.nota, 76), Ui.coluna([Ui.tit("Cena antológica" if c.antologica else ("Muito boa" if c.nota >= 72 else ("Funciona" if c.nota >= 54 else "Não convence")), 32, Ui.AMARELO if c.antologica else Ui.TINTA), Ui.rot("%s, %s" % [A.nome, "escolha sua" if c.get("sua", false) else "escolha da direção"], 15, Ui.CINZA), Ui.rot("Filmada em %s" % m.data_curta(c.filmada), 14, Ui.CINZA)], 0)], 16)], 14)
	if f.fase in ["filmagem", "pos"] and not c.get("refeita", false):
		var custo := Producao.custo_refazer(f)
		col.add_child(Ui.tit("Refilmar", 26, Ui.destaque.lightened(0.3)))
		col.add_child(Ui.rot("Custa %s e uma semana. Só dá para refazer cada cena uma vez." % m.dinheiro(custo), 14, Ui.CINZA, false, true))
		var l := Ui.coluna([], 5)
		for a in Producao.abordagens(m, c):
			var x := Ui.coluna([Ui.rot(Banco.roteiros.abordagens[a].nome, 15, Ui.TINTA, true), _faixa(Producao.valor_cena(m, f, c, a), float(Banco.roteiros.abordagens[a].risco) * 0.8)], 1)
			var acao := func():
				if custo > m.estudio.caixa: t.jogo.avisar("Falta dinheiro no caixa para refilmar.")
				else:
					Producao.refazer_cena(m, f, k, a)
					m.salvar()
					t.jogo.avisar("Nova tomada: %d." % int(c.nota))
					t.jogo.atualizar()
			l.add_child(Ui.clicavel(x, acao, false, 8, Ui.PAINEL))
		col.add_child(Tela.rola("refaz", l))
	return col
