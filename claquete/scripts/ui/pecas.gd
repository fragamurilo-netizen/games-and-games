class_name Pecas
extends RefCounted
## Peças compostas que se repetem nas telas: gente, obras, fama em estrelas, folha de roteiro, números grandes.

const PAPEL := Color("f1e8d3")
const TINTA_PAPEL := Color("2a241c")
const CINZA_PAPEL := Color("776b57")


static func cor_genero(g: String) -> Color:
	return Color(Banco.generos[g].cor) if Banco.generos.has(g) else Ui.CINZA


static func generos(o: Dictionary) -> String:
	return Banco.genero(o.genero) + (" e " + Banco.genero(o.genero2).to_lower() if o.get("genero2", "") != "" else "")


static func tarja(g: String, tam := 13) -> PanelContainer:
	var c := cor_genero(g)
	return Ui.etiqueta(Banco.genero(g), c.darkened(0.45), c.lightened(0.55), tam)


## Fama de 0 a 100 em cinco estrelas.
static func estrelas(v: float, tam := 14.0, cor := Ui.AMARELO) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(tam * 5.0 + 4.0, tam)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	c.tooltip_text = "Fama: %d de 100" % int(round(v))
	c.draw.connect(func():
		var cheia := Icone.tex("estrela", int(tam * 1.5), cor)
		var vaga := Icone.tex("estrela", int(tam * 1.5), Ui.BORDA)
		for i in 5:
			var r := Rect2(i * (tam + 1.0), 0, tam, tam)
			c.draw_texture_rect(vaga, r, false)
			var k := clampf(v / 20.0 - i, 0.0, 1.0)
			if k > 0.04 and cheia.get_width() > 8: c.draw_texture_rect_region(cheia, Rect2(r.position, Vector2(tam * k, tam)), Rect2(0, 0, cheia.get_width() * k, cheia.get_height())))
	return c


## Linha clicável com foto, nome, bandeira e um texto.
static func pessoa(m: Mundo, id: String, jogo, sub := "", direita: Control = null, tam := 44.0, marcado := false, acao := Callable()) -> Control:
	var p := m.pessoa(id)
	if p.is_empty(): return Ui.espaco()
	var t := Ui.coluna([Ui.linha([Bandeira.no(p.pais, 11), Ui.corta(Ui.rot(p.nome, 15, Ui.TINTA, true))], 6)], 0)
	if sub != "": t.add_child(Ui.corta(Ui.rot(sub, 13, Ui.CINZA)))
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Ui.cresce(t)
	var l := Ui.linha([Retrato.novo(m, id, tam, tam * 1.18), t], 10)
	if direita: l.add_child(direita)
	return Ui.clicavel(l, acao if acao.is_valid() else jogo.abrir_pessoa.bind(id), marcado, 5)


## Cartão de elenco: foto grande com o nome sobre ela.
const CARTAO := 1.4   ## altura do cartão de elenco para cada unidade de largura


static func cartao(m: Mundo, id: String, acao: Callable, op := {}) -> Control:
	var p := m.pessoa(id)
	var w: float = op.get("w", 148.0)
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, w * CARTAO)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var r := Retrato.novo(m, id, w, w * CARTAO, {"quadro": "cartao"})
	r.custom_minimum_size = Vector2.ZERO
	c.add_child(r)
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var veu := TextureRect.new()
	veu.texture = _veu()
	veu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.add_child(veu)
	var pe := Ui.coluna([], 0)
	var nome := Ui.fixa(Ui.tit(p.nome, 23 if String(p.nome).length() < 20 else 19))
	nome.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nome.add_theme_constant_override("line_spacing", -5)
	pe.add_child(nome)
	var foi: bool = int(p.get("morte", 0)) > 0 and m.ano() >= int(p.morte)
	var vida := "%d a %d" % [p.nasc, p.morte] if foi else "%d anos" % Elenco.idade(m, id)
	pe.add_child(Ui.linha(([] if foi else [estrelas(m.fama(id), 11 if w >= 124 else 8)]) + [Ui.fixa(Ui.rot(vida, 12 if w >= 124 else 11), Color("d5dbe4"))], 6 if w >= 124 else 4))
	if op.has("sub"): pe.add_child(Ui.fixa(Ui.corta(Ui.rot(op.sub, 12)), Color("d5dbe4")))
	pe.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	pe.offset_left = 8; pe.offset_right = -6; pe.offset_bottom = -6
	pe.grow_vertical = Control.GROW_DIRECTION_BEGIN
	c.add_child(pe)
	var b := Bandeira.no(p.pais, 13)
	b.position = Vector2(7, 7)
	c.add_child(b)
	if op.has("nota"):
		var s := Ui.selo(op.nota, 32)
		s.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		s.offset_left = -38; s.offset_right = -6; s.offset_top = 6; s.offset_bottom = 38
		c.add_child(s)
	return Ui.clicavel(c, acao, op.get("marcado", false), 3, Ui.BOTAO)


## Fila de cartões que ocupa a largura toda: cabe mais um ou todos crescem um pouco.
static func enche_fila(g: HFlowContainer, base := 148.0) -> void:
	var sep := g.get_theme_constant("h_separation")
	var antes := [0.0]
	g.resized.connect(func():
		if absf(g.size.x - antes[0]) < 1.0: return
		antes[0] = g.size.x
		var n := maxi(1, int((g.size.x + sep) / (base + 6.0 + sep)))
		var w := floorf((g.size.x + sep) / n - sep - 6.0)
		for x in g.get_children():
			var c: Control = x.get_child(0)
			c.custom_minimum_size = Vector2(w, w * CARTAO))


static var _g: GradientTexture2D
static func _veu() -> GradientTexture2D:
	if _g == null:
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0.02, 0.03, 0.05, 0.12), Color(0.02, 0.03, 0.05, 0.9)])
		g.offsets = PackedFloat32Array([0.0, 0.52, 1.0])
		_g = GradientTexture2D.new()
		_g.gradient = g
		_g.fill_to = Vector2(0, 1)
		_g.width = 8
		_g.height = 128
	return _g


## Linha clicável de filme ou série com o cartaz.
static func obra(m: Mundo, o: Dictionary, jogo, sub := "", direita: Control = null, larg := 34.0, acao := Callable()) -> Control:
	var t := Ui.coluna([Ui.corta(Ui.rot(o.titulo, 15, Ui.TINTA if not o.get("meu", false) else Ui.AMARELO, true)), Ui.corta(Ui.rot(sub if sub != "" else "%d, %s" % [o.ano, Banco.genero(o.genero).to_lower()], 13, Ui.CINZA))], 0)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Ui.cresce(t)
	var l := Ui.linha([Poster.novo(m, o, larg), t], 10)
	if direita: l.add_child(direita)
	return Ui.clicavel(l, acao if acao.is_valid() else jogo.abrir_obra.bind(o.id), false, 4)


## Número grande com rótulo embaixo.
static func numero(valor: String, rotulo: String, cor := Ui.TINTA, tam := 40) -> VBoxContainer:
	var c := Ui.coluna([Ui.tit(valor, mini(tam, 38) if Ui.cel else tam, cor), Ui.rot(rotulo, 13, Ui.CINZA)], -6)
	if Ui.cel: c.set_meta("cel_num", true)
	return c


# ---------------------------------------------------------------- papel

## Folha de papel com sombra, para roteiros, contratos e bilhetes.
static func folha(filho: Control, margem := 22, cor := PAPEL) -> PanelContainer:
	var p := PanelContainer.new()
	var s := Ui.caixa(cor, 2, margem)
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_size = 7
	s.shadow_offset = Vector2(2, 4)
	p.add_theme_stylebox_override("panel", s)
	p.add_child(filho)
	return p


## Pintura pronta de assets/telao enchendo o espaço de quem a recebe.
static func arte(nome: String, cobre := false) -> TextureRect:
	var t := TextureRect.new()
	t.texture = Telao.pintura(nome, true)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if cobre else TextureRect.STRETCH_SCALE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.set_anchors_preset(Control.PRESET_FULL_RECT)
	return t


## Objeto pintado com o conteúdo na parte de escrever (dentro: em partes da pintura, de 0 a 1).
static func pintado(nome: String, dentro: Rect2, conteudo: Control) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(arte(nome))
	c.add_child(conteudo)
	conteudo.anchor_left = dentro.position.x
	conteudo.anchor_top = dentro.position.y
	conteudo.anchor_right = dentro.end.x
	conteudo.anchor_bottom = dentro.end.y
	return c


## Fio fino de separação no papel.
static func linha_fina() -> ColorRect:
	var f := ColorRect.new()
	f.color = Color(TINTA_PAPEL, 0.25)
	f.custom_minimum_size.y = 1
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return f


## Linha clicável sobre papel: o mouse passa o marca-texto.
static func linha_papel(filho: Control, acao: Callable, dica := "") -> PanelContainer:
	var p := PanelContainer.new()
	var normal := Ui.caixa(Color.TRANSPARENT, 2, 4)
	var sobre := Ui.caixa(Color("e8cf86", 0.6), 2, 4)
	p.add_theme_stylebox_override("panel", normal)
	p.add_child(filho)
	Ui._soltar(filho)
	p.focus_mode = Control.FOCUS_ALL
	p.tooltip_text = dica
	p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for x in [["mouse_entered", sobre], ["mouse_exited", normal], ["focus_entered", sobre], ["focus_exited", normal]]: p.connect(x[0], func(): p.add_theme_stylebox_override("panel", x[1]))
	p.gui_input.connect(func(e):
		if Ui.tocou(e) or e.is_action_pressed("ui_accept"):
			p.accept_event()
			acao.call())
	p.set_meta("acao", acao)
	return p


static func maquina(txt: String, tam := 15, cor := TINTA_PAPEL, quebra := true) -> Label:
	var l := Ui.rot(txt, tam, cor, false, quebra)
	l.add_theme_font_override("font", load("res://assets/fontes/CourierPrime.ttf"))
	return l


static func maquina_forte(txt: String, tam := 15, cor := TINTA_PAPEL, quebra := false) -> Label:
	var l := maquina(txt, tam, cor, quebra)
	l.add_theme_font_override("font", load("res://assets/fontes/CourierPrimeBold.ttf"))
	return l


static func fonte(l: Label, arq: String) -> Label:
	l.add_theme_font_override("font", load("res://assets/fontes/%s.ttf" % arq))
	return l


## Medidor de papel: nome, barra e faixa de erro da leitura.
static func leitura(nome: String, v: float, margem: float, larg := 118.0) -> Control:
	var b := Control.new()
	b.custom_minimum_size = Vector2(60, 14)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Ui.cresce(b)
	b.tooltip_text = "Entre %d e %d" % [maxf(1, v - margem), minf(99, v + margem)]
	b.draw.connect(func():
		var w := b.size.x
		b.draw_rect(Rect2(0, 4, w, 6), Color(0, 0, 0, 0.13))
		b.draw_rect(Rect2(w * maxf(0, v - margem) / 100.0, 4, w * (minf(100, v + margem) - maxf(0, v - margem)) / 100.0, 6), Color(0, 0, 0, 0.2))
		b.draw_rect(Rect2(0, 4, w * v / 100.0, 6), Color(Ui.cor_nota(v).darkened(0.42), 0.9))
		b.draw_rect(Rect2(w * v / 100.0 - 1.5, 1, 3, 12), TINTA_PAPEL))
	return Ui.linha([Ui.larg(maquina(nome, 14, CINZA_PAPEL, false), larg), b, Ui.larg(Ui.ao_lado(maquina_forte(str(int(v)), 15)), 24)], 8)


## Botão de papel: fundo creme, para usar sobre folhas.
static func bot_papel(txt: String, acao: Callable) -> Button:
	var b := Ui.bot(txt, acao)
	for e in [["normal", Color("e2d5b6")], ["hover", Color("d6c69f")], ["pressed", Color("c9b78c")], ["disabled", Color("e8dfca")]]:
		var s := Ui.caixa(e[1], 3, 7, Color("a8976f"))
		s.content_margin_left = 12; s.content_margin_right = 12
		b.add_theme_stylebox_override(e[0], s)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(c, TINTA_PAPEL)
	b.add_theme_color_override("font_disabled_color", Color("a1947a"))
	return b


## Deslizador com nome, valor à vista e retorno só quando a pessoa solta.
static func ajuste(nome: String, valor: float, a: float, b: float, passo: float, fmt: Callable, mudou: Callable, soltou := Callable(), larg := 150.0) -> Control:
	var num := Ui.larg(Ui.ao_lado(Ui.rot(fmt.call(valor), 15, Ui.TINTA, true)), 104)
	var s := Ui.desliza(valor, a, b, passo, func(v):
		num.text = fmt.call(v)
		mudou.call(v))
	if soltou.is_valid(): s.drag_ended.connect(func(m): if m: soltou.call())
	return Ui.linha([Ui.larg(Ui.rot(nome, 15, Ui.CINZA), larg), s, num], 10)


static func corpo_icone(ic: String, txt: String, cor := Ui.CINZA, tam := 14) -> BoxContainer:
	return Ui.linha([Icone.no(ic, tam + 2, cor), Ui.rot(txt, tam, cor)], 6)
