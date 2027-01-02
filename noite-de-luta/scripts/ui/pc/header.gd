extends VBoxContainer
## A barra do alto no PC: as áreas pelo nome, como na barra do celular, depois o que o jogador confere a
## toda hora (data, caixa, mensagens) e, na ponta, a tecla vermelha do tempo. Numa tela de dentro, o voltar toma o
## canto do alto e a linha de baixo traz o nome da tela (menos quando a página já o traz impresso). Os controles são mantidos entre atualizações de caixa, semana e
## pendências para que o foco do teclado não se perca.

const HIGH := 76.0
## Corpo das palavras: o maior em que a fileira inteira cabe na janela.
const WORD_MAX := 28
const WORD_MIN := 17
const PAD := 12.0

var key: AdvanceKey
var _stamp: Array = []
var _words: Dictionary = {}
var _small: Array[Button] = []
var _active := ""
var _funds: Button
var _date: Label
var _mail: Button
var _title: Label
var _sub: Label
var _named: Control


func _init() -> void:
	name = "PCHeader"
	add_theme_constant_override(&"separation", 0)
	z_index = 1
	resized.connect(_fit)


func sync(screen: BaseScreen, back: bool) -> void:
	var career := screen.show_nav and GameManager.has_career()
	visible = screen.show_top or career
	if not visible:
		return
	var w := GameManager.world
	var role := w.role if career else ""
	var stamp := [career, role, back, I18n.lang]
	if stamp != _stamp:
		_stamp = stamp
		UIKit.clear(self)
		_build(role, career, back)
	if career:
		_active = "competicao" if screen.screen_name == "competicao" else UIManager.area
		for tab: String in _words:
			var on := tab == _active
			(_words[tab] as Button).add_theme_color_override(&"font_color", Color.WHITE if on else UIColors.D_MUTED)
			(_words[tab] as Button).queue_redraw()
		var team := w.user_team()
		_funds.text = Fmt.money(team.balance)
		_funds.add_theme_color_override(&"font_color", UIColors.ON_INK if team.balance >= 0 else UIColors.INK_LOSS)
		_date.text = GameWorld.week_short(w.week)
		var count := preload("res://scripts/systems/athlete_career.gd").pending(w) if role == "atleta" else Inbox.pending(w).size()
		_mail.text = I18n.t("Mensagens") + ("  %d" % count if count > 0 else "")
		_mail.add_theme_color_override(&"font_color", Color.WHITE if count > 0 else UIColors.D_MUTED)
		key.sync(w, screen)
		_fit()
	if is_instance_valid(_title):
		_title.text = I18n.t(screen.screen_title).to_upper()
		_sub.text = I18n.t(screen.screen_subtitle)
		_named.visible = not career or not is_instance_valid(screen.big_title)


func _build(role: String, career: bool, back: bool) -> void:
	_title = null
	_sub = null
	_words.clear()
	_small.clear()
	if career:
		add_child(_band(_career_row(role, back), HIGH))
	if back or not career:
		var info := UIKit.hbox(14)
		if back and not career:
			info.add_child(_go_back())
		_title = Label.new()
		_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_title.add_theme_font_override(&"font", Fonts.cut(900.0, 66.0))
		_title.add_theme_font_size_override(&"font_size", 38)
		_title.add_theme_color_override(&"font_color", Color.WHITE)
		info.add_child(_title)
		_sub = _dim()
		_sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		info.add_child(_sub)
		_named = _band(info, 58.0 if career else HIGH)
		add_child(_named)


func _go_back() -> Button:
	var go := UIKit.icon_button("back", UIManager.handle_back, I18n.t("Voltar") + "   [Esc]")
	go.custom_minimum_size = Vector2(54, 54)
	go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return go


func _dim() -> Label:
	var l := UIKit.label("", "Small")
	l.add_theme_color_override(&"font_color", UIColors.D_MUTED)
	return l


## Faixa preta com uma linha fina embaixo.
func _band(row: Control, high: float) -> PanelContainer:
	var p := PanelContainer.new()
	p.theme = Autoloads.dark_theme()
	p.custom_minimum_size.y = high
	var box := StyleBoxFlat.new()
	box.bg_color = UIColors.INK
	box.border_color = UIColors.INK_LINE
	box.border_width_bottom = 1
	box.content_margin_left = 24
	p.add_theme_stylebox_override(&"panel", box)
	p.add_child(row)
	return p


func _career_row(role: String, back: bool) -> HBoxContainer:
	var row := UIKit.hbox(0)
	if back:
		row.add_child(_go_back())
	else:
		var logo := TextureRect.new()
		logo.texture = BrandLogo.EMBLEM
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		logo.custom_minimum_size = Vector2(44, 44)
		logo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(logo)
		row.add_child(UIKit.gap(10))
	var tabs: Array = BottomNav.TABS_BY_ROLE[role]
	for i in tabs.size():
		var area: String = tabs[i][0]
		_area(row, area, I18n.t(tabs[i][1]), UIManager.switch_area.bind(area), str(i + 1))
	_area(row, "competicao", I18n.t("Mundo"), UIManager.push.bind("competicao"), "")
	row.add_child(UIKit.spacer())
	_date = _dim()
	_date.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_date)
	_funds = _side(row, "", UIManager.open_cash, I18n.t("Caixa"))
	_funds.name = "MoneyTap"
	_mail = _side(row, "", UIManager.push.bind("inbox"), I18n.t("Caixa de entrada") + "   [I]")
	_side(row, I18n.t("Buscar"), UIManager.main.desktop.search, I18n.t("Seções e atletas") + "   [Ctrl + F]")
	_side(row, I18n.t("Opções"), UIManager.push.bind("settings"), I18n.t("Opções") + "   [F2]")
	row.add_child(UIKit.gap(10))
	key = AdvanceKey.new()
	key.hangs = true
	row.add_child(key)
	return row


## Mede a fileira inteira e escolhe o maior corpo em que ela cabe. A data é a primeira a sair.
func _fit() -> void:
	if _words.is_empty() or size.x < 200.0:
		return
	_date.visible = true
	var px := WORD_MAX
	while px > WORD_MIN and _span(px) > size.x:
		px -= 1
	_date.visible = px >= 20
	for b: Button in _words.values():
		b.add_theme_font_size_override(&"font_size", px)
	for b: Button in _small:
		b.add_theme_font_size_override(&"font_size", px if b == _funds else px - 4)
	key.custom_minimum_size.x = _key_width(px)


func _key_width(px: int) -> float:
	return px * 7.0


func _span(px: int) -> float:
	var total := 24.0 + 44.0 + 20.0 + 24.0 + _key_width(px)
	if px >= 20:
		total += _date.get_minimum_size().x
	for b: Button in _words.values():
		total += b.get_theme_font(&"font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + PAD * 2.0
	for b: Button in _small:
		total += b.get_theme_font(&"font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px if b == _funds else px - 4).x + PAD * 2.0
	return total


## O nome de uma área, com a tira de fita vermelha embaixo na área aberta.
func _area(row: HBoxContainer, area: String, text: String, go: Callable, shortcut: String) -> void:
	var b := _word(text.to_upper(), Fonts.cut(800.0, 66.0), go)
	b.tooltip_text = text + ("   [%s]" % shortcut if shortcut != "" else "")
	b.accessibility_name = text
	b.draw.connect(func():
		if _active != area:
			return
		var px := b.get_theme_font_size(&"font_size")
		var wide := b.get_theme_font(&"font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		TapeBox.paint(b.get_canvas_item(), Rect2((b.size.x - wide) * 0.5 - 4.0, b.size.y * 0.5 + px * 0.5 + 4.0, wide + 8.0, 7.0), UIColors.L_RED, 3.0, 0.0, 0.0, false))
	_words[area] = b
	row.add_child(b)


func _side(row: HBoxContainer, text: String, go: Callable, tip: String) -> Button:
	var b := _word(text, Fonts.cut(700.0, 84.0), go)
	b.tooltip_text = tip
	_small.append(b)
	row.add_child(b)
	return b


func _word(text: String, font: Font, go: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size.y = HIGH - 1.0
	b.add_theme_font_override(&"font", font)
	b.add_theme_color_override(&"font_color", UIColors.D_MUTED)
	for state: StringName in [&"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_hover_pressed_color"]:
		b.add_theme_color_override(state, Color.WHITE)
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled", &"hover_pressed", &"focus"]:
		var box := StyleBoxFlat.new()
		box.draw_center = false
		box.content_margin_left = PAD
		box.content_margin_right = PAD
		if state == &"focus":
			box.border_color = Color.WHITE
			box.set_border_width_all(3)
		b.add_theme_stylebox_override(state, box)
	b.pressed.connect(func():
		if GameManager.turning:
			return
		Sfx.click()
		go.call())
	return b
