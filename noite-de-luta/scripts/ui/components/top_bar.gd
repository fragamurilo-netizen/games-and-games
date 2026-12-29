class_name TopBar
extends PanelContainer
## Barra superior: voltar, selo da equipe, título e saldo. Montada em código.
## Desde a 1.67 é sempre preta, como o cabeçalho do site de uma liga grande: nos menus é uma faixa
## preta (tema escuro e as cores ON_INK/INK_* de UIColors; desde a 1.68 também nos menus do modo
## escuro, com um filete grafite embaixo); nas telas de noite fica transparente sobre o fundo da
## noite, como antes.

signal back_pressed
signal mail_pressed
signal menu_pressed
signal money_pressed

var back_btn: Button
var badge: TeamBadge
var title_lbl: Label
var subtitle_lbl: Label
var money_lbl: Label
var mail_btn: Button
## Três tracinhos no canto direito (1.72): abre o Menu com a busca e todas as seções.
var menu_btn: Button
var search_btn: Button
var _mail_badge: CountBadge
var _money_box: PanelContainer
var _coin: TextureRect
var _cash := 0.0
var _cash_team := -1
## Tela de noite à vista (luta, gala, abertura): a barra fica transparente sobre a arena. Nos menus,
## claros ou escuros, ela é a faixa preta.
var night := false

const TITLE_MAX := 33
const TITLE_MIN := 20
const SUB_MAX := UITokens.F_BODY_SMALL
const SUB_MIN := 16


func _ready() -> void:
	# Letra clara e ícones brancos em qualquer tela: a barra usa o tema escuro.
	theme = Autoloads.dark_theme()
	var row := UIKit.hbox(6)
	add_child(row)
	back_btn = Button.new()
	back_btn.theme_type_variation = "IconButton"
	back_btn.custom_minimum_size = Vector2(72, 72)
	back_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back_btn.tooltip_text = "Voltar"
	back_btn.expand_icon = true
	back_btn.icon = UIKit.icon("back")
	back_btn.pressed.connect(func():
		Sfx.play("back", -6.0)
		back_pressed.emit())
	row.add_child(back_btn)
	badge = TeamBadge.new()
	badge.custom_minimum_size = Vector2(56, 56)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(badge)
	var titles := UIKit.vbox(-4)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(titles)
	title_lbl = UIKit.label("CagePulse MMA", "Screen")
	title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_lbl.add_theme_font_size_override(&"font_size", TITLE_MAX)
	# A letra de cartaz dos menus (Saira mais comprimida que a do tema escuro): o nome inteiro cabe.
	var menus_theme := ThemeDB.get_project_theme()
	if menus_theme != null and menus_theme.has_font(&"font", &"Screen"):
		title_lbl.add_theme_font_override(&"font", menus_theme.get_font(&"font", &"Screen"))
	title_lbl.resized.connect(_fit_title)
	titles.add_child(title_lbl)
	subtitle_lbl = UIKit.label("", "Small")
	subtitle_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	subtitle_lbl.resized.connect(_fit_title)
	titles.add_child(subtitle_lbl)
	mail_btn = Button.new()
	mail_btn.theme_type_variation = "IconButton"
	mail_btn.custom_minimum_size = Vector2(56, 64)
	mail_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mail_btn.tooltip_text = "Caixa de entrada"
	mail_btn.expand_icon = true
	mail_btn.icon = UIKit.icon("mail")
	mail_btn.visible = false
	mail_btn.pressed.connect(func():
		Sfx.click()
		mail_pressed.emit())
	_mail_badge = CountBadge.new()
	mail_btn.add_child(_mail_badge)
	row.add_child(mail_btn)
	# O caixa numa cápsula, com a moeda dourada.
	_money_box = PanelContainer.new()
	var mb := StyleBoxFlat.new()
	mb.bg_color = UIColors.SURFACE_3
	mb.set_corner_radius_all(UITokens.CUT_SM + 2)
	mb.corner_detail = 1
	mb.content_margin_left = 12
	mb.content_margin_right = 16
	mb.content_margin_top = 6
	mb.content_margin_bottom = 6
	mb.anti_aliasing = true
	_money_box.add_theme_stylebox_override(&"panel", mb)
	_money_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_money_box.mouse_filter = Control.MOUSE_FILTER_PASS
	_money_box.custom_minimum_size.y = 56
	var mr := UIKit.hbox(6)
	mr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var coin := UIKit.icon_rect("money", 24, UIColors.GOLD)
	_coin = coin
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mr.add_child(coin)
	money_lbl = UIKit.label("", "Stat")
	money_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	money_lbl.add_theme_font_size_override(&"font_size", 23)
	if menus_theme != null and menus_theme.has_font(&"font", &"Stat"):
		money_lbl.add_theme_font_override(&"font", menus_theme.get_font(&"font", &"Stat"))
	mr.add_child(money_lbl)
	_money_box.add_child(mr)
	var tap := Button.new()
	tap.name = "MoneyTap"
	tap.flat = true
	tap.accessibility_name = I18n.t("Caixa")
	tap.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state: StringName in [&"normal", &"hover", &"pressed", &"focus"]:
		var sheet := StyleBoxFlat.new()
		sheet.bg_color = Color(1, 1, 1, 0.12 if state == &"pressed" else 0.0)
		if state == &"focus":
			sheet.border_color = Color.WHITE
			sheet.set_border_width_all(2)
		# Cobre a cápsula inteira, com folga em cima e embaixo para o dedo.
		sheet.expand_margin_left = 12
		sheet.expand_margin_right = 16
		sheet.expand_margin_top = 6
		sheet.expand_margin_bottom = 6
		tap.add_theme_stylebox_override(state, sheet)
	tap.pressed.connect(func():
		Sfx.click()
		money_pressed.emit())
	_money_box.add_child(tap)
	row.add_child(_money_box)
	search_btn = Button.new()
	search_btn.theme_type_variation = "IconButton"
	search_btn.custom_minimum_size = Vector2(52, 64)
	search_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	search_btn.tooltip_text = I18n.t("Pesquisar lutadores")
	search_btn.accessibility_name = search_btn.tooltip_text
	search_btn.expand_icon = true
	search_btn.icon = UIKit.icon("search")
	search_btn.visible = false
	search_btn.pressed.connect(func():
		var screen := UIManager.current()
		if screen != null and screen.has_method("focus_athletes"):
			screen.focus_athletes()
		else:
			UIManager.push("secoes", {"athletes": true}))
	row.add_child(search_btn)
	menu_btn = Button.new()
	menu_btn.theme_type_variation = "IconButton"
	menu_btn.custom_minimum_size = Vector2(56, 64)
	menu_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	menu_btn.tooltip_text = "Menu"
	menu_btn.expand_icon = true
	menu_btn.icon = UIKit.icon("menu")
	menu_btn.visible = false
	menu_btn.pressed.connect(func():
		Sfx.click()
		menu_pressed.emit())
	row.add_child(menu_btn)


func set_state(title: String, subtitle: String, show_back: bool, team: Team, show_cash: bool = true) -> void:
	queue_redraw()
	back_btn.visible = show_back
	title_lbl.text = title
	_fit_title.call_deferred()
	subtitle_lbl.text = subtitle
	subtitle_lbl.visible = subtitle != ""
	badge.visible = team != null and not show_back
	_money_box.visible = team != null and show_cash
	_paint()
	if team != null and not show_cash:
		# O saldo que estava à vista fica guardado: quando a barra voltar a mostrar, ele conta daqui.
		badge.team = team
	elif team != null:
		badge.team = team
		var base := UIColors.ON_INK if team.balance >= 0 else UIColors.INK_LOSS
		money_lbl.add_theme_color_override(&"font_color", base)
		# O saldo mudou com a barra à vista (mesma equipe): o número conta até o valor novo e
		# pisca verde ou vermelho. Entrar dinheiro tem som; sair, não.
		if _cash_team == team.id and absf(team.balance - _cash) >= 1.0 and is_visible_in_tree() and Anim.on():
			var up := team.balance > _cash
			Anim.count(money_lbl, _cash, team.balance, func(v: float) -> String: return Fmt.money(v), 0.6)
			Anim.flash(money_lbl, UIColors.INK_GAIN if up else UIColors.INK_LOSS, base, 1.0)
			if up:
				DashKit.later(0.25, "cash", -11.0)
		else:
			money_lbl.text = Fmt.money(team.balance)
		_cash = team.balance
		_cash_team = team.id
	else:
		_cash_team = -1


## Faixa preta nos menus (claros e escuros); transparente sobre a arena nas telas de noite. A
## cápsula do caixa, a moeda e a bolinha do envelope acompanham.
func _paint() -> void:
	var menus := not night
	if menus:
		var bar := StyleBoxFlat.new()
		bar.bg_color = UIColors.INK
		bar.content_margin_left = UITokens.GUTTER
		bar.content_margin_right = UITokens.GUTTER
		bar.content_margin_top = 8
		bar.content_margin_bottom = 8
		if not UIColors.light:
			# No modo escuro o papel também é quase preto: um filete grafite separa a barra.
			bar.border_color = UIColors.INK_LINE
			bar.border_width_bottom = 1
		add_theme_stylebox_override(&"panel", bar)
	else:
		remove_theme_stylebox_override(&"panel")
	var mb := _money_box.get_theme_stylebox(&"panel") as StyleBoxFlat
	if mb != null:
		mb.bg_color = UIColors.INK_2 if menus else UIColors.SURFACE_3
		mb.border_color = UIColors.INK_LINE
		mb.set_border_width_all(1 if menus else 0)
		mb.set_corner_radius_all(0 if menus else UITokens.CUT_SM + 2)
	if _coin != null:
		_coin.modulate = UIColors.INK_ACCENT
		# 1.72: nos menus o caixa vai só com o número (como os números da faixa preta do site);
		# o espaço da moeda fica para o título e o subtítulo, que antes cortavam com reticências.
		_coin.visible = not menus
	_mail_badge.ring = UIColors.INK if menus else UIColors.BG


## Título ou apoio longo no celular: a letra encolhe antes de cortar com reticências.
func _fit_title() -> void:
	_fit(title_lbl, title_lbl.text.to_upper() if title_lbl != null else "", TITLE_MAX, TITLE_MIN)
	_fit(subtitle_lbl, subtitle_lbl.text if subtitle_lbl != null else "", SUB_MAX, SUB_MIN)


func _fit(l: Label, text: String, top: int, low: int) -> void:
	if l == null or l.size.x <= 8.0:
		return
	var font := l.get_theme_font(&"font")
	var fs := top
	while fs > low and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > l.size.x:
		fs -= 1
	if l.get_theme_font_size(&"font_size") != fs:
		l.add_theme_font_size_override(&"font_size", fs)


## Envelope da caixa de entrada, com o número de mensagens não lidas.
func set_mail(shown: bool, count: int) -> void:
	mail_btn.visible = shown
	# Chegou pendência nova com o envelope à vista: ele dá um pulso.
	if shown and count > _mail_badge.count and mail_btn.is_visible_in_tree():
		Anim.pulse(mail_btn, 1.18, 0.4)
	_mail_badge.count = count


func set_menu(shown: bool) -> void:
	menu_btn.visible = shown
	search_btn.visible = shown


## Bolinha com número no canto de um botão.
class CountBadge extends Control:
	var count := 0:
		set(v):
			if v != count:
				count = v
				queue_redraw()
	## Contorno da bolinha: a cor da barra por trás dela (preta nos menus).
	var ring := UIColors.INK:
		set(v):
			if v != ring:
				ring = v
				queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		if count <= 0:
			return
		var txt := str(count) if count < 100 else "99"
		var font := get_theme_default_font()
		var fs := 17
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var w := maxf(24.0, tw + 12.0)
		var r := Rect2(size.x - w - 2.0, 4.0, w, 24.0)
		var sb := StyleBoxFlat.new()
		sb.bg_color = UIColors.L_RED
		sb.border_color = ring
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(6)
		sb.corner_detail = 1
		sb.anti_aliasing = true
		draw_style_box(sb, r)
		draw_string(font, Vector2(r.position.x + (w - tw) * 0.5, r.position.y + 18.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
