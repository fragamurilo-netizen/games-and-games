extends RefCounted
const Impact := preload("res://scripts/systems/career_impact.gd")


static func _own(w: GameWorld,b: Bout) -> bool:
	return w.is_user_fighter(w.fighter(b.a)) or w.is_user_fighter(w.fighter(b.b))


static func openable(w: GameWorld,ev: FightEvent,b: Bout) -> bool:
	return Impact.applies(w,ev,b) and b.event_id == ev.id and ev.bouts.has(b.id) and b.status == "marcada" \
		and b.week == w.week and ev.week == w.week and not ev.done and not ev.closed \
		and (FightWeek.pending(w,ev).is_empty() if w.is_president() else not FightWeek.has_incident(w,b.id))


static func spotlight(w: GameWorld,ev: FightEvent,focus := -1) -> Bout:
	var chosen := w.bout(focus)
	if Impact.applies(w,ev,chosen) and chosen.event_id == ev.id and ev.bouts.has(chosen.id) and chosen.status in ["marcada","feita"]:
		return chosen
	var selected: Bout
	for b: Bout in Card.bouts(w,ev):
		if not Impact.applies(w,ev,b) or b.status == "cancelada":
			continue
		if selected == null or (not w.is_president() and b.status == "marcada" and selected.status != "marcada"):
			selected = b
	return selected


static func _push(key: String,p: Dictionary) -> void:
	UIManager.close_all_modals()
	UIManager.push(key,p)


static func prepare(w: GameWorld,ev: FightEvent,b: Bout) -> void:
	if not openable(w,ev,b):
		return
	if w.is_president():
		_push("night", {"id":ev.id,"bout":b.id})
	else:
		_push("fight_plan",{"bout":b.id,"return_to_card":true})


## A luta acompanhada, depois de feita: o que ela mexeu no ranking e quem ficou na frente da fila.
static func featured(w: GameWorld,ev: FightEvent,b: Bout) -> Control:
	if not Impact.applies(w,ev,b) or b.status != "feita" or w.fighter(b.a) == null or w.fighter(b.b) == null:
		return null
	var card := UIKit.vbox(UITokens.S1)
	card.add_child(UIKit.label("%s vs %s" % [w.fighter(b.a).short_name(),w.fighter(b.b).short_name()],"Section",true))
	card.add_child(UIKit.label(result_line(w,b),"Small",true))
	card.add_child(impact_rows(w,b))
	var next := defense_line(w,b)
	if next != null:
		card.add_child(next)
	return card


## Antes → depois no ranking de cada um, com a setinha (a mesma das linhas de resultado).
static func impact_rows(w: GameWorld,b: Bout) -> VBoxContainer:
	var v := UIKit.vbox(4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for id: int in [b.a,b.b]:
		var f := w.fighter(id)
		if f == null:
			continue
		var m := AthleteKit.bout_shift(w,b,id)
		var row := UIKit.hbox(8)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var n := UIKit.label(f.short_name(),"Body")
		n.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.add_child(n)
		if String(m["kind"]) != "":
			var pos := UIKit.label("%s → %s" % [_pos_text(int(m["before"]),f),_pos_text(int(m["after"]),f)],"Small")
			pos.add_theme_color_override(&"font_color",UIColors.MUTED)
			row.add_child(pos)
			var tag := AthleteKit.bout_move_tag(w,b,id)
			if tag != null:
				tag.custom_minimum_size.x = 44
				tag.alignment = BoxContainer.ALIGNMENT_END
				row.add_child(tag)
		else:
			var cur := UIKit.label(w.rank_text(f),"Small")
			cur.add_theme_color_override(&"font_color",UIColors.MUTED)
			row.add_child(cur)
		v.add_child(UIKit.tap_row(row,_push.bind("fighter",{"id":f.id})))
	return v


static func _pos_text(r: int,f: Fighter) -> String:
	if r == 0:
		return I18n.t("Campeã" if f.is_female() else "Campeão")
	return "#%d" % r if r > 0 else I18n.t("Sem ranking")


## Quem fica na frente da fila pelo cinturão depois da luta (só o presidente, luta sem cinturão).
static func defense_line(w: GameWorld,b: Bout) -> Control:
	if not w.is_president() or b.status != "feita" or b.title or b.interim:
		return null
	var defense := Impact.next_defense(w,b.division)
	if defense.is_empty():
		return null
	var candidate := w.fighter(int(defense.candidate))
	if candidate == null:
		return null
	return ProgrammeLine.make(I18n.t("Próximo na fila do cinturão"), candidate.short_name(),
		_push.bind("org",{"div":b.division,"defense_candidate":candidate.id}))


static func result_line(w: GameWorld,b: Bout) -> String:
	if bool(b.result.get("overturned",false)):
		return I18n.t("Resultado anulado")
	if b.result.get("method","") in ["SR","NC"]:
		return I18n.t("Sem resultado")
	var win := w.fighter(int(b.result.get("winner_id",-1)))
	return I18n.t("Vitória de %s") % win.display_name() if win != null else I18n.t("Empate")
