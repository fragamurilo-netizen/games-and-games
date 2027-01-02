extends RefCounted
const Journal := preload("res://scripts/systems/card_journal.gd")


static func _next(ev: FightEvent, bout_id: int) -> void:
	UIManager.push("event", {"id":ev.id,"bout":bout_id,"diary":true})


static func _entry(w: GameWorld, ev: FightEvent, entry: Dictionary) -> Control:
	var names := String(entry.get("names",""))
	var kind := String(entry.get("kind",""))
	var title := String({"cancelada":"Luta cancelada","substituta":"Atleta substituído","combinado":"Peso combinado","remarcada":"Luta remarcada","anulada":"Resultado anulado",
		"compromisso":"Compromisso assinado","compromisso_cumprido":"Compromisso cumprido",
		"compromisso_quebrado":"Compromisso rompido","compromisso_mudou":"Compromisso não cumprido"}.get(kind,"Atualização"))
	var box := UIKit.vbox(UITokens.S1)
	box.add_child(UIKit.label(I18n.t(title), "H3", true))
	if names != "":
		box.add_child(UIKit.label(names,"Small",true))
	box.add_child(UIKit.label(String(entry.get("cause","")), "Small", true))
	if entry.has("cost"):
		var amount := float(entry.cost)
		var detail := I18n.t("Pago pela organização: %s") % Fmt.money(amount) if amount > 0.0 else I18n.t("Sem pagamento da organização.")
		box.add_child(UIKit.label(detail,"Small",true))
	if bool(entry.get("belt_removed",false)):
		box.add_child(UIKit.label("O confronto deixou de valer cinturão.", "Small", true))
	var b := w.bout(int(entry.get("bout_next",entry.get("bout",-1))))
	var target := w.event(int(entry.get("event_next",ev.id)))
	var active := target != null and b != null and b.status in ["marcada","feita"] and b.event_id == target.id and target.bouts.has(b.id)
	if active and int(entry.get("event_next",-1)) >= 0 and target.id != ev.id:
		box.add_child(UIKit.menu_row("clock","Abrir luta remarcada","%s · %s" % [target.name,GameWorld.fight_date_text(target.week)], _next.bind(target,b.id)))
	elif active and kind in ["substituta","combinado","remarcada","compromisso"]:
		box.add_child(UIKit.label(I18n.t("O confronto segue no card de %s.") % GameWorld.fight_date_text(ev.week, true, ev.weekday()), "Small", true))
	elif kind == "cancelada":
		if entry.has("date_next"):
			box.add_child(UIKit.label(I18n.t("Houve nova marcação em %s. Consulte os resultados se a noite já ocorreu.") % GameWorld.fight_date_text(int(entry.date_next)), "Small", true))
		else:
			box.add_child(UIKit.label("Sem nova data confirmada. Acompanhe a agenda.", "Small", true))
	elif kind == "anulada":
		box.add_child(UIKit.label("Consulte a classificação atual, sem tratar a anulação como vitória.", "Small", true))
	return box


## A linha do programa que abre o diário da noite. Nula quando nada mudou no card.
static func line(w: GameWorld, ev: FightEvent, can_go_to_night := true) -> Control:
	var waiting := FightWeek.pending(w, ev).size()
	var moved := Journal.rows(ev).size()
	if waiting + moved == 0:
		return null
	var word := Fmt.plural(waiting, "pendência", "pendências") if waiting > 0 else Fmt.plural(moved, "mudança", "mudanças")
	return ProgrammeLine.make(I18n.t("Diário do Card"), word, show.bind(w, ev, can_go_to_night), UIColors.ORANGE if waiting > 0 else Color(0, 0, 0, 0))


static func show(w: GameWorld, ev: FightEvent, can_go_to_night := true) -> void:
	var v := section(w, ev, true, Callable(), can_go_to_night)
	if v == null:
		return
	v.custom_minimum_size.x = 560
	UIManager.show_modal(v, true)


static func section(w: GameWorld, ev: FightEvent, expanded: bool, toggle: Callable, can_go_to_night := true) -> Control:
	var pending := FightWeek.pending(w,ev)
	var recent := Journal.rows(ev)
	if pending.is_empty() and recent.is_empty():
		return null
	var panel := UIKit.vbox(UITokens.S2)
	if toggle.is_valid():
		panel.add_child(UIKit.button("Diário do Card", "GhostButton", toggle))
	else:
		panel.add_child(UIKit.label(I18n.t("Diário do Card"), "Title"))
	if not pending.is_empty():
		panel.add_child(UIKit.label(Fmt.plural(pending.size(), "pendência no card", "pendências no card"), "H3", true))
		for i: Dictionary in pending.slice(0, 3 if expanded else 1):
			if w.fighter(int(i.get("fighter",-1))) != null and w.fighter(int(i.get("opp",-1))) != null:
				panel.add_child(UIKit.label(FightWeek.incident_title(w,i), "Small", true))
				if expanded:
					panel.add_child(UIKit.label(FightWeek.incident_text(w,i), "Small", true))
		if w.is_president() and ev.tier == 2 and not ev.closed and not ev.done and ev.week == w.week and can_go_to_night:
			panel.add_child(UIKit.button("Resolver pendências", "InkButton",UIManager.push.bind("night",{"id":ev.id,"diary":true})))
		elif ev.week > w.week:
			panel.add_child(UIKit.label("Acompanhe a análise de disponibilidade e volte ao card na semana do evento.", "Small", true))
	if expanded:
		var entries := recent.duplicate()
		entries.reverse()
		for entry: Dictionary in entries:
			panel.add_child(_entry(w,ev,entry))
	elif not recent.is_empty():
		panel.add_child(UIKit.label(Fmt.plural(recent.size(),"mudança registrada","mudanças registradas"), "Small", true))
	return panel
