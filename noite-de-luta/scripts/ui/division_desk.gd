class_name DivisionDesk
extends RefCounted
## O calendário do atleta e o caminho ao cinturão usam as mesmas datas da marcação.


static func status(w: GameWorld, f: Fighter) -> String:
	if f.retired:
		return I18n.t("Fim de carreira")
	var b := w.bout(f.bout_id)
	if b != null and b.status == "marcada":
		var opp := w.fighter(b.other(f.id))
		if opp != null:
			return I18n.t("Contra %s · %s") % [opp.short_name(), GameWorld.fight_date_text(b.week, true)]
	if Reality.busy(f):
		return I18n.t("No reality")
	var week := Matchmaker.free_from(w, f)
	if week > w.week:
		var reason := I18n.t("Descanso")
		if f.suspension > 0:
			reason = I18n.t("Suspensão médica")
		if not f.injury.is_empty():
			reason = String(f.injury.get("name", I18n.t("Lesão")))
		if Doping.free_week(w, f) > w.week:
			reason = I18n.t("Suspensão por doping")
		return I18n.t("%s · retorno a partir de %s") % [reason, GameWorld.week_short(week)]
	if not Matchmaker.can_fight_on(w, f, w.week):
		return I18n.t("Indisponível nesta semana")
	return I18n.t("Livre para lutar")


static func return_card(w: GameWorld, f: Fighter) -> Control:
	if f.retired or f.bout_id >= 0 or Matchmaker.free_from(w, f) <= w.week:
		return null
	var card := UIKit.card("Card", UITokens.S2)
	card.add_child(UIKit.label(I18n.t("Volta ao octógono"), "Section"))
	var dates := []
	if f.rest_until > w.week:
		dates.append([I18n.t("Descanso"), f.rest_until])
	if f.suspension > 0:
		dates.append([I18n.t("Suspensão médica"), w.week + f.suspension])
	if not f.injury.is_empty():
		dates.append([I18n.t("Lesão e recondicionamento"), w.week + int(f.injury.get("weeks", 1)) + 2])
	if Doping.free_week(w, f) > w.week:
		dates.append([I18n.t("Antidoping"), Doping.free_week(w, f)])
	var first := Matchmaker.free_from(w, f)
	for item: Array in dates:
		var until := int(item[1])
		card.add_child(UIKit.kv(item[0], GameWorld.week_short(until)))
		card.add_child(UIKit.bar(until - w.week, first - w.week, UIColors.RED if until == first else UIColors.MUTED, 6))
	card.add_child(UIKit.label(I18n.t("Primeira semana possível · %s") % GameWorld.week_text(first), "H3", true))
	if Matchmaker.bookable(w, f) and Matchmaker.can_fight_on(w, f, first):
		card.add_child(UIKit.colored(I18n.t("Já pode negociar uma luta para depois da pausa."), UIColors.GREEN, "Small", true))
	return UIKit.card_panel(card)
