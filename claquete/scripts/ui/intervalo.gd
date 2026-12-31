class_name Intervalo
extends Control
## A pausa: a sala acende um pouco, a tela mostra o cartão de intervalo e os ingressos no pé dizem o que dá para fazer.
## Guardar uma cópia troca os ingressos pelas três latas. Nada aqui mexe na partida.

const TELA := Rect2(446, 98, 1028, 578)       ## a tela da sala na pintura de 1920 por 1080
var jogo
var _mesa: GridContainer
var _aviso: Label
var _latas := false
var _troca := ""              ## a lata ocupada que espera o segundo clique


static func abrir(j) -> void:
	j.define_veloc(0)
	var s := SalaPintada.abrir(j, "projecao")
	var i := Intervalo.new()
	i.jogo = j
	if Ui.cel:
		i._monta_cel(s)
		Sons.toque("entra")
		Trilha.porta(true)
		i.tree_exited.connect(func(): Trilha.porta(false))
		return
	s.poe(i._cartao(), TELA)
	s.pagina.add_child(i)
	i.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	i.mouse_filter = MOUSE_FILTER_IGNORE
	s.tecla = i.tecla
	i._monta()
	Sons.toque("entra")
	Trilha.porta(true)
	i.tree_exited.connect(func(): Trilha.porta(false))


## O cartão projetado, com o nome da casa e onde a história parou.
func _cartao() -> Control:
	var m: Mundo = jogo.m
	var g := Gravura.nova("intervalo", 100.0, 3.0)
	var n := Ui.fixa(Ui.tit(m.estudio.nome.to_upper(), 26 if Ui.cel else 40), Color("400a10"))
	var d := Ui.fixa(Ui.rot(m.data_txt(), 14 if Ui.cel else 19, Ui.TINTA, true), Color("400a10"))
	var fs := m.lancados().size()
	var feito := "%s em caixa" % m.dinheiro(m.estudio.caixa) if fs == 0 else "%s, %s em caixa" % [Pulso._n(fs, "filme lançado", "filmes lançados"), m.dinheiro(m.estudio.caixa)]
	var t := Ui.fixa(Ui.rot(feito, 12 if Ui.cel else 15, Ui.TINTA, true), Color("400a10"))
	for l in [n, d, t]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		Ui.corta(l)
	var c := Ui.coluna([n, d, t], 0)
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	g.add_child(c)
	c.anchor_left = 0.325; c.anchor_right = 0.70; c.anchor_top = 0.50; c.anchor_bottom = 0.90
	return g


func _monta_cel(s: SalaPintada) -> void:
	var cartao := _cartao()
	cartao.custom_minimum_size = Vector2(0, 216)
	cartao.set_meta("cel_fixo", true)
	_mesa = Ui.grade(1, [], 9)
	_aviso = Ui.fixa(Ui.rot("", 14, Ui.TINTA, false, true), Color("d9cbb2"))
	_aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	custom_minimum_size.y = 0
	s.em_pe("Pausa", "", Ui.coluna([cartao, _mesa, _aviso, self], 14))
	_monta()


func _monta() -> void:
	if Ui.cel:
		Ui.limpar(_mesa)
		if _latas: _monta_latas()
		else: _monta_menu()
		return
	Ui.limpar(self)
	_mesa = GridContainer.new()
	_mesa.columns = 4
	_mesa.add_theme_constant_override("h_separation", 14)
	_mesa.add_theme_constant_override("v_separation", 14)
	add_child(_mesa)
	_mesa.anchor_left = 0.5; _mesa.anchor_right = 0.5; _mesa.anchor_top = 1.0; _mesa.anchor_bottom = 1.0
	_mesa.offset_left = -690; _mesa.offset_right = 690; _mesa.offset_top = -286; _mesa.offset_bottom = -66
	_aviso = Ui.fixa(Ui.rot("", 15), Color("d9cbb2"))
	_aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_aviso)
	_aviso.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	_aviso.offset_top = -46; _aviso.offset_bottom = -20
	if _latas: _monta_latas()
	else: _monta_menu()
	_ajusta()
	_banda()


## No canto, a banda que se ouve pela porta fechada.
func _banda() -> void:
	var f := Trilha.agora()
	if f.is_empty() and DisplayServer.get_name() != "headless": return
	if f.is_empty(): f = Trilha.FAIXAS[Trilha.vez(jogo.m.ano())]
	var b := Ui.bot_ic("nota", jogo.opcoes.bind("som"), "%s Clique para trocar de banda ou mudar o volume." % f[3], 16, f[2])
	b.name = "Banda"
	add_child(b)
	b.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
	b.grow_horizontal = GROW_DIRECTION_BEGIN
	b.offset_right = -22; b.offset_bottom = -14; b.offset_top = -50


func _ajusta() -> void:
	for b in _mesa.get_children():
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.size_flags_vertical = SIZE_EXPAND_FILL


func _bilhete(n: int, titulo: String, fichas: Array, nota: String, cor: Color, acao: Callable) -> void:
	_mesa.add_child(Bilhete.novo(str(n), titulo, fichas, nota, cor, acao))


func _monta_menu() -> void:
	var m: Mundo = jogo.m
	_bilhete(1, "Voltar ao jogo", [], "O tempo continua parado até você soltar.", Color("c8871a"), jogo._fecha_camada)
	_bilhete(2, "Salvar agora", [], "Grava a partida como está agora." if Ui.cel else "Ctrl + S faz o mesmo de qualquer tela.", Color("23683a"), func():
		if m.salvar() == OK: _diz("Partida salva em %s." % m.data_txt())
		else: _diz("Falha ao salvar. Confira o espaço livre."))
	_bilhete(3, "Guardar uma cópia", [], "Três latas à parte, para experimentar sem medo.", Color("24567a"), func():
		_latas = true
		_monta())
	_bilhete(4, "Opções", [], "Tela, som, tempo, ajuda e cópias no tempo." if Ui.cel else "Tela, som, tempo, ajuda, cópias no tempo e teclas.", Color("6a3a94"), jogo.opcoes)
	_bilhete(5, "Guia da semana", [], "O que fazer agora, passo a passo." if Ui.cel else "O que fazer agora, passo a passo. F1 abre direto.", Color("a02f1e"), func(): jogo._fecha_camada(); jogo.guia())
	_bilhete(6, "Como jogar", [], "O manual ilustrado: o caminho de um filme, o relógio, o dinheiro e os lugares.", Color("8a5a1c"), func(): jogo._fecha_camada(); Manual.abrir(jogo))
	var n := 7
	if Campanha.ativa(m):
		_bilhete(n, "A missão", [], "Os objetivos da lata, o prazo e as estrelas." if Campanha.e_lata(m) else "Os passos do primeiro filme, com a Lia.", Color("b0452a"), func(): jogo._fecha_camada(); Missao.abrir(jogo))
		n += 1
	if Campanha.e_lata(m): _bilhete(n, "Sair para a cabine", [], "Guarda a lata pela metade. Dá para continuar depois.", Color("5d4d38"), jogo._guardar.bind("auto", true))
	else: _bilhete(n, "Sair para o menu", [], "Salva a partida antes de sair.", Color("5d4d38"), jogo._guardar.bind("auto", true))
	if Loja.eu: _bilhete(n + 1, "Loja", [], "Carreira completa liberada, extras para a partida." if Loja.eu.completa else "Carreira completa e extras para a partida.", Color("1f6f6a"), func(): jogo._fecha_camada(); Balcao.abrir(jogo))
	var v := Opcoes.copias(m)
	_aviso.text = "O jogo salva sozinho. A cópia mais recente no tempo é de %s." % m.data_txt(int(v[0].semana)) if v else "O jogo salva sozinho a cada decisão e %s." % {1: "toda semana"}.get(int(Opcoes.ler(jogo, "salvar")), "a cada %d semanas" % int(Opcoes.ler(jogo, "salvar")))


func _monta_latas() -> void:
	for k in range(1, 4):
		var chave := "manual%d" % k
		var d := Mundo.ficha_vaga(chave)
		if d.is_empty():
			_bilhete(k, "Lata %d vazia" % k, [["mais", "Livre", "ganho"]], "Guarda %s como está agora." % jogo.m.estudio.nome, Color("23683a"), _grava.bind(chave))
			continue
		var fichas := [["relogio", str(d.get("data", "")), "tempo"], ["dinheiro", str(d.get("caixa", "")), ""], ["claquete", Pulso._n(int(d.get("filmes", 0)), "filme", "filmes"), ""]]
		if _troca == chave: _bilhete(k, "Trocar a lata %d?" % k, fichas, "A cópia de %s some. Clique de novo para confirmar." % d.estudio, Color("a02f1e"), _grava.bind(chave))
		else: _bilhete(k, "Lata %d" % k, fichas, "%s. Clique para trocar." % d.estudio, Color("24567a"), func():
			_troca = chave
			_monta())
	_bilhete(4, "Voltar aos ingressos", [], "", Color("5d4d38"), func():
		_latas = false
		_troca = ""
		_monta())
	_aviso.text = "As latas aparecem no menu inicial, em Continuar. A partida em andamento segue salva à parte."


func _grava(chave: String) -> void:
	var ok: bool = jogo.m.salvar(chave) == OK
	_troca = ""
	_latas = not ok
	_monta()
	_diz("Cópia guardada na lata %s." % chave.right(1) if ok else "Falha ao salvar. Confira o espaço livre.")
	if ok: Sons.toque("escolhe")


func _diz(t: String) -> void:
	_aviso.text = t
	Ui.fixa(_aviso, Color("ffdf9a"))
	if Ui.calmo: return
	_aviso.modulate.a = 0.0
	_aviso.create_tween().tween_property(_aviso, "modulate:a", 1.0, 0.2)


func tecla(e: InputEvent) -> bool:
	if not e.is_pressed() or e.is_echo(): return false
	var n: int = e.keycode - KEY_1
	if n >= 0 and n < _mesa.get_child_count():
		(_mesa.get_child(n) as Bilhete).usa()
		return true
	return false
