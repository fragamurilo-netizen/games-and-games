class_name FilmeCenas
extends RefCounted
## As cenas-chave: antes de filmar, o storyboard em que se escolhe como cada uma será feita; depois, o que saiu.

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
	grande.custom_minimum_size = Vector2(270, 106)
	var tipo: Dictionary = Banco.roteiros.tipos[c.tipo]
	var gente := []
	for i in c.quem:
		var p: Dictionary = f.papeis[i]
		gente.append("%s%s" % [p.nome, " (%s)" % m.pessoa(p.ator).nome if p.ator else ""])
	var esq := Ui.coluna([grande, Ui.linha([Ui.corta(Ui.tit("%d. %s" % [k + 1, c.nome], 28)), Ui.etiqueta(tipo.nome), Ui.etiqueta("Noite" if c.noite else "Dia"), Ui.etiqueta("Externa" if c.ext else "Interna")], 8), Ui.rot(c.texto, 16, Ui.TINTA, false, true), Ui.rot("Em cena: " + ", ".join(gente), 14, Ui.CINZA, false, true)], 6)
	if c.filmada < 0 and f.fase in ["desenvolvimento", "pre", "filmagem"]:
		esq.add_child(Ui.bot("Texto e ponto de vista", func(): _texto(t, f, k)))
	if c.has("entrega"):
		var p: Dictionary = f.papeis[c.quem[c.pov]]
		esq.add_child(Ui.rot("%s quer %s. A cena deixa %s." % [Nomes.chama(p), p.get("desejo", "uma resposta"), c.entrega], 14, Ui.MEDIO, false, true))
	var dir := _planos(t, f, k) if int(c.filmada) < 0 else _filmada(t, f, k)
	dir.custom_minimum_size.x = 364
	return Ui.coluna([tira, Ui.enche(Ui.linha([Ui.enche(esq), dir], 16))], 10)


static func _quadrinho(t: Tela, f: Dictionary, i: int, sim: bool) -> Control:
	var c: Dictionary = f.cenas[i]
	var q := TextureRect.new()
	q.texture = Quadro.textura(t.m, f, i, 256)
	q.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	q.custom_minimum_size = Vector2(64, 56)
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
	var editavel: bool = f.fase in ["filmagem", "pos"]
	if f.fase in ["pos", "pronto", "cartaz", "catalogo"] and c.corte:
		col.add_child(Ui.bot("Rever a partir desta cena", func(): FilmeSet.assistir(t, f, "", k), true))
	var lista := Ui.coluna([], 9)
	if c.get("tomadas", []): lista.add_child(tomadas(t, f, k, editavel))
	if editavel:
		lista.add_child(Ui.rot("Nova tomada", 16, Ui.TINTA, true))
		lista.add_child(FilmeSet.visor(t, f, k, 420, {"livre": true}, 146))
		lista.add_child(FilmeSet.direcao(t, f, k))
		lista.add_child(FilmeSet.comando(t, f, k))
	col.add_child(Tela.rola("tomadas", lista))
	return col


static func tomadas(t: Tela, f: Dictionary, k: int, editavel: bool) -> Control:
	var c: Dictionary = f.cenas[k]
	var col := Ui.coluna([], 6)
	var grade := Ui.grade(2, [], 8)
	for i in c.get("tomadas", []).size():
		var a: Dictionary = c.tomadas[i]
		var letra := String.chr(65 + i)
		var texto := "%s · %d · %.1f s" % [letra, a.nota, a.dur]
		if c.get("reacao", -1) == i: texto += " · 2º"
		var tx := Ui.coluna([FilmeSet.visor(t, f, k, 300, {"tomada": i}, 84), Ui.corta(Ui.rot(texto, 14, Ui.TINTA, true)),
			Ui.rot("%s · %s" % [Producao.Negativo.PLANOS[a.direcao.plano], t.m.dinheiro(a.custo)], 13, Ui.CINZA, false, true)], 3)
		var p := Ui.clicavel(tx, func():
			if not editavel: return
			Producao.Negativo.escolher(c, i)
			t.m.salvar()
			t.refaz(), int(c.escolhida) == i, 6, Ui.PAINEL)
		p.tooltip_text = "%s · roteiro %d · %s
%s · %d mm · %s
%s" % [t.m.data_curta(a.data), int(a.roteiro), Producao.Negativo.LUZ[a.direcao.luz], Producao.Negativo.INTENCAO[a.direcao.intencao], int(a.direcao.lente), Producao.Negativo.PLANOS[a.direcao.plano], a.texto]
		grade.add_child(Ui.cresce(p))
	col.add_child(grade)
	if editavel and c.get("tomadas", []).size() > 1:
		var indices := [-1]
		for i in c.tomadas.size():
			if c.escolhida != i: indices.append(i)
		var op := Ui.opcoes(indices.map(func(i): return "Manter o plano" if i < 0 else "Terminar com " + String.chr(65 + i)), indices.find(int(c.get("reacao", -1))), func(i):
			Producao.Negativo.escolher(c, c.escolhida, indices[i])
			t.m.salvar()
			t.refaz())
		col.add_child(op)
	return col


static func _texto(t: Tela, f: Dictionary, k: int) -> void:
	t.jogo.define_veloc(0)
	var c: Dictionary = f.cenas[k]
	var texto := TextEdit.new()
	texto.custom_minimum_size = Vector2(320, 110)
	texto.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	texto.text = c.texto
	var fala := LineEdit.new()
	fala.text = c.get("fala", "")
	fala.max_length = 150
	var pov := Ui.opcoes(c.quem.map(func(i): return f.papeis[i].nome), int(c.get("pov", 0)), func(_i): pass)
	var salvar := Ui.bot("Substituir no roteiro", func():
		if Roteiro.reescrever_cena(f, k, texto.text, fala.text, pov.selected):
			t.m.salvar()
			t.jogo._fecha_camada()
			t.refaz(), true)
	t.jogo.janela(Ui.coluna([Ui.tit(c.nome, 30), Ui.rot("Ação em cena", 15), texto, Ui.rot("Fala da personagem", 15), fala, Ui.rot("De quem é o ponto de vista?", 15), pov, Ui.linha([salvar, Ui.bot("Cancelar", t.jogo._fecha_camada)])], 10), 604, true)
