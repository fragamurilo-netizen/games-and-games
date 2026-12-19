extends BaseScreen
const Index := preload("res://scripts/systems/world_editor_index.gd")
const PAGE := 24
var _org := ""
var _status := ""
var _query := ""
var _limit := PAGE
var _results: VBoxContainer
var _search: LineEdit
var _count: Label
var _personal := {}
var _focus_set := false
var _detail := "summary"


func _stamp() -> String:
	return super._stamp() + ":" + str(Index.user_revision)


func setup(p: Dictionary) -> void:
	super.setup(p)
	show_nav = false
	max_content_width = 800
	_org = String(params.get("org", ""))
	_query = String(params.get("query", ""))


func refresh() -> void:
	var c := reset()
	var personal := Index.read_personal()
	_personal = personal.rows
	var row: Dictionary = Index.all().get(params.get("person", ""), {})
	screen_title = "Editar o Mundo Real" if row.is_empty() else "Ficha do Mundo Real"
	screen_subtitle = "Atletas e organizações" if row.is_empty() else String(row.name)
	UIManager.refresh_chrome()
	if not row.is_empty():
		_profile(c, row, bool(personal.ok))
		return
	c.add_child(UIKit.label("Consulte as ligas, os ex-atletas e o arquivo. Sua base pessoal não altera contratos, rankings nem carreiras.", "Small", true))
	_search = LineEdit.new()
	_search.placeholder_text = "Nome, apelido, equipe ou liga"
	_search.accessibility_name = "Buscar atleta"
	_search.clear_button_enabled = true
	_search.custom_minimum_size.y = 48
	_search.text = _query
	_search.text_changed.connect(func(q: String):
		_query = q
		_limit = PAGE
		_update())
	_search.text_submitted.connect(func(_q: String): _search.release_focus())
	c.add_child(_search)
	_add_filters(c)
	_count = UIKit.label("", "Small", true)
	c.add_child(_count)
	_results = UIKit.vbox(2)
	c.add_child(_results)
	_update()
	c.add_child(UIKit.button("Arquivo e academias", "GhostButton", UIManager.push.bind("real_catalog"), "book"))
	if Promotions.licensed():
		c.add_child(UIKit.button("Elenco e ranking do UFC", "GhostButton", UIManager.push.bind("ufc_roster", {"career":world() != null}), "users"))
		c.add_child(UIKit.button("Perfis publicados e retratos", "GhostButton", UIManager.push.bind("perfis_mma"), "user"))
	# No celular não abrir o teclado ao entrar; no controle, foco por Tab/analógico.
	scroll().follow_focus = true


func _add_filters(c: VBoxContainer) -> void:
	var codes := []
	for row: Dictionary in Index.all().values():
		for code: String in row.orgs:
			if code not in codes:
				codes.append(code)
	codes.sort_custom(func(x: String, y: String): return Index.title(x).nocasecmp_to(Index.title(y)) < 0)
	var options: Array = [["", "Todas as organizações"]]
	for code: String in codes:
		options.append([code, Index.title(code)])
	_option(c, "Organização", options, _org, func(value: String):
		_org = value
		_limit = PAGE
		_update())
	var states: Array = [["", "Todas as situações"]]
	for key: String in Index.STATES:
		states.append([key, Index.state_label(key)])
	_option(c, "Situação", states, _status, func(value: String):
		_status = value
		_limit = PAGE
		_update())


func _option(c: VBoxContainer, title: String, choices: Array, current: String, callback: Callable) -> void:
	c.add_child(UIKit.label(title, "Small", true))
	var field := OptionButton.new()
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.custom_minimum_size.y = 44
	field.accessibility_name = title
	for i: int in choices.size():
		field.add_item(choices[i][1])
		if choices[i][0] == current:
			field.select(i)
	field.item_selected.connect(func(i: int): callback.call(String(choices[i][0])))
	c.add_child(field)
	if not _focus_set:
		_focus_set = true
		field.grab_focus.call_deferred()


func _update() -> void:
	UIKit.clear(_results)
	var hits: Array = []
	for row: Dictionary in Index.all().values():
		if Index.matches(row, _query, _org, _status, _personal.get(row.id, {})):
			hits.append(row)
	hits.sort_custom(func(x: Dictionary, y: Dictionary):
		var cmp := String(x.name).naturalnocasecmp_to(String(y.name))
		return cmp < 0 if cmp != 0 else String(x.id) < String(y.id))
	_count.text = "1 registro encontrado" if hits.size() == 1 else "%d registros · mostrando %d" % [hits.size(), mini(_limit, hits.size())]
	if hits.is_empty():
		_results.add_child(UIKit.label("Nenhum nome com estes filtros. Tente selecionar todas as organizações.", "Small", true))
		return
	for i: int in mini(hits.size(), _limit):
		var row: Dictionary = hits[i]
		var alias := String(_personal.get(row.id, {}).get("alias", ""))
		var context := _org
		if context == "" and row.orgs.size() == 1:
			context = String(row.orgs.keys()[0])
		var line := (Index.title(context) + " · " if context != "" else "") + Index.state_label(Index.state_of(row, context))
		if alias != "":
			line += " · " + alias
		var id := String(row.id)
		_results.add_child(UIKit.menu_row("user", row.name, line, func(): UIManager.push("world_editor", {"person":id})))
	if hits.size() > _limit:
		_results.add_child(UIKit.button("Mostrar mais atletas", "GhostButton", func():
			_limit += PAGE
			_update(), "down"))


func _profile(c: VBoxContainer, row: Dictionary, can_edit: bool) -> void:
	c.add_child(UIKit.label(row.name, "H2", true))
	c.add_child(UIKit.segment([["summary","Resumo"], ["edit","Editar"]], _detail, func(tab: String):
		_detail = tab
		refresh()
		scroll_to_top()))
	if _detail == "edit":
		_edit_profile(c, row, can_edit)
		return
	if row.aliases.size():
		c.add_child(UIKit.label(" · ".join(row.aliases), "Small", true))
	if row.division != "":
		var category := String(row.division)
		if not DataDB.division(category).is_empty():
			category = Matchmaker.division_short(category)
		c.add_child(UIKit.label("Categoria: " + category, "Small", true))
	if row.team != "":
		c.add_child(UIKit.label("Equipe na ficha: " + String(row.team), "Small", true))
	if row.has("status_note"):
		c.add_child(UIKit.label(row.status_note, "Body", true))
	c.add_child(UIKit.section_header("Organizações e histórico"))
	for code: String in row.orgs:
		var link: Dictionary = row.orgs[code]
		var name := Index.title(code)
		c.add_child(UIKit.label(name + " · " + Index.state_label(Index.state_of(row, code)), "H3", true))
		c.add_child(UIKit.label(link.observation, "Small", true))
		if link.source != "":
			var url := String(link.source)
			c.add_child(UIKit.button("Fonte: " + name, "GhostButton", func(): OS.shell_open(url), "globe"))
	for url: String in row.sources:
		var host := url.get_slice("/", 2)
		c.add_child(UIKit.button("Fonte: " + host.trim_prefix("www."), "GhostButton", func(): OS.shell_open(url), "globe"))
	if row.archive != "":
		c.add_child(UIKit.button("Ficha no Arquivo do MMA", "GhostButton", UIManager.push.bind("real_catalog", {"athlete":row.archive}), "book"))


func _edit_profile(c: VBoxContainer, row: Dictionary, can_edit: bool) -> void:
	var f := Index.career_fighter(world(), row)
	if f != null:
		c.add_child(UIKit.section_header("Carreira aberta"))
		var id := f.id
		c.add_child(UIKit.button("Abrir ficha da carreira", "GhostButton", UIManager.push.bind("fighter", {"id":id}), "user"))
		c.add_child(UIKit.button("Editar nesta carreira", "PrimaryButton", UIManager.push.bind("career_editor", {"fighter":id}), "tactics"))
	c.add_child(UIKit.section_header("Sua base pessoal"))
	c.add_child(UIKit.label("O apelido ajuda a encontrar esta ficha em todas as organizações. A nota fica só neste aparelho.", "Small", true))
	if not can_edit:
		c.add_child(UIKit.label("O arquivo pessoal não pôde ser lido. A cópia anterior não será sobrescrita.", "Body", true))
		return
	var local: Dictionary = _personal.get(row.id, {})
	var alias := LineEdit.new()
	alias.text = local.get("alias", "")
	alias.placeholder_text = "Apelido de busca"
	alias.accessibility_name = "Apelido de busca"
	alias.max_length = 60
	alias.custom_minimum_size.y = 46
	c.add_child(alias)
	var note := TextEdit.new()
	note.text = local.get("note", "")
	note.placeholder_text = "Nota pessoal (até 280 caracteres)"
	note.accessibility_name = "Nota pessoal"
	note.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	note.custom_minimum_size.y = 100
	c.add_child(note)
	note.add_theme_stylebox_override(&"normal", alias.get_theme_stylebox(&"normal"))
	note.add_theme_stylebox_override(&"focus", alias.get_theme_stylebox(&"focus"))
	note.add_theme_color_override(&"font_color", UIColors.TEXT)
	note.add_theme_color_override(&"font_placeholder_color", UIColors.MUTED)
	note.add_theme_color_override(&"caret_color", UIColors.TEXT)
	c.add_child(UIKit.button("Salvar na base pessoal", "PrimaryButton", func():
		if note.text.length() > 280:
			UIManager.toast("A nota deve ter até 280 caracteres.", UIColors.RED)
			return
		var err := Index.write_personal(row.id, alias.text, note.text)
		UIManager.toast("Ficha pessoal salva." if err == OK else "Não foi possível salvar a ficha pessoal.", UIColors.GREEN if err == OK else UIColors.RED), "check"))
