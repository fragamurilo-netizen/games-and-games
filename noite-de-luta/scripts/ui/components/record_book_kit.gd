class_name RecordBookKit
extends RefCounted
## O livro de recordes do UFC (3.48) e qualquer mural no mesmo formato (os recordes de outro mundo, as curiosidades do
## elenco): cada recorde é uma linha, com o dono e a marca; tocar abre a lista inteira dele. Os números vêm de
## `RecordBook`. Uma entrada é {title, note, rows, loose}, e cada linha {fid, name, text, under, changed, place}.

const ArchiveRoutes := preload("res://scripts/ui/components/archive_routes.gd")
const Entries := preload("res://scripts/ui/components/progressive_roster.gd")


static func book(screen: BaseScreen, c: VBoxContainer, w: GameWorld, active: bool, on_filter: Callable) -> void:
	var tools := OptionList.new()
	if w != null:
		tools.add(OptionRow.pick(I18n.t("Mostrar"), [[false, I18n.t("Todos os tempos")], [true, I18n.t("Só quem está na ativa")]], active, on_filter))
		var log: Array = (w.records.get("log", []) as Array).duplicate()
		log.reverse()
		if not log.is_empty():
			tools.add(OptionRow.go(I18n.t("Quebrados nesta carreira"), _breaks.bind(w, log), "", str(log.size())))
	c.add_child(tools)
	var entries: Array = []
	for it: Dictionary in RecordBook.board(w, active):
		var d: Dictionary = it.def
		var note := String(d.get("nota", ""))
		if MirrorWorld.is_mirror(w):
			note = MirrorWorld.mask(note)
		if not bool(d.get("confirmado", true)):
			note = (note + " " + I18n.t("A conferir.")).strip_edges()
		entries.append({"title": String(d.get("titulo", "")), "note": note, "rows": (it.rows as Array).map(_line_of.bind(w, d))})
	board(screen, entries)
	if not MirrorWorld.ready():
		screen.content().add_child(UIKit.label(I18n.t("Livro oficial do %s de %s.") % [Promotions.top_short(), RecordBook.stamp()] + " " + I18n.t("Fontes: statleaders.ufc.com e a lista de recordes da Wikipedia."), "Muted", true))


static func row_of(f: Fighter, value: String) -> Dictionary:
	return {"fid": f.id, "name": f.display_name(), "text": value, "under": "%s, %s" % [Matchmaker.division_short(f.division), I18n.t("aposentado") if f.retired else f.record_text()], "changed": ""}


## As linhas de um recorde, da marca do livro para a da carreira.
static func _line_of(r: Dictionary, w: GameWorld, d: Dictionary) -> Dictionary:
	var f: Fighter = w.fighter(int(r.fid)) if w != null and int(r.fid) >= 0 else null
	var parts: PackedStringArray = []
	if f != null:
		parts.append(Matchmaker.division_short(f.division))
		parts.append(I18n.t("aposentado") if f.retired else I18n.t("na ativa"))
	if String(r.get("event", "")) != "":
		parts.append(String(r.event))
	var change := ""
	if bool(r.get("changed", false)):
		change = I18n.t("Nesta carreira") if RecordBook.lower_wins(d) else I18n.t("+%d nesta carreira") % (int(r.value) - int(r.get("start", 0)))
	return {"fid": int(r.fid), "name": String(r.name), "text": String(r.text), "under": ", ".join(parts), "changed": change, "value": int(r.value)}


## O mural: uma linha por recorde. Deitado e no computador, a lista inteira do que está em foco fica ao lado.
static func board(screen: BaseScreen, entries: Array) -> void:
	var full := entries.filter(func(e: Dictionary) -> bool: return not (e.rows as Array).is_empty())
	if full.is_empty():
		screen.content().add_child(HubKit.idle(I18n.t("Ninguém nesta lista"), "noite"))
		return
	var w := screen.world()
	var page := screen.content()
	if UILayout.side_by_side():
		page = screen.beside(table(w, full[0]), 0.9)
	var list := Entries.new()
	page.add_child(PaperSheet.of(list))
	list.start(screen.scroll(), UIKit.vbox(0), full.size(), func(into: Container, i: int):
		var e: Dictionary = full[i]
		var first: Dictionary = e.rows[0]
		var row := _row(w, first, func(): UIManager.open_sheet(func() -> Control: return table(w, e)))
		row.under = first.changed if String(first.changed) != "" else String(first.name)
		row.loud = String(first.changed) != ""
		row.title = I18n.t(String(e.title))
		row.side = String(e.get("top", first.text))
		row.accessibility_name = "%s: %s" % [row.title, first.name]
		if screen.look != null:
			screen.look.follow(row, str(i), func() -> Control: return table(w, e))
		into.add_child(row), int(screen.get_meta(&"scroll_y", 0)))


static func _row(w: GameWorld, r: Dictionary, go: Callable) -> PaperRow:
	var f: Fighter = w.fighter(int(r.fid)) if w != null and int(r.fid) >= 0 else null
	return PaperRow.of(w, f, go) if f != null else PaperRow.plain(String(r.name), go)


## Um recorde inteiro, na folha.
static func table(w: GameWorld, e: Dictionary) -> Control:
	var rows: Array = []
	var values: Array = (e.rows as Array).map(func(r: Dictionary) -> String: return String(r.text))
	for i in (e.rows as Array).size():
		var r: Dictionary = e.rows[i]
		var on_sheet := not UILayout.side_by_side()
		var row := _row(w, r, func():
			if on_sheet:
				UIManager.close_modal()
			if w != null and w.fighter(int(r.fid)) != null:
				UIManager.push("fighter", {"id": int(r.fid)})
			else:
				ArchiveRoutes.named(r.name, "%s, %s" % [I18n.t(String(e.title)), r.text]))
		row.title = String(r.name)
		if not bool(e.get("loose", false)):
			row.lead = str(values.find(String(r.text)) + 1)
		row.under = String(r.changed) if String(r.changed) != "" else String(r.under)
		row.loud = String(r.changed) != ""
		row.side = String(r.text)
		rows.append(row)
	var v := UIKit.vbox(UITokens.S2)
	v.add_child(PaperSheet.list(I18n.t(String(e.title)), rows))
	if String(e.get("note", "")) != "":
		v.add_child(UIKit.label(String(e.note), "Small", true))
	return v


## As quebras desta carreira, da mais nova para a mais velha.
static func _breaks(w: GameWorld, log: Array) -> void:
	UIManager.open_sheet(func() -> Control:
		return PaperSheet.list(I18n.t("Quebrados nesta carreira"), log.slice(0, 30).map(func(e: Dictionary) -> Control:
			var f := w.fighter(int(e.get("fid", -1)))
			var d := RecordBook.def_of(String(e.get("id", "")))
			var go := func():
				UIManager.close_modal()
				if f != null:
					UIManager.push("fighter", {"id": f.id})
				else:
					ArchiveRoutes.named(e.get("name", ""), String(d.get("titulo", "")))
			var row := PaperRow.of(w, f, go) if f != null else PaperRow.plain(String(e.get("name", "")), go)
			row.under = String(d.get("titulo", ""))
			row.side = RecordBook.value_text(d, int(e.get("v", 0)))
			row.low = GameWorld.fight_date_text(int(e.get("week", 0)), false)
			return row)))
