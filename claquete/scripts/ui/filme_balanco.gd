class_name FilmeBalanco
extends RefCounted
## O que ficou do filme: notas, dinheiro, países, críticas, plateia e prêmios.

static func geral(t: Tela, f: Dictionary) -> Control:
	var m: Mundo = t.m
	var lu := m.lucro(f)
	var nums := Ui.linha([Pecas.numero(m.dinheiro(f.bilheteria), "bilheteria mundial", Ui.TINTA, 56), Pecas.numero(m.dinheiro(lu), "lucro" if lu >= 0 else "prejuízo", Ui.BOM if lu >= 0 else Ui.RUIM, 56), Pecas.numero(Mundo.gente_txt(f.ingressos), "ingressos", Ui.TINTA, 40)], 40)
	for x in nums.get_children(): x.size_flags_vertical = Control.SIZE_SHRINK_END
	var placar := Tomatometro.placar(m, f)
	var esq := Ui.coluna([placar, nums] if placar else [nums], 16)
	if f.semanas_bil:
		esq.add_child(Tela.secao("Semana a semana", Grafico.colunas(f.semanas_bil, {"alt": 170, "fmt": func(v): return m.dinheiro(v), "rotulos": range(1, f.semanas_bil.size() + 1), "cor": Grafico.SERIE[7]})))
	var comp := {"roteiro": "Roteiro", "direcao": "Direção", "elenco": "Elenco", "fotografia": "Fotografia", "arte": "Arte", "efeitos": "Efeitos", "musica": "Música", "montagem": "Montagem", "cenas": "Cenas"}
	if f.comp:
		esq.add_child(Tela.secao("O que fez a nota", Grafico.radar(comp.keys().map(func(k): return comp[k]), [{"nome": "Nota", "v": comp.keys().map(func(k): return f.comp[k])}], {"alt": 250})))
	var dir := Ui.coluna([], 14)
	dir.add_child(FilmeSet.lata(t, f))
	var seg := []
	for s in f.seg:
		if f.get("plateia", {}).get("grupos", {}).get(s, {}).get("n", -1) == 0: continue
		seg.append([Banco.mercado.segmentos[s].nome, f.seg[s], Ui.cor_nota(f.seg[s]).darkened(0.1)])
	if seg: dir.add_child(Tela.secao("Quem gostou", Grafico.barras(seg, {"max": 100.0, "nome": 104, "num": 30, "fmt": func(v): return str(int(round(v)))})))
	dir.add_child(_conta(m, f))
	if f.get("recortes", []):
		var recortes := Ui.coluna([], 7)
		for r in f.recortes:
			recortes.add_child(Ui.rot("%s · %s" % [m.data_curta(r.s), r.assinatura], 13, Ui.CINZA))
			recortes.add_child(Ui.rot(r.txt, 15, Ui.TINTA, false, true))
		dir.add_child(Tela.secao("Recortes de imprensa", recortes))
	if f.premios or f.indicacoes:
		var pr := Ui.coluna([], 4)
		for p in f.premios: pr.add_child(Pecas.corpo_icone("trofeu", "%s, %s (%d)" % [p[0], Banco.categorias.get(p[1], p[1]), p[2]], Ui.AMARELO, 15))
		var ind: Array = f.indicacoes.filter(func(i): return not f.premios.any(func(p): return p[0] == i[0] and p[1] == i[1]))
		if ind: pr.add_child(Ui.rot("Mais %d indicaç%s." % [ind.size(), "ão" if ind.size() == 1 else "ões"], 14, Ui.CINZA))
		dir.add_child(Tela.secao("Prêmios", pr))
	if f.get("trailer", {}).has("cortes"): dir.add_child(Ui.bot("Rever o trailer", func(): TocaTrailer.abre(t.jogo, f, f.trailer)))
	if f.fase == "catalogo" and not f.get("empresa_anterior", false): dir.add_child(Ui.bot("Virar saga: sequência, prelúdio, spin-off", func(): t.jogo.estado("roteiros").merge({"aba": "franquias", "saga": Franquias.nome(f), "saga_filme": f.id}, true); t.jogo.ir("roteiros")))
	return Ui.linha([Ui.enche(Tela.rola("b1", esq), 1.5), Ui.enche(Tela.rola("b2", dir))], 26)


static func _conta(m: Mundo, f: Dictionary) -> Control:
	var totais := {}
	for semana in f.get("extrato_salas", []):
		for k in ["bruta", "exibidor", "distribuicao", "imposto", "participacoes", "coproducao", "caixa"]:
			totais[k] = totais.get(k, 0.0) + semana[k]
	var linhas := []
	if totais:
		linhas.append(["Bilheteria bruta", totais.bruta])
		for k in [["exibidor", "Exibidores"], ["distribuicao", "Distribuição"], ["imposto", "Impostos simulados"], ["participacoes", "Participações"], ["coproducao", "Coprodução"]]:
			linhas.append([k[1], -totais[k[0]]])
		linhas.append(["Repasse líquido", totais.caixa])
	var gasto := 0.0
	for v in f.marketing.values(): gasto += v
	for tr in f.get("campanha_video", []): gasto += tr.get("verba", 0.0)
	gasto *= 1.0 - float(f.socio.parte)
	linhas.append(["Demais receitas", f.receita - totais.get("caixa", 0.0)])
	linhas.append(["Publicidade", -gasto])
	linhas.append(["Outras despesas da obra", gasto - f.gasto])
	linhas.append(["Resultado realizado", m.lucro(f)])
	var c := Ui.coluna([], 4)
	for linha in linhas:
		if absf(linha[1]) < 0.000001: continue
		var forte: bool = linha[0] in ["Repasse líquido", "Resultado realizado"]
		c.add_child(Ui.linha([Ui.cresce(Ui.rot(linha[0], 15, Ui.TINTA if forte else Ui.CINZA, forte)), Ui.rot(m.dinheiro(linha[1]), 15, Ui.TINTA, true)]))
	return Tela.secao("O que entrou no caixa", c)


static func _amostra(m: Mundo, f: Dictionary, a: Dictionary) -> Control:
	var c := Ui.coluna([], 8)
	c.add_child(Ui.rot("%s votos simulados · desvio de %.1f em 100 · %d%% recomendam e %d%% rejeitam" % [Dados.milhar(a.n), a.desvio, roundi(100 * a.recomenda), roundi(100 * a.rejeita)], 15, Ui.CINZA, false, true))
	c.add_child(Ui.rot("Recomendação a partir de 4 estrelas. Rejeição até 2. A amostra reúne quem foi à sessão.", 14, Ui.CINZA, false, true))
	if a.evolucao.size() > 1:
		c.add_child(Grafico.linha([{"nome": "Nota semanal", "v": a.evolucao.map(func(x): return [x.s, x.nota])}], {"alt": 135, "min": 0, "fmt": func(v): return "%.1f" % v, "fmt_x": func(v): return m.data_curta(int(v)).left(-5)}))
	var lista: Array = a.cenas.filter(func(x): return x.n > 2)
	lista.sort_custom(func(x, y): return x.desvio > y.desvio)
	if lista:
		var papel := Ui.coluna([Pecas.maquina_forte("CENAS QUE DIVIDIRAM A PLATEIA", 15)], 5)
		for x in lista.slice(0, 3):
			papel.add_child(Pecas.maquina("%s · desvio %.1f · %d respostas" % [x.nome, x.desvio, x.n], 14))
		c.add_child(Pecas.folha(papel, 13))
	return c


static func criticas(t: Tela, f: Dictionary) -> Control:
	var m: Mundo = t.m
	if f.resenhas.is_empty(): return Tela.vazio("Ainda sem críticas", "Elas saem no dia da estreia.")
	var g := Ui.coluna([], 10)
	var tom := Tomatometro.placar(m, f)
	if tom: g.add_child(tom)
	var so: String = t.est.get("cr_f", "todas")
	g.add_child(Ui.escolha([["todas", "Todas"], ["boas", "Frescas"], ["mas", "Podres"]], so, func(v): t.muda("cr_f", v)))
	var passa := func(n) -> bool: return so == "todas" or (int(n) >= Tomate.FRESCO) == (so == "boas")
	g.add_child(Ui.rot("Críticos principais", 16, Ui.TINTA, true))
	for r in f.resenhas:
		if not passa.call(r.nota): continue
		var cr: Dictionary = Banco.publico.criticos[r.c]
		var tx := Ui.coluna([Pecas.maquina(r.txt, 16), Ui.linha([Bandeira.no(cr.iso, 12), Pecas.maquina_forte("%s, %s" % [cr.nome, cr.veiculo], 13, Pecas.CINZA_PAPEL)], 6)], 6)
		Ui.cresce(tx)
		g.add_child(Pecas.folha(Ui.linha([Tomatometro.icone("fresco" if int(r.nota) >= Tomate.FRESCO else "podre", 40), Ui.larg(Ui.tit(str(r.nota), 44, Pecas.TINTA_PAPEL), 46), tx], 12), 14))
	g.add_child(Ui.rot("Outros veículos", 16, Ui.TINTA, true))
	var mural := Ui.grade(2, [], 10)
	for r in Tomate.trechos(m, f, 16): if passa.call(r.nota): mural.add_child(Ui.cresce(Tomatometro.trecho(r, r.veiculo)))
	g.add_child(mural)
	var dir := Ui.coluna([], 14)
	var fr: Array = f.histograma
	if fr: dir.add_child(Tela.secao("Notas do público", Grafico.colunas(fr.map(func(x): return x * 100.0), {"alt": 150, "limpo": true, "rotulos": ["½", "1", "1½", "2", "2½", "3", "3½", "4", "4½", "5"], "fmt": func(v): return "%d%%" % int(round(v)), "cor": Grafico.SERIE[3]})))
	var vz := Ui.coluna([], 8)
	for z in Tomate.vozes(m, f): vz.add_child(Ui.painel(Ui.coluna([Ui.linha([Pecas.estrelas(z.nota, 13), Ui.espaco(), Ui.corta(Ui.rot(z.conta, 13, Ui.CINZA))], 8), Ui.rot(z.txt, 15, Ui.TINTA, false, true)], 5), 11))
	if vz.get_child_count(): dir.add_child(Tela.secao("Quem viu, disse", vz))
	if f.get("plateia", {}).get("n", 0): dir.add_child(_amostra(m, f, f.plateia))
	elif not fr: dir.add_child(Ui.rot("Sem pesquisa presencial de plateia.", 14, Ui.CINZA))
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
	var topo: float = maxf(0.000001, f.por_pais[isos[0]])
	for i in isos:
		mp.valores[i] = pow(f.por_pais[i] / topo, 0.4)
		mp.dicas[i] = "%s\n%s" % [Banco.pais(i), m.dinheiro(f.por_pais[i])]
	var it := []
	for i in isos.slice(0, 18): it.append([Banco.pais(i), f.por_pais[i], Grafico.SERIE[0]])
	var direita := Ui.coluna([SalasCasa.carreira(t, f)], 14)
	if f.has("no_ar") or f.has("digital"): direita.add_child(Tela.secao("Em casa", SalasCasa.em_casa(t, f)))
	if f.get("extrato_salas", []):
		var grade := Ui.coluna([Pecas.maquina_forte("SESSÕES E OCUPAÇÃO  /  SIMULAÇÃO", 15)], 4)
		for e in f.extrato_salas:
			grade.add_child(Pecas.maquina("%s   %s sessões   %d%%" % [m.data_curta(e.semana), Dados.milhar(e.sessoes), roundi(100 * e.ocupacao)], 14))
		direita.add_child(Pecas.folha(grade, 14))
	direita.add_child(Grafico.barras(it, {"fmt": func(v): return m.dinheiro(v), "num": 92, "nome": 130}))
	var legenda := "%s. %s ficou com %d%% da renda." % ["1 país" if isos.size() == 1 else "%d países" % isos.size(), Banco.pais(isos[0]), int(100 * topo / maxf(0.001, f.bilheteria))]
	return Ui.linha([Ui.enche(Ui.coluna([mp, Ui.rot(legenda, 15, Ui.CINZA, false, true)], 8), 1.6), Ui.enche(Tela.rola("s2", direita))], 24)
