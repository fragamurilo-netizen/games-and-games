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


static func open_live(w: GameWorld,ev: FightEvent,b: Bout) -> void:
	if openable(w,ev,b) and w.is_president():
		_push("fight",{"bout":b.id,"spectator":true,"return_to_card":true})


static func featured(w: GameWorld,ev: FightEvent,b: Bout,night := false) -> Control:
	if not Impact.applies(w,ev,b) or w.fighter(b.a) == null or w.fighter(b.b) == null:
		return null
	# 3.44 (pedido do dono): o presidente já tem a noite e o card com Assistir e Simular; o quadro
	# só aparece com a luta feita, e as consequências vêm abertas, sem toque.
	if w.is_president() and b.status != "feita":
		return null
	var card := UIKit.card("CardHighlight",UITokens.S1)
	card.add_child(UIKit.kicker("Confronto acompanhado"))
	card.add_child(UIKit.label("%s × %s" % [w.fighter(b.a).display_name(),w.fighter(b.b).display_name()],"H3",true))
	if b.status == "feita":
		card.add_child(UIKit.label(result_line(w,b),"Small",true))
		card.add_child(impact_rows(w,b))
		_next_defense(w,b,card)
	elif openable(w,ev,b):
		if night:
			card.add_child(UIKit.button("Assistir ao confronto","InkButton",open_live.bind(w,ev,b)))
		else:
			card.add_child(UIKit.button("Ir para a luta acompanhada" if w.is_president() else "Preparar a luta", "InkButton",prepare.bind(w,ev,b)))
	elif ev.week > w.week:
		card.add_child(UIKit.label(I18n.t("A luta abre na semana de %s.") % GameWorld.week_short(ev.week),"Small",true))
	elif FightWeek.has_incident(w,b.id):
		card.add_child(UIKit.label("Há uma pendência no Diário do Card.","Small",true))
	return UIKit.card_panel(card)


static func _label(pos: Array, f: Fighter) -> String:
	if bool(pos[1]):
		return I18n.t("Interina" if f.is_female() else "Interino")
	if int(pos[0]) == 0:
		return I18n.t("Campeã" if f.is_female() else "Campeão")
	return "#%d" % int(pos[0]) if int(pos[0]) > 0 else I18n.t("Sem ranking")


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
static func _next_defense(w: GameWorld,b: Bout,v: Control) -> void:
	if not w.is_president() or b.title or b.interim:
		return
	var defense := Impact.next_defense(w,b.division)
	if defense.is_empty():
		return
	var candidate := w.fighter(int(defense.candidate))
	if candidate == null:
		return
	v.add_child(UIKit.label(I18n.t("Próximo na fila pelo cinturão: %s") % candidate.display_name(),"Small",true))


static func result_line(w: GameWorld,b: Bout) -> String:
	if bool(b.result.get("overturned",false)):
		return I18n.t("Resultado anulado")
	if b.result.get("method","") in ["SR","NC"]:
		return I18n.t("Sem resultado")
	var win := w.fighter(int(b.result.get("winner_id",-1)))
	return I18n.t("Vitória de %s") % win.display_name() if win != null else I18n.t("Empate")


static func show(w: GameWorld, ev: FightEvent, b: Bout) -> void:
	if not Impact.applies(w,ev,b) or b.status != "feita":
		return
	UIManager.close_all_modals()
	var v := UIKit.vbox(UITokens.S2)
	v.custom_minimum_size.x = 520
	v.add_child(UIKit.kicker("%s · %s" % [RealOrgs.title_of(w, ev),GameWorld.fight_date_text(b.week)]))
	var caller := RealOrgs.announcer(w, ev)
	var heading := I18n.t("Resultado oficial · %s") % caller if caller != "" else I18n.t("Consequências da luta")
	v.add_child(UIKit.label(heading, "Section", true))
	v.add_child(UIKit.label(result_line(w,b),"Small",true))
	var snapshot: Dictionary = b.result.get("career_impact",{})
	var has_history := snapshot.has("before") and snapshot.has("after")
	v.add_child(UIKit.label("Antes → depois desta luta. As semanas seguintes podem mudar a ordem." if has_history else "Posição logo após esta luta não registrada. Este é o ranking atual.", "Small",true))
	for side in 2:
		var f := w.fighter(b.a if side == 0 else b.b)
		if f == null:
			continue
		var current := Impact.position(w,f.id,b.division)
		var line := I18n.t("Atual: %s") % _label(current,f)
		if has_history:
			line = "%s → %s" % [_label(snapshot.before[side],f),_label(snapshot.after[side],f)]
			if _label(snapshot.after[side],f) != _label(current,f):
				line += " · " + I18n.t("Atual: %s") % _label(current,f)
		v.add_child(FightKit.fighter_row(w, f, _push.bind("fighter",{"id":f.id}), line, UIColors.MUTED, "›"))
	v.add_child(UIKit.menu_row("belt","Ver classificação atual",Matchmaker.division_title(b.division),_push.bind("rankings",{"div":b.division})))
	if w.is_president():
		var defense := Impact.next_defense(w,b.division)
		if not defense.is_empty() and not b.title and not b.interim:
			var candidate := w.fighter(int(defense.candidate))
			var champion := w.fighter(int(defense.champ))
			var historical: Array = snapshot.get("defense",[])
			if historical.size() == 2 and int(historical[0]) != int(historical[1]):
				var then := w.fighter(int(historical[1]))
				if then != null:
					v.add_child(UIKit.label(I18n.t("Logo após a luta, %s assumiu a frente da fila.") % then.display_name(),"Small",true))
			var available := Impact.dates(w,champion,candidate,"title")
			var rationale := I18n.t("Prioridade pela eliminatória") if defense.priority else I18n.t("Primeiro elegível no ranking")
			v.add_child(UIKit.label("%s · %s" % [candidate.display_name(),rationale],"H3",true))
			if available.is_empty():
				v.add_child(UIKit.label("Sem data disponível para os dois. A negociação não foi iniciada.","Small",true))
			else:
				var slot: FightEvent = available[0]
				v.add_child(UIKit.label(I18n.t("Primeira data disponível: %s · %s.") % [GameWorld.fight_date_text(slot.week),slot.name],"Small",true))
			v.add_child(UIKit.menu_row("clock","Revisar próxima defesa",champion.display_name(),_push.bind("org",{"div":b.division,"defense_candidate":candidate.id})))
	else:
		for id: int in [b.a,b.b]:
			var athlete := w.fighter(id)
			if w.is_user_fighter(athlete):
				v.add_child(UIKit.menu_row("clock","Ver situação do atleta",athlete.display_name(),_push.bind("fighter",{"id":id})))
	var totals := FightHud.totals_panel(b)
	if totals != null:
		var desk := RealOrgs.analyst(w, ev)
		v.add_child(UIKit.kicker(I18n.t("Análise · %s") % desk if desk != "" else I18n.t("Estatísticas")))
		v.add_child(UIKit.label("%s × %s" % [w.fighter(b.a).short_name(), w.fighter(b.b).short_name()], "H3", true))
		v.add_child(totals)
	UIManager.show_modal(v,true)
