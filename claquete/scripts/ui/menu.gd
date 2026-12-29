extends Control
## Menu inicial: o lote à noite ao fundo, o nome do jogo no letreiro e a ficha da partida nova.

var jogo
var fundo: Lote
var hora := 19.4
var opt := {}
var onde := {"ano": 2027, "cidade": "la", "iso": "US", "pinos": []}
var criacao := {"estudio": "Alvorada Pictures", "porte": "medio", "bastidor": 2, "semente": ""}
var editor := {}
var anterior := {}
var sorteado := false
var vaga_aberta := "auto"
var pagina: MarginContainer
var atual := 0
var local: Label
var aviso: Label
var cartela: Vinheta
var previa: VBoxContainer
var auxiliar := Mundo.new()
const AMENDOIM := Color("f0dabc")
const AGUA := EditorFundador.AGUA
const ETAPAS := ["Minha história", "A sede", "O estúdio", "Abrir as portas"]


func com(j) -> Control:
	jogo = j
	return self


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	Banco.carregar()
	fundo = Lote.new()
	fundo.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(fundo)
	fundo.monta(Mundo.vitrine())
	fundo.centra(CenaIso.tela(52, 74), 0.95, true)
	fundo.define_hora(21.0)
	var veu := TextureRect.new()
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.03, 0.04, 0.07, 0.89), Color(0.03, 0.04, 0.07, 0.52), Color(0.03, 0.04, 0.07, 0.9)])
	g.offsets = PackedFloat32Array([0.0, 0.53, 1.0])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	veu.texture = gt
	veu.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(veu)
	opt = Fundador.opcoes()
	pagina = MarginContainer.new()
	pagina.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(pagina)
	etapa(0)


func _process(dt: float) -> void:
	hora += dt * 0.03
	fundo.alvo_foco.x += sin(hora * 4.0) * dt * 6.0


func _unhandled_key_input(e: InputEvent) -> void:
	if not e.is_pressed() or e.is_echo(): return
	var foco := get_viewport().gui_get_focus_owner()
	if e.is_action_pressed("ui_cancel") and atual > 0:
		etapa(atual - 1)
	elif foco is LineEdit or foco is TextEdit or e.is_command_or_control_pressed() or e.alt_pressed:
		return
	elif atual == 0:
		match e.keycode:
			KEY_N: _criar()
			KEY_R: _exemplo()
			KEY_S: _sortear_tudo()
			KEY_C:
				if not Mundo.existe(): return
				_continuar()
			_: return
	elif e.keycode >= KEY_1 and e.keycode <= KEY_4: etapa(e.keycode - KEY_0)
	elif e.keycode == KEY_PAGEUP: etapa(atual - 1)
	elif e.keycode == KEY_PAGEDOWN and atual < 4: etapa(atual + 1)
	else: return
	if is_inside_tree(): get_viewport().set_input_as_handled()


func etapa(n: int) -> void:
	Ui.limpar(pagina)
	Ui.destaque = Color("478278")
	atual = n
	aviso = Ui.rot("", 15, Ui.RUIM, true, true)
	if n == 0:
		pagina.add_child(_inicio())
		return
	var cab := Ui.linha([_logo("logo_curto", 220), Ui.espaco()], 16)
	for i in ETAPAS.size():
		var b := Ui.bot("0%d    %s" % [i + 1, ETAPAS[i]], etapa.bind(i + 1))
		Ui.marca(b, i + 1 == n)
		cab.add_child(b)
	var centro: Control
	match n:
		1: centro = EditorFundador.novo(opt, onde.ano, editor)
		2: centro = EscolheSede.nova(onde, _local)
		3: centro = _estudio()
		_: centro = _revisar()
	local = Ui.rot("", 16, AGUA, true)
	_local()
	var proximo := Ui.bot("Avançar   ›" if n < 4 else "Abrir o estúdio", etapa.bind(n + 1) if n < 4 else _abrir, true)
	var dado: Control = Ui.espaco()
	match n:
		1: dado = Ui.bot_ic("dado", func():
			var novo := Sorteio.fundador(Sorteio.novo_dado(), onde.iso, onde.ano, onde.cidade)
			for k in ["lema", "editorial", "simbolo", "cores", "vinheta", "capital", "selo", "logo"]: novo[k] = opt.get(k, "")
			opt = novo
			etapa(1), "Outra pessoa, com outro rosto e outro passado", 18, "Sortear a pessoa")
		2: dado = Ui.bot_ic("dado", func():
			var s := Sorteio.estudio(Sorteio.novo_dado())
			onde = s.onde
			etapa(2), "Outra cidade e outra época", 18, "Sortear cidade e ano")
		3: dado = Ui.bot_ic("dado", func():
			var rng := Sorteio.novo_dado()
			Sorteio.marca(rng, opt)
			criacao.estudio = Nomes.estudio(rng, onde.iso).left(36)
			etapa(3), "Nome, lema, linha editorial, símbolo e cores", 18, "Sortear a marca")
		4: if sorteado: dado = Ui.bot_ic("dado", _sortear_tudo, "Outro estúdio, do zero", 18, "Sortear tudo de novo")
	dado.size_flags_horizontal = SIZE_SHRINK_BEGIN
	var rodape := Ui.linha([Ui.bot_ic("voltar", etapa.bind(n - 1), "Esc", 17, "Voltar"), dado, local, aviso, Ui.rot("1 a 4   ·   Etapas       Esc   ·   Voltar", 14, Ui.CINZA), proximo], 18)
	var caixa := Ui.painel(Ui.coluna([cab, Ui.separador(), Ui.enche(centro), Ui.separador(), rodape], 15), 24, Color(Ui.FUNDO, 0.965))
	pagina.add_child(Ui.margem(caixa, 63, 32, 63, 32))


func _local() -> void:
	opt.cidade = onde.cidade
	var corte: Array = Cabelo.ESTILOS.get(opt.ficha.cabelo, {}).get("e", [1920, 2100])
	if onde.ano < corte[0] or onde.ano > corte[1]: opt.ficha.cabelo = "coque"
	if opt.roupa not in EditorFundador.roupas_de(onde.ano): opt.roupa = "colete"
	local.text = "%s   /   %s   /   %d" % [Sedes.nome(onde.cidade), onde.iso, onde.ano]


func _logo(nome: String, larg: float) -> Control:
	var t := TextureRect.new()
	t.texture = load("res://assets/marca/%s.png" % nome)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(larg, larg * t.texture.get_height() / t.texture.get_width())
	t.size_flags_horizontal = SIZE_SHRINK_BEGIN
	t.size_flags_vertical = SIZE_SHRINK_CENTER
	return t


func _inicio() -> Control:
	if anterior:
		onde = anterior.onde
		opt = anterior.opt
		criacao = anterior.criacao
		editor = anterior.editor
		anterior = {}
	var marca: Control = Ui.no_escuro(func():
		return Ui.coluna([_logo("logo", 760), Ui.espaco(14), Ui.rot("O cinema do mundo inteiro, de 1920 até o futuro.", 21),
			Ui.rot("Funde um estúdio, produza e atue nos seus filmes.", 21), Ui.espaco(12), Ui.rot("VERSÃO  %s     /     F1   GUIA DA SEMANA      F11   TELA CHEIA" % ProjectSettings.get_setting("application/config/version"), 14, AGUA, true), Ui.espaco(40),
			Ui.rot("LOS ANGELES    /    2012", 16, AGUA, true),
			Ui.espaco(10), Ui.linha([Ui.bot("Jogar O Último Rolo", _exemplo, true), Ui.espaco()]),
			Ui.espaco(8), Ui.rot("Uma ideia no caderno e três finalistas para entrevistar.", 16, AMENDOIM),
			Ui.espaco(30), Ui.rot("N   ·   Nova carreira      S   ·   Sortear tudo      R   ·   O Último Rolo" + ("      C   ·   Continuar" if Mundo.existe() else ""), 15, AGUA)], 0))
	marca.alignment = BoxContainer.ALIGNMENT_CENTER
	var v := Ui.coluna([Ui.tit("Nova carreira", 44), Ui.rot("Quem vai assinar os seus filmes?", 17, AGUA, true),
		Ui.bot("Criar minha carreira", _criar, true), Ui.bot_ic("dado", _sortear_tudo, "Fundador, cidade, época, nome, cores e lema. Dá para sortear de novo antes de assinar.", 20, "Sortear um estúdio inteiro"), Ui.espaco(4), Ui.separador(), Ui.tit("Entrada rápida", 28, AMENDOIM),
		Ui.rot("Comece com um perfil pronto ou ajuste as escolhas antes de assinar.", 15, Ui.CINZA, false, true),
		_editor_nome(), _porte(), _selo(), _bastidores(), Ui.bot("Revisar e começar", etapa.bind(4))], 12)
	var pastas := []
	var nomes := []
	for chave in ["auto", "anterior", "manual1", "manual2", "manual3"]:
		if not Mundo.existe(chave): continue
		pastas.append(chave)
		nomes.append({"auto": "Automática", "anterior": "Carreira anterior"}.get(chave, "Arquivo " + chave.right(1)))
	if pastas:
		vaga_aberta = pastas[0]
		v.add_child(Ui.separador())
		var sel := Ui.opcoes(nomes, 0, func(k): vaga_aberta = pastas[k])
		v.add_child(Ui.linha([Ui.cresce(sel), Ui.bot_ic("play", _continuar, "Abrir esta partida", 18, "Continuar")]))
	v.add_child(aviso)
	var p := Ui.painel(Ui.margem(v, 25, 20, 25, 16), 0, Color(Ui.PAINEL, 0.97))
	p.custom_minimum_size.x = 478
	var centro := CenterContainer.new()
	centro.add_child(Ui.linha([marca, p], 118))
	var modo := Ui.bot_ic("sol" if Ui.claro else "lua", func():
		jogo.troca_modo()
		theme = Ui.tema()
		etapa(0), "Modo claro ou escuro", 20)
	var canto := Ui.linha([Ui.bot_ic("engrenagem", func(): jogo.opcoes(), "Tela, som, tempo, salvamento e teclas", 20, "Opções"), modo], 8)
	canto.size_flags_horizontal = SIZE_SHRINK_END
	canto.size_flags_vertical = SIZE_SHRINK_BEGIN
	var tudo := MarginContainer.new()
	tudo.add_child(centro)
	tudo.add_child(Ui.margem(canto, 24, 24, 24))
	tudo.get_child(1).mouse_filter = MOUSE_FILTER_IGNORE
	return tudo


## Uma partida nova inteira no dado. Cai na última etapa, onde dá para sortear de novo ou ajustar.
func _sortear_tudo() -> void:
	var s := Sorteio.estudio(Sorteio.novo_dado(), {"bastidor": criacao.bastidor})
	anterior = {}
	onde = s.onde
	opt = s.opt
	criacao = s.criacao
	editor = {"iniciado": true}
	sorteado = true
	etapa(4)


func _exemplo() -> void:
	anterior = {"onde": onde, "opt": opt, "editor": editor, "criacao": criacao}
	onde = {"ano": 2012, "cidade": "la", "iso": "US", "pinos": []}
	criacao = {"estudio": "Echo Park Films", "porte": "independente", "bastidor": 0, "semente": "713"}
	editor = {"iniciado": true}
	opt = Fundador.opcoes("US", 2012)
	opt.sala = false
	opt.ambicao = "Levar O Último Rolo aos cinemas"
	etapa(4)


func _criar() -> void:
	if not editor.has("iniciado"):
		criacao.porte = "sala"
		editor.iniciado = true
	etapa(1)


func _continuar() -> void:
	var x := Mundo.abrir(vaga_aberta)
	if not x:
		aviso.text = "Não foi possível abrir a partida salva."
		return
	if vaga_aberta != "auto" and not x.assumir_vaga():
		aviso.text = "Falha ao preservar a partida atual. Confira o espaço livre."
		return
	jogo.iniciar(x)


func _editor_nome() -> Control:
	var nome := EditorFundador.campo(criacao, "estudio", 36, _marca, "Nome do estúdio")
	var dado := Ui.bot_ic("dado", func():
		var gerador := Mundo.new()
		gerador.rng.randomize()
		criacao.estudio = Nomes.estudio(gerador.rng, onde.iso).left(36)
		nome.text = criacao.estudio
		_marca(), "Sortear nome")
	return Ui.linha([Ui.cresce(nome), dado], 6)


func _porte() -> Control:
	return EditorFundador.opcao(criacao, "porte", Fundador.ESPACOS.keys(), Fundador.ESPACOS.values(), _resumo)


## A cara da casa: pode nascer com a partida ou ser decidida depois, em Meu selo.
func _selo() -> Control:
	if not opt.has("selo"): opt.selo = ""
	var ids := [""] + Selo.MANIFESTOS.keys()
	return EditorFundador.opcao(opt, "selo", ids, ids.map(func(k): return "Selo · " + ("decidir depois" if k == "" else Selo.MANIFESTOS[k].nome)))


func _bastidores() -> Control:
	return EditorFundador.opcao(criacao, "bastidor", [0, 1, 2], Bastidores.NIVEIS.map(func(n): return "Bastidores · " + n[0]))


func _estudio() -> Control:
	var tipos := Fundador.CAPITAIS.keys()
	var porte := _porte()
	var capital := EditorFundador.opcao(opt, "capital", tipos, Fundador.CAPITAIS.values(), _resumo)
	cartela = Vinheta.nova(Fundador.marca(opt, criacao.estudio, onde.iso))
	cartela.custom_minimum_size.y = 235
	previa = Ui.coluna([], 9)
	var titulo := Ui.linha([Ui.tit("Abertura de cada filme", 28, AGUA), Ui.espaco(), Ui.bot_ic("play", func(): cartela.som = true; cartela.repetir(), "Ver a abertura com som", 18, "Ver com som")])
	var dir := Ui.coluna([titulo, Ui.enche(cartela), Ui.rola(previa)], 13)
	var v := Ui.coluna([Ui.tit("Que empresa vou construir?", 36, AMENDOIM), EditorFundador.item("Nome do estúdio", _editor_nome()),
		Ui.linha([EditorFundador.item("Espaço e estrutura", porte), EditorFundador.item("Origem do capital", capital)]),
		EditorFundador.item("Selo da casa · que filmes só ela faria", _selo()),
		EditorFundador.item("Linha editorial", EditorFundador.campo(opt, "editorial", 160)),
		EditorFundador.item("Lema nos créditos", EditorFundador.campo(opt, "lema", 56, _marca)),
		EditorFundador.item("Logotipo e abertura", Ui.linha([Ui.bot_ic("varinha", _logotipo, "Símbolo, letras, material, fundo, entrada, efeitos e som", 18, "Abrir o ateliê do logotipo"),
			Ui.bot_ic("dado", func(): opt.merge(Logotipo.sortear(Sorteio.novo_dado()), true); _marca(), "Outro logotipo, com outras cores", 18, "Sortear logotipo"), Ui.espaco()], 8)), Ui.separador(),
		EditorFundador.item("Clube Refletor · só personagens fictícios", _bastidores()),
		Ui.linha([EditorFundador.item("Agenda histórica", EditorFundador.opcao(opt, "historia_alternativa", [true,false], ["História alternativa", "Preservar marcos"])),
			EditorFundador.item("Semente da partida", EditorFundador.campo(criacao, "semente", 15, Callable(), "Automática"))]),
		Ui.rot("No modo alternativo, uma contratação pode mudar o elenco histórico. Em ambos os modos, a carreira continua depois de 2027.", 15, Ui.CINZA, false, true)], 12)
	_resumo()
	return Ui.linha([Ui.rola(v), Ui.enche(Ui.painel(dir, 16, Ui.PAINEL))], 21)


func _logotipo() -> void:
	AtelieMarca.abre(jogo, Fundador.marca(opt, criacao.estudio, onde.iso), func(d):
		opt.merge({"cores": d.cores, "logo": d.logo, "lema": d.lema}, true)
		etapa(3))


func _marca() -> void:
	if atual != 3 or not is_instance_valid(cartela): return
	cartela.marca = Fundador.marca(opt, criacao.estudio, onde.iso)
	cartela.repetir()


func _resumo() -> void:
	opt.sala = criacao.porte == "sala"
	if atual < 3 or not is_instance_valid(previa): return
	Ui.limpar(previa)
	var porte: String = "independente" if opt.sala else criacao.porte
	var plano := Fundador.plano(porte, onde.ano, onde.iso, opt)
	var c: String = "Uma sala alugada. Sem pessoal fixo, sem filmes e com uma vaga no orçamento." if opt.sala else Banco.mercado.inicios[porte].desc
	if porte == "independente" and not opt.sala: c = "Produtora independente com um palco próprio e estrutura para o primeiro longa."
	previa.add_child(Ui.rot(c, 15, Ui.CINZA, false, true))
	var prazo := floori(plano.total / plano.base)
	previa.add_child(Ui.linha([Ui.dado("Caixa da empresa", auxiliar.dinheiro(plano.total), AGUA),
		Ui.dado("Seu aporte", auxiliar.dinheiro(plano.aporte)), Ui.dado("Patrimônio restante", auxiliar.dinheiro(plano.saldo))], 25))
	previa.add_child(Ui.rot("%d%% das ações e dos votos  ·  %s de aluguel por semana" % [plano.votos, auxiliar.dinheiro(plano.aluguel)], 16, Ui.TINTA, true, true))
	if plano.credito:
		previa.add_child(Ui.rot("Crédito de %s em 104 amortizações semanais de %s, mais juros de 9%% ao ano sobre o saldo." % [auxiliar.dinheiro(plano.credito), auxiliar.dinheiro(plano.parcela)], 15, Ui.VINHO2, false, true))
	elif plano.socio:
		previa.add_child(Ui.rot("Sócio aporta %s. Veta orçamentos acima de 80%% do caixa livre após coprodução." % auxiliar.dinheiro(plano.socio), 15, Ui.VINHO2, false, true))
	else: previa.add_child(Ui.rot("Você assume o risco e decide os orçamentos sem veto.", 15, AGUA, false, true))
	if plano.folha > 0: previa.add_child(Ui.rot("Seis contratos por 104 semanas. Folha estimada em %s por semana, incluída na previsão." % auxiliar.dinheiro(plano.folha), 15, AGUA, false, true))
	previa.add_child(Ui.rot("Estimativa de %d semanas sem receitas, a %s por semana, antes de novas contratações e despesas variáveis." % [prazo, auxiliar.dinheiro(plano.base)], 15, Ui.CINZA, false, true))


func _revisar() -> Control:
	previa = Ui.coluna([], 13)
	var v := Ui.coluna([Ui.tit("O Último Rolo" if anterior else "Seu primeiro dia no estúdio", 42, AMENDOIM), Ui.rot(criacao.estudio, 24, AGUA, true, true),
		Ui.rot("Ao abrir o estúdio você recebe a ideia no caderno e três finalistas para a direção de produção. Entrevistar é gratuito. A contratação e o início das filmagens ficam a seu critério." if anterior else opt.editorial, 16, Ui.TINTA, false, true), Ui.separador(), previa, Ui.separador(),
		Ui.rot("%s  /  %s" % [Bastidores.NIVEIS[criacao.bastidor][0], "História alternativa" if opt.historia_alternativa else "Marcos históricos preservados"], 15, Ui.CINZA, false, true),
		Ui.rot("A carreira não tem data para acabar. Os cálculos usam dólares do ano da partida.", 15, Ui.CINZA, false, true),
		Ui.bot("Ajustar escolhas", etapa.bind(3))], 12)
	_resumo()
	var perfil := Ui.coluna([Ui.enche(EditorFundador.estudo(opt, opt.idade)), Ui.corta(Ui.tit(opt.artistico if opt.artistico.strip_edges() else opt.civil, 38, AMENDOIM)),
		Ui.rot("%s · %d anos · %s · %s" % [Banco.pais(opt.nacionalidade), opt.idade, opt.pronomes, opt.profissao], 16, Ui.TINTA, false, true),
		Ui.rot("Moro em %s. %s." % [Sedes.nome(opt.moradia), opt.ambicao], 16, AGUA, false, true), Ui.bot("Editar meu perfil", etapa.bind(1))], 10)
	return Ui.linha([Ui.enche(perfil), Ui.rola(v)], 36)


func _abrir() -> void:
	var semente := String(criacao.semente).strip_edges()
	if not opt.civil.strip_edges() or not criacao.estudio.strip_edges():
		aviso.text = "Informe o nome civil e o nome do estúdio."
		return
	if semente and (not semente.is_valid_int() or int(semente) <= 0):
		aviso.text = "Use uma semente inteira positiva ou deixe o campo em branco."
		return
	opt.sala = criacao.porte == "sala"
	var porte: String = "independente" if opt.sala else criacao.porte
	var partida := Mundo.novo(String(criacao.estudio).strip_edges(), porte, onde.ano, onde.iso, int(semente), criacao.bastidor, opt)
	var vaga := {}
	if anterior:
		Pauta.criar(partida, true)
		vaga = Diretoria.abrir_vaga(partida, "producao")
	if not partida.assumir_vaga():
		aviso.text = "Não foi possível guardar a carreira. Confira o espaço livre."
		return
	jogo.iniciar(partida)
	if anterior:
		jogo.estado("diretoria").merge({"aba": "selecao", "cargo": vaga.cargo, "fonte": vaga.fonte, "vaga": vaga.id, "candidato": 0}, true)
	jogo.ir("diretoria")
