extends Tela
## Casa dos roteiros: textos à venda, encomenda de história própria e continuações.

const TONS := ["Sombrio", "Sério", "Equilibrado", "Leve", "Solar"]


func topo() -> Control:
	return abas("aba", [["venda", "À venda (%d)" % m.roteiros.size()], ["encomenda", "Encomendar uma história"], ["franquias", "Continuações"]], "venda")


func monta() -> Control:
	match est.get("aba", "venda"):
		"encomenda": return _encomenda()
		"franquias": return _franquias()
	return _venda()


# ---------------------------------------------------------------- à venda

func _venda() -> Control:
	var rs := m.roteiros.duplicate()
	match est.get("ordem", 0):
		0: rs.sort_custom(func(a, b): return a.leitura.geral > b.leitura.geral)
		1: rs.sort_custom(func(a, b): return a.leitura.comercial > b.leitura.comercial)
		2: rs.sort_custom(func(a, b): return a.preco < b.preco)
		3: rs.sort_custom(func(a, b): return a.criado > b.criado)
	if not rs.any(func(r): return r.id == est.get("sel", "")): est.sel = rs[0].id if rs else ""
	var g := Ui.coluna([], 10)
	for r in rs: g.add_child(_pasta(r))
	var esq := Ui.coluna([Ui.linha([Ui.rot("Ordenar", 14, Ui.CINZA), Ui.escolha([[0, "Leitura"], [1, "Apelo"], [2, "Preço"], [3, "Mais novos"]], est.get("ordem", 0), func(v): muda("ordem", v), 13)], 8), rola("lista", g)], 10)
	var sel := {}
	for r in rs: if r.id == est.sel: sel = r
	var dir: Control = vazio("Mesa vazia", "Os agentes trazem textos novos toda quinzena.") if sel.is_empty() else _aberto(sel)
	return dividir(esq, dir, 420)


func _pasta(r: Dictionary) -> Control:
	var cor := Pecas.cor_genero(r.genero)
	var tarja := ColorRect.new()
	tarja.color = cor
	tarja.custom_minimum_size.x = 8
	var tx := Ui.coluna([Pecas.maquina_forte(r.titulo, 17), Pecas.maquina("%s. %s" % [Pecas.generos(r), m.pessoa(r.autor).nome if r.autor != "" else "sem assinatura"], 13, Pecas.CINZA_PAPEL)], 2)
	Ui.cresce(tx)
	for l in tx.get_children(): Ui.corta(l)
	tx.size_flags_vertical = SIZE_SHRINK_CENTER
	var nota := Ui.tit(str(r.leitura.geral), 36, Ui.cor_nota(r.leitura.geral).darkened(0.5))
	var pr := Pecas.maquina_forte(m.dinheiro(r.preco), 14, Color("8a3b2a") if r.preco > m.estudio.caixa else Pecas.TINTA_PAPEL)
	var l := Ui.linha([tarja, tx, Ui.coluna([Ui.ao_lado(nota), Ui.ao_lado(pr)], -4)], 12)
	var sim: bool = est.sel == r.id
	var p := Ui.clicavel(l, func(): muda("sel", r.id), sim, 10, Color("d9ccac"))
	var s := Ui.caixa(Pecas.PAPEL if sim else Color("d9ccac"), 2, 10, Ui.destaque if sim else Color("a8976f"))
	if sim: s.set_border_width_all(3)
	p.add_theme_stylebox_override("panel", s)
	return p


func _aberto(r: Dictionary) -> Control:
	var falta: float = r.preco - m.estudio.caixa
	var b := Ui.bot("Comprar por " + m.dinheiro(r.preco), func():
		var f := m.comprar_roteiro(r.id)
		if f:
			jogo.avisar("%s é seu. Hora de montar o filme." % f.titulo)
			jogo.abrir_filme(f.id), true)
	b.disabled = falta > 0
	b.tooltip_text = "Faltam %s no caixa" % m.dinheiro(falta) if falta > 0 else ""
	var folha := Pecas.folha(FolhaRoteiro.monta(m, r), 30)
	return Ui.linha([Ui.enche(rola("texto", Ui.margem(folha, 6, 4, 10, 12))), _mercado(r, b)], 16)


## O que o texto promete na ponta do lápis: público, custo e procura.
func _mercado(r: Dictionary, b: Control) -> Control:
	var c := Ui.coluna([b], 12)
	c.custom_minimum_size.x = 268
	var rasc := {"genero": r.genero, "genero2": r.genero2, "epoca": r.epoca, "formato": Producao.formato_padrao(m), "tecnica": "live", "locais": []}
	c.add_child(Pecas.numero(m.dinheiro(Producao.orc_ideal(m, rasc)), "verba que conta bem esta história", Ui.TINTA, 34))
	var d: float = m.demanda[r.genero]
	c.add_child(Ui.coluna([Ui.rot("Procura por %s" % Banco.genero(r.genero).to_lower(), 13, Ui.CINZA), Ui.barra(d / 1.7 * 100.0, Ui.BOM if d > 1.05 else (Ui.MEDIO if d > 0.8 else Ui.RUIM), 10), Ui.rot("Em alta" if d > 1.1 else ("Normal" if d > 0.85 else "Em baixa"), 15, Ui.TINTA, true)], 3))
	c.add_child(Ui.rot("Quem costuma ir", 13, Ui.CINZA))
	var segs: Array = Banco.mercado.segmentos.keys()
	segs.sort_custom(func(x, y): return Banco.generos[r.genero].seg[x] > Banco.generos[r.genero].seg[y])
	var it := []
	for s in segs.slice(0, 4): it.append([Banco.mercado.segmentos[s].nome, float(Banco.generos[r.genero].seg[s]) * 100.0, Pecas.cor_genero(r.genero)])
	c.add_child(Grafico.barras(it, {"max": 100.0, "nome": 92, "num": 30}))
	var af := []
	for t in r.temas:
		var v := Roteiro.afinidade(t, r.genero)
		if v != 0: af.append(["%s combina com %s" if v > 0 else "%s briga com %s", Banco.roteiros.temas[t].nome, Banco.genero(r.genero).to_lower(), v])
	for x in af: c.add_child(Ui.rot(x[0] % [x[1], x[2]], 14, Ui.BOM if x[3] > 0 else Ui.RUIM, false, true))
	if r.autor != "":
		c.add_child(Ui.separador())
		c.add_child(Pecas.pessoa(m, r.autor, jogo, "assina o texto"))
	return rola("mercado", c) if c.get_child_count() > 14 else c


# ---------------------------------------------------------------- encomenda

func _encomenda() -> Control:
	var o: Dictionary = est.get_or_add("o", {"genero": "drama", "genero2": "", "temas": ["familia"], "epoca": "atual", "loc": _loc_padrao(), "tom": 45.0, "publico": "12", "lingua": Banco.paises[m.estudio.pais].lingua, "titulo": "", "autor": "", "sexo": "F"})
	var troca := func(k: String, v: Variant):
		o[k] = v
		refaz()
	var gens := Ui.fluxo([], 5)
	for g in Banco.GEN: gens.add_child(_ficha(Banco.genero(g), o.genero == g, func(): o.genero2 = "" if o.genero2 == g else o.genero2; troca.call("genero", g), Pecas.cor_genero(g)))
	var gens2 := Ui.fluxo([_ficha("Nenhum", o.genero2 == "", troca.bind("genero2", ""))], 5)
	for g in Banco.GEN: if g != o.genero: gens2.add_child(_ficha(Banco.genero(g), o.genero2 == g, troca.bind("genero2", g), Pecas.cor_genero(g)))
	var temas := Ui.fluxo([], 5)
	for t in Banco.roteiros.temas:
		var af := Roteiro.afinidade(t, o.genero)
		var x := _ficha(Banco.roteiros.temas[t].nome, t in o.temas, func():
			if t in o.temas: o.temas.erase(t)
			else:
				o.temas.append(t)
				if o.temas.size() > 2: o.temas.pop_front()
			refaz(), Ui.destaque, Ui.BOM if af > 0 else (Ui.RUIM if af < 0 else Color.TRANSPARENT))
		temas.add_child(x)
	var eps := Ui.fluxo([], 5)
	for e in Banco.roteiros.epocas:
		var d: Dictionary = Banco.roteiros.epocas[e]
		if int(d.ano) != 0 and int(d.ano) > m.ano() - 8 or (e == "espaco" and m.ano() < 1902): continue
		eps.add_child(_ficha(d.nome, o.epoca == e, troca.bind("epoca", e), Ui.destaque, Ui.BOM if o.genero in d.bom else Color.TRANSPARENT))
	var locs := Ui.fluxo([], 5)
	for l in Banco.locacoes:
		if l.iso == m.estudio.pais or o.genero in l.bom or l.id == o.loc: locs.add_child(_ficha(l.nome, o.loc == l.id, troca.bind("loc", l.id), Ui.destaque, Ui.BOM if o.genero in l.bom else Color.TRANSPARENT))
	var rasc := {"id": "pedido", "genero": o.genero, "genero2": o.genero2, "loc": o.loc, "epoca": o.epoca, "pais": m.estudio.pais}
	var tit := Ui.cresce(Caderno.campo(o.titulo, func(): return Nomes.titulo(Caderno._sorte(), rasc, m.ano()), func(t): o.titulo = t, "Em branco, quem escreve batiza", 44,
		Ui.bot("Caderno", func(): Caderno.titulos(jogo, rasc, o.titulo, func(t): o.titulo = t; refaz()))))
	var f := Ui.coluna([
		secao("Gênero", gens), secao("Com um pé em", gens2), secao("Temas (até dois)", temas), secao("Quando se passa", eps), secao("Onde se passa", locs),
		Pecas.ajuste("Tom", o.tom, 5, 95, 1, func(v): return TONS[clampi(int(v / 20.0), 0, 4)], func(v): o.tom = v),
		Ui.linha([Ui.larg(Ui.rot("Classificação", 15, Ui.CINZA), 150), Ui.escolha(Banco.roteiros.publicos.keys().map(func(k): return [k, Banco.roteiros.publicos[k].nome]), o.publico, troca.bind("publico"), 14)]),
		Ui.linha([Ui.larg(Ui.rot("Protagonista", 15, Ui.CINZA), 150), Ui.escolha([["F", "Mulher"], ["M", "Homem"]], o.sexo, troca.bind("sexo"), 14)]),
		Ui.linha([Ui.larg(Ui.rot("Título", 15, Ui.CINZA), 150), tit])], 14)
	return Ui.linha([Ui.enche(rola("forma", f), 1.0), _pedido(o)], 20)


func _loc_padrao() -> String:
	for l in Banco.locacoes: if l.iso == m.estudio.pais: return l.id
	return Banco.locacoes[0].id


func _ficha(t: String, sim: bool, acao: Callable, cor := Color("d2714a"), ponto := Color.TRANSPARENT) -> Button:
	var b := Ui.bot(t, acao)
	b.add_theme_font_size_override("font_size", 14)
	for e in ["normal", "hover", "pressed"]:
		var s := Ui.caixa(cor.darkened(0.25) if sim else Color("222937"), 14, 5, cor.lightened(0.2) if sim else (Color(ponto, 0.7) if ponto.a > 0 else Color("3a4457")))
		if e == "hover" and not sim: s.bg_color = Color("323c50")
		s.content_margin_left = 12; s.content_margin_right = 12
		b.add_theme_stylebox_override(e, s)
	return b


func _pedido(o: Dictionary) -> Control:
	var autores: Array = est.get("autores", [])
	if autores.is_empty():
		autores = Elenco.procurar(m, {"cargo": "roteiro", "lingua": o.lingua, "ordem": "fama", "quantos": 60})
		var casa: Array = autores.filter(func(x): return m.pessoa(x).pais == m.estudio.pais)
		autores = casa + autores.filter(func(x): return x not in casa)
		est.autores = autores
	var custo := m.custo_encomenda(o.autor)
	var c := Ui.coluna([Pecas.maquina_forte("PEDIDO DE ROTEIRO", 20)], 8)
	var loc: String = Banco.locacao(o.loc).nome
	c.add_child(Pecas.maquina("Um filme de %s%s sobre %s. Cenário: %s%s." % [Banco.genero(o.genero).to_lower(), " com " + Banco.genero(o.genero2).to_lower() if o.genero2 else "", " e ".join(o.temas.map(func(t): return String(Banco.roteiros.temas[t].nome).to_lower())) if o.temas else "o que vier", loc, (", " + Roteiro.quando(o)) if Roteiro.quando(o) else ""], 16))
	var af := 0
	for t in o.temas: af += Roteiro.afinidade(t, o.genero)
	c.add_child(Pecas.maquina("Tema e gênero se ajudam." if af > 0 else ("Tema e gênero vão brigar o tempo todo." if af < 0 else "Combinação neutra."), 14, Color("3f6d3a") if af > 0 else (Color("9a3322") if af < 0 else Pecas.CINZA_PAPEL)))
	var b := Ui.bot("Encomendar por " + m.dinheiro(custo), func():
		var ped := o.duplicate(true)
		ped.titulo = String(o.titulo).strip_edges()
		var f := m.encomendar(ped)
		if f:
			est.erase("o")
			jogo.avisar("O texto chega em %d semanas." % (f.reescrita_ate - m.semana))
			jogo.abrir_filme(f.id), true)
	b.disabled = custo > m.estudio.caixa
	var lista := Ui.coluna([], 2)
	var linha0 := Ui.clicavel(Ui.linha([Ui.cresce(Ui.rot("Sala de roteiristas da casa", 15, Ui.TINTA, true)), Ui.rot(m.dinheiro(m.custo_encomenda("")), 14, Ui.CINZA)]), func(): o.autor = ""; refaz(), o.autor == "")
	lista.add_child(linha0)
	for id in autores.slice(0, 40):
		var tv := Elenco.talento_visto(m, id)
		lista.add_child(Pecas.pessoa(m, id, jogo, "Talento %d%s, forte em %s" % [int(tv.v), " ± %d" % tv.margem if tv.margem > 2 else "", (Banco.genero(m.pessoa(id).fortes[0]).to_lower() if m.pessoa(id).fortes else "formação geral")], Ui.rot(m.dinheiro(m.custo_encomenda(id)), 14, Ui.CINZA), 36.0, o.autor == id, func(): o.autor = id; refaz()))
	var busca := LineEdit.new()
	busca.placeholder_text = "Procurar roteirista"
	busca.text_submitted.connect(func(t): est.autores = Elenco.procurar(m, {"cargo": "roteiro", "texto": t, "quantos": 40}) if t.strip_edges() else []; refaz())
	var x := Ui.coluna([Pecas.folha(c, 20), b, Ui.tit("Quem escreve", 24, Ui.destaque.lightened(0.3)), busca, rola("autores", lista)], 12)
	x.custom_minimum_size.x = 440
	return x


# ---------------------------------------------------------------- continuações

func _franquias() -> Control:
	var fs := m.lancados().filter(func(f): return not f.get("empresa_anterior", false) and not f.sequencia and f.fase == "catalogo")
	if fs.is_empty(): return vazio("Nada para continuar ainda", "Quando um filme seu sair de cartaz, a continuação pode ser encomendada aqui.")
	fs.sort_custom(func(a, b): return a.bilheteria > b.bilheteria)
	var g := Ui.fluxo([], 16)
	for f in fs:
		var forca: float = (f.publico_nota + clampf(f.bilheteria / maxf(0.01, f.gasto) * 20.0, 0, 100)) / 2.0
		var b := Ui.bot("Escrever a parte %d por %s" % [int(f.parte) + 1, m.dinheiro(1.2 * m.indice())], func():
			var n := m.continuar_franquia(f)
			if n: jogo.abrir_filme(n.id))
		b.disabled = 1.2 * m.indice() > m.estudio.caixa
		var c := Ui.coluna([Ui.corta(Ui.tit(f.titulo, 28)), Ui.rot("%s nas salas" % m.dinheiro(f.bilheteria), 15, Ui.CINZA), Ui.medidor("Público", f.publico_nota, 80), Ui.medidor("Vontade", forca, 80), Ui.rot("A continuação já nasce conhecida, com menos surpresa." if forca > 50 else "Pouca gente pediu mais uma parte.", 14, Ui.CINZA, false, true), b], 6)
		c.custom_minimum_size.x = 290
		g.add_child(Ui.painel(Ui.linha([Poster.novo(m, f, 132), c], 16), 14))
	return rola("fr", g)
