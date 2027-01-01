extends VBoxContainer
## Uma barra única para a carreira. Mantém os controles entre atualizações de caixa,
## semana e pendências para que o foco do teclado não se perca.

const Kit := preload("res://scripts/ui/pc/pc_kit.gd")
var _stamp: Array = []
var _funds: Label
var _date: Label
var _mail: Button
var _title: Label
var _sub: Label


func _init() -> void:
	name = "PCHeader"
	add_theme_constant_override(&"separation", 0)


func sync(screen: BaseScreen, back: bool) -> void:
	var career := screen.show_nav and GameManager.has_career()
	visible = screen.show_top or career
	if not visible:
		return
	var w := GameManager.world
	var role := w.role if career else ""
	var compact := UILayout.viewport.x < 1460
	var stamp := [career, role, compact, UIManager.area, back, screen.screen_name, I18n.lang]
	if stamp != _stamp:
		_stamp = stamp
		UIKit.clear(self)
		_build(screen, career, back, compact)
	if career:
		_funds.text = Fmt.money(w.user_team().balance)
		_date.text = GameWorld.week_short(w.week).to_upper()
		var count := preload("res://scripts/systems/athlete_career.gd").pending(w) if role == "atleta" else Inbox.pending(w).size()
		_mail.text = str(count) if count > 0 else ""
		_mail.add_theme_color_override(&"font_color", Kit.RED if count > 0 else Kit.WHITE)
	if is_instance_valid(_title):
		_title.text = I18n.t(screen.screen_title).to_upper()
		_sub.text = I18n.t(screen.screen_subtitle)


func _build(screen: BaseScreen, career: bool, back: bool, compact: bool) -> void:
	_title = null
	_sub = null
	var row := UIKit.hbox(8 if compact else 14)
	row.custom_minimum_size.y = 74
	row.add_child(Kit.emblem(49))
	if not career:
		row.add_child(Kit.wordmark(31))
		if back:
			row.add_child(Kit.text_button(I18n.t("Voltar"), UIManager.handle_back, "back"))
		_add_title(row, screen)
		row.add_child(Kit.shortcut("F1", I18n.t("Controles"), UIManager.main.desktop.help))
		row.add_child(Kit.shortcut("F11", I18n.t("Tela cheia"), UIManager.main.desktop.toggle_fullscreen))
	else:
		var tabs: Array = BottomNav.TABS_BY_ROLE[GameManager.world.role]
		for i in tabs.size():
			var entry: Array = tabs[i]
			var active: bool = UIManager.area == entry[0] and screen.screen_name != "competicao"
			var tab := Kit.text_button(I18n.t(entry[1]), UIManager.switch_area.bind(entry[0]), "", 22 if compact else 24)
			tab.tooltip_text = "%d   %s" % [i + 1, I18n.t(entry[1])]
			tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tab.clip_text = true
			tab.custom_minimum_size.x = 124 if entry[0] == "org" else 93
			if active:
				tab.add_theme_color_override(&"font_color", Kit.WHITE)
				tab.draw.connect(func():
					tab.draw_rect(Rect2(3, tab.size.y - 5, tab.size.x - 6, 5), Kit.RED))
			row.add_child(tab)
		var directory := Kit.text_button("" if compact else I18n.t("Mundo"), UIManager.push.bind("competicao"), "globe", 20)
		directory.tooltip_text = I18n.t("Organizações do mundo")
		directory.accessibility_name = directory.tooltip_text
		if screen.screen_name == "competicao" and screen.params.get("series", "") == "":
			directory.disabled = true
			directory.add_theme_color_override(&"font_disabled_color", Kit.WHITE)
		row.add_child(directory)
		row.add_child(Kit.strip(Kit.RULE, 1, 1))
		_date = Kit.line("", 19, Kit.MUTED, false)
		_funds = Kit.line("", 22, Kit.WHITE)
		row.add_child(_date)
		row.add_child(_funds)
		_mail = Kit.text_button("", UIManager.push.bind("inbox"), "mail")
		_mail.tooltip_text = I18n.t("Caixa de entrada") + "   [I]"
		row.add_child(_mail)
		var search := Kit.text_button(I18n.t("Buscar"), UIManager.main.desktop.search, "search", 19)
		search.tooltip_text = I18n.t("Seções e atletas") + "   [Ctrl + F]"
		row.add_child(search)
		var options := Kit.text_button("", UIManager.push.bind("settings"), "gear")
		options.tooltip_text = I18n.t("Opções") + "   [F2]"
		row.add_child(options)
	add_child(Kit.panel(UIKit.margin(row, 30, 0, 30, 0), Kit.INK))
	add_child(Kit.strip(Kit.RULE))
	if career and (back or (screen.screen_name != "hub" and GameManager.world.role != "atleta")):
		var info := UIKit.hbox(18)
		if back:
			info.add_child(Kit.text_button(I18n.t("Voltar"), UIManager.handle_back, "back", 19))
		_add_title(info, screen)
		info.add_child(Kit.shortcut("F1", I18n.t("Controles"), UIManager.main.desktop.help))
		add_child(Kit.panel(UIKit.margin(info, 30, 1, 30, 1), Kit.PANEL))


func _add_title(row: HBoxContainer, screen: BaseScreen) -> void:
	_title = Kit.banner(I18n.t(screen.screen_title), 28)
	_sub = Kit.fitted(I18n.t(screen.screen_subtitle), 20, Kit.MUTED, false)
	var marker := Kit.strip(Kit.RED, 4, 26)
	marker.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(marker)
	row.add_child(UIKit.gap(6))
	row.add_child(_title)
	row.add_child(_sub)
