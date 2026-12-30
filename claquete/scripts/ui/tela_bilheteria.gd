extends Tela
## Distribuição: marcar estreias, acompanhar a parada, conhecer cada mercado do mundo e os recordes.

var f := {}


func topo() -> Control:
	var n := m.meus("pronto").filter(func(x): return x.data < 0).size()
	var tv := [["streaming", "Streaming"]] if m.ano() >= 2008 else []
	return abas("aba", [["estreias", "Marcar estreia (%d)" % n if n else "Marcar estreia"], ["parada", "Parada da semana"]] + tv + [["mundo", "Países"], ["recordes", "Recordes"], ["rivais", "Produtoras"]], "estreias" if n else "parada")


func monta() -> Control:
	match est.get("aba", "parada"):
		"estreias": return _estreias()
		"streaming": return SalasCasa.streaming(self)
		"mundo": return _mundo()
		"recordes": return _recordes()
		"rivais": return _companhias()
	return _parada()


# ---------------------------------------------------------------- mesa de estreia

func _estreias() -> Control:
	var fs := m.meus("pronto")
	if fs.is_empty():
		var c := vazio("Nenhum filme pronto", "Quando a pós-produção acabar, o filme aparece aqui para ganhar data, circuito e campanha.")
		return c
	f = filme_em_foco(fs)
	var faixa := []
	if fs.size() > 1:
		var tira := Ui.linha([], 8)
		faixa.append(InicioCel.de_lado(tira) if Ui.cel else tira)
		for x in fs: tira.add_child(Ui.clicavel(Ui.linha([Poster.novo(m, x, 30), Ui.rot(x.titulo, 15, Ui.TINTA, true)], 8), func(): muda("filme", x.id), x.id == f.id, 5, Ui.PAINEL))
	if f.data >= 0: return Ui.coluna(faixa + [_marcada()], 12)
	var P: Dictionary = _plano()
	var visto := Bilheteria.leitura(m, f)
	var prev := _simular(P, visto)
	var esq := _col_filme(visto, P)
	var meio := _col_plano(P)
	var dir := _col_conta(P, prev)
	var corpo_ := Ui.linha([esq, Ui.enche(meio, 1.0), dir], 22)
	esq.custom_minimum_size.x = 250
	dir.custom_minimum_size.x = 340
	esq.size_flags_horizontal = SIZE_FILL
	dir.size_flags_horizontal = SIZE_FILL
	return Ui.coluna(faixa + [_faixa_calendario(P), Ui.enche(corpo_)], 12)


func _plano() -> Dictionary:
	var k: String = "plano|" + f.id
	if not est.has(k):
		var visto := Bilheteria.leitura(m, f)
		var data := _melhor_data()
		var mp := Bilheteria.melhor_plano(m, f, data, maxf(0.0, (m.estudio.caixa - m.comprometido()) * 0.8), visto)
		var ver := {"estreia": mp.get("estreia", "limitado"), "alcance": mp.get("alcance", "casa"), "plano": mp.get("plano", {}).duplicate(), "gancho": "historia", "data": data}
		est[k] = ver
	var P: Dictionary = est[k]
	P.data = maxi(P.data, maxi(m.semana + 1, maxi(int(f.get("livre_em", 0)), int(f.get("reserva_festival", 0)))))
	return P


func _melhor_data() -> int:
	var a := maxi(m.semana + 2, maxi(int(f.get("livre_em", 0)), int(f.get("reserva_festival", 0))))
	var b := a
	var topo_ := -1.0
	for s in range(a, a + 40):
		var v := Bilheteria.calendario(f, s % 52) * Bilheteria.concorrencia(m, f, s) * (1.0 - 0.004 * (s - a))
		if v > topo_: topo_ = v; b = s
	return b


## Quarenta e oito semanas à frente: altura é o quanto a data ajuda; embaixo, quem estreia junto.
func _faixa_calendario(P: Dictionary) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(300, 148)
	Ui.cresce(c)
	var a := m.semana + 1
	var livre := maxi(a, maxi(int(f.get("livre_em", 0)), int(f.get("reserva_festival", 0))))
	var dados := []
	for s in range(a, a + 48):
		var rs := Rivais.proximos(m, s, 0).filter(func(o): return o.id != f.id)
		rs.sort_custom(func(x, y): return x.get("escala", 0.0) > y.get("escala", 0.0))
		dados.append({"s": s, "v": Bilheteria.calendario(f, s % 52) * Bilheteria.concorrencia(m, f, s), "rivais": rs.slice(0, 5)})
	var sobre := [-1]
	c.draw.connect(func():
		var w := c.size.x / dados.size()
		c.draw_style_box(Ui.caixa(Ui.PAINEL2, 4), Rect2(Vector2.ZERO, c.size))
		var ult := -1
		for i in dados.size():
			var d: Dictionary = dados[i]
			var h := clampf((d.v - 0.35) / 0.95, 0.04, 1.0) * 92.0
			var sel: bool = d.s == P.data
			var cor: Color = Ui.AMARELO if sel else Color("2c5f8f").lerp(Color("7fc4ff"), clampf((d.v - 0.5) / 0.75, 0, 1))
			if d.s < livre: cor = Ui.BORDA
			if i == sobre[0] and not sel: cor = cor.lightened(0.25)
			c.draw_style_box(Ui.caixa(cor, 2), Rect2(i * w + 1.5, 112 - h, w - 3, h))
			var mes := int(m.data_txt(d.s).to_int())
			if not d.rivais.is_empty():
				var big: float = d.rivais[0].get("escala", 0.0) / m.indice()
				c.draw_circle(Vector2((i + 0.5) * w, 121), clampf(1.5 + sqrt(maxf(big, 0.0)) * 0.22, 1.5, 6.5), Color("e76624"), true, -1, true)
			var mm: String = m.data_curta(d.s).split(" ")[1]
			if hash(mm) != ult:
				ult = hash(mm)
				c.draw_string(Ui.texto, Vector2(i * w + 3, 143), Fala.t(mm), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Ui.CINZA)
				c.draw_line(Vector2(i * w, 6), Vector2(i * w, 146), Color(1, 1, 1, 0.06), 1))
	c.mouse_entered.connect(c.queue_redraw)
	c.gui_input.connect(func(e):
		var i := clampi(int(c.get_local_mouse_position().x / (c.size.x / dados.size())), 0, dados.size() - 1)
		if e is InputEventMouseMotion and i != sobre[0]:
			sobre[0] = i
			var d: Dictionary = dados[i]
			c.tooltip_text = "%s, %s\n%s" % [m.data_txt(d.s), String(Bilheteria.temporada(d.s % 52).nome).to_lower(), "\n".join(d.rivais.map(func(o): return "%s (%s)" % [o.titulo, Banco.genero(o.genero).to_lower()])) if d.rivais else "Nenhuma estreia forte"]
			c.queue_redraw()
		elif Ui.tocou(e) and dados[i].s >= livre:
			P.data = dados[i].s
			refaz())
	c.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	var rs: Array = dados.filter(func(d): return absi(d.s - P.data) <= 1).reduce(func(ac, d): return ac + d.rivais, [])
	rs.sort_custom(func(x, y): return x.get("escala", 0.0) > y.get("escala", 0.0))
	var ao := Ui.linha([Ui.tit(m.data_txt(P.data), 30, Ui.AMARELO), Ui.rot(Bilheteria.temporada(P.data % 52).nome, 15, Ui.CINZA), Ui.espaco(), Ui.rot("Na mesma época:" if rs else "Sem concorrente forte por perto", 14, Ui.CINZA)], 12)
	for o in rs.slice(0, 4): ao.add_child(Ui.clicavel(Ui.linha([Poster.novo(m, o, 22), Ui.rot(o.titulo if String(o.titulo).length() < 24 else String(o.titulo).left(22) + "…", 14)], 6), jogo.abrir_obra.bind(o.id), false, 2))
	return Ui.coluna([ao, c], 6)


func _col_filme(visto: Dictionary, P: Dictionary) -> Control:
	var c := Ui.coluna([Ui.clicavel(Poster.novo(m, f, 172), jogo.abrir_filme.bind(f.id), false, 4), Ui.tit(f.titulo, 28)], 8)
	c.add_child(Ui.linha([Pecas.numero(str(int(visto.critica)), "crítica", Ui.cor_nota(visto.critica), 38), Pecas.numero(str(int(visto.publico)), "público", Ui.cor_nota(visto.publico), 38)], 22))
	c.add_child(Ui.rot("Estimativa da casa, com erro de até %d." % int(visto.margem), 13, Ui.CINZA, false, true))
	if f.testado.is_empty(): c.add_child(Ui.bot("Testar com o público", func(): jogo.filme_sel = f.id; jogo.ir("montagem")))
	if f.capa_nota < 60: c.add_child(Ui.bot("Melhorar a capa (%d)" % int(f.capa_nota), func(): jogo.filme_sel = f.id; jogo.ir("atelie")))
	if f.get("reserva_festival", 0) > m.semana:
		c.add_child(Ui.rot("Sessão de festival reservada. Estreia em salas a partir de " + m.data_curta(f.reserva_festival) + ".", 15, Ui.MEDIO, false, true))
		c.add_child(Ui.bot("Retirar inscrição sem reembolso", func(): m.retirar_festival(f); m.salvar(); refaz()))
		return rola("e1", c)
	var trava := Licencas.disponivel(m, f, "*", "*", true)
	if trava:
		c.add_child(Ui.rot(trava, 15, Ui.MEDIO, false, true))
		return rola("e1", c)
	var od := m.oferta_direta(f)
	c.add_child(Ui.separador())
	c.add_child(Ui.rot("%s paga %s para o filme pular as salas." % ["Um streaming" if m.ano() >= 2013 else "Uma emissora", m.dinheiro(od)], 14, Ui.CINZA, false, true))
	c.add_child(Ui.bot("Vender direto", func(): jogo.janela(Ui.coluna([Ui.tit("Pular as salas?", 38), Ui.rot("%s recebe %s agora. O filme não estreia no cinema." % [m.estudio.nome, m.dinheiro(od)], 17, Ui.TINTA, false, true), Ui.linha([Ui.bot("Vender", func(): m.vender_direto(f); m.salvar(); jogo._fecha_camada(); jogo.atualizar(), true), Ui.bot("Manter nas salas", jogo._fecha_camada)])], 14), 520, true)))
	return rola("e1", c)


func _condicoes(P: Dictionary) -> Dictionary:
	var c := {"horario": P.get("horario", "normal"), "preco_rel": P.get("preco_rel", 1.0), "mercado_estreia": P.get("pais", m.estudio.pais)}
	if Exibicao.tem_janela(m): c.janela_dias = P.get("janela", Exibicao.dias(m, f))
	return c


func _simular(P: Dictionary, visto := {}) -> Dictionary:
	var copia := f.merged(_condicoes(P), true)
	return Bilheteria.prever(m, copia, P.data, P.estreia, P.plano, P.alcance, P.gancho, visto)


func _sessoes(P: Dictionary) -> Control:
	var col := Ui.coluna([], 7)
	if P.alcance == "casa":
		var isos := Sedes.paises()
		var pais: String = P.get("pais", m.estudio.pais)
		var escolha := Ui.opcoes(isos.map(func(x): return Banco.pais(x)), isos.find(pais), func(i): P.pais = isos[i]; refaz())
		col.add_child(Ui.fluxo([Ui.rot("Estreia exclusiva", 15), escolha, Ui.rot("Filmes pequenos ganham público com estreia exclusiva na sede.", 14, Ui.CINZA)]))
	var horas: Dictionary = Rivais.Circuito.HORAS
	col.add_child(Ui.escolha(horas.keys().map(func(k): return [k, horas[k][0]]), P.get("horario", "normal"), func(x): P.horario = x; refaz(), 14, true))
	col.add_child(Ui.escolha([[0.8, "Ingresso −20%"], [1.0, "Preço local"], [1.2, "Ingresso +20%"]], P.get("preco_rel", 1.0), func(x): P.preco_rel = x; refaz(), 14, true))
	col.add_child(Ui.rot("Matinês têm preço 11% menor e mais sessões. O horário nobre cobra 15% a mais e tem menos vagas.", 13, Ui.CINZA, false, true))
	return secao("Grade e preço", col)


func _col_plano(P: Dictionary) -> Control:
	var c := Ui.coluna([], 14)
	var l1 := Ui.fluxo([], 8)
	for k in Banco.mercado.estreias:
		var e: Dictionary = Banco.mercado.estreias[k]
		if m.ano() < int(e.desde) or m.ano() > int(e.ate): continue
		l1.add_child(_opc(e.nome, e.desc, P.estreia == k, func(): P.estreia = k; refaz()))
	c.add_child(secao("Circuito", l1))
	var l2 := Ui.fluxo([], 8)
	for k in Bilheteria.ALCANCES:
		var a: Array = Bilheteria.ALCANCES[k]
		var pode: bool = m.estudio.prestigio >= a[2]
		var o := _opc(a[0], ("%d países" % _paises(k) if _paises(k) != 1 else Banco.pais(P.get("pais", m.estudio.pais))) if pode else "Pede prestígio %d" % a[2], P.alcance == k, func(): if pode: P.alcance = k; refaz())
		if not pode: o.modulate = Color(1, 1, 1, 0.45)
		l2.add_child(o)
	c.add_child(secao("Praças", l2))
	if P.alcance in ["principais", "mundo"]:
		var entrega := Bilheteria.operacao(m, f, P.estreia, P.alcance)
		var taxa := Bilheteria.sobrecarga(m, f, P.data)
		if taxa > 0: c.add_child(Ui.rot("Agenda de distribuição sobrecarregada. Alcance até %d%% menor fora da rede. Espaçar as estreias ou contratar uma chefia pode ajudar." % roundi(taxa * 100), 14, Ui.MEDIO, false, true))
		c.add_child(Ui.rot("Cópias e entrega já incluídas no total (%s). Filiais, parceiros e pré-vendas dão acesso direto às salas locais. Uma chefia de distribuição reduz em 20%% a tarifa internacional." % m.dinheiro(entrega), 14, Ui.CINZA, false, true))
	if Exibicao.tem_janela(m): c.add_child(SalasCasa.janela(self, P, f))
	c.add_child(_sessoes(P))
	var l3 := Ui.fluxo([], 8)
	for k in Bilheteria.GANCHOS:
		var g := f.duplicate(false)
		g.gancho_campanha = k
		var v := clampf((Bilheteria.forca_gancho(m, g) - 0.78) / 0.5 * 100.0, 1, 99)
		l3.add_child(_opc(Bilheteria.GANCHOS[k][0], Bilheteria.GANCHOS[k][1], P.gancho == k, func(): P.gancho = k; refaz(), v))
	c.add_child(secao("O que vender na campanha", l3))
	var cs := Ui.coluna([], 6)
	var teto := maxf(Producao.custo_total(f) * 0.6, 0.4 * m.indice())
	var ord := Bilheteria.canais(m)
	var g2 := f.duplicate(false)
	ord.sort_custom(func(a, b): return Bilheteria.rende(m, g2, a) > Bilheteria.rende(m, g2, b))
	for k in ord:
		var ca: Dictionary = Banco.mercado.canais[k]
		var r := Bilheteria.rende(m, f, k)
		var val := Ui.larg(Ui.ao_lado(Ui.rot(m.dinheiro(P.plano.get(k, 0.0)), 15, Ui.TINTA, true)), 96)
		var s := Ui.desliza(sqrt(clampf(P.plano.get(k, 0.0) / teto, 0, 1)), 0.0, 1.0, 0.01, func(v): P.plano[k] = snappedf(v * v * teto, 0.0001); val.text = m.dinheiro(P.plano[k]); _recalcula(P))
		Ui.cresce(s)
		var efi := Ui.larg(Ui.rot("rende %s" % ("muito" if r > 1.15 else ("bem" if r > 0.8 else ("pouco" if r > 0.5 else "quase nada"))), 13, Ui.BOM if r > 1.15 else (Ui.TINTA if r > 0.8 else Ui.CINZA)), 104)
		cs.add_child(Ui.linha([Icone.no(ca.icone, 18, Ui.destaque), Ui.larg(Ui.rot(ca.nome, 15), 170), s, efi, val], 10))
	c.add_child(secao("Verba de campanha", cs, Ui.bot("Sugestão do marketing", func(): est.erase("plano|" + f.id); refaz())))
	return rola("e2", c)


func _paises(alc: String) -> int:
	var g := f.duplicate(false)
	g.alcance = alc
	return Bilheteria.praca(m, g).size()


func _opc(nome: String, desc: String, sim: bool, acao: Callable, v := -1.0) -> Control:
	var c := Ui.coluna([Ui.rot(nome, 16, Ui.TINTA, true), Ui.rot(desc, 13, Ui.CINZA, false, true)], 1)
	c.custom_minimum_size = Vector2(160 if Ui.cel else 176, 0)
	if v >= 0: c.add_child(Ui.barra(v, Ui.cor_nota(v), 5.0))
	return Ui.clicavel(c, acao, sim, 9, Ui.PAINEL)


var _alvo: Control
func _col_conta(P: Dictionary, prev: Dictionary) -> Control:
	_alvo = Ui.coluna([], 10)
	_preenche(P, prev)
	return rola("e3", _alvo)


func _recalcula(P: Dictionary) -> void:
	_preenche(P, _simular(P))
	if Ui.cel: jogo.pe_pagina()


func _preenche(P: Dictionary, prev: Dictionary) -> void:
	Ui.limpar(_alvo)
	var mg: float = prev.margem
	var faixa := func(v: float) -> String: return "%s a %s" % [m.dinheiro(v * (1.0 - mg)), m.dinheiro(v * (1.0 + mg))]
	_alvo.add_child(Pecas.numero(faixa.call(prev.abertura), "abertura esperada", Ui.TINTA, 34))
	_alvo.add_child(Pecas.numero(faixa.call(prev.total), "bilheteria esperada", Ui.TINTA, 34))
	_alvo.add_child(Ui.medidor("Público que vai saber", prev.con * 100.0, 170))
	var cl := Ui.coluna([], 5)
	for x in [["Volta para o estúdio", prev.volta], ["Reprises" if m.ano() < 1955 else ("TV e reprises" if m.ano() < 1980 else ("TV e vídeo" if m.ano() < 2009 else "TV, vídeo e streaming")), prev.janelas], ["Custo da estreia", -prev.custo]]: cl.add_child(Ui.linha([Ui.cresce(Ui.rot(x[0], 15, Ui.CINZA)), Ui.rot(m.dinheiro(x[1]), 15, Ui.TINTA, true)]))
	cl.add_child(Ui.separador())
	var saldo: float = prev.volta + prev.janelas - prev.custo + f.receita - f.gasto
	cl.add_child(Ui.linha([Ui.cresce(Ui.rot("Resultado do filme", 16, Ui.TINTA, true)), Ui.rot(m.dinheiro(saldo), 18, Ui.BOM if saldo >= 0 else Ui.RUIM, true)]))
	_alvo.add_child(cl)
	var falta: float = prev.custo - m.estudio.caixa
	var b := Ui.bot("Marcar estreia por %s" % m.dinheiro(prev.custo), func():
		var cond := _condicoes(P)
		f.merge(cond, true)
		if m.agendar(f, P.data, P.estreia, P.plano, P.alcance, P.gancho):
			m.salvar()
			jogo.avisar("%s estreia em %s." % [f.titulo, m.data_txt(P.data)])
			jogo.atualizar(), true)
	b.disabled = falta > 0
	_alvo.add_child(Ui.pe(b))
	if falta > 0: _alvo.add_child(Ui.rot("Faltam %s no caixa." % m.dinheiro(falta), 14, Ui.RUIM))
	elif prev.custo > m.estudio.caixa - m.comprometido(): _alvo.add_child(Ui.rot("Atenção: %s do caixa já têm destino nas filmagens em andamento." % m.dinheiro(m.comprometido()), 14, Ui.MEDIO, false, true))
	var mp := Mapa.novo(190)
	var tp := 0.0001
	for i in prev.por: tp = maxf(tp, prev.por[i])
	for i in prev.por:
		mp.valores[i] = pow(prev.por[i] / tp, 0.45)
		mp.dicas[i] = "%s: %d%% da renda" % [Banco.pais(i), int(100.0 * prev.por[i] / maxf(0.0001, prev.por.values().reduce(func(a, b_): return a + b_, 0.0)))]
	_alvo.add_child(mp)


func _marcada() -> Control:
	var falta: int = f.data - m.semana
	var c := Ui.coluna([Ui.tit(f.titulo, 52), Ui.rot("Estreia em %s, %s." % [m.data_txt(f.data), "na próxima semana" if falta <= 1 else "daqui a %d semanas" % falta], 20, Ui.TINTA), Ui.rot("%s, %s. Campanha: %s." % [Banco.mercado.estreias[f.estreia].nome, String(Bilheteria.ALCANCES[f.alcance][0]).to_lower(), String(Bilheteria.GANCHOS[f.gancho_campanha][0]).to_lower()], 16, Ui.CINZA)], 8)
	c.size_flags_vertical = SIZE_SHRINK_CENTER
	if Ui.cel:
		var capa := Poster.novo(m, f, 236)
		capa.size_flags_horizontal = SIZE_SHRINK_CENTER
		for r in c.get_children(): if r is Label: Ui.ao_lado(r, HORIZONTAL_ALIGNMENT_CENTER)
		return Ui.coluna([Ui.espaco(2), Ui.clicavel(capa, jogo.abrir_filme.bind(f.id), false, 0, Color.TRANSPARENT), c], 16)
	return Ui.linha([Ui.espaco(), Poster.novo(m, f, 300), c, Ui.espaco()], 40)


# ---------------------------------------------------------------- parada

func _parada() -> Control:
	var s: int = m.semana - int(est.get("atras", 0))
	var v := Rivais.parada(m, s, 15)
	var ant := {}
	var va := Rivais.parada(m, s - 1, 40)
	for i in va.size(): ant[va[i].obra.id] = i
	var l := Ui.coluna([], 3)
	var topo_: float = v[0].renda if v else 1.0
	for i in v.size():
		var x: Dictionary = v[i]
		var o: Dictionary = x.obra
		var mov := Ui.rot("estreia" if x.semanas == 1 else ("" if not ant.has(o.id) else ("+%d" % (ant[o.id] - i) if ant[o.id] > i else ("%d" % (ant[o.id] - i) if ant[o.id] < i else "="))), 13, Ui.BOM if x.semanas == 1 or ant.get(o.id, i) > i else (Ui.RUIM if ant.get(o.id, i) < i else Ui.CINZA), true)
		var barra := ColorRect.new()
		barra.color = Ui.AMARELO if o.meu else Pecas.cor_genero(o.genero)
		barra.custom_minimum_size = Vector2(maxf(3.0, 110.0 * x.renda / topo_), 8)
		barra.size_flags_vertical = SIZE_SHRINK_CENTER
		var tx := Ui.coluna([Ui.corta(Ui.rot(o.titulo, 16, Ui.AMARELO if o.meu else Ui.TINTA, true)), Ui.linha([Bandeira.no(o.pais, 11), Ui.corta(Ui.rot("%s, %s" % [Banco.genero(o.genero), o.estudio] if o.get("estudio", "") != "" else Banco.genero(o.genero), 13, Ui.CINZA))], 6)], 0)
		Ui.cresce(tx)
		tx.size_flags_vertical = SIZE_SHRINK_CENTER
		if Ui.cel:
			var renda := Ui.coluna([Ui.ao_lado(Ui.rot(m.dinheiro(x.renda), 15, Ui.TINTA, true)), Ui.ao_lado(Ui.rot("%dª sem. " % x.semanas + mov.text if x.semanas > 1 else "estreia", 12, mov.get_theme_color("font_color")))], 0)
			renda.size_flags_vertical = SIZE_SHRINK_CENTER
			var nota := Tomatometro.par(m, o, 13)
			if nota: tx.add_child(nota)
			else: tx.add_child(_cx(barra, 116))
			l.add_child(Ui.clicavel(Ui.linha([Ui.larg(Ui.ao_lado(Ui.tit(str(i + 1), 30, Ui.TINTA if i < 3 else Ui.CINZA), HORIZONTAL_ALIGNMENT_CENTER), 26), Poster.novo(m, o, 44), tx, renda], 9), jogo.abrir_obra.bind(o.id), false, 5))
			continue
		l.add_child(Ui.clicavel(Ui.linha([Ui.larg(Ui.ao_lado(Ui.tit(str(i + 1), 30, Ui.TINTA if i < 3 else Ui.CINZA)), 34), Ui.larg(mov, 52), Poster.novo(m, o, 30), tx, _tom(o), _cx(barra, 116), Ui.larg(Ui.ao_lado(Ui.rot(m.dinheiro(x.renda), 15, Ui.TINTA, true)), 96), Ui.larg(Ui.ao_lado(Ui.rot(m.dinheiro(x.total), 14, Ui.CINZA)), 96), Ui.larg(Ui.ao_lado(Ui.rot("%dª sem." % x.semanas, 13, Ui.CINZA)), 60)], 10), jogo.abrir_obra.bind(o.id), false, 4))
	var cab := Ui.linha([Ui.bot_ic("voltar", func(): muda("atras", int(est.get("atras", 0)) + 1), "Semana anterior", 16), Ui.tit("Semana de " + m.data_txt(s), 28), Ui.bot_ic("avante", func(): muda("atras", maxi(0, int(est.get("atras", 0)) - 1)), "Semana seguinte", 16), Ui.espaco(), Ui.rot("Na semana", 13, Ui.CINZA), Ui.larg(Ui.ao_lado(Ui.rot("Total", 13, Ui.CINZA)), 96), Ui.larg(Control.new(), 76)], 10)
	if Ui.cel:
		for q in cab.get_children().slice(3): q.free()
		Ui.cresce(cab.get_child(1))
		Ui.ao_lado(cab.get_child(1), HORIZONTAL_ALIGNMENT_CENTER)
		(cab.get_child(1) as Label).add_theme_font_size_override("font_size", 25)
	var esq := Ui.coluna([cab, rola("parada", l)], 8)
	var dir := Ui.coluna([], 18)
	var hist := []
	var rot := []
	for k in range(25, -1, -1):
		var t := 0.0
		for x in Rivais.parada(m, s - k, 30): t += x.renda
		hist.append(t)
		rot.append(m.data_curta(s - k).left(-5))
	dir.add_child(secao("Movimento das salas, 26 semanas", Grafico.colunas(hist, {"alt": 150, "limpo": true, "rotulos": rot, "fmt": func(x): return m.dinheiro(x), "marca": 25})))
	var ano := []
	var consulta := m.ano0 + floori(s / 52.0)
	for o in Rivais.maiores(m, consulta, consulta, 10, false, s): ano.append(["%s" % o.titulo, o.bil, Ui.AMARELO if o.meu else Grafico.SERIE[0], jogo.abrir_obra.bind(o.id)])
	dir.add_child(secao("Os maiores de %d até esta semana" % consulta, Grafico.barras(ano, {"nome": 190, "num": 92, "fmt": func(x): return m.dinheiro(x)})))
	var vem := Ui.coluna([], 2)
	var prox := Rivais.proximos(m, s + 5, 4).filter(func(o): return o.semana_abs > s)
	prox.sort_custom(func(a, b): return a.semana_abs < b.semana_abs)
	for o in prox.slice(0, 10): vem.add_child(Pecas.obra(m, o, jogo, "%s, %s" % [m.data_curta(o.semana_abs).left(-5), Banco.genero(o.genero).to_lower()], null, 26))
	dir.add_child(secao("Vem aí", vem))
	var rd := rola("lado", dir)
	rd.custom_minimum_size.x = 440
	rd.size_flags_horizontal = SIZE_FILL
	return Ui.linha([Ui.enche(esq), rd], 24)


func _tom(o: Dictionary) -> Control:
	var p := Tomatometro.par(m, o, 15)
	return Ui.larg(p if p else Control.new(), 118)


func _cx(filho: Control, w: float) -> Control:
	var c := Ui.linha([filho], 0)
	c.custom_minimum_size.x = w
	return c


# ---------------------------------------------------------------- países

func _mundo() -> Control:
	var fat := Banco.fatias(m.ano())
	var iso: String = est.get("iso", m.estudio.pais)
	var modo: String = est.get("ver", "mercado")
	var mp := Mapa.novo(500)
	Ui.enche(mp)
	var topo_ := 0.0001
	var vals := {}
	for i in fat:
		var v := 0.0
		match modo:
			"mercado": v = fat[i] * Bilheteria.choque(m.ano_f(), i)
			"meu": for x in m.lancados(): v += x.por_pais.get(i, 0.0)
			"incentivo": v = float(Banco.paises[i].get("fomento", {}).get("parte", 0.0)) if m.ano() >= int(Banco.paises[i].get("fomento", {}).get("desde", 9999)) else 0.0
			_: v = maxf(0.0, float(Banco.paises[i].get("gosta", {}).get(modo, 1.0)) - 0.6) if Banco.paises[i].get("gosta", {}) is Dictionary else 0.0
		vals[i] = v
		topo_ = maxf(topo_, v)
	for i in vals:
		if vals[i] > 0.0: mp.valores[i] = pow(vals[i] / topo_, 0.42 if modo in ["mercado", "meu"] else 1.0)
		mp.dicas[i] = Banco.pais(i)
	mp.clique = func(i): muda("iso", i)
	var ms := [["mercado", "Tamanho do mercado"], ["meu", "Minha bilheteria"], ["incentivo", "Incentivos"]]
	var esq := Ui.coluna([Ui.linha([Ui.escolha(ms, modo, func(v): muda("ver", v), 14)]), mp], 8)
	return Ui.coluna([esq, _pais(iso, fat)], 16) if Ui.cel else dividir(_pais(iso, fat), esq, 400)


func _pais(iso: String, fat: Dictionary) -> Control:
	var p: Dictionary = Banco.paises.get(iso, {})
	var c := Ui.coluna([Ui.linha([Bandeira.no(iso, 34), Ui.tit(Banco.pais(iso), 46)], 14)], 14)
	if not fat.has(iso):
		c.add_child(Ui.rot("Mercado pequeno demais para distribuição própria.", 15, Ui.CINZA, false, true))
	else:
		var tot := 0.0
		for i in fat: tot += fat[i]
		var pos: Array = fat.keys()
		pos.sort_custom(func(a, b): return fat[a] > fat[b])
		c.add_child(Ui.linha([Pecas.numero("%dº" % (pos.find(iso) + 1), "maior mercado"), Pecas.numero(("%.1f%%" % (100.0 * fat[iso] / tot)).replace(".", ","), "das bilheterias do mundo"), Pecas.numero("%d%%" % int(100 * Banco.custo_pais(iso)), "do custo dos EUA")], 26))
		var oferta: Dictionary = m.mercado_vivo.get("oferta", {}).get(iso, {})
		if oferta:
			c.add_child(Pecas.folha(Pecas.maquina("%s sessões simuladas. %s usadas pelos filmes em disputa, %s pelo arquivo e %s reservadas ao restante do circuito." % [Dados.milhar(oferta.sessoes), Dados.milhar(oferta.ocupadas), Dados.milhar(oferta.arquivo), Dados.milhar(oferta.reserva)]), 14))
		var ch := Bilheteria.choque(m.ano_f(), iso)
		if ch < 0.95: c.add_child(Pecas.corpo_icone("alerta", "Salas em crise: %d%% do movimento normal." % int(ch * 100), Ui.RUIM, 15))
		var hist := []
		for a in range(1920, m.ano() + 1, 3):
			var fa := Banco.fatias(a)
			var t2 := 0.0
			for i in fa: t2 += fa[i]
			hist.append([a, 100.0 * fa.get(iso, 0.0) / maxf(0.0001, t2)])
		if hist.size() > 2: c.add_child(secao("Peso no mundo ao longo do tempo", Grafico.linha([{"nome": Banco.pais(iso), "v": hist, "cor": Grafico.SERIE[0]}], {"alt": 130, "area": true, "fmt": func(v): return "%d%%" % int(round(v)), "fmt_x": func(x): return str(int(x)), "min": 0.0})))
	var gosta = p.get("gosta", {})
	if gosta is Dictionary and not gosta.is_empty():
		var gs := Ui.fluxo([], 6)
		var ks: Array = gosta.keys()
		ks.sort_custom(func(a, b): return gosta[a] > gosta[b])
		for g in ks: if float(gosta[g]) > 1.0: gs.add_child(Pecas.tarja(g, 14))
		c.add_child(secao("O público de lá prefere", gs))
	elif gosta is Array and gosta.size():
		var gs := Ui.fluxo([], 6)
		for g in gosta: gs.add_child(Pecas.tarja(g, 14))
		c.add_child(secao("O público de lá prefere", gs))
	var fo: Dictionary = p.get("fomento", {})
	if fo and m.ano() >= int(fo.desde): c.add_child(Pecas.corpo_icone("dinheiro", "Incentivo cobre até %d%% da filmagem no país." % int(float(fo.parte) * 100), Ui.BOM, 15))
	var o := {"cargo": "ator", "pais": iso, "quantos": 6}
	var g2 := Ui.coluna([], 2)
	for id in Elenco.procurar(m, o): g2.add_child(Pecas.pessoa(m, id, jogo, "", Pecas.estrelas(m.fama(id), 11), 36))
	c.add_child(secao("Os nomes mais famosos", g2, Ui.bot("Ver todos", func(): jogo.estado("elenco").merge({"oficio": "ator", "pais": iso}, true); jogo.pessoa_sel = ""; jogo.escalando = {}; jogo.ir("elenco"))))
	return rola("pais", c)


# ---------------------------------------------------------------- recordes

func _companhias() -> Control:
	var empresas: Array = m.mercado_vivo.get("casas", {}).values()
	empresas = empresas.filter(func(x): return not x.has("chefe"))   # estas têm tela própria
	if m.ano() <= Rivais.ULTIMO_REAL: empresas = empresas.filter(func(x): return x.has("id"))
	if empresas.is_empty():
		return vazio("Marcos históricos" if not m.estudio.get("historia_alternativa", true) else "História alternativa", "Até 2026, o calendário acompanha os títulos de arquivo com datas semanais estimadas. A partir de 2027 as produtoras administram a própria carteira.")
	empresas.sort_custom(func(a, b):
		if a.has("id") != b.has("id"): return a.has("id")
		if a.has("id"): return a.saida > b.saida
		return a.pais < b.pais if a.pais != b.pais else a.nome < b.nome)
	var escolha := 0
	for i in empresas.size():
		var empresa: Dictionary = empresas[i]
		if est.has("empresa"):
			if est.empresa == empresa.get("id", empresa.nome + "|" + empresa.pais): escolha = i
		elif not empresas[0].has("id") and empresa.carteira.size() > empresas[escolha].carteira.size(): escolha = i
	var lista := Ui.coluna([], 5)
	for i in empresas.size():
		var x: Dictionary = empresas[i]
		var linha := Ui.linha([Bandeira.no(x.pais, 16), Ui.corta(Ui.rot(x.nome, 16, Ui.TINTA, true)), Ui.rot(str(x.carteira.size()), 14, Ui.CINZA)])
		var id: String = x.get("id", x.nome + "|" + x.pais)
		var item := Ui.coluna([linha], 5)
		if x.has("id"):
			item.add_child(Ui.rot("Sua antiga empresa  ·  Venda em " + m.data_curta(x.saida), 13, Ui.AMARELO, false, true))
		lista.add_child(Ui.clicavel(item, muda.bind("empresa", id), i == escolha, 9, Ui.PAINEL))
	if empresas[0].has("id") and m.ano() <= Rivais.ULTIMO_REAL:
		lista.add_child(Ui.rot("As empresas que você vendeu continuam disputando o público com os filmes de arquivo. A partir de 2027, as outras produtoras também administram suas carteiras.", 14, Ui.CINZA, false, true))
	var e: Dictionary = empresas[escolha]
	if e.has("id"):
		return mestre("empresa", rola("empresas", lista), rola("legado_" + e.id, _legado(e)), 340)
	var folha := Ui.coluna([Pecas.maquina_forte("MERCADO SIMULADO    /    " + m.data_curta(m.semana), 16),
		Pecas.maquina_forte(e.nome, 23), Pecas.maquina("%s   ·   Aposta em %s" % [Banco.pais(e.pais), e.estrategia]),
		Pecas.maquina("%d em carteira   ·   %d no catálogo" % [e.carteira.size(), e.catalogo.size()]),
		Pecas.maquina("Caixa %s    Dívida %s" % [m.dinheiro(e.caixa), m.dinheiro(e.divida)]),
		Pecas.maquina("Cifras e decisões desta partida. Não representam as empresas reais.", 13, Pecas.CINZA_PAPEL)], 7)
	var lado := Ui.coluna([Pecas.folha(folha, 20)], 12)
	var proximos: Array = e.carteira.keys()
	proximos.sort_custom(func(a, b): return e.carteira[a] < e.carteira[b])
	var fila := Ui.fluxo([], 14)
	for id in proximos.slice(0, 14):
		var o := m.obra(id)
		if o: fila.add_child(Ui.clicavel(Ui.coluna([Poster.novo(m, o, 128), Ui.larg(Ui.corta(Ui.rot(o.titulo, 15, Ui.TINTA, true)), 128), Ui.rot("Em cartaz" if o.semana_abs <= m.semana else m.data_curta(o.semana_abs), 14, Ui.legivel(Ui.AMARELO) if o.semana_abs <= m.semana else Ui.CINZA), Ui.larg(Ui.corta(Ui.rot(Banco.genero(o.genero), 13, Ui.CINZA)), 128)], 1), jogo.abrir_obra.bind(o.id), false, 7, Ui.PAINEL))
	if fila.get_child_count(): lado.add_child(secao("Em cartaz e próximas estreias", fila))
	for x in e.ultimos:
		var linha := Ui.coluna([Ui.rot(x.titulo, 16, Ui.TINTA, true, true), Ui.rot("%s  ·  %s" % [m.data_curta(x.s), x.acao], 14, Ui.CINZA, false, true)], 4)
		lado.add_child(Ui.clicavel(linha, jogo.abrir_obra.bind(x.id), false, 8, Ui.PAINEL2))
	return mestre("empresa", rola("empresas", lista), rola("concorrente", lado), 340)


## A ficha distingue o acervo produzido pelo jogador das decisões posteriores
## da gestão independente. Bilheteria bruta e repasse não se somam.
func _legado(e: Dictionary) -> Control:
	var gestao: String = "Gestão do conselho" if e.gestao == "Conselho" else "Gestão de " + e.gestao
	var titulo := Ui.coluna([Ui.corta(Ui.tit(e.nome, 34)), Ui.rot("Fundada em %d   ·   %s   ·   Venda em %s" % [e.fundado, Banco.pais(e.pais), m.data_curta(e.saida)], 15, Ui.CINZA, false, true),
		Ui.rot("%s   ·   Aposta em %s   ·   Prestígio %d" % [gestao, e.estrategia, roundi(e.prestigio)], 16, Ui.TINTA, false, true)], 4)
	var lado := Ui.coluna([Ui.linha([Emblema.placa(e.marca, Vector2(176, 104)), Ui.cresce(titulo)], 16)], 14)
	var liquido: float = e.caixa - e.divida - e.inicial
	var resumo := Ui.linha([], 16)
	for x in [[m.dinheiro(e.caixa), "Caixa atual", Ui.TINTA], [m.dinheiro(e.divida), "Dívida", Ui.CINZA],
			[m.dinheiro(e.bil), "Bilheteria após a venda", Ui.TINTA], [m.dinheiro(liquido), "Resultado líquido", Ui.BOM if liquido >= 0 else Ui.RUIM]]:
		resumo.add_child(Ui.cresce(Pecas.numero(x[0], x[1], x[2], 31)))
	lado.add_child(Ui.painel(resumo, 14, Ui.PAINEL2))
	var n: int = e.lancados
	var publicos := Mundo.gente_txt(snappedf(e.ingressos, 0.1)) if e.ingressos >= 1.0 else Mundo.gente_txt(e.ingressos)
	var dados := "%s   ·   Ingressos vendidos · %s   ·   %s" % ["1 estreia" if n == 1 else "%d estreias" % n, publicos if e.ingressos else "0",
		"1 disputa de data com você" if e.disputas == 1 else "%d disputas de data com você" % e.disputas]
	lado.add_child(Ui.rot(dados, 15, Ui.CINZA, false, true))
	var proximos: Array = e.carteira.keys()
	proximos.sort_custom(func(a, b): return e.carteira[a] < e.carteira[b])
	var fila := Ui.coluna([], 4)
	for id in proximos:
		var o := m.obra(id)
		if not o: continue
		var txt := "Em cartaz" if o.semana_abs <= m.semana else "Estreia em " + m.data_curta(o.semana_abs)
		txt += "   ·   " + Banco.genero(o.genero)
		if o.diretor: txt += "   ·   Direção de " + m.pessoa(o.diretor).nome
		var valor := m.dinheiro(o.bil) if o.semana_abs <= m.semana else "Orçamento " + m.dinheiro(o.custo)
		fila.add_child(Pecas.obra(m, o, jogo, txt, Ui.rot(valor, 15, Ui.TINTA, true), 44))
	if not proximos: fila.add_child(Ui.rot("A próxima pauta será definida em " + m.data_curta(e.proxima) + ".", 15, Ui.CINZA))
	lado.add_child(secao("Em cartaz e próximas estreias", fila))
	var aba: String = est.get("livro", "lancados")
	lado.add_child(Ui.escolha([["lancados", "Após a venda"], ["antes", "Na sua gestão"], ["livro", "Balanço"], ["eventos", "Decisões"]], aba, func(v): muda("livro", v), 14, true))
	match aba:
		"eventos":
			if not e.ultimos: lado.add_child(Ui.rot("O conselho ainda não anunciou a primeira produção.", 15, Ui.CINZA))
			for x in e.ultimos:
				var linha := Ui.coluna([Ui.rot(x.titulo, 16, Ui.TINTA, true, true), Ui.rot("%s  ·  %s" % [m.data_curta(x.s), x.acao], 14, Ui.CINZA, false, true)], 4)
				lado.add_child(Ui.clicavel(linha, jogo.abrir_obra.bind(x.id), false, 8, Ui.PAINEL2))
		"livro":
			var folha := Ui.coluna([Pecas.maquina_forte("MOVIMENTO DESDE A VENDA", 19)], 7)
			for linha in [["Caixa transferido", e.inicial], ["Repasse das salas (43%)", e.bil * 0.43], ["Reprises do catálogo", e.reprises],
					["Filmes, roteiros e divulgação", -e.investiu], ["Juros", -e.juros], ["Patrimônio líquido", e.caixa - e.divida]]:
				folha.add_child(Ui.linha([Ui.cresce(Pecas.maquina(linha[0])), Pecas.maquina_forte(m.dinheiro(linha[1]))]))
			lado.add_child(Pecas.folha(folha, 18))
		_:
			var anterior := aba == "antes"
			var catalogo: Array = e.anterior + e.series if anterior else e.catalogo.duplicate()
			catalogo.reverse()
			if anterior: lado.add_child(Ui.rot("Bilheteria anterior à venda   ·   " + m.dinheiro(e.renda_anterior), 15, Ui.CINZA))
			if not catalogo: lado.add_child(Ui.rot("Nenhuma obra lançada na sua gestão." if anterior else "Os resultados de cada filme aparecem quando ele sai de cartaz.", 15, Ui.CINZA))
			for id in catalogo:
				var o := m.obra(id)
				if not o: continue
				var sub := "%d   ·   %s" % [o.ano, Banco.genero(o.genero)]
				var valor := "Série" if o.get("serie", false) else m.dinheiro(o.bil)
				if not anterior: sub += "   ·   Resultado nas salas " + m.dinheiro(o.resultado)
				lado.add_child(Pecas.obra(m, o, jogo, sub, Ui.linha([Ui.rot(valor, 16, Ui.TINTA, true), _tom(o)]), 46))
	return lado


func _recordes() -> Control:
	var de: int = est.get("de", 0)
	var corr: bool = est.get("corr", true)
	var a0 := 1915 if de == 0 else de
	var a1 := m.ano() if de == 0 else mini(de + 9, m.ano())
	var v := Rivais.maiores(m, a0, a1, 50, corr)
	var decs := [[0, "Todos os tempos"]]
	for d in range(1920, m.ano() + 1, 10): decs.append([d, "Anos %d" % (d % 100 if d < 2000 else d)])
	var itens := Ui.coluna([], 2)
	var topo_ := 0.0001
	for o in v: topo_ = maxf(topo_, (Banco.corrige(o.bil, o.ano) if corr else o.bil))
	for i in v.size():
		var o: Dictionary = v[i]
		var val: float = Banco.corrige(o.bil, o.ano) * m.indice() if corr else o.bil
		var k: float = ((Banco.corrige(o.bil, o.ano) if corr else o.bil)) / topo_
		var barra := ColorRect.new()
		barra.color = Ui.AMARELO if o.meu else Pecas.cor_genero(o.genero)
		barra.custom_minimum_size = Vector2(maxf(3, 420.0 * k), 9)
		barra.size_flags_vertical = SIZE_SHRINK_CENTER
		var tx := Ui.coluna([Ui.corta(Ui.rot(o.titulo, 16, Ui.AMARELO if o.meu else Ui.TINTA, true)), Ui.corta(Ui.rot("%d, %s" % [o.ano, Banco.genero(o.genero).to_lower()], 13, Ui.CINZA))], 0)
		Ui.cresce(tx)
		itens.add_child(Ui.clicavel(Ui.linha([Ui.larg(Ui.ao_lado(Ui.tit(str(i + 1), 28, Ui.TINTA if i < 3 else Ui.CINZA)), 38), Poster.novo(m, o, 32), tx, _cx(barra, 426), Ui.larg(Ui.ao_lado(Ui.rot(m.dinheiro(val), 16, Ui.TINTA, true)), 118), Ui.larg(Ui.ao_lado(Ui.rot("estimativa" if o.est else "", 12, Ui.APAGADO)), 66)], 12), jogo.abrir_obra.bind(o.id), false, 4))
	var ch := CheckBox.new()
	ch.text = "Corrigir pelo preço do ingresso"
	ch.button_pressed = corr
	ch.toggled.connect(func(x): muda("corr", x))
	return Ui.coluna([Ui.linha([Ui.cresce(Ui.escolha(decs, de, func(x): muda("de", x), 13, true)), ch], 12), rola("rec", itens)], 10)
