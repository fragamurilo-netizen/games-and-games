extends RefCounted
## Peças exclusivas da edição horizontal. Fontes compartilhadas por tamanho de corte,
## sem material animado ou processamento por quadro nos painéis de navegação.

const Art := preload("res://scripts/ui/components/menu_art.gd")
const ALEX := "alex-pereira"
const KAYLA := "kayla-harrison"
const ILIA := "ilia-topuria"
const BELTS := "alex-cinturoes"
const BOXING := "boxe"
const RED := Color("#EF1934")
const ACTIVE := Color("#DA0A25")
const INK := UIColors.D_BG
const PANEL := UIColors.D_SURFACE
const MUTED := UIColors.D_MUTED
const RULE := UIColors.D_LINE
const WHITE := UIColors.D_TEXT
const WIDE := Control.SIZE_EXPAND_FILL

static var _faces := {}


static func face(heavy: bool = true, spacing: int = 0) -> Font:
	var key := Vector2i(int(heavy), spacing)
	if not _faces.has(key):
		_faces[key] = Fonts.condensed(650, spacing) if heavy else Fonts.ui(650, 95, spacing)
	return _faces[key]


static func line(text: String, px: int, color := WHITE, heavy := true, track := 0) -> Label:
	var l := Label.new()
	l.text = text
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override(&"font", face(heavy, track))
	l.add_theme_font_size_override(&"font_size", px)
	l.add_theme_color_override(&"font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func fitted(text: String, px: int, color := WHITE, heavy := true) -> Label:
	var l := line(text, px, color, heavy)
	l.size_flags_horizontal = WIDE
	return UIKit.fit_font(l, maxi(18, floori(px * 0.60)))


static func strip(color: Color, width: int = 0, height: int = 1) -> ColorRect:
	var c := ColorRect.new()
	c.custom_minimum_size = Vector2(width, height)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.color = color
	return c


static func surface(color: Color, inset: int = 0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_content_margin_all(inset)
	return box


static func panel(child: Control, color := PANEL, inset := 0) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override(&"panel", surface(color, inset))
	p.add_child(child)
	return p


static func gradient(parent: Control, start: Color, end: Color, horizontal := true) -> void:
	var g := Gradient.new()
	g.set_color(0, start)
	g.set_color(1, end)
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill_to = Vector2.RIGHT if horizontal else Vector2.DOWN
	t.width = 128 if horizontal else 2
	t.height = 2 if horizontal else 128
	var veil := TextureRect.new()
	veil.texture = t
	veil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(veil)


static func emblem(px: int) -> TextureRect:
	var logo := TextureRect.new()
	logo.texture = BrandLogo.EMBLEM
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo.custom_minimum_size = Vector2(px, px)
	logo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return logo


static func wordmark(px: int) -> Label:
	var logo := line("CAGEPULSE", px)
	var font := Fonts.saira(900, 70, -1)
	font.variation_transform = Transform2D(Vector2(1, 0.14), Vector2.DOWN, Vector2.ZERO)
	logo.add_theme_font_override(&"font", font)
	return logo


static func button(text: String, cb: Callable, icon: String = "", hot: bool = false, px: int = 23) -> Button:
	var b := Button.new()
	b.text = text.to_upper()
	b.accessibility_name = text
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size.y = 52
	b.add_theme_font_override(&"font", face())
	b.add_theme_font_size_override(&"font_size", px)
	b.add_theme_constant_override(&"h_separation", 10)
	if icon != "":
		b.icon = UIKit.icon(icon)
		b.add_theme_constant_override(&"icon_max_width", 24)
	for mode: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var color := ACTIVE if hot else PANEL
		if mode == "hover":
			color = RED if hot else Color("#353943")
		elif mode == "pressed":
			color = Color("#A6071B")
		elif mode == "focus":
			color = Color.TRANSPARENT
		elif mode == "disabled":
			color = INK
		var box := surface(color)
		box.content_margin_left = 16
		box.content_margin_right = 16
		if mode == "focus":
			box.border_color = WHITE
			box.set_border_width_all(2)
		b.add_theme_stylebox_override(mode, box)
		b.add_theme_color_override("font_" + mode + "_color", WHITE)
		b.add_theme_color_override("icon_" + mode + "_color", WHITE)
	b.add_theme_color_override(&"font_color", WHITE)
	b.add_theme_color_override(&"icon_normal_color", WHITE)
	b.pressed.connect(func():
		if GameManager.turning:
			return
		Sfx.click()
		cb.call())
	return b


static func text_button(text: String, cb: Callable, icon: String = "", px: int = 21) -> Button:
	var b := button(text, cb, icon, false, px)
	b.add_theme_stylebox_override(&"normal", surface(Color.TRANSPARENT, 8))
	b.add_theme_color_override(&"font_color", MUTED)
	return b


static func shortcut(key: String, text: String, cb: Callable) -> Button:
	var b := text_button(text, cb, "", 19)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var box := surface(Color.TRANSPARENT)
	var width := 62 if key.length() > 3 else 46
	box.content_margin_left = width + 17
	box.content_margin_right = 10
	b.add_theme_stylebox_override(&"normal", box)
	var hover := box.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#FFFFFF14")
	b.add_theme_stylebox_override(&"hover", hover)
	b.add_theme_stylebox_override(&"pressed", hover)
	b.draw.connect(func():
		var box_rect := Rect2(7, (b.size.y - 27) * 0.5, width, 27)
		b.draw_rect(box_rect, MUTED, false, 2.0)
		b.draw_string(face(false), box_rect.position + Vector2(0, 19), key, HORIZONTAL_ALIGNMENT_CENTER, width, 17, WHITE))
	return b


static func tile(name: String, sub: String, image: String, cb: Callable, focus := Vector2(0.5, 0.45)) -> Button:
	var b := button("", cb)
	b.accessibility_name = name
	b.size_flags_horizontal = WIDE
	b.custom_minimum_size.y = 140
	var layer := Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.clip_contents = true
	if image.begins_with("res://") or image == Art.PLAYER:
		Art.photo(layer, image, Color(0.94, 0.94, 0.96), focus)
		gradient(layer, Color("#05060906"), Color("#050609FC"), false)
		gradient(layer, Color("#05060966"), Color("#05060900"))
	else:
		var accent: Color = {"users": Color("#D79745"), "clock": Color("#FF4A46"), "globe": Color("#629FDC"), "tactics": Color("#65B7A5"), "play": Color("#F23A52")}.get(image, RED)
		var mark := UIKit.icon(image)
		layer.draw.connect(func():
			var w := layer.size.x
			var h := layer.size.y
			layer.draw_rect(Rect2(Vector2.ZERO, layer.size), Color("#16191E"))
			Ringside.slash(layer, w * 0.75, 0, w * 0.55, h, Color(accent, 0.16))
			Ringside.slash(layer, w * 0.75 - 7, 0, 3, h, Color(accent, 0.50))
			var side := minf(h * 0.60, w * 0.21)
			if mark != null:
				layer.draw_texture_rect(mark, Rect2(w * 0.83 - side * 0.5, h * 0.5 - side * 0.5, side, side), false, accent))
	b.add_child(layer)
	var text := UIKit.vbox(0)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(fitted(name.to_upper(), 34))
	text.add_child(fitted(sub, 19, MUTED, false))
	text.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	text.offset_left = 20
	text.offset_right = -16 if image.begins_with("res://") or image == Art.PLAYER else -110
	text.offset_top = -97
	text.offset_bottom = -17
	layer.add_child(text)
	var edge := strip(RED, 0, 5)
	edge.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	edge.offset_top = -5
	edge.hide()
	layer.add_child(edge)
	var update := func():
		edge.visible = b.has_focus() or b.is_hovered()
		layer.modulate = Color.WHITE if edge.visible else Color(0.88, 0.88, 0.88)
	for signal_name: String in ["focus_entered", "focus_exited", "mouse_entered", "mouse_exited"]:
		b.connect(signal_name, update)
	return b


static func controls() -> void:
	var body := UIKit.vbox(17)
	body.set_meta(&"pc_wide", true)
	body.add_child(line(I18n.t("CONTROLES DO PC"), 38, UIColors.TEXT))
	var grid := UIKit.hbox(32)
	grid.add_child(_commands(I18n.t("NAVEGAÇÃO"), [
		["F11  /  ALT + ENTER", I18n.t("Tela cheia ou janela")],
		["ESC  /  MOUSE 4", I18n.t("Voltar")],
		["TAB  /  SHIFT + TAB", I18n.t("Mudar o foco")],
		["ENTER", I18n.t("Selecionar")],
		["Q  /  E", I18n.t("Capa anterior") + "   ·   " + I18n.t("Próxima capa")],
		["X", I18n.t("Demonstração") + "   ·   " + I18n.t("Lessa × Brook")],
		["Y", "%s × %s   ·   77 kg" % [I18n.t("Boxe"), I18n.t("Wrestling")]],
		["PG UP  /  PG DN", I18n.t("Rolar a página")],
		["HOME  /  END", I18n.t("Início ou fim da lista")],
		["F2", I18n.t("Opções")]]))
	grid.add_child(_commands(I18n.t("CARREIRA E TRANSMISSÃO"), [
		["1 – 5", I18n.t("Trocar de área")],
		["I", I18n.t("Caixa de entrada")],
		["CTRL + F", I18n.t("Buscar atletas e seções")],
		[I18n.t("ESPAÇO"), I18n.t("Pausar a luta ou retomar")],
		["V  /  T", I18n.t("Trocar câmera ou modo TV")],
		["1 – 3", I18n.t("Velocidade da luta")],
		[I18n.t("ESQ.  /  DIR."), I18n.t("Navegar no replay")]]))
	body.add_child(grid)
	body.add_child(line(I18n.t("CONTROLE DIRETO"), 24, UIColors.TEXT))
	if AppSettings.fight_controls == "jogo":
		var actions := "WASD   %s     U / I   %s     J / K   %s     Q   %s     E   %s" % [I18n.t("Movimento"), I18n.t("Mãos"), I18n.t("Chutes"), I18n.t("Técnica"), I18n.t("Baixo")]
		var defense := "Shift   %s     C   %s     Shift + WASD   %s     V   %s" % [I18n.t("Bloqueio alto"), I18n.t("Bloqueio baixo"), I18n.t("Esquiva"), I18n.t("Câmera")]
		body.add_child(fitted(actions, 20, UIColors.TEXT, false))
		body.add_child(fitted(defense, 20, UIColors.TEXT, false))
	else:
		body.add_child(line(I18n.t("WASD   Mover     Q   Guarda     E   Esquiva     T   Sprawl     R   Base"), 20, UIColors.TEXT, false))
		body.add_child(line(I18n.t("Y U I O   /   H J K L   Ações     F   Mais e escola     V   Câmera"), 20, UIColors.TEXT, false))
	var close := UIKit.hbox(10)
	close.add_child(button(I18n.t("Fechar"), UIManager.close_modal, "", true))
	close.add_child(button(I18n.t("Controle USB ou Bluetooth"),preload("res://scripts/ui/controller_nav.gd").guide))
	body.add_child(close)
	UIManager.show_modal(body)


static func _commands(title: String, pairs: Array) -> VBoxContainer:
	var col := UIKit.vbox(8)
	col.size_flags_horizontal = WIDE
	col.add_child(line(title, 24, UIColors.TEXT))
	for pair: Array in pairs:
		var row := UIKit.hbox(16)
		var key := line(pair[0], 20)
		key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var chip := panel(key, PANEL, 6)
		chip.custom_minimum_size.x = 154
		row.add_child(chip)
		row.add_child(fitted(pair[1], 22, UIColors.TEXT, false))
		col.add_child(row)
	return col


## Mantém as métricas do tema existente para preservar telas que medem o texto
## antes de montar colunas. Controles e cartões têm contraste próprio de desktop.
static func game_theme(source: Theme) -> Theme:
	var t := source.duplicate() as Theme
	for entry: Array in [
			["Card", "panel", Color("#161920")], ["RowPanel", "panel", Color("#191C22")],
			["BottomBar", "panel", Color("#0D0F13")], ["Segment", "panel", Color("#17191F")],
			["PrimaryButton", "normal", ACTIVE], ["PrimaryButton", "hover", RED],
			["GhostButton", "normal", Color("#232731")], ["GhostButton", "hover", Color("#333C49")],
			["InkButton", "normal", Color("#3D4656")], ["InkButton", "hover", Color("#4A5669")],
			["RowOverlay", "hover", Color("#FFFFFF12")]]:
		var kind := StringName(entry[0])
		var state := StringName(entry[1])
		var base := source.get_stylebox(state, kind)
		if base is StyleBoxFlat:
			var box := base.duplicate() as StyleBoxFlat
			box.bg_color = entry[2]
			if kind == &"BottomBar":
				box.border_color = RULE
				box.border_width_top = 1
				box.content_margin_top = 9
				box.content_margin_bottom = 9
				box.content_margin_left = 18
				box.content_margin_right = 18
			t.set_stylebox(state, kind, box)
	for item: StringName in [&"PrimaryButton", &"InkButton", &"Title", &"Section", &"Screen", &"SegmentButton"]:
		t.set_font(&"font", item, face())
	return t


## A inclinação é local à edição de PC. Nunca altera a fonte dos placares.
static func headline() -> Font:
	if not _faces.has("console"):
		var title := Fonts.display().duplicate() as FontVariation
		title.variation_transform = Transform2D(Vector2(1,.12), Vector2.DOWN, Vector2.ZERO)
		_faces["console"] = title
	return _faces["console"]


static func bare(b: Button) -> void:
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "pressed", "hover", "focus", "disabled"]:
		b.add_theme_stylebox_override(state, empty)


## Realce com uma ponta inclinada e um só símbolo de confirmação.
static func ribbon(b: Control, down: bool, focused: bool) -> void:
	var w := b.size.x
	var h := b.size.y
	if minf(w, h) <= 4.:
		return
	var end := w - h * .23
	var red := Color("#AB0C21") if down else ACTIVE
	b.draw_colored_polygon(PackedVector2Array([Vector2(0,1),Vector2(w,1),Vector2(end,h-1),Vector2(0,h-1)]),red)
	if focused:
		b.draw_rect(Rect2(0,1,5,h-2),WHITE)
	var x := end - 26.
	var d := minf(10., h * .13)
	b.draw_polyline(PackedVector2Array([Vector2(x, h*.5-d), Vector2(x+d, h*.5), Vector2(x,h*.5+d)]), WHITE, 3, true)


static func banner(text: String, px: int, color := WHITE) -> Label:
	var label := fitted(text.to_upper(), px, color)
	label.add_theme_font_override(&"font", headline())
	return label


## Os atalhos de carreira têm o mesmo desenho de foco da lista de modos.
static func career_choice(title: String, sub: String, art: String, action: Callable) -> Button:
	var b := button("", action)
	b.accessibility_name = title
	b.tooltip_text = sub
	b.size_flags_horizontal = WIDE
	b.clip_contents = true
	bare(b)
	var stage := Control.new()
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(stage)
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.offset_bottom = -55
	Art.photo(stage, art, Color.WHITE, Vector2(.5, .38))
	var bar := Control.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -130
	bar.offset_bottom = -55
	var name_plate := banner(title, 43)
	bar.add_child(name_plate)
	name_plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	name_plate.offset_left = 25
	name_plate.offset_right = -72
	var copy := fitted(sub, 20, Color("#E1E4E8"), false)
	b.add_child(copy)
	copy.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	copy.offset_left = 19
	copy.offset_top = -55
	copy.offset_right = -14
	bar.draw.connect(func():
		if b.has_focus() or b.is_hovered():
			ribbon(bar, b.button_pressed, b.has_focus())
		else:
			bar.draw_rect(Rect2(Vector2.ZERO,bar.size),Color("#090A0DE6")))
	var refresh := func():
		var lit := b.has_focus() or b.is_hovered()
		stage.modulate = Color.WHITE if lit else Color(.77,.77,.79)
		bar.queue_redraw()
	for sig in [b.mouse_entered, b.mouse_exited, b.focus_entered, b.focus_exited, b.button_down, b.button_up]:
		sig.connect(refresh)
	refresh.call()
	return b
