extends RefCounted
## Gera assets/theme/main_theme.tres a partir do código (fonte da verdade do visual).
## Uso: godot --headless --path . --script res://tools/build_theme.gd (que carrega este arquivo
## depois do primeiro quadro, quando as classes que usam os autoloads já compilam).

const OUT := "res://assets/theme/main_theme.tres"
## Tema das telas de noite (luta, gala, transmissão, abertura): o escuro de antes da 1.35.
const OUT_DARK := "res://assets/theme/dark_theme.tres"

var f_reg: Font
var f_semi: Font
var f_cond: Font
var f_bold: Font
var f_head: Font


func build() -> void:
	_build(false, OUT)
	_build(true, OUT_DARK)
	UIColors.set_dark(false)


## Escolhe o valor do modo claro ou do escuro.
static func lv(light_v: Variant, dark_v: Variant) -> Variant:
	return light_v if UIColors.light else dark_v


func _build(dark: bool, out: String) -> void:
	UIColors.set_dark(dark)
	# Desde a 3.26 a letra é a Barlow (Fonts.ui), parente livre da sans condensada do
	# ufc.com.br: texto em largura normal, títulos e botões condensados em caixa alta.
	f_reg = Fonts.ui(430, 100)
	f_semi = Fonts.ui(620, 100)
	f_cond = Fonts.ui(680, 87.5)
	f_bold = Fonts.ui(860, 87.5)
	# Títulos: condensada (a "Condensed Medium" do site do UFC, aqui a SemiBold, que no
	# celular lê melhor); na noite, a semicondensada, um pouco mais larga.
	f_head = Fonts.ui(820, 72) if not dark else Fonts.ui(820, 84)
	var th := Theme.new()
	th.default_font = f_reg
	th.default_font_size = 24
	_labels(th)
	_buttons(th)
	_panels(th)
	_inputs(th)
	_scroll(th)
	_misc(th)
	var err := ResourceSaver.save(th, out)
	print("tema salvo: ", out, " (", error_string(err), ")")


## Caixa lisa. `cut` é o tamanho do corte em diagonal dos quatro cantos (0 = canto reto): o
## octógono da marca em vez de canto arredondado.
static func sb(bg: Color, cut: int = 0, border: Color = Color(0, 0, 0, 0), bw: int = 0, mx: int = 18, my: int = 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(cut)
	s.corner_detail = 1
	if bw > 0:
		s.border_color = border
		s.set_border_width_all(bw)
	s.content_margin_left = mx
	s.content_margin_right = mx
	s.content_margin_top = my
	s.content_margin_bottom = my
	s.anti_aliasing = cut > 0
	return s


## Canto chanfrado só do lado direito (cartão de menu de jogo, não de site): o corte de cima é o
## maior; o de baixo, quando há, é menor. Os da esquerda ficam retos (é onde mora a régua).
static func notch(s: StyleBoxFlat, top: int, bottom: int = 0) -> StyleBoxFlat:
	s.corner_radius_top_right = top
	s.corner_radius_bottom_right = bottom
	s.corner_detail = 1
	s.anti_aliasing = true
	return s


## Chapa com volume: degradê vertical bem leve (mais clara em cima, onde bate o refletor) e um
## filete de luz de 2 px na borda de cima. Feita como textura de 9 partes: o filete não estica
## com a altura do cartão, e desenhar continua custando um quadrilátero por fatia.
static func plate(top: Color, bottom: Color, edge: Color, mx: int = 18, my: int = 16) -> StyleBoxTexture:
	var h := 66
	var img := Image.create(4, h, false, Image.FORMAT_RGBA8)
	for y in h:
		var c := edge if y < 2 else top.lerp(bottom, smoothstep(0.0, 1.0, float(y - 2) / float(h - 3)))
		for x in 4:
			img.set_pixel(x, y, c)
	var s := StyleBoxTexture.new()
	s.texture = ImageTexture.create_from_image(img)
	s.texture_margin_top = 2
	s.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	s.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	s.content_margin_left = mx
	s.content_margin_right = mx
	s.content_margin_top = my
	s.content_margin_bottom = my
	return s


func _label_var(th: Theme, name: String, font: Font, size: int, color: Color) -> void:
	th.add_type(name)
	th.set_type_variation(name, "Label")
	th.set_font(&"font", name, font)
	th.set_font_size(&"font_size", name, size)
	th.set_color(&"font_color", name, color)
	# Título que quebra em duas linhas fica junto, como em cartaz.
	if font == f_head and size >= 28:
		th.set_constant(&"line_spacing", name, -roundi(size * 0.1))


## Fonte com espaço extra entre as letras. Parte do arquivo da fonte de novo: uma variação em
## cima de outra perdia o peso.
func _spaced(base: Font, px: int) -> FontVariation:
	var fv := FontVariation.new()
	var src := base as FontVariation
	fv.base_font = src.base_font if src != null else base
	if src != null:
		fv.variation_opentype = src.variation_opentype
		fv.spacing_top = src.spacing_top
		fv.spacing_bottom = src.spacing_bottom
	fv.spacing_glyph = px
	if src != null:
		fv.fallbacks = src.fallbacks
	return fv


## Títulos em Barlow condensada e em caixa alta (cartaz de luta; quem liga a caixa alta é
## UIKit.label); leitura em largura normal.
func _labels(th: Theme) -> void:
	th.set_color(&"font_color", "Label", UIColors.TEXT)
	th.set_font_size(&"font_size", "Label", UITokens.F_BODY)
	_label_var(th, "Score", f_head, UITokens.F_SCORE, UIColors.TEXT)
	_label_var(th, "Display", f_head, UITokens.F_SCORE, UIColors.TEXT)
	_label_var(th, "Title", f_head, UITokens.F_ENTITY, UIColors.TEXT)
	_label_var(th, "Screen", f_head, UITokens.F_SCREEN, UIColors.TEXT)
	_label_var(th, "Section", f_head, 30, UIColors.TEXT)
	_label_var(th, "H2", f_head, 30, UIColors.TEXT)
	_label_var(th, "H3", f_semi, UITokens.F_BODY, UIColors.TEXT)
	_label_var(th, "Big", f_head, 58, UIColors.TEXT)
	_label_var(th, "Huge", f_head, 92, UIColors.TEXT)
	_label_var(th, "Muted", f_reg, UITokens.F_BODY_SMALL, UIColors.MUTED)
	_label_var(th, "Small", f_reg, UITokens.F_BODY_SMALL, UIColors.MUTED)
	_label_var(th, "Meta", f_reg, UITokens.F_META, UIColors.DIM)
	_label_var(th, "Caps", f_cond, UITokens.F_CAPTION, UIColors.DIM)
	_label_var(th, "Eyebrow", f_bold, 21, UIColors.MUTED)
	_label_var(th, "Kicker", f_bold, 19, UIColors.ACCENT)
	_label_var(th, "Accent", f_semi, UITokens.F_BODY, UIColors.ACCENT)
	_label_var(th, "Stat", f_head, 40, UIColors.TEXT)
	_label_var(th, "Value", f_head, 27, UIColors.TEXT)
	_label_var(th, "StatBig", f_head, UITokens.F_ENTITY, UIColors.TEXT)
	_label_var(th, "Mono", f_reg, UITokens.F_BODY, UIColors.TEXT)
	_label_var(th, "Logo", f_head, 76, UIColors.ACCENT)
	_label_var(th, "Chip", f_bold, 18, UIColors.TEXT)


func _button_states(th: Theme, name: String, normal: StyleBox, hover: StyleBox, pressed: StyleBox, disabled: StyleBox) -> void:
	th.set_stylebox(&"normal", name, normal)
	th.set_stylebox(&"hover", name, hover)
	th.set_stylebox(&"pressed", name, pressed)
	th.set_stylebox(&"hover_pressed", name, pressed)
	th.set_stylebox(&"disabled", name, disabled)
	th.set_stylebox(&"focus", name, _focus_ring())


## Contorno de foco (teclado/controle): filete de 3 px na cor do papel, afastado do botão. O toque
## não deixa foco em botão (main.gd solta o foco depois do clique).
func _focus_ring() -> StyleBoxFlat:
	var f := StyleBoxFlat.new()
	f.draw_center = false
	f.border_color = UIColors.TEXT
	f.set_border_width_all(3)
	f.set_corner_radius_all(UITokens.CUT + 3)
	f.corner_detail = 1
	f.set_expand_margin_all(4)
	return f


func _button_colors(th: Theme, name: String, fg: Color, pressed_fg: Color) -> void:
	th.set_color(&"font_color", name, fg)
	th.set_color(&"font_hover_color", name, fg)
	th.set_color(&"font_pressed_color", name, pressed_fg)
	th.set_color(&"font_hover_pressed_color", name, pressed_fg)
	th.set_color(&"font_focus_color", name, fg)
	th.set_color(&"font_disabled_color", name, UIColors.DIM)
	th.set_color(&"icon_normal_color", name, fg)
	th.set_color(&"icon_hover_color", name, fg)
	th.set_color(&"icon_pressed_color", name, pressed_fg)
	th.set_color(&"icon_hover_pressed_color", name, pressed_fg)
	th.set_color(&"icon_focus_color", name, fg)
	th.set_color(&"icon_disabled_color", name, UIColors.DIM)


## Filete de luz de 2 px na borda de cima (o resto da borda fica sem traço).
static func _lit(s: StyleBoxFlat, edge: Color) -> StyleBoxFlat:
	s.border_color = edge
	s.border_width_top = 2
	return s


func _buttons(th: Theme) -> void:
	var clear := Color(0, 0, 0, 0)
	var c: int = 0
	if UIColors.light:
		# Claro: botão secundário de contorno preto, reto, como nos sites das ligas.
		_button_states(th, "Button",
			sb(UIColors.SURFACE, 0, UIColors.TEXT, 2, 20, 14),
			sb(Color("#F1F1F1"), 0, UIColors.TEXT, 2, 20, 14),
			sb(UIColors.TEXT, 0, UIColors.TEXT, 2, 20, 14),
			sb(UIColors.SURFACE_2, 0, UIColors.LINE, 2, 20, 14))
		_button_colors(th, "Button", UIColors.TEXT, Color.WHITE)
	else:
		_button_states(th, "Button",
			_lit(sb(UIColors.SURFACE_3, c, clear, 0, 20, 14), Color("#47423C")),
			_lit(sb(Color("#3A3632"), c, clear, 0, 20, 14), Color("#57514A")),
			sb(Color("#4A4540"), c, clear, 0, 20, 14),
			sb(UIColors.SURFACE, c, clear, 0, 20, 14))
		_button_colors(th, "Button", UIColors.TEXT, UIColors.TEXT)
	th.set_font(&"font", "Button", f_cond if UIColors.light else f_semi)
	th.set_font_size(&"font_size", "Button", UITokens.F_BODY)
	th.set_constant(&"h_separation", "Button", 12)
	th.set_constant(&"icon_max_width", "Button", 34)
	# Primário: chapa amarela de cartaz, letra preta pesada em caixa alta. Uma por tela.
	th.add_type("PrimaryButton")
	th.set_type_variation("PrimaryButton", "Button")
	# Chapa com aba: 5 px de dourado escuro embaixo e um filete claro em cima. Apertado, a aba some e
	# o texto desce (o botão afunda).
	var pc: int = 0
	var lip := func(bg: Color, edge: Color, down: bool) -> StyleBoxFlat:
		var s := sb(bg, pc, edge, 0, 24, 14)
		if not down:
			s.border_width_bottom = 5
			s.border_color = edge
			s.content_margin_bottom = 9
		else:
			s.content_margin_top = 17
			s.content_margin_bottom = 6
		return s
	if true:
		# Chapa vermelha reta, letra branca (menus e noite). Apertada, escurece e afunda 3 px.
		var flat := func(bg: Color, down: bool) -> StyleBoxFlat:
			var s := sb(bg, 0, clear, 0, 24, 16)
			if down:
				s.content_margin_top = 19
				s.content_margin_bottom = 13
			return s
		_button_states(th, "PrimaryButton", flat.call(UIColors.L_RED, false), flat.call(Color("#E21B1B"), false),
			flat.call(UIColors.L_RED_DARK, true), sb(UIColors.SURFACE_3, 0, clear, 0, 24, 16))
	else:
		_button_states(th, "PrimaryButton",
			lip.call(UIColors.D_GOLD, Color("#B98E00"), false),
			lip.call(Color("#FFDB45"), Color("#C79B00"), false),
			lip.call(UIColors.D_GOLD_DARK, Color("#8E6D00"), true),
			sb(UIColors.SURFACE_2, c + 2, clear, 0, 24, 14))
	_button_colors(th, "PrimaryButton", UIColors.ON_GOLD, UIColors.ON_GOLD)
	th.set_color(&"font_disabled_color", "PrimaryButton", UIColors.DIM)
	th.set_color(&"icon_disabled_color", "PrimaryButton", UIColors.DIM)
	th.set_font(&"font", "PrimaryButton", _spaced(f_head, 1))
	th.set_font_size(&"font_size", "PrimaryButton", lv(28, 30))
	# Ação dentro de um cartão (a pendência, o passo do guia): chapa preta reta de letra branca,
	# como os botões dos cartões de evento dos sites de liga. O vermelho fica só no botão
	# principal da tela (o do rodapé). Nas telas de noite e nas faixas pretas vira o vermelho.
	th.add_type("InkButton")
	th.set_type_variation("InkButton", "Button")
	var ink_flat := func(bg: Color, down: bool) -> StyleBoxFlat:
		var s := sb(bg, 0, clear, 0, 22, 14)
		if down:
			s.content_margin_top = 17
			s.content_margin_bottom = 11
		return s
	if UIColors.light:
		_button_states(th, "InkButton", ink_flat.call(UIColors.INK, false), ink_flat.call(Color("#2E2E2E"), false),
			ink_flat.call(Color("#000000"), true), sb(UIColors.SURFACE_3, 0, clear, 0, 22, 14))
		_button_colors(th, "InkButton", Color.WHITE, Color.WHITE)
	else:
		# 3.36: no escuro a chapa é grafite de letra branca, com o filete vermelho embaixo e o canto
		# chanfrado, como os botões de menu dos jogos de luta (a chapa branca acendia demais no preto).
		var ink_dark := func(bg: Color, down: bool) -> StyleBoxFlat:
			var s2: StyleBoxFlat = ink_flat.call(bg, down)
			s2.border_color = UIColors.L_RED
			s2.border_width_bottom = 3
			s2.corner_radius_top_right = UITokens.CUT_SM
			s2.corner_detail = 1
			s2.anti_aliasing = true
			return s2
		_button_states(th, "InkButton", ink_dark.call(Color("#2A2A2C"), false), ink_dark.call(Color("#38383B"), false),
			ink_dark.call(Color("#1E1E20"), true), sb(UIColors.SURFACE_3, 0, clear, 0, 22, 14))
		_button_colors(th, "InkButton", Color.WHITE, Color.WHITE)
	th.set_color(&"font_disabled_color", "InkButton", UIColors.DIM)
	th.set_color(&"icon_disabled_color", "InkButton", UIColors.DIM)
	th.set_font(&"font", "InkButton", _spaced(f_head, 1))
	th.set_font_size(&"font_size", "InkButton", lv(25, 27))
	# Secundário explícito: igual ao padrão, um pouco mais justo.
	th.add_type("GhostButton")
	th.set_type_variation("GhostButton", "Button")
	if UIColors.light:
		_button_states(th, "GhostButton",
			sb(UIColors.SURFACE, 0, UIColors.LINE, 2, 18, 12),
			sb(Color("#F1F1F1"), 0, UIColors.TEXT, 2, 18, 12),
			sb(UIColors.TEXT, 0, UIColors.TEXT, 2, 18, 12),
			sb(UIColors.SURFACE_2, 0, UIColors.LINE, 2, 18, 12))
		_button_colors(th, "GhostButton", UIColors.TEXT, Color.WHITE)
	else:
		_button_states(th, "GhostButton",
			_lit(sb(UIColors.SURFACE_3, c, clear, 0, 18, 12), Color("#47423C")),
			_lit(sb(Color("#3A3632"), c, clear, 0, 18, 12), Color("#57514A")),
			sb(Color("#4A4540"), c, clear, 0, 18, 12),
			sb(UIColors.SURFACE, c, clear, 0, 18, 12))
		_button_colors(th, "GhostButton", UIColors.TEXT, UIColors.TEXT)
	th.set_font(&"font", "GhostButton", f_cond if UIColors.light else f_semi)
	th.set_font_size(&"font_size", "GhostButton", UITokens.F_BODY)
	# Texto (links "ver tudo" nos cabeçalhos de seção): amarelo, sem fundo.
	th.add_type("TextButton")
	th.set_type_variation("TextButton", "Button")
	var empty := StyleBoxEmpty.new()
	var tint: Color = lv(Color(0, 0, 0, 1), Color(1, 1, 1, 1))
	_button_states(th, "TextButton", sb(clear, 0, clear, 0, 8, 4), sb(Color(tint, 0.05), 0, clear, 0, 8, 4),
		sb(Color(tint, 0.1), 0, clear, 0, 8, 4), sb(clear, 0, clear, 0, 8, 4))
	_button_colors(th, "TextButton", UIColors.ACCENT, UIColors.TEXT)
	th.set_font(&"font", "TextButton", f_cond)
	th.set_font_size(&"font_size", "TextButton", UITokens.F_BODY_SMALL)
	# Perigo
	th.add_type("DangerButton")
	th.set_type_variation("DangerButton", "Button")
	_button_states(th, "DangerButton",
		sb(lv(Color("#FBE9EA"), Color("#3B1417")), c, lv(UIColors.RED, clear), lv(2, 0), 18, 12),
		sb(lv(Color("#F6D3D5"), Color("#4E191D")), c, lv(UIColors.RED, clear), lv(2, 0), 18, 12),
		sb(UIColors.RED, c, clear, 0, 18, 12),
		sb(UIColors.SURFACE, c, clear, 0, 18, 12))
	_button_colors(th, "DangerButton", lv(UIColors.RED, Color("#FFB0B4")), Color.WHITE)
	th.set_font(&"font", "DangerButton", f_semi)
	# Chip (filtros, gritos do corner, seleções em grupo): etiqueta de cantos cortados; o
	# escolhido vira chapa amarela.
	th.add_type("ChipButton")
	th.set_type_variation("ChipButton", "Button")
	var cs: int = 0
	_button_states(th, "ChipButton",
		sb(lv(UIColors.SURFACE, UIColors.SURFACE_2), cs, UIColors.LINE, 2, 16, 6),
		sb(UIColors.SURFACE_3, cs, UIColors.LINE, 2, 16, 6),
		sb(lv(UIColors.TEXT, UIColors.L_RED), cs, clear, 0, 16, 6),
		sb(UIColors.SURFACE, cs, lv(UIColors.LINE, UITokens.HAIRLINE), 2, 16, 6))
	_button_colors(th, "ChipButton", UIColors.TEXT, Color.WHITE)
	th.set_font(&"font", "ChipButton", f_cond)
	th.set_font_size(&"font_size", "ChipButton", 22)
	# Abas (seções de uma tela): caixa alta pesada, barra amarela grossa embaixo da ativa.
	th.add_type("TabButton")
	th.set_type_variation("TabButton", "Button")
	var tn := sb(clear, 0, clear, 0, 12, 10)
	tn.border_color = UIColors.LINE
	tn.border_width_bottom = 2
	var th_ := sb(Color(tint, 0.03), 0, clear, 0, 12, 10)
	th_.border_color = UIColors.LINE
	th_.border_width_bottom = 2
	var tp := sb(clear, 0, clear, 0, 12, 10)
	tp.border_color = UIColors.ACCENT
	tp.border_width_bottom = 5
	tp.content_margin_bottom = 7
	_button_states(th, "TabButton", tn, th_, tp, tn)
	_button_colors(th, "TabButton", UIColors.DIM, UIColors.TEXT)
	th.set_font(&"font", "TabButton", f_head)
	th.set_font_size(&"font_size", "TabButton", 26)
	# Segmento (seletor compacto dentro de uma caixa "Segment"): o escolhido é a chapa clara.
	th.add_type("SegmentButton")
	th.set_type_variation("SegmentButton", "Button")
	# 3.35: cada opção é uma plaquinha cinza (a marcada, preta), como os filtros de jogo.
	var seg_off: Color = lv(Color("#E1E1E1"), UIColors.D_SURFACE_2)
	_button_states(th, "SegmentButton", sb(seg_off, 0, clear, 0, 10, 6), sb(seg_off.darkened(0.06), 0, clear, 0, 10, 6),
		sb(lv(UIColors.TEXT, UIColors.L_RED), 0, clear, 0, 10, 6), sb(seg_off, 0, clear, 0, 10, 6))
	_button_colors(th, "SegmentButton", UIColors.MUTED, Color.WHITE)
	th.set_font(&"font", "SegmentButton", f_cond)
	th.set_font_size(&"font_size", "SegmentButton", 22)
	# Navegação inferior (a marca da aba ativa é desenhada pela BottomNav)
	th.add_type("NavButton")
	th.set_type_variation("NavButton", "Button")
	var nav_states: Array = []
	for bg in [clear, clear, clear, clear]:
		var nb := sb(bg, 0, clear, 0, 4, 6)
		nb.content_margin_top = UITokens.S3
		nb.content_margin_bottom = UITokens.S1
		nav_states.append(nb)
	_button_states(th, "NavButton", nav_states[0], nav_states[1], nav_states[2], nav_states[3])
	_button_colors(th, "NavButton", UIColors.DIM, UIColors.TEXT)
	th.set_font(&"font", "NavButton", f_cond)
	th.set_font_size(&"font_size", "NavButton", 20)
	th.set_constant(&"icon_max_width", "NavButton", 30)
	# Cabeçalho de tabela (DataTable): texto pequeno, sem fundo; a coluna ordenada acende.
	th.add_type("TableHead")
	th.set_type_variation("TableHead", "Button")
	var thd := sb(clear, 0, clear, 0, 2, 4)
	thd.border_color = UIColors.LINE
	thd.border_width_bottom = 2
	_button_states(th, "TableHead", thd, thd, thd, thd)
	_button_colors(th, "TableHead", UIColors.DIM, UIColors.TEXT)
	th.set_font(&"font", "TableHead", f_cond)
	th.set_font_size(&"font_size", "TableHead", 18)
	# Linha clicável (listas)
	th.add_type("RowButton")
	th.set_type_variation("RowButton", "Button")
	_button_states(th, "RowButton",
		sb(UIColors.SURFACE, 0, clear, 0, 14, 10),
		sb(UIColors.SURFACE_2, 0, clear, 0, 14, 10),
		sb(UIColors.SURFACE_3, 0, clear, 0, 14, 10),
		sb(UIColors.SURFACE, 0, clear, 0, 14, 10))
	_button_colors(th, "RowButton", UIColors.TEXT, UIColors.TEXT)
	# Camada clicável transparente sobre linhas (ver UIKit.tap_row)
	th.add_type("RowOverlay")
	th.set_type_variation("RowOverlay", "Button")
	_button_states(th, "RowOverlay", empty, sb(Color(tint, 0.035), 0, clear, 0, 0, 0), sb(Color(tint, 0.09), 0, clear, 0, 0, 0), empty)
	_button_colors(th, "RowOverlay", UIColors.TEXT, UIColors.TEXT)
	# Ícone (barra superior)
	th.add_type("IconButton")
	th.set_type_variation("IconButton", "Button")
	_button_states(th, "IconButton", empty, sb(Color(tint, 0.06), c, clear, 0, 8, 8), sb(Color(tint, 0.12), c, clear, 0, 8, 8), empty)
	_button_colors(th, "IconButton", UIColors.TEXT, UIColors.TEXT)
	th.set_constant(&"icon_max_width", "IconButton", 36)


func _panel_var(th: Theme, name: String, box: StyleBox) -> void:
	th.add_type(name)
	th.set_type_variation(name, "PanelContainer")
	th.set_stylebox(&"panel", name, box)


func _panels(th: Theme) -> void:
	var clear := Color(0, 0, 0, 0)
	var hair: Color = lv(Color("#E3E3E3"), UITokens.HAIRLINE)
	th.set_stylebox(&"panel", "PanelContainer", StyleBoxEmpty.new())
	th.set_stylebox(&"panel", "Panel", sb(UIColors.SURFACE, 0))
	# Bloco: chapa lisa, sem contorno e sem canto redondo. Quem separa um bloco do outro é o espaço
	# e o título pesado, não uma moldura. Desde a 1.68 nenhum bloco tem degradê nem brilho.
	if UIColors.light:
		# Claro: papel branco liso com uma sombra curta embaixo, como os cartões de notícia.
		# 3.35: filete cinza de 1 px e o canto direito chanfrado, como nas telas de jogo de luta.
		var card := notch(sb(UIColors.SURFACE, 0, Color("#DCDCDC"), 1, 18, 16), UITokens.CUT_LG, UITokens.CUT)
		card.shadow_color = Color(0, 0, 0, 0.05)
		card.shadow_size = 2
		card.shadow_offset = Vector2(0, 2)
		_panel_var(th, "Card", card)
		var flat := sb(UIColors.SURFACE_2, 0, clear, 0, 16, 12)
		flat.border_color = Color("#E6E6E6")
		flat.set_border_width_all(1)
		_panel_var(th, "CardFlat", flat)
	else:
		# Escuro: chapa grafite lisa, sem degradê nem filete de luz (como os blocos escuros do site).
		# 3.36: chapa com luz de cima (filete claro no topo, escuro nas laterais e embaixo), para o
		# bloco ganhar volume sem degradê.
		var card_d := sb(Color("#161618"), 0, Color(0, 0, 0, 0), 0, 18, 16)
		card_d.border_color = Color("#2E2E34")
		card_d.border_width_top = 2
		var lit := notch(card_d, UITokens.CUT_LG, UITokens.CUT)
		_panel_var(th, "Card", lit)
		var flat_d := sb(UIColors.D_SURFACE_2, 0, clear, 0, 16, 12)
		flat_d.border_color = UIColors.D_LINE
		flat_d.set_border_width_all(1)
		_panel_var(th, "CardFlat", flat_d)
	# Destaque (a luta da noite, o passo da vez): a régua vermelha grossa à esquerda.
	if UIColors.light:
		# Destaque no claro: papel branco com a régua vermelha grossa à esquerda.
		var hil := sb(UIColors.SURFACE, 0, clear, 0, 22, 18)
		hil.border_color = UIColors.L_RED
		hil.border_width_left = 6
		notch(hil, UITokens.CUT_LG, UITokens.CUT)
		hil.shadow_color = Color(0, 0, 0, 0.10)
		hil.shadow_size = 5
		hil.shadow_offset = Vector2(0, 2)
		_panel_var(th, "CardHighlight", hil)
		_panel_var(th, "CardInset", sb(UIColors.SURFACE_2, 0, clear, 0, 16, 12))
	else:
		# Destaque no escuro: a mesma régua vermelha à esquerda, sem o brilho em volta.
		var hi := sb(UIColors.D_SURFACE, 0, Color(0, 0, 0, 0), 0, 20, 18)
		hi.border_color = UIColors.ACCENT
		hi.border_width_left = 6
		_panel_var(th, "CardHighlight", notch(hi, UITokens.CUT_LG, UITokens.CUT))
		_panel_var(th, "CardInset", sb(Color("#0F0F0F"), 0, clear, 0, 16, 12))
	# Faixa preta (a próxima luta, o cartaz da semana): no claro é o bloco de peso da tela.
	_panel_var(th, "InkBand", notch(sb(UIColors.INK, 0, clear, 0, 20, 18), UITokens.CUT_LG))
	# Linha de lista: sem fundo, um filete fino embaixo separa da próxima.
	var row := sb(clear, 0, clear, 0, 4, 10)
	row.border_color = hair
	row.border_width_bottom = 2
	_panel_var(th, "RowPanel", row)
	_panel_var(th, "Pill", sb(UIColors.SURFACE_3, 0, clear, 0, 10, 2))
	# Caixa que agrupa SegmentButtons
	_panel_var(th, "Segment", sb(clear, 0, clear, 0, 0, 0))
	# Ícone das linhas de menu: solto, sem o ladrilho cinza atrás (o quadradinho de fundo é cara de
	# modelo pronto); a margem continua para o texto não andar.
	_panel_var(th, "IconTile", sb(clear, 0, clear, 0, 6, 10))
	# Claro: barra de cima branca com sombra, como o cabeçalho de um site de liga.
	var top := sb(lv(UIColors.SURFACE, clear), 0, clear, 0, UITokens.GUTTER, 8)
	if UIColors.light:
		top.shadow_color = Color(0, 0, 0, 0.08)
		top.shadow_size = 4
		top.shadow_offset = Vector2(0, 2)
	_panel_var(th, "TopBar", top)
	var nav := sb(lv(UIColors.SURFACE, UITokens.BAR), 0, clear, 0, 8, 4)
	nav.border_color = lv(Color("#DADADA"), UIColors.LINE)
	nav.border_width_top = 2
	_panel_var(th, "BottomBar", nav)
	var sheet := sb(UIColors.SURFACE, 0, clear, 0, 24, 22)
	sheet.border_color = UIColors.ACCENT
	sheet.border_width_top = 4
	_panel_var(th, "Sheet", sheet)
	_panel_var(th, "Dialog", sb(UIColors.SURFACE, 0, UIColors.LINE, 2, 24, 22))
	_panel_var(th, "Popover", sb(lv(UIColors.SURFACE, UIColors.SURFACE_2), 0, UIColors.LINE, 2, 18, 14))
	# Aviso: faixa grafite com régua vermelha à esquerda nos dois modos (aparece por cima de tudo,
	# até da barra de cima, que é preta: o grafite um tom acima separa o aviso dela).
	var toast := sb(Color("#232323"), 0, UIColors.L_RED, 2, 18, 12)
	toast.set_border_width_all(0)
	toast.border_width_left = 6
	toast.shadow_color = Color(0, 0, 0, lv(0.25, 0.5))
	toast.shadow_size = 8
	toast.shadow_offset = Vector2(0, 4)
	_panel_var(th, "Toast", toast)


func _inputs(th: Theme) -> void:
	th.set_stylebox(&"normal", "LineEdit", sb(UIColors.SURFACE_2, 0, UIColors.LINE, 2, 16, 12))
	th.set_stylebox(&"focus", "LineEdit", sb(UIColors.SURFACE_2, 0, UIColors.ACCENT, 2, 16, 12))
	th.set_stylebox(&"read_only", "LineEdit", sb(UIColors.SURFACE, 0, UIColors.LINE, 2, 16, 12))
	th.set_color(&"font_color", "LineEdit", UIColors.TEXT)
	th.set_color(&"font_placeholder_color", "LineEdit", UIColors.DIM)
	th.set_color(&"caret_color", "LineEdit", UIColors.ACCENT)
	th.set_color(&"selection_color", "LineEdit", Color(UIColors.ACCENT, 0.3))
	th.set_font_size(&"font_size", "LineEdit", 26)
	# CheckButton / CheckBox
	th.set_color(&"font_color", "CheckButton", UIColors.TEXT)
	th.set_color(&"font_pressed_color", "CheckButton", UIColors.TEXT)
	th.set_color(&"font_hover_color", "CheckButton", UIColors.TEXT)
	th.set_color(&"font_hover_pressed_color", "CheckButton", UIColors.TEXT)
	th.set_color(&"font_focus_color", "CheckButton", UIColors.TEXT)
	for st in [&"normal", &"hover", &"pressed", &"hover_pressed"]:
		th.set_stylebox(st, "CheckButton", sb(Color(0, 0, 0, 0), 0, Color(0, 0, 0, 0), 0, 6, 10))
	th.set_stylebox(&"focus", "CheckButton", _focus_ring())
	# Slider
	var track := sb(UIColors.SURFACE_3, 0, Color(0, 0, 0, 0), 0, 0, 5)
	th.set_stylebox(&"slider", "HSlider", track)
	var fill := sb(UIColors.ACCENT, 0, Color(0, 0, 0, 0), 0, 0, 5)
	th.set_stylebox(&"grabber_area", "HSlider", fill)
	th.set_stylebox(&"grabber_area_highlight", "HSlider", fill)
	th.set_stylebox(&"focus", "HSlider", StyleBoxEmpty.new())
	th.set_stylebox(&"focus", "OptionButton", _focus_ring())
	# Barra de progresso: régua reta.
	th.set_stylebox(&"background", "ProgressBar", sb(UIColors.SURFACE_3, 0, Color(0, 0, 0, 0), 0, 0, 0))
	th.set_stylebox(&"fill", "ProgressBar", sb(UIColors.GREEN, 0, Color(0, 0, 0, 0), 0, 0, 0))
	th.set_color(&"font_color", "ProgressBar", UIColors.TEXT)


func _scroll(th: Theme) -> void:
	var tint: Color = lv(Color(0, 0, 0, 1), Color(1, 1, 1, 1))
	var grab := sb(Color(tint, 0.2), 0, Color(0, 0, 0, 0), 0, 3, 3)
	var grab_hi := sb(Color(tint, 0.34), 0, Color(0, 0, 0, 0), 0, 3, 3)
	var track := StyleBoxEmpty.new()
	for n in ["VScrollBar", "HScrollBar"]:
		th.set_stylebox(&"scroll", n, track)
		th.set_stylebox(&"scroll_focus", n, track)
		th.set_stylebox(&"grabber", n, grab)
		th.set_stylebox(&"grabber_highlight", n, grab_hi)
		th.set_stylebox(&"grabber_pressed", n, grab_hi)


func _misc(th: Theme) -> void:
	th.set_color(&"font_color", "RichTextLabel", UIColors.TEXT)
	th.set_color(&"default_color", "RichTextLabel", UIColors.TEXT)
	th.set_font(&"normal_font", "RichTextLabel", f_reg)
	th.set_font(&"bold_font", "RichTextLabel", f_semi)
	th.set_font_size(&"normal_font_size", "RichTextLabel", 23)
	th.set_font_size(&"bold_font_size", "RichTextLabel", 23)
	th.set_stylebox(&"panel", "PopupMenu", sb(UIColors.SURFACE_2, 0, UIColors.LINE, 2, 10, 10))
	th.set_color(&"font_color", "PopupMenu", UIColors.TEXT)
	th.set_color(&"font_hover_color", "PopupMenu", UIColors.ACCENT)
	th.set_stylebox(&"hover", "PopupMenu", sb(UIColors.SURFACE_3, 0, Color(0, 0, 0, 0), 0, 8, 6))
	th.set_font_size(&"font_size", "PopupMenu", 24)
	th.set_constant(&"v_separation", "PopupMenu", 18)
	th.set_constant(&"separation", "VBoxContainer", 12)
	th.set_constant(&"separation", "HBoxContainer", 12)
	th.set_constant(&"h_separation", "GridContainer", 12)
	th.set_constant(&"v_separation", "GridContainer", 12)
	th.set_stylebox(&"separator", "HSeparator", sb(UIColors.LINE, 0, Color(0, 0, 0, 0), 0, 0, 0))
	th.set_constant(&"separation", "HSeparator", 2)
	th.set_color(&"font_color", "TooltipLabel", UIColors.TEXT)
	th.set_stylebox(&"panel", "TooltipPanel", sb(UIColors.SURFACE_3, 0, UIColors.LINE, 2, 12, 8))
