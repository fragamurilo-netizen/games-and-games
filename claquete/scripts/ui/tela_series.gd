extends Tela
## Séries: as da casa numa TV da época, com o elenco, os episódios e a audiência; o caderno de criação; e o que o mundo assiste.

const ABAS := [["minhas", "Da casa"], ["criar", "Criar série"], ["tv", "O que passa na TV"]]


func topo() -> Control:
	return abas("aba", ABAS, "minhas" if m.series.size() else "tv")


func monta() -> Control:
	if m.ano() < Series.DESDE:
		var c := Ui.coluna([Televisor.novo(1950, null, 460), Ui.tit("A televisão ainda não chegou", 34), Ui.larg(Ui.rot("As primeiras séries aparecem em %d. Até lá, este prédio guarda antenas e muita esperança." % Series.DESDE, 17, Ui.CINZA, false, true), 460)], 14)
		var x := CenterContainer.new()
		x.add_child(c)
		return Ui.enche(x)
	match est.get("aba", "minhas"):
		"criar": return _criar()
		"tv": return _tv()
	return _minhas()


# ---------------------------------------------------------------- séries da casa

func _minhas() -> Control:
	var ss: Array = m.series.values()
	ss.reverse()
	if ss.is_empty():
		var c := Ui.coluna([Televisor.novo(m.ano(), null, 520), Ui.tit("Nenhuma série no ar", 34), Ui.larg(Ui.rot("Crie uma, monte o elenco, grave o piloto e veja quais canais disputam. A partir daí é uma nota por episódio, toda semana.", 17, Ui.CINZA, false, true), 520), Ui.bot("Criar a primeira série", func(): muda("aba", "criar"); jogo.atualizar(), true)], 14)
		var x := CenterContainer.new()
		x.add_child(c)
		return Ui.enche(x)
	var s: Dictionary = ss[0]
	for x in ss: if x.id == est.get("sel", ""): s = x
	est.sel = s.id
	var lista := Ui.coluna([], 6)
	for x in ss:
		var t := Ui.coluna([Ui.corta(Ui.rot(x.titulo, 15, Ui.TINTA, true)), Ui.corta(Ui.rot(_situacao(x), 13, _cor_fase(x)))], 1)
		t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		Ui.cresce(t)
		var l := Ui.linha([Poster.novo(m, Series.obra(m, x), 44), t], 10)
		if x.temporadas.size(): l.add_child(Ui.selo(x.temporadas[-1].critica, 32))
		lista.add_child(Ui.clicavel(l, func(): est.erase("ep"); est.erase("temp"); est.erase("papel"); muda("sel", x.id), x.id == s.id, 7, Ui.PAINEL))
	return mestre("sel", rola("series", lista), _serie(s), 290)


func _situacao(s: Dictionary) -> String:
	match s.fase:
		"no_ar": return "Temporada %d, episódio %d de %d" % [s.temporada, s.temporadas[-1].aud.size(), _total(s)]
		"producao": return "Gravando a temporada %d" % s.temporada
	return Series.NOME_FASE[s.fase]


func _cor_fase(s: Dictionary) -> Color:
	return {"no_ar": Ui.BOM, "producao": Ui.MEDIO, "piloto": Ui.MEDIO, "desenvolvimento": Ui.RUIM, "decisao": Ui.RUIM, "oferta": Ui.RUIM}.get(s.fase, Ui.CINZA)


static func _total(s: Dictionary) -> int:
	return int(s.eps)


func _serie(s: Dictionary) -> Control:
	var nt: int = clampi(est.get("temp", s.temporadas.size() - 1), 0, maxi(0, s.temporadas.size() - 1))
	var t: Dictionary = s.temporadas[nt] if s.temporadas.size() else {}
	var ep: int = clampi(est.get("ep", t.get("aud", []).size() - 1), 0, maxi(0, t.get("aud", []).size() - 1))
	var tem: bool = t.size() and t.aud.size() > 0
	var gravada: bool = s.fase != "desenvolvimento"
	var tv := Televisor.novo(m.ano0 + int(s.criada) / 52 if not tem else int(t.ano), Series.quadro(m, s, t.get("n", 1), ep, 512) if gravada else null, 450 if size.x < 1500 else 560)
	var leg: String
	if tem: leg = "T%d · %s %d · %s" % [t.n, "capítulo" if s.formato == "novela" else "episódio", ep + 1, Series.nome_ep(s, t.n, ep)]
	else: leg = {"desenvolvimento": "Sem imagem ainda", "piloto": "Gravando o piloto"}.get(s.fase, "Piloto")
	var rodape := Ui.linha([Ui.cresce(Ui.corta(Ui.rot(leg, 16, Ui.TINTA, true)))], 10)
	if tem:
		if t.get("virada", {}).get("em", -1) == ep: rodape.add_child(Ui.etiqueta(Series.VIRADAS[t.virada.tipo][0], Ui.destaque, Ui.ESCURO, 12))
		rodape.add_child(Ui.rot("%s assistiram" % Mundo.gente_txt(t.aud[ep]), 14, Ui.CINZA))
		rodape.add_child(Ui.selo(t.notas[ep], 34))
	var meio := Ui.coluna([tv, rodape], 8)
	Ui.cresce(meio)
	var lado := _elenco(s, t)
	lado.custom_minimum_size.x = 290 if size.x < 1500 else 340
	var fm: Array = Series.FORMATOS[s.formato]
	var cab := Ui.linha([Ui.corta(Ui.tit(s.titulo, 38)), Ui.etiqueta(fm[0]), Ui.etiqueta(Banco.genero(s.genero))], 10)
	if s.get("empresa_anterior", false): cab.add_child(Ui.etiqueta("Empresa anterior"))
	else: cab.add_child(Ui.bot("Cartaz da série", _cartaz.bind(s)))

	var saldo: float = s.receita - s.gasto
	cab.add_child(Ui.rot("Saldo %s%s" % ["+" if saldo > 0 else "", m.dinheiro(saldo)], 15, Ui.BOM if saldo > 0 else Ui.RUIM, true))
	var c := Ui.coluna([cab, Ui.rot(s.premissa, 15, Ui.CINZA, false, true)], 9)
	if m.fundador and (s.fase == "desenvolvimento" or t.get("funcoes", Series.funcoes(s))): c.add_child(_meus_creditos(s, t))
	c.add_child(Ui.linha([meio, lado], 18))
	if s.canal != "":
		c.add_child(Ui.rot("%s  ·  %s por episódio  ·  meta de %s" % [s.canal, m.dinheiro(s.licenca), s.get("meta_canal", "audiência")], 15, Ui.CINZA, false, true))
	if s.temporadas.size():
		c.add_child(_episodios(s, t, nt, ep))
		var medido: int = ep - t.get("estimados", 0)
		if medido < 0:
			c.add_child(Ui.rot("Partida anterior. A média da semana estima a audiência deste capítulo.", 15, Ui.CINZA, false, true))
		elif medido < t.get("conclusao", []).size():
			c.add_child(Ui.rot("Nesse episódio, %d%% chegaram ao fim e %s saíram antes. A audiência do último episódio exibido representa %d%% da estreia." % [roundi(t.conclusao[medido] * 100), Mundo.gente_txt(t.abandono[medido]), roundi(100 * t.retencao)], 15, Ui.CINZA, false, true))
		if t.has("desvio"): c.add_child(Ui.rot("O arco de %s ocupou o espaço do final planejado. O último bloco perde onze pontos." % t.desvio.nome, 15, Ui.MEDIO, false, true))
	if s.fase == "desenvolvimento" and s.has("biblia"): c.add_child(_biblia(s))
	if Series.comprometido(s) > 0.0:
		var resto := Series.parcelas(s)
		c.add_child(Pecas.folha(Pecas.maquina("%s a pagar em %d semanas, com cachês. Próxima parcela de %s." % [m.dinheiro(Series.comprometido(s)), resto.size(), m.dinheiro(resto[0])]), 12))
	c.add_child(_comando(s))
	if s.temporadas.size():
		c.add_child(secao("Audiência", _curva(s, t)))
		c.add_child(_direitos(s))
	return rola("serie", c)


func _usar_cartaz(s: Dictionary, k: String) -> void:
	if k: s.arte_guia = k
	else: s.erase("arte_guia")
	m.salvar()
	jogo._fecha_camada()
	refaz()


func _cartaz(s: Dictionary, lote := 0) -> void:
	var o := Series.obra(m, s)
	var d := Cartaz.dados_obra(m, o)
	var atual: String = s.get("arte_guia", "")
	var guias := Cartaz.AcervoArte.referencias(d, true, m.ano(), lote)
	var texto := "Escolha uma prova para aplicar o cartaz. Abaixo de cada uma está a série que inspirou a arte."
	var provas := Ui.linha([], 9)
	for k in guias:
		var exemplo := o.merged({"arte_guia": k}, true)
		var nome: String = Banco.artes.guias[k][6]
		var rotulo := Ui.rot(nome, 14, Ui.TINTA, k == atual, true)
		rotulo.max_lines_visible = 3
		rotulo.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var cartao := Ui.clicavel(Ui.coluna([Poster.novo(m, exemplo, 118), rotulo], 7), _usar_cartaz.bind(s, k), k == atual, 7, Ui.PAINEL2)
		cartao.tooltip_text = nome
		provas.add_child(cartao)
	if guias.is_empty():
		texto = "A TV ainda não tem referências no acervo deste ano. A arte automática acompanha o gênero da série."
		provas.add_child(Poster.novo(m, o, 118))
	var referencia := "Automática"
	if Banco.artes.get("guias", {}).has(atual): referencia = Banco.artes.guias[atual][6]
	var botoes := Ui.linha([Ui.corta(Ui.rot("Arte atual · " + referencia, 15, Ui.CINZA))], 10)
	if atual: botoes.add_child(Ui.bot("Usar arte automática", _usar_cartaz.bind(s, "")))
	if guias.size() == 6: botoes.add_child(Ui.bot("Outras provas", _cartaz.bind(s, lote + 1)))
	botoes.add_child(Ui.bot("Voltar", jogo._fecha_camada))
	jogo.janela(Ui.coluna([Ui.corta(Ui.tit("Cartaz da série · " + s.titulo, 34)),
		Ui.rot(texto, 16, Ui.CINZA, false, true), provas, botoes], 14), 912, true)


func _trocar_credito(s: Dictionary, produzir: bool, k: int) -> void:
	var mensagem := Series.assumir(m, s, produzir, k)
	if mensagem:
		jogo.avisar(mensagem)
	else:
		est.erase("papel")
		m.salvar()
	refaz()


## Os dois controles são independentes. O papel pode mudar sem perder a produção.
func _meus_creditos(s: Dictionary, t: Dictionary) -> Control:
	var papeis: Array = t.get("papeis", s.papeis)
	var meu := Series.papel_proprio(s)
	var assino := Series.produz(s)
	var painel := Ui.coluna([], 5)
	var foto := Retrato.novo(m, Fundador.ID, 46, 56)
	if s.fase == "desenvolvimento":
		var opcoes := ["Não atuar"]
		for i in s.papeis.size():
			opcoes.append(("Protagonista" if i == 0 else "Elenco") + " · " + s.papeis[i].nome)
		var escolher := Ui.opcoes(opcoes, meu + 1, func(i): _trocar_credito(s, assino, i - 1))
		escolher.fit_to_longest_item = false
		escolher.clip_text = true
		var produzir := Ui.escolha([[true, "Produzir"], [false, "Delegar produção"]], assino, func(v): _trocar_credito(s, v, meu), 14)
		painel.add_child(Ui.linha([Ui.rot("Minha participação", 15, Ui.TINTA, true), produzir, Ui.cresce(escolher)], 12))
		var aviso := Series.impedimento_piloto(m, s)
		var dias := Series.acumulo(s)
		var detalhe := "Escolha um personagem para atuar na série, inclusive se assinar a produção."
		if meu >= 0 or assino:
			detalhe = "Sem cachê adicional. Piloto de 5 semanas e temporada de %d." % Series.prazo(s)
		if dias > 0: detalhe += " Acumular funções acrescenta %s à temporada." % Mundo.semanas_txt(dias)
		painel.add_child(Ui.rot(aviso if aviso else detalhe, 14, Ui.MEDIO if aviso else Ui.CINZA, false, true))
	else:
		var creditos: Array = t.get("funcoes", Series.funcoes(s))
		var ator: int = t.get("ator", meu)
		var nome := "Protagonista" if ator == 0 else "Elenco"
		var detalhe := "   ·   %s" % nome if ator >= 0 and ator < papeis.size() else ""
		painel.add_child(Ui.rot("%s   ·   %s%s" % [m.fundador.nome, " e ".join(creditos), detalhe], 17, Ui.TINTA, true, true))
		var txt := "Créditos do piloto"
		if t: txt = "Temporada %d   ·   %s   ·   %s" % [t.n, t.get("canal", s.canal), m.data_curta(t.get("s", s.get("estreou", s.criada)))]
		elif s.fase == "producao": txt = "Reserva a partir de %s" % m.data_curta(s.get("contrato", {}).get("inicio", m.semana))
		painel.add_child(Ui.rot(txt, 14, Ui.CINZA, false, true))
	return Ui.painel(Ui.linha([foto, Ui.cresce(painel)], 12), 11, Ui.PAINEL2)


func _biblia(s: Dictionary) -> Control:
	var b := Series.biblia(s)
	var c := Ui.coluna([], 9)
	var editar := Ui.bot("Editar a bíblia" if not est.get("escrevendo", false) else "Voltar ao elenco", func(): muda("escrevendo", not est.get("escrevendo", false)))
	if not est.get("escrevendo", false):
		c.add_child(Pecas.folha(Ui.coluna([Pecas.maquina_forte("BÍBLIA DA SÉRIE", 17), Pecas.maquina(b.arco),
			Pecas.maquina("Episódio de risco  ·  %d" % b.risco), Pecas.maquina("Desfecho  ·  " + b.desfecho)], 6), 16))
		c.add_child(editar)
		return c
	c.add_child(editar)
	for k in ["arco", "desfecho"]:
		var texto := TextEdit.new()
		texto.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
		texto.custom_minimum_size.y = 74
		texto.text = b[k]
		texto.text_changed.connect(func(): b[k] = texto.text)
		c.add_child(secao("Arco da temporada" if k == "arco" else "Desfecho planejado", texto))
	c.add_child(secao("Como terminar cada episódio", Ui.escolha([["pergunta", "Deixar uma pergunta"], ["choque", "Guardar uma surpresa"], ["fechado", "Fechar a história"]], b.gancho, func(v): b.gancho = v; refaz(), 14, true)))
	c.add_child(Ui.rot({"pergunta": "O público precisa acompanhar o arco.", "choque": "Impulso na saída do piloto, risco de fadiga no fim.", "fechado": "Mais fácil voltar a assistir perto do desfecho."}[b.gancho], 14, Ui.CINZA, false, true))
	var ep := SpinBox.new()
	ep.min_value = 1
	ep.max_value = s.eps
	ep.value = b.risco
	ep.value_changed.connect(func(x): b.risco = int(x))
	c.add_child(Ui.linha([Ui.rot("Episódio de risco", 15), ep, Ui.cresce(Ui.rot("A crítica pode adorar ou rejeitar a experiência.", 14, Ui.CINZA, false, true))]))
	var orc := Series.orcamento(s)
	var blocos := Ui.coluna([], 5)
	for i in 3:
		var lista := [[0.8, "−20%"], [1.0, "Padrão"], [1.3, "+30%"]]
		blocos.add_child(Ui.linha([Ui.larg(Ui.rot(["Início", "Meio", "Desfecho"][i], 15), 100),
			Ui.escolha(lista, s.blocos[i], func(v): s.blocos[i] = v; refaz(), 13), Ui.rot(m.dinheiro(orc.blocos[i]), 15)]))
	c.add_child(secao("Orçamento por bloco", blocos))
	var autores := Elenco.procurar(m, {"cargo": "roteiro", "lingua": s.lingua, "quantos": 14})
	for id in [s.criacao, b.showrunner] + b.sala:
		if id and id not in autores: autores.push_front(id)
	var sala := Ui.coluna([], 5)
	for id in autores:
		var chefe: bool = id == b.showrunner
		var membro: bool = id in b.sala
		var bt := Ui.bot("Showrunner" if chefe else "Coordenar", func(): Series.convidar_autor(m, s, id, true); refaz())
		bt.disabled = chefe
		var acao := Ui.bot("Retirar" if membro else "Convidar", func(): Series.convidar_autor(m, s, id, false); refaz())
		acao.disabled = chefe or b.sala.size() >= 3 and not membro
		sala.add_child(Ui.linha([Retrato.novo(m, id, 30, 35), Ui.corta(Ui.rot(m.pessoa(id).nome, 15, Ui.BOM if chefe or membro else Ui.TINTA)), bt, acao]))
	c.add_child(secao("Sala de roteiro", sala, Ui.rot("Até três autores a %s cada" % m.dinheiro(s.custo_ep * 0.24), 13, Ui.CINZA)))
	c.add_child(Ui.bot("Salvar a bíblia", func(): m.salvar(); muda("escrevendo", false), true))
	return c


func _direitos(s: Dictionary) -> Control:
	var c := Ui.coluna([], 6)
	if s.has("reprises"): c.add_child(Ui.rot("Reprises contratadas por %s, em 104 parcelas." % m.dinheiro(s.reprises), 15, Ui.CINZA, false, true))
	if s.get("empresa_anterior", false):
		var antiga: Dictionary = m.mercado_vivo.get("casas", {}).get(s.get("casa_origem", ""), {})
		c.add_child(Ui.rot("A venda de %s transferiu os direitos da série. Você ainda pode consultar os episódios e o histórico de audiência." % antiga.get("nome", "sua antiga empresa"), 15, Ui.CINZA, false, true))
		return secao("Direitos da série", c)
	if s.fase == "encerrada" and s.temporadas and not s.has("derivada"):
		var bt := Ui.bot("Desenvolver derivada com %s · %s" % [s.papeis[1].nome, m.dinheiro(m.custo_encomenda(s.criacao) * 0.6)], func():
			var nova := Series.derivada(m, s)
			if nova:
				m.salvar()
				muda("sel", nova.id)
			else: jogo.avisar("O caixa não cobre a criação."))
		c.add_child(bt)
	var destinos := Sedes.paises().filter(func(x): return x != s.get("pais", m.estudio.pais))
	var atual: String = est.get("venda", "US")
	if atual not in destinos: atual = destinos[0]
	var op := Ui.opcoes(destinos.map(func(x): return Banco.pais(x)), destinos.find(atual), func(i): muda("venda", destinos[i]))
	var valor := Series.venda(m, s, atual)
	var botao := Ui.bot("Licenciar por %s" % m.dinheiro(valor) if valor > 0 else "Sem temporada livre", func():
		if Series.exportar(m, s, atual):
			m.salvar()
			jogo.atualizar())
	botao.disabled = valor <= 0
	c.add_child(Ui.fluxo([op, botao, Ui.rot("Exclusividade de dois anos, temporadas concluídas.", 14, Ui.CINZA)], 8))
	for x in s.get("licencas", []).slice(-5):
		c.add_child(Ui.rot("%s  ·  %s  ·  até %s" % [Banco.pais(x.iso), m.dinheiro(x.valor), m.data_curta(x.ate)], 14, Ui.CINZA))
	return secao("Direitos da série", c)


## Fita de episódios da temporada e a curva de audiência.
func _episodios(s: Dictionary, t: Dictionary, nt: int, ep: int) -> Control:
	var fita := Ui.linha([], 6)
	var tot: int = t.get("eps", _total(s) if nt == s.temporadas.size() - 1 else t.aud.size())
	# Rasterizar 120 imagens para abrir um capítulo bloqueava a sala.
	var inicio := clampi(ep - 3, 0, maxi(0, tot - 6))
	for i in range(inicio, mini(tot, inicio + 6)):
		if i >= t.aud.size():
			var v := Ui.painel(Ui.larg(Ui.rot(str(i + 1), 15, Ui.APAGADO), 24), 8)
			fita.add_child(v)
			continue
		var q := TextureRect.new()
		q.texture = Series.quadro(m, s, t.n, i, 256)
		q.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		q.custom_minimum_size = Vector2(128, 72)
		var c := Ui.coluna([q, Ui.linha([Ui.corta(Ui.rot("%d. %s" % [i + 1, Series.nome_ep(s, t.n, i)], 12, Ui.TINTA)), Ui.rot(str(int(t.notas[i])), 14, Ui.cor_nota(t.notas[i]), true)], 4)], 3)
		c.custom_minimum_size.x = 128
		fita.add_child(Ui.clicavel(c, func(): muda("ep", i), i == ep, 4, Ui.PAINEL))
	var r := ScrollContainer.new()
	r.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	r.set_meta("nome", "fita")
	r.custom_minimum_size.y = 118
	r.add_child(fita)
	var temps: Control = Ui.linha([], 4)
	if s.temporadas.size() > 1:
		temps = Ui.escolha(s.temporadas.map(func(x): return [x.n - 1, "T%d" % x.n]), nt, func(v): est.erase("ep"); muda("temp", v), 13)
	var busca := Ui.linha([], 5)
	if t.aud.size() > 6:
		var salto := Ui.opcoes(range(t.aud.size()).map(func(i): return "%d · %s" % [i + 1, Series.nome_ep(s, t.n, i)]), ep, func(i): muda("ep", i))
		busca.add_child(salto)
	busca.add_child(temps)
	return secao("Episódios", r, busca)


func _curva(s: Dictionary, t: Dictionary) -> Control:
	if t.aud.size() > 1:
		var v := []
		for x in s.temporadas.slice(-4):
			if x.aud.size(): v.append({"nome": "Temporada %d" % x.n, "v": range(x.aud.size()).map(func(i): return [i + 1, x.aud[i]])})
		return Grafico.linha(v, {"alt": 170, "min": 0, "fmt": func(y): return Mundo.gente_txt(y), "fmt_x": func(y): return "ep. %d" % int(y)})
	return Ui.rot("A curva aparece no segundo episódio.", 14, Ui.CINZA)


# ---------------------------------------------------------------- elenco

func _elenco(s: Dictionary, t: Dictionary) -> Control:
	var k: int = est.get("papel", -1)
	var pode: bool = s.fase == "desenvolvimento"
	if k >= 0 and k < s.papeis.size() and pode: return _escolher(s, k)
	var c := Ui.coluna([], 5)
	var papeis: Array = t.get("papeis", s.papeis)
	for i in papeis.size():
		var p: Dictionary = papeis[i]
		var foto: Control
		if p.ator != "": foto = Retrato.novo(m, p.ator, 50, 60)
		else:
			foto = CenterContainer.new()
			foto.custom_minimum_size = Vector2(50, 60)
			foto.add_child(Icone.no("mais", 26, Ui.AMARELO))
		var tx := Ui.coluna([Ui.corta(Ui.rot(p.nome, 15, Ui.TINTA, true)), Ui.corta(Ui.rot(m.pessoa(p.ator).nome if p.ator else "%s, %d a %d anos" % [{"F": "Mulher", "M": "Homem"}.get(p.sexo, "Qualquer pessoa"), p.idade_min, p.idade_max], 13, Ui.CINZA if p.ator else Ui.AMARELO))], 0)
		if p.ator == Fundador.ID: tx.add_child(Ui.rot("Meu papel · Sem cachê", 13, Ui.destaque, true))
		elif p.ator: tx.add_child(Ui.rot("%s por temporada" % m.dinheiro(p.cache), 12, Ui.APAGADO))
		tx.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		Ui.cresce(tx)
		c.add_child(Ui.clicavel(Ui.linha([foto, tx], 10), func():
			if pode: muda("papel", i)
			elif p.ator: jogo.abrir_pessoa(p.ator), false, 5, Ui.PAINEL))
	var extra: Control = null
	if pode and s.papeis.any(func(p): return p.ator == ""): extra = Ui.bot("Escalar todos", func(): Series.escalar(m, s); jogo.atualizar())
	var criou := m.pessoa(s.criacao)
	if criou: c.add_child(Ui.clicavel(Ui.linha([Icone.no("lapis", 18, Ui.CINZA), Ui.rot("Criação de %s" % criou.nome, 14, Ui.CINZA)], 8), jogo.abrir_pessoa.bind(s.criacao), false, 6))
	return secao("Elenco", c, extra)


func _escolher(s: Dictionary, k: int) -> Control:
	var p: Dictionary = s.papeis[k]
	var f := Series.como_filme(m, s)
	var c := Ui.coluna([Ui.rot("%s, %d a %d anos. %s." % [{"F": "Mulher", "M": "Homem"}.get(p.sexo, "Qualquer pessoa"), p.idade_min, p.idade_max, ", ".join(p.tracos.map(func(t): return Banco.roteiros.tracos[t].nome))], 14, Ui.CINZA, false, true)], 4)
	var l := Ui.coluna([], 3)
	if m.fundador:
		var ja: bool = p.ator == Fundador.ID
		c.add_child(Ui.bot("Deixar o papel" if ja else "Assumir o papel", _trocar_credito.bind(s, Series.produz(s), -1 if ja else k)))
		if not ja and not Series.produz(s) and m.fundador.gestao == "direta":
			c.add_child(Ui.bot("Produzir e atuar", _trocar_credito.bind(s, true, k)))
	for x in Elenco.sugerir(m, f, "p%d" % k, 14):
		var id: String = x[0]
		if s.papeis.any(func(q): return q.ator == id) and p.ator != id: continue
		var cache := Series.cache_temporada(m, s, k, id)
		l.add_child(Pecas.pessoa(m, id, jogo, "%s por temporada" % m.dinheiro(cache), Ui.selo(x[1], 34), 40.0, p.ator == id, func():
			if p.ator == Fundador.ID: Series.assumir(m, s, Series.produz(s), -1)
			p.ator = id
			p.cache = cache
			m.mexe(id)
			est.papel = -1
			for i in s.papeis.size(): if s.papeis[i].ator == "": est.papel = i; break
			jogo.atualizar()))
	var lista := rola("sugestoes", l)
	lista.custom_minimum_size.y = 205
	c.add_child(Ui.enche(lista))
	return secao(p.nome, c, Ui.bot("Voltar", func(): muda("papel", -1)))


# ---------------------------------------------------------------- o que dá para fazer agora

func _comando(s: Dictionary) -> Control:
	match s.fase:
		"desenvolvimento":
			var custo: float = s.custo_ep * 2.0
			var falta: int = s.papeis.filter(func(p): return p.ator == "").size()
			var veto := Series.impedimento_piloto(m, s)
			var b := Ui.bot("Gravar o piloto, %s" % m.dinheiro(custo), func():
				if Series.gravar_piloto(m, s): m.salvar()
				else: jogo.avisar("Verifique elenco, agenda e caixa.")
				jogo.atualizar(), true)
			b.disabled = falta > 0 or custo > m.estudio.caixa or veto != ""
			var aviso := "Falta escalar %d papel%s." % [falta, "" if falta == 1 else "s"] if falta else ("O caixa não cobre o piloto." if custo > m.estudio.caixa else "Cinco semanas de gravação, e os canais fazem fila ou fogem.")
			aviso = veto if veto else aviso.replace("papels", "papéis")
			var custo_total: float = Series.orcamento(s).total
			return Ui.coluna([_ajustes(s), Ui.rot("Se o canal comprar, a temporada custará %s com cachês." % m.dinheiro(custo_total), 15, Ui.CINZA),
				Ui.linha([b, Ui.rot(aviso, 15, Ui.CINZA, false, true)], 14)], 12)
		"no_ar": return _viradas(s)
		"producao", "piloto":
			if s.fase == "producao" and s.get("contrato", {}).get("inicio", 0) > m.semana:
				return Ui.rot("Agenda reservada a partir de %s. A primeira parcela vence após a primeira semana gravada." % m.data_curta(s.contrato.inicio), 16, Ui.MEDIO, true, true)
			var prazo := 5.0 if s.fase == "piloto" else float(Series.contrato(s).prazo)
			return Ui.painel(Ui.coluna([Ui.rot("%s: semana %d de %d" % [Series.NOME_FASE[s.fase], s.semana_fase, int(prazo)], 15, Ui.TINTA, true), Ui.barra(s.semana_fase / prazo * 100.0, Ui.MEDIO, 9)], 6), 14)
		"decisao": return _ajustes(s)
	return Ui.espaco(1)


func _ajustes(s: Dictionary) -> Control:
	var c := Ui.linha([], 10)
	for r in Series.RUMOS:
		var b := Ui.clicavel(Ui.coluna([Ui.rot(Series.RUMOS[r][0], 15, Ui.TINTA, true), Ui.rot(Series.RUMOS[r][1], 13, Ui.CINZA, false, true)], 2), func(): Series.ajustar(m, s, "rumo", r); refaz(), s.rumo == r, 10, Ui.PAINEL2)
		Ui.cresce(b)
		c.add_child(b)
	var col := Ui.coluna([c], 10)
	if m.ano() >= 2013 and s.formato in ["curta", "minisserie"]:
		col.add_child(Ui.escolha([[false, "Um episódio por semana"], [true, "Tudo de uma vez"]], s.get("maratona", false), func(v): Series.ajustar(m, s, "maratona", v); refaz(), 14))
	return secao("Como contar a temporada", col)


func _viradas(s: Dictionary) -> Control:
	var g := Ui.linha([], 8)
	for k in Series.VIRADAS:
		var v: Array = Series.VIRADAS[k]
		var nao := Series.impede_virada(m, s, k)
		var c := Ui.coluna([Ui.rot(v[0], 15, Ui.TINTA if nao == "" else Ui.APAGADO, true), Ui.rot(v[1] if nao == "" else nao, 13, Ui.CINZA if nao == "" else Ui.APAGADO, false, true)], 3)
		if k == "visita" and nao == "":
			var q := Series.convidado(m, s)
			c.add_child(Ui.linha([Retrato.novo(m, q[0], 34, 40), Ui.coluna([Ui.corta(Ui.rot(m.pessoa(q[0]).nome, 13, Ui.TINTA, true)), Ui.rot(m.dinheiro(q[1]), 13, Ui.MEDIO)], 0)], 8))
		var b := Ui.clicavel(c, func(): if Series.impede_virada(m, s, k) == "": jogo.avisar(Series.virar(m, s, k)); jogo.atualizar(), false, 10, Ui.PAINEL2 if nao == "" else Ui.PAINEL)
		Ui.cresce(b)
		g.add_child(b)
	var c := Ui.coluna([g])
	var t: Dictionary = s.temporadas[-1]
	if t.has("destaque") and not t.has("desvio") and Series.comprometido(s) > 0:
		c.add_child(Ui.rot("A plateia quer mais cenas de %s. A trama atrai público agora, mas tira tempo do desfecho." % t.destaque.nome, 15, Ui.MEDIO, false, true))
		c.add_child(Ui.bot("Ampliar o papel · %s" % m.dinheiro(s.custo_ep * 0.34), func():
			if Series.abrir_espaco(m, s): m.salvar(); jogo.atualizar()
			else: jogo.avisar("Sem tempo ou caixa para a mudança.")))
	return secao("Virada na trama", c, Ui.rot("Uma por temporada, vale no próximo episódio", 13, Ui.CINZA))


# ---------------------------------------------------------------- criar

func _criar() -> Control:
	var o: Dictionary = est.get_or_add("nova", {"formato": "semanal", "genero": "drama", "genero2": "", "titulo": "", "criacao": "", "verba": 1.0})
	var formatos := Ui.grade(3, [], 8)
	for k in Series.FORMATOS:
		var f: Array = Series.FORMATOS[k]
		var ja: bool = m.ano() >= int(f[2])
		if not ja and o.formato == k: o.formato = "semanal"
		var c := Ui.coluna([Ui.rot(f[0], 16, Ui.TINTA if ja else Ui.APAGADO, true), Ui.rot("%d episódios" % f[1] if ja else "A partir de %d" % f[2], 13, Ui.CINZA if ja else Ui.APAGADO),
			Ui.rot({"semanal": "Fica anos no ar e rende muita reprise.", "curta": "Mais cara por episódio, crítica mais atenta.", "minisserie": "Começa, termina e concorre a tudo.", "novela": "Seis capítulos semanais e gravação com a novela no ar.", "dorama": "Dois capítulos semanais e final fechado.", "antologia": "Cada história traz novos espectadores.", "inteira": "Estreia completa. O canal mede a retenção."}[k], 13, Ui.CINZA if ja else Ui.APAGADO, false, true)], 2)
		var b := Ui.clicavel(c, func(): if ja: o.formato = k; refaz(), o.formato == k, 11, Ui.PAINEL2 if ja else Ui.PAINEL)
		Ui.cresce(b)
		formatos.add_child(b)
	var gens := Ui.fluxo([], 6)
	for g in Banco.generos:
		var b := Ui.bot(Banco.genero(g), func():
			if o.genero == g: return
			if o.genero2 == g: o.genero2 = ""
			o.genero = g
			refaz())
		Ui.marca(b, o.genero == g)
		gens.add_child(b)
	var gens2 := Ui.opcoes(["Sem segundo gênero"] + Banco.generos.keys().filter(func(g): return g != o.genero).map(func(g): return "com %s" % Banco.genero(g).to_lower()), 0, func(_n): pass)
	var ks: Array = [""] + Banco.generos.keys().filter(func(g): return g != o.genero)
	gens2.select(maxi(0, ks.find(o.genero2)))
	gens2.item_selected.connect(func(n): o.genero2 = ks[n]; refaz())
	var nome := LineEdit.new()
	nome.placeholder_text = "Título (em branco, a sala de roteiro escolhe)"
	nome.text = o.titulo
	nome.max_length = 40
	nome.text_changed.connect(func(v): o.titulo = v)
	var autores := Elenco.procurar(m, {"cargo": "roteiro", "ordem": "fama", "quantos": 60, "pais": m.estudio.pais if est.get("autores", "casa") == "casa" else ""})
	if o.criacao not in autores and autores.size(): o.criacao = autores[mini(4, autores.size() - 1)]
	var ga := Ui.grade(3, [], 6)
	for id in autores.slice(0, 18):
		var tal := m.pessoa(id).talento as int
		var b := Pecas.pessoa(m, id, jogo, "%s pela criação" % m.dinheiro(m.custo_encomenda(id) * 0.6), Ui.selo(tal, 32), 40.0, o.criacao == id, func(): o.criacao = id; refaz())
		Ui.cresce(b)
		ga.add_child(b)
	var custo := Series.custo_episodio(m, o.genero, o.formato, o.verba)
	var eps: int = Series.FORMATOS[o.formato][1]
	var preco: float = m.custo_encomenda(o.criacao) * 0.6
	var verba := Pecas.ajuste("Verba por episódio", o.verba, 0.4, 2.5, 0.1, func(v): return m.dinheiro(Series.custo_episodio(m, o.genero, o.formato, v)), func(v): o.verba = v, func(): refaz.call_deferred(), 170.0)
	var bt := Ui.bot("Encomendar a série", func():
		if preco > m.estudio.caixa: return
		var s := Series.criar(m, o)
		m.noticia("serie", "%s começa a desenvolver %s." % [m.estudio.nome, s.titulo], s.id)
		for k in ["nova", "papel", "ep", "temp", "escrevendo"]: est.erase(k)
		m.salvar()
		est.sel = s.id
		est.aba = "minhas"
		jogo.atualizar(), true)
	bt.disabled = preco > m.estudio.caixa
	var P := Pecas
	var folha := P.folha(Ui.coluna([P.maquina_forte("PROPOSTA DE SÉRIE", 22), P.maquina("%s, %s%s" % [Series.FORMATOS[o.formato][0], Banco.genero(o.genero).to_lower(), " com " + Banco.genero(o.genero2).to_lower() if o.genero2 else ""], 16), Ui.espaco(4),
		P.maquina("Criação: %s" % m.pessoa(o.criacao).get("nome", "ninguém"), 16), P.maquina("Contrato de criação: %s" % m.dinheiro(preco), 16), P.maquina("Piloto: %s" % m.dinheiro(custo * 2.0), 16), P.maquina("Temporada de %d episódios: %s, mais elenco" % [eps, m.dinheiro(custo * eps)], 16),
		Ui.espaco(4), P.maquina("O canal paga uma licença por episódio. Quanto melhor o piloto, maior a oferta.", 14, P.CINZA_PAPEL)], 5), 24)
	var dir := Ui.coluna([Televisor.novo(m.ano(), null, 380), folha], 14)
	if m.fundador:
		var modelos := [["Escolher no elenco", false, -1], ["Só atuar", false, 0]]
		if m.fundador.gestao == "direta":
			modelos.append_array([["Só produzir", true, -1], ["Produzir e protagonizar", true, 0], ["Produzir e atuar em outro papel", true, 1]])
		var atual := 0
		for i in modelos.size():
			if modelos[i][1] == o.get("produzir", false) and modelos[i][2] == o.get("papel_proprio", -1): atual = i
		var opcao := Ui.opcoes(modelos.map(func(x): return x[0]), atual, func(i):
			o.produzir = modelos[i][1]
			o.papel_proprio = modelos[i][2]
			refaz())
		opcao.fit_to_longest_item = false
		opcao.clip_text = true
		dir.add_child(secao("Minha participação", Ui.coluna([opcao, Ui.rot("Você pode trocar de papel antes de gravar o piloto.", 14, Ui.CINZA, false, true)], 6)))
	dir.add_child(bt)
	var esq := Ui.coluna([secao("Formato", formatos), secao("Gênero", gens, gens2), Ui.linha([Ui.cresce(nome)]), verba,
		secao("Quem cria", ga, Ui.escolha([["casa", "Do país"], ["mundo", "Do mundo"]], est.get("autores", "casa"), func(v): muda("autores", v), 13))], 14)
	return Ui.linha([Ui.enche(rola("criar", esq)), lateral(rola("proposta", dir), 420)], 22)


# ---------------------------------------------------------------- o que passa na TV

func _tv() -> Control:
	var casa: bool = est.get("onde", "mundo") == "casa"
	var v := Series.parada(m, 40, m.estudio.pais if casa else "")
	var topo_: float = v[0][1] if v.size() else 1.0
	var g := Ui.coluna([], 4)
	for i in v.size():
		var o: Dictionary = v[i][0]
		var barra := Control.new()
		barra.custom_minimum_size = Vector2(120, 14)
		barra.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var k: float = v[i][1] / topo_
		var meu: bool = v[i][2]
		barra.draw.connect(func():
			barra.draw_style_box(Ui.caixa(Ui.CAMPO, 3), Rect2(0, 1, barra.size.x, 12))
			barra.draw_style_box(Ui.caixa(Ui.AMARELO if meu else Grafico.SERIE[0], 3), Rect2(0, 1, maxf(4, barra.size.x * k), 12)))
		var tx := Ui.coluna([Ui.corta(Ui.rot(o.titulo, 16, Ui.AMARELO if meu else Ui.TINTA, true)), Ui.linha([Bandeira.no(o.pais, 11), Ui.corta(Ui.rot("%s%s, desde %d" % [Banco.genero(o.genero).to_lower(), ", " + o.estudio if o.estudio and not String(o.estudio).begins_with("Q") else "", o.ano], 13, Ui.CINZA))], 6)], 0)
		tx.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		Ui.cresce(tx)
		Ui.cresce(barra)
		if Ui.cel:
			tx.add_child(Ui.barra(k * 100.0, Ui.AMARELO if meu else Grafico.SERIE[0], 5))
			barra.free()
			g.add_child(Ui.como_esta(Ui.clicavel(Ui.linha([Ui.larg(Ui.tit(str(i + 1), 24, Ui.destaque.lightened(0.3)), 24), Poster.novo(m, o, 36), tx, Ui.larg(Ui.ao_lado(Ui.rot(Mundo.gente_txt(v[i][1]), 14, Ui.TINTA, true)), 78)], 9), jogo.abrir_obra.bind(o.id), false, 5, Ui.PAINEL)))
			continue
		g.add_child(Ui.clicavel(Ui.linha([Ui.larg(Ui.tit(str(i + 1), 26, Ui.destaque.lightened(0.3)), 30), Poster.novo(m, o, 34), tx, barra, Ui.larg(Ui.ao_lado(Ui.rot(Mundo.gente_txt(v[i][1]), 14, Ui.TINTA, true)), 74)], 12), jogo.abrir_obra.bind(o.id), false, 5, Ui.PAINEL))
	var cs := Series.canais(m)
	var lc := Ui.coluna([], 6)
	for c in cs: lc.add_child(Ui.linha([Icone.no("tv", 18, Ui.destaque.lightened(0.2)), Ui.cresce(Ui.corta(Ui.rot(c.nome, 15, Ui.TINTA, true))), Ui.rot("alcance", 12, Ui.APAGADO), Ui.larg(Ui.barra(c.alcance * 100.0, Ui.destaque, 6), 80)], 8))
	var novas := Series.no_ar(m, m.ano()).filter(func(o): return o.ano == m.ano())
	novas.sort_custom(func(a, b): return a.audiencia > b.audiencia)
	var ln := Ui.fluxo([], 8)
	for o in novas.slice(0, 12):
		var b := Ui.clicavel(Poster.novo(m, o, 84), jogo.abrir_obra.bind(o.id), false, 3)
		b.tooltip_text = "%s, %s" % [o.titulo, Banco.pais(o.pais)]
		ln.add_child(b)
	var dir := Ui.coluna([secao("Estreias de %d" % m.ano(), ln if novas.size() else Ui.rot("Nenhuma estreia registrada.", 14, Ui.CINZA)), secao("Canais que compram séries", Ui.painel(lc, 14))], 16)
	return Ui.linha([Ui.enche(secao("Audiência da semana", rola("parada", g), Ui.escolha([["mundo", "Mundo"], ["casa", Banco.pais(m.estudio.pais)]], est.get("onde", "mundo"), func(x): muda("onde", x), 13))), lateral(rola("tvlado", dir), 420)], 20)
