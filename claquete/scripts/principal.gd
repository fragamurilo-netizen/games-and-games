extends Control
## Casca do jogo: menu inicial, lote, relógio, lugares que se abrem por cima e decisões pendentes.

const Guia := preload("res://scripts/ui/guia.gd")
const PREFS := "user://preferencias.cfg"
var prefs := ConfigFile.new()
const SEG_SEMANA := [0.0, 9.0, 3.6, 1.1]   ## duração de uma semana em cada velocidade
## lugar: [nome, cor, script da tela, prédio do lote, ícone]
const LUGARES := {
	"fundador": ["Minha carreira", Color("cfaa59"), "tela_fundador", "escritorio", "pessoas"],
	"diretoria": ["Diretoria", Color("d29f50"), "tela_diretoria", "escritorio", "lapis"],
	"escritorio": ["Escritório", Color("c9a24a"), "tela_escritorio", "escritorio", "casa"], "roteiros": ["Casa dos roteiros", Color("d2714a"), "tela_roteiros", "roteiros", "lapis"],
	"elenco": ["Elenco e equipe", Color("2fa79f"), "tela_elenco", "elenco", "pessoas"], "filmes": ["Estúdios de filmagem", Color("d9a441"), "tela_filmes", "som1", "claquete"],
	"olheiros": ["Casa de talentos", Color("e0739b"), "tela_olheiros", "talentos", "binoculo"], "bastidores": ["Clube Refletor", Color("d8486f"), "tela_bastidores", "clube", "mascara"],
	"montagem": ["Montagem", Color("7b9cc4"), "tela_montagem", "pos", "tesoura"], "atelie": ["Ateliê de capas", Color("e8833a"), "tela_atelie", "atelie", "pincel"],
	"mercado": ["Bilheteria", Color("c2405a"), "tela_bilheteria", "cinema", "bilhete"], "premios": ["Sala de prêmios", Color("dcb64c"), "tela_premios", "museu", "trofeu"],
	"series": ["Séries", Color("a06cd5"), "tela_series", "tv", "tv"], "viagens": ["Viagens e festivais", Color("62b8d9"), "tela_viagens", "aeroporto", "globo"],
	"jornal": ["Jornal e redes", Color("6fb27a"), "tela_jornal", "banca", "jornal"], "dados": ["Estatísticas", Color("5b9bd5"), "tela_dados", "dados", "grafico"],
	"cinemateca": ["Cinemateca", Color("59b8a6"), "tela_cinemateca", "dados", "rolo"],
	"acervo": ["Acervo do cinema", Color("b08a63"), "tela_acervo", "dados", "rolo"]}

var m: Mundo
var lote: Lote
var hud: Hud
var local := ""            ## lugar aberto; vazio quando está no lote
var filme_sel := ""
var pessoa_sel := ""
var escalando := {}        ## {"filme": id, "cargo": "direcao", "p0"...}
var estados := {}          ## lugar -> escolhas da tela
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
	if prefs.load(PREFS) != OK: prefs.clear()
	_aplicar_preferencias()
	mostrar_menu()


func _notification(o: int) -> void:
	if o == NOTIFICATION_WM_CLOSE_REQUEST and m and m.fim == "":
		m.salvar()


func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_pressed() and not e.is_echo() and e.keycode == KEY_F11:
		_preferencia("cheia", get_window().mode != Window.MODE_FULLSCREEN)
		get_viewport().set_input_as_handled()
		return
	if m == null or not e.is_pressed() or e.is_echo():
		return
	if e.keycode == KEY_ESCAPE:
		if camada.visible:
			if camada.has_meta("fecha"): _fecha_camada()
		elif local != "": voltar()
		else: menu_pausa()
	elif camada.visible:
		return
	elif get_viewport().gui_get_focus_owner() is LineEdit or get_viewport().gui_get_focus_owner() is TextEdit:
		return
	elif e.keycode == KEY_F1:
		guia()
	elif e.keycode == KEY_F3:
		Camarim.abrir(self)
	elif e.keycode == KEY_F2:
		ir("cinemateca")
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


func comecar(nome: String, porte: String, ano := 2027, pais := "BR", semente := 0, bastidor := 2, op: Dictionary = {}) -> void:
	iniciar(Mundo.novo(nome.strip_edges(), porte, ano, pais, semente, bastidor, op))
	if not op.is_empty(): ir("diretoria")


func iniciar(mundo: Mundo) -> void:
	m = mundo
	local = ""
	_historia.clear()
	estados.clear()
	Poster._fichas.clear()
	Ui.limpar(self)
	lote = Lote.new()
	add_child(lote)
	lote.monta(m)
	lote.abrir.connect(func(l): ir(l))
	lote.pessoa.connect(func(id): abrir_pessoa(id))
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
	if t == "palcos":
		estado("fundador").aba = "palcos"
		t = "fundador"
	if not LUGARES.has(t): return
	if t != "elenco": escalando = {}
	_abre(t)


func _abre(t: String) -> void:
	if local != "" and local != t: _historia.append([local, filme_sel, pessoa_sel])
	if _historia.size() > 24: _historia.pop_front()
	_mostra(t)


func _mostra(t: String) -> void:
	var novo := local != t
	if novo and local == "":
		define_veloc(0)
		var p: String = LUGARES[t][3]
		lote.centra(CenaIso.tela(Lote.LUGARES[p][0] + 9.0, Lote.LUGARES[p][1] + 7.0), 1.15)
	if t in ["diretoria", "fundador", "escritorio", "roteiros", "elenco", "montagem", "atelie", "cinemateca"]: define_veloc(0)
	local = t
	_monta_tela()
	if novo:
		_caixa_tela.modulate.a = 0.0
		create_tween().tween_property(_caixa_tela, "modulate:a", 1.0, 0.16)


## Volta para onde a pessoa estava; sem histórico, para o lote.
func voltar() -> void:
	if local == "elenco" and pessoa_sel != "" and estado("elenco").get("oficio") == "camarim" and not escalando:
		pessoa_sel = ""
		atualizar()
		return
	if _historia.is_empty():
		fechar()
		return
	var h: Array = _historia.pop_back()
	filme_sel = h[1]
	pessoa_sel = h[2]
	if h[0] != "elenco": escalando = {}
	_mostra(h[0])


func fechar() -> void:
	_historia.clear()
	if local == "": return
	local = ""
	escalando = {}
	Ui.limpar(_caixa_tela)
	tela_no = null
	_caixa_tela.visible = false
	lote.visible = true
	lote.centra(CenaIso.tela(60, 53), 0.56)
	atualizar()


func abrir_filme(id: String) -> void:
	filme_sel = id
	ir("filmes")


## Qualquer obra: a do estúdio abre o projeto, as outras abrem no acervo.
func abrir_obra(id: String) -> void:
	if id.begins_with("ext_"):
		estado("fundador").merge({"aba": "convites", "externo": id}, true)
		ir("fundador")
	elif m.filmes.has(id): abrir_filme(id)
	elif m.series.has(id):
		estado("series").merge({"aba": "minhas", "sel": id}, true)
		for k in ["temp", "ep", "papel"]: estado("series").erase(k)
		ir("series")
	else:
		estado("acervo").obra = id
		ir("acervo")


func abrir_pessoa(id: String) -> void:
	if local != "elenco": estado("elenco").ficha = "retrato"
	pessoa_sel = id
	_abre("elenco")


## Procurar gente para um cargo do filme.
func escalar(filme: String, cargo: String) -> void:
	escalando = {"filme": filme, "cargo": cargo}
	pessoa_sel = ""
	_abre("elenco")


func estado(l: String) -> Dictionary:
	if not estados.has(l): estados[l] = {}
	return estados[l]


func _monta_tela() -> void:
	var l: Array = LUGARES[local]
	Ui.destaque = l[1]
	var mesma: bool = tela_no != null and is_instance_valid(tela_no) and tela_no.has_meta("lugar") and tela_no.get_meta("lugar") == local
	var rol: Dictionary = tela_no.rolagens() if mesma else {}
	Ui.limpar(_caixa_tela)
	_caixa_tela.visible = true
	var fundo := ColorRect.new()
	fundo.color = Ui.FUNDO
	fundo.set_anchors_preset(PRESET_FULL_RECT)
	_caixa_tela.add_child(fundo)
	var arq := "res://scripts/ui/%s.gd" % l[2]
	tela_no = load(arq).new() if ResourceLoader.exists(arq) else Tela.new()
	tela_no.jogo = self
	tela_no.m = m
	tela_no.est = estado(local)
	tela_no.set_meta("lugar", local)
	Ui.enche(tela_no)
	var atalhos := Ui.linha([], 4)
	for k in LUGARES:
		if k in ["fundador", "diretoria"]: continue
		var b := Ui.bot_ic(LUGARES[k][4], ir.bind(k), LUGARES[k][0], 17)
		if k == local: Ui.marca(b, true)
		atalhos.add_child(b)
	var cab := Ui.linha([Ui.tit(l[0].to_upper(), 34, l[1].lightened(0.25))], 14)
	var extra: Control = tela_no.topo()
	if extra: cab.add_child(extra)
	cab.add_child(Ui.espaco())
	var ir_para := MenuButton.new()
	ir_para.text = "Ir para…"
	var menu := ir_para.get_popup()
	for k in LUGARES: menu.add_item(LUGARES[k][0])
	menu.index_pressed.connect(func(idx): ir(LUGARES.keys()[idx]))
	cab.add_child(ir_para)
	cab.add_child(atalhos)
	atalhos.visible = false
	cab.resized.connect(func():
		if not is_instance_valid(cab): return
		var livre := cab.size.x - cab.get_combined_minimum_size().x
		if atalhos.visible: livre += atalhos.get_combined_minimum_size().x + 14
		atalhos.visible = livre >= atalhos.get_combined_minimum_size().x + 14
	)
	cab.add_child(Ui.bot_ic("voltar", voltar, "Voltar (Esc)", 18, "Voltar" if _historia.size() else "Lote"))
	corpo = MarginContainer.new()
	Ui.enche(corpo)
	var tudo := Ui.coluna([Ui.faixa(l[1]), Ui.margem(cab, 20, 6, 20, 2), Ui.enche(Ui.margem(corpo, 20, 2, 20, 14))], 0)
	tudo.set_anchors_preset(PRESET_FULL_RECT)
	tudo.offset_top = 92
	_caixa_tela.add_child(tudo)
	corpo.add_child(tela_no)
	if rol.size(): tela_no.repoe.call_deferred(rol)
	hud.modo(false)
	lote.visible = false
	hud.atualiza()
	_camada()


func avisar(t: String) -> void:
	if t == "":
		return
	aviso_l.text = t
	aviso.visible = true
	aviso.modulate.a = 1.0
	if _aviso_tween and _aviso_tween.is_valid(): _aviso_tween.kill()
	_aviso_tween = aviso.create_tween()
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
	if prefs.get_value("geral", "pausar", true) and m.fundador.get("agencia", {}).get("ativos", []).any(func(x): return x.estado == "oferta" and x.prazo == m.semana + 1):
		define_veloc(0)
		avisar("Convite vence em uma semana. Abra Minha carreira ou pressione F1.")
	if m.semana % 2 == 0 and m.salvar() != OK:
		define_veloc(0)
		avisar("Falha no salvamento automático. Verifique o espaço livre.")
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


## Abre uma noite em tela cheia que não veio de uma decisão pendente.
func noite(n: Noite, p: Dictionary) -> void:
	atualizar()
	Ui.limpar(camada)
	camada.visible = true
	camada.set_meta("fecha", true)
	camada.add_child(n)
	n.comeca(self, p)


func abrir_convites() -> void:
	var opcoes_: Array = m.fundador.get("agencia", {}).get("ativos", []).filter(func(x): return x.estado == "oferta")
	opcoes_.sort_custom(func(a, b): return a.prazo < b.prazo)
	estado("fundador").merge({"aba": "convites", "externo": opcoes_[0].id if opcoes_ else ""}, true)
	ir("fundador")


func guia() -> void:
	Guia.abrir(self)


func _aplicar_preferencias() -> void:
	var volume := clampi(int(prefs.get_value("geral", "volume", 100)), 0, 100)
	AudioServer.set_bus_mute(0, volume == 0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxi(1, volume) / 100.0))
	var modo := Window.MODE_FULLSCREEN if prefs.get_value("geral", "cheia", false) else Window.MODE_WINDOWED
	if DisplayServer.get_name() != "headless" and (get_window().mode == Window.MODE_FULLSCREEN) != (modo == Window.MODE_FULLSCREEN):
		get_window().mode = modo
	get_window().content_scale_factor = clampf(float(prefs.get_value("geral", "escala", 100)) / 100.0, 0.9, 1.1)


func _preferencia(k: String, v: Variant) -> void:
	prefs.set_value("geral", k, v)
	_aplicar_preferencias()
	if prefs.save(PREFS) != OK and m: avisar("Não foi possível salvar as preferências.")


func opcoes() -> void:
	var v := int(prefs.get_value("geral", "volume", 100))
	var texto := Ui.rot("Volume geral   ·   %d%%" % v, 16, Ui.TINTA)
	var des := Ui.desliza(v, 0, 100, 5, func(n):
		texto.text = "Volume geral   ·   %d%%" % n
		_preferencia("volume", int(n)))
	var ver := Ui.escolha([[false, "Janela"], [true, "Tela cheia"]], prefs.get_value("geral", "cheia", false), func(x): _preferencia("cheia", x))
	var tamanho := Ui.escolha([[90, "Compacta"], [100, "Normal"], [110, "Ampliada"]], prefs.get_value("geral", "escala", 100), func(x): _preferencia("escala", x))
	var av := Ui.escolha([[true, "Pausar"], [false, "Continuar"]], prefs.get_value("geral", "pausar", true), func(x): _preferencia("pausar", x))
	janela(Ui.coluna([Ui.tit("Opções", 42), texto, des, Ui.rot("Modo de exibição   ·   F11"), ver, Ui.rot("Tamanho da interface"), tamanho,
		Ui.rot("Quando faltar uma semana para um convite vencer"), av, Ui.separador(), Ui.bot("Voltar à pausa", menu_pausa, true)], 13), 570, true)


func menu_pausa() -> void:
	define_veloc(0)
	var arquivos := Ui.linha([], 9)
	for k in range(1, 4):
		var chave := "manual" + str(k)
		arquivos.add_child(Ui.cresce(Ui.bot("Arquivo %d%s" % [k, " •" if Mundo.existe(chave) else ""], _copiar.bind(chave, k))))
	janela(Ui.coluna([Ui.tit("Pausa", 44), Ui.bot("Continuar", _fecha_camada, true),
		Ui.linha([Ui.cresce(Ui.bot("Guia da semana   ·   F1", guia)), Ui.cresce(Ui.bot("Opções", opcoes))]),
		Ui.bot("Salvar agora", _guardar.bind("auto", false)), Ui.separador(), Ui.rot("Salvar uma cópia independente  ·  • ocupada", 15, Ui.CINZA),
		arquivos, Ui.separador(), Ui.bot("Salvar e voltar ao menu", _guardar.bind("auto", true))], 12), 490, true)


func _copiar(chave: String, k: int) -> void:
	if not Mundo.existe(chave):
		_guardar(chave, false)
		return
	_fecha_camada()
	janela(Ui.coluna([Ui.tit("Substituir o arquivo %d?" % k, 32), Ui.rot("A cópia anterior nesse arquivo será perdida.", 16, Ui.CINZA),
		Ui.linha([Ui.bot("Voltar", func(): _fecha_camada(); menu_pausa(), true), Ui.bot("Substituir", _guardar.bind(chave, false))])], 14), 510, true)


func _guardar(chave: String, sair: bool) -> void:
	if m.salvar(chave) != OK:
		avisar("Falha ao salvar. Confira o espaço livre.")
		return
	if sair:
		mostrar_menu()
		return
	_fecha_camada()
	avisar("Partida salva.")


func _camada() -> void:
	if camada.has_meta("fecha"):
		return
	Ui.limpar(camada)
	camada.visible = m.fim != "" or not m.pendencias.is_empty()
	if not camada.visible:
		return
	var cx: VBoxContainer
	if m.fim != "":
		cx = Ui.coluna([], 12)
		cx.add_child(Ui.tit("O estúdio fechou", 44))
		cx.add_child(Ui.rot("Foram 16 semanas no vermelho e o banco encerrou o crédito. %s lançou %d filmes." % [m.estudio.nome, m.meus().filter(func(f): return f.lancado >= 0).size()], 17, Ui.TINTA, false, true))
		cx.add_child(Ui.bot("Voltar ao menu", mostrar_menu, true))
		janela(cx)
		return
	var p: Dictionary = m.pendencias[0]
	if p.tipo == "estreia" and m.filmes.has(p.filme):
		var n := NoiteEstreia.new()
		camada.add_child(n)
		n.comeca(self, p)
		return
	if p.tipo == "festa" and not NoiteGala.achar(m, p).is_empty():
		var n := NoiteGala.new()
		camada.add_child(n)
		n.comeca(self, p)
		return
	if p.tipo in ["bastidor", "censura"]:
		janela(TelaBastidores.carta(self, p), 760.0)
		return
	cx = Ui.coluna([], 12)
	cx.add_child(Ui.tit(p.titulo, 42))
	cx.add_child(Ui.rot(p.texto, 17, Ui.TINTA, false, true))
	for i in p.opcoes.size():
		var o: Dictionary = p.opcoes[i]
		var l := Ui.linha([Ui.rot(o.t, 17, Ui.TINTA, true), Ui.espaco(), Ui.rot(o.det, 16, Ui.CINZA)])
		cx.add_child(Ui.clicavel(l, func(): avisar(m.decidir(i)); m.salvar(); atualizar(), false, 12, Ui.PAINEL2))
	janela(cx)
