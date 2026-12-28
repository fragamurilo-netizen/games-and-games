class_name FilmeBalanco
extends RefCounted
## O que ficou do filme: notas, dinheiro, países, críticas, plateia e prêmios.

static func geral(t: Tela, f: Dictionary) -> Control:
	var m: Mundo = t.m
	var lu := m.lucro(f)
	var nums := Ui.linha([Pecas.numero(str(int(f.critica)), "crítica", Ui.cor_nota(f.critica), 76), Pecas.numero(str(int(f.publico_nota)), "público", Ui.cor_nota(f.publico_nota), 76), Pecas.numero(m.dinheiro(f.bilheteria), "bilheteria mundial", Ui.TINTA, 56), Pecas.numero(m.dinheiro(lu), "lucro" if lu >= 0 else "prejuízo", Ui.BOM if lu >= 0 else Ui.RUIM, 56), Pecas.numero(Mundo.gente_txt(f.ingressos), "ingressos", Ui.TINTA, 40)], 40)
	for x in nums.get_children(): x.size_flags_vertical = Control.SIZE_SHRINK_END
	var esq := Ui.coluna([nums], 16)
	if f.semanas_bil:
		esq.add_child(Tela.secao("Semana a semana", Grafico.colunas(f.semanas_bil, {"alt": 170, "fmt": func(v): return m.dinheiro(v), "rotulos": range(1, f.semanas_bil.size() + 1), "cor": Grafico.SERIE[7]})))
	var comp := {"roteiro": "Roteiro", "direcao": "Direção", "elenco": "Elenco", "fotografia": "Fotografia", "arte": "Arte", "efeitos": "Efeitos", "musica": "Música", "montagem": "Montagem", "cenas": "Cenas"}
	if f.comp:
		esq.add_child(Tela.secao("O que fez a nota", Grafico.radar(comp.keys().map(func(k): return comp[k]), [{"nome": "Nota", "v": comp.keys().map(func(k): return f.comp[k])}], {"alt": 250})))
	var dir := Ui.coluna([], 14)
	var seg := []
	for s in f.seg: seg.append([Banco.mercado.segmentos[s].nome, f.seg[s], Ui.cor_nota(f.seg[s]).darkened(0.1)])
	dir.add_child(Tela.secao("Quem gostou", Grafico.barras(seg, {"max": 100.0, "nome": 104, "num": 30, "fmt": func(v): return str(int(round(v)))})))
	var conta := [["Roteiro, verba e cachês", -Producao.custo_total(f) * (1.0 - float(f.socio.parte))], ["Campanha e cópias", -maxf(0.0, f.gasto - Producao.custo_total(f) * (1.0 - float(f.socio.parte)))], ["Parte das salas", f.receita_salas * (1.0 - float(f.socio.fica))], ["Janelas e outros", maxf(0.0, f.receita - f.receita_salas * (1.0 - float(f.socio.fica)))]]
	var cl := Ui.coluna([], 4)
	for x in conta: if absf(x[1]) > 0.0001: cl.add_child(Ui.linha([Ui.cresce(Ui.rot(x[0], 15, Ui.CINZA)), Ui.rot(m.dinheiro(x[1]), 15, Ui.TINTA, true)]))
	dir.add_child(Tela.secao("A conta", cl))
	if f.premios or f.indicacoes:
		var pr := Ui.coluna([], 4)
		for p in f.premios: pr.add_child(Pecas.corpo_icone("trofeu", "%s, %s (%d)" % [p[0], Banco.categorias.get(p[1], p[1]), p[2]], Ui.AMARELO, 15))
		var ind: Array = f.indicacoes.filter(func(i): return not f.premios.any(func(p): return p[0] == i[0] and p[1] == i[1]))
		if ind: pr.add_child(Ui.rot("Mais %d indicaç%s." % [ind.size(), "ão" if ind.size() == 1 else "ões"], 14, Ui.CINZA))
		dir.add_child(Tela.secao("Prêmios", pr))
	if f.get("trailer", {}).has("cortes"): dir.add_child(Ui.bot("Rever o trailer", func(): TocaTrailer.abre(t.jogo, f, f.trailer)))
	if f.fase == "catalogo" and not f.sequencia: dir.add_child(Ui.bot("Pensar numa continuação", func(): t.jogo.estado("roteiros").aba = "franquias"; t.jogo.ir("roteiros")))
	return Ui.linha([Ui.enche(Tela.rola("b1", esq), 1.5), Ui.enche(Tela.rola("b2", dir))], 26)


static func criticas(t: Tela, f: Dictionary) -> Control:
	var m: Mundo = t.m
	if f.resenhas.is_empty(): return Tela.vazio("Ainda sem críticas", "Elas saem no dia da estreia.")
	var g := Ui.coluna([], 10)
	for r in f.resenhas:
		var cr: Dictionary = Banco.publico.criticos[r.c]
		var tx := Ui.coluna([Pecas.maquina(r.txt, 16), Ui.linha([Bandeira.no(cr.iso, 12), Pecas.maquina_forte("%s, %s" % [cr.nome, cr.veiculo], 13, Pecas.CINZA_PAPEL)], 6)], 6)
		Ui.cresce(tx)
		g.add_child(Pecas.folha(Ui.linha([Ui.larg(Ui.tit(str(r.nota), 54, Ui.cor_nota(r.nota).darkened(0.5)), 58), tx], 14), 14))
	var dir := Ui.coluna([], 14)
	var fr: Array = f.histograma
	dir.add_child(Tela.secao("Notas do público", Grafico.colunas(fr.map(func(x): return x * 100.0), {"alt": 150, "limpo": true, "rotulos": ["½", "1", "1½", "2", "2½", "3", "3½", "4", "4½", "5"], "fmt": func(v): return "%d%%" % int(round(v)), "cor": Grafico.SERIE[3]})))
	var pos := m.redes.filter(func(p): return p.filme == f.id)
	if pos:
		var l := Ui.coluna([], 6)
		for p in pos.slice(0, 12): l.add_child(TelaRede.post(m, p))
		dir.add_child(Tela.secao(Critica.era(m.ano()).nome, l))
	return Ui.linha([Ui.enche(Tela.rola("c1", Ui.margem(g, 6, 4, 10, 10)), 1.4), Ui.enche(Tela.rola("c2", dir))], 24)


static func salas(t: Tela, f: Dictionary) -> Control:
	var m: Mundo = t.m
	if f.por_pais.is_empty(): return Tela.vazio("Não passou nas salas", "%s foi direto para %s." % [f.titulo, f.janela if f.janela else "a gaveta"])
	var isos: Array = f.por_pais.keys()
	isos.sort_custom(func(a, b): return f.por_pais[a] > f.por_pais[b])
	var mp := Mapa.novo(360)
	var topo: float = f.por_pais[isos[0]]
	for i in isos:
		mp.valores[i] = pow(f.por_pais[i] / topo, 0.4)
		mp.dicas[i] = "%s\n%s" % [Banco.pais(i), m.dinheiro(f.por_pais[i])]
	var it := []
	for i in isos.slice(0, 18): it.append([Banco.pais(i), f.por_pais[i], Grafico.SERIE[0]])
	return Ui.linha([Ui.enche(Ui.coluna([mp, Ui.rot("%s. %s ficou com %d%% da renda." % ["1 país" if isos.size() == 1 else "%d países" % isos.size(), Banco.pais(isos[0]), int(100 * topo / maxf(0.001, f.bilheteria))], 15, Ui.CINZA)], 8), 1.6), Ui.enche(Tela.rola("s2", Grafico.barras(it, {"fmt": func(v): return m.dinheiro(v), "num": 92, "nome": 130})))], 24)
