class_name WorldCity
extends PaperSheet
## A folha de uma cidade no mapa: o nome em letra de cartaz, as noites que ela recebe, quem da casa já lutou ali e as academias.

const Circuit := preload("res://scripts/systems/circuit.gd")
const NOITES := 5
const LUTAS := 4
const CASAS := 4


static func sheet(w: GameWorld, p: WorldPlaces.Place, side: bool, country := Callable()) -> WorldCity:
	var s := WorldCity.new()
	if not side:
		s.torn = Vector4(0, 0, 0, 9)
	s._lay(18)
	s._fill(w, p, country)
	return s


func _fill(w: GameWorld, p: WorldPlaces.Place, country: Callable) -> void:
	_rows.add_theme_constant_override(&"separation", 6)
	_rows.add_child(PosterLabel.make(Atlas.nome(p.city).to_upper(), 58, FightPoster.INK, 112.0))
	var line := _line(w, p)
	if line != "":
		_rows.add_child(_say(line, 21))
	var known := Publico.valor(w, p.nation)
	if known >= 0.0 and country.is_valid():
		var row := PaperRow.plain(Publico.nome(p.nation), country.bind(p.nation))
		row.custom_minimum_size.y = 74
		row.under = I18n.t("Popularidade da liga")
		row.side = Publico.palavra(known)
		row.level = known / 100.0
		_rows.add_child(row)
	if not p.nights.is_empty():
		_rows.add_child(UIKit.gap(6))
		_rows.add_child(_posters(w, p))
	var past: Array = p.past.get("ult", [])
	if not past.is_empty():
		_head(I18n.t("O que a casa viveu aqui"))
		for r: Array in past.slice(0, LUTAS):
			var row := _fight(w, r)
			if row != null:
				_rows.add_child(row)
	if not p.gyms.is_empty():
		_head(I18n.t("Academias"))
		for t: Team in p.gyms.slice(0, CASAS):
			_rows.add_child(_gym(w, t))


## O país e, quando há história, o que a cidade sente pela casa.
static func _line(w: GameWorld, p: WorldPlaces.Place) -> String:
	var land := DataDB.nation_name(p.nation)
	if p.home:
		return I18n.t("%s. Aqui é a sua casa.") % land
	var feel := Memoria.frase_cidade(w, p.key())
	# No presidente o país já vem na linha de baixo, com a popularidade da liga.
	if w.is_president():
		return feel
	return land if feel == "" else "%s. %s" % [land, feel]


func _say(words: String, px: int) -> Label:
	var l := UIKit.label(words, "Body", true)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.add_theme_font_size_override(&"font_size", px)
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


func _posters(w: GameWorld, p: WorldPlaces.Place) -> Control:
	var v := UIKit.vbox(0)
	var strip := HubKit._strip(v)
	var list: Array = p.mine.duplicate()
	for ev in p.nights:
		if ev not in list:
			list.append(ev)
	for ev: FightEvent in list.slice(0, NOITES):
		var b := star(w, ev)
		if b == null:
			continue
		var poster := FightPoster.of_bout(w, b, ev, true).open(UIManager.push.bind("event", {"id": ev.id}))
		poster.custom_minimum_size = Vector2(186, 250)
		strip.add_child(poster)
	# Uma noite só: o cartaz dela ganha o lugar dos outros.
	if strip.get_child_count() == 1:
		(strip.get_child(0) as Control).custom_minimum_size = Vector2(270, 350)
	return v


## A luta que vende a noite; na noite com gente da casa, a dela.
static func star(w: GameWorld, ev: FightEvent, fought := false) -> Bout:
	for bid: int in ev.bouts:
		var b := w.bout(bid)
		if b != null and (b.status == "marcada" or (fought and b.status == "feita")) and (w.is_user_fighter(w.fighter(b.a)) or w.is_user_fighter(w.fighter(b.b))):
			return b
	var b := Circuit.spotlight(w, ev)
	return b if b != null and w.fighter(b.a) != null and w.fighter(b.b) != null else null


## [semana, atleta, rival, resultado, método, round]
func _fight(w: GameWorld, r: Array) -> Control:
	var f := w.fighter(int(r[1]))
	if f == null:
		return null
	var o := w.fighter(int(r[2]))
	var row := PaperRow.of(w, f, UIManager.push.bind("fighter", {"id": f.id}))
	row.custom_minimum_size.y = 74
	row.under = "%s, %s" % [_how(String(r[3]), String(r[4]), int(r[5])), GameWorld.week_short(int(r[0]))]
	row.side = I18n.t("x %s") % (o.short_name() if o != null else "?")
	row.mine = false
	return row


static func _how(res: String, method: String, rnd: int) -> String:
	var how: String = {"KO": I18n.t("nocaute"), "TKO": I18n.t("nocaute"), "FIN": I18n.t("finalização"), "DEC": I18n.t("decisão")}.get(method, method)
	if res == "V":
		return I18n.t("Venceu por %s") % how if method == "DEC" else I18n.t("Venceu por %s no round %d") % [how, rnd]
	if res == "D":
		return I18n.t("Perdeu por %s") % how if method == "DEC" else I18n.t("Perdeu por %s no round %d") % [how, rnd]
	return I18n.t("Empate") if res == "E" else I18n.t("Sem resultado")


func _gym(w: GameWorld, t: Team) -> Control:
	var best: Fighter = null
	var n := 0
	for f: Fighter in w.team_fighters(t.id):
		n += 1
		if best == null or f.level() > best.level():
			best = f
	var row := PaperRow.of(w, best, UIManager.push.bind("academias", {"gym": t.name}))
	row.custom_minimum_size.y = 74
	row.title = t.name
	row.under = I18n.t("%s e mais %d") % [best.short_name(), n - 1] if n > 1 else best.short_name()
	var feel := Memoria.frase_academia(w, t.id)
	if feel != "":
		row.under = feel
		row.loud = true
	return row
