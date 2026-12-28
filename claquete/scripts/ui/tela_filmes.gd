extends HBoxContainer

var jogo
var m: Mundo
var f: Dictionary
static var plano := {}


func _ready() -> void:
	add_theme_constant_override("separation", 18)
	var meus := m.meus().filter(func(x): return x.fase != "cancelado")
	meus.reverse()
	if meus.is_empty():
		add_child(Ui.painel(Ui.coluna([Ui.tit("Nenhum filme ainda"), Ui.rot("Todo filme começa por um roteiro.", 16, Ui.CINZA), Ui.linha([Ui.bot("Ver roteiros", func(): jogo.ir("roteiros"), true)])]), 26))
		return
	if not meus.any(func(x): return x.id == jogo.filme_sel):
		jogo.filme_sel = meus[0].id
	f = m.filmes[jogo.filme_sel]
	var lista := Ui.coluna([], 2)
	for x in meus:
		lista.add_child(Ui.clicavel(Ui.linha([Poster.novo(m, x, 40), Ui.cresce(Ui.coluna([Ui.corta(Ui.rot(x.titulo, 16, Ui.TINTA, true)), Ui.rot(Producao.NOME_FASE[x.fase], 14, Ui.CINZA)], 1))]), jogo.abrir_filme.bind(x.id), x.id == f.id))
	var pl := Ui.painel(Ui.rola(lista), 10)
	pl.custom_minimum_size.x = 270
	add_child(pl)
	var det := Ui.coluna([], 16)
	det.add_child(_cabeca())
	match f.fase:
		"desenvolvimento": _desenvolvimento(det)
		"pre", "filmagem", "pos": _producao(det)
		"pronto": _lancamento(det)
		_: _resultado(det)
	add_child(Ui.enche(Ui.painel(Ui.rola(det), 22)))


func _cabeca() -> Control:
	var gen: String = Banco.genero(f.genero) + (" e " + Banco.genero(f.genero2).to_lower() if f.genero2 else "")
	var c := Ui.coluna([Ui.tit(f.titulo, 48), Ui.rot("%s. %s." % [gen, Producao.NOME_FASE[f.fase]], 16, Color(Banco.generos[f.genero].cor).darkened(0.25), true), Ui.rot(f.enredo, 16, Ui.TINTA, false, true)], 4)
	c.add_child(Ui.rot("Gasto até agora: %s. Receita: %s." % [m.dinheiro(f.gasto), m.dinheiro(f.receita)], 15, Ui.CINZA))
	return Ui.linha([Poster.novo(m, f, 130), Ui.cresce(c)], 20)


func _acao(txt: String, fn: Callable) -> Callable:
	return func():
		fn.call()
		m.salvar()
		jogo.avisar(txt)
		jogo.atualizar()


func _desenvolvimento(d: VBoxContainer) -> void:
	var espera: int = int(f.get("reescrita_ate", 0)) - m.semana
	var br := Ui.bot("Reescrever por " + m.dinheiro(m.custo_reescrita(f)), _acao("O roteiro voltou para a mesa.", func(): m.reescrever(f)))
	br.disabled = f.get("reescritas", 0) >= 3 or espera > 0 or m.custo_reescrita(f) > m.estudio.caixa
	br.tooltip_text = "Até três reescritas, cada uma com três semanas."
	d.add_child(Ui.linha([Ui.cresce(Ui.medidor("Leitura do roteiro", f.leitura)), Ui.rot("Pronto em %d semana(s)" % espera if espera > 0 else "Reescritas: %d de 3" % f.get("reescritas", 0), 15, Ui.CINZA), br], 18))
	d.add_child(Ui.separador())
	d.add_child(Ui.tit("Equipe e elenco", 30))
	d.add_child(_vaga("Direção", "", f.diretor, f.dir_cache, f.dir_pct, -1))
	for i in f.papeis.size():
		var p: Dictionary = f.papeis[i]
		var det := "%s, %s, %d a %d anos" % [p.tipo.capitalize(), "homem" if p.sexo == "M" else "mulher", p.idade_min, p.idade_max]
		if p.get("anterior", "") != "":
			det += ". No filme anterior: " + m.pessoa(p.anterior).nome
		d.add_child(_vaga(p.nome, det, p.ator, p.cache, p.pct, i))
	d.add_child(Ui.separador())
	d.add_child(Ui.tit("Orçamento", 30))
	var ref: float = Banco.generos[f.genero].orc
	var resumo := Ui.rot("", 15, Ui.CINZA, false, true)
	var val := Ui.rot("", 18, Ui.TINTA, true)
	val.custom_minimum_size.x = 130
	var s := HSlider.new()
	s.min_value = 0.0; s.max_value = 1.0; s.step = 0.002
	# Escala logarítmica: dá precisão tanto a US$ 1 milhão quanto a US$ 250 milhões.
	s.value = log(f.orcamento / 0.5) / log(500.0)
	Ui.cresce(s)
	s.size_flags_vertical = SIZE_SHRINK_CENTER
	var ver := func():
		val.text = m.dinheiro(f.orcamento)
		resumo.text = "Filmes deste gênero costumam custar %s sem o elenco. Custo total previsto: %s, com %s de cachês. Percentual cedido: %s%% da receita das salas." % [m.dinheiro(ref), m.dinheiro(Producao.custo_total(f)), m.dinheiro(Producao.custo_elenco(f)), str(Producao.percentual(f)).replace(".", ",")]
	s.value_changed.connect(func(v): f.orcamento = snappedf(0.5 * pow(500.0, v), 0.1); ver.call())
	ver.call()
	d.add_child(Ui.linha([val, s]))
	d.add_child(resumo)
	d.add_child(Ui.tit("Para onde vai a verba", 24))
	var nomes := {"cenarios": "Cenários e figurino", "efeitos": "Efeitos visuais", "fotografia": "Fotografia", "musica": "Música e som", "acao": "Dublês e ação"}
	var linhas := {}
	var redes := Ui.coluna([], 4)
	var pinta := func():
		for k in linhas:
			linhas[k][0].set_value_no_signal(f.alocacao[k] * 100)
			linhas[k][1].text = "%d%%" % roundi(f.alocacao[k] * 100)
	for k in nomes:
		var sl := HSlider.new()
		sl.max_value = 90
		Ui.cresce(sl)
		sl.size_flags_vertical = SIZE_SHRINK_CENTER
		var n := Ui.rot(nomes[k], 15)
		n.custom_minimum_size.x = 190
		var v := Ui.rot("", 15, Ui.TINTA, true)
		v.custom_minimum_size.x = 48
		linhas[k] = [sl, v]
		sl.value_changed.connect(func(x): _ratear(k, x / 100.0); pinta.call())
		redes.add_child(Ui.linha([n, sl, v]))
	pinta.call()
	d.add_child(redes)
	d.add_child(Ui.linha([Ui.bot("Usar o padrão do gênero", _acao("Verba dividida pelo padrão do gênero.", func(): f.alocacao = Banco.generos[f.genero].pesos.duplicate()))]))
	d.add_child(Ui.separador())
	var falta := m.motivo_sem_sinal(f)
	var go := Ui.bot("Dar sinal verde", _acao("Sinal verde. A pré-produção começou.", func(): m.sinal_verde(f)), true)
	go.disabled = falta != ""
	d.add_child(Ui.linha([go, Ui.bot("Abandonar o projeto", _acao("Projeto abandonado.", func(): m.cancelar(f))), Ui.rot(falta if falta else "O gasto sai aos poucos, semana a semana.", 15, Ui.RUIM if falta else Ui.CINZA, false, true)]))


## Mexer numa fatia empurra as outras na mesma proporção, e a soma fica sempre em 100%.
func _ratear(k: String, v: float) -> void:
	var resto := 0.0
	for o in f.alocacao:
		if o != k: resto += f.alocacao[o]
	for o in f.alocacao:
		if o != k: f.alocacao[o] = (f.alocacao[o] / resto if resto > 0.001 else 0.25) * (1.0 - v)
	f.alocacao[k] = v


func _vaga(nome: String, det: String, id: String, cache: float, pct: float, i: int) -> Control:
	var esq := Ui.coluna([Ui.rot(nome, 17, Ui.TINTA, true)], 1)
	if det: esq.add_child(Ui.rot(det, 14, Ui.CINZA, false, true))
	esq.custom_minimum_size.x = 260
	if id == "":
		return Ui.linha([Ui.cresce(esq), Ui.bot("Escolher " + ("direção" if i < 0 else "ator" if f.papeis[i].sexo == "M" else "atriz"), jogo.escalar.bind(f.id, i))])
	var p := m.pessoa(id)
	var enc := Elenco.encaixe(m, id, f, f.papeis[i]) if i >= 0 else Elenco.encaixe_direcao(m, id, f)
	var trato := m.dinheiro(cache) + (" e %s%%" % str(pct).replace(".", ",") if pct > 0 else "")
	var l := Ui.linha([Ui.cresce(esq), Retrato.novo(p, 40), Ui.cresce(Ui.coluna([Ui.rot(p.nome, 16, Ui.TINTA, true), Ui.rot("Encaixe %d. %s" % [enc, trato], 14, Ui.CINZA)], 1))])
	if f.fase == "desenvolvimento":
		var b := Ui.bot("Dispensar", _acao("Contrato desfeito.", func(): m.dispensar(f, i)))
		b.tooltip_text = "Multa de 10% do cachê"
		l.add_child(b)
	return l


func _producao(d: VBoxContainer) -> void:
	for n in Producao.FASES:
		var i := Producao.FASES.find(n)
		var j := Producao.FASES.find(f.fase)
		var pct: float = 100.0 if i < j else (0.0 if i > j else 100.0 * f.semana_fase / float(f.prazo[n]))
		var b := ProgressBar.new()
		b.value = pct
		b.show_percentage = false
		b.custom_minimum_size.y = 14
		b.size_flags_vertical = SIZE_SHRINK_CENTER
		Ui.cresce(b)
		var r := Ui.rot(Producao.NOME_FASE[n], 16, Ui.TINTA, i == j)
		r.custom_minimum_size.x = 150
		d.add_child(Ui.linha([r, b, Ui.rot("%d semanas" % f.prazo[n], 15, Ui.CINZA)]))
	d.add_child(Ui.separador())
	_equipe(d)
	d.add_child(Ui.linha([Ui.bot("Cancelar a produção", _acao("Produção cancelada. O dinheiro gasto não volta.", func(): m.cancelar(f)))]))


func _equipe(d: VBoxContainer) -> void:
	d.add_child(Ui.tit("Equipe e elenco", 30))
	d.add_child(_vaga("Direção", "", f.diretor, f.dir_cache, f.dir_pct, -1))
	for i in f.papeis.size():
		d.add_child(_vaga(f.papeis[i].nome, f.papeis[i].tipo.capitalize(), f.papeis[i].ator, f.papeis[i].cache, f.papeis[i].pct, i))


func _lancamento(d: VBoxContainer) -> void:
	if f.data >= 0:
		d.add_child(Ui.tit("Estreia em " + m.data_txt(f.data), 32))
		d.add_child(Ui.rot("%s, com %s de campanha." % [Banco.mercado.estreias[f.estreia].nome, m.dinheiro(f.marketing.values().reduce(func(a, b): return a + b, 0.0))], 16, Ui.CINZA))
		_equipe(d)
		return
	d.add_child(Ui.tit("Sessão de teste", 30))
	if f.testado:
		d.add_child(Ui.medidor("Público do teste", f.teste.publico))
		d.add_child(Ui.medidor("Crítica convidada", f.teste.critica))
		var b := Ui.bot("Refilmar cenas por " + m.dinheiro(m.custo_refilmar(f)), _acao("Refilmagem feita. O filme pode estrear daqui a quatro semanas.", func(): m.refilmar(f)))
		b.disabled = f.refilmou or m.custo_refilmar(f) > m.estudio.caixa
		d.add_child(Ui.linha([b, Ui.rot("Já refilmado." if f.refilmou else "Costuma ajudar, mas não é garantia. Só pode uma vez.", 15, Ui.CINZA)]))
	else:
		d.add_child(Ui.linha([Ui.bot("Fazer sessão por " + m.dinheiro(0.15), _acao("A plateia de teste respondeu.", func(): m.testar_publico(f))), Ui.rot("Mostra uma estimativa de como o filme será recebido.", 15, Ui.CINZA)]))
	d.add_child(Ui.separador())
	d.add_child(Ui.tit("Plano de lançamento", 30))
	if plano.get("filme", "") != f.id:
		var base: float = snappedf(minf(f.orcamento * 0.08, m.estudio.caixa * 0.08), 0.1)
		plano = {"filme": f.id, "tipo": "amplo" if f.orcamento > 9 else "limitado", "data": m.semana + 6, "mk": {"digital": base, "tv": base, "imprensa": base, "festival": base}}
	plano.data = maxi(plano.data, maxi(m.semana + 1, int(f.get("livre_em", 0))))
	var tipos: Array = Banco.mercado.estreias.keys()
	var total := Ui.rot("", 16, Ui.TINTA, true)
	var agenda := Ui.coluna([], 3)
	var go := Ui.bot("Marcar a estreia", func():
		if m.agendar(f, plano.data, plano.tipo, plano.mk):
			m.salvar()
			jogo.avisar("Estreia marcada para %s." % m.data_txt(f.data))
			jogo.atualizar()
		else:
			jogo.avisar("Não há caixa para esta campanha."), true)
	var ver := func():
		var c := m.custo_lancamento(plano.mk, plano.tipo)
		var teste := f.duplicate()
		teste.marketing = plano.mk
		teste.estreia = plano.tipo
		total.text = "Custo do lançamento: %s. Conhecimento do público: %d%%." % [m.dinheiro(c), roundi(Bilheteria.conhecimento(m, teste) * 100)]
		go.disabled = c > m.estudio.caixa
		Ui.limpar(agenda)
		var t := Bilheteria.temporada(plano.data % 52)
		agenda.add_child(Ui.rot("%s: movimento %+d%% nas salas." % [t.nome, roundi((t.mult - 1.0) * 100)], 15, Ui.BOM if t.mult >= 1 else Ui.RUIM, true))
		var perto := m.filmes.values().filter(func(o): return o.fase == "pronto" and o.id != f.id and o.data >= 0 and absi(o.data - plano.data) <= 1)
		for o in perto:
			agenda.add_child(Ui.rot("%s, de %s (%s), estreia %s." % [o.titulo, m.nome_estudio(o.estudio), Banco.genero(o.genero).to_lower(), "na mesma semana" if o.data == plano.data else "uma semana antes" if o.data < plano.data else "uma semana depois"], 15, Ui.TINTA, false, true))
		if perto.is_empty():
			agenda.add_child(Ui.rot("Nenhuma estreia rival marcada por perto até agora.", 15, Ui.CINZA))
	d.add_child(Ui.linha([Ui.rot("Circuito", 15, Ui.CINZA), Ui.opcoes(tipos.map(func(t): return "%s, %d salas, %s" % [Banco.mercado.estreias[t].nome, Banco.mercado.estreias[t].salas, m.dinheiro(Banco.mercado.estreias[t].custo)]), tipos.find(plano.tipo), func(i): plano.tipo = tipos[i]; ver.call()),
		Ui.rot("Data", 15, Ui.CINZA), _datas(ver)]))
	d.add_child(agenda)
	for c in Banco.mercado.marketing:
		var info: Dictionary = Banco.mercado.marketing[c]
		var v := Ui.rot(m.dinheiro(plano.mk[c]), 15, Ui.TINTA, true)
		v.custom_minimum_size.x = 100
		var s := HSlider.new()
		s.max_value = 60; s.step = 0.1; s.value = plano.mk[c]
		s.exp_edit = false
		Ui.cresce(s)
		s.size_flags_vertical = SIZE_SHRINK_CENTER
		s.value_changed.connect(func(x): plano.mk[c] = x; v.text = m.dinheiro(x); ver.call())
		var n := Ui.coluna([Ui.rot(info.nome, 16, Ui.TINTA, true), Ui.rot(info.desc, 14, Ui.CINZA)], 0)
		n.custom_minimum_size.x = 370
		d.add_child(Ui.linha([n, s, v]))
	ver.call()
	d.add_child(total)
	d.add_child(Ui.linha([go, Ui.bot("Vender direto ao streaming por " + m.dinheiro(m.oferta_streaming(f)), _acao("Filme vendido ao streaming.", func(): m.vender_direto(f)))]))


func _datas(ver: Callable) -> Control:
	var ini: int = maxi(m.semana + 1, int(f.get("livre_em", 0)))
	var itens := []
	for i in 40: itens.append(m.data_txt(ini + i))
	return Ui.opcoes(itens, clampi(plano.data - ini, 0, 39), func(i): plano.data = ini + i; ver.call())


func _resultado(d: VBoxContainer) -> void:
	d.add_child(Ui.linha([Ui.cresce(Ui.medidor("Crítica", f.critica, 70)), Ui.cresce(Ui.medidor("Público", f.publico, 70))], 30))
	for r in f.resenhas:
		d.add_child(Ui.linha([Ui.rot(str(r.nota), 17, Ui.cor_nota(r.nota), true), Ui.rot("“%s” %s" % [r.txt, r.v], 16, Ui.TINTA, false, true)]))
	if f.premios:
		d.add_child(Ui.rot("Prêmio Lumen: " + ", ".join(f.premios) + ".", 16, Color("8a5a00"), true, true))
	if f.semanas_bil:
		d.add_child(Ui.tit("Bilheteria mundial: " + m.dinheiro(f.bilheteria), 30))
		d.add_child(Grafico.novo(f.semanas_bil, false, m.dinheiro, 170))
		for r in f.por_regiao:
			d.add_child(Ui.linha([Ui.cresce(Ui.rot(Banco.mercado.regioes[r].nome, 15)), Ui.rot(m.dinheiro(f.por_regiao[r]), 15, Ui.TINTA, true)]))
		d.add_child(Ui.rot("As salas ficam com a maior parte. O estúdio recebeu %s das salas." % m.dinheiro(f.receita_salas), 15, Ui.CINZA, false, true))
	if f.streaming:
		d.add_child(Ui.rot("Depois das salas: %s." % f.streaming, 15, Ui.CINZA))
	var l := m.lucro(f)
	d.add_child(Ui.rot(("Lucro até agora: " if l >= 0 else "Prejuízo até agora: ") + m.dinheiro(absf(l)), 19, Ui.BOM if l >= 0 else Ui.RUIM, true))
	if f.has("elenco_nota"):
		d.add_child(Ui.separador())
		d.add_child(Ui.tit("O que pesou no filme", 30))
		for x in [["Roteiro", f.q_roteiro], ["Direção", f.dir_nota], ["Elenco", f.elenco_nota], ["Produção", f.prod_nota]]:
			d.add_child(Ui.medidor(x[0], x[1], 100))
	if f.fase == "catalogo" and not f.sequencia:
		var b := Ui.bot("Desenvolver continuação por " + m.dinheiro(1.5), func():
			var n := m.continuar_franquia(f)
			if n: jogo.abrir_filme(n.id))
		b.disabled = m.estudio.caixa < 1.5
		d.add_child(Ui.linha([b, Ui.rot("O público volta se gostou do anterior.", 15, Ui.CINZA)]))
	_equipe(d)
