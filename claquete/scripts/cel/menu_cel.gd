class_name MenuCel
extends RefCounted
## O menu e a criação da carreira no celular. No PC cada etapa se espalha pela pintura; aqui a página tem o cabeçalho em cima,
## a peça que a pessoa está mexendo sempre à vista, as escolhas rolando embaixo e o Avançar no polegar.

const PRIVACIDADE := "https://fragamurilo-netizen.github.io/games-and-games/filmdom/privacidade/"


# ---------------------------------------------------------------- a porta do jogo

static func inicio(me) -> void:
	var tem := Mundo.existe()
	var logo := TextureRect.new()
	logo.texture = Fala.logo()
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(320, 118)
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo.material = me._reflexo()
	var frase := Ui.sombreia(Ui.fixa(Ui.rot("O cinema do mundo inteiro, de 1920 até o futuro.", 15, Ui.TINTA, false, true), Color("f1dfc9")))
	frase.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var canto := Ui.linha([me.linguas(me.jogo), Ui.espaco(), Ui.bot_ic("sol" if Ui.claro else "lua", func(): me.jogo.troca_modo(); me.theme = Ui.tema(); me.etapa(0), "Modo claro ou escuro", 20),
		Ui.bot_ic("engrenagem", func(): me.jogo.opcoes(), "Opções", 20)], 8)
	Ui.como_esta(canto)
	var vao := Ui.espaco(8)
	vao.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var c := Ui.coluna([canto, logo, frase, vao], 8)
	me.aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if me.recado != "":
		me.aviso.text = me.recado
		me.aviso.add_theme_color_override("font_color", Color("9be8b8"))
		me.recado = ""
	c.add_child(me.aviso)
	me.aviso.visible = me.aviso.text != ""
	c.add_child(Ui.no_escuro(func(): return _sessao(me) if tem else _convite(me)))
	var guardadas: int = me.VAGAS.filter(func(v): return Mundo.existe(v[0])).size()
	var feitas := Campanha.herancas().size()
	var itens := [["rolo", "Campanha", "Sete Latas" if feitas == 0 else "%d de 7 latas" % feitas, me.jogo.campanha], ["mais", "Nova carreira", "Criar, sortear ou pronta", me._nova], ["lista", "Como jogar", "O manual ilustrado", func(): Manual.abrir(me.jogo)]]
	if guardadas: itens.append(["rolo", "Carreiras", "%d na estante" % guardadas, me._estante])
	if Loja.eu: itens.append(["dinheiro", "Loja", "Carreira e extras", func(): Balcao.abrir(me.jogo)])
	var g := Ui.grade(2, [], 10)
	g.add_theme_constant_override("v_separation", 10)
	for x in itens: g.add_child(Ui.no_escuro(func(): return _placa(x[0], x[1], x[2], x[3])))
	Ui.como_esta(g)
	c.add_child(g)
	var v := Ui.sombreia(Ui.fixa(Ui.rot("Game Overdrive Studios   ·   Versão %s" % ProjectSettings.get_setting("application/config/version"), 13), Color("bba7a4")))
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(v)
	# a Play pede a política de privacidade também dentro do jogo
	var pol := Ui.sombreia(Ui.fixa(Ui.rot("Política de privacidade", 14, Ui.TINTA, true), Color("e6cfa0")))
	pol.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pol.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pol.custom_minimum_size.y = 36.0
	c.add_child(Ui.clicavel(pol, func(): OS.shell_open(PRIVACIDADE), false, 0))
	var rolo := _rolo(c, Cel.topo + 6.0, Cel.pe + 6.0)
	me.pagina.add_child(rolo)
	rolo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var cabe := func():
		if not is_instance_valid(c) or rolo.size.x < 50.0: return
		c.custom_minimum_size.y = rolo.size.y - Cel.topo - Cel.pe - 12.0
		Cel.cabe(c, rolo.size.x - Cel.MARGEM * 2.0)
	rolo.resized.connect(cabe)
	cabe.call_deferred()


static func _rolo(c: Control, cima: float, baixo: float) -> ScrollContainer:
	var r := ScrollContainer.new()
	r.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	r.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	Ui.enche(r)
	r.add_child(Ui.cresce(Ui.margem(Ui.cresce(c), Cel.MARGEM, int(cima), Cel.MARGEM, int(baixo))))
	return r


static func _placa(icone: String, nome: String, sub: String, acao: Callable, forte := false) -> Control:
	var tx := Ui.coluna([Ui.corta(Ui.rot(nome, 16, Ui.TINTA, true)), Ui.corta(Ui.rot(sub, 13, Ui.CINZA))], 0)
	var p := Ui.clicavel(Ui.linha([Icone.no(icone, 24, Ui.AMARELO), Ui.cresce(tx)], 10), func(): Sons.toque("entra"); acao.call(), forte, 12, Color(0.075, 0.04, 0.07, 0.88))
	p.custom_minimum_size.y = 64
	return Ui.cresce(p)


static func _grande(txt: String, acao: Callable) -> Button:
	var b := Ui.bot(txt, func(): Sons.toque("entra"); acao.call(), true)
	b.add_theme_font_size_override("font_size", 20)
	b.custom_minimum_size.y = 56
	return b


## A última sessão inteira num cartão: a abertura passando, os números e o botão que volta para ela.
static func _sessao(me) -> Control:
	var f := Mundo.ficha_vaga("auto")
	var nums := Ui.linha([], 6)
	for x in [["Data", f.get("data", "")], ["Caixa", f.get("caixa", "")], ["Filmes", str(f.get("filmes", 0))], ["Prêmios", str(f.get("premios", 0))]]:
		nums.add_child(Ui.cresce(Ui.dado(x[0], x[1], Ui.RUIM if x[0] == "Caixa" and f.get("vermelho", false) else Ui.TINTA, 15)))
	Ui.como_esta(nums)
	var nome := Ui.tit(f.estudio, 30)
	nome.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nome.max_lines_visible = 2
	nome.add_theme_constant_override("line_spacing", -6)
	var tx := Ui.coluna([Ui.corta(Ui.rot("Última sessão, " + me.faz_tempo("auto"), 13, Ui.AMARELO, true)), nome, Ui.corta(Ui.rot(f.get("fundador", ""), 14, Ui.CINZA))], 0)
	tx.alignment = BoxContainer.ALIGNMENT_CENTER
	var l := Ui.como_esta(Ui.linha([me.telinha(f.marca, 132), Ui.cresce(tx)], 12))
	return me.pelicula(Ui.coluna([l, nums, _grande("Continuar", me._continuar)], 12))


static func _convite(me) -> Control:
	var tx := Ui.coluna([Ui.corta(Ui.rot("Primeira vez por aqui?", 14, Ui.AMARELO, true)), Ui.tit("Sete Latas", 30), Ui.rot("A campanha", 14, Ui.CINZA)], 0)
	tx.alignment = BoxContainer.ALIGNMENT_CENTER
	var arte := Gravura.nova("q_latas", 78, 4)
	arte.custom_minimum_size = Vector2(132, 78)
	var l := Ui.como_esta(Ui.linha([arte, Ui.cresce(tx)], 12))
	return me.pelicula(Ui.coluna([l, Ui.rot("O Cine Aurora fechou e deixou sete filmes pela metade. Cada lata ensina um pedaço do jogo.", 15, Ui.CINZA, false, true), _grande("Começar pela campanha", me.jogo.campanha)], 12))


# ---------------------------------------------------------------- a página de cada etapa

## fixos ficam parados em cima; conteudo rola; comandos ficam no pé.
static func folha(me, cabeca: Control, fixos: Array, conteudo: Control, pe: Control) -> void:
	var veu := ColorRect.new()
	veu.color = Color(0.05, 0.025, 0.05, 0.62)
	veu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	me.pagina.add_child(veu)
	veu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tudo := Ui.coluna([Ui.espaco(Cel.topo + 6.0), Ui.margem(cabeca, Cel.MARGEM, 0, Cel.MARGEM, 0)], 8)
	for f in fixos: tudo.add_child(f if f is Fichas or f.has_meta("largo") else Ui.margem(f, Cel.MARGEM, 0, Cel.MARGEM, 0))
	var rolo := _rolo(conteudo, 4, 24)
	tudo.add_child(rolo)
	if pe:
		var p := PanelContainer.new()
		var s := Ui.caixa(Color(Ui.BARRA, 0.96), 0, 0)
		s.border_width_top = 1
		s.border_color = Ui.LINHA
		p.add_theme_stylebox_override("panel", s)
		p.add_child(Ui.margem(pe, Cel.MARGEM, 10, Cel.MARGEM, int(Cel.pe) + 10))
		tudo.add_child(p)
	me.pagina.add_child(tudo)
	tudo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var pg: Control = me.pagina
	var cabe := func(): if is_instance_valid(conteudo) and pg.size.x > 50.0: Cel.cabe(conteudo, pg.size.x - Cel.MARGEM * 2.0)
	rolo.resized.connect(cabe)
	conteudo.get_parent().minimum_size_changed.connect(cabe, CONNECT_DEFERRED)
	cabe.call()


static func _cabeca(titulo: String, volta: Callable, direita: Control = null) -> Control:
	return Ui.no_escuro(func():
		var t := Ui.sombreia(Ui.tit(titulo, 24))
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.add_theme_constant_override("line_spacing", -5)
		t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var b := Ui.bot_ic("voltar", volta, "Voltar", 20)
		var l := Ui.linha([b, Ui.cresce(t)] + ([direita] if direita else []), 10)
		l.custom_minimum_size.y = 48
		for x in l.get_children(): if x is Button: x.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		return Ui.como_esta(l))


## As cinco etapas, sempre à mão: cumprida, a de agora e as que vêm.
static func _passos(me, n: int) -> Control:
	var l := Ui.linha([], 6)
	for i in me.ETAPAS.size():
		var b := Button.new()
		b.flat = true
		b.custom_minimum_size.y = 34
		b.tooltip_text = me.ETAPAS[i][2]
		for k in ["normal", "hover", "pressed", "focus"]: b.add_theme_stylebox_override(k, StyleBoxEmpty.new())
		var nome: String = me.ETAPAS[i][0]
		b.draw.connect(func():
			var cor := Ui.destaque if i + 1 <= n else Color(1, 0.94, 0.86, 0.26)
			b.draw_style_box(Ui.caixa(cor, 3), Rect2(0, 5, b.size.x, 5))
			b.draw_string(Ui.forte if i + 1 == n else Ui.texto, Vector2(-4, 27), Fala.t(nome), HORIZONTAL_ALIGNMENT_CENTER, b.size.x + 8, 13, Color("fff3df") if i + 1 == n else Color(1, 0.94, 0.86, 0.72)))
		b.pressed.connect(func(): me.etapa(i + 1))
		l.add_child(Ui.cresce(b))
	return Ui.como_esta(l)


static func etapa(me, n: int, dados: Array) -> void:
	var fixos := []
	var conteudo: Control
	match n:
		1:
			var x := Penteadeira.em_pe(me.opt, me.onde.ano, me.editor)
			me._mesa = x[1]
			fixos = [x[0], x[1].fichas]
			conteudo = Ui.painel(x[1], 12)
		2:
			var v := MesaViagem.new()
			v.est = me.onde
			v.ao_mudar = me._local
			v.visible = false
			me.pagina.add_child(v)
			conteudo = v.em_pe(me, me.jogo)
			fixos = [v.mapa]
		3:
			var v := MesaContrato.nova(me.opt, me.criacao, me.onde, me._local)
			v.visible = false
			me.pagina.add_child(v)
			conteudo = v.em_pe()
		4:
			var v := MesaRegras.nova(me.regras, 4, me.FIM)
			v.visible = false
			v.set_meta("refaz", func(): me.etapa(4))
			me.pagina.add_child(v)
			conteudo = v.em_pe()
		5:
			var o := OficinaMarca.nova(me.opt, func(): return me.criacao.estudio, me.editor.get_or_add("oficina", {}))
			o.pais = me.onde.iso
			o.est.ano = me.onde.ano
			o.visible = false
			me.pagina.add_child(o)
			fixos = o.fixos_cel()
			conteudo = o.mesa
		_: conteudo = estreia(me)
	var dado: Control = null
	if n < me.FIM or me.sorteado: dado = Ui.no_escuro(func(): return Ui.bot_ic("dado", me._sorteia_etapa.bind(n), "Sortear", 20))
	me.local = Ui.rot("", 14, Ui.CINZA, false, true)
	me.local.max_lines_visible = 2
	me.local.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var vai := _grande("Avançar" if n < me.FIM else "Abrir o estúdio", me.etapa.bind(n + 1) if n < me.FIM else me._abrir)
	vai.custom_minimum_size = Vector2(168 if n < me.FIM else 200, 52)
	var pe := Ui.coluna([me.aviso, Ui.como_esta(Ui.linha([Ui.cresce(me.local), vai], 12))], 6)
	me.aviso.visible = false
	me.aviso.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	folha(me, Ui.coluna([_cabeca(dados[2], me.etapa.bind(n - 1), dado), _passos(me, n)], 6), fixos, conteudo, pe)


# ---------------------------------------------------------------- a estreia

const RECORTE := Rect2(500, 170, 920, 810)     ## a parte do portão que cabe no quadro em pé

static func estreia(me) -> Control:
	var opt: Dictionary = me.opt
	opt.sala = me.criacao.porte == "sala"
	var foto := Control.new()
	foto.clip_contents = true
	var pintura: Texture2D = me.telao.pintura("portao")
	pintura.changed.connect(foto.queue_redraw)
	foto.draw.connect(func():
		var e := pintura.get_size() / Vector2(1920, 1080)
		foto.draw_texture_rect_region(pintura, Rect2(Vector2.ZERO, foto.size), Rect2(RECORTE.position * e, RECORTE.size * e)))
	var presos := []
	var d := Fundador.marca(opt, me.criacao.estudio, me.onde.iso)
	d.merge({"arranjo": "placa", "material": "ouro", "efeito": "", "lema": ""}, true)
	presos.append([Emblema.novo(d, true), me.PLACA.grow_individual(-24, -13, -24, -13)])
	for x in me.equipe(): presos.append(x)
	presos.append([me._figura(opt), Rect2(700, 358, 520, 614)])
	for x in presos: foto.add_child(x[0])
	var poe := func():
		var k := foto.size.x / RECORTE.size.x
		foto.custom_minimum_size.y = RECORTE.size.y * k
		for x in presos:
			x[0].position = (x[1].position - RECORTE.position) * k
			x[0].size = x[1].size * k
	foto.resized.connect(poe)
	foto.custom_minimum_size.y = 336
	var j := PrimeiraPagina.nova(opt, me.criacao, me.onde, not me.anterior.is_empty())
	return Ui.coluna([foto, Ui.como_esta(j)], 14)


# ---------------------------------------------------------------- a estante

static func estante(me) -> void:
	var c := Ui.coluna([], 12)
	c.add_child(me.aviso)
	me.aviso.visible = me.aviso.text != ""
	var vazias := []
	for v in me.VAGAS:
		if Mundo.ficha_vaga(v[0]).is_empty(): vazias.append(v[1])
		else: c.add_child(me._lata(v))
	if vazias: c.add_child(Ui.painel(Ui.linha([Icone.no("rolo", 26, Ui.APAGADO), Ui.cresce(Ui.rot("Livres: %s." % ", ".join(vazias), 15, Ui.CINZA, false, true))], 12), 14, Color(Ui.PAINEL, 0.75)))
	var tempo: Array = me._copias()
	if tempo:
		c.add_child(Ui.sombreia(Ui.fixa(Ui.tit("Cópias no tempo", 24), Color("fff3df"))))
		for b in tempo: c.add_child(Ui.cresce(b))
	if Mudanca.pendente(): c.add_child(Ui.bot_ic("rolo", me._traz_claquete, "", 17, "Trazer partidas do Claquete"))
	folha(me, _cabeca("A estante das suas carreiras", me.etapa.bind(0)), [], c, null)
