class_name OficinaMarca
extends Control
## O ateliê do logotipo. A abertura do estúdio passa na tela enquanto a pessoa escolhe símbolo, moldura, letra, arranjo,
## material, cores, efeito, abertura e som. Toda opção aparece desenhada com o logotipo dela, nunca só pelo nome.
## As quatro peças (tela, esquerda, direita e mesa) podem ser espalhadas pela sala de cinema ou arrumadas sozinhas numa tela.

signal mudou

const ABAS := [["ideias", "Ideias"], ["simbolo", "Símbolo"], ["moldura", "Moldura"], ["letra", "Letra"], ["arranjo", "Arranjo"], ["material", "Material"], ["cores", "Cores"], ["efeito", "Efeito"], ["abertura", "Abertura"], ["som", "Som"]]
const DICAS := {"ideias": "Modelos prontos e propostas do acaso para o nome do estúdio. Clique numa e ajuste nas outras abas.", "simbolo": "O desenho que o público reconhece antes de ler o nome.", "moldura": "O que segura o símbolo.", "letra": "A voz do nome.",
	"arranjo": "Como símbolo, nome e lema se organizam.", "material": "Do que o logotipo é feito quando a luz bate.", "cores": "Fundo, cor principal e cor de apoio.", "efeito": "O que fica atrás do logotipo.", "abertura": "A cena que passa antes de todo filme da casa.", "som": "A assinatura que o público vai assobiar."}
const NA_FRASE := {"simbolo": "símbolo", "moldura": "moldura", "letra": "letra", "arranjo": "arranjo", "material": "material", "cores": "cores", "efeito": "efeito", "abertura": "abertura", "som": "som"}
const JUNTO := {"abertura": ["abertura", "fundo", "entrada", "enfeites"]}   ## o que o cadeado de cada aba segura
var d := {}                ## a ficha de quem cria o estúdio, ou uma cópia da marca do estúdio
var nome := Callable()     ## devolve o nome atual
var pais := "US"
var est := {}
var com_nome := false      ## o campo do nome aparece no ateliê
var ao_batizar := Callable()
var tela: Abertura
var esquerda: PanelContainer
var direita: PanelContainer
var mesa: PanelContainer
var _miolo: MarginContainer
var _dica: Label
var _prova: VBoxContainer
var _ab_nome: Label
var _ab_txt: Label
var _antes := []
var _depois := []
var _volta: Button
var _refaz: Button
var _parado := 4.75


static func nova(dados: Dictionary, nome_: Callable, estado := {}) -> OficinaMarca:
	var o := OficinaMarca.new()
	o.d = Marca.vestir(dados)
	o.nome = nome_
	o.est = estado
	o.mouse_filter = MOUSE_FILTER_IGNORE
	o._cria()
	return o


## O logotipo como está agora, pronto para mostrar ou guardar.
func marca() -> Dictionary:
	var m := {"nome": nome.call(), "pais": pais, "desde": d.get("desde", 0)}
	for k in Marca.CHAVES: m[k] = d[k].duplicate() if d[k] is Array else d[k]
	return m


func _cria() -> void:
	tela = Abertura.nova(marca(), true)
	tela.fim_preto = false
	tela.mouse_filter = MOUSE_FILTER_STOP
	tela.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	tela.tooltip_text = "Clique para repetir a abertura"
	tela.gui_input.connect(func(e): if Ui.tocou(e): tela.repetir())
	if not Ui.cel:
		esquerda = Ui.painel(_letreiro(), 16)
		direita = Ui.painel(_cabine(), 16)
	mesa = Ui.painel(Control.new(), 12 if Ui.cel else 14)
	if Ui.cel: _fichas = MarginContainer.new()
	_monta()


var _fichas: MarginContainer
## No celular: a tela, os comandos e as abas ficam parados em cima, e só as opções rolam.
func fixos_cel() -> Array:
	var quadro := AspectRatioContainer.new()
	quadro.ratio = 16.0 / 9.0
	quadro.custom_minimum_size.y = 204
	quadro.add_child(tela)
	_volta = Ui.bot_ic("desfaz", desfaz, "Desfazer", 18)
	_refaz = Ui.bot_ic("refaz", refaz, "Refazer", 18)
	_botoes()
	_fichas.set_meta("largo", true)
	return [Ui.como_esta(quadro), Ui.como_esta(Ui.linha([_volta, _refaz, Ui.cresce(Ui.bot_ic("play", _repete, "Passa do começo, com som", 17, "Passar")), Ui.cresce(Ui.bot_ic("dado", sorteia, "O que estiver preso fica como está", 17, "Sortear"))], 8)), _fichas]


func _aba_letreiro() -> void:
	_miolo.add_child(_letreiro())


const NA_SALA := Rect2(446, 98, 1028, 578)      ## a tela pintada na sala de cinema


## No meio da carreira: a mesma sala, com um rascunho da marca. Só "Usar esta marca" muda a casa.
static func abrir(j, usar: Callable) -> SalaPintada:
	var m: Mundo = j.m
	var x: Dictionary = Marca.completa(m.estudio.get("marca", {"nome": m.estudio.nome}))
	var sala := SalaPintada.abrir(j, "projecao")
	var o := OficinaMarca.nova(x, func(): return m.estudio.nome, {"ano": int(x.desde) if int(x.desde) else m.ano0})
	o.pais = m.estudio.get("pais", "US")
	if Ui.cel:
		var f := o.fixos_cel()
		for i in 2: f[i] = Ui.margem(f[i], Cel.MARGEM, 0, Cel.MARGEM, 0)
		sala.em_pe("A marca da casa", "Abre os próximos filmes. Os já lançados guardam a da época.", o.mesa, [Ui.bot("Usar esta marca", func():
			Sons.toque("entra")
			j._fecha_camada()
			usar.call(o.marca()), true)], Ui.coluna(f, 8))
		o.visible = false
		sala.pagina.add_child(o)
		return sala
	sala.pagina.add_child(o)
	sala.poe(o.tela, NA_SALA)
	sala.painel(o.esquerda, 20, 20, 344, 562)
	sala.painel(o.direita, -344, 20, -20, 562)
	sala.painel(o.mesa, 20, -322, -20, -72)
	sala.pe([Ui.bot("Deixar como está", j._fecha_camada), Ui.rot("A marca nova abre os próximos filmes. Os já lançados guardam a que tinham na época.", 14, Ui.CINZA), Ui.espaco(), Ui.bot("Usar esta marca", func():
		Sons.toque("entra")
		j._fecha_camada()
		usar.call(o.marca()), true)])
	return sala


# ---------------------------------------------------------------- esquerda: nome, lema e provas

func _letreiro() -> Control:
	var v := Ui.coluna([Ui.sobretitulo("O letreiro", Ui.destaque, 12)], 10)
	if com_nome: v.add_child(Control.new())
	v.add_child(EditorFundador.item("Lema", EditorFundador.campo(d, "lema", 56, _tocou, "Sem lema")))
	var desde := CheckButton.new()
	desde.text = "Ano de fundação no carimbo"
	desde.button_pressed = int(d.get("desde", 0)) > 0
	desde.toggled.connect(func(v_): d.desde = est.get("ano", 0) if v_ else 0; _tocou())
	v.add_child(desde)
	v.add_child(Ui.separador())
	v.add_child(Ui.rot("Como fica por aí", 14, Ui.CINZA, true))
	_prova = Ui.coluna([], 8)
	v.add_child(Ui.enche(_prova))
	if Ui.cel:
		_provas()
		return v
	_volta = Ui.bot_ic("desfaz", desfaz, "Desfazer a última escolha (Ctrl Z)", 17)
	_refaz = Ui.bot_ic("refaz", refaz, "Refazer (Ctrl Y)", 17)
	_botoes()
	v.add_child(Ui.linha([_volta, _refaz, Ui.cresce(Ui.bot_ic("dado", sorteia, "Outro logotipo inteiro. O que estiver com o cadeado fechado fica como está.", 16, "Sortear"))], 8))
	_provas()
	return v


## O logotipo nas situações em que ele costuma falhar: miúdo, sobre papel e numa cor só.
func _provas() -> void:
	if not is_instance_valid(_prova): return
	Ui.limpar(_prova)
	var m := marca()
	var l1 := Ui.linha([Emblema.ficha(m, 62), Emblema.ficha(m, 40), Emblema.ficha(m, 26)], 9)
	_prova.add_child(l1)
	var papel := m.duplicate(true)
	papel.material = "papel"; papel.efeito = ""
	var forte: String = m.cores[0] if Ui.luz(Color(m.cores[0])) < Ui.luz(Color(m.cores[1])) else m.cores[1]
	papel.cores = ["f3e8d2", forte, Color(m.cores[2]).darkened(0.25).to_html(false)]
	var preto := m.duplicate(true)
	preto.material = "chapado"; preto.efeito = ""; preto.cores = ["000000", "ffffff", "ffffff"]
	for x in [papel, preto]:
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", Ui.caixa(Color(x.cores[0]), 4, 8, Ui.LINHA))
		p.custom_minimum_size.y = 74
		p.add_child(Emblema.novo(x))
		_prova.add_child(Ui.enche(p))
	var c := Ui.contraste(Color(m.cores[0]), Color(m.cores[1]))
	if c < 3.0 and m.material in ["chapado", "papel", "giz", "gravura", "vidro", "neon"]: _prova.add_child(Ui.rot("O nome quase some no fundo. Escolha uma cor mais clara ou mais escura.", 14, Ui.RUIM, false, true))


# ---------------------------------------------------------------- direita: a cabine de projeção

func _cabine() -> Control:
	_ab_nome = Ui.tit("", 30)
	_ab_txt = Ui.rot("", 15, Ui.CINZA, false, true)
	var v := Ui.coluna([Ui.sobretitulo("A abertura de cada filme", Ui.destaque, 12), _ab_nome, _ab_txt], 6)
	v.add_child(Ui.espaco(2))
	var sons := Abertura.SONS.keys()
	v.add_child(EditorFundador.item("Assinatura sonora", EditorFundador.opcao(d, "som", sons, sons.map(func(k): return Abertura.SONS[k]), func(): _guarda_antes(); _repete())))
	v.add_child(Ui.linha([Ui.cresce(Ui.bot_ic("play", _repete, "Passa a abertura do começo, com som", 16, "Passar")), Ui.cresce(Ui.bot_ic("tv", _cheia, "Em tela cheia, como no cinema", 16, "Tela cheia"))], 8))
	v.add_child(Ui.separador())
	v.add_child(Ui.rot("Esta abertura passa antes de todo filme e trailer da casa. O símbolo também vai para o portão, a caixa-d'água, a barra do alto e as capas.", 14, Ui.CINZA, false, true))
	v.add_child(Ui.enche(Ui.espaco()))
	_legenda()
	return v


func _legenda() -> void:
	if not is_instance_valid(_ab_nome): return
	var a: Array = Abertura.LISTA.get(d.abertura, Abertura.LISTA.nascer)
	_ab_nome.text = a[0]
	_ab_txt.text = a[1]


func _repete() -> void:
	tela.veste(marca())
	tela.repetir()


func _cheia() -> void:
	var raiz: Node = get_tree().root.get_child(-1)
	raiz.add_child(Sessao.nova(marca()))


# ---------------------------------------------------------------- mesa: as opções desenhadas

func _monta() -> void:
	var aba: String = est.get("aba_marca", "ideias")
	Ui.limpar(mesa)
	_miolo = MarginContainer.new()
	if Ui.cel:
		_monta_cel(aba)
		return
	_dica = Ui.corta(Ui.rot(DICAS[aba], 14, Ui.CINZA))
	_dica.size_flags_vertical = SIZE_SHRINK_CENTER
	var topo := Ui.linha([Ui.guias(ABAS, aba, func(v): est.aba_marca = v; Sons.toque("passa"); _monta()), Ui.cresce(_dica)], 16)
	for b in topo.get_child(0).get_children(): b.add_theme_font_size_override("font_size", 15)
	if aba == "ideias": topo.add_child(Ui.bot_ic("dado", func(): _novas_ideias(); est.das_ideias = "acaso"; _monta(), "Propostas novas para o mesmo nome", 16, "Outras propostas"))
	else:
		var presos: Dictionary = est.get_or_add("presos", {})
		var b := Ui.bot_ic("cadeado", func(): presos[aba] = not presos.get(aba, false); _monta(), "Com o cadeado fechado, o sorteio não mexe em %s" % NA_FRASE[aba], 15, "Preso" if presos.get(aba, false) else "Prender")
		Ui.marca(b, presos.get(aba, false))
		topo.add_child(b)
	mesa.add_child(Ui.coluna([topo, Ui.enche(_miolo)], 8))
	call("_aba_" + aba)


func _monta_cel(aba: String) -> void:
	Ui.limpar(_fichas)
	_fichas.add_child(Ui.guias(ABAS + [["letreiro", "Lema e provas"]], aba, func(v):
		est.aba_marca = v
		Sons.toque("passa")
		_monta()
		Cel.ao_topo(mesa)))
	var topo := Ui.linha([Ui.cresce(Ui.rot(DICAS.get(aba, "O lema, o ano de fundação e como a marca fica fora da tela."), 14, Ui.CINZA, false, true))], 10)
	if aba == "ideias": topo.add_child(Ui.bot_ic("dado", func(): _novas_ideias(); est.das_ideias = "acaso"; _monta(), "Propostas novas para o mesmo nome", 17))
	elif aba != "letreiro":
		var presos: Dictionary = est.get_or_add("presos", {})
		var b := Ui.bot_ic("cadeado", func(): presos[aba] = not presos.get(aba, false); _monta(), "Preso, o sorteio não mexe em %s" % NA_FRASE[aba], 17)
		Ui.marca(b, presos.get(aba, false))
		topo.add_child(b)
	mesa.add_child(Ui.coluna([Ui.como_esta(topo), _miolo], 10))
	call("_aba_" + aba)


func _peca(m: Dictionary, txt: String, sim: bool, acao: Callable, tam: Vector2, so := "") -> Control:
	if Ui.cel: tam *= (160.0 if tam.x > 140.0 else (104.0 if tam.x > 104.0 else tam.x)) / tam.x   # duas ou três por fileira
	var c := Marca.completa(m)
	var caixa := PanelContainer.new()
	caixa.add_theme_stylebox_override("panel", Ui.caixa(Color(c.cores[0]), 4, 7))
	caixa.custom_minimum_size = Vector2(tam.x, tam.y)
	caixa.add_child(Emblema.novo(c, false, so))
	var v := Ui.coluna([caixa], 3)
	if txt != "":
		var l := Ui.ao_lado(Ui.corta(Ui.rot(txt, 12, Ui.TINTA if sim else Ui.CINZA, sim)), HORIZONTAL_ALIGNMENT_CENTER)
		l.custom_minimum_size.x = tam.x
		v.add_child(l)
	var p := Ui.clicavel(v, acao, sim, 5)
	p.tooltip_text = txt
	return p


func _fila(itens: Array, sep := 6) -> void:
	var f := Ui.fluxo(itens, sep)
	if Ui.cel:
		f.alignment = FlowContainer.ALIGNMENT_CENTER
		_miolo.add_child(f)
		return
	var r := Ui.rola(f)
	r.set_meta("nome", "mesa")
	_miolo.add_child(r)
	r.set_deferred("scroll_vertical", int(est.get("rolou_" + str(est.get("aba_marca", "")), 0)))
	r.get_v_scroll_bar().value_changed.connect(func(v): est["rolou_" + str(est.get("aba_marca", ""))] = v)


func _escolhe(k: String, v: Variant) -> void:
	_guarda_antes()
	d[k] = v
	Sons.toque("escolhe")
	_tocou(k == "abertura")
	_monta()


func _aba_ideias() -> void:
	if not est.has("ideias"): _novas_ideias()
	var de: String = est.get("das_ideias", "prontas")
	var v := []
	var lista: Array = Logotipo.MODELOS.map(func(x): return [x[0], Logotipo.modelo(x[0])]) if de == "prontas" else est.ideias.map(func(x): return [Abertura.LISTA[x.abertura][0], x])
	for x in lista:
		var m: Dictionary = x[1].duplicate(true)
		m.nome = nome.call(); m.lema = d.lema
		var veste: Dictionary = x[1].duplicate(true)
		for k in ["nome", "lema", "desde", "cena", "pais"]: veste.erase(k)
		v.append(_peca(m, x[0], false, func():
			_guarda_antes()
			Marca.vestir(d, veste)
			Sons.toque("escolhe")
			_tocou(true), Vector2(172, 118)))
	_com_filtro(Ui.escolha([["prontas", "Modelos prontos"], ["acaso", "Propostas do acaso"]], de, func(f): est.das_ideias = f; _monta(), 14), v, 8)


## Uma linha de escolhas em cima e a galeria embaixo, com rolagem só na galeria.
func _com_filtro(filtro: Control, v: Array, sep := 6) -> void:
	var c := Ui.coluna([filtro], 6)
	var guarda := _miolo
	_miolo = MarginContainer.new()
	_fila(v, sep)
	c.add_child(Ui.enche(_miolo))
	guarda.add_child(c)
	_miolo = guarda


func _novas_ideias() -> void:
	var r := RandomNumberGenerator.new()
	r.randomize()
	est.ideias = []
	for i in 12:
		var m := Marca.sortear(r, nome.call(), d.lema)
		m.erase("nome"); m.erase("lema"); m.erase("desde")
		est.ideias.append(m)


func _aba_simbolo() -> void:
	var fam: String = est.get("familia", "Todos")
	var v := []
	var m := marca()
	m.arranjo = "emblema"
	for k in Marca.SIMBOLOS:
		if fam != "Todos" and Marca.SIMBOLOS[k][1] != fam: continue
		var x := m.duplicate(true)
		x.simbolo = k
		if k == "": x.arranjo = "so_letras"
		v.append(_peca(x, Marca.SIMBOLOS[k][0], d.simbolo == k, _escolhe.bind("simbolo", k), Vector2(82, 74), "simbolo" if k != "" else "nome"))
	_com_filtro(Ui.escolha(([["Todos", "Todos"]] + Marca.FAMILIAS.map(func(f): return [f, f])), fam, func(f): est.familia = f; _monta(), 14), v)


func _aba_moldura() -> void:
	var v := []
	for k in Marca.MOLDURAS:
		var x := marca()
		x.moldura = k; x.arranjo = "emblema"
		v.append(_peca(x, Marca.MOLDURAS[k], d.moldura == k, _escolhe.bind("moldura", k), Vector2(88, 80), "simbolo"))
	_fila(v)


func _aba_letra() -> void:
	var v := []
	for k in Marca.LETRAS:
		var x := marca()
		x.letra = k; x.arranjo = "so_letras"; x.lema = ""
		v.append(_peca(x, Marca.LETRAS[k][0], d.letra == k, _escolhe.bind("letra", k), Vector2(168, 50), "nome"))
	_fila(v)


func _aba_arranjo() -> void:
	var v := []
	for k in Marca.ARRANJOS:
		var x := marca()
		x.arranjo = k
		v.append(_peca(x, Marca.ARRANJOS[k], d.arranjo == k, _escolhe.bind("arranjo", k), Vector2(192, 128)))
	_fila(v)


func _aba_material() -> void:
	var v := []
	for k in Lustro.MATERIAIS:
		var x := marca()
		x.material = k
		v.append(_peca(x, Lustro.MATERIAIS[k][0], d.material == k, _escolhe.bind("material", k), Vector2(136, 62)))
	_fila(v)


func _aba_efeito() -> void:
	var v := []
	for k in Lustro.EFEITOS:
		var x := marca()
		x.efeito = k
		v.append(_peca(x, Lustro.EFEITOS[k], d.efeito == k, _escolhe.bind("efeito", k), Vector2(236, 138)))
	_fila(v)


func _aba_cores() -> void:
	var v := []
	for p in Marca.PALETAS:
		var x := marca()
		x.cores = p.slice(0, 3)
		var sim: bool = d.cores == p.slice(0, 3)
		v.append(_peca(x, p[3], sim, _escolhe.bind("cores", p.slice(0, 3)), Vector2(120, 54)))
	var livres := Ui.coluna([Ui.rot("Do seu jeito", 14, Ui.CINZA, true)], 7)
	for i in 3:
		var c := ColorPickerButton.new()
		c.color = Color(d.cores[i])
		c.edit_alpha = false
		c.custom_minimum_size = Vector2(66, 30)
		c.color_changed.connect(func(n): d.cores[i] = n.to_html(false); _tocou())
		c.popup_closed.connect(_monta)
		livres.add_child(Ui.linha([c, Ui.rot(["Fundo", "Principal", "Apoio"][i], 14)], 9))
	livres.add_child(Ui.bot_ic("repetir", func(): _guarda_antes(); d.cores = [d.cores[1], d.cores[0], d.cores[2]]; _tocou(); _monta(), "O fundo vira a cor principal", 14, "Inverter"))
	var guarda := _miolo
	_miolo = MarginContainer.new()
	_fila(v)
	guarda.add_child(Ui.coluna([_miolo, livres], 14) if Ui.cel else Ui.linha([Ui.enche(_miolo), livres], 16))
	_miolo = guarda


func _aba_abertura() -> void:
	var parte: String = est.get("da_abertura", "cenas")
	var livre: bool = d.abertura == "livre"
	if not livre: parte = "cenas"
	var v := []
	var lista: Dictionary = {"cenas": Abertura.LISTA, "fundo": Logotipo.FUNDOS, "entrada": Logotipo.ENTRADAS, "efeitos": Logotipo.EFEITOS}[parte]
	for k in lista:
		var x := marca()
		var sim: bool
		var acao: Callable
		var quando := 4.6
		if parte == "cenas":
			x.abertura = k
			sim = d.abertura == k
			acao = func():
				if k == "livre": est.da_abertura = "fundo"
				_escolhe("abertura", k)
		elif parte == "efeitos":
			x.enfeites = [k]
			quando = {"flare": 2.4, "anel": 2.3, "relampago": 0.6, "confete": 3.6, "faiscas": 2.2, "brilho": 4.2}.get(k, 4.6)
			sim = k in d.enfeites
			acao = _liga_efeito.bind(k)
		else:
			x[parte] = k
			if parte == "entrada": quando = 1.62
			sim = d[parte] == k
			acao = func(): _escolhe(parte, k); _tocou(true)
		var a := Abertura.nova(x, false)
		a.tocando = false
		a.t = quando
		a.custom_minimum_size = Vector2(160, 90) if Ui.cel else Vector2(170, 95)
		var l := Ui.ao_lado(Ui.corta(Ui.rot(lista[k][0] if lista[k] is Array else lista[k], 12, Ui.TINTA if sim else Ui.CINZA, sim)), HORIZONTAL_ALIGNMENT_CENTER)
		var p := Ui.clicavel(Ui.coluna([a, l], 3), acao, sim, 5)
		p.tooltip_text = lista[k][1] if lista[k] is Array else lista[k]
		v.append(p)
	if livre: _com_filtro(Ui.escolha([["cenas", "Cenas prontas"], ["fundo", "Fundo"], ["entrada", "Entrada"], ["efeitos", "Efeitos · até quatro"]], parte, func(f): est.da_abertura = f; _monta(), 14), v)
	else: _fila(v)


func _liga_efeito(k: String) -> void:
	_guarda_antes()
	var x: Array = d.enfeites.duplicate()
	if k in x: x.erase(k)
	else:
		if x.size() >= 4: x.pop_front()
		x.append(k)
	d.enfeites = x
	Sons.toque("escolhe")
	_tocou(true)
	_monta()


func _aba_som() -> void:
	var v := []
	for k in Abertura.SONS:
		var sim: bool = d.som == k
		var l := Ui.linha([Icone.no("play", 18, Ui.AMARELO if sim else Ui.CINZA), Ui.rot(Abertura.SONS[k], 17, Ui.TINTA, sim)], 10)
		var p := Ui.clicavel(l, func():
			_guarda_antes()
			d.som = k
			mudou.emit()
			_repete()
			_monta(), sim, 13, Ui.PAINEL2)
		p.custom_minimum_size = Vector2(228, 52)
		v.append(p)
	_fila(v, 10)


# ---------------------------------------------------------------- mudanças

func _foto() -> Dictionary:
	var c := {}
	for k in Marca.CHAVES: c[k] = d[k].duplicate() if d[k] is Array else d[k]
	return c


func _guarda_antes() -> void:
	_antes.append(_foto())
	_depois.clear()
	if _antes.size() > 60: _antes.pop_front()
	_botoes()


func _botoes() -> void:
	if is_instance_valid(_volta): _volta.disabled = _antes.is_empty()
	if is_instance_valid(_refaz): _refaz.disabled = _depois.is_empty()


func desfaz() -> void: _anda(_antes, _depois)


func refaz() -> void: _anda(_depois, _antes)


func _anda(de: Array, para: Array) -> void:
	if de.is_empty(): return
	para.append(_foto())
	d.merge(de.pop_back(), true)
	_botoes()
	_tocou()
	_monta()


func sorteia() -> void:
	_guarda_antes()
	var r := RandomNumberGenerator.new()
	r.randomize()
	var novo := Marca.sortear(r, nome.call(), d.lema)
	var presos: Dictionary = est.get("presos", {})
	for aba in presos:
		if presos[aba]: for k in JUNTO.get(aba, [aba]): novo[k] = d[k].duplicate() if d[k] is Array else d[k]
	Marca.vestir(d, novo)
	Sons.toque("escolhe")
	_tocou(true)
	_monta()


## Ctrl Z e Ctrl Y. Devolve se a tecla era para isso.
func tecla(e: InputEvent) -> bool:
	if not (e is InputEventKey and e.pressed and e.is_command_or_control_pressed()): return false
	var foco := get_viewport().gui_get_focus_owner()
	if foco is LineEdit or foco is TextEdit: return false
	if e.keycode == KEY_Y or e.keycode == KEY_Z and e.shift_pressed: refaz()
	elif e.keycode == KEY_Z: desfaz()
	else: return false
	return true


func _unhandled_key_input(e: InputEvent) -> void:
	var v := get_viewport()    # Esc pode tirar o ateliê da árvore
	if is_visible_in_tree() and tecla(e): v.set_input_as_handled()


## Mostra a mudança na tela. Trocar de abertura passa do começo; o resto aparece pronto, com o logotipo aceso.
func _tocou(do_comeco := false) -> void:
	tela.veste(marca())
	if do_comeco: tela.repetir()
	else:
		tela.tocando = false
		for v in tela._vozes: v.stop()
		tela.quadro(_parado)
	_provas()
	_legenda()
	mudou.emit()
