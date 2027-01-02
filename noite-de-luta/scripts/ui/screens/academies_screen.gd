extends BaseScreen
## A mesma equipe pode ter atletas em várias organizações e lutadores que já saíram.
const Gyms := preload("res://scripts/systems/real_gyms.gd")
const Desk := preload("res://scripts/ui/components/editor_ui.gd")
const Entries := preload("res://scripts/ui/components/progressive_roster.gd")
const Index := preload("res://scripts/systems/world_editor_index.gd")
const Search := preload("res://scripts/ui/screens/sections_screen.gd")
const Archive := preload("res://scripts/systems/fight_archive.gd")
var _unmatched := []
var _loading := false
var _editor := false
var _clubs := {}
var _results: VBoxContainer
var _look_box: VBoxContainer
var _query: LineEdit
var _first := ""
var _tab := "active"
var _order := "size"


func setup(p: Dictionary) -> void:
	super.setup(p)
	_editor = bool(p.get("editor", false)) or world() == null
	show_nav = not _editor
	max_content_width = 1480
	screen_title = "Academias"
	scroll().follow_focus = true


func _stamp() -> String:
	return super._stamp() + "/" + str(WorldEditorBase.revision) + "/" + str(Index.user_revision)


func refresh() -> void:
	var host := reset()
	var w := WorldEditorBase.world() if _editor else world()
	if w == null:
		host.add_child(UIKit.state_block("loading", "Preparando as equipes"))
		if _editor and not _loading:
			_loading = true
			_prepare.call_deferred()
		return
	_clubs.clear()
	_unmatched.clear()
	var requested := String(params.get("gym", ""))
	_collect(w, requested)
	if requested.is_empty():
		_directory(host, w)
	elif _clubs.has(requested):
		_profile(host, w, _clubs[requested])
	else:
		host.add_child(HubKit.idle(I18n.t("Equipe indisponível"), "academia"))
	UIManager.refresh_chrome()


func _prepare() -> void:
	if not is_inside_tree():
		return
	await WorldEditorBase.build(get_tree())
	_loading = false
	if is_inside_tree() and UIManager.current() == self and WorldEditorBase.ready():
		refresh()


func _add_club(key: String, title: String, city: String, nation: String, t: Team) -> void:
	var place := city
	if nation != "":
		place += (", " if place != "" else "") + I18n.t(DataDB.nation_name(nation))
	_clubs[key] = {"key":key, "title":title, "place":place, "nation":nation, "team":t,
		"active":[], "past":[], "camps":[], "ranked":0, "agenda":[], "names":[],
		"keywords":Search.search_key(title + " " + place + " " + nation + " " + (t.short if t != null else ""))}


func _collect(w: GameWorld, requested: String) -> void:
	var by_id := {}
	var docs := Gyms.directory() if Gyms.available(w) else {}
	for t: Team in w.teams.values():
		if t.kind != "academia":
			continue
		var key := t.name
		if _clubs.has(key) or (t.is_user and docs.has(key)):
			key = "team/%d" % t.id
		if requested != "" and key != requested:
			continue
		by_id[t.id] = key
		var info: Dictionary = docs.get(key, {})
		_add_club(key, t.name, String(info.get("city", t.city)), String(info.get("nation", t.nation)), t)
	for title: String in docs:
		if requested != "" and title != requested:
			continue
		var row: Dictionary = docs[title]
		if not _clubs.has(title):
			_add_club(title, title, row.city, row.nation, null)
		for m: Dictionary in row.members:
			_clubs[title].names.append(m.name)
			if requested != "":
				_unmatched.append(m)
	for f: Fighter in w.fighters.values():
		var key := String(by_id.get(f.team_id, ""))
		if key != "":
			var club: Dictionary = _clubs[key]
			club.names.append(f.display_name() + " " + f.nickname)
			if f.retired:
				club.past.append(f)
			else:
				club.active.append(f)
				if w.rank_of(f) >= 0 and w.rank_of(f) <= 15:
					club.ranked += 1
				if f.bout_id >= 0 and not _editor:
					var b := w.bout(f.bout_id)
					if b != null and b.status == "marcada" and b not in club.agenda:
						club.agenda.append(b)
		if requested == "":
			continue
		for stint: Dictionary in f.past_teams:
			if by_id.get(int(stint.t), "") == requested and key != requested and f not in _clubs[requested].past:
				_clubs[requested].past.append(f)
		if docs.has(requested):
			for m: Dictionary in Gyms.links(w, f):
				if m.gym == requested:
					_unmatched.erase(m)
				if m.gym != requested or key == requested:
					continue
				var bucket := "camps" if m.kind in ["associada", "camp"] else "past"
				if f not in _clubs[requested][bucket]:
					_clubs[requested][bucket].append(f)
	if requested == "":
		for club: Dictionary in _clubs.values():
			club.keywords += " " + Search.search_key(" ".join(club.names))


func _directory(host: VBoxContainer, w: GameWorld) -> void:
	screen_title = "Academias"
	var tools := UIKit.vbox(UITokens.S2)
	_query = Desk.search("Equipe, atleta, cidade ou país", params.get("q", ""), _filter, func():
		if _first != "":
			_open(_first))
	tools.add_child(_query)
	var order := OptionList.new()
	order.add(OptionRow.pick(I18n.t("Ordem"), [["size", I18n.t("Maior elenco")], ["top", I18n.t("Mais gente no top 15")], ["az", I18n.t("Nome")]], _order, func(k: String):
		_order = k
		_filter(_query.text)))
	tools.add_child(order)
	_results = UIKit.vbox(0)
	if UILayout.side_by_side():
		host.add_child(tools)
		_look_box = UIKit.vbox(0)
		beside(_look_box, 0.8).add_child(_results)
	else:
		host.add_child(tools)
		host.add_child(_results)
	_filter(_query.text)


## A casa no cartaz: os rostos de quem ela tem de melhor ou, sem time no mundo, a foto do lugar.
func _poster(w: GameWorld, club: Dictionary) -> Control:
	var crew: Array = (club.active as Array).duplicate()
	crew.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.level() > b.level())
	var p: Control
	if club.team != null and not crew.is_empty():
		var faced := crew.filter(func(f: Fighter) -> bool: return Portraits.has_face(w, f))
		p = AthletePoster.of_team(w, club.team, faced + crew.filter(func(f: Fighter) -> bool: return f not in faced))
	else:
		p = CoverPoster.make(club.title, "academia", club.place)
	p.custom_minimum_size.y = clampf(HubKit.free_height(true), 280.0, 700.0) if UILayout.side_by_side() else 400.0
	return p


func _filter(q: String) -> void:
	params["q"] = q
	UIKit.clear(_results)
	_first = ""
	var words := Search.search_key(q).split(" ", false)
	var hits := []
	for club: Dictionary in _clubs.values():
		if Desk.matches(club.keywords, words):
			hits.append(club)
	hits.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var an := Desk.matches(Search.search_key(a.title), words)
		var bn := Desk.matches(Search.search_key(b.title), words)
		if an != bn:
			return an
		if _order == "top" and a.ranked != b.ranked:
			return a.ranked > b.ranked
		if _order != "az" and a.active.size() != b.active.size():
			return a.active.size() > b.active.size()
		return a.title.naturalnocasecmp_to(b.title) < 0)
	if hits.is_empty():
		_results.add_child(HubKit.idle(I18n.t("Nenhuma academia encontrada"), "academia"))
		return
	_first = hits.front().key
	var w := WorldEditorBase.world() if _editor else world()
	if look != null:
		UIKit.clear(_look_box)
		_look_box.add_child(_poster(w, hits.front()))
	var list := Entries.new()
	_results.add_child(PaperSheet.of(list))
	list.start(scroll(), UIKit.vbox(0), hits.size(), func(rows: Container, i: int):
		var club: Dictionary = hits[i]
		var row := PaperRow.house(club.team, _open.bind(club.key)) if club.team != null else PaperRow.plain(club.title, _open.bind(club.key))
		row.title = club.title
		row.under = club.place
		row.side = str(club.active.size() if _order != "top" else club.ranked)
		row.low = I18n.t("no top 15") if _order == "top" else I18n.t("atletas")
		row.mine = club.team != null and not _editor and club.team.id == w.user_team_id
		if look != null:
			look.follow(row, club.key, _poster.bind(w, club))
		rows.add_child(row), int(get_meta(&"scroll_y", 0)))


func _open(key: String) -> void:
	UIManager.push("academias", {"gym":key, "editor":_editor})


func _profile(host: VBoxContainer, w: GameWorld, club: Dictionary) -> void:
	screen_title = club.title
	var panel := beside(_poster(w, club), 0.9)
	var divisions := {}
	var styles := {}
	var leader := ""
	for f: Fighter in club.active:
		divisions[f.division] = true
		styles[f.base] = 1 + int(styles.get(f.base,0))
		if int(styles[f.base]) > int(styles.get(leader,0)):
			leader = f.base
	panel.add_child(DuelSheet.facts([
		[I18n.t("Cidade"), club.place if club.team != null else ""],
		[I18n.t("Categorias"), str(divisions.size()) if not divisions.is_empty() else ""],
		[I18n.t("No top 15"), str(club.ranked) if club.ranked > 0 else ""],
		[I18n.t("Base mais comum"), Styles.short(leader) if leader != "" else ""]]))
	if not club.agenda.is_empty():
		club.agenda.sort_custom(func(a: Bout, b: Bout) -> bool: return a.week < b.week)
		panel.add_child(HubKit.index(club.agenda.slice(0,3).map(func(b: Bout) -> Control:
			var a := w.fighter(b.a)
			var z := w.fighter(b.b)
			var ev := w.event(b.event_id)
			if a == null or z == null or ev == null:
				return null
			return ProgrammeLine.make("%s vs %s" % [a.short_name(), z.short_name()], GameWorld.fight_date_text(b.week, false, ev.weekday()), UIManager.push.bind("event", {"id": ev.id})))))
	var tabs := [["active", "Equipe"]]
	if not club.camps.is_empty() or _unmatched.any(func(m: Dictionary) -> bool: return m.kind in ["associada","camp"]):
		tabs.append(["camps","Treinos"])
	if not club.past.is_empty() or _unmatched.any(func(m: Dictionary) -> bool: return m.kind == "historia"):
		tabs.append(["past","Passagens"])
	if club[_tab].is_empty() and tabs.size() > 1 and _unmatched.is_empty():
		_tab = tabs[1][0]
	if tabs.size() > 1:
		panel.add_child(UIKit.segment(tabs, _tab, func(k: String):
			_tab = k
			_roster(w, club)))
	_results = UIKit.vbox(0)
	panel.add_child(_results)
	_roster(w, club)


func _roster(w: GameWorld, club: Dictionary) -> void:
	UIKit.clear(_results)
	var group: Array = club[_tab]
	group.sort_custom(func(a: Fighter, b: Fighter) -> bool:
		return a.level() > b.level() if a.level() != b.level() else a.last < b.last)
	if not group.is_empty():
		var list := Entries.new()
		_results.add_child(PaperSheet.of(list))
		list.start(scroll(), UIKit.vbox(0), group.size(), func(rows: Container, i: int):
			var f: Fighter = group[i]
			var row := PaperRow.of(w, f, _athlete.bind(w, f))
			row.under = "%s, %s" % [Matchmaker.division_short(f.division), Styles.short(f.base)]
			row.side = f.record_text()
			row.low = "" if f.retired else w.rank_text(f)
			row.mine = not _editor and w.is_user_fighter(f)
			rows.add_child(row), int(get_meta(&"scroll_y", 0)))
	var extra: Array = []
	for m: Dictionary in _unmatched:
		if _tab == ("camps" if m.kind in ["associada", "camp"] else ("past" if m.kind == "historia" else "active")):
			extra.append(PaperRow.plain(m.name, _archived.bind(m)))
	if not extra.is_empty():
		_results.add_child(PaperSheet.list(I18n.t("Outros atletas da academia") if _tab == "active" else "", extra))
	if group.is_empty() and extra.is_empty():
		_results.add_child(HubKit.idle(I18n.t("Sem atletas em atividade"), "academia"))


func _archived(m: Dictionary) -> void:
	var row := Archive.by_name(m.name, m.gym)
	if m.ufcstats != "":
		var uid := Archive.key_for_stats(m.ufcstats)
		if uid != "":
			row.key = uid
	UIManager.push("real_catalog", {"archive":row})


func _athlete(w: GameWorld, f: Fighter) -> void:
	if not _editor:
		UIManager.push("fighter", {"id":f.id})
		return
	var person := Index.row_for(w, f)
	if person != "":
		UIManager.push("world_editor", {"person":person})
	else:
		UIManager.push("world_editor", {"query":f.display_name()})


func _input(event: InputEvent) -> void:
	if UIManager.current() == self and not UIManager.has_modal() and Desk.focus_search(_query, event):
		get_viewport().set_input_as_handled()
