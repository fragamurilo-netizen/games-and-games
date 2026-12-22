extends BaseScreen
const ArchiveRoutes := preload("res://scripts/ui/components/archive_routes.gd")
static var _studio_runtime: GDScript
## História da liga: todos os campeões de cada categoria desde a criação do cinturão, as eras desde
## os torneios sem regras de 1993, as lendas e as lutas que todo fã conhece. O que veio antes do
## jogo é feito à mão (History); o que o jogo escreveu entra junto, na mesma linha do tempo.

var _tab := "campeoes"
var _div := ""


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "História"
	_tab = String(p.get("tab", "campeoes"))
	_div = String(p.get("div", ""))


func refresh() -> void:
	var w := world()
	if w == null:
		return
	screen_subtitle = w.league_name()
	UIManager.refresh_chrome()
	var c := reset()
	if RealWorld.is_real(w):
		c.add_child(UIKit.menu_row("user", I18n.t("Histórico de lutas"), I18n.t("Buscar atletas, aposentados e adversários"), UIManager.push.bind("real_catalog", {"section":"history"})))
		c.add_child(UIKit.menu_row("team", I18n.t("Academias"), I18n.t("Equipes e atletas"), UIManager.push.bind("academias")))
	c.add_child(UIKit.segment([["campeoes", "Campeões"], ["eras", "Eras"], ["lendas", "Lendas"], ["lutas", "Lutas"]], _tab, func(k: String):
		_tab = k
		refresh()
		scroll_to_top()))
	match _tab:
		"eras":
			_eras(w, c)
		"lendas":
			_legends(w, c)
		"lutas":
			_fights(w, c)
		_:
			_champions(w, c)


# --- Campeões --------------------------------------------------------------------------------

func _champions(w: GameWorld, c: VBoxContainer) -> void:
	var divs: Array = DataDB.divisions().map(func(d: Dictionary) -> String: return String(d["id"]))
	if _div == "" or not divs.has(_div):
		_div = String(divs[0])
	c.add_child(UIKit.scroll_tabs(divs.map(func(d: String) -> Array: return [d, Matchmaker.division_short(d)]), _div, func(k: String):
		_div = k
		refresh()))
	var rs := History.reigns(w, _div)
	if rs.is_empty():
		c.add_child(UIKit.state_block("empty", "Nenhum campeão ainda"))
		return
	c.add_child(_division_head(w, _div, rs))
	# Do campeão de hoje para o primeiro: quem abre a tela quer saber de onde veio quem manda.
	for i in range(rs.size() - 1, -1, -1):
		c.add_child(_reign_card(w, rs[i]))


func _division_head(w: GameWorld, div: String, rs: Array) -> Control:
	var card := UIKit.card("Card", UITokens.S1)
	var first: Dictionary = rs[0]
	var d0 := GameWorld.date_of(int(first["start"]))
	card.add_child(UIKit.kicker("%s · %s" % [Matchmaker.division_title(div), Fmt.kg(float(DataDB.division(div).get("limit_kg", 0.0)))], UIColors.GOLD))
	var n := rs.filter(func(r: Dictionary) -> bool: return int(r["n"]) > 0).size()
	card.add_child(UIKit.label("Cinturão criado em %s · %s" % [Fmt.month_year(int(d0["month"]), int(d0["year"])), Fmt.plural(n, "reinado", "reinados")], "Small", true))
	var most: Dictionary = {}
	var longest: Dictionary = {}
	var longest_w := 0
	for r: Dictionary in rs:
		if int(r["n"]) <= 0:
			continue
		if most.is_empty() or int(r["def"]) > int(most["def"]):
			most = r
		var len_w := (w.week if int(r["end"]) == History.END_NOW else int(r["end"])) - int(r["start"])
		if int(r["end"]) != History.END_OPEN and len_w > longest_w:
			longest_w = len_w
			longest = r
	if not most.is_empty() and int(most["def"]) > 0:
		card.add_child(UIKit.tap_row(UIKit.kv("Mais defesas", "%s · %d" % [String(most["name"]), int(most["def"])], UIColors.GOLD),
			_open.bind(w, int(most.id), String(most.name), _month(int(most.start)))))
	if not longest.is_empty():
		card.add_child(UIKit.tap_row(UIKit.kv("Reinado mais longo", "%s · %s" % [String(longest["name"]), _span(longest_w)], UIColors.GOLD),
			_open.bind(w, int(longest.id), String(longest.name), _month(int(longest.start)))))
	return UIKit.card_panel(card)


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


static func _month(wk: int) -> String:
	var d := GameWorld.date_of(wk)
	return Fmt.month_year(int(d["month"]), int(d["year"]))


func _open(w: GameWorld, fid: int, name: String, context: String) -> void:
	if w.fighter(fid) != null:
		UIManager.push("fighter", {"id":fid})
	else:
		ArchiveRoutes.named(name, context)


func _reign_card(w: GameWorld, r: Dictionary) -> Control:
	var card := UIKit.card("Card", UITokens.S1)
	var f := w.fighter(int(r["id"]))
	var start := int(r["start"])
	var end := int(r["end"])
	var when := _month(start)
	if end == History.END_NOW:
		when += " até hoje"
	elif end != History.END_OPEN and _month(end) != _month(start):
		when += " a " + _month(end)
	var label := ("Interino · " if bool(r["interim"]) else "%dº reinado · " % int(r["n"])) + when
	var duration := History.reign_duration(w, r)
	var defs := int(r["def"])
	var right := Fmt.plural(defs, "defesa", "defesas") if defs > 0 else ""
	var accent := UIColors.GOLD if end == History.END_NOW and not bool(r["interim"]) else Color(0, 0, 0, 0)
	if f != null:
		var fid := f.id
		card.add_child(FightKit.fighter_row(w, f, func(): UIManager.push("fighter", {"id": fid}), label, accent, right))
	else:
		card.add_child(UIKit.menu_row("user", r.name, label, ArchiveRoutes.named.bind(r.name, label)))
	if duration != "":
		card.add_child(UIKit.kv("Tempo com o cinturão", duration))
	var strip := UIKit.hbox(4)
	var rail := ColorRect.new()
	rail.custom_minimum_size = Vector2(0,5)
	rail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rail.color = UIColors.GOLD if not r.interim else UIColors.MUTED
	strip.add_child(rail)
	for i in mini(15,defs):
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(12,5)
		pip.color = UIColors.GOLD
		strip.add_child(pip)
	card.add_child(strip)
	var how := String(r["how"])
	if how != "":
		var line := how.substr(0, 1).to_upper() + how.substr(1)
		if String(r["event"]) != "":
			line += " · " + String(r["event"])
		card.add_child(UIKit.label(line, "Small", true))
	var fim := String(r["fim"])
	if fim != "":
		card.add_child(UIKit.colored(fim.substr(0, 1).to_upper() + fim.substr(1) + ".", UIColors.ORANGE, "Small", true))
	elif end == History.END_OPEN and not bool(r["interim"]):
		card.add_child(UIKit.colored("Deixou o cinturão vago.", UIColors.ORANGE, "Small", true))
	return UIKit.card_panel(card)


# --- Eras ------------------------------------------------------------------------------------

func _eras(w: GameWorld, c: VBoxContainer) -> void:
	var cards: Array = []
	var eras := History.eras(w)
	for i in range(eras.size() - 1, -1, -1):
		cards.append(_era_card(w, eras[i]))
	for k: Control in cards:
		c.add_child(k)
	c.add_child(_org_card(w))
	columnize(c, 1, 2, 1)


func _paper(w: GameWorld) -> Dictionary:
	var palette: Dictionary = _studio().scope(OrgLook.top(w).ident).duplicate()
	palette.ink = UIColors.TEXT
	palette.accent_text = UIColors.ink(UIColors.RED)
	return palette


func _org_card(w: GameWorld) -> Control:
	var o := History.org(w)
	var card := UIKit.card("Card", UITokens.S1)
	var f0: Array = String(o.get("fundacao", "1993-11")).split("-")
	_studio().header(card, _paper(w), w.league_short(), Fmt.month_year(int(f0[1]), int(f0[0])))
	card.add_child(UIKit.label(String(o.get("texto", "")), "Small", true))
	card.add_child(UIKit.kv("Fundador", String(o.get("fundador", ""))))
	card.add_child(UIKit.kv("Donos", String(o.get("donos", "")).substr(0, 1).to_upper() + String(o.get("donos", "")).substr(1)))
	if w.is_president():
		card.add_child(UIKit.kv("Presidente", "Você, desde %d" % GameWorld.START.year))
		card.add_child(UIKit.kv("Antes de você", "%s (%d a %d)" % [String(o.get("presidente", "")), int(o.get("pres_de", 2001)), GameWorld.START.year - 1]))
	else:
		card.add_child(UIKit.kv("Presidente", "%s, desde %d" % [String(o.get("presidente", "")), int(o.get("pres_de", 2001))]))
	return UIKit.card_panel(card)


func _era_card(w: GameWorld, e: Dictionary) -> Control:
	var y0 := int(e.get("de", 1993))
	var y1 := int(e.get("ate", y0))
	var card := UIKit.card("Card", UITokens.S1)
	_studio().header(card, _paper(w), str(y0) if y0 == y1 else "%d a %d" % [y0, y1], String(e.get("nome", "")))
	card.add_child(UIKit.label(String(e.get("texto", "")), "Small", true))
	if y0 <= 1996:
		var names: Array = []
		for t: Dictionary in History.tournaments(w):
			if not names.any(func(row: Dictionary) -> bool: return row.name == t.name):
				names.append(t)
		if not names.is_empty():
			card.add_child(UIKit.label("Campeões dos torneios", "Caps"))
			for t: Dictionary in names:
				card.add_child(UIKit.menu_row("", t.name, t.event, _open.bind(w, int(t.id), t.name, t.event)))
	var champs := History.era_champions(w, y0, y1)
	if not champs.is_empty():
		card.add_child(UIKit.label("Campeões da época", "Caps"))
		for r: Dictionary in champs.slice(0, 5):
			var line := "%s · %s" % [String(r["name"]), Matchmaker.division_short(String(r["div"]))]
			if int(r["def"]) > 0:
				line += " · " + Fmt.plural(int(r["def"]), "defesa", "defesas")
			var rid := int(r["id"])
			var l := UIKit.label(line, "Small", true)
			card.add_child(UIKit.tap_row(l, _open.bind(w, rid, r.name, line)))
	if e.get("live",false):
		for row: Dictionary in History.classics(w):
			if int(GameWorld.date_of(int(row.week)).year) in range(y0,y1+1):
				card.add_child(UIKit.menu_row("history","Luta marcante",row.text,UIManager.push.bind("history",{"tab":"lutas"})))
				break
		return UIKit.card_panel(card)
	for e2: Array in History.memorable(w):
		var d := GameWorld.date_of(int(e2[0]))
		if int(d["year"]) < y0 or int(d["year"]) > y1:
			continue
		card.add_child(UIKit.colored(History.note_of(e2, w), UIColors.MUTED, "Small", true))
		break
	return UIKit.card_panel(card)


# --- Lendas ----------------------------------------------------------------------------------

func _legends(w: GameWorld, c: VBoxContainer) -> void:
	var all := History.legend_fighters(w)
	var active: Array = all.filter(func(f: Fighter) -> bool: return not f.retired)
	var retired: Array = all.filter(func(f: Fighter) -> bool: return f.retired)
	if not active.is_empty():
		c.add_child(UIKit.section_header("Ainda na ativa"))
		active.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.level() > b.level())
		for f: Fighter in active:
			c.add_child(_legend_row(w, f))
	if not retired.is_empty():
		c.add_child(UIKit.section_header("Aposentados"))
		UIKit.fill_rows(c, retired.size(), func(i: int) -> Control: return _legend_row(w, retired[i]))


func _legend_row(w: GameWorld, f: Fighter) -> Control:
	var fid := f.id
	var line := "%s · %s" % [Matchmaker.division_short(f.division), f.record_text()]
	if not f.is_pro():
		line = "%s · amador %d-%d" % [Matchmaker.division_short(f.division), int(f.amateur.get("w", 0)), int(f.amateur.get("l", 0))]
	if f.titles_won > 0:
		line += " · " + Fmt.plural(f.titles_won, "cinturão", "cinturões")
	if f.retired and w.plays_ufc() and preload("res://scripts/systems/legend_return.gd").block(w, f) == "":
		line += " · " + I18n.t("Pode negociar retorno")
	var tag := ""
	for h: Dictionary in w.hall:
		if int(h["id"]) == f.id:
			tag = "Hall da Fama %d" % int(h["year"])
			break
	return FightKit.fighter_row(w, f, func(): UIManager.push("fighter", {"id": fid}), line, Color(0, 0, 0, 0), "" if f.retired else w.rank_text(f), null, tag, UIColors.GOLD)


# --- Lutas -----------------------------------------------------------------------------------

func _fights(w: GameWorld, c: VBoxContainer) -> void:
	var saved := History.classics(w)
	if not saved.is_empty():
		c.add_child(UIKit.section_header("Lutas que todo fã lembra"))
		for row: Dictionary in saved:
			var card := UIKit.card("Card",UITokens.S1)
			card.add_child(UIKit.kicker("%s · %s" % [row.event,GameWorld.week_short(int(row.week))], UIColors.GOLD))
			var a := w.fighter(int(row.a))
			var b := w.fighter(int(row.b))
			if a != null and b != null:
				card.add_child(FightKit.faceoff(w,a,b,96,false,true))
			card.add_child(UIKit.label(row.text,"H3",true))
			card.add_child(UIKit.colored(row.note,UIColors.MUTED,"Small",true))
			c.add_child(UIKit.card_panel(card))
	var tours := History.tournaments(w)
	if not tours.is_empty():
		c.add_child(UIKit.section_header("Torneios de uma noite"))
		for t: Dictionary in tours:
			var card := UIKit.card("Card", UITokens.S1)
			card.add_child(UIKit.kicker("%s · %s" % [String(t["event"]), _month(int(t["week"]))], UIColors.GOLD))
			var tid := int(t["id"])
			var f := w.fighter(tid)
			if f != null:
				card.add_child(FightKit.fighter_row(w, f, func(): UIManager.push("fighter", {"id": tid}), "Campeão do torneio", UIColors.GOLD, " "))
			else:
				card.add_child(UIKit.menu_row("user", t.name, t.event, ArchiveRoutes.named.bind(t.name, t.event)))
			card.add_child(UIKit.menu_row("user", t.finalist, I18n.t("Finalista") + " · " + String(t.text),
				_open.bind(w, int(t.finalist_id), t.finalist, t.event)))
			if String(t["note"]) != "":
				card.add_child(UIKit.colored(String(t["note"]), UIColors.MUTED, "Small", true))
			c.add_child(UIKit.card_panel(card))
	var mem := History.memorable(w)
	if mem.is_empty():
		return
	c.add_child(UIKit.section_header("Lutas que todo fã conhece"))
	for i in range(mem.size() - 1, -1, -1):
		c.add_child(_fight_card(w, mem[i]))


func _fight_card(w: GameWorld, e: Array) -> Control:
	var card := UIKit.vbox(UITokens.S1)
	var wk := int(e[0])
	var title := int(e[4]) == 1
	var a := w.fighter(int(e[1]))
	var b := w.fighter(int(e[2]))
	var na := a.display_name() if a != null else (String(e[5]) if e.size() > 5 else "?")
	var nb := b.display_name() if b != null else (String(e[6]) if e.size() > 6 else "?")
	var div := a.division if a != null else (b.division if b != null else "")
	var kick := "%s · %s" % [LeaguePast.event_name(w, wk, title), _month(wk)]
	if title:
		kick += " · cinturão"
	card.add_child(UIKit.kicker(kick, UIColors.GOLD))
	if a != null and b != null:
		card.add_child(FightKit.faceoff(w, a, b, 96, false, true))
	else:
		card.add_child(UIKit.menu_row("user", na, "", _open.bind(w, int(e[1]), na, kick)))
		card.add_child(UIKit.menu_row("user", nb, "", _open.bind(w, int(e[2]), nb, kick)))
	var res := "%s venceu %s" % [na, nb] if String(e[3]) not in ["e", "nc"] else "%s e %s empataram" % [na, nb]
	if div != "":
		res += " · " + Matchmaker.division_short(div)
	card.add_child(UIKit.label(res, "H3", true))
	var h := {}
	History.entry_extra(e, h, true, w)
	if h.has("detail"):
		var how := String(h["detail"])
		if not String(h.get("method", "")) in ["DEC", "EMP"]:
			how += ", %dº round" % int(h.get("round", 1))
		card.add_child(UIKit.label(how.substr(0, 1).to_upper() + how.substr(1), "Small", true))
	var note := History.note_of(e, w)
	if note != "":
		card.add_child(UIKit.colored(note, UIColors.MUTED, "Small", true))
	var p := PanelContainer.new()
	p.theme_type_variation = "Card"
	p.add_child(card)
	return p


static func _studio() -> GDScript:
	if _studio_runtime == null:
		_studio_runtime = load("res://scripts/ui/studio/studio_ui.gd")
	return _studio_runtime
