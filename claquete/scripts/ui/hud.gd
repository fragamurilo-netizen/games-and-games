class_name Hud
extends Control
## Tudo o que flutua sobre o lote: claquete com o nome do estúdio, relógio, caixa, produtora que aconselha,
## película com as produções e letreiro de notícias.

var jogo
var m: Mundo
var fundo: ColorRect
var nome_l: Label
var estrelas: Control
var data_l: Label
var temp_l: Label
var barra_s: ProgressBar
var bot_vel: Array[Button] = []
var caixa_l: Label
var saldo_l: Label
var conselho: PanelContainer
var fita: HBoxContainer
var fita_caixa: Control
var letreiro: Letreiro
var baixo: VBoxContainer
var _ult_caixa := 0.0
var _assinatura := ""


static func novo(jogo_) -> Hud:
	var h := Hud.new()
	h.jogo = jogo_
	h.m = jogo_.m
	h.set_anchors_preset(PRESET_FULL_RECT)
	h.mouse_filter = MOUSE_FILTER_IGNORE
	return h


func _ready() -> void:
	fundo = ColorRect.new()
	fundo.color = Ui.FUNDO
	fundo.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	fundo.offset_bottom = 92
	add_child(fundo)
	var topo := Ui.linha([_claquete(), Ui.espaco(), _relogio(), Ui.espaco(), _dinheiro()], 14)
	topo.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	topo.offset_left = 16; topo.offset_right = -16; topo.offset_top = 10
	topo.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(topo)
	conselho = PanelContainer.new()
	conselho.position = Vector2(16, 104)
	add_child(conselho)
	baixo = Ui.coluna([], 0)
	baixo.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	baixo.grow_vertical = GROW_DIRECTION_BEGIN
	baixo.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(baixo)
	fita_caixa = Control.new()
	fita_caixa.custom_minimum_size.y = 118
	fita_caixa.mouse_filter = MOUSE_FILTER_IGNORE
	fita_caixa.draw.connect(_pelicula)
	fita = Ui.linha([], 8)
	fita.position = Vector2(16, 17)
	fita_caixa.add_child(fita)
	baixo.add_child(fita_caixa)
	letreiro = Letreiro.new()
	letreiro.jogo = jogo
	baixo.add_child(letreiro)
	_ult_caixa = m.estudio.caixa
	atualiza()


func _cartao(filho: Control, listras := false) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Ui.caixa(Color(Ui.PAINEL, 0.97), 5, 0, Color("3d475a")))
	if listras:
		p.add_child(Ui.coluna([Ui.faixa(Color("e9e9e4"), 12), Ui.margem(filho, 14, 2, 14, 6)], 0))
	else:
		p.add_child(Ui.margem(filho, 14, 7, 14, 7))
	p.size_flags_vertical = SIZE_SHRINK_BEGIN
	p.custom_minimum_size.y = 72
	return p


func _claquete() -> Control:
	nome_l = Ui.tit(m.estudio.nome.to_upper(), 29, Ui.AMARELO)
	estrelas = Control.new()
	estrelas.custom_minimum_size = Vector2(132, 26)
	estrelas.size_flags_vertical = SIZE_SHRINK_CENTER
	estrelas.mouse_filter = MOUSE_FILTER_STOP
	estrelas.draw.connect(func():
		for i in 5:
			var v := clampf(float(m.estudio.prestigio) / 20.0 - i, 0.0, 1.0)
			var r := Rect2(i * 26, 1, 24, 24)
			estrelas.draw_texture_rect(Icone.tex("estrela", 24, Color("3a4457")), r, false)
			if v > 0.03:
				var t := Icone.tex("estrela", 24, Ui.AMARELO)
				estrelas.draw_texture_rect_region(t, Rect2(r.position, Vector2(24 * v, 24)), Rect2(0, 0, t.get_width() * v, t.get_height())))
	Ui.corta(nome_l)
	nome_l.custom_minimum_size.x = 224
	nome_l.tooltip_text = m.estudio.nome
	var botao := Ui.bot_ic("casa", jogo.ir.bind("diretoria"), "Abrir a diretoria", 20, "Diretoria")
	return _cartao(Ui.linha([nome_l, estrelas, botao], 12), true)


func _relogio() -> Control:
	data_l = Ui.tit("", 28)
	data_l.custom_minimum_size.x = 214
	temp_l = Ui.rot("", 13, Ui.CINZA)
	barra_s = Ui.barra(0, Ui.AMARELO, 5)
	var esq := Ui.coluna([data_l, temp_l, barra_s], 0)
	esq.custom_minimum_size.x = 230
	var l := Ui.linha([esq], 6)
	for x in [["pausa", 0, "Pausar (espaço)"], ["play", 1, "Velocidade normal (1)"], ["rapido", 2, "Rápido (2)"], ["turbo", 3, "Muito rápido (3)"]]:
		var b := Ui.bot_ic(x[0], func(): jogo.define_veloc(x[1]), x[2], 18)
		bot_vel.append(b)
		l.add_child(b)
	l.add_child(Ui.bot_ic("pular", func(): jogo.pular(), "Avançar até acontecer algo (4)", 18))
	return _cartao(l)


func _dinheiro() -> Control:
	caixa_l = Ui.tit("", 34)
	caixa_l.custom_minimum_size.x = 150
	saldo_l = Ui.rot("", 14, Ui.CINZA)
	var b := Ui.bot_ic("engrenagem", func(): jogo.menu_pausa(), "Salvar, opções e sair (Esc)", 18)
	return _cartao(Ui.linha([Ui.coluna([caixa_l, saldo_l], -4), b], 16))


## Buracos da película, em cima e embaixo dos quadros.
func _pelicula() -> void:
	var c := fita_caixa
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(0.03, 0.035, 0.05, 0.94))
	var x := 8.0
	while x < c.size.x:
		for y in [5.0, c.size.y - 13.0]:
			c.draw_style_box(_furo(), Rect2(x, y, 13, 8))
		x += 25.0


static var _fr: StyleBoxFlat
static func _furo() -> StyleBoxFlat:
	if _fr == null:
		_fr = Ui.caixa(Color("cfd5de"), 2)
	return _fr


# ---------------------------------------------------------------- atualização

func tic(frac: float) -> void:
	barra_s.value = frac * 100.0


func marca_veloc(v: int) -> void:
	for i in bot_vel.size():
		var sim := i == v
		for e in ["normal", "hover"]:
			var s: StyleBoxFlat = Ui.caixa(Ui.AMARELO if sim else (Color("2b3343") if e == "normal" else Color("38435a")), 4, 8, Ui.AMARELO if sim else Color("48536a"))
			bot_vel[i].add_theme_stylebox_override(e, s)
		bot_vel[i].icon = Icone.tex(["pausa", "play", "rapido", "turbo"][i], 18, Ui.ESCURO if sim else Ui.TINTA)


func modo(no_lote: bool) -> void:
	fundo.visible = not no_lote
	conselho.visible = no_lote
	fita_caixa.visible = no_lote
	letreiro.visible = no_lote


func atualiza() -> void:
	nome_l.text = m.estudio.nome.to_upper()
	estrelas.tooltip_text = "Prestígio: %d de 100" % m.estudio.prestigio
	estrelas.queue_redraw()
	data_l.text = m.data_txt().to_upper()
	temp_l.text = Bilheteria.temporada(m.semana % 52).nome
	caixa_l.text = m.dinheiro(m.estudio.caixa)
	caixa_l.add_theme_color_override("font_color", Ui.RUIM if m.estudio.caixa < 0 else Ui.TINTA)
	var d: float = m.estudio.caixa - _ult_caixa
	saldo_l.text = "%s%s nesta semana" % ["+" if d > 0 else "", m.dinheiro(d)] if absf(d) > 0.004 else "caixa do estúdio"
	saldo_l.add_theme_color_override("font_color", Ui.BOM if d > 0.004 else (Ui.CINZA if d > -0.004 else Color("e0a79f")))
	_ult_caixa = m.estudio.caixa
	_aconselha()
	_fita()
	letreiro.enche(m)


func _fita() -> void:
	Ui.limpar(fita)
	var fs := m.meus().filter(func(f): return f.fase not in ["catalogo", "cancelado"])
	for f in fs.slice(0, 5):
		fita.add_child(_quadro(f))
	var novo := Ui.clicavel(Ui.linha([Icone.no("mais", 26, Ui.AMARELO), Ui.rot("Novo projeto", 16, Ui.TINTA, true)], 8), func(): jogo.ir("roteiros"), false, 14, Color("1f2633"))
	novo.custom_minimum_size = Vector2(170, 84)
	fita.add_child(novo)


func _quadro(f: Dictionary) -> Control:
	var s := situacao(m, f)
	var tx := Ui.coluna([Ui.corta(Ui.rot(f.titulo, 16, Ui.TINTA, true)), Ui.corta(Ui.rot(s.txt, 13, s.cor)), Ui.barra(s.pct, s.cor, 6)], 3)
	tx.custom_minimum_size.x = 176
	tx.alignment = BoxContainer.ALIGNMENT_CENTER
	var q := Ui.clicavel(Ui.linha([Poster.novo(m, f, 48), tx], 10), jogo.abrir_filme.bind(f.id), false, 6, Color("1a202b"))
	q.custom_minimum_size = Vector2(252, 84)
	return q


static func situacao(m_: Mundo, f: Dictionary) -> Dictionary:
	var pct := 0.0
	var t: String = Producao.NOME_FASE[f.fase]
	var cor := Ui.CINZA
	if f.fase in Producao.FASES:
		var tot := 0.0
		var ja := 0.0
		for i in 3:
			var n: String = Producao.FASES[i]
			tot += float(f.prazo[n])
			if i < Producao.FASES.find(f.fase): ja += float(f.prazo[n])
		pct = 100.0 * (ja + f.semana_fase) / tot
		t += ", %d sem." % int(f.prazo[f.fase] - f.semana_fase)
		cor = Ui.MEDIO
	elif f.fase == "desenvolvimento":
		var falta := m_.motivo_sem_sinal(f)
		t = "Pronto para o sinal verde" if falta == "" else falta
		cor = Ui.BOM if falta == "" else Ui.RUIM
	elif f.fase == "pronto":
		pct = 100.0
		t = "Estreia em %d sem." % (f.data - m_.semana) if f.data >= 0 else "Pronto. Marque a estreia"
		cor = Ui.CINZA if f.data >= 0 else Ui.RUIM
	elif f.fase == "cartaz":
		pct = 100.0
		t = "Em cartaz, " + m_.dinheiro(f.bilheteria)
		cor = Ui.BOM
	return {"txt": t, "pct": pct, "cor": cor}


# ---------------------------------------------------------------- produtora executiva

static func lia() -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = 41
	return Fisico.sortear(r, {"fem": 1.0, "regiao": "america_latina", "cabelo": "chanel", "cor": "castanho_escuro", "oculos": "redondo", "pele": 0.42, "barba": ""})


func _aconselha() -> void:
	var c := conselheira()
	var s := str(c.txt)
	if s == _assinatura and conselho.get_child_count() > 0:
		return
	_assinatura = s
	Ui.limpar(conselho)
	conselho.add_theme_stylebox_override("panel", Ui.caixa(Color(Ui.PAINEL, 0.95), 5, 10, Color("3d475a")))
	var t := TextureRect.new()
	t.texture = Fabrica.busto(lia(), {"idade": 38, "roupa": "blazer", "expr": "sorriso"}, 104, 112)
	t.custom_minimum_size = Vector2(80, 86)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.size_flags_vertical = SIZE_SHRINK_BEGIN
	var tx := Ui.rot(c.txt, 15, Ui.TINTA, false, true)
	tx.custom_minimum_size.x = 236
	var col := Ui.coluna([Ui.rot("Lia, sua produtora", 13, Ui.CINZA, true), tx], 3)
	if c.has("bot"):
		var b := Ui.bot(c.bot, c.acao)
		b.size_flags_horizontal = SIZE_SHRINK_BEGIN
		col.add_child(b)
	conselho.add_child(Ui.linha([t, col], 12))
	conselho.size = Vector2.ZERO


func conselheira() -> Dictionary:
	var fs := m.meus()
	var ativos := fs.filter(func(f): return f.fase not in ["catalogo", "cancelado"])
	if m.estudio.caixa < 0:
		return {"txt": "O caixa está negativo há %d semana(s). Com 16 semanas assim o banco fecha a conta." % m.estudio.negativo, "bot": "Ver as finanças", "acao": func(): jogo.ir("escritorio")}
	for f in ativos:
		if f.fase == "pronto" and f.data < 0:
			return {"txt": "%s está pronto. Falta escolher a data e a campanha." % f.titulo, "bot": "Planejar a estreia", "acao": jogo.abrir_filme.bind(f.id)}
	for f in ativos:
		if f.fase == "desenvolvimento" and int(f.get("reescrita_ate", 0)) <= m.semana:
			var falta := Producao.falta(f)
			if falta:
				return {"txt": "%s ainda procura %s." % [f.titulo, falta[0] if falta.size() == 1 else "%d pessoas" % falta.size()], "bot": "Montar a equipe", "acao": jogo.abrir_filme.bind(f.id)}
			return {"txt": "%s tem elenco e direção. Quando quiser, dê o sinal verde." % f.titulo, "bot": "Abrir o projeto", "acao": jogo.abrir_filme.bind(f.id)}
	if ativos.is_empty():
		return {"txt": "Todo filme começa por um roteiro. A casa dos roteiros tem %d textos à venda esta semana." % m.roteiros.size(), "bot": "Ver os roteiros", "acao": func(): jogo.ir("roteiros")}
	if ativos.size() < 3 and m.estudio.caixa > 20.0:
		return {"txt": "Temos caixa para mais um projeto. Estúdio parado custa %s por semana." % m.dinheiro(m.custo_fixo()), "bot": "Ver os roteiros", "acao": func(): jogo.ir("roteiros")}
	return {"txt": "Tudo andando. Deixe o tempo correr ou visite um prédio do lote."}


## Letreiro de notícias que corre no pé da tela.
class Letreiro extends Control:
	var jogo
	var itens := []
	var x := 0.0
	var total := 1.0

	func _init() -> void:
		custom_minimum_size.y = 30
		clip_contents = true
		mouse_default_cursor_shape = CURSOR_POINTING_HAND

	func enche(m: Mundo) -> void:
		itens.clear()
		total = 0.0
		for n in m.noticias.slice(0, 14):
			var meu: bool = n.filme != "" and m.filmes.has(n.filme) and m.filmes[n.filme].estudio == "jogador"
			var w := Ui.forte.get_string_size(n.txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			itens.append([n.txt, w, meu or n.tipo == "estudio"])
			total += w + 56.0
		queue_redraw()

	func _process(dt: float) -> void:
		if visible and not itens.is_empty():
			x = fposmod(x + dt * 58.0, maxf(1.0, total))
			queue_redraw()

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			jogo.ir("jornal")

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("2a0d14"))
		draw_rect(Rect2(0, 0, size.x, 1), Color("7a2a3c"))
		if itens.is_empty():
			return
		var px := -x
		while px < size.x:
			for i in itens:
				if px + i[1] > 0 and px < size.x:
					draw_string(Ui.forte, Vector2(px, 21), i[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Ui.AMARELO if i[2] else Color("f3dfe2"))
					draw_texture_rect(Icone.tex("estrela", 10, Color("a34a5d")), Rect2(px + i[1] + 23, 10, 10, 10), false)
				px += i[1] + 56.0
