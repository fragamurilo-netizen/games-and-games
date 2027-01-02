extends RefCounted
## O radar de uma categoria: quem sobe, quem cai, quem o público quer ver, quem merece chance e quem está parado há mais
## tempo. Cada grupo mostra os primeiros; "Ver todos" abre a folha com a lista.

const Radar := preload("res://scripts/systems/division_radar.gd")
const GROUPS := [["up", "Em alta"], ["chance", "Merecem chance"], ["hype", "Mais falados"], ["down", "Em baixa"], ["idle", "Parados há mais tempo"]]
const FULL := 20


static func build(screen: BaseScreen, c: VBoxContainer, w: GameWorld, div: String, scope: String, change: Callable) -> void:
	var places: Array = [["all", "Mundo"]]
	if Promotions.has_division(w, div):
		places = [["league", Promotions.top_short() if Promotions.ready(w) else w.league_short()], places[0], ["outside", "Fora da liga"]]
	else:
		scope = "all"
	var wide := UILayout.side_by_side()
	var data := Radar.groups(w, div, scope)
	for mode: String in ["chance", "idle"]:
		data[mode] = Radar.opportunities(w, div, scope, mode, false)
	var grid := GridContainer.new()
	grid.columns = 1
	if wide:
		grid.columns = 3 if screen.content_width() > 1200.0 else 2
	grid.add_theme_constant_override(&"h_separation", 36)
	grid.add_theme_constant_override(&"v_separation", UITokens.S3)
	if places.size() > 1:
		var now: Array = places.filter(func(x: Array) -> bool: return x[0] == scope)
		c.add_child(HubKit.index([ProgrammeLine.make(I18n.t("Onde procurar"), I18n.t(now[0][1]), PickSheet.open.bind("Onde procurar", places, scope, change))]))
	c.add_child(grid)
	for g: Array in GROUPS:
		var list: Array = data[g[0]]
		if list.is_empty():
			continue
		var v := UIKit.vbox(0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		var short := 4 if wide else 3
		v.add_child(UIKit.section_header(g[1], "Ver todos" if list.size() > short else "", UIManager.open_sheet.bind(_all.bind(w, g, list))))
		for item: Dictionary in list.slice(0, short):
			v.add_child(_row(w, item, g[0], UIManager.push.bind("fighter", {"id": item.fighter.id})))
		grid.add_child(v)
	if grid.get_child_count() == 0:
		c.add_child(HubKit.idle(I18n.t("Ninguém em destaque nesta categoria")))


static func _all(w: GameWorld, g: Array, list: Array) -> Control:
	var v := UIKit.vbox(0)
	v.custom_minimum_size.x = 560
	v.add_child(UIKit.label(g[1], "Title"))
	for item: Dictionary in list.slice(0, FULL):
		v.add_child(_row(w, item, g[0], BoutSheet.leave.bind("fighter", {"id": item.fighter.id})))
	return v


## O motivo de ele estar no grupo fica na linha de apoio.
static func _row(w: GameWorld, item: Dictionary, key: String, go: Callable) -> Control:
	var f: Fighter = item.fighter
	var why := ""
	match key:
		"up":
			why = Fmt.plural(int(item.run), "vitória seguida", "vitórias seguidas")
		"down":
			why = Fmt.plural(int(item.run), "derrota seguida", "derrotas seguidas")
		"hype":
			why = "%s · %s" % [I18n.t("Hype %d") % int(item.hype), f.record_text()]
		"chance":
			why = "%s · %s" % [String(item.context), String(item.note).to_lower()]
		"idle":
			why = "%s · %s" % [Fmt.plural(int(item.idle), "semana", "semanas"), String(item.note).to_lower()]
	return FightKit.fighter_row(w, f, go, why)
