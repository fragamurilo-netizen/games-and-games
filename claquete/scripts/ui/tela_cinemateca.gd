extends Tela
## A cinemateca preserva a visão de quem fez a obra e dá uma segunda vida ao catálogo.
const MOSTRA := preload("res://scripts/sim/mostra.gd")
const CREME := Color("f4d6ab")
const AGUA := Color("92daca")
const LOTE := 9


func topo() -> Control:
	return abas("tipo", [["tudo", "Minha coleção"], ["filme", "Filmes"], ["serie", "Séries"], ["favorito", "Favoritos"]], "tudo")


func _texto(t: String, cor := Ui.CINZA) -> Label:
	return Ui.rot(t, 16, cor, false, true)


func _lista() -> Array:
	var obras := []
	for f in m.lancados():
		obras.append({"id": f.id, "s": f.lancado, "tipo": "filme", "nome": f.titulo, "lucro": m.lucro(f), "nota": f.critica})
	for s in m.series.values():
		if s.get("estreou", -1) < 0 or not s.temporadas or not s.temporadas[0].aud: continue
		obras.append({"id": s.id, "s": s.estreou, "tipo": "serie", "nome": s.titulo, "lucro": s.receita - s.gasto, "nota": s.temporadas[0].critica})
	var tipo: String = est.get("tipo", "tudo")
	var busca: String = est.get("busca", "").to_lower()
	obras = obras.filter(func(o):
		return (busca.is_empty() or busca in o.nome.to_lower()) and (tipo == "tudo" or tipo == o.tipo or (tipo == "favorito" and _item(o).get("favorito", false))))
	match est.get("ordem", 0):
		1: obras.sort_custom(func(a, b): return a.nome.naturalnocasecmp_to(b.nome) < 0)
		2: obras.sort_custom(func(a, b): return a.nota > b.nota)
		3: obras.sort_custom(func(a, b): return a.lucro > b.lucro)
		_: obras.sort_custom(func(a, b): return a.s > b.s)
	return obras


func _item(o: Dictionary) -> Dictionary:
	return m.series[o.id] if o.tipo == "serie" else m.filmes[o.id]


func _buscar(t: String) -> void:
	est.busca = t.strip_edges()
	est.pagina = 0
	refaz()


func monta() -> Control:
	var obras := _lista()
	var pagina := clampi(est.get("pagina", 0), 0, maxi(0, (obras.size() - 1) / LOTE))
	var grupo := obras.slice(pagina * LOTE, (pagina + 1) * LOTE)
	var campo := LineEdit.new()
	campo.placeholder_text = "Buscar pelo título"
	campo.text = est.get("busca", "")
	campo.text_submitted.connect(_buscar)
	var lista := Ui.coluna([Ui.linha([Ui.cresce(campo), Ui.bot("Buscar", func(): _buscar(campo.text)), Ui.bot("Limpar", _buscar.bind(""))]),
		Ui.opcoes(["Últimas estreias", "Título", "Crítica · 1ª temporada na TV", "Resultado nominal em US$"], est.get("ordem", 0),
		func(v): est.pagina = 0; muda("ordem", v))], 8)
	var itens := Ui.coluna([], 7)
	var ativo: Dictionary = grupo[0] if grupo else {}
	for o in grupo:
		if o.id == est.get("obra", ""): ativo = o
	for o in grupo:
		var leg := "%d    /    %s" % [m.ano0 + int(o.s) / 52, "Série" if o.tipo == "serie" else "Filme"]
		if _item(o).get("favorito", false): leg += "    /    Favorito"
		var rotulo := Ui.coluna([Ui.rot(leg, 13, AGUA, true), Ui.corta(Ui.tit(o.nome, 24))], 3)
		var quadro := Ui.linha([Poster.novo(m, o.id, 46), Ui.cresce(rotulo), Ui.selo(o.nota, 33)])
		itens.add_child(Ui.clicavel(quadro, muda.bind("obra", o.id), o.id == ativo.id, 9, Ui.PAINEL))
	lista.add_child(rola("titulos", itens))
	var pag := Ui.linha([Ui.rot("1 obra" if obras.size() == 1 else "%d obras" % obras.size(), 15, Ui.CINZA), Ui.espaco()])
	if pagina: pag.add_child(Ui.bot("‹ Anterior", muda.bind("pagina", pagina - 1)))
	if obras.size() > (pagina + 1) * LOTE: pag.add_child(Ui.bot("Próxima ›", muda.bind("pagina", pagina + 1)))
	lista.add_child(pag)
	if not ativo:
		return dividir(lista, vazio("Uma lata para cada estreia", "Aqui ficam seus filmes lançados e as séries que já entraram no ar. Confira os filtros ou abra um projeto.", Ui.bot("Ver produções", jogo.ir.bind("filmes"), true)), 354)
	return mestre("obra", lista, rola("ficha_" + ativo.id, _ficha(ativo)), 354, 24)


func _ficha(o: Dictionary) -> Control:
	var f := _item(o)
	var tv: bool = o.tipo == "serie"
	var creditos := Series.funcoes(f) if tv else Fundador.funcoes(f)
	var favoritos: bool = f.get("favorito", false)
	var bot := Ui.bot("Remover dos favoritos" if favoritos else "Guardar nos favoritos", func(): f.favorito = not favoritos; refaz())
	var cab := Ui.coluna([Ui.rot("ACERVO PESSOAL     /     " + m.data_curta(o.s).to_upper(), 14, AGUA, true),
		Ui.corta(Ui.tit(o.nome, 44, CREME)), _texto(Banco.genero(f.genero) + "   ·   " + Banco.lingua(f.lingua), Ui.TINTA)], 9)
	if creditos: cab.add_child(_texto("Meus créditos   /   " + "   ·   ".join(creditos), AGUA))
	var dados := Ui.fluxo([Ui.dado("Crítica da estreia" if tv else "Crítica", "%d/100" % o.nota), Ui.dado("Resultado", m.dinheiro(o.lucro), Ui.BOM if o.lucro >= 0 else Ui.RUIM)], 24)
	if tv:
		dados.add_child(Ui.dado("Temporadas", str(f.temporadas.size())))
	else:
		dados.add_child(Ui.dado("Público", "%d/100" % f.publico_nota))
		dados.add_child(Ui.dado("Prêmios", str(f.premios.size())))
	cab.add_child(dados)
	if not tv:
		cab.add_child(FilmeSet.lata(self, f))
		if f.get("restauro", {}).get("entregue", false):
			cab.add_child(Ui.bot("Assistir à restauração", func(): TocaTrailer.abre(jogo, f, f.restauro.sessao)))
	cab.add_child(Ui.fluxo([Ui.bot("Ver episódios" if tv else "Abrir balanço", func():
		jogo.estado("filmes").aba = "resultado"
		jogo.abrir_obra(o.id), tv), bot]))
	var col := Ui.coluna([Ui.painel(Ui.linha([Poster.novo(m, o.id, 203), Ui.cresce(cab)], 23), 20, Ui.sup("14282d"))], 14)
	if tv:
		for t in f.temporadas:
			if not t.aud: continue
			col.add_child(_texto("Temporada %d   /   %d episódios exibidos     ·     audiência inicial de %s     ·     última de %s" % [f.temporadas.find(t) + 1, t.aud.size(), Mundo.gente_txt(t.aud[0]), Mundo.gente_txt(t.aud[-1])], CREME))
	else:
		if f.fase == "catalogo" and not f.get("empresa_anterior", false): col.add_child(_mostra(f))
		for a in f.get("mostras", []):
			var info := "Reserva confirmada   ·   " + m.dinheiro(a.casa)
			if a.has("pessoas"): info = "%d / %d lugares   ·   %d novos fãs   ·   saldo de %s" % [a.pessoas, a.lugares, a.fas, m.dinheiro(a.saldo)]
			col.add_child(_texto("%s   /   %s    ·    %s    ·    %s" % [m.data_curta(a.data), Banco.pais(a.iso), MOSTRA.PROGRAMAS[a.programa], info], CREME))
	if f.get("papeis", []):
		var elenco := Ui.fluxo([], 10)
		for p in f.papeis:
			if not p.ator or not m.pessoa(p.ator): continue
			var ator := Ui.coluna([Ui.corta(Ui.rot(m.pessoa(p.ator).nome, 16, Ui.TINTA, true)), Ui.corta(Ui.rot(p.nome, 14, AGUA))], 4)
			ator.custom_minimum_size.x = 166
			elenco.add_child(Ui.clicavel(Ui.linha([Retrato.novo(m, p.ator, 55, 69), ator]), jogo.abrir_pessoa.bind(p.ator), false, 8, Ui.PAINEL))
		col.add_child(secao("Por onde anda o elenco?", elenco))
	var nota := TextEdit.new()
	nota.placeholder_text = "O que você quer lembrar desta produção?"
	nota.text = f.get("memoria_pessoal", "")
	nota.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	nota.custom_minimum_size.y = 93
	nota.text_changed.connect(func(): f.memoria_pessoal = nota.text)
	col.add_child(secao("Notas pessoais", nota))
	return col


func _mostra(f: Dictionary) -> Control:
	var paises := Banco.fatias(m.ano()).keys()
	paises.sort_custom(func(a, b): return Banco.pais(a) < Banco.pais(b))
	var iso: String = est.get("iso", m.estudio.pais)
	if not iso in paises: iso = paises[0]
	var c: int = est.get("circuito", 0)
	var p: int = est.get("programa", 0)
	var a := MOSTRA.plano(m, f, iso, c, p)
	var pais := Ui.opcoes(paises.map(func(id): return Banco.pais(id)), paises.find(iso), func(k): muda("iso", paises[k]))
	pais.fit_to_longest_item = false
	var op := Ui.opcoes(MOSTRA.CIRCUITOS.map(func(x): return x[0]), c, func(k): muda("circuito", k))
	var escolhas := Ui.linha([Ui.cresce(pais), Ui.cresce(op), Ui.cresce(Ui.opcoes(MOSTRA.PROGRAMAS, p, func(k): muda("programa", k)))])
	var col := Ui.coluna([Ui.linha([Ui.tit("Programar uma reprise", 29, CREME), Ui.espaco(), Ui.rot(m.data_curta(a.data), 15, AGUA, true)]), escolhas], 11)
	var por := "Boa memória local" if a.afinidade >= 1.0 else "Pouco histórico local"
	var motivo: String = ["o preço baixo favorece a procura", "a crítica pesa no debate", "a edição especial atrai colecionadores"][p]
	col.add_child(_texto("%s em relação à fatia do país na bilheteria mundial. Nesta sessão, %s." % [por, motivo]))
	col.add_child(Ui.fluxo([Ui.dado("Sessões", str(MOSTRA.CIRCUITOS[c][1])), Ui.dado("Lugares", str(a.lugares)),
		Ui.dado("Previsão de público", "%d a %d" % [a.minimo, a.maximo]), Ui.dado("Cobrir a reserva", "%d ingressos" % a.equilibrio),
		Ui.dado("Custo da casa", m.dinheiro(a.casa))], 24))
	if a.trava: col.add_child(_texto(a.trava, Ui.MEDIO))
	else: col.add_child(Ui.bot("Reservar por " + m.dinheiro(a.casa), _confirmar.bind(a), true))
	return Ui.painel(col, 16)


func _confirmar(a: Dictionary) -> void:
	var texto := "A casa paga %s agora por %d lugares. A renda depende da procura. A reserva para %s vale até a sessão de %s." % [m.dinheiro(a.casa), a.lugares, Banco.pais(a.iso), m.data_curta(a.data)]
	jogo.janela(Ui.coluna([Ui.tit("Confirmar a sessão?", 34, CREME), _texto(texto, Ui.TINTA), Ui.linha([
		Ui.bot("Voltar", jogo._fecha_camada), Ui.espaco(), Ui.bot("Confirmar reserva", func():
			var erro := MOSTRA.reservar(m, a)
			jogo._fecha_camada()
			jogo.atualizar()
			jogo.avisar(erro if erro else "Sessão reservada. Confira o resultado aqui depois da exibição."), true)])], 14), 560, true)
