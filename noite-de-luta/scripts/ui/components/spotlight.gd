extends RefCounted
## Os destaques do mundo: quem vem embalado, os novos, quem evoluiu e quem caiu. O primeiro é o cartaz; com a tela
## larga, o cartaz acompanha quem está em foco na lista.

const Watch := preload("res://scripts/systems/form_watch.gd")
const FILTERS := [["hot","Embalados"],["youth","Até 25"],["up","Evolução"],["down","Queda"]]


static func picks(w: GameWorld, mode: String, scope: String, div := "") -> Array:
	var out := []
	for f: Fighter in w.fighters.values():
		if f.retired or not f.is_pro() or (div != "" and div != f.division):
			continue
		var idle := w.week - f.last_fight_week
		var hot := mode in ["hot","youth"]
		if hot and not Watch.hot(w, f):
			continue
		if mode == "youth" and w.age_of(f) > 25:
			continue
		var home := Watch.home(w, f)
		if (scope == "home" and not home) or (scope == "away" and home):
			continue
		var m := Watch.movement(w, f)
		if (mode == "up" and m.delta <= 0) or (mode == "down" and m.delta >= 0):
			continue
		var score := absi(m.delta) * 100.0 + f.level() * 0.5
		if hot:
			# Série inicial da ficha mais evidência recente de atividade.
			var recent := 0
			for h: Dictionary in f.history:
				if int(h.get("week",-999)) >= w.week - 52 and h.get("res") == "V" and not h.get("overturned",false):
					recent += 1
			score = mini(f.streak, 8) * 4 + recent * 5 + int(m.delta) * 2 + f.level() * 0.25 - idle * 0.4
		out.append({"fighter":f,"score":score,"change":m,"home":home})
	out.sort_custom(func(a: Dictionary,b: Dictionary): return a.score > b.score if a.score != b.score else a.fighter.id < b.fighter.id)
	return out


static func _run(f: Fighter) -> String:
	if absi(f.streak) < 2:
		return f.record_text()
	return (I18n.t("%d vitórias seguidas") if f.streak > 0 else I18n.t("%d derrotas seguidas")) % absi(f.streak)


static func _why(w: GameWorld, f: Fighter) -> String:
	return " · ".join([Watch.league(w, f), Matchmaker.division_short(f.division), _run(f)])


## Quanto o nível andou no período, ao lado do nível de hoje.
static func _delta(d: Dictionary) -> Label:
	var by := int(d.change.delta)
	return UIKit.colored(("▲%d" % by if by > 0 else "▼%d" % -by) if by != 0 else "", UIColors.ink(UIColors.GREEN if by > 0 else UIColors.RED), "Caps")


static func _poster(w: GameWorld, d: Dictionary, title: String) -> AthletePoster:
	var f: Fighter = d.fighter
	var p := AthletePoster.of_prize(w, f, title, _run(f) if absi(f.streak) >= 2 else Matchmaker.division_short(f.division))
	p.custom_minimum_size.y = clampf(UILayout.viewport.y - 230.0, 300.0, 820.0) if UILayout.side_by_side() else 560.0
	return p.open(UIManager.push.bind("fighter", {"id": f.id}), f.display_name())


static func build(w: GameWorld, screen: BaseScreen) -> void:
	var c := screen.reset()
	c.add_theme_constant_override(&"separation", UITokens.S3)
	var mode := String(screen.params.get("form_filter", "hot"))
	var again := func(key: String, value: String):
		screen.params[key] = value
		screen.set_meta(&"scroll_y", 0)
		screen.refresh()
	screen.sections(FILTERS, mode, func(key: String): again.call("form_filter", key))
	var scope := func() -> String: return String(screen.params.get("form_scope", "all"))
	var div := func() -> String: return String(screen.params.get("div", ""))
	var found := func() -> Array: return picks(w, mode, scope.call(), div.call())
	var list: Array = found.call()
	var places: Array = [["all", "Mundo"], ["home", w.league_short()], ["away", "Outras ligas"]]
	var title := String(FILTERS.filter(func(x: Array) -> bool: return x[0] == mode)[0][1])
	var filter := ProgrammeLine.make(I18n.t("Filtro"), "%s · %s" % [I18n.t(places.filter(func(x: Array) -> bool: return x[0] == scope.call())[0][1]), Matchmaker.division_short(div.call()) if div.call() != "" else I18n.t("todas as categorias")], func():
		PickSheet.filters("Filtro", [
			["Onde", places, scope, func(key: String): again.call("form_scope", key)],
			["Categoria", PickSheet.division_items("Todas"), div, func(key: String): again.call("div", key)]],
			func() -> String: return I18n.t("Ver %d") % mini(30, found.call().size())))
	if list.is_empty():
		c.add_child(HubKit.index([filter]))
		c.add_child(HubKit.idle(I18n.t("Ninguém com esse filtro")))
		return
	# Em pé, o primeiro vira o cartaz e a lista segue do segundo.
	var page := screen.beside(_poster(w, list[0], title), 0.62)
	page.add_child(HubKit.index([filter]))
	var rows := UIKit.vbox(0)
	page.add_child(rows)
	var from := 0 if screen.look != null else 1
	UIKit.fill_rows(rows, clampi(list.size() - from, 0, 30), func(i: int) -> Control:
		var d: Dictionary = list[i + from]
		var f: Fighter = d.fighter
		var row := FightKit.fighter_row(w, f, UIManager.push.bind("fighter", {"id": f.id}), _why(w, f), Color(0, 0, 0, 0), "", _delta(d))
		if screen.look != null:
			screen.look.follow(row.find_child("Tap", true, false), str(f.id), _poster.bind(w, d, title))
		return row, 7, 4)
