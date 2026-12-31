class_name MesaRegras
extends Control
## As regras da casa, na mesa da diretoria: quatro sessões prontas à esquerda e, à direita, cada regra à mão,
## a ajuda da Lia, as casas rivais, o guia do primeiro filme e as heranças ganhas na campanha.
## Mexe direto no dicionário que recebe; quem chama entrega ele a Mundo.novo em op.regras.

var r := {}
var n_etapa := 4
var n_total := 6
var _rolagem := 0


static func nova(regras: Dictionary, etapa := 4, total := 6) -> MesaRegras:
	var x := MesaRegras.new()
	x.r = regras
	x.n_etapa = etapa
	x.n_total = total
	x.mouse_filter = MOUSE_FILTER_IGNORE
	return x


## Regras de uma carreira nova: a sessão das oito, com todas as heranças já ganhas e o guia para quem ainda não fez um filme.
static func novas() -> Dictionary:
	var d := Regras.sessao("normal")
	d.herancas = Campanha.herancas()
	d.guia = not Campanha.guia_feito()
	return d


func _ready() -> void:
	if Ui.cel: return
	_monta()


func _monta() -> void:
	Ui.limpar(self)
	var esq := Ui.painel(Ui.coluna([Ui.coluna([Ui.sobretitulo("Etapa %d de %d" % [n_etapa, n_total], Ui.destaque, 12), Ui.tit("Que sessão vai ser?", 34)], -2), _sessoes()], 10), 20, Ui.PAINEL)
	add_child(esq)
	_poe(esq, 20, 74, 470, -80)
	var rola := Ui.rola(_regulamento(2))
	var dir := Ui.painel(rola, 20, Ui.PAINEL)
	add_child(dir)
	_poe(dir, 490, 74, -20, -80)
	rola.scroll_vertical = _rolagem
	rola.get_v_scroll_bar().value_changed.connect(func(v): _rolagem = int(v))


func _poe(p: Control, esq: float, alto: float, dir: float, baixo: float) -> void:
	p.set_anchors_preset(PRESET_FULL_RECT)
	p.anchor_left = 0.0
	p.offset_left = esq
	p.offset_top = alto
	p.anchor_right = 1.0 if dir <= 0.0 else 0.0
	p.offset_right = dir
	p.anchor_bottom = 1.0
	p.offset_bottom = baixo


## No celular: tudo numa coluna, as sessões primeiro.
func em_pe() -> Control:
	var c := Ui.coluna([], 12)
	c.add_child(Ui.painel(_sessoes(), 12, Ui.PAINEL))
	c.add_child(Ui.painel(_regulamento(1), 12, Ui.PAINEL))
	return c


## Depois de uma escolha. No celular só a troca de sessão refaz a página, para a rolagem não pular a cada toque.
func _mudou(sessao := false) -> void:
	r.sessao = Regras.qual(r)
	if not Ui.cel: _monta()
	elif sessao and has_meta("refaz"): (get_meta("refaz") as Callable).call()


func _sessoes() -> Control:
	var atual := Regras.qual(r)
	var c := Ui.coluna([], 8)
	for id in Regras.SESSOES:
		var s: Array = Regras.SESSOES[id]
		var muda: Array = []
		for k in s[2]:
			if Regras.AJUSTES.has(k): muda.append("%s %s" % [Fala.t(String(Regras.AJUSTES[k][0])).to_lower(), Fala.t(Regras.valor_txt(k, int(s[2][k])))])
		var tx := Ui.coluna([Ui.tit(s[0], 28, Ui.TINTA), Ui.rot(s[1], 14, Ui.CINZA, false, true)], -1)
		if muda: tx.add_child(Ui.rot(" · ".join(muda.slice(0, 4)), 12, Ui.sobre_painel(Ui.destaque), false, true))
		c.add_child(Ui.clicavel(tx, func():
			var novo := Regras.sessao(id)
			for k in ["rivais", "guia", "herancas"]: novo[k] = r.get(k, novo[k])
			r.merge(novo, true)
			Sons.toque("escolhe", 0.6)
			_mudou(true), atual == id, 12, Ui.PAINEL2))
	if atual == "livre":
		c.add_child(Ui.clicavel(Ui.coluna([Ui.tit("Do seu jeito", 28, Ui.TINTA), Ui.rot("Você mexeu nas regras à mão. Vale o que está ao lado.", 14, Ui.CINZA, false, true)], -1), func(): pass, true, 12, Ui.PAINEL2))
	return c


func _regulamento(colunas: int) -> Control:
	var g := Ui.grade(colunas, [], 18)
	g.add_theme_constant_override("v_separation", 14)
	for k in Regras.AJUSTES:
		var a: Array = Regras.AJUSTES[k]
		var atual := int(r.get(k, Regras.PADRAO[k]))
		var itens := []
		for x in a[2]: itens.append([int(x), Regras.valor_txt(k, int(x))])
		var cab := Ui.linha([Ui.rot(a[0], 17, Ui.TINTA, true), Ui.espaco(), Ui.rot("padrão" if atual == int(Regras.PADRAO[k]) else "mudou", 12, Ui.CINZA if atual == int(Regras.PADRAO[k]) else Ui.sobre_painel(Ui.destaque))], 6)
		var bloco := Ui.coluna([cab, Ui.rot(a[1], 13, Ui.CINZA, false, true), Ui.escolha(itens, atual, func(v): r[k] = int(v); _mudou(), 14, true)], 3)
		bloco.size_flags_horizontal = SIZE_EXPAND_FILL
		g.add_child(bloco)
	var extras := Ui.grade(colunas, [], 18)
	extras.add_theme_constant_override("v_separation", 14)
	extras.add_child(_bloco("A Lia", "Sua produtora pode tocar parte da casa desde o primeiro dia. Dá para mudar quando quiser.", Ui.escolha(Regras.LIA.keys().map(func(k): return [k, Regras.LIA[k][0]]), r.get("lia", "nada"), func(v): r.lia = v; _mudou(), 14, true)))
	extras.add_child(_bloco("Casas rivais", "Seis estúdios concorrentes, com chefe, cofre e calendário. Sem eles, o mercado segue só a história real.", Ui.escolha([[true, "Com rivais"], [false, "Sem rivais"]], bool(r.get("rivais", true)), func(v): r.rivais = v, 14, true)))
	extras.add_child(_bloco("Guia do primeiro filme", "A Lia acompanha você do roteiro à estreia e aponta onde clicar. Some sozinho depois do primeiro filme.", Ui.escolha([[true, "Com o guia"], [false, "Sem o guia"]], bool(r.get("guia", true)), func(v): r.guia = v, 14, true)))
	# heranças da campanha
	var ganhas := Campanha.herancas()
	var fila := Ui.fluxo([], 6)
	for id in Regras.HERANCAS:
		var h: Array = Regras.HERANCAS[id]
		if id in ganhas:
			var b := Ui.bot(h[0], Callable())
			b.toggle_mode = true
			b.tooltip_text = h[1]
			b.add_theme_font_size_override("font_size", 14)
			Ui.marca(b, id in r.get("herancas", []))
			b.pressed.connect(func():
				var hs: Array = r.get("herancas", []).duplicate()
				if id in hs: hs.erase(id)
				else: hs.append(id)
				r.herancas = hs
				Ui.marca(b, id in hs))
			fila.add_child(b)
		else:
			var t := Ui.etiqueta("Lata %d" % int(h[2]), Color(Ui.PAINEL2, 0.6), Ui.APAGADO, 13)
			t.tooltip_text = "%s. %s" % [h[0], h[1]]
			fila.add_child(t)
	var her := _bloco("Heranças da campanha", "O que cada lata vencida deixa para as suas carreiras livres. Ligue as que quiser levar." if ganhas else "Cada lata vencida na campanha Sete Latas deixa uma vantagem para escolher aqui.", fila)
	return Ui.coluna([Ui.coluna([Ui.tit("Regulamento da casa", 30 if colunas > 1 else 26), Ui.rot("Em vigor: %s." % Regras.resumo(r), 13, Ui.CINZA, false, true)], -2), g, Ui.separador(), extras, Ui.separador(), her], 12)


func _bloco(nome: String, txt: String, filho: Control) -> Control:
	var c := Ui.coluna([Ui.rot(nome, 17, Ui.TINTA, true), Ui.rot(txt, 13, Ui.CINZA, false, true), filho], 3)
	c.size_flags_horizontal = SIZE_EXPAND_FILL
	return c
