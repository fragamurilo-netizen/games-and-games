extends RefCounted
## Manual de bolso. Lê a agenda atual sem tomar decisões pelo jogador.
const CREME := Color("f0dabc")
const AGUA := Color("92daca")


static func proximos(m: Mundo, id: String) -> Array:
	var itens := []
	if Fundador.pendentes(m):
		var lista: Array = m.fundador.agencia.ativos.filter(func(x): return x.estado == "oferta")
		lista.sort_custom(func(a, b): return a.prazo < b.prazo)
		itens.append(["Negociar convites", "%d ofertas. A primeira vence em %s. Compare o cachê com a agenda do seu filme." % [lista.size(), m.data_curta(lista[0].prazo)], "fundador", "convites"])
	if m.estudio.caixa < 0 or Fundador.autonomia(m) < 6:
		itens.push_front(["Rever o caixa", "Há %d semanas de fôlego. Confira a dívida, os contratos e os gastos antes de assumir outra despesa." % Fundador.autonomia(m), "escritorio", "contas"])
	if not m.fundador: itens.append(["Criar meu perfil", "Sua empresa continua com o mesmo caixa. Crie o perfil para receber papéis e propostas de produção.", "fundador", "perfil"])
	if not m.diretoria.equipe:
		itens.append(["Comparar candidatos", "Pergunte como cada pessoa reagiria a um corte de 20%. Contratar uma equipe fixa é opcional.", "diretoria", "selecao"])
	var em_curso := m.meus().filter(func(f): return f.fase not in ["catalogo", "cancelado", "cartaz"])
	if em_curso:
		var f: Dictionary = m.filmes[id] if m.filmes.has(id) and m.filmes[id] in em_curso else em_curso[-1]
		match f.fase:
			"desenvolvimento":
				var trava := m.motivo_sem_sinal(f)
				itens.push_front(["Preparar o filme", "%s · %s" % [f.titulo, trava if trava else "Tudo pronto. Dê o sinal verde quando quiser rodar."], "filmes", "geral", f.id])
				if m.fundador and not Fundador.papel(f): itens.append(["Produzir e atuar", "Na mesa do filme, escolha um papel antes de completar o elenco. Acumular funções ocupa a agenda.", "filmes", "geral", f.id])
			"pre", "filmagem":
				itens.push_front(["Visitar o set", "%s · %s. Avance as semanas e confira o monitor para comparar as tomadas." % [f.titulo, Producao.NOME_FASE[f.fase]], "filmes", "set", f.id])
			"pos":
				itens.push_front(["Montar a cópia", "%s · Compare o corte comercial e o do diretor antes que a montagem termine." % f.titulo, "montagem", "", f.id])
			"pronto":
				itens.push_front(["Planejar a estreia", "%s · %s" % [f.titulo, "Estreia marcada para " + m.data_curta(f.data) if f.data >= 0 else "Compare alcance e custo antes de anunciar a data."], "mercado", "estreias", f.id])
		if f.fase in ["pos", "pronto"]: itens.append(["Criar o cartaz", "Compare referências de cinema e televisão. Confira o título em miniatura.", "atelie", "", f.id])
	else:
		if m.diretoria.ideias: itens.append(["Comparar planos", "Leve uma ideia à reunião. Leia o pior cenário e confira quanto do filme continuará com o estúdio.", "diretoria", "reuniao"])
		itens.append(["Escrever uma ideia", "Abra uma página em branco ou desenvolva O Último Rolo. Preparar e revisar uma proposta não avança a semana.", "diretoria", "ideias"])
	if m.ano() >= Series.DESDE: itens.append(["Trabalhar na TV", "Monte um piloto, escolha seu papel e negocie com um canal. A audiência muda a cada capítulo.", "series", "minhas" if m.series else "criar"])
	if m.lancados() or m.series: itens.append(["Abrir a cinemateca", "Reveja filmes, siga o elenco ou organize uma reprise numa praça com os direitos livres.", "cinemateca", ""])
	return itens


static func abrir(j) -> void:
	j.define_veloc(0)
	var itens := proximos(j.m, j.filme_sel)
	var opcoes := Ui.coluna([], 9)
	for a in itens:
		var rotulo := Ui.coluna([Ui.tit(a[0], 25, CREME), Ui.rot(a[1], 15, Ui.TINTA, false, true)], 3)
		opcoes.add_child(Ui.clicavel(Ui.linha([Ui.cresce(rotulo), Icone.no("avante", 17, AGUA)]), _ir.bind(j, a), false, 12, Ui.PAINEL2))
	var barra := Ui.rola(opcoes)
	barra.custom_minimum_size.y = 390
	var coluna := Ui.coluna([Ui.rot("GUIA DA SEMANA    /    " + j.m.data_txt().to_upper(), 14, AGUA, true),
		Ui.tit("O que fazer agora?", 39, CREME), barra, Ui.espaco(1) if Ui.cel else Ui.rot("Espaço   Pausar      1 a 3   Velocidade      4   Até a decisão      F2   Cinemateca      F3   Camarim      Esc   Voltar", 14, Ui.CINZA),
		Ui.linha([Ui.bot("Voltar à partida", j._fecha_camada), Ui.espaco(), Ui.bot("Como jogar: o manual", func(): Manual.abrir(j))], 10)], 11)
	j.janela(coluna, 772, true)


static func _ir(j, a: Array) -> void:
	j._fecha_camada()
	if a.size() > 4: j.filme_sel = a[4]
	if a[3] == "convites":
		j.abrir_convites()
		return
	if a[3]: j.estado(a[2]).aba = a[3]
	j.ir(a[2])
