extends Tela
## Pastas da presidência. O estado de navegação é local. O que se escreve vai para a partida.
const ABAS := [["mesa", "Agenda"], ["selecao", "Contratar"], ["equipe", "Equipe"], ["ideias", "Caderno"], ["reuniao", "Reunião"], ["contratos", "Direitos"], ["diario", "Anuário"]]
const OURO := Color("e4bb77")
const AZUL := Color("9fc5e1")


func topo() -> Control:
	return abas("aba", ABAS, "mesa")


func monta() -> Control:
	match est.get("aba", "mesa"):
		"selecao": return _selecao()
		"equipe": return _equipe()
		"ideias": return _ideias()
		"reuniao": return _reuniao()
		"contratos": return _contratos()
		"diario": return _diario()
	return _mesa()


func _ir(aba: String) -> void:
	est.aba = aba
	jogo.atualizar()


func _feito(msg: String) -> void:
	jogo.avisar(msg)
	jogo.atualizar()


func _obs(s: String, cor := Ui.CINZA) -> Label:
	return Ui.rot(s, 15, cor, false, true)


func _pasta(num: String, titulo: String, linha: String, ir_para: String) -> Control:
	var c := Ui.coluna([Ui.rot(num, 13, OURO, true), Ui.tit(titulo, 32), _obs(linha)], 5)
	return Ui.clicavel(Ui.linha([Ui.cresce(c), Icone.no("avante", 20, OURO)]), _ir.bind(ir_para), false, 18, Ui.PAINEL2)


func _mesa() -> Control:
	var d := m.diretoria
	var c := Ui.coluna([], 13)
	var quem := Ui.coluna([Ui.rot("PRESIDÊNCIA    /    " + m.data_curta(m.semana).to_upper(), 14, OURO, true), Ui.corta(Ui.tit(m.fundador.get("nome", m.estudio.nome), 38)), _obs(m.estudio.nome + "  ·  " + Banco.pais(m.estudio.pais))], 4)
	var identidade := Ui.linha([], 16)
	if m.fundador: identidade.add_child(Retrato.novo(m, Fundador.ID, 94, 116))
	identidade.add_child(Ui.cresce(quem))
	if Fundador.pendentes(m) > 0:
		identidade.add_child(Ui.bot("Convites  ·  %d" % Fundador.pendentes(m), jogo.abrir_convites))
	identidade.add_child(Ui.bot("Minha carreira" if m.fundador else "Criar fundador", jogo.ir.bind("fundador")))
	c.add_child(Ui.painel(identidade, 16))
	var escolha := Ui.grade(2, [], 12)
	for a in [["01  /  PESSOAS", "Abrir uma vaga", "Escolha a função e entreviste três finalistas.", "selecao"],
		["02  /  CRIAÇÃO", "Começar um filme", "Escreva a primeira ideia ou abra O Último Rolo.", "ideias"],
		["03  /  ESTRATÉGIA", "Ouvir a equipe", "Compare os três planos antes de aprovar.", "reuniao"],
		["04  /  OPERAÇÃO", "Delegar decisões", "Defina quem pode aprovar uma despesa no set.", "equipe"]]:
		escolha.add_child(Ui.cresce(_pasta(a[0], a[1], a[2], a[3])))
	c.add_child(escolha)
	c.add_child(Ui.fluxo([Ui.bot("Balanço e banco", func(): jogo.estado("escritorio").aba = "contas"; jogo.ir("escritorio")), Ui.bot("Cinemateca  ·  F2", jogo.ir.bind("cinemateca")), Ui.bot("Andar pelo lote", jogo.fechar), Ui.bot("Guia  ·  F1", jogo.guia), Ui.bot("Salvar agora", _salvar)]))
	var pagar := m.custo_fixo() + m.juros() + Fundador.parcela(m)
	var dir := Ui.coluna([Ui.rot("FÔLEGO DE CAIXA", 14, OURO, true), Ui.tit("%d semanas" % Fundador.autonomia(m), 45), _obs("Sem novas receitas, descontando as obrigações atuais."), Ui.separador()], 10)
	for v in [["Saldo", m.estudio.caixa], ["Comprometido com produções", m.comprometido()], ["Folha da equipe / semana", Diretoria.folha(m)], ["Despesas e dívida / semana", pagar]]:
		dir.add_child(Ui.linha([Ui.cresce(_obs(v[0])), Ui.rot(m.dinheiro(v[1]), 17, Ui.TINTA, true)]))
	dir.add_child(Ui.separador())
	dir.add_child(Ui.tit("Na agenda", 26, AZUL))
	for v in d.vagas: dir.add_child(Ui.bot("%s  ·  %s" % [m.data_curta(v.ate), Diretoria.CARGOS[v.cargo][0]], _vaga.bind(v)))
	for p in d.equipe:
		if p.inicio > m.semana or p.fim - m.semana <= 12:
			dir.add_child(_obs("%s · %s em %s" % [p.nome, "chega" if p.inicio > m.semana else "encerra", m.data_curta(p.inicio if p.inicio > m.semana else p.fim)], Ui.MEDIO))
	for i in d.ideias:
		for v in i.versoes:
			if v.estado == "Escrevendo": dir.add_child(_obs("%s · %s entrega %s" % [m.data_curta(v.pronta), v.autor, i.titulo]))
	for a in d.historico.slice(0, 5):
		dir.add_child(_obs("%s   %s" % [m.data_curta(a.s), a.texto], Ui.TINTA))
	if not d.historico: dir.add_child(_obs("Ainda sem compromissos. Você pode planejar o estúdio enquanto o relógio está parado."))
	return Ui.linha([Ui.enche(rola("mesas", c), 1.6), Ui.enche(rola("prazos", Ui.painel(dir, 22)))], 20)


func _salvar() -> void:
	jogo.avisar("Partida salva." if m.salvar() == OK else "Não foi possível salvar a partida.")


func _vaga(v: Dictionary) -> void:
	if not v: return
	est.vaga = v.id
	est.cargo = v.cargo
	est.fonte = v.fonte
	est.candidato = 0
	_ir("selecao")


func _selecao() -> Control:
	var cargo: String = est.get("cargo", "executivo")
	var cargos := Diretoria.CARGOS.keys()
	var perfil: Array = Diretoria.CARGOS[cargo]
	var esq := Ui.coluna([Ui.tit("Busca de profissionais", 27, OURO), Ui.opcoes(cargos.map(func(k): return Diretoria.CARGOS[k][0]), cargos.find(cargo), func(n): est.vaga = ""; muda("cargo", cargos[n])), _obs("Quem entra nesta função " + perfil[3] + ".")], 12)
	esq.add_child(Ui.rot("Como buscar", 15, Ui.TINTA, true))
	var fonte: int = est.get("fonte", 0)
	esq.add_child(Ui.opcoes(Diretoria.FONTES, fonte, func(n): est.vaga = ""; muda("fonte", n)))
	esq.add_child(_obs(["Seleção aberta. Há talentos em início de carreira.", "Contatos da equipe. Reserva de uma semana para a chegada.", "Profissionais empregados. Salários mais altos e três semanas de transição."][fonte]))
	esq.add_child(Ui.bot("Buscar três finalistas", func(): _vaga(Diretoria.abrir_vaga(m, cargo, fonte)), true))
	esq.add_child(Ui.separador())
	esq.add_child(Ui.rot("VAGAS EM ABERTO", 13, AZUL, true))
	var vaga := {}
	for v in m.diretoria.vagas:
		if v.id == est.get("vaga", ""): vaga = v
		esq.add_child(Ui.bot("%s · %s" % [Diretoria.CARGOS[v.cargo][0], Diretoria.FONTES[v.fonte]], _vaga.bind(v)))
	var dir: Control
	if vaga:
		var c := Ui.coluna([Ui.linha([Ui.cresce(Ui.tit(perfil[0], 32)), Ui.etiqueta("Respostas até " + m.data_curta(vaga.ate))])], 12)
		var fila := Ui.linha([], 12)
		var indice := clampi(est.get("candidato", 0), 0, 2)
		for n in vaga.lista.size():
			var a: Dictionary = vaga.lista[n]
			var texto := Ui.coluna([Ui.corta(Ui.rot(a.nome, 17, Ui.TINTA, true)), _obs("%d anos  ·  %d obras" % [a.idade, a.obras]), _obs(Diretoria.METODOS[a.metodo][0], OURO), _obs("%s / sem." % m.dinheiro(a.pedido))], 4)
			fila.add_child(Ui.cresce(Ui.clicavel(Ui.linha([Retrato.novo(m, a.perfil, 74, 100), Ui.cresce(texto)], 9), muda.bind("candidato", n), n == indice, 12, Ui.PAINEL2)))
		c.add_child(fila)
		var p: Dictionary = vaga.lista[indice]
		var ideia := Pauta.atual(m)
		var entrevista := Ui.coluna([Pecas.maquina_forte("ENTREVISTA   /   " + p.nome.to_upper(), 17, Pecas.TINTA_PAPEL, true), Pecas.maquina("Procura " + String(Diretoria.METODOS[p.metodo][3]).to_lower() + ". Trabalhou em %d obras, com experiência em %s." % [p.obras, Banco.genero(Diretoria.METODOS[p.metodo][4]).to_lower()]), Pecas.maquina("Caso de trabalho  ·  " + ideia.get("titulo", "Primeiro filme"))], 11)
		for k in 2:
			entrevista.add_child(Pecas.bot_papel(["Como você produziria este roteiro?", "E se a verba caísse 20%?"][k], func(): Diretoria.entrevistar(m, p, ideia, k == 1); refaz()))
		if p.conversa > 0:
			entrevista.add_child(Pecas.maquina_forte(p.plano, 18, Pecas.TINTA_PAPEL, true))
			entrevista.add_child(Pecas.maquina("Parecer da casa  ·  domínio %d/100, precisão estimada ±%d." % [p.nota, maxi(2, 12 - 2 * p.conversa - Fundador.nivel(m, "descoberta"))]))
		for a in vaga.lista:
			if a.conversa and a.id != p.id: entrevista.add_child(Pecas.maquina("%s · %s" % [a.nome, a.plano], 14))
		c.add_child(Ui.linha([Ui.enche(Pecas.folha(entrevista, 20)), Ui.enche(Ui.painel(_oferta(p, vaga), 18))], 14))
		dir = rola("entrevista", c)
	else:
		dir = vazio("A mesa de entrevistas", "Escolha um cargo. Compare portfólios e dê a todos o mesmo desafio antes de negociar.")
	return dividir(rola("funcoes", esq), dir, 308)


func _oferta(p: Dictionary, v: Dictionary) -> Control:
	var c := Ui.coluna([Ui.rot("MINUTA DE CONTRATO", 14, AZUL, true), _obs(p.estado, Ui.MEDIO if p.tentativas else Ui.CINZA)], 10)
	if p.estado == "Recusou": return c
	var g := Ui.grade(2, [], 9)
	for x in [["Vínculo", "vinculo", Diretoria.VINCULOS], ["Autonomia", "autonomia", ["Consultar", "Parcial", "Ampla"]]]:
		g.add_child(_obs(x[0]))
		g.add_child(Ui.cresce(Ui.opcoes(x[2], p[x[1]], func(n): p[x[1]] = n; refaz())))
	for x in [["Fixo", "pretensao", [75, 85, 90, 95, 100, 110, 125], "% do pedido"], ["Prazo", "semanas", [8, 13, 26, 52, 104], " semanas"], ["Bônus", "bonus", [0, 1, 2, 4], " salários"], ["Transição", "inicio_em", [0, 1, 2, 3, 4, 6], " semanas"]]:
		g.add_child(_obs(x[0]))
		g.add_child(Ui.opcoes(x[2].map(func(a): return str(a) + x[3]), x[2].find(p[x[1]]), func(n): p[x[1]] = x[2][n]; refaz()))
	c.add_child(g)
	if p.vinculo == 2:
		var fs := m.meus().filter(func(f): return f.fase not in ["cancelado", "cartaz", "catalogo"])
		if fs.is_empty(): c.add_child(_obs("Aprove uma obra antes de assinar este vínculo.", Ui.MEDIO))
		else:
			if not fs.any(func(f): return f.id == p.get("filme", "")): p.filme = fs[0].id
			c.add_child(Ui.opcoes(fs.map(func(f): return f.titulo), fs.map(func(f): return f.id).find(p.filme), func(n): p.filme = fs[n].id))
	var b := CheckBox.new()
	b.text = "Crédito na obra"
	b.button_pressed = p.credito
	b.toggled.connect(func(a): p.credito = a)
	c.add_child(b)
	c.add_child(_obs("%s por semana  ·  %s à assinatura" % [m.dinheiro(Diretoria.salario(p)), m.dinheiro(Diretoria.salario(p) * p.bonus)], Ui.TINTA))
	c.add_child(Ui.bot("Apresentar proposta", func(): _feito(Diretoria.propor(m, v, p, p.get("filme", ""))), true))
	return c


func _equipe() -> Control:
	var d := m.diretoria
	var c := Ui.coluna([Ui.linha([Ui.cresce(Ui.tit("Equipe da casa", 32, OURO)), Ui.bot("Abrir vaga", _ir.bind("selecao"), true)])], 12)
	if d.equipe.is_empty(): c.add_child(_obs("Você pode acumular funções ou contratar a primeira pessoa. A equipe de cada produção continua na sala de elenco."))
	for p in d.equipe:
		var t := Ui.coluna([Ui.rot(p.nome, 20, Ui.TINTA, true), _obs("%s  ·  %s  ·  %s por semana" % [Diretoria.CARGOS[p.cargo][0], Diretoria.VINCULOS[p.vinculo], m.dinheiro(p.salario)]), _obs("De %s a %s  ·  domínio %d  ·  moral %d" % [m.data_curta(p.inicio), m.data_curta(p.fim), p.nota, p.moral], AZUL)], 7)
		if p.plano: t.add_child(_obs(p.amostra + "  /  " + p.plano))
		var botoes := Ui.fluxo([], 6)
		for acao in ["promover", "renovar", "treinar", "dispensar"]:
			var b := Ui.bot(acao.capitalize(), func(): _confirmar(p, acao))
			b.disabled = (acao == "treinar" and p.treino > m.semana) or (acao == "renovar" and p.fim - m.semana > 13)
			botoes.add_child(b)
		t.add_child(botoes)
		c.add_child(Ui.painel(Ui.linha([Retrato.novo(m, p.perfil, 104, 135), Ui.cresce(t)], 18)))
	var dir := Ui.coluna([Ui.tit("Autonomia no set", 27, AZUL), _obs("Só a produção executiva pode liberar despesas operacionais. Alterações de prazo ou relações voltam à sua mesa."), Ui.escolha(["Desligada", "1%", "2%", "3%", "4%", "5%"], d.limite, func(n): d.limite = n; refaz(), 14, true), Ui.separador()], 12)
	dir.add_child(_obs("Folha da semana    " + m.dinheiro(Diretoria.folha(m)), Ui.TINTA))
	dir.add_child(_obs("Vagas fixas disponíveis    " + (str(Diretoria.vagas_livres(m)) if m.estudio.get("sala", false) else "conforme caixa")))
	dir.add_child(Ui.bot("Equipe de cada filme", jogo.ir.bind("elenco")))
	dir.add_child(Ui.bot("Olheiros e testes", jogo.ir.bind("olheiros")))
	dir.add_child(Ui.bot("Ver minha carreira", jogo.ir.bind("fundador")))
	return dividir(rola("delegar", Ui.painel(dir, 18)), rola("pessoal", c), 355)


func _confirmar(p: Dictionary, acao: String) -> void:
	var texto: String = {"promover": "O salário aumenta 15%.", "renovar": "Mais 52 semanas com reajuste de 7%.", "treinar": "Quatro semanas de curso por " + m.dinheiro(p.salario * 2) + ".", "dispensar": "Rescisão de até quatro salários."}[acao]
	var box := ConfirmationDialog.new()
	box.title = acao.capitalize() + " · " + p.nome
	box.dialog_text = texto
	box.confirmed.connect(func(): _feito(Diretoria.gerir(m, p, acao)))
	box.canceled.connect(box.queue_free)
	add_child(box)
	box.popup_centered()


func _nova(exemplo: bool) -> void:
	if exemplo:
		for i in m.diretoria.ideias:
			if i.motivo == "projetor" and i.titulo == "O Último Rolo":
				m.diretoria.selecionada = i.id
				est.folha = 0
				_ir("ideias")
				return
	Pauta.criar(m, exemplo)
	est.folha = 0
	_ir("ideias")


func _pastas() -> Control:
	var c := Ui.coluna([Ui.tit("Minhas ideias", 28, OURO), Ui.bot("+  Página em branco", _nova.bind(false), true), Ui.bot("Abrir O Último Rolo", _nova.bind(true)), Ui.separador()], 9)
	for a in m.diretoria.ideias:
		var titulo := String(a.titulo).strip_edges()
		var texto := Ui.coluna([Ui.corta(Ui.rot(titulo if titulo else "Sem título", 17, Ui.TINTA, true)), _obs("%s   ·   %s" % [a.estado, m.data_curta(a.s)])])
		c.add_child(Ui.clicavel(texto, func(): m.diretoria.selecionada = a.id; entra(); refaz(), m.diretoria.selecionada == a.id, 12, Ui.PAINEL))
	return rola("pastas", c)


func _ideias() -> Control:
	var i := Pauta.atual(m)
	if not i: return mestre("pasta", _pastas(), vazio("Por onde começar?", "Pode ser um título, um personagem, a imagem de uma cena. Cada ideia tem sua própria pasta."), 285)
	var c := Ui.coluna([Ui.escolha(["Argumento", "Personagens e cenas", "Tratamentos"], est.get("folha", 0), muda.bind("folha"), 15, true)], 12)
	var aba: int = est.get("folha", 0)
	if aba == 2:
		c.add_child(_versoes(i))
	else:
		var papel := Ui.coluna([], 10)
		var livre := Pauta.livre(i)
		var titulo := Ui.rot("CADERNO DE DESENVOLVIMENTO    /    " + m.data_curta(i.s), 14, Pecas.CINZA_PAPEL, true)
		papel.add_child(titulo)
		var campos := [0, 1, 2, 5] if aba == 0 else [3, 4, 6, 7]
		for n in campos:
			var key: String = Pauta.CAMPOS[n]
			papel.add_child(Pecas.maquina_forte(Pauta.COLUNAS[n], 15))
			var edit := TextEdit.new()
			edit.custom_minimum_size.y = [48, 78, 128, 114, 176, 69, 79, 82][n]
			edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
			edit.text = i[key]
			edit.editable = livre
			edit.add_theme_font_size_override("font_size", 17)
			edit.add_theme_color_override("font_color", Pecas.TINTA_PAPEL)
			edit.add_theme_color_override("font_readonly_color", Pecas.CINZA_PAPEL)
			edit.add_theme_color_override("caret_color", Ui.VINHO)
			edit.add_theme_stylebox_override("normal", Ui.caixa(Color("faf5e9"), 2, 8))
			edit.add_theme_stylebox_override("read_only", Ui.caixa(Pecas.PAPEL, 2, 7))
			edit.text_changed.connect(func(): i[key] = edit.text.replace("\n", " ").left(96) if key == "titulo" else edit.text)
			papel.add_child(edit)
		c.add_child(Pecas.folha(papel, 19))
	var op := Ui.coluna([Ui.tit("Ficha de criação", 25, AZUL)], 9)
	if Pauta.livre(i):
		var gens := Banco.GEN
		op.add_child(_obs("Gênero"))
		op.add_child(Ui.opcoes(gens.map(func(k): return Banco.genero(k)), gens.find(i.genero), func(n): i.genero = gens[n]))
		var locs := [""] + Banco.locacoes.map(func(l): return l.id)
		op.add_child(_obs("Locação"))
		var locais := Ui.opcoes(locs.map(func(k): return "Decidir depois" if k == "" else Banco.locacao(k).nome), maxi(0, locs.find(i.loc)), func(n): i.loc = locs[n])
		locais.fit_to_longest_item = false
		op.add_child(locais)
		var ls := Banco.linguas.keys()
		op.add_child(_obs("Idioma da obra"))
		var linguas := Ui.opcoes(ls.map(func(k): return Banco.lingua(k)), maxi(0, ls.find(i.lingua)), func(n): i.lingua = ls[n])
		linguas.fit_to_longest_item = false
		op.add_child(linguas)
		op.add_child(_obs("Verba de rodagem em US$"))
		var teto := SpinBox.new()
		teto.max_value = 9999999999.0
		teto.step = 1
		teto.min_value = 1
		teto.value = i.teto * 1000000
		teto.update_on_text_changed = true
		teto.value_changed.connect(func(v): i.teto = v / 1000000.0)
		op.add_child(teto)
		op.add_child(Ui.bot("Levar à reunião", _ir.bind("reuniao"), true))
		op.add_child(Ui.bot("Salvar rascunho e partida", _salvar))
		var outras: Array = m.diretoria.ideias.filter(func(x): return x != i and Pauta.livre(x))
		if outras:
			var mix := Ui.opcoes(outras.map(func(x): return String(x.titulo).left(28)), 0, func(_n): pass)
			mix.fit_to_longest_item = false
			op.add_child(mix)
			op.add_child(Ui.bot("Cruzar com essa ideia", func(): Pauta.cruzar(m, i, outras[mix.selected]); refaz()))
		op.add_child(Ui.fluxo([Ui.bot("Arquivar", _destino.bind(i, "Arquivar")), Ui.bot("Adiar", _destino.bind(i, "Adiar")), Ui.bot("Vender", _destino.bind(i, "Vender"))]))
	elif i.filme: op.add_child(Ui.bot("Ver a produção", jogo.abrir_filme.bind(i.filme), true))
	elif i.estado == "Vendida": op.add_child(_obs("Direitos vendidos por " + m.dinheiro(i.venda)))
	else: op.add_child(Ui.bot("Retomar", _destino.bind(i, "Retomar"), true))
	return mestre("pasta", _pastas(), Ui.linha([Ui.enche(rola("papel", c)), lateral(rola("condicoes", Ui.painel(op, 16)), 298)], 15), 270)


func _destino(i: Dictionary, acao: String) -> void:
	if acao != "Vender":
		_feito(Pauta.mudar(m, i, acao))
		return
	var box := ConfirmationDialog.new()
	box.title = "Ceder esta ideia?"
	box.dialog_text = "Venda definitiva por %s. A produtora perde o direito de filmar este texto." % m.dinheiro(Pauta.valor(m, i) * (1.05 + float(m.estudio.prestigio) * 0.012))
	box.confirmed.connect(func(): _feito(Pauta.mudar(m, i, acao)))
	box.canceled.connect(box.queue_free)
	add_child(box)
	box.popup_centered()


func _versoes(i: Dictionary) -> Control:
	var c := Ui.coluna([_obs("Cada tratamento preserva a premissa e as notas da encomenda. Use a versão que preferir ou desenvolva o texto da casa.")], 12)
	if Pauta.livre(i):
		var busca := LineEdit.new()
		busca.placeholder_text = "Buscar roteirista pelo nome"
		busca.text = est.get("busca", "")
		var consultar := func(): muda("busca", busca.text)
		busca.text_submitted.connect(func(_s): consultar.call())
		c.add_child(Ui.linha([Ui.cresce(busca), Ui.bot("Buscar", consultar)]))
		var ids := Elenco.procurar(m, {"cargo": "roteiro", "texto": busca.text, "lingua": i.lingua if busca.text.is_empty() else "", "quantos": 5})
		for id in ids:
			var valor: float = Pauta.valor(m, i) * (0.65 + m.pessoa(id).talento / 140.0)
			c.add_child(Pecas.pessoa(m, id, jogo, "Em " + Mundo.semanas_txt(Pauta.prazo(m)), Ui.bot("Encomendar · " + m.dinheiro(valor), func(): _feito(Pauta.tratar(m, i, id))), 43.0))
		c.add_child(Ui.bot("Usar meu texto" + ("   ✓" if i.escolhida == -1 else ""), func(): i.escolhida = -1; refaz()))
	for k in i.versoes.size():
		var v: Dictionary = i.versoes[k]
		var folha := Ui.coluna([Pecas.maquina_forte("%s  /  %s" % [v.autor, v.estado], 16, Pecas.TINTA_PAPEL, true), Pecas.maquina(v.texto if v.estado != "Escrevendo" else "Entrega em " + m.data_curta(v.pronta))], 8)
		if v.notas: folha.add_child(Pecas.maquina("Pedido na data da encomenda · " + v.notas))
		if v.estado == "Para ler" and Pauta.livre(i):
			folha.add_child(Ui.linha([Pecas.bot_papel("Escolhida" if i.escolhida == k else "Escolher versão", func(): i.escolhida = k; refaz()), Pecas.bot_papel("Recusar", func(): v.estado = "Recusada"; i.escolhida = -1 if i.escolhida == k else i.escolhida; refaz())]))
		c.add_child(Pecas.folha(folha))
	return c


func _reuniao() -> Control:
	var i := Pauta.atual(m)
	if not Pauta.livre(i): return mestre("pasta", _pastas(), vazio("Selecione uma ideia em pauta", "Um roteiro seu ou uma nova ideia pode entrar em discussão.", Ui.bot("Ir ao caderno", _ir.bind("ideias"), true)), 275)
	var n: int = est.get("plano", 0)
	var c := Ui.coluna([Ui.linha([Ui.cresce(Ui.corta(Ui.tit(i.titulo if i.titulo else "Sem título", 33, OURO))), Ui.bot("Ajustar argumento", _ir.bind("ideias"))])], 11)
	var planos := Ui.linha([], 12)
	var p := {}
	for k in 3:
		var a := Pauta.debater(m, i, k)
		if k == n: p = a
		var b := Ui.coluna([Ui.rot(Diretoria.PLANOS[k], 18, OURO, true), Ui.tit(m.dinheiro(a.total), 31), _obs("%d sem.  ·  %d%% da receita cedida" % [a.semanas, a.cedido * 100]), Ui.separador()], 6)
		for j in 3:
			b.add_child(Ui.linha([Ui.cresce(_obs(["Ruim", "Provável", "Favorável"][j])), Ui.rot(m.dinheiro(a.cenarios[j]), 15, Ui.BOM if a.cenarios[j] >= 0 else Ui.RUIM, true)]))
		b.add_child(_obs("Equilíbrio em " + m.dinheiro(a.equilibrio), AZUL))
		planos.add_child(Ui.cresce(Ui.clicavel(b, muda.bind("plano", k), n == k, 15, Ui.PAINEL2)))
	c.add_child(planos)
	c.add_child(_obs("Estimativas de resultado líquido no lançamento. Modelo com 43%% de repasse médio e incerteza de ±%d%%. O mercado, a contratação e a edição ainda podem mudar tudo." % roundi(p.margem * 100)))
	c.add_child(Ui.tit("Caixa previsto até a estreia", 26, AZUL))
	c.add_child(Grafico.linha([{"nome": "Saldo", "v": p.fluxo, "cor": OURO}], {"alt": 156, "area": true, "fmt": func(v): return m.dinheiro(v), "fmt_x": func(x): return "S%d" % int(x)}))
	c.add_child(_obs("Rodagem %s   ·   Cachês %s   ·   Campanha %s   ·   Saldo antes das receitas %s" % [m.dinheiro(p.bruto), m.dinheiro(p.equipe), m.dinheiro(p.campanha), m.dinheiro(p.saldo)], Ui.TINTA))
	var dir := Ui.coluna([Ui.tit("Pareceres da mesa", 27, AZUL), Ui.escolha(Diretoria.DECISOES, est.get("pergunta", 0), muda.bind("pergunta"), 14, true)], 11)
	for cargo in ["executivo", "financas", "distribuicao"]:
		var a := Diretoria.pessoa(m, cargo)
		var fala := Ui.coluna([Ui.rot(Diretoria.CARGOS[cargo][0], 14, OURO, true), _obs(Pauta.parecer(m, p, cargo, est.get("pergunta", 0)), Ui.TINTA)], 4)
		var linha := Ui.linha([], 10)
		if a: linha.add_child(Retrato.novo(m, a.perfil, 56, 72))
		linha.add_child(Ui.cresce(fala))
		dir.add_child(Ui.painel(linha, 12))
	dir.add_child(_obs("Aprovar abre o desenvolvimento. A autorização para filmar vem depois, com o elenco contratado."))
	dir.add_child(Ui.bot("Aprovar " + String(Diretoria.PLANOS[n]).to_lower(), func():
		var f := Pauta.aprovar(m, i, n)
		if f: jogo.abrir_filme(f.id)
		else: jogo.avisar("Preencha título, premissa e verba. Confira o tratamento escolhido."), true))
	dir.add_child(Ui.fluxo([Ui.bot("Adiar quatro semanas", _destino.bind(i, "Adiar")), Ui.bot("Sair sem decidir", _ir.bind("mesa"))]))
	return Ui.linha([Ui.enche(rola("planos", c), 1.7), Ui.enche(rola("conselho", dir))], 18)


func _contratos() -> Control:
	var fs := m.meus().filter(func(f): return f.fase in ["pos", "pronto", "catalogo"] and not f.get("empresa_anterior", false))
	var c := Ui.coluna([Ui.tit("Mesa de licenças", 29, OURO), _obs("Em pós-produção ou com a cópia pronta, a pré-venda antecipa recursos. A exclusividade compromete também as ofertas globais.")], 10)
	var lado := Ui.coluna([Ui.tit("Contratos e vencimentos", 27, AZUL)], 10)
	if not fs: c.add_child(_obs("Finalize as filmagens para negociar uma obra."))
	else:
		var f := filme_em_foco(fs)
		var controle := Ui.opcoes(fs.map(func(x): return x.titulo), fs.find(f), func(k): jogo.filme_sel = fs[k].id; refaz())
		controle.fit_to_longest_item = false
		c.add_child(controle)
		var proposta := Licencas.restauro(m, f)
		if proposta:
			c.add_child(Ui.bot("Restaurar cópia · %s · %d semanas" % [m.dinheiro(proposta.casa), proposta.semanas], func(): _feito(Licencas.restaurar(m, f))))
			c.add_child(_obs("A nova edição preserva o corte de estreia e pode valorizar as licenças por dois anos."))
		if f.has("restauro"):
			if f.restauro.entregue: c.add_child(Ui.bot("Exibir restauração", func(): TocaTrailer.abre(jogo, f, f.restauro.sessao)))
			else: c.add_child(_obs("Restauração em curso até " + m.data_curta(f.restauro.pronta), AZUL))
		var js := m.valor_janelas(f)
		var isos := ["*"] + Sedes.paises()
		var iso: String = est.get("territorio", "*")
		var prazo: int = est.get("prazo", 52)
		var exc: bool = est.get("exclusiva", true)
		var prazos := [26, 52, 104, 208]
		c.add_child(Ui.opcoes(isos.map(func(a): return "Mundo inteiro" if a == "*" else Banco.pais(a)), isos.find(iso), func(k): muda("territorio", isos[k])))
		c.add_child(Ui.escolha(prazos.map(func(a): return [a, str(a) + " sem."]), prazo, muda.bind("prazo"), 14, true))
		c.add_child(Ui.escolha([[true, "Exclusiva"], [false, "Compartilhada"]], exc, muda.bind("exclusiva")))
		if not js: c.add_child(_obs("Ainda não há proposta de distribuição para esta obra."))
		for k in js:
			var o := Licencas.oferta(m, f, iso, k, prazo, exc)
			if not o: continue
			var b := Ui.bot("Assinar", func(): _feito(Licencas.assinar(m, f, o)))
			b.disabled = o.trava != "" or o.valor <= 0
			var detalhes := Ui.coluna([_obs(o.nome, Ui.TINTA), _obs(o.trava if o.trava else "Até " + m.data_curta(o.fim), Ui.MEDIO if o.trava else Ui.CINZA)])
			c.add_child(Ui.painel(Ui.linha([Ui.cresce(detalhes), Ui.rot(m.dinheiro(o.valor), 17, Ui.BOM, true), b]), 12))
	for n in range(m.diretoria.direitos.size() - 1, -1, -1):
		var o: Dictionary = m.diretoria.direitos[n]
		lado.add_child(Ui.clicavel(Ui.coluna([_obs(o.titulo, Ui.TINTA), _obs("%s · %s · %s" % [o.nome, o.iso if o.iso != "*" else "Mundo", m.dinheiro(o.valor)]), _obs("Expirou" if o.fim < m.semana else "Até " + m.data_curta(o.fim), Ui.MEDIO)]), jogo.abrir_filme.bind(o.filme), false, 12, Ui.PAINEL))
	if not m.diretoria.direitos: lado.add_child(_obs("Os contratos fechados aparecem aqui."))
	return Ui.linha([Ui.enche(rola("ofertas", c)), Ui.enche(rola("direitos", lado))], 24)


func _diario() -> Control:
	var d := m.diretoria
	var filtro := ["Tudo", "Filmes", "Finalistas", "Decisões", "Equipe"]
	var n: int = d.filtros.get("diario", 0)
	var nav := Ui.escolha(filtro, n, func(k): d.filtros.diario = k; refaz(), 14, true)
	var c := Ui.coluna([Ui.linha([Ui.cresce(nav), Ui.bot("Exportar filmes · CSV", _csv)]), _obs("Custo e receita da produtora em dólares da época. Resultado = total recebido menos gastos já pagos, sem projeções."), Ui.separador()], 10)
	if n in [0, 1]:
		for f in m.filmes.values():
			var plano: Dictionary = f.get("plano_inicial", {})
			var bloco := Ui.coluna([Ui.rot(f.titulo, 19, OURO, true, true), _obs("%s · Gastos %s · Bilheteria %s · Recebido %s · Resultado %s" % [Producao.NOME_FASE[f.fase], m.dinheiro(f.gasto), m.dinheiro(f.bilheteria), m.dinheiro(f.receita), m.dinheiro(m.lucro(f))], Ui.TINTA)])
			if plano:
				bloco.add_child(_obs("Plano de %s · %s · %d semanas previstas · %d decorridas até hoje ou até a estreia." % [m.data_curta(plano.s), m.dinheiro(plano.total), plano.semanas, (f.lancado if f.lancado >= 0 else m.semana) - plano.s]))
			c.add_child(Ui.clicavel(bloco, jogo.abrir_filme.bind(f.id), false, 13, Ui.PAINEL))
	if n in [0, 2, 4]:
		for p in d.ex:
			if n == 2 and p.motivo not in ["Finalista", "Prazo vencido"]: continue
			if n == 4 and p.motivo in ["Finalista", "Prazo vencido"]: continue
			c.add_child(_obs("%s   %s  ·  %s  ·  %s   %s" % [m.data_curta(p.semana), p.nome, Diretoria.CARGOS[p.cargo][0], p.motivo, p.plano], AZUL))
	if n in [0, 3, 4]:
		for x in d.historico:
			if n == 4 and x.pessoa == "": continue
			if Ui.cel:
				var txt := Ui.coluna([Ui.linha([Ui.cresce(Ui.rot(x.tipo, 13, AZUL, true)), Ui.rot(m.data_curta(x.s), 13, Ui.CINZA)], 8), _obs(x.texto, Ui.TINTA)], 2)
				c.add_child(Ui.clicavel(txt, jogo.abrir_obra.bind(x.obra), false, 11, Ui.PAINEL) if x.obra else Ui.painel(txt, 11))
				continue
			var linha := Ui.linha([Ui.larg(Ui.rot(m.data_curta(x.s), 15, OURO), 120), Ui.larg(Ui.rot(x.tipo, 15, AZUL), 135), Ui.cresce(_obs(x.texto, Ui.TINTA))])
			if x.obra: linha.add_child(Ui.bot("Obra", jogo.abrir_obra.bind(x.obra)))
			c.add_child(linha)
	if c.get_child_count() == 3: c.add_child(_obs("Nenhum registro para este filtro."))
	return rola("diario", c)


func _csv() -> void:
	var box := FileDialog.new()
	box.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	box.access = FileDialog.ACCESS_FILESYSTEM
	box.add_filter("*.csv", "Tabela de produções")
	box.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	box.current_file = "Filmdom-%d.csv" % m.ano()
	box.file_selected.connect(func(path):
		jogo.avisar("Arquivo exportado." if Licencas.csv(m, path) == OK else "Não foi possível gravar o arquivo.")
		box.queue_free())
	box.canceled.connect(box.queue_free)
	add_child(box)
	box.popup_centered_ratio(0.65)
