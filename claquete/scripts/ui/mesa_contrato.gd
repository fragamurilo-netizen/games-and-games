class_name MesaContrato
extends Control
## A empresa nasce numa mesa: quatro maquetes dão o tamanho, três papéis dão o dinheiro, os carimbos dão a cara da casa, e o
## contrato se reescreve a cada escolha com os números da partida.

const TINTA := Color("2a241c")
const CINZA := Color("6b5f4c")
const VERMELHO := Color("a5262e")
const CANETA := Color("1d3a74")
const TAMPO := 470.0        ## onde o tampo começa na pintura de 1920 por 1080
const MODELOS := {"sala": [115.0, 132.0], "independente": [305.0, 192.0], "medio": [550.0, 246.0], "gigante": [850.0, 304.0]}   ## [centro, largura], cada um embaixo de um pendente
const PAPEIS := {"proprio": ["Dinheiro próprio", "O risco é todo seu, e ninguém veta os seus orçamentos."],
	"credito": ["Empréstimo", "O banco põe 40% do caixa. São 104 parcelas, com juros de 9% ao ano."],
	"socio": ["Sócio investidor", "Põe 35% do caixa, leva 35% dos votos e veta orçamentos altos."]}

var opt := {}
var criacao := {}
var onde := {}
var ao_batizar := Callable()
var nome: LineEdit
var _aux := Mundo.new()
var _modelos := {}
var _papeis := {}
var _carimbos: Carimbos
var _cartao: PanelContainer
var _folha: PanelContainer
var _corpo: VBoxContainer
var _clausula := {}
var _folego: Folego
var _assina: Assinatura
var _larg := 532.0
var _alto := 750.0
var _pequeno := Vector2(388, 118)


static func nova(opt_: Dictionary, criacao_: Dictionary, onde_: Dictionary, batiza := Callable()) -> MesaContrato:
	var x := MesaContrato.new()
	x.opt = opt_
	x.criacao = criacao_
	x.onde = onde_
	x.ao_batizar = batiza
	x.mouse_filter = MOUSE_FILTER_IGNORE
	if not opt_.has("selo"): opt_.selo = ""
	return x


## No celular: as quatro maquetes de duas em duas, os três papéis numa fileira que corre, os carimbos e o contrato, tudo na mesma rolagem.
func em_pe() -> Control:
	_cria()
	for x in _modelos.values() + _papeis.values() + [_carimbos, _cartao, _folha]: remove_child(x)
	var g := Ui.grade(2, [], 8)
	for k in _modelos:
		var m: Modelo = _modelos[k]
		var w: float = {"sala": 104.0, "independente": 132.0, "medio": 150.0, "gigante": 172.0}[k]
		var c := Control.new()
		c.custom_minimum_size = Vector2(150, 176)
		c.add_child(m)
		c.resized.connect(func(): m.assenta(Vector2(c.size.x * 0.5, c.size.y - 52.0), w / m.larg))
		g.add_child(Ui.cresce(c))
	Ui.como_esta(g)
	var papeis := Ui.linha([], 10)
	for k in _papeis:
		var p: Papel = _papeis[k]
		var c := Control.new()
		c.custom_minimum_size = Vector2(164, 236)
		c.mouse_filter = MOUSE_FILTER_PASS
		c.add_child(p)
		p.poe(Rect2(1, 14, 162, 214), 0.0)
		papeis.add_child(c)
	_carimbos.custom_minimum_size.y = 104
	_carimbos.size_flags_horizontal = SIZE_EXPAND_FILL
	return Ui.coluna([_cab("O tamanho"), g, _cab("O dinheiro"), InicioCel.de_lado(papeis), _cab("O selo da casa"), _carimbos, _cartao, _cab("O contrato"), _folha], 8)


func _cab(t: String) -> Control:
	return Ui.margem(Ui.sombreia(Ui.fixa(Ui.tit(t, 24), Color("fff3df"))), 2, 6, 0, 0)


func _ready() -> void:
	if Ui.cel: return
	_cria()
	resized.connect(_arruma)
	_arruma()


func _cria() -> void:
	var tom := Shader.new()   # a maquete não escolhida fica em papelão cru
	tom.code = "shader_type canvas_item;\nuniform float cor = 1.0;\nvoid fragment() {\n\tfloat l = dot(COLOR.rgb, vec3(0.3, 0.55, 0.15));\n\tvec3 p = mix(vec3(0.36, 0.29, 0.23), vec3(0.93, 0.86, 0.74), smoothstep(0.04, 0.9, l));\n\tCOLOR.rgb = mix(p, COLOR.rgb, cor);\n}"
	for k in MODELOS:
		var x := Modelo.new()
		x.porte = k
		x.larg = MODELOS[k][1]
		x.casa = criacao.estudio
		x.tom = tom
		x.rotulo = Fundador.ESPACOS[k]
		x.pressed.connect(_escolhe_porte.bind(k))
		_modelos[k] = x
		add_child(x)
	for k in PAPEIS:
		var x := Papel.new()
		x.tipo = k
		x.pressed.connect(_escolhe_capital.bind(k))
		_papeis[k] = x
		add_child(x)
	_carimbos = Carimbos.new()
	_carimbos.escolheu.connect(_escolhe_selo)
	_carimbos.olhou.connect(_mostra_selo)
	add_child(_carimbos)
	_cartao = Pecas.folha(Control.new(), 10, Color("f4ead2"))
	_cartao.mouse_filter = MOUSE_FILTER_IGNORE
	_cartao.minimum_size_changed.connect(_encolhe, CONNECT_DEFERRED)
	add_child(_cartao)
	_corpo = Ui.coluna([], 11)
	_folha = Pecas.folha(_corpo, 22, Color("fbf4e2"))
	_folha.minimum_size_changed.connect(_encolhe, CONNECT_DEFERRED)
	add_child(_folha)
	_escreve()
	dados()


func _arruma() -> void:
	if size.x < 10.0: return
	var s := maxf(size.x / 1920.0, size.y / 1080.0)
	var t := (size.y - 1080.0 * s) * 0.5 + TAMPO * s
	var pe := size.y - 70.0
	_larg = clampf(size.x * 0.333, 500.0, 600.0)
	var k := clampf((size.x - _larg - 66.0) / 1000.0, 0.8, 1.3)
	var linha := minf(t + 184.0 * k, pe - 252.0)
	for id in _modelos: _modelos[id].assenta(Vector2(MODELOS[id][0] * k, linha), minf(k, 1.12))
	var y := linha + 60.0
	var h := minf(pe - y, 214.0)
	var i := 0
	for id in _papeis:
		_papeis[id].poe(Rect2((36.0 + i * 190.0) * k, y, 176.0, h), [-2.2, 1.4, -1.0][i])
		i += 1
	_carimbos.position = Vector2(618.0 * k, y - 10.0)
	_carimbos.size = Vector2(388.0 * minf(k, 1.0), 104.0)
	_cartao.position = Vector2(618.0 * k, y + 92.0)
	_pequeno = Vector2(388.0 * minf(k, 1.0), h - 92.0)
	_alto = minf(pe - 76.0, 800.0)
	_folha.position = Vector2(size.x - 30.0 - _larg, 76)
	_encolhe()


func _encolhe() -> void:
	if Ui.cel: return
	_folha.size = Vector2(_larg, _alto)
	_cartao.size = _pequeno


# ---------------------------------------------------------------- escolhas

func _escolhe_porte(k: String) -> void:
	if criacao.porte != k: Sons.toque("escolhe", 0.7)
	criacao.porte = k
	dados()


func _escolhe_capital(k: String) -> void:
	if opt.capital != k: Sons.toque("papel", 0.7)
	opt.capital = k
	dados()


func _escolhe_selo(k: String) -> void:
	opt.selo = "" if opt.selo == k else k
	Sons.toque("carimbo", 0.8)
	_assina.bate()
	dados()


## O cartão embaixo dos carimbos conta o que cada selo faz, antes mesmo de escolher.
func _mostra_selo(k: String) -> void:
	Ui.limpar(_cartao)
	var id: String = k if k else opt.selo
	if id == "":
		_cartao.add_child(Ui.coluna([Pecas.maquina_forte("O selo da casa", 16), Pecas.maquina("Que filmes só ela faria? %s para ler cada promessa. Também dá para decidir depois, em Meu selo." % ("Toque nos carimbos" if Ui.cel else "Passe pelos carimbos"), 13, CINZA)], 4))
		return
	var d: Dictionary = Selo.MANIFESTOS[id]
	var c := Color(d.cor).darkened(0.34)
	var faixa := ColorRect.new()
	faixa.color = Color(d.cor)
	faixa.custom_minimum_size.x = 5
	var txt := Pecas.maquina(d.texto, 12, TINTA)
	txt.add_theme_constant_override("line_spacing", 0)
	_cartao.add_child(Ui.linha([faixa, Ui.cresce(Ui.coluna([Ui.fixa(Pecas.maquina_forte(d.nome, 16, c), c), txt], 3))], 10))


func dados() -> void:
	opt.sala = criacao.porte == "sala"
	for k in _modelos:
		var o := {"capital": "proprio", "cidade": onde.cidade, "sala": k == "sala"}
		var m: Modelo = _modelos[k]
		m.valor = _aux.dinheiro(Fundador.plano("independente" if k == "sala" else k, onde.ano, onde.iso, o).total)
		m.escolhe(criacao.porte == k)
	for k in _papeis: _papeis[k].escolhe(opt.capital == k)
	_carimbos.sel = opt.selo
	_carimbos.queue_redraw()
	_mostra_selo("")
	_numeros()


# ---------------------------------------------------------------- o contrato

func _rico(tam := 14) -> RichTextLabel:
	var t := RichTextLabel.new()
	t.bbcode_enabled = true
	t.fit_content = true
	t.scroll_active = false
	t.mouse_filter = MOUSE_FILTER_IGNORE
	t.add_theme_font_override("normal_font", load("res://assets/fontes/CourierPrime.ttf"))
	t.add_theme_font_override("bold_font", load("res://assets/fontes/CourierPrimeBold.ttf"))
	for k in ["normal_font_size", "bold_font_size"]: t.add_theme_font_size_override(k, tam)
	t.add_theme_color_override("default_color", TINTA)
	t.add_theme_constant_override("line_separation", 1)
	return Ui.cresce(t)


func _item(n: int, c: Control) -> void:
	var r := Ui.larg(Ui.fixa(Pecas.maquina_forte("%d." % n, 15, VERMELHO), VERMELHO), 22)
	r.size_flags_vertical = SIZE_SHRINK_BEGIN
	if Ui.cel: c.set_meta("cel_quer", 240.0)
	_corpo.add_child(Ui.linha([r, Ui.cresce(c)], 4))


static func _pauta(no: Control, tam: int) -> void:
	for e in ["normal", "focus"]:
		var s := Ui.caixa(Color("fffdf6"), 2, 6)
		s.border_width_bottom = 2
		s.border_color = VERMELHO if e == "focus" else Color("a98f63")
		s.content_margin_top = 4; s.content_margin_bottom = 4
		no.add_theme_stylebox_override(e, s)
	for c in ["font_color", "font_selected_color"]: no.add_theme_color_override(c, CANETA if c == "font_color" else Color.WHITE)
	no.add_theme_color_override("font_placeholder_color", Color(CINZA, 0.8))
	no.add_theme_color_override("caret_color", TINTA)
	no.add_theme_color_override("selection_color", Color(CANETA, 0.75))
	no.add_theme_color_override("clear_button_color", CINZA)
	no.add_theme_font_override("font", load("res://assets/fontes/CourierPrimeBold.ttf"))
	no.add_theme_font_size_override("font_size", tam)


func _escreve() -> void:
	_corpo.add_child(Ui.linha([Ui.cresce(Pecas.maquina_forte("CONTRATO SOCIAL", 23)), Ui.ao_lado(Pecas.maquina("Nº 001 / %d" % onde.ano, 13, CINZA, false))], 8))
	_clausula.abre = _rico()
	_corpo.add_child(_clausula.abre)
	nome = EditorFundador.campo(criacao, "estudio", 36, func():
		if ao_batizar.is_valid(): ao_batizar.call()
		_cabe_nome()
		_assina.casa = criacao.estudio
		_assina.queue_redraw(), "Nome do estúdio")
	_pauta(nome, 23)
	nome.resized.connect(_cabe_nome)
	var dado := Pecas.bot_papel("Outro nome", func():
		var g := Mundo.new()
		g.rng.randomize()
		criacao.estudio = Nomes.estudio(g.rng, onde.iso).left(36)
		nome.text = criacao.estudio
		nome.text_changed.emit(nome.text))
	dado.icon = Icone.tex("dado", 18, TINTA)
	dado.add_theme_font_size_override("font_size", 13)
	for k in ["icon_normal_color", "icon_hover_color", "icon_pressed_color"]: dado.add_theme_color_override(k, Color.WHITE)
	_corpo.add_child(Ui.linha([Ui.cresce(nome), dado], 8))
	for x in [[1, "espaco"], [2, "capital"]]:
		_clausula[x[1]] = _rico()
		_item(x[0], _clausula[x[1]])
	_clausula.folego = _rico()
	_folego = Folego.new()
	_item(3, Ui.coluna([_clausula.folego, _folego], 5))
	var linha := TextEdit.new()
	linha.text = opt.editorial
	linha.placeholder_text = "Que filmes a casa promete fazer"
	linha.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	linha.custom_minimum_size.y = 46
	linha.scroll_fit_content_height = true
	linha.text_changed.connect(func():
		var t := linha.text.replace("\n", " ")
		if t.length() > 160 or t != linha.text:
			var onde_estava := linha.get_caret_column()
			linha.text = t.left(160)
			linha.set_caret_column(mini(onde_estava, linha.text.length()))
		opt.editorial = linha.text)
	_pauta(linha, 14)
	_item(4, Ui.coluna([Pecas.maquina_forte("A linha editorial", 14), linha], 3))
	_item(5, Ui.coluna([Pecas.maquina_forte("O que vira notícia, sempre com gente inventada", 14), _marcas([[0, "Só cinema"], [1, "Com polêmicas"], [2, "E temas adultos"]].slice(0, Bastidores.niveis().size()), mini(criacao.bastidor, Bastidores.niveis().size() - 1), func(v): criacao.bastidor = v, Bastidores.niveis().map(func(n): return n[1]))], 5))
	var semente := EditorFundador.campo(criacao, "semente", 15, Callable(), "sorteada")
	_pauta(semente, 13)
	semente.clear_button_enabled = false
	semente.tooltip_text = "O mesmo número repete a mesma partida. Vazio, o jogo sorteia."
	_item(6, Ui.coluna([Pecas.maquina_forte("A história do cinema", 14), Ui.linha([_marcas([[true, "Pode mudar"], [false, "Segue os marcos"]], opt.historia_alternativa, func(v): opt.historia_alternativa = v,
		["Uma contratação sua pode mudar o elenco histórico.", "Os filmes da história real mantêm o elenco real."]), Ui.espaco(), Pecas.maquina("Semente", 13, CINZA, false), Ui.larg(semente, 104)], 6)], 5))
	_corpo.add_child(Ui.enche(Control.new()))
	_assina = Assinatura.new()
	_assina.quem = opt.artistico if opt.artistico.strip_edges() else opt.civil
	_assina.casa = criacao.estudio
	_assina.fonte = Vivencia.ASSINATURAS.get(opt.get("assinatura", "fina"), Vivencia.ASSINATURAS.fina)[0]
	_corpo.add_child(_assina)


## Nome comprido escreve menor, para caber inteiro na linha.
func _cabe_nome() -> void:
	var f: Font = nome.get_theme_font("font")
	var tam := 23
	while tam > 14 and f.get_string_size(Fala.t(nome.text), HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x > nome.size.x - 46.0: tam -= 1
	nome.add_theme_font_size_override("font_size", tam)


## Quadradinhos de formulário, com o X feito à caneta.
func _marcas(itens: Array, atual: Variant, acao: Callable, dicas := []) -> BoxContainer:
	var h := Ui.linha([], 14)
	for i in itens.size():
		var q := Quadradinho.new()
		q.txt = itens[i][1]
		q.sim = itens[i][0] == atual
		q.tooltip_text = dicas[i] if i < dicas.size() else ""
		q.pressed.connect(func():
			for o in h.get_children():
				o.sim = o == q
				o.queue_redraw()
			Sons.toque("papel", 0.4)
			acao.call(itens[i][0]))
		h.add_child(q)
	return h


func _numeros() -> void:
	var d := func(v: float) -> String: return "[b]%s[/b]" % _aux.dinheiro(v).replace(" ", "\u00a0")   # valor não quebra no meio
	var porte: String = "independente" if opt.sala else criacao.porte
	var p := Fundador.plano(porte, onde.ano, onde.iso, opt)
	_clausula.abre.text = "Em [b]%s[/b], no ano de [b]%d[/b], [b]%s[/b] funda a empresa de cinema que passa a se chamar" % [MesaViagem._nome(onde.cidade), onde.ano, _assina.quem]
	var e: String = "Uma sala alugada, sem pessoal fixo, sem filmes e com uma vaga no orçamento." if opt.sala else Banco.mercado.inicios[porte].desc
	if porte == "independente" and not opt.sala: e = "Um palco próprio e estrutura para o primeiro longa."
	_clausula.espaco.text = "[b]%s.[/b] %s Aluguel de %s por semana.%s" % [Fundador.ESPACOS[criacao.porte], e, d.call(p.aluguel), " Seis contratos por 104 semanas custam %s por semana." % d.call(p.folha) if p.folha > 0 else ""]
	var c := "Tudo do próprio bolso, onde ainda ficam %s. Quem funda decide sem veto." % d.call(p.saldo)
	if p.credito: c = "Quem funda põe %s. O banco põe %s, em 104 parcelas de %s por semana, mais juros de 9%% ao ano." % [d.call(p.aporte), d.call(p.credito), d.call(p.parcela)]
	elif p.socio: c = "Quem funda põe %s e fica com [b]%d%%[/b] dos votos. O sócio põe %s e veta orçamento acima de 80%% do caixa livre." % [d.call(p.aporte), p.votos, d.call(p.socio)]
	_clausula.capital.text = "[b]Capital de %s.[/b] %s" % [_aux.dinheiro(p.total).replace(" ", "\u00a0"), c]
	var prazo := floori(p.total / p.base)
	_clausula.folego.text = "[b]Fôlego de %d semanas[/b] sem nenhuma receita, a %s por semana, antes de contratar e filmar." % [prazo, d.call(p.base)]
	_folego.semanas = prazo
	_folego.queue_redraw()
	_assina.selo = opt.selo
	_assina.queue_redraw()


# ================================================================ peças da mesa

class Modelo extends Button:
	## Maquete com plaquinha de latão. Escolhida, ganha cor e acende as janelas.
	var porte := ""
	var casa := ""
	var rotulo := ""
	var valor := ""
	var larg := 200.0
	var tom: Shader
	var _im := TextureRect.new()
	var _luz := TextureRect.new()
	var _base := Vector2.ZERO
	var _k := 1.0
	var _sim := false
	var _v := 0.0
	var _anima: Tween

	func _ready() -> void:
		focus_mode = FOCUS_NONE
		mouse_default_cursor_shape = CURSOR_POINTING_HAND
		for e in ["normal", "hover", "pressed", "disabled", "focus"]: add_theme_stylebox_override(e, StyleBoxEmpty.new())
		tooltip_text = rotulo
		var w := int(larg * 2.0)
		_im.texture = MaqueteEstudio.textura(porte, casa, w)
		_luz.texture = MaqueteEstudio.textura(porte, casa, w, true)
		var mt := ShaderMaterial.new()
		mt.shader = tom
		mt.set_shader_parameter("cor", 0.0)
		_im.material = mt
		var soma := CanvasItemMaterial.new()
		soma.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_luz.material = soma
		_luz.modulate.a = 0.0
		for t in [_im, _luz]:
			t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			t.stretch_mode = TextureRect.STRETCH_SCALE
			t.mouse_filter = MOUSE_FILTER_IGNORE
			t.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			add_child(t)
		mouse_entered.connect(func(): _acende(1.0 if _sim else 0.45))
		mouse_exited.connect(func(): _acende(1.0 if _sim else 0.0))

	## O canto da frente da base encosta em pe; k acompanha a largura da mesa.
	func assenta(pe: Vector2, k: float) -> void:
		_k = k
		var w := larg * k
		var m := MaqueteEstudio.medida(porte, w)
		size = Vector2(maxf(w, 156.0), m.x + 52.0)
		position = Vector2(pe.x - size.x * 0.5, pe.y - m.x)
		for t in [_im, _luz]:
			t.position = Vector2((size.x - w) * 0.5, 0)
			t.size = Vector2(w, m.x)
		queue_redraw()

	func escolhe(sim: bool) -> void:
		var mudou := sim != _sim
		_sim = sim
		if mudou or not is_inside_tree(): _acende(1.0 if sim else 0.0)
		queue_redraw()

	func _acende(v: float) -> void:
		if _anima: _anima.kill()
		if Ui.calmo:
			_tinge(v)
			return
		_anima = create_tween()
		_anima.tween_method(_tinge, _v, v, 0.28)

	func _tinge(v: float) -> void:
		_v = v
		_im.material.set_shader_parameter("cor", v)
		_luz.modulate.a = clampf(v * 1.4 - 0.4, 0.0, 1.0) * 0.9
		queue_redraw()

	func _draw() -> void:
		var w := larg * _k
		var o := Vector2(size.x * 0.5, _im.size.y - w * 0.27)
		for i in 5:
			var r := Vector2(w * (0.60 - i * 0.045), w * (0.30 - i * 0.022))
			draw_colored_polygon(PackedVector2Array([o + Vector2(-r.x, 6), o + Vector2(0, -r.y), o + Vector2(r.x, 6), o + Vector2(0, r.y + 12)]), Color(0.05, 0.02, 0.0, 0.11))
		if _v > 0.01:
			draw_set_transform(o + Vector2(0, 8), 0.0, Vector2(1.0, 0.46))
			for i in 10: draw_circle(Vector2.ZERO, w * (0.82 - i * 0.05), Color(1.0, 0.82, 0.5, 0.030 * _v), true, -1, true)
			draw_set_transform(Vector2.ZERO)
		var pw := maxf(minf(w, 190.0), 172.0 if Ui.cel else 150.0)
		var q := Rect2((size.x - pw) * 0.5, size.y - 46.0, pw, 42.0)
		draw_rect(Rect2(q.position + Vector2(3, 5), q.size), Color(0.05, 0.02, 0.0, 0.42))
		var cor := Color("a98548").lerp(Color("f0cd84"), _v)
		draw_style_box(Ui.caixa(cor, 4, 0, cor.lightened(0.35)), q)
		draw_rect(Rect2(q.position + Vector2(2, 22), Vector2(q.size.x - 4, 18)), Color(0.2, 0.1, 0.0, 0.10))
		for x in [7.0, q.size.x - 7.0]: draw_circle(q.position + Vector2(x, 8), 2.0, cor.darkened(0.45), true, -1, true)
		draw_string(Ui.forte, q.position + Vector2(0, 18), Fala.t(rotulo), HORIZONTAL_ALIGNMENT_CENTER, q.size.x, 14, Color("2b1a08"))
		draw_string(Ui.forte, q.position + Vector2(0, 35), Fala.t(valor + " em caixa"), HORIZONTAL_ALIGNMENT_CENTER, q.size.x, 13, Color("4a2f10"))


class Papel extends Button:
	## Um dos três papéis do dinheiro: caderneta de poupança, nota promissória ou carta do sócio.
	const APAGADO := Color(0.80, 0.77, 0.74)
	var tipo := ""
	var _sim := false
	var _giro := 0.0
	var _r := Rect2()
	var _fontes := {}
	var _anima: Tween

	func _ready() -> void:
		focus_mode = FOCUS_NONE
		mouse_default_cursor_shape = CURSOR_POINTING_HAND
		for e in ["normal", "hover", "pressed", "disabled", "focus"]: add_theme_stylebox_override(e, StyleBoxEmpty.new())
		for f in ["CourierPrime", "CourierPrimeBold", "AbrilFatface", "GreatVibes", "LeagueGothic"]: _fontes[f] = load("res://assets/fontes/%s.ttf" % f)
		mouse_entered.connect(func(): _leva(true))
		mouse_exited.connect(func(): _leva(false))

	func poe(r: Rect2, giro: float) -> void:
		_r = r
		_giro = giro
		if _anima: _anima.kill()
		size = r.size
		pivot_offset = r.size * 0.5
		position = r.position - Vector2(0, 9.0 if _sim else 0.0)
		rotation_degrees = 0.0 if _sim else giro
		modulate = Color.WHITE if _sim else APAGADO
		queue_redraw()

	func escolhe(sim: bool) -> void:
		_sim = sim
		_leva(false)
		queue_redraw()

	func _leva(perto: bool) -> void:
		var y := _r.position.y - (9.0 if _sim else (4.0 if perto else 0.0))
		var g := 0.0 if _sim else (_giro * 0.4 if perto else _giro)
		var m := Color.WHITE if _sim or perto else APAGADO
		if _anima: _anima.kill()
		if Ui.calmo or not is_inside_tree():
			position.y = y; rotation_degrees = g; modulate = m
			return
		_anima = create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		_anima.tween_property(self, "position:y", y, 0.18)
		_anima.tween_property(self, "rotation_degrees", g, 0.18)
		_anima.tween_property(self, "modulate", m, 0.18)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		draw_rect(Rect2(Vector2(4, 7), size), Color(0.05, 0.02, 0.0, 0.34 if _sim else 0.26))
		draw_rect(Rect2(Vector2(2, 3), size), Color(0.05, 0.02, 0.0, 0.26))
		draw_rect(Rect2(Vector2.ZERO, size), Color("fbf4e2"))
		call("_" + tipo, w)
		var y := 98.0
		draw_string(_fontes.CourierPrimeBold, Vector2(0, y + 13), Fala.t(PAPEIS[tipo][0]), HORIZONTAL_ALIGNMENT_CENTER, w, 15, TINTA)
		draw_multiline_string(_fontes.CourierPrime, Vector2(10, y + 32), Fala.t(PAPEIS[tipo][1]), HORIZONTAL_ALIGNMENT_CENTER, w - 20, 12, 5, Color("4b4133"))
		if _sim:
			var c := Color(VERMELHO, 0.82)
			draw_set_transform(Vector2(48, 73) if tipo == "socio" else Vector2(w - 46, 73), -0.17)
			draw_rect(Rect2(-38, -14, 76, 27), Color("fbf4e2", 0.72))
			draw_rect(Rect2(-38, -14, 76, 27), c, false, 2.4)
			draw_string(_fontes.CourierPrimeBold, Vector2(-38, 5), Fala.t("ACEITO"), HORIZONTAL_ALIGNMENT_CENTER, 76, 16, c)
			draw_set_transform(Vector2.ZERO)
		draw_rect(Rect2(Vector2.ZERO, Vector2(w, h)), Color(0.3, 0.2, 0.1, 0.22), false, 1.0)

	func _proprio(w: float) -> void:
		var v := Color("2c6a4c")
		draw_rect(Rect2(0, 0, w, 92), v)
		draw_rect(Rect2(0, 0, 13, 92), v.darkened(0.32))
		draw_rect(Rect2(21, 8, w - 29, 76), Color("e9d9a8", 0.65), false, 1.2)
		draw_string(_fontes.LeagueGothic, Vector2(13, 38), Fala.t("CADERNETA"), HORIZONTAL_ALIGNMENT_CENTER, w - 13, 29, Color("f3e3b0"))
		draw_string(_fontes.LeagueGothic, Vector2(13, 57), Fala.t("DE POUPANÇA"), HORIZONTAL_ALIGNMENT_CENTER, w - 13, 16, Color("f3e3b0"))
		for i in 5:
			var c := Vector2(w * 0.5 - 20 + i * 13, 71)
			draw_circle(c + Vector2(1, 1.5), 7.0, Color(0, 0, 0, 0.3), true, -1, true)
			draw_circle(c, 7.0, Color("d9a83e"), true, -1, true)
			draw_arc(c, 4.6, 0, TAU, 20, Color("8a5f14"), 1.0, true)

	func _credito(w: float) -> void:
		draw_rect(Rect2(0, 0, w, 92), Color("d7e4ec"))
		for i in 9:   # guilhochê de papel-moeda
			var v := PackedVector2Array()
			for x in range(0, int(w) + 1, 4): v.append(Vector2(x, 46 + sin(x * 0.062 + i * 0.7) * (34.0 - i * 2.2)))
			draw_polyline(v, Color("5f8aa3", 0.36), 1.0, true)
		draw_rect(Rect2(6, 6, w - 12, 80), Color("2f5f7a"), false, 1.6)
		draw_rect(Rect2(9.5, 9.5, w - 19, 73), Color("2f5f7a", 0.5), false, 1.0)
		draw_rect(Rect2(26, 29, w - 52, 34), Color("d7e4ec", 0.86))
		draw_string(_fontes.AbrilFatface, Vector2(0, 45), Fala.t("Nota promissória"), HORIZONTAL_ALIGNMENT_CENTER, w, 15, Color("1d4258"))
		draw_string(_fontes.CourierPrimeBold, Vector2(0, 60), Fala.t("104 vencimentos"), HORIZONTAL_ALIGNMENT_CENTER, w, 11, Color("1d4258"))
		for x in [20.0, w - 20.0]: draw_string(_fontes.AbrilFatface, Vector2(x - 12, 25), "$", HORIZONTAL_ALIGNMENT_CENTER, 24, 14, Color("2f5f7a"))

	func _socio(w: float) -> void:
		draw_rect(Rect2(0, 0, w, 92), Color("efe2c4"))
		draw_string(_fontes.GreatVibes, Vector2(16, 34), Fala.t("Prezada casa,"), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color("3a2d4f"))
		for i in 4:
			var v := PackedVector2Array()
			for x in range(16, int(w) - (18 if i < 3 else 78), 3): v.append(Vector2(x, 48 + i * 10 + sin(x * 0.55 + i * 2.0) * 1.7))
			draw_polyline(v, Color("3a2d4f", 0.62), 1.2, true)
		var c := Vector2(w - 38, 70)
		var p := PackedVector2Array()
		for i in 28: p.append(c + Vector2.from_angle(TAU * i / 28.0) * (17.0 + sin(i * 2.3) * 1.8))
		draw_colored_polygon(Transform2D(0, Vector2(1.5, 2.5)) * p, Color(0.1, 0, 0, 0.35))
		draw_colored_polygon(p, Color("9c1f2b"))
		draw_arc(c, 11.5, 0, TAU, 30, Color("6b0f1a"), 1.6, true)
		draw_string(_fontes.AbrilFatface, c + Vector2(-12, 6), "S", HORIZONTAL_ALIGNMENT_CENTER, 24, 16, Color("e0737c"))


class Carimbos extends Control:
	## Sete carimbos num suporte de madeira. Passar por cima mostra a promessa; clicar carimba o contrato.
	signal escolheu(id: String)
	signal olhou(id: String)
	var sel := ""
	var _ids: Array = Selo.MANIFESTOS.keys()
	var _perto := -1

	func _ready() -> void:
		mouse_default_cursor_shape = CURSOR_POINTING_HAND
		mouse_exited.connect(func():
			_perto = -1
			olhou.emit("")
			queue_redraw())

	func _qual(p: Vector2) -> int:
		return clampi(int(p.x / (size.x / _ids.size())), 0, _ids.size() - 1)

	func _get_tooltip(p: Vector2) -> String:
		return Selo.MANIFESTOS[_ids[_qual(p)]].lema

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseMotion and _qual(e.position) != _perto:
			_perto = _qual(e.position)
			olhou.emit(_ids[_perto])
			queue_redraw()
		elif Ui.tocou(e): escolheu.emit(_ids[_qual(e.position)])

	func _draw() -> void:
		var passo := size.x / _ids.size()
		draw_rect(Rect2(6, 88, size.x - 4, 12), Color(0.05, 0.02, 0, 0.4))
		draw_style_box(Ui.caixa(Color("6b3f22"), 4, 0, Color("8f5a34")), Rect2(0, 70, size.x, 26))
		draw_rect(Rect2(2, 71, size.x - 4, 3), Color("b97c4a", 0.8))
		for i in _ids.size():
			var cor := Color(Selo.MANIFESTOS[_ids[i]].cor)
			var sim: bool = _ids[i] == sel
			var c := Vector2(passo * (i + 0.5), 72.0 - (15.0 if sim else (6.0 if i == _perto else 0.0)))
			draw_style_box(Ui.caixa(Color("2a160b"), 3), Rect2(passo * (i + 0.5) - 20, 74, 40, 7))
			if sim: for k in 4: draw_circle(c + Vector2(0, 3), 25.0 - k * 4.0, Color(cor, 0.13), true, -1, true)
			draw_rect(Rect2(c + Vector2(-19, 2), Vector2(38, 5)), cor.darkened(0.12))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-19, 2), c + Vector2(-15, -14), c + Vector2(15, -14), c + Vector2(19, 2)]), Color("a5642f"))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-19, 2), c + Vector2(-15, -14), c + Vector2(-8, -14), c + Vector2(-10, 2)]), Color("d08e50"))
			draw_rect(Rect2(c + Vector2(-13, -11), Vector2(26, 9)), Color("fbf4e2"))
			draw_rect(Rect2(c + Vector2(-13, -11), Vector2(26, 9)), cor, false, 1.4)
			draw_line(c + Vector2(-9, -6.5), c + Vector2(9, -6.5), cor.darkened(0.2), 2.0)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-8, -14), c + Vector2(-4.5, -28), c + Vector2(4.5, -28), c + Vector2(8, -14)]), Color("8a4e24"))
			draw_circle(c + Vector2(0, -36), 11.5, Color("8a4e24"), true, -1, true)
			draw_circle(c + Vector2(-1.2, -37.4), 9.4, cor.lerp(Color("b87038"), 0.35), true, -1, true)
			draw_circle(c + Vector2(-4.2, -41), 2.8, Color(1, 1, 1, 0.55), true, -1, true)


class Folego extends Control:
	## Tira de película com um fotograma para cada trimestre de caixa: até cinco anos.
	var semanas := 0

	func _init() -> void: custom_minimum_size.y = 15

	func _draw() -> void:
		var n := 20
		var w := size.x / n
		draw_rect(Rect2(0, 0, size.x, 15), Color("2b2622"))
		for i in n:
			var parte := clampf(semanas / 13.0 - i, 0.0, 1.0)
			draw_rect(Rect2(i * w + 1.5, 3.5, w - 3.0, 8), Color("4a433c"))
			if parte > 0.0: draw_rect(Rect2(i * w + 1.5, 3.5, (w - 3.0) * parte, 8), Color("c8552f") if semanas < 40 else (Color("d8a23c") if semanas < 104 else Color("5d9b63")))
			for x in 3:
				draw_rect(Rect2(i * w + w * (x + 0.5) / 3.0 - 1.2, 0.8, 2.4, 1.5), Color("fbf4e2", 0.8))
				draw_rect(Rect2(i * w + w * (x + 0.5) / 3.0 - 1.2, 12.8, 2.4, 1.5), Color("fbf4e2", 0.8))
		tooltip_text = "Cada fotograma vale três meses de caixa."


class Quadradinho extends Button:
	var txt := ""
	var sim := false
	var _f: Font

	func _ready() -> void:
		focus_mode = FOCUS_NONE
		mouse_default_cursor_shape = CURSOR_POINTING_HAND
		for e in ["normal", "hover", "pressed", "disabled", "focus"]: add_theme_stylebox_override(e, StyleBoxEmpty.new())
		_f = load("res://assets/fontes/CourierPrime.ttf")
		custom_minimum_size = Vector2(_f.get_string_size(Fala.t(txt), HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 24, 20)
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func _draw() -> void:
		draw_rect(Rect2(1, 3, 14, 14), Color("fffdf6"))
		draw_rect(Rect2(1, 3, 14, 14), VERMELHO if is_hovered() else TINTA, false, 1.5)
		if sim:
			draw_polyline(PackedVector2Array([Vector2(2, 3), Vector2(8, 11), Vector2(15.5, 18)]), CANETA, 2.6, true)
			draw_polyline(PackedVector2Array([Vector2(16, 1), Vector2(8, 10), Vector2(0.5, 17)]), CANETA, 2.6, true)
		draw_string(_f, Vector2(22, 15), Fala.t(txt), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, TINTA)


class Assinatura extends Control:
	## Pé do contrato: a assinatura de quem funda e a marca do selo escolhido.
	var quem := ""
	var casa := ""
	var selo := ""
	var fonte := "GreatVibes"      ## a mesma letra da foto autografada
	var _escala := 1.0
	var _letra: Font
	var _maq: Font

	func _ready() -> void:
		custom_minimum_size.y = 78
		mouse_filter = MOUSE_FILTER_IGNORE
		_letra = load("res://assets/fontes/%s.ttf" % fonte)
		_maq = load("res://assets/fontes/CourierPrime.ttf")

	func bate() -> void:
		if Ui.calmo: return
		var t := create_tween()
		t.tween_method(func(v): _escala = v; queue_redraw(), 1.8, 1.0, 0.16).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)

	func _draw() -> void:
		var w := size.x * 0.56
		var tam := 33
		while tam > 16 and _letra.get_string_size(Fala.t(quem), HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x > w - 12: tam -= 1
		draw_string(_letra, Vector2(8, 46), Fala.t(quem), HORIZONTAL_ALIGNMENT_LEFT, -1, tam, CANETA)
		draw_line(Vector2(0, 55), Vector2(w, 55), TINTA, 1.0)
		var pe := "assina por %s" % casa
		tam = 12
		while tam > 8 and _maq.get_string_size(Fala.t(pe), HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x > w + 16.0: tam -= 1
		draw_string(_maq, Vector2(0, 70), Fala.t(pe), HORIZONTAL_ALIGNMENT_LEFT, -1, tam, CINZA)
		var c := Vector2(size.x * 0.80, 40)
		if selo == "":
			draw_set_transform(c)
			for i in 24: draw_arc(Vector2.ZERO, 34, TAU * i / 24.0, TAU * (i + 0.5) / 24.0, 5, Color(CINZA, 0.6), 1.2, true)
			draw_string(_maq, Vector2(-34, 4), Fala.t("carimbo"), HORIZONTAL_ALIGNMENT_CENTER, 68, 12, CINZA)
			draw_set_transform(Vector2.ZERO)
			return
		var d: Dictionary = Selo.MANIFESTOS[selo]
		var a := Color(Color(d.cor).darkened(0.22), 0.85)
		var n: String = d.nome.to_upper()
		var l := Ui.titulo.get_string_size(Fala.t(n), HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x + 30.0
		draw_set_transform(c, -0.12, Vector2.ONE * _escala)
		draw_rect(Rect2(-l * 0.5, -25, l, 50), a, false, 3.2)
		draw_rect(Rect2(-l * 0.5 + 5, -20, l - 10, 40), a, false, 1.1)
		draw_string(Ui.titulo, Vector2(-l * 0.5, 4), Fala.t(n), HORIZONTAL_ALIGNMENT_CENTER, l, 25, a)
		draw_string(Ui.forte, Vector2(-l * 0.5, 16), Fala.t("SELO DA CASA"), HORIZONTAL_ALIGNMENT_CENTER, l, 9, a)
		draw_set_transform(Vector2.ZERO)
