class_name WorldCountry
extends PaperSheet
## A folha de um país no mapa do presidente: o quanto a liga é popular ali, por quê, quem de lá puxa o público e as noites que vêm.

const NOMES := 4
const NOITES := 5


static func sheet(w: GameWorld, nation: String, side: bool, places: Array[WorldPlaces.Place]) -> WorldCountry:
	var s := WorldCountry.new()
	if not side:
		s.torn = Vector4(0, 0, 0, 9)
	s._lay(18)
	s._fill(w, nation, places)
	return s


func _fill(w: GameWorld, nation: String, places: Array[WorldPlaces.Place]) -> void:
	_rows.add_theme_constant_override(&"separation", 6)
	_rows.add_child(PosterLabel.make(Publico.nome(nation).to_upper(), 58, FightPoster.INK, 112.0))
	var v := maxf(0.0, Publico.valor(w, nation))
	var gauge := Gauge.new()
	gauge.value = v / 100.0
	gauge.word = Publico.palavra(v)
	gauge.tint = WorldMap.ink_of(w)
	_rows.add_child(gauge)
	var stars: Array = Publico.elenco(w).get(nation, [])
	_rows.add_child(_say(Publico.frase(v) + " " + Publico.porque(w, nation, stars)))
	if not stars.is_empty():
		_head(I18n.t("No elenco"))
	for f: Fighter in stars.slice(0, NOMES):
		var row := PaperRow.of(w, f, UIManager.push.bind("fighter", {"id": f.id}))
		row.custom_minimum_size.y = 74
		var r := w.rank_of(f)
		row.under = Matchmaker.division_name(f.division)
		row.side = I18n.t("Campeão") if r == 0 and f.sex != "f" else (I18n.t("Campeã") if r == 0 else ("#%d" % r if r > 0 and r <= 15 else ""))
		row.loud = r == 0
		_rows.add_child(row)
	var nights: Array = []
	for p in places:
		if Publico.pais(p.nation) == nation:
			nights.append_array(p.mine)
	nights.sort_custom(func(a: FightEvent, b: FightEvent) -> bool: return a.week < b.week)
	if nights.is_empty():
		return
	_head(I18n.t("Próximas noites"))
	for ev: FightEvent in nights.slice(0, NOITES):
		var row := PaperRow.plain(Atlas.nome(ev.city), UIManager.push.bind("org_event", {"id": ev.id}))
		row.custom_minimum_size.y = 74
		row.under = RealOrgs.title_of(w, ev, false).get_slice(" · ", 0)
		row.side = GameWorld.fight_date_text(ev.week, true, ev.weekday())
		_rows.add_child(row)


func _say(words: String) -> Label:
	var l := UIKit.label(words, "Body", true)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.add_theme_font_size_override(&"font_size", 21)
	l.add_theme_color_override(&"font_color", FightPoster.INK)
	return l


func _head(words: String) -> void:
	_rows.add_child(UIKit.gap(8))
	_rows.add_child(PosterLabel.make(words.to_upper(), 27, FightPoster.INK, 108.0))
	var rule := ColorRect.new()
	rule.color = FightPoster.INK
	rule.custom_minimum_size.y = 3
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rows.add_child(rule)


## A régua impressa: a mesma tinta do mapa, com as marcas onde o país muda de degrau.
class Gauge extends Control:
	var value := 0.0
	var word := ""
	var tint := Color.RED

	func _init() -> void:
		custom_minimum_size.y = 46
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		accessibility_name = word
		var wide := PosterLabel.span(word.to_upper(), 32, size.x * 0.5, 100.0)
		PosterLabel.print_line(self, Rect2(0, 6, wide + 2.0, 34), word.to_upper(), 32, tint, 100.0)
		var bar := Rect2(wide + 16.0, 14, size.x - wide - 16.0, 18)
		if bar.size.x < 40.0:
			return
		draw_rect(bar, Color(FightPoster.INK, 0.10))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(value, 0.0, 1.0), bar.size.y)), tint)
		for line: float in Publico.DEGRAUS:
			var x := bar.position.x + bar.size.x * line / 100.0
			draw_line(Vector2(x, bar.position.y), Vector2(x, bar.end.y), Color(FightPoster.PAPER, 0.9), 2.0)
		draw_rect(bar, FightPoster.INK, false, 2.0)
