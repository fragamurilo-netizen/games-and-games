extends BaseScreen
## O mundo das ligas. Sem parâmetro, a parede com a capa de cada uma, por região. Com `series`, a página de uma delas: a
## faixa com a marca no alto e quatro assuntos, com as palavras do site da casa (as noites, os cinturões, os atletas e a
## casa por dentro). Cada assunto mora em components/league_*.gd.

const Guide := preload("res://scripts/ui/components/competition_guide.gd")
const LeagueFile := preload("res://scripts/ui/components/league_file.gd")
const Watch := preload("res://scripts/systems/competition_watch.gd")
const Nights := preload("res://scripts/ui/components/league_nights.gd")
const Belts := preload("res://scripts/ui/components/league_belts.gd")
const People := preload("res://scripts/ui/components/league_people.gd")
const House := preload("res://scripts/ui/components/league_house.gd")
const Progressive := preload("res://scripts/ui/components/progressive_roster.gd")
const Fields := preload("res://scripts/ui/components/editor_ui.gd")
const GAP := 12
const REGIONS := [["", "Todas"], ["top", "Grandes"], ["CONMEBOL", "América do Sul"], ["CONCACAF", "América do Norte"], ["UEFA", "Europa"], ["AFC", "Ásia"],
	["CAF", "África"], ["OFC", "Oceania"], ["past", "Históricas"]]
## Os nomes de aba que ainda chegam de outras telas, e onde o assunto de cada um mora.
const WAS := {"panel": "noites", "agenda": "noites", "eventos": "noites", "results": "noites", "home": "cinturoes", "titles": "cinturoes", "campeoes": "cinturoes",
	"radar": "atletas", "forma": "casa", "video": "casa", "info": "casa", "regras": "casa", "sobre": "casa"}

var _guide := Guide.new()
var _region := ""
var _tab := ""
## O que está escolhido em cada assunto da página: categoria, fase, filtro, quantos resultados.
var _state := {}
var _div: String:
	get:
		return String(_state.get("div", ""))
var _stage: String:
	get:
		return String(_state.get("stage", ""))
## Passar de liga em liga e voltar encontra cada página como ficou.
var _visits := {}


func setup(p: Dictionary) -> void:
	super.setup(p)
	max_content_width = 1700.0
	_take(p)


## O pedido de quem abriu a página: a aba, a categoria, a fase e a temporada.
func _take(p: Dictionary) -> void:
	_tab = String(p.get("tab", ""))
	_tab = String(WAS.get(_tab, _tab))
	if _tab == "" and (p.has("div") or p.has("stage")):
		_tab = "cinturoes"
	_state = {"div": String(p.get("div", "")), "stage": String(p.get("stage", "")), "show": "", "all": false}
	if p.has("edition"):
		_state["edition"] = int(p["edition"])


func refresh() -> void:
	var w := world()
	if w == null:
		return
	_guide.index(w)
	var route := String(params.get("series", ""))
	if route == "":
		_directory(w)
	else:
		_page(w, route)


# --- A parede de ligas -------------------------------------------------------------------

func _directory(w: GameWorld) -> void:
	screen_title = I18n.t("Mundo")
	screen_subtitle = I18n.t("%d ligas") % _guide.routes.filter(func(r: String) -> bool: return String(_guide.groups[r]) != "other").size()
	UIManager.refresh_chrome()
	var c := reset()
	c.add_theme_constant_override(&"separation", UITokens.S3)
	var tabs := REGIONS.filter(func(r: Array) -> bool: return r[0] == "" or _guide.routes.any(func(route: String) -> bool: return region_of(route) == r[0]))
	sections(tabs, _region, func(key: String):
		_region = key
		set_meta(&"scroll_y", 0)
		refresh())
	var files := {}
	var mine := {}
	for route: String in _guide.routes:
		# Gala avulsa de uma cidade não é liga: só a busca a encontra.
		if String(_guide.groups[route]) == "other":
			continue
		if _region == "" or region_of(route) == _region:
			files[route] = LeagueFile.of(w, _guide, route)
			if Watch.watches(w).has(route) or not (files[route] as LeagueFile).mine().is_empty():
				mine[route] = true
	var order := _sorted(files)
	var page := beside(_night(w, files, order), 0.86)
	page.add_child(_index())
	if _region == "" and not mine.is_empty():
		page.add_child(UIKit.section_header("Suas ligas"))
		_covers(page, files, order.filter(func(r: String) -> bool: return mine.has(r)), mine)
		page.add_child(UIKit.section_header("Todas as ligas"))
		order = order.filter(func(r: String) -> bool: return not mine.has(r))
	_covers(page, files, order, mine)


## A região de uma liga. Os circuitos continentais entram no continente deles.
func region_of(route: String) -> String:
	var group := String(_guide.groups.get(route, "other"))
	if group == "continental":
		return String((_guide.houses[route] as Dictionary).get("key", "other"))
	return group


## As grandes primeiro, depois quem luta antes; as históricas fecham a parede.
func _sorted(files: Dictionary) -> Array:
	var at := {}
	for route: String in files:
		var lg: LeagueFile = files[route]
		var group := String(_guide.groups[route])
		at[route] = (0 if group == "top" else (20000 if group == "past" else 1000)) + (mini(lg.lead.week - world().week, 900) if lg.lead != null else 950)
	var out := files.keys()
	out.sort_custom(func(a: String, b: String) -> bool: return at[a] < at[b] if at[a] != at[b] else _guide.routes.find(a) < _guide.routes.find(b))
	return out


## A maior noite das próximas semanas, entre as ligas da parede.
func _night(w: GameWorld, files: Dictionary, order: Array) -> Control:
	var best: FightEvent = null
	for route: String in order:
		var ev: FightEvent = (files[route] as LeagueFile).lead
		if ev != null and Guide.main(w, ev) != null and (best == null or ev.tier > best.tier or (ev.tier == best.tier and ev.week < best.week)):
			best = ev
	if best != null:
		return Nights.bill(self, w, best)
	return Nights.nothing(self, files[order[0]]) if UILayout.side_by_side() and not order.is_empty() else null


func _index() -> Control:
	var find := ProgrammeLine.make(I18n.t("Buscar liga"), "", _picker)
	find.name = "DirectoryPicker"
	return HubKit.index([find,
		ProgrammeLine.make(I18n.t("Calendário do mundo"), "", UIManager.push.bind("circuito", {"tab": "agenda"})),
		ProgrammeLine.make(I18n.t("Elencos"), "", UIManager.push.bind("elencos"))])


func _covers(page: VBoxContainer, files: Dictionary, order: Array, mine: Dictionary) -> void:
	if order.is_empty():
		return
	var room := content_width()
	var grid := GridContainer.new()
	grid.columns = clampi(roundi(room / (238.0 if UILayout.side_by_side() else 280.0)), 2, 5)
	grid.add_theme_constant_override(&"h_separation", GAP)
	grid.add_theme_constant_override(&"v_separation", GAP)
	var each := floorf((room - GAP * (grid.columns - 1)) / grid.columns)
	var list := Progressive.new()
	page.add_child(list)
	list.start(scroll(), grid, order.size(), func(into: Container, i: int): into.add_child(_cover(files[order[i]], each, mine)), int(get_meta(&"scroll_y", 0)))


func _cover(lg: LeagueFile, each: float, mine: Dictionary) -> Control:
	var when := GameWorld.fight_date_text(lg.lead.week, false).get_slice(", ", 1) if lg.lead != null else ""
	var p := LeaguePoster.make(lg.w, lg.look, lg.star(), lg.short(), when)
	p.mine = mine.has(lg.route) and not lg.mine().is_empty()
	p.custom_minimum_size = Vector2(each, roundf(each * 1.24))
	p.open(UIManager.push.bind("competicao", {"series": lg.route}), ", ".join([lg.name(), when].filter(func(x: String) -> bool: return x != "")))
	if look != null:
		look.follow(p.find_child("Tap", true, false) as BaseButton, lg.route, func() -> Control: return Nights.bill(self, lg.w, lg.lead) if lg.lead != null else Nights.nothing(self, lg))
	return p


# --- A página de uma liga ----------------------------------------------------------------

func _page(w: GameWorld, route: String) -> void:
	if not _guide.routes.has(route):
		# Quem chama pelo nome inteiro ("Professional Fighters League") cai na mesma página.
		route = Promotions.series_route(_guide.resolve(w, route))
		params.series = route
	var lg := LeagueFile.of(w, _guide, route)
	screen_title = lg.name()
	screen_subtitle = String(lg.profile().get("sede", ""))
	var c := reset()
	c.add_theme_constant_override(&"separation", UITokens.S3)
	var at := _guide.routes.find(route)
	var mast := LeagueMast.make(lg.look, [_side(at - 1 if at > 0 else -1), _side(at + 1 if at >= 0 else -1)], _picker)
	c.add_child(mast)
	big_title = mast
	UIManager.refresh_chrome()
	var tabs := _tabs(lg)
	if not tabs.any(func(t: Array) -> bool: return t[0] == _tab):
		_tab = String(tabs[0][0])
	if tabs.size() > 1:
		sections(tabs, _tab, _show)
	match _tab:
		"noites":
			Nights.build(self, lg, _state, refresh)
		"cinturoes":
			Belts.build(self, lg, _state, _again)
		"atletas":
			People.build(self, lg, _state, _again)
		"casa":
			House.build(self, lg)


## Liga que já acabou só tem a história; quem não entrega cinturão fica sem a aba dele.
func _tabs(lg: LeagueFile) -> Array:
	var words := lg.words()
	var out: Array = []
	var gone := String(_guide.groups.get(lg.route, "")) == "past" and lg.next.is_empty() and lg.past.is_empty()
	for key: String in ["noites", "cinturoes", "atletas", "casa"]:
		if (gone and key != "casa") or (key == "cinturoes" and lg.divisions().is_empty()):
			continue
		out.append([key, words[key]])
	return out


func _show(key: String) -> void:
	_tab = key
	_state.merge({"div": "", "stage": "", "show": "", "all": false}, true)
	_state.erase("limit")
	set_meta(&"scroll_y", 0)
	refresh()


func _again() -> void:
	set_meta(&"scroll_y", 0)
	refresh()


## Voltar de uma categoria leva à parede de campeões; da parede, sai da página.
func editor_back() -> bool:
	if String(params.get("series", "")) == "" or _tab != "cinturoes" or _div == "" or params.has("div") or _guide.resolve(world(), String(params.series)).get("league", "") == "vfl":
		return false
	_state.div = ""
	_again()
	return true


func _side(at: int) -> Array:
	if at < 0 or at >= _guide.routes.size():
		return ["", Callable()]
	var route := _guide.routes[at]
	return [LeagueFile.of(world(), _guide, route).short(), _switch_series.bind(route)]


func _switch_series(wanted: String) -> void:
	var old := String(params.get("series", ""))
	if wanted == "" or old == wanted or not _guide.routes.has(wanted):
		return
	var here := get_viewport().gui_get_focus_owner()
	var held := String(here.name) if is_instance_valid(here) and is_ancestor_of(here) else ""
	_visits[old] = [params, _tab, _state, scroll().scroll_vertical]
	var was: Array = _visits.get(wanted, [{"series": wanted}, _tab, {"div": "", "stage": "", "show": "", "all": false}, 0])
	params = was[0]
	_tab = was[1]
	_state = was[2]
	set_meta(&"scroll_y", was[3])
	scroll().scroll_vertical = 0
	refresh()
	await get_tree().process_frame
	if not is_inside_tree() or String(params.get("series", "")) != wanted:
		return
	# Quem passa de liga em liga pelo controle continua na mesma seta.
	if held in ["OrgPrev", "OrgNext", "OrgPicker"]:
		var tap := find_child(held, true, false) as Button
		if tap == null or tap.disabled:
			tap = find_child("OrgPicker", true, false) as Button
		tap.grab_focus()
	if int(was[3]) > 0:
		scroll().scroll_vertical = int(was[3])


# --- Achar uma liga ----------------------------------------------------------------------

func _picker() -> void:
	var w := world()
	var now := String(params.get("series", ""))
	UIManager.open_sheet(func() -> Control:
		var v := UIKit.vbox(UITokens.S2)
		v.custom_minimum_size.x = 560
		var rows := UIKit.vbox(0)
		var lines: Array = []
		for route: String in _guide.routes:
			var title := String(_guide.resolve(w, route).get("name", route))
			var nation := String(_guide.nations.get(route, ""))
			var where := DataDB.nation_name(nation) if nation != "" else ""
			var line := ProgrammeLine.make(title, where, _pick_league.bind(route, now))
			line.set_meta(&"terms", (title + " " + route + " " + where).to_lower())
			lines.append(line)
			rows.add_child(line)
		var find := func(q: String):
			var words := q.strip_edges().to_lower()
			for line: ProgrammeLine in lines:
				line.visible = words == "" or String(line.get_meta(&"terms")).contains(words)
		v.add_child(Fields.search("Buscar liga", "", find, func():
			for line: ProgrammeLine in lines:
				if line.visible:
					line.grab_focus()
					return))
		v.add_child(rows)
		return v)


func _pick_league(route: String, now: String) -> void:
	UIManager.close_modal()
	if now == "":
		UIManager.push("competicao", {"series": route})
	else:
		_switch_series(route)
