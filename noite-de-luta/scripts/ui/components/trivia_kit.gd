extends RefCounted
## Curiosidades, recordes do atleta e o almanaque do elenco (4.22). As contas ficam em `Trivia`.

const FIRST := 3


## As curiosidades do atleta. Mostra três; `toggle` abre o resto. Nulo quando não há nenhuma.
static func card(w: GameWorld, f: Fighter, open: bool, toggle: Callable) -> Control:
	var facts := Trivia.of(w, f)
	if facts.is_empty():
		return null
	var box := UIKit.card("Card", UITokens.S2)
	box.add_child(UIKit.label("Curiosidades", "Section"))
	for i in facts.size() if open else mini(FIRST, facts.size()):
		if i > 0:
			box.add_child(UIKit.separator())
		box.add_child(UIKit.label(String(facts[i].t), "", true))
	if facts.size() > FIRST:
		box.add_child(_more(open, toggle))
	return UIKit.card_panel(box)


static func _more(open: bool, toggle: Callable) -> Button:
	var b := UIKit.button("Menos" if open else "Mais", "TextButton", toggle)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return b


## Os recordes da carreira dele e os lugares no livro de recordes da liga.
static func records(w: GameWorld, f: Fighter) -> Control:
	var places := Trivia.book(w, f)
	var own := Trivia.personal(w, f)
	if places.is_empty() and own.is_empty():
		return null
	var box := UIKit.card("Card", UITokens.S1)
	box.add_child(UIKit.label("Recordes", "Section"))
	for r: Dictionary in places:
		box.add_child(UIKit.tap_row(_line(String(r.title), I18n.t("%dº na história do UFC") % (int(r.pos) + 1), String(r.text), UIColors.GOLD), UIManager.push.bind("legacy", {"tab": "recordes"})))
	for r: Array in own:
		box.add_child(_line(String(r[0]), String(r[2]), String(r[1])))
	return UIKit.card_panel(box)


static func _line(title: String, note: String, value: String, tint := UIColors.TEXT) -> Control:
	var h := UIKit.hbox(8)
	h.custom_minimum_size.y = 52
	var v := UIKit.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.add_child(UIKit.label(title, "", true))
	if note != "":
		v.add_child(UIKit.label(note, "Meta", true))
	h.add_child(v)
	var n := UIKit.colored(value, tint, "H3")
	n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(n)
	return h


## O almanaque: um cartão por recorde do elenco, com três nomes que abrem a ficha.
static func almanac(w: GameWorld) -> Array:
	var out: Array = []
	for it: Array in Trivia.crowd(w):
		var card := UIKit.card("Card", UITokens.S1)
		card.add_child(UIKit.label(String(it[0]), "Section", true))
		card.add_child(UIKit.label(String(it[1]) if it[0] == "" or not String(it[1]).is_valid_int() else Fmt.plural(int(it[1]), "atleta", "atletas"), "H2", true))
		for f: Fighter in (it[2] as Array).slice(0, 3):
			card.add_child(FightKit.fighter_row(w, f, UIManager.push.bind("fighter", {"id": f.id}), "%s · %s" % [Matchmaker.division_short(f.division), f.record_text()]))
		if (it[2] as Array).size() > 3:
			card.add_child(UIKit.label(I18n.t("e mais %d") % ((it[2] as Array).size() - 3), "Muted"))
		out.append(UIKit.card_panel(card))
	for it: Dictionary in Trivia.almanac(w):
		var card := UIKit.card("Card", UITokens.S1)
		card.add_child(UIKit.label(String(it.title), "Section", true))
		for r: Dictionary in it.rows:
			var f: Fighter = r.f
			card.add_child(FightKit.fighter_row(w, f, UIManager.push.bind("fighter", {"id": f.id}), "%s · %s" % [Matchmaker.division_short(f.division), f.record_text()], Color(0, 0, 0, 0), String(r.value)))
		out.append(UIKit.card_panel(card))
	return out
