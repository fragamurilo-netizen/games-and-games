extends BaseScreen
const TriviaKit := preload("res://scripts/ui/components/trivia_kit.gd")
const ArchiveRoutes := preload("res://scripts/ui/components/archive_routes.gd")
## Legado da liga: os prêmios de cada ano, o Hall da Fama e os recordes. É a memória do mundo:
## quem marcou época continua aqui depois de aposentado.

var _tab := "premios"
var _year := -1
## Livro de recordes do Mundo real: todos ou só quem está na ativa.
var _active := false


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Legado"
	_tab = String(p.get("tab", "premios"))


func refresh() -> void:
	var w := world()
	if w == null:
		return
	screen_subtitle = w.league_name()
	UIManager.refresh_chrome()
	var c := reset()
	sections([["premios", "Prêmios"], ["hall", "Hall da Fama"], ["recordes", "Recordes"], ["curiosidades", "Curiosidades"]], _tab, func(k: String):
		_tab = k
		refresh())
	match _tab:
		"hall":
			_hall(w, c)
		"recordes":
			_records(w, c)
		"curiosidades":
			_almanac(w, c)
		_:
			_awards(w, c)


func _awards(w: GameWorld, c: VBoxContainer) -> void:
	if w.awards.is_empty():
		var y := w.year()
		c.add_child(UIKit.state_block("empty", "Os primeiros prêmios saem em janeiro de %d" % (y + 1), "No fim de cada ano saem os prêmios da temporada e os destaques de cada categoria."))
		_season(w, c)
		return
	var years: Array = []
	for a: Dictionary in w.awards:
		years.append(int(a["year"]))
	years.sort()
	years.reverse()
	if _year < 0 or not years.has(_year):
		_year = int(years[0])
	if years.size() > 1:
		c.add_child(UIKit.scroll_tabs(years.map(func(y: int) -> Array: return [str(y), str(y)]), str(_year), func(k: String):
			_year = int(k)
			refresh()))
	for a: Dictionary in w.awards:
		if int(a["year"]) != _year:
			continue
		var divs: Array = []
		for it: Dictionary in a["items"]:
			if String(it.get("key", "")).begins_with("div:"):
				divs.append(it)
			else:
				c.add_child(award_card(w, it, _year))
		if not divs.is_empty():
			c.add_child(_div_card(w, divs, _year))
	if _year == int(years[0]):
		_season(w, c)
	columnize(c, 1, 2)


## Um prêmio: lutador (ou os dois da luta), o título e o porquê.
static func award_card(w: GameWorld, it: Dictionary, year: int) -> Control:
	var card := UIKit.card("Card", UITokens.S1)
	var head := UIKit.hbox(8)
	head.add_child(UIKit.icon_rect("trophy", 22, UIColors.GOLD))
	var t := UIKit.colored("%s %d" % [String(it["title"]), year], UIColors.GOLD, "Section")
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	head.add_child(t)
	card.add_child(head)
	var fa := w.fighter(int(it.get("a", -1)))
	var fb := w.fighter(int(it.get("b", -1)))
	var f := w.fighter(int(it.get("id", -1)))
	if fa != null and fb != null:
		card.add_child(FightKit.faceoff(w, fa, fb, 96, false, true))
	elif f != null:
		var fid := f.id
		card.add_child(FightKit.fighter_row(w, f, func(): UIManager.push("fighter", {"id": fid}), "%s · %s" % [Matchmaker.division_short(f.division), f.record_text()]))
	else:
		# Algumas lutas do ano anteriores ao save só têm os dois nomes.
		for nm: String in String(it.get("name", "")).split(" vs ", false):
			var context := "%s · %d" % [it.title, year]
			card.add_child(UIKit.menu_row("user", nm, "", ArchiveRoutes.named.bind(nm, context)))
	var txt := String(it.get("text", ""))
	if it.has("event") and String(it["event"]) != "":
		txt += " · " + String(it["event"])
	card.add_child(UIKit.label(txt, "Small", true))
	return UIKit.card_panel(card)


## Destaques por categoria: uma linha por divisão, no mesmo cartão.
static func _div_card(w: GameWorld, items: Array, year: int) -> Control:
	var card := UIKit.card("Card", UITokens.S1)
	var head := UIKit.hbox(8)
	head.add_child(UIKit.icon_rect("trophy", 22, UIColors.GOLD))
	var t := UIKit.colored("Destaques por categoria %d" % year, UIColors.GOLD, "Section")
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	card.add_child(head)
	for it: Dictionary in items:
		var f := w.fighter(int(it.get("id", -1)))
		if f == null:
			continue
		var fid := f.id
		card.add_child(FightKit.fighter_row(w, f, func(): UIManager.push("fighter", {"id": fid}), "%s · %s" % [Matchmaker.division_short(String(it.get("div", f.division))), String(it.get("text", ""))]))
	return UIKit.card_panel(card)


## Ano em curso: quem está na frente na luta, no nocaute e na finalização do ano.
func _season(w: GameWorld, c: VBoxContainer) -> void:
	if String(w.season.get("year", "")) != str(w.year()):
		return
	var rows: Array = []
	for k: Array in [["luta", "Luta do ano"], ["nocaute", "Nocaute do ano"], ["finalizacao", "Finalização do ano"], ["atuacao", "Atuação do ano"], ["zebra", "Zebra do ano"], ["rivalidade", "Rivalidade do ano"]]:
		if w.season.has(k[0]):
			rows.append([String(k[1]), String((w.season[k[0]] as Dictionary).get("text", ""))])
	if rows.is_empty():
		return
	c.add_child(UIKit.section_header("Na disputa em %d" % w.year()))
	var card := UIKit.card("Card", UITokens.S1)
	for r: Array in rows:
		card.add_child(UIKit.label(String(r[0]), "Caps"))
		card.add_child(UIKit.label(String(r[1]), "Small", true))
	c.add_child(UIKit.card_panel(card))


func _hall(w: GameWorld, c: VBoxContainer) -> void:
	if w.hall.is_empty():
		c.add_child(UIKit.state_block("empty", "Ninguém no Hall da Fama ainda", "Campeões e veteranos de muitas vitórias entram no ano seguinte ao que se aposentam. A cerimônia é em janeiro."))
		_hall_watch(w, c)
		return
	var by_year := {}
	for h: Dictionary in w.hall:
		var y := int(h["year"])
		if not by_year.has(y):
			by_year[y] = []
		(by_year[y] as Array).append(h)
	var ys: Array = by_year.keys()
	ys.sort()
	ys.reverse()
	for y: int in ys:
		c.add_child(UIKit.section_header("Turma de %d" % y))
		for h: Dictionary in by_year[y]:
			var f := w.fighter(int(h["id"]))
			var caption := History.Mirror.text(h.text) if MirrorWorld.is_mirror(w) else String(h.text)
			if f == null:
				c.add_child(UIKit.menu_row("user", h.name, caption, ArchiveRoutes.named.bind(h.name, caption)))
				continue
			var fid := f.id
			c.add_child(FightKit.fighter_row(w, f, func(): UIManager.push("fighter", {"id": fid}), caption, UIColors.GOLD, Matchmaker.division_short(String(h["div"])), LegendArt.badge(w, f)))
	_hall_watch(w, c)


## Quem está na fila: aposentados à espera da cerimônia e ativos que já têm legado de Hall da Fama.
func _hall_watch(w: GameWorld, c: VBoxContainer) -> void:
	var cands: Array = []
	for f: Fighter in w.fighters.values():
		if not Legacy.in_hall(w, f.id) and Legacy.legacy_score(f) >= Legacy.HOF_MIN:
			cands.append(f)
	if cands.is_empty():
		return
	cands.sort_custom(func(a: Fighter, b: Fighter) -> bool: return Legacy.legacy_score(a) > Legacy.legacy_score(b))
	c.add_child(UIKit.section_header("Caminho do Hall da Fama"))
	for f: Fighter in cands.slice(0, 8):
		var fid := f.id
		var line := "%s · %s" % ["Aposentado" if f.retired else "Na ativa", f.record_text()]
		if f.titles_won > 0:
			line += " · %d %s" % [f.titles_won, "cinturão" if f.titles_won == 1 else "cinturões"]
		c.add_child(FightKit.fighter_row(w, f, func(): UIManager.push("fighter", {"id": fid}), line))


func _records(w: GameWorld, c: VBoxContainer) -> void:
	if RecordBook.applies(w):
		# 3.48: no Mundo real, o livro do UFC de verdade, que muda com a carreira.
		var cards := RecordBookKit.build(c, w, _active, func(k: String):
			_active = k == "ativa"
			refresh())
		RecordBookKit.columns(self, c, cards)
		RecordBookKit.footnote(c)
		return
	var recs: Array = Legacy.records(w)
	if UILayout.columns_for(content_width(), 2) <= 1:
		# Celular: os dois primeiros recordes na hora, o resto nos quadros seguintes (3.35).
		var first := recs.size() if int(get_meta(&"scroll_y", 0)) > 200 else 2
		UIKit.fill_rows(c, recs.size(), func(i: int) -> Control: return _record_card(w, recs[i]), first, 2)
		return
	for r: Dictionary in recs:
		c.add_child(_record_card(w, r))
	columnize(c, 1, 2)


func _almanac(w: GameWorld, c: VBoxContainer) -> void:
	var cards := TriviaKit.almanac(w)
	if UILayout.columns_for(content_width(), 2) <= 1:
		UIKit.fill_rows(c, cards.size(), func(i: int) -> Control: return cards[i], cards.size() if int(get_meta(&"scroll_y", 0)) > 200 else 3, 3)
		return
	for card: Control in cards:
		c.add_child(card)
	columnize(c, 1, 2)


func _record_card(w: GameWorld, r: Dictionary) -> Control:
	var card := UIKit.card("Card", UITokens.S1)
	card.add_child(UIKit.label(String(r["title"]), "Section"))
	var top: Array = r["top"]
	if top.is_empty():
		card.add_child(UIKit.label("Ninguém ainda.", "Muted"))
	for i in top.size():
		var v := int(top[i][0])
		var f: Fighter = top[i][1]
		var fid := f.id
		card.add_child(FightKit.fighter_row(w, f, func(): UIManager.push("fighter", {"id": fid}), "%s%s · %s" % ["Aposentado · " if f.retired else "", Matchmaker.division_short(f.division), f.record_text()], Color(0, 0, 0, 0), str(v)))
	return UIKit.card_panel(card)
