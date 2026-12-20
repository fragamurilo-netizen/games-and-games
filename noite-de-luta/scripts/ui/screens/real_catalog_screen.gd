extends BaseScreen
const Catalog := preload("res://scripts/systems/real_catalog.gd")
const Routes := preload("res://scripts/ui/components/archive_routes.gd")
const Archive := preload("res://scripts/systems/fight_archive.gd")
const Directory := preload("res://scripts/systems/ufc_directory.gd")
const Page := preload("res://scripts/ui/components/progressive_roster.gd")
var _archive_rows := []
var _filter := "all"
var query := ""
var results: VBoxContainer

func setup(p: Dictionary) -> void:
	super.setup(p)
	query = String(p.get("query", ""))
	_filter = String(p.get("filter", "all"))
	show_nav = world() != null


func _stamp() -> String:
	return super._stamp() + "/" + str(Archive.revision)

func refresh() -> void:
	var c := reset()
	screen_title = I18n.t("Atletas")
	screen_subtitle = I18n.t("Histórico de lutas")
	UIManager.refresh_chrome()
	if params.has("archive"):
		var row: Dictionary = params.archive
		if Routes.redirect(self, Archive.fighter(Routes.lookup_world(), row.key)):
			return
		_dossier(c, row)
		return
	var key := String(params.get("athlete", ""))
	if key != "" and not MirrorWorld.is_mirror(Routes.lookup_world()):
		if Routes.redirect(self, Routes.catalog_fighter(Routes.lookup_world(), key)):
			return
		var info := Catalog.athlete(key)
		if not info.is_empty():
			var ref := Archive.catalog_ref(Routes.lookup_world(), key)
			if Routes.redirect(self, Archive.fighter(Routes.lookup_world(), ref)):
				return
			_dossier(c, {"key":ref,"name":info.name,"bio":key})
			return
	var team := String(params.get("team", ""))
	if team != "" and not MirrorWorld.is_mirror(Routes.lookup_world()):
		UIManager.replace.call_deferred("academias", {"gym":Catalog.team_name(team)})
		return
	_directory(c)


func _directory(c: VBoxContainer) -> void:
	var w := Routes.lookup_world()
	screen_title = I18n.t("Histórico de lutas")
	screen_subtitle = I18n.t("Atletas e adversários")
	UIManager.refresh_chrome()
	_archive_rows = Archive.index(w)
	c.add_child(UIKit.menu_row("team", I18n.t("Academias"), I18n.t("Equipes e atletas"), UIManager.push.bind("academias")))
	var options := [["all", I18n.t("Todos")], ["following", I18n.t("Seguindo")]]
	if w != null and RealWorld.is_real(w):
		options.append_array([["retired", I18n.t("Aposentados")], ["free", I18n.t("Sem contrato exclusivo")]])
	c.add_child(UIKit.scroll_tabs(options, _filter, func(value: String):
		_filter = value
		scroll_to_top()
		refresh()))
	var field := LineEdit.new()
	field.placeholder_text = I18n.t("Buscar por nome ou apelido")
	field.accessibility_name = field.placeholder_text
	field.clear_button_enabled = true
	field.custom_minimum_size.y = 52
	field.text = query
	field.text_changed.connect(_archive_search)
	field.text_submitted.connect(func(_value: String): field.release_focus())
	c.add_child(field)
	results = UIKit.vbox(4)
	c.add_child(results)
	_archive_search(query)


func _archive_search(q: String) -> void:
	query = q
	UIKit.clear(results)
	var term := Catalog.UFCFold(q)
	var matches := _archive_rows.filter(func(row: Dictionary) -> bool:
		return (_filter == "all" or row.get(_filter, false)) and String(row.search).contains(term))
	if matches.is_empty():
		var hint := I18n.t("Use Seguir na ficha do atleta.") if _filter == "following" else I18n.t("Tente outro nome ou filtro.")
		results.add_child(UIKit.state_block("empty", I18n.t("Nenhum atleta encontrado"), hint))
		return
	results.add_child(UIKit.label(Fmt.plural(matches.size(), "registro", "registros"), "Small"))
	var page := Page.new()
	results.add_child(page)
	var fill := func(list: Container, i: int):
		var row: Dictionary = matches[i]
		list.add_child(UIKit.menu_row("star" if row.following else "user", row.name,
			String(row.get("detail", row.get("context", I18n.t("Adversário do histórico")))), Routes.show.bind(row)))
	page.start(scroll(), UIKit.vbox(2), matches.size(), fill)


func _follow(row: Dictionary) -> void:
	if not Archive.toggle(world(), row):
		UIManager.toast(I18n.t("Não foi possível salvar."))
		return
	if world() != null:
		GameManager.save_now()
	refresh()


func _dossier(c: VBoxContainer, row: Dictionary) -> void:
	var key := String(row.key)
	var name := String(row.name)
	var mirror := Archive.mirrored(Routes.lookup_world())
	var data := Archive.sample(key)
	var fights := Archive.fights(key, Routes.lookup_world())
	var pro: Dictionary = Archive.records().get(key, {})
	screen_title = name
	screen_subtitle = I18n.t("Histórico de lutas")
	UIManager.refresh_chrome()
	var card := UIKit.card("Card", 6)
	card.add_child(UIKit.kicker(I18n.t("Trajetória"), UIColors.ACCENT))
	card.add_child(UIKit.label(name, "H2", true))
	var nickname := "" if mirror else String(data.get("nickname", ""))
	if nickname != "":
		card.add_child(UIKit.label(nickname, "Small", true))
	if not fights.is_empty():
		var rec := {"V":0, "D":0, "E":0, "SR":0}
		for b: Array in fights:
			rec[b[1]] = int(rec.get(b[1], 0)) + 1
		var summary := "%d-%d-%d" % [rec.V, rec.D, rec.E]
		if rec.SR > 0:
			summary += " · %d SR" % rec.SR
		card.add_child(UIKit.kv(I18n.t("Lutas registradas"), summary))
		if pro.is_empty():
			card.add_child(UIKit.label(I18n.t("Histórico parcial"), "Small"))
	var born := String(pro.get("born", data.get("dob", "")))
	if born != "" and not pro.get("birth_conflict", false):
		card.add_child(UIKit.kv(I18n.t("Nascimento"), Directory.stamp(born)))
	if data.has("height_cm"):
		card.add_child(UIKit.kv(I18n.t("Altura"), "%d cm" % roundi(float(data.height_cm))))
	if data.has("reach_cm"):
		card.add_child(UIKit.kv(I18n.t("Envergadura"), "%d cm" % roundi(float(data.reach_cm))))
	if row.get("nation", "") != "":
		card.add_child(UIKit.kv(I18n.t("País"), DataDB.nation_name(row.nation)))
	if row.get("record", "") != "":
		card.add_child(UIKit.kv(I18n.t("Cartel na época"), row.record))
	if row.has("context"):
		card.add_child(UIKit.label(row.context, "Small", true))
	c.add_child(UIKit.card_panel(card))
	var following := Archive.is_followed(world(), row)
	c.add_child(UIKit.button(I18n.t("Seguindo") if following else I18n.t("Seguir"), "InkButton", _follow.bind(row), "star"))
	if not mirror:
		var token := String(row.get("bio", key.trim_prefix("c:") if key.begins_with("c:") else ""))
		var bio := Catalog.athlete(token)
		if not bio.is_empty():
			Routes.milestones(c, bio)
			for link: Dictionary in bio.get("affiliations", []):
				var label := Catalog.team_name(link.team)
				c.add_child(UIKit.menu_row("team", label, String(link.observed_at), UIManager.push.bind("academias", {"gym":label})))
	if fights.is_empty() and row.has("bout"):
		var b: Array = row.bout
		c.add_child(UIKit.section_header(I18n.t("Confronto registrado")))
		var how := String(b[4])
		if int(b[5]) > 0:
			how += " · R%d %s" % [int(b[5]), b[6]]
		var reverse := String({"D":"V","V":"D"}.get(b[1], b[1]))
		c.add_child(UIKit.label("%s · %s" % [Directory.stamp(b[0]), b[7]], "Small", true))
		c.add_child(UIKit.menu_row("user", row.owner, how, Routes.show.bind({"name":row.owner, "key":row.parent}), AthleteKit.result_square(reverse)))
		return
	if fights.is_empty():
		c.add_child(UIKit.label(I18n.t("Sem lutas registradas."), "Small", true))
		return
	c.add_child(UIKit.section_header(I18n.t("Lutas") + " · " + str(fights.size())))
	var page := Page.new()
	c.add_child(page)
	var fill := func(list: Container, i: int):
		list.add_child(Routes.fight_row(key, name, fights[fights.size() - i - 1]))
	page.start(scroll(), UIKit.vbox(3), fights.size(), fill)
