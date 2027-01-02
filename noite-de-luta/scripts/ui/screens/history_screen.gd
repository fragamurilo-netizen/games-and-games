extends BaseScreen
## História da liga: todos os campeões de cada categoria desde a criação do cinturão, as eras desde
## os torneios sem regras de 1993, as lendas e as lutas que todo fã conhece. O que veio antes do
## jogo é feito à mão (History); o que o jogo escreveu entra junto, na mesma linha do tempo.

const ArchiveRoutes := preload("res://scripts/ui/components/archive_routes.gd")
const LegendReturn := preload("res://scripts/systems/legend_return.gd")
const Entries := preload("res://scripts/ui/components/progressive_roster.gd")
const Newspaper := preload("res://scripts/ui/poster/newspaper.gd")

var _tab := "campeoes"
var _div := ""


func setup(p: Dictionary) -> void:
	super.setup(p)
	max_content_width = 1480
	screen_title = "História"
	_tab = String(p.get("tab", "campeoes"))
	_div = String(p.get("div", ""))


func refresh() -> void:
	var w := world()
	if w == null:
		return
	var c := reset()
	sections([["campeoes", "Campeões"], ["eras", "Eras"], ["lendas", "Lendas"], ["lutas", "Lutas"]], _tab, func(k: String):
		_tab = k
		refresh())
	match _tab:
		"eras":
			_eras(w, c)
		"lendas":
			_legends(w, c)
		"lutas":
			_fights(w, c)
		_:
			_champions(w, c)
	if RealWorld.is_real(w):
		c.add_child(HubKit.index([
			ProgrammeLine.make(I18n.t("Histórico de lutas"), I18n.t("qualquer atleta, de qualquer época"), UIManager.push.bind("real_catalog", {"section": "history"})),
			ProgrammeLine.make(I18n.t("Academias"), "", UIManager.push.bind("academias"))]))


func _list(into: Container, rows: Array, build: Callable) -> void:
	var list := Entries.new()
	into.add_child(PaperSheet.of(list))
	list.start(scroll(), UIKit.vbox(0), rows.size(), func(box: Container, i: int): box.add_child(build.call(rows[i])), int(get_meta(&"scroll_y", 0)))


## A linha de alguém: com o rosto, se há um; sem ele, só letra.
func _person(w: GameWorld, fid: int, words: String, context: String, go := Callable()) -> PaperRow:
	var f := w.fighter(fid)
	var act := go if go.is_valid() else _open.bind(w, fid, words, context)
	var row := PaperRow.of(w, f, act) if f != null and Portraits.has_face(w, f) else PaperRow.plain(words, act)
	row.title = words
	return row


func _open(w: GameWorld, fid: int, name_: String, context: String) -> void:
	if UIManager.has_modal():
		UIManager.close_modal()
	if w.fighter(fid) != null:
		UIManager.push("fighter", {"id": fid})
	else:
		ArchiveRoutes.named(name_, context)


static func _month(wk: int) -> String:
	var d := GameWorld.date_of(wk)
	return Fmt.month_year(int(d["month"]), int(d["year"]))


# --- Campeões --------------------------------------------------------------------------------

func _champions(w: GameWorld, c: VBoxContainer) -> void:
	var divs: Array = DataDB.divisions().map(func(d: Dictionary) -> String: return String(d["id"]))
	if _div == "" or not divs.has(_div):
		_div = String(divs[0])
	var rs := History.reigns(w, _div)
	rs.reverse()
	var tools := OptionList.new()
	tools.add(OptionRow.pick(I18n.t("Categoria"), divs.map(func(d: String) -> Array: return [d, Matchmaker.division_short(d)]), _div, func(k: String):
		_div = k
		refresh()))
	if rs.is_empty():
		c.add_child(tools)
		c.add_child(HubKit.idle(I18n.t("Nenhum campeão ainda"), "noite"))
		return
	c.add_child(tools)
	var page := beside(_reign_head(w, rs[0], rs), 0.8)
	_list(page, rs, func(r: Dictionary) -> Control:
		var row := _person(w, int(r.id), String(r.name), "", _reign_sheet.bind(w, r))
		row.lead = "" if bool(r.interim) else str(int(r.n))
		row.under = _when(r) if not bool(r.interim) else I18n.t("interino, %s") % _when(r)
		row.loud = int(r.end) == History.END_NOW
		row.side = Fmt.plural(int(r.def), "defesa", "defesas") if int(r.def) > 0 else ""
		row.low = History.reign_duration(w, r)
		if look != null:
			look.follow(row, "%d-%d" % [int(r.id), int(r.start)], _reign_head.bind(w, r, rs))
		return row)


static func _when(r: Dictionary) -> String:
	var when := _month(int(r.start))
	if int(r.end) == History.END_NOW:
		return I18n.t("%s até hoje") % when
	return when if int(r.end) == History.END_OPEN or _month(int(r.end)) == when else I18n.t("%s a %s") % [when, _month(int(r.end))]


## O dono do reinado no cartaz e, embaixo, como ganhou e como acabou; no fim, as marcas da categoria.
func _reign_head(w: GameWorld, r: Dictionary, all: Array) -> Control:
	var v := UIKit.vbox(UITokens.S2)
	var f := w.fighter(int(r.id))
	if f != null and Portraits.has_face(w, f):
		var p := AthletePoster.of_prize(w, f, I18n.t("Campeão interino") if bool(r.interim) else I18n.t("%dº campeão") % int(r.n), _when(r)).open(_open.bind(w, f.id, f.display_name(), ""))
		p.custom_minimum_size.y = clampf(HubKit.free_height(true) - 300.0, 250.0, 600.0) if UILayout.side_by_side() else 400.0
		v.add_child(p)
	else:
		v.add_child(PaperStrip.make(String(r.name), [Matchmaker.division_short(_div), _when(r)], ["", "", ""], OrgLook.top(w)))
	v.add_child(DuelSheet.facts(_reign_facts(w, r)))
	if all.is_empty():
		return v
	var most: Dictionary = {}
	var longest: Dictionary = {}
	var weeks := 0
	for x: Dictionary in all:
		if int(x["n"]) <= 0:
			continue
		if most.is_empty() or int(x["def"]) > int(most["def"]):
			most = x
		var span := (w.week if int(x["end"]) == History.END_NOW else int(x["end"])) - int(x["start"])
		if int(x["end"]) != History.END_OPEN and span > weeks:
			weeks = span
			longest = x
	var lines: Array = []
	if not most.is_empty() and int(most["def"]) > 0:
		lines.append(ProgrammeLine.make(I18n.t("Mais defesas"), "%s, %d" % [most["name"], int(most["def"])], _open.bind(w, int(most.id), String(most.name), "")))
	if not longest.is_empty():
		lines.append(ProgrammeLine.make(I18n.t("Reinado mais longo"), "%s, %s" % [longest["name"], _span(weeks)], _open.bind(w, int(longest.id), String(longest.name), "")))
	v.add_child(HubKit.index(lines))
	return v


func _reign_facts(w: GameWorld, r: Dictionary) -> Array:
	var facts: Array = []
	if String(r.how) != "":
		facts.append([I18n.t("Como ganhou"), SeasonKit.cap(String(r.how))])
	if String(r.event) != "":
		facts.append([I18n.t("Onde"), String(r.event)])
	facts.append([I18n.t("Com o cinturão"), History.reign_duration(w, r)])
	if int(r.def) > 0:
		facts.append([I18n.t("Defesas"), str(int(r.def))])
	if String(r.fim) != "":
		facts.append([I18n.t("Como acabou"), SeasonKit.cap(String(r.fim))])
	elif int(r.end) == History.END_OPEN and not bool(r.interim):
		facts.append([I18n.t("Como acabou"), I18n.t("Deixou o cinturão vago")])
	return facts


func _reign_sheet(w: GameWorld, r: Dictionary) -> void:
	if look != null:
		_open(w, int(r.id), String(r.name), _month(int(r.start)))
		return
	UIManager.open_sheet(func() -> Control:
		var v := _reign_head(w, r, [])
		v.add_child(UIKit.button("Ver a ficha", "InkButton", _open.bind(w, int(r.id), String(r.name), _month(int(r.start)))))
		return v)


## "3 anos e 2 meses" / "8 meses".
static func _span(weeks: int) -> String:
	var months := int(round(weeks / 4.345))
	var y := months / 12
	var m := months % 12
	if weeks < 5:
		return Fmt.plural(weeks * 7, "dia", "dias")
	if y <= 0:
		return Fmt.plural(maxi(1, m), "mês", "meses")
	if m == 0:
		return Fmt.plural(y, "ano", "anos")
	return "%s e %s" % [Fmt.plural(y, "ano", "anos"), Fmt.plural(m, "mês", "meses")]


# --- Eras ------------------------------------------------------------------------------------

func _eras(w: GameWorld, c: VBoxContainer) -> void:
	var eras := History.eras(w)
	eras.reverse()
	for e: Dictionary in eras:
		c.add_child(_era(w, e))
	c.add_child(_founding(w))
	columnize(c, 1, 2)


## Uma folha: os anos e o nome em letra de cartaz, o texto e quem mandou na época.
func _sheet(years: String, name_: String, text: String) -> VBoxContainer:
	var v := UIKit.vbox(6)
	v.add_child(PosterLabel.make(years, 30, UIColors.L_RED, 96.0))
	v.add_child(PosterLabel.make(name_.to_upper(), 62, FightPoster.INK, 108.0))
	v.add_child(Newspaper.copy(text, 23))
	return v


func _era(w: GameWorld, e: Dictionary) -> Control:
	var y0 := int(e.get("de", 1993))
	var y1 := int(e.get("ate", y0))
	var v := _sheet(str(y0) if y0 == y1 else I18n.t("%d a %d") % [y0, y1], String(e.get("nome", "")), String(e.get("texto", "")))
	if y0 <= 1996:
		var seen := {}
		for t: Dictionary in History.tournaments(w):
			if not seen.has(t.name):
				seen[t.name] = true
				var row := _person(w, int(t.id), String(t.name), String(t.event))
				row.under = I18n.t("Campeão do torneio")
				row.side = String(t.event)
				v.add_child(row)
	for r: Dictionary in History.era_champions(w, y0, y1).slice(0, 4):
		var row := _person(w, int(r.id), String(r.name), _month(int(r.start)))
		row.under = Matchmaker.division_short(String(r.div))
		row.side = Fmt.plural(int(r.def), "defesa", "defesas") if int(r.def) > 0 else ""
		v.add_child(row)
	return PaperSheet.of(v)


func _founding(w: GameWorld) -> Control:
	var o := History.org(w)
	var at: Array = String(o.get("fundacao", "1993-11")).split("-")
	var v := _sheet(Fmt.month_year(int(at[1]), int(at[0])), I18n.t("A fundação"), String(o.get("texto", "")))
	var rows: Array = [[I18n.t("Fundador"), String(o.get("fundador", ""))], [I18n.t("Donos"), SeasonKit.cap(String(o.get("donos", "")))]]
	if w.is_president():
		rows.append([I18n.t("Presidente"), I18n.t("Você, desde %d") % GameWorld.START.year])
		rows.append([I18n.t("Antes de você"), "%s (%d a %d)" % [String(o.get("presidente", "")), int(o.get("pres_de", 2001)), GameWorld.START.year - 1]])
	else:
		rows.append([I18n.t("Presidente"), I18n.t("%s, desde %d") % [String(o.get("presidente", "")), int(o.get("pres_de", 2001))]])
	v.add_child(PaperTable.make("", [""], rows).facts())
	return PaperSheet.of(v)


# --- Lendas ----------------------------------------------------------------------------------

func _legends(w: GameWorld, c: VBoxContainer) -> void:
	var all := History.legend_fighters(w)
	var active: Array = all.filter(func(f: Fighter) -> bool: return not f.retired)
	active.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.level() > b.level())
	var halls := {}
	for h: Dictionary in w.hall:
		halls[int(h["id"])] = int(h["year"])
	var row := func(f: Fighter) -> Control:
		var r := _person(w, f.id, f.short_name(), "")
		r.accessibility_name = f.display_name()
		var parts := PackedStringArray([Matchmaker.division_short(f.division)])
		if f.titles_won > 0:
			parts.append(Fmt.plural(f.titles_won, "cinturão", "cinturões"))
		if f.retired and w.plays_ufc() and LegendReturn.block(w, f) == "":
			parts.append(I18n.t("pode negociar retorno"))
			r.loud = true
		r.under = ", ".join(parts)
		r.side = f.record_text() if f.is_pro() else I18n.t("amador %d-%d") % [int(f.amateur.get("w", 0)), int(f.amateur.get("l", 0))]
		r.low = I18n.t("Hall da Fama %d") % halls[f.id] if halls.has(f.id) else ("" if f.retired else w.rank_text(f))
		return r
	var page := c
	if not active.is_empty():
		var first: Fighter = active[0]
		page = beside(_legend(w, first), 0.8)
		page.add_child(PaperSheet.list(I18n.t("Ainda na ativa"), (active if look != null else active.slice(1)).map(func(f: Fighter) -> Control:
			var r: PaperRow = row.call(f)
			if look != null:
				look.follow(r, str(f.id), _legend.bind(w, f))
			return r)))
	var retired: Array = all.filter(func(f: Fighter) -> bool: return f.retired)
	if not retired.is_empty():
		page.add_child(UIKit.section_header("Aposentados"))
		_list(page, retired, row)


func _legend(w: GameWorld, f: Fighter) -> Control:
	var p := AthletePoster.of_athlete(w, f).open(UIManager.push.bind("fighter", {"id": f.id}))
	p.custom_minimum_size.y = clampf(HubKit.free_height(true), 300.0, 760.0) if UILayout.side_by_side() else 430.0
	return p


# --- Lutas -----------------------------------------------------------------------------------

## Uma luta é {a, b, na, nb, title, how, note, event, week}: as desta carreira, as de antes dela e as finais dos torneios.
func _fights(w: GameWorld, c: VBoxContainer) -> void:
	var mine: Array = History.classics(w).map(func(r: Dictionary) -> Dictionary:
		var a := w.fighter(int(r.a))
		var b := w.fighter(int(r.b))
		return {"a": int(r.a), "b": int(r.b), "na": a.short_name() if a != null else "?", "nb": b.short_name() if b != null else "?",
			"how": String(r.text).get_slice(" · ", 1) if String(r.text).contains(" · ") else String(r.text), "note": String(r.note), "event": String(r.event), "week": int(r.week)})
	var old: Array = History.memorable(w).map(_past.bind(w))
	old.reverse()
	var tours: Array = History.tournaments(w).map(func(t: Dictionary) -> Dictionary:
		return {"a": int(t.id), "b": int(t.finalist_id), "na": String(t.name), "nb": String(t.finalist), "how": String(t.text), "note": String(t.note), "event": String(t.event), "week": int(t.week)})
	var page := c
	if not mine.is_empty():
		page = beside(_bout_head(w, mine[0]), 0.8)
	elif UILayout.side_by_side() and not old.is_empty():
		page = beside(_bout_head(w, old[0]), 0.8)
	for g: Array in [["Nesta carreira", mine], ["Todo fã conhece", old], ["Torneios de uma noite", tours]]:
		if (g[1] as Array).is_empty():
			continue
		page.add_child(UIKit.section_header(String(g[0])))
		_list(page, g[1], func(m: Dictionary) -> Control:
			var row := PaperRow.plain("%s vs %s" % [m.na, m.nb], _bout_sheet.bind(w, m))
			row.under = SeasonKit.cap(String(m.how))
			row.side = str(GameWorld.date_of(int(m.week)).year)
			row.low = String(m.event)
			if look != null:
				look.follow(row, "%d-%d-%d" % [int(m.a), int(m.b), int(m.week)], _bout_head.bind(w, m))
			return row)


func _past(e: Array, w: GameWorld) -> Dictionary:
	var a := w.fighter(int(e[1]))
	var b := w.fighter(int(e[2]))
	var h := {}
	History.entry_extra(e, h, true, w)
	var how := ""
	if h.has("detail"):
		how = String(h["detail"])
		if not Bout.full_time(h):
			how += ", %dº round" % int(h.get("round", 1))
	if String(e[3]) in ["e", "nc"]:
		how = I18n.t("Empate")
	return {"a": int(e[1]), "b": int(e[2]), "na": a.short_name() if a != null else (String(e[5]) if e.size() > 5 else "?"),
		"nb": b.short_name() if b != null else (String(e[6]) if e.size() > 6 else "?"), "how": how, "note": History.note_of(e, w),
		"event": LeaguePast.event_name(w, int(e[0]), int(e[4]) == 1), "week": int(e[0])}


func _bout_head(w: GameWorld, m: Dictionary) -> Control:
	var v := UIKit.vbox(UITokens.S2)
	var a := w.fighter(int(m.a))
	var b := w.fighter(int(m.b))
	if a != null and b != null and Portraits.has_face(w, a) and Portraits.has_face(w, b):
		var p := FightPoster.of_pair(w, a, b, String(m.event), _month(int(m.week)), OrgLook.top(w))
		p.custom_minimum_size.y = clampf(HubKit.free_height(true) - 120.0, 280.0, 640.0) if UILayout.side_by_side() else 420.0
		v.add_child(p.meet())
	else:
		v.add_child(PaperStrip.make("%s vs %s" % [m.na, m.nb], [String(m.event), _month(int(m.week))], ["", "", ""], OrgLook.top(w)))
	v.add_child(UIKit.label(SeasonKit.cap(String(m.how)), "H3", true))
	if String(m.note) != "":
		v.add_child(UIKit.label(String(m.note), "", true))
	return v


func _bout_sheet(w: GameWorld, m: Dictionary) -> void:
	UIManager.open_sheet(func() -> Control:
		var v := _bout_head(w, m)
		v.add_child(HubKit.index([
			ProgrammeLine.make(String(m.na), I18n.t("Ver a ficha"), _open.bind(w, int(m.a), String(m.na), String(m.event))),
			ProgrammeLine.make(String(m.nb), I18n.t("Ver a ficha"), _open.bind(w, int(m.b), String(m.nb), String(m.event)))]))
		return v)
