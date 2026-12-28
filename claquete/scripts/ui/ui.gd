class_name Ui
extends RefCounted
## Peças visuais comuns. Fundo escuro de sala de cinema; a cor forte vem do lugar em que a pessoa está (destaque)
## e o amarelo de letreiro fica só para o comando principal.

const FUNDO := Color("11141b")
const PAINEL := Color("1a1f2a")
const PAINEL2 := Color("242b39")
const LINHA := Color("343d4e")
const TINTA := Color("eef0f3")
const ESCURO := Color("11141b")
const CINZA := Color("a3aebd")
const APAGADO := Color("6d7888")
const AMARELO := Color("f5b700")
const VINHO := Color("6b1a2b")
const VINHO2 := Color("f08a9b")
const BOM := Color("62cf8f")
const MEDIO := Color("f0c04a")
const RUIM := Color("ff8375")

static var destaque := AMARELO
static var texto: FontVariation
static var forte: FontVariation
static var titulo: Font
static var _tema: Theme


static func fonte_peso(peso: int) -> FontVariation:
	var f := FontVariation.new()
	f.base_font = load("res://assets/fontes/LibreFranklin.ttf")
	f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): peso}
	return f


## Pegador dos controles deslizantes, desenhado uma vez.
static func _bolinha() -> ImageTexture:
	var n := 20
	var im := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := Vector2(x + 0.5 - n / 2.0, y + 0.5 - n / 2.0).length()
			im.set_pixel(x, y, Color(AMARELO if d < 5.5 else TINTA, clampf(9.5 - d, 0, 1)))
	return ImageTexture.create_from_image(im)


static func _caixinha(icone: String) -> ImageTexture:
	var s := "<svg xmlns='http://www.w3.org/2000/svg' width='22' height='22'><rect x='2' y='2' width='18' height='18' rx='4' fill='%s' stroke='#7b89a3' stroke-width='1.6'/>%s</svg>" % (["#0d1016", ""] if icone == "" else ["#f7b500", "<path d='M6.5 11.5 L10 15 L16 7.5' fill='none' stroke='#14161c' stroke-width='2.6'/>"])
	var im := Image.new()
	im.load_svg_from_string(s, 1.0)
	return ImageTexture.create_from_image(im)


static func caixa(cor: Color, raio := 4, margem := 0, borda := Color.TRANSPARENT) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = cor
	s.set_corner_radius_all(raio)
	s.set_content_margin_all(margem)
	if borda.a > 0:
		s.set_border_width_all(1)
		s.border_color = borda
	return s


static func tema() -> Theme:
	if _tema:
		return _tema
	texto = fonte_peso(430)
	forte = fonte_peso(680)
	titulo = load("res://assets/fontes/LeagueGothic.ttf")
	var t := Theme.new()
	t.default_font = texto
	t.default_font_size = 16
	t.set_color("font_color", "Label", TINTA)
	for tipo in ["Button", "OptionButton", "MenuButton"]:
		t.set_font("font", tipo, forte)
		var n := caixa(Color("2b3343"), 4, 8, Color("48536a"))
		n.content_margin_left = 14; n.content_margin_right = 14
		var h: StyleBoxFlat = n.duplicate(); h.bg_color = Color("38435a"); h.border_color = Color("7b89a3")
		var p: StyleBoxFlat = n.duplicate(); p.bg_color = Color("1f2633")
		var d: StyleBoxFlat = n.duplicate(); d.bg_color = Color("1e2430"); d.border_color = Color("2c3443")
		var foco := caixa(Color.TRANSPARENT, 4, 0, AMARELO); foco.draw_center = false; foco.set_border_width_all(2)
		t.set_stylebox("normal", tipo, n); t.set_stylebox("hover", tipo, h); t.set_stylebox("pressed", tipo, p)
		t.set_stylebox("disabled", tipo, d); t.set_stylebox("focus", tipo, foco)
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			t.set_color(c, tipo, TINTA)
		t.set_color("font_disabled_color", tipo, Color("7d8899"))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(c, "CheckBox", TINTA)
	for e in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		t.set_stylebox(e, "CheckBox", caixa(Color.TRANSPARENT, 4, 8))
	for e in [["unchecked", ""], ["checked", "ok"]]:
		t.set_icon(e[0], "CheckBox", _caixinha(e[1]))
		t.set_icon(e[0] + "_disabled", "CheckBox", _caixinha(e[1]))
	for b in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", b, caixa(Color.TRANSPARENT, 4, 4))
		t.set_stylebox("grabber", b, caixa(Color("414c60"), 4, 4))
		t.set_stylebox("grabber_highlight", b, caixa(Color("64728c"), 4, 4))
		t.set_stylebox("grabber_pressed", b, caixa(Color("8494b0"), 4, 4))
	for i in ["grabber", "grabber_highlight", "grabber_disabled"]:
		t.set_icon(i, "HSlider", _bolinha())
	for tp in ["LineEdit", "TextEdit"]:
		t.set_stylebox("normal", tp, caixa(Color("0d1016"), 4, 9, Color("48536a")))
		t.set_stylebox("focus", tp, caixa(Color.TRANSPARENT, 4, 9, AMARELO))
		t.set_color("font_color", tp, TINTA)
		t.set_color("font_placeholder_color", tp, Color("8590a1"))
		t.set_color("caret_color", tp, TINTA)
	t.set_stylebox("panel", "PopupMenu", caixa(Color("202735"), 4, 6, Color("48536a")))
	t.set_color("font_color", "PopupMenu", TINTA)
	t.set_color("font_hover_color", "PopupMenu", Color.WHITE)
	t.set_stylebox("hover", "PopupMenu", caixa(Color("38435a"), 2, 2))
	t.set_stylebox("background", "ProgressBar", caixa(Color("0d1016"), 3))
	t.set_stylebox("fill", "ProgressBar", caixa(AMARELO, 3))
	t.set_constant("separation", "HBoxContainer", 10)
	t.set_constant("separation", "VBoxContainer", 8)
	t.set_constant("h_separation", "HFlowContainer", 8)
	t.set_constant("v_separation", "HFlowContainer", 8)
	t.set_constant("h_separation", "GridContainer", 10)
	t.set_constant("v_separation", "GridContainer", 10)
	t.set_stylebox("panel", "TooltipPanel", caixa(Color("05070a"), 4, 9, Color("48536a")))
	t.set_color("font_color", "TooltipLabel", TINTA)
	t.set_font_size("font_size", "TooltipLabel", 15)
	t.set_stylebox("slider", "HSlider", caixa(Color("0d1016"), 3, 3))
	t.set_stylebox("grabber_area", "HSlider", caixa(Color("c2941a"), 3, 3))
	t.set_stylebox("grabber_area_highlight", "HSlider", caixa(AMARELO, 3, 3))
	_tema = t
	return t


# ---------------------------------------------------------------- texto

static func rot(txt: String, tam := 16, cor := TINTA, negrito := false, quebra := false) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", cor)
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


static func corta(l: Label) -> Label:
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
	b.text = txt
	b.pressed.connect(acao)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if principal:
		for e in [["normal", AMARELO], ["hover", Color("ffcf45")], ["pressed", Color("dba400")]]:
			var s := caixa(e[1], 4, 9)
			s.content_margin_left = 18; s.content_margin_right = 18
			b.add_theme_stylebox_override(e[0], s)
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(c, ESCURO)
	return b


static func bot_ic(icone: String, acao: Callable, dica := "", tam := 20, txt := "") -> Button:
	var b := bot(txt, acao)
	b.icon = Icone.tex(icone, tam, TINTA)
	b.add_theme_constant_override("icon_max_width", tam)
	b.tooltip_text = dica
	if txt == "":
		for e in ["normal", "hover", "pressed", "disabled"]:
			var s: StyleBoxFlat = tema().get_stylebox(e, "Button").duplicate()
			s.set_content_margin_all(8)
			b.add_theme_stylebox_override(e, s)
	return b


## Escolha entre poucas opções, sempre à vista. itens: [texto, ...] ou [[valor, texto], ...]. Com quebra, desce de linha.
static func escolha(itens: Array, atual: Variant, acao: Callable, tam := 15, quebra := false) -> Container:
	var h: Container = fluxo([], 4) if quebra else linha([], 4)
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
	return h


static func marca(b: Button, sim: bool) -> void:
	for e in ["normal", "hover", "pressed"]:
		var s := caixa(destaque if sim else Color("222937"), 4, 6, destaque.lightened(0.2) if sim else Color("3a4457"))
		if e == "hover" and not sim: s.bg_color = Color("323c50")
		s.content_margin_left = 12; s.content_margin_right = 12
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
	s.custom_minimum_size.x = 90
	s.value_changed.connect(acao)
	return s


# ---------------------------------------------------------------- arranjo

static func linha(filhos := [], sep := 10) -> HBoxContainer:
	var h := HBoxContainer.new()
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
	p.add_theme_stylebox_override("panel", caixa(cor, 5, margem_))
	p.add_child(filho)
	return p


static func rola(filho: Control) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	enche(s)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_right", 14)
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
	cresce(b)
	return b


static func medidor(nome: String, v: float, largura := 150) -> HBoxContainer:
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
	p.add_theme_stylebox_override("panel", caixa(Color(c.darkened(0.62)) if not vazio else PAINEL2, 4, 0, c if not vazio else LINHA))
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
	p.add_child(rot(txt, tam, tinta, true))
	return p


static func sinal(v: float, sufixo := "") -> String:
	return ("+" if v > 0 else "") + ("%.1f" % v).replace(".", ",").trim_suffix(",0") + sufixo


# ---------------------------------------------------------------- clique

## Linha inteira clicável, com fundo no passar do mouse. O conteúdo não captura o clique.
static func clicavel(filho: Control, acao: Callable, marcado := false, margem_ := 7, base := Color.TRANSPARENT) -> PanelContainer:
	var p := PanelContainer.new()
	var normal := caixa(Color(destaque, 0.22) if marcado else base, 4, margem_, Color(destaque, 0.8) if marcado else Color.TRANSPARENT)
	var sobre := caixa(Color(destaque, 0.3) if marcado else Color("2e3748"), 4, margem_, Color(destaque, 0.8) if marcado else Color.TRANSPARENT)
	p.add_theme_stylebox_override("panel", normal)
	p.add_child(filho)
	p.focus_mode = Control.FOCUS_ALL
	p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	p.mouse_entered.connect(func(): p.add_theme_stylebox_override("panel", sobre))
	p.mouse_exited.connect(func(): p.add_theme_stylebox_override("panel", normal))
	p.focus_entered.connect(func(): p.add_theme_stylebox_override("panel", caixa(sobre.bg_color, 4, margem_, AMARELO)))
	p.focus_exited.connect(func(): p.add_theme_stylebox_override("panel", normal))
	p.gui_input.connect(func(e):
		if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or e.is_action_pressed("ui_accept"):
			p.accept_event()
			acao.call())
	p.set_meta("acao", acao)
	_soltar(filho)
	return p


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
