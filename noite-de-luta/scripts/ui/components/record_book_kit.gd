class_name RecordBookKit
extends RefCounted
const ArchiveRoutes := preload("res://scripts/ui/components/archive_routes.gd")
## Telas do livro de recordes do UFC (3.48): a aba Recordes do Legado no Mundo real e o livro
## aberto pelo Editor do Mundo Real, sem carreira. Os números vêm de `RecordBook`.


## Monta o livro em `c`: aviso de onde vem, filtro (com carreira), quebras da carreira e um
## cartão por recorde. `active` mostra só quem está na ativa no jogo. Devolve os cartões, para a
## tela pôr em colunas.
static func build(c: VBoxContainer, w: GameWorld, active: bool, on_filter: Callable) -> Array:
	var org := Promotions.top_short()
	var intro := "Começa no livro oficial do %s de %s." % [org, RecordBook.stamp()]
	intro += " Muda com as lutas desta carreira." if w != null else " Numa carreira do Mundo real, muda a cada luta."
	if MirrorWorld.is_mirror(w):
		intro = I18n.t("Os recordes acompanham os resultados da sua carreira.")
	c.add_child(UIKit.label(intro, "Small", true))
	if w != null:
		c.add_child(UIKit.segment([["todos", "Todos"], ["ativa", "Na ativa"]], "ativa" if active else "todos", on_filter))
		_breaks(c, w)
	var cards: Array = []
	for it: Dictionary in RecordBook.board(w, active):
		var card := _card(w, it.def, it.rows, active)
		c.add_child(card)
		cards.append(card)
	return cards


## A linha das fontes, no fim da página (depois das colunas).
static func footnote(c: VBoxContainer) -> void:
	if MirrorWorld.ready():
		return
	c.add_child(UIKit.label("Fontes: livro oficial do UFC (statleaders.ufc.com) e, nas defesas seguidas e nas finalizações mais rápidas, a lista de recordes da Wikipedia. O que está \"a conferir\" não tem data de revisão na fonte.", "Muted", true))


## Põe os cartões em colunas quando a tela é larga (tablet, paisagem).
static func columns(screen: BaseScreen, c: VBoxContainer, cards: Array) -> void:
	if UILayout.columns_for(screen.content_width(), 2) <= 1:
		return
	for ch: Control in cards:
		c.remove_child(ch)
	UIKit.columns(c, cards, screen.content_width(), 2)


## As quebras de recorde desta carreira, da mais nova para a mais velha (três e o resto num botão).
static func _breaks(c: VBoxContainer, w: GameWorld) -> void:
	var log: Array = (w.records.get("log", []) as Array).duplicate()
	if log.is_empty():
		return
	log.reverse()
	c.add_child(UIKit.section_header("Quebrados nesta carreira"))
	var box := UIKit.vbox(2)
	c.add_child(box)
	var show := func(n: int) -> void:
		UIKit.clear(box)
		for e: Dictionary in log.slice(0, n):
			box.add_child(_break_row(w, e))
		if log.size() > n:
			box.add_child(UIKit.button("Ver todas as quebras (%d)" % log.size(), "GhostButton", func(): (box.get_meta(&"show") as Callable).call(log.size()), "down"))
	box.set_meta(&"show", show)
	show.call(3)


static func _break_row(w: GameWorld, e: Dictionary) -> Control:
	var d := RecordBook.def_of(String(e.get("id", "")))
	var when := GameWorld.date_of(int(e.get("week", 0)))
	var text := RecordBook.line(d, String(e.get("kind", "")), String(e.get("name", "")), int(e.get("v", 0)), String(e.get("prev", "")), int(e.get("old", 0)))
	var fid := int(e.get("fid", -1))
	var f := w.fighter(fid)
	var cb := UIManager.push.bind("fighter", {"id": fid}) if f != null else ArchiveRoutes.named.bind(e.get("name", ""), text)
	return UIKit.menu_row("trophy", Fmt.month_year(int(when["month"]), int(when["year"])), text, cb)


static func _card(w: GameWorld, d: Dictionary, rows: Array, active: bool) -> Control:
	var card := UIKit.card("Card", UITokens.S1)
	var head := UIKit.hbox(8)
	var t := UIKit.label(String(d.get("titulo", "")), "Section")
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.add_child(t)
	if not bool(d.get("confirmado", true)):
		head.add_child(UIKit.state_pill("A conferir", UIColors.ORANGE, 15))
	card.add_child(head)
	var note := String(d.get("nota", ""))
	if MirrorWorld.is_mirror(w):
		note = MirrorWorld.mask(note)
	if note != "":
		card.add_child(UIKit.label(note, "Muted", true))
	if rows.is_empty():
		card.add_child(UIKit.label("Ninguém na ativa nesta lista." if active else "Ninguém ainda.", "Muted"))
		return UIKit.card_panel(card)
	for i in rows.size():
		var r: Dictionary = rows[i]
		var place := i + 1
		while place > 1 and int((rows[place - 2] as Dictionary).value) == int(r.value):
			place -= 1
		if i == 0:
			card.add_child(_lead(w, d, r))
		else:
			card.add_child(_line(w, d, r, place))
	return UIKit.card_panel(card)


## O que muda com a carreira: "+2 nesta carreira" ou "Novo" (tempo).
static func _change(d: Dictionary, r: Dictionary) -> String:
	if not bool(r.get("changed", false)):
		return ""
	if RecordBook.lower_wins(d):
		return "Nesta carreira"
	return "+%d nesta carreira" % (int(r.value) - int(r.get("start", 0)))


static func _status(w: GameWorld, d: Dictionary, r: Dictionary) -> String:
	var f: Fighter = w.fighter(int(r.fid)) if w != null and int(r.fid) >= 0 else null
	var parts: PackedStringArray = []
	if f != null:
		parts.append("Aposentado" if f.retired else "Na ativa")
		parts.append(Matchmaker.division_short(f.division))
	elif w != null:
		parts.append("Fora desta carreira")
	if String(r.get("event", "")) != "":
		parts.append(String(r.event))
	return " · ".join(parts)


## O dono do recorde: retrato, nome e o número grande.
static func _lead(w: GameWorld, d: Dictionary, r: Dictionary) -> Control:
	var value := UIKit.label(String(r.text), "Stat")
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var f: Fighter = w.fighter(int(r.fid)) if w != null and int(r.fid) >= 0 else null
	var change := _change(d, r)
	var h := UIKit.hbox(UITokens.S2)
	h.custom_minimum_size.y = 84
	if f != null:
		h.add_child(FightKit.cutout(w, f, 84, false, 1.12))
	else:
		h.add_child(UIKit.icon_tile("trophy", 52, UIColors.GOLD))
	var tv := UIKit.vbox(2)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var top := UIKit.hbox(8)
	if f != null:
		var fl := UIKit.flag(f.nation, 26)
		fl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(fl)
	var n := UIKit.label(String(r.name), "Section")
	n.uppercase = true
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(n)
	tv.add_child(top)
	var sub := _status(w, d, r)
	if sub != "":
		var sl := UIKit.label(sub, "Small")
		sl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		tv.add_child(sl)
	if change != "":
		tv.add_child(UIKit.state_pill(change, UIColors.GREEN, 15))
	h.add_child(tv)
	value.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(value)
	if f != null:
		var fid := f.id
		return UIKit.tap_row(h, func(): UIManager.push("fighter", {"id": fid}))
	return UIKit.tap_row(h, ArchiveRoutes.named.bind(r.name, "%s · %s" % [d.titulo, r.text]))


## As outras posições: lugar, nome, mudança e número, numa linha.
static func _line(w: GameWorld, d: Dictionary, r: Dictionary, place: int) -> Control:
	var h := UIKit.hbox(10)
	h.custom_minimum_size.y = 48
	var p := UIKit.label(str(place), "Value")
	p.custom_minimum_size.x = 30
	p.add_theme_color_override(&"font_color", UIColors.MUTED)
	h.add_child(p)
	var tv := UIKit.vbox(0)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var n := UIKit.label(String(r.name), "H3")
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tv.add_child(n)
	var sub := _status(w, d, r)
	var change := _change(d, r)
	if change != "":
		sub = change + (" · " + sub if sub != "" else "")
	if sub != "":
		var s := UIKit.label(sub, "Meta")
		s.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if change != "":
			s.add_theme_color_override(&"font_color", UIColors.ink(UIColors.GREEN))
		tv.add_child(s)
	h.add_child(tv)
	var v := UIKit.label(String(r.text), "Value")
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(v)
	var fid := int(r.fid)
	if w != null and fid >= 0 and w.fighter(fid) != null:
		return UIKit.tap_row(h, func(): UIManager.push("fighter", {"id": fid}))
	return UIKit.tap_row(h, ArchiveRoutes.named.bind(r.name, "%s · %s" % [d.titulo, r.text]))
