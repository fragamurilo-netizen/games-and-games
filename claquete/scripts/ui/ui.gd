class_name Ui
extends RefCounted
## Peças visuais comuns. A cor forte fica na moldura (vinho) e no comando principal (amarelo de letreiro).

const VINHO := Color("4a0f1c")
const VINHO2 := Color("6b1a2b")
const FUNDO := Color("e6e9ec")
const PAINEL := Color("f8f9fa")
const LINHA := Color("cdd3d9")
const TINTA := Color("17191c")
const CINZA := Color("59626b")
const AMARELO := Color("f5b700")
const BOM := Color("1d7a46")
const RUIM := Color("b3261e")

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
			im.set_pixel(x, y, Color(VINHO2 if d > 5.5 else Color.WHITE, clampf(9.5 - d, 0, 1)))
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
	for tipo in ["Button", "OptionButton"]:
		t.set_font("font", tipo, forte)
		var n := caixa(PAINEL, 4, 9, Color("aeb6be"))
		n.content_margin_left = 14; n.content_margin_right = 14
		var h: StyleBoxFlat = n.duplicate(); h.bg_color = Color.WHITE; h.border_color = VINHO2
		var p: StyleBoxFlat = n.duplicate(); p.bg_color = Color("dde2e7")
		var d: StyleBoxFlat = n.duplicate(); d.bg_color = FUNDO; d.border_color = LINHA
		var foco := caixa(Color.TRANSPARENT, 4, 0, VINHO2); foco.draw_center = false; foco.set_border_width_all(2)
		t.set_stylebox("normal", tipo, n); t.set_stylebox("hover", tipo, h); t.set_stylebox("pressed", tipo, p)
		t.set_stylebox("disabled", tipo, d); t.set_stylebox("focus", tipo, foco)
		t.set_color("font_color", tipo, TINTA); t.set_color("font_hover_color", tipo, VINHO); t.set_color("font_pressed_color", tipo, TINTA)
		t.set_color("font_focus_color", tipo, TINTA); t.set_color("font_disabled_color", tipo, Color("8d969f"))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(c, "CheckBox", TINTA)
	for e in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		t.set_stylebox(e, "CheckBox", caixa(Color.TRANSPARENT, 4, 8))
	for b in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", b, caixa(Color.TRANSPARENT, 4, 4))
		t.set_stylebox("grabber", b, caixa(Color("b5bdc5"), 4, 4))
		t.set_stylebox("grabber_highlight", b, caixa(Color("8d969f"), 4, 4))
		t.set_stylebox("grabber_pressed", b, caixa(CINZA, 4, 4))
	for i in ["grabber", "grabber_highlight", "grabber_disabled"]:
		t.set_icon(i, "HSlider", _bolinha())
	t.set_stylebox("normal", "LineEdit", caixa(Color.WHITE, 4, 9, Color("aeb6be")))
	t.set_stylebox("focus", "LineEdit", caixa(Color.TRANSPARENT, 4, 9, VINHO2))
	t.set_color("font_color", "LineEdit", TINTA)
	t.set_color("font_placeholder_color", "LineEdit", Color("6d767f"))
	t.set_color("caret_color", "LineEdit", TINTA)
	t.set_stylebox("panel", "PopupMenu", caixa(Color.WHITE, 4, 6, Color("aeb6be")))
	t.set_color("font_color", "PopupMenu", TINTA)
	t.set_color("font_hover_color", "PopupMenu", VINHO)
	t.set_stylebox("hover", "PopupMenu", caixa(Color("e9ecef"), 2, 2))
	t.set_stylebox("background", "ProgressBar", caixa(Color("d5dbe0"), 3))
	t.set_stylebox("fill", "ProgressBar", caixa(VINHO2, 3))
	t.set_constant("separation", "HBoxContainer", 10)
	t.set_constant("separation", "VBoxContainer", 8)
	t.set_stylebox("panel", "TooltipPanel", caixa(TINTA, 4, 8))
	t.set_color("font_color", "TooltipLabel", Color.WHITE)
	t.set_stylebox("slider", "HSlider", caixa(Color("b9c1c9"), 3, 3))
	t.set_stylebox("grabber_area", "HSlider", caixa(VINHO2, 3, 3))
	t.set_stylebox("grabber_area_highlight", "HSlider", caixa(VINHO2, 3, 3))
	_tema = t
	return t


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


static func bot(txt: String, acao: Callable, principal := false) -> Button:
	var b := Button.new()
	b.text = txt
	b.pressed.connect(acao)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if principal:
		for e in [["normal", AMARELO], ["hover", Color("ffca2b")], ["pressed", Color("dba400")], ["disabled", Color("dcdfe2")]]:
			var s := caixa(e[1], 4, 9)
			s.content_margin_left = 18; s.content_margin_right = 18
			b.add_theme_stylebox_override(e[0], s)
		b.add_theme_color_override("font_hover_color", TINTA)
	return b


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


static func cresce(c: Control, fator := 1.0) -> Control:
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_stretch_ratio = fator
	return c


static func enche(c: Control, fator := 1.0) -> Control:
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_stretch_ratio = fator
	return c


static func painel(filho: Control, margem := 16, cor := PAINEL) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", caixa(cor, 5, margem))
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


static func espaco() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func cor_nota(v: float) -> Color:
	return BOM if v >= 70 else (Color("8a5a00") if v >= 50 else RUIM)


static func medidor(nome: String, v: float, largura := 150) -> HBoxContainer:
	var b := ProgressBar.new()
	b.value = v
	b.show_percentage = false
	b.custom_minimum_size = Vector2(60, 9)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_stylebox_override("fill", caixa(cor_nota(v), 3))
	cresce(b)
	var n := rot(nome, 15, CINZA)
	n.custom_minimum_size.x = largura
	var num := rot(str(int(round(v))), 15, TINTA, true)
	num.custom_minimum_size.x = 26
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return linha([n, b, num])


static func limpar(c: Node) -> void:
	for f in c.get_children():
		c.remove_child(f)
		f.queue_free()


static func opcoes(itens: Array, atual: int, acao: Callable) -> OptionButton:
	var o := OptionButton.new()
	for i in itens: o.add_item(i)
	o.select(atual)
	o.item_selected.connect(acao)
	return o


## Linha inteira clicável, com fundo no passar do mouse. O conteúdo não captura o clique.
static func clicavel(filho: Control, acao: Callable, marcado := false) -> PanelContainer:
	var p := PanelContainer.new()
	var normal := caixa(Color("fff3cc") if marcado else Color.TRANSPARENT, 4, 7)
	var sobre := caixa(Color("fff3cc") if marcado else Color("e9ecef"), 4, 7)
	p.add_theme_stylebox_override("panel", normal)
	p.add_child(filho)
	p.focus_mode = Control.FOCUS_ALL
	p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	p.mouse_entered.connect(func(): p.add_theme_stylebox_override("panel", sobre))
	p.mouse_exited.connect(func(): p.add_theme_stylebox_override("panel", normal))
	p.focus_entered.connect(func(): p.add_theme_stylebox_override("panel", caixa(Color("e9ecef"), 4, 7, VINHO2)))
	p.focus_exited.connect(func(): p.add_theme_stylebox_override("panel", normal))
	p.gui_input.connect(func(e):
		if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or e.is_action_pressed("ui_accept"):
			p.accept_event()
			acao.call())
	_soltar(filho)
	return p


static func _soltar(c: Node) -> void:
	if c is Control and not c is BaseButton:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for f in c.get_children(): _soltar(f)
