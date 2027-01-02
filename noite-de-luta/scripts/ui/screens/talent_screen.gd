extends BaseScreen
## Buscar talentos: quem dá para contratar, a mesa dos olheiros, o mercado por divisão e quem trocou de casa. A lista é
## a mesma em todas as abas: uma folha impressa com a nota do olheiro na frente e a estrela de seguir na ponta.
## O empresário busca atletas para a equipe; só a presidência do UFC mexe nos contratos da organização.
const DivisionMarket := preload("res://scripts/ui/components/division_market_kit.gd")
const Board := preload("res://scripts/systems/ufc_market.gd")
const LegendReturn := preload("res://scripts/systems/legend_return.gd")
const ArchiveRoutes := preload("res://scripts/ui/components/archive_routes.gd")
const Progressive := preload("res://scripts/ui/components/progressive_roster.gd")
const MarketKit := preload("res://scripts/ui/components/athlete_market_kit.gd")
const AthleteRoutes := preload("res://scripts/ui/components/athlete_routes_kit.gd")
const ScoutDesk := preload("res://scripts/ui/components/scout_desk_kit.gd")
const Watch := preload("res://scripts/systems/competition_watch.gd")
const Fields := preload("res://scripts/ui/components/editor_ui.gd")
const TYPES := {"entrada": "Contratação", "renovacao": "Renovação", "volta": "Retorno", "saida": "Saída"}
## A aba de cada lista. As três primeiras são a mesma lista com outra pergunta.
const GROUP := {"radar": "atletas", "ufc": "atletas", "rumo": "atletas", "olheiros": "olheiros", "events": "olheiros", "reports": "olheiros", "divisions": "divisions", "moves": "moves"}
var view := "radar"
var focus := "all"
var weight := ""
var query := ""
var school := ""
var countries := {}
var feature_id := -1
var listing: VBoxContainer
var source: Array = []
var hits: Array = []
var expanded := false


func setup(p: Dictionary) -> void:
	super.setup(p)
	weight = p.get("div", "")
	feature_id = int(p.get("id", -1))
	expanded = Promotions.expanded(world()) and Promotions.licensed()
	if p.get("ufc", false) and expanded:
		view = "ufc"
		focus = _first("ufc")
	if p.has("view"):
		view = String(p.view)
		focus = String(p.get("focus", _first(view)))


## O filtro com que cada lista abre.
func _first(k: String) -> String:
	return "open" if k == "ufc" and world().plays_ufc() else "all"


func refresh() -> void:
	var w := world()
	var c := reset()
	c.add_theme_constant_override(&"separation", UITokens.S3)
	screen_title = I18n.t("Buscar talentos")
	screen_subtitle = GameWorld.week_short(w.week)
	if feature_id >= 0 and w.fighter(feature_id) != null:
		screen_title = I18n.t("Avaliação")
		_profile(w, w.fighter(feature_id))
		UIManager.refresh_chrome()
		return
	UIManager.refresh_chrome()
	var tabs := [["atletas", "Atletas"], ["olheiros", "Olheiros"], ["divisions", "Divisões"]]
	if expanded:
		tabs.append(["moves", "Trocas"])
	sections(tabs, GROUP.get(view, "atletas"), _tab)
	match view:
		"divisions":
			DivisionMarket.build(c, w, weight, _division, _open, UILayout.side_by_side())
		"olheiros":
			_subjects(c)
			_desk(w, c)
		"events":
			_subjects(c)
			_visits(w, c)
		_:
			if view == "reports":
				_subjects(c)
			_list(w)


func _tab(k: String) -> void:
	_section({"atletas": "ufc" if expanded else "radar"}.get(k, k))


## O que tem na mesa dos olheiros.
func _subjects(c: VBoxContainer) -> void:
	c.add_child(UIKit.segment([["olheiros", "Mesa"], ["reports", "Relatórios"], ["events", "Viagens"]], view, _section))


func _list(w: GameWorld) -> void:
	_build(w)
	_select()
	var page := beside(_ahead(w.fighter(int(hits[0].id))) if UILayout.side_by_side() and not hits.is_empty() else null, 0.78)
	page.add_child(_filters(w))
	var field := Fields.search("Nome, país, cidade ou equipe", query, _search, func(): pass)
	page.add_child(field)
	listing = UIKit.vbox(UITokens.S2)
	page.add_child(listing)
	_redraw()


func _restart() -> void:
	set_meta(&"scroll_y", 0)
	scroll_to_top()
	refresh()


func _section(k: String) -> void:
	_goto(k, _first(k))


func _filter(k: String) -> void:
	focus = k
	_restart()


func _goto(k: String, f: String) -> void:
	view = k
	focus = f
	weight = ""
	query = ""
	school = ""
	_restart()


func _division(k: String) -> void:
	weight = k
	_restart()


func _school(key: String) -> void:
	school = key
	_restart()


func _search(q: String) -> void:
	if q == query:
		return
	query = q
	_select()
	_redraw()


# --- Os filtros --------------------------------------------------------------------------

func _shows(w: GameWorld) -> Array:
	match view:
		"moves":
			return [["all", "Tudo"], ["entrada", "Contratações"], ["saida", "Saídas"], ["volta", "Retornos"], ["renovacao", "Renovações"]]
		"reports":
			return [["all", "Todos"], ["finds", "Indicações"], ["visit", "Viagens"], ["seen", "Observados"], ["watch", "Em estudo"], ["follow", "Quem eu sigo"]]
		"rumo":
			var road := [["all", "Todos"], ["pronto", "Prontos"], ["perto", "Perto"], ["longe", "Longe"], ["follow", "Quem eu sigo"]]
			if not w.is_president():
				road.append(["mine", "Minha equipe"])
			return road
		"ufc":
			if w.plays_ufc():
				return [["open", "Livres para assinar"], ["back", "Podem voltar"], ["legends", "Lendas"], ["real", "Promessas reais"], ["watch", "Contrato acabando"], ["left", "Saíram"], ["tracked", "Quem eu sigo"]]
			return [["all", "Candidatos"], ["renew", "Fim de contrato"], ["comeback", "Ex-UFC"], ["roster", "Elenco"]]
	var list := [["all", "Todos"], ["new", "Até 24 anos"], ["am", "Amadores"], ["streak", "3 vitórias seguidas"], ["local", "Do meu país"], ["dwcs", "Contender Series"], ["follow", "Quem eu sigo"]]
	if not w.is_president():
		list.insert(1, ["free", "Sem equipe"])
	return list


func _filters(w: GameWorld) -> Control:
	var v := OptionList.new()
	if GROUP[view] == "atletas":
		var lists := [["radar", I18n.t("Circuitos do mundo")]]
		if expanded:
			lists.push_front(["ufc", I18n.t("Mercado do UFC")])
		if Promotions.ready(w):
			lists.append(["rumo", I18n.t("Rumo ao UFC")])
		if lists.size() > 1:
			v.add(OptionRow.pick(I18n.t("Onde"), lists, view, _section))
	var shows := _shows(w).map(func(it: Array) -> Array: return [it[0], I18n.t(it[1])])
	if not shows.any(func(it: Array) -> bool: return it[0] == focus):
		shows.append([focus, I18n.t({"all": "Candidatos", "renew": "Fim de contrato", "comeback": "Ex-UFC", "roster": "Elenco"}.get(focus, "Todos"))])
	v.add(OptionRow.pick(I18n.t("Mostrar"), shows, focus, _filter))
	var divs: Array = [["", I18n.t("Todas")]]
	for item: Dictionary in (Promotions.divisions(w) if view in ["ufc", "moves", "rumo"] else DataDB.divisions()):
		divs.append([item.id, Matchmaker.division_short(item.id)])
	var room := Promotions.openings(w, weight) if view == "ufc" and weight != "" else 0
	v.add(OptionRow.pick(I18n.t("Categoria"), divs, weight, _division, Fmt.plural(room, "vaga no elenco", "vagas no elenco") if room > 0 else ""))
	if view != "moves":
		var styles: Array = [["", I18n.t("Todos")]]
		for key: String in Styles.bases():
			styles.append([key, Styles.name(key)])
		v.add(OptionRow.pick(I18n.t("Estilo"), styles, school, _school))
	return v


# --- A lista -----------------------------------------------------------------------------

## `under` é por que ele está na lista; `low`, a data ou o prazo; `loud`, o que pede decisão.
func _entry(w: GameWorld, f: Fighter, under: String, low := "", loud := false, lead := "") -> void:
	var team := w.team(f.team_id)
	var keys := " ".join([f.display_name(), f.nickname, f.nation, DataDB.nation_name(f.nation), f.city, team.name if team != null else "", FighterGenerator.formation(f), Styles.name(f.base), Styles.name(f.base2) if f.base2 != "" else "", under, low])
	source.append({"id": f.id, "under": SeasonKit.cap(under.replace(" · ", ", ")), "low": low, "loud": loud, "lead": lead, "search": RealPhotos.slug(keys, "").replace("-", " ")})


func _matches(w: GameWorld, f: Fighter) -> bool:
	if f.retired or (weight != "" and f.division != weight):
		return false
	if focus == "follow":
		return w.is_followed(f)
	if w.is_user_fighter(f):
		return false
	if focus == "free":
		return f.team_id < 0
	if Leagues.signed(f) or Rival.signed(f) or Reality.busy(f) or Promotions.on_roster(w, f):
		return false
	match focus:
		"new": return w.age_of(f) <= 24
		"am": return not f.is_pro()
		"local": return f.nation == w.user_team().nation
		"streak": return f.is_pro() and f.streak >= 3
		"dwcs": return Promotions.dwcs_eligible(w, f)
	return true


## A mesma janela de resultados da revisão. Sem antecipar o desfecho da próxima luta.
func _renewal_note(w: GameWorld, f: Fighter) -> String:
	var form := Promotions._form(w, f, true)
	if form.wins + form.losses + form.draws == 0:
		return FighterGenerator.formation(f)
	var record := I18n.t("Fase no UFC: %dV %dD %dE") % [form.wins, form.losses, form.draws]
	if form.misses >= 2:
		return record + ", " + I18n.t("problemas na balança")
	if form.tests >= 2:
		return record + ", " + I18n.t("derrotas atenuadas")
	if form.decisive >= 2:
		return record + ", " + I18n.t("derrotas contundentes")
	return record


func _market_board() -> bool:
	return view == "ufc" and world().plays_ufc() and (focus in Board.TABS or focus == "comeback")


func _build(w: GameWorld) -> void:
	source.clear()
	if _market_board():
		for row: Dictionary in Board.rows(w, focus, weight):
			var f := w.fighter(int(row.id))
			match String(row.tone):
				# Em "Livres para assinar" o motivo já é o nome da lista.
				"ready":
					_entry(w, f, row.info, "" if focus in ["open", "back"] else row.tag)
				"exit":
					var parts := String(row.tag).split(" · ")
					_entry(w, f, row.info, parts[0], false)
				"alert":
					_entry(w, f, row.tag, Fmt.plural(maxi(0, int(f.promo.get("n", 0))), "luta", "lutas"), true)
				_:
					_entry(w, f, row.info, row.tag if String(row.tag).length() <= 14 else "")
	elif view == "moves":
		for m: Dictionary in Promotions.movements(w):
			if (focus != "all" and m.kind != focus) or (weight != "" and weight != m.div):
				continue
			var f := w.fighter(int(m.id))
			if f == null:
				continue
			var place := Promotions.move_place(m)
			_entry(w, f, I18n.t(TYPES.get(m.kind, m.kind)) + ": " + String(m.reason) + (", " + place if place != "" else ""), GameWorld.week_short(int(m.week)), m.kind == "saida")
	elif view == "ufc":
		_build_ufc(w)
	elif view == "reports":
		_reports(w)
	elif view == "rumo":
		var pos := {}
		for row: Dictionary in UfcPath.board(w, weight):
			var f := w.fighter(int(row.id))
			if f == null or (focus in ["pronto", "perto", "longe"] and row.stage != focus) or (focus == "follow" and not w.is_followed(f)) or (focus == "mine" and not w.is_user_fighter(f)):
				continue
			pos[f.division] = int(pos.get(f.division, 0)) + 1
			var note := String(row.label)
			if not (row.missing as Array).is_empty():
				note = I18n.t("Falta") + " " + ", ".join(row.missing)
			elif not (row.route as Array).is_empty():
				note += ", " + String(row.route[0])
			var mv := int(row.move)
			var moved := I18n.t("Novo") if mv == 999 else (I18n.t("Subiu %d") % mv if mv > 0 else (I18n.t("Caiu %d") % -mv if mv < 0 else ""))
			_entry(w, f, note, moved, false, str(int(pos[f.division])))
	else:
		var pool := w.fighters.values().filter(func(f: Fighter) -> bool: return _matches(w, f))
		Scouting.sort_market(w, pool)
		for f: Fighter in pool:
			var team := w.team(f.team_id)
			_entry(w, f, "%s, %s" % [f.city if f.city != "" else DataDB.nation_name(f.nation), team.name if team != null else I18n.t("sem equipe")])


func _build_ufc(w: GameWorld) -> void:
	if focus == "legends":
		for f: Fighter in History.legend_fighters(w):
			if not LegendReturn.block(w, f).is_empty() or (weight != "" and weight not in LegendReturn.divisions(w, f)):
				continue
			var months := maxi(1, roundi((w.week - f.retired_week) / 4.35))
			_entry(w, f, I18n.t("Fora há %s") % Fmt.plural(months, "mês", "meses"))
	elif focus in ["renew", "roster"]:
		var roster := []
		for f: Fighter in w.fighters.values():
			if (weight == "" or f.division == weight) and Promotions.on_roster(w, f) and (focus == "roster" or int(f.promo.get("n", 0)) <= 1):
				roster.append(f)
		roster.sort_custom(func(a: Fighter, b: Fighter) -> bool:
			var diff := int(a.promo.get("n", 0)) - int(b.promo.get("n", 0))
			return diff < 0 if diff != 0 else a.display_name() < b.display_name())
		for f: Fighter in roster:
			var left := Fmt.plural(maxi(0, int(f.promo.get("n", 0))), "luta restante", "lutas restantes")
			_entry(w, f, left + (", " + _renewal_note(w, f) if focus == "renew" else ""), "", focus == "renew")
	else:
		for row: Dictionary in Promotions.prospects(w, weight):
			var f := w.fighter(int(row.id))
			if focus == "comeback" and not Board.former(w, f):
				continue
			_entry(w, f, row.reason, I18n.t("Retorno") if Board.former(w, f) else "")


func _reports(w: GameWorld) -> void:
	var seen := {}
	if focus in ["all", "finds"]:
		for x: Dictionary in ScoutDesk.live_finds(w):
			var f := w.fighter(int(x.id))
			if f != null and not seen.has(f.id) and (weight == "" or weight == f.division):
				_entry(w, f, ScoutDesk.find_source(x), GameWorld.week_short(int(x.week)))
				seen[f.id] = true
	if focus in ["all", "watch"]:
		for job: Dictionary in Scouting.jobs(w):
			var f := w.fighter(int(job.id))
			if f != null and not seen.has(f.id) and (weight == "" or weight == f.division):
				_entry(w, f, I18n.t("Em estudo"), Fmt.plural(int(job.left), "semana", "semanas"))
				seen[f.id] = true
	if focus in ["all", "visit"]:
		for r: Dictionary in w.scouting.get("relatorios", []):
			var f := w.fighter(int(r.id))
			if f != null and not seen.has(f.id) and (weight == "" or weight == f.division):
				_entry(w, f, String(r.note), GameWorld.week_short(int(r.week)))
				seen[f.id] = true
	if focus in ["all", "seen", "follow"]:
		for f: Fighter in w.fighters.values():
			if f.retired or seen.has(f.id) or (weight != "" and weight != f.division):
				continue
			var followed := w.is_followed(f)
			var known := f.known >= 0.4 and not w.is_user_fighter(f)
			if (focus == "follow" and followed) or (focus == "seen" and known) or (focus == "all" and (known or followed)):
				_entry(w, f, FighterGenerator.formation(f))


func _select() -> void:
	if countries.is_empty():
		for code: String in DataDB.nations_doc().nations:
			countries[RealPhotos.slug(DataDB.nation_name(code), "")] = code
			countries[code.to_lower()] = code
	var slug := RealPhotos.slug(query, "")
	var country: String = countries.get(slug, "")
	var terms := slug.split("-", false)
	var w := world()
	hits = source.filter(func(row: Dictionary) -> bool:
		var f := w.fighter(int(row.id))
		if school != "" and f.base != school and f.base2 != school:
			return false
		if country != "":
			return f.nation == country
		for word: String in terms:
			if not String(row.search).contains(word):
				return false
		return true)


func _redraw() -> void:
	UIKit.clear(listing)
	var w := world()
	if hits.is_empty():
		listing.add_child(HubKit.idle(I18n.t("Ninguém por aqui"), "academia"))
		if view == "reports" and source.is_empty() and focus == "all" and weight == "":
			listing.add_child(HubKit.tapes([[I18n.t("Mandar olheiro a um evento"), "InkButton", _section.bind("events")]]))
		elif weight != "" or school != "" or query != "" or focus != _first(view):
			listing.add_child(HubKit.tapes([[I18n.t("Limpar filtros"), "InkButton", _section.bind(view)]]))
		return
	var head := UIKit.section_header(Fmt.plural(hits.size(), "nome", "nomes") if view != "moves" else Fmt.plural(hits.size(), "troca", "trocas"))
	if _market_board():
		Portrait.add_group_button(head, w, hits.map(func(r: Dictionary) -> Fighter: return w.fighter(int(r.id))))
	listing.add_child(head)
	# A nota vai na frente quando a lista inteira é de gente de fora.
	var graded := Scouting.quality(w) > 0.0 and (view in ["radar", "reports"] or (view == "ufc" and focus in ["open", "back", "real", "all", "comeback"]))
	var list := Progressive.new()
	listing.add_child(PaperSheet.of(list))
	list.start(scroll(), UIKit.vbox(0), hits.size(), func(into: Container, i: int): into.add_child(_row(w, hits[i], graded)), int(get_meta(&"scroll_y", 0)))


func _row(w: GameWorld, r: Dictionary, graded: bool) -> Control:
	var f := w.fighter(int(r.id))
	var row := PaperRow.of(w, f, _open.bind(f.id))
	row.lead = String(r.lead)
	if graded:
		var g := ScoutDesk.row_grade(w, f)
		row.lead = g if g != "" else "–"
		if g != "":
			row.accessibility_name += ", " + I18n.t("Nota %s") % g
	row.side = f.record_text() if f.is_pro() else "%d-%d AM" % [int(f.amateur.w), int(f.amateur.l)]
	row.under = String(r.under)
	row.low = String(r.low)
	if row.low == "":
		row.low = I18n.t("%d anos") % w.age_of(f) if weight != "" else "%s, %d" % [Matchmaker.division_short(f.division), w.age_of(f)]
	row.loud = bool(r.loud)
	row.mine = w.is_user_fighter(f)
	if not f.retired:
		row.star(Watch.marked(w, f), func() -> bool:
			var on := Watch.follow(w, f)
			GameManager.save_now()
			return on)
	if look != null:
		look.follow(row, str(f.id), _ahead.bind(f))
	return row


## Com a tela larga, o cartaz de quem está em foco e o que o olheiro acha dele.
func _ahead(f: Fighter) -> Control:
	var w := world()
	var v := UIKit.vbox(10)
	var p := AthletePoster.of_athlete(w, f).open(_open.bind(f.id), f.display_name())
	p.custom_minimum_size.y = clampf(HubKit.free_height(true) - 130.0, 240.0, 660.0)
	v.add_child(p)
	var short := ScoutDesk.short(w, f)
	if short != null:
		v.add_child(short)
	return v


func _open(id: int) -> void:
	if view == "ufc" and (focus == "legends" or world().fighter(id).retired):
		_open_fighter(id)
		return
	UIManager.push("talentos", {"id": id})


func _open_fighter(id: int) -> void:
	UIManager.push("fighter", {"id": id})


# --- A avaliação de um atleta ------------------------------------------------------------

func _profile(w: GameWorld, f: Fighter) -> void:
	var head := UIKit.vbox(UITokens.S2)
	var p := AthletePoster.of_athlete(w, f).open(_open_fighter.bind(f.id), I18n.t("Ficha completa"))
	var tall := UILayout.viewport.y
	p.custom_minimum_size.y = clampf(tall - 186.0, 300.0, 900.0) if HubKit.wide() else clampf(tall * 0.32, 380.0, 560.0)
	big_title = p
	head.add_child(p)
	head.add_child(HubKit.tapes([
		[I18n.t("Seguindo") if w.is_followed(f) else I18n.t("Seguir"), "InkButton" if w.is_followed(f) else "GhostButton", _follow.bind(f)],
		[I18n.t("Ficha completa"), "GhostButton", _open_fighter.bind(f.id)]]))
	var c := beside(head, 0.72)
	c.add_child(AthleteRoutes.card(w, f, refresh))
	if not f.retired:
		_report(c, w, f)
	c.add_child(MarketKit.card(w, f, true, false))
	c.add_child(PaperSheet.of(PaperTable.make(I18n.t("Ficha"), [""], _facts(w, f)).facts()))
	_fights(c, w, f)
	if not f.retired:
		_contract(c, w, f)


func _facts(w: GameWorld, f: Fighter) -> Array:
	var rows: Array = []
	var team := w.team(f.team_id)
	rows.append([I18n.t("Academia"), team.name if team != null else I18n.t("Sem equipe")])
	rows.append([I18n.t("Estilo"), Styles.describe(f)])
	if f.is_pro():
		var wins := FightKit.record_detail(f).get_slice(" · ", 1)
		if wins != "":
			rows.append([I18n.t("Vitórias"), wins])
		if int(f.amateur.w) + int(f.amateur.l) > 0:
			rows.append([I18n.t("Amador"), "%d-%d" % [int(f.amateur.w), int(f.amateur.l)]])
	if f.retired:
		return rows
	var b := w.bout(f.bout_id)
	if b != null and w.event(b.event_id) != null:
		rows.append([I18n.t("Próxima luta"), GameWorld.fight_date_text(b.week, false)])
	if Promotions.dwcs_eligible(w, f):
		rows.append(["Contender Series", I18n.t("Elegível")])
	elif not (Promotions.on_roster(w, f) or Leagues.signed(f) or Rival.signed(f)):
		rows.append([I18n.t("Circuito"), Promotions.circuit_name(Promotions.circuit_of(f))])
	return rows


## As cinco últimas, a mais nova em cima.
func _fights(c: VBoxContainer, w: GameWorld, f: Fighter) -> void:
	if f.history.is_empty():
		return
	c.add_child(UIKit.section_header(I18n.t("Últimas lutas")))
	var rows := UIKit.vbox(0)
	for i in range(f.history.size() - 1, maxi(-1, f.history.size() - 6), -1):
		var h: Dictionary = f.history[i]
		var rival := w.fighter(int(h.get("opp", -1)))
		var row := PaperRow.of(w, rival, _open.bind(rival.id)) if rival != null and rival != f else PaperRow.plain(String(h.get("opp_name", "")), ArchiveRoutes.from_history.bind(w, f, h))
		row.lead = AthleteKit.result_letter(String(h.res))
		row.under = RealOrgs.history_title(w, h)
		row.side = String(h.get("method", ""))
		row.low = GameWorld.week_short(int(h.week))
		rows.add_child(row)
	c.add_child(PaperSheet.of(rows))


func _follow(f: Fighter) -> void:
	world().toggle_follow(f)
	GameManager.save_now()
	refresh()


func _report(c: VBoxContainer, w: GameWorld, f: Fighter) -> void:
	c.add_child(UIKit.section_header(I18n.t("Avaliação do olheiro")))
	ScoutDesk.report(c, w, f, _open_fighter)
	var job := Scouting.job_of(w, f)
	if not job.is_empty():
		c.add_child(ProgrammeLine.make(I18n.t("Em estudo"), I18n.t("Relatório em %s") % Fmt.plural(int(job.left), "semana", "semanas"), Callable()))
		return
	var reason := Scouting.block_reason(w, f)
	if reason == "":
		var terms := "%s, %s" % [Fmt.money(Scouting.cost_for(w, f)), Fmt.plural(Scouting.weeks_for(w, f), "semana", "semanas")]
		c.add_child(ProgrammeLine.make(I18n.t("Observar mais"), terms, func():
			UIManager.confirm(I18n.t("Observar %s?") % f.short_name(), terms, I18n.t("Confirmar"), _observe.bind(f))))
	elif not w.is_president() and Scouting.quality(w) <= 0:
		c.add_child(ProgrammeLine.make(I18n.t("Contratar olheiro"), I18n.t("Ver candidatos"), _staff))
	elif not w.is_user_fighter(f) and f.known < Scouting.cap(w) - 0.01:
		c.add_child(UIKit.label(reason, "Muted", true))


func _observe(f: Fighter) -> void:
	_finish(Scouting.assign(world(), f), I18n.t("Observação iniciada."))


func _contract(c: VBoxContainer, w: GameWorld, f: Fighter) -> void:
	# A dispensa continua na gestão do atleta contratado, separada da agenda de lutas.
	if not w.is_president() or not w.plays_ufc() or not Promotions.on_roster(w, f):
		return
	var block := Promotions.dismiss_block(w, f)
	if block != "":
		c.add_child(ProgrammeLine.make(I18n.t("Dispensar"), block.trim_suffix("."), Callable()))
		return
	DuelSheet.answers(footer(), [["Dispensar do UFC", "DangerButton", func():
		var text := "O vínculo termina agora. O atleta precisará voltar a lutar fora do UFC antes de uma nova proposta."
		UIManager.confirm(f.display_name(), text, "Dispensar agora", _dismiss.bind(f))]])


func _dismiss(f: Fighter) -> void:
	var w := world()
	if f != w.fighter(f.id):
		return
	var reason := Promotions.dismiss_block(w, f)
	if reason != "":
		UIManager.toast(reason, UIColors.RED)
		refresh()
		return
	var msg := Promotions.dismiss(w, f)
	var ok := not Promotions.on_roster(w, f)
	if ok:
		GameManager.save_now()
	UIManager.toast(msg, UIColors.GREEN if ok else UIColors.RED)
	refresh()


func _finish(err: String, text: String) -> void:
	if err.is_empty():
		GameManager.save_now()
		UIManager.toast(text, UIColors.GREEN)
	else:
		UIManager.toast(err, UIColors.RED)
	refresh()


func _staff() -> void:
	UIManager.push("market", {"tab": "staff"})


# --- Olheiros ----------------------------------------------------------------------------

func _desk(w: GameWorld, c: VBoxContainer) -> void:
	if UILayout.side_by_side():
		var cols := UIKit.hbox(36)
		var left := UIKit.vbox(UITokens.S3)
		var right := UIKit.vbox(UITokens.S3)
		left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cols.add_child(left)
		cols.add_child(right)
		c.add_child(cols)
		ScoutDesk.desk(left, w, _open, _goto, _staff, refresh, right)
	else:
		ScoutDesk.desk(c, w, _open, _goto, _staff, refresh)


## Onde o olheiro está e as noites que ele pode ver, por data.
func _visits(w: GameWorld, c: VBoxContainer) -> void:
	var busy := UIKit.vbox(0)
	for trip: Dictionary in Scouting.trips(w):
		var t := PaperRow.plain(String(trip.name))
		t.side = GameWorld.week_short(int(trip.week))
		t.low = I18n.t("Viagem")
		busy.add_child(t)
	for task: Dictionary in Scouting.jobs(w):
		var f := w.fighter(int(task.id))
		if f != null:
			var r := PaperRow.of(w, f, _open.bind(f.id))
			r.side = Fmt.plural(int(task.left), "semana", "semanas")
			r.under = I18n.t("Em estudo")
			busy.add_child(r)
	c.add_child(UIKit.section_header(I18n.t("Em campo, %d de %d") % [Scouting.slots_used(w), Scouting.max_jobs(w)]))
	if Scouting.quality(w) <= 0:
		c.add_child(HubKit.tapes([[I18n.t("Contratar olheiro"), "InkButton", _staff]]))
	if busy.get_child_count() > 0:
		c.add_child(PaperSheet.of(busy))
	else:
		busy.free()
	var events := w.events.values().filter(func(ev: FightEvent) -> bool: return Scouting.visitable(w, ev))
	if events.is_empty():
		c.add_child(HubKit.idle(I18n.t("Nenhuma noite para visitar"), "academia"))
		return
	events.sort_custom(func(a: FightEvent, b: FightEvent) -> bool:
		if a.week == b.week:
			return a.tier > b.tier if a.tier != b.tier else a.id < b.id
		return a.week < b.week)
	var weeks: Array = []
	for ev: FightEvent in events:
		if weeks.is_empty() or (weeks.back()[0] as FightEvent).week != ev.week:
			weeks.append([])
		weeks.back().append(ev)
	var page := Progressive.new()
	c.add_child(page)
	page.start(scroll(), UIKit.vbox(UITokens.S3), weeks.size(), func(into: Container, i: int): into.add_child(_nights(w, weeks[i])), int(get_meta(&"scroll_y", 0)))


func _nights(w: GameWorld, nights: Array) -> Control:
	var v := UIKit.vbox(UITokens.S1)
	v.add_child(UIKit.section_header(GameWorld.fight_date_text((nights[0] as FightEvent).week, false)))
	var rows := UIKit.vbox(0)
	for ev: FightEvent in nights:
		var title := RealOrgs.title_of(w, ev, false).trim_suffix(" · " + ev.city)
		var row := PaperRow.plain(title, _event.bind(ev))
		row.under = ev.city if ev.city not in title else ""
		row.side = Fmt.money(Scouting.travel_cost(w, ev))
		row.low = Fmt.plural(Card.bouts(w, ev).size(), "luta", "lutas")
		rows.add_child(row)
	v.add_child(PaperSheet.of(rows))
	return v


## A noite que o olheiro pode ir ver: as lutas e o preço da viagem.
func _event(ev: FightEvent) -> void:
	var w := world()
	var v := UIKit.vbox(UITokens.S2)
	v.custom_minimum_size.x = 560
	v.add_child(PaperStrip.make(RealOrgs.title_of(w, ev, false).trim_suffix(" · " + ev.city), [ev.city, GameWorld.fight_date_text(ev.week, false, ev.weekday())], ["", "", ""], OrgLook.of_event(w, ev)))
	var bill := CardBill.of_event(w, ev, null, func(b: Bout):
		UIManager.close_modal()
		UIManager.push("event", {"id": ev.id, "bout": b.id}))
	if bill != null:
		v.add_child(bill)
	var block := Scouting.visit_block(w, ev)
	if block == "":
		v.add_child(UIKit.button(I18n.t("Mandar olheiro, %s") % Fmt.money(Scouting.travel_cost(w, ev)), "PrimaryButton", func():
			UIManager.close_modal()
			_finish(Scouting.visit(world(), ev), I18n.t("Viagem confirmada."))))
	else:
		v.add_child(DuelSheet.warn(block))
	v.add_child(UIKit.button(I18n.t("Ver evento"), "GhostButton", func():
		UIManager.close_modal()
		UIManager.push("event", {"id": ev.id})))
	UIManager.show_modal(v, true)
