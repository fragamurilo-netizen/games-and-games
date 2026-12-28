extends Control
## Casca do jogo: menu inicial, lote, relógio, lugares que se abrem por cima e decisões pendentes.

const SEG_SEMANA := [0.0, 9.0, 3.6, 1.1]   ## duração de uma semana em cada velocidade
## lugar: [nome, cor, script da tela, prédio do lote]
const LUGARES := {
	"escritorio": ["Escritório", Color("c9a24a"), "tela_estudio", "escritorio"], "roteiros": ["Casa dos roteiros", Color("d2714a"), "tela_roteiros", "roteiros"],
	"elenco": ["Elenco", Color("2fa79f"), "tela_talentos", "elenco"], "filmes": ["Estúdios de filmagem", Color("d9a441"), "tela_filmes", "som1"],
	"montagem": ["Montagem", Color("7b9cc4"), "tela_filmes", "pos"], "atelie": ["Ateliê de capas", Color("e8833a"), "tela_filmes", "atelie"],
	"mercado": ["Bilheteria", Color("c2405a"), "tela_mercado", "cinema"], "premios": ["Sala de prêmios", Color("dcb64c"), "tela_premios", "museu"],
	"series": ["Séries", Color("a06cd5"), "tela_painel", "tv"], "dados": ["Estatísticas", Color("5b9bd5"), "tela_mercado", "dados"],
	"viagens": ["Viagens e festivais", Color("62b8d9"), "tela_premios", "aeroporto"], "jornal": ["Jornal e redes", Color("6fb27a"), "tela_painel", "banca"]}
const APELIDOS := {"painel": "jornal", "talentos": "elenco", "estudio": "escritorio"}

var m: Mundo
var lote: Lote
var hud: Hud
var local := ""            ## lugar aberto; vazio quando está no lote
var filme_sel := ""
var pessoa_sel := ""
var escalando := {}        ## {"filme": id, "papel": índice, -1 para direção}
var corpo: MarginContainer ## onde a tela do lugar aberto fica
var tela_no: Control
var camada: Control
var aviso: PanelContainer
var aviso_l: Label
var veloc := 0
var relogio := 0.0
var pulando := 0
var _caixa_tela: Control
var _aviso_tween: Tween
var _historia := []


func _ready() -> void:
	theme = Ui.tema()
	set_anchors_preset(PRESET_FULL_RECT)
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
	if m == null or not e.is_pressed() or e.is_echo():
		return
	if e.keycode == KEY_ESCAPE:
		if camada.visible:
			if camada.has_meta("fecha"): _fecha_camada()
		elif local != "": fechar()
		else: menu_pausa()
	elif camada.visible:
		return
	elif e.keycode == KEY_SPACE:
		define_veloc(0 if veloc > 0 else 1)
	elif e.keycode >= KEY_1 and e.keycode <= KEY_3:
		define_veloc(e.keycode - KEY_0)
	elif e.keycode == KEY_4:
		pular()
	else:
		return
	get_viewport().set_input_as_handled()


# ---------- partida

func mostrar_menu() -> void:
	m = null
	veloc = 0
	local = ""
	Ui.destaque = Ui.AMARELO
	Ui.limpar(self)
	add_child(load("res://scripts/ui/menu.gd").new().com(self))


func comecar(nome: String, inicio: String, semente := 0) -> void:
	iniciar(Mundo.novo(nome.strip_edges(), inicio, semente))


func iniciar(mundo: Mundo) -> void:
	m = mundo
	local = ""
	_historia.clear()
	Ui.limpar(self)
	lote = Lote.new()
	add_child(lote)
	lote.monta(m)
	lote.abrir.connect(func(l): ir(l))
	hud = Hud.novo(self)
	_caixa_tela = Control.new()
	_caixa_tela.set_anchors_preset(PRESET_FULL_RECT)
	_caixa_tela.visible = false
	add_child(_caixa_tela)
	add_child(hud)
	camada = Control.new()
	camada.set_anchors_preset(PRESET_FULL_RECT)
	camada.visible = false
	add_child(camada)
	aviso = PanelContainer.new()
	aviso.add_theme_stylebox_override("panel", Ui.caixa(Ui.AMARELO, 4, 12))
	aviso_l = Ui.rot("", 17, Ui.ESCURO, true)
	aviso.add_child(aviso_l)
	aviso.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM, PRESET_MODE_MINSIZE, 40)
	aviso.grow_horizontal = GROW_DIRECTION_BOTH
	aviso.grow_vertical = GROW_DIRECTION_BEGIN
	aviso.mouse_filter = MOUSE_FILTER_IGNORE
	aviso.visible = false
	add_child(aviso)
	define_veloc(0)
	atualizar()


# ---------- navegação

func ir(t: String) -> void:
	t = APELIDOS.get(t, t)
	if not LUGARES.has(t):
		return
	if t != "elenco":
		escalando = {}
	_abre(t)


func _abre(t: String) -> void:
	var novo := local != t
	if novo and local == "":
		define_veloc(0)
		var p: String = LUGARES[t][3]
		lote.centra(CenaIso.tela(Lote.LUGARES[p][0] + 9.0, Lote.LUGARES[p][1] + 7.0), 1.15)
	local = t
	_monta_tela()
	if novo:
		_caixa_tela.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(_caixa_tela, "modulate:a", 1.0, 0.16)


func fechar() -> void:
	if local == "":
		return
	local = ""
	escalando = {}
	Ui.limpar(_caixa_tela)
	_caixa_tela.visible = false
	lote.visible = true
	lote.centra(CenaIso.tela(60, 53), 0.56)
	atualizar()


func abrir_filme(id: String) -> void:
	filme_sel = id
	ir("filmes")


func abrir_pessoa(id: String) -> void:
	pessoa_sel = id
	_abre("elenco")


func escalar(filme: String, papel: int) -> void:
	escalando = {"filme": filme, "papel": papel}
	pessoa_sel = ""
	_abre("elenco")


func _monta_tela() -> void:
	var l: Array = LUGARES[local]
	Ui.destaque = l[1]
	var rolagem := _rolagens()
	Ui.limpar(_caixa_tela)
	_caixa_tela.visible = true
	var fundo := ColorRect.new()
	fundo.color = Ui.FUNDO
	fundo.set_anchors_preset(PRESET_FULL_RECT)
	_caixa_tela.add_child(fundo)
	var cab := Ui.linha([Ui.tit(l[0].to_upper(), 34, l[1].lightened(0.25)), Ui.espaco(), Ui.bot_ic("fechar", fechar, "Voltar ao lote (Esc)", 18, "Voltar ao lote")], 14)
	corpo = MarginContainer.new()
	Ui.enche(corpo)
	var tudo := Ui.coluna([Ui.faixa(l[1]), Ui.margem(cab, 20, 6, 20, 2), Ui.enche(Ui.margem(corpo, 20, 2, 20, 16))], 0)
	tudo.set_anchors_preset(PRESET_FULL_RECT)
	tudo.offset_top = 92
	_caixa_tela.add_child(tudo)
	tela_no = load("res://scripts/ui/%s.gd" % l[2]).new()
	Ui.enche(tela_no)
	tela_no.set("jogo", self)
	tela_no.set("m", m)
	corpo.add_child(tela_no)
	if rolagem:
		_repoe.call_deferred(rolagem)
	hud.modo(false)
	lote.visible = false
	hud.atualiza()
	_camada()


## Reconstruir a tela não pode jogar a pessoa de volta para o topo das listas.
func _rolagens() -> Array:
	if tela_no == null or not is_instance_valid(tela_no) or not tela_no.is_inside_tree() or tela_no.get_script().resource_path.get_file().get_basename() != LUGARES[local][2]:
		return []
	return tela_no.find_children("*", "ScrollContainer", true, false).map(func(s): return s.scroll_vertical)


func _repoe(v: Array) -> void:
	await get_tree().process_frame
	if tela_no and is_instance_valid(tela_no):
		var ss := tela_no.find_children("*", "ScrollContainer", true, false)
		for i in mini(v.size(), ss.size()):
			ss[i].scroll_vertical = v[i]


func avisar(t: String) -> void:
	if t == "":
		return
	aviso_l.text = t
	aviso.visible = true
	aviso.modulate.a = 1.0
	if _aviso_tween: _aviso_tween.kill()
	_aviso_tween = create_tween()
	_aviso_tween.tween_interval(3.0)
	_aviso_tween.tween_property(aviso, "modulate:a", 0.0, 0.4)
	_aviso_tween.tween_callback(func(): aviso.visible = false)


func atualizar() -> void:
	if local != "":
		_monta_tela()
		return
	Ui.destaque = Ui.AMARELO
	hud.modo(true)
	hud.atualiza()
	lote.atualiza()
	_camada()


# ---------- tempo

func define_veloc(v: int) -> void:
	veloc = v
	if v == 0:
		pulando = 0
	hud.marca_veloc(v)


## Corre até uma decisão, uma estreia ou uma mudança de fase, no máximo doze semanas.
func pular() -> void:
	if camada.visible:
		return
	pulando = 12
	define_veloc(3)
	pulando = 12


func _process(dt: float) -> void:
	if m == null or lote == null or not is_instance_valid(lote):
		return
	if veloc > 0 and not camada.visible:
		relogio += dt / SEG_SEMANA[veloc]
		if relogio >= 1.0:
			relogio = 0.0
			_passa_semana()
	hud.tic(relogio)
	# Uma volta do sol por semana: o dia nasce e escurece enquanto a semana corre.
	lote.define_hora(8.0 + relogio * 24.0)


func _passa_semana() -> void:
	var fases := m.meus().map(func(f): return f.fase)
	if not m.avancar():
		define_veloc(0)
		atualizar()
		return
	if not m.pendencias.is_empty() or m.fim != "" or m.meus().map(func(f): return f.fase) != fases:
		if pulando > 0 or not m.pendencias.is_empty() or m.fim != "":
			define_veloc(0)
	elif pulando > 0:
		pulando -= 1
		if pulando == 0:
			define_veloc(0)
	if m.semana % 2 == 0:
		m.salvar()
	atualizar()


## Usado pelos testes: avança já, sem esperar o relógio.
func avancar(maximo: int) -> void:
	for i in maximo:
		if camada.visible or not m.avancar():
			break
		if not m.pendencias.is_empty():
			break
	m.salvar()
	atualizar()


# ---------- camada de cima: decisões, menu e fim

func janela(conteudo: Control, largura := 640.0, fecha := false) -> void:
	Ui.limpar(camada)
	camada.visible = true
	if fecha: camada.set_meta("fecha", true)
	elif camada.has_meta("fecha"): camada.remove_meta("fecha")
	var esc := ColorRect.new()
	esc.color = Color(0.03, 0.04, 0.06, 0.74)
	esc.set_anchors_preset(PRESET_FULL_RECT)
	camada.add_child(esc)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(PRESET_FULL_RECT)
	camada.add_child(centro)
	var pn := PanelContainer.new()
	pn.add_theme_stylebox_override("panel", Ui.caixa(Ui.PAINEL, 6, 0, Color("48536a")))
	pn.add_child(Ui.coluna([Ui.faixa(Color("e9e9e4"), 14), Ui.margem(conteudo, 26, 14, 26, 24)], 0))
	pn.custom_minimum_size.x = largura
	centro.add_child(pn)


func _fecha_camada() -> void:
	Ui.limpar(camada)
	camada.visible = false
	if camada.has_meta("fecha"): camada.remove_meta("fecha")
	_camada()


func menu_pausa() -> void:
	define_veloc(0)
	janela(Ui.coluna([Ui.tit("Pausa", 44), Ui.bot("Continuar", _fecha_camada, true),
		Ui.bot("Salvar agora", func(): m.salvar(); _fecha_camada(); avisar("Partida salva.")),
		Ui.bot("Salvar e voltar ao menu", func(): m.salvar(); mostrar_menu())], 12), 420, true)


func _camada() -> void:
	if camada.has_meta("fecha"):
		return
	Ui.limpar(camada)
	camada.visible = m.fim != "" or not m.pendencias.is_empty()
	if not camada.visible:
		return
	var cx := Ui.coluna([], 12)
	if m.fim != "":
		cx.add_child(Ui.tit("O estúdio fechou", 44))
		cx.add_child(Ui.rot("Foram 16 semanas no vermelho e o banco encerrou o crédito. %s lançou %d filmes." % [m.estudio.nome, m.meus().filter(func(f): return f.lancado >= 0).size()], 17, Ui.TINTA, false, true))
		cx.add_child(Ui.bot("Voltar ao menu", mostrar_menu, true))
		janela(cx)
		return
	var p: Dictionary = m.pendencias[0]
	cx.add_child(Ui.tit(p.titulo, 42))
	cx.add_child(Ui.rot(p.texto, 17, Ui.TINTA, false, true))
	for i in p.opcoes.size():
		var o: Dictionary = p.opcoes[i]
		var l := Ui.linha([Ui.rot(o.t, 17, Ui.TINTA, true), Ui.espaco(), Ui.rot(o.det, 16, Ui.CINZA)])
		cx.add_child(Ui.clicavel(l, func(): avisar(m.decidir(i)); m.salvar(); atualizar(), false, 12, Ui.PAINEL2))
	janela(cx)
