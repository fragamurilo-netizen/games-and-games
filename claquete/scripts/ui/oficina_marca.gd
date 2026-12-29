class_name OficinaMarca
extends Control
## O ateliê do logotipo. A abertura do estúdio passa na tela enquanto a pessoa escolhe símbolo, moldura, letra, arranjo,
## material, cores, efeito, abertura e som. Toda opção aparece desenhada com o logotipo dela, nunca só pelo nome.
## As quatro peças (tela, esquerda, direita e mesa) podem ser espalhadas pela sala de cinema ou arrumadas sozinhas numa tela.

signal mudou

const ABAS := [["ideias", "Ideias"], ["simbolo", "Símbolo"], ["moldura", "Moldura"], ["letra", "Letra"], ["arranjo", "Arranjo"], ["material", "Material"], ["cores", "Cores"], ["efeito", "Efeito"], ["abertura", "Abertura"], ["som", "Som"]]
const DICAS := {"ideias": "Oito propostas para o nome do estúdio. Clique numa delas e ajuste nas outras abas.", "simbolo": "O desenho que o público reconhece antes de ler o nome.", "moldura": "O que segura o símbolo.", "letra": "A voz do nome.",
	"arranjo": "Como símbolo, nome e lema se organizam.", "material": "Do que o logotipo é feito quando a luz bate.", "cores": "Fundo, cor principal e cor de apoio.", "efeito": "O que fica atrás do logotipo.", "abertura": "A cena que passa antes de todo filme da casa.", "som": "A assinatura que o público vai assobiar."}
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
var _volta: Button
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
	tela.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: tela.repetir())
	esquerda = Ui.painel(_letreiro(), 16)
	direita = Ui.painel(_cabine(), 16)
	_miolo = MarginContainer.new()
	_dica = Ui.corta(Ui.rot("", 14, Ui.CINZA))
	mesa = Ui.painel(Control.new(), 14)
	_monta()


## Sem sala de cinema em volta: tela no meio, apoio dos dois lados e a mesa embaixo.
func arruma_solta() -> OficinaMarca:
	var quadro := AspectRatioContainer.new()
	quadro.ratio = 16.0 / 9.0
	quadro.add_child(tela)
	Tela.lateral(esquerda, 300)
	Tela.lateral(direita, 300)
	mesa.custom_minimum_size.y = 258
	var c := Ui.coluna([Ui.enche(Ui.linha([esquerda, Ui.enche(quadro), direita], 14)), mesa], 12)
	c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(c)
	return self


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
	_volta = Ui.bot_ic("voltar", desfaz, "Desfaz a última escolha", 16, "Desfazer")
	_volta.disabled = true
	v.add_child(Ui.linha([Ui.cresce(_volta), Ui.cresce(Ui.bot_ic("dado", sorteia, "Outro logotipo inteiro", 16, "Sortear"))], 8))
	_provas()
	return v


## O logotipo nas situações em que ele costuma falhar: miúdo, sobre papel e numa cor só.
func _provas() -> void:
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
	if is_instance_valid(_miolo) and _miolo.get_parent(): _miolo.get_parent().remove_child(_miolo)
	_miolo = MarginContainer.new()
	_dica = Ui.corta(Ui.rot(DICAS[aba], 14, Ui.CINZA))
	_dica.size_flags_vertical = SIZE_SHRINK_CENTER
	var topo := Ui.linha([Ui.guias(ABAS, aba, func(v): est.aba_marca = v; Sons.toque("passa"); _monta()), Ui.cresce(_dica)], 16)
	for b in topo.get_child(0).get_children(): b.add_theme_font_size_override("font_size", 15)
	if aba == "ideias": topo.add_child(Ui.bot_ic("dado", func(): _novas_ideias(); _monta(), "Mais oito propostas para o mesmo nome", 16, "Outras oito"))
	mesa.add_child(Ui.coluna([topo, Ui.enche(_miolo)], 8))
	call("_aba_" + aba)


func _peca(m: Dictionary, txt: String, sim: bool, acao: Callable, tam: Vector2, so := "") -> Control:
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
	var v := []
	for x in est.ideias:
		var m: Dictionary = x.duplicate(true)
		m.nome = nome.call(); m.lema = d.lema
		v.append(_peca(m, Abertura.LISTA[m.abertura][0], false, func():
			_guarda_antes()
			Marca.vestir(d, x)
			Sons.toque("escolhe")
			_tocou(true), Vector2(172, 134)))
	_fila(v, 8)


func _novas_ideias() -> void:
	var r := RandomNumberGenerator.new()
	r.randomize()
	est.ideias = []
	for i in 8:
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
	var filtro := Ui.escolha(([["Todos", "Todos"]] + Marca.FAMILIAS.map(func(f): return [f, f])), fam, func(f): est.familia = f; _monta(), 14)
	var c := Ui.coluna([filtro], 6)
	var guarda := _miolo
	_miolo = MarginContainer.new()
	_fila(v)
	c.add_child(Ui.enche(_miolo))
	guarda.add_child(c)
	_miolo = guarda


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
	guarda.add_child(Ui.linha([Ui.enche(_miolo), livres], 16))
	_miolo = guarda


func _aba_abertura() -> void:
	var v := []
	for k in Abertura.LISTA:
		var x := marca()
		x.abertura = k
		var a := Abertura.nova(x, false)
		a.tocando = false
		a.t = 4.6
		a.custom_minimum_size = Vector2(170, 95)
		var sim: bool = d.abertura == k
		var l := Ui.ao_lado(Ui.corta(Ui.rot(Abertura.LISTA[k][0], 12, Ui.TINTA if sim else Ui.CINZA, sim)), HORIZONTAL_ALIGNMENT_CENTER)
		var p := Ui.clicavel(Ui.coluna([a, l], 3), _escolhe.bind("abertura", k), sim, 5)
		p.tooltip_text = Abertura.LISTA[k][1]
		v.append(p)
	_fila(v)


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

func _guarda_antes() -> void:
	var c := {}
	for k in Marca.CHAVES: c[k] = d[k].duplicate() if d[k] is Array else d[k]
	_antes.append(c)
	if _antes.size() > 40: _antes.pop_front()
	if is_instance_valid(_volta): _volta.disabled = false


func desfaz() -> void:
	if _antes.is_empty(): return
	d.merge(_antes.pop_back(), true)
	_volta.disabled = _antes.is_empty()
	_tocou()
	_monta()


func sorteia() -> void:
	_guarda_antes()
	var r := RandomNumberGenerator.new()
	r.randomize()
	Marca.vestir(d, Marca.sortear(r, nome.call(), d.lema))
	Sons.toque("escolhe")
	_tocou(true)
	_monta()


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
