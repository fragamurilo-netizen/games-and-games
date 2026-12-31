class_name InicioCel
extends Control
## A primeira tela do celular: o lote vivo no alto e, na folha que sobe sobre ele, a data, o próximo passo, as produções,
## a saúde do estúdio e o diário do que aconteceu. Puxar a folha para baixo mostra o lote inteiro.

const ALCA := 20.0
var jogo
var m: Mundo
var claquete: Hud.Claquete
var _folha: PanelContainer
var _rola: ScrollContainer
var _corpo: BoxContainer
var _faixa: BoxContainer
var _viagem: PanelContainer
var _baixa := false            ## a folha está recolhida e o lote ocupa a tela
var _agarra := -1.0
var _de := 0.0
var _assin := ""
var _aba := "casa"
var _tw: Tween


static func novo(j) -> InicioCel:
	var i := InicioCel.new()
	i.jogo = j
	i.m = j.m
	i.mouse_filter = MOUSE_FILTER_IGNORE
	i._aba = j.estado("inicio").get("aba", "casa")
	return i


func _ready() -> void:
	_folha = PanelContainer.new()
	var s := Ui.caixa(Ui.FUNDO, 0, 0)
	s.corner_radius_top_left = 20; s.corner_radius_top_right = 20
	s.border_width_top = 1
	s.border_color = Ui.BORDA
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_size = 14
	_folha.add_theme_stylebox_override("panel", s)
	add_child(_folha)
	var alca := Control.new()
	alca.custom_minimum_size.y = ALCA
	alca.mouse_filter = MOUSE_FILTER_PASS
	alca.draw.connect(func(): alca.draw_style_box(Ui.caixa(Ui.BORDA, 3), Rect2(alca.size.x * 0.5 - 21, 8, 42, 4)))
	claquete = Hud.Claquete.new()
	claquete.custom_minimum_size.x = 0
	claquete.mouse_filter = MOUSE_FILTER_PASS
	_faixa = Ui.linha([Ui.cresce(claquete), Ui.bot_ic("calendario", tempo, "Escolher até quando avançar", 22)], 8)
	_viagem = PanelContainer.new()
	_viagem.visible = false
	var cab := Ui.coluna([alca, Ui.margem(_faixa, Cel.MARGEM, 0, Cel.MARGEM, 4), _viagem], 0)
	cab.mouse_filter = MOUSE_FILTER_STOP
	_faixa.mouse_filter = MOUSE_FILTER_PASS
	_faixa.get_parent().mouse_filter = MOUSE_FILTER_PASS
	cab.gui_input.connect(_puxa)
	_corpo = Ui.coluna([], 18)
	_rola = ScrollContainer.new()
	_rola.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	Ui.enche(_rola)
	var mg := Ui.margem(_corpo, Cel.MARGEM, 8, Cel.MARGEM, 40)
	Ui.cresce(mg)
	_rola.add_child(mg)
	_folha.add_child(Ui.coluna([cab, _rola], 0))
	resized.connect(_mede)
	_mede()


## Altura da folha: aberta deixa 36% da tela para o lote.
func _alto_y() -> float:
	return size.y - 98.0 if _baixa else roundf(size.y * 0.33)


func _mede() -> void:
	if size.y < 10.0: return
	_folha.position = Vector2(0, _alto_y())
	_folha.size = Vector2(size.x, size.y - roundf(size.y * 0.33))
	_encaixa_lote(true)


## O lote desenha só na parte que a folha não cobre, para o portão ficar sempre no meio do que se vê.
func _encaixa_lote(ja := false) -> void:
	var l: Lote = jogo.lote
	if not is_instance_valid(l): return
	l.set_anchors_preset(PRESET_TOP_LEFT)
	l.position = Vector2(0, HudCel.alto())
	l.size = Vector2(size.x, _alto_y() + 22.0)
	l.centra(CenaIso.tela(58, 56) if not _baixa else CenaIso.tela(58, 58), 0.46 if not _baixa else 0.62, ja)


func recolhe() -> bool:
	if not _baixa or not is_visible_in_tree(): return false
	_abre(false)
	return true


func _abre(baixa: bool) -> void:
	_baixa = baixa
	Sons.toque("passa")
	if _tw and _tw.is_valid(): _tw.kill()
	if Ui.calmo:
		_mede()
		return
	_tw = create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_tw.tween_property(_folha, "position:y", _alto_y(), 0.34)
	_encaixa_lote()


func _puxa(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_agarra = e.global_position.y
			_de = _folha.position.y
		elif _agarra >= 0.0:
			var foi: float = e.global_position.y - _agarra
			_agarra = -1.0
			if absf(foi) < Cel.FOLGA: _abre(not _baixa)
			elif absf(foi) > 46.0: _abre(foi > 0.0)
			else: _abre(_baixa)
	elif e is InputEventMouseMotion and _agarra >= 0.0:
		_folha.position.y = clampf(_de + e.global_position.y - _agarra, roundf(size.y * 0.33), size.y - 98.0)


# ---------------------------------------------------------------- conteúdo

func atualiza() -> void:
	claquete.mostra(m.data_txt().to_upper(), Bilheteria.temporada(m.semana % 52).nome, m.semana)
	viagem()
	Ui.limpar(_corpo)
	_corpo.add_child(_passo())
	_corpo.add_child(_producoes())
	_corpo.add_child(_saude())
	_corpo.add_child(_diario())
	Cel.cabe(_corpo, maxf(300.0, size.x) - Cel.MARGEM * 2)


## Enquanto o tempo corre até uma data marcada: o destino, quanto falta e o jeito de desistir.
func viagem() -> void:
	if _viagem == null: return
	var d: Dictionary = jogo.destino
	_viagem.visible = not d.is_empty() and int(d.get("ate", 0)) > m.semana
	Ui.limpar(_viagem)
	if not _viagem.visible: return
	var s := Ui.caixa(Color(Ui.AMARELO, 0.14), 0, 8)
	s.content_margin_left = Cel.MARGEM; s.content_margin_right = Cel.MARGEM
	_viagem.add_theme_stylebox_override("panel", s)
	var falta := int(d.ate) - m.semana
	_viagem.add_child(Ui.linha([Ui.cresce(Ui.coluna([Ui.corta(Ui.rot(d.nome, 16, Ui.TINTA, true)), Ui.rot("Falta %s" % Mundo.semanas_txt(falta) if falta == 1 else "Faltam %s" % Mundo.semanas_txt(falta), 13, Ui.CINZA)], 0)),
		Ui.bot("Parar" if jogo.veloc > 0 else "Seguir", func(): jogo.define_veloc(0) if jogo.veloc > 0 else jogo.pular()), Ui.bot_ic("fechar", jogo.desiste, "Desistir desta data", 15)], 8))


## O conselho da Lia: uma coisa de cada vez, com o botão que resolve.
func _passo() -> Control:
	var ts := Assistente.tarefas(m).filter(func(x): return not Assistente.cuida(m, x.area))
	var t: Dictionary = ts[0] if ts else {}
	var ms := Missao.tarefa(m)
	var tinta := Pecas.TINTA_PAPEL
	var rosto := Hud.Medalha.nova(Fabrica.busto(Hud.lia(), {"idade": 38, "roupa": "blazer", "expr": "sorriso" if not t or t.urg != "agora" else "serio"}, 176, 176, "retrato"), 62.0, Ui.AMARELO)
	rosto.size_flags_vertical = SIZE_SHRINK_BEGIN
	var tit := Ui.fixa(Ui.rot(ms.get("titulo", t.get("titulo", "O estúdio está andando")), 19, tinta, true, true), tinta)
	var txt := Ui.fixa(Ui.rot(ms.get("txt", t.get("txt", "Toque em Avançar para o tempo correr, ou visite um prédio do lote.")), 15, tinta, false, true), Color("4a4136"))
	var c := Ui.coluna([Ui.linha([rosto, Ui.cresce(Ui.coluna([Ui.fixa(Ui.sobretitulo(ms.get("curto", ms.get("sobre", "Próximo passo" if t else "Tudo em dia")), Ui.CINZA, 12), Color("8a5a1c")), tit, txt], 2))], 12)], 12)
	if ms:
		var bs := Ui.linha([], 8)
		if ms.get("pronta", false): bs.add_child(Ui.cresce(Ui.bot("Fechar a lata", func(): Missao.pronta(jogo), true)))
		elif ms.lugar != "": bs.add_child(Ui.cresce(Ui.bot("Me leva lá", func(): Missao.ir(jogo, ms), true)))
		bs.add_child(Ui.cresce(Pecas.bot_papel("Ver a missão", func(): Missao.abrir(jogo))))
		c.add_child(bs)
	elif t:
		var bs := Ui.linha([], 8)
		bs.add_child(Ui.cresce(Ui.bot(t.ir if t.faz == "" else "Resolver", func(): jogo.lia._ir(t.lugar, t.get("aba", ""), t.filme, t.get("sel", "")), true)))
		bs.add_child(Ui.cresce(Pecas.bot_papel("Falar com a Lia" if ts.size() < 2 else "Ver mais %d" % (ts.size() - 1), jogo.assistente)))
		c.add_child(bs)
	else: c.add_child(Pecas.bot_papel("Falar com a Lia", jogo.assistente))
	var f := Pecas.folha(c, 14)
	(f.get_theme_stylebox("panel") as StyleBoxFlat).set_corner_radius_all(14)
	return f


static func titulo(t: String, extra: Control = null) -> Control:
	var l := Ui.linha([Ui.tit(t, 25)], 8)
	l.add_child(Ui.espaco())
	if extra: l.add_child(extra)
	return l


static func ver_tudo(txt: String, acao: Callable) -> Button:
	var b := Ui.bot(txt, acao)
	for e in ["normal", "hover", "pressed"]:
		var s := Ui.caixa(Color.TRANSPARENT if e != "pressed" else Ui.SOBRE, 6, 8)
		b.add_theme_stylebox_override(e, s)
	b.add_theme_font_size_override("font_size", 14)
	b.add_theme_color_override("font_color", Ui.legivel(Ui.AMARELO))
	return b


func _producoes() -> Control:
	var fs := m.meus().filter(func(f): return f.fase not in ["catalogo", "cancelado"])
	var l := Ui.linha([], 10)
	for f in fs: l.add_child(_cartao(f))
	var novo := Ui.clicavel(Ui.coluna([Ui.enche(Ui.espaco()), Icone.no("mais", 30, Ui.AMARELO), Ui.ao_lado(Ui.rot("Novo\nprojeto", 15, Ui.TINTA, true), HORIZONTAL_ALIGNMENT_CENTER), Ui.enche(Ui.espaco())], 6), jogo.ir.bind("roteiros"), false, 10, Ui.PAINEL2)
	novo.custom_minimum_size = Vector2(112, 0)
	l.add_child(novo)
	return Ui.coluna([titulo("Em produção", ver_tudo("Meus filmes", jogo.ir.bind("filmes"))), de_lado(l)], 6)


## Fileira que corre para o lado, até a beira da tela.
static func de_lado(l: Control) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	s.set_meta("cel_rola", true)
	s.size_flags_horizontal = SIZE_EXPAND_FILL
	s.add_child(l)
	return s


func _cartao(f: Dictionary) -> Control:
	var s := Hud.situacao(m, f)
	var tx := Ui.coluna([Ui.rot(f.titulo, 16, Ui.TINTA, true, true), Ui.rot(s.txt, 13, s.cor, false, true)], 2)
	var nome: Label = tx.get_child(0)
	nome.max_lines_visible = 2
	nome.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tx.get_child(1).max_lines_visible = 2
	Ui.cresce(tx)
	var vao := Ui.espaco()
	vao.size_flags_vertical = SIZE_EXPAND_FILL
	tx.add_child(vao)
	tx.add_child(Ui.barra(s.pct, s.cor, 6))
	var q := Ui.clicavel(Ui.linha([Poster.novo(m, f, 70), tx], 11), jogo.abrir_filme.bind(f.id), false, 9, Ui.PAINEL2)
	q.custom_minimum_size = Vector2(238, 0)
	return q


## Quatro medidores, como num boletim: um olhar diz se a casa vai bem.
func _saude() -> Control:
	var ls := m.lancados()
	var media := func(k: String) -> float:
		if ls.is_empty(): return -1.0
		var s := 0.0
		for f in ls.slice(-6): s += float(f.get(k, 0.0))
		return s / minf(6.0, ls.size())
	var g := Ui.coluna([], 11)
	for x in [["trofeu", "Prestígio", float(m.estudio.prestigio), "premios"], ["jornal", "Crítica", media.call("critica"), "jornal"], ["coracao", "Público", media.call("publico_nota"), "dados"], ["megafone", "Imprensa", float(m.bastidores.get("imprensa", 50.0)), "jornal"]]:
		var v: float = x[2]
		var num := Ui.larg(Ui.ao_lado(Ui.rot("%d" % roundi(v) if v >= 0.0 else "sem estreia", 15, Ui.TINTA if v >= 0.0 else Ui.CINZA, v >= 0.0)), 34 if v >= 0.0 else 84)
		var b := Ui.barra(maxf(0.0, v), Color.TRANSPARENT, 10.0)
		g.add_child(Ui.linha([Icone.no(x[0], 20, Ui.CINZA), Ui.larg(Ui.rot(x[1], 15), 78), b, num], 10))
	return Ui.coluna([titulo("Como vai a casa", ver_tudo("Estatísticas", jogo.ir.bind("dados"))), Ui.painel(g, 14)], 6)


# ---------------------------------------------------------------- diário

const FIGURAS := {"estudio": "casa", "estreia": "bilhete", "premio": "trofeu", "festival": "globo", "set": "claquete", "producao": "claquete", "serie": "tv", "talento": "binoculo", "rival": "fogo", "bilheteria": "bilhete", "elenco": "pessoas"}

func _meu(n: Dictionary) -> bool:
	return n.tipo == "estudio" or (n.filme != "" and m.filmes.has(n.filme) and m.filmes[n.filme].estudio == "jogador")


func _diario() -> Control:
	var c := Ui.coluna([], 0)
	var ns := m.noticias.filter(func(n): return _aba == "mundo" or _meu(n)).slice(0, 26)
	var s := -1
	for n in ns:
		if n.s != s:
			s = n.s
			c.add_child(Ui.margem(Ui.rot("Nesta semana" if s == m.semana else m.data_txt(s), 14, Ui.legivel(Ui.AMARELO) if s == m.semana else Ui.CINZA, true), 0, 10 if c.get_child_count() else 4, 0, 4))
		c.add_child(_linha(n))
	if ns.is_empty(): c.add_child(Ui.rot("O diário começa com a sua primeira decisão.", 15, Ui.CINZA, false, true))
	var troca := Ui.escolha([["casa", "Estúdio"], ["mundo", "Mundo"]], _aba, func(v):
		_aba = v
		jogo.estado("inicio").aba = v
		atualiza.call_deferred(), 14)
	troca.size_flags_horizontal = SIZE_SHRINK_END
	troca.custom_minimum_size.x = 160
	return Ui.coluna([titulo("Diário", troca), c], 6)


func _linha(n: Dictionary) -> Control:
	var fig: Control
	if n.filme != "" and m.filmes.has(n.filme): fig = Poster.novo(m, m.filmes[n.filme], 30)
	else:
		fig = Icone.no(FIGURAS.get(n.tipo, "jornal"), 20, Ui.APAGADO)
		fig.custom_minimum_size.x = 30
		fig.size_flags_vertical = SIZE_SHRINK_BEGIN
	var acao := Callable()
	if n.filme != "" and m.filmes.has(n.filme): acao = jogo.abrir_obra.bind(n.filme)
	elif n.get("quem", "") != "" and not m.pessoa(n.quem).is_empty(): acao = jogo.abrir_pessoa.bind(n.quem)
	else: acao = jogo.ir.bind("jornal")
	return Ui.clicavel(Ui.linha([fig, Ui.cresce(Ui.rot(n.txt, 16, Ui.TINTA, false, true))], 11), acao, false, 6)


# ---------------------------------------------------------------- até quando avançar

func tempo() -> void:
	var c := Ui.coluna([], 4)
	var anda := func(n: int) -> Callable: return func():
		jogo._fecha_camada()
		jogo.ir_ate("Mais %s" % Mundo.semanas_txt(n), m.semana + n)
	c.add_child(FolhaCel.item(HudCel._bolinha("pular"), "Até algo importante", "Para na próxima decisão, estreia ou mudança de fase", func(): jogo._fecha_camada(); jogo.pular()))
	c.add_child(FolhaCel.item(HudCel._bolinha("play"), "Uma semana", "", anda.call(1)))
	c.add_child(FolhaCel.item(HudCel._bolinha("rapido"), "Quatro semanas", "", anda.call(4)))
	var ds: Array = jogo.destinos()
	if ds: c.add_child(Ui.margem(Ui.rot("Até uma data", 14, Ui.CINZA, true), 8, 8, 0, 0))
	for d in ds.slice(0, 6): c.add_child(FolhaCel.item(HudCel._bolinha("calendario", Ui.CINZA), d[0], "Daqui a %s" % Mundo.semanas_txt(int(d[1]) - m.semana), func():
		jogo._fecha_camada()
		jogo.ir_ate(d[0], int(d[1]))))
	c.add_child(Ui.margem(Ui.separador(), 0, 6, 0, 6))
	c.add_child(FolhaCel.item(HudCel._bolinha("grade", Ui.CINZA), "Abrir a agenda", "O ano inteiro, com as suas datas e as cópias para voltar no tempo", func(): jogo._fecha_camada(); jogo.agenda()))
	FolhaCel.abrir(jogo, "Avançar até quando?", c, true, null, m.data_txt())
