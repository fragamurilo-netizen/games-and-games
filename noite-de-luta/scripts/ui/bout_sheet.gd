class_name BoutSheet
extends RefCounted
## A folha de uma luta, aberta do card, dos resultados ou de uma notícia: o cartaz dela, o que ela deixou (ou por que
## ela vende) e as linhas que levam ao replay, à pesagem e à ficha de cada um.

const ReadKit := preload("res://scripts/ui/components/athlete_read_kit.gd")
const Cycle := preload("res://scripts/ui/career_cycle_kit.gd")
const Tournament := preload("res://scripts/ui/tournament_path_kit.gd")
const ScaleKit = preload("res://scripts/ui/scale_kit.gd")


## `told` e `steps` trocam os fatos e as linhas (o presidente vê as bolsas e mexe no card).
static func open(w: GameWorld, ev: FightEvent, b: Bout, told: Array = [], steps: Array = []) -> void:
	var v := UIKit.vbox(UITokens.S3)
	v.custom_minimum_size.x = minf(560.0, maxf(0.0, UILayout.viewport.x - 80.0))
	var poster := FightPoster.of_bout(w, b, ev)
	poster.custom_minimum_size.y = 430
	for tap: Button in poster.meet().find_children("Tap*", "Button", false, false):
		tap.pressed.connect(UIManager.close_modal)
	v.add_child(poster)
	if b.status == "feita" and (b.result.has("post_fight") or b.result.has("career_impact")):
		v.add_child(preload("res://scripts/ui/post_fight_kit.gd").build(w, b))
	if b.status == "marcada":
		var last := LastTime.sheet(w, w.fighter(b.a), w.fighter(b.b))
		if last != null:
			v.add_child(last)
		v.add_child(DuelSheet.facts(told if not told.is_empty() else facts(w, ev, b)))
		EventKit.add_journeys(v, w, b)
		v.add_child(ReadKit.matchup(w, b))
	else:
		if b.winner() < 0 and bool(b.result.get("overturned", false)):
			v.add_child(DuelSheet.warn(I18n.t("Resultado anulado")))
		if not Tournament.Path.valid(b) and Cycle.Impact.applies(w, ev, b):
			v.add_child(Cycle.impact_rows(w, b))
	v.add_child(HubKit.index(steps if not steps.is_empty() else lines(w, ev, b)))
	UIManager.show_modal(v, true)


static func facts(w: GameWorld, ev: FightEvent, b: Bout) -> Array:
	var fa := w.fighter(b.a)
	var fb := w.fighter(b.b)
	var price := Combate.odds(fa, fb)
	return [[I18n.t("Lugar no card"), I18n.t("%s · %d rounds") % [I18n.t(Card.slot_name(Card.air_slot(w, ev, b))), b.rounds]],
		[I18n.t("Favorito nas apostas"), "%s %s" % [(fa if price >= 0.5 else fb).short_name(), RosterKit.american_odds(maxf(price, 1.0 - price))]],
		[I18n.t("Entre os dois"), I18n.t(EventKit.rematch_text(w, b))]]


## `again` refaz a tela de baixo depois de falar na encarada.
static func lines(w: GameWorld, ev: FightEvent, b: Bout, again := Callable()) -> Array:
	var fa := w.fighter(b.a)
	var fb := w.fighter(b.b)
	var out: Array = []
	if not b.reel.is_empty():
		out.append(ProgrammeLine.make("CagePulse TV", "", leave.bind("replay", {"bout": b.id})))
	if Tournament.Path.valid(b) and b.status == "feita":
		out.append(ProgrammeLine.make(I18n.t("Ver consequências"), "", Tournament.show_result.bind(w, ev, b)))
	elif Tournament.can_prepare(w, ev, b):
		out.append(ProgrammeLine.make(I18n.t("Preparar a luta"), "", Tournament.open_plan.bind(b)))
	elif Cycle.openable(w, ev, b) and not w.is_president():
		out.append(ProgrammeLine.make(I18n.t("Preparar a luta"), "", Cycle.prepare.bind(w, ev, b)))
	if b.status == "marcada":
		out.append(DuelSheet.hype_line(Hype.bout(w, b)))
		out.append(DuelSheet.compare_line(w, fa, fb, b))
	if b.weigh.get("kg", []).size() == 2 or (b.week == w.week and b.status == "marcada" and not FightWeek.has_incident(w, b.id)):
		out.append(ProgrammeLine.make(I18n.t("Pesagem"), I18n.t("Falar na encarada") if ScaleKit.Desk.eligible(w, b) else "", ScaleKit.show.bind(w, b, again)))
	if SemanaKit.tem(w, b):
		out.append(SemanaKit.line(w, b, again))
	if b.result.has("damage"):
		out.append(ProgrammeLine.make(I18n.t("Mapa de danos"), "", func(): DamageMap.show_report(w, b, b.result["damage"])))
	out.append(Cycle.defense_line(w, b))
	for f: Fighter in [fa, fb]:
		out.append(ProgrammeLine.make(f.short_name(), "%s · %s" % [w.rank_text(f), f.record_text()], leave.bind("fighter", {"id": f.id})))
	return out.filter(func(l: Variant) -> bool: return l != null)


static func leave(screen: String, to: Dictionary) -> void:
	UIManager.close_modal()
	UIManager.push(screen, to)
