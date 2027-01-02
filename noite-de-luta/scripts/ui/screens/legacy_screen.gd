extends BaseScreen
## Legado da liga: os prêmios de cada ano, o Hall da Fama, os recordes e as curiosidades do elenco. É a memória do
## mundo: quem marcou época continua aqui depois de aposentado.

const TriviaKit := preload("res://scripts/ui/components/trivia_kit.gd")
const ArchiveRoutes := preload("res://scripts/ui/components/archive_routes.gd")
const PrizeWall := preload("res://scripts/ui/components/prize_wall.gd")
const Entries := preload("res://scripts/ui/components/progressive_roster.gd")
const SEASON := [["luta", "Luta do ano"], ["nocaute", "Nocaute do ano"], ["finalizacao", "Finalização do ano"], ["atuacao", "Atuação do ano"], ["zebra", "Zebra do ano"], ["rivalidade", "Rivalidade do ano"]]

var _tab := "premios"
var _year := -1
## Livro de recordes do Mundo real: todos ou só quem está na ativa.
var _active := false


func setup(p: Dictionary) -> void:
	super.setup(p)
	max_content_width = 1480
	screen_title = "Legado"
	_tab = String(p.get("tab", "premios"))


func refresh() -> void:
	var w := world()
	if w == null:
		return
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
			RecordBookKit.board(self, TriviaKit.almanac(w))
		_:
			_awards(w, c)


## Os prêmios de um ano na parede; no ano em curso, quem está na frente.
func _awards(w: GameWorld, c: VBoxContainer) -> void:
	var years: Array = []
	if String(w.season.get("year", "")) == str(w.year()) and SEASON.any(func(k: Array) -> bool: return w.season.has(k[0])):
		years.append(w.year())
	for a: Dictionary in w.awards:
		if not years.has(int(a["year"])):
			years.append(int(a["year"]))
	years.sort()
	years.reverse()
	if years.is_empty():
		c.add_child(HubKit.idle(I18n.t("Os primeiros prêmios saem em janeiro de %d") % (w.year() + 1), "noite"))
		return
	if not years.has(_year):
		_year = int(years[0])
	if years.size() > 1:
		var list := OptionList.new()
		list.add(OptionRow.pick(I18n.t("Ano"), years.map(func(y: int) -> Array: return [y, str(y) if y != w.year() else I18n.t("%d, na disputa") % y]), _year, func(y: int):
			_year = y
			refresh()))
		c.add_child(list)
	var items: Array = []
	var divs: Array = []
	for a: Dictionary in w.awards:
		if int(a["year"]) == _year:
			for it: Dictionary in a["items"]:
				(divs if String(it.get("key", "")).begins_with("div:") else items).append(it)
	if items.is_empty() and _year == w.year():
		if years.size() == 1:
			c.add_child(UIKit.section_header(I18n.t("Na disputa em %d") % _year))
		for k: Array in SEASON:
			if w.season.has(k[0]):
				var run: Dictionary = (w.season[k[0]] as Dictionary).duplicate()
				run.merge({"key": k[0], "title": k[1], "id": int(run.get("winner", -1)), "name": String(run.get("text", "")).get_slice(",", 0)}, true)
				items.append(run)
	var tiles: Array = []
	for it: Dictionary in items:
		tiles.append(PrizeWall.prize(w, it, _year, tiles.is_empty()))
	PrizeWall.hang(c, content_width(), tiles)
	if not divs.is_empty():
		c.add_child(PaperSheet.list(I18n.t("Destaques por categoria"), divs.filter(func(it: Dictionary) -> bool: return w.fighter(int(it.get("id", -1))) != null).map(func(it: Dictionary) -> Control:
			var f := w.fighter(int(it.id))
			var row := _person(w, f)
			row.under = SeasonKit.cap(String(it.get("text", "")))
			row.side = Matchmaker.division_short(String(it.get("div", f.division)))
			return row)))


func _person(w: GameWorld, f: Fighter) -> PaperRow:
	var row := PaperRow.of(w, f, UIManager.push.bind("fighter", {"id": f.id}))
	row.mine = w.is_user_fighter(f)
	return row


func _hall(w: GameWorld, c: VBoxContainer) -> void:
	var names: Array = w.hall.duplicate()
	names.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.year) > int(b.year))
	var waiting: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return not Legacy.in_hall(w, f.id) and Legacy.legacy_score(f) >= Legacy.HOF_MIN)
	waiting.sort_custom(func(a: Fighter, b: Fighter) -> bool: return Legacy.legacy_score(a) > Legacy.legacy_score(b))
	if names.is_empty() and waiting.is_empty():
		c.add_child(HubKit.idle(I18n.t("Ninguém no Hall da Fama ainda"), "passarela"))
		return
	var page := c
	if not waiting.is_empty():
		# O mais perto de entrar vai no cartaz; a fila dele, embaixo.
		var faced := waiting.filter(func(f: Fighter) -> bool: return Portraits.has_face(w, f))
		var next: Fighter = (waiting if faced.is_empty() else faced)[0]
		waiting.erase(next)
		var p := AthletePoster.of_prize(w, next, I18n.t("Quase no Hall"), _deeds(next)).open(UIManager.push.bind("fighter", {"id": next.id}))
		p.custom_minimum_size.y = clampf(HubKit.free_height(true), 300.0, 760.0) if UILayout.side_by_side() else 430.0
		page = beside(p, 0.8)
		if not waiting.is_empty():
			page.add_child(PaperSheet.list(I18n.t("Também na fila"), waiting.slice(0, 5).map(func(f: Fighter) -> Control:
				var row := _person(w, f)
				row.under = _deeds(f)
				row.side = f.record_text()
				return row)))
	if names.is_empty():
		return
	page.add_child(UIKit.section_header("No Hall da Fama"))
	var list := Entries.new()
	page.add_child(PaperSheet.of(list))
	list.start(scroll(), UIKit.vbox(0), names.size(), func(into: Container, i: int): into.add_child(_member(w, names[i])), int(get_meta(&"scroll_y", 0)))


static func _deeds(f: Fighter) -> String:
	var line := I18n.t("Aposentado") if f.retired else I18n.t("Na ativa")
	return line if f.titles_won <= 0 else "%s, %s" % [line, Fmt.plural(f.titles_won, "cinturão", "cinturões")]


func _member(w: GameWorld, h: Dictionary) -> Control:
	var f := w.fighter(int(h["id"]))
	var why := History.Mirror.text(h.text) if MirrorWorld.is_mirror(w) else String(h.text)
	var row: PaperRow
	if f == null:
		row = PaperRow.plain(String(h.name), ArchiveRoutes.named.bind(h.name, why))
	elif Portraits.has_face(w, f):
		row = _person(w, f)
	else:
		# Uma fila de silhuetas não mostra ninguém: sem retrato, a linha é só letra.
		row = PaperRow.plain(f.display_name(), UIManager.push.bind("fighter", {"id": f.id}))
	row.under = why.trim_suffix(".")
	row.side = str(int(h.year))
	row.low = Matchmaker.division_short(String(h["div"])) if String(h.get("div", "")) != "" else ""
	return row


func _records(w: GameWorld, c: VBoxContainer) -> void:
	if not RecordBook.applies(w):
		RecordBookKit.board(self, Legacy.records(w).map(func(r: Dictionary) -> Dictionary:
			return {"title": String(r.title), "rows": (r.top as Array).map(func(t: Array) -> Dictionary: return RecordBookKit.row_of(t[1], str(int(t[0]))))}))
		return
	# 3.48: no Mundo real, o livro do UFC de verdade, que muda com a carreira.
	RecordBookKit.book(self, c, w, _active, func(k: bool):
		_active = k
		refresh())
