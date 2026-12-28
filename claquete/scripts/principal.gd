extends Control
## Casca do jogo: menu, barra do topo, navegação, decisões pendentes e avanço do tempo.

const TELAS := [["painel", "Painel"], ["roteiros", "Roteiros"], ["filmes", "Meus filmes"], ["talentos", "Talentos"], ["mercado", "Bilheteria"], ["premios", "Prêmios"], ["estudio", "Estúdio"]]
var m: Mundo
var tela := "painel"
var filme_sel := ""
var pessoa_sel := ""
var escalando := {}  # {"filme": id, "papel": índice, -1 para direção}
var topo: PanelContainer
var menu_lado: VBoxContainer
var corpo: MarginContainer
var camada: Control
var aviso: Label
var _aviso_tween: Tween


func _ready() -> void:
	theme = Ui.tema()
	var args := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if args.has("tool"):
		get_tree().quit(await load("res://scripts/ferramentas/ferramentas.gd").new().rodar(args.tool, args, self))
		return
	mostrar_menu()


func _notification(o: int) -> void:
	if o == NOTIFICATION_WM_CLOSE_REQUEST and m and m.fim == "":
		m.salvar()


func _unhandled_key_input(e: InputEvent) -> void:
	if m == null or not e.is_pressed() or e.is_echo() or camada.visible:
		return
	if e.keycode == KEY_SPACE:
		avancar(1)
		get_viewport().set_input_as_handled()
	elif e.keycode >= KEY_1 and e.keycode < KEY_1 + TELAS.size():
		ir(TELAS[e.keycode - KEY_1][0])


# ---------- menu inicial

func mostrar_menu() -> void:
	m = null
	Ui.limpar(self)
	var fundo := ColorRect.new()
	fundo.color = Ui.VINHO
	fundo.set_anchors_preset(PRESET_FULL_RECT)
	add_child(fundo)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(PRESET_FULL_RECT)
	add_child(centro)
	var nome := LineEdit.new()
	nome.placeholder_text = "Nome do estúdio"
	nome.text = "Estúdio Alvorada"
	nome.max_length = 28
	var escolha := {"v": "medio"}
	var lista := Ui.coluna([], 4)
	var desenhar := func(eu: Callable):
		Ui.limpar(lista)
		for i in Banco.mercado.inicios:
			var d: Dictionary = Banco.mercado.inicios[i]
			lista.add_child(Ui.clicavel(Ui.coluna([Ui.rot(d.nome, 17, Ui.TINTA, true), Ui.rot(d.desc, 15, Ui.CINZA, false, true)], 2),
				func(): escolha.v = i; eu.call(eu), escolha.v == i))
	desenhar.call(desenhar)
	var forma := Ui.coluna([Ui.rot("Nova partida", 20, Ui.TINTA, true), nome, lista,
		Ui.bot("Abrir o estúdio", func(): comecar(nome.text if nome.text.strip_edges() else "Estúdio Alvorada", escolha.v), true)], 12)
	if Mundo.existe():
		forma.add_child(Ui.bot("Continuar partida salva", func():
			var x := Mundo.abrir()
			if x: iniciar(x)
			else: nome.placeholder_text = "Não foi possível abrir a partida salva"))
	var p := Ui.painel(forma, 26)
	p.custom_minimum_size.x = 470
	var atores := Banco.gente.values().filter(func(x): return x.papel == "ator").size()
	var marca := Ui.coluna([Ui.tit("CLAQUETE", 170, Ui.AMARELO), Ui.rot("Monte seu estúdio, negocie com %d atores e %d diretores do cinema mundial\ne dispute a bilheteria semana a semana." % [atores, Banco.gente.size() - atores], 19, Color("f3e3e6"))], 0)
	marca.alignment = BoxContainer.ALIGNMENT_CENTER
	centro.add_child(Ui.linha([marca, p], 80))


func comecar(nome: String, inicio: String, semente := 0) -> void:
	iniciar(Mundo.novo(nome.strip_edges(), inicio, semente))


func iniciar(mundo: Mundo) -> void:
	m = mundo
	tela = "painel"
	Ui.limpar(self)
	var fundo := ColorRect.new()
	fundo.color = Ui.FUNDO
	fundo.set_anchors_preset(PRESET_FULL_RECT)
	add_child(fundo)
	topo = PanelContainer.new()
	var st := Ui.caixa(Ui.VINHO, 0, 10)
	st.content_margin_left = 22; st.content_margin_right = 22
	topo.add_theme_stylebox_override("panel", st)
	menu_lado = Ui.coluna([], 2)
	var lado := Ui.painel(menu_lado, 12, Color("d8dde2"))
	lado.custom_minimum_size.x = 176
	lado.add_theme_stylebox_override("panel", Ui.caixa(Color("d8dde2"), 0, 12))
	corpo = MarginContainer.new()
	for l in ["left", "right", "top", "bottom"]:
		corpo.add_theme_constant_override("margin_" + l, 18)
	Ui.enche(corpo)
	var meio := Ui.linha([lado, corpo], 0)
	Ui.enche(meio)
	var tudo := Ui.coluna([topo, meio], 0)
	tudo.set_anchors_preset(PRESET_FULL_RECT)
	add_child(tudo)
	camada = Control.new()
	camada.set_anchors_preset(PRESET_FULL_RECT)
	camada.visible = false
	add_child(camada)
	aviso = Ui.rot("", 16, Color.WHITE, true)
	aviso.add_theme_stylebox_override("normal", Ui.caixa(Ui.TINTA, 4, 14))
	aviso.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM, PRESET_MODE_MINSIZE, 26)
	aviso.grow_horizontal = GROW_DIRECTION_BOTH
	aviso.grow_vertical = GROW_DIRECTION_BEGIN
	aviso.mouse_filter = MOUSE_FILTER_IGNORE
	aviso.visible = false
	add_child(aviso)
	atualizar()


# ---------- navegação

func ir(t: String) -> void:
	if t != "talentos":
		escalando = {}
	tela = t
	atualizar()


func abrir_filme(id: String) -> void:
	filme_sel = id
	ir("filmes")


func abrir_pessoa(id: String) -> void:
	pessoa_sel = id
	tela = "talentos"
	atualizar()


func escalar(filme: String, papel: int) -> void:
	escalando = {"filme": filme, "papel": papel}
	pessoa_sel = ""
	tela = "talentos"
	atualizar()


func avisar(t: String) -> void:
	if t == "":
		return
	aviso.text = t
	aviso.visible = true
	aviso.modulate.a = 1.0
	if _aviso_tween: _aviso_tween.kill()
	_aviso_tween = create_tween()
	_aviso_tween.tween_interval(3.0)
	_aviso_tween.tween_property(aviso, "modulate:a", 0.0, 0.4)
	_aviso_tween.tween_callback(func(): aviso.visible = false)


func atualizar() -> void:
	_topo()
	Ui.limpar(menu_lado)
	for i in TELAS.size():
		var t: Array = TELAS[i]
		var b := Ui.bot(t[1], ir.bind(t[0]))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.tooltip_text = "Tecla %d" % (i + 1)
		var s := Ui.caixa(Ui.VINHO if tela == t[0] else Color.TRANSPARENT, 4, 10)
		b.add_theme_stylebox_override("normal", s)
		if tela == t[0]:
			b.add_theme_stylebox_override("hover", s)
			for c in ["font_color", "font_hover_color", "font_focus_color"]: b.add_theme_color_override(c, Color.WHITE)
		menu_lado.add_child(b)
	Ui.limpar(corpo)
	var v: Control = load("res://scripts/ui/tela_%s.gd" % tela).new()
	Ui.enche(v)
	v.set("jogo", self)
	v.set("m", m)
	corpo.add_child(v)
	_camada()


func _topo() -> void:
	Ui.limpar(topo)
	var info := func(rotulo: String, valor: String, cor := Color.WHITE):
		return Ui.coluna([Ui.rot(rotulo, 13, Color("dcb8bf")), Ui.rot(valor, 18, cor, true)], -2)
	var cx: Color = Color("ff9d94") if m.estudio.caixa < 0 else Color.WHITE
	var tempo: Dictionary = Bilheteria.temporada(m.semana % 52)
	var l := Ui.linha([Ui.tit(m.estudio.nome.to_upper(), 34, Ui.AMARELO), info.call(tempo.nome, m.data_txt()), info.call("Caixa", m.dinheiro(m.estudio.caixa), cx),
		info.call("Prestígio", "%d de 100" % m.estudio.prestigio)], 34)
	l.add_child(Ui.espaco())
	var b1 := Ui.bot("Avançar uma semana", func(): avancar(1), true)
	b1.tooltip_text = "Barra de espaço"
	l.add_child(Ui.bot("Avançar até algo acontecer", func(): avancar(12)))
	l.add_child(b1)
	topo.add_child(l)


# ---------- tempo e decisões

func avancar(maximo: int) -> void:
	if camada.visible:
		return
	for i in maximo:
		var fases := m.meus().map(func(f): return f.fase)
		if not m.avancar():
			break
		if not m.pendencias.is_empty() or m.fim != "" or m.meus().map(func(f): return f.fase) != fases:
			break
	m.salvar()
	atualizar()


func _camada() -> void:
	Ui.limpar(camada)
	camada.visible = m.fim != "" or not m.pendencias.is_empty()
	if not camada.visible:
		return
	var esc := ColorRect.new()
	esc.color = Color(0.09, 0.03, 0.05, 0.72)
	esc.set_anchors_preset(PRESET_FULL_RECT)
	camada.add_child(esc)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(PRESET_FULL_RECT)
	camada.add_child(centro)
	var cx := Ui.coluna([], 12)
	if m.fim != "":
		cx.add_child(Ui.tit("O estúdio fechou", 44))
		cx.add_child(Ui.rot("Foram 16 semanas no vermelho e o banco encerrou o crédito. %s lançou %d filmes." % [m.estudio.nome, m.meus().filter(func(f): return f.lancado >= 0).size()], 17, Ui.TINTA, false, true))
		cx.add_child(Ui.bot("Voltar ao menu", mostrar_menu, true))
	else:
		var p: Dictionary = m.pendencias[0]
		cx.add_child(Ui.tit(p.titulo, 42))
		cx.add_child(Ui.rot(p.texto, 17, Ui.TINTA, false, true))
		for i in p.opcoes.size():
			var o: Dictionary = p.opcoes[i]
			var l := Ui.linha([Ui.rot(o.t, 17, Ui.TINTA, true), Ui.espaco(), Ui.rot(o.det, 16, Ui.CINZA)])
			var cart := Ui.painel(Ui.clicavel(l, func(): avisar(m.decidir(i)); m.salvar(); atualizar()), 3, Color("e9ecef"))
			cx.add_child(cart)
	var pn := Ui.painel(cx, 28)
	pn.custom_minimum_size.x = 640
	centro.add_child(pn)
