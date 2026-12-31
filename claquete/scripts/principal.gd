extends Control
## Casca do jogo: menu inicial, lote, relógio, lugares que se abrem por cima e decisões pendentes.

const Guia := preload("res://scripts/ui/guia.gd")
var PREFS := "user://preferencias.cfg"
var prefs := ConfigFile.new()
var destino := {}          ## viagem marcada na Agenda: {nome, de, ate}. Vale até chegar ou a pessoa desistir
var _veloc_antes := 0
const SEG_SEMANA := [0.0, 9.0, 3.6, 1.1]   ## duração de uma semana em cada velocidade
const LARGURA_BOA := 1360.0              ## abaixo dela a página de um lugar encolhe para caber
## lugar: [nome, cor, script da tela, prédio do lote, ícone]
const LUGARES := {
	"fundador": ["Minha carreira", Color("cfaa59"), "tela_fundador", "escritorio", "pessoas"],
	"diretoria": ["Diretoria", Color("d29f50"), "tela_diretoria", "escritorio", "lapis"],
	"escritorio": ["Escritório", Color("c9a24a"), "tela_escritorio", "escritorio", "casa"], "roteiros": ["Casa dos roteiros", Color("d2714a"), "tela_roteiros", "roteiros", "lapis"],
	"elenco": ["Elenco e equipe", Color("2fa79f"), "tela_elenco", "elenco", "pessoas"], "filmes": ["Meus filmes", Color("d9a441"), "tela_filmes", "som1", "claquete"],
	"olheiros": ["Casa de talentos", Color("e0739b"), "tela_olheiros", "talentos", "binoculo"], "bastidores": ["Clube Refletor", Color("d8486f"), "tela_bastidores", "clube", "mascara"],
	"montagem": ["Montagem e trailer", Color("7b9cc4"), "tela_montagem", "pos", "tesoura"], "atelie": ["Ateliê de capas", Color("e8833a"), "tela_atelie", "atelie", "pincel"],
	"mercado": ["Bilheteria", Color("c2405a"), "tela_bilheteria", "cinema", "bilhete"], "premios": ["Sala de prêmios", Color("dcb64c"), "tela_premios", "museu", "trofeu"],
	"series": ["Séries", Color("a06cd5"), "tela_series", "tv", "tv"], "viagens": ["Viagens e festivais", Color("62b8d9"), "tela_viagens", "aeroporto", "globo"],
	"jornal": ["Jornal e redes", Color("6fb27a"), "tela_jornal", "banca", "jornal"], "dados": ["Estatísticas", Color("5b9bd5"), "tela_dados", "dados", "grafico"],
	"cinemateca": ["Cinemateca", Color("59b8a6"), "tela_cinemateca", "dados", "rolo"],
	"selo": ["Meu selo", Color("e0523f"), "tela_selo", "escritorio", "selo"],
	"rivais": ["Rivais e mercado", Color("d1603d"), "tela_rivais", "cinema", "fogo"],
	"estrelato": ["Estrelato", Color("e8b84a"), "tela_estrelato", "talentos", "estrela"],
	"acervo": ["História do cinema", Color("b08a63"), "tela_acervo", "dados", "rolo"]}
## Ordem do menu do lado. Cada grupo é uma etapa da vida do estúdio.
const GRUPOS := [["ESTÚDIO", ["escritorio", "diretoria", "fundador", "selo"]], ["GENTE", ["elenco", "olheiros", "estrelato", "bastidores"]],
	["CRIAR", ["roteiros", "filmes", "montagem", "atelie", "series"]], ["LANÇAR", ["mercado", "viagens", "premios"]], ["MUNDO", ["rivais", "jornal", "dados", "cinemateca", "acervo"]]]
## Nome que cabe no menu e a frase que diz para que serve o lugar.
const CURTOS := {
	"escritorio": ["Escritório", "Caixa, dívidas, setores do estúdio e o que precisa de você hoje."],
	"diretoria": ["Diretoria", "Contrate executivos, apresente ideias e defina quanto cada um decide sem você."],
	"fundador": ["Minha carreira", "Sua vida de artista: papéis, convites de fora, agenda e palcos."],
	"selo": ["Meu selo", "A cara da casa: o que ela defende, quem a segue e os filmes que ela compra para lançar."],
	"rivais": ["Rivais", "O mercado ao vivo: as casas concorrentes, quem as comanda e as estreias de todo mundo."],
	"estrelato": ["Estrelato", "Gente que nasce anônima e pode virar lenda: quem sobe, quem cai e quem você promove."],
	"roteiros": ["Roteiros", "Compre um texto pronto, encomende uma história ou sorteie uma ideia nova."],
	"elenco": ["Elenco e equipe", "Procure artistas do mundo todo, compare e contrate."],
	"filmes": ["Meus filmes", "Cada produção, da equipe e verba até o último dia de filmagem."],
	"montagem": ["Montagem", "Decida o corte final, teste com plateia e monte o trailer."],
	"atelie": ["Capas", "Desenhe a capa que vai vender o filme."],
	"series": ["Séries", "Crie um piloto, negocie com canais e acompanhe a audiência."],
	"mercado": ["Bilheteria", "Marque estreias e veja como cada filme rende pelo mundo."],
	"viagens": ["Festivais e viagens", "Inscreva filmes em festivais e leve o elenco pelo mundo."],
	"premios": ["Prêmios", "Indicações, vencedores e as próximas cerimônias."],
	"olheiros": ["Talentos", "Mande olheiros para descobrir artistas antes da fama."],
	"bastidores": ["Bastidores", "Romances, brigas e segredos. Aqui só circulam personagens inventados."],
	"jornal": ["Jornal e redes", "O que a imprensa e o público dizem do estúdio e do cinema."],
	"dados": ["Estatísticas", "Rankings, recordes e gráficos da sua história e do mercado."],
	"cinemateca": ["Cinemateca", "Reveja seus filmes e organize reprises."],
	"acervo": ["História do cinema", "Filmes, séries e artistas reais, de 1920 até hoje."]}

var m: Mundo
var lote: Lote
var hud                    ## Hud no computador, HudCel no celular
var telao: Telao           ## cenário pintado do lugar aberto
var lia: PanelContainer         ## gaveta da assistente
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
var _aviso_g: Gravura
var _adiada := {}              ## a decisão que a pessoa guardou para olhar o estúdio antes
var _lembrete: Control
var veloc := 0
var relogio := 0.0
var pulando := 0
var _caixa_tela: Control
var _pagina: Control
var _pe_pagina: PanelContainer   ## só no celular
var _aviso_tween: Tween
var _entrada: Tween
var _historia := []


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	var args := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if Cel.vale(args):
		Cel.liga(get_window(), args)
		Dedo.liga(self)
	theme = Ui.tema()
	Loja.liga(self, args)
	if args.has("idioma"): fala(args.idioma, false)
	Fala.anota = args.has("faltas")
	if args.has("tool"):
		get_tree().quit(await load("res://scripts/ferramentas/ferramentas.gd").new().rodar(args.tool, args, self))
		return
	get_tree().quit_on_go_back = false
	Sons.liga(get_tree())
	var vieram := Mudanca.ao_abrir()
	if prefs.load(PREFS) != OK: prefs.clear()
	_aplicar_preferencias()
	if not args.has("idioma"): fala(prefs.get_value("geral", "idioma", Fala.do_aparelho()), false)
	aplica_modo()
	mostrar_menu()
	if vieram: get_child(0).avisa("%s do Claquete veio para cá." % "Uma partida" if vieram == 1 else "%d partidas do Claquete vieram para cá." % vieram)


## Troca o idioma do jogo. Quem chama refaz a tela, porque parte do texto é desenhada.
func fala(lingua: String, guarda := true) -> void:
	Fala.inicia(lingua)
	Fala.filmes(Banco.F)
	Fabrica.esquece()
	Nomes.esquece()
	if guarda:
		prefs.set_value("geral", "idioma", lingua)
		prefs.save(PREFS)


## Escolha feita na tela: com partida aberta, o estúdio inteiro é remontado no idioma novo.
func troca_fala(lingua: String) -> void:
	if lingua == Fala.atual: return
	fala(lingua)
	if m:
		var onde := local
		iniciar(m)
		if onde != "": ir(onde)
	else: mostrar_menu()


func _notification(o: int) -> void:
	if o in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED] and m and m.fim == "":
		m.salvar()
	if o == NOTIFICATION_APPLICATION_PAUSED and m and is_instance_valid(hud): define_veloc(0)
	if o == NOTIFICATION_WM_GO_BACK_REQUEST: recua()
	if o == NOTIFICATION_APPLICATION_FOCUS_OUT and prefs:
		if m and is_instance_valid(hud) and Opcoes.ler(self, "pausa_foco") and veloc > 0:
			define_veloc(0)
			avisar("Pausei enquanto você estava fora.")
		if Opcoes.ler(self, "mudo_foco"): AudioServer.set_bus_mute(0, true)
	if o == NOTIFICATION_APPLICATION_FOCUS_IN and prefs: AudioServer.set_bus_mute(0, int(Opcoes.ler(self, "volume")) == 0)


func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_pressed() and not e.is_echo() and e.keycode == KEY_F11:
		_preferencia("cheia", get_window().mode != Window.MODE_FULLSCREEN)
		get_viewport().set_input_as_handled()
		return
	if m == null and e.is_pressed() and e.keycode == KEY_ESCAPE and is_instance_valid(camada) and camada.visible:
		_fecha_camada()
		get_viewport().set_input_as_handled()
		return
	if m == null or not e.is_pressed() or e.is_echo():
		return
	if e.keycode == KEY_K and e.is_command_or_control_pressed() and not camada.visible:
		busca()
		get_viewport().set_input_as_handled()
		return
	if e.is_command_or_control_pressed() and not camada.visible and e.keycode in [KEY_S, KEY_Z]:
		if get_viewport().gui_get_focus_owner() is LineEdit or get_viewport().gui_get_focus_owner() is TextEdit: return
		if e.keycode == KEY_S: _guardar(m.casa(), false)
		else: desfaz_semana()
		get_viewport().set_input_as_handled()
		return
	if e.keycode == KEY_ESCAPE:
		if not camada.visible and hud.recolhe(): pass
		elif lia.visible and not camada.visible: lia.fecha()
		elif camada.visible:
			if camada.has_meta("fecha"): _fecha_camada()
		elif local != "": voltar()
		else: menu_pausa()
	elif camada.visible:
		return
	elif get_viewport().gui_get_focus_owner() is LineEdit or get_viewport().gui_get_focus_owner() is TextEdit:
		return
	elif e.keycode == KEY_L:
		assistente()
	elif e.keycode == KEY_M:
		central()
	elif e.keycode == KEY_T:
		var fs := m.meus("desenvolvimento").filter(func(f): return not Producao.falta_cargos(f).is_empty())
		if fs: Escalacao.abre(self, m.filmes[filme_sel] if fs.any(func(f): return f.id == filme_sel) else fs[-1])
		else: avisar("Nenhum filme em preparação tem cargo vazio.")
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
	elif e.keycode == KEY_5:
		agenda()
	else:
		return
	get_viewport().set_input_as_handled()


## O botão Voltar do celular: fecha o que está por cima, depois a tela, e só no começo abre a pausa.
func recua() -> void:
	for c in get_children():
		if c is Cinejornal:
			c.recua()
			return
	var soltas := find_children("*", "FolhaCel", true, false).filter(func(f): return f._solta and not f.is_queued_for_deletion())
	if soltas:
		soltas[-1].fecha()
		return
	if m == null:
		if is_instance_valid(camada) and camada.visible: _fecha_camada()
		elif get_child_count() and get_child(0).has_method("recua"): get_child(0).recua()
		return
	if camada.visible:
		if not camada.has_meta("fecha"): return
		var n := camada.get_child(0) if camada.get_child_count() else null
		if n is FolhaCel: n.fecha()
		elif n and n.has_method("recua"): n.recua()
		else: _fecha_camada()
	elif lia.visible: lia.fecha()
	elif hud.recolhe(): pass
	elif is_instance_valid(tela_no) and local != "" and tela_no.recua(): pass
	elif local != "": voltar()
	else: menu_pausa()


# ---------- partida

func mostrar_menu() -> void:
	m = null
	hud = null
	veloc = 0
	local = ""
	Ui.destaque = Ui.AMARELO
	Ui.limpar(self)
	Trilha.pede()
	add_child(load("res://scripts/ui/menu.gd").new().com(self))


func comecar(nome: String, porte: String, ano := 2027, pais := "US", semente := 0, bastidor := 2, op: Dictionary = {}) -> void:
	iniciar(Mundo.novo(nome.strip_edges(), porte, ano, pais, semente, bastidor, op))
	if not op.is_empty(): ir("diretoria")


func iniciar(mundo: Mundo) -> void:
	m = mundo
	destino = {}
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
	hud = HudCel.novo(self) if Ui.cel else Hud.novo(self)
	telao = Telao.novo()
	telao.visible = false
	add_child(telao)
	_caixa_tela = Control.new()
	_caixa_tela.set_anchors_preset(PRESET_FULL_RECT)
	_caixa_tela.visible = false
	_caixa_tela.resized.connect(_ajusta_pagina)
	add_child(_caixa_tela)
	add_child(hud)
	add_child(Passo.novo(self))
	lia = PainelLia.novo(self)
	add_child(lia)
	camada = Control.new()
	camada.set_anchors_preset(PRESET_FULL_RECT)
	camada.visible = false
	add_child(camada)
	aviso = PanelContainer.new()
	aviso.add_theme_stylebox_override("panel", Ui.caixa(Ui.AMARELO, 4, 12))
	aviso_l = Ui.rot("", 17, Ui.ESCURO, true)
	aviso_l.size_flags_vertical = SIZE_SHRINK_CENTER
	_aviso_g = Gravura.nova("", 62.0, 4.0)
	_aviso_g.custom_minimum_size = Vector2(106, 62)
	aviso.add_child(Ui.linha([_aviso_g, aviso_l], 14))
	aviso.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM, PRESET_MODE_MINSIZE, 46)
	if Ui.cel: aviso.offset_top = -HudCel.baixo() - 40; aviso.offset_bottom = aviso.offset_top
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
	if Ui.cel and t != local: estado(t)._dentro = false
	_abre(t)


func _abre(t: String) -> void:
	Campanha.evento(m, "visita:" + t)
	if local != "" and local != t: _historia.append([local, filme_sel, pessoa_sel])
	if _historia.size() > 24: _historia.pop_front()
	_mostra(t)


func _mostra(t: String) -> void:
	var novo := local != t
	hud.recolhe()
	if novo and local == "":
		define_veloc(0)
		var p: String = LUGARES[t][3]
		if not Ui.cel: lote.centra(CenaIso.tela(Lote.LUGARES[p][0] + 9.0, Lote.LUGARES[p][1] + 7.0), 1.15)
	if t in ["diretoria", "fundador", "escritorio", "roteiros", "elenco", "montagem", "atelie", "cinemateca"]: define_veloc(0)
	local = t
	_monta_tela()
	if novo and not Ui.calmo: _entra()


## A tela do lugar sobe um pouco e aparece, enquanto o cenário de trás se funde com o de antes.
func _entra() -> void:
	if _entrada and _entrada.is_valid(): _entrada.kill()
	_caixa_tela.modulate.a = 0.0
	_caixa_tela.position.y = 14.0
	_entrada = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_entrada.tween_property(_caixa_tela, "modulate:a", 1.0, 0.22)
	_entrada.tween_property(_caixa_tela, "position:y", 0.0, 0.32)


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
	telao.esconde()
	lote.visible = true
	if not Ui.cel: lote.centra(CenaIso.tela(60, 53), 0.56)
	atualizar()


## A abertura animada da casa em tela cheia, quando uma carreira nova começa. Qualquer tecla ou clique pula.
func sessao_de_abertura() -> void:
	if DisplayServer.get_name() == "headless" or m == null or not m.estudio.has("marca"): return
	add_child(Sessao.nova(m.estudio.marca))


func abrir_filme(id: String) -> void:
	filme_sel = id
	ir_dentro("filmes")


## Abre um lugar já no item escolhido; no celular, Voltar sai direto, sem passar pela lista.
func ir_dentro(t: String) -> void:
	if t != "elenco": escalando = {}
	if local != t or not estado(t).get("_dentro", false): estado(t)._direto = true
	estado(t)._dentro = true
	_abre(t)


## Qualquer obra: a do estúdio abre o projeto, as outras abrem no acervo.
func abrir_obra(id: String) -> void:
	if id.begins_with("ext_"):
		estado("fundador").merge({"aba": "convites", "externo": id}, true)
		ir("fundador")
	elif m.filmes.has(id): abrir_filme(id)
	elif m.series.has(id):
		estado("series").merge({"aba": "minhas", "sel": id}, true)
		for k in ["temp", "ep", "papel"]: estado("series").erase(k)
		ir_dentro("series")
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
	telao.com_epoca = Opcoes.ler(self, "epoca")
	telao.mostra(local, m.ano())
	if not telao.visible:   # lugar que ainda não tem pintura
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
	if Ui.cel:
		_pagina_cel(rol)
		return
	var alto := Ui.coluna([_cabecalho()], 6)
	var extra: Control = tela_no.cabeca()
	if extra: alto.add_child(extra)
	corpo = MarginContainer.new()
	Ui.enche(corpo)
	var cab := Ui.margem(alto, 22, 13, 20, 9)
	var tudo := Ui.coluna([cab, Ui.enche(Ui.margem(corpo, 20, 6, 20, 14))], 0)
	cab.resized.connect(func(): telao.define_topo(Hud.ALTO + cab.size.y * tudo.scale.y))
	_caixa_tela.add_child(tudo)
	_pagina = tudo
	corpo.add_child(tela_no)
	_ajusta_pagina()
	tudo.minimum_size_changed.connect(_ajusta_pagina)
	if rol.size(): tela_no.repoe.call_deferred(rol)
	hud.modo(false)
	lote.visible = false
	hud.atualiza()
	lia.atualiza()
	_camada()


## No celular a página é uma coluna só: as abas presas no alto e o resto rolando sob o dedo.
func _pagina_cel(rol: Dictionary) -> void:
	var tudo := Ui.coluna([], 0)
	var extra: Control = tela_no.cabeca()
	if extra: tudo.add_child(Ui.margem(extra, 0, 6, 0, 8))
	var rola := ScrollContainer.new()
	rola.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rola.set_meta("nome", "pagina")
	Ui.enche(rola)
	tela_no.size_flags_vertical = SIZE_SHRINK_BEGIN
	corpo = Ui.margem(tela_no, Cel.MARGEM, 6 if extra else 14, Cel.MARGEM, 44)
	Ui.enche(corpo)
	rola.add_child(corpo)
	tudo.add_child(rola)
	_pe_pagina = PanelContainer.new()
	_pe_pagina.visible = false
	tudo.add_child(_pe_pagina)
	_caixa_tela.add_child(tudo)
	_pagina = tudo
	tudo.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	tudo.offset_top = HudCel.alto()
	tudo.offset_bottom = -HudCel.baixo()
	telao.define_topo(HudCel.alto() + (54.0 if extra else 0.0))
	if rol.size(): _repoe_cel.call_deferred(weakref(rola), int(rol.get("pagina", 0)))
	hud.modo(false)
	lote.visible = false
	hud.atualiza()
	lia.atualiza()
	_camada()


## O pé preso da página: o passo principal da tela, sempre ao alcance do polegar.
func pe_pagina() -> void:
	if not is_instance_valid(_pe_pagina): return
	Ui.limpar(_pe_pagina)
	var baixo: Control = tela_no.pe_cel()
	_pe_pagina.visible = baixo != null
	if baixo == null: return
	var s := Ui.caixa(Color(Ui.BARRA, 0.97), 0, 0)
	s.border_width_top = 1
	s.border_color = Ui.LINHA
	_pe_pagina.add_theme_stylebox_override("panel", s)
	_pe_pagina.add_child(Ui.margem(baixo, Cel.MARGEM, 9, Cel.MARGEM, 30))
	Cel.cabe(_pe_pagina, size.x)


## Leva a página do celular a uma altura, depois que o conteúdo novo assentou.
func rola_pagina(y: int) -> void:
	if not is_instance_valid(_pagina): return
	for s in _pagina.get_children(): if s is ScrollContainer and s.has_meta("nome") and s.get_meta("nome") == "pagina": _repoe_cel.call_deferred(weakref(s), y)


func _repoe_cel(ref: WeakRef, y: int) -> void:
	for i in 2: await get_tree().process_frame
	var r := ref.get_ref() as ScrollContainer
	if r: r.scroll_vertical = y


## A página ocupa o espaço ao lado do menu. Com a interface grande ou a janela estreita ela encolhe só o que falta,
## para nenhum número ou botão sair da tela.
func _ajusta_pagina() -> void:
	if not is_instance_valid(_pagina) or Ui.cel: return
	var sobra := Vector2(_caixa_tela.size.x - hud.lado(), _caixa_tela.size.y - Hud.ALTO)
	var quer := maxf(LARGURA_BOA, _pagina.get_combined_minimum_size().x)
	if is_instance_valid(tela_no) and is_instance_valid(tela_no._raiz): quer = maxf(quer, tela_no._raiz.get_combined_minimum_size().x + 40.0)
	var k := clampf(sobra.x / quer, 0.5, 1.0)
	if is_equal_approx(k, _pagina.scale.x) and _pagina.size.is_equal_approx(sobra / k): return
	_pagina.scale = Vector2(k, k)
	_pagina.position = Vector2(hud.lado(), Hud.ALTO)
	_pagina.size = sobra / k


## Alto do lugar, sobre o cenário nítido: a etapa a que ele pertence, o nome em letra de cartaz e para que serve.
func _cabecalho() -> Control:
	var volta := Ui.bot_ic("voltar", voltar, "Voltar para %s (Esc)" % ("a tela anterior" if _historia.size() else "o lote do estúdio"), 20)
	var grupo := ""
	for g in GRUPOS: if local in g[1]: grupo = g[0]
	var nome := Ui.sombreia(Ui.tit(CURTOS[local][0], 46))
	var frase := Ui.sombreia(Ui.corta(Ui.rot(CURTOS[local][1], 16, Ui.TINTA)))
	frase.size_flags_vertical = SIZE_SHRINK_END
	return Ui.linha([volta, Ui.coluna([Ui.sombreia(Ui.sobretitulo(grupo, Ui.destaque)), nome], -7), Ui.cresce(Ui.margem(frase, 6, 0, 0, 8)), tela_no.atalhos()], 14)


## Recado curto no pé da tela. Com ilustração, mostra a cena da decisão que acabou de ser tomada.
func avisar(t: String, arte := "") -> void:
	if t == "":
		return
	aviso_l.text = Ui.de_dedo(t) if Ui.cel else t
	aviso_l.autowrap_mode = TextServer.AUTOWRAP_OFF
	aviso_l.custom_minimum_size.x = 0.0
	var cabe := size.x - 60.0 if Ui.cel else 760.0
	if aviso_l.get_minimum_size().x > cabe:
		aviso_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		aviso_l.custom_minimum_size.x = cabe
	_aviso_g.visible = not Ui.cel and arte != "" and Gravura.existe(arte)
	if _aviso_g.visible: _aviso_g.troca(arte)
	aviso.reset_size()
	aviso.visible = true
	aviso.modulate.a = 1.0
	if _aviso_tween and _aviso_tween.is_valid(): _aviso_tween.kill()
	_aviso_tween = aviso.create_tween()
	_aviso_tween.tween_interval(clampf(1.8 + t.length() * 0.032, 3.0, 7.0))
	_aviso_tween.tween_property(aviso, "modulate:a", 0.0, 0.4)
	_aviso_tween.tween_callback(func(): aviso.visible = false)


func atualizar() -> void:
	Trilha.pede(m.ano())
	if local != "":
		_monta_tela()
		Missao.confere(self)
		return
	Ui.destaque = Ui.AMARELO
	hud.modo(true)
	hud.atualiza()
	lote.atualiza()
	lia.atualiza()
	_camada()
	Missao.confere(self)


# ---------- tempo

func define_veloc(v: int) -> void:
	if v > 0 and m and not m.pendencias.is_empty():   # o tempo só anda depois da resposta
		if not camada.visible: decidir_agora()
		v = 0
	if (v > 0) != (veloc > 0): Sons.toque("claquete" if v > 0 else "entra", 0.55)
	veloc = v
	if v == 0: pulando = 0
	hud.marca_veloc(v)
	hud.viagem()


## Corre até uma decisão, uma estreia ou uma mudança de fase, no máximo as semanas escolhidas nas opções.
func pular() -> void:
	if camada.visible:
		return
	if not m.pendencias.is_empty():
		decidir_agora()
		return
	if destino:
		ir_ate(destino.nome, destino.ate)
		return
	var n := int(Opcoes.ler(self, "ate"))
	define_veloc(3)
	pulando = n


func _process(dt: float) -> void:
	if Ui.cel: position.y = Cel.sobe(self)
	if m == null or lote == null or not is_instance_valid(lote):
		return
	if veloc > 0 and not camada.visible:
		relogio += dt / (SEG_SEMANA[veloc] * float(Opcoes.ler(self, "ritmo")) / 100.0)
		if relogio >= 1.0:
			relogio = 0.0
			_passa_semana()
	hud.tic(relogio)
	# Uma volta do sol por semana: o dia nasce e escurece enquanto a semana corre.
	lote.define_hora(8.0 + relogio * 24.0)


func _passa_semana() -> void:
	var fases := m.meus().map(func(f): return f.fase)
	var azul: bool = m.estudio.caixa >= 0.0
	var antes := veloc
	if Loja.travou(m):
		_fim_gratis()
		return
	if Campanha.perdeu(m):      # o prazo da lata acabou: o tempo não anda mais
		define_veloc(0)
		atualizar()
		return
	Opcoes.guarda(self)
	if not m.avancar():
		define_veloc(0)
		atualizar()
		return
	var mudou := m.meus().map(func(f): return f.fase) != fases
	if not m.pendencias.is_empty() or m.fim != "":
		_veloc_antes = antes if pulando == 0 or destino else 0
		define_veloc(0)
	elif mudou and (Opcoes.ler(self, "viagem_fase") if destino else (pulando > 0 or Opcoes.ler(self, "pausa_fase"))): define_veloc(0)
	elif pulando > 0:
		pulando -= 1
		if pulando == 0: define_veloc(0)
	if destino and m.semana >= int(destino.ate):   # uma decisão no meio só pausa: a viagem continua marcada
		var nome: String = destino.nome
		destino = {}
		define_veloc(0)
		avisar("Chegamos: %s." % nome)
	if azul and m.estudio.caixa < 0.0 and Opcoes.ler(self, "pausa_vermelho"):
		define_veloc(0)
		avisar("O caixa ficou negativo. " + Regras.banco_txt(m))
	if Opcoes.ler(self, "pausar") and m.fundador.get("agencia", {}).get("ativos", []).any(func(x): return x.estado == "oferta" and x.prazo == m.semana + 1):
		define_veloc(0)
		avisar("Convite vence em uma semana. Abra Minha carreira ou pressione F1.")
	if Loja.eu and not Loja.eu.completa and Loja.faltam(m) == 8: avisar("Faltam 8 semanas da parte grátis desta carreira.")
	if m.semana % int(Opcoes.ler(self, "salvar")) == 0 and m.salvar() != OK:
		define_veloc(0)
		avisar("Falha no salvamento automático. Verifique o espaço livre.")
	atualizar()


## Na edição da Play, o tempo para no fim dos dois anos grátis. A carreira continua aberta para olhar.
func _fim_gratis() -> void:
	pulando = 0
	destino = {}
	define_veloc(0)
	m.salvar()
	Balcao.fim_da_parte_gratis(self)


## Destinos para pular direto: [nome, semana]. Só entram os que ainda não chegaram.
func destinos() -> Array: return AgendaCasa.destinos(m).map(func(x): return [x.nome, x.s])


## Corre até a semana pedida. Uma decisão para o tempo; Seguir, no contador, ou Avançar retomam o caminho.
func ir_ate(nome: String, semana_: int) -> void:
	if camada.visible: return
	if destino.get("ate", -1) != semana_: destino = {"nome": nome, "de": m.semana, "ate": semana_}
	if not m.pendencias.is_empty():
		hud.viagem()
		decidir_agora()
		return
	define_veloc(3)
	pulando = maxi(1, semana_ - m.semana)


func desiste() -> void:
	destino = {}
	define_veloc(0)


## A folha do ano: escolher uma data para onde correr, ou uma lata para voltar.
func agenda(semana_ := -99999) -> void:
	hud.recolhe()
	Folhinha.abrir(self, semana_)


## Usado pelos testes: avança já, sem esperar o relógio.
func avancar(maximo: int) -> void:
	if not camada.visible and not m.pendencias.is_empty():
		decidir_agora()
		return
	for i in maximo:
		if Loja.travou(m):
			_fim_gratis()
			break
		if camada.visible or not m.avancar():
			break
		if not m.pendencias.is_empty():
			break
	m.salvar()
	atualizar()


# ---------- camada de cima: decisões, menu e fim

## A camada que fica por cima de tudo. O menu inicial limpa a da partida, então quem abre algo por lá cria a sua.
func por_cima() -> Control:
	if not is_instance_valid(camada) or not camada.is_inside_tree():
		camada = Control.new()
		camada.set_anchors_preset(PRESET_FULL_RECT)
		camada.visible = false
		add_child(camada)
	return camada


func janela(conteudo: Control, largura := 640.0, fecha := false) -> void:
	if Ui.cel:
		FolhaCel.abrir(self, "", conteudo, fecha)
		return
	Ui.limpar(por_cima())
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
	pn.add_theme_stylebox_override("panel", Ui.caixa(Ui.PAINEL, 9, 0, Ui.BORDA))
	pn.add_child(Ui.margem(conteudo, 28, 22, 28, 26))
	pn.custom_minimum_size.x = largura
	centro.add_child(pn)


func _fecha_camada() -> void:
	if not is_instance_valid(camada): return     # no menu, antes da primeira janela, não há o que fechar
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


## Abre ou fecha a gaveta da Lia.
func assistente() -> void:
	if lia.visible: lia.fecha()
	else: lia.abre()


## Todos os lugares numa tela só.
func central() -> void:
	hud.recolhe()
	if Ui.cel:
		hud.etapa(HudCel.N)
		return
	Central.abrir(self)


## Procurar qualquer coisa ou mandar um comando.
func busca() -> void:
	define_veloc(0)
	Procura.abrir(self)


## Aplica o modo claro ou escuro guardado nas preferências. Devolve se mudou.
func aplica_modo() -> void:
	Ui.modo(prefs.get_value("geral", "claro", false))
	theme = Ui.tema()


func troca_modo() -> void:
	_preferencia("claro", not Ui.claro)
	aplica_modo()
	if m: remonta()


## Refaz a moldura e a tela sem mexer na partida.
func remonta() -> void:
	var aberta := lia.visible
	var novo = HudCel.novo(self) if Ui.cel else Hud.novo(self)
	hud.add_sibling(novo)
	remove_child(hud)
	hud.queue_free()
	hud = novo
	var g := PainelLia.novo(self)
	lia.add_sibling(g)
	remove_child(lia)
	lia.queue_free()
	lia = g
	hud.marca_veloc(veloc)
	atualizar()
	if aberta: lia.abre()


func guia() -> void:
	Guia.abrir(self)


## A cabine do Cine Aurora, com as sete latas.
func campanha() -> void:
	SalaCampanha.abrir(self)


func _aplicar_preferencias() -> void:
	var volume := clampi(int(prefs.get_value("geral", "volume", 100)), 0, 100)
	AudioServer.set_bus_mute(0, volume == 0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxi(1, volume) / 100.0))
	var modo := Window.MODE_FULLSCREEN if prefs.get_value("geral", "cheia", false) else Window.MODE_WINDOWED
	if not OS.has_feature("mobile") and DisplayServer.get_name() != "headless" and (get_window().mode == Window.MODE_FULLSCREEN) != (modo == Window.MODE_FULLSCREEN):
		get_window().mode = modo
	get_window().content_scale_factor = clampf(float(prefs.get_value("geral", "escala", 100)) / 100.0, 0.9, 1.25)
	Engine.max_fps = maxi(0, int(Opcoes.ler(self, "quadros")))
	Ui.calmo = Opcoes.ler(self, "calmo")
	for c in Sons.CANAIS: Sons.volume(c, float(Opcoes.ler(self, Sons.CANAIS[c])))
	Trilha.fixa = str(Opcoes.ler(self, "banda"))
	if m: Trilha.pede(m.ano())


func _preferencia(k: String, v: Variant) -> void:
	prefs.set_value("geral", k, v)
	_aplicar_preferencias()
	if prefs.save(PREFS) != OK and m: avisar("Não foi possível salvar as preferências.")


func opcoes(aba := "tela") -> void:
	Opcoes.abre(self, aba)


## As cerimônias que abrem em tela cheia, conforme as opções. O que não abre é resolvido do mesmo jeito.
func _abre_noite(p: Dictionary) -> bool:
	match str(Opcoes.ler(self, "noites")):
		"nunca": return false
		"minhas":
			if p.tipo == "estreia": return true
			var q := NoiteGala.achar(m, p)
			return q.get("cats", []).any(func(c): return c.get("meu", false) or c.get("indicados", []).any(func(x): return x.get("meu", false)))
	return true


## Volta à velocidade em que o tempo corria antes de a decisão parar tudo, se a pessoa quiser.
func _retoma() -> void:
	if _veloc_antes > 0 and Opcoes.ler(self, "seguir") and m and m.pendencias.is_empty() and m.fim == "": define_veloc(_veloc_antes)
	_veloc_antes = 0


## Desfaz a última semana, com a cópia guardada antes de ela correr.
func desfaz_semana() -> void:
	var v := Opcoes.copias(m).filter(func(x): return x.vaga == m.lata_de("semana") and x.semana < m.semana)
	if v.is_empty(): avisar("Não há cópia da semana anterior para voltar.")
	else: Opcoes.voltar(self, m.lata_de("semana"))


## A pausa em tela cheia, com clima de intervalo de cinema.
func menu_pausa() -> void:
	hud.recolhe()
	Intervalo.abrir(self)


func _guardar(chave: String, sair: bool) -> void:
	if chave == "auto": chave = m.casa()      # a lata da campanha tem vaga própria
	if m.salvar(chave) != OK:
		avisar("Falha ao salvar. Confira o espaço livre.")
		return
	if sair:
		var lata: String = Campanha.de(m).get("cap", "") if Campanha.e_lata(m) else ""
		mostrar_menu()
		if lata != "": SalaCampanha.abrir(self, lata)
		return
	_fecha_camada()
	avisar("Partida salva.")


func _camada() -> void:
	if m == null: return
	if camada.has_meta("fecha"):
		return
	Ui.limpar(camada)
	_lembra({})
	camada.visible = m.fim != "" or not m.pendencias.is_empty()
	if not camada.visible:
		_retoma()
		return
	if m.fim != "":
		if Campanha.perdeu(m): Missao.emperrou(self)
		else: Decisao.fim(self)
		return
	var p: Dictionary = m.pendencias[0]
	if p.tipo in ["estreia", "festa"] and not _abre_noite(p):
		m.decidir(0)
		avisar("%s: o resultado está no jornal." % p.titulo)
		atualizar.call_deferred()
		return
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
	if is_same(p, _adiada):
		camada.visible = false
		_lembra(p)
		return
	Decisao.abrir(self, p)


## Guarda a decisão por um instante. O tempo continua parado; as telas ficam livres para olhar.
func espiar() -> void:
	if m == null or m.pendencias.is_empty(): return
	_adiada = m.pendencias[0]
	atualizar()


func decidir_agora() -> void:
	_adiada = {}
	_camada()


func _lembra(p: Dictionary) -> void:
	if is_instance_valid(_lembrete): _lembrete.queue_free()
	_lembrete = null
	if p.is_empty(): return
	var foto := Gravura.nova(Decisao.arte(p), 46.0, 4.0)
	foto.custom_minimum_size.x = 78
	var txt := Ui.coluna([Ui.fixa(Ui.rot("O tempo está parado. Esperando sua decisão:", 13), Color("5a4214")), Ui.fixa(Ui.rot(p.titulo, 17, Ui.ESCURO, true), Ui.ESCURO)], 0)
	txt.size_flags_vertical = SIZE_SHRINK_CENTER
	var b := Ui.bot("Decidir" if Ui.cel else "Decidir agora", decidir_agora)
	b.size_flags_vertical = SIZE_SHRINK_CENTER
	var c := PanelContainer.new()
	var s := Ui.caixa(Ui.AMARELO, 5, 8)
	s.content_margin_right = 12
	s.shadow_color = Color(0, 0, 0, 0.5)
	s.shadow_size = 12
	c.add_theme_stylebox_override("panel", s)
	c.add_child(Ui.linha([foto, txt, Ui.espaco(8), b], 12))
	add_child(c)
	move_child(c, camada.get_index())
	c.set_anchors_and_offsets_preset(PRESET_CENTER_TOP, PRESET_MODE_MINSIZE)
	c.grow_horizontal = GROW_DIRECTION_BOTH
	c.offset_top = HudCel.alto() + 8 if Ui.cel else 74
	if Ui.cel:
		foto.visible = false
		c.offset_left = 10; c.offset_right = -10; c.anchor_left = 0.0; c.anchor_right = 1.0
		Ui.cresce(txt)
		Cel.cabe(c, size.x - 20.0)
	_lembrete = c
