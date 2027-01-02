extends RefCounted
## Os cinturões de uma liga: a parede com o campeão de cada categoria e, numa delas, a vitrine, a próxima defesa, a fila
## e a linhagem. Na PFL o assunto é a chave da temporada, impressa inteira.

const LeagueFile := preload("res://scripts/ui/components/league_file.gd")
const Bracket := preload("res://scripts/ui/components/bracket_view.gd")
const Tournament := preload("res://scripts/systems/tournament_path.gd")
const Circuit := preload("res://scripts/systems/circuit.gd")
const STAGES := ["qf", "sf", "f"]
const GAP := 12
const REIGNS := 6


static func build(s: BaseScreen, lg: LeagueFile, state: Dictionary, again: Callable) -> void:
	var divs := lg.divisions()
	if lg.org == "vfl":
		_season(s, lg, state, divs, again)
	elif String(state.div) in divs and not lg.top:
		_division(s, lg, state, divs, again)
	else:
		state.div = ""
		_wall(s, lg, state, divs, again)


## A troca de categoria sem voltar à parede.
static func _picker(lg: LeagueFile, divs: Array, state: Dictionary, again: Callable, all := true) -> Control:
	var items: Array = [["", I18n.t("Todas")]] if all else []
	for div: String in divs:
		items.append([div, Matchmaker.division_short(div)])
	var v := OptionList.new()
	v.add(OptionRow.pick(I18n.t("Categoria"), items, String(state.div), func(div: String):
		state.div = div
		state.stage = ""
		state.all = false
		again.call()))
	return v


# --- A parede ----------------------------------------------------------------------------

static func _wall(s: BaseScreen, lg: LeagueFile, state: Dictionary, divs: Array, again: Callable) -> void:
	var w := lg.w
	var wide := UILayout.side_by_side() and not divs.is_empty()
	var case := Case.new().of(s, lg) if wide else null
	var page := s.beside(case.turn(String(divs[0])) if wide else null, 0.9)
	if divs.is_empty():
		page.add_child(HubKit.idle(I18n.t("Sem cinturões"), "noite"))
		return
	var room := s.content_width()
	var cols := clampi(roundi(room / (236.0 if wide else 280.0)), 2, 5)
	var each := floorf((room - GAP * (cols - 1)) / cols)
	var grid := GridContainer.new()
	grid.columns = cols
	grid.add_theme_constant_override(&"h_separation", GAP)
	grid.add_theme_constant_override(&"v_separation", GAP)
	page.add_child(grid)
	UIKit.fill_rows(grid, divs.size(), func(i: int) -> Control:
		var div := String(divs[i])
		var go := UIManager.push.bind("titles", {"division": div}) if lg.top else func():
			state.div = div
			again.call()
		var p := _poster(lg, div)
		p.custom_minimum_size = Vector2(each, roundf(each * 1.24))
		p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var champ := lg.champion(div)
		p.open(go, "%s: %s" % [Matchmaker.division_title(div), champ.display_name() if champ != null else I18n.t("cinturão vago")])
		if s.look != null:
			s.look.follow(p.find_child("Tap", true, false), div, case.turn.bind(div))
		return p, cols * 2, cols)
	if lg.top:
		page.add_child(HubKit.index([ProgrammeLine.make(I18n.t("Linhagem de cada cinturão"), "", UIManager.push.bind("titles"))]))


static func _poster(lg: LeagueFile, div: String) -> AthletePoster:
	var w := lg.w
	var champ := lg.champion(div)
	var b := lg.booked(div)
	var soon := I18n.t("Em jogo %s") % I18n.t(w.weeks_from_now(b.week)) if b != null else ""
	if champ == null:
		return AthletePoster.of_vacant(w, lg.look, Matchmaker.division_short(div), soon)
	var r := lg.reign(div)
	return AthletePoster.of_prize(w, champ, Matchmaker.division_short(div), soon if soon != "" or r.is_empty() else LeagueFile.defenses(int(r.n)), true, lg.look)


# --- A vitrine ---------------------------------------------------------------------------

## O cinturão da casa e a tira de papel com o dono. Trocar de categoria troca o que está nela.
class Case extends VBoxContainer:
	var _lg: LeagueFile
	var _belt: BeltStage
	var _tall := 200.0

	func of(s: BaseScreen, lg: LeagueFile) -> Case:
		_lg = lg
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		add_theme_constant_override(&"separation", 0)
		_tall = clampf(UILayout.viewport.y * 0.40, 170.0, 500.0) if UILayout.side_by_side() else s.content_width() * 0.46
		return self

	func turn(div: String) -> Case:
		var champ := _lg.champion(div)
		var r := _lg.reign(div)
		var want := {"vacant": champ == null, "info": {"division": Matchmaker.division_name(div)}}
		if champ != null:
			want.info.merge({"name": champ.last if champ.last != "" else champ.first, "nation": champ.nation, "wins": int(r.get("n", 0))})
		if _belt == null:
			_belt = BeltStage.make(_lg.look, _tall, want)
			add_child(_belt)
		else:
			_belt.change(_lg.look, want)
			for n: Node in get_children().slice(1):
				remove_child(n)
				n.queue_free()
		add_child(_plate(div, champ, r))
		return self

	func _plate(div: String, champ: Fighter, r: Dictionary) -> Control:
		var head := [Matchmaker.division_title(div), _lg.short()]
		if champ == null:
			var line := _lg.queue(div)
			return PaperStrip.make(I18n.t("Cinturão vago"), head, [I18n.t("Primeiro da fila: %s") % (line[0] as Fighter).short_name() if not line.is_empty() else "", "", ""], _lg.look)
		var last := champ.first if champ.family_first else champ.last
		var since := int(r.get("since", -1))
		return PaperStrip.make(last if last.strip_edges() != "" else champ.first, head,
			[LeagueFile.defenses(int(r.n)) if r.has("n") else champ.record_text(), "", I18n.t("Desde %s") % LeagueFile.month(since) if since != -1 else ""], _lg.look).open(UIManager.push.bind("fighter", {"id": champ.id}))


# --- Uma categoria -----------------------------------------------------------------------

static func _division(s: BaseScreen, lg: LeagueFile, state: Dictionary, divs: Array, again: Callable) -> void:
	var w := lg.w
	var div := String(state.div)
	var page := s.beside(Case.new().of(s, lg).turn(div), 1.05)
	page.add_child(_picker(lg, divs, state, again))
	var b := lg.booked(div)
	var ticket := FightTicket.of_bout(w, b, I18n.t("Vale o cinturão vago") if lg.champion(div) == null else I18n.t("Próxima defesa do cinturão")) if b != null else null
	if ticket != null:
		page.add_child(ticket.open(UIManager.push.bind("event", {"id": b.event_id})))
	_queue(lg, div, page)
	_lineage(lg, state, div, page, again)


## Quem está na vez, com o interino na frente.
static func _queue(lg: LeagueFile, div: String, page: VBoxContainer) -> void:
	var w := lg.w
	var v := UIKit.vbox(0)
	var it := lg.interim(div)
	if it != null:
		var r := _person(lg, it)
		r.side = I18n.t("Interina") if it.is_female() else I18n.t("Interino")
		r.low = LeagueFile.defenses(int(lg.reign(div, true).get("n", 0)))
		v.add_child(r)
	var at := 0
	for f: Fighter in lg.queue(div):
		if f == it:
			continue
		at += 1
		var r := _person(lg, f)
		r.lead = str(at)
		v.add_child(r)
	if v.get_child_count() == 0:
		v.free()
		return
	page.add_child(UIKit.section_header("Fila do cinturão"))
	page.add_child(PaperSheet.of(v))


static func _person(lg: LeagueFile, f: Fighter) -> PaperRow:
	var w := lg.w
	var r := PaperRow.of(w, f, UIManager.push.bind("fighter", {"id": f.id}))
	r.mine = w.is_user_fighter(f)
	r.side = f.record_text()
	r.low = Fmt.plural(w.age_of(f), "ano", "anos")
	var b := w.bout(f.bout_id)
	r.under = DataDB.nation_name(f.nation)
	if b != null and b.status == "marcada":
		r.under = I18n.t("Luta com %s, %s") % [w.fighter(b.other(f.id)).short_name(), GameWorld.fight_date_text(b.week, false)]
		r.loud = b.belt != "" or b.title or b.lg in ["zen:t", "vfl:f"]
	return r


static func _lineage(lg: LeagueFile, state: Dictionary, div: String, page: VBoxContainer, again: Callable) -> void:
	var rows := lg.lineage(div)
	if rows.is_empty():
		return
	page.add_child(UIKit.section_header("Linhagem"))
	var v := UIKit.vbox(0)
	var n := rows.size() if state.get("all", false) else mini(rows.size(), REIGNS)
	for r: Dictionary in rows.slice(0, n):
		var who := lg.w.fighter(int(r.get("id", -1)))
		var go := UIManager.push.bind("fighter", {"id": who.id}) if who != null else Callable()
		var line := PaperRow.of(lg.w, who, go) if who != null else PaperRow.plain(String(r.n))
		line.under = LeagueFile.month(int(r.s)) + (" a %s, %s" % [LeagueFile.month(int(r.f)), String(r.how)] if r.has("f") else I18n.t(" até hoje"))
		line.side = I18n.t("Interino") if int(r.get("i", 0)) == 1 else ""
		line.low = Fmt.plural(int(r.get("d", 0)), "defesa", "defesas") if int(r.get("d", 0)) > 0 else ""
		v.add_child(line)
	page.add_child(PaperSheet.of(v))
	if rows.size() > n:
		page.add_child(UIKit.button(I18n.t("Ver os %d reinados") % rows.size(), "GhostButton", func():
			state["all"] = true
			again.call()))


# --- A temporada da PFL -------------------------------------------------------------------

static func _season(s: BaseScreen, lg: LeagueFile, state: Dictionary, divs: Array, again: Callable) -> void:
	var w := lg.w
	if String(state.div) not in divs:
		state.div = divs[0]
		if lg.lead != null and not Leagues.stage_divs(lg.lead, w).is_empty():
			state.div = Leagues.stage_divs(lg.lead, w)[0]
	var div := String(state.div)
	var season: Dictionary = (w.leagues.get("vfl", {}) as Dictionary).get("season", {})
	var year := int(season.get("y", w.year()))
	var br: Dictionary = (season.get("b", {}) as Dictionary).get(div, {})
	var head := UIKit.vbox(0)
	if UILayout.side_by_side():
		head.add_child(Case.new().of(s, lg).turn(div))
	head.add_child(PaperStrip.make(Fmt.money(Leagues.prize(w)), [Matchmaker.division_title(div), "World Tournament" if Leagues.world_tournament(w) else I18n.t("Temporada")],
		[I18n.t("Prêmio pelo título"), "", str(year)], lg.look))
	var page := s.beside(head, 0.8)
	page.add_child(_picker(lg, divs, state, again, false))
	var asked := int(state.get("edition", year))
	if asked != year:
		page.add_child(DuelSheet.warn(I18n.t("A chave de %d já foi guardada. Esta é a de %d.") % [asked, year], UIColors.MUTED))
	if br.is_empty():
		_hopefuls(lg, div, page)
		return
	var run := Draw.new(w, br)
	var pick := {}
	var at := STAGES.find(String(state.get("stage", "")))
	if at >= 0 and at < (run.state.stages as Array).size():
		for m: Dictionary in run.state.stages[at]:
			if pick.is_empty() and not m.is_empty():
				pick = m
	var chart := Bracket.new(run, s.content_width() - 36.0, pick, lg.second(), w, 420.0)
	chart.chosen.connect(_open_match.bind(w))
	page.add_child(PaperSheet.of(chart))
	page.add_child(_dates(w, run, div, year))
	var champ := w.fighter(int(br.get("ch", -1)))
	if champ != null:
		page.add_child(DuelSheet.facts([[I18n.t("Campeã da temporada") if champ.is_female() else I18n.t("Campeão da temporada"), champ.display_name(), ChampBelt.GOLD]]))


## Antes do sorteio: quem pode entrar na chave, sem consumir o sorteio da carreira.
static func _hopefuls(lg: LeagueFile, div: String, page: VBoxContainer) -> void:
	var list := Leagues.roster(lg.w, "vfl", div).filter(func(f: Fighter) -> bool: return lg.w.age_of(f) <= 38)
	if list.is_empty():
		page.add_child(HubKit.idle(I18n.t("Elenco em formação"), "torneio"))
		return
	page.add_child(UIKit.section_header("Candidatos à temporada"))
	var v := UIKit.vbox(0)
	for f: Fighter in list:
		v.add_child(_person(lg, f))
	page.add_child(PaperSheet.of(v))


## Quando é cada fase: a noite já marcada ou a data prevista.
static func _dates(w: GameWorld, run: Draw, div: String, year: int) -> Control:
	var out: Array = []
	for i in STAGES.size():
		var key := String(STAGES[i])
		var when := ""
		for m: Dictionary in (run.state.stages[i] if i < (run.state.stages as Array).size() else []):
			var b := w.bout(int(m.get("bt", -1)))
			var ev := w.event(b.event_id) if b != null and b.status != "cancelada" else null
			if ev != null and when == "":
				when = "%s, %s" % [GameWorld.fight_date_text(ev.week, false, ev.weekday()), ev.city]
		if when == "":
			when = Circuit.stage_date(w, year, div, key)
		out.append([I18n.t(String(Leagues.STAGE_NAMES[key])), when if when != "" else I18n.t("A definir")])
	return DuelSheet.facts(out)


static func _open_match(m: Dictionary, w: GameWorld) -> void:
	var b := w.bout(int(m.get("bt", -1)))
	var ev := w.event(b.event_id) if b != null and b.status != "cancelada" else null
	if ev != null:
		UIManager.push("event", Tournament.card_route(ev, b))
		return
	UIManager.open_sheet(func() -> Control:
		var v := UIKit.vbox(0)
		for id: int in [int(m.a), int(m.b)]:
			var f := w.fighter(id)
			if f == null:
				continue
			var r := PaperRow.of(w, f, func():
				UIManager.close_modal()
				UIManager.push("fighter", {"id": f.id}))
			r.side = f.record_text()
			r.low = Fmt.plural(w.age_of(f), "ano", "anos")
			r.under = DataDB.nation_name(f.nation)
			v.add_child(r)
		return v)


## A chave guardada na carreira respondendo às perguntas de BracketView.
class Draw extends RefCounted:
	var state := {}
	var _w: GameWorld
	var _champ := -1

	func _init(w: GameWorld, br: Dictionary) -> void:
		_w = w
		_champ = int(br.get("ch", -1))
		var stages: Array = []
		for i in STAGES.size():
			var list: Array = br.get(STAGES[i], [])
			if i == 0 and list.is_empty():
				list = Leagues._pairs(br.get("q", []))
			if list.is_empty():
				break
			var column: Array = []
			for k in 4 >> i:
				var m: Dictionary = list[k].duplicate() if k < list.size() else {}
				if int(m.get("w", -1)) < 0:
					m.erase("w")
				column.append(m)
			stages.append(column)
		var me := -2
		for id: Variant in br.get("q", []):
			if w.is_user_fighter(w.fighter(int(id))):
				me = int(id)
		var seats: Array = []
		seats.resize(8)
		state = {"cards": seats, "stages": stages, "me": me}

	func stage_total() -> int:
		return STAGES.size()

	func stage() -> int:
		return (state.stages as Array).size() - 1

	func finished() -> bool:
		return _champ >= 0

	func stage_name(i: int) -> String:
		return I18n.t(["Quartas", "Semifinal", "Final"][i])

	func fighter(id: int) -> Fighter:
		return _w.fighter(id)
