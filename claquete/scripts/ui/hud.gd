class_name Hud
extends Control
## A moldura fixa do jogo: barra de cima (estúdio, relógio, caixa, busca e a Lia), menu do lado com todos os lugares
## e, no lote, o conselho da produtora, a película das produções e o letreiro de notícias.

const ALTO := 64.0            ## altura da barra de cima
const LADO := 204.0           ## largura do menu com nomes
const LADO_CURTO := 60.0      ## só os ícones

var jogo
var m: Mundo
var nome_l: Label
var estrelas: Control
var data_l: Label
var temp_l: Label
var barra_s: ProgressBar
var bot_vel: Array[Button] = []
var caixa_l: Label
var saldo_l: Label
var lia_b: Button
var conselho: PanelContainer
var fita: HBoxContainer
var fita_caixa: Control
var letreiro: Letreiro
var baixo: VBoxContainer
var menu: PanelContainer
var sombra: Control
var _ult_caixa := 0.0
var _assinatura := ""


static func novo(jogo_) -> Hud:
	var h := Hud.new()
	h.jogo = jogo_
	h.m = jogo_.m
	h.set_anchors_preset(PRESET_FULL_RECT)
	h.mouse_filter = MOUSE_FILTER_IGNORE
	return h


func lado() -> float:
	return LADO_CURTO if jogo.prefs.get_value("geral", "menu_curto", false) else LADO


func _ready() -> void:
	conselho = PanelContainer.new()
	add_child(conselho)
	baixo = Ui.coluna([], 0)
	baixo.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	baixo.offset_left = lado()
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
	sombra = Control.new()
	sombra.mouse_filter = MOUSE_FILTER_IGNORE
	sombra.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	sombra.draw.connect(_sombreia)
	add_child(sombra)
	var topo := PanelContainer.new()
	var s := Ui.caixa(Ui.BARRA, 0)
	s.border_width_bottom = 2
	s.border_color = Color("9a6a20") if not Ui.claro else Color("d9b36a")
	topo.add_theme_stylebox_override("panel", s)
	topo.material = Telao.vidro()
	topo.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	topo.custom_minimum_size.y = ALTO
	topo.add_child(Ui.margem(Ui.linha([_estudio(), Ui.espaco(), _relogio(), Ui.espaco(), _dinheiro(), _comandos()], 16), 12, 5, 14, 6))
	add_child(topo)
	menu = PanelContainer.new()
	menu.set_anchors_and_offsets_preset(PRESET_LEFT_WIDE)
	menu.offset_top = ALTO
	menu.custom_minimum_size.x = lado()
	var sm := Ui.caixa(Ui.BARRA, 0)
	sm.border_width_right = 1
	sm.border_color = Ui.LINHA
	menu.add_theme_stylebox_override("panel", sm)
	menu.material = Telao.vidro()
	add_child(menu)
	conselho.position = Vector2(lado() + 16, ALTO + 14)
	_ult_caixa = m.estudio.caixa
	atualiza()


## Sombra que a moldura joga sobre a tela: dá a ela a espessura de um letreiro.
func _sombreia() -> void:
	var c := Color(0, 0, 0, 0.34 if not Ui.claro else 0.13)
	var z := Color(0, 0, 0, 0)
	var w := sombra.size.x
	var l := lado()
	sombra.draw_polygon(PackedVector2Array([Vector2(l, ALTO), Vector2(w, ALTO), Vector2(w, ALTO + 12), Vector2(l, ALTO + 12)]), PackedColorArray([c, c, z, z]))
	sombra.draw_polygon(PackedVector2Array([Vector2(l, ALTO), Vector2(l + 10, ALTO), Vector2(l + 10, sombra.size.y), Vector2(l, sombra.size.y)]), PackedColorArray([c, z, z, c]))


## Placa rebaixada da moldura, onde ficam a data e o caixa.
static func visor(filho: Control, margem_x := 12) -> PanelContainer:
	var s := Ui.caixa(Color(Ui.CAMPO, 0.78 if not Ui.claro else 0.9), 5, 4, Color(Ui.AMARELO, 0.20) if not Ui.claro else Ui.LINHA)
	s.content_margin_left = margem_x; s.content_margin_right = margem_x
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", s)
	p.size_flags_vertical = SIZE_SHRINK_CENTER
	p.custom_minimum_size.y = 48
	p.add_child(filho)
	return p


## Nome e prestígio. O clique abre o escritório.
func _estudio() -> Control:
	nome_l = Ui.tit(m.estudio.nome.to_upper(), 28)
	Ui.corta(nome_l)
	nome_l.custom_minimum_size.x = 236
	nome_l.tooltip_text = m.estudio.nome
	estrelas = Control.new()
	estrelas.custom_minimum_size = Vector2(100, 18)
	estrelas.draw.connect(func():
		for i in 5:
			var v := clampf(float(m.estudio.prestigio) / 20.0 - i, 0.0, 1.0)
			var r := Rect2(i * 19, 0, 17, 17)
			estrelas.draw_texture_rect(Icone.tex("estrela", 20, Ui.BORDA), r, false)
			if v > 0.03:
				var t := Icone.tex("estrela", 20, Ui.AMARELO)
				estrelas.draw_texture_rect_region(t, Rect2(r.position, Vector2(17 * v, 17)), Rect2(0, 0, t.get_width() * v, t.get_height())))
	var c := Ui.coluna([nome_l, estrelas], -2)
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	var b := Ui.clicavel(c, func(): jogo.ir("escritorio"), false, 3)
	b.tooltip_text = "Abrir o escritório"
	return b


func _relogio() -> Control:
	data_l = Ui.tit("", 26)
	temp_l = Ui.rot("", 12, Ui.CINZA)
	barra_s = Ui.barra(0, Ui.AMARELO, 4)
	temp_l.size_flags_vertical = SIZE_SHRINK_END
	Ui.corta(temp_l)
	Ui.ao_lado(temp_l)
	var esq := Ui.coluna([Ui.linha([data_l, Ui.cresce(Ui.margem(temp_l, 0, 0, 0, 4))], 12), barra_s], 1)
	esq.custom_minimum_size.x = 324
	esq.alignment = BoxContainer.ALIGNMENT_CENTER
	var marcha := Ui.linha([], 3)
	for x in [["pausa", 0, "Pausar (espaço)"], ["play", 1, "Velocidade normal (1)"], ["rapido", 2, "Rápido (2)"], ["turbo", 3, "Muito rápido (3)"]]:
		var b := Ui.bot_ic(x[0], func(): jogo.define_veloc(x[1]), x[2], 18)
		bot_vel.append(b)
		marcha.add_child(b)
	var l := Ui.linha([visor(esq, 14), visor(marcha, 4), Ui.bot_ic("pular", func(): jogo.pular(), "Avançar até acontecer algo importante (4)", 18, "Avançar")], 6)
	var ate := MenuButton.new()
	ate.flat = false
	ate.icon = Icone.tex("desce", 12, Ui.TINTA)
	ate.tooltip_text = "Avançar até uma data"
	ate.size_flags_vertical = SIZE_SHRINK_CENTER
	for e in ["normal", "hover", "pressed", "disabled"]:
		var s: StyleBoxFlat = Ui.tema().get_stylebox(e, "Button").duplicate()
		s.content_margin_left = 7; s.content_margin_right = 7
		ate.add_theme_stylebox_override(e, s)
	ate.custom_minimum_size.y = 34
	ate.about_to_popup.connect(func():
		var pop := ate.get_popup()
		pop.clear()
		for x in jogo.destinos(): pop.add_item("%s   ·   %s" % [x[0], jogo.m.data_curta(x[1])]))
	ate.get_popup().index_pressed.connect(func(i):
		var d: Array = jogo.destinos()
		if i < d.size(): jogo.ir_ate(d[i][0], d[i][1]))
	l.add_child(ate)
	return l


func _dinheiro() -> Control:
	caixa_l = Ui.tit("", 27)
	saldo_l = Ui.rot("", 13, Ui.CINZA)
	var c := Ui.coluna([Ui.ao_lado(caixa_l), Ui.ao_lado(saldo_l)], -5)
	c.custom_minimum_size.x = 150
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	var b := Ui.clicavel(c, func():
		jogo.estado("escritorio").aba = "contas"
		jogo.ir("escritorio"), false, 1)
	b.tooltip_text = "Ver as contas do estúdio"
	return visor(b, 8)


func _comandos() -> Control:
	lia_b = Ui.bot("Lia", func(): jogo.assistente(), true)
	lia_b.icon = Fabrica.busto(lia(), {"idade": 38, "roupa": "blazer", "expr": "sorriso"}, 64, 64)
	lia_b.add_theme_constant_override("icon_max_width", 30)
	lia_b.tooltip_text = "Assistente: o que fazer agora, e quem faz por você (L)"
	return Ui.linha([lia_b, Ui.bot_ic("busca", func(): jogo.busca(), "Procurar pessoa, filme, lugar ou comando (Ctrl+K)", 19),
		Ui.bot_ic("lua" if not Ui.claro else "sol", func(): jogo.troca_modo(), "Mudar para o modo claro" if not Ui.claro else "Mudar para o modo escuro", 19),
		Ui.bot_ic("engrenagem", func(): jogo.menu_pausa(), "Salvar, opções e sair (Esc)", 19)], 6)


# ---------------------------------------------------------------- menu do lado

func _menu() -> void:
	Ui.limpar(menu)
	var curto := lado() == LADO_CURTO
	var c := Ui.coluna([Item.novo("lote", "Lote do estúdio", Ui.AMARELO, jogo.local == "", curto, 0, func(): jogo.fechar())], 0)
	var avisos := Assistente.avisos(m)
	for g in jogo.GRUPOS:
		if curto: c.add_child(Ui.margem(Ui.separador(), 8, 4, 8, 4))
		else: c.add_child(Ui.margem(Ui.sobretitulo(g[0], Ui.APAGADO, 11), 12, 5, 0, 0))
		for k in g[1]:
			c.add_child(Item.novo(jogo.LUGARES[k][4], jogo.CURTOS[k][0], jogo.LUGARES[k][1], jogo.local == k, curto, int(avisos.get(k, 0)), jogo.ir.bind(k)))
	c.add_child(Ui.enche(Ui.espaco()))
	c.add_child(Item.novo("avante" if curto else "voltar", "Recolher o menu" if not curto else "Abrir o menu", Ui.CINZA, false, curto, 0, func():
		jogo._preferencia("menu_curto", not curto)
		jogo.remonta()))
	menu.add_child(Ui.margem(c, 0, 5, 0, 5))


## Um lugar no menu: a cor dele acende da esquerda para a direita quando está aberto ou sob o ponteiro.
class Item extends Control:
	var icone := ""
	var txt := ""
	var cor := Color.WHITE
	var sim := false
	var curto := false
	var n := 0
	var acao := Callable()
	var _luz := 0.0
	var _alvo := 0.0

	static func novo(icone_: String, txt_: String, cor_: Color, sim_: bool, curto_: bool, n_: int, acao_: Callable) -> Item:
		var i := Item.new()
		i.icone = icone_; i.txt = txt_; i.cor = cor_; i.sim = sim_; i.curto = curto_; i.n = n_; i.acao = acao_
		i.custom_minimum_size.y = 31
		i.size_flags_horizontal = SIZE_EXPAND_FILL
		i.focus_mode = FOCUS_ALL
		i.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		i.tooltip_text = txt_ + ("  ·  %d à espera" % n_ if n_ else "")
		i._luz = 1.0 if sim_ else 0.0
		i._alvo = i._luz
		i.set_process(false)
		return i

	func _ready() -> void:
		mouse_entered.connect(_acende.bind(true))
		mouse_exited.connect(_acende.bind(false))
		focus_entered.connect(_acende.bind(true))
		focus_exited.connect(_acende.bind(false))

	func _acende(liga: bool) -> void:
		_alvo = 1.0 if sim else (0.62 if liga or has_focus() else 0.0)
		if Ui.calmo: _luz = _alvo
		set_process(true)

	func _process(dt: float) -> void:
		_luz = move_toward(_luz, _alvo, dt * 7.0)
		queue_redraw()
		if _luz == _alvo: set_process(false)

	func _gui_input(e: InputEvent) -> void:
		if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or e.is_action_pressed("ui_accept"):
			accept_event()
			acao.call()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var forte := Ui.sobre_painel(cor)
		if _luz > 0.01:
			var a := Color(cor, (0.46 if sim else 0.30) * _luz)
			var z := Color(cor, 0.03 * _luz)
			draw_polygon(PackedVector2Array([Vector2(0, 1), Vector2(w, 1), Vector2(w, h - 1), Vector2(0, h - 1)]), PackedColorArray([a, z, z, a]))
			draw_rect(Rect2(0, h * 0.5 - h * 0.36 * _luz, 3, h * 0.72 * _luz), forte)
		var x := (w - 19.0) * 0.5 if curto else 14.0 + 3.0 * _luz
		var tinta := Ui.CINZA.lerp(Ui.TINTA, _luz)
		draw_texture_rect(Icone.tex(icone, 19, forte if sim else Ui.CINZA.lerp(forte, 0.35 + _luz * 0.65)), Rect2(x, (h - 19.0) * 0.5, 19, 19), false)
		if curto:
			if n > 0: draw_circle(Vector2(w - 13, 8), 4.5, Ui.AMARELO, true, -1.0, true)
			return
		var f: Font = Ui.forte if sim else Ui.texto
		draw_string(f, Vector2(x + 30.0, h * 0.5 + 5.5), txt, HORIZONTAL_ALIGNMENT_LEFT, w - x - 34.0 - (30.0 if n > 0 else 0.0), 15, tinta)
		if n > 0:
			var t := str(n)
			var tw: float = maxf(19.0, Ui.forte.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 11.0)
			var r := Rect2(w - tw - 11.0, h * 0.5 - 9.0, tw, 18.0)
			draw_style_box(_bola(), r)
			draw_string(Ui.forte, Vector2(r.position.x, r.position.y + 13.5), t, HORIZONTAL_ALIGNMENT_CENTER, tw, 12, Ui.ESCURO)

	static var _bl: StyleBoxFlat
	static func _bola() -> StyleBoxFlat:
		if _bl == null:
			_bl = Ui.caixa(Ui.AMARELO, 6)
		return _bl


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
			var s: StyleBoxFlat = Ui.caixa(Ui.AMARELO if sim else (Color.TRANSPARENT if e == "normal" else Ui.SOBRE), 3, 8)
			bot_vel[i].add_theme_stylebox_override(e, s)
		bot_vel[i].icon = Icone.tex(["pausa", "play", "rapido", "turbo"][i], 18, Ui.ESCURO if sim else Ui.TINTA)


func modo(no_lote: bool) -> void:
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
	saldo_l.add_theme_color_override("font_color", Ui.BOM if d > 0.004 else (Ui.CINZA if d > -0.004 else Ui.RUIM))
	_ult_caixa = m.estudio.caixa
	_aconselha()
	_fita()
	_menu()
	letreiro.enche(m)


func _fita() -> void:
	Ui.limpar(fita)
	var fs := m.meus().filter(func(f): return f.fase not in ["catalogo", "cancelado"])
	for f in fs.slice(0, 4):
		fita.add_child(_quadro(f))
	var novo := Ui.clicavel(Ui.linha([Icone.no("mais", 26, Ui.AMARELO), Ui.rot("Novo projeto", 16, Ui.TINTA, true)], 8), func(): jogo.ir("roteiros"), false, 14, Ui.PAINEL2)
	novo.custom_minimum_size = Vector2(170, 84)
	fita.add_child(novo)


func _quadro(f: Dictionary) -> Control:
	var s := situacao(m, f)
	var tx := Ui.coluna([Ui.corta(Ui.rot(f.titulo, 16, Ui.TINTA, true)), Ui.corta(Ui.rot(s.txt, 13, s.cor)), Ui.barra(s.pct, s.cor, 6)], 3)
	tx.custom_minimum_size.x = 176
	tx.alignment = BoxContainer.ALIGNMENT_CENTER
	var q := Ui.clicavel(Ui.linha([Poster.novo(m, f, 48), tx], 10), jogo.abrir_filme.bind(f.id), false, 6, Ui.PAINEL2)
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
	var ts := Assistente.tarefas(m).filter(func(x): return not Assistente.cuida(m, x.area))
	var t: Dictionary = ts[0] if ts else {}
	var s := "%s|%s|%d" % [t.get("id", ""), t.get("txt", ""), ts.size()]
	if s == _assinatura and conselho.get_child_count() > 0: return
	_assinatura = s
	Ui.limpar(conselho)
	conselho.add_theme_stylebox_override("panel", Ui.caixa(Color(Ui.PAINEL, 0.96), 8, 14, Ui.BORDA))
	var tx := Ui.rot(t.get("txt", "Deixe o tempo correr ou visite um prédio do lote."), 15, Ui.CINZA, false, true)
	tx.custom_minimum_size.x = 292
	var bs := Ui.linha([], 8)
	if t: bs.add_child(Ui.bot(t.ir if t.faz == "" else "Resolver", func(): jogo.lia._ir(t.lugar, t.get("aba", ""), t.filme, t.get("sel", "")), true))
	if ts.size() > 1 or t.get("faz", "") != "": bs.add_child(Ui.bot("Ver com a Lia" if ts.size() < 2 else "Mais %d com a Lia" % (ts.size() - 1), func(): jogo.assistente()))
	var col := Ui.coluna([Ui.rot("PRÓXIMO PASSO" if t else "TUDO EM DIA", 12, Ui.APAGADO, true), Ui.larg(Ui.rot(t.get("titulo", "O estúdio está andando"), 18, Ui.TINTA, true, true), 292), tx, Ui.margem(bs, 0, 6, 0, 0)], 3)
	conselho.add_child(col)
	conselho.size = Vector2.ZERO
	if not get_tree().process_frame.is_connected(conselho.reset_size): get_tree().process_frame.connect(conselho.reset_size, CONNECT_ONE_SHOT)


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
