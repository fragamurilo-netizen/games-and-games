extends RefCounted
## Uma só divisão do card para a página pública e a montagem pelo presidente.
## A aba escolhida pertence à tela. A ordem da simulação continua da primeira
## preliminar à luta principal, inclusive quando a página é aberta após a noite.


static func agenda_link(c: VBoxContainer, w: GameWorld, ev: FightEvent) -> void:
	# Datas e sedes de abertura vêm da publicação. Lutas negociadas e resultados
	# da carreira são independentes do card de referência.
	if not Broadcast.announced(w, ev) or ev.week > 6:
		return
	var day := GameWorld.date_of(ev.week, 5)
	var iso := "%04d-%02d-%02d" % [day.year,day.month,day.day]
	c.add_child(UIKit.menu_row("list", I18n.t("Agenda do UFC real"), I18n.t("Ver confrontos anunciados para esta data"), UIManager.push.bind("ufc_roster", {"date":iso})))


static func tabs(groups: Dictionary, params: Dictionary, details: String, refresh: Callable) -> Control:
	var items: Array = []
	for row: Array in [["main", "Principal"], ["prelim", "Preliminares"], ["early", "Iniciais"]]:
		if row[0] == "main" or not groups[row[0]].is_empty():
			items.append(row)
	items.append(["info", details])
	var key := String(params.get("ufc_tab", "main"))
	if key != "info" and groups.get(key, []).is_empty():
		key = "main"
	params["ufc_tab"] = key
	return UIKit.tabs(items, key, func(k: String):
		if k != key:
			params["ufc_tab"] = k
			refresh.call())


static func fights(w: GameWorld, ev: FightEvent, key: String, group: Array, cb: Callable) -> Control:
	var box := UIKit.vbox(UITokens.S2)
	var summary := Fmt.plural(group.size(), "luta", "lutas")
	if not ev.done:
		summary += "   ·   %dh (%s)" % [Broadcast.block_hour(ev, key, w), Broadcast.time_zone(w, ev)]
	if w.plays_ufc() and not ev.done:
		summary += "   ·   %d/%d no evento" % [Card.bouts(w, ev).size(), ev.slots]
	box.add_child(UIKit.label(summary, "Meta", true))
	for i in group.size():
		var b: Bout = group[i]
		var slot := Card.air_slot(w, ev, b)
		var title := ""
		if slot in ["principal", "co"] or (slot == "card" and i == 2):
			title = Card.slot_name(slot)
		elif i == 0:
			title = "Destaque das preliminares" if slot == "prelim" else "Preliminares iniciais"
		if b.interim:
			title += (" · " if title != "" else "") + I18n.t("Cinturão interino")
		if title != "":
			box.add_child(UIKit.section_header(title))
		box.add_child(RosterKit.bout_card(w, b, cb.bind(b), Hype.bout_value(w, b) if b.status == "marcada" else -1.0))
	return box
