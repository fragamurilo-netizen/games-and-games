extends Control
## Menu inicial: o lote à noite ao fundo, o nome do jogo no letreiro e a ficha da partida nova.

var jogo
var fundo: Lote
var hora := 19.4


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
	g.colors = PackedColorArray([Color(0.03, 0.04, 0.07, 0.86), Color(0.03, 0.04, 0.07, 0.35), Color(0.03, 0.04, 0.07, 0.9)])
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	veu.texture = gt
	veu.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(veu)
	var nome := LineEdit.new()
	nome.placeholder_text = "Nome do estúdio"
	nome.text = "Estúdio Alvorada"
	nome.max_length = 28
	var escolha := {"v": "medio"}
	var lista := Ui.coluna([], 6)
	var desenhar := func(eu: Callable):
		Ui.limpar(lista)
		for i in Banco.mercado.inicios:
			var d: Dictionary = Banco.mercado.inicios[i]
			lista.add_child(Ui.clicavel(Ui.coluna([Ui.rot(d.nome, 17, Ui.TINTA, true), Ui.rot(d.desc, 15, Ui.CINZA, false, true)], 2),
				func(): escolha.v = i; eu.call(eu), escolha.v == i, 10, Ui.PAINEL2))
	desenhar.call(desenhar)
	var onde := {"ano": 2027, "pais": "BR", "bastidor": 2}
	var dado := Ui.bot_ic("dado", func(): nome.text = Nomes.estudio(Caderno._sorte(), onde.pais), "Sortear o nome")
	var isos: Array = Banco.paises.keys().filter(func(i): return not Banco.paises[i].get("extinto", false))
	isos.sort_custom(func(a, b): return Banco.simples(Banco.pais(a)) < Banco.simples(Banco.pais(b)))
	var pais := Ui.opcoes(isos.map(func(i): return Banco.pais(i)), isos.find("BR"), func(n): onde.pais = isos[n])
	var ano_l := Ui.tit("2027", 30, Ui.AMARELO)
	var ano := Ui.desliza(2027, Mundo.ANO_MIN, Mundo.ANO_MAX, 1, func(v):
		onde.ano = int(v)
		ano_l.text = str(int(v)))
	Ui.cresce(ano)
	var bast := Ui.opcoes(Bastidores.NIVEIS.map(func(x): return x[0]), 2, func(n): onde.bastidor = n)
	var quando := Ui.grade(2, [Ui.rot("Começar em", 15, Ui.CINZA), Ui.linha([ano, ano_l], 12), Ui.rot("País", 15, Ui.CINZA), pais, Ui.rot("Bastidores", 15, Ui.CINZA), bast], 10)
	for i in 6: if i % 2: Ui.cresce(quando.get_child(i))
	bast.tooltip_text = "Romances, subornos e escândalos só acontecem com personagens inventados. Nada explícito."
	var forma := Ui.coluna([Ui.tit("Nova partida", 34), Ui.linha([Ui.cresce(nome), dado], 6), quando, lista,
		Ui.bot("Abrir o estúdio", func(): jogo.comecar(nome.text if nome.text.strip_edges() else "Estúdio Alvorada", escolha.v, onde.ano, onde.pais, 0, onde.bastidor), true)], 12)
	if Mundo.existe():
		forma.add_child(Ui.bot("Continuar partida salva", func():
			var x := Mundo.abrir()
			if x: jogo.iniciar(x)
			else: nome.placeholder_text = "Não foi possível abrir a partida salva"))
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Ui.caixa(Color(Ui.PAINEL, 0.96), 6, 0, Color("48536a")))
	p.add_child(Ui.coluna([Ui.faixa(Color("e9e9e4"), 14), Ui.margem(forma, 26, 14, 26, 24)], 0))
	p.custom_minimum_size.x = 470
	var marca := Ui.coluna([Ui.tit("CLAQUETE", 210, Ui.AMARELO), Ui.rot("O cinema do mundo inteiro, de 1920 até o futuro.\nMonte seu estúdio e faça parte da história.", 20, Ui.TINTA)], 0)
	marca.alignment = BoxContainer.ALIGNMENT_CENTER
	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	centro.add_child(Ui.linha([marca, p], 90))
	add_child(centro)


func _process(dt: float) -> void:
	hora += dt * 0.03
	fundo.alvo_foco.x += sin(hora * 4.0) * dt * 6.0
