class_name AlbumCarreira
extends VBoxContainer
## A carreira como álbum aberto na mesa. À esquerda, a foto assinada e quem você é; à direita, o que você quer, o que sabe fazer e
## os números; embaixo, a película com os momentos vividos, do primeiro capítulo ao mais novo.

const TINTA := Color("33241a")
const TINTA2 := Color("6b563f")
const PAGINA := Color("f5ebd6")
const CAPA := Color("4b1d24")
const OURO := Color("c79a4a")
const LOMBADA := 34.0
var jogo
var m: Mundo
var d := {}
var _fotos: Array[Control] = []


static func novo(j) -> AlbumCarreira:
	var a := AlbumCarreira.new()
	a.jogo = j
	a.m = j.m
	a.d = j.m.fundador
	a.add_theme_constant_override("separation", 14)
	a.custom_minimum_size = Vector2(980, 668)
	a.size_flags_vertical = SIZE_EXPAND_FILL
	var livro := MarginContainer.new()
	for x in ([["left", 20], ["right", 20], ["top", 22], ["bottom", 24]] if Ui.cel else [["left", 34], ["right", 34], ["top", 26], ["bottom", 24]]): livro.add_theme_constant_override("margin_" + x[0], x[1])
	livro.add_child(Ui.linha([Ui.enche(a._esquerda()), Ui.enche(a._direita())], int(LOMBADA * 2.0)))
	livro.draw.connect(a._capa_do_livro.bind(livro))
	a.add_child(Ui.enche(livro))
	a.add_child(a._pelicula())
	return a


# ---------------------------------------------------------------- o livro

func _capa_do_livro(l: Control) -> void:
	var s := l.size
	for i in 6: l.draw_style_box(Ui.caixa(Color(0, 0, 0, 0.09), 14, 0), Rect2(-2.0 - i, 4.0 + i, s.x + 4.0 + 2.0 * i, s.y))
	l.draw_style_box(Ui.caixa(CAPA, 12, 0), Rect2(Vector2.ZERO, s))
	l.draw_style_box(Ui.caixa(Color(0, 0, 0, 0), 9, 0, Color(OURO, 0.75)), Rect2(5, 5, s.x - 10, s.y - 10))
	var meio := s.x * 0.5
	# folhas empilhadas de cada lado
	for i in 4:
		var q := 11.0 + i * 1.6
		l.draw_rect(Rect2(q, 12.0, s.x - q * 2.0, s.y - 22.0 + (3 - i) * 1.4), PAGINA.darkened(0.22 - i * 0.05))
	l.draw_rect(Rect2(17, 12, s.x - 34, s.y - 24), PAGINA)
	# a curva do papel perto da lombada (no celular o álbum é uma folha só)
	for i in (0 if Ui.cel else 26):
		var k := 1.0 - i / 26.0
		var cor := Color(0.24, 0.13, 0.06, 0.30 * k * k)
		l.draw_rect(Rect2(meio - (i + 1) * 2.4, 12, 2.4, s.y - 24), cor)
		l.draw_rect(Rect2(meio + i * 2.4, 12, 2.4, s.y - 24), Color(cor, cor.a * 0.8))
	if not Ui.cel: l.draw_line(Vector2(meio, 12), Vector2(meio, s.y - 12), Color(0.18, 0.09, 0.05, 0.6), 1.5)
	var y := s.y if Ui.cel else 40.0
	while y < s.y - 40.0:   # costura
		l.draw_line(Vector2(meio, y), Vector2(meio, y + 9.0), Color("efe0bd"), 1.6)
		y += 24.0
	for c in [Vector2(5, 5), Vector2(s.x - 5, 5), Vector2(5, s.y - 5), Vector2(s.x - 5, s.y - 5)]:   # cantoneiras
		var dx := 30.0 if c.x < meio else -30.0
		var dy := 30.0 if c.y < s.y * 0.5 else -30.0
		l.draw_colored_polygon(PackedVector2Array([c, c + Vector2(dx, 0), c + Vector2(0, dy)]), OURO)
		l.draw_line(c + Vector2(dx, 0), c + Vector2(0, dy), Color("7c5a22"), 1.5)


static func _rot(t: String, tam := 15, cor := TINTA, forte := false, quebra := false) -> Label:
	return Ui.fixa(Ui.rot(t, tam, cor, forte, quebra), cor)


static func _titulo(t: String) -> Control:
	var l := Ui.fixa(Ui.sobretitulo(t, TINTA2, 12), Color("8a5a2a"))
	var r := Control.new()
	r.size_flags_vertical = SIZE_SHRINK_CENTER
	r.custom_minimum_size.y = 2
	r.mouse_filter = MOUSE_FILTER_IGNORE
	r.draw.connect(func(): r.draw_line(Vector2(0, 1), Vector2(r.size.x, 1), Color("8a5a2a", 0.35), 1.0))
	return Ui.linha([l, Ui.cresce(r)], 10)


static func _dado(rotulo: String, valor: String, dica := "") -> Control:
	var v := Ui.coluna([_rot(rotulo, 12, TINTA2), _rot(valor, 17, TINTA, true)], -2)
	v.tooltip_text = dica
	if dica: v.mouse_filter = MOUSE_FILTER_STOP
	return Ui.cresce(v)


# ---------------------------------------------------------------- página da esquerda: quem você é

func _esquerda() -> Control:
	var idade := m.ano() - int(d.nasc)
	var foto := Foto.novo(d, Figurino.idade(m.pessoa(Fundador.ID), m.ano()))
	foto.acao = func(): Penteadeira.abrir(jogo)
	var nome := Ui.fixa(Ui.tit(d.nome, 46, TINTA), TINTA)
	nome.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nome.add_theme_constant_override("line_spacing", -8)
	var v := Ui.coluna([nome, _rot("%d anos   ·   %s   ·   %s" % [idade, d.pronomes, d.profissao], 15, TINTA2, false, true)], 7)
	if Vivencia.falta(d):
		var b := Pecas.bot_papel("Contar minha história", func(): Penteadeira.historia(jogo))
		b.tooltip_text = "Temperamento, infância, primeiro emprego e a virada. Vale uma vez e muda o jeito como a carreira anda."
		v.add_child(b)
	else:
		var jeito := Ui.fluxo([], 6)
		for t in d.get("tracos", []): if Vivencia.TRACOS.has(t): jeito.add_child(_selo(Vivencia.TRACOS[t]))
		if jeito.get_child_count(): v.add_child(jeito)
	v.add_child(_titulo("Ficha"))
	for x in [["Nasceu em", Banco.pais(d.nacionalidade)], ["Mora em", Sedes.nome(d.moradia)], ["Formação", d.formacao], ["Fala", ", ".join(d.linguas.map(func(l): return Banco.lingua(l)))], ["Na profissão desde", m.data_curta(d.desde)]]:
		v.add_child(Ui.linha([Ui.larg(_rot(x[0], 14, TINTA2), 128), Ui.cresce(Ui.corta(_rot(str(x[1]), 14, TINTA, true)))], 6))
	var gente := _rede()
	if gente:
		v.add_child(_titulo("Gente da sua vida"))
		v.add_child(gente)
	var botoes := Ui.linha([Ui.cresce(Ui.bot("Produzir e atuar", load("res://scripts/ui/tela_fundador.gd").dupla.bind(jogo), true)), Pecas.bot_papel("Mudar meu visual", func(): Penteadeira.abrir(jogo)), Pecas.bot_papel("Minha ficha", jogo.abrir_pessoa.bind(Fundador.ID))], 8)
	botoes.get_child(1).tooltip_text = "Cabelo, roupa, acessórios, marcas e a foto que aparece no jogo"
	return Ui.coluna([Ui.enche(Ui.linha([foto, Ui.enche(v)], 22)), botoes], 10)


func _selo(T: Array) -> Control:
	var i := TextureRect.new()
	i.texture = Icone.tex(T[1], 16, Color("8a2f24"))
	i.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	var p := PanelContainer.new()
	var s := Ui.caixa(Color("8a2f24", 0.07), 3, 4, Color("8a2f24", 0.65))
	s.content_margin_left = 8; s.content_margin_right = 9
	p.add_theme_stylebox_override("panel", s)
	p.add_child(Ui.linha([i, _rot(T[0], 14, Color("8a2f24"), true)], 6))
	p.tooltip_text = "%s\n%s" % [T[2], "\n".join(Vivencia.frases(T[3]).map(func(x): return ("+ " if x[1] else "− ") + x[0]))]
	Ui._soltar(p.get_child(0))
	return p


## Quem ensinou, quem está do seu lado e quem não quer ver você ganhar.
func _rede() -> Control:
	var l := Ui.linha([], 9)
	for x in [[d.amizades, "Amizade", "coracao", Color("2c7a4c")], [d.rivais, "Rivalidade", "fogo", Color("b0341c")]]:
		for id in x[0].keys().slice(0, 3):
			var q := m.pessoa(id)
			if q.is_empty(): continue
			var r := Retrato.novo(m, q, 44, 50)
			var c := PanelContainer.new()
			var s := Ui.caixa(Color("fffdf6"), 3, 3, Color(x[3], 0.8))
			s.set_border_width_all(2)
			c.add_theme_stylebox_override("panel", s)
			c.add_child(r)
			c.tooltip_text = "%s: %s" % [x[1], q.nome]
			c.mouse_default_cursor_shape = CURSOR_POINTING_HAND
			c.gui_input.connect(func(e): if Ui.tocou(e): jogo.abrir_pessoa(id))
			l.add_child(c)
	if d.mentores:
		var t := _rot("Aprendeu com %s" % ", ".join(d.mentores), 14, TINTA2, false, true)
		t.size_flags_vertical = SIZE_SHRINK_CENTER
		l.add_child(Ui.cresce(t))
	return l if l.get_child_count() else null


# ---------------------------------------------------------------- página da direita: o que você quer, sabe e tem

func _direita() -> Control:
	var v := Ui.coluna([_titulo("Minha ambição"), _ambicao(), _titulo("O que eu sei fazer")], 9)
	var g := Ui.grade(2, [], 0)
	g.add_theme_constant_override("h_separation", 30)
	g.add_theme_constant_override("v_separation", 5)
	for k in Fundador.COMPETENCIAS:
		var l := Ui.linha([Ui.cresce(Ui.corta(_rot(Fundador.COMPETENCIAS[k], 15))), _bolas(int(d.experiencia.get(k, 0)))], 8)
		l.tooltip_text = EditorFundador.DICAS[k]
		l.mouse_filter = MOUSE_FILTER_STOP
		g.add_child(Ui.cresce(l))
	v.add_child(g)
	v.add_child(_titulo("Números"))
	var n := Ui.grade(4, [], 0)
	n.add_theme_constant_override("h_separation", 14)
	n.add_theme_constant_override("v_separation", 8)
	for x in [["Reputação", "%d de 100" % d.reputacao, "Sobe com filmes bem recebidos e promessas cumpridas"], ["Fama", "%d de 100" % m.fama(Fundador.ID), "O público reconhece você na rua"],
		["Atuação", "%d de 99" % Elenco.atrib_visto(m, Fundador.ID, "atuacao"), "Cresce a cada papel"], ["Obras", str(d.filmografia.size()), "Filmes e séries com o seu nome nos créditos"],
		["Patrimônio", m.dinheiro(d.patrimonio), "Seu dinheiro, separado do caixa do estúdio"], ["Parte no estúdio", ("%.2f%%" % d.participacao).replace(".00%", "%").replace(".", ","), "Quanto da empresa é seu"],
		["Cachê de protagonista", m.dinheiro(Elenco.preco(m, Fundador.ID)), "O que você pede para atuar"], ["Cachês recebidos", m.dinheiro(d.get("caches", 0.0)), "Desde o começo da carreira"]]:
		n.add_child(_dado(x[0], x[1], x[2]))
	v.add_child(n)
	v.add_child(Ui.enche(Control.new()))
	return v


func _bolas(n: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(86, 16)
	c.size_flags_vertical = SIZE_SHRINK_CENTER
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		for i in 5:
			var p := Vector2(8.0 + i * 17.5, 8.0)
			c.draw_circle(p, 6.0, Color("a5342a") if i < n else Color("a5342a", 0.14), true, -1.0, true)
			c.draw_arc(p, 6.0, 0, TAU, 24, Color("7a2018", 0.75), 1.2, true))
	return c


func _ambicao() -> Control:
	var k: String = d.get("meta", "")
	if not Vivencia.AMBICOES.has(k):
		var vaga := Gravura.nova("primeiro", 122.0, 3.0)
		vaga.longe = true
		vaga.custom_minimum_size = Vector2(208, 122)
		var b := Pecas.bot_papel("Escolher um objetivo", _trocar_meta)
		b.size_flags_horizontal = SIZE_SHRINK_BEGIN
		var c := Ui.coluna([_rot(d.get("ambicao", "") if d.get("ambicao", "") else "Ainda sem um grande objetivo.", 19, TINTA, true, true), _rot("Com um objetivo escolhido, o álbum mostra o quanto falta, e cumprir rende reputação e prestígio.", 14, TINTA2, false, true), b], 8)
		c.alignment = BoxContainer.ALIGNMENT_CENTER
		return Ui.linha([vaga, Ui.cresce(c)], 18)
	var A: Array = Vivencia.AMBICOES[k]
	var x := Vivencia.andamento(m, k)
	var feita: bool = k in d.get("metas_feitas", [])
	var foto := Gravura.nova(k, 122.0, 3.0)
	foto.custom_minimum_size = Vector2(208, 122)
	var t := Ui.fixa(Ui.tit(A[0], 32, TINTA), TINTA)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.add_theme_constant_override("line_spacing", -7)
	var quanto := "Cumprida" if feita else ("%d de %d" % [int(x[0]), int(x[1])] if x[1] > 1.0 else "Ainda não")
	var trocar := Pecas.bot_papel("Próximo objetivo" if feita else "Trocar", _trocar_meta)
	var v := Ui.coluna([t, _rot(A[1], 15, TINTA2, false, true), Ui.linha([Ui.cresce(_barra(1.0 if feita else x[0] / x[1])), _rot(quanto, 14, TINTA, true)], 10), trocar], 6)
	trocar.size_flags_horizontal = SIZE_SHRINK_BEGIN
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	return Ui.linha([foto, Ui.cresce(v)], 18)


func _trocar_meta() -> void: escolhe_meta(jogo)
func _abre_ultimo() -> void: _fotos[-1].get_meta("acao").call()


static func _barra(v: float) -> Control:
	var b := Control.new()
	b.custom_minimum_size = Vector2(60, 9)
	b.size_flags_vertical = SIZE_SHRINK_CENTER
	b.mouse_filter = MOUSE_FILTER_IGNORE
	b.draw.connect(func():
		b.draw_style_box(Ui.caixa(Color("33241a", 0.15), 4, 0), Rect2(Vector2.ZERO, b.size))
		if v > 0.0: b.draw_style_box(Ui.caixa(Color("a5342a"), 4, 0), Rect2(0, 0, maxf(9.0, b.size.x * clampf(v, 0.0, 1.0)), b.size.y)))
	return b


## Os dez objetivos, com o quanto falta para cada um.
static func escolhe_meta(j) -> void:
	var mundo: Mundo = j.m
	var g := Ui.grade(5, [], 12)
	for k in Vivencia.AMBICOES:
		var A: Array = Vivencia.AMBICOES[k]
		var x := Vivencia.andamento(mundo, k)
		var feita: bool = k in mundo.fundador.get("metas_feitas", [])
		var sim: bool = mundo.fundador.get("meta", "") == k and not feita
		var ja: bool = x[0] >= x[1] and not feita and not sim   # aconteceu antes de virar objetivo: não vale como ambição
		var foto := Gravura.nova(k, 118.0, 4.0)
		foto.longe = not (sim or feita)
		var quanto := "Cumprida" if feita else ("%d de %d" % [int(x[0]), int(x[1])] if x[1] > 1.0 else ("Sua ambição" if sim else "Em aberto"))
		if ja: quanto = "Já aconteceu"
		var v := Ui.coluna([foto, Ui.rot(A[0], 16, Ui.TINTA, true, true), Ui.rot(A[1], 13, Ui.CINZA, false, true), Ui.espaco(2), Ui.linha([Ui.barra(100.0 * x[0] / x[1] if not feita else 100.0, Ui.destaque, 6), Ui.rot(quanto, 13, Ui.MEDIO if feita or sim else Ui.CINZA, true)], 8)], 5)
		var c := Ui.clicavel(Ui.larg(v, 208), func():
			if feita or ja: return
			Vivencia.mira(mundo, k)
			mundo.salvar()
			j._fecha_camada()
			j.atualizar()
			j.avisar("Nova ambição: %s." % A[0].to_lower(), k), sim, 9)
		if feita or ja: c.tooltip_text = "Já cumprida" if feita else "Você já viveu isso. Escolha algo que ainda falta."
		g.add_child(c)
	j.janela(Ui.coluna([Ui.tit("O que você quer da vida?", 40, Ui.TINTA), Ui.rot("Um objetivo por vez. O que já andou continua contando quando você troca, e cumprir rende reputação e prestígio.", 16, Ui.CINZA, false, true), g, Ui.linha([Ui.espaco(), Ui.bot("Voltar", j._fecha_camada)])], 14), 1210, true)


# ---------------------------------------------------------------- a película dos momentos

func _pelicula() -> Control:
	var tudo: Array = d.get("vida", {}).get("album", [])
	var lista := []
	for c in Vivencia.CAPITULOS: lista += tudo.filter(func(x): return x.id == c)   # primeiro o passado, depois os momentos em ordem
	var vividos := tudo.filter(func(x): return not Vivencia.CAPITULOS.has(x.id))
	vividos.reverse()
	lista += vividos
	var fila := Ui.linha([], 12)
	for i in lista.size(): fila.add_child(_quadro(lista, i))
	for i in maxi(0, 7 - lista.size()): fila.add_child(_virgem(i == 0))
	var s := ScrollContainer.new()
	s.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	s.add_child(fila)
	Ui.cresce(s)
	(func(): if s.is_inside_tree(): s.scroll_horizontal = 99999).call_deferred()
	var anda := func(k: int):
		var alvo := clampi(s.scroll_horizontal + k * 420, 0, maxi(0, int(fila.size.x - s.size.x)))
		if Ui.calmo: s.scroll_horizontal = alvo
		else: s.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).tween_property(s, "scroll_horizontal", alvo, 0.35)
	var ant := Ui.bot_ic("voltar", anda.bind(-1), "Momentos mais antigos", 18)
	var prox := Ui.bot_ic("avante", anda.bind(1), "Momentos mais novos", 18)
	for b in [ant, prox]:
		b.size_flags_vertical = SIZE_SHRINK_CENTER
		b.visible = lista.size() > 5
	var p := MarginContainer.new()
	p.custom_minimum_size.y = 176
	for x in [["left", 14], ["right", 14], ["top", 20], ["bottom", 20]]: p.add_theme_constant_override("margin_" + x[0], x[1])
	p.add_child(Ui.linha([ant, s, prox], 8))
	p.draw.connect(func():
		p.draw_style_box(Ui.caixa(Color("120c10"), 4, 0), Rect2(Vector2.ZERO, p.size))
		var furo := Ui.caixa(Color("e8dcc0", 0.85), 2, 0)
		var x := 10.0
		while x < p.size.x - 16.0:
			for y in [5.0, p.size.y - 14.0]: p.draw_style_box(furo, Rect2(x, y, 13, 9))
			x += 26.0)
	return p


func _quadro(lista: Array, i: int) -> Control:
	var x: Dictionary = lista[i]
	var g := Gravura.nova(Vivencia.imagem(d, x), 96.0, 2.0)
	var t := Ui.fixa(Ui.corta(Ui.rot(x.titulo, 13, Color("f3e8d2"), true)), Color("f3e8d2"))
	var q := Ui.fixa(Ui.corta(Ui.rot(_quando(x), 12, Color("b9a88c"))), Color("b9a88c"))
	var c := Ui.clicavel(Ui.larg(Ui.coluna([g, t, q], 1), 172), ler.bind(jogo, lista, i), false, 4, Color(1, 1, 1, 0.0))
	c.tooltip_text = x.txt
	_fotos.append(c)
	return c


func _quando(x: Dictionary) -> String:
	return Vivencia.CAPITULOS[x.id][0] if Vivencia.CAPITULOS.has(x.id) else m.data_curta(int(x.s))


## Quadro que ainda não foi exposto.
func _virgem(primeiro: bool) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(180, 132)
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		c.draw_rect(Rect2(4, 4, 172, 96), Color("2a1f26"))
		c.draw_rect(Rect2(4, 4, 172, 96), Color("4a3b44"), false, 1.0)
		if primeiro: c.draw_string(Ui.texto, Vector2(4, 120), Fala.t("O próximo momento"), HORIZONTAL_ALIGNMENT_LEFT, 172, 13, Color("9c8b78")))
	return c


## Abre um momento do álbum como página de diário, com o anterior e o seguinte à mão.
static func ler(j, lista: Array, i: int) -> void:
	var x: Dictionary = lista[i]
	var ops := [{"t": "Fechar o álbum", "det": "Esc também fecha", "custo": 0.0, "faz": j._fecha_camada}]
	if i > 0: ops.append({"t": lista[i - 1].titulo, "det": "o momento anterior", "custo": 0.0, "faz": ler.bind(j, lista, i - 1)})
	if i < lista.size() - 1: ops.append({"t": lista[i + 1].titulo, "det": "o momento seguinte", "custo": 0.0, "faz": ler.bind(j, lista, i + 1)})
	var cap: bool = Vivencia.CAPITULOS.has(x.id)
	Decisao.abrir(j, {"tipo": "memoria", "titulo": x.titulo, "texto": x.txt, "opcoes": ops, "filme": "", "arte": Vivencia.imagem(j.m.fundador, x), "quando": Vivencia.CAPITULOS[x.id][0] if cap else j.m.data_txt(int(x.s)), "quem": [Fundador.ID]})
	j.camada.set_meta("fecha", true)


## Foto de divulgação presa na página com cantoneiras, assinada à mão.
class Foto extends Control:
	var d := {}
	var tex: Texture2D
	var letra: Font
	var acao := Callable()
	var _t := 0.0

	static func novo(dados: Dictionary, idade: int) -> Foto:
		var f := Foto.new()
		f.d = dados
		f.custom_minimum_size = Vector2(258, 300)
		f.size_flags_vertical = SIZE_EXPAND_FILL
		f.tex = Espelho.foto(dados.ficha, idade, dados.get("roupa", ""), 416, 520)
		if f.tex: f.tex.changed.connect(f.queue_redraw)
		f.letra = load("res://assets/fontes/%s.ttf" % Vivencia.ASSINATURAS.get(dados.get("assinatura", "fina"), Vivencia.ASSINATURAS.fina)[0])
		f.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		f.tooltip_text = "Mudar meu visual"
		f.mouse_entered.connect(f._sobre.bind(1.0))
		f.mouse_exited.connect(f._sobre.bind(0.0))
		return f

	func _sobre(v: float) -> void:
		if Ui.calmo or not is_inside_tree(): return
		create_tween().set_trans(Tween.TRANS_CUBIC).tween_method(func(k: float): _t = k; queue_redraw(), _t, v, 0.16)

	func _gui_input(e: InputEvent) -> void:
		if Ui.tocou(e) and acao.is_valid(): acao.call()

	func _draw() -> void:
		var h := minf(size.y - 18.0, (size.x - 14.0) / 0.79)
		var w := h * 0.79
		draw_set_transform(Vector2(size.x * 0.5, 8.0 + h * 0.5), -0.026 + 0.018 * _t, Vector2.ONE * (1.0 + 0.012 * _t))
		var r := Rect2(-w * 0.5, -h * 0.5, w, h)
		for i in 5: draw_rect(Rect2(r.position + Vector2(3, 6), r.size).grow(6.0 - i * 1.5), Color(0.1, 0.04, 0.02, 0.07))
		draw_rect(r, Color("fffdf6"))
		var f := r.grow(-11)
		if tex: draw_texture_rect(tex, f, false)
		draw_rect(f, Color(0, 0, 0, 0.35), false, 1.0)
		var nome: String = str(d.get("artistico", "")).strip_edges()
		if nome == "": nome = str(d.get("nome", d.get("civil", "")))
		var tam := 50
		while tam > 20 and letra.get_string_size(Fala.t(nome), HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x > w * 0.8: tam -= 2
		draw_set_transform(Vector2(size.x * 0.5, 8.0 + h * 0.5), -0.11, Vector2.ONE)
		for k in [[Vector2(1.5, 2.0), Color(0, 0, 0, 0.5)], [Vector2.ZERO, Color("fffaf0")]]: draw_string(letra, Vector2(-w * 0.41, h * 0.41) + k[0], Fala.t(nome), HORIZONTAL_ALIGNMENT_LEFT, -1, tam, k[1])
		draw_set_transform(Vector2(size.x * 0.5, 8.0 + h * 0.5), -0.026 + 0.018 * _t, Vector2.ONE * (1.0 + 0.012 * _t))
		for c in [[r.position, Vector2(1, 1)], [Vector2(r.end.x, r.position.y), Vector2(-1, 1)], [Vector2(r.position.x, r.end.y), Vector2(1, -1)], [r.end, Vector2(-1, -1)]]:
			var p: Vector2 = c[0] - c[1] * 4.0
			draw_colored_polygon(PackedVector2Array([p, p + Vector2(c[1].x * 34.0, 0), p + Vector2(0, c[1].y * 34.0)]), Color("2b1a1c"))
			draw_line(p + Vector2(c[1].x * 26.0, c[1].y * 3.0), p + Vector2(c[1].x * 3.0, c[1].y * 26.0), Color("7b5a3a"), 1.2)
		draw_set_transform(Vector2.ZERO)
