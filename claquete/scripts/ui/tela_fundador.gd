extends Tela
## A pasta acompanha o fundador. Ações com movimento de dinheiro só ocorrem após uma escolha explícita.

const Convites := preload("res://scripts/sim/convites.gd")
const Palcos := preload("res://scripts/sim/palcos.gd")
const AGUA := EditorFundador.AGUA
const MARFIM := EditorFundador.MARFIM
const ABAS := [["perfil", "Perfil"], ["agenda", "Meus filmes"], ["convites", "Convites"], ["patrimonio", "Patrimônio"], ["sociedade", "Sócios"],
	["rede", "Sedes"], ["palcos", "Palcos"], ["legado", "Legado"]]
var opcoes_rede: VBoxContainer


func topo() -> Control:
	if not m.fundador: return null
	return abas("aba", ABAS, "perfil")


func monta() -> Control:
	if not m.fundador: return _migrar()
	match est.get("aba", "perfil"):
		"agenda": return _agenda()
		"convites": return _convites()
		"patrimonio": return _contas()
		"sociedade": return _socios()
		"rede": return _rede()
		"palcos": return _palcos()
		"legado": return _legado()
	return _perfil()


func _ir(k: String) -> void:
	est.aba = k
	jogo.atualizar()


func _responder(erro: String, feito := "Alteração registrada.") -> void:
	if erro:
		jogo.avisar(erro)
		return
	jogo.atualizar()
	jogo.avisar(feito)


func _texto(txt: String, cor := Ui.CINZA) -> Label:
	return Ui.rot(txt, 16, cor, false, true)


func _valor(t: String, v: float, cor := Ui.TINTA) -> Control:
	return Ui.linha([_texto(t), Ui.rot(m.dinheiro(v), 17, cor, true)])


func _migrar() -> Control:
	if not est.has("rascunho"): est.rascunho = Fundador.opcoes(m.estudio.pais, m.ano())
	var c := EditorFundador.novo(est.rascunho, m.ano(), est.get_or_add("editor", {}))
	var registrar := Ui.bot("Registrar minha carreira", func():
		if not est.rascunho.civil.strip_edges():
			jogo.avisar("Preencha o nome civil.")
			return
		Fundador.comecar(m, est.rascunho, true)
		est.erase("rascunho")
		_ir("perfil"), true)
	return Ui.coluna([Ui.enche(c), Ui.separador(), Ui.linha([_texto("Seu estúdio, caixa, equipe e histórico continuam iguais. O registro é gratuito e não altera a partida até você confirmar.", AGUA), registrar])], 13)


## A prova acontece num rascunho. Só o Usar este visual muda a carreira.
func _visual() -> void:
	var rasc: Dictionary = m.fundador.duplicate(true)
	rasc.idade = m.ano() - int(rasc.nasc)
	var ed := EditorFundador.novo(rasc, m.ano(), {"so_visual": true, "tipo": 0})
	ed.custom_minimum_size = Vector2(1280, 620)
	jogo.janela(Ui.coluna([Ui.tit("Mudar meu visual", 38), ed, Ui.linha([Ui.rot("Mudar é de graça e vale a partir da próxima foto.", 15, Ui.CINZA), Ui.espaco(), Ui.bot("Deixar como está", jogo._fecha_camada),
		Ui.bot("Usar este visual", func():
			Fundador.mudar_visual(m, Visual.de(rasc))
			jogo._fecha_camada()
			jogo.atualizar()
			jogo.avisar("Visual novo. As próximas fotos já saem assim."), true)], 10)], 12), 1340, true)


func _perfil() -> Control:
	var d := m.fundador
	var foto := EditorFundador.estudo(d, Figurino.idade(m.pessoa(Fundador.ID), m.ano()))
	var esquerda := Ui.coluna([Ui.enche(foto), Ui.corta(Ui.tit(d.nome, 40, MARFIM)),
		_texto("%s   ·   %d anos   ·   %s" % [d.civil, m.ano() - d.nasc, d.pronomes], Ui.TINTA),
		Ui.linha([Ui.cresce(Ui.bot("Produzir e atuar", dupla.bind(jogo), true)), Ui.bot_ic("varinha", _visual, "Cabelo, roupa, acessórios, marcas e a foto que aparece no jogo", 18, "Mudar meu visual")], 8),
		Ui.fluxo([Ui.bot("Convites · %d" % Fundador.pendentes(m), _ir.bind("convites")), Ui.bot("Meus filmes", _ir.bind("agenda")), Ui.bot("Diretoria", jogo.ir.bind("diretoria")), Ui.bot("Minha ficha", jogo.abrir_pessoa.bind(Fundador.ID))])], 11)
	var direita := Ui.coluna([Ui.rot("MINHA HISTÓRIA   /   " + m.data_curta(d.desde).to_upper(), 14, AGUA, true),
		Ui.corta(Ui.tit(m.estudio.nome, 37)), _texto(m.estudio.editorial, MARFIM), Ui.separador(),
		_texto("Nacionalidade · %s      Residência · %s      Sede · %s" % [Banco.pais(d.nacionalidade), Sedes.nome(d.moradia), Sedes.nome(m.estudio.cidade)], Ui.TINTA),
		_texto("%s · %s · %s" % [d.profissao, d.formacao, ", ".join(d.linguas.map(func(l): return Banco.lingua(l)))]),
		_texto(d.ambicao, AGUA)], 12)
	if d.historia: direita.add_child(_texto(d.historia, Ui.TINTA))
	direita.add_child(Ui.linha([Ui.dado("Patrimônio líquido em caixa", m.dinheiro(d.patrimonio)), Ui.dado("Participação", _pct(d.participacao)),
		Ui.dado("Reputação pessoal", "%d de 100" % d.reputacao), Ui.dado("Obras", str(d.filmografia.size()))], 24))
	direita.add_child(Ui.separador())
	direita.add_child(Ui.rot("CARREIRA ARTÍSTICA", 14, AGUA, true))
	direita.add_child(Ui.fluxo([Ui.dado("Atuação", "%d de 99" % Elenco.atrib_visto(m, Fundador.ID, "atuacao")),
		Ui.dado("Fama", "%d de 100" % m.fama(Fundador.ID)), Ui.dado("Cachê de protagonista", m.dinheiro(Elenco.preco(m, Fundador.ID))),
		Ui.dado("Cachês recebidos", m.dinheiro(d.get("caches", 0.0)))], 19))
	direita.add_child(_texto("Atuar desenvolve sua técnica. A recepção de cada filme e os prêmios mudam sua fama e o valor dos próximos contratos."))
	if d.get("jeito", []): direita.add_child(_texto("Meu jeito · " + ", ".join(d.jeito.map(func(j): return Fundador.JEITOS[j][0])), AGUA))
	var habilidades := Ui.grade(2, [], 18)
	for k in Fundador.COMPETENCIAS:
		var linha := Ui.coluna([_texto("%s   %d/5" % [Fundador.COMPETENCIAS[k], d.experiencia[k]], Ui.TINTA),
			Ui.barra(20 * d.experiencia[k], AGUA), Ui.rot(EditorFundador.DICAS[k], 14, Ui.CINZA, false, true)], 4)
		habilidades.add_child(Ui.cresce(linha))
	direita.add_child(habilidades)
	direita.add_child(Ui.rot("MINHA REDE   /   " + d.contato.to_upper(), 14, AGUA, true))
	for grupo in [["Mentoria", d.mentores], ["Amizades", d.amizades.keys().map(func(id): return m.pessoa(id).get("nome", id))],
		["Rivalidades", d.rivais.keys().map(func(id): return m.pessoa(id).get("nome", id))]]:
		direita.add_child(_texto("%s · %s" % [grupo[0], ", ".join(grupo[1]) if grupo[1] else "Ninguém por enquanto"]))
	return Ui.linha([Ui.enche(Ui.painel(esquerda, 17), 0.91), Ui.enche(rola("perfil", direita), 1.2)], 23)


## O atalho é o mesmo na carreira e na mesa do filme. Até confirmar, as opções só mudam a prévia.
static func dupla(j, filme := {}, cargo := "", taxa := -1) -> void:
	var mundo: Mundo = j.m
	var ativos := mundo.meus("desenvolvimento")
	if not ativos:
		j.janela(Ui.coluna([Ui.tit("Produzir e atuar", 40, MARFIM),
			Ui.rot("Escolha um roteiro ou aprove uma ideia. Antes do sinal verde, você pode assumir a produção e um papel no mesmo filme.", 17, Ui.TINTA, false, true),
			Ui.linha([Ui.bot("Voltar", j._fecha_camada), Ui.espaco(), Ui.bot("Abrir caderno", func(): j._fecha_camada(); j.estado("diretoria").aba = "ideias"; j.ir("diretoria")),
				Ui.bot("Escolher roteiro", func(): j._fecha_camada(); j.ir("roteiros"), true)])], 16), 628, true)
		return
	var obra: Dictionary = filme if filme else ativos[-1]
	var antes := Fundador.papel(obra)
	if cargo.is_empty():
		cargo = antes
		if not cargo:
			for i in obra.papeis.size():
				if not obra.papeis[i].ator:
					cargo = "p%d" % i
					break
		if not cargo: cargo = "p0"
	if taxa < 0: taxa = obra.get("cache_percentual", 0) if antes else 0
	var k := cargo.substr(1).to_int()
	var papel: Dictionary = obra.papeis[k]
	var atual: String = papel.ator
	var rescindir := atual != "" and atual != Fundador.ID
	var mercado := Fundador.cache_atuacao(mundo, obra, cargo)
	var lista := []
	for p in obra.papeis:
		var onde: String = "livre" if not p.ator else ("você" if p.ator == Fundador.ID else mundo.pessoa(p.ator).nome)
		lista.append("%s   ·   %s   /   %s" % [p.nome, Roteiro.TIPOS_PAPEL[p.tipo], onde])
	var escolher := Ui.opcoes(lista, k, func(i): dupla(j, obra, "p%d" % i, taxa))
	escolher.fit_to_longest_item = false
	escolher.clip_text = true
	var titulo := Ui.opcoes(ativos.map(func(x): return x.titulo), ativos.find(obra), func(i): dupla(j, ativos[i]))
	titulo.fit_to_longest_item = false
	titulo.clip_text = true
	var nivel := Elenco.atrib_visto(mundo, Fundador.ID, "atuacao")
	var encaixe := Elenco.encaixe(mundo, Fundador.ID, obra, cargo)
	var ficha := Ui.coluna([Ui.corta(Ui.tit(mundo.fundador.nome, 32, MARFIM)),
		Ui.rot("Produção   +   Atuação como %s" % papel.nome, 17, AGUA, true, true),
		Ui.linha([Ui.dado("Atuação", "%d/99" % nivel), Ui.dado("Fama", "%d/100" % mundo.fama(Fundador.ID)),
			Ui.dado("Encaixe", "%d/99" % encaixe), Ui.dado("Cachê de mercado", mundo.dinheiro(mercado))], 24)], 5)
	var caixa := Ui.coluna([Ui.rot("CINEMA     /     MEUS CRÉDITOS", 14, AGUA, true), Ui.tit("Produzir e atuar", 42, MARFIM),
		Ui.linha([EditorFundador.item("Filme", titulo), EditorFundador.item("Meu papel", escolher)], 12),
		Ui.painel(Ui.linha([Retrato.novo(mundo, Fundador.ID, 94, 112, {}), Ui.cresce(ficha)], 18), 14, Ui.sup("16262e")),
		Ui.rot("Cachê de atuação", 15, Ui.CINZA, true),
		Ui.escolha([[0, "Sem cachê"], [50, "Metade   ·   " + mundo.dinheiro(mercado / 2)], [100, "Integral   ·   " + mundo.dinheiro(mercado)]], taxa, func(pct): dupla(j, obra, cargo, pct)),
		Ui.rot("O cachê entra no orçamento do filme. Você recebe ao terminar a filmagem, além do pró-labore pela gestão do estúdio.", 15, Ui.CINZA, false, true)], 11)
	var veto := ""
	if obra.equipe.direcao.id == Fundador.ID: veto = "Você dirige este filme. Saia da direção para produzir e atuar ou delegue a produção para dirigir e atuar."
	elif mundo.fundador.gestao != "direta": veto = "A gestão está delegada. Você pode atuar sem produzir em Meus filmes."
	else: veto = Censura.aceita(mundo, obra, Fundador.ID, cargo)
	if veto: caixa.add_child(Ui.rot(veto, 16, Ui.VINHO2, false, true))
	elif rescindir:
		var custo: float = papel.cache * 0.1 * (1.0 - obra.socio.parte)
		caixa.add_child(Ui.rot("A troca encerra o contrato de %s. O estúdio paga %s agora e a relação piora." % [mundo.pessoa(atual).nome, mundo.dinheiro(custo)], 16, Ui.VINHO2, false, true))
	elif antes and antes != cargo: caixa.add_child(Ui.rot("Você deixará o papel de " + Producao.nome_cargo(obra, antes) + ".", 15, AGUA, false, true))
	var fechar := func():
		var erro := Fundador.produzir_e_atuar(mundo, obra, cargo, taxa, rescindir)
		if erro:
			j.avisar(erro)
			return
		j.filme_sel = obra.id
		mundo.salvar()
		j._fecha_camada()
		j.atualizar()
		j.avisar("Produção e atuação confirmadas em %s." % obra.titulo)
	var comandos := Ui.linha([Ui.bot("Voltar", j._fecha_camada),
		Ui.bot("Meus filmes", func(): j._fecha_camada(); j.estado("fundador").aba = "agenda"; j.ir("fundador")), Ui.espaco()])
	if not veto: comandos.add_child(Ui.bot("Rescindir e assumir" if rescindir else "Confirmar produção e atuação", fechar, true))
	caixa.add_child(comandos)
	j.janela(caixa, 716, true)


func _mercado(rival: String) -> void:
	jogo.estado("mercado").merge({"aba": "rivais", "empresa": rival}, true)
	jogo.ir("mercado")


func _resultado(x: Dictionary, erro: String, texto: String) -> void:
	if erro:
		jogo.avisar(erro)
		return
	est.externo = x.id
	var salvou := m.salvar()
	jogo.atualizar()
	jogo.avisar(texto if salvou == OK else "Alteração aplicada. Falha ao salvar no disco.")


func _convites() -> Control:
	Fundador.preparar(m)
	var a: Dictionary = m.fundador.agencia
	var x := Convites.buscar(m, est.get("externo", ""))
	if not x:
		if a.ativos: x = a.ativos[0]
		elif a.historico: x = a.historico[0]
	var lista := Ui.coluna([Ui.rot("AGÊNCIA   /   TRABALHOS EXTERNOS", 14, AGUA, true),
		Ui.tit("Convites de estúdios", 36, MARFIM)], 10)
	var preferencias := ["ambos", "atuacao", "producao", "pausa"]
	lista.add_child(Ui.opcoes(["Receber todos os convites", "Só atuação", "Só produção", "Pausar novos convites"], preferencias.find(a.preferencia), func(i):
		a.preferencia = preferencias[i]
		m.salvar()
		jogo.atualizar()))
	if a.preferencia != "pausa":
		lista.add_child(_texto("Próxima rodada em %s." % m.data_curta(a.proxima)))
	else: lista.add_child(_texto("Os contratos assinados continuam em vigor."))
	for ativo in a.ativos: lista.add_child(_cartao_convite(ativo, x))
	if not a.ativos: lista.add_child(_texto("Nenhuma proposta ou entrega pendente."))
	lista.add_child(Ui.separador())
	lista.add_child(Ui.tit("Minha agenda", 28, MARFIM))
	var agenda := Elenco.agenda(m, Fundador.ID)
	agenda.sort_custom(func(u, v): return u.de < v.de)
	for compromisso in agenda:
		lista.add_child(_texto("%s a %s   ·   %s" % [m.data_curta(compromisso.de), m.data_curta(compromisso.ate), compromisso.txt], AGUA))
	if not agenda: lista.add_child(_texto("Nenhuma reserva.", AGUA))
	lista.add_child(Ui.fluxo([Ui.dado("Renda externa", m.dinheiro(a.ganhos)), Ui.dado("Produção", "%d/100" % a.experiencia),
		Ui.dado("Recusados", str(a.recusas)), Ui.dado("Vencidos", str(a.vencidos))], 14))
	lista.add_child(Ui.separador())
	lista.add_child(Ui.tit("Histórico", 28, MARFIM))
	if a.historico:
		var encerrados: Array = a.historico.filter(func(c): return c.estado != "expirado" or est.get("vencidos", false))
		lista.add_child(Ui.bot("Ocultar vencidos" if est.get("vencidos", false) else "Ver também os vencidos", func(): muda("vencidos", not est.get("vencidos", false))))
		var quantos: int = est.get("convites_max", 12)
		for item in encerrados.slice(0, quantos): lista.add_child(_cartao_convite(item, x))
		if encerrados.size() > quantos: lista.add_child(Ui.bot("Mostrar mais", func(): muda("convites_max", quantos + 12)))
	else: lista.add_child(_texto("As suas decisões ficam registradas aqui."))
	var ficha := _proposta(x) if x else Ui.coluna([Ui.tit("Trabalhe para outros estúdios", 38, MARFIM),
		_texto("Escolha quais funções quer receber nas próximas rodadas. Os cachês entram no seu patrimônio pessoal. Pode aceitar convites mesmo depois de entregar a gestão.")])
	return Ui.linha([Ui.enche(rola("convites", lista), 0.74), Ui.enche(rola("contrato_" + x.get("id", ""), ficha), 1.45)], 26)


func _cartao_convite(x: Dictionary, atual: Dictionary) -> Control:
	var status: String = Convites.FASES[x.estado]
	if x.estado == "oferta": status = "Até %s" % m.data_curta(x.prazo)
	var info := Ui.coluna([Ui.linha([Ui.cresce(Ui.corta(Ui.rot(x.tipo, 14, AGUA, true))), Ui.rot(status, 14, MARFIM)]),
		Ui.corta(Ui.tit(x.titulo, 27)), Ui.corta(Ui.rot(x.estudio, 14, Ui.CINZA))], 3)
	return Ui.clicavel(info, func(): muda("externo", x.id), x.id == atual.get("id", ""), 12, Ui.PAINEL)


func _proposta(x: Dictionary) -> Control:
	var cor := AGUA if x.estado in ["oferta", "estreou"] else MARFIM
	var cab := Ui.coluna([Ui.rot("%s     /     %s" % [Convites.FASES[x.estado].to_upper(), Banco.genero(x.genero).to_upper()], 14, cor, true),
		Ui.corta(Ui.tit(x.titulo, 39, MARFIM)), Ui.rot(x.estudio + "   ·   " + Banco.pais(x.pais), 16, Ui.TINTA, true, true),
		_texto(x.historia), _texto("%s%s" % [x.tipo, "   ·   " + x.papel if x.atuar else ""], AGUA),
		_texto(x.tarefa, Ui.TINTA)], 6)
	var c := Ui.coluna([Ui.painel(Ui.linha([Poster.novo(m, Convites.obra(m, x), 135), Ui.cresce(cab)], 18), 14, Ui.sup("192831"))], 13)
	var premio := "25% se a crítica der 70 ou mais" if x.bonus else "Sem bônus"
	c.add_child(Ui.fluxo([Ui.dado("Trabalho", "%s a %s" % [m.data_curta(x.de), m.data_curta(x.ate)]),
		Ui.dado("Cachê", m.dinheiro(x.valor), AGUA), Ui.dado("Na estreia", premio), Ui.dado("Confiança", "%+d" % x.get("depois", m.fundador.agencia.rede.get(x.parceiro, 0)))], 24))
	if x.retorno: c.add_child(_texto(x.retorno, MARFIM))
	if x.estado == "oferta":
		var ocupado := Convites.conflito(m, x)
		if ocupado: c.add_child(_texto(ocupado + " Negocie a data de início.", Ui.VINHO2))
		var assinar := Ui.bot("Assinar contrato", func(): _resultado(x, Convites.responder(m, x.id, true), "Datas reservadas na sua agenda."), true)
		assinar.disabled = not ocupado.is_empty()
		var chamada := Ui.fluxo([assinar, Ui.bot("Recusar", func(): _resultado(x, Convites.responder(m, x.id, false), "Convite recusado.")),
			Ui.ao_lado(Ui.rot("Responder até %s" % m.data_txt(x.prazo), 15, MARFIM))], 12)
		c.add_child(chamada)
		if x.tentativas < 2: c.add_child(_negociacao(x))
		c.add_child(_texto("O cachê vai para sua conta quando você entregar o trabalho. O bônus depende da estreia, três semanas depois. A reserva impede contratos simultâneos em filmes e séries."))
	elif x.estado in ["assinado", "trabalho"]:
		var progresso := clampf(100.0 * (m.semana - x.de + 1) / x.duracao, 0, 100)
		c.add_child(Ui.barra(progresso, AGUA, 7))
		c.add_child(Ui.tit("Como vou trabalhar", 30, MARFIM))
		var escolhas := ["Seguir o texto", "Ensaiar em grupo", "Improvisar"] if x.atuar else ["Seguir o plano", "Ouvir a equipe", "Apostar na estreia"]
		c.add_child(Ui.escolha(escolhas, x.metodo, func(i): _resultado(x, Convites.metodo(m, x.id, i), "Escolha registrada."), 15, true))
		c.add_child(_texto(["Siga o plano da equipe. A crítica avalia o seu desempenho e a qualidade do projeto.", "O estúdio valoriza a parceria. Você conquista mais confiança, mas tem menos tempo para aperfeiçoar o resultado.", "Sua escolha pode render até 12 pontos a mais na crítica ou custar 16."][x.metodo], AGUA))
		c.add_child(Ui.bot("Rever contrato e desistir", _desistir.bind(x)))
	elif x.estado == "montagem":
		c.add_child(_texto("Você recebeu %s. Estreia prevista para %s." % [m.dinheiro(x.pago), m.data_txt(x.ate + 3)], AGUA))
	elif x.estado == "estreou":
		c.add_child(Ui.fluxo([Ui.dado("Crítica", "%d/100" % x.critica, Ui.cor_nota(x.critica)),
			Ui.dado("Atuação" if x.atuar else "Produção", "+%d" % x.ganho),
			Ui.dado("Reputação", ("%+.1f" % x.reputacao).replace(".", ",")), Ui.dado("Fama", ("%+.1f" % x.fama).replace(".", ",")), Ui.dado("Bônus", m.dinheiro(x.premio))], 25))
		c.add_child(_texto("A confiança influencia os próximos cachês desta produtora. Experiência e reputação pesam nas futuras propostas.", AGUA))
		c.add_child(Ui.bot("Ver minha filmografia", _ir.bind("agenda")))
	if x.rival: c.add_child(Ui.bot("Acompanhar antiga produtora", _mercado.bind(x.rival)))
	if x.eventos:
		c.add_child(Ui.separador())
		c.add_child(Ui.tit("Registro do contrato", 28, MARFIM))
		for ev in x.eventos: c.add_child(_texto("%s   ·   %s" % [m.data_curta(ev.s), ev.txt]))
	return c


func _negociacao(x: Dictionary) -> Control:
	var pedido := {"pct": 115, "adiar": x.de - x.inicio, "bonus": x.bonus}
	var previa := _texto("", AGUA)
	var atualizar := func():
		var de: int = x.inicio + pedido.adiar
		var impedimento := Convites.conflito(m, x, pedido.adiar)
		previa.text = "%s de %s a %s. %s" % [m.dinheiro(x.base * pedido.pct / 100.0), m.data_curta(de), m.data_curta(de + x.duracao - 1), impedimento if impedimento else "Agenda livre."]
		previa.add_theme_color_override("font_color", Ui.VINHO2 if impedimento else AGUA)
	var pct := EditorFundador.opcao(pedido, "pct", Convites.PERCENTUAIS, ["100%", "115%", "130%", "150%"], atualizar)
	var adiar := EditorFundador.opcao(pedido, "adiar", Convites.ADIAMENTOS, ["Data inicial", "+2 semanas", "+4 semanas", "+8 semanas"], atualizar)
	var bonus := EditorFundador.opcao(pedido, "bonus", [false, true], ["Sem bônus", "25% se nota ≥ 70"], atualizar)
	atualizar.call()
	var enviar := Ui.bot("Enviar pedido", func(): _resultado(x, Convites.negociar(m, x.id, pedido.pct, pedido.adiar, pedido.bonus), "Resposta do estúdio registrada."))
	var l := Ui.linha([EditorFundador.item("Cachê inicial", pct), EditorFundador.item("Início", adiar), EditorFundador.item("Bônus", bonus), enviar], 12)
	var aviso := "Restam dois pedidos. Adiar ou pedir bônus reduz a margem para um aumento."
	if x.tentativas: aviso = "Último pedido. Se o estúdio não puder pagar, a negociação termina."
	return Ui.painel(Ui.coluna([Ui.tit("Contraproposta", 28, MARFIM), l, previa, _texto(aviso)], 9), 14)


func _desistir(x: Dictionary) -> void:
	var sair := func():
		jogo._fecha_camada()
		_resultado(x, Convites.desistir(m, x.id), "Contrato rescindido.")
	jogo.janela(Ui.coluna([Ui.tit("Deixar a equipe?", 36, MARFIM),
		_texto("A desistência libera sua agenda. Você perde o cachê de %s e até quatro pontos de reputação e três de confiança com %s." % [m.dinheiro(x.valor), x.estudio]),
		Ui.linha([Ui.bot("Manter contrato", jogo._fecha_camada, true), Ui.bot("Desistir", sair)])], 14), 570, true)


func _abrir_credito(obra: Dictionary) -> void:
	if obra.get("serie", false):
		jogo.estado("series").merge({"sel": obra.id, "temp": obra.temporada - 1, "aba": "minhas"}, true)
		for k in ["ep", "papel"]: jogo.estado("series").erase(k)
		jogo.ir("series")
		return
	jogo.abrir_obra(obra.id)


func _agenda() -> Control:
	var d := m.fundador
	var ativos := m.meus("desenvolvimento")
	var a := Ui.coluna([Ui.tit("Minha agenda", 34, MARFIM), _texto("Você pode produzir e atuar no mesmo filme e escolher seu cachê. A agenda fica reservada até a montagem. Para dirigir e atuar, delegue a produção.")], 13)
	var hoje := Elenco.agenda(m, Fundador.ID)
	for x in hoje: a.add_child(_texto("%s a %s   ·   %s" % [m.data_curta(x.de), m.data_curta(x.ate), x.txt], AGUA))
	if not hoje: a.add_child(_texto("Agenda livre para o próximo filme.", AGUA))
	a.add_child(Ui.bot("Escrever no caderno", func(): jogo.estado("diretoria").aba = "ideias"; jogo.ir("diretoria"), true))
	a.add_child(_texto("Aprove uma ideia sem contratar outro autor para assinar o roteiro."))
	a.add_child(Ui.bot("Consultar palcos", _ir.bind("palcos")))
	var direita := Ui.coluna([Ui.tit("Em desenvolvimento", 34, MARFIM)], 12)
	if not ativos: direita.add_child(_texto("As funções disponíveis aparecem assim que você aprovar uma ideia ou adquirir um roteiro."))
	for f in ativos:
		var produtor := Fundador.produz(m, f)
		var l := Ui.coluna([Ui.corta(Ui.tit(f.titulo, 31)), _texto("Roteiro · %s" % m.pessoa(f.autor).get("nome", "Equipe de criação"), AGUA),
			_texto(Fundador.apontamento(m, f))], 9)
		var papel := Fundador.papel(f)
		if papel:
			var contrato := Producao.contrato(f, papel)
			l.add_child(_texto("%sAtuação · %s   /   %s" % ["Produção + " if produtor else "", contrato.nome, m.dinheiro(contrato.cache)], MARFIM))
		var botoes := Ui.fluxo([Ui.bot("Produzir e atuar", dupla.bind(jogo, f)), Ui.bot("Abrir filme", jogo.abrir_filme.bind(f.id))])
		var delegar := "Delegar produção · %s" % m.dinheiro(Fundador.custo_delegar(m, f)) if produtor else "Assumir produção"
		botoes.add_child(Ui.bot(delegar, _funcao.bind(f, "producao")))
		for k in Producao.cargos(f):
			if k != "direcao" and not k.begins_with("p"): continue
			var id := Producao.quem(f, k)
			if id and id != Fundador.ID: continue
			if papel and k != papel and k.begins_with("p"): continue
			var nome := Producao.nome_cargo(f, k)
			var t := "Dirigir" if k == "direcao" else "Atuar sem cachê · " + nome
			if id: t = "Sair · " + nome
			var b := Ui.bot(t.left(40), _funcao.bind(f, k))
			b.tooltip_text = "%s · Encaixe estimado %d/99" % [t, Elenco.encaixe(m, Fundador.ID, f, k)]
			botoes.add_child(b)
		l.add_child(botoes)
		var veto := Fundador.veto(m, f)
		if veto: l.add_child(_texto(veto, Ui.VINHO2))
		direita.add_child(Ui.painel(l, 15))
	a.add_child(Ui.separador())
	for f in m.filmes.values():
		if f.fase not in Producao.FASES + ["pronto"] or not f.get("foto_equipe", []): continue
		a.add_child(_foto_equipe(f))
	direita.add_child(Ui.separador())
	direita.add_child(Ui.tit("Filmografia", 32, MARFIM))
	for obra in d.filmografia.slice(0, est.get("mostrar", 16)):
		var f: Dictionary = m.filmes.get(obra.id, {})
		var ficha := Ui.coluna([_texto("%s · %s" % [m.data_curta(obra.s), obra.estudio]), Ui.corta(Ui.tit(obra.titulo, 31, MARFIM)), _texto("   +   ".join(obra.funcoes), AGUA)])
		if obra.get("externa", false):
			ficha.add_child(_texto("%s · %s · +%d em %s" % [obra.tipo, m.dinheiro(obra.cache), obra.ganho, "produção" if "Produção" in obra.funcoes else "atuação"]))
		elif obra.has("personagem"):
			ficha.add_child(_texto("%s · %s · +%d em atuação" % [obra.tipo, m.dinheiro(obra.cache), obra.ganho]))
		var linha := Ui.linha([Poster.novo(m, m.obra(obra.id), 96), Ui.cresce(ficha), Icone.no("avante", 17, Ui.CINZA)], 16)
		direita.add_child(Ui.clicavel(linha, _abrir_credito.bind(obra), false, 12, Ui.PAINEL))
		if f.get("foto_equipe", []): direita.add_child(_foto_equipe(f))
	if d.filmografia.size() > est.get("mostrar", 16): direita.add_child(Ui.bot("Mostrar mais", func(): muda("mostrar", est.get("mostrar", 16) + 16)))
	if not d.filmografia: direita.add_child(_texto("Aqui ficam os créditos das obras que você lançou."))
	return Ui.linha([Ui.enche(rola("agenda", a), 0.72), Ui.enche(rola("papeis", direita), 1.25)], 24)


func _foto_equipe(f: Dictionary) -> Control:
	var fotos := Ui.fluxo([], 4)
	var nomes := []
	for p in f.foto_equipe:
		fotos.add_child(Retrato.novo(m, p, 71, 88, {"ano": f.ano_equipe}))
		nomes.append(p.nome)
	return Ui.painel(Ui.coluna([_texto("Equipe · %d · %s" % [f.ano_equipe, f.titulo], AGUA), fotos, _texto(", ".join(nomes))], 8), 10, Ui.sup("192731"))


func _funcao(f: Dictionary, cargo: String) -> void:
	_responder(Fundador.assumir(m, f, cargo), "Equipe do filme atualizada.")


func _movimento(titulo: String, maximo: float, acao: Callable, fracao: float) -> Control:
	var valor := Ui.larg(Ui.rot(m.dinheiro(maximo * fracao), 17, AGUA, true), 130)
	var s := Ui.desliza(roundi(fracao * 100), 0, 100, 1, func(n): valor.text = m.dinheiro(maximo * n / 100.0))
	var confirmar := Ui.bot("Confirmar", func(): _responder(acao.call(m, maximo * s.value / 100.0)))
	confirmar.disabled = maximo <= 0
	return Ui.painel(Ui.coluna([_texto(titulo, Ui.TINTA), Ui.linha([s, valor, confirmar])]), 15)


func _contas() -> Control:
	var d := m.fundador
	var teto := Fundador.teto_salario(m)
	var esq := Ui.coluna([Ui.tit("Patrimônio pessoal", 36, MARFIM),
		_valor("Saldo em dinheiro", d.patrimonio, AGUA), _valor("Ações · estimativa", Fundador.avaliacao(m) * d.participacao / 100.0),
		_valor("Pró-labore por semana", d.salario), _valor("Pró-labore recebido", d.pagos), _valor("Cachês recebidos", d.get("caches", 0.0)), _valor("Dividendos recebidos", d.dividendos), Ui.separador(),
		_movimento("Definir pró-labore semanal", teto, Fundador.salario, d.salario / teto),
		_movimento("Aportar dinheiro pessoal na produtora", d.patrimonio, Fundador.reinvestir, 0.25),
		_movimento("Distribuir lucro entre todos os sócios", Fundador.distribuivel(m), Fundador.distribuir, 0.25),
		_texto("A distribuição divide o lucro pelas ações. O aporte entra no caixa como capital. Não há transferência automática para pagar dívidas da empresa."),
		Ui.bot("Negociar ações", _ir.bind("sociedade"))], 12)
	var dir := Ui.coluna([Ui.tit("Extrato da carreira", 36, MARFIM), _texto("Valores nominais. As colunas distinguem seu saldo e o caixa da empresa.")], 11)
	for x in d.diario.slice(0, est.get("quantos", 36)):
		var l := Ui.coluna([Ui.rot(m.data_curta(x.s) + "    /    " + x.estudio, 14, Ui.CINZA, false, true), _texto(x.txt, Ui.TINTA)], 4)
		for parte in [["Pessoal", x.pessoal], ["Empresa", x.empresa]]:
			if parte[1] != 0: l.add_child(_valor(parte[0], parte[1], Ui.BOM if parte[1] > 0 else Ui.RUIM))
		dir.add_child(Ui.painel(l, 11, Ui.PAINEL))
	if d.diario.size() > est.get("quantos", 36): dir.add_child(Ui.bot("Mostrar mais", func(): muda("quantos", est.get("quantos", 36) + 36)))
	return Ui.linha([rola("contas", esq), rola("extrato", dir)], 24)


func _pct(v: float) -> String:
	return ("%.2f%%" % v).replace(".00%", "%").replace(".", ",")


func _socios() -> Control:
	var d := m.fundador
	var e := m.estudio
	var corpo := Ui.coluna([Ui.tit("Conselho de sócios", 36, MARFIM),
		Ui.linha([Ui.dado("Participação", _pct(d.participacao)), Ui.dado("Direitos de voto", _pct(d.votos)),
			Ui.dado("Outros sócios", _pct(100 - d.participacao))], 34), Ui.barra(d.votos, AGUA, 12),
		_texto("Você tem a maioria dos votos." if d.votos > 50 else "O conselho tem o controle. Você pode dirigir e recomprar ações.", AGUA),
		_texto("Com sócios, o conselho limita o custo próprio de um filme a 80% do caixa livre. Se você ficar com metade dos votos ou menos, o limite cai a 55% e a gestão passa ao conselho."),
		Ui.separador(), _texto(Fundador.CAPITAIS[e.capital].to_upper(), AGUA),
		_valor("Caixa da produtora", e.caixa), _valor("Dívida da produtora", e.divida), _valor("Crédito inicial em aberto", e.principal),
		_valor("Amortização semanal · %d restantes" % e.parcelas, Fundador.parcela(m)), _valor("Juros desta semana", m.juros()),
		_valor("Valor estimado da empresa", Fundador.avaliacao(m), AGUA), _texto("Estimativa baseada no caixa livre menos dívidas e mais 85% das receitas futuras contratadas."),
		Ui.bot("Abrir balanço", func(): jogo.estado("escritorio").aba = "contas"; jogo.ir("escritorio"))], 13)
	var negocios := Ui.coluna([Ui.tit("Propostas", 36, MARFIM), _texto("A emissão põe dinheiro na empresa e dilui as ações atuais. A venda põe dinheiro na conta pessoal. Recomprar custa 10% a mais.")], 12)
	for par in [["emitir", 30.0, "Emitir novas ações"], ["vender", minf(d.participacao, 20.0), "Vender participação"],
		["comprar", minf(100.0 - d.participacao, 20), "Recomprar ações"], ["vender", d.participacao, "Vender tudo"]]:
		if par[1] <= 0 or (par[0] == "emitir" and d.votos <= 50): continue
		var v := Fundador.valor_cotas(m, par[1], par[0])
		var depois: float = d.participacao + (par[1] if par[0] == "comprar" else -par[1])
		if par[0] == "emitir": depois = d.participacao * (1.0 - par[1] / 100.0)
		var t := "%s · %s" % [par[2], _pct(par[1])]
		var aviso := "Você ficará com %s das ações e dos votos." % _pct(depois)
		if d.votos > 50 and depois <= 50: aviso += " A maioria passa ao conselho e seu pró-labore termina."
		var b := Ui.bot(t, func(): _negociar(par, t, aviso, v))
		negocios.add_child(Ui.painel(Ui.coluna([_valor("Empresa recebe" if par[0] == "emitir" else ("Você paga" if par[0] == "comprar" else "Você recebe"), v),
			_texto(aviso, Ui.VINHO2 if depois <= 50 else AGUA), b]), 15))
	return Ui.linha([rola("socios", corpo), rola("negocios", negocios)], 24)


func _negociar(par: Array, t: String, aviso: String, v: float) -> void:
	var confirma := Ui.bot("Assinar", func():
		jogo._fecha_camada()
		_responder(Fundador.cotas(m, par[1], par[0]), "Participação alterada."), true)
	jogo.janela(Ui.coluna([Ui.tit(t, 33), _texto("Valor da operação · %s" % m.dinheiro(v), AGUA), _texto(aviso),
		Ui.linha([Ui.bot("Cancelar", jogo._fecha_camada), Ui.espaco(), confirma])], 14), 610, true)


func _rede() -> Control:
	var e := m.estudio
	var rede: Dictionary = est.get_or_add("rede", {"ano": m.ano(), "cidade": e.cidade, "iso": e.pais, "pinos": []})
	rede.ano = m.ano()
	opcoes_rede = Ui.coluna([], 8)
	var mapa := EscolheSede.nova(rede, _operacoes, true)
	return Ui.coluna([Ui.enche(mapa), Ui.separador(), opcoes_rede], 10)


func _operacoes() -> void:
	Ui.limpar(opcoes_rede)
	var id: String = est.rede.cidade
	var e := m.estudio
	var l := Ui.fluxo([], 8)
	var filiais: Array = e.filiais.map(Sedes.nome)
	var parceiros: Array = e.parceiros.map(func(iso): return Banco.pais(iso))
	var estado := "Sede · %s    /    Filiais · %s    /    Parceiros · %s" % [Sedes.nome(e.cidade),
		", ".join(filiais) if filiais else "nenhuma", ", ".join(parceiros) if parceiros else "nenhum"]
	opcoes_rede.add_child(_texto(estado, AGUA))
	for t in [["sede", "Transferir sede"], ["filial", "Abrir filial"], ["parceria", "Firmar parceria"], ["fechar", "Fechar filial"]]:
		if id == e.cidade or (t[0] == "fechar" and id not in e.filiais) or (t[0] == "filial" and id in e.filiais): continue
		if t[0] == "parceria" and Sedes.presente(m, Sedes.cidades()[id].iso): continue
		var custo := Sedes.custo_rede(m, id, t[0])
		l.add_child(Ui.bot("%s · %s" % [t[1], m.dinheiro(custo)], func(): _responder(Sedes.instalar(m, id, t[0]), "Rede da produtora atualizada.")))
	if id != m.fundador.moradia:
		l.add_child(Ui.bot("Mudar minha residência", func():
			m.fundador.residencia = Sedes.cidades()[id].iso
			m.fundador.moradia = id
			Fundador.registrar(m, "Nova residência em " + Sedes.nome(id), 0, 0, false)
			_responder("", "Residência atualizada. A sede continua no mesmo lugar.")))
	opcoes_rede.add_child(l)
	opcoes_rede.add_child(_texto("Selecione uma cidade para ver os custos. Cada filial soma aluguel semanal. Parceiros ajudam na distribuição e oferecem coprodução. A sede anterior mantém uma parceria no país."))


func _legado() -> Control:
	var d := m.fundador
	var quem: String = {"direta": d.nome, "sucessao": d.sucessor, "conselho": "Conselho de sócios"}[d.gestao]
	var esq := Ui.coluna([Ui.tit("Sucessão", 36, MARFIM), _texto("Gestão atual · " + quem, AGUA), _texto("Entregar a gestão encerra seu pró-labore. Você mantém as ações, pode dirigir e atuar. Com a maioria dos votos, também pode voltar à presidência.")], 14)
	if not d.sucessor:
		if not est.has("sucessor"): est.sucessor = ""
		var bot := Ui.bot("Iniciar formação", func(): _responder(Fundador.formar(m, est.sucessor), "Formação iniciada."), true)
		esq.add_child(EditorFundador.item("Sucessor ou sucessora · pessoa fictícia adulta", EditorFundador.campo(est, "sucessor", 48)))
		esq.add_child(_texto("A formação leva %s e custa %s." % [Mundo.semanas_txt(Fundador.duracao_formacao(m)), m.dinheiro(Fundador.custo_formacao(m))]))
		esq.add_child(bot)
	elif d.formacao_ate > m.semana:
		esq.add_child(_texto("%s termina a preparação em %s." % [d.sucessor, m.data_curta(d.formacao_ate)], AGUA))
	elif d.gestao == "direta":
		esq.add_child(_texto("O novo mandato custa %s por semana." % m.dinheiro(0.0025 * m.indice())))
		esq.add_child(Ui.bot("Entregar gestão a " + String(d.sucessor).left(32), func(): _responder(Fundador.transferir(m), "Gestão entregue."), true))
	if d.gestao != "direta" and d.votos > 50: esq.add_child(Ui.bot("Retomar a gestão", func(): _responder(Fundador.transferir(m, true), "Você voltou à presidência.")))
	var dir := Ui.coluna([Ui.tit("Outra produtora", 36, MARFIM),
		_texto("Abra outra sala na mesma cidade com %s da sua conta. A antiga empresa fica no histórico. A filmografia e as ideias continuam com você." % m.dinheiro(Fundador.capital_inicial("independente", m.ano(), m.estudio.pais, true)))], 13)
	var motivo := Fundador.restricao_nova(m)
	if motivo: dir.add_child(_texto(motivo, Ui.VINHO2))
	else:
		if not est.has("empresa"): est.empresa = ""
		dir.add_child(EditorFundador.item("Nova produtora", EditorFundador.campo(est, "empresa", 36)))
		dir.add_child(Ui.bot("Investir e abrir a produtora", func():
			var erro := Fundador.recomecar(m, est.empresa)
			if not erro:
				jogo.estado("diretoria").clear()
				jogo.estado("escritorio").clear()
			_responder(erro, "Nova produtora aberta.")))
	dir.add_child(Ui.bot("Negociar participação", _ir.bind("sociedade")))
	for x in d.empresas:
		var item := Ui.coluna([Ui.corta(Ui.tit(x.nome, 31)), _texto("%d a %s · %s" % [x.inicio, m.data_curta(x.s), Sedes.nome(x.cidade)], AGUA),
			_texto("Gestão na saída · " + x.gestao), _valor("Caixa na saída", x.saldo)])
		if x.get("rival", ""): item.add_child(Ui.bot("Acompanhar no mercado", _mercado.bind(x.rival)))
		dir.add_child(Ui.painel(item))
	return Ui.linha([rola("sucessao", esq), rola("empresas", dir)], 24)


func _palcos() -> Control:
	var esq := Ui.coluna([Ui.tit("Agenda do lote", 35, MARFIM),
		_texto("A reserva vai do sinal verde ao fim da rodagem. Um atraso prolonga a ocupação. O palco fecha para revisão ao fim de 40 semanas de uso cumulativo.")], 12)
	for p in Palcos.lista(m):
		var r := Palcos.reserva(m, p.n)
		var q := Palcos.acustica(p)
		var card := Ui.coluna([Ui.tit("0%d   /   %s" % [p.n, Palcos.TIPOS[p.tipo]], 28),
			_texto(Palcos.situacao(m, p.n), AGUA if p.uso < 40 else Ui.VINHO2), Ui.barra(q, AGUA),
			_texto("Acústica %d/100   ·   %s de uso" % [q, Mundo.semanas_txt(p.uso)])], 8)
		if p.n != 1: card.add_child(_valor("Custo semanal", Palcos.semanal(m, p.tipo)))
		if r: card.add_child(Ui.bot("Acompanhar produção", jogo.abrir_filme.bind(r.id)))
		elif p.libera <= m.semana:
			if p.uso > 0: card.add_child(Ui.bot("Revisar por 2 semanas · " + m.dinheiro(Palcos.custo(m, "revisar")), _gerir.bind("revisar", p.n)))
			if p.tipo == "galpao": card.add_child(Ui.bot("Devolver galpão", _gerir.bind("devolver", p.n)))
		for x in p.obras.slice(0, 3):
			card.add_child(_texto("%s   ·   %s" % [m.data_curta(x.s), x.titulo]))
		esq.add_child(Ui.painel(card, 14))
	if Palcos.lista(m).size() < Palcos.MAXIMO:
		for par in [["proprio", "Construir palco", "Fica pronto em seis semanas"], ["galpao", "Alugar galpão", "Disponível imediatamente"]]:
			esq.add_child(Ui.coluna([Ui.bot("%s · %s" % [par[1], m.dinheiro(Palcos.custo(m, par[0]))], _gerir.bind(par[0], 0)),
				_texto("%s. Acústica %d/100 e custo semanal de %s." % [par[2], Palcos.ACUSTICA[par[0]], m.dinheiro(Palcos.semanal(m, par[0]))])], 5))
	else: esq.add_child(_texto("O lote chegou à capacidade de três palcos."))
	var dir := Ui.coluna([Ui.tit("Próximas reservas", 35, MARFIM),
		_texto("A escolha fica no plano até o sinal verde. O automático procura a melhor acústica disponível. A partir de 1927, o som influencia os filmes de ação ao vivo.")], 12)
	var disponiveis := m.meus("desenvolvimento")
	for f in disponiveis:
		var ids := [-1]
		var nomes := ["Automático"]
		for p in Palcos.lista(m):
			ids.append(p.n)
			nomes.append("Palco %d" % p.n)
		if f.tecnica == "live":
			ids.append(0)
			nomes.append("Rodagem externa")
		var pref: int = f.get("preferencia_palco", -1)
		if pref not in ids:
			ids.append(pref)
			nomes.append("Espaço indisponível")
		var escolha := Ui.opcoes(nomes, ids.find(pref), func(i): f.preferencia_palco = ids[i]; jogo.atualizar())
		var a := Palcos.planejar(m, f)
		var card := Ui.coluna([Ui.corta(Ui.tit(f.titulo, 28)), escolha], 9)
		if a.veto: card.add_child(_texto(a.veto, Ui.VINHO2))
		else:
			var prazo := Producao.prazos(m, f)
			var lugar := "Palco %d" % a.n if a.n > 0 else "Externa"
			card.add_child(_texto("%s   ·   %s de preparação e rodagem   ·   acústica %d/100" % [lugar, Mundo.semanas_txt(prazo.pre + prazo.filmagem), a.acustica], AGUA))
			if a.n == 0: card.add_child(_valor("Sua parte no custo extra", a.custo * (1.0 - f.socio.parte)))
		card.add_child(Ui.bot("Abrir filme", jogo.abrir_filme.bind(f.id)))
		dir.add_child(Ui.painel(card, 15))
	if not disponiveis: dir.add_child(_texto("Nenhum filme em desenvolvimento. Aprove uma ideia ou compre um roteiro para planejar o uso do lote.", AGUA))
	dir.add_child(Ui.bot("Assumir ou delegar a produção", _ir.bind("agenda")))
	return Ui.linha([rola("palcos", esq), rola("reservas", dir)], 24)


func _gerir(op: String, n: int) -> void:
	_responder(Palcos.gerir(m, op, n), "Agenda do lote atualizada.")
