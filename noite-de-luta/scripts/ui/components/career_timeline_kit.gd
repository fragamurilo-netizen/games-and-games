class_name CareerTimelineKit
extends RefCounted
## A tela da linha do tempo: a carreira numa faixa de barras (`CareerStrip`), o filtro e um bloco por
## ano com tudo o que aconteceu nele. Os acontecimentos vêm de `CareerTimeline`.

const FILTERS := [["destaques", "Destaques"], ["lutas", "Lutas"], ["vida", "Vida"], ["tudo", "Tudo"]]
const NAMES := {"luta": "Luta", "amador": "Amador", "marca": "Marca", "vida": "Vida", "equipe": "Equipe", "peso": "Categoria", "lesao": "Lesão", "fase": "Fase", "premio": "Prêmio", "doping": "Antidoping",
	"marco": "Marco", "fim": "Fim da carreira"}


## `state` = {filter, old}: o filtro e se a lista começa do mais antigo.
static func build(w: GameWorld, f: Fighter, c: Container, state: Dictionary, redraw: Callable) -> void:
	var log := CareerLog.of(w, f)
	var top := UIKit.card("Card", UITokens.S2)
	top.add_child(UIKit.label("A carreira numa faixa", "Section"))
	if (log.rows as Array).is_empty():
		top.add_child(UIKit.label("Ainda não lutou como profissional.", "Muted", true))
	else:
		_strip(w, f, log, top)
	c.add_child(UIKit.card_panel(top))

	var bar := UIKit.vbox(UITokens.S1)
	bar.name = "TimelineFilter"
	bar.add_child(UIKit.segment(FILTERS, String(state.get("filter", "destaques")), func(k: String) -> void:
		state["filter"] = k
		redraw.call()))
	var years := CareerTimeline.years(w, f, String(state.get("filter", "destaques")))
	var old := bool(state.get("old", false))
	if years.size() > 1:
		var turn := UIKit.button("Começar pelo mais novo" if old else "Começar pelo mais antigo", "TextButton", func() -> void:
			state["old"] = not old
			redraw.call())
		turn.name = "TimelineOrder"
		turn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		bar.add_child(turn)
	c.add_child(bar)
	if years.is_empty():
		c.add_child(UIKit.label("Nada por aqui ainda." if String(state.get("filter", "")) != "destaques" else "A carreira ainda está no começo.", "Muted", true))
	if not old:
		years.reverse()
	for y: Dictionary in years:
		c.add_child(_year(w, f, y, not old))


static func _strip(w: GameWorld, f: Fighter, log: Dictionary, card: Container) -> void:
	var strip := CareerStrip.new()
	strip.setup(log.rows)
	card.add_child(strip)
	card.add_child(_legend())
	# A luta escolhida na faixa aparece embaixo, sem remontar a tela.
	var slot := UIKit.vbox(0)
	slot.name = "StripPick"
	slot.add_child(UIKit.label("Toque numa barra para ver a luta.", "Small", true))
	card.add_child(slot)
	var prose := BioProse.new(w, f)
	strip.picked.connect(func(r: Dictionary) -> void:
		for ch in slot.get_children():
			slot.remove_child(ch)
			ch.queue_free()
		slot.add_child(BiographyKit.fight_row(w, f, r, Biography.tag_of(r, w.league_short()), prose.fight(r))))


static func _legend() -> Control:
	var h := UIKit.flow(UITokens.S3)
	for it: Array in [["up", "vitória"], ["down", "derrota"], ["half", "decisão"], ["belt", "valia cinturão"]]:
		var one := UIKit.hbox(6)
		var mk := Mark.new()
		mk.kind = it[0]
		mk.custom_minimum_size = Vector2(18, 24)
		mk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		one.add_child(mk)
		one.add_child(UIKit.label(String(it[1]), "Small"))
		h.add_child(one)
	return h


static func _year(w: GameWorld, f: Fighter, y: Dictionary, newest: bool) -> Control:
	var card := UIKit.card("Card", UITokens.S2)
	card.name = "Year%d" % int(y.year)
	var head := UIKit.hbox(UITokens.S2)
	var n := BiographyKit.prose(str(int(y.year)), "Big", false)
	head.add_child(n)
	var note := PackedStringArray()
	if int(y.age) > 0:
		note.append("%d anos" % int(y.age))
	if String(y.rec) != "":
		note.append(String(y.rec))
	var side := BiographyKit.prose(" · ".join(note), "Small", false)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	side.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	head.add_child(side)
	card.add_child(head)
	var list: Array = (y.items as Array).duplicate()
	if newest:
		list.reverse()
	for it: Dictionary in list:
		card.add_child(_item(w, f, it))
	return UIKit.card_panel(card)


static func _item(w: GameWorld, f: Fighter, it: Dictionary) -> Control:
	var v := UIKit.vbox(2)
	var top := UIKit.hbox(UITokens.S2)
	var when := BiographyKit.prose(_day(it.date), "Caps", false)
	when.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(when)
	var row: Dictionary = it.row
	if it.kind == "luta":
		top.add_child(AthleteKit.result_square(String(row.res), 28))
	else:
		top.add_child(UIKit.label(String(NAMES.get(String(it.kind), "")), "Caps"))
	v.add_child(top)
	v.add_child(BiographyKit.prose(String(it.title), "H3" if bool(it.big) else "Body"))
	if String(it.text) != "":
		v.add_child(BiographyKit.prose(String(it.text), "" if bool(it.big) else "Small"))
	var box := BiographyKit.barred(v, String(it.tone))
	return BiographyKit.still(box) if row.is_empty() else BiographyKit.tap(w, f, row, box)


static func _day(d: Dictionary) -> String:
	return "%d %s" % [int(d.day), ["jan", "fev", "mar", "abr", "mai", "jun", "jul", "ago", "set", "out", "nov", "dez"][int(d.month) - 1]]


## As marcas da legenda, iguais às da faixa.
class Mark:
	extends Control
	var kind := ""

	func _draw() -> void:
		var mid := size.y * 0.5
		match kind:
			"up":
				draw_rect(Rect2(4, 1, 9, mid - 1), UIColors.GREEN)
			"down":
				draw_rect(Rect2(4, mid, 9, mid - 1), UIColors.RED)
			"half":
				draw_rect(Rect2(4, mid * 0.5, 9, mid * 0.5), UIColors.DIM)
			"belt":
				var c := size * 0.5
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -7), c + Vector2(7, 0), c + Vector2(0, 7), c + Vector2(-7, 0)]), ChampBelt.GOLD)
		if kind != "belt":
			draw_line(Vector2(0, mid), Vector2(size.x, mid), UIColors.LINE, 1.0)
