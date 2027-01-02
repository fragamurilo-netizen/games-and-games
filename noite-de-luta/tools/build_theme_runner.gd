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
	# A hierarquia e as métricas não mudam ao alternar a aparência.
	f_reg = Fonts.ui(430, 100)
	f_semi = Fonts.ui(620, 100)
	f_cond = Fonts.ui(680, 87.5)
	f_bold = Fonts.ui(860, 87.5)
	f_head = Fonts.condensed(600)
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


func _label_var(th: Theme, name: String, font: Font, size: int, color: Color) -> void:
	th.add_type(name)
	th.set_type_variation(name, "Label")
	th.set_font(&"font", name, font)
	th.set_font_size(&"font_size", name, size)
	th.set_color(&"font_color", name, color)
	# Título que quebra em duas linhas fica junto, como em cartaz.
	if (font == f_head or font == Fonts.display()) and size >= 28:
		th.set_constant(&"line_spacing", name, -roundi(size * 0.08))


## Uma família só (Fonts): nome e modo na mais pesada e estreita, título condensado, texto normal.
## Rótulo pequeno não grita: sem caixa alta, sem letra espaçada e sem cor.
func _labels(th: Theme) -> void:
	th.set_color(&"font_color", "Label", UIColors.TEXT)
	th.set_font_size(&"font_size", "Label", UITokens.F_BODY)
	_label_var(th, "Score", Fonts.display(), UITokens.F_SCORE, UIColors.TEXT)
	_label_var(th, "Display", Fonts.display(), UITokens.F_SCORE, UIColors.TEXT)
	_label_var(th, "Title", Fonts.display(), 46, UIColors.TEXT)
	_label_var(th, "Screen", Fonts.display(), 36, UIColors.TEXT)
	_label_var(th, "Section", Fonts.condensed(650), 28, UIColors.TEXT)
	_label_var(th, "H2", Fonts.condensed(650), 28, UIColors.TEXT)
	_label_var(th, "H3", f_semi, UITokens.F_BODY, UIColors.TEXT)
	_label_var(th, "Big", Fonts.display(), 58, UIColors.TEXT)
	_label_var(th, "Huge", Fonts.display(), 92, UIColors.TEXT)
	_label_var(th, "Muted", f_reg, UITokens.F_BODY_SMALL, UIColors.MUTED)
	_label_var(th, "Small", f_reg, UITokens.F_BODY_SMALL, UIColors.MUTED)
	_label_var(th, "Meta", f_reg, UITokens.F_META, UIColors.DIM)
	_label_var(th, "Caps", Fonts.ui(520, 92), UITokens.F_CAPTION, UIColors.DIM)
	_label_var(th, "Eyebrow", f_semi, 21, UIColors.TEXT)
	_label_var(th, "Kicker", Fonts.ui(560, 92), 20, UIColors.MUTED)
	_label_var(th, "Accent", f_semi, UITokens.F_BODY, UIColors.ACCENT)
	_label_var(th, "Stat", Fonts.condensed(650), 38, UIColors.TEXT)
	_label_var(th, "Value", Fonts.condensed(520), 24, UIColors.TEXT)
	_label_var(th, "StatBig", Fonts.display(), 48, UIColors.TEXT)
	_label_var(th, "Mono", f_reg, UITokens.F_BODY, UIColors.TEXT)
	_label_var(th, "Logo", Fonts.display(), 76, UIColors.TEXT)
	_label_var(th, "Chip", f_bold, 18, UIColors.TEXT)


func _button_states(th: Theme, name: String, normal: StyleBox, hover: StyleBox, pressed: StyleBox, disabled: StyleBox) -> void:
	th.set_stylebox(&"normal", name, normal)
	th.set_stylebox(&"hover", name, hover)
	th.set_stylebox(&"pressed", name, pressed)
	th.set_stylebox(&"hover_pressed", name, pressed)
	th.set_stylebox(&"disabled", name, disabled)
	th.set_stylebox(&"focus", name, _focus_ring())


## Contorno reto de foco para teclado e controle, afastado do botão. O toque
## não deixa foco em botão (main.gd solta o foco depois do clique).
func _focus_ring() -> StyleBoxFlat:
	var f := StyleBoxFlat.new()
	f.draw_center = false
	f.border_color = UIColors.TEXT
	f.set_border_width_all(3)
	f.set_corner_radius_all(0)
	f.set_expand_margin_all(3)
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


## Fita (TapeBox) no que se aperta: vermelha na ação da tela, branca (preta no papel) na ação de um
## bloco. O resto dos botões é chapa lisa, sem contorno no escuro.
func _tape(bg: Color, mx: int, my: int, down := false) -> TapeBox:
	var t := TapeBox.make(bg, mx, my)
	if down:
		t.content_margin_top = my + 3
		t.content_margin_bottom = my - 3
	return t


func _buttons(th: Theme) -> void:
	var clear := Color(0, 0, 0, 0)
	var c: int = 0
	var flat_states := func(name: String, mx: int, my: int) -> void:
		if UIColors.light:
			_button_states(th, name,
				sb(UIColors.SURFACE_3, 0, clear, 0, mx, my), sb(Color("#D2CEC4"), 0, clear, 0, mx, my),
				sb(UIColors.TEXT, 0, clear, 0, mx, my), sb(UIColors.SURFACE_2, 0, clear, 0, mx, my))
			_button_colors(th, name, UIColors.TEXT, Color.WHITE)
		else:
			_button_states(th, name,
				sb(UIColors.SURFACE_3, 0, clear, 0, mx, my), sb(UIColors.D_LINE, 0, clear, 0, mx, my),
				sb(Color("#4A4A4F"), 0, clear, 0, mx, my), sb(UIColors.SURFACE, 0, clear, 0, mx, my))
			_button_colors(th, name, UIColors.TEXT, UIColors.TEXT)
	flat_states.call("Button", 20, 14)
	th.set_font(&"font", "Button", f_cond)
	th.set_font_size(&"font_size", "Button", UITokens.F_BODY)
	th.set_constant(&"h_separation", "Button", 12)
	th.set_constant(&"icon_max_width", "Button", 30)
	# A ação da tela: a fita vermelha.
	th.add_type("PrimaryButton")
	th.set_type_variation("PrimaryButton", "Button")
	_button_states(th, "PrimaryButton", _tape(UIColors.L_RED, 26, 14), _tape(Color("#E8211B"), 26, 14),
		_tape(UIColors.L_RED_DARK, 26, 14, true), _tape(UIColors.SURFACE_3, 26, 14))
	_button_colors(th, "PrimaryButton", Color.WHITE, Color.WHITE)
	th.set_color(&"font_disabled_color", "PrimaryButton", UIColors.DIM)
	th.set_color(&"icon_disabled_color", "PrimaryButton", UIColors.DIM)
	th.set_font(&"font", "PrimaryButton", Fonts.cut(880, 78))
	th.set_font_size(&"font_size", "PrimaryButton", 28)
	# A ação de um bloco (a pendência, o passo do guia): fita branca no escuro, preta no papel.
	th.add_type("InkButton")
	th.set_type_variation("InkButton", "Button")
	if UIColors.light:
		_button_states(th, "InkButton", _tape(UIColors.INK, 24, 12), _tape(Color("#2E2E30"), 24, 12),
			_tape(Color.BLACK, 24, 12, true), _tape(UIColors.SURFACE_3, 24, 12))
		_button_colors(th, "InkButton", Color.WHITE, Color.WHITE)
	else:
		_button_states(th, "InkButton", _tape(Color("#F1EEE8"), 24, 12), _tape(Color.WHITE, 24, 12),
			_tape(Color("#BDB9B1"), 24, 12, true), _tape(UIColors.SURFACE_3, 24, 12))
		_button_colors(th, "InkButton", UIColors.INK, UIColors.INK)
	th.set_color(&"font_disabled_color", "InkButton", UIColors.DIM)
	th.set_color(&"icon_disabled_color", "InkButton", UIColors.DIM)
	th.set_font(&"font", "InkButton", Fonts.cut(840, 78))
	th.set_font_size(&"font_size", "InkButton", 23)
	# Secundário: chapa lisa.
	th.add_type("GhostButton")
	th.set_type_variation("GhostButton", "Button")
	flat_states.call("GhostButton", 18, 12)
	th.set_font(&"font", "GhostButton", f_cond)
	th.set_font_size(&"font_size", "GhostButton", UITokens.F_BODY)
	# Texto ("Ver todos" nos cabeçalhos de seção): sem fundo e sem cor.
	th.add_type("TextButton")
	th.set_type_variation("TextButton", "Button")
	var empty := StyleBoxEmpty.new()
	var tint: Color = lv(Color(0, 0, 0, 1), Color(1, 1, 1, 1))
	_button_states(th, "TextButton", sb(clear, 0, clear, 0, 8, 4), sb(Color(tint, 0.07), 0, clear, 0, 8, 4),
		sb(Color(tint, 0.14), 0, clear, 0, 8, 4), sb(clear, 0, clear, 0, 8, 4))
	# A letra alinha com o texto de cima; o fundo do toque é que sobra para os lados.
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled", &"hover_pressed"]:
		if th.has_stylebox(state, "TextButton"):
			var bare := th.get_stylebox(state, "TextButton") as StyleBoxFlat
			if bare != null:
				bare.content_margin_left = 0
				bare.content_margin_right = 0
				bare.expand_margin_left = 8
				bare.expand_margin_right = 8
	_button_colors(th, "TextButton", UIColors.MUTED, UIColors.TEXT)
	th.set_color(&"font_hover_color", "TextButton", UIColors.TEXT)
	th.set_font(&"font", "TextButton", f_semi)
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
	# Chip (filtros, gritos do corner, seleções em grupo): o escolhido vira fita.
	th.add_type("ChipButton")
	th.set_type_variation("ChipButton", "Button")
	var picked: Color = lv(UIColors.INK, Color("#F1EEE8"))
	_button_states(th, "ChipButton",
		sb(lv(UIColors.SURFACE_3, UIColors.SURFACE_2), 0, clear, 0, 16, 6),
		sb(lv(Color("#D2CEC4"), UIColors.SURFACE_3), 0, clear, 0, 16, 6),
		TapeBox.make(picked, 16, 6, 4.0),
		sb(UIColors.SURFACE, 0, clear, 0, 16, 6))
	_button_colors(th, "ChipButton", UIColors.TEXT, lv(Color.WHITE, UIColors.INK))
	th.set_font(&"font", "ChipButton", f_cond)
	th.set_font_size(&"font_size", "ChipButton", 22)
	# Abas (seções de uma tela): o nome aceso e um pedaço de fita vermelha embaixo.
	th.add_type("TabButton")
	th.set_type_variation("TabButton", "Button")
	_button_states(th, "TabButton", sb(clear, 0, clear, 0, 12, 10), sb(Color(tint, 0.05), 0, clear, 0, 12, 10),
		TapeBox.mark(UIColors.L_RED, 7.0, 10.0, 12, 10), sb(clear, 0, clear, 0, 12, 10))
	_button_colors(th, "TabButton", UIColors.DIM, UIColors.TEXT)
	th.set_font(&"font", "TabButton", Fonts.condensed(600))
	th.set_font_size(&"font_size", "TabButton", 24)
	# Segmento (seletor compacto dentro da trilha "Segment"): a escolha é um pedaço de fita branca. O
	# vermelho fica para a ação principal da tela.
	th.add_type("SegmentButton")
	th.set_type_variation("SegmentButton", "Button")
	_button_states(th, "SegmentButton", sb(clear, 0, clear, 0, 8, 6), sb(Color(tint, 0.06), 0, clear, 0, 8, 6),
		TapeBox.make(picked, 8, 6, 4.0), sb(clear, 0, clear, 0, 8, 6))
	_button_colors(th, "SegmentButton", UIColors.MUTED, lv(Color.WHITE, UIColors.INK))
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
	# Camada clicável ATRÁS do conteúdo da linha (ver UIKit.attach_row_overlay): a fita é cheia.
	th.add_type("RowOverlay")
	th.set_type_variation("RowOverlay", "Button")
	var held := TapeBox.make(Color("#232325") if not UIColors.light else Color("#E7E4DC"), 0, 0, 7.0)
	held.spill = Vector2(8, 8)
	var near := TapeBox.make(Color("#19191A") if not UIColors.light else Color("#EFEDE6"), 0, 0, 7.0)
	near.spill = Vector2(8, 8)
	_button_states(th, "RowOverlay", empty, near, held, empty)
	# Na linha, o foco é a fita cinza inteira; o nome do atleta ganha a vermelha (NamePlate).
	th.set_stylebox(&"focus", "RowOverlay", held)
	_button_colors(th, "RowOverlay", UIColors.TEXT, UIColors.TEXT)
	# Camada clicável POR CIMA do desenho (cartaz, ingresso, recorte de jornal): só um véu. O cinza do meio
	# escurece o papel claro e clareia a foto escura.
	th.add_type("CoverOverlay")
	th.set_type_variation("CoverOverlay", "Button")
	_button_states(th, "CoverOverlay", empty, sb(Color(0.5, 0.5, 0.5, 0.14), 0, clear, 0, 0, 0), sb(Color(0.5, 0.5, 0.5, 0.28), 0, clear, 0, 0, 0), empty)
	var frame := sb(clear, 0, UIColors.L_RED, 4, 0, 0)
	frame.draw_center = false
	th.set_stylebox(&"focus", "CoverOverlay", frame)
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


## Bloco de programa de luta: sem caixa. Um fio grosso em cima abre o bloco, e o conteúdo usa a largura
## inteira da folha, alinhado com o título da tela.
func _sheet() -> StyleBoxFlat:
	var s := sb(Color(0, 0, 0, 0), 0, UIColors.TEXT, 0, 0, 0)
	s.border_color = lv(UIColors.TEXT, UIColors.D_LINE)
	s.border_width_top = 3
	s.content_margin_top = 16
	s.content_margin_bottom = 10
	return s


func _panels(th: Theme) -> void:
	var clear := Color(0, 0, 0, 0)
	var hair: Color = UIColors.LINE
	th.set_stylebox(&"panel", "PanelContainer", StyleBoxEmpty.new())
	th.set_stylebox(&"panel", "Panel", sb(UIColors.SURFACE, 0))
	# A diferença de tom separa o papel dos painéis vizinhos.
	_panel_var(th, "Card", _sheet())
	# O destaque usa a cor de fundo. As margens mantêm a posição dos controles.
	_panel_var(th, "CardHighlight", sb(UIColors.SURFACE_2, 0, clear, 0, 20, 18))
	_panel_var(th, "CardInset", sb(lv(UIColors.SURFACE_2, UIColors.BG), 0, clear, 0, 16, 12))
	# Faixa preta (a próxima luta, o cartaz da semana): no claro é o bloco de peso da tela.
	_panel_var(th, "InkBand", sb(UIColors.INK, 0, clear, 0, 20, 18))
	# Linha de lista: sem fundo, um filete fino embaixo separa da próxima.
	var row := sb(clear, 0, clear, 0, 4, 10)
	row.border_color = hair
	row.border_width_bottom = 1
	_panel_var(th, "RowPanel", row)
	# Uma opção entre outras (folha de decisão, conversa, plano): a mesma linha, com mais altura para o dedo.
	var choice := row.duplicate() as StyleBoxFlat
	choice.content_margin_top = 14
	choice.content_margin_bottom = 14
	_panel_var(th, "CardFlat", choice)
	_panel_var(th, "Pill", sb(UIColors.SURFACE_3, 0, clear, 0, 10, 2))
	# Caixa que agrupa SegmentButtons
	_panel_var(th, "Segment", sb(lv(UIColors.L_SURFACE_3, UIColors.D_SURFACE_2), 0, clear, 0, 3, 3))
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
	nav.border_color = UIColors.LINE
	nav.border_width_top = 2
	_panel_var(th, "BottomBar", nav)
	# O que abre por cima da tela é papel rasgado: a folha no alto, o diálogo nas duas pontas.
	_panel_var(th, "Sheet", TornBox.make(UIColors.SURFACE, 24, 30, 22))
	_panel_var(th, "Dialog", TornBox.make(UIColors.SURFACE, 26, 32, 32, true))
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
