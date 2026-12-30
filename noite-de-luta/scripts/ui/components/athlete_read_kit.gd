extends RefCounted
## Pontos fortes e pontos fracos lado a lado (4.22), iguais na ficha, antes da luta e nas consultas de
## fora da carreira.

const SIDES := [["Pontos fortes", "pros", "plus"], ["Pontos fracos", "cons", "minus"]]


## Os principais de cada lado (`count` 0 mostra todos).
static func columns(read: Dictionary, count := AthleteRead.SHOW, titles := true) -> Control:
	var pair := UIKit.hbox(UITokens.S3)
	pair.name = "StrongAndWeak"
	for side: Array in SIDES:
		var col := UIKit.vbox(UITokens.S2)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if titles:
			col.add_child(UIKit.label(String(side[0]), "Section"))
		var list: Array = read[side[1]]
		for it: Dictionary in AthleteRead.top(list, count) if count > 0 else list:
			col.add_child(_row(it, String(side[2])))
		pair.add_child(col)
	return pair


## A leitura inteira: os fortes e depois os fracos, área por área, uma linha para cada.
static func areas(read: Dictionary) -> Control:
	var box := UIKit.vbox(UITokens.S2)
	box.name = "FullRead"
	for side: Array in SIDES:
		box.add_child(UIKit.label(String(side[0]), "Section"))
		for a: Dictionary in AthleteRead.by_area(read):
			if (a[side[1]] as Array).is_empty():
				continue
			box.add_child(UIKit.label(String(a.name), "Caps"))
			for it: Dictionary in a[side[1]]:
				box.add_child(_line(it, String(side[2])))
	return box


static func _line(it: Dictionary, icon: String) -> Control:
	var h := UIKit.hbox(8)
	var mark := UIKit.icon_rect(icon, 22, UIColors.ink(UIColors.GREEN if icon == "plus" else UIColors.ORANGE))
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(mark)
	var l := UIKit.label(String(it.text), "", true)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_stretch_ratio = 1.15
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	if String(it.note) != "":
		var n := UIKit.label(String(it.note), "Meta", true)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(n)
	return h


## O cartão de antes da luta: o que ajuda e o que atrapalha `f` contra `o`.
static func duel(w: GameWorld, f: Fighter, o: Fighter, b: Bout = null) -> Control:
	var card := UIKit.card("Card", UITokens.S2)
	card.add_child(UIKit.label(I18n.t("%s contra %s") % [f.short_name(), o.short_name()], "Section", true))
	card.add_child(against(w, f, o, b))
	return UIKit.card_panel(card)


static func against(w: GameWorld, f: Fighter, o: Fighter, b: Bout = null) -> Control:
	var read := AthleteRead.versus(w, f, o, b)
	if read.pros.is_empty() and read.cons.is_empty():
		return UIKit.label("Luta parelha: ninguém leva vantagem clara.", "", true)
	return columns(read, 0)


## Uma luta vista de fora: o que favorece cada um, sem lado.
static func matchup(w: GameWorld, b: Bout) -> Control:
	var a := w.fighter(b.a)
	var z := w.fighter(b.b)
	var pair := UIKit.hbox(UITokens.S3)
	for it: Array in [[a, z], [z, a]]:
		var col := UIKit.vbox(UITokens.S2)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_child(UIKit.label(I18n.t("A favor de %s") % (it[0] as Fighter).short_name(), "Caps", true))
		var list: Array = AthleteRead.versus(w, it[0], it[1], b).pros
		if list.is_empty():
			col.add_child(UIKit.label("Nada claro", "Meta", true))
		for r: Dictionary in list.slice(0, 5):
			col.add_child(_row(r, "plus"))
		pair.add_child(col)
	return pair


static func _row(it: Dictionary, icon: String) -> Control:
	var h := UIKit.hbox(8)
	var mark := UIKit.icon_rect(icon, 22, UIColors.ink(UIColors.GREEN if icon == "plus" else UIColors.ORANGE))
	var hold := UIKit.margin(mark, 0, 8, 0, 0)
	hold.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(hold)
	var v := UIKit.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(UIKit.label(String(it.text), "", true))
	if String(it.note) != "":
		v.add_child(UIKit.label(String(it.note), "Meta", true))
	h.add_child(v)
	return h
