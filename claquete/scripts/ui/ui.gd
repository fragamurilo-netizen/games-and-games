class_name Ui
extends RefCounted
## Peças visuais comuns, em modo escuro ou claro. A cor forte vem do lugar em que a pessoa está (destaque) e o amarelo
## de letreiro fica só para o comando principal. Tela nenhuma escreve cor de fundo à mão: usa os nomes daqui, ou
## sup("1a2b3c") quando a superfície tem cor própria. Texto passa por legivel(), que garante leitura no modo claro.
## Texto sobre foto, capa ou objeto escuro usa fixa(), porque o que está atrás não muda com o modo.

const ESCURO := Color("1b1014")                ## tinta sobre amarelo e sobre cor clara, igual nos dois modos
const CLARO := Color("fbf4e8")                 ## tinta sobre foto e objeto escuro, igual nos dois modos
const AMARELO := Color("f7b93a")
const VINHO := Color("7a1b2c")
const MODOS := {
	"escuro": {"FUNDO": "140d11", "BARRA": "1b1217", "PAINEL": "231820", "PAINEL2": "31232c", "LINHA": "46333e", "BORDA": "604956", "CAMPO": "0f0a0d", "BOTAO": "38272f", "SOBRE": "4d3843",
		"TINTA": "f9f1e6", "CINZA": "c5b7b3", "APAGADO": "978682", "VINHO2": "f58fa0", "BOM": "63d192", "MEDIO": "f6c356", "RUIM": "ff8a78", "MAR": "17171f", "TERRA": "43363f"},
	"claro": {"FUNDO": "efe6d8", "BARRA": "fffaf2", "PAINEL": "fffaf2", "PAINEL2": "f6ecdd", "LINHA": "e2d4c0", "BORDA": "c6b399", "CAMPO": "fffefb", "BOTAO": "fffdf8", "SOBRE": "f1e1c8",
		"TINTA": "24161b", "CINZA": "5e4e4f", "APAGADO": "7a6866", "VINHO2": "a8263f", "BOM": "157a45", "MEDIO": "8c5a00", "RUIM": "b92c1b", "MAR": "d3e1e8", "TERRA": "b3a896"}}

static var claro := false
static var nitidez := 1.5    ## pontos de imagem por ponto de desenho nos ícones; o celular tem tela mais fina
static var cel := false            ## interface de celular: tela em pé, dedo no lugar do mouse
static var calmo := false          ## menos movimento: sem transições nem retratos que falam
static var FUNDO: Color
static var BARRA: Color        ## barra de cima e menu do lado
static var PAINEL: Color
static var PAINEL2: Color
static var LINHA: Color
static var BORDA: Color
static var CAMPO: Color        ## onde se escreve e o trilho das barras
static var BOTAO: Color
static var SOBRE: Color        ## com o ponteiro em cima
static var TINTA: Color
static var CINZA: Color
static var APAGADO: Color
static var VINHO2: Color
static var BOM: Color
static var MEDIO: Color
static var RUIM: Color
static var MAR: Color          ## mapas
static var TERRA: Color
static var _pronto: bool = modo(false)

static var destaque := AMARELO
static var texto: FontVariation
static var forte: FontVariation
static var titulo: Font
static var miudo: FontVariation          ## caixa alta espaçada, para o nome do grupo e os rótulos pequenos
static var _temas := {false: null, true: null}
static var _ouros := {}
static var _brilho: ShaderMaterial


static func modo(claro_: bool) -> bool:
	claro = claro_
	var c: Dictionary = MODOS["claro" if claro else "escuro"]
	FUNDO = Color(c.FUNDO); BARRA = Color(c.BARRA); PAINEL = Color(c.PAINEL); PAINEL2 = Color(c.PAINEL2); LINHA = Color(c.LINHA); BORDA = Color(c.BORDA)
	CAMPO = Color(c.CAMPO); BOTAO = Color(c.BOTAO); SOBRE = Color(c.SOBRE); TINTA = Color(c.TINTA); CINZA = Color(c.CINZA); APAGADO = Color(c.APAGADO)
	VINHO2 = Color(c.VINHO2); BOM = Color(c.BOM); MEDIO = Color(c.MEDIO); RUIM = Color(c.RUIM); MAR = Color(c.MAR); TERRA = Color(c.TERRA)
	return true


## Monta alguma coisa sempre no modo escuro: noites de gala, películas, painéis que fazem parte da cena.
static func no_escuro(fn: Callable) -> Variant:
	var antes := claro
	if antes: modo(false)
	var r: Variant = fn.call()
	if antes: modo(true)
	return r


static func luz(c: Color) -> float:
	var s := c.srgb_to_linear()
	return 0.2126 * s.r + 0.7152 * s.g + 0.0722 * s.b


## Contraste entre duas cores, de 1 a 21.
static func contraste(a: Color, b: Color) -> float:
	var x := luz(a)
	var y := luz(b)
	return (maxf(x, y) + 0.05) / (minf(x, y) + 0.05)


## No modo claro, escurece a cor do texto até dar para ler sobre fundo claro. O tom continua o mesmo.
static func legivel(c: Color) -> Color:
	if not claro or c.a < 0.05: return c
	var r := c
	for i in 14:
		if luz(r) <= 0.168: break
		r = Color.from_hsv(r.h, minf(1.0, r.s * 1.06 + (0.05 if r.s > 0.08 else 0.0)), r.v * 0.9, r.a)
	return r


## Letra colorida sobre painel, nunca sobre papel: escurece no modo claro e clareia no escuro.
static func sobre_painel(c: Color) -> Color:
	if claro: return legivel(c)
	var r := c
	for i in 14:
		if luz(r) >= 0.24: break
		r = Color.from_hsv(r.h, r.s * 0.93, minf(1.0, r.v * 1.08 + 0.02), r.a)
	return r


## Superfície com cor própria: escura no modo escuro, um tom claro da mesma cor no modo claro.
static func sup(hex: String) -> Color:
	var c := Color(hex)
	return c if not claro else Color.from_hsv(c.h, minf(c.s * 0.22, 0.16), 0.965)


## Texto sobre foto, capa ou objeto escuro: a cor não muda com o modo.
static func fixa(l: Label, cor := CLARO) -> Label:
	l.add_theme_color_override("font_color", cor)
	return l


static func fonte_peso(peso: int) -> FontVariation:
	var f := FontVariation.new()
	f.base_font = load("res://assets/fontes/LibreFranklin.ttf")
	f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): peso}
	return f


## Pegador dos controles deslizantes, desenhado uma vez.
static func _bolinha(miolo := AMARELO, borda := TINTA) -> ImageTexture:
	var n := 30 if cel else 20
	var im := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := Vector2(x + 0.5 - n / 2.0, y + 0.5 - n / 2.0).length()
			im.set_pixel(x, y, Color(miolo if d < n * 0.275 else borda, clampf(n * 0.475 - d, 0, 1)))
	return ImageTexture.create_from_image(im)


static func _caixinha(icone: String) -> ImageTexture:
	var s := "<svg xmlns='http://www.w3.org/2000/svg' width='22' height='22'><rect x='2' y='2' width='18' height='18' rx='4' fill='%s' stroke='%s' stroke-width='1.6'/>%s</svg>" % ([Svg.hexa(CAMPO), Svg.hexa(APAGADO), ""] if icone == "" else ["#f7b93a", "#8a5a12", "<path d='M6.5 11.5 L10 15 L16 7.5' fill='none' stroke='#1b1014' stroke-width='2.6'/>"])
	var im := Image.new()
	im.load_svg_from_string(s, 1.0)
	return ImageTexture.create_from_image(im)


## Relevo do botão principal: placa dourada, desenhada uma vez e esticada pelas bordas.
static func ouro(estado := "normal") -> StyleBoxTexture:
	if not _ouros.has(estado):
		var cores: Array = {"normal": ["#ffe49a", "#f9bd3f", "#e5981a"], "hover": ["#fff2c4", "#ffd061", "#f2ab2c"], "pressed": ["#d98f17", "#eaa62a", "#f3b947"], "disabled": ["#8a7a5c", "#75664a", "#64573f"]}[estado]
		var im := Image.new()
		im.load_svg_from_string("""<svg xmlns='http://www.w3.org/2000/svg' width='64' height='44'><defs><linearGradient id='g' x1='0' y1='0' x2='0' y2='1'><stop offset='0' stop-color='%s'/><stop offset='0.48' stop-color='%s'/><stop offset='1' stop-color='%s'/></linearGradient></defs>
<rect x='1' y='2.500' width='62' height='41' rx='9' fill='#000000' fill-opacity='0.35'/><rect x='1' y='1' width='62' height='40.500' rx='9' fill='#6b4306'/><rect x='2' y='2' width='60' height='38.500' rx='8' fill='url(#g)'/>
<path d='M9 3.200 H55' stroke='#ffffff' stroke-opacity='%s' stroke-width='1.400' stroke-linecap='round'/></svg>""" % (cores + ["0.75" if estado in ["normal", "hover"] else "0.12"]), 2.0)
		im.fix_alpha_edges()
		var tx := ImageTexture.create_from_image(im)
		tx.set_size_override(Vector2i(64, 44))   # guarda o dobro de pontos, mede como se fosse simples
		_ouros[estado] = tx
	var s := StyleBoxTexture.new()
	s.texture = _ouros[estado]
	s.set_texture_margin_all(12)
	s.content_margin_left = 19; s.content_margin_right = 19
	s.content_margin_top = 12 if cel else 9; s.content_margin_bottom = 13 if cel else 10
	return s


## Luz de cima nas peças cheias de uma cor só: barras, etiquetas e selos ganham volume sem virar imagem.
static func brilho() -> ShaderMaterial:
	if _brilho == null:
		_brilho = ShaderMaterial.new()
		_brilho.shader = Shader.new()
		_brilho.shader.code = "shader_type canvas_item; void fragment() { COLOR.rgb = clamp(COLOR.rgb * mix(1.20, 0.84, UV.y) + 0.035 * (1.0 - UV.y), 0.0, 1.0); }"
	return _brilho


## Solta o que o motor de imagem precisa fechar antes de o jogo sair.
static func limpa() -> void:
	_ouros.clear()
	_brilho = null


static func caixa(cor: Color, raio := 4, margem := 0, borda := Color.TRANSPARENT) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = cor
	s.set_corner_radius_all(raio if raio < 4 else raio + 3)
	s.set_content_margin_all(margem)
	if borda.a > 0:
		s.set_border_width_all(1)
		s.border_color = borda
	return s


static func tema() -> Theme:
	if _temas[claro]: return _temas[claro]
	texto = fonte_peso(430)
	forte = fonte_peso(680)
	titulo = load("res://assets/fontes/LeagueGothic.ttf")
	miudo = fonte_peso(760)
	miudo.spacing_glyph = 2
	var t := Theme.new()
	t.default_font = texto
	t.default_font_size = 16
	t.set_color("font_color", "Label", TINTA)
	for tipo in ["Button", "OptionButton", "MenuButton"]:
		t.set_font("font", tipo, forte)
		var n := caixa(BOTAO, 4, 8, BORDA)
		n.border_blend = false
		n.shadow_color = Color(0, 0, 0, 0.28 if not claro else 0.10)
		n.shadow_size = 2
		n.shadow_offset = Vector2(0, 1.5)
		n.content_margin_left = 14; n.content_margin_right = 14
		if cel:
			n.content_margin_top = 11; n.content_margin_bottom = 11
		var h: StyleBoxFlat = n.duplicate(); h.bg_color = SOBRE; h.border_color = Color(AMARELO, 0.75) if not claro else Color("c98a1c")
		var p: StyleBoxFlat = n.duplicate(); p.bg_color = LINHA; p.shadow_size = 0
		var d: StyleBoxFlat = n.duplicate(); d.bg_color = Color(BOTAO, 0.45); d.border_color = LINHA; d.shadow_size = 0
		var foco := caixa(Color.TRANSPARENT, 4, 0, AMARELO); foco.draw_center = false; foco.set_border_width_all(2)
		t.set_stylebox("normal", tipo, n); t.set_stylebox("hover", tipo, h); t.set_stylebox("pressed", tipo, p)
		t.set_stylebox("disabled", tipo, d); t.set_stylebox("focus", tipo, foco)
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			t.set_color(c, tipo, TINTA)
		t.set_color("font_disabled_color", tipo, APAGADO)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(c, "CheckBox", TINTA)
	for e in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		t.set_stylebox(e, "CheckBox", caixa(Color.TRANSPARENT, 4, 8))
	for e in [["unchecked", ""], ["checked", "ok"]]:
		t.set_icon(e[0], "CheckBox", _caixinha(e[1]))
		t.set_icon(e[0] + "_disabled", "CheckBox", _caixinha(e[1]))
	for b in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", b, caixa(Color.TRANSPARENT, 4, 4))
		t.set_stylebox("grabber", b, caixa(BORDA, 4, 4))
		t.set_stylebox("grabber_highlight", b, caixa(APAGADO, 4, 4))
		t.set_stylebox("grabber_pressed", b, caixa(CINZA, 4, 4))
	for i in ["grabber", "grabber_highlight", "grabber_disabled"]:
		t.set_icon(i, "HSlider", _bolinha())
	for tp in ["LineEdit", "TextEdit"]:
		t.set_stylebox("normal", tp, caixa(CAMPO, 4, 13 if cel else 9, BORDA))
		t.set_stylebox("focus", tp, caixa(Color.TRANSPARENT, 4, 13 if cel else 9, AMARELO))
		t.set_color("font_color", tp, TINTA)
		t.set_color("font_placeholder_color", tp, APAGADO)
		t.set_color("caret_color", tp, TINTA)
	t.set_stylebox("panel", "PopupMenu", caixa(PAINEL, 4, 6, BORDA))
	t.set_color("font_color", "PopupMenu", TINTA)
	t.set_color("font_hover_color", "PopupMenu", Color.WHITE)
	t.set_stylebox("hover", "PopupMenu", caixa(SOBRE, 2, 2))
	t.set_stylebox("background", "ProgressBar", caixa(CAMPO, 3))
	t.set_stylebox("fill", "ProgressBar", caixa(AMARELO, 3))
	t.set_constant("separation", "HBoxContainer", 10)
	t.set_constant("separation", "BoxContainer", 10)
	t.set_constant("separation", "VBoxContainer", 8)
	t.set_constant("h_separation", "HFlowContainer", 8)
	t.set_constant("v_separation", "HFlowContainer", 8)
	t.set_constant("h_separation", "GridContainer", 10)
	t.set_constant("v_separation", "GridContainer", 10)
	t.set_stylebox("panel", "TooltipPanel", caixa(PAINEL, 4, 9, BORDA))
	t.set_color("font_color", "TooltipLabel", TINTA)
	for e in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: t.set_color(e, "LinkButton", CINZA if e == "font_color" else TINTA)
	t.set_font_size("font_size", "TooltipLabel", 15)
	if cel:
		t.set_font_size("font_size", "PopupMenu", 17)
		t.set_constant("v_separation", "PopupMenu", 22)
		t.set_constant("item_start_padding", "PopupMenu", 14)
		t.set_constant("item_end_padding", "PopupMenu", 14)
		for b in ["VScrollBar", "HScrollBar"]:      # com o dedo a barra só mostra onde a pessoa está
			t.set_stylebox("scroll", b, caixa(Color.TRANSPARENT, 2, 1))
			for e in ["grabber", "grabber_highlight", "grabber_pressed"]: t.set_stylebox(e, b, caixa(Color(APAGADO, 0.55), 2, 1))
	t.set_stylebox("slider", "HSlider", caixa(CAMPO, 3, 3))
	t.set_stylebox("grabber_area", "HSlider", caixa(Color("c2941a"), 3, 3))
	t.set_stylebox("grabber_area_highlight", "HSlider", caixa(AMARELO, 3, 3))
	_temas[claro] = t
	return t


# ---------------------------------------------------------------- texto

## No celular não há mouse: "clique" vira "toque".
static func de_dedo(t: String) -> String:
	for i in range(12, 0, -1): t = t.replace("  ·  F%d" % i, "").replace(" · F%d" % i, "")
	return t.replace("Clique", "Toque").replace("clique", "toque").replace("Clicar", "Tocar").replace("clicar", "tocar") if t.containsn("cli") else t


static func rot(txt: String, tam := 16, cor := TINTA, negrito := false, quebra := false) -> Label:
	var l := Label.new()
	l.text = de_dedo(txt) if cel else txt
	l.add_theme_font_size_override("font_size", tam + (1 if tam <= 13 else 0))
	l.add_theme_color_override("font_color", legivel(cor))
	if negrito:
		l.add_theme_font_override("font", forte)
	if quebra:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.custom_minimum_size.x = 60
	return l


static func tit(txt: String, tam := 38, cor := TINTA) -> Label:
	var l := rot(txt, tam, cor)
	l.add_theme_font_override("font", titulo)
	return l


## Nome da etapa ou rótulo pequeno em caixa alta espaçada.
static func sobretitulo(txt: String, cor := CINZA, tam := 13) -> Label:
	var l := rot(txt.to_upper(), tam, sobre_painel(cor))
	l.add_theme_font_override("font", miudo)
	return l


## Sombra macia para texto que fica direto sobre o cenário.
static func sombreia(l: Label) -> Label:
	l.add_theme_color_override("font_shadow_color", Color(1.0, 0.97, 0.92, 0.75) if claro else Color(0.04, 0.01, 0.02, 0.62))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 1 if claro else 2)
	l.add_theme_constant_override("shadow_outline_size", 5)
	return l


static func corta(l: Label) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_OFF      # com quebra e corte juntos o motor dá altura zero
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


static func ao_lado(l: Label, onde := HORIZONTAL_ALIGNMENT_RIGHT) -> Label:
	l.horizontal_alignment = onde
	return l


static func larg(c: Control, w: float) -> Control:
	c.custom_minimum_size.x = w
	return c


## Rótulo pequeno em cima e valor embaixo.
static func dado(rotulo: String, valor: String, cor := TINTA, tam := 18, largura := 0.0) -> VBoxContainer:
	var c := coluna([rot(rotulo, 13, CINZA), rot(valor, tam, cor, true)], -2)
	c.custom_minimum_size.x = largura
	return c


# ---------------------------------------------------------------- comandos

static func bot(txt: String, acao: Callable, principal := false) -> Button:
	var b := Button.new()
	b.text = de_dedo(txt) if cel else txt
	if acao.is_valid(): b.pressed.connect(acao)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if principal:
		for e in ["normal", "hover", "pressed", "disabled"]: b.add_theme_stylebox_override(e, ouro(e))
		b.add_theme_color_override("font_disabled_color", Color(ESCURO, 0.7))
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(c, ESCURO)
	return b


## Comando principal da tela: no celular vai para o pé preso da página ou da folha; no computador fica onde está.
## Peça já desenhada para o celular: o encaixe não mexe nela.
static func como_esta(c: Control) -> Control:
	if cel: c.set_meta("cel_fixo", true)
	return c


static func pe(c: Control) -> Control:
	if cel: c.set_meta("cel_pe", true)
	return c


static func bot_ic(icone: String, acao: Callable, dica := "", tam := 20, txt := "") -> Button:
	var b := bot(txt, acao)
	b.icon = Icone.tex(icone, tam, TINTA)
	b.add_theme_constant_override("icon_max_width", tam)
	b.tooltip_text = dica
	if txt == "":
		for e in ["normal", "hover", "pressed", "disabled"]:
			var s: StyleBoxFlat = tema().get_stylebox(e, "Button").duplicate()
			s.set_content_margin_all(12 if cel else 8)
			b.add_theme_stylebox_override(e, s)
	return b


## Escolha entre poucas opções, sempre à vista. itens: [texto, ...] ou [[valor, texto], ...]. Com quebra, desce de linha.
static func escolha(itens: Array, atual: Variant, acao: Callable, tam := 15, quebra := false) -> Container:
	var h: Container = fluxo([], 6 if cel else 4) if quebra or cel else linha([], 4)
	for i in itens.size():
		var v: Variant = itens[i][0] if itens[i] is Array else i
		var t: String = itens[i][1] if itens[i] is Array else itens[i]
		var b := bot(t, func():
			for x in h.get_children(): marca(x, x.get_meta("valor") == v)
			acao.call(v))
		b.set_meta("valor", v)
		b.add_theme_font_size_override("font_size", tam)
		marca(b, v == atual)
		h.add_child(b)
	if cel: h.set_meta("cel_soma", true)
	return h


## Guias de uma tela: texto grande, a aberta sublinhada na cor do lugar. itens: [[valor, texto], ...]
static func guias(itens: Array, atual: Variant, acao: Callable) -> Control:
	if cel: return Fichas.nova(itens, atual, acao)
	var h := linha([], 2)
	for x in itens:
		var sim: bool = x[0] == atual
		var b := bot(x[1], acao.bind(x[0]))
		b.set_meta("valor", x[0])
		b.add_theme_font_size_override("font_size", 16)
		for e in ["normal", "hover", "pressed"]:
			var s := caixa(Color(PAINEL if claro else destaque.darkened(0.55), 0.9 if claro else 0.62) if sim else (Color(BARRA, 0.66) if e == "normal" else Color(SOBRE, 0.92)), 5, 7)
			s.content_margin_left = 15; s.content_margin_right = 15
			s.corner_radius_bottom_left = 0; s.corner_radius_bottom_right = 0
			s.border_width_bottom = 3
			s.border_color = destaque if sim else Color(destaque, 0.0 if e == "normal" else 0.4)
			b.add_theme_stylebox_override(e, s)
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(k, TINTA if sim or k != "font_color" else CINZA.lerp(TINTA, 0.35))
		if sim: b.add_theme_font_override("font", forte)
		h.add_child(b)
	return h


static func marca(b: Button, sim: bool) -> void:
	for e in ["normal", "hover", "pressed"]:
		var s := caixa(destaque if sim else BOTAO, 4, 6, destaque.lightened(0.2) if sim else BORDA)
		if e == "hover" and not sim: s.bg_color = SOBRE
		s.content_margin_left = 12; s.content_margin_right = 12
		if cel:
			s.content_margin_top = 10; s.content_margin_bottom = 10
		b.add_theme_stylebox_override(e, s)
	var c := (ESCURO if destaque.get_luminance() > 0.4 else Color.WHITE) if sim else TINTA
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, c)


static func opcoes(itens: Array, atual: int, acao: Callable) -> OptionButton:
	var o := OptionButton.new()
	for i in itens: o.add_item(i)
	o.select(atual)
	o.item_selected.connect(acao)
	return o


static func desliza(valor: float, minimo: float, maximo: float, passo: float, acao: Callable) -> HSlider:
	var s := HSlider.new()
	s.min_value = minimo; s.max_value = maximo; s.step = passo; s.value = valor
	cresce(s)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.custom_minimum_size = Vector2(90, 40 if cel else 0)
	s.value_changed.connect(acao)
	return s


# ---------------------------------------------------------------- arranjo

## No celular a linha pode virar coluna quando não cabe (Cel.cabe), e HBoxContainer não deixa mudar de direção.
static func linha(filhos := [], sep := 10) -> BoxContainer:
	var h: BoxContainer = BoxContainer.new() if cel else HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	for f in filhos: h.add_child(f)
	return h


static func coluna(filhos := [], sep := 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	for f in filhos: v.add_child(f)
	return v


static func fluxo(filhos := [], sep := 10) -> HFlowContainer:
	var h := HFlowContainer.new()
	h.add_theme_constant_override("h_separation", sep)
	h.add_theme_constant_override("v_separation", sep)
	for f in filhos: h.add_child(f)
	return h


static func grade(colunas: int, filhos := [], sep := 10) -> GridContainer:
	var g := GridContainer.new()
	g.columns = colunas
	g.add_theme_constant_override("h_separation", sep)
	g.add_theme_constant_override("v_separation", sep)
	for f in filhos: g.add_child(f)
	return g


static func cresce(c: Control, fator := 1.0) -> Control:
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_stretch_ratio = fator
	return c


static func enche(c: Control, fator := 1.0) -> Control:
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_stretch_ratio = fator
	return c


static func margem(filho: Control, l := 10, t := -1, r := -1, b := -1) -> MarginContainer:
	var m := MarginContainer.new()
	for x in [["left", l], ["top", l if t < 0 else t], ["right", l if r < 0 else r], ["bottom", l if b < 0 else b]]:
		m.add_theme_constant_override("margin_" + x[0], x[1])
	m.add_child(filho)
	return m


static func painel(filho: Control, margem_ := 16, cor := PAINEL) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", caixa(cor, 6, margem_, moldura()))
	if vidrado(cor): p.material = Telao.vidro()
	p.add_child(filho)
	return p


## Papel e cartão não deixam passar luz: só os painéis da cor do modo viram vidro.
static func vidrado(c: Color) -> bool:
	return c.a > 0.5 and (c in [PAINEL, PAINEL2, BARRA] if claro else luz(c) < 0.045)


## Contorno discreto dos painéis: luz sobre o escuro, linha de papel no claro.
static func moldura() -> Color:
	return LINHA if claro else Color(1.0, 0.93, 0.85, 0.075)


static func rola(filho: Control) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	enche(s)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_right", 0 if cel else 14)
	cresce(m)
	cresce(filho)
	m.add_child(filho)
	s.add_child(m)
	return s


static func separador() -> ColorRect:
	var c := ColorRect.new()
	c.color = LINHA
	c.custom_minimum_size.y = 1
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func espaco(alt := 0.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = alt
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func limpar(c: Node) -> void:
	for f in c.get_children():
		c.remove_child(f)
		f.queue_free()


# ---------------------------------------------------------------- números

static func cor_nota(v: float) -> Color:
	return BOM if v >= 70 else (MEDIO if v >= 50 else RUIM)


static func barra(v: float, cor := Color.TRANSPARENT, alt := 8.0) -> ProgressBar:
	var b := ProgressBar.new()
	b.value = v
	b.show_percentage = false
	b.custom_minimum_size = Vector2(50, alt)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_stylebox_override("fill", caixa(cor_nota(v) if cor.a == 0 else cor, 3))
	b.material = brilho()
	cresce(b)
	return b


static func medidor(nome: String, v: float, largura := 150) -> BoxContainer:
	var n := rot(nome, 15, CINZA)
	n.custom_minimum_size.x = largura
	var num := rot(str(int(round(v))), 15, TINTA, true)
	num.custom_minimum_size.x = 26
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return linha([n, barra(v), num])


## Nota em destaque: quadrado com a cor da faixa.
static func selo(v: float, tam := 40, vazio := false) -> PanelContainer:
	var c := cor_nota(v)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", caixa((c.lerp(Color.WHITE, 0.84) if claro else c.darkened(0.62)) if not vazio else PAINEL2, 6, 0, c if not vazio else LINHA))
	p.material = brilho()
	p.custom_minimum_size = Vector2(tam, tam)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var l := tit("?" if vazio else str(int(round(v))), int(tam * 0.72), c.lightened(0.25) if not vazio else CINZA)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


static func etiqueta(txt: String, cor := PAINEL2, tinta := TINTA, tam := 13) -> PanelContainer:
	var s := caixa(cor, 3, 3)
	s.content_margin_left = 8; s.content_margin_right = 8
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", s)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := rot(txt, tam, tinta, true)
	if cor.a > 0.5:   # a letra segue o fundo da etiqueta, não o da tela
		var t := tinta if contraste(tinta, cor) >= 4.0 else legivel(tinta)
		fixa(l, t if contraste(t, cor) >= 4.0 else (ESCURO if luz(cor) > 0.2 else CLARO))
	p.add_child(l)
	return p


static func sinal(v: float, sufixo := "") -> String:
	return ("+" if v > 0 else "") + ("%.1f" % v).replace(".", ",").trim_suffix(",0") + sufixo


# ---------------------------------------------------------------- clique

## Linha inteira clicável, com fundo no passar do mouse. O conteúdo não captura o clique.
## Etiquetas curtas do que ajuda e do que atrapalha: [[texto, é bom, frase inteira], …].
static func efeitos(lista: Array, tam := 12, sep := 4) -> HFlowContainer:
	var f := fluxo([], sep)
	for x in lista:
		var cor: Color = BOM if x[1] else RUIM
		var s := caixa(Color(cor, 0.16), 3, 1)
		s.content_margin_left = 6; s.content_margin_right = 6
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", s)
		p.add_child(rot(x[0], tam, sobre_painel(cor), true))
		if x.size() > 2: p.tooltip_text = x[2]
		f.add_child(p)
	return f


static func clicavel(filho: Control, acao: Callable, marcado := false, margem_ := 7, base := Color.TRANSPARENT) -> PanelContainer:
	var p := PanelContainer.new()
	var normal := caixa(Color(destaque, 0.22) if marcado else base, 4, margem_, Color(destaque, 0.8) if marcado else Color.TRANSPARENT)
	var sobre := caixa(Color(destaque, 0.3) if marcado else SOBRE, 4, margem_, Color(destaque, 0.8) if marcado else Color.TRANSPARENT)
	p.add_theme_stylebox_override("panel", normal)
	if not marcado and vidrado(base): p.material = Telao.vidro()
	p.add_child(filho)
	p.focus_mode = Control.FOCUS_ALL
	p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if cel: Cel.aperta(p, normal, sobre)
	else:
		p.mouse_entered.connect(func(): p.add_theme_stylebox_override("panel", sobre))
		p.mouse_exited.connect(func(): p.add_theme_stylebox_override("panel", normal))
	p.focus_entered.connect(func(): p.add_theme_stylebox_override("panel", caixa(sobre.bg_color, 4, margem_, AMARELO)))
	p.focus_exited.connect(func(): p.add_theme_stylebox_override("panel", normal))
	p.gui_input.connect(func(e):
		if Ui.tocou(e) or e.is_action_pressed("ui_accept"):
			p.accept_event()
			acao.call())
	p.set_meta("acao", acao)
	_soltar(filho)
	return p


## O toque de quem joga: no computador vale ao apertar; no celular, ao soltar, e só se o dedo não andou nem ficou segurando.
static var _dedo := Vector2.ZERO
static func tocou(e: InputEvent) -> bool:
	if not e is InputEventMouseButton or e.button_index != MOUSE_BUTTON_LEFT: return false
	if not cel: return e.pressed
	if e.pressed:
		_dedo = e.global_position
		return false
	return _dedo.distance_to(e.global_position) < Cel.FOLGA and not Cel.segurou


static func _soltar(c: Node) -> void:
	if c is Control and not c is BaseButton:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for f in c.get_children(): _soltar(f)


## Faixa diagonal da claquete: a assinatura visual do jogo, no alto de cada lugar.
static func faixa(cor: Color, alt := 14.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = alt
	c.clip_contents = true
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		c.draw_rect(Rect2(Vector2.ZERO, c.size), ESCURO)
		var l := 46.0
		var x := -l * 2.0
		while x < c.size.x + l:
			c.draw_colored_polygon(PackedVector2Array([Vector2(x + alt * 1.1, 0), Vector2(x + alt * 1.1 + l * 0.5, 0), Vector2(x + l * 0.5, alt), Vector2(x, alt)]), cor)
			x += l)
	return c
