extends RefCounted
const Path := preload("res://scripts/systems/tournament_path.gd")


static func stage_text(stage: String) -> String:
	return I18n.t(String(Leagues.STAGE_NAMES.get(stage,"Torneio")))


static func note(w: GameWorld, b: Bout, p: Dictionary) -> String:
	if String(p.decision) == "void":
		return I18n.t("Esta luta não classificou ninguém.")
	var f := w.fighter(int(p.qualified))
	if f == null:
		if b.status == "feita":
			return I18n.t("A classificação desta luta não está registrada na chave.")
		return ""
	if String(p.stage) == "f" and (p.state == "title" or float(p.award) > 0.0):
		if p.decision == "draw":
			return I18n.t("%s leva o título no desempate da chave. No cartel, continua empate.") % f.display_name()
		return I18n.t("%s leva o título da temporada.") % f.display_name()
	if p.decision == "draw":
		return I18n.t("%s passa no desempate da chave. No cartel, continua empate.") % f.display_name()
	if String(p.stage) != "f" and p.decision == "fight":
		return I18n.t("%s avançou nesta fase.") % f.display_name()
	return ""


static func can_prepare(w: GameWorld, ev: FightEvent, b: Bout) -> bool:
	if ev == null or not Path.valid(b) or w.is_president() or ev.done or ev.closed or ev.week != w.week:
		return false
	return b.status == "marcada" and b.week == ev.week and b.event_id == ev.id and ev.bouts.has(b.id) \
		and not FightWeek.has_incident(w,b.id) and (w.is_user_fighter(w.fighter(b.a)) or w.is_user_fighter(w.fighter(b.b)))


static func open_plan(b: Bout) -> void:
	navigate("fight_plan", {"bout":b.id, "return_to_card":true})


static func show_result(w: GameWorld, ev: FightEvent, b: Bout) -> void:
	if b.status != "feita":
		return
	UIManager.close_all_modals()
	var v := UIKit.vbox(UITokens.S2)
	v.custom_minimum_size.x = 530
	v.add_child(UIKit.label("Consequências da luta", "Section", true))
	add_path(v,w,ev,b)
	UIManager.show_modal(v,true)


static func featured(w: GameWorld, ev: FightEvent, b: Bout) -> Control:
	var card := UIKit.card("CardHighlight", UITokens.S1)
	card.add_child(UIKit.kicker("Confronto acompanhado"))
	card.add_child(UIKit.label("%s × %s" % [w.fighter(b.a).display_name(), w.fighter(b.b).display_name()], "Section", true))
	if b.status == "feita":
		card.add_child(UIKit.button("Ver consequências","InkButton",show_result.bind(w,ev,b)))
	elif can_prepare(w,ev,b):
		card.add_child(UIKit.button("Preparar a luta","InkButton",open_plan.bind(b)))
	elif not ev.done and not ev.closed and b.status == "marcada":
		if ev.week > w.week:
			card.add_child(UIKit.label(I18n.t("A luta abre na semana de %s.") % GameWorld.week_short(ev.week), "Small", true))
		elif w.is_president() or (not w.is_user_fighter(w.fighter(b.a)) and not w.is_user_fighter(w.fighter(b.b))):
			card.add_child(UIKit.label("A organização resolve esta luta ao avançar a semana.", "Small", true))
	add_path(card,w,ev,b,false)
	return UIKit.card_panel(card)


static func add_path(v: VBoxContainer, w: GameWorld, ev: FightEvent, b: Bout, with_next := true) -> void:
	var p := Path.read(w, b)
	if p.is_empty():
		return
	var stage := String(p.stage)
	var division := Matchmaker.division_title(b.division)
	var title := "%s · %s · %d" % [stage_text(stage), division, p.season]
	v.add_child(UIKit.label(title, "Small", true))
	var message := note(w, b, p)
	if message != "":
		v.add_child(UIKit.label(message, "Small", true))
	if float(p.award) > 0.0 and int(p.qualified) >= 0:
		v.add_child(UIKit.label(I18n.t("Prêmio do título registrado: %s.") % Fmt.money(float(p.award)), "Small", true))
	if not bool(p.current):
		if p.state == "archive":
			v.add_child(UIKit.label("Resultado de uma temporada anterior.", "Small", true))
		return
	if with_next and b.status == "feita":
		var next := String(p.target_stage)
		if not (p.target as Dictionary).is_empty():
			var card: FightEvent = p.target.event
			var bout: Bout = p.target.bout
			v.add_child(UIKit.label("%s · %s" % [stage_text(next), GameWorld.fight_date_text(card.week)], "Small", true))
			var title_next := "Ver luta remarcada" if p.state == "rescheduled" else "Abrir próxima luta da chave"
			v.add_child(UIKit.menu_row("clock", title_next,
				card.name,
				navigate.bind("event", Path.card_route(card, bout))))
		match String(p.state):
			"awaiting":
				var pending := I18n.t("A próxima luta ainda não está confirmada.")
				if next != "" and String(p.date) != "":
					pending += " " + (I18n.t("%s prevista para %s.") % [stage_text(next), p.date])
				v.add_child(UIKit.label(pending, "Small", true))
			"replaced":
				v.add_child(UIKit.label("O atleta não está no confronto atual da fase seguinte.", "Small", true))
			"direct":
				v.add_child(UIKit.label("O atleta passou de fase sem disputar essa luta.", "Small", true))
			"closed":
				v.add_child(UIKit.label("A vaga foi decidida pela chave, sem outra luta neste confronto." if p.decision == "void" else "A vaga da fase seguinte foi encerrada.", "Small", true))
		if next != "" and next != stage:
			v.add_child(UIKit.menu_row("trophy", "Ver fase seguinte", "%s · %s" % [stage_text(next), division],
				navigate.bind("competicao", Path.draw_route(ev, b, next))))
	v.add_child(UIKit.menu_row("trophy", "Ver esta fase na chave", title, navigate.bind("competicao", Path.draw_route(ev, b, stage))))


static func navigate(screen: String, params: Dictionary) -> void:
	UIManager.close_all_modals()
	UIManager.push(screen, params)
