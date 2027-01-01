extends "res://scripts/ui/screens/new_career_screen.gd"
## Seleção de papel e mundo antes de abrir a ficha de fundação. Os controles de
## identidade, a personalização, os cenários e a criação do save têm uma só fonte.

const Kit := preload("res://scripts/ui/pc/pc_kit.gd")
var _setup_team := false


func setup(p: Dictionary) -> void:
	super.setup(p)
	max_content_width = 1510


func refresh() -> void:
	screen_title = I18n.t("Montar a equipe") if _setup_team else I18n.t("Carreira MMA")
	if _setup_team and _role == "presidente":
		screen_title = I18n.t("Organização")
	UIManager.refresh_chrome()
	var c := reset()
	var head := UIKit.hbox(16)
	if _setup_team:
		head.add_child(Kit.text_button(I18n.t("Trocar de papel"), _select_role, "back"))
		head.add_child(Kit.fitted(I18n.t("EMPRESÁRIO") if _role == "empresario" else I18n.t("PRESIDENTE"), 30))
		head.add_child(Kit.line(I18n.t("MUNDO REAL") if _real else I18n.t("MUNDO FICTÍCIO"), 20, Kit.MUTED, false, 2))
		c.add_child(head)
		_setup_details(c)
		return
	head.add_child(Kit.banner(I18n.t("ESCOLHA SEU PAPEL") if _mode == "livre" else I18n.t("CENÁRIOS"), 50))
	for pair: Array in [["livre", I18n.t("Carreira livre")], ["cenario", I18n.t("Cenários")]]:
		var key := String(pair[0])
		head.add_child(Kit.button(pair[1], func():
			_mode = key
			refresh(), "", key == _mode))
	c.add_child(head)
	if _mode == "cenario":
		_scenarios(c)
		columnize(c, 1, 3)
		return
	var choices := UIKit.hbox(18)
	var manager := _choice("empresario", I18n.t("EMPRESÁRIO"), I18n.t("Contrate atletas, planeje treinos e dispute o cinturão."), MenuArt.GYM)
	manager.name = "PCDefault"
	choices.add_child(manager)
	choices.add_child(_choice("presidente", I18n.t("PRESIDENTE"), I18n.t("Monte os cards, escolha os desafiantes e negocie os contratos."), MenuArt.ARENA))
	choices.add_child(_choice("atleta", I18n.t("ATLETA"), I18n.t("Escolha um atleta, prepare seu camp e lute pelo cinturão."), MenuArt.PLAYER))
	c.add_child(choices)
	for i in choices.get_child_count():
		var card: Button = choices.get_child(i)
		if i > 0:
			card.focus_neighbor_left = card.get_path_to(choices.get_child(i - 1))
		if i + 1 < choices.get_child_count():
			card.focus_neighbor_right = card.get_path_to(choices.get_child(i + 1))
	var bottom := UIKit.hbox(20)
	var options := UIKit.vbox(7)
	options.size_flags_horizontal = Kit.WIDE
	options.add_child(Kit.line(I18n.t("UNIVERSO DA CARREIRA"), 19, Kit.MUTED, false, 1))
	options.add_child(UIKit.segment([["ficticio", I18n.t("Mundo fictício")], ["real", I18n.t("Mundo real")]], "real" if _real else "ficticio", func(k: String):
		_real = k == "real"
		AppSettings.world_real = _real
		AppSettings.save_settings()
		WorldEditorBase.invalidate()
		GameManager.rev += 1
		refresh()))
	bottom.add_child(options)
	var detail := UIKit.vbox(7)
	detail.size_flags_horizontal = Kit.WIDE
	if _real:
		detail.add_child(Kit.line(I18n.t("RETRATOS DOS ATLETAS"), 19, Kit.MUTED, false, 1))
		detail.add_child(UIKit.segment([["local", I18n.t("Locais")], ["web", I18n.t("Baixar fotos")]], "web" if _download_photos else "local", func(k: String):
			_download_photos = k == "web"
			refresh()))
	else:
		detail.add_child(Kit.line(I18n.t("UNIVERSO ALTERNATIVO"), 20))
		detail.add_child(UIKit.label(I18n.t("VANTA, SCL e KAI lideram o circuito mundial."), "Small", true))
	bottom.add_child(detail)
	c.add_child(Kit.panel(bottom, Kit.PANEL, 16))
	if _real:
		var caption := I18n.t("UFC, PFL, ONE e as demais organizações.")
		if _download_photos:
			caption += " " + I18n.t("A busca de imagens usa a internet.")
		var line := UIKit.hbox(12)
		line.add_child(Kit.fitted(caption, 20, Kit.MUTED, false))
		if Promotions.licensed():
			line.add_child(Kit.text_button(I18n.t("Consultar elenco do UFC"), UIManager.push.bind("ufc_roster"), "users"))
		c.add_child(line)


func _choice(role: String, title: String, sub: String, art: String) -> Button:
	var b := Kit.career_choice(title, sub, art, func():
		if role != _role:
			_change_role(role)
		if role == "atleta":
			_start()
			return
		_setup_team = true
		scroll_to_top()
		refresh())
	b.custom_minimum_size.y = clampf(UILayout.viewport.y * 0.47, 330, 500)
	return b


func _select_role() -> void:
	_setup_team = false
	_mode = "livre"
	scroll_to_top()
	refresh()


func _setup_details(c: VBoxContainer) -> void:
	var pres := _role == "presidente"
	if pres and (not _real or Promotions.licensed()):
		c.add_child(UIKit.segment([["ufc", I18n.t("Comandar o UFC") if _real else I18n.t("Comandar a VANTA")], ["nova", I18n.t("Criar uma organização")]], "ufc" if _ufc else "nova", func(k: String):
			_ufc = k == "ufc"
			_funds = 1
			refresh()))
		if _ufc:
			var row := UIKit.hbox(20)
			var poster := Control.new()
			poster.size_flags_horizontal = Kit.WIDE
			poster.custom_minimum_size.y = 390
			MenuArt.photo(poster, MenuArt.ARENA)
			row.add_child(poster)
			var card := UIKit.vbox(10)
			card.size_flags_horizontal = Kit.WIDE
			_ufc_block(card)
			row.add_child(card)
			c.add_child(row)
			return
	var cities: Array = DataDB.cities(_nation)
	if _city == "" or not cities.any(func(x: Array): return String(x[0]) == _city):
		_city = String((cities[0] as Array)[0]) if not cities.is_empty() else ""
		_arena_follow()
	if _arena == "":
		_arena_follow()
	c.add_child(UIKit.segment([["sede", I18n.t("Sede e caixa")], ["marca", I18n.t("Editar logo")]], _page, func(k: String):
		_page = k
		refresh()))
	if _page == "marca":
		var studio := LogoStudio.new()
		studio.configure(_preview_team(), _use_design)
		c.add_child(studio)
	else:
		var row := UIKit.hbox(24)
		var left := UIKit.vbox(6)
		var right := UIKit.vbox(6)
		left.size_flags_horizontal = Kit.WIDE
		right.size_flags_horizontal = Kit.WIDE
		_headquarters(left, pres, cities)
		_initial(right, pres)
		row.add_child(left)
		row.add_child(right)
		c.add_child(row)
	var submit := Kit.button(I18n.t("Assumir a organização") if pres else I18n.t("Fundar a academia"), _start, "forward", true, 28)
	submit.name = "PCDefault"
	footer().add_child(submit)
