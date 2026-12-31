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
var marca_g: CenterContainer
var _marca_h := 0
var claquete: Claquete
var bot_vel: Array[Button] = []
var caixa_l: Label
var pular_b: Button
var agenda_b: Button
var contagem: Contagem          ## quanto falta até a data marcada na Agenda
var _larg := 0.0               ## largura para a qual a barra foi arrumada
var saldo_l: Label
var lia_b: Button
var conselho: PanelContainer
var fita: BoxContainer
var fita_caixa: Control
var letreiro: Letreiro
var baixo: VBoxContainer
var menu: PanelContainer
var carreteis: Carreteis       ## só no jeito "carretel"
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


## Como a pessoa quer o menu do lado: carretéis com película, lista com nomes ou só ícones.
func jeito() -> String:
	return Opcoes.ler(jogo, "menu")


func lado() -> float:
	return {"lista": LADO, "icones": LADO_CURTO}.get(jeito(), Carreteis.LARGO)


## Fecha a película aberta no menu do lado. Devolve se havia uma.
func recolhe() -> bool:
	return carreteis != null and carreteis.fecha()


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
	contagem = Contagem.nova(jogo)
	add_child(contagem)
	conselho.position = Vector2(lado() + 16, ALTO + 14)
	_ult_caixa = m.estudio.caixa
	atualiza()
	resized.connect(_aperta)
	_aperta()


## Janela estreita ou interface grande: a barra perde os enfeites antes de perder um comando.
func _aperta() -> void:
	if size.x < 10.0 or absf(size.x - _larg) < 1.0: return
	_larg = size.x
	claquete.custom_minimum_size.x = 346.0 if _larg >= 1500.0 else 184.0
	nome_l.custom_minimum_size.x = 214.0 if _larg >= 1400.0 else 150.0
	pular_b.text = "Avançar" if _larg >= 1360.0 else ""
	contagem.position = Vector2(lado() + maxf(8.0, (_larg - lado() - Contagem.TAM.x) * 0.5), ALTO + 10)
	_fita()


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


## A marca da casa, o nome e o prestígio. O clique abre a Central.
func _estudio() -> Control:
	nome_l = Ui.tit(m.estudio.nome.to_upper(), 28)
	Ui.corta(nome_l)
	nome_l.custom_minimum_size.x = 214
	estrelas = Control.new()
	estrelas.custom_minimum_size = Vector2(100, 18)
	estrelas.mouse_filter = MOUSE_FILTER_IGNORE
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
	marca_g = CenterContainer.new()
	marca_g.custom_minimum_size = Vector2(66, 50)
	marca_g.mouse_filter = MOUSE_FILTER_IGNORE
	_brasao()
	var b := Ui.clicavel(Ui.linha([marca_g, c], 10), func(): jogo.central(), false, 1)
	b.tooltip_text = "%s  ·  todos os lugares (M)" % m.estudio.nome
	return b


## O símbolo da casa no canto da barra. Refaz quando a marca muda.
func _brasao() -> void:
	var d: Dictionary = m.estudio.get("marca", {"nome": m.estudio.nome})
	var h := hash([d, m.estudio.nome])
	if h == _marca_h: return
	_marca_h = h
	Ui.limpar(marca_g)
	marca_g.add_child(Emblema.ficha(d if d.get("nome", "") else d.merged({"nome": m.estudio.nome}, true), 48))


func _relogio() -> Control:
	claquete = Claquete.new()
	claquete.gui_input.connect(func(e): if Ui.tocou(e): jogo.agenda())
	var marcha := Ui.linha([], 3)
	for x in [["pausa", 0, "Pausar (espaço)"], ["play", 1, "Velocidade normal (1)"], ["rapido", 2, "Rápido (2)"], ["turbo", 3, "Muito rápido (3)"]]:
		var b := Ui.bot_ic(x[0], func(): jogo.define_veloc(x[1]), x[2], 18)
		bot_vel.append(b)
		marcha.add_child(b)
	pular_b = Ui.bot_ic("pular", func(): jogo.pular(), "Avançar até acontecer algo importante (4)", 18, "Avançar")
	var l := Ui.linha([claquete, visor(marcha, 4), pular_b], 6)
	agenda_b = Ui.bot_ic("calendario", func(): jogo.agenda(), "Agenda: avançar até uma data ou voltar no tempo (5)", 18)
	l.add_child(agenda_b)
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
	if jeito() == "carretel":
		if carreteis == null:
			carreteis = Carreteis.novo(jogo, self)
			menu.add_child(carreteis)
		else: carreteis.atualiza()
		return
	Ui.limpar(menu)
	var curto := lado() == LADO_CURTO
	var c := Ui.coluna([Item.novo("lote", "Lote do estúdio", Ui.AMARELO, jogo.local == "", curto, 0, func(): jogo.fechar())], 0)
	var avisos := Assistente.avisos(m)
	for g in jogo.GRUPOS:
		if curto: c.add_child(Ui.margem(Ui.separador(), 8, 4, 8, 4))
		else: c.add_child(Ui.margem(Ui.sobretitulo(g[0], Ui.APAGADO, 11), 12, 5, 0, 0))
		for k in g[1]:
			var item := Item.novo(jogo.LUGARES[k][4], jogo.CURTOS[k][0], jogo.LUGARES[k][1], jogo.local == k, curto, int(avisos.get(k, 0)), jogo.ir.bind(k))
			item.set_meta("lugar", k)
			c.add_child(item)
	c.add_child(Ui.enche(Ui.espaco()))
	c.add_child(Item.novo("grade", "Central (M)", Ui.CINZA, false, curto, 0, func(): jogo.central()))
	c.add_child(Item.novo("avante" if curto else "voltar", "Recolher o menu" if not curto else "Abrir o menu", Ui.CINZA, false, curto, 0, func():
		jogo._preferencia("menu", "lista" if curto else "icones")
		jogo.remonta()))
	menu.add_child(Ui.margem(c, 0, 5, 0, 5))


## Onde está, na tela, a entrada de um lugar: o quadro na película aberta, o carretel da etapa ou a linha do menu.
func alvo(lugar: String) -> Rect2:
	if carreteis != null:
		for g in jogo.GRUPOS.size():
			if lugar not in jogo.GRUPOS[g][1]: continue
			if is_instance_valid(carreteis.fita) and carreteis.fita.etapa == g:
				for q in carreteis.fita.quadros: if q.id == lugar: return q.get_global_rect()
			return carreteis.rolos[g + 1].get_global_rect().grow_individual(-10, 0, -10, -28)
		return Rect2()
	for i in menu.find_children("*", "Control", true, false): if i.has_meta("lugar") and i.get_meta("lugar") == lugar: return i.get_global_rect()
	return Rect2()


## O comando que faz o tempo andar.
func alvo_tempo() -> Rect2:
	return pular_b.get_global_rect()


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
		if Ui.tocou(e) or e.is_action_pressed("ui_accept"):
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
		draw_string(f, Vector2(x + 30.0, h * 0.5 + 5.5), Fala.t(txt), HORIZONTAL_ALIGNMENT_LEFT, w - x - 34.0 - (30.0 if n > 0 else 0.0), 15, tinta)
		if n > 0:
			var t := str(n)
			var tw: float = maxf(19.0, Ui.forte.get_string_size(Fala.t(t), HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 11.0)
			var r := Rect2(w - tw - 11.0, h * 0.5 - 9.0, tw, 18.0)
			draw_style_box(_bola(), r)
			draw_string(Ui.forte, Vector2(r.position.x, r.position.y + 13.5), Fala.t(t), HORIZONTAL_ALIGNMENT_CENTER, tw, 12, Ui.ESCURO)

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
	claquete.anda(frac)


func marca_veloc(v: int) -> void:
	for i in bot_vel.size():
		var sim := i == v
		for e in ["normal", "hover"]:
			var s: StyleBoxFlat = Ui.caixa(Ui.AMARELO if sim else (Color.TRANSPARENT if e == "normal" else Ui.SOBRE), 3, 8)
			bot_vel[i].add_theme_stylebox_override(e, s)
		bot_vel[i].icon = Icone.tex(["pausa", "play", "rapido", "turbo"][i], 18, Ui.ESCURO if sim else Ui.TINTA)


## A viagem marcada na Agenda apareceu, andou ou acabou.
func viagem() -> void: contagem.mostra()


func modo(no_lote: bool) -> void:
	conselho.visible = no_lote
	fita_caixa.visible = no_lote
	letreiro.visible = no_lote


func atualiza() -> void:
	nome_l.text = m.estudio.nome.to_upper()
	estrelas.tooltip_text = "Prestígio: %d de 100" % m.estudio.prestigio
	estrelas.queue_redraw()
	_brasao()
	claquete.mostra(m.data_txt().to_upper(), Bilheteria.temporada(m.semana % 52).nome, m.semana)
	caixa_l.text = m.dinheiro(m.estudio.caixa)
	caixa_l.add_theme_color_override("font_color", Ui.RUIM if m.estudio.caixa < 0 else Ui.TINTA)
	var d: float = m.estudio.caixa - _ult_caixa
	saldo_l.text = "%s%s nesta semana" % ["+" if d > 0 else "", m.dinheiro(d)] if absf(d) > 0.004 else "caixa do estúdio"
	saldo_l.add_theme_color_override("font_color", Ui.BOM if d > 0.004 else (Ui.CINZA if d > -0.004 else Ui.RUIM))
	if absf(d) > 0.004 and caixa_l.is_inside_tree(): _moeda(d)
	_ult_caixa = m.estudio.caixa
	_aconselha()
	_fita()
	_menu()
	letreiro.enche(m)
	contagem.mostra()


func _fita() -> void:
	Ui.limpar(fita)
	var fs := m.meus().filter(func(f): return f.fase not in ["catalogo", "cancelado"])
	var livre := (_larg if _larg > 0.0 else 1600.0) - lado() - 32.0 - (178.0 if _larg >= 1400.0 else 144.0)
	var cabe := maxi(1, int(livre / (260.0 if _larg >= 1400.0 else 222.0)))
	if fs.size() > cabe: cabe = maxi(1, int((livre - 92.0) / (260.0 if _larg >= 1400.0 else 222.0)))
	for f in fs.slice(0, cabe):
		fita.add_child(_quadro(f))
	if fs.size() > cabe:
		var mais := Ui.clicavel(Ui.coluna([Ui.ao_lado(Ui.tit("+%d" % (fs.size() - cabe), 26), HORIZONTAL_ALIGNMENT_CENTER), Ui.ao_lado(Ui.rot("em curso", 13, Ui.CINZA), HORIZONTAL_ALIGNMENT_CENTER)], -2), func(): jogo.ir("filmes"), false, 10, Ui.PAINEL2)
		mais.custom_minimum_size = Vector2(84, 84)
		mais.tooltip_text = ", ".join(fs.slice(cabe).map(func(f): return f.titulo))
		fita.add_child(mais)
	var novo := Ui.clicavel(Ui.linha([Icone.no("mais", 26, Ui.AMARELO), Ui.rot("Novo projeto", 16, Ui.TINTA, true)], 8), func(): jogo.ir("roteiros"), false, 14, Ui.PAINEL2)
	novo.custom_minimum_size = Vector2(170 if _larg >= 1400.0 else 136, 84)
	fita.add_child(novo)


func _quadro(f: Dictionary) -> Control:
	var s := situacao(m, f)
	var tx := Ui.coluna([Ui.corta(Ui.rot(f.titulo, 16, Ui.TINTA, true)), Ui.corta(Ui.rot(s.txt, 13, s.cor)), Ui.barra(s.pct, s.cor, 6)], 3)
	tx.custom_minimum_size.x = 176 if _larg >= 1400.0 else 138
	tx.alignment = BoxContainer.ALIGNMENT_CENTER
	var q := Ui.clicavel(Ui.linha([Poster.novo(m, f, 48), tx], 10), jogo.abrir_filme.bind(f.id), false, 6, Ui.PAINEL2)
	q.custom_minimum_size = Vector2(252 if _larg >= 1400.0 else 214, 84)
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
	var ms := Missao.tarefa(m)
	var s := "%s|%s|%d|%s" % [t.get("id", ""), t.get("txt", ""), ts.size(), ms.get("id", "")]
	if s == _assinatura and conselho.get_child_count() > 0: return
	if _assinatura != "" and t.get("urg", "") == "agora": Sons.toque_raro("aviso", 0.55, 10.0)
	_assinatura = s
	Ui.limpar(conselho)
	conselho.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var tinta := Pecas.TINTA_PAPEL
	var tx := Ui.fixa(Ui.rot(ms.get("txt", t.get("txt", "Deixe o tempo correr ou visite um prédio do lote.")), 15, tinta, false, true), tinta.lightened(0.16))
	tx.custom_minimum_size.x = 292 if ms.is_empty() else 340
	var bs := Ui.linha([], 8)
	if ms:      # a missão da lata ou do guia vem antes dos conselhos do dia
		if ms.get("pronta", false): bs.add_child(Ui.bot("Fechar a lata", func(): Missao.pronta(jogo), true))
		elif ms.lugar != "": bs.add_child(Ui.bot("Me leva lá", func(): Missao.ir(jogo, ms), true))
		elif "@tempo" in ms.o.get("botao", []): bs.add_child(Ui.bot("Avançar o tempo", func(): jogo.pular(), true))
		bs.add_child(Pecas.bot_papel("Ver a missão", func(): Missao.abrir(jogo)))
	else:
		if t: bs.add_child(Ui.bot(t.ir if t.faz == "" else "Resolver", func(): jogo.lia._ir(t.lugar, t.get("aba", ""), t.filme, t.get("sel", "")), true))
		if ts.size() > 1 or t.get("faz", "") != "": bs.add_child(Pecas.bot_papel("Ver com a Lia" if ts.size() < 2 else "Mais %d com a Lia" % (ts.size() - 1), func(): jogo.assistente()))
	var titulo := Ui.fixa(Ui.rot(ms.get("titulo", t.get("titulo", "O estúdio está andando")), 18, tinta, true, true), tinta)
	titulo.custom_minimum_size.x = tx.custom_minimum_size.x
	var col := Ui.coluna([Ui.fixa(Ui.sobretitulo(ms.get("sobre", "Próximo passo" if t else "Tudo em dia"), Ui.CINZA, 12), Color("8a5a1c")), titulo, tx], 2)
	if bs.get_child_count(): col.add_child(Ui.margem(bs, 0, 7, 0, 0))
	else: bs.free()
	var balao := Pecas.folha(col, 14)
	var est: StyleBoxFlat = balao.get_theme_stylebox("panel")
	est.set_corner_radius_all(9)
	balao.draw.connect(func():   # a ponta do balão, para o lado da Lia
		balao.draw_colored_polygon(PackedVector2Array([Vector2(1, 26), Vector2(-13, 34), Vector2(1, 44)]), Pecas.PAPEL))
	var rosto := Medalha.nova(Fabrica.busto(lia(), {"idade": 38, "roupa": "blazer", "expr": "sorriso" if not t or t.urg != "agora" else "serio"}, 176, 176, "retrato"), 78.0, Ui.AMARELO)
	rosto.size_flags_vertical = SIZE_SHRINK_BEGIN
	conselho.add_child(Ui.linha([rosto, balao], 16))
	conselho.size = Vector2.ZERO
	if not get_tree().process_frame.is_connected(conselho.reset_size): get_tree().process_frame.connect(conselho.reset_size, CONNECT_ONE_SHOT)
	if not Ui.calmo and is_visible_in_tree() and conselho.visible:
		balao.pivot_offset = Vector2(0, 34)
		balao.scale = Vector2(0.86, 0.86)
		balao.modulate.a = 0.0
		var tw := balao.create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(balao, "scale", Vector2.ONE, 0.30)
		tw.tween_property(balao, "modulate:a", 1.0, 0.16)


## Dinheiro que entrou ou saiu escorrega para fora do caixa.
func _moeda(d: float) -> void:
	if d > 0.0 and d > absf(m.estudio.caixa) * 0.02: Sons.toque_raro("moeda", 0.6, 7.0)
	if Ui.calmo or not caixa_l.is_visible_in_tree(): return
	var l := Ui.fixa(Ui.tit(("+" if d > 0 else "") + m.dinheiro(d), 24), Color("8fe3a5") if d > 0 else Color("ff9c86"))
	Ui.sombreia(l)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	l.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(l)
	l.global_position = caixa_l.global_position + Vector2(maxf(0.0, caixa_l.size.x - l.get_minimum_size().x), 48)
	var t := l.create_tween().set_parallel()
	t.tween_property(l, "position:y", l.position.y + 26.0, 1.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(l, "modulate:a", 0.0, 0.5).set_delay(1.0)
	t.chain().tween_callback(l.queue_free)


## Retrato redondo com aro, para quem fala com você na moldura.
class Medalha extends Control:
	var tex: Texture2D
	var aro := Color.WHITE

	static func nova(tex_: Texture2D, lado: float, aro_: Color) -> Medalha:
		var x := Medalha.new()
		x.tex = tex_
		x.aro = aro_
		x.custom_minimum_size = Vector2(lado, lado)
		x.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		x.mouse_filter = MOUSE_FILTER_IGNORE
		tex_.changed.connect(x.queue_redraw)
		return x

	func _draw() -> void:
		var c := size * 0.5
		var q := size.x * 0.5
		draw_circle(c + Vector2(0, 3), q, Color(0, 0, 0, 0.35), true, -1.0, true)
		draw_circle(c, q, aro, true, -1.0, true)
		draw_circle(c, q - 3.0, Color("4a3140"), true, -1.0, true)
		if tex == null or tex.get_size().x < 20: return
		var v := PackedVector2Array()
		var uv := PackedVector2Array()
		for i in 48:
			var d := Vector2.from_angle(TAU * i / 48.0)
			v.append(c + d * (q - 3.0))
			uv.append(Vector2(0.5, 0.5) + d * 0.5)
		draw_colored_polygon(v, Color.WHITE, uv, tex)
		draw_arc(c, q - 3.0, 0, TAU, 48, Color(0, 0, 0, 0.3), 1.2, true)


## A data numa claquete: o braço bate quando a semana vira, e o giz no pé mostra quanto da semana já passou.
class Claquete extends Control:
	const GIZ := Color("f4efe2")
	var data := ""
	var fase := ""
	var pct := 0.0
	var _semana := -1
	var _abre := 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(346, 52)
		size_flags_vertical = SIZE_SHRINK_CENTER
		mouse_filter = MOUSE_FILTER_PASS
		set_process(false)

	func mostra(d: String, f: String, s: int) -> void:
		var virou := s != _semana and _semana >= 0
		data = d
		fase = f
		_semana = s
		tooltip_text = "%s  ·  %s" % [d.capitalize(), f]
		if virou and not Ui.calmo and is_inside_tree():
			_abre = 1.0
			set_process(true)
		queue_redraw()

	func anda(v: float) -> void:
		if absf(v - pct) < 0.002: return
		pct = v
		queue_redraw()

	func _process(dt: float) -> void:
		_abre = maxf(0.0, _abre - dt / 0.26)
		queue_redraw()
		if _abre <= 0.0: set_process(false)

	func _listras(y: float, h: float) -> void:
		var w := size.x
		var passo := 23.0
		draw_rect(Rect2(0, y, w, h), Color("f2e8d3"))
		var x := -passo
		var i := 0
		while x < w + passo:
			if i % 2 == 0:
				var p := PackedVector2Array([Vector2(x, y + h), Vector2(x + 7, y), Vector2(x + 7 + passo, y), Vector2(x + passo, y + h)])
				for k in 4: p[k].x = clampf(p[k].x, 0.0, w)
				if p[2].x - p[1].x > 0.5 or p[3].x - p[0].x > 0.5: draw_colored_polygon(p, Color("1b1519"))
			x += passo
			i += 1

	func _draw() -> void:
		var w := size.x
		draw_style_box(_lousa(), Rect2(0, 10, w, size.y - 10))
		_listras(9.0, 6.0)
		draw_set_transform(Vector2.ZERO, -0.03 * _abre * _abre, Vector2.ONE)
		_listras(1.0, 7.0)
		draw_set_transform(Vector2.ZERO)
		draw_circle(Vector2(6, 8.5), 2.4, Color("b9b2a6"), true, -1.0, true)
		var f := Ui.titulo
		draw_string(f, Vector2(13, 41), Fala.t(data), HORIZONTAL_ALIGNMENT_LEFT, -1, 25, GIZ)
		var dx := f.get_string_size(Fala.t(data), HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x + 26.0
		if w - dx > 70.0: draw_string(Ui.texto, Vector2(dx, 39), QuadroLugar._cabe(fase, w - dx - 11.0, 13), HORIZONTAL_ALIGNMENT_RIGHT, w - dx - 11.0, 13, Color(GIZ, 0.66))
		draw_rect(Rect2(12, 46, w - 24, 2), Color(1, 1, 1, 0.10))
		if pct > 0.0: draw_rect(Rect2(12, 46, (w - 24) * pct, 2), Color("ffc94a"))

	static var _lz: StyleBoxFlat
	static func _lousa() -> StyleBoxFlat:
		if _lz == null:
			_lz = Ui.caixa(Color("14161a"), 3, 0, Color("5a4a3a"))
		return _lz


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
			var w := Ui.forte.get_string_size(Fala.t(n.txt), HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			itens.append([n.txt, w, meu or n.tipo == "estudio"])
			total += w + 56.0
		queue_redraw()

	func _process(dt: float) -> void:
		if visible and not itens.is_empty():
			x = fposmod(x + dt * 58.0, maxf(1.0, total))
			queue_redraw()

	func _gui_input(e: InputEvent) -> void:
		if Ui.tocou(e):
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
					draw_string(Ui.forte, Vector2(px, 21), Fala.t(i[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Ui.AMARELO if i[2] else Color("f3dfe2"))
					draw_texture_rect(Icone.tex("estrela", 10, Color("a34a5d")), Rect2(px + i[1] + 23, 10, 10, 10), false)
				px += i[1] + 56.0
