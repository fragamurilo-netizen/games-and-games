class_name Negociacao
extends RefCounted
## Mesa de negociação: encaixe, o que pesa a favor e contra, e o contrato em papel com as cláusulas.

static func monta(t: Tela, id: String, f: Dictionary, cargo: String) -> Control:
	var m: Mundo = t.m
	var jogo = t.jogo
	var p := m.pessoa(id)
	var c := Ui.coluna([], 12)
	var pap: Dictionary = f.papeis[cargo.substr(1).to_int()] if cargo.begins_with("p") else {}
	if Producao.quem(f, cargo) == id: return _assinado(t, id, f, cargo)
	var enc := Elenco.encaixe_visto(m, id, f, cargo)
	c.add_child(Ui.linha([Ui.selo(enc, 58), Ui.cresce(Ui.coluna([Ui.rot(Producao.nome_cargo(f, cargo), 17, Ui.TINTA, true), Ui.corta(Ui.rot(f.titulo, 14, Ui.CINZA)), Ui.rot("encaixe no papel" if pap else "encaixe no filme", 13, Ui.CINZA)], 0))], 12))
	if not Elenco.serve(m, id, cargo, pap):
		c.add_child(Ui.rot("O perfil não serve para este papel.", 15, Ui.RUIM, false, true))
		return Tela.rola("neg", c)
	if Producao.quem(f, cargo) != "":
		c.add_child(Ui.rot("O cargo já é de %s." % m.pessoa(Producao.quem(f, cargo)).nome, 15, Ui.MEDIO, false, true))
		return Tela.rola("neg", c)
	if Producao.gente(f).has(id) and pap:
		c.add_child(Ui.rot("Já tem um papel neste filme.", 15, Ui.MEDIO, false, true))
		return Tela.rola("neg", c)
	var av := Elenco.avaliar(m, id, f, cargo)
	var ch := "%s|%s" % [id, f.id]
	var n: Dictionary = m.negociacoes.get(ch, {"rodada": 0, "fechada": false, "ofertas": []})
	c.add_child(_interesse(av))
	var mt := Ui.coluna([], 3)
	for x in av.motivos: mt.add_child(Pecas.corpo_icone("mais" if x.begins_with("+") else "menos", x.substr(2), Ui.BOM if x.begins_with("+") else Ui.RUIM, 14))
	c.add_child(mt)
	var cf := Elenco.conflito(m, id, m.semana, m.semana + Producao.semanas_ate_filmar(m, f))
	if cf: c.add_child(Pecas.corpo_icone("relogio", "Ocupação até %s: %s" % [m.data_curta(cf.ate), cf.txt], Ui.MEDIO, 14))
	if n.fechada:
		c.add_child(Ui.painel(Ui.rot("A conversa sobre este filme acabou. O agente não volta à mesa.", 15, Ui.RUIM, false, true), 12))
		return Tela.rola("neg", c)
	var pedido: float = n.get("pedido", av.pedido)
	var ko := "of|" + ch
	if not t.est.has(ko): t.est[ko] = {"cache": snappedf(pedido, 0.001), "pct": 0.0, "nome": false, "bonus": 0.0}
	var of: Dictionary = t.est[ko]
	c.add_child(_contrato(t, id, f, cargo, of, pedido, n, av))
	return Tela.rola("neg", c)


static func _interesse(av: Dictionary) -> Control:
	var b := Control.new()
	b.custom_minimum_size = Vector2(80, 34)
	b.draw.connect(func():
		var w := b.size.x
		b.draw_string(Ui.texto, Vector2(0, 13), Fala.t("Interesse"), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Ui.CINZA)
		b.draw_string(Ui.forte, Vector2(0, 13), str(int(av.interesse)), HORIZONTAL_ALIGNMENT_RIGHT, w, 14, Ui.TINTA)
		b.draw_style_box(Ui.caixa(Ui.CAMPO, 4), Rect2(0, 20, w, 10))
		b.draw_style_box(Ui.caixa(Ui.BOM if av.aceita else Ui.RUIM, 4), Rect2(0, 20, maxf(8, w * av.interesse / 100.0), 10))
		b.draw_rect(Rect2(w * Elenco.PISO / 100.0 - 1, 17, 2, 16), Ui.TINTA))
	b.tooltip_text = "Abaixo do risco, nem senta para conversar"
	return b


static func _contrato(t: Tela, id: String, f: Dictionary, cargo: String, of: Dictionary, pedido: float, n: Dictionary, av: Dictionary) -> Control:
	var m: Mundo = t.m
	var jogo = t.jogo
	var P := Pecas
	var col := Ui.coluna([P.maquina_forte("CONTRATO", 20), P.maquina("%s pede %s." % [m.pessoa(id).nome, m.dinheiro(pedido)], 15)], 8)
	var resumo := P.maquina("", 14, P.CINZA_PAPEL)
	var pesa := P.maquina_forte("", 15, P.TINTA_PAPEL, true)
	var diz := func():
		var v := Elenco.valor_oferta(m, id, f, of, pedido) / pedido
		pesa.text = "A proposta cobre %d%% do pedido." % int(v * 100)
		pesa.add_theme_color_override("font_color", Color("2f6b3c") if v >= 0.985 else (Color("8a6418") if v > 0.8 else Color("8a3b2a")))
		var livre: float = m.estudio.caixa - m.comprometido()
		resumo.text = "Depois deste contrato sobram %s livres no caixa." % m.dinheiro(livre - of.cache)
	var campo := func(nome: String, k: String, a: float, b: float, passo: float, fmt: Callable):
		var val := P.maquina_forte(fmt.call(of[k]), 15)
		var s := Ui.desliza(of[k], a, b, passo, func(v): of[k] = v; val.text = fmt.call(v); diz.call())
		Ui.cresce(s)
		return Ui.coluna([Ui.linha([Ui.cresce(P.maquina(nome, 14, P.CINZA_PAPEL)), val]), s], 0)
	var passo := pow(10.0, floorf(log(maxf(pedido, 0.001)) / log(10.0)) - 1.0) * 0.5
	col.add_child(campo.call("Cachê", "cache", 0.0, pedido * 1.6, passo, func(v): return m.dinheiro(v)))
	col.add_child(campo.call("Parte da bilheteria", "pct", 0.0, 12.0, 0.5, func(v): return "%s%%" % str(snappedf(v, 0.1)).replace(".", ",").replace(",0", "")))
	col.add_child(campo.call("Bônus se ganhar prêmio", "bonus", 0.0, pedido, passo, func(v): return m.dinheiro(v)))
	if cargo.begins_with("p"):
		var cb := CheckBox.new()
		cb.text = "Nome acima do título"
		cb.button_pressed = of.nome
		for x in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]: cb.add_theme_color_override(x, P.TINTA_PAPEL)
		cb.toggled.connect(func(v): of.nome = v; diz.call())
		col.add_child(cb)
	col.add_child(pesa)
	col.add_child(resumo)
	var ult: String = t.est.get("fala|" + id + f.id, "")
	if ult != "": col.add_child(P.maquina_forte(ult, 14, Color("8a3b2a"), true))
	var envia := func():
		var r := m.propor(f, id, cargo, of.duplicate())
		if r.r == "aceito":
			m.salvar()
			t.est.erase("fala|" + id + f.id)
			jogo.avisar("%s assinou para %s." % [m.pessoa(id).nome, f.titulo])
		else: t.est["fala|" + id + f.id] = r.txt
		jogo.atualizar()
	var b := Ui.bot("Fazer a proposta", envia, true)
	b.disabled = not av.aceita and Elenco.valor_oferta(m, id, f, of, pedido) / pedido < 1.0
	diz.call()
	col.add_child(Ui.pe(b))
	col.add_child(P.maquina("Rodada %d de %d" % [mini(int(n.rodada) + 1, Elenco.TENTATIVAS), Elenco.TENTATIVAS], 13, P.CINZA_PAPEL))
	return Ui.margem(P.folha(col, 18), 2, 2, 6, 10)


static func _assinado(t: Tela, id: String, f: Dictionary, cargo: String) -> Control:
	var m: Mundo = t.m
	var k := Producao.contrato(f, cargo)
	var P := Pecas
	var col := Ui.coluna([P.maquina_forte("CONTRATO ASSINADO", 20, Color("2f6b3c")), P.maquina("%s, em %s." % [Producao.nome_cargo(f, cargo), f.titulo], 15), P.maquina_forte("Cachê de %s" % m.dinheiro(k.cache), 15, P.TINTA_PAPEL, true)], 8)
	if k.pct > 0: col.add_child(P.maquina("%s%% da bilheteria" % str(k.pct).replace(".", ","), 15))
	if k.bonus > 0: col.add_child(P.maquina("Bônus de %s se ganhar prêmio" % m.dinheiro(k.bonus), 15))
	if k.get("nome_cartaz", false): col.add_child(P.maquina("Nome acima do título", 15))
	var falta := Producao.falta(f)
	var c := Ui.coluna([Ui.margem(P.folha(col, 20), 2, 2, 6, 10)], 12)
	var prox := ""
	for cg in Producao.cargos(f): if Producao.quem(f, cg) == "": prox = cg; break
	if prox != "":
		c.add_child(Ui.pe(Ui.bot("Procurar: " + Producao.nome_cargo(f, prox), func(): t.jogo.escalar(f.id, prox), true)))
		c.add_child(Ui.rot("Ainda faltam %d." % falta.size(), 14, Ui.CINZA))
	c.add_child(Ui.bot("Voltar ao filme", func(): t.jogo.escalando = {}; t.jogo.abrir_filme(f.id)))
	return Tela.rola("neg", c)
