class_name TopBar
extends PanelContainer
## O alto da tela: voltar ou o escudo da casa, o nome da tela e o caixa. Sempre preto; nas telas de noite
## fica transparente sobre a arena. A busca mora no Menu: aqui ela roubava a largura do título.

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
var _mail_badge: CountBadge
var _money_box: MarginContainer
var _titles: VBoxContainer
var _hushed := false
var _cash := 0.0
var _cash_team := -1
## Tela de noite à vista (luta, gala, abertura): a barra fica transparente sobre a arena. Nos menus,
## claros ou escuros, ela é a faixa preta.
var night := false

const TITLE_MAX := 36
const TITLE_MIN := 21
const SUB_MAX := UITokens.F_META
const SUB_MIN := 16


func _ready() -> void:
	# Letra clara em qualquer tela: a barra usa o tema escuro.
	theme = Autoloads.dark_theme()
	var row := UIKit.hbox(4)
	add_child(row)
	back_btn = _icon("back", I18n.t("Voltar"), Vector2(60, 72))
	back_btn.pressed.connect(func():
		Sfx.play("back", -6.0)
		back_pressed.emit())
	row.add_child(back_btn)
	badge = TeamBadge.new()
	badge.custom_minimum_size = Vector2(58, 58)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(badge)
	var titles := UIKit.vbox(-5)
	_titles = titles
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(UIKit.gap(8))
	row.add_child(titles)
	title_lbl = UIKit.label("CagePulse MMA", "Screen")
	title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_lbl.add_theme_font_size_override(&"font_size", TITLE_MAX)
	title_lbl.add_theme_font_override(&"font", Fonts.cut(900.0, 66.0))
	title_lbl.resized.connect(_fit_title)
	titles.add_child(title_lbl)
	subtitle_lbl = UIKit.label("", "Small")
	subtitle_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	subtitle_lbl.resized.connect(_fit_title)
	titles.add_child(subtitle_lbl)
	# O caixa é só o número: quem toca abre as contas.
	_money_box = MarginContainer.new()
	_money_box.add_theme_constant_override(&"margin_left", 10)
	_money_box.add_theme_constant_override(&"margin_right", 8)
	_money_box.custom_minimum_size.y = 66
	_money_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	money_lbl = UIKit.label("", "Stat")
	money_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	money_lbl.add_theme_font_override(&"font", Fonts.cut(800.0, 72.0))
	money_lbl.add_theme_font_size_override(&"font_size", 25)
	_money_box.add_child(money_lbl)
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
			sheet.set_border_width_all(3)
		sheet.expand_margin_left = 10
		sheet.expand_margin_right = 8
		tap.add_theme_stylebox_override(state, sheet)
	tap.pressed.connect(func():
		Sfx.click()
		money_pressed.emit())
	_money_box.add_child(tap)
	row.add_child(_money_box)
	mail_btn = _icon("mail", I18n.t("Caixa de entrada"), Vector2(56, 66))
	mail_btn.visible = false
	mail_btn.pressed.connect(func():
		Sfx.click()
		mail_pressed.emit())
	_mail_badge = CountBadge.new()
	mail_btn.add_child(_mail_badge)
	row.add_child(mail_btn)
	menu_btn = _icon("menu", "Menu", Vector2(56, 66))
	menu_btn.visible = false
	menu_btn.pressed.connect(func():
		Sfx.click()
		menu_pressed.emit())
	row.add_child(menu_btn)


func _icon(icon_name: String, tip: String, at_least: Vector2) -> Button:
	var b := Button.new()
	b.theme_type_variation = "IconButton"
	b.custom_minimum_size = at_least
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.tooltip_text = tip
	b.accessibility_name = tip
	b.expand_icon = true
	b.icon = UIKit.icon(icon_name)
	return b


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


## O nome sai da barra enquanto o cartaz da página já o mostra.
func hush(on: bool, slide := true) -> void:
	if on == _hushed and slide:
		return
	_hushed = on
	var to := 0.0 if on else 1.0
	if slide and Anim.on():
		_titles.create_tween().tween_property(_titles, "modulate:a", to, 0.12)
	else:
		_titles.modulate.a = to


## Faixa preta nos menus (claros e escuros); transparente sobre a arena nas telas de noite.
func _paint() -> void:
	if night:
		remove_theme_stylebox_override(&"panel")
	else:
		var bar := StyleBoxFlat.new()
		bar.bg_color = UIColors.INK
		bar.content_margin_left = UITokens.GUTTER if badge.visible or not back_btn.visible else 6
		bar.content_margin_right = UITokens.S1
		bar.content_margin_top = 6
		bar.content_margin_bottom = 6
		add_theme_stylebox_override(&"panel", bar)
	_mail_badge.ring = UIColors.BG if night else UIColors.INK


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


## Envelope da caixa de entrada, com o número de mensagens que esperam resposta.
func set_mail(shown: bool, count: int) -> void:
	mail_btn.visible = shown
	# Chegou pendência nova com o envelope à vista: ele dá um pulso.
	if shown and count > _mail_badge.count and mail_btn.is_visible_in_tree():
		Anim.pulse(mail_btn, 1.18, 0.4)
	_mail_badge.count = count


func set_menu(shown: bool) -> void:
	menu_btn.visible = shown


## Número no canto de um botão, num quadrado vermelho reto.
class CountBadge extends Control:
	var count := 0:
		set(v):
			if v != count:
				count = v
				queue_redraw()
	## Contorno do quadrado: a cor da barra por trás dele (preta nos menus).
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
		var font := Fonts.cut(800.0, 84.0)
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		var w := maxf(22.0, tw + 11.0)
		var r := Rect2(size.x - w - 1.0, 9.0, w, 22.0)
		draw_rect(r.grow(2.0), ring)
		draw_rect(r, UIColors.L_RED)
		draw_string(font, Vector2(r.position.x + (w - tw) * 0.5, r.position.y + 17.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color.WHITE)
