extends BaseScreen
const ArchiveRoutes := preload("res://scripts/ui/components/archive_routes.gd")
const Archive := preload("res://scripts/systems/fight_archive.gd")
## O editor externo usa o mundo de Opções. Dentro da partida o editor
## trabalha diretamente na carreira, sem copiar alterações entre os dois.

const Index := preload("res://scripts/systems/world_editor_index.gd")
const HistoryJob := preload("res://scripts/generation/history_fetch_job.gd")
const PAGE := 20
const Desk := preload("res://scripts/ui/components/editor_ui.gd")
const Sections := preload("res://scripts/ui/screens/sections_screen.gd")
var _catalog := {}
var _mirror := false
var _file := Index.OVERLAY
var _library: VBoxContainer
var _first_id := ""
var _first_org := ""
var _quick_edit := false
var _base_wait := false
var _roster_target: VBoxContainer
var _org_hits := {}
var _people: Array = []
var _searchable := {}
var _alias := ""
var _note := ""
var _notes_dirty := false
var _notes_id := ""
const TABS := [["resumo", "Resumo"], ["atributos", "Atributos"], ["lutas", "Lutas"], ["editar", "Editar"]]

var _org := ""
var _div := ""
var _query := ""
var _limit := PAGE
var _results: VBoxContainer
var _search: LineEdit
var _count: Label
var _personal := {}
var _tab := "resumo"
## Criador de elenco: atleta em destaque, vista da tabela e ordem/rolagem da tabela.
var _sel := -1
var _view := "simples"
var _tstate := {}


func _stamp() -> String:
	return super._stamp() + ":" + str(AppSettings.world_real) + ":" + str(Index.user_revision) + ":" + str(WorldEditorBase.revision)


func setup(p: Dictionary) -> void:
	super.setup(p)
	show_nav = false
	max_content_width = 1500 if Desk.wide() else 940
	intro_enabled = false
	scroll().follow_focus = true
	_org = String(params.get("org", ""))
	_query = String(params.get("query", ""))
	_tab = String(params.get("tab", "resumo"))


func _title(code: String) -> String:
	return Index.title_for(code,_mirror)


func refresh() -> void:
	var c := reset()
	c.add_theme_constant_override(&"separation", 12)
	screen_title = "Editor"
	screen_subtitle = "Atletas e organizações"
	UIManager.refresh_chrome()
	if world() != null and not UIManager.stack.any(func(screen: BaseScreen): return screen.screen_name == "menu"):
		_career.call_deferred()
		return
	_mirror = not AppSettings.world_real
	_file = Index.MIRROR_FILE if _mirror else Index.OVERLAY
	var personal := Index.read_personal(_file)
	_personal = personal.rows
	var person := String(params.get("person",""))
	_searchable.clear()
	if not WorldEditorBase.ready() and person.is_empty() and _org.is_empty() and not params.has("edited"):
		_catalog = Index.opening(_mirror,_personal)
		_home(c)
		return
	var base := _base(c)
	if base == null:
		return
	_catalog = Index.catalog(base)
	if not person.is_empty():
		var row: Dictionary = _catalog.get(person,{})
		if row.is_empty():
			var fighter := Index.career_fighter(base,{"id":person})
			row = _catalog.get(Index.row_for(base,fighter),{})
			if row.is_empty() and not _mirror:
				row = Index.all().get(person,{})
		if row.is_empty():
			c.add_child(UIKit.state_block("empty","Atleta indisponível","Volte para escolher outro atleta."))
			return
		screen_subtitle = String(row.name)
		UIManager.refresh_chrome()
		_profile(c,base,row,bool(personal.ok))
		return
	if _org != "" or params.has("edited"):
		screen_subtitle = _title(_org) if _org != "" else "Atletas editados"
		UIManager.refresh_chrome()
		_roster(c,base)
		return
	_home(c)


func _career() -> void:
	if UIManager.current() != self:
		return
	var target := {}
	var id := String(params.get("person",""))
	if not id.is_empty():
		var row: Dictionary = Index.all().get(id,{"id":id})
		var f := Index.career_fighter(world(),row) if world().has_meta(&"editor_by_id") or row.has("archive") else null
		if f != null:
			target["fighter"] = f.id
	UIManager.replace("career_editor",target)


# --- Mundo do editor -----------------------------------------------------------------------

## O mundo do editor, ou o aviso de que ele está sendo montado (e a montagem, na primeira vez).
func _base(c: VBoxContainer) -> GameWorld:
	if WorldEditorBase.ready():
		return WorldEditorBase.world()
	c.add_child(UIKit.state_block("loading", "Preparando os elencos", "Organizando atletas, equipes e histórico de lutas."))
	if not _base_wait:
		_base_wait = true
		_wait_base.call_deferred()
	return null


func _wait_base() -> void:
	await get_tree().process_frame
	await WorldEditorBase.build(get_tree())
	_base_wait = false
	if is_inside_tree() and UIManager.current() == self:
		refresh()


# --- Início --------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if UIManager.current() != self or UIManager.has_modal():
		return
	if Desk.focus_search(_search, event):
		get_viewport().set_input_as_handled()
	elif _notes_dirty and event is InputEventKey and event.pressed and event.ctrl_pressed and event.keycode == KEY_S:
		_save_notes()
		get_viewport().set_input_as_handled()


func _home(c: VBoxContainer) -> void:
	_org_hits.clear()
	for row: Dictionary in _catalog.values():
		for code: String in row.orgs:
			_org_hits[code] = int(_org_hits.get(code, 0)) + 1
	var edited := Index.edited_count(_file)
	var codes := _org_hits.keys()
	codes.erase("free")
	codes.erase("archive")
	var stat := I18n.t("%d organizações     /     %d editados") % [codes.size(), edited]
	if WorldEditorBase.ready():
		stat = Fmt.plural(_catalog.size(),"atleta","atletas") + "     /     " + stat
	c.add_child(Desk.banner(I18n.t("Elencos"), stat, I18n.t("As edições valem nas próximas carreiras deste mundo.")))
	var search_row := UIKit.hbox(10)
	_search = Desk.search("Nome, apelido, equipe ou organização", _query, func(q: String):
		_query = q
		_limit = PAGE
		_update(), _open_hit)
	search_row.add_child(_search)
	if params.get("search", false):
		_search.grab_focus.call_deferred()
	if Desk.wide():
		search_row.add_child(UIKit.button(I18n.t("Buscar") + "    Ctrl + F", "GhostButton", func(): _search.grab_focus(), "search"))
	c.add_child(search_row)
	_count = UIKit.label("", "Small", true)
	c.add_child(_count)
	_results = UIKit.vbox(4)
	c.add_child(_results)
	_library = UIKit.vbox(12)
	c.add_child(_library)
	var columns := Desk.split(_library, 1.52)
	var orgs: VBoxContainer = columns[0]
	var sidebar: VBoxContainer = columns[1]
	orgs.add_child(UIKit.section_header("Organizações"))
	codes.sort_custom(func(a: String, b: String) -> bool:
		return int(_org_hits[a]) > int(_org_hits[b]) or (int(_org_hits[a]) == int(_org_hits[b]) and _title(a) < _title(b)))
	var tiles := []
	for code: String in codes:
		tiles.append(Desk.org_tile(code, int(_org_hits[code]), UIManager.push.bind("world_editor", {"org": code}), _mirror))
	var grid := UIKit.shortcut_grid(tiles)
	grid.columns = 3 if Desk.wide() else 2
	orgs.add_child(grid)
	var tools: Array = []
	tools.append(UIKit.menu_row("tactics", "Atletas editados", "%d com edições salvas" % edited if edited > 0 else "Nenhum ainda",
		UIManager.push.bind("world_editor", {"edited": true})))
	tools.append(UIKit.menu_row("team", "Academias", "Equipes e atletas", UIManager.push.bind("academias", {"editor":true})))
	for group: String in ["free","archive"]:
		var desc := "Ver atletas" if not _org_hits.has(group) else Fmt.plural(_org_hits[group],"atleta","atletas")
		tools.append(UIKit.menu_row("users" if group == "free" else "archive", _title(group),desc,UIManager.push.bind("world_editor",{"org":group})))
	if not _mirror:
		tools.append(UIKit.menu_row("globe", "Atualizar históricos", "Importar lutas · %d históricos baixados" % FightHistoryWeb.count(), _batch))
		tools.append(UIKit.menu_row("trophy", "Livro de recordes do UFC", RecordBook.stamp(), UIManager.push.bind("records")))
		tools.append(UIKit.menu_row("book", I18n.t("Histórico de lutas"), I18n.t("Atletas e adversários"), UIManager.push.bind("real_catalog", {"section":"history"})))
		if Promotions.licensed():
			tools.append(UIKit.menu_row("users", "Elenco e ranking do UFC", "Campeões, top 15 e agenda", UIManager.push.bind("ufc_roster", {"career":false})))
	sidebar.add_child(UIKit.section_header("Ferramentas"))
	sidebar.add_child(UIKit.menu_group(tools))
	if not Desk.wide():
		# No celular, as ferramentas ficam acessíveis sem percorrer toda a liga.
		var drawer := sidebar.get_child(sidebar.get_child_count() - 1) as Control
		var heading := sidebar.get_child(sidebar.get_child_count() - 2) as Control
		heading.hide()
		drawer.hide()
		var expand := UIKit.button(I18n.t("Ferramentas e edições salvas"), "GhostButton", func():
			drawer.visible = not drawer.visible, "gear")
		sidebar.add_child(expand)
		sidebar.move_child(expand, 0)
		sidebar.move_child(drawer, 1)
	_update()


func _open_hit() -> void:
	if not _first_org.is_empty():
		UIManager.push("world_editor", {"org": _first_org})
	elif not _first_id.is_empty():
		UIManager.push("world_editor", {"person": _first_id})


func _key(row: Dictionary) -> String:
	var id := String(row.id)
	if not _searchable.has(id):
		var orgs := PackedStringArray()
		for code: String in row.orgs:
			orgs.append(_title(code))
		_searchable[id] = Sections.search_key(" ".join([row.name, " ".join(row.aliases), row.team,
			" ".join(orgs), row.division, (Matchmaker.division_short(row.division) if not DataDB.division(row.division).is_empty() else "")]))
	var user: Dictionary = _personal.get(id, {})
	if user.is_empty():
		return _searchable[id]
	var changed: Dictionary = user.get("edit", {})
	return String(_searchable[id]) + " " + Sections.search_key(" ".join([user.get("alias", ""), changed.get("first", ""),
		changed.get("last", ""), changed.get("nickname", "")]))


## O índice de pesquisa só é montado quando a primeira consulta é enviada.
func _update() -> void:
	if not is_instance_valid(_results):
		return
	UIKit.clear(_results)
	_first_org = ""
	_first_id = ""
	var key := Sections.search_key(_query.strip_edges())
	var searching := key.length() >= 2
	_library.visible = not searching
	_results.visible = searching
	_count.visible = not key.is_empty()
	if not searching:
		_count.text = I18n.t("Digite mais uma letra para pesquisar.")
		return
	var hits: Array = []
	var terms := key.split(" ", false)
	for row: Dictionary in _catalog.values():
		if Desk.matches(_key(row), terms):
			hits.append(row)
	hits.sort_custom(func(x: Dictionary, y: Dictionary):
		var cmp := String(x.name).naturalnocasecmp_to(String(y.name))
		if cmp != 0:
			return cmp < 0
		if x.orgs.is_empty() != y.orgs.is_empty():
			return not x.orgs.is_empty()
		return String(x.id) < String(y.id))
	for code: String in _org_hits:
		var org_title := Sections.search_key(_title(code))
		if Desk.matches(org_title, terms):
			if org_title == key or (hits.is_empty() and _first_org.is_empty()):
				_first_org = code
			_results.add_child(Desk.org_tile(code, int(_org_hits[code]), UIManager.push.bind("world_editor", {"org": code}), _mirror))
	_count.text = Fmt.plural(hits.size(), "atleta", "atletas")
	if hits.size() > _limit:
		_count.text += I18n.t("   /   Mostrando %d") % _limit
	if hits.is_empty() and not _first_org.is_empty():
		return
	if hits.is_empty():
		_results.add_child(UIKit.label(I18n.t("Tente outra grafia ou remova um dos termos."), "Small", true))
		return
	_first_id = String(hits[0].id)
	var grid := GridContainer.new()
	grid.columns = 2 if Desk.wide() else 1
	grid.add_theme_constant_override(&"h_separation", 12)
	grid.add_theme_constant_override(&"v_separation", 5)
	for row: Dictionary in hits.slice(0, _limit):
		var line := UIKit.menu_row("user", row.name, _orgs_line(row), UIManager.push.bind("world_editor", {"person": String(row.id)}))
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(line)
	_results.add_child(grid)
	if hits.size() > _limit:
		_results.add_child(UIKit.button("Mostrar mais atletas", "GhostButton", func():
			_limit += PAGE
			_update(), "down"))


func _orgs_line(row: Dictionary) -> String:
	var parts: PackedStringArray = []
	for code: String in row.orgs:
		parts.append(_title(code))
	if parts.is_empty():
		parts.append(I18n.t(Index.state_label(Index.state_of(row, ""))))
	if not DataDB.division(row.division).is_empty():
		parts.append(Matchmaker.division_short(row.division))
	var line := " · ".join(parts)
	var alias := String(_personal.get(row.id, {}).get("alias", ""))
	if alias != "":
		line += " · " + alias
	if _edited(String(row.id)):
		line += " · editado"
	return line


# --- Elenco de uma organização ---------------------------------------------------------------

func _edited(id: String) -> bool:
	var entry: Dictionary = _personal.get(id, {})
	return entry.has("edit") or entry.has("look")


func _roster(c: VBoxContainer, base: GameWorld) -> void:
	_people.clear()
	var people := _people
	for row: Dictionary in _catalog.values():
		if params.has("edited"):
			var e: Dictionary = _personal.get(row.id, {})
			if not e.has("edit") and not e.has("look"):
				continue
		elif not row.orgs.has(_org):
			continue
		var f := Index.career_fighter(base, row)
		people.append([row, f])
	var divs := {}
	for it: Array in people:
		var f: Fighter = it[1]
		var d := f.division if f != null else String((it[0] as Dictionary).division)
		if not DataDB.division(d).is_empty():
			divs[d] = true
	var tools := UIKit.hbox(10)
	_search = Desk.search("Filtrar elenco", _query, func(q: String):
		_query = q
		_limit = PAGE
		_tstate.editor_scroll = 0
		_roster_list(base), _open_hit)
	tools.add_child(_search)
	if not params.has("edited"):
		tools.add_child(UIKit.button(I18n.t("Só editados"), "PrimaryButton" if _quick_edit else "GhostButton", func():
			_quick_edit = not _quick_edit
			_tstate.editor_scroll = 0
			refresh()))
	c.add_child(tools)
	if divs.size() > 1:
		var tabs: Array = [["", "Todas"]]
		for d: Dictionary in DataDB.divisions():
			if divs.has(String(d.id)):
				tabs.append([String(d.id), Matchmaker.division_short(String(d.id))])
		c.add_child(UIKit.scroll_tabs(tabs, _div, func(k: String):
			_div = k
			_sel = -1
			_tstate.editor_scroll = 0
			_roster_list(base)))
	_roster_target = UIKit.vbox(10)
	c.add_child(_roster_target)
	_roster_list(base)


func _roster_list(base: GameWorld) -> void:
	var c := _roster_target
	UIKit.clear(c)
	_first_id = ""
	var words := Sections.search_key(_query.strip_edges()).split(" ", false)
	var people := _people
	if _quick_edit:
		people = people.filter(func(it: Array): return _edited(String(it[0].id)))
	if not words.is_empty():
		people = people.filter(func(it: Array):
			var person: Fighter = it[1]
			var terms := _key(it[0])
			if person != null:
				terms += " " + Sections.search_key(" ".join([person.display_name(), person.nickname, person.nation, DataDB.nation_name(person.nation)]))
			return Desk.matches(terms, words))
	if _div != "":
		people = people.filter(func(it: Array) -> bool:
			var f: Fighter = it[1]
			return (f.division if f != null else String((it[0] as Dictionary).division)) == _div)
	var fighters: Array = []
	var row_of := {}
	var outside: Array = []
	for it: Array in people:
		var f: Fighter = it[1]
		if f == null:
			outside.append(it[0])
			continue
		fighters.append(f)
		row_of[f.id] = String((it[0] as Dictionary).id)
	if fighters.is_empty() and outside.is_empty():
		c.add_child(UIKit.state_block("empty", "Ninguém aqui", "Nenhum atleta com estes filtros."))
		return
	if not fighters.is_empty():
		var pick: Fighter = null
		for f: Fighter in fighters:
			if f.id == _sel:
				pick = f
		if pick == null:
			pick = fighters[0]
			for f: Fighter in fighters:
				if f.level() > pick.level():
					pick = f
			_sel = pick.id
		var rid := String(row_of[pick.id])
		var cap := "%s · %s · %s" % [_title(_org) if _org != "" else "Editado", Matchmaker.division_short(pick.division), pick.record_text()]
		_first_id = rid
		var summary := RosterCreator.hero(base, pick, cap, UIManager.push.bind("world_editor", {"person": rid}),
			UIManager.push.bind("career_editor", {"fighter": pick.id, "base": base, "row": rid, "tab": "hub"}), "Editar em 3D")
		var table := RosterCreator.table(base, fighters, _view, _tstate, _sel, func(f: Fighter) -> String:
			return "✎" if _edited(String(row_of.get(f.id, ""))) else "")
		table.row_pressed.connect(func(item: Variant):
			var f := item as Fighter
			if f.id == _sel:
				UIManager.push("world_editor", {"person": String(row_of[f.id])})
				return
			_sel = f.id
			_roster_list(base))
		Desk.roster(c, summary, table, _view, func(k: String):
			_view = k
			_roster_list(base), "Selecione novamente para abrir a ficha.")
	if not outside.is_empty():
		c.add_child(UIKit.section_header("Fora das carreiras (%d)" % outside.size()))
		for row: Dictionary in outside.slice(0, _limit):
			var id := String(row.id)
			if _first_id.is_empty():
				_first_id = id
			c.add_child(UIKit.menu_row("user", row.name, Index.state_label(Index.state_of(row, _org)), UIManager.push.bind("world_editor", {"person": id})))
		if outside.size() > _limit:
			c.add_child(UIKit.button("Mostrar mais atletas", "GhostButton", func():
				_limit += PAGE
				_roster_list(base), "down"))


# --- Ficha do atleta -----------------------------------------------------------------------

func _profile(c: VBoxContainer, base: GameWorld, row: Dictionary, can_edit: bool) -> void:
	var f := Index.career_fighter(base, row)
	if f == null:
		_outside(c, row, can_edit)
		return
	var cols := Desk.split(c, 0.84)
	var profile: VBoxContainer = cols[0]
	profile.add_child(_header(base, f, row))
	profile.add_child(UIKit.button("Abrir estúdio 3D", "PrimaryButton", _open_editor.bind(base, f, row, "hub"), "user"))
	if Desk.wide():
		profile.add_child(UIKit.label(I18n.t("Pontos fortes"), "Section"))
		profile.add_child(UIKit.label(RosterCreator.strengths(f), "Body", true))
		profile.add_child(UIKit.label(I18n.t("As edições valem nas próximas carreiras deste mundo."), "Small", true))
	c = cols[1]
	c.add_child(UIKit.segment(TABS, _tab, func(k: String):
		_tab = k
		refresh()
		scroll_to_top()))
	match _tab:
		"atributos":
			_attributes(c, base, f, row)
		"lutas":
			_fights(c, base, f)
		"editar":
			_edit_tab(c, base, f, row, can_edit)
		_:
			_summary(c, base, f, row)


## O topo da ficha: o atleta recortado, o nome, a nota geral e o cartel.
func _header(base: GameWorld, f: Fighter, row: Dictionary) -> Control:
	return UIKit.ink_card(func(v: VBoxContainer):
		var h := UIKit.hbox(UITokens.S2)
		var cut := FightKit.cutout(base, f, 150, false, 1.1)
		h.add_child(cut)
		var tv := UIKit.vbox(4)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var top := UIKit.hbox(8)
		top.add_child(UIKit.flag(f.nation, 30))
		var orgs: PackedStringArray = []
		for code: String in row.orgs:
			orgs.append(_title(code))
		var o := UIKit.label(" · ".join(orgs), "Caps")
		o.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(o)
		tv.add_child(top)
		var n := UIKit.label(f.display_name(), "H2", true)
		n.uppercase = true
		tv.add_child(n)
		if f.nickname != "":
			tv.add_child(UIKit.label("\"%s\"" % f.nickname, "Small"))
		tv.add_child(UIKit.label("%s · %s" % [Matchmaker.division_short(f.division), f.record_text()], "Body"))
		h.add_child(tv)
		var ovr := UIKit.stat(str(f.level()), "Geral", FightKit.level_color(f.level()))
		ovr.size_flags_horizontal = Control.SIZE_SHRINK_END
		ovr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(ovr)
		v.add_child(h), UITokens.S1)


func _summary(c: VBoxContainer, base: GameWorld, f: Fighter, row: Dictionary) -> void:
	var edits := Index.edits_of(String(row.id))
	if not edits.is_empty():
		c.add_child(UIKit.state_pill("%d %s editados" % [edits.size(), "campo" if edits.size() == 1 else "campos"], UIColors.GREEN, 17))
	var card := UIKit.card("Card", UITokens.S1)
	card.add_child(UIKit.kv("Idade", "%d anos" % base.age_of(f)))
	card.add_child(UIKit.kv("Altura", Fmt.height(f.height_cm)))
	card.add_child(UIKit.kv("Envergadura", "%d cm" % f.reach_cm))
	card.add_child(UIKit.kv("Peso habitual", Fmt.kg(f.natural_kg)))
	card.add_child(UIKit.kv("Guarda", "Alternada" if f.vida.has("alterna") else ("Canhota" if f.southpaw else "Ortodoxa")))
	card.add_child(UIKit.kv("Estilo", Styles.describe(f)))
	var team := base.team(f.team_id)
	if team != null:
		card.add_child(UIKit.menu_row("team", team.name, "Ver equipe", UIManager.push.bind("academias", {"editor":true, "gym":team.name})))
	card.add_child(UIKit.kv("Potencial", str(int(round(f.potential)))))
	c.add_child(UIKit.card_panel(card))
	c.add_child(UIKit.section_header("Organizações"))
	for code: String in row.orgs:
		c.add_child(UIKit.label(_title(code), "H3", true))


func _attributes(c: VBoxContainer, base: GameWorld, f: Fighter, row: Dictionary) -> void:
	var edits := Index.edits_of(String(row.id))
	for g: Array in Fighter.GROUPS:
		var card := UIKit.card("Card", UITokens.S1)
		card.add_child(UIKit.label(String(g[0]), "Section"))
		for k: String in g[1]:
			var v := int(round(f.a(k)))
			var line := UIKit.hbox(10)
			line.custom_minimum_size.y = 40
			var name := UIKit.label(String(Fighter.ATTR_NAMES.get(k, k)) + (" ✎" if edits.has(k) else ""), "Body")
			name.custom_minimum_size.x = 170
			line.add_child(name)
			var bar := UIKit.bar(v, 100, FightKit.level_color(v), 8)
			bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			line.add_child(bar)
			var val := FightKit.level_label(v, "Value")
			val.custom_minimum_size.x = 44
			val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			line.add_child(val)
			card.add_child(line)
		c.add_child(UIKit.card_panel(card))
	c.add_child(UIKit.button("Editar atributos", "PrimaryButton", _open_editor.bind(base, f, row, "atributos"), "tactics"))


func _fights(c: VBoxContainer, base: GameWorld, f: Fighter) -> void:
	var real := Archive.documented(base, f)
	if real.is_empty():
		real = RealBouts.raw(f)
	var row: Dictionary = _catalog.get(params.get("person", ""), {})
	var ufc := String(f.vida.get("ufcstats", "")) != ""
	if not ufc and not _mirror:
		var src := String(FightHistoryWeb.item(FightHistoryWeb.key_of(f)).get("fonte", ""))
		var label := "Buscar de novo na internet" if src != "" else "Buscar na internet"
		c.add_child(UIKit.button(label, "PrimaryButton" if real.is_empty() else "GhostButton", _fetch_one.bind(base, f, row), "globe"))
		if src != "":
			c.add_child(UIKit.label("Lutas baixadas de: %s." % {"espn": "ESPN", "sherdog": "Sherdog", "wiki": "Wikipedia"}.get(src, src), "Muted", true))
	if real.is_empty():
		c.add_child(UIKit.state_block("empty", "Sem a carreira luta a luta", "Cartel do atleta   %s." % f.record_text()))
		return
	var tally := {"V":0, "D":0, "E":0, "SR":0}
	for b: Array in real:
		tally[b[1]] = int(tally.get(b[1], 0)) + 1
	var rec := "%d-%d-%d" % [tally.V, tally.D, tally.E]
	if tally.SR > 0:
		rec += " · %d SR" % tally.SR
	c.add_child(UIKit.label(I18n.t("%d lutas registradas (%s). Cartel no jogo %s.") % [real.size(), rec, f.record_text()], "Small", true))
	var key := Archive.key_of(base, f)
	var page := preload("res://scripts/ui/components/progressive_roster.gd").new()
	c.add_child(page)
	var fill := func(list: Container, i: int):
		var bout: Array = real[real.size() - i - 1]
		if _mirror:
			var item := RealBouts.shown_bout(bout)
			var name := String(item[2])
			if name == String(bout[2]) and not MirrorWorld._reverse.has(name):
				name = I18n.t("Adversário não identificado")
			var detail := "%s   ·   %s   ·   %s" % [item[0],item[1],item[7]]
			var block := UIKit.vbox(2)
			block.add_child(UIKit.label(name,"Section",true))
			block.add_child(UIKit.label(detail,"Small",true))
			list.add_child(block)
		else:
			list.add_child(ArchiveRoutes.fight_row(key, f.display_name(), bout))
	page.start(scroll(), UIKit.vbox(2), real.size(), fill)


func _edit_tab(c: VBoxContainer, base: GameWorld, f: Fighter, row: Dictionary, can_edit: bool) -> void:
	c.add_child(UIKit.label("As partidas em andamento mantêm seus elencos.", "Small", true))
	var rows: Array = [
		UIKit.menu_row("user", "Dados e medidas", "Nome, apelido, país, idade, altura e peso", _open_editor.bind(base, f, row, "ficha")),
		UIKit.menu_row("tactics", "Estilo de luta", Styles.describe(f), _open_editor.bind(base, f, row, "estilo")),
		UIKit.menu_row("chart", "Atributos", "Nota geral %d" % f.level(), _open_editor.bind(base, f, row, "atributos")),
		UIKit.menu_row("star", "Aparência", "Rosto, cabelo, corpo e tatuagens", _open_editor.bind(base, f, row, "hub")),
	]
	c.add_child(UIKit.menu_group(rows))
	var edits := Index.edits_of(String(row.id))
	if not edits.is_empty() or ((_personal.get(row.id, {}) as Dictionary).has("look")):
		var id := String(row.id)
		c.add_child(UIKit.button("Desfazer edições", "GhostButton", func():
			UIManager.confirm(I18n.t("Restaurar %s?") % f.display_name(), I18n.t("O perfil, os atributos e a aparência serão restaurados. Suas notas serão mantidas."), I18n.t("Restaurar"), _reset_record.bind(id)), "back"))
	_personal_fields(c, row, can_edit)


func _reset_record(id: String) -> void:
	if Index.write_edits(id, {}, {}, true) != OK:
		UIManager.toast(I18n.t("Não foi possível apagar as edições."), UIColors.RED)
		return
	WorldEditorBase.invalidate()
	UIManager.toast(I18n.t("Edições desfeitas."))
	refresh()


func editor_back() -> bool:
	if not _notes_dirty:
		return false
	UIManager.dialog(I18n.t("Nota pessoal pendente"), I18n.t("Salvar a nota e o apelido de busca antes de sair?"), [
		{"text": I18n.t("Salvar e sair"), "style": "PrimaryButton", "cb": func():
			if _save_notes():
				UIManager.back()},
		{"text": I18n.t("Continuar editando"), "style": "GhostButton"},
		{"text": I18n.t("Descartar e sair"), "style": "DangerButton", "cb": UIManager.back}])
	return true


func _save_notes() -> bool:
	if _note.length() > 280:
		UIManager.toast(I18n.t("A nota deve ter até 280 caracteres."), UIColors.RED)
		return false
	var err := Index.write_personal(_notes_id, _alias, _note)
	if err != OK:
		UIManager.toast(I18n.t("Não foi possível salvar a ficha pessoal."), UIColors.RED)
		return false
	_notes_dirty = false
	UIManager.toast(I18n.t("Ficha pessoal salva."), UIColors.GREEN)
	refresh()
	return true


## Apelido de busca e nota (só neste aparelho; não mudam o atleta).
func _personal_fields(c: VBoxContainer, row: Dictionary, can_edit: bool) -> void:
	c.add_child(UIKit.section_header("Minhas notas"))
	c.add_child(UIKit.label("O apelido de busca ajuda a achar o atleta. A nota é só sua.", "Small", true))
	if not can_edit:
		c.add_child(UIKit.label("O arquivo pessoal não pôde ser lido. A cópia anterior não será sobrescrita.", "Body", true))
		return
	var local: Dictionary = _personal.get(row.id, {})
	if not _notes_dirty or _notes_id != String(row.id):
		_notes_id = String(row.id)
		_alias = local.get("alias", "")
		_note = local.get("note", "")
	var alias := LineEdit.new()
	alias.text = _alias
	alias.placeholder_text = "Apelido de busca"
	alias.accessibility_name = "Apelido de busca"
	alias.max_length = 60
	alias.custom_minimum_size.y = 46
	c.add_child(alias)
	var note := TextEdit.new()
	note.text = _note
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
	var meter := UIKit.label("", "Small")
	meter.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	c.add_child(meter)
	var save := UIKit.button("Salvar anotações", "GhostButton", _save_notes, "check")
	c.add_child(save)
	var update := func():
		_note = note.text
		_alias = alias.text
		_notes_dirty = _note != local.get("note", "") or _alias != local.get("alias", "")
		meter.text = "%d / 280" % _note.length()
		meter.add_theme_color_override(&"font_color", UIColors.RED if _note.length() > 280 else UIColors.MUTED)
		save.disabled = not _notes_dirty or _note.length() > 280
	note.text_changed.connect(update)
	alias.text_changed.connect(func(_text: String): update.call())
	update.call()


## Quem está no índice mas não entra nas carreiras (ficha de referência da PFL e do ONE, por
## exemplo): o que se sabe e a base pessoal.
func _outside(c: VBoxContainer, row: Dictionary, can_edit: bool) -> void:
	c.add_child(UIKit.label(row.name, "H2", true))
	c.add_child(UIKit.state_block("empty", "Fora das carreiras", "Este atleta está fora do elenco atual."))
	if row.division != "":
		var category := String(row.division)
		if not DataDB.division(category).is_empty():
			category = Matchmaker.division_short(category)
		c.add_child(UIKit.kv("Categoria", category))
	if row.team != "":
		c.add_child(UIKit.kv("Equipe na ficha", String(row.team)))
	for code: String in row.orgs:
		c.add_child(UIKit.label(_title(code), "H3", true))
	_personal_fields(c, row, can_edit)


func _open_editor(base: GameWorld, f: Fighter, row: Dictionary, tab: String) -> void:
	UIManager.push("career_editor", {"fighter": f.id, "base": base, "row": String(row.id), "tab": tab})


# --- Internet --------------------------------------------------------------------------------

func _cartel(f: Fighter) -> Array:
	return [int(f.record.get("w", 0)), int(f.record.get("l", 0)), int(f.record.get("d", 0))]


## Leva um histórico aceito para o mundo do editor e para a carreira aberta (se o atleta está lá).
func _use(base: GameWorld, f: Fighter, row: Dictionary, it: Dictionary, flush := true) -> void:
	if flush:
		FightHistoryWeb.save_item(FightHistoryWeb.key_of(f), it)
	else:
		FightHistoryWeb.put(FightHistoryWeb.key_of(f), it)
	FightHistoryWeb.refine(f, it)


func _fetch_one(base: GameWorld, f: Fighter, row: Dictionary) -> void:
	var job: Node = HistoryJob.new()
	add_child(job)
	var box := UIKit.vbox(UITokens.S2)
	box.add_child(UIKit.label("Buscando %s" % f.display_name(), "Section"))
	box.add_child(UIKit.label("ESPN, depois Sherdog, depois Wikipedia.", "Small", true))
	box.add_child(UIKit.button("Parar", "GhostButton", func():
		job.call("cancel")
		UIManager.close_modal()))
	var sheet := UIManager.show_modal(box, true)
	var raw: Dictionary = await job.call("history", f.first, f.last)
	var stopped := bool(job.get("stopped"))
	job.queue_free()
	# Folha fechada com um toque fora ou com o voltar: a busca vale como cancelada.
	if stopped or not is_inside_tree() or not UIManager.modal_open(sheet):
		return
	UIManager.close_modal()
	if raw.is_empty():
		UIManager.toast("Não encontramos lutas de %s." % f.short_name(), UIColors.RED)
		return
	var it := FightHistoryWeb.build_item(raw, _cartel(f), f.nation, f.vida.has("liga_real_c"))
	var fights: Array = it.get("lutas", raw.get("lutas", []))
	var src := String({"espn": "ESPN", "sherdog": "Sherdog", "wiki": "Wikipedia"}.get(String(raw.get("fonte", "")), "internet"))
	var v := UIKit.vbox(UITokens.S2)
	v.add_child(UIKit.label("%s: %d lutas" % [src, fights.size()], "Section"))
	var w := fights.filter(func(x: Array) -> bool: return x[1] == "V").size()
	var l := fights.filter(func(x: Array) -> bool: return x[1] == "D").size()
	v.add_child(UIKit.label("Encontrado   %d-%d   /   Atual   %s" % [w, l, f.record_text()], "Body", true))
	var last5 := fights.duplicate()
	last5.reverse()
	for x: Array in last5.slice(0, 5):
		v.add_child(UIKit.label("%s · %s · %s · %s" % [String(x[0]), {"V": "Vitória", "D": "Derrota", "E": "Empate"}.get(String(x[1]), "Sem resultado"), String(x[2]), String(x[4])], "Meta", true))
	if String(it.get("motivo", "")) != "":
		v.add_child(UIKit.label("Não usei: %s." % String(it.motivo), "Body", true))
		v.add_child(UIKit.button("Fechar", "GhostButton", UIManager.close_modal))
	else:
		v.add_child(UIKit.label("O atleta fica com estas lutas, o cartel acertado e o repertório que elas mostram, nas próximas carreiras.", "Small", true))
		v.add_child(UIKit.button("Usar estas lutas", "PrimaryButton", func():
			UIManager.close_modal()
			_use(base, f, row, it)
			UIManager.toast("Histórico de %s atualizado pela internet." % f.short_name(), UIColors.GREEN)
			refresh()))
		v.add_child(UIKit.button("Cancelar", "GhostButton", UIManager.close_modal))
	if String(raw.get("pagina", "")) != "":
		var url := String(raw.pagina)
		v.add_child(UIKit.button("Abrir a página", "GhostButton", func(): OS.shell_open(url), "globe"))
	UIManager.show_modal(v, true)


## Todos que ainda não têm a carreira luta a luta (fora do UFC), um de cada vez, até acabar ou
## parar. Só entra o que bate com o cartel do jogo.
func _batch() -> void:
	if _mirror or _batching:
		return
	_batching = true
	await _batch_run()
	_batching = false


var _batching := false


func _batch_run() -> void:
	var base := WorldEditorBase.world()
	if base == null:
		UIManager.toast("Preparando a busca…")
		base = await WorldEditorBase.build(get_tree())
		if base == null or not is_inside_tree():
			return
	var todo: Array = []
	for row: Dictionary in _catalog.values():
		var f := Index.career_fighter(base, row)
		if f == null or not RealWorld.is_real_fighter(f) or String(f.vida.get("ufcstats", "")) != "" or not RealBouts.raw(f).is_empty():
			continue
		if not FightHistoryWeb.item(FightHistoryWeb.key_of(f)).is_empty():
			continue
		todo.append([row, f])
	if todo.is_empty():
		UIManager.toast("Todos já têm a carreira luta a luta.", UIColors.GREEN)
		return
	var job: Node = HistoryJob.new()
	add_child(job)
	var box := UIKit.vbox(UITokens.S2)
	box.add_child(UIKit.label("Refinando pela internet", "Section"))
	var line := UIKit.label("", "Body", true)
	box.add_child(line)
	var bar := UIKit.bar(0, todo.size(), UIColors.GREEN, 10)
	box.add_child(bar)
	box.add_child(UIKit.label("Deixe o jogo aberto. Você pode parar quando quiser: o que já chegou fica salvo.", "Small", true))
	box.add_child(UIKit.button("Parar", "GhostButton", func(): job.call("cancel")))
	var sheet := UIManager.show_modal(box, true)
	var ok := 0
	var skipped := 0
	for i in todo.size():
		# Folha fechada com um toque fora ou com o voltar vale como "Parar": o que já chegou é
		# gravado logo abaixo.
		if bool(job.get("stopped")) or not is_inside_tree() or not UIManager.modal_open(sheet):
			break
		var row: Dictionary = todo[i][0]
		var f: Fighter = todo[i][1]
		line.text = "%d de %d · %d refinados · %s" % [i + 1, todo.size(), ok, f.display_name()]
		bar.value = i
		var raw: Dictionary = await job.call("history", f.first, f.last)
		if raw.is_empty():
			skipped += 1
			continue
		var it := FightHistoryWeb.build_item(raw, _cartel(f), f.nation, f.vida.has("liga_real_c"))
		if String(it.get("motivo", "")) != "":
			skipped += 1
			continue
		_use(base, f, row, it, false)
		ok += 1
		if ok % 10 == 0:
			FightHistoryWeb.flush()
	FightHistoryWeb.flush()
	job.call("cancel")
	job.queue_free()
	if is_inside_tree():
		if UIManager.modal_open(sheet):
			UIManager.close_modal()
		UIManager.toast("%d atletas atualizados, %d com cartel divergente." % [ok, skipped], UIColors.GREEN if ok > 0 else UIColors.RED)
		refresh()
